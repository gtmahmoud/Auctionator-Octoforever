local VERSION_8_3 = 6
local VERSION_SERIALIZED = 7
local VERSION_KEY_SERIALIZED = 8
local POSTING_HISTORY_DB_VERSION = 1
local VENDOR_PRICE_CACHE_DB_VERSION = 1

function Auctionator.Variables.Initialize()
  Auctionator.Variables.InitializeSavedState()

  Auctionator.Config.InitializeData()
  Auctionator.Config.InitializeFrames()

  local GetAddOnMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  Auctionator.State.CurrentVersion = GetAddOnMetadata("Auctionator", "Version")

  Auctionator.Variables.InitializeShoppingLists()
  Auctionator.Variables.InitializePostingHistory()
  Auctionator.Variables.InitializeVendorPriceCache()

  Auctionator.Groups.Initialize()
end

function Auctionator.Variables.InitializeLate()
  Auctionator.Variables.InitializeDatabase()

  Auctionator.State.Loaded = true
end

function Auctionator.Variables.Commit()
  Auctionator.Variables.CommitDatabase()
end

function Auctionator.Variables.InitializeSavedState()
  if AUCTIONATOR_SAVEDVARS == nil then
    AUCTIONATOR_SAVEDVARS = {}
  end
  Auctionator.SavedState = AUCTIONATOR_SAVEDVARS
end

