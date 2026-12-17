-- Rain's Arcade: the Settings page.
local _, ns = ...
local GOLD, GREY = { 1, 0.82, 0.35 }, { 0.65, 0.61, 0.52 }

-- { "key in RainsArcadeDB", label, explanation }; "scale" is the size slider
local GROUPS = {
  { title = "Opening and closing", x = 4, y = -8, h = 212,
    { "openOnFlight", "Open when a flight starts", "When you take a flight path." },
    { "closeOnLanding", "Close when I land", "Your game is saved first." },
    { "closeOnReady", "Close on a ready check", "Your game is saved first." } },
  { title = "Window", x = 400, y = -8, h = 212,
    { "scale", "Window size", "Let go of the slider to see the new size." },
    { "minimap", "Show the minimap button", "/arcade always works too." },
    { "breakTimer", "Show the break timer", "On top of the window in raid breaks. Needs BigWigs." } },
  { title = "Looks", x = 4, y = -228, h = 100,
    { "seasons", "Seasonal themes", "All three games change with the time of year." } },
  { title = "Good to know", x = 400, y = -228, h = 100,
    note = "The window always closes when a fight starts.\nTurn the sound on or off, or change the volume,\nat the top of the window." },
}
local function after(key)
  if key == "minimap" then ns.ShowMinimapButton()
  elseif key == "breakTimer" then ns.ShowBreakTimer() end
end

ns.RegisterPage({
  id = "settings", name = "Settings",
  Create = function(self, f)
    self.parts = {}
    for _, group in ipairs(GROUPS) do
      local card = CreateFrame("Frame", nil, f)
      card:SetSize(390, group.h)
      card:SetPoint("TOPLEFT", group.x, group.y)
      ns.Rect(card, "BACKGROUND", 0.27, 0.22, 0.14):SetAllPoints()
      local fill = ns.Rect(card, "BORDER", 0.13, 0.105, 0.08)
      fill:SetPoint("TOPLEFT", 1, -1)
      fill:SetPoint("BOTTOMRIGHT", -1, 1)
      local title = ns.Text(card, 15)
      title:SetPoint("TOPLEFT", 16, -13)
      title:SetTextColor(unpack(GOLD))
      title:SetText(group.title)
      if group.note then
        local note = ns.Text(card, 12)
        note:SetPoint("TOPLEFT", 16, -42)
        note:SetWidth(360)
        note:SetTextColor(unpack(GREY))
        note:SetText(group.note)
      end
      for i, item in ipairs(group) do
        local key, y = item[1], -44 - (i - 1) * 54
        local part
        if key == "scale" then
          local label = ns.Text(card, 12)
          label:SetPoint("TOPLEFT", 16, y - 3)
          label:SetText(item[2])
          part = ns.Slider(card, 130, 0.6, 1.5, 0.05, function() return RainsArcadeDB.scale end, nil, ns.SetScale)
          part:SetPoint("TOPLEFT", 200, y + 1)
        else
          part = ns.Check(card, item[2], function() return RainsArcadeDB[key] end, function(v) RainsArcadeDB[key] = v; after(key) end)
          part:SetPoint("TOPLEFT", 16, y)
        end
        self.parts[#self.parts + 1] = part
        local text = ns.Text(card, 11)
        text:SetPoint("TOPLEFT", key == "scale" and 16 or 39, y - 22)
        text:SetTextColor(unpack(GREY))
        text:SetText(item[3])
      end
    end
  end,
  Show = function(self)
    for _, p in ipairs(self.parts) do p:Refresh() end
  end,
})
