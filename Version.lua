-- "Update available" next to the version number.
-- WoW doesn't let addons go online, so the addon can't ask CurseForge. Instead the arcades of
-- players in the same guild or group tell each other their version number, and nothing else.
-- If somebody has a newer one, there is an update.
local ADDON, ns = ...
local PREFIX = "RainsArcade"
local REPEAT = 300 -- seconds before the same channel hears from us again
local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
local register = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
local hidden = issecretvalue or function() return false end -- Retail hides some messages in raids

-- "v1.2" becomes 1002. A test version counts as a little older than its release.
local function number(text)
  local a, b = tostring(text):match("^v?(%d%d?)%.(%d%d?%d?)")
  return a and a * 1000 + b - (tostring(text):find("test") and 0.5 or 0) or nil
end
local mine = number(ns.VERSION) or 0
local release = mine % 1 == 0 and mine > 0 -- test versions are not told to anyone

function ns.NewVersion()
  local newest = RainsArcadeDB.newest
  return newest and (number(newest) or 0) > mine and newest or nil
end

local told, waiting = {}, {}
local function tell(channel)
  local now = GetTime()
  if not send or not release or IsInInstance() or (told[channel] or -REPEAT) + REPEAT > now then return end
  if channel == "GUILD" and not IsInGuild() or channel ~= "GUILD" and not IsInGroup(LE_PARTY_CATEGORY_HOME) then return end
  told[channel] = now
  send(PREFIX, ns.VERSION:match("%d+%.%d+"), channel)
end

local function heard(text, channel)
  if not text:find("^%d%d?%.%d%d?%d?$") or channel ~= "GUILD" and channel ~= "PARTY" and channel ~= "RAID" then return end
  local theirs = number(text)
  if theirs > mine + 1000 then return end -- nobody is that far ahead
  if theirs >= mine then waiting[channel] = nil end -- an older arcade has been told by now
  if theirs > mine then
    if theirs > (number(RainsArcadeDB.newest) or 0) then
      RainsArcadeDB.newest = text
      ns.ShowUpdate()
    end
  elseif theirs < mine and release and not waiting[channel] then
    -- Let them know, after a moment: perhaps somebody else is quicker.
    waiting[channel] = true
    C_Timer.After(2 + math.random() * 6, function()
      if waiting[channel] then waiting[channel] = nil; tell(channel) end
    end)
  end
end

local frame, inGroup = CreateFrame("Frame"), false
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(self, event, prefix, text, channel)
  if event == "CHAT_MSG_ADDON" then
    if hidden(prefix) or hidden(text) or hidden(channel) then return end
    if prefix == PREFIX and type(text) == "string" then heard(text, channel) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    if RainsArcadeDB.newest and not ns.NewVersion() then RainsArcadeDB.newest = nil end -- updated since then
    if not self.ready then
      self.ready = true
      if register then register(PREFIX) end
      C_Timer.After(10, function() tell("GUILD") end)
    end
  else
    local now = IsInGroup(LE_PARTY_CATEGORY_HOME) and true or false
    if now and not inGroup then C_Timer.After(5, function() tell(IsInRaid(LE_PARTY_CATEGORY_HOME) and "RAID" or "PARTY") end) end
    inGroup = now
  end
end)
