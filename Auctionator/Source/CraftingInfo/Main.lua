local GetMerchantItemInfo = GetMerchantItemInfo or function(index)
  local info = C_MerchantFrame.GetItemInfo(index);
  if info then
    return info.name, info.texture, info.price, info.stackCount, info.numAvailable, info.isPurchasable, info.isUsable, info.hasExtendedCost, info.currencyID, info.spellID;
  end
end
function Auctionator.CraftingInfo.CacheVendorPrices()
  for i = 1, GetMerchantNumItems() do
    local itemID = GetMerchantItemID(i)
    if itemID ~= nil then
      local item = Item:CreateFromItemID(itemID)
      if not item:IsItemEmpty() then
        item:ContinueOnItemLoad(function()
          local price, stack, numAvailable, _, _, hasExtendedCost = select(3, GetMerchantItemInfo(i))
          local itemLink = GetMerchantItemLink(i)
          local dbKey = Auctionator.Utilities.BasicDBKeyFromLink(itemLink)
          if dbKey ~= nil and price and price > 0 and stack and stack > 0 and not hasExtendedCost then
            local newPrice = math.floor(price / stack)
            if newPrice > 0 then
              AUCTIONATOR_VENDOR_PRICE_CACHE[dbKey] = newPrice
            end
          end
        end)
      end
    end
  end
end

function Auctionator.CraftingInfo.GetProfitWarning(profit, age, anyPrice, exact)
  if not exact and anyPrice then
    return " " .. AUCTIONATOR_L_PROFIT_WARNING_NOT_EXACT_ITEM
  elseif age == nil then
    return " " .. AUCTIONATOR_L_PROFIT_WARNING_MISSING
  elseif age > 10 then
    return " " .. AUCTIONATOR_L_PROFIT_WARNING_AGE
  else
    return ""
  end
end
