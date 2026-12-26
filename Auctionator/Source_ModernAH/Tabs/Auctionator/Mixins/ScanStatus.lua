AuctionatorFullScanStatusMixin = {}

local scanBarFrame = nil
local hideGeneration = 0

local function GetScanProgressBar()
  if scanBarFrame then
    return scanBarFrame
  end
  local parent = AuctionHouseFrame or UIParent
  local f = CreateFrame("Frame", "AuctionatorAHScanProgressBar", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(380, 26)
  f:SetPoint("BOTTOM", parent, "TOP", 0, 4)
  f:SetFrameStrata("DIALOG")
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0.06, 0.06, 0.08, 0.92)
    f:SetBackdropBorderColor(0.75, 0.62, 0.28, 0.95)
  end

  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
  bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetMinMaxValues(0, 100)
  bar:SetValue(0)
  bar:SetStatusBarColor(0.2, 0.65, 0.95, 1)

  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  if bg.SetColorTexture then
    bg:SetColorTexture(0.12, 0.12, 0.15, 0.85)
  else
    bg:SetTexture(0.12, 0.12, 0.15, 0.85)
  end

  local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("CENTER", bar, "CENTER", 0, 0)
  label:SetText("")

  f.bar = bar
  f.label = label
  f:Hide()
  scanBarFrame = f
  return f
end

local function UpdateScanBar(pct, text, r, g, b, autoHideSeconds)
  local f = GetScanProgressBar()
  hideGeneration = hideGeneration + 1
  local gen = hideGeneration
  f.bar:SetValue(pct)
  f.bar:SetStatusBarColor(r, g, b, 1)
  f.label:SetText(text)
  f:Show()
  if autoHideSeconds and autoHideSeconds > 0 then
    C_Timer.After(autoHideSeconds, function()
      if gen == hideGeneration then
        f:Hide()
      end
    end)
  end
end

function AuctionatorFullScanStatusMixin:OnLoad()
  Auctionator.EventBus:Register(self, {
    Auctionator.IncrementalScan.Events.ScanStart,
    Auctionator.IncrementalScan.Events.ScanProgress,
    Auctionator.IncrementalScan.Events.ScanComplete,
    Auctionator.IncrementalScan.Events.ScanFailed,
    Auctionator.FullScan.Events.ScanStart,
    Auctionator.FullScan.Events.ScanProgress,
    Auctionator.FullScan.Events.ScanComplete,
    Auctionator.FullScan.Events.ScanFailed,
  })
end

function AuctionatorFullScanStatusMixin:OnShow()
  self.Text:SetText("")
end

function AuctionatorFullScanStatusMixin:ReceiveEvent(event, eventData)
  if event == Auctionator.IncrementalScan.Events.ScanStart or event == Auctionator.FullScan.Events.ScanStart then
    self.Text:SetText("0%")
    UpdateScanBar(0, "Scanning Auction House... 0%", 0.2, 0.65, 0.95, nil)

  elseif event == Auctionator.IncrementalScan.Events.ScanProgress or event == Auctionator.FullScan.Events.ScanProgress then
    local pct = math.max(0, math.min(100, math.floor((eventData or 0) * 100)))
    self.Text:SetText(tostring(pct) .. "%")
    if pct >= 99 then
      UpdateScanBar(pct, "Processing Auction House Prices... " .. tostring(pct) .. "%", 0.95, 0.72, 0.15, nil)
    else
      UpdateScanBar(pct, "Scanning Auction House... " .. tostring(pct) .. "%", 0.2, 0.65, 0.95, nil)
    end

  elseif event == Auctionator.IncrementalScan.Events.ScanComplete or event == Auctionator.FullScan.Events.ScanComplete then
    self.Text:SetText("100%")
    UpdateScanBar(100, "Auction House Scan Complete! 100%", 0.2, 0.85, 0.35, 4)

  else
    self.Text:SetText("")
    UpdateScanBar(0, "Auction House Scan Interrupted", 0.9, 0.25, 0.2, 3)
  end
end
