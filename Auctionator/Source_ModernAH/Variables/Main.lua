function Auctionator.Variables.GetRegionalRulesetName()
  if C_GameRules.IsGameRuleActive(Enum.GameRule.PvPRuleset) and C_GameRules.IsGameRuleActive(Enum.GameRule.RPRuleset) then
    return "RPPvP"
  elseif C_GameRules.IsGameRuleActive(Enum.GameRule.PvPRuleset) then
    return "PvP"
  elseif C_GameRules.IsGameRuleActive(Enum.GameRule.RPRuleset) then
    return "RP"
  elseif C_GameRules.IsGameRuleActive(Enum.GameRule.HardcoreRuleset) then
    return "HC"
  else
    return "PvE"
  end
end
function Auctionator.Variables.GetConnectedRealmRoot()
  local realm = GetNormalizedRealmName() or GetRealmName()
  -- OctoWoW Forever (Turtle WoW PvE) uses a merged cross-faction Auction House
  if Auctionator.Constants and Auctionator.Constants.IsForever then
    return realm
  end
  return realm .. " " .. UnitFactionGroup("player")
end
