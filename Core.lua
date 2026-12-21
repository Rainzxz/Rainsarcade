-- Rain's Arcade: the window, the game menu and flight detection.
local ADDON, ns = ...

local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
ns.VERSION = getMeta(ADDON, "Version") or "?"
ns.WIDTH, ns.HEIGHT = 814, 620
ns.games = {}

local FONT = STANDARD_TEXT_FONT
local ICONS = "Interface\\Icons\\"
local DEFAULTS = { openOnFlight = true, closeOnLanding = true, closeOnReady = true, breakTimer = true, seasons = true, sound = true, scale = 1, minimap = true, minimapAngle = 3.7 }

-- ---------------------------------------------------------------- widgets
function ns.Rect(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer)
  t:SetColorTexture(r, g, b, a or 1)
  return t
end
function ns.Icon(parent, layer, name, size)
  local t = parent:CreateTexture(nil, layer)
  t:SetSize(size, size)
  if name then ns.SetIcon(t, name) end
  return t
end
-- A plain name is one of WoW's own icons; a name with a path is our artwork.
function ns.SetIcon(t, name)
  if name:find("\\", 1, true) then
    t:SetTexture(name)
    t:SetTexCoord(0, 1, 0, 1)
  else
    t:SetTexture(ICONS .. name)
    t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  end
end
function ns.Text(parent, size, justify)
  local f = parent:CreateFontString(nil, "OVERLAY")
  f:SetFont(FONT, size, "")
  f:SetShadowOffset(1, -1)
  f:SetJustifyH(justify or "LEFT")
  f:SetTextColor(0.93, 0.89, 0.78)
  return f
