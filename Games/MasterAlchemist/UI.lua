-- Master Alchemist: drawing and input.
local _, ns = ...
local A = ns.Alchemist
local ART = "Interface\\AddOns\\RainsArcade\\Media\\Alchemist\\"
local COIN = "Interface\\AddOns\\RainsArcade\\Media\\Siege\\coin.tga"
local VIEW_W = 530
local U = VIEW_W / 1148 -- the workshop is laid out on a picture of 1148 by 1012
local VIEW_H = 1012 * U
local PANEL_X, PANEL_W = 538, 256
local ROWS, ROW_H = 8, 43
local POT_X, POT_Y, LIQUID_Y = 574, 850, 637

local game = {
  id = "masteralchemist", name = "Master Alchemist", icon = ART .. "i_cauldron.blp",
  text = "Stir the cauldron, hire goblins and grow a workshop that brews by itself.",
}

local S
local root, view, hit, tip, tree, pop, foot
local gold, rate, rank
local tiles, rows, amounts, planes = {}, {}, {}, {}
local amount, offset, shown, list = 1, 0, 0, {}
local clock, nextRefresh, nextStamp, sure, hovered = 0, 0, 0, 0, nil
local holding, holdFor, boiling = false, 0, 0
local heardPotion, heardReady -- so a new potion and a ready exam are each heard once
local stocked -- what the workshop was last filled with
local GOLD, GREEN, DIM = { 1, 0.82, 0.35 }, { 0.6, 0.85, 0.5 }, { 0.65, 0.61, 0.52 }

local function save() RainsArcadeDB.alchemist = S end
local now = GetServerTime or time

local UNITS = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
local function num(n)
  if n < 10 and n % 1 > 0.04 then return ("%.1f"):format(n) end
  if n < 1e4 then return ns.Comma(n) end
  local k = 0
  while n >= 1000 and k < #UNITS do n, k = n / 1000, k + 1 end
  local part = n < 100 and 100 or 10
  local text = (n < 100 and "%.2f" or "%.1f"):format(math.floor(n * part + 1e-6) / part)
  return text:gsub("0+$", ""):gsub("%.$", "") .. UNITS[k]
end

-- ---------------------------------------------------------------- the workshop
-- A picture: its size in the big layout and the spot in it that stands on the given place.
local function sprite(plane, layer, file, w, h, ax, ay)
  local t = planes[plane]:CreateTexture(nil, layer)
  t:SetTexture(ART .. file)
  t.wide, t.high, t.ax, t.ay = w, h, ax or 0.5, ay or 0.5
  return t
end
local function put(t, x, y, k, flip)
  k = k or 1
  local ax = flip and 1 - t.ax or t.ax
  t:SetSize(t.wide * k * U, t.high * k * U)
  t:ClearAllPoints()
  t:SetPoint("CENTER", view, "TOPLEFT", (x + (0.5 - ax) * t.wide * k) * U, -(y + (0.5 - t.ay) * t.high * k) * U)
end

local GOBLINS = { { 768, 888, true }, { 300, 908 }, { 846, 910, true }, { 232, 890 }, { 922, 892, true }, { 164, 910 }, { 994, 910, true }, { 96, 892 } }
local IMPS = { { 330, 560 }, { 822, 540 }, { 176, 520 }, { 974, 500 }, { 446, 500 }, { 704, 486 } }
local SMALL = { { 200, 800, 0.23, 0.48, 0.94 }, { 950, 800, 0.63, 0.29, 0.88 } }
local GOLEMS = { { 1070, 862 }, { 78, 862 } }
local HERBS = { 414, 734, 470, 690, 360, 786, 120, 1028, 300, 850 }
local SHELVES = { { 99, 196 }, { 801, 196 }, { 99, 320 }, { 801, 320 } }
local art = {} -- every picture of the workshop
local bubbles, sparks, motes, sold, floats = {}, {}, {}, {}, {}
local spin, push, squash, flash, boom, nextSale, beltStep = 0, 0, 0, 0, 0, 1, 200

local function pool(n, make)
  local list = {}
  for i = 1, n do list[i] = make(i); list[i]:Hide() end
  return list
