-- Rain's Arcade: the How to play page. Each game brings its own text in game.help:
-- { about = "...", { icon, title, text }, ... }
local _, ns = ...

ns.RegisterPage({
  id = "help", name = "How to play",
  Create = function(self, f)
    self.tabs, self.cards = {}, {}
    local x = 4
    for _, game in ipairs(ns.games) do
      local b = ns.Button(f, 150, 28, game.name, function() self.game = game; self:Show() end)
      b:SetPoint("TOPLEFT", x, -4)
      self.tabs[#self.tabs + 1] = { button = b, game = game }
      x = x + 156
    end
    local play = ns.Button(f, 110, 28, "Play", function() ns.OpenGame(self.game) end)
    play:SetPoint("TOPRIGHT", -4, -4)
    ns.Gild(play, true)
    self.icon = ns.Icon(f, "ARTWORK", nil, 52)
    self.icon:SetPoint("TOPLEFT", 8, -44)
    self.about = ns.Text(f, 14)
    self.about:SetPoint("TOPLEFT", 74, -48)
    self.about:SetWidth(706)
    for i = 1, 8 do
      local c = CreateFrame("Frame", nil, f)
      c:SetSize(390, 108)
      c:SetPoint("TOPLEFT", 4 + (i - 1) % 2 * 396, -108 - math.floor((i - 1) / 2) * 114)
      ns.Rect(c, "BACKGROUND", 0.27, 0.22, 0.14):SetAllPoints()
      local fill = ns.Rect(c, "BORDER", 0.13, 0.105, 0.08)
      fill:SetPoint("TOPLEFT", 1, -1)
      fill:SetPoint("BOTTOMRIGHT", -1, 1)
      c.icon = ns.Icon(c, "ARTWORK", nil, 42)
      c.icon:SetPoint("TOPLEFT", 10, -12)
      c.title = ns.Text(c, 14)
      c.title:SetPoint("TOPLEFT", 64, -11)
      c.title:SetTextColor(1, 0.82, 0.35)
      c.text = ns.Text(c, 12)
      c.text:SetPoint("TOPLEFT", 64, -32)
      c.text:SetWidth(314)
      self.cards[i] = c
    end
  end,
  Show = function(self)
    self.game = self.game or ns.games[1]
    local help = self.game.help
    for _, t in ipairs(self.tabs) do ns.Gild(t.button, t.game == self.game) end
    ns.SetIcon(self.icon, self.game.icon)
    self.about:SetText(help.about)
    for i, c in ipairs(self.cards) do
      local item = help[i]
      c:SetShown(item ~= nil)
      if item then
        ns.SetIcon(c.icon, item[1])
        c.title:SetText(item[2])
        c.text:SetText(item[3])
      end
    end
  end,
})
function ns.OpenHelp(game)
  ns.pages.help.game = game
  ns.OpenPage("help")
end