end
function ns.Button(parent, w, h, label, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.edge = ns.Rect(b, "BACKGROUND", 0.45, 0.36, 0.18)
  b.edge:SetAllPoints()
  b.fill = ns.Rect(b, "BORDER", 0.17, 0.14, 0.11)
  b.fill:SetPoint("TOPLEFT", 1, -1)
  b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  local hover = ns.Rect(b, "HIGHLIGHT", 1, 0.82, 0.35, 0.16)
  hover:SetAllPoints()
  b.label = ns.Text(b, 12, "CENTER")
  b.label:SetPoint("CENTER")
  b.label:SetText(label or "")
  b:SetScript("OnClick", onClick)
  function b:SetOn(on)
    self:SetEnabled(on)
    self:SetAlpha(on and 1 or 0.45)
  end
  return b
end
function ns.Check(parent, label, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(240, 20)
  local box = ns.Rect(b, "BACKGROUND", 0.45, 0.36, 0.18)
  box:SetSize(16, 16)
  box:SetPoint("LEFT")
  local inner = ns.Rect(b, "BORDER", 0.08, 0.07, 0.06)
  inner:SetSize(14, 14)
  inner:SetPoint("CENTER", box)
  local mark = ns.Rect(b, "ARTWORK", 1, 0.82, 0.35)
  mark:SetSize(8, 8)
  mark:SetPoint("CENTER", box)
  local text = ns.Text(b, 12)
  text:SetPoint("LEFT", box, "RIGHT", 7, 0)
  text:SetText(label)
  function b:Refresh() mark:SetShown(get() and true or false) end
  b:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
  return b
end

-- A slider with its percentage behind it. "moving" gets the value while the player drags,
-- "done" when the mouse button is let go.
function ns.Slider(parent, W, low, high, step, get, moving, done)
  local slide = CreateFrame("Frame", nil, parent)
  slide:SetSize(W, 22)
  slide:EnableMouse(true)
  local edge = ns.Rect(slide, "BACKGROUND", 0.45, 0.36, 0.18)
  edge:SetSize(W, 6)
  edge:SetPoint("LEFT")
  local groove = ns.Rect(slide, "BORDER", 0.05, 0.04, 0.035)
  groove:SetSize(W - 2, 4)
  groove:SetPoint("LEFT", 1, 0)
  local full = ns.Rect(slide, "ARTWORK", 0.85, 0.65, 0.22)
  full:SetPoint("LEFT", 1, 0)
  local knob = ns.Rect(slide, "OVERLAY", 1, 0.83, 0.37)
  knob:SetSize(7, 14)
  local number = ns.Text(slide, 11, "RIGHT")
  number:SetPoint("RIGHT", 38, 0)
  local value
  local function draw()
    local part = math.max(0, math.min(1, (value - low) / (high - low)))
    full:SetSize(math.max(1, (W - 2) * part), 4)
    knob:ClearAllPoints()
    knob:SetPoint("CENTER", slide, "LEFT", 4 + (W - 8) * part, 0)
    number:SetText(math.floor(value * 100 + 0.5) .. "%")
  end
  local function follow()
    local x = GetCursorPosition() / slide:GetEffectiveScale() - slide:GetLeft()
    local v = low + math.max(0, math.min(1, (x - 4) / (W - 8))) * (high - low)
    v = math.floor(v / step + 0.5) * step
    v = math.floor(v * 100 + 0.5) / 100
    if v ~= value then
      value = v
      if moving then moving(v) end
      draw()
    end
  end
  local dragging = false
  slide:SetScript("OnMouseDown", function() dragging = true; follow() end)
  slide:SetScript("OnUpdate", function()
    if not dragging then return end
    if IsMouseButtonDown("LeftButton") then follow()
    else
      dragging = false
      done(value)
    end
  end)
  function slide:Refresh() value = get(); draw() end
  slide:Refresh()
  return slide
end

function ns.Comma(n)
  local text = tostring(math.floor(n))
  while true do
    local again
    text, again = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
    if again == 0 then return text end
  end
end
-- The bar with Resume and a restart button that asks once more.
function ns.PauseBar(parent, restartText, sureText, onResume, onRestart)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(400, 42)
  bar:EnableMouse(true)
  ns.Rect(bar, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local fill = ns.Rect(bar, "BORDER", 0.09, 0.08, 0.07)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  local text = ns.Text(bar, 15)
  text:SetPoint("LEFT", 14, 0)
  text:SetTextColor(1, 0.82, 0.35)
  text:SetText("Paused")
  local sure = false
  bar.restart = ns.Button(bar, 160, 28, restartText, function()
    if sure then onRestart() end
    sure = not sure
    bar.restart.label:SetText(sure and sureText or restartText)
  end)
  bar.restart:SetPoint("RIGHT", -7, 0)
  local resume = ns.Button(bar, 100, 28, "Resume", onResume)
  resume:SetPoint("RIGHT", bar.restart, "LEFT", -6, 0)
  bar:SetScript("OnHide", function()
    sure = false
    bar.restart.label:SetText(restartText)
  end)
  return bar
end

-- ---------------------------------------------------------------- sounds
-- WoW can't play an addon's file at a volume of its own. So the sounds use the channel
-- for dialog, and while the window is open that channel gets the volume of our slider.
-- The player's own setting is kept in RainsArcadeDB.dialogVolume and put back when the
-- window closes, at logout, or at the next login if WoW crashed.
local CHANNEL, VOLUME = "Dialog", "Sound_DialogVolume"
local getCVar = C_CVar and C_CVar.GetCVar or GetCVar
local setCVar = C_CVar and C_CVar.SetCVar or SetCVar
local function restoreVolume()
  if RainsArcadeDB.dialogVolume then
    setCVar(VOLUME, RainsArcadeDB.dialogVolume)
    RainsArcadeDB.dialogVolume = nil
  end
end
local function useVolume()
  if not RainsArcadeDB.sound then return end
  local old = getCVar(VOLUME)
  if not old then return end
  RainsArcadeDB.dialogVolume = RainsArcadeDB.dialogVolume or old
  setCVar(VOLUME, tostring(RainsArcadeDB.volume))
end
local function playFile(name)
  -- With dialog switched off in WoW the sounds follow its sound effects instead.
  local _, handle = PlaySoundFile("Interface\\AddOns\\RainsArcade\\Media\\Sounds\\" .. name .. ".ogg",
    getCVar("Sound_EnableDialog") == "0" and "SFX" or CHANNEL)
  return handle
end

-- Plays Media\Sounds\<name><1..versions>.ogg.
-- The same sound starts at most every 0.12 seconds, so many towers don't turn into noise.
local lastPlayed = {}
function ns.Sound(name, versions)
  if not RainsArcadeDB.sound then return end
  local now = GetTime()
  if now - (lastPlayed[name] or -1) < 0.12 then return end
  lastPlayed[name] = now
  playFile(name .. math.random(versions or 1))
end

-- A sound that goes on for as long as it is asked for: call this every frame with the
-- name, or nil for silence. The files last 3 seconds with soft ends, so the next copy
-- starts a little before the last one is over. wait: ignore requests shorter than this.
local LOOP_NEXT, LOOP_LINGER = 2.75, 0.15
local loops = {}
function ns.Loop(slot, name, wait)
  local l = loops[slot]
  if not l then l = {}; loops[slot] = l end
  local now = GetTime()
  if not RainsArcadeDB.sound then name = nil end
  if name then
    l.since, l.last = l.since or now, now
    if not l.name and now - l.since < (wait or 0) then return end
  else
    if l.name and now - l.last < LOOP_LINGER and RainsArcadeDB.sound then return end -- a short gap between two squares
    l.since = nil
  end
  if name ~= l.name then
    if l.handle then StopSound(l.handle, 120) end
    l.name, l.handle, l.next = name, nil, now
  end
  if name and now >= l.next then
    l.handle, l.next = playFile(name .. "1"), now + LOOP_NEXT
  end
end
-- A long recorded loop (a room's sound or music, 20 seconds or more): started again just before its end.
local long = {}
function ns.LongLoop(name, length)
  if not RainsArcadeDB.sound then name = nil end
  local now = GetTime()
  if name ~= long.name then
    if long.handle then StopSound(long.handle, 800) end
    long.name, long.handle, long.next = name, nil, now
  end
  if name and now >= long.next then
    long.handle = playFile(name)
    long.next = now + length - 0.06
  end
end
function ns.StopLoops()
  ns.LongLoop(nil)
  for _, l in pairs(loops) do
    if l.handle then StopSound(l.handle, 120) end
    l.name, l.handle, l.since = nil, nil, nil
  end
end

-- ---------------------------------------------------------------- window
-- Register a game: { id, name, icon, text, Create(parent), Show(), Pause(), Status() }
function ns.RegisterGame(game) ns.games[#ns.games + 1] = game end
ns.pages = {}
function ns.RegisterPage(page) ns.pages[page.id] = page end

local win, menu, backButton, helpButton, soundButton, volume, titleText
local current, currentPage

local function stopCurrent()
  if currentPage then currentPage.frame:Hide(); currentPage = nil end
  if current then
    current:Pause()
    ns.StopLoops()
    current.frame:Hide()
    current = nil
  end
end

-- The sound button stands behind the other buttons that are there now.
local function placeSound(after)
  soundButton:ClearAllPoints()
  if after then soundButton:SetPoint("LEFT", after, "RIGHT", 5, 0) else soundButton:SetPoint("LEFT", 5, 0) end
end
local function showSound()
  soundButton.label:SetText(RainsArcadeDB.sound and "Sound: on" or "Sound: off")
  volume:SetAlpha(RainsArcadeDB.sound and 1 or 0.45)
end

local function showMenu()
  stopCurrent()
  titleText:SetText("Rain's Arcade")
  backButton:Hide()
  helpButton:Hide()
  placeSound()
  for _, card in ipairs(menu.cards) do card.status:SetText(card.game:Status()) end
  local free, _, earned = ns.Points()
  menu.achievements.label:SetText(("Achievements %d / %d"):format(earned, #ns.ACHIEVEMENTS))
  menu.shop.label:SetText(("Point shop (%d)"):format(free))
  menu:Show()
end

local function openGame(game)
  stopCurrent()
  menu:Hide()
  if not game.frame then
    game.frame = CreateFrame("Frame", nil, win)
    game.frame:SetPoint("TOPLEFT", 10, -36)
    game.frame:SetPoint("BOTTOMRIGHT", -10, 10)
    game:Create(game.frame)
  end
  current = game
  RainsArcadeDB.lastGame = game.id
  titleText:SetText(game.name)
  backButton:Show()
  helpButton:Show()
  placeSound(helpButton)
  game.frame:Show()
  game:Show()
  ns.Mark("games", game.id)
  ns.CheckAchievements()
end

ns.OpenGame = openGame

function ns.OpenPage(id)
  local page = ns.pages[id]
  stopCurrent()
  menu:Hide()
  if not page.frame then
    page.frame = CreateFrame("Frame", nil, win)
    page.frame:SetPoint("TOPLEFT", 10, -36)
    page.frame:SetPoint("BOTTOMRIGHT", -10, 10)
    page:Create(page.frame)
  end
  currentPage = page
  titleText:SetText(page.name)
  backButton:Show()
  helpButton:Hide()
  placeSound(backButton)
  page.frame:Show()
  page:Show()
end

local function buildMenu()
  menu = CreateFrame("Frame", nil, win)
  menu:SetPoint("TOPLEFT", 10, -36)
  menu:SetPoint("BOTTOMRIGHT", -10, 10)
  menu.cards = {}

  local head = ns.Text(menu, 18)
  head:SetPoint("TOPLEFT", 14, -14)
  head:SetText("Choose a game")

  menu.shop = ns.Button(menu, 130, 28, "", function() ns.OpenPage("shop") end)
  menu.shop:SetPoint("TOPRIGHT", -18, -10)
  menu.achievements = ns.Button(menu, 160, 28, "", function() ns.OpenPage("achievements") end)
  menu.achievements:SetPoint("RIGHT", menu.shop, "LEFT", -8, 0)

  for i, game in ipairs(ns.games) do
    local card = ns.Button(menu, 376, 92, nil, function() openGame(game) end)
    card:SetPoint("TOPLEFT", 14 + ((i - 1) % 2) * 386, -48 - math.floor((i - 1) / 2) * 102)
    local icon = ns.Icon(card, "ARTWORK", game.icon, 64)
    icon:SetPoint("LEFT", 14, 0)
    local name = ns.Text(card, 16)
    name:SetPoint("TOPLEFT", 92, -13)
    name:SetText(game.name)
    name:SetTextColor(1, 0.82, 0.35)
    local text = ns.Text(card, 12)
    text:SetPoint("TOPLEFT", 92, -35)
    text:SetWidth(270)
    text:SetText(game.text)
    card.status = ns.Text(card, 12)
    card.status:SetPoint("BOTTOMLEFT", 92, 10)
    card.status:SetTextColor(0.6, 0.85, 0.5)
    local help = ns.Button(card, 84, 20, "How to play", function() ns.OpenHelp(game) end)
    help:SetPoint("TOPRIGHT", -8, -8)
    card.game = game
    menu.cards[i] = card
  end

  ns.Button(menu, 130, 28, "Settings", function() ns.OpenPage("settings") end):SetPoint("BOTTOMLEFT", 14, 8)

  local help = ns.Text(menu, 12, "RIGHT")
  help:SetPoint("BOTTOMRIGHT", -14, 14)
  help:SetTextColor(0.65, 0.61, 0.52)
  help:SetText("/arcade opens this window.")
end

-- The small volume slider in the title bar.
local function buildVolume(bar, anchor)
  volume = CreateFrame("Frame", nil, bar)
  volume:SetSize(178, 22)
  volume.anchor = anchor
  local label = ns.Text(volume, 11)
  label:SetPoint("LEFT", 0, 0)
  label:SetText("Volume")
  label:SetTextColor(0.65, 0.61, 0.52)
  volume.label = label
  local slide = ns.Slider(volume, 92, 0, 1, 0.05, function() return RainsArcadeDB.volume end,
    function(v) -- moving the slider also turns the sound on
      RainsArcadeDB.volume, RainsArcadeDB.sound = v, true
      showSound()
      useVolume()
    end,
    function() ns.Sound("d_ore1", 3) end) -- so you hear how loud it is now
  slide:SetPoint("LEFT", 48, 0)
end

-- The green text in front of the version number, when there is a newer version. It takes the
-- place of the slider, which moves over and leaves out its name.
local update
local function buildUpdate(bar, version)
  update = CreateFrame("Frame", nil, bar)
  update:SetSize(96, 20)
  update:SetPoint("RIGHT", version, "LEFT", -8, 0)
  local text = ns.Text(update, 11, "RIGHT")
  text:SetPoint("RIGHT")
  text:SetText("Update available")
  text:SetTextColor(0.35, 0.95, 0.35)
  update:EnableMouse(true)
  update:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Version " .. (ns.NewVersion() or "?") .. " is out")
    GameTooltip:AddLine("Get it from CurseForge or the CurseForge app.", 1, 1, 1)
    GameTooltip:Show()
  end)
  update:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
function ns.ShowUpdate()
  if not win then return end
  local new = ns.NewVersion() ~= nil
  update:SetShown(new)
  volume.label:SetShown(not new)
  volume:ClearAllPoints()
  volume:SetPoint("RIGHT", volume.anchor, "LEFT", new and -174 or -84, 0) -- leaves room for the version
end

-- The tab on top of the window that shows how long a raid break still lasts.
-- BigWigs announces breaks to other addons, also those started with DBM.
local BREAK_SOON = 30 -- seconds left when it turns red
local raidBreak -- { ends, total, counted }
local breakTab
local function drawBreak()
  local left = raidBreak and raidBreak.ends - GetTime() or 0
  if left <= 0 then
    raidBreak = nil
    breakTab:Hide()
    win:SetClampRectInsets(0, 0, 0, 0)
    return
  end
  local soon = left <= BREAK_SOON
  local r, g, b = 1, 0.82, 0.35
  if soon then r, g, b = 1, 0.47, 0.41 end
  local whole = math.ceil(left)
  breakTab.text:SetText(("Break %d:%02d"):format(math.floor(whole / 60), whole % 60))
  breakTab.text:SetTextColor(r, g, b)
  breakTab.bar:SetColorTexture(r, g, b)
  breakTab.bar:SetSize(math.max(1, 154 * math.min(1, left / raidBreak.total)), 4)
  if soon then breakTab.edge:SetColorTexture(r, g, b) else breakTab.edge:SetColorTexture(0.45, 0.36, 0.18) end
end
local function showBreak()
  if not breakTab or not raidBreak or not RainsArcadeDB.breakTimer then return end
  breakTab:Show()
  win:SetClampRectInsets(0, 0, 33, 0) -- keeps the tab on the screen too
  drawBreak()
end
function ns.ShowBreakTimer() -- after the setting changed
  if not breakTab then return end
  breakTab:Hide()
  win:SetClampRectInsets(0, 0, 0, 0)
  showBreak()
end
local function buildBreakTab()
  breakTab = CreateFrame("Frame", nil, win)
  breakTab:SetSize(170, 34)
  breakTab:SetPoint("BOTTOM", win, "TOP", 0, -1)
  breakTab.edge = ns.Rect(breakTab, "BACKGROUND", 0.45, 0.36, 0.18)
  breakTab.edge:SetAllPoints()
  local fill = ns.Rect(breakTab, "BORDER", 0.17, 0.14, 0.11)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 0)
  breakTab.text = ns.Text(breakTab, 15, "CENTER")
  breakTab.text:SetPoint("TOP", 0, -5)
  local groove = ns.Rect(breakTab, "ARTWORK", 0.05, 0.04, 0.035)
  groove:SetSize(154, 4)
  groove:SetPoint("BOTTOMLEFT", 8, 5)
  breakTab.bar = ns.Rect(breakTab, "OVERLAY", 1, 0.82, 0.35)
  breakTab.bar:SetPoint("BOTTOMLEFT", 8, 5)
  breakTab:SetScript("OnUpdate", drawBreak)
  breakTab:Hide()
  showBreak()
end
local function listenForBreaks()
  local bigWigs = BigWigsLoader
  if not bigWigs or not bigWigs.RegisterMessage then return end
  bigWigs.RegisterMessage(ns, "BigWigs_StartBreak", function(_, _, seconds)
    seconds = tonumber(seconds)
    if not seconds or seconds <= 0 then return end
    raidBreak = { ends = GetTime() + seconds, total = seconds }
    showBreak()
  end)
  bigWigs.RegisterMessage(ns, "BigWigs_StopBreak", function()
    raidBreak = nil
    if breakTab then drawBreak() end
  end)
end

local function buildWindow()
  win = CreateFrame("Frame", "RainsArcadeWindow", UIParent)
  win:SetSize(ns.WIDTH, ns.HEIGHT)
  win:SetFrameStrata("HIGH")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:SetScale(RainsArcadeDB.scale)
  local p = RainsArcadeDB.pos
  if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else win:SetPoint("CENTER") end
  ns.Rect(win, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local fill = ns.Rect(win, "BORDER", 0.09, 0.08, 0.07, 1)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)

  local bar = CreateFrame("Frame", nil, win)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(28)
  ns.Rect(bar, "ARTWORK", 0.17, 0.14, 0.11):SetAllPoints()
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function() win:StartMoving() end)
  bar:SetScript("OnDragStop", function()
    win:StopMovingOrSizing()
    local a, _, b, x, y = win:GetPoint()
    RainsArcadeDB.pos = { a, b, x, y }
  end)
  titleText = ns.Text(bar, 14, "CENTER")
  titleText:SetPoint("CENTER")
  titleText:SetTextColor(1, 0.82, 0.35)
  backButton = ns.Button(bar, 84, 20, "All games", showMenu)
  backButton:SetPoint("LEFT", 5, 0)
  helpButton = ns.Button(bar, 84, 20, "How to play", function() ns.OpenHelp(current) end)
  helpButton:SetPoint("LEFT", backButton, "RIGHT", 5, 0)
  soundButton = ns.Button(bar, 84, 20, "", function()
    RainsArcadeDB.sound = not RainsArcadeDB.sound
    showSound()
    if RainsArcadeDB.sound then useVolume() else restoreVolume() end
  end)
  local close = ns.Button(bar, 24, 20, "X", function() win:Hide() end)
  close:SetPoint("RIGHT", -5, 0)
  local version = ns.Text(bar, 11, "RIGHT")
  version:SetPoint("RIGHT", close, "LEFT", -8, 0)
  version:SetText(ns.VERSION)
  version:SetTextColor(0.65, 0.61, 0.52)
  buildVolume(bar, close)
  buildUpdate(bar, version)
  ns.ShowUpdate()
  showSound()

  win:SetScript("OnHide", function() if current then current:Pause() end ns.StopLoops(); restoreVolume() end)
  win:SetScript("OnShow", function() useVolume() if current then current:Show() end end)
  UISpecialFrames[#UISpecialFrames + 1] = "RainsArcadeWindow" -- Escape closes it
  win:Hide()
  buildBreakTab()
  ns.CreatePopup(win)
  buildMenu()
  showMenu()
end

function ns.Open()
  if not win then buildWindow() end
  win:Show()
  ns.CheckAchievements()
end
function ns.Close() if win then win:Hide() end end
function ns.Toggle()
  if win and win:IsShown() then ns.Close() else ns.Open() end
end

-- ---------------------------------------------------------------- minimap button
local MINIMAP_ICON = "mm_cabinet"
local miniButton
local function placeMiniButton()
  local a = RainsArcadeDB.minimapAngle
  local r = Minimap:GetWidth() / 2 + 6
  miniButton:ClearAllPoints()
  miniButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
function ns.ShowMinimapButton()
  if not Minimap then return end
  if not miniButton then
    if not RainsArcadeDB.minimap then return end
    local b = CreateFrame("Button", "RainsArcadeMinimapButton", Minimap)
    miniButton = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ns.SHARED .. MINIMAP_ICON .. ".tga")
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("CENTER")
    b.border = b:CreateTexture(nil, "OVERLAY")
    b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.border:SetSize(53, 53)
    b.border:SetPoint("TOPLEFT")
    b:SetScript("OnClick", function() ns.Toggle() end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText("Rain's Arcade")
      GameTooltip:AddLine("Click to open or close. Drag to move.", 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function(self)
      if self:GetParent() ~= Minimap then return end -- another addon has collected the button
      self:SetScript("OnUpdate", function()
        local scale = Minimap:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local cx, cy = Minimap:GetCenter()
        RainsArcadeDB.minimapAngle = math.atan2(y / scale - cy, x / scale - cx)
        placeMiniButton()
      end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    placeMiniButton()
  end
  miniButton:SetShown(RainsArcadeDB.minimap)
end

-- ---------------------------------------------------------------- flights
local flying, counted = false, false
local function checkFlight()
  local now = UnitOnTaxi("player") and true or false
  if now and not counted and win and win:IsShown() and current then
    counted = true -- a flight counts once a game is open
    ns.Bump("flights")
    ns.CheckAchievements()
  end
  if raidBreak and raidBreak.ends > GetTime() and not raidBreak.counted and win and win:IsShown() and current then
    raidBreak.counted = true -- so does a raid break
    ns.Bump("flights")
    ns.Bump("breaks")
    ns.CheckAchievements()
  end
  if now == flying then return end
  counted = false
  flying = now
  if now then
    if RainsArcadeDB.openOnFlight then
      local fresh = not win
      ns.Open()
      if fresh then
        for _, g in ipairs(ns.games) do
          if g.id == RainsArcadeDB.lastGame then openGame(g) end
        end
      end
    end
  elseif RainsArcadeDB.closeOnLanding then
    ns.Close()
  elseif current then
    current:Pause()
    ns.StopLoops()
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("READY_CHECK")
events:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == ADDON then
    -- The addon was called Flight Games until v1.3. If that one is still
    -- installed, take over its saved games and switch it off.
    if not RainsArcadeDB and type(FlightGamesDB) == "table" then
      RainsArcadeDB = {}
      for k, v in pairs(FlightGamesDB) do RainsArcadeDB[k] = v end
      events.imported = true
    end
    if type(FlightGamesDB) == "table" then
      FlightGamesDB.openOnFlight = false
      local disable = C_AddOns and C_AddOns.DisableAddOn or DisableAddOn
      if disable then disable("FlightGames") end
    end
    RainsArcadeDB = RainsArcadeDB or {}
    if RainsArcadeDB.christmas == false and RainsArcadeDB.seasons == nil then RainsArcadeDB.seasons = false end -- its name until v1.0
    for k, v in pairs(DEFAULTS) do
      if RainsArcadeDB[k] == nil then RainsArcadeDB[k] = v end
    end
    restoreVolume()
    ns.UpdateLooks()
    if not RainsArcadeDB.volume then -- start as loud as WoW's sound effects are now
      RainsArcadeDB.volume = math.floor((tonumber(getCVar("Sound_SFXVolume")) or 1) * 20 + 0.5) / 20
    end
    ns.ShowMinimapButton()
    listenForBreaks()
  elseif event == "PLAYER_ENTERING_WORLD" then
    if events.imported then
      events.imported = nil
      print("|cffffd45eRain's Arcade:|r your Flight Games progress has moved here. You can delete the old FlightGames folder.")
    end
    if RainsArcadeDB.kept and not events.told then
      events.told = true
      print("|cffffd45eRain's Arcade:|r this is a fresh start. Your own progress is kept safe, /arcade restore brings it back.")
    end
    if not events.ticker then events.ticker = C_Timer.NewTicker(1, checkFlight) end
  elseif event == "PLAYER_LOGOUT" then
    restoreVolume()
  elseif event == "READY_CHECK" then
    if RainsArcadeDB.closeOnReady and win and win:IsShown() then
      ns.Close()
      print("|cffffd45eRain's Arcade:|r closed for the ready check. Your game is saved.")
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    ns.Close() -- never in the way of a fight
  end
end)

function RainsArcade_OnCompartmentClick() ns.Toggle() end

-- "/arcade fresh" starts with empty progress, for example for screenshots, and keeps
-- the real progress in RainsArcadeDB.kept. "/arcade restore" brings it back.
local SETTINGS = { "openOnFlight", "closeOnLanding", "closeOnReady", "breakTimer", "seasons", "sound", "volume", "scale", "pos", "minimap", "minimapAngle", "newest" }
local function swapProgress(fresh)
  if fresh == (RainsArcadeDB.kept ~= nil) then
    print("|cffffd45eRain's Arcade:|r " .. (fresh and "you already have a fresh start. /arcade restore brings your own progress back."
      or "there is no progress to bring back, you are playing with your own."))
    return
  end
  ns.Close() -- also puts WoW's dialog volume back
  local old = RainsArcadeDB
  RainsArcadeDB = fresh and { kept = old } or old.kept
  for _, key in ipairs(SETTINGS) do RainsArcadeDB[key] = old[key] end
  ReloadUI()
end

function ns.SetScale(scale)
  RainsArcadeDB.scale = scale
  win:SetScale(scale)
end

SLASH_RAINSARCADE1, SLASH_RAINSARCADE2 = "/arcade", "/fgames"
SlashCmdList.RAINSARCADE = function(msg)
  local scale = tonumber((msg or ""):match("^%s*scale%s+([%d%.]+)"))
  if scale then
    ns.Open()
    ns.SetScale(math.min(1.5, math.max(0.5, scale)))
    if currentPage then currentPage:Show() end
  elseif (msg or ""):find("^%s*fresh") then swapProgress(true)
  elseif (msg or ""):find("^%s*restore") then swapProgress(false)
  elseif (msg or ""):find("^%s*ccdev") and ns.CryptDev and ns.VERSION:find("test") then ns.CryptDev() -- Crypt Cards test tools, in test versions only
  else
    ns.Toggle()
  end
end