end
local function buildWorkshop()
  view = CreateFrame("Frame", nil, root)
  view:SetSize(VIEW_W, VIEW_H)
  view:SetPoint("TOPLEFT", 0, -28)
  view:SetClipsChildren(true)
  local base = view:GetFrameLevel()
  for i = 1, 16 do
    planes[i] = CreateFrame("Frame", nil, view)
    planes[i]:SetAllPoints(view)
    planes[i]:SetFrameLevel(base + i)
  end
  local a = art
  a.room = planes[1]:CreateTexture(nil, "BACKGROUND")
  a.room:SetTexture(ART .. "room.blp")
  a.room:SetAllPoints(view)
  a.window = sprite(1, "BORDER", "window.blp", 200, 200)
  put(a.window, 574, 176)
  a.portal = sprite(1, "ARTWORK", "portal.blp", 270, 270)
  put(a.portal, 574, 176, 1.18)
  a.swirl = sprite(1, "OVERLAY", "swirl.blp", 172, 172)
  put(a.swirl, 574, 176)
  a.motes = pool(16, function(i)
    local t = sprite(2, "ARTWORK", "dot.tga", 10, 10)
    if i % 3 == 0 then t:SetVertexColor(1, 0.91, 0.63) else t:SetVertexColor(0.91, 0.75, 1) end
    return t
  end)
  a.jars = pool(24, function(i)
    local t, at = sprite(3, "BORDER", "p0.blp", 60, 86, 0.5, 0.97), SHELVES[(i - 1) % 4 + 1]
    put(t, at[1] + math.floor((i - 1) / 4) * 50, at[2] + 4)
    return t
  end)
  a.herbs = pool(10, function(i)
    local t = sprite(3, "ARTWORK", "herb" .. (i - 1) % 6 .. ".blp", 110, 150, 0.5, 0)
    put(t, HERBS[i], 44)
    return t
  end)
  a.still = sprite(4, "BORDER", "still.blp", 820, 270, 0.5, 158 / 270)
  put(a.still, 574, 470)
  a.sold = pool(3, function() return sprite(4, "ARTWORK", "p0.blp", 60, 86) end)
  a.treant = sprite(4, "ARTWORK", "treant.blp", 300, 370, 0.5, 362 / 370)
  a.treant:SetTexCoord(1, 0, 0, 1)
  put(a.treant, 1046, 708, 0.95)
  a.hourglass = sprite(4, "ARTWORK", "hourglass.blp", 260, 260)
  a.dragon = sprite(5, "ARTWORK", "dragon.blp", 190, 160, 0.5, 146 / 160)
  a.small, a.smallFire, a.smallBubbles = {}, {}, {}
  for i, at in ipairs(SMALL) do
    a.smallFire[i] = sprite(5, "BACKGROUND", "fire.blp", 460, 460)
    put(a.smallFire[i], at[1], at[2], 0.77)
    a.small[i] = sprite(5, "BORDER", "small" .. i - 1 .. ".blp", 330, 390, 0.5, 350 / 390)
    put(a.small[i], at[1], at[2])
    a.smallBubbles[i] = pool(10, function()
      local t = sprite(6, "ARTWORK", "bubble.tga", 64, 64)
      t:SetVertexColor(at[3] * 0.6 + 0.4, at[4] * 0.6 + 0.4, at[5] * 0.6 + 0.4)
      return t
    end)
  end
  a.golems = pool(2, function() return sprite(6, "OVERLAY", "golem.blp", 220, 200, 0.5, 184 / 200) end)
  a.fire = sprite(7, "BACKGROUND", "fire.blp", 460, 460)
  put(a.fire, POT_X, POT_Y)
  a.pot = sprite(7, "BORDER", "pot.blp", 360, 290, 0.5, 262 / 290)
  a.liquid = sprite(7, "ARTWORK", "liquid.tga", 236, 56)
  a.glow = sprite(7, "OVERLAY", "glow.tga", 460, 230)
  -- The spoon stands in the liquid: everything below the surface is cut off.
  a.cut = CreateFrame("Frame", nil, view)
  a.cut:SetFrameLevel(base + 8)
  a.cut:SetClipsChildren(true)
  a.cut:SetPoint("TOPLEFT", (POT_X - 200) * U, -300 * U)
  a.spoon = a.cut:CreateTexture(nil, "ARTWORK")
  a.spoon:SetTexture(ART .. "spoon.blp")
  a.spoon:SetSize(200 * U, 200 * U)
  a.drips = pool(4, function() return sprite(9, "BORDER", "drip.tga", 32, 128, 0.5, 0) end)
  a.bubbles = pool(26, function() return sprite(9, "ARTWORK", "bubble.tga", 64, 64) end)
  a.imps = pool(6, function(i)
    local t = sprite(10, "ARTWORK", i % 2 == 1 and "imp.blp" or "imp2.blp", 160, 160, 0.5, 0.9)
    if i % 2 == 0 then t:SetTexCoord(1, 0, 0, 1) end
    return t
  end)
  a.goblins = pool(8, function(i)
    local at = GOBLINS[i]
    local t = sprite(at[2] > 900 and 12 or 11, "ARTWORK", "goblin.blp", 150, 160, 0.5, 146 / 160)
    if at[3] then t:SetTexCoord(1, 0, 0, 1) end
    return t
  end)
  a.alchemist = sprite(11, "OVERLAY", "alchemist.blp", 240, 300, 0.5, 286 / 300)
  a.phoenix = sprite(13, "BORDER", "phoenix.blp", 230, 190, 125 / 230, 105 / 190)
  a.cat = sprite(13, "ARTWORK", "cat.blp", 170, 150, 0.5, 138 / 150)
  a.belt = sprite(14, "BORDER", "belt.blp", 1148, 64, 0, 0)
  put(a.belt, 0, 922)
  a.onBelt = pool(30, function() return sprite(14, "ARTWORK", "p0.blp", 60, 86, 0.5, 0.97) end)
  a.sparks = pool(16, function()
    local t = sprite(15, "ARTWORK", "dot.tga", 12, 12)
    t:SetVertexColor(1, 0.89, 0.48)
    return t
  end)
  a.flash = ns.Rect(planes[15], "OVERLAY", 1, 0.9, 0.6)
  a.flash:SetAllPoints(view)
  local function shout(size, y)
    local f = ns.Text(planes[16], size, "CENTER")
    f:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    f:SetPoint("CENTER", view, "TOPLEFT", POT_X * U, -y * U)
    return f
  end
  a.boil, a.hint = shout(20, 512), shout(13, 556)
  a.boil:SetTextColor(1, 0.71, 0.6)
  a.boil:SetText("Boiling over!")
  a.hint:SetTextColor(1, 0.89, 0.48)
  a.hint:SetText("Click the cauldron")
  a.floats = pool(16, function()
    local f = ns.Text(planes[16], 16, "CENTER")
    f:SetFont(STANDARD_TEXT_FONT, 16, "OUTLINE")
    f:SetTextColor(1, 0.89, 0.48)
    return f
  end)
end

-- Fills the workshop with what you own.
local function stock()
  local potion = A.Potion(S)
  local key = potion .. ":" .. math.ceil(math.log10(S.run + 1) * 2)
  for _, h in ipairs(A.HELPERS) do key = key .. "," .. A.Own(S, h.id) end
  if key == stocked then return end
  stocked = key
  local a = art
  local function own(id) return A.Own(S, id) end
  local function show(list, n) for i, t in ipairs(list) do t:SetShown(i <= n) end end
  a.window:SetShown(own("portal") == 0)
  a.portal:SetShown(own("portal") > 0)
  a.swirl:SetShown(own("portal") > 0)
  if own("portal") == 0 then show(a.motes, 0); show(a.sold, 0); motes, sold = {}, {} end
  for i, t in ipairs(a.jars) do t:SetTexture(ART .. "p" .. (i - 1) * 3 % potion .. ".blp") end
  show(a.jars, math.min(24, math.ceil(math.log10(S.run + 1) * 2)))
  show(a.herbs, own("herb"))
  a.still:SetShown(own("still") > 0)
  a.treant:SetShown(own("treant") > 0)
  a.hourglass:SetShown(own("hourglass") > 0)
  a.dragon:SetShown(own("dragon") > 0)
  show(a.small, own("cauldron"))
  show(a.smallFire, own("cauldron"))
  for i, l in ipairs(a.smallBubbles) do if own("cauldron") < i then show(l, 0) end end
  show(a.golems, own("golem"))
  show(a.imps, own("imp"))
  show(a.goblins, own("goblin"))
  a.phoenix:SetShown(own("phoenix") > 0)
  a.cat:SetShown(own("cat") > 0)
  a.belt:SetShown(own("bottle") > 0)
  beltStep = math.max(58, 200 - own("bottle") * 8)
  local n = own("bottle") > 0 and math.min(30, math.ceil(1260 / beltStep) + 8) or 0
  show(a.onBelt, n)
  for i = 1, n do a.onBelt[i]:SetTexture(ART .. "p" .. (i - 1) % 8 % potion .. ".blp") end
  local p = A.POTIONS[potion]
  a.liquid:SetVertexColor(p[3], p[4], p[5])
  a.glow:SetVertexColor(p[3], p[4], p[5])
  for _, t in ipairs(a.drips) do t:SetVertexColor(p[3], p[4], p[5]) end
  for _, t in ipairs(a.bubbles) do t:SetVertexColor(p[3] * 0.6 + 0.4, p[4] * 0.6 + 0.4, p[5] * 0.6 + 0.4) end