-- Deserialize current realm when not already deserialized in the saved
-- variables and serialize any other realms.
-- We keep the current realm deserialized in the saved variables to speed up
-- /reloads and logging in/out when only using one realm.
function Auctionator.Variables.InitializeDatabase()
  Auctionator.Debug.Message("Auctionator.Database.Initialize()")
  -- Auctionator.Utilities.TablePrint(AUCTIONATOR_PRICE_DATABASE, "AUCTIONATOR_PRICE_DATABASE")

  -- First time users need the price database initialized
  if AUCTIONATOR_PRICE_DATABASE == nil then
    AUCTIONATOR_PRICE_DATABASE = {
      ["__dbversion"] = VERSION_8_3
    }
  end

  local LibCBOR = LibStub("LibCBOR-1.0")

  if AUCTIONATOR_PRICE_DATABASE["__dbversion"] == VERSION_8_3 then
    AUCTIONATOR_PRICE_DATABASE["__dbversion"] = VERSION_SERIALIZED
  end
  if AUCTIONATOR_PRICE_DATABASE["__dbversion"] == VERSION_SERIALIZED then
    AUCTIONATOR_PRICE_DATABASE["__dbversion"] = VERSION_KEY_SERIALIZED
  end

  -- If we changed how we record item info we need to reset the DB
  if AUCTIONATOR_PRICE_DATABASE["__dbversion"] ~= VERSION_KEY_SERIALIZED then
    AUCTIONATOR_PRICE_DATABASE = {
      ["__dbversion"] = VERSION_KEY_SERIALIZED
    }
  end

  local realm = Auctionator.Variables.GetConnectedRealmRoot()
  Auctionator.State.CurrentRealm = realm

  local function SafeSerializeCBOR(tbl)
    if C_EncodingUtil and C_EncodingUtil.SerializeCBOR then
      local ok, res = pcall(C_EncodingUtil.SerializeCBOR, tbl)
      if ok and type(res) == "string" then
        return res
      end
    end
    if LibCBOR and LibCBOR.Serialize then
      local ok, res = pcall(LibCBOR.Serialize, tbl)
      if ok and type(res) == "string" then
        return res
      end
    end
    return tbl
  end

  local function SafeDeserializeCBOR(str)
    if C_EncodingUtil and C_EncodingUtil.DeserializeCBOR then
      local ok, res = pcall(C_EncodingUtil.DeserializeCBOR, str)
      if ok and type(res) == "table" then
        return true, res
      end
    end
    if LibCBOR and LibCBOR.Deserialize then
      local ok, res = pcall(LibCBOR.Deserialize, str)
      if ok and type(res) == "table" then
        return true, res
      end
    end
    return false, nil
  end

  local function PartsSerialize(targetRealm)
    if type(AUCTIONATOR_PRICE_DATABASE[targetRealm]) ~= "table" or AUCTIONATOR_PRICE_DATABASE[targetRealm].serialized then
      return
    end
    local parts = {{}}
    local counter = 5000
    for key, value in pairs(AUCTIONATOR_PRICE_DATABASE[targetRealm]) do
      counter = counter - 1
      if counter < 0 then
        table.insert(parts, {})
        counter = 5000
      end
      parts[#parts][key] = value
    end
    for i = 1, #parts do
      parts[i] = SafeSerializeCBOR(parts[i])
    end
    parts.serialized = true
    AUCTIONATOR_PRICE_DATABASE[targetRealm] = parts
  end

  local frame = CreateFrame("Frame")
  frame:RegisterEvent("PLAYER_LOGOUT")
  frame:SetScript("OnEvent", function()
    PartsSerialize(realm)
  end)

  -- Check for current realm and initialize if not present
  if AUCTIONATOR_PRICE_DATABASE[realm] == nil then
    AUCTIONATOR_PRICE_DATABASE[realm] = {}

  end

  C_Timer.After(0, function()
    -- Serialize and other unserialized realms so their data doesn't contribute to
    -- a constant overflow when the client parses the saved variables.
    for key, data in pairs(AUCTIONATOR_PRICE_DATABASE) do
      -- Convert one realm at a time, no need to hold up a login indefinitely
      if key ~= "__dbversion" and key ~= realm and type(data) == "table" and not data.serialized then
        PartsSerialize(key)
        break
      end
    end
  end)

  local function DeserializeParts(raw)
    local result = {}
    local index = 1
    while raw[index] do
      local data
      if type(raw[index]) == "table" and (raw[index].serialized or type(raw[1]) == "string") then
        -- Fallback if storage recursively serialized
        data = DeserializeParts(raw[index])
      elseif type(raw[index]) == "table" then
        -- Fallback if storage recursively serialized
        data = raw[index]
      else
        local ok, decoded = SafeDeserializeCBOR(raw[index])
        data = ok and decoded or nil
        -- Fallback if storage recursively serialized
        if type(data) == "table" and data.serialized then
          data = DeserializeParts(data)
        end
      end
      if type(data) == "table" then
        Mixin(result, data)
      end
      index = index + 1
    end

    return result
  end

  -- Only deserialize the current realm and save the deserialization in the
  -- saved variables to speed up reloads or changing character on the same
  -- realm.
  --]]
  -- Deserialize the current realm if it was left serialized by a previous
  -- version of Auctionator
  local raw = AUCTIONATOR_PRICE_DATABASE[realm]
  if type(raw) == "string" or raw.serialized then
    local success, data
    if type(raw) == "table" then
      data = DeserializeParts(raw)
      success = true
    else
      success, data = SafeDeserializeCBOR(raw)
    end
    if not success then
      AUCTIONATOR_PRICE_DATABASE[realm] = {suffixes = true}
    else
      AUCTIONATOR_PRICE_DATABASE[realm] = data
    end
  end

  -- Fix conversion error from old code
  if type(AUCTIONATOR_PRICE_DATABASE[realm]) ~= "table" then
    AUCTIONATOR_PRICE_DATABASE[realm] = {}
  end

  -- OctoWoW Forever: migrate & merge any prior faction-split DBs ("Realm Horde" / "Realm Alliance")
  -- into the shared cross-faction realm key so existing scanned prices are preserved.
  if Auctionator.Constants and Auctionator.Constants.IsForever then
    local target = AUCTIONATOR_PRICE_DATABASE[realm]
    for _, suffix in ipairs({" Horde", " Alliance"}) do
      local oldKey = realm .. suffix
      local oldRaw = AUCTIONATOR_PRICE_DATABASE[oldKey]
      if oldRaw ~= nil then
        local oldData
        if type(oldRaw) == "string" then
          local ok, decoded = SafeDeserializeCBOR(oldRaw)
          if ok and type(decoded) == "table" then
            oldData = decoded
          end
        elseif type(oldRaw) == "table" and oldRaw.serialized then
          oldData = DeserializeParts(oldRaw)
        elseif type(oldRaw) == "table" then
          oldData = oldRaw
        end
        if type(oldData) == "table" then
          for k, v in pairs(oldData) do
            if k ~= "serialized" and k ~= "suffixes" and k ~= "version" then
              if target[k] == nil then
                target[k] = v
              end
            end
          end
        end
        AUCTIONATOR_PRICE_DATABASE[oldKey] = nil
      end
    end
  end

  if Auctionator.Constants.IsForever and AUCTIONATOR_PRICE_DATABASE[realm].suffixes == nil then
    local new = {suffixes = true}
    for key, value in pairs(AUCTIONATOR_PRICE_DATABASE[realm]) do
      if type(key) == "string" then
        local p1, p2 = key:match("(gr:%d+:)([%a%s']+)")
        local idx = p1 and p2 and Auctionator.Utilities.SuffixLabels and tIndexOf(Auctionator.Utilities.SuffixLabels, p2)
        if idx then
          new[p1 .. idx] = value
        else
          new[key] = value
        end
      else
        new[key] = value
      end
    end
    AUCTIONATOR_PRICE_DATABASE[realm] = new
  end

  assert(AUCTIONATOR_PRICE_DATABASE[realm], "Realm data missing somehow")

  for realm, realmData in pairs(AUCTIONATOR_PRICE_DATABASE) do
    if type(realmData) == "table" and realmData.version ~= 2 then
      for key, itemData in pairs(realmData) do
        if type(itemData) == "table" and itemData.pending then
          for _, field in ipairs({"a", "h", "l"}) do
            local new = {}
            -- Make it valid JSON (legacy)
            for day, data in pairs(itemData[field] or {}) do
              new[tostring(day)] = data
            end
            itemData[field] = new
          end
        elseif type(itemData) == "table" and itemData.pending then
          itemData = itemData.old
        end
        -- Reverse per-item CBOR format
        if type(itemData) == "string" then
          local ok, decoded = SafeDeserializeCBOR(itemData)
          if ok and type(decoded) == "table" then
            realmData[key] = decoded
          else
            realmData[key] = nil
          end
        end
      end
      realmData.version = 2
    end
  end

  if Auctionator.Config.Get(Auctionator.Config.Options.NO_PRICE_DATABASE) then
    Auctionator.Database = CreateAndInitFromMixin(Auctionator.DatabaseMixin, {})
  else
    Auctionator.Database = CreateAndInitFromMixin(Auctionator.DatabaseMixin, AUCTIONATOR_PRICE_DATABASE[realm])
  end