end

-- Things that live for a moment. Each takes a free picture from its pool.
local function free(pool, live)
  for _, t in ipairs(pool) do if not t.busy then t.busy = true; t:Show(); return t end end
end
local function drop(list, i)
  local o = table.remove(list, i)
  o.t.busy = nil
  o.t:Hide()
end
local function rise(list, dt)
  for i = #list, 1, -1 do
    local b = list[i]
    b.at = b.at + dt
    b.y = b.y - dt * (34 + b.r * 3)
    if b.at > 2.4 then drop(list, i)
    else
      b.t:SetAlpha(1 - b.at / 2.4)
      put(b.t, b.x + math.sin(b.at * 3 + b.r) * 6, b.y, b.r / 27)
    end
  end
end
local function bubble(pool, list, x, y, wide, high, small, big)
  local t = free(pool)
  if t then list[#list + 1] = { t = t, x = x + (math.random() - 0.5) * wide, y = y + (math.random() - 0.5) * high, r = small + math.random() * big, at = 0 } end
end
local function burst()
  for _ = 1, 12 do
    local t = free(art.sparks)
    if t then sparks[#sparks + 1] = { t = t, x = POT_X + (math.random() - 0.5) * 500, y = 640 + math.random() * 200, up = 60 + math.random() * 90, at = 0 } end
  end
end
local function float(text, x, y, size)
  local t = free(art.floats)
  if not t then return end
  t:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
  t:SetText(text)
  floats[#floats + 1] = { t = t, x = x, y = y, at = 0 }
end

local function drawPortal(dt)
  local frame = math.floor(clock * 18) % 32
  frame = 31 - frame
  local col, row = frame % 8, math.floor(frame / 8)
  art.swirl:SetTexCoord(col / 8, (col + 1) / 8, row / 4, (row + 1) / 4)
  if math.random() < dt * 11 then
    local t = free(art.motes)
    if t then motes[#motes + 1] = { t = t, a = math.random() * 6.28, r = 1.45, k = 0.6 + math.random() * 0.5 } end
  end
  for i = #motes, 1, -1 do
    local m = motes[i]
    m.a = m.a - dt * (1.2 + 2 / (m.r + 0.3))
    m.r = m.r - dt * (0.35 + (1.5 - m.r) * 0.5)
    if m.r < 0.06 then drop(motes, i)
    else
      m.t:SetAlpha(math.min(1, (1.46 - m.r) * 4))
      put(m.t, 574 + math.cos(m.a) * m.r * 70, 176 + math.sin(m.a) * m.r * 82, m.k * (0.5 + m.r * 0.5))
    end
  end
  nextSale = nextSale - dt
  if nextSale < 0 then
    nextSale = 1.6 + math.random() * 2.2
    local t = free(art.sold)
    if t then
      t:SetTexture(ART .. "p" .. math.random(0, A.Potion(S) - 1) .. ".blp")
      sold[#sold + 1] = { t = t, side = math.random() < 0.5 and -1 or 1, at = 0 }
    end
  end
  for i = #sold, 1, -1 do
    local o = sold[i]
    o.at = o.at + dt / 1.5
    if o.at >= 1 then drop(sold, i)
    else
      local e = o.at * o.at
      put(o.t, 574 + o.side * (1 - e) * 330, 176 + 64 * (1 - e) - math.sin(o.at * 3.14) * 70 + 20 * (1 - o.at), 0.95 * (1 - e * 0.9))
    end
  end
end

local DRIPS = { { -86, 70 }, { -40, 118 }, { 26, 64 }, { 74, 98 } }
local function drawWorkshop(dt)
  clock = clock + dt
  local a = art
  local function own(id) return A.Own(S, id) end
  if own("portal") > 0 then drawPortal(dt) end
  if own("dragon") > 0 then put(a.dragon, 574, 334 + math.sin(clock * 2) * 2, 0.95) end
  if own("hourglass") > 0 then put(a.hourglass, 96, 560 + math.sin(clock * 1.3) * 9, 0.95) end
  for i = 1, math.min(2, own("cauldron")) do
    local at = SMALL[i]
    a.smallFire[i]:SetAlpha(0.84 + math.sin(clock * 8 + i * 2) * 0.16)
    a.smallBubbles[i].live = a.smallBubbles[i].live or {}
    if math.random() < dt * 4 then bubble(a.smallBubbles[i], a.smallBubbles[i].live, at[1], at[2] - 163, 140, 16, 3, 8) end
    rise(a.smallBubbles[i].live, dt)
  end
  for i = 1, math.min(2, own("golem")) do
    put(a.golems[i], GOLEMS[i][1], GOLEMS[i][2] - math.abs(math.sin(clock * 2 + i)) * 6, 0.95)
  end

  -- the big cauldron
  local shake = boiling > 0 and math.sin(clock * 40) * 4 or 0
  squash = math.max(0, squash - dt * 6)
  push = math.max(0, push - dt * 1.4)
  local top = POT_Y - (POT_Y - LIQUID_Y) * (1 - squash * 0.045)
  a.fire:SetAlpha(0.86 + math.sin(clock * 9) * 0.14)
  a.pot.wide, a.pot.high = 360 * (1 + squash * 0.035), 290 * (1 - squash * 0.045)
  put(a.pot, POT_X + shake, POT_Y)
  a.liquid.wide = 236 * (1 + squash * 0.035)
  put(a.liquid, POT_X + shake, top)
  a.glow:SetAlpha(0.3 + push * 0.15 + (boiling > 0 and 0.2 or 0))
  put(a.glow, POT_X, top)
  local goblins = own("goblin")
  spin = spin + dt * (push * 9 + (goblins > 0 and 1.6 + math.min(4, goblins * 0.05) or 0))
  local lean, dip = math.cos(spin) * 0.3, math.sin(spin) * 13
  a.cut:SetSize(400 * U, (top - 300 + dip + 4) * U)
  a.spoon:ClearAllPoints()
  a.spoon:SetPoint("CENTER", view, "TOPLEFT", (POT_X + shake + math.cos(spin) * 72 + math.sin(lean) * 86) * U, -(top + dip + 34 - math.cos(lean) * 86) * U)
  a.spoon:SetRotation(-lean)
  for i, t in ipairs(a.drips) do
    t:SetShown(boiling > 0)
    if boiling > 0 then
      t.high = DRIPS[i][2] * (0.8 + 0.3 * math.sin(clock * 3 + i * 2)) + 14
      put(t, POT_X + shake + DRIPS[i][1], top + 12)
    end
  end
  if math.random() < dt * (6 + push * 20 + (boiling > 0 and 30 or 0)) then bubble(a.bubbles, bubbles, POT_X, top, 190, 22, 4, 11) end
  rise(bubbles, dt)

  for i = 1, math.min(6, own("imp")) do
    local at = IMPS[i]
    put(a.imps[i], at[1] + math.sin(clock * 1.1 + i * 2) * 14, at[2] + math.sin(clock * 2.3 + i) * 12, 0.85, i % 2 == 0)
  end
  for i = 1, math.min(8, goblins) do
    local at = GOBLINS[i]
    put(a.goblins[i], at[1], at[2] - math.abs(math.sin(clock * 4 + i * 1.3)) * 5, 0.92, at[3])
  end
  put(a.alchemist, 378, 888 - push * 8, 0.9)
  if own("phoenix") > 0 then
    local turn = clock * 0.7
    local left = math.sin(turn) > 0
    a.phoenix:SetTexCoord(left and 1 or 0, left and 0 or 1, 0, 1)
    put(a.phoenix, 574 + math.cos(turn) * 350, 505 + math.sin(turn * 2) * 46, 0.95, left)
  end
  if own("cat") > 0 then put(a.cat, 676, 922, 0.86 + math.sin(clock * 2.2) * 0.008) end
  if own("bottle") > 0 then
    local from = clock * 60 % (beltStep * 8) - beltStep * 8
    for i, t in ipairs(a.onBelt) do
      if t:IsShown() then put(t, from + (i - 1) * beltStep, 930) end
    end
  end

  for i = #sparks, 1, -1 do
    local k = sparks[i]
    k.at, k.y = k.at + dt, k.y - k.up * dt
    if k.at > 1 then drop(sparks, i) else k.t:SetAlpha(1 - k.at); put(k.t, k.x, k.y) end
  end
  for i = #floats, 1, -1 do
    local f = floats[i]
    f.at = f.at + dt
    if f.at > 1.1 then drop(floats, i)
    else
      f.t:SetAlpha(1 - f.at / 1.1)
      f.t:ClearAllPoints()
      f.t:SetPoint("CENTER", view, "TOPLEFT", f.x * U, -(f.y - f.at * 90) * U)
    end
  end
  a.boil:SetShown(boiling > 0)
  a.hint:SetShown(boiling > 0 or S.clicks == 0)
  flash, boom = math.max(0, flash - dt * 2), math.max(0, boom - dt * 0.5)
  a.flash:SetShown(flash > 0 or boom > 0)
  a.flash:SetAlpha(math.min(1, flash * 0.25 + boom))
end

-- ---------------------------------------------------------------- playing
local refresh
local function stir(held)
  if held then S.held = S.held + 1 else S.clicks = S.clicks + 1 end
  S.calm = 0
  push, squash = 1, 1
  local n, big = A.PerStir(S), false
  if boiling > 0 and not held then -- the bonus needs a real click
    n, big = A.BoilWorth(S), true
    if boiling > A.BOIL_STAY - 1 then ns.Bump("alchQuick") end
    boiling, flash, S.boils = 0, 1, S.boils + 1
    burst()
  end
  if big then ns.Sound("a_bonus", 2) else ns.Sound("a_stir", 4) end
  A.Earn(S, n)
  local scale = view:GetEffectiveScale()
  local x, y = GetCursorPosition()
  x, y = (x / scale - view:GetLeft()) / U, (view:GetTop() - y / scale) / U
  float("+" .. num(n), x + (math.random() - 0.5) * 60, y - 50, big and 28 or 16)
  if big then refresh() end
end
local function buy(h)
  local n = amount > 0 and amount or math.max(1, A.Most(S, h))
  if A.Buy(S, h, n) then ns.Sound("a_hire", 3); burst(); refresh(); ns.CheckAchievements() end
end

-- ---------------------------------------------------------------- the panel
-- A box that can light up when you can afford what is in it.
local function card(parent, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.edge = ns.Rect(b, "BACKGROUND", 0.45, 0.36, 0.18)
  b.edge:SetAllPoints()
  b.fill = ns.Rect(b, "BORDER", 0.17, 0.14, 0.11)
  b.fill:SetPoint("TOPLEFT", 1, -1)
  b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  ns.Rect(b, "HIGHLIGHT", 1, 0.82, 0.35, 0.1):SetAllPoints()
  function b:Light(on)
    if self.lit == on then return end
    self.lit = on
    if on then self.edge:SetColorTexture(1, 0.82, 0.35); self.fill:SetColorTexture(0.24, 0.19, 0.095)
    else self.edge:SetColorTexture(0.45, 0.36, 0.18); self.fill:SetColorTexture(0.17, 0.14, 0.11) end
  end
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self) hovered = self; game:Tip() end)
  b:SetScript("OnLeave", function(self) if hovered == self then hovered = nil; tip:Hide() end end)
  return b
end
local function bar(parent, w, h, r, g, b)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  ns.Rect(f, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local groove = ns.Rect(f, "BORDER", 0.06, 0.05, 0.04)
  groove:SetPoint("TOPLEFT", 1, -1)
  groove:SetPoint("BOTTOMRIGHT", -1, 1)
  local full = ns.Rect(f, "ARTWORK", r, g, b)
  full:SetPoint("TOPLEFT", 1, -1)
  function f:Set(part) full:SetSize(math.max(1, (w - 2) * math.max(0, math.min(1, part))), h - 2) end
  return f
end
local function price(parent, size)
  local f = ns.Text(parent, size, "RIGHT")
  f:SetTextColor(unpack(GOLD))
  local coin = ns.Icon(parent, "ARTWORK", COIN, size + 1)
  coin:SetPoint("RIGHT", f, "LEFT", -3, 0)
  return f, coin
end

local function buildPanel()
  gold = ns.Text(root, 16)
  gold:SetPoint("TOPLEFT", 26, -6)
  gold:SetTextColor(unpack(GOLD))
  ns.Icon(root, "ARTWORK", COIN, 18):SetPoint("TOPLEFT", 3, -5)
  rate = ns.Text(root, 12)
  rate:SetPoint("TOPLEFT", 160, -8)
  rate:SetTextColor(unpack(GREEN))
  rank = ns.Text(root, 12, "RIGHT")
  rank:SetPoint("TOPRIGHT", -2, -8)
  rank:SetTextColor(unpack(DIM))

  local panel = CreateFrame("Frame", nil, root)
  panel:SetSize(PANEL_W, VIEW_H)
  panel:SetPoint("TOPLEFT", PANEL_X, -28)
  for i = 1, 4 do
    local b = card(panel, 61, 56, function(self) if self.upgrade and A.Upgrade(S, self.upgrade) then ns.Sound("a_up"); flash = 1; refresh() end end)
    b:SetPoint("TOPLEFT", (i - 1) * 65, 0)
    b.icon = ns.Icon(b, "ARTWORK", nil, 23)
    b.icon:SetPoint("TOP", 0, -4)
    b.name = ns.Text(b, 10, "CENTER")
    b.name:SetPoint("TOP", 0, -29)
    b.price = ns.Text(b, 10, "CENTER")
    b.price:SetPoint("TOP", 0, -41)
    b.price:SetTextColor(unpack(GOLD))
    tiles[i] = b
  end
  panel.none = ns.Text(panel, 12)
  panel.none:SetPoint("TOPLEFT", 8, -12)
  panel.none:SetWidth(240)
  panel.none:SetTextColor(unpack(DIM))
  panel.none:SetText("New upgrades show up here as you earn gold and hire more helpers.")
  tiles.none = panel.none
  local head = ns.Text(panel, 13)
  head:SetPoint("TOPLEFT", 0, -65)
  head:SetText("Helpers")
  head:SetTextColor(unpack(GOLD))
  local right = 0
  for _, item in ipairs({ { 0, "Max", 42 }, { 10, "x10", 38 }, { 1, "x1", 34 } }) do
    local b = ns.Button(panel, item[3], 20, item[2], function() amount = item[1]; refresh() end)
    b:SetPoint("TOPRIGHT", -right, -62)
    right = right + item[3] + 4
    amounts[#amounts + 1] = { button = b, amount = item[1] }
  end

  local box = CreateFrame("Frame", nil, panel)
  box:SetSize(PANEL_W, ROWS * (ROW_H + 4))
  box:SetPoint("TOPLEFT", 0, -88)
  box:EnableMouseWheel(true)
  local function scroll(by)
    offset = math.max(0, math.min(#list - ROWS, offset + by))
    refresh()
  end
  box:SetScript("OnMouseWheel", function(_, way) scroll(-way) end)
  for i = 1, ROWS do
    local b = card(box, PANEL_W, ROW_H, function(self) if self.helper and not self.dark then buy(self.helper) end end)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW_H + 4))
    b.icon = ns.Icon(b, "ARTWORK", nil, 34)
    b.icon:SetPoint("LEFT", 5, 0)
    b.name = ns.Text(b, 12)
    b.earns = ns.Text(b, 10)
    b.earns:SetTextColor(unpack(DIM))
    b.bar = bar(b, 44, 6, 0.6, 0.85, 0.5)
    b.bar:SetPoint("TOPLEFT", 46, -33)
    b.next = ns.Text(b, 10)
    b.next:SetPoint("LEFT", b.bar, "RIGHT", 6, 0)
    b.pill = CreateFrame("Frame", nil, b)
    b.pill:SetSize(56, 14)
    b.pill:SetPoint("TOPRIGHT", -6, -5)
    ns.Rect(b.pill, "ARTWORK", 0.6, 0.85, 0.5):SetAllPoints()
    b.owned = ns.Text(b.pill, 10, "CENTER")
    b.owned:SetPoint("CENTER")
    b.owned:SetTextColor(0.06, 0.1, 0.04)
    b.owned:SetShadowOffset(0, 0)
    b.price, b.coin = price(b, 12)
    rows[i] = b
  end
  -- a thin bar shows where you are when there are more helpers than fit
  local track = CreateFrame("Frame", nil, box)
  track:SetSize(6, ROWS * (ROW_H + 4) - 4)
  track:SetPoint("TOPRIGHT", 0, 0)
  track:EnableMouse(true)
  ns.Rect(track, "BACKGROUND", 0.06, 0.05, 0.04):SetAllPoints()
  track.thumb = ns.Rect(track, "ARTWORK", 0.45, 0.36, 0.18)
  track:SetScript("OnMouseDown", function()
    local _, y = GetCursorPosition()
    local part = (track:GetTop() - y / track:GetEffectiveScale()) / (ROWS * (ROW_H + 4))
    offset = math.max(0, math.min(#list - ROWS, math.floor(part * #list - ROWS / 2 + 0.5)))
    refresh()
  end)
  rows.track = track

  foot = CreateFrame("Frame", nil, root)
  foot:SetSize(794, 68)
  foot:SetPoint("BOTTOMLEFT", 0, 4)
  ns.Rect(foot, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local fill = ns.Rect(foot, "BORDER", 0.17, 0.14, 0.11)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  foot.title = ns.Text(foot, 13)
  foot.title:SetPoint("TOPLEFT", 12, -13)
  foot.title:SetTextColor(unpack(GOLD))
  foot.done = ns.Text(foot, 12, "RIGHT")
  foot.done:SetPoint("TOPRIGHT", foot, "TOPLEFT", 392, -13)
  foot.bar = bar(foot, 380, 14, 1, 0.82, 0.35)
  foot.bar:SetPoint("BOTTOMLEFT", 12, 13)
  foot.exam = card(foot, 196, 40, function(self)
    if not A.CanExam(S) then return end
    if sure <= 0 then sure = 4; refresh(); return end
    sure = 0
    local points = A.Prize(S)
    if A.Exam(S) then
      if points == 4 then ns.Bump("alchTop") end
      ns.Sound("a_exam")
      heardPotion, heardReady = 1, false
      boom, boiling, offset, shown, stocked = 1, 0, 0, 0, nil
      burst()
      refresh()
      game:OpenTree(("You are now %s %s!"):format(A.RANKS[S.rank]:find("^[AE]") and "an" or "a", A.RANKS[S.rank]),
        ("The workshop is gone, but everything earns %dx as much from now on.%s You have %d points to spend:"):format(A.RANK_TIMES, " There are new helpers to find.", S.points))
    end
  end)
  foot.exam:SetPoint("RIGHT", -12, 0)
  foot.exam.label = ns.Text(foot.exam, 12, "CENTER")
  foot.exam.label:SetPoint("CENTER")
  foot.skills = ns.Button(foot, 170, 40, "", function() game:OpenTree() end)
  foot.skills:SetPoint("RIGHT", foot.exam, "LEFT", -8, 0)
end

-- Which helpers are on the list: the ones you know, and one to look forward to.
local function known(h) return A.Own(S, h.id) > 0 or S.run >= h.cost * 0.3 or h.index <= 2 end
local function drawRow(b, h)
  b.helper = h
  b:SetShown(h ~= nil)
  if not h then return end
  local n, locked, dark = A.Own(S, h.id), A.Locked(S, h), not known(h)
  local count = amount > 0 and amount or math.max(1, A.Most(S, h))
  local cost = A.Price(S, h, count)
  b.dark = dark
  b:Light(not dark and not locked and S.gold >= cost)
  b.icon:SetTexture(ART .. "i_" .. h.id .. ".blp")
  if dark then b.icon:SetVertexColor(0, 0, 0, 0.7) else b.icon:SetVertexColor(1, 1, 1, 1) end
  b.name:ClearAllPoints()
  b.name:SetPoint("TOPLEFT", 46, n > 0 and -4 or -8)
  b.name:SetText(dark and "???" or h.name .. (count > 1 and " x" .. count or ""))
  b.earns:ClearAllPoints()
  b.earns:SetPoint("TOPLEFT", 46, n > 0 and -19 or -24)
  b.earns:SetText(dark and "Keep earning" or locked and "Reach " .. A.RANKS[h.rank] or "+" .. num(A.Each(S, h)) .. " per sec")
  b.pill:SetShown(n > 0)
  b.owned:SetText(n .. " owned")
  local k = (S.ups[h.id] or 0) + 1
  local at = A.UP_AT[k]
  b.bar:SetShown(n > 0 and at ~= nil)
  b.next:SetShown(n > 0 and at ~= nil)
  if at then
    b.bar:Set(n / at)
    local ready = n >= at
    b.next:SetText("x" .. A.UP_TIMES[k] .. (ready and " ready" or " at " .. at))
    b.next:SetTextColor(unpack(ready and GOLD or GREEN))
  end
  b.price:ClearAllPoints()
  b.price:SetPoint(n > 0 and "BOTTOMRIGHT" or "RIGHT", -8, n > 0 and 6 or 0)
  b.price:SetText(locked and not dark and "Locked" or num(cost) .. " gold")
  b.price:SetAlpha(b.lit and 1 or 0.7)
  b.coin:SetShown(dark or not locked)
end

function refresh()
  stock()
  local potion, ready = A.Potion(S), A.CanExam(S)
  if heardPotion and potion > heardPotion then ns.Sound("a_potion") end
  if heardReady == false and ready then ns.Sound("a_ready") end
  heardPotion, heardReady = potion, ready
  gold:SetText(num(S.gold) .. " gold")
  rate:SetText("+" .. num(A.PerSecond(S)) .. " per second, +" .. num(A.PerStir(S)) .. " per stir")
  rank:SetText("Rank: " .. A.RANKS[S.rank])

  local upgrades = A.Upgrades(S)
  for i = 1, 4 do
    local b, u = tiles[i], upgrades[i]
    b.upgrade = u
    b:SetShown(u ~= nil)
    if u then
      b.icon:SetTexture(ART .. (u.hold and "alchemist" or u.spoon and "i_spoon" or "i_" .. u.helper.id) .. ".blp")
      b.name:SetText(u.label)
      b.price:SetText(num(u.cost) .. " gold")
      b:Light(S.gold >= u.cost)
    end
  end
  tiles.none:SetShown(#upgrades == 0)
  for _, a in ipairs(amounts) do ns.Gild(a.button, a.amount == amount) end

  list = {}
  for _, h in ipairs(A.HELPERS) do
    list[#list + 1] = h
    if not known(h) then break end
  end
  if #list ~= shown then -- a new one at the bottom: show it
    if #list > shown and shown > 0 then ns.Sound("a_new"); offset = math.max(0, #list - ROWS) end
    offset = math.max(0, math.min(offset, #list - ROWS))
    shown = #list
  end
  local more = #list > ROWS
  for i, b in ipairs(rows) do
    b:SetSize(more and PANEL_W - 10 or PANEL_W, ROW_H)
    drawRow(b, list[offset + i])
  end
  local track = rows.track
  track:SetShown(more)
  if more then
    local full = ROWS * (ROW_H + 4) - 4
    track.thumb:SetSize(6, full * ROWS / #list)
    track.thumb:ClearAllPoints()
    track.thumb:SetPoint("TOP", 0, -full * offset / #list)
  end

  local goal, last = A.Goal(S), A.EXAMS[S.rank] == nil
  foot.title:SetText(last and (S.won and "Legendary potion brewed" or "The legendary potion") or A.RANKS[S.rank] .. " to " .. A.RANKS[S.rank + 1])
  foot.done:SetText(num(math.min(S.run, goal)) .. " / " .. num(goal) .. " gold")
  foot.bar:Set(S.run / goal)
  local can = A.CanExam(S)
  foot.exam:SetShown(not last)
  foot.exam:Light(can)
  foot.exam.label:SetText(not can and "Earn more gold first" or sure > 0 and "Sure? Click to blow it up" or ("Take the exam: %d points"):format(A.Prize(S)))
  foot.exam.label:SetAlpha(can and 1 or 0.6)
  foot.skills:SetShown(S.rank > 0)
  foot.skills.label:SetText(S.points > 0 and ("Skill tree: %d point%s"):format(S.points, S.points == 1 and "" or "s") or "Skill tree")
  local spend = false
  for b, branch in ipairs(A.SKILLS) do for i = 1, #branch do spend = spend or A.CanLearn(S, b, i) end end
  ns.Gild(foot.skills, spend)
  if hovered then game:Tip() end
end

-- ---------------------------------------------------------------- the explanation next to the mouse
local function buildTip()
  tip = CreateFrame("Frame", nil, root)
  tip:SetFrameLevel(view:GetFrameLevel() + 40)
  ns.Rect(tip, "BACKGROUND", 1, 0.82, 0.35):SetAllPoints()
  local fill = ns.Rect(tip, "BORDER", 0.06, 0.05, 0.04)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  tip.title = ns.Text(tip, 13)
  tip.title:SetPoint("TOPLEFT", 10, -9)
  tip.title:SetTextColor(unpack(GOLD))
  tip.text = ns.Text(tip, 12)
  tip.text:SetPoint("TOPLEFT", 10, -28)
  tip.text:SetWidth(210)
  tip:Hide()
end
function game:Tip()
  local b, title, text = hovered, nil, nil
  if not b or not b:IsShown() then tip:Hide(); return end
  if b == foot.exam then
    local goal, prize = A.Goal(S), A.Prize(S)
    title = "The exam"
    if not A.CanExam(S) then
      text = ("It blows up the workshop. You start again, but everything earns %dx as much, and you get skill points."):format(A.RANK_TIMES)
    elseif prize < 4 then
      text = ("You can take it now, or stay until %s gold for 1 more skill point."):format(num(goal * (prize < 3 and 5 or 25)))
    else
      text = "You have earned all 4 skill points. Time for the exam!"
    end
  elseif b.upgrade then
    title, text = b.upgrade.name, b.upgrade.text .. "\nCosts " .. num(b.upgrade.cost) .. " gold."
  elseif b.helper then
    local h = b.helper
    if b.dark then
      title, text = "???", "Keep earning to find out."
    else
      local n, one = A.Own(S, h.id), A.Each(S, h)
      title, text = h.name, h.text .. "\nEach earns " .. num(one) .. " per second."
      if n > 0 then
        local part = one * n / A.PerSecond(S) * 100
        text = text .. ("\nYour %d earn %s per second, %s of everything."):format(n, num(one * n), part < 1 and "less than 1%" or math.floor(part + 0.5) .. "%")
      end
      if A.Locked(S, h) then text = text .. "\nWorks for you once you are " .. A.RANKS[h.rank] .. "." end
      local k = (S.ups[h.id] or 0) + 1
      if A.UP_AT[k] then
        text = text .. (n >= A.UP_AT[k] and ("\nThe x%d upgrade is ready to buy above."):format(A.UP_TIMES[k])
          or ("\nAt %d you can buy a x%d upgrade."):format(A.UP_AT[k], A.UP_TIMES[k]))
      end
    end
  else
    tip:Hide()
    return
  end
  tip.title:SetText(title)
  tip.text:SetText(text)
  local h = 38 + tip.text:GetStringHeight()
  tip:SetSize(230, h)
  tip:ClearAllPoints()
  if b == foot.exam then tip:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", 0, 6)
  else
    local y = math.min(0, b:GetTop() - view:GetTop()) -- level with the row, but never below the workshop
    tip:SetPoint("TOPRIGHT", view, "TOPRIGHT", -4, math.max(y, h - VIEW_H + 4))
  end
  tip:Show()
end

-- ---------------------------------------------------------------- the skill tree
local PICTURES = { { "i_goblin", "i_imp", "coin", "alchemist" }, { "i_spoon", "i_spoon", "i_cauldron", "p3" }, { "i_bottle", "i_golem", "p1", "i_still" } }
local function cover(level)
  local f = CreateFrame("Frame", nil, root)
  f:SetAllPoints(root)
  f:SetFrameLevel(view:GetFrameLevel() + level)
  f:EnableMouse(true)
  f:Hide()
  return f
end
local function buildTree()
  tree = cover(50)
  ns.Rect(tree, "BACKGROUND", 0.09, 0.08, 0.07):SetAllPoints()
  tree.title = ns.Text(tree, 18)
  tree.title:SetPoint("TOPLEFT", 6, -8)
  tree.title:SetTextColor(unpack(GOLD))
  tree.left = ns.Text(tree, 13, "RIGHT")
  tree.left:SetPoint("TOPRIGHT", -6, -12)
  tree.left:SetTextColor(unpack(GREEN))
  tree.text = ns.Text(tree, 12)
  tree.text:SetPoint("TOPLEFT", 6, -34)
  tree.text:SetTextColor(unpack(DIM))
  tree.cards = {}
  for b, branch in ipairs(A.SKILLS) do
    local x = 4 + (b - 1) * 264
    local column = ns.Rect(tree, "BORDER", 0.17, 0.14, 0.11)
    column:SetSize(258, 466)
    column:SetPoint("TOPLEFT", x, -58)
    local name = ns.Text(tree, 14, "CENTER")
    name:SetPoint("TOP", column, "TOP", 0, -10)
    name:SetText(branch.name)
    name:SetTextColor(unpack(GOLD))
    for i, skill in ipairs(branch) do
      local c = ns.Button(tree, 234, 96, nil, function(self)
        if not A.CanLearn(S, b, i) then tree.ask = nil
        elseif tree.ask == self then
          tree.ask = nil
          if A.Learn(S, b, i) then ns.Sound("a_learn") end
          refresh()
        else tree.ask = self end
        game:DrawTree()
      end)
      c:SetPoint("TOPLEFT", x + 12, -90 - (i - 1) * 107)
      local file = PICTURES[b][i]
      c.icon = ns.Icon(c, "ARTWORK", file == "coin" and COIN or ART .. file .. ".blp", file:find("^p") and 30 or 46)
      if file:find("^p") then c.icon:SetSize(32, 46) end
      c.icon:SetPoint("CENTER", c, "LEFT", 34, 0)
      c.name = ns.Text(c, 13)
      c.name:SetPoint("TOPLEFT", 66, -14)
      c.name:SetText(skill[2])
      c.text = ns.Text(c, 11)
      c.text:SetPoint("TOPLEFT", 66, -32)
      c.text:SetWidth(160)
      c.text:SetTextColor(0.75, 0.71, 0.62)
      c.text:SetText(skill[4])
      c.state = ns.Text(c, 11)
      c.state:SetPoint("BOTTOMLEFT", 66, 11)
      if i > 1 then
        c.link = ns.Rect(tree, "ARTWORK", 0.45, 0.36, 0.18)
        c.link:SetSize(4, 11)
        c.link:SetPoint("BOTTOM", c, "TOP")
      end
      c.branch, c.place = b, i
      tree.cards[#tree.cards + 1] = c
    end
  end
  ns.Button(tree, 190, 30, "Back to the workshop", function() tree:Hide() end):SetPoint("BOTTOM", 0, 8)
end
function game:DrawTree()
  tree.left:SetText(("%d point%s to spend"):format(S.points, S.points == 1 and "" or "s"))
  for _, c in ipairs(tree.cards) do
    local branch = A.SKILLS[c.branch]
    local skill, before = branch[c.place], branch[c.place - 1]
    local got, can = A.Has(S, skill[1]), A.CanLearn(S, c.branch, c.place)
    local open = not before or A.Has(S, before[1])
    if got then c.fill:SetColorTexture(0.14, 0.22, 0.11); c.edge:SetColorTexture(0.6, 0.85, 0.5)
    elseif tree.ask == c then c.fill:SetColorTexture(0.48, 0.37, 0.11); c.edge:SetColorTexture(1, 0.82, 0.35)
    elseif can then c.fill:SetColorTexture(0.24, 0.19, 0.095); c.edge:SetColorTexture(1, 0.82, 0.35)
    else c.fill:SetColorTexture(0.09, 0.08, 0.07); c.edge:SetColorTexture(0.45, 0.36, 0.18) end
    c.icon:SetAlpha((got or can) and 1 or 0.55)
    if c.link then if open then c.link:SetColorTexture(0.6, 0.85, 0.5) else c.link:SetColorTexture(0.45, 0.36, 0.18) end end
    c.state:SetTextColor(unpack(got and GREEN or GOLD))
    c.state:SetText(got and "Learned" or tree.ask == c and "Click again to learn it"
      or skill[3] .. (skill[3] == 1 and " point" or " points") .. (open and "" or ", after " .. before[2]))
  end
end
function game:OpenTree(title, text)
  tree.title:SetText(title or "Skill tree")
  tree.text:SetText(text or "You keep your skills forever. Exams and the legendary potion give new points.")
  tree.ask = nil
  self:DrawTree()
  tree:Show()
end

-- ---------------------------------------------------------------- a message you have to close
local function buildPop()
  pop = cover(60)
  ns.Rect(pop, "BACKGROUND", 0, 0, 0, 0.6):SetAllPoints()
  local box = CreateFrame("Frame", nil, pop)
  box:SetSize(340, 150)
  box:SetPoint("CENTER", view)
  ns.Rect(box, "BACKGROUND", 1, 0.82, 0.35):SetAllPoints()
  local fill = ns.Rect(box, "BORDER", 0.17, 0.14, 0.11)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  pop.title = ns.Text(box, 17, "CENTER")
  pop.title:SetPoint("TOP", 0, -16)
  pop.title:SetTextColor(unpack(GOLD))
  pop.text = ns.Text(box, 13, "CENTER")
  pop.text:SetPoint("TOP", 0, -44)
  pop.text:SetWidth(300)
  ns.Button(box, 150, 28, "Back to work", function() pop:Hide() end):SetPoint("BOTTOM", 0, 14)
end
local function tell(title, text)
  pop.title:SetText(title)
  pop.text:SetText(text)
  pop:Show()
end

-- ---------------------------------------------------------------- time
local function onUpdate(_, dt)
  if A.Tick(S, math.min(dt, 60)) then -- a loading screen counts too
    ns.Sound("a_win")
    burst()
    tell("You did it!", "You brewed the legendary potion and get 4 skill points for it. You can keep playing for as long as you like.")
  end
  ns.Loop("room", "a_room")
  dt = math.min(dt, 1)
  S.calm = S.calm + dt
  if boiling > 0 then boiling = boiling - dt
  elseif S.run > 60 then
    S.boil = S.boil - dt
    if S.boil <= 0 then boiling, S.boil = A.BOIL_STAY, A.BoilWait(S); ns.Sound("a_boil") end
  end
  if holding then
    if not IsMouseButtonDown("LeftButton") then holding = false
    elseif S.hold and hit:IsMouseOver() then
      holdFor = holdFor + dt
      if holdFor >= A.HOLD_EVERY then holdFor = math.min(holdFor - A.HOLD_EVERY, A.HOLD_EVERY); stir(true) end
    end
  end
  if sure > 0 then sure = sure - dt end
  nextStamp = nextStamp - dt
  if nextStamp <= 0 then nextStamp, S.seen = 1, now(); ns.CheckAchievements() end
  nextRefresh = nextRefresh - dt
  if nextRefresh <= 0 then nextRefresh = 0.15; refresh() end
  if not tree:IsShown() then drawWorkshop(math.min(dt, 0.1)) end
end

function game:Create(frame)
  root = frame
  S = A.Load(RainsArcadeDB.alchemist) or A.New()
  save()
  buildWorkshop()
  hit = CreateFrame("Frame", nil, view)
  hit:SetFrameLevel(view:GetFrameLevel() + 20)
  hit:SetSize(340 * U, 330 * U)
  hit:SetPoint("TOPLEFT", (POT_X - 170) * U, -560 * U)
  hit:EnableMouse(true)
  hit:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    holding, holdFor = true, -0.15
    stir()
  end)
  buildPanel()
  buildTip()
  buildTree()
  buildPop()
  root:SetScript("OnUpdate", onUpdate)
end
function game:Show()
  -- the looks from the point shop
  art.room:SetTexture(ART .. "room" .. ns.Look("room").file .. ".blp")
  local pot = ns.Look("pot").file .. ".blp"
  art.pot:SetTexture(ART .. "pot" .. pot)
  for i, t in ipairs(art.small) do t:SetTexture(ART .. "small" .. i - 1 .. pot) end
  art.alchemist:SetTexture(ART .. "alchemist" .. ns.Look("robe").file .. ".blp")
  local season = ns.Season()
  art.window:SetTexture(ART .. "window" .. (season and "_" .. season or "") .. ".blp")
  holding, boiling, stocked = false, 0, nil
  heardPotion, heardReady, shown = nil, nil, 0
  -- what happened while the window was closed
  local away = S.seen and math.max(0, now() - S.seen) or 0
  if away > 1 and A.PerSecond(S) > 0 then
    local earned, full = A.Away(S, away)
    if full then ns.Bump("alchFull"); ns.CheckAchievements() end
    if away > 60 then
      ns.Sound("a_back")
      tell("Welcome back", "Your helpers earned " .. num(earned) .. " gold while you were away." .. (full and " The gold chest was full." or ""))
    end
  end
  S.seen = now()
  refresh()
  drawWorkshop(0)
end
function game:Pause() -- the window closes: from now on the helpers work at half speed
  holding = false
  if S then S.seen = now() end
end
function game:Status()
  local s = A.Load(RainsArcadeDB.alchemist)
  if not s or s.total == 0 then return "Not played yet" end
  if s.won then return "You brewed the legendary potion!" end
  return ("%s, %s gold."):format(A.RANKS[s.rank], num(s.gold))
end

game.help = {
  about = "Start with one cauldron and a spoon. Hire goblins and stranger helpers, and watch the workshop fill up and brew by itself.",
  { ART .. "i_spoon.blp", "Stir", "Click the big cauldron. Every stir gives gold. Later you can buy an upgrade to keep stirring while you hold the button." },
  { ART .. "i_goblin.blp", "Hire helpers", "Helpers earn gold every second. Each one you buy makes the next of its kind a bit more expensive. Use x10 or Max to buy many at once." },
  { ART .. "i_bottle.blp", "Upgrades", "Own 10, 25, 50, 100 and 150 of a helper to unlock upgrades that make all of them 2 to 6 times as strong. They show up above the list." },
  { ART .. "i_cauldron.blp", "Boiling over", "Now and then the cauldron boils over. Click it in time for a big bonus. Nothing bad happens if you miss it." },
  { ART .. "p3.blp", "New potions", "The more you earn, the better the potions you brew. Each new one raises everything you earn and changes the colour in the pot." },
  { ART .. "i_golem.blp", "While you are away", "With the window closed your helpers work at half speed, for 20 minutes at most. With the window open they never stop." },
  { ART .. "alchemist.blp", "The exam", "It blows up the workshop and you start again, but everything earns 3 times as much. You also get points for the skill tree and find new helpers." },
  { ART .. "i_hourglass.blp", "Win", "Pass four exams to become a Master, then earn enough gold to brew the legendary potion." },
}

ns.RegisterGame(game)