end

function Auctionator.Variables.InitializePostingHistory()
  Auctionator.Debug.Message("Auctionator.Variables.InitializePostingHistory()")

  if AUCTIONATOR_POSTING_HISTORY == nil  or
     AUCTIONATOR_POSTING_HISTORY["__dbversion"] ~= POSTING_HISTORY_DB_VERSION then
    AUCTIONATOR_POSTING_HISTORY = {
      ["__dbversion"] = POSTING_HISTORY_DB_VERSION
    }
  end

  Auctionator.PostingHistory = CreateAndInitFromMixin(Auctionator.PostingHistoryMixin, AUCTIONATOR_POSTING_HISTORY)
end

function Auctionator.Variables.InitializeShoppingLists()
  Auctionator.Shopping.ListManager = CreateAndInitFromMixin(
    AuctionatorShoppingListManagerMixin,
    function() return AUCTIONATOR_SHOPPING_LISTS end,
    function(newVal) AUCTIONATOR_SHOPPING_LISTS = newVal end
  )

  AUCTIONATOR_RECENT_SEARCHES = AUCTIONATOR_RECENT_SEARCHES or {}
end

function Auctionator.Variables.InitializeVendorPriceCache()
  Auctionator.Debug.Message("Auctionator.Variables.InitializeVendorPriceCache()")

  if AUCTIONATOR_VENDOR_PRICE_CACHE == nil  or
     AUCTIONATOR_VENDOR_PRICE_CACHE["__dbversion"] ~= VENDOR_PRICE_CACHE_DB_VERSION then
    AUCTIONATOR_VENDOR_PRICE_CACHE = {
      ["__dbversion"] = VENDOR_PRICE_CACHE_DB_VERSION
    }
  end
end
