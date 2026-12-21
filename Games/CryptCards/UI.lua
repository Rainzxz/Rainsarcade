-- Crypt Cards: drawing and input. The rules are in Engine.lua.
local _, ns = ...
local C = ns.Crypt
local ART = "Interface\\AddOns\\RainsArcade\\Media\\Crypt\\"
local W, SCENE_H, PANEL_H = 794, 345, 198
local SCENE_Y, PANEL_Y = 28, 376 -- from the top of the game

local game = {
  id = "cryptcards", name = "Crypt Cards", icon = ART .. "a_party.blp",
  text = "Fight through a crypt with a deck of cards. Four heroes, 12 rooms, one way out.",
}

local S -- the run, from the engine
local root, info, scene, panel, over, tip, msg, banner, fly, aim
local busy, steps, stepAt = false, nil, 0 -- the monsters' turn, one step at a time
local sel -- the hand card that waits for a target
local clock, later = 0, {}
local BACK = "flame" -- the card back: skull, door, flame or swords
local GOLD, DIM = { 1, 0.82, 0.35 }, { 0.79, 0.74, 0.62 }

local function save()
  RainsArcadeDB.crypt = RainsArcadeDB.crypt or {}
  RainsArcadeDB.crypt.run = S
end
local function best()
  RainsArcadeDB.crypt = RainsArcadeDB.crypt or {}
  local b = RainsArcadeDB.crypt.best or { room = 0, wins = 0 }
  RainsArcadeDB.crypt.best = b
  return b
end
local function after(seconds, f) later[#later + 1] = { clock + seconds, f } end
local VERSIONS = { attack = 3, block = 3, skill = 3, hurt = 3, kill = 2, blood = 2, plop = 4 }
local function snd(name, delay)
  if delay then after(delay, function() ns.Sound("cc_" .. name, VERSIONS[name]) end)
  else ns.Sound("cc_" .. name, VERSIONS[name]) end
end

-- ---------------------------------------------------------------- pictures
-- A picture from Media\Crypt, showing only the used part of its file.
local function pic(t, name)
  t:SetTexture(ART .. name .. ".blp")
  local a = ns.CryptArt[name]
  if a then t:SetTexCoord(0, a[1], 0, a[2]) else t:SetTexCoord(0, 1, 0, 1) end
end
local function tex(parent, layer, name, w, h)
  local t = parent:CreateTexture(nil, layer)
  if name then pic(t, name) end
  if w then t:SetSize(w, h) end
  return t
end
local function glow(parent, layer, name)
  local t = tex(parent, layer or "OVERLAY", name or "fx_glow")
  t:SetBlendMode("ADD")
  return t
end
-- How tall a picture is for its width, from its full size.
local function ratio(name) local a = ns.CryptArt[name] return a and a[4] / a[3] or 1 end
local function at(t, rel, x, y, point) -- place by the top left of rel, y downwards
  t:ClearAllPoints()
  t:SetPoint(point or "CENTER", rel, "TOPLEFT", x, -y)
end
local function color(t, c) t:SetTextColor(c[1], c[2], c[3]) end
local function rgb(hex) return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 end

-- A box with a border, like the buttons.
local function box(parent, edge, fill, a)
  local f = CreateFrame("Frame", nil, parent)
  f.edge = ns.Rect(f, "BACKGROUND", edge[1], edge[2], edge[3], a or 1)
  f.edge:SetAllPoints()
  f.fill = ns.Rect(f, "BORDER", fill[1], fill[2], fill[3], a or 1)
  f.fill:SetPoint("TOPLEFT", 1, -1)
  f.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  return f
end
local function button(parent, w, h, label, onClick, gold)
  local b = ns.Button(parent, w, h, label, onClick)
  if gold then ns.Gild(b, true) end
  return b
end

-- ---------------------------------------------------------------- tooltips
local function showTip(owner)
  local text = owner.tip
  if type(text) == "function" then text = text() end
  if not text then return end
  tip.text:SetWidth(240)
  tip.text:SetText(text)
  local w = math.min(240, tip.text:GetStringWidth() + 4)
  tip.text:SetWidth(w)
  tip:SetSize(w + 16, tip.text:GetStringHeight() + 14)
  -- Into the root's own units: some cards are shown smaller or larger (SetScale), which changes theirs.
  local k = owner:GetEffectiveScale() / root:GetEffectiveScale()
  local left, top, right, bottom = owner:GetLeft() * k, owner:GetTop() * k, owner:GetRight() * k, owner:GetBottom() * k
  local rl, rt = root:GetLeft(), root:GetTop()
  local tw, th = tip:GetWidth(), tip:GetHeight()
  local x = (left + right) / 2 - rl - tw / 2 -- centred over the thing you point at
  local y = rt - top - th - 4                -- just above it
  if y < 2 then y = rt - bottom + 4 end      -- no room above: just below it
  x = math.max(2, math.min(W - tw - 2, x))
  tip:ClearAllPoints()
  tip:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y)
  tip:Show()
end
local function hideTip() tip:Hide() end
local function tipOn(f, text)
  f.tip = text
  if f.tipped then return end
  f.tipped = true
  f:EnableMouse(true)
  f:SetScript("OnEnter", showTip)
  f:SetScript("OnLeave", hideTip)
end
local function head(title, text) return "|cffffd25a" .. title .. "|r\n" .. text end

-- ---------------------------------------------------------------- cards
local KIND = { red = "card_red", blue = "card_blue", green = "card_green", curse = "card_curse" }
local function newCard(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(104, 150)
  b.bg = tex(b, "BACKGROUND", nil, 104, 150)
  b.bg:SetPoint("TOPLEFT")
  b.art = tex(b, "BORDER", nil, 92, 57)
  b.art:SetPoint("TOPLEFT", 6, -20)
  b.name = ns.Text(b, 11, "CENTER")
  b.name:SetPoint("TOP", 7, -5)
  b.name:SetWidth(86)
  b.text = ns.Text(b, 10, "CENTER")
  b.text:SetPoint("CENTER", b, "TOPLEFT", 52, -112)
  b.text:SetWidth(90)
  b.text:SetTextColor(0.17, 0.11, 0.06)
  b.text:SetShadowOffset(0, 0)
  b.orb = tex(b, "ARTWORK", "ui_mana", 24, 24)
  b.orb:SetPoint("CENTER", b, "TOPLEFT", 4, -4)
  b.cost = ns.Text(b, 13, "CENTER")
  b.cost:SetPoint("CENTER", b.orb, "CENTER", 0, 0)
  b.shine = ns.Rect(b, "OVERLAY", 1, 0.82, 0.35, 0.2)
  b.shine:SetAllPoints()
  b.shine:Hide()
  return b
end
-- c: a card { id, up }. opts: dim, sel
local function fillCard(b, c, opts)
  opts = opts or {}
  local d = C.CARDS[c.id]
  pic(b.bg, KIND[d.kind])
  b.bg:SetTexCoord(0, 1, 0, 185 / 256) -- the card is drawn 128 by 185 on its 128 by 256 file
  local a = ns.CryptArt["c_" .. d.art]
  b.art:SetTexture(ART .. "c_" .. d.art .. ".blp")
  b.art:SetTexCoord(0, a[1], 0.02, a[2] * 0.98)
  b.name:SetText(d.name .. (c.up and "+" or ""))
  if c.up then b.name:SetTextColor(0.72, 1, 0.6) else b.name:SetTextColor(1, 0.97, 0.9) end
  b.text:SetText(C.Text(c))
  local k
  if d.cost >= 0 then k = (S and S.f) and C.Cost(c) or ((c.up and (c.id == "wind" or c.id == "fan")) and 0 or d.cost) end
  if c.id == "omen" then k = 1 end -- a Bad omen can be burned for 1 mana
  b.orb:SetShown(k ~= nil)
  b.cost:SetShown(k ~= nil)
  if k then
    b.cost:SetText(k)
    pic(b.orb, (k == 0 and d.cost > 0) and "ui_free" or "ui_mana")
  end
  b.shine:SetShown(opts.sel or false)
  b:SetAlpha(opts.dim and 0.55 or 1)
  b:Show()
end
local function hideFrom(list, n) for i = n + 1, #list do list[i]:Hide() end end

-- ---------------------------------------------------------------- the scene: background and its effects
local bg, fxLayer, heroBox, units = nil, nil, nil, {}
local zone
local bgFX = { flames = {}, cracks = {}, embers = {}, drops = {}, rings = {}, souls = {} }
local CRACKS = { { { 100, 0 }, { 120, 60 }, { 105, 130 }, { 130, 210 } }, { { 650, 20 }, { 635, 100 }, { 665, 180 } }, { { 350, 15 }, { 380, 70 } } }
local FLAMES = { catacombs = { { 280, 132, 2.1, 1 }, { 515, 132, 2.1, 3 } }, throne = { { 280, 190, 2.4, 1 }, { 515, 190, 2.4, 2 } } }

local spare = {} -- textures to reuse, by picture
local function take(name)
  local list = spare[name]
  local t = list and table.remove(list)
  if not t then
    t = fxLayer:CreateTexture(nil, "ARTWORK")
    pic(t, name)
    t:SetBlendMode("ADD")
    t.pic = name
  end
  t:SetAlpha(1)
  t:SetVertexColor(1, 1, 1)
  t:Show()
  return t
end
local function give(t)
  t:Hide()
  spare[t.pic] = spare[t.pic] or {}
  table.insert(spare[t.pic], t)
end

local function torch(t, g, u, v, s, seed)
  local T = clock
  local f = 1 + 0.16 * math.sin(T * 13 + seed) + 0.1 * math.sin(T * 7.1 + seed * 2)
  local h, w = 18 * s * f, 6.5 * s * (1 - 0.08 * math.sin(T * 11 + seed))
  t:SetSize(w * 2.6, h * 1.08)
  at(t, scene, u + math.sin(T * 5 + seed) * s * 0.8, v, "BOTTOM")
  g:SetSize(h * 3.2, h * 3.2)
  at(g, scene, u, v - h * 0.4)
  g:SetAlpha(0.28 + 0.08 * math.sin(T * 9 + seed))
end

local function setZone(z)
  if z == zone then return end
  zone = z
  for _, k in ipairs({ "flames", "embers", "drops", "rings", "souls" }) do
    for _, p in ipairs(bgFX[k]) do give(p.t); if p.g then give(p.g) end end
    bgFX[k] = {}
  end
  for _, l in ipairs(bgFX.cracks) do l:Hide() end
  if not z then return end
  pic(bg, "bg_" .. z)
  for _, f in ipairs(FLAMES[z] or {}) do
    local g = take("fx_glow")
    g:SetVertexColor(1, 0.55, 0.15)
    bgFX.flames[#bgFX.flames + 1] = { t = take("fx_flame"), g = g, f = f }
  end
  if z == "lair" then
    if #bgFX.cracks == 0 then
      for n, c in ipairs(CRACKS) do
        for j = 1, #c - 1 do
          for _, look in ipairs({ { 14, 1, 0.35, 0.08, 0.12 }, { 6, 1, 0.55, 0.16, 0.35 }, { 2.5, 1, 0.86, 0.47, 0.9 } }) do
            local l = fxLayer:CreateLine(nil, "ARTWORK")
            l:SetThickness(look[1])
            l:SetColorTexture(look[2], look[3], look[4], 1)
            l:SetBlendMode("ADD")
            l:SetStartPoint("TOPLEFT", scene, c[j][1], -c[j][2])
            l:SetEndPoint("TOPLEFT", scene, c[j + 1][1], -c[j + 1][2])
            l.al, l.crack = look[5], n
            bgFX.cracks[#bgFX.cracks + 1] = l
          end
        end
      end
    end
    for _, l in ipairs(bgFX.cracks) do l:Show() end
  end
local PULSE = {
    deep = { { 80, 228, 80, 0.45, 0.8, 1, 0 }, { 710, 228, 86, 0.7, 0.45, 1, 1.3 }, { 225, 240, 54, 0.45, 0.8, 1, 2.1 }, { 570, 240, 56, 0.7, 0.45, 1, 0.7 }, { 407, 200, 90, 0.45, 0.85, 1, 1.7 } },
    fungal = { { 75, 210, 90, 0.35, 1, 0.88, 0 }, { 720, 205, 100, 1, 0.45, 0.9, 1.4 }, { 210, 235, 56, 1, 0.45, 0.9, 2.2 }, { 580, 232, 60, 0.35, 1, 0.88, 0.8 }, { 320, 140, 34, 0.35, 1, 0.88, 1.9 }, { 490, 120, 32, 1, 0.45, 0.9, 2.7 } },
    frozen = { { 150, 200, 80, 0.6, 0.88, 1, 0 }, { 397, 200, 86, 0.6, 0.88, 1, 1.2 }, { 644, 200, 80, 0.6, 0.88, 1, 2.4 } },
    library = { { 397, 290, 170, 0.35, 1, 0.6, 0 }, { 397, 160, 110, 0.35, 1, 0.6, 1.5 } },
  }
  if PULSE[z] then -- glowing crystals, mushrooms, ice and runes that breathe slowly
    for _, c in ipairs(PULSE[z]) do
      local t = take("fx_glow")
      t:SetVertexColor(c[4], c[5], c[6])
      t:SetSize(c[3] * 2, c[3] * 2)
      at(t, scene, c[1], c[2])
      bgFX.flames[#bgFX.flames + 1] = { t = t, pulse = c[7] }
    end
  end
  if z == "haunt" then -- the pool that the souls rise from
    local t = take("fx_glow")
    t:SetVertexColor(0.55, 1, 0.88)
    t:SetSize(250, 64)
    at(t, scene, 397, 250)
    bgFX.flames[#bgFX.flames + 1] = { t = t }
  end
end

local function drawBackground(dt)
  local T = clock
  for _, f in ipairs(bgFX.flames) do
    if f.f then torch(f.t, f.g, f.f[1], f.f[2], f.f[3], f.f[4])
    elseif f.pulse then f.t:SetAlpha(0.32 + 0.16 * math.sin(T * 1.1 + f.pulse * 2))
    else f.t:SetAlpha(0.3 + 0.12 * math.sin(T * 1.3)) end
  end
  if zone == "lair" then
    for _, l in ipairs(bgFX.cracks) do l:SetAlpha(l.al * (0.45 + 0.35 * math.sin(T * 1.6 + l.crack * 2))) end
    local function ember(u, v)
      local t = take("fx_dot")
      t:SetVertexColor(1, 0.6 + math.random() * 0.25, 0.25)
      t:SetSize(5, 5)
      bgFX.embers[#bgFX.embers + 1] = { t = t, u = u, v = v, vy = -(15 + math.random() * 25), a = 1 }
    end
    if math.random() < dt * 9 then local c = CRACKS[math.random(3)]; local p = c[math.random(#c)]; ember(p[1] + math.random() * 10 - 5, p[2]) end
    if math.random() < dt * 6 then ember(math.random() * W, 330) end
    for i = #bgFX.embers, 1, -1 do
      local e = bgFX.embers[i]
      e.v, e.a = e.v + e.vy * dt, e.a - dt * 0.45
      e.u = e.u + math.sin(T * 3 + e.v * 0.05) * 8 * dt
      if e.a <= 0 then give(e.t); table.remove(bgFX.embers, i)
      else at(e.t, scene, e.u, e.v); e.t:SetAlpha(e.a) end
    end
  elseif zone == "flooded" then
    if math.random() < dt * 1.6 then
      local t = take("fx_dot")
      t:SetVertexColor(0.75, 0.95, 0.92)
      t:SetSize(4, 9)
      bgFX.drops[#bgFX.drops + 1] = { t = t, u = 30 + math.random() * 734, v = 0, vy = 0, to = 258 + math.random() * 80 }
    end
    for i = #bgFX.drops, 1, -1 do
      local d = bgFX.drops[i]
      d.vy = d.vy + 520 * dt
      d.v = d.v + d.vy * dt
      if d.v >= d.to then
        give(d.t)
        table.remove(bgFX.drops, i)
        local r = take("fx_ring")
        r:SetVertexColor(0.75, 0.95, 0.92)
        bgFX.rings[#bgFX.rings + 1] = { t = r, u = d.u, v = d.to, age = 0 }
        snd("plop")
      else at(d.t, scene, d.u, d.v) end
    end
    for i = #bgFX.rings, 1, -1 do
      local r = bgFX.rings[i]
      r.age = r.age + dt
      local k = r.age / 1.1
      if k >= 1 then give(r.t); table.remove(bgFX.rings, i)
      else r.t:SetSize(8 + k * 52, 3 + k * 14); at(r.t, scene, r.u, r.v); r.t:SetAlpha(0.7 * (1 - k)) end
    end
  elseif zone == "deep" or zone == "fungal" or zone == "frozen" or zone == "library" then
    -- deep: motes rise out of the rift. fungal: spores float up. frozen: snow falls. library: candle sparks drift up.
    if math.random() < dt * (zone == "frozen" and 6 or 2.2) then
      local t = take("fx_dot")
      local e = { t = t, a = 0.9, s = 3 + math.random() * 3 }
      if zone == "deep" then
        if math.random() < 0.5 then t:SetVertexColor(0.55, 0.85, 1) else t:SetVertexColor(0.75, 0.5, 1) end
        e.u, e.v, e.vy = 395 + (math.random() - 0.5) * 50, 258, -(10 + math.random() * 16)
      elseif zone == "fungal" then
        if math.random() < 0.5 then t:SetVertexColor(0.5, 1, 0.9) else t:SetVertexColor(1, 0.55, 0.95) end
        local m = ({ 75, 720, 210, 580 })[math.random(4)]
        e.u, e.v, e.vy = m + (math.random() - 0.5) * 40, 230, -(6 + math.random() * 10)
      elseif zone == "frozen" then
        t:SetVertexColor(0.9, 0.97, 1)
        e.u, e.v, e.vy, e.s = math.random() * W, 0, 14 + math.random() * 18, 2 + math.random() * 2.5
      else
        t:SetVertexColor(1, 0.85, 0.5)
        e.u, e.v, e.vy, e.s = 110 + math.random() * 575, 60 + math.random() * 110, -(5 + math.random() * 8), 2 + math.random() * 2
      end
      bgFX.embers[#bgFX.embers + 1] = e
    end
    for i = #bgFX.embers, 1, -1 do
      local e = bgFX.embers[i]
      e.v, e.a = e.v + e.vy * dt, e.a - dt * 0.09
      e.u = e.u + math.sin(T * 0.9 + e.v * 0.04) * 6 * dt
      if e.a <= 0 or e.v < 0 or e.v > 300 then give(e.t); table.remove(bgFX.embers, i)
      else e.t:SetSize(e.s, e.s); at(e.t, scene, e.u, e.v); e.t:SetAlpha(e.a) end
    end
  elseif zone == "haunt" then
    if math.random() < dt * 0.9 then
      bgFX.souls[#bgFX.souls + 1] = { t = take("fx_soul"), u = 397 + (math.random() - 0.5) * 190, v = 250, vy = -(14 + math.random() * 10), age = 0, s = 0.8 + math.random() * 0.5, seed = math.random() * 9 }
    end
    for i = #bgFX.souls, 1, -1 do
      local e = bgFX.souls[i]
      e.age = e.age + dt
      e.v = e.v + e.vy * dt
      local life = e.age / 9
      if life >= 1 then give(e.t); table.remove(bgFX.souls, i)
      else
        e.t:SetSize(30 * e.s, 30 * e.s)
        at(e.t, scene, e.u + math.sin(T * 1.4 + e.seed) * 10 * math.min(1, e.age / 2), e.v)
        e.t:SetAlpha(0.55 * math.min(1, e.age * 1.2) * (1 - life))
      end
    end
  end
end

-- ---------------------------------------------------------------- the hero and the effects of the weapon looks
local Q = 174 / 300 -- hero pictures are drawn 300 wide and shown 174 wide
local hero = { fx = {} }
-- A point of the hero's drawing (feet at 0,0, up is minus) in the hero box, from its bottom left.
-- Where the hero stands this frame (set by placeHero): the effects on the weapon and the hero move with the attack lunge and the breathing.
local pose = { dx = 0, dy = 0, sx = 1, sy = 1, sway = 0 }
local function P(u, v) return Q * (150 + 1.1 * u * pose.sx) + pose.dx, Q * (20 - 1.1 * v) * pose.sy + pose.dy end
-- The same place on the floor, still (for things that grow from the ground).
local function PG(u, v) return Q * (150 + 1.1 * u), Q * (20 - 1.1 * v) end
local function T(f, u, v) local c, s = math.cos(f[3]), math.sin(f[3]) return f[1] + f[4] * (u * c - v * s), f[2] + f[4] * (u * s + v * c) end
local function WP(f, u, v) return P(T(f, u, v)) end
local G = {
  knight = { w = { { f = { 62, -66, 0.7, 1.1 }, v0 = -4, v1 = -92, e = 9 } }, gap = { { f = { 62, -66, 0.7, 1.1 }, v0 = -18, v1 = -80 } } --[[ the lightning starts above the rope wrap ]], rib = { { f = { 62, -66, 0.7, 1.1 }, v0 = 2, v1 = -92, r = 13 } } },
  gfk = { w = { { f = { 63, -66, 0.7, 1.15 }, v0 = -8, v1 = -102, e = 11 } } },
  rogue = { w = { { f = { 49, -58, 0.9, 1 }, v0 = -4, v1 = -46, e = 5.5 }, { f = { -45, -58, -0.9, 1 }, v0 = -4, v1 = -46, e = 5.5 } },
    gap = { { f = { 49, -58, 0.9, 1 }, v0 = -4, v1 = -38 }, { f = { -45, -58, -0.9, 1 }, v0 = -4, v1 = -38 } } },
  mage = { w = { { f = { 58, -132, 0, 1 }, v0 = 0, v1 = -56, e = 6 } }, gap = { { f = { 58, -132, 0, 1 }, v0 = -4, v1 = -44 } },
    rib = { { f = { 58, -56, 0, 1 }, v0 = 0, v1 = -96, r = 10 } }, top = { fire = { 58, -150 }, gf = { 58, -156 } } },
  berserker = { w = { { f = { 30, -50, 0.7, 1 } } }, edge = { { 28, -118 }, { 44, -112 }, { 54, -98 }, { 56, -82 }, { 52, -64 }, { 40, -48 } }, axe = { 30, -50, 0.7, 1 },
    rib = { { f = { 30, -50, 0.7, 1 }, u = 22, v0 = -46, v1 = -120, r = 26 } } },
}
-- The Crystal abyss weapons (geode mace, shard daggers, wyrm-horn staff, crystal greataxe): where the glow and the glint run
local CRY_AX = {
  knight = { { f = { 37, -35, 0.6, 1 }, v0 = -30, v1 = -84, u = 0, r = 16 } },
  rogue = { { f = { 40, -50, 0.9, 1 }, v0 = -4, v1 = -60, u = 0, r = 8 }, { f = { -36, -50, -0.9, 1 }, v0 = -4, v1 = -60, u = 0, r = 8 } },
  mage = { { f = { 58, -136, 0, 1 }, v0 = 0, v1 = -52, u = 0, r = 14 } },
  berserker = { { f = { 30, -50, 0.7, 1 }, v0 = -52, v1 = -124, u = 26, r = 30 } },
}
local COL = { storm = "c89aff", fire = "ff8c32", water = "6ed2ff", earth = "9ae84a", gf = "5affe8", cry = "b48cff" }
local IDLE_HERO = { knight = { 3, 0.012, 0.03 }, rogue = { 2.6, 0.012, 0.03 }, mage = { 3.4, 0.012, 0.03 }, berserker = { 2.4, 0.025, 0.05 } }

-- The look from the point shop for a hero, or nil for the original.
-- What the hero box needs to show a look: its picture, where the hero stands in it, the weapon and outfit. nil: the plain hero.
local function lookKey(look)
  if not look or not look.weapon then return nil end
  local k = { img = look.file, el = look.weapon, w = 380, h = 400, ox = (look.weapon == "gf" or look.weapon == "cry") and 160 or 150, oy = 380 }
  if look.outfit == "bone" then k.h, k.oy, k.bone = 420, 400, true end
  if look.outfit == "crystal" then k.crystal = true end -- drawn on the Ghostfire weapon, so it has its shape
  return k
end
local devLook -- dev tools: try any look without owning it (an id ending, e.g. "cry"; "plain" for none)
local function lookOf(h)
  local look = ns.Look("cc_" .. h)
  if devLook then
    for _, l in ipairs(ns.LOOKS["cc_" .. h]) do if l.id == h .. "_" .. devLook then look = l end end
  end
  return lookKey(look)
end

local lines, lineAt = {}, 0
local function line(x1, y1, x2, y2, width, r, g, b, a)
  lineAt = lineAt + 1
  local l = lines[lineAt]
  if not l then
    l = heroBox.fx:CreateLine(nil, "OVERLAY")
    l:SetBlendMode("ADD")
    lines[lineAt] = l
  end
  l:SetThickness(width)
  l:SetColorTexture(r, g, b, a)
  l:SetStartPoint("BOTTOMLEFT", heroBox, x1, y1)
  l:SetEndPoint("BOTTOMLEFT", heroBox, x2, y2)
  l:Show()
end
local sprites, spriteAt = {}, 0
-- h: a flame, standing on its base
local function sprite(name, x, y, size, r, g, b, a, h)
  spriteAt = spriteAt + 1
  local s = sprites[spriteAt]
  if not s then s = heroBox.fx:CreateTexture(nil, "OVERLAY"); sprites[spriteAt] = s end
  if s.pic ~= name then pic(s, name); s.pic = name end
  s:SetBlendMode("ADD")
  s:SetVertexColor(r, g, b)
  s:SetAlpha(math.max(0, math.min(1, a)))
  s:SetSize(size, h or size)
  s:ClearAllPoints()
  if h then s:SetPoint("BOTTOM", heroBox, "BOTTOMLEFT", x, y) else s:SetPoint("CENTER", heroBox, "BOTTOMLEFT", x, y) end
  s:SetRotation(0)
  s:Show()
  return s
end
local function zig(pts, hex, wide, ox, oy)
  local r, g, b = rgb(hex)
  ox, oy = ox or 0, oy or 0
  for i = 1, #pts - 1 do
    local a, c = pts[i], pts[i + 1]
    line(a[1] + ox, a[2] + oy, c[1] + ox, c[2] + oy, (wide and 7 or 5) * Q, r, g, b, 0.28)
    line(a[1] + ox, a[2] + oy, c[1] + ox, c[2] + oy, (wide and 3 or 2.2) * Q, r, g, b, 0.85)
    line(a[1] + ox, a[2] + oy, c[1] + ox, c[2] + oy, 1.1 * Q, 1, 1, 1, 1)
  end
end
local crystalOff
local function hideFX()
  if crystalOff then crystalOff() end
  for _, l in ipairs(lines) do l:Hide() end
  for _, s in ipairs(sprites) do s:Hide() end
end

local parts = {} -- sparks, embers and wisps of the look
local function rnd() return math.random() - 0.5 end
-- ---------------------------------------------------------------- the Crystal abyss set: orbiting crystals, crystals from the floor, crystal hits
local crys = { back = {}, front = {}, floor = {}, nextAt = 0, shield = 0, hits = {}, hitTex = {} }
local function shardTex(list, parent, layer, i)
  local s = list[i]
  if not s then
    s = parent:CreateTexture(nil, layer)
    pic(s, "fx_shard")
    list[i] = s
  end
  return s
end
local function hideCrystals(from)
  for i = from.b or 1, #crys.back do crys.back[i]:Hide() end
  for i = from.f or 1, #crys.front do crys.front[i]:Hide() end
end
-- one shard standing on (x, y) in the hero box, h tall, leaning ang, in front of the hero or behind
local function putShard(front, n, x, y, h, ang, a, bright)
  local s = front and shardTex(crys.front, heroBox.fx, "OVERLAY", n) or shardTex(crys.back, heroBox, "BORDER", n)
  h = math.max(1, h)
  s:SetSize(h * 0.5, h)
  s:ClearAllPoints()
  s:SetPoint("CENTER", heroBox, "BOTTOMLEFT", x - math.sin(ang) * h * 0.5, y + math.cos(ang) * h * 0.5)
  s:SetRotation(ang)
  s:SetAlpha(a)
  local b = bright or 0
  s:SetVertexColor(1, 1 - 0.1 * (1 - b), 1)
  s:Show()
end
local function crystalFX(dt)
  local t, nb, nf = clock, 0, 0
  -- 1. three shards circling the hero at the waist, behind and in front
  for k = 0, 2 do
    local an = t * 0.9 + k * 2.094
    local d = math.sin(an)
    local x, y = P(math.cos(an) * 64, -58 + d * 11)
    local h = (17 + 5 * d) * Q * 2.2
    local flash = math.max(0, math.sin(t * 0.7 + k * 2.3) - 0.97) / 0.03
    if d >= 0 then nf = nf + 1; putShard(true, nf, x, y - h / 2, h, math.cos(an) * 0.4, 1, flash)
      if flash > 0 then sprite("fx_glow", x, y, 50 * Q, 0.85, 0.75, 1, flash) end
    else nb = nb + 1; putShard(false, nb, x, y - h / 2, h, math.cos(an) * 0.4, 0.55) end
  end
  -- 2. clusters of different sizes grow from the floor, glow, shatter and grow again elsewhere
  if clock > crys.nextAt then
    crys.nextAt = clock + 0.8 + math.random() * 0.6
    if #crys.floor < 4 then
      local u = ({ -78, -56, -34, 34, 58, 84 })[math.random(6)]
      local c = { u = u, depth = (math.random() < 0.5 and -1 or 1), t0 = clock, size = 0.55 + math.random() * 0.9, shards = {} }
      for j = 1, math.random(2, 4) do c.shards[j] = { dx = (j - 1.5) * 6 + rnd() * 4, h = 0.6 + math.random() * 0.7, ang = rnd() * 0.9 } end
      crys.floor[#crys.floor + 1] = c
    end
  end
  for i = #crys.floor, 1, -1 do
    local c = crys.floor[i]
    local age = clock - c.t0
    local x, y = PG(c.u, c.depth * 5)
    if age > 3.2 then
      for _ = 1, 10 do
        local an = math.random() * 6.283
        parts[#parts + 1] = { x = x, y = y + 10 * Q * c.size, vx = math.cos(an) * 50 * Q, vy = (math.sin(an) * 40 + 40) * Q, l = 0, L = 0.6, r = 2.4,
          c = math.random() < 0.5 and { 0.8, 0.68, 1 } or { 0.55, 0.82, 1 } }
      end
      table.remove(crys.floor, i)
    else
      local grow = math.min(1, age / 1.2)
      local glowA = (age > 2.6 and age < 3.0) and 0.9 or 0.35
      sprite("fx_glow", x, y + 8 * Q * c.size, 60 * Q * c.size, 0.7, 0.55, 1, glowA * grow)
      for _, sh in ipairs(c.shards) do
        local h = math.max(1, 26 * Q * c.size * sh.h * grow) -- never 0: WoW reads a size of 0 as "no size" and shows the picture at full size
        if c.depth > 0 then nf = nf + 1; putShard(true, nf, x + sh.dx * Q * c.size, y, h, sh.ang, 1, glowA > 0.5 and 1 or 0)
        else nb = nb + 1; putShard(false, nb, x + sh.dx * Q * c.size, y, h, sh.ang, 1, glowA > 0.5 and 1 or 0) end
      end
    end
  end
  -- 3b. the crystal shield when you gain block
  if crys.shield > 0 then
    crys.shield = math.max(0, crys.shield - dt * 1.1)
    local x, y = P(96, -66)
    local s = crys.shieldTex
    if not s then s = heroBox.fx:CreateTexture(nil, "OVERLAY"); pic(s, "fx_cshield"); crys.shieldTex = s end
    s:SetSize(44 * Q * 1.6, 88 * Q * 1.6)
    s:ClearAllPoints(); s:SetPoint("CENTER", heroBox, "BOTTOMLEFT", x, y)
    s:SetAlpha(crys.shield); s:Show()
    sprite("fx_glow", x, y, 140 * Q, 0.68, 0.55, 1, 0.45 * crys.shield)
  elseif crys.shieldTex then crys.shieldTex:Hide() end
  hideCrystals({ b = nb + 1, f = nf + 1 })
end
function crystalOff()
  hideCrystals({}); crys.floor = {}
  if crys.shieldTex then crys.shieldTex:Hide() end
  crys.shield = 0
end
-- 3a. crystal shards bursting from a monster you hit (in the scene, over the monsters)
local function crystalBurst(x, y)
  for _ = 1, 16 do
    local an = -1.571 + rnd() * 2.6
    local sp = 80 + math.random() * 90
    crys.hits[#crys.hits + 1] = { x = x, y = y, vx = math.cos(an) * sp, vy = math.sin(an) * sp, l = 0, L = 0.8, rot = math.random() * 6, vr = rnd() * 12, s = 0.35 + math.random() * 0.35 }
  end
  crys.hits[#crys.hits + 1] = { x = x, y = y, flash = true, l = 0, L = 0.25 }
end
local function crystalHits(dt)
  local n = 0
  for i = #crys.hits, 1, -1 do
    local q = crys.hits[i]
    q.l = q.l + dt
    if q.l >= q.L then table.remove(crys.hits, i)
    else
      n = n + 1
      local s = crys.hitTex[n]
      if not s then s = fxLayer.top:CreateTexture(nil, "OVERLAY"); crys.hitTex[n] = s end
      local k = 1 - q.l / q.L
      if q.flash then
        pic(s, "fx_glow"); s:SetBlendMode("ADD"); s:SetVertexColor(0.86, 0.8, 1); s:SetRotation(0)
        s:SetSize(120, 120); s:SetAlpha(0.9 * k)
      else
        q.vy = q.vy + 260 * dt -- falling (y counts down the screen here)
        q.x, q.y, q.rot = q.x + q.vx * dt, q.y + q.vy * dt, q.rot + q.vr * dt
        pic(s, "fx_shard"); s:SetBlendMode("BLEND"); s:SetVertexColor(1, 1, 1); s:SetRotation(q.rot)
        s:SetSize(14 * q.s * 2, 28 * q.s * 2); s:SetAlpha(k)
      end
      s:ClearAllPoints(); s:SetPoint("CENTER", scene, "TOPLEFT", q.x, -q.y); s:Show()
    end
  end
  for i = n + 1, #crys.hitTex do crys.hitTex[i]:Hide() end
end

local function weaponFX(k, dt)
  lineAt, spriteAt = 0, 0
  local h, el, t = S.hero, k.el, clock
  local g = (h == "knight" and (el == "gf" or el == "cry")) and G.gfk or G[h]
  local r0, g0, b0 = rgb(COL[el])
  local function glowAt(x, y, R, a) sprite("fx_glow", x, y, R * 2 * Q, r0, g0, b0, a * 1.6) end
  local Z = hero.fx
  if el == "storm" then -- bolts crackling in the gap, made new many times a second, with a flash now and then
    Z.bt = (Z.bt or 0) - dt
    if Z.bt <= 0 or not Z.bolts then
      Z.bt = 0.035 + math.random() * 0.05
      Z.bolts = {}
      local flash = math.random() < 0.12
      if h == "berserker" then
        local f = G.berserker.axe
        for _ = 1, 4 do local u, pts = 12 + math.random() * 28, {} for j = 0, 4 do pts[#pts + 1] = { WP(f, u + rnd() * 6, -89 + 13 * j / 4) } end Z.bolts[#Z.bolts + 1] = { pts = pts } end
        for _ = 1, 2 do local u0, pts = 6 + math.random() * 10, {} for j = 0, 6 do pts[#pts + 1] = { WP(f, u0 + j * 6 + rnd() * 4, -82 + rnd() * 8) } end Z.bolts[#Z.bolts + 1] = { pts = pts } end
        if flash then local pts = {} for j = 0, 8 do pts[#pts + 1] = { WP(f, rnd() * 6, -50 - j * 7) } end Z.bolts[#Z.bolts + 1] = { pts = pts, wide = true } end
      else
        for _, fr in ipairs(g.gap) do
          for _ = 1, 5 do
            local v, pts = fr.v0 + (fr.v1 - fr.v0) * math.random(), {}
            for j = 0, 3 do pts[#pts + 1] = { WP(fr.f, -5 + 10 * j / 3 + rnd() * 2, v - 4 * j / 3 + rnd() * 5) } end
            Z.bolts[#Z.bolts + 1] = { pts = pts }
          end
          local pts = {}
          for j = 0, 10 do pts[#pts + 1] = { WP(fr.f, rnd() * 4, fr.v0 + (fr.v1 - fr.v0) * j / 10) } end
          Z.bolts[#Z.bolts + 1] = { pts = pts, wide = flash }
        end
      end
      for _ = 1, 2 do
        local x, y
        if h == "berserker" then x, y = WP(G.berserker.axe, 12 + math.random() * 30, -82)
        else local fr = g.gap[1]; x, y = WP(fr.f, 0, fr.v0 + (fr.v1 - fr.v0) * math.random()) end
        parts[#parts + 1] = { x = x, y = y, vx = rnd() * 90 * Q, vy = rnd() * 90 * Q, l = 0, L = 0.25, r = 3, c = { 0.92, 0.84, 1 } }
      end
      Z.flash = flash and 1 or 0
      Z.gdx, Z.gdy = pose.dx, pose.dy -- where the hero stood when these bolts were made
    end
    Z.flash = math.max(0, (Z.flash or 0) - dt * 6)
    local list = h == "berserker" and { { f = G.berserker.axe, v0 = -50, v1 = -110, u = 22 } } or g.gap
    for _, fr in ipairs(list) do local x, y = WP(fr.f, fr.u or 0, (fr.v0 + fr.v1) / 2); glowAt(x, y, 46, 0.25 + 0.15 * math.sin(t * 9) + Z.flash * 0.35) end
    -- the bolts are made a few times a second: move them with the hero in between, so they never trail behind the sword
    local ox, oy = pose.dx - (Z.gdx or 0), pose.dy - (Z.gdy or 0)
    for _, q in ipairs(Z.bolts) do zig(q.pts, COL.storm, q.wide, ox, oy) end
  end
  if el == "fire" or el == "gf" then -- flame tongues along the edges, and rising embers
    local gf = el == "gf"
    local fl = gf and "fx_gflame" or "fx_flame"
    local function flame(x, y, hh, ww, seed)
      local f = 1 + 0.18 * math.sin(t * 13 + seed) + 0.1 * math.sin(t * 7.3 + seed * 2)
      sprite(fl, x + math.sin(t * 5 + seed) * ww * 0.35 * Q, y - 1, ww * 2.6 * Q, 1, 1, 1, 0.95, hh * f * 1.08 * Q)
    end
    if gf or h == "mage" then
      if h == "berserker" then
        local f = G.berserker.axe
        for i, e in ipairs(G.berserker.edge) do local x, y = WP(f, e[1], e[2]); flame(x, y, 15, 4.5, i * 1.7) end
        local x, y = WP(f, 30, -84); glowAt(x, y, 50, 0.3 + 0.1 * math.sin(t * 3))
      elseif h ~= "mage" then
        for i, fr in ipairs(g.w) do
          local n = h == "rogue" and 4 or 7
          for k2 = 0, n - 1 do
            local x, y = WP(fr.f, (k2 % 2 == 1 and 1 or -1) * fr.e, fr.v0 + (fr.v1 - fr.v0) * (k2 + 0.5) / n)
            flame(x, y, h == "rogue" and 9 or 13, h == "rogue" and 3 or 4, k2 * 1.9 + i)
          end
          local x, y = WP(fr.f, 0, fr.v1)
          flame(x, y, h == "rogue" and 11 or 16, h == "rogue" and 3.5 or 5, 9 + i)
          x, y = WP(fr.f, 0, (fr.v0 + fr.v1) / 2)
          glowAt(x, y, h == "rogue" and 28 or 48, 0.3 + 0.12 * math.sin(t * 3 + i))
        end
      else
        local top = g.top[el]
        local x, y = P(top[1], top[2])
        glowAt(x, y + 14 * Q, 50, 0.35 + 0.12 * math.sin(t * 4))
        flame(x, y, 34, 10, 1); flame(x - 7 * Q, y + 2 * Q, 20, 5, 3); flame(x + 7 * Q, y + 2 * Q, 20, 5, 5)
      end
    end
    if math.random() < dt * (gf and 22 or 14) then
      local x, y
      if h == "mage" then local top = g.top[el]; x, y = P(top[1], top[2] - 12)
      elseif h == "berserker" then local e = G.berserker.edge[math.random(6)]; x, y = WP(G.berserker.axe, e[1], e[2])
      else local fr = g.w[math.random(#g.w)]; x, y = WP(fr.f, (math.random() < 0.5 and -1 or 1) * fr.e, fr.v0 + (fr.v1 - fr.v0) * math.random()) end
      parts[#parts + 1] = { x = x + rnd() * 8 * Q, y = y, vx = rnd() * 16 * Q, vy = (35 + math.random() * 35) * Q, l = 0, L = 0.6 + math.random() * 0.5, r = (1.6 + math.random() * 1.6) * 2, fire = gf and "gf" or "fire" }
    end
  end
  if el == "water" and g.rib then -- a ribbon of water spiralling up the weapon, with bubbles riding it
    for _, fr in ipairs(g.rib) do
      local n, turns, ph, u0 = 28, 2.5, -t * 5, fr.u or 0
      local pts = {}
      for k2 = 0, n do
        local kk = k2 / n
        local a = ph + kk * turns * 6.283
        local x, y = WP(fr.f, u0 + math.sin(a) * fr.r, fr.v0 + (fr.v1 - fr.v0) * kk + math.cos(a) * fr.r * 0.18)
        pts[k2] = { x, y, math.cos(a) > 0, kk }
      end
      for pass = 1, 2 do
        local front = pass == 2
        for k2 = 0, n - 1 do
          local p, q = pts[k2], pts[k2 + 1]
          if p[3] == front then
            local fade = math.min(1, p[4] * 6, (1 - p[4]) * 6)
            if front then line(p[1], p[2], q[1], q[2], 3.4 * Q, 0.78, 0.96, 1, 0.9 * fade)
            else line(p[1], p[2], q[1], q[2], 2.4 * Q, 0.24, 0.59, 0.86, 0.55 * fade) end
          end
        end
      end
      for j = 0, 6 do
        local kk = (t * 0.45 + j / 7) % 1
        local a = -t * 5 + kk * turns * 6.283 + 0.6
        local x, y = WP(fr.f, u0 + math.sin(a) * fr.r * 0.8, fr.v0 + (fr.v1 - fr.v0) * kk)
        sprite("fx_ring", x, y, (5 + j % 3 * 1.2) * 2 * Q, 0.9, 0.99, 1, 0.85 * math.min(1, kk * 5, (1 - kk) * 5))
      end
      local x, y = WP(fr.f, u0, (fr.v0 + fr.v1) / 2)
      glowAt(x, y, 48, 0.18 + 0.08 * math.sin(t * 2))
    end
  elseif el == "water" then
    for i, fr in ipairs(g.w) do
      for j = 0, 5 do
        local kk = (t * 0.35 + j / 6 + (i - 1) * 0.3) % 1
        local ph = t * 4 + j * 1.7
        local x, y = WP(fr.f, math.sin(ph) * 9, fr.v0 + (fr.v1 - fr.v0) * kk)
        if math.cos(ph) > 0 then sprite("fx_dot", x, y, 6 * Q * 2, 0.9, 0.98, 1, 0.9) else sprite("fx_dot", x, y, 4.5 * Q * 2, r0, g0, b0, 0.5) end
      end
    end
  end
  if el == "earth" then -- little rocks floating round the weapon
    local frs = h == "berserker" and { { f = G.berserker.axe, v0 = -56, v1 = -112, u = 22 } } or g.w
    for i, fr in ipairs(frs) do
      for j = 0, 2 do
        local a0 = t * 1.3 + j * 2.1 + i
        local x, y = WP(fr.f, (fr.u or 0) + math.cos(a0) * 12, fr.v0 + (fr.v1 - fr.v0) * (0.25 + j * 0.28) + math.sin(t * 2 + j) * 3)
        glowAt(x, y, 9, 0.35)
        local s = sprite("fx_rock", x, y, (3.2 + j * 0.6) * 2.6 * Q * 2, 1, 1, 1, 1)
        s:SetBlendMode("BLEND")
        s:SetRotation(t * 0.8 + j)
      end
    end
  end
  if el == "gf" then -- Ghostfire: three souls circling, and a soul surge up the weapon every few seconds
    local axes
    if h == "mage" then axes = { { f = { 58, -132, 0, 1 }, v0 = 0, v1 = -60, u = 0, r = 16 } }
    elseif h == "berserker" then axes = { { f = G.berserker.axe, v0 = -52, v1 = -118, u = 24, r = 30 } }
    else axes = {} for _, fr in ipairs(g.w) do axes[#axes + 1] = { f = fr.f, v0 = fr.v0, v1 = fr.v1, u = 0, r = h == "rogue" and 11 or 17 } end end
    local ph = (t % 4.2) / 4.2
    for i, ax in ipairs(axes) do
      if ph < 0.14 then
        local x, y = WP(ax.f, ax.u, ax.v0 + (ax.v1 - ax.v0) * (ph / 0.14))
        sprite("fx_glow", x, y, ax.r * 3.6 * Q, 0.85, 1, 0.97, 1)
        local x0, y0 = WP(ax.f, ax.u, ax.v0)
        line(x0, y0, x, y, 2.4 * Q, 0.92, 1, 0.99, 0.9)
      elseif ph < 0.3 then
        local x, y = WP(ax.f, ax.u, (ax.v0 + ax.v1) / 2)
        glowAt(x, y, ax.r * 4, 0.45 * (1 - (ph - 0.14) / 0.16))
      end
      if ph >= 0.14 and not Z["burst" .. i] then
        Z["burst" .. i] = true
        local x, y = WP(ax.f, ax.u, ax.v1)
        for _ = 1, 16 do
          local an, sp = math.random() * 6.283, (40 + math.random() * 70) * Q
          parts[#parts + 1] = { x = x, y = y, vx = math.cos(an) * sp, vy = math.sin(an) * sp + 20 * Q, l = 0, L = 0.5 + math.random() * 0.3, r = 3.6, c = { 0.82, 1, 0.98 } }
        end
      end
      if ph < 0.1 then Z["burst" .. i] = nil end
      for j = 0, 2 do
        local an = t * 1.6 + j * 2.094 + i
        local v = ax.v0 + (ax.v1 - ax.v0) * (0.3 + 0.4 * (0.5 + 0.5 * math.sin(t * 0.7 + j * 1.9)))
        local front = math.cos(an) > 0
        local sc, al = front and 1 or 0.7, front and 0.95 or 0.45
        for tr = 4, 1, -1 do
          local a2 = an - tr * 0.12
          local x, y = WP(ax.f, ax.u + math.sin(a2) * ax.r, v + math.cos(a2) * ax.r * 0.25)
          sprite("fx_dot", x, y, 10 * sc * Q, 0.55, 1, 0.94, al * 0.25 * (1 - tr / 5))
        end
        local x, y = WP(ax.f, ax.u + math.sin(an) * ax.r, v + math.cos(an) * ax.r * 0.25)
        glowAt(x, y, 9 * sc, 0.3 * al)
        local s = sprite("fx_soul", x, y, 22 * sc * Q, 1, 1, 1, al)
        s:SetBlendMode("BLEND")
      end
    end
  end
  if el == "cry" then -- Crystal abyss: a violet glow, a glint running up the weapon, crystal shards drifting off it
    local axes = CRY_AX[h]
    for i, ax in ipairs(axes) do
      local x, y = WP(ax.f, ax.u, (ax.v0 + ax.v1) / 2)
      glowAt(x, y, ax.r * 2.8, 0.28 + 0.1 * math.sin(t * 2.2 + i))
      local ph = ((t + i * 0.7) % 3.4) / 3.4
      if ph < 0.25 then
        local gx, gy = WP(ax.f, ax.u, ax.v0 + (ax.v1 - ax.v0) * (ph / 0.25))
        sprite("fx_glow", gx, gy, 26 * Q, 0.9, 0.85, 1, 0.9 * math.sin(ph / 0.25 * 3.14))
      end
      if math.random() < dt * 5 then
        local px, py = WP(ax.f, ax.u + rnd() * ax.r, ax.v0 + (ax.v1 - ax.v0) * math.random())
        local blue = math.random() < 0.4
        parts[#parts + 1] = { x = px, y = py, vx = rnd() * 14 * Q, vy = (12 + math.random() * 16) * Q, l = 0, L = 1.1 + math.random() * 0.6, r = 2.4,
          c = blue and { 0.55, 0.85, 1 } or { 0.78, 0.62, 1 } }
      end
    end
  end
  if h == "mage" and (k.bone or k.crystal) then -- the mage's off-hand: the soul orb (Ghostfire set) or the floating crystal (Crystal abyss set)
    local ox, oy = P(k.bone and -31 or -34, k.bone and -77 or -89 + 2 * math.sin(t * 2))
    local p = 0.5 + 0.5 * math.sin(t * 2.4)
    if k.bone then sprite("fx_glow", ox, oy, (34 + 8 * p) * Q, 0.35, 1, 0.91, 0.45 + 0.3 * p)
    else sprite("fx_glow", ox, oy, (40 + 8 * p) * Q, 0.7, 0.5, 1, 0.35 + 0.3 * p) end
  end
  if k.crystal and h == "knight" then -- the prism tower shield glows softly
    local sx, sy = P(-32, -50)
    sprite("fx_glow", sx, sy, 70 * Q, 0.6, 0.45, 1, 0.22 + 0.12 * math.sin(t * 1.9))
    sprite("fx_glow", sx, sy + 3 * Q, 22 * Q, 0.6, 0.9, 1, 0.45 + 0.25 * math.sin(t * 1.9))
  end
  if k.crystal then -- the crystal outfit: the shoulder crystals glow in turn
    local sk = ({ knight = { { -30, -70 }, { 30, -70 } }, rogue = { { -30, -64 }, { 30, -64 } }, mage = { { -30, -66 }, { 30, -66 } }, berserker = { { -32, -66 }, { 32, -66 } } })[h]
    for i, p in ipairs(sk) do
      local sx, sy = P(p[1], p[2] - 24)
      local a = 0.25 + 0.3 * math.max(0, math.sin(t * 1.7 + i * 2.2))
      sprite("fx_glow", sx, sy, 46 * Q, 0.7, 0.5, 1, a)
      sprite("fx_glow", sx, sy + 4 * Q, 18 * Q, 0.85, 0.95, 1, a * 1.2)
    end
  end
  if k.bone then -- the bone outfit: a cold aura, glowing skull eyes, wisps and glowing tips
    local x, y = P(0, -80)
    sprite("fx_glow", x, y, 168 * Q, 0.35, 1, 0.91, 0.16 + 0.1 * math.sin(t * 1.6))
    local sk = ({ knight = { { 30, -70 } }, rogue = { { -30, -64 }, { 30, -64 } }, mage = { { -30, -66 }, { 30, -66 } }, berserker = { { -32, -66 }, { 32, -66 } } })[h] -- the knight's left skull is under his shield
    for i, p in ipairs(sk) do
      for _, e in ipairs({ -1, 1 }) do
        local ex, ey = P(p[1] + e * 3.2, p[2] - 2.5)
        sprite("fx_glow", ex, ey, 12 * Q * 1.6, 0.78, 1, 0.97, 0.45 + 0.45 * math.max(0, math.sin(t * 3 + i * 1.3)))
      end
      if math.random() < dt * 1.5 then
        local wx, wy = P(p[1], p[2] - 10)
        parts[#parts + 1] = { x = wx, y = wy, vx = rnd() * 6 * Q, vy = (14 + math.random() * 10) * Q, l = 0, L = 1.2, r = 4.4, c = { 0.63, 1, 0.94 } }
      end
    end
    local tips = ({ mage = { { 14, -198 } }, berserker = { { -46, -174 }, { 46, -174 } }, knight = { { -24, -80 }, { 24, -80 } }, rogue = { { -30, -80 }, { 32, -80 } } })[h]
    for i, p in ipairs(tips) do
      local tx, ty = P(p[1], p[2])
      sprite("fx_glow", tx, ty + 6 * Q, 28 * Q * (1 + 0.25 * math.sin(t * 11 + i * 2)), 0.78, 1, 0.97, 0.5)
    end
  end
  for i = #parts, 1, -1 do
    local q = parts[i]
    q.l = q.l + dt
    q.x, q.y = q.x + q.vx * dt, q.y + q.vy * dt
    local k2 = 1 - q.l / q.L
    if k2 <= 0 then table.remove(parts, i)
    elseif q.fire then
      local c = q.fire == "gf" and (k2 > 0.5 and { 0.86, 1, 0.98 } or { 0.35, 1, 0.91 }) or (k2 > 0.6 and { 1, 0.94, 0.67 } or k2 > 0.3 and { 1, 0.59, 0.2 } or { 0.78, 0.24, 0.08 })
      sprite("fx_dot", q.x, q.y, q.r * (0.5 + k2 * 0.6) * Q * 2, c[1], c[2], c[3], k2 * 0.95)
    else
      local c = q.c or { r0, g0, b0 }
      sprite("fx_dot", q.x, q.y, q.r * Q * 2, c[1], c[2], c[3], k2)
    end
  end
  if k.crystal then crystalFX(dt) else crystalOff() end
  for i = lineAt + 1, #lines do lines[i]:Hide() end
  for i = spriteAt + 1, #sprites do sprites[i]:Hide() end
end


-- The hero: the right picture for the look, breathing, the echo of the bone outfit, the runes under it.
local function placeHero(dx, dy)
  local k = hero.look
  local name = k and k.img or "h_" .. S.hero
  local w, h, ox = k and k.w or 300, k and k.h or 380, k and k.ox or 150
  local idle = IDLE_HERO[S.hero]
  local b = 0.5 - 0.5 * math.cos(clock * 6.283 / idle[1])
  local sx, sy = 1 + idle[2] * b, 1 + idle[3] * b
  local sway = S.hero == "rogue" and (0.5 - 0.5 * math.cos(clock * 6.283 / 4.2)) or 0
  local W2, H2 = w * Q * sx, h * Q * sy
  local left = (150 - ox) * Q - (W2 - w * Q) * (ox / w) + dx - sway * 2
  pose.dx, pose.dy, pose.sx, pose.sy = dx - sway * 2, dy, sx, sy
  if hero.pic.name ~= name then pic(hero.pic, name); hero.pic.name = name end
  hero.pic:SetSize(W2, H2)
  hero.pic:ClearAllPoints()
  hero.pic:SetPoint("BOTTOMLEFT", heroBox, "BOTTOMLEFT", left, dy)
  hero.pic:SetRotation(sway * 0.035)
  local bone = k and k.bone or false
  hero.echo:SetShown(bone)
  if bone then
    if hero.echo.name ~= name then pic(hero.echo, name); hero.echo.name = name end
    local e = 0.5 - 0.5 * math.cos(clock * 6.283 / 4.4)
    local rogue = S.hero == "rogue"
    local ex, ey = rogue and (-14 - 6 * e) or (-7 - 5 * e), rogue and (4 + 8 * e) or (2 + 7 * e)
    local es = rogue and (1.04 + 0.03 * e) or (1.02 + 0.02 * e)
    hero.echo:SetSize(W2 * es, H2 * es)
    hero.echo:ClearAllPoints()
    hero.echo:SetPoint("BOTTOMLEFT", heroBox, "BOTTOMLEFT", left + ex, dy + ey)
    hero.echo:SetAlpha(rogue and 0.32 or 0.22)
  end
  local orb = S.hero == "mage" and not k
  hero.orb:SetShown(orb)
  if orb then
    local o = 0.5 - 0.5 * math.cos(clock * 6.283 / 2.2)
    hero.orb:SetSize(44 * (0.8 + 0.35 * o), 44 * (0.8 + 0.35 * o))
    hero.orb:ClearAllPoints()
    hero.orb:SetPoint("CENTER", heroBox, "BOTTOMLEFT", 124 + dx, 112 + dy)
    hero.orb:SetAlpha(0.35 + 0.65 * o)
  end
  hero.ring:SetShown(bone); hero.ringGlow:SetShown(bone)
  for _, gl in ipairs(hero.glyphs) do gl:SetShown(bone) end
  if bone then
    local pulse = 0.6 + 0.25 * math.sin(clock * 1.8)
    hero.ring:SetAlpha(0.7 * pulse)
    hero.ringGlow:SetAlpha(0.25 * pulse)
    for n, gl in ipairs(hero.glyphs) do
      local an = clock * 0.35 + (n - 1) * 0.5236
      gl:ClearAllPoints()
      gl:SetPoint("CENTER", heroBox, "BOTTOMLEFT", 87 + math.cos(an) * 61, 6 - math.sin(an) * 12)
      gl:SetAlpha((math.sin(an) < 0 and 0.35 or 0.95) * pulse)
    end
  end
end
local function buildHero()
  heroBox = CreateFrame("Frame", nil, scene)
  heroBox:SetSize(174, 215)
  heroBox:SetPoint("TOPLEFT", 108, -70)
  hero.ringGlow = glow(heroBox, "BACKGROUND")
  hero.ringGlow:SetVertexColor(0.35, 1, 0.91)
  hero.ringGlow:SetSize(160, 32)
  hero.ringGlow:SetPoint("CENTER", heroBox, "BOTTOMLEFT", 87, 6)
  hero.ring = glow(heroBox, "BORDER", "fx_ellipse")
  hero.ring:SetVertexColor(0.35, 1, 0.91)
  hero.ring:SetSize(140, 34)
  hero.ring:SetPoint("CENTER", heroBox, "BOTTOMLEFT", 87, 6)
  hero.glyphs = {}
  for n = 1, 12 do
    local gl = glow(heroBox, "BORDER")
    gl:SetTexture(ART .. "fx_runes.blp")
    local i = (n - 1) % 6
    gl:SetTexCoord(i / 8, (i + 1) / 8, 0, 1)
    gl:SetSize(9, 6)
    gl:SetVertexColor(0.78, 1, 0.97)
    hero.glyphs[n] = gl
  end
  hero.echo = heroBox:CreateTexture(nil, "BORDER")
  hero.echo:SetDesaturated(true)
  hero.echo:SetVertexColor(0.45, 1, 0.92)
  hero.pic = heroBox:CreateTexture(nil, "ARTWORK")
  hero.orb = glow(heroBox, "OVERLAY")
  hero.orb:SetVertexColor(0.63, 0.86, 1)
  heroBox.fx = CreateFrame("Frame", nil, heroBox)
  heroBox.fx:SetAllPoints()
  heroBox.fx:SetFrameLevel(heroBox:GetFrameLevel() + 2)
end

-- ---------------------------------------------------------------- the looks shop: a moving preview of a look
-- The hero, the weapon effects and the set effects are drawn in the fight's hero box. The preview has a hero box of its own:
-- while it draws, the drawing code is pointed at the preview's box and its own effect pools, then pointed back.
local preview
local function makeStage(parent)
  local oldScene, oldBox, oldHero = scene, heroBox, hero
  scene, hero = parent, { fx = {} }
  buildHero()
  local st = { box = heroBox, hero = hero, lines = {}, sprites = {}, parts = {}, S = { screen = "fight" },
    crys = { back = {}, front = {}, floor = {}, nextAt = 0, shield = 0, hits = {}, hitTex = {} } }
  scene, heroBox, hero = oldScene, oldBox, oldHero
  return st
end
local function drawStage(st, dt, k, heroId)
  local old = { heroBox, hero, lines, sprites, parts, crys, S }
  heroBox, hero, lines, sprites, parts, crys, S = st.box, st.hero, st.lines, st.sprites, st.parts, st.crys, st.S
  S.hero = heroId
  hero.look = k
  -- every few seconds an attack (a lunge), and for the crystal set a block (its crystal shield)
  local c = clock % 4.5
  local dx = c < 0.12 and 46 * Q * (c / 0.12) or c < 0.4 and 46 * Q * (1 - (c - 0.12) / 0.28) or 0
  if k and k.crystal and c > 2.2 and c - dt <= 2.2 then crys.shield = 1 end
  placeHero(dx, 0)
  if k then weaponFX(k, dt) else hideFX() end
  heroBox, hero, lines, sprites, parts, crys, S = old[1], old[2], old[3], old[4], old[5], old[6], old[7]
end
function ns.CryptPreview(parent, look, heroId)
  if not preview then
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameStrata("DIALOG")
    f:SetSize(330, 372)
    f:SetPoint("CENTER")
    f:EnableMouse(true)
    ns.Rect(f, "BACKGROUND", 0.07, 0.055, 0.04, 0.98):SetAllPoints()
    local e = ns.Rect(f, "BORDER", 1, 0.82, 0.35, 0.7); e:SetPoint("TOPLEFT"); e:SetPoint("TOPRIGHT"); e:SetHeight(2)
    f.title = ns.Text(f, 15); f.title:SetPoint("TOP", 0, -12); color(f.title, GOLD)
    f.close = button(f, 60, 22, "Close", function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT", -8, -8)
    f.room = CreateFrame("Frame", nil, f)
    f.room:SetSize(310, 290)
    f.room:SetPoint("TOP", 0, -40)
    f.bg = f.room:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    pic(f.bg, "bg_catacombs")
    local a = ns.CryptArt.bg_catacombs
    f.bg:SetTexCoord(a[1] * 0.08, a[1] * 0.38, a[2] * 0.22, a[2] * 0.98)
    f.stage = makeStage(f.room)
    f.stage.box:ClearAllPoints()
    f.stage.box:SetPoint("BOTTOM", f.room, "BOTTOM", 0, 26)
    f.note = ns.Text(f, 11); f.note:SetPoint("BOTTOM", 0, 14); color(f.note, DIM)
    f.note:SetText("Looks only: every few seconds the hero attacks so you can see the effects.")
    f:SetScript("OnUpdate", function(self, dt)
      dt = math.min(dt, 0.05)
      if not (root and root:IsVisible()) then clock = clock + dt end -- the game is not running its own clock
      drawStage(self.stage, dt, self.k, self.heroId)
    end)
    preview = f
  end
  preview:SetParent(parent)
  preview:SetFrameStrata("DIALOG")
  local lv = parent:GetFrameLevel() + 60 -- over the shop's cards and buttons, and the room and hero over the preview's own panel
  preview:SetFrameLevel(lv)
  preview.room:SetFrameLevel(lv + 1)
  preview.stage.box:SetFrameLevel(lv + 2)
  preview.stage.box.fx:SetFrameLevel(lv + 4)
  preview.close:SetFrameLevel(lv + 5)
  preview:ClearAllPoints(); preview:SetPoint("CENTER", parent, "CENTER")
  preview.k, preview.heroId = lookKey(look), heroId
  preview.stage.crys.floor = {}
  preview.title:SetText(look.name)
  preview:Show()
end

-- ---------------------------------------------------------------- monsters, bars and moves
local IDLE = { slime = "squish", ooze = "squish", magma = "squish", bat = "flyb", spider = "crawl", imp = "hover", frost = "hover", skel = "sway", king = "sway",
  ghost = "float", golem = "heavy", queen = "qfloat", shade = "qfloat", ghoul = "crawl", hound = "crawl", cultist = "sway", gargoyle = "heavy", wyrm = "rise", lich = "qfloat" }
local function unitPos(i, n) return n == 1 and 600 or n == 2 and ({ 470, 660 })[i] or ({ 430, 560, 690 })[i] end
local anims = {} -- who: { name, start, length }
local function anim(who, name, length) anims[who] = { name, clock, length } end
local function animOffset(who)
  local a = anims[who]
  if not a or clock - a[2] >= a[3] then return 0, 0 end
  local p = (clock - a[2]) / a[3]
  if a[1] == "shake" then return math.sin(p * 6.283 * 2) * 6, 0 end
  local k = p < 0.35 and p / 0.35 or 1 - (p - 0.35) / 0.65
  return (a[1] == "lunge" and 46 or -46) * k, 0
end

local function newBars()
  local b = CreateFrame("Frame", nil, fxLayer.mid)
  b:SetAllPoints(scene)
  b.name = ns.Text(b, 12, "CENTER")
  b.back = ns.Rect(b, "BACKGROUND", 0.45, 0.36, 0.18)
  b.dark = ns.Rect(b, "BORDER", 0.05, 0.04, 0.035)
  b.fill = ns.Rect(b, "ARTWORK", 0.78, 0.19, 0.23)
  b.hp = ns.Text(b, 11, "CENTER")
  b.shield = CreateFrame("Frame", nil, b)
  b.shield:SetSize(28, 32)
  tex(b.shield, "ARTWORK", "ic_block"):SetAllPoints()
  b.block = ns.Text(b.shield, 13, "CENTER")
  b.block:SetPoint("CENTER", 0, 2)
  tipOn(b.shield, function() return head("Block", ("Stops %s damage before health is lost. It stays for the whole fight until a monster breaks it."):format(b.block:GetText() or "0")) end)
  b.chips = {}
  return b
end
local CHIP_ICON = { poison = "ic_poison", weak = "ic_down", str = "ic_up", thorns = "ic_spike", stolen = "ic_steal", bleed = "ic_blood", burn = "ic_burn", rage = "ic_rage" }
local function setBars(b, x, y, w, hp, max, name, block, st)
  at(b.name, scene, x, y - 9)
  b.name:SetText(name)
  b.back:ClearAllPoints(); b.back:SetPoint("TOPLEFT", scene, "TOPLEFT", x - w / 2, -(y + 1)); b.back:SetSize(w, 11)
  b.dark:ClearAllPoints(); b.dark:SetPoint("TOPLEFT", scene, "TOPLEFT", x - w / 2 + 1, -(y + 2)); b.dark:SetSize(w - 2, 9)
  b.fill:ClearAllPoints(); b.fill:SetPoint("TOPLEFT", scene, "TOPLEFT", x - w / 2 + 1, -(y + 2))
  b.fill:SetSize(math.max(0.01, (w - 2) * math.max(0, hp) / max), 9)
  at(b.hp, scene, x, y + 18)
  b.hp:SetText(math.max(0, hp) .. " / " .. max)
  b.shield:SetShown(block > 0)
  if block > 0 then b.shield:ClearAllPoints(); b.shield:SetPoint("TOPLEFT", scene, "TOPLEFT", x + w / 2 + 4, -(y - 10)); b.block:SetText(block) end
  local list = {}
  local function chip(key, text, hex, tipText) list[#list + 1] = { key, text, hex, tipText } end
  if (st.poison or 0) > 0 then
    local n, seq = st.poison, {}
    for i = n, 1, -1 do seq[#seq + 1] = i end
    chip("poison", ("Poison: -%d HP next turn"):format(n), "9ad86a", head("Poison " .. n, ("At the start of each turn you lose health, 1 less each time: %s.\n%d health in all, unless you heal."):format(table.concat(seq, ", "), n * (n + 1) / 2)))
  end
  if (st.bleed or 0) > 0 then
    local n = st.bleed
    chip("bleed", "Bleed " .. n, "ff7a7a", head("Bleed " .. n, ("Loses %d health at the start of its turn, then 1 less each turn: %d in all. Block doesn't stop it."):format(n, n * (n + 1) / 2)))
  end
  if (st.burn or 0) > 0 then
    local n = st.burn
    chip("burn", "Burn " .. n, "ffb050", head("Burn " .. n, ("Takes %d damage at the end of your turn, then the burn is halved. Block doesn't stop it."):format(n)))
  end
  if (st.rage or 0) > 0 then chip("rage", "Rage " .. st.rage, "ff7a5a", head("Rage " .. st.rage, ("Every hit you make deals %d more damage. You lose 1 rage at the start of each of your turns."):format(st.rage))) end
  if (st.weak or 0) > 0 then chip("weak", ("Weak %d turn%s"):format(st.weak, st.weak > 1 and "s" or ""), "9ac0ff", head("Weak", ("Attacks deal 25%% less damage for %d more turn%s."):format(st.weak, st.weak > 1 and "s" or ""))) end
  if (st.str or 0) > 0 then chip("str", "+" .. st.str .. " per hit", "ff9a8a", head("Stronger", ("Every hit deals %d more damage for the rest of the fight."):format(st.str))) end
  if st.stolen and #st.stolen > 0 then
    local names = {}
    for _, c in ipairs(st.stolen) do names[#names + 1] = C.CARDS[c.id].name .. (c.up and "+" or "") end
    chip("stolen", ("Holds %d of your cards"):format(#st.stolen), "d8b8ff", head("Stolen cards", table.concat(names, ", ") .. "\nYou get them back when she is beaten."))
  end
  if (st.thorns or 0) > 0 then chip("thorns", "Spikes " .. st.thorns, "ffd25a", head("Spikes", ("Monsters that hit you this turn take %d damage."):format(st.thorns))) end
  local total = 0
  for i, c in ipairs(list) do
    local f = b.chips[i]
    if not f then
      f = box(b, { 0.35, 0.32, 0.38 }, { 0.07, 0.055, 0.095 }, 0.9)
      f.icon = tex(f, "ARTWORK", nil, 12, 12)
      f.icon:SetPoint("LEFT", 5, 0)
      f.text = ns.Text(f, 11)
      f.text:SetPoint("LEFT", 19, 0)
      b.chips[i] = f
    end
    pic(f.icon, CHIP_ICON[c[1]])
    f.text:SetText(c[2])
    f.text:SetTextColor(rgb(c[3]))
    f.w = math.floor(f.text:GetStringWidth() + 26)
    f:SetSize(f.w, 17)
    total = total + f.w + 3
    tipOn(f, c[4])
    f:Show()
  end
  local cx = x - total / 2
  for i = 1, #list do local f = b.chips[i]; f:ClearAllPoints(); f:SetPoint("TOPLEFT", scene, "TOPLEFT", cx, -(y + 27)); cx = cx + f.w + 3 end
  hideFrom(b.chips, #list)
  b:Show()
end

local function intentTip(e, m)
  local p = {}
  if m.t then p[#p + 1] = "Steals a random card from your deck. You get it back when she is beaten." end
  if m.a then
    local d = m.a + e.str + (e.bonus or 0)
    if e.weak > 0 then d = math.floor(d * 0.75) end
    p[#p + 1] = ("Attacks for %d%s."):format(d, m.x and ", " .. m.x .. " times" or "")
  end
  if m.b then p[#p + 1] = ("Gains %d block."):format(m.b) end
  if m.s then p[#p + 1] = ("Gets stronger: +%d damage on every hit."):format(m.s) end
  if m.c then p[#p + 1] = C.MON[e.id].boss and "Puts a Bad omen curse in your deck for the rest of the run." or "Gives you a Bad omen curse for this fight." end
  if m.w then p[#p + 1] = ("Makes you weak for %d turns: your attacks deal 25%% less."):format(m.w) end
  if m.p then p[#p + 1] = ("Poisons you: lose %d health next turn, then 1 less each turn."):format(m.p) end
  if m.r then p[#p + 1] = ("Rallies the others: every other monster gets +%d damage on every hit."):format(m.r) end
  if m.z then p[#p + 1] = "Summons a cultist into an empty place." end
  if m.d then p[#p + 1] = "Drains half of your block." end
  return head("Next move", table.concat(p, "\n"))
end
local function setIntent(f, e, m, x, y)
  local items = {}
  if m.a then
    local d = m.a + e.str + (e.bonus or 0)
    if e.weak > 0 then d = math.floor(d * 0.75) end
    items[#items + 1] = { "i_sword", d .. (m.x and "x" .. m.x or ""), "f1e6cc" }
  end
  if m.b then items[#items + 1] = { "i_shield", m.b, "9ac0ff" } end
  if m.s then items[#items + 1] = { "ic_up", "+" .. m.s, "ff9a8a" } end
  if m.c then items[#items + 1] = { "ic_curse", "Curse", "d8b0ff" } end
  if m.t then items[#items + 1] = { "ic_steal", "Steal", "d8b8ff" } end
  if m.w then items[#items + 1] = { "ic_down", "Weak", "9ac0ff" } end
  if m.p then items[#items + 1] = { "ic_poison", m.p, "9ad86a" } end
  if m.r then items[#items + 1] = { "ic_up", "All +" .. m.r, "ff9a8a" } end
  if m.z then items[#items + 1] = { "ic_curse", "Summon", "d8b0ff" } end
  if m.d then items[#items + 1] = { "ic_block", "-50%", "9ac0ff" } end
  local wide = 8
  for i, it in ipairs(items) do
    local s = f.items[i]
    if not s then s = { icon = tex(f, "ARTWORK", nil, 20, 20), text = ns.Text(f, 13) }; f.items[i] = s end
    pic(s.icon, it[1])
    s.text:SetText(it[2])
    s.text:SetTextColor(rgb(it[3]))
    s.icon:ClearAllPoints(); s.icon:SetPoint("LEFT", f, "LEFT", wide, 0)
    s.text:ClearAllPoints(); s.text:SetPoint("LEFT", s.icon, "RIGHT", 2, 0)
    s.icon:Show(); s.text:Show()
    wide = wide + 24 + s.text:GetStringWidth() + 8
  end
  for i = #items + 1, #f.items do f.items[i].icon:Hide(); f.items[i].text:Hide() end
  f:SetSize(wide + 2, 26)
  if m.a then f.edge:SetColorTexture(0.78, 0.38, 0.42) else f.edge:SetColorTexture(0.48, 0.72, 1) end
  f:ClearAllPoints()
  f:SetPoint("CENTER", scene, "TOPLEFT", x, -y - 13)
  tipOn(f, intentTip(e, m))
  f:Show()
end

local function newUnit()
  local u = CreateFrame("Button", nil, scene)
  u:SetFrameLevel(scene:GetFrameLevel() + 4)
  u.back = u:CreateTexture(nil, "BORDER") -- the drake's far wing, the queen's echo
  u.pic = u:CreateTexture(nil, "ARTWORK")
  u.head = u:CreateTexture(nil, "OVERLAY")
  u.front = u:CreateTexture(nil, "OVERLAY")
  u.glow = glow(u, "BACKGROUND")
  u.glow:SetVertexColor(1, 0.82, 0.35)
  u.ring = glow(u, "BACKGROUND", "fx_ellipse") -- a gold ring on the floor and an arrow above: pick me
  u.ring:SetVertexColor(1, 0.82, 0.35)
  u.arrow = tex(u, "OVERLAY", "ic_aim", 30, 30)
  u.bars = newBars()
  u.intent = box(fxLayer.mid, { 0.78, 0.38, 0.42 }, { 0.07, 0.055, 0.095 }, 0.88)
  u.intent.items = {}
  u.lights = {}
  u.flames = {} -- the Archlich's crown of soul-fire
  for i = 1, 3 do
    local f = u:CreateTexture(nil, "OVERLAY")
    pic(f, "fx_vflame")
    f:SetBlendMode("ADD")
    f:Hide()
    u.flames[i] = f
  end
  u:SetScript("OnClick", function(self) game:ClickFoe(self.foe) end)
  return u
end
-- Glowing eyes and magic on the Deep Crypt monsters: where on the picture (0-1 from its top left), how big
-- (share of its width), the colour and how fast it pulses.
local LIGHTS = {
  ghoul = { { 0.382, 0.21, 0.09, 0.9, 1, 0.3, 1.4 }, { 0.48, 0.21, 0.09, 0.9, 1, 0.3, 1.4 } },
  hound = { { 0.297, 0.22, 0.12, 1, 0.25, 0.1, 2.2 } },
  gargoyle = { { 0.456, 0.312, 0.08, 1, 0.6, 0.15, 1.1 }, { 0.544, 0.312, 0.08, 1, 0.6, 0.15, 1.1 } },
  cultist = { { 0.456, 0.409, 0.11, 0.4, 1, 0.6, 1.6 }, { 0.555, 0.409, 0.11, 0.4, 1, 0.6, 1.6 }, { 0.791, 0.15, 0.38, 0.4, 1, 0.6, 0.9 }, { 0.165, 0.551, 0.3, 0.4, 1, 0.6, 1.2 } },
  wyrm = { { 0.32, 0.242, 0.12, 0.6, 0.9, 1, 1.2 } },
  lich = { { 0.465, 0.347, 0.07, 0.9, 0.45, 1, 1.5 }, { 0.535, 0.347, 0.07, 0.9, 0.45, 1, 1.5 }, { 0.5, 0.56, 0.4, 0.9, 0.45, 1, 0.7 },
    { 0.239, 0.224, 0.16, 0.9, 0.45, 1, 1.1 }, { 0.761, 0.224, 0.16, 0.9, 0.45, 1, 1.3 } },
}
-- Empty space above each monster in its picture, as a share of its height: the move sign sits just over its head.
local HEADROOM = { bat = 0.165, frostimp = 0.248, ghost = 0.237, golem = 0.244, imp = 0.248, king = 0.207, magma = 0.342, ooze = 0.342, queen = 0.06, skeleton = 0.331, slime = 0.342, spider = 0.29,
  ghoul = 0.025, hound = 0.128, cultist = 0.043, gargoyle = 0.022, wyrm = 0.012, lich = 0.15 }
local SINK = { wyrm = 0.065 } -- pictures whose floor line sits above their bottom edge (the Wyrm's rift)
local function placeFoe(u, i, e, n)
  local m = C.MON[e.id]
  local w = m.w * (m.boss and 1.15 or 1)
  local h = math.floor(w * ratio(m.img) + 0.5)
  local x = unitPos(i, n)
  local top = (m.fly and 230 or 285) - h + (SINK[m.img] or 0) * h
  u.foe, u.x, u.top, u.w, u.h, u.img, u.idle, u.seed = i, x, top, w, h, m.img, IDLE[e.id], i * 0.37
  u:SetSize(w, h)
  if u.pic.name ~= m.img then
    pic(u.pic, m.img)
    u.pic.name = m.img
    for _, l in ipairs(u.lights) do l:Hide() end
    for k, d in ipairs(LIGHTS[m.img] or {}) do
      local l = u.lights[k] or glow(u, "OVERLAY")
      u.lights[k] = l
      l:SetVertexColor(d[4], d[5], d[6])
      l.d = d
      l:Show()
    end
    for k = #(LIGHTS[m.img] or {}) + 1, #u.lights do u.lights[k].d = nil end
    u.back:SetShown(m.img == "drake" or m.img == "queen" or m.img == "wyrm")
    u.head:SetShown(m.img == "drake")
    u.front:SetShown(m.img == "drake" or m.img == "wyrm")
    if m.img == "drake" then
      pic(u.back, "drake_wf"); pic(u.head, "drake_head"); pic(u.front, "drake_wn")
      u.back:SetVertexColor(1, 1, 1); u.back:SetAlpha(1)
    elseif m.img == "wyrm" then -- the rift stays on the floor; only the wyrm moves
      pic(u.back, "wyrm_hole"); pic(u.front, "wyrm_lip")
      u.back:SetVertexColor(1, 1, 1); u.back:SetAlpha(1)
    elseif m.img == "queen" then
      pic(u.back, "queen")
      u.back:SetVertexColor(0.85, 0.75, 1); u.back:SetAlpha(0.22)
    end
  end
  setBars(u.bars, x, 292, 110, e.hp, e.max, m.name, e.block, { weak = e.weak, str = e.str, stolen = e.stolen, bleed = e.bleed, burn = e.burn })
  if e.move then setIntent(u.intent, e, e.move, x, top + (HEADROOM[m.img] or 0) * h - 34) else u.intent:Hide() end
  u:Show()
end
-- The Abyss Wyrm's bite: two jaws of fangs snap shut over the hero.
local bite = { t0 = -9 }
local function drawBite()
  if not bite.top then
    bite.top = fxLayer.top:CreateTexture(nil, "OVERLAY"); pic(bite.top, "fx_jaw")
    bite.bot = fxLayer.top:CreateTexture(nil, "OVERLAY"); pic(bite.bot, "fx_jaw"); bite.bot:SetTexCoord(0, 1, 1, 0) -- the lower jaw: the same, upside down
  end
  local p = (clock - bite.t0) / 0.45
  local on = p >= 0 and p < 1
  bite.top:SetShown(on); bite.bot:SetShown(on)
  if not on then return end
  local close = math.min(1, p / 0.3)            -- the jaws close fast, then hold and fade
  local gap = 46 * (1 - close * close) + 4
  local a = p < 0.6 and 1 or 1 - (p - 0.6) / 0.4
  local x, y = 200, 196                          -- over the hero
  for _, t in ipairs({ bite.top, bite.bot }) do t:SetSize(110, 41); t:SetAlpha(a) end
  bite.top:ClearAllPoints(); bite.top:SetPoint("BOTTOM", scene, "TOPLEFT", x, -y + gap / 2 - 10)
  bite.bot:ClearAllPoints(); bite.bot:SetPoint("TOP", scene, "TOPLEFT", x, -y - gap / 2 + 10)
end
-- Every frame: a monster's idle movement, and its attack or shake.
local function moveFoe(u)
  local t = clock + u.seed
  local dx, dy = animOffset("e" .. u.foe)
  local sx, sy, rot, alpha = 1, 1, 0, 1
  local function wave(p) return 0.5 - 0.5 * math.cos(t * 6.283 / p) end
  local id = u.idle
  if id == "squish" then local k = wave(1.8); sx, sy = 1 + 0.06 * k, 1 - 0.07 * k
  elseif id == "hover" then dy = dy + 8 * wave(1.5)
  elseif id == "flyb" then local k = wave(1); dy, rot = dy + 10 * k, 0.05 * k
  elseif id == "crawl" then local k = math.sin(t * 6.283 / 1.3); dx, sy = dx + 2 * k, 1 - 0.03 * math.abs(k)
  elseif id == "sway" then rot = 0.044 * wave(3)
  elseif id == "rise" then rot, sy = 0.06 * (2 * wave(3.6) - 1), 1 + 0.035 * wave(2.3)
  elseif id == "float" then local k = wave(3.2); dy, alpha = dy + 12 * k, 1 - 0.18 * k
  elseif id == "qfloat" then local k = wave(4.4); dy, rot = dy + 11 * k, 0.021 * (2 * k - 1)
  elseif id == "heavy" then local k = wave(4); sx, sy = 1 + 0.015 * k, 1 + 0.03 * k end
  local w, h = u.w * sx, u.h * sy
  u:ClearAllPoints()
  u:SetPoint("BOTTOM", scene, "TOPLEFT", u.x, -(u.top + u.h))
  u.pic:SetSize(w, h)
  u.pic:ClearAllPoints()
  if id == "rise" then -- turn and stretch around the point where the wyrm leaves the rift (91% down the picture)
    -- it strikes by leaning far over and stretching out of its hole to bite, not by leaving it
    local reach = -dx / 46
    rot, dx = rot + reach * 0.36, 0
    sy = sy + 0.1 * math.max(0, reach)
    local a = anims["e" .. u.foe]
    if a and a[1] == "kick" and clock - a[2] >= a[3] * 0.3 and u.bitAt ~= a[2] then u.bitAt = a[2]; bite.t0 = clock end
    local a = h * 0.4125
    dx = dx - a * math.sin(rot)
    dy = dy - a * (1 - math.cos(rot)) - 0.0875 * (h - u.h)
  end
  u.pic:SetPoint("BOTTOM", u, "BOTTOM", dx, dy)
  u.pic:SetRotation(rot)
  u.pic:SetAlpha(alpha)
  -- the Abyss Wyrm's lower jaw: it hangs a little open, opens wide as the wyrm lunges and snaps shut on the bite
  if u.img == "wyrm" then
    if not u.jaw then
      u.jaw = u:CreateTexture(nil, "ARTWORK", nil, 2); pic(u.jaw, "wyrm_jaw")
      u.fangs = u:CreateTexture(nil, "ARTWORK", nil, 3); pic(u.fangs, "wyrm_fangs") -- the upper fangs close over the jaw
    end
    -- never shut: it breathes between half open and open, opens wide to lunge, and snaps back to half open on the bite
    local open = 0.47 + 0.1 * math.sin(clock * 6.283 / 2.6 + u.seed)
    local an = anims["e" .. u.foe]
    if an and an[1] == "kick" then
      local p = (clock - an[2]) / an[3]
      if p < 0.3 then open = open + (0.72 - open) * (p / 0.3)
      elseif p < 0.45 then open = 0.72 - (0.72 - 0.36) * ((p - 0.3) / 0.15)
      elseif p < 1 then open = 0.36 + (open - 0.36) * ((p - 0.45) / 0.55) end
    end
    local lx, ly = w * (0.349 - 0.5), -h * (0.353 - 0.5)
    local c, sn = math.cos(rot), math.sin(rot)
    u.jaw:SetSize(w * 128 / 278, h * 128 / 343)
    u.jaw:ClearAllPoints()
    u.jaw:SetPoint("CENTER", u.pic, "CENTER", lx * c - ly * sn, lx * sn + ly * c)
    u.jaw:SetRotation(rot + open)
    u.jaw:SetAlpha(alpha)
    u.jaw:Show()
    u.fangs:SetAllPoints(u.pic)
    u.fangs:SetRotation(rot)
    u.fangs:SetAlpha(alpha)
    u.fangs:Show()
  elseif u.jaw then
    u.jaw:Hide(); u.fangs:Hide()
  end
  -- the Archlich's three flames: they stand on his hood, flicker and lean with him
  local crown = u.img == "lich"
  for i, f in ipairs(u.flames) do
    f:SetShown(crown and alpha > 0)
    if crown then
      local fx, fy, fh = ({ 0.458, 0.5, 0.542 })[i], 0.271, (i == 2 and 0.15 or 0.105)
      local k = 1 + 0.16 * math.sin(clock * 9 + i * 2.1) + 0.09 * math.sin(clock * 15.3 + i)
      local fw, hh = w * 0.065 * (1 + 0.08 * math.sin(clock * 11 + i)), h * fh * k
      local lx, ly = w * (fx - 0.5) + math.sin(clock * 4 + i * 1.7) * w * 0.006, -h * (fy - 0.5)
      local c, sn = math.cos(rot), math.sin(rot)
      f:SetSize(fw, hh)
      f:ClearAllPoints()
      f:SetPoint("BOTTOM", u.pic, "CENTER", lx * c - ly * sn, lx * sn + ly * c - 2)
      f:SetRotation(rot)
      f:SetAlpha(0.95 * alpha)
    end
  end
  -- the Archlich's book: glowing sparks drift up off the pages and fade out before they reach his face
  u.sparks = u.sparks or {}
  if crown and alpha > 0 then
    if clock > (u.nextSpark or 0) then
      u.nextSpark = clock + 0.12 + math.random() * 0.12
      u.sparks[#u.sparks + 1] = { fx = 0.39 + math.random() * 0.22, t0 = clock, life = 1.1 + math.random() * 0.5, ph = math.random() * 6.3, s = 0.7 + math.random() * 0.6 }
    end
  end
  local n = 0
  for i = #u.sparks, 1, -1 do
    local q = u.sparks[i]
    local k = (clock - q.t0) / q.life
    if k >= 1 or not crown then table.remove(u.sparks, i)
    else
      n = n + 1
      local t = u.sparkTex and u.sparkTex[n]
      if not t then
        u.sparkTex = u.sparkTex or {}
        t = u:CreateTexture(nil, "OVERLAY"); pic(t, "fx_dot"); t:SetBlendMode("ADD"); t:SetVertexColor(0.95, 0.75, 1)
        u.sparkTex[n] = t
      end
      local fy = 0.6 - 0.15 * k
      local lx, ly = w * (q.fx - 0.5 + 0.012 * math.sin(clock * 3 + q.ph)), -h * (fy - 0.5)
      local c, sn = math.cos(rot), math.sin(rot)
      local size = w * 0.022 * q.s
      t:SetSize(size, size)
      t:ClearAllPoints()
      t:SetPoint("CENTER", u.pic, "CENTER", lx * c - ly * sn, lx * sn + ly * c)
      t:SetAlpha(math.min(1, k * 5) * (1 - k) * 1.4 * alpha)
      t:Show()
    end
  end
  if u.sparkTex then for i = n + 1, #u.sparkTex do u.sparkTex[i]:Hide() end end
  for _, l in ipairs(u.lights) do
    local d = l.d
    if d and l:IsShown() then
      local p = 0.5 + 0.5 * math.sin(clock * 6.283 / d[7] + u.seed * 3)
      local size = w * d[3] * (0.85 + 0.3 * p)
      l:SetSize(size, size)
      l:ClearAllPoints()
      local lx, ly = w * (d[1] - 0.5), -h * (d[2] - 0.5) -- turn with the picture
      local c, sn = math.cos(rot), math.sin(rot)
      l:SetPoint("CENTER", u.pic, "CENTER", lx * c - ly * sn, lx * sn + ly * c)
      l:SetAlpha((0.45 + 0.45 * p) * alpha)
    end
  end
  if u.img == "drake" then -- wings that beat now and then, and a breathing head
    local fl = (clock % 6) / 6
    local flap = fl > 0.7 and math.sin((fl - 0.7) / 0.3 * 6.283 * 2) * 0.25 or 0
    for _, t2 in ipairs({ u.back, u.front }) do
      t2:SetSize(w, h * (1 - math.abs(flap) * 0.5))
      t2:ClearAllPoints()
      t2:SetPoint("TOP", u.pic, "TOP", 0, -h * math.abs(flap) * 0.12)
    end
    local b = 0.5 - 0.5 * math.cos(clock * 6.283 / 3.2)
    u.head:SetSize(w, h)
    u.head:ClearAllPoints()
    u.head:SetPoint("BOTTOM", u.pic, "BOTTOM", 0, 3 * b)
    u.head:SetRotation(0.03 * b)
  elseif u.img == "wyrm" then
    for _, t2 in ipairs({ u.back, u.front }) do
      t2:SetSize(u.w, u.h)
      t2:ClearAllPoints()
      t2:SetPoint("BOTTOM", u, "BOTTOM", 0, 0)
    end
  elseif u.img == "queen" then
    local k = 0.5 - 0.5 * math.cos((clock - 0.5) * 6.283 / 4.4)
    u.back:SetSize(w * (1.03 + 0.02 * k), h * (1.03 + 0.02 * k))
    u.back:ClearAllPoints()
    u.back:SetPoint("BOTTOM", u.pic, "BOTTOM", 6 + 4 * k, -2 + 10 * k)
  end
  local hot = sel ~= nil
  u.glow:SetShown(hot); u.ring:SetShown(hot); u.arrow:SetShown(hot)
  if hot then
    local p = 0.5 + 0.5 * math.sin(clock * 6)
    u.glow:SetSize(w * 1.6, h * 1.35)
    u.glow:ClearAllPoints()
    u.glow:SetPoint("CENTER", u.pic, "CENTER")
    u.glow:SetAlpha(0.55 + 0.3 * p)
    u.ring:SetSize(w * 1.15, 30)
    u.ring:ClearAllPoints()
    u.ring:SetPoint("CENTER", u, "BOTTOM", 0, 4)
    u.ring:SetAlpha(0.6 + 0.4 * p)
    u.arrow:ClearAllPoints()
    u.arrow:SetPoint("BOTTOM", u.intent, "TOP", 0, 2 + 6 * p) -- over the move sign
  end
end

-- ---------------------------------------------------------------- floating numbers, messages, the stolen card
local floats = {}
local function floatAt(who, text, kind)
  local x, y
  if who == "hero" then x, y = 195, 90
  else
    local u = units[who]
    if not u or not u:IsShown() then return end
    x, y = u.x, u.top + 20
  end
  local f
  for _, g in ipairs(floats) do if not g.on then f = g end end
  if not f then f = ns.Text(fxLayer.top, 26, "CENTER"); floats[#floats + 1] = f end
  f:SetText(text)
  f:SetTextColor(rgb(kind == "heal" and "9ad86a" or kind == "block" and "9ac0ff" or kind == "bad" and "ff8a7a" or "ffe27a"))
  f.on, f.x, f.y, f.t = true, x, y, clock
  f:Show()
end
local function drawFloats()
  for _, f in ipairs(floats) do
    if f.on then
      local p = clock - f.t
      if p >= 1 then f.on = false; f:Hide()
      else at(f, scene, f.x, f.y - 50 * p); f:SetAlpha(1 - p) end
    end
  end
end
local msgUntil = 0
local function say(text)
  msg.text:SetText(text)
  msg:SetSize(msg.text:GetStringWidth() + 36, 36)
  msg:Show()
  msgUntil = clock + 1.6
end
local function flyCard(i)
  local u = units[i]
  if not u then return end
  fly.t, fly.x1, fly.y1 = clock, u.x + u.w * 0.22, u.top + u.h * 0.12
  fly:Show()
end
local function drawFly()
  if not fly:IsShown() then return end
  local p = (clock - fly.t) / 0.7
  if p >= 1 then fly:Hide(); return end
  local x0, y0 = 195, 156
  local e = p < 0.5 and 2 * p * p or 1 - (2 - 2 * p) ^ 2 / 2
  local x = x0 + (fly.x1 - x0) * e
  local y = y0 + (fly.y1 - y0) * e - math.sin(p * math.pi) * 60
  local s = p < 0.5 and 0.6 + 0.8 * p or 1 - (p - 0.5)
  fly:SetSize(26 * s, 36 * s)
  fly:ClearAllPoints()
  fly:SetPoint("CENTER", scene, "TOPLEFT", x, -y)
  fly.card:SetRotation(-p * 6.6)
  fly:SetAlpha(p < 0.5 and p * 2 or 1 - (p - 0.5) * 1.6)
end

-- ---------------------------------------------------------------- the sounds of each room
local LONG = { catacombs = { "cc_torch", 24 }, throne = { "cc_choir", 28 }, haunt = { "cc_haunt", 24 }, deep = { "cc_deep", 24 }, fungal = { "cc_grotto", 24 },
  frozen = { "cc_frost", 24 }, library = { "cc_library", 24 }, shop = { "cc_musicbox", 72 },
  hero = { "cc_herof", 48 }, won = { "cc_victory2", 48 }, lich1 = { "cc_lich1", 24 }, lich2 = { "cc_lich2", 24 }, lich3 = { "cc_lich3c", 24 } }
-- The Archlich fight: the waltz grows when he drops below 2/3 and again below 1/3 of his health (it never steps back).
local lichStage, lichFight = 1, nil
local function lichMusic()
  local f = S.f
  if not f then return "lich" .. lichStage end
  if lichFight ~= f then lichFight, lichStage = f, 1 end
  for _, e in ipairs(f.foes) do
    if e.id == "lich" then
      local k = e.hp / e.max
      lichStage = math.max(lichStage, k <= 1 / 3 and 3 or k <= 2 / 3 and 2 or 1)
    end
  end
  return "lich" .. lichStage
end
local SHORT = { lair = "cc_lair", flooded = "cc_flood" }
local function roomSound()
  local want
  if S.screen == "hero" then want = "hero" -- the music box while you choose your hero
  elseif S.screen == "won" then want = "won" -- the victory jig when you beat the last boss of an act
  elseif S.hero and S.screen ~= "lost" and S.screen ~= "won" then
    want = (S.screen == "shop" or ((S.screen == "deckview" or S.screen == "remove") and S.shop)) and "shop" or zone
  end
  if want == "library" and S.boss12 == "lich" then want = lichMusic() end
  local long = LONG[want]
  ns.LongLoop(long and long[1], long and long[2])
  ns.Loop("crypt", SHORT[want])
end

-- ---------------------------------------------------------------- what the engine tells us
local function listen(kind, a, b)
  if kind == "step" then snd("step")
  elseif kind == "gold" then snd("gold", 0.3)
  elseif kind == "boss" then snd(C.Boss(S.room) == "queen" and "queen" or "boss", 0.5) -- the Hollow Queen has her own mournful cry
  elseif kind == "block" then floatAt("hero", "+" .. a, "block"); if hero.look and hero.look.crystal then crys.shield = 1 end
  elseif kind == "heal" then floatAt("hero", "+" .. a, "heal")
  elseif kind == "hero" then floatAt("hero", tostring(a), "bad"); anim("hero", "shake", 0.3)
  elseif kind == "foe" then floatAt(a, b > 0 and "-" .. b or "blocked"); anim("e" .. a, "shake", 0.3)
    local u = units[a]
    if b > 0 and u and hero.look and hero.look.crystal then crystalBurst(u.x, u.top + u.h * 0.45) end
  elseif kind == "kill" then snd("kill", 0.12)
  elseif kind == "split" then after(0.25, function() snd("queen"); say("The Hollow Queen splits into two shades!") end)
  elseif kind == "lunge" then anim("hero", "lunge", 0.38)
  elseif kind == "card" then snd(a == "red" and "attack" or a == "blue" and "block" or "skill")
  elseif kind == "chain" then snd("chain", 0.18)
  elseif kind == "blood" then snd("blood"); floatAt("hero", "-" .. C.BloodCost(), "bad"); say("Blood mana: +1 mana for " .. C.BloodCost() .. " health")
  elseif kind == "endturn" then snd("endturn")
  elseif kind == "curse" then snd("curse"); say(a)
  elseif kind == "steal" then snd("curse"); flyCard(a); say(b)
  elseif kind == "attack" then
    floatAt("hero", b > 0 and "-" .. b or "blocked", b > 0 and "bad" or "block")
    anim("hero", "shake", 0.3)
    anim("e" .. a, "kick", 0.38)
    snd(b > 0 and "hurt" or "block")
  elseif kind == "poison" then snd("poison")
  elseif kind == "bleed" then snd("blood")
  elseif kind == "burn" then snd("burn")
  elseif kind == "rage" then snd("rage")
  elseif kind == "won" then snd("win", 0.35); snd("gold", 1.1)
  elseif kind == "rally" then floatAt("e" .. a, "Rally +" .. b, "bad"); snd("curse")
  elseif kind == "burnomen" then say("The Bad omen burns away"); snd("burn")
  elseif kind == "summon" then say("The Archlich summons a cultist!"); snd("curse")
  elseif kind == "drain" then floatAt("hero", "-" .. a .. " block", "bad"); snd("curse")
  elseif kind == "deeper" then snd("boss"); say(a == 2 and "Down into the Deep Crypt..." or C.ActName(a) .. ": deeper still...")
  elseif kind == "lost" then
    snd("lose")
    local r = best(); r.room = math.max(r.room, S.room)
    r.depth = math.max(r.depth or 0, (C.Act() - 1) * C.ROOMS + S.room)
  elseif kind == "victory" then
    snd("victory")
    local r = best(); r.room = C.ROOMS
    if C.Act() == 1 then r.wins = (r.wins or 0) + 1 end
    r.depth = math.max(r.depth or 0, C.Act() * C.ROOMS)
  elseif kind == "take" then snd("reward")
  elseif kind == "rest" then snd("rest")
  elseif kind == "sharpen" then snd("sharpen")
  elseif kind == "buy" then snd("buy")
  elseif kind == "say" then say(a)
  end
end

-- ---------------------------------------------------------------- the info line and the panel
local charmIcons, handCards, mapDots, mapLines = {}, {}, {}, {}
local refresh

local function drawInfo()
  local playing = S.screen ~= "hero"
  info.heart:SetShown(playing); info.coin:SetShown(playing); info.deck:SetShown(playing); info.new:SetShown(playing)
  if not playing then
    info.hp:SetText(""); info.gold:SetText(""); info.room:SetText(""); info.best:SetText("")
    hideFrom(charmIcons, 0)
    return
  end
  info.hp:SetText(math.max(0, S.hp) .. " / " .. S.max)
  info.gold:SetText(S.gold .. " gold")
  local roomText = ("Room %d of %d"):format(math.max(1, math.min(S.room, C.ROOMS)), C.ROOMS)
  if C.Act() > 1 then roomText = ("%s, room %d"):format(C.ActName(), math.max(1, math.min(S.room, C.ROOMS))) end
  info.room:SetText(roomText)
  local b = best()
  local deep = (b.depth or 0) > C.ROOMS and (", " .. C.ActName(math.ceil(b.depth / C.ROOMS))) or ""
  info.best:SetText(#S.charms > 0 and "Charms" or ("Best: room %d%s%s"):format(b.room, b.wins > 0 and ", " .. b.wins .. " won" or "", deep))
  for i, c in ipairs(S.charms) do
    local f = charmIcons[i]
    if not f then
      f = CreateFrame("Frame", nil, info)
      f.icon = tex(f, "ARTWORK")
      f.icon:SetAllPoints()
      charmIcons[i] = f
    end
    local d = C.CHARMS[c]
    pic(f.icon, d.icon)
    -- full size always: up to 11 in the top bar, the rest in a second row just under it, both from the right
    local perRow = 11
    local row = i <= perRow and 1 or 2
    local inRow = row == 1 and math.min(#S.charms, perRow) or (#S.charms - perRow)
    local k = row == 1 and i or (i - perRow)
    f:SetSize(22, 22)
    f:ClearAllPoints()
    f:SetPoint("RIGHT", info, "RIGHT", -(inRow - k) * 24, row == 1 and 0 or -25)
    tipOn(f, head(d.name, d.text))
    f:Show()
  end
  hideFrom(charmIcons, #S.charms)
  -- a dark strip behind the second row, so it reads over the room
  if not info.row2 then info.row2 = info:CreateTexture(nil, "BACKGROUND"); info.row2:SetColorTexture(0.06, 0.05, 0.04, 0.85) end
  local extra = #S.charms - 11
  info.row2:SetShown(extra > 0)
  if extra > 0 then
    info.row2:ClearAllPoints()
    info.row2:SetPoint("TOPRIGHT", info, "BOTTOMRIGHT", 0, 0)
    info.row2:SetSize(extra * 24 + 6, 25)
  end
  info.best:ClearAllPoints()
  -- the label sits just left of the top row of charms; with 10 or more there it would run under the buttons, so it hides
  local top = math.min(#S.charms, 11)
  info.best:SetPoint("RIGHT", info, "RIGHT", -(top * 24) - 4, 0)
  info.best:SetShown(top < 10)
end

local function mapXY(c, j) -- c and j count from 1
  local n = #S.map[c]
  return 44 + (c - 1) * 64, n == 1 and 106 or 50 + (j - 1) * (112 / (n - 1))
end
local function isIn(t, v) for _, x in ipairs(t or {}) do if x == v then return true end end return false end
local function drawMap()
  local walk, choose = S.walk or {}, S.screen == "map" and S.opts or {}
  local li = 0
  for c, col in ipairs(S.map) do
    for j, nd in ipairs(col) do
      for _, k in ipairs(nd.to) do
        li = li + 1
        local l = mapLines[li]
        if not l then l = panel.map:CreateLine(nil, "ARTWORK"); mapLines[li] = l end
        local done = walk[c] == j and walk[c + 1] == k
        local open = c == S.room and walk[c] == j and isIn(choose, k)
        local x1, y1 = mapXY(c, j)
        local x2, y2 = mapXY(c + 1, k)
        l:SetStartPoint("TOPLEFT", panel, x1, -y1)
        l:SetEndPoint("TOPLEFT", panel, x2, -y2)
        if done then l:SetColorTexture(1, 0.82, 0.35, 1); l:SetThickness(3)
        elseif open then l:SetColorTexture(0.91, 0.78, 0.47, 1); l:SetThickness(2.5)
        else l:SetColorTexture(0.35, 0.29, 0.18, 0.7); l:SetThickness(1.5) end
        l:Show()
      end
    end
  end
  for i = li + 1, #mapLines do mapLines[i]:Hide() end
  local di = 0
  for c, col in ipairs(S.map) do
    for j, nd in ipairs(col) do
      di = di + 1
      local d = mapDots[di]
      if not d then
        d = CreateFrame("Button", nil, panel.map)
        d.glow = glow(d, "BACKGROUND")
        d.glow:SetPoint("CENTER")
        d.glow:SetVertexColor(1, 0.82, 0.35)
        d.ring = tex(d, "BORDER", "ui_circle")
        d.ring:SetAllPoints()
        d.inner = tex(d, "ARTWORK", "ui_circle")
        d.inner:SetPoint("TOPLEFT", 2, -2)
        d.inner:SetPoint("BOTTOMRIGHT", -2, 2)
        d.inner:SetVertexColor(0.05, 0.04, 0.035)
        d.icon = tex(d, "OVERLAY")
        d.icon:SetPoint("CENTER")
        d:SetScript("OnClick", function(self) if self.can then game:Go(self.j) end end)
        mapDots[di] = d
      end
      local boss = nd.k == "boss"
      local sz, ic = boss and 40 or 30, boss and 28 or 20
      local here = c == S.room and walk[c] == j
      local done = walk[c] == j and c < S.room
      local can = c == S.room + 1 and S.screen == "map" and isIn(choose, j)
      local past = c < S.room and not done
      d:SetSize(sz, sz)
      d:ClearAllPoints()
      local x, y = mapXY(c, j)
      d:SetPoint("CENTER", panel, "TOPLEFT", x, -y)
      d.icon:SetSize(ic, ic)
      pic(d.icon, C.DOORS[nd.k].icon)
      if here then d.ring:SetVertexColor(1, 0.82, 0.35) elseif can then d.ring:SetVertexColor(0.91, 0.78, 0.47) else d.ring:SetVertexColor(0.45, 0.36, 0.18) end
      d.glow:SetShown(here or can)
      d.glow:SetSize(sz * 1.8, sz * 1.8)
      d.can, d.j, d.pulse = can, j, can
      d:SetAlpha(past and 0.3 or (done or can or here) and 1 or 0.72)
      local name = boss and (c == 6 and "Crypt drake" or (C.King():gsub("^The ", ""))) or C.DOORS[nd.k].name
      local text = boss and (c == 6 and "A boss fight. Wins a charm and a rare card." or "The last fight. Win it and you are out!") or C.DOORS[nd.k].text
      tipOn(d, head(("Room %d: %s"):format(c, name), text .. (can and "\n|cffffd25aClick to go here.|r" or "")))
      d:Show()
    end
  end
  hideFrom(mapDots, di)
end

local function drawPanel()
  local f = S.f
  panel.fight:SetShown(f ~= nil)
  panel.map:SetShown(f == nil and S.map ~= nil)
  if f then
    panel.mana:SetText(f.mana .. "/3")
    panel.pileText:SetText(("%d to draw\n%d used"):format(#f.draw, #f.disc))
    local n = #f.draw
    for k, t in ipairs(panel.pileCards) do t:SetShown(k == 1 or n >= k * 3 - 2) end
    panel.pileCards[1]:SetAlpha(n > 0 and 1 or 0.3) -- an empty pile: just a faint card
    local n = #f.hand
    local step = n > 1 and math.min(108, (494 - 104) / (n - 1)) or 0
    local start = 98 + (494 - (step * (n - 1) + 104)) / 2
    for i, c in ipairs(f.hand) do
      local b = handCards[i]
      if not b then
        b = newCard(panel.fight)
        b:SetScript("OnClick", function(self) game:ClickCard(self.slot) end)
        b:SetScript("OnEnter", function(self) self.hover = true; self:Place() end)
        b:SetScript("OnLeave", function(self) self.hover = false; self:Place() end)
        function b:Place()
          self:ClearAllPoints()
          self:SetPoint("TOPLEFT", panel, "TOPLEFT", self.x, -((self.sel and 12 or 28) - (self.hover and 14 or 0)))
          self:SetFrameLevel(panel.fight:GetFrameLevel() + 1 + self.slot + ((self.hover or self.sel) and 20 or 0))
        end
        handCards[i] = b
      end
      local d = C.CARDS[c.id]
      b.slot, b.x, b.sel = i, start + (i - 1) * step, c.uid == sel
      fillCard(b, c, { dim = C.Cost(c) > f.mana or (d.cost < 0 and c.id ~= "omen"), sel = b.sel })
      b:Place()
    end
    hideFrom(handCards, n)
    panel.endTurn.label:SetText(busy and "Monsters move..." or "End turn")
    ns.Gild(panel.endTurn, not busy)
    local max = C.MaxDares()
    local used = f.dared >= max
    panel.blood.title:SetText("Blood mana" .. (max > 1 and (" (%d left)"):format(max - f.dared) or ""))
    panel.blood.text:SetText(used and "Used this turn" or ("Pay %d health for 1 extra mana."):format(C.BloodCost()))
    panel.blood:SetAlpha(used and 0.5 or 1)
    if used then panel.blood.edge:SetColorTexture(0.42, 0.23, 0.23) else panel.blood.edge:SetColorTexture(0.88, 0.35, 0.35) end
    aim:SetShown(sel ~= nil)
  elseif S.map then
    panel.stats:SetText(("%d cards  -  %d monsters beaten  -  %d blood mana"):format(#S.deck, S.stats.kills, S.stats.dares))
    drawMap()
  end
end

local function drawBanner()
  local f = S.f
  if f and f.chain >= 1 and f.chainKind ~= "curse" and not sel then
    local k = C.ChainBonus(f.chainKind) and f.chainKind
    local more = C.Has("chain") and 75 or 50
    banner.title:SetText(("Chain: %d %s in a row"):format(f.chain, f.chainKind))
    banner.text:SetText(k and ({ red = "The next red card hits " .. more .. "% harder", blue = "The next blue card blocks " .. more .. "% more", green = "The next green card is free" })[k]
      or ("One more %s card and the chain starts"):format(f.chainKind))
    banner:SetSize(math.max(banner.title:GetStringWidth(), banner.text:GetStringWidth()) + 28, 40)
    banner:Show()
  else banner:Hide() end
end

local function drawScene()
  local f = S.f
  heroBox:SetShown(S.screen ~= "hero")
  local r = (f or S.screen ~= "map") and math.max(1, S.room) or S.room + 1
  setZone(S.hero and C.Zone(math.min(r, C.ROOMS)) or "catacombs")
  hero.look = S.hero and lookOf(S.hero) or nil
  if f then setBars(hero.bars, 195, 292, 140, S.hp, S.max, "You", f.block, { weak = f.weak, poison = f.poison, thorns = C.Spikes(), rage = f.rage })
  else hero.bars:Hide() end
  if f then
    for i, e in ipairs(f.foes) do
      local u = units[i]
      if not u then u = newUnit(); units[i] = u end
      if e.hp > 0 then placeFoe(u, i, e, #f.foes) else u:Hide(); u.bars:Hide(); u.intent:Hide() end
    end
  end
  for i = (f and #f.foes or 0) + 1, #units do units[i]:Hide(); units[i].bars:Hide(); units[i].intent:Hide() end
  drawBanner()
end

-- ---------------------------------------------------------------- the screens over the scene
local screens, build, fill = {}, {}, {}
local current
local function h2(parent, size)
  local t = ns.Text(parent, size or 20, "CENTER")
  color(t, GOLD)
  return t
end
local function door(parent, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.edge = ns.Rect(b, "BACKGROUND", 0.45, 0.36, 0.18)
  b.edge:SetAllPoints()
  b.fill = ns.Rect(b, "BORDER", 0.13, 0.1, 0.075)
  b.fill:SetPoint("TOPLEFT", 1, -1)
  b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  ns.Rect(b, "HIGHLIGHT", 1, 0.82, 0.35, 0.1):SetAllPoints()
  b:SetScript("OnClick", onClick)
  return b
end

function build.hero(f)
  local t = h2(f); t:SetPoint("TOP", 0, -14); t:SetText("Choose your hero")
  local s = ns.Text(f, 13, "CENTER"); s:SetPoint("TOP", 0, -40); color(s, DIM)
  s:SetText("Each hero has their own health, starting cards and one special skill.")
  f.doors = {}
  for i, id in ipairs(C.HERO_ORDER) do
    local H = C.HEROES[id]
    local d = door(f, 180, 430, function() game:NewRun(id) end)
    d:SetPoint("TOPLEFT", (W - (4 * 180 + 3 * 16)) / 2 + (i - 1) * 196, -72)
    d.pic = tex(d, "ARTWORK", "h_" .. id, 174, 220)
    d.id = id
    local n = ns.Text(d, 15, "CENTER"); n:SetPoint("TOP", 0, -252); color(n, GOLD); n:SetText(H.name)
    local hp = ns.Text(d, 12, "CENTER"); hp:SetPoint("TOP", 0, -276); hp:SetTextColor(1, 0.6, 0.54); hp:SetText(H.hp .. " health")
    local sk = ns.Text(d, 12, "CENTER"); sk:SetPoint("TOP", 0, -300); sk:SetWidth(160); color(sk, GOLD); sk:SetText(H.skill)
    local cards = {}
    for _, c in ipairs(H.deck) do cards[#cards + 1] = c[2] .. " " .. C.CARDS[c[1]].name end
    local cd = ns.Text(d, 11, "CENTER"); cd:SetPoint("TOP", 0, -346); cd:SetWidth(160); color(cd, DIM); cd:SetText(table.concat(cards, ", "))
    f.doors[i] = d
  end
end
function build.map(f)
  f.shade = ns.Rect(f, "BACKGROUND", 0.03, 0.024, 0.016, 0.55)
  f.shade:SetPoint("TOPLEFT"); f.shade:SetPoint("TOPRIGHT"); f.shade:SetHeight(66)
  f.title = h2(f); f.title:SetPoint("TOP", 0, -14)
  f.sub = ns.Text(f, 13, "CENTER"); f.sub:SetPoint("TOP", 0, -40)
end
function build.reward(f)
  f.title = h2(f, 22); f.title:SetPoint("TOP", 0, -12); f.title:SetText("Victory!")
  -- What you won, in plaques: gold always, a charm after a strong monster or the drake.
  f.goldBox = box(f, GOLD, { 0.11, 0.09, 0.07 })
  f.goldBox:SetSize(150, 62)
  tex(f.goldBox, "ARTWORK", "i_coin", 36, 36):SetPoint("LEFT", 14, 0)
  f.goldText = ns.Text(f.goldBox, 18); f.goldText:SetPoint("LEFT", 58, 0); color(f.goldText, GOLD)
  f.charmBox = box(f, GOLD, { 0.16, 0.12, 0.06 })
  f.charmBox:SetSize(450, 62)
  f.charmGlow = glow(f.charmBox, "ARTWORK"); f.charmGlow:SetSize(78, 78); f.charmGlow:SetPoint("CENTER", f.charmBox, "LEFT", 34, 0)
  f.charmGlow:SetVertexColor(1, 0.8, 0.3)
  f.charmIcon = tex(f.charmBox, "OVERLAY", nil, 44, 44); f.charmIcon:SetPoint("CENTER", f.charmBox, "LEFT", 34, 0)
  f.charmName = ns.Text(f.charmBox, 16); f.charmName:SetPoint("TOPLEFT", 66, -9); color(f.charmName, GOLD)
  f.charmTag = ns.Text(f.charmBox, 11, "RIGHT"); f.charmTag:SetPoint("TOPRIGHT", -10, -9); f.charmTag:SetTextColor(0.6, 0.85, 1); f.charmTag:SetText("New charm!")
  f.charmText = ns.Text(f.charmBox, 12); f.charmText:SetPoint("TOPLEFT", 66, -31); f.charmText:SetJustifyH("LEFT")
  f.charmText:SetTextColor(0.92, 0.88, 0.8)
  f.sub = ns.Text(f, 13, "CENTER"); f.sub:SetPoint("TOP", 0, -114); f.sub:SetWidth(700); color(f.sub, DIM)
  f.sub:SetText("|cffffd25aPick a card for your deck|r, or skip: a small deck is easier to control.")
  f.cards, f.rare = {}, {}
  for i = 1, 3 do
    local b = newCard(f)
    b:SetScale(1.15)
    local x = (W - (3 * 120 + 2 * 14)) / 2 + (i - 1) * 134 -- three cards of 104 x 1.15, centred
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x / 1.15, -136 / 1.15)
    b:SetScript("OnClick", function(self) game:Take(self.id) end)
    f.cards[i] = b
    f.rare[i] = ns.Text(f, 12, "CENTER")
    f.rare[i]:SetPoint("TOP", f, "TOPLEFT", x + 60, -314)
  end
  button(f, 100, 28, "Skip", function() game:Do("skip") end):SetPoint("TOP", 0, -336)
end
local function animateReward(f) -- the new charm shines
  if not f.charmBox:IsShown() then return end
  local p = 0.5 + 0.5 * math.sin(clock * 3)
  f.charmGlow:SetAlpha(0.35 + 0.45 * p)
  f.charmGlow:SetSize(70 + 14 * p, 70 + 14 * p)
end
function build.camp(f)
  tex(f, "ARTWORK", "i_camp", 110, 110):SetPoint("TOP", 0, -12)
  local t = h2(f); t:SetPoint("TOP", 0, -126); t:SetText("A quiet campfire")
  local s = ns.Text(f, 13, "CENTER"); s:SetPoint("TOP", 0, -152); color(s, DIM); s:SetText("Do one thing before you move on.")
  local function opt(icon, title, w, h, what)
    local d = door(f, 170, 175, function() game:Do(what) end)
    tex(d, "ARTWORK", icon, w, h):SetPoint("TOP", 0, -16 - (50 - h) / 2)
    local n = ns.Text(d, 15, "CENTER"); n:SetPoint("TOP", 0, -76); color(n, GOLD); n:SetText(title)
    d.text = ns.Text(d, 12, "CENTER"); d.text:SetPoint("TOP", 0, -100); d.text:SetWidth(150); color(d.text, DIM)
    return d
  end
  f.rest = opt("i_heartc", "Rest", 50, 50, "rest")
  f.upg = opt("i_sword", "Sharpen", 50, 50, "upg")
  f.upg.text:SetText("Make one card better.")
  f.cleanse = opt("c_curse", "Cleanse", 60, 40, "cleanse")
  f.cleanse.text:SetText("Get rid of a Bad omen.")
end
function build.grid(f) -- pick a card to sharpen or to take out, or look at your deck
  f.title = h2(f, 18); f.title:SetPoint("TOPLEFT", 20, -16)
  f.back = button(f, 100, 28, "Back", function() game:Do("back") end)
  f.back:SetPoint("TOPRIGHT", -20, -14)
  f.cards, f.first = {}, 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, way) self.first = math.max(0, self.first - way); refresh() end)
  f.more = ns.Text(f, 12, "CENTER"); f.more:SetPoint("BOTTOM", 0, 6); color(f.more, DIM)
end
function build.chest(f)
  local b = box(f, GOLD, { 0.11, 0.09, 0.07 })
  b:SetSize(300, 250); b:SetPoint("TOPLEFT", 257, -128)
  tex(b, "ARTWORK", "i_chest", 80, 80):SetPoint("TOP", 0, -14)
  local t = h2(b); t:SetPoint("TOP", 0, -98); t:SetText("An old chest")
  f.text = ns.Text(b, 13, "CENTER"); f.text:SetPoint("TOP", 0, -126); f.text:SetWidth(270)
  button(b, 100, 28, "Go on", function() game:Do("next") end, true):SetPoint("BOTTOM", 0, 12)
end
function build.shop(f)
  f.lady = tex(f, "ARTWORK", "merchant", 180, 350)
  f.wisps = {}
  for k = 1, 2 do
    local w = { halo = glow(f, "ARTWORK"), l = tex(f, "OVERLAY", "ff_wing"), r = tex(f, "OVERLAY", "ff_wing"), body = tex(f, "OVERLAY", "ff_body") }
    w.halo:SetVertexColor(0.24, 0.59, 1)
    w.l:SetTexCoord(1, 0, 0, 1)
    f.wisps[k] = w
  end
  f.motes = {}
  f.say = box(f, { 0.35, 0.48, 0.66 }, { 0.11, 0.094, 0.14 })
  f.say:SetSize(170, 70); f.say:SetPoint("TOPLEFT", 34, -96)
  f.line = ns.Text(f.say, 12, "CENTER"); f.line:SetPoint("CENTER"); f.line:SetWidth(150); f.line:SetTextColor(0.78, 0.86, 1)
  local t = h2(f); t:SetPoint("TOPLEFT", 226, -22); t:SetText("The merchant")
  f.gold = ns.Text(f, 13); f.gold:SetPoint("TOPLEFT", 226, -48); color(f.gold, DIM)
  button(f, 110, 30, "Leave", function() game:Do("next") end, true):SetPoint("TOPRIGHT", -20, -22)
  f.cards, f.buy = {}, {}
  for i = 1, 3 do
    local c = newCard(f); c:SetPoint("TOPLEFT", 226 + (i - 1) * 124, -96)
    c:SetScript("OnClick", function() game:Buy(i) end)
    f.cards[i] = c
    f.buy[i] = button(f, 104, 26, "", function() game:Buy(i) end)
    f.buy[i]:SetPoint("TOPLEFT", 226 + (i - 1) * 124, -256)
  end
  f.charm = box(f, GOLD, { 0.11, 0.09, 0.07 })
  f.charm:SetSize(180, 150); f.charm:SetPoint("TOPLEFT", 610, -96)
  f.charm.icon = tex(f.charm, "ARTWORK", nil, 50, 50); f.charm.icon:SetPoint("TOP", 0, -8)
  f.charm.name = ns.Text(f.charm, 13, "CENTER"); f.charm.name:SetPoint("TOP", 0, -64); color(f.charm.name, GOLD)
  f.charm.text = ns.Text(f.charm, 11, "CENTER"); f.charm.text:SetPoint("TOP", 0, -84); f.charm.text:SetWidth(164); color(f.charm.text, DIM)
  f.charmBuy = button(f, 180, 26, "", function() game:BuyCharm() end)
  f.charmBuy:SetPoint("TOPLEFT", 610, -256)
  f.remove = box(f, GOLD, { 0.11, 0.09, 0.07 })
  f.remove:SetSize(564, 70); f.remove:SetPoint("TOPLEFT", 226, -306)
  tex(f.remove, "ARTWORK", "c_curse", 60, 40):SetPoint("TOPLEFT", 14, -14)
  local rt = ns.Text(f.remove, 13); rt:SetPoint("TOPLEFT", 90, -14); color(rt, GOLD); rt:SetText("Get rid of a card")
  local rx = ns.Text(f.remove, 12); rx:SetPoint("TOPLEFT", 90, -36); color(rx, DIM); rx:SetText("Take any card out of your deck, curses too. Once per visit.")
  f.removeBuy = button(f.remove, 126, 30, "", function() game:Do("remove") end)
  f.removeBuy:SetPoint("TOPLEFT", 424, -20)
end
build["end"] = function(f)
  local b = box(f, GOLD, { 0.11, 0.09, 0.07 })
  b:SetSize(420, 272); b:SetPoint("TOPLEFT", 197, -112)
  f.icon = tex(b, "ARTWORK", nil, 80, 80); f.icon:SetPoint("TOP", 0, -14)
  f.title = h2(b); f.title:SetPoint("TOP", 0, -100)
  f.text = ns.Text(b, 13, "CENTER"); f.text:SetPoint("TOP", 0, -128); f.text:SetWidth(390)
  f.stats = ns.Text(b, 12, "CENTER"); f.stats:SetPoint("TOP", f.text, "BOTTOM", 0, -10); f.stats:SetWidth(390); color(f.stats, DIM)
  f.newrun = button(b, 120, 32, "New run", function() game:Do("newrun") end, true)
  f.newrun:SetPoint("BOTTOM", 0, 16)
  f.deeper = button(b, 150, 32, "Go deeper", function() game:Do("deeper") end, true)
  f.deeper:SetPoint("BOTTOMLEFT", f.deeper:GetParent(), "BOTTOM", 10, 16)
end

function fill.hero(f) -- the heroes breathe while you choose
  for i, d in ipairs(f.doors) do
    local idle = IDLE_HERO[d.id]
    local b = 0.5 - 0.5 * math.cos((clock + i * 0.7) * 6.283 / idle[1])
    -- the look you use for this hero (weapon or set), at the size of the plain picture
    local k = lookOf(d.id)
    local name = k and k.img or "h_" .. d.id
    if d.pic.name ~= name then pic(d.pic, name); d.pic.name = name end
    local s = 174 / 300
    local w, h = (k and k.w or 300) * s, (k and k.h or 380) * s
    local shift = k and (k.w / 2 - k.ox) * s or 0 -- the hero stands at ox in a look's picture, not in its middle
    d.pic:SetSize(w * (1 + idle[2] * b), h * (1 + idle[3] * b))
    d.pic:ClearAllPoints()
    d.pic:SetPoint("BOTTOM", d, "TOP", shift, -240)
  end
end
function fill.map(f)
  local boss = S.map[S.room + 1][S.opts[1]].k == "boss"
  local first = C.Act() == 1 and "The crypt door creaks open" or C.Act() == 2 and "The Deep Crypt opens below you" or C.ActName() .. ": deeper than anyone has been"
  local bossName = S.room + 1 <= 6 and C.MON[C.Boss(6)].name or C.King()
  if not bossName:find("^The ") then bossName = "The " .. bossName end
  f.title:SetText(S.room == 0 and first or boss and bossName .. " waits" or "Choose your next room")
  f.sub:SetText((C.Act() > 1 and ("%s, room %d of %d."):format(C.ActName(), S.room + 1, C.ROOMS) or ("Room %d of %d."):format(S.room + 1, C.ROOMS)) .. " Click a glowing spot on the map below.")
end
local RARE_COLOR = { common = "c9bd9f", uncommon = "9ad86a", rare = "7ab8ff" }
function fill.reward(f)
  local rw = S.reward
  f.goldText:SetText(("+%d gold"):format(rw.gold))
  local d = rw.charm and C.CHARMS[rw.charm]
  f.charmBox:SetShown(d ~= nil)
  f.goldBox:ClearAllPoints(); f.charmBox:ClearAllPoints()
  if d then
    pic(f.charmIcon, d.icon)
    f.charmName:SetText(d.name)
    -- The panel is only as wide as its text needs: short charms get a short panel, long ones wrap.
    f.charmText:SetWidth(372)
    f.charmText:SetText(d.text)
    local need = math.max(f.charmText:GetStringWidth(), f.charmName:GetStringWidth() + 16 + f.charmTag:GetStringWidth())
    local cw = math.max(280, math.min(450, math.ceil(66 + need + 14)))
    f.charmBox:SetWidth(cw)
    f.charmText:SetWidth(cw - 78)
    local w = 150 + 12 + cw
    local h = math.max(62, math.ceil(31 + f.charmText:GetStringHeight() + 9))  -- grow to fit the text
    f.goldBox:SetHeight(h); f.charmBox:SetHeight(h)
    f.goldBox:SetPoint("TOPLEFT", (W - w) / 2, -40)
    f.charmBox:SetPoint("TOPLEFT", (W - w) / 2 + 162, -40)
    f.sub:ClearAllPoints(); f.sub:SetPoint("TOP", 0, -(40 + h + 7))
    animateReward(f)
  else
    f.goldBox:SetHeight(62)
    f.goldBox:SetPoint("TOP", 0, -40)
    f.sub:ClearAllPoints(); f.sub:SetPoint("TOP", 0, -109)
  end
  for i, id in ipairs(rw.cards) do
    f.cards[i].id = id
    fillCard(f.cards[i], { id = id })
    local r = C.CARDS[id].r
    f.rare[i]:SetText(r:sub(1, 1):upper() .. r:sub(2))
    f.rare[i]:SetTextColor(rgb(RARE_COLOR[r] or "c9bd9f"))
  end
end
function fill.camp(f)
  local curses = 0
  for _, c in ipairs(S.deck) do if c.id == "omen" then curses = curses + 1 end end
  local heal = math.floor(S.max * 0.3 + 0.5)
  f.rest.text:SetText(("Heal %d health."):format(math.min(heal, S.max - S.hp)))
  f.rest:ClearAllPoints(); f.rest:SetPoint("TOPLEFT", curses > 0 and 118 or 230, -192)
  f.upg:ClearAllPoints(); f.upg:SetPoint("TOPLEFT", curses > 0 and 322 or 414, -192)
  f.cleanse:ClearAllPoints(); f.cleanse:SetPoint("TOPLEFT", 526, -192)
  f.cleanse:SetShown(curses > 0)
end
function fill.grid(f)
  local sc = S.screen
  local list = {}
  if sc == "pileview" then
    for _, c in ipairs(S.f.draw) do list[#list + 1] = c end
    table.sort(list, function(a, b) return a.id < b.id end)
  else
    for _, c in ipairs(S.deck) do if sc ~= "upgrade" or (not c.up and C.CARDS[c.id].cost >= 0) then list[#list + 1] = c end end
  end
  f.title:SetText(sc == "upgrade" and "Pick a card to make better" or sc == "remove" and "Pick a card to get rid of" or sc == "pileview" and "Still to draw this fight (in no order)" or "Your deck: " .. #S.deck .. " cards")
  f.back.label:SetText((sc == "upgrade" or sc == "remove") and "Back" or "Close")
  local per, rows, scale = 8, 3, 0.82
  local lines = math.ceil(#list / per)
  f.first = math.max(0, math.min(f.first, lines - rows))
  local n = 0
  for i = f.first * per + 1, math.min(#list, (f.first + rows) * per) do
    n = n + 1
    local b = f.cards[n]
    if not b then
      b = newCard(f)
      b:SetScale(scale)
      b:SetScript("OnClick", function(self) game:PickCard(self.uid) end)
      b:SetScript("OnEnter", function(self) if self.tip then showTip(self) end end)
      b:SetScript("OnLeave", hideTip)
      f.cards[n] = b
    end
    local c = list[i]
    b.uid = c.uid
    fillCard(b, c)
    local better = { id = c.id, up = true }
    local cost = C.Cost(better) ~= C.Cost({ id = c.id }) and ("\n|cff7fdc6fCosts %d mana instead of %d.|r"):format(C.Cost(better), C.Cost({ id = c.id })) or ""
    b.tip = sc == "upgrade" and head("Becomes", C.Text(better) .. cost) or nil
    local k = n - 1
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", (22 + (k % per) * 96) / scale, -(58 + math.floor(k / per) * 132) / scale)
  end
  hideFrom(f.cards, n)
  f.more:SetText(lines > rows and "Scroll with the mouse wheel to see more." or "")
end
function fill.chest(f)
  local c = S.chest
  f.text:SetText(("You find |cffffd25a%d gold|r."):format(c.gold) .. (c.charm and ("\n\nAnd a charm: |cffffd25a%s|r\n%s"):format(C.CHARMS[c.charm].name, C.CHARMS[c.charm].text) or "\n\nNo charm this time."))
end
function fill.shop(f)
  local s = S.shop
  -- a price on a buy button; with the Merchant's seal, the old price comes first in grey, struck through
  local function price(btn, base, done)
    if not btn.strike then
      local over = CreateFrame("Frame", nil, btn) -- its own layer above the button, so the line is drawn over the number
      over:SetAllPoints(btn)
      over:SetFrameLevel(btn:GetFrameLevel() + 5)
      btn.strike = over:CreateTexture(nil, "OVERLAY", nil, 7)
      btn.strike:SetColorTexture(0.9, 0.3, 0.25, 0.95)
      btn.strike:SetHeight(1.5)
      btn.meas = btn:CreateFontString(nil, "OVERLAY")
      btn.meas:SetFont(btn.label:GetFont())
      btn.meas:Hide()
    end
    local now = C.Price(base)
    if done or now == base then
      btn.label:SetText(done or (now .. " gold"))
      btn.strike:Hide()
      return
    end
    btn.label:SetText(("|cff8a8070%d|r  %d gold"):format(base, now))
    btn.meas:SetText(("%d  %d gold"):format(base, now)) -- measured without the colour codes
    local all = btn.meas:GetStringWidth()
    btn.meas:SetText(tostring(base))
    local old = btn.meas:GetStringWidth()
    btn.strike:ClearAllPoints()
    -- from the label's own middle: the line runs exactly over the old number, a pixel past each end, at the middle of the digits
    btn.strike:SetPoint("LEFT", btn.label, "CENTER", -all / 2 - 1, 0) -- tied to the text itself, so every button lines up the same
    btn.strike:SetWidth(old + 2)
    btn.strike:Show()
  end
  f.line:SetText('"' .. s.line .. '"')
  f.gold:SetText(("You have |cffffd25a%d gold|r."):format(S.gold))
  for i, it in ipairs(s.cards) do
    fillCard(f.cards[i], { id = it.id })
    f.cards[i]:SetAlpha(it.sold and 0.25 or 1)
    price(f.buy[i], it.price, it.sold and "Sold")
    f.buy[i]:SetOn(not it.sold and S.gold >= C.Price(it.price))
  end
  f.charm:SetShown(s.charm ~= nil)
  f.charmBuy:SetShown(s.charm ~= nil)
  if s.charm then
    local d = C.CHARMS[s.charm]
    pic(f.charm.icon, d.icon)
    f.charm.name:SetText(d.name)
    f.charm.text:SetText(d.text)
    f.charm:SetAlpha(s.charmSold and 0.3 or 1)
    price(f.charmBuy, C.CHARM_PRICE, s.charmSold and "Sold")
    f.charmBuy:SetOn(not s.charmSold and S.gold >= C.Price(C.CHARM_PRICE))
  end
  f.remove:SetAlpha(s.removed and 0.3 or 1)
  price(f.removeBuy, C.REMOVE_PRICE, s.removed and "Done")
  f.removeBuy:SetOn(not s.removed and S.gold >= C.Price(C.REMOVE_PRICE))
end
local function animateLady(f) -- she breathes; her fireflies hover and drop sparks
  local b = 0.5 - 0.5 * math.cos(clock * 6.283 / 4)
  f.lady:SetSize(180 * (1 + 0.012 * b), 350 * (1 + 0.025 * b))
  f.lady:ClearAllPoints()
  f.lady:SetPoint("BOTTOM", f, "TOPLEFT", 108, -512)
  for k, w in ipairs(f.wisps) do
    local x = 18 + (k == 2 and 140 or 40) + math.sin(clock * 0.9 + k * 2) * 2
    local y = 162 + 70 + math.sin(clock * 1.7 + k * 1.3) * 4
    local flap = math.abs(math.sin(clock * 40 + k))
    w.body:SetSize(26, 26); at(w.body, f, x, y)
    w.l:SetSize(26, 26 * (0.35 + 0.65 * flap)); at(w.l, f, x - 6, y - 3)
    w.r:SetSize(26, 26 * (0.35 + 0.65 * flap)); at(w.r, f, x + 6, y - 3)
    local g = 0.5 - 0.5 * math.cos(clock * 6.283 / 1.8)
    w.halo:SetSize(44 * (1 - 0.15 * g), 44 * (1 - 0.15 * g)); at(w.halo, f, x, y + 6)
    w.halo:SetAlpha(0.9 - 0.4 * g)
    if math.random() < 0.05 then
      local m
      for _, q in ipairs(f.motes) do if not q.on then m = q end end
      if not m then m = glow(f, "OVERLAY", "fx_dot"); m:SetVertexColor(0.85, 0.95, 1); m:SetSize(6, 6); f.motes[#f.motes + 1] = m end
      m.on, m.x, m.y, m.t, m.vx, m.vy, m.L = true, x + rnd() * 8, y + 10, clock, rnd() * 10, 20 + math.random() * 16, 1.4 + math.random() * 0.8
      m:Show()
    end
  end
  for _, m in ipairs(f.motes) do
    if m.on then
      local p = (clock - m.t) / m.L
      if p >= 1 then m.on = false; m:Hide()
      else at(m, f, m.x + m.vx * p, m.y + m.vy * p); m:SetAlpha(0.9 * (1 - p)) end
    end
  end
end
fill["end"] = function(f)
  local won = S.screen == "won"
  local b = best()
  pic(f.icon, won and "i_boss" or "i_grave")
  local act = C.Act()
  f.title:SetText(won and "You beat " .. (C.King():gsub("^The ", "the ")) .. "!" or "The crypt got you")
  if won then
    f.text:SetText(act == 1 and "The win is yours. Leave with " .. S.gold .. " gold, or take your deck down into the Deep Crypt."
      or act == 2 and "The Deep Crypt is beaten! Leave, or keep going: every act after this is harder."
      or C.ActName(act) .. " is beaten. Leave, or go deeper still.")
  else
    f.text:SetText(act > 1 and ("You reached %s, room %d of %d."):format(C.ActName(act), S.room, C.ROOMS) or ("You reached room %d of %d."):format(S.room, C.ROOMS))
  end
  f.deeper:SetShown(won)
  f.deeper.label:SetText(act == 1 and "Go deeper" or "Keep going")
  f.newrun:ClearAllPoints()
  if won then f.newrun:SetPoint("BOTTOMRIGHT", f.newrun:GetParent(), "BOTTOM", -10, 16); f.newrun.label:SetText("Leave")
  else f.newrun:SetPoint("BOTTOM", 0, 16); f.newrun.label:SetText("New run") end
  f.stats:SetText(("%d monsters beaten - %d cards - %d blood mana - best: room %d%s"):format(S.stats.kills, #S.deck, S.stats.dares, b.room,
    (b.wins > 0 and (", won %d time%s"):format(b.wins, b.wins > 1 and "s" or "") or "") .. ((b.depth or 0) > C.ROOMS and (", deepest: " .. C.ActName(math.ceil(b.depth / C.ROOMS))) or "")))
end

local SCREEN_OF = { hero = "hero", map = "map", reward = "reward", camp = "camp", upgrade = "grid", remove = "grid", deckview = "grid", pileview = "grid", chest = "chest", shop = "shop", lost = "end", won = "end" }
local function drawOver()
  local name = SCREEN_OF[S.screen]
  if name == "map" and not S.opts then name = nil end
  if name and not screens[name] then
    local parent = name == "map" and fxLayer.top or over
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(name == "map" and scene or over)
    build[name](f)
    screens[name] = f
  end
  if name then fill[name](screens[name]) end
  current = name
  for k, s in pairs(screens) do s:SetShown(k == name) end
  over:SetShown(name ~= nil and name ~= "map")
end

refresh = function()
  if not S then return end
  if tip then tip:Hide() end
  drawInfo()
  drawScene()
  drawPanel()
  drawOver()
end

-- ---------------------------------------------------------------- what the player does
local prev -- the screen to go back to from the deck
local sure = -9
local function after_change()
  S = C.State()
  save()
  ns.CheckAchievements()
  refresh()
end
function game:NewRun(id)
  C.NewRun(id)
  sel, busy, steps = nil, false, nil
  after_change()
end
function game:Go(j)
  if busy or S.screen ~= "map" then return end
  sel = nil
  C.Go(j)
  after_change()
end
function game:ClickCard(i)
  if busy or S.screen ~= "fight" then return end
  local f = S.f
  local c = f.hand[i]
  if not c then return end
  if C.CARDS[c.id].cost < 0 and c.id ~= "omen" then say("This card can't be played"); return end
  if C.Cost(c) > f.mana then say("Not enough mana"); return end
  if C.NeedsTarget(i) then
    sel = sel ~= c.uid and c.uid or nil
    refresh()
    return
  end
  self:PlayCard(i)
end
function game:PlayCard(i, target)
  sel = nil
  local ok, why = C.Play(i, target)
  if not ok and why then say(why) end
  after_change()
end
function game:ClickFoe(i)
  if busy or not S.f or not sel or not i then return end
  for k, c in ipairs(S.f.hand) do if c.uid == sel then self:PlayCard(k, i); return end end
  sel = nil
end
function game:EndTurn()
  if busy or not S.f then return end
  busy, sel = true, nil
  steps, stepAt = C.EndTurn(), clock
  steps.i = 0
  refresh()
end
local function runSteps()
  if not steps or clock < stepAt then return end
  steps.i = steps.i + 1
  local step = steps[steps.i]
  local done = not step or step()
  if done or steps.i >= #steps then busy, steps = false, nil end
  stepAt = clock + 0.45
  after_change()
end
function game:Take(id) C.Take(id); after_change() end
function game:Buy(i) if C.Buy(i) then after_change() end end
function game:BuyCharm() if C.BuyCharm() then after_change() end end
function game:PickCard(uid)
  if S.screen == "upgrade" then C.Sharpen(uid)
  elseif S.screen == "remove" then C.Remove(uid) end
  after_change()
end
function game:Do(what)
  local grid = screens.grid
  if what == "skip" then C.Skip()
  elseif what == "next" then C.NextRoom()
  elseif what == "rest" then C.Rest()
  elseif what == "upg" then S.screen = "upgrade"; if grid then grid.first = 0 end
  elseif what == "cleanse" then C.Cleanse()
  elseif what == "remove" then
    if S.shop.removed or S.gold < C.Price(C.REMOVE_PRICE) then return end
    S.screen = "remove"; if grid then grid.first = 0 end
  elseif what == "back" then
    if S.screen == "upgrade" then S.screen = "camp" elseif S.screen == "remove" then S.screen = "shop" else S.screen = prev or (S.f and "fight" or "map") end
    prev = nil
  elseif what == "deck" or what == "pile" then
    if busy or S.screen == "hero" or (what == "pile" and not S.f) then return end
    if S.screen ~= "deckview" and S.screen ~= "pileview" then prev = S.screen end
    S.screen = what == "deck" and "deckview" or "pileview"
    if grid then grid.first = 0 end
  elseif what == "newrun" then
    if S.screen ~= "lost" and S.screen ~= "won" and S.room > 0 and clock - sure > 2.5 then
      sure = clock
      say("Click New run again to give up this run")
      return
    end
    C.ChooseHero()
    busy, steps, sel = false, nil, nil
  elseif what == "deeper" then
    C.Deeper()
  end
  after_change()
end

-- ---------------------------------------------------------------- building the game
local function buildInfo()
  info = CreateFrame("Frame", nil, root)
  info:SetPoint("TOPLEFT", 2, -2)
  info:SetSize(W - 4, 24)
  info.heart = tex(info, "ARTWORK", "i_heartc", 18, 18); info.heart:SetPoint("LEFT", 0, 0)
  info.hp = ns.Text(info, 14); info.hp:SetPoint("LEFT", 22, 0)
  info.coin = tex(info, "ARTWORK", "i_coin", 16, 16); info.coin:SetPoint("LEFT", 100, 0)
  info.gold = ns.Text(info, 14); info.gold:SetPoint("LEFT", 120, 0); color(info.gold, GOLD)
  info.room = ns.Text(info, 13); info.room:SetPoint("LEFT", 206, 0); color(info.room, DIM)
  info.deck = button(info, 78, 22, "Your deck", function() game:Do("deck") end)
  info.deck:SetPoint("LEFT", 354, 0)
  info.new = button(info, 78, 22, "New run", function() game:Do("newrun") end)
  info.new:SetPoint("LEFT", 438, 0)
  info.best = ns.Text(info, 12, "RIGHT"); color(info.best, DIM)
end
local function buildPanel()
  panel = CreateFrame("Frame", nil, root)
  panel:SetPoint("TOPLEFT", 0, -PANEL_Y)
  panel:SetSize(W, PANEL_H)
  ns.Rect(panel, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local back = ns.Rect(panel, "BORDER", 0.11, 0.09, 0.07)
  back:SetPoint("TOPLEFT", 1, -1); back:SetPoint("BOTTOMRIGHT", -1, 1)
  panel.map = CreateFrame("Frame", nil, panel)
  panel.map:SetAllPoints()
  local t = ns.Text(panel.map, 13); t:SetPoint("TOPLEFT", 16, -10); color(t, DIM); t:SetText("Your way through the crypt")
  panel.stats = ns.Text(panel.map, 12, "RIGHT"); panel.stats:SetPoint("TOPRIGHT", -16, -10); color(panel.stats, DIM)
  local f = CreateFrame("Frame", nil, panel)
  f:SetAllPoints()
  panel.fight = f
  local orb = tex(f, "ARTWORK", "ui_mana", 64, 64); orb:SetPoint("TOPLEFT", 18, -14)
  local orbHit = CreateFrame("Frame", nil, f); orbHit:SetAllPoints(orb)
  tipOn(orbHit, head("Mana", "Cards cost mana. You get 3 every turn."))
  panel.mana = ns.Text(f, 22, "CENTER"); panel.mana:SetPoint("CENTER", orb, "CENTER")
  local ml = ns.Text(f, 12, "CENTER"); ml:SetPoint("TOP", orb, "BOTTOM", 0, -2); color(ml, DIM); ml:SetText("Mana")
  local pile = CreateFrame("Button", nil, f)
  pile:SetSize(46, 66); pile:SetPoint("TOPLEFT", 27, -95)
  panel.pileCards = {} -- a small stack of card backs: fewer as the pile runs low
  for k = 1, 4 do
    local t = pile:CreateTexture(nil, "ARTWORK", nil, 4 - k)
    t:SetTexture(ART .. "back_" .. BACK .. ".blp")
    t:SetTexCoord(0, 1, 0, 185 / 256)
    t:SetSize(46, 66)
    t:SetPoint("TOPLEFT", (k - 1) * 2, -(k - 1) * 2)
    if k > 1 then t:SetVertexColor(1 - k * 0.12, 1 - k * 0.12, 1 - k * 0.12) end
    panel.pileCards[k] = t
  end
  tipOn(pile, head("Draw pile", "Cards you still draw this fight. Click to see them."))
  pile:SetScript("OnClick", function() game:Do("pile") end)
  panel.pileText = ns.Text(f, 11, "CENTER"); panel.pileText:SetPoint("TOP", f, "TOPLEFT", 52, -170); color(panel.pileText, DIM)
  panel.endTurn = button(f, 180, 40, "End turn", function() game:EndTurn() end, true)
  panel.endTurn:SetPoint("TOPLEFT", 600, -14)
  local blood = CreateFrame("Button", nil, f)
  blood:SetSize(180, 120); blood:SetPoint("TOPLEFT", 600, -64)
  blood.edge = ns.Rect(blood, "BACKGROUND", 0.88, 0.35, 0.35); blood.edge:SetAllPoints()
  local bf = ns.Rect(blood, "BORDER", 0.165, 0.08, 0.08); bf:SetPoint("TOPLEFT", 1, -1); bf:SetPoint("BOTTOMRIGHT", -1, 1)
  ns.Rect(blood, "HIGHLIGHT", 1, 0.5, 0.5, 0.1):SetAllPoints()
  blood.title = ns.Text(blood, 15, "CENTER"); blood.title:SetPoint("TOP", 0, -8); blood.title:SetTextColor(1, 0.6, 0.6)
  blood.text = ns.Text(blood, 11, "CENTER"); blood.text:SetPoint("TOP", 0, -32); blood.text:SetWidth(160)
  tex(blood, "ARTWORK", "ic_blood", 40, 40):SetPoint("TOP", 0, -58)
  blood:SetScript("OnClick", function()
    if busy or not S.f then return end
    if C.Dare() then after_change() end
  end)
  panel.blood = blood
end
-- ---------------------------------------------------------------- dev tools (testing only: /arcade ccdev)
local devPanel
local DEV_ROWS = {
  { "Hero (new run)", { { "hero_knight", "Knight" }, { "hero_rogue", "Rogue" }, { "hero_mage", "Mage" }, { "hero_berserker", "Berserker" } } },
  { "Act (new map)", { { "act1", "Act 1" }, { "act2", "Act 2" }, { "endless1", "Endless 1" } } },
  { "Go to room (map)", { { "room1", "1" }, { "room6", "6 boss" }, { "room7", "7" }, { "room12", "12 boss" } } },
  { "Start now", { { "fight", "Fight" }, { "elite", "Strong" }, { "camp", "Campfire" }, { "shop", "Merchant" }, { "chest", "Chest" }, { "reward", "Card reward" } } },
  { "Bosses", { { "drake", "Drake" }, { "wyrm", "Wyrm" }, { "king", "King" }, { "queen", "Queen" }, { "lich", "Archlich" } } },
  { "Fight", { { "winfight", "Win fight" }, { "mana", "+5 mana" }, { "draw", "Draw 3" }, { "curse", "Curse" }, { "poison", "Poison 3" },
    { "rage", "Rage 5" }, { "bleed", "Bleed 5" }, { "burn", "Burn 5" } } },
  { "Run", { { "heal", "Full health" }, { "gold", "+100 gold" }, { "charms", "All charms" }, { "nocharms", "No charms" }, { "upall", "Sharpen all" },
    { "lose", "Lose" }, { "winact", "Win act" } } },
  { "Try a look (this session only, nothing is unlocked)", { { "look_off", "Mine" }, { "look_plain", "Plain" }, { "look_storm", "Storm" }, { "look_fire", "Fire" },
    { "look_water", "Water" }, { "look_earth", "Earth" }, { "look_gf", "Ghostfire" }, { "look_bone", "Ghostfire set" }, { "look_cry", "Crystal set" } } },
  { "Charm (click again to take it away)", { { "charm_coin", "Coin" }, { "charm_candle", "Mana pot" }, { "charm_clover", "Clover" }, { "charm_heart", "Troll heart" },
    { "charm_ring", "Iron ring" }, { "charm_whet", "Grindstone" }, { "charm_chain", "Gold chain" }, { "charm_bone", "Bone neck." }, { "charm_fang", "Fang" },
    { "charm_pouch", "Ember pouch" }, { "charm_paint", "War paint" }, { "charm_thorns", "Briar's Band" }, { "charm_chalice", "Chalice" },
    { "charm_hourglass", "Hourglass" }, { "charm_vial", "Blood vial" }, { "charm_seal", "Seal" } } },
  { "Add a card to the deck (and to your hand in a fight)", { { "card_dagger", "Dagger" }, { "card_wound", "Wound" }, { "card_bloodlet", "Bloodlet" }, { "card_warcry", "War cry" },
    { "card_frenzy", "Frenzy" }, { "card_bloodlust", "Bloodlust" }, { "card_ignite", "Ignite" }, { "card_firestorm", "Firestorm" }, { "card_fan", "Fan" },
    { "card_bash", "Sh. bash" }, { "card_fortress", "Fortress" }, { "card_whirl", "Whirlwind" } } },
}
local function toggleDev()
  if devPanel then devPanel:SetShown(not devPanel:IsShown()); return end
  local f = CreateFrame("Frame", nil, root)
  f:SetFrameStrata("DIALOG")
  -- beside the game window, on whichever side has room; drag it to move it
  local right = (root:GetRight() or 0) * root:GetEffectiveScale() + 560 * f:GetEffectiveScale() < UIParent:GetRight() * UIParent:GetEffectiveScale()
  if right then f:SetPoint("TOPLEFT", root, "TOPRIGHT", 12, 0) else f:SetPoint("TOPRIGHT", root, "TOPLEFT", -12, 0) end
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetSize(540, 10)
  ns.Rect(f, "BACKGROUND", 0.08, 0.065, 0.05, 0.97):SetAllPoints()
  local edge = ns.Rect(f, "BORDER", 1, 0.82, 0.35, 0.6)
  edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetHeight(2)
  local title = ns.Text(f, 15); title:SetPoint("TOPLEFT", 12, -10); title:SetText("Dev tools"); color(title, GOLD)
  local note = ns.Text(f, 11); note:SetPoint("TOPLEFT", 12, -30); note:SetText("Testing only: these change your run and can earn achievements."); color(note, DIM)
  note:SetWidth(516); note:SetJustifyH("LEFT")
  button(f, 60, 22, "Close", function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local y = -60
  for _, row in ipairs(DEV_ROWS) do
    local h = ns.Text(f, 12); h:SetPoint("TOPLEFT", 12, y); h:SetText(row[1]); color(h, GOLD)
    y = y - 16
    local x = 12
    for _, it in ipairs(row[2]) do
      local w = math.max(40, #it[2] * 6.5 + 12)
      if x + w > 528 then x, y = 12, y - 22 end
      button(f, w, 20, it[2], function()
        local look = it[1]:match("^look_(.+)")
        if look then devLook = look ~= "off" and look or nil; after_change() return end
        if C.Dev(it[1]) then busy, steps, sel = false, nil, nil; after_change() end
      end):SetPoint("TOPLEFT", x, y)
      x = x + w + 3
    end
    y = y - 26
  end
  f:SetHeight(-y + 4)
  devPanel = f
end
function ns.CryptDev()
  if not root or not root:IsVisible() then ns.OpenGame(game) end
  if root then toggleDev() end
end

function game:Create(parent)
  root = parent
  C.Listen(listen)
  buildInfo()
  scene = CreateFrame("Frame", nil, root)
  scene:SetPoint("TOPLEFT", 0, -SCENE_Y)
  scene:SetSize(W, SCENE_H)
  scene:SetClipsChildren(true)
  bg = scene:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  fxLayer = CreateFrame("Frame", nil, scene)
  fxLayer:SetAllPoints()
  buildHero()
  fxLayer.mid = CreateFrame("Frame", nil, scene) -- bars and moves, over the monsters
  fxLayer.mid:SetAllPoints()
  fxLayer.mid:SetFrameLevel(scene:GetFrameLevel() + 10)
  fxLayer.top = CreateFrame("Frame", nil, scene)
  fxLayer.top:SetAllPoints()
  fxLayer.top:SetFrameLevel(scene:GetFrameLevel() + 20)
  hero.bars = newBars()
  banner = box(fxLayer.top, GOLD, { 0.07, 0.055, 0.095 }, 0.88)
  banner:SetSize(300, 40); banner:SetPoint("TOP", 0, -8)
  banner.title = ns.Text(banner, 13, "CENTER"); banner.title:SetPoint("TOP", 0, -5); color(banner.title, GOLD)
  banner.text = ns.Text(banner, 11, "CENTER"); banner.text:SetPoint("TOP", 0, -22)
  banner:Hide()
  aim = box(fxLayer.top, GOLD, { 0.07, 0.055, 0.095 }, 0.92)
  aim:SetSize(330, 42); aim:SetPoint("TOP", 0, -6) -- where the chain banner is: it hides while you aim
  aim.title = ns.Text(aim, 15, "CENTER"); aim.title:SetPoint("TOP", 0, -5); color(aim.title, GOLD)
  aim.title:SetText("Choose a monster to attack")
  aim.text = ns.Text(aim, 11, "CENTER"); aim.text:SetPoint("TOP", 0, -25)
  aim.text:SetText("Click a glowing monster, or the card again to cancel.")
  aim:Hide()
  msg = box(fxLayer.top, GOLD, { 0.07, 0.055, 0.095 }, 0.9)
  msg:SetPoint("TOP", 0, -150)
  msg.text = ns.Text(msg, 16, "CENTER"); msg.text:SetPoint("CENTER"); color(msg.text, GOLD)
  msg:Hide()
  fly = CreateFrame("Frame", nil, fxLayer.top)
  fly.glow = glow(fly, "BACKGROUND"); fly.glow:SetPoint("TOPLEFT", -12, 12); fly.glow:SetPoint("BOTTOMRIGHT", 12, -12); fly.glow:SetVertexColor(0.78, 0.56, 1)
  fly.card = fly:CreateTexture(nil, "ARTWORK"); fly.card:SetAllPoints(); fly.card:SetColorTexture(0.92, 0.88, 0.78)
  fly:Hide()
  buildPanel()
  over = CreateFrame("Frame", nil, root)
  over:SetPoint("TOPLEFT", 0, -SCENE_Y)
  over:SetPoint("BOTTOMRIGHT")
  over:SetFrameLevel(root:GetFrameLevel() + 40)
  over:EnableMouse(true)
  ns.Rect(over, "BACKGROUND", 0.03, 0.024, 0.016, 0.82):SetAllPoints()
  over:Hide()
  tip = box(root, GOLD, { 0.07, 0.055, 0.095 }, 0.96)
  tip:SetFrameLevel(root:GetFrameLevel() + 80)
  tip.text = ns.Text(tip, 12)
  tip.text:SetPoint("TOPLEFT", 8, -7)
  tip:Hide()
  root:SetScript("OnUpdate", function(_, dt)
    dt = math.min(dt, 0.05)
    clock = clock + dt
    for i = #later, 1, -1 do if clock >= later[i][1] then local f = later[i][2]; table.remove(later, i); f() end end
    if not S then return end
    runSteps()
    drawBackground(dt)
    if S.screen ~= "hero" then
      local dx, dy = animOffset("hero")
      placeHero(dx, dy)
      if hero.look then weaponFX(hero.look, dt) else hideFX() end
      crystalHits(dt)
    end
    for _, u in ipairs(units) do if u:IsShown() then moveFoe(u) end end
    drawBite()
    for _, d in ipairs(mapDots) do if d.pulse and d:IsShown() then d.glow:SetAlpha(0.35 + 0.3 * math.sin(clock * 4.5)) end end
    drawFloats()
    drawFly()
    if msg:IsShown() and clock > msgUntil then msg:Hide() end
    if current == "hero" then fill.hero(screens.hero) elseif current == "shop" then animateLady(screens.shop) elseif current == "reward" then animateReward(screens.reward) end
    roomSound()
  end)
end
function game:Show()
  S = C.Check(RainsArcadeDB.crypt and RainsArcadeDB.crypt.run)
  if S then C.Set(S) else C.ChooseHero(); S = C.State() end
  busy, steps, sel = false, nil, nil
  hero.fx, parts = {}, {}
  refresh()
end
function game:Pause()
  if steps then -- the window closes during the monsters' turn: finish it at once
    while steps and steps.i < #steps do
      steps.i = steps.i + 1
      if steps[steps.i]() then break end
    end
    steps, busy = nil, false
    S = C.State()
  end
  ns.LongLoop(nil)
  if S then save() end
end
function game:Status()
  local d = RainsArcadeDB.crypt
  local s = d and C.Check(d.run)
  local b = d and d.best or { room = 0, wins = 0 }
  local deep = (b.depth or 0) > 12 and (" Deepest: " .. C.ActName(math.ceil(b.depth / 12)) .. ".") or ""
  if not s or not s.hero or s.screen == "lost" or s.screen == "won" then
    if b.wins > 0 then return ("Won %d time%s. Best: room 12."):format(b.wins, b.wins > 1 and "s" or "") .. deep end
    return b.room > 0 and ("Best: room %d of 12."):format(b.room) or "Not played yet"
  end
  if (s.act or 1) > 1 then return ("%s, %s, room %d of 12."):format(C.HEROES[s.hero].name, C.ActName(s.act), math.max(1, s.room)) end
  return ("%s, room %d of 12."):format(C.HEROES[s.hero].name, math.max(1, s.room))
end

game.help = {
  about = "Fight your way through 12 rooms of a crypt. Pick a hero, build a deck of cards on the way, and beat the boss of the last room to get out.",
  { ART .. "a_party.blp", "Heroes", "The knight starts every fight with block, the rogue can use blood mana twice a turn, the mage gets extra mana on the first turn, and the berserker's red chains start sooner." },
  { ART .. "i_fight.blp", "The map", "The roads at the bottom fork and join again. Click a glowing spot to pick your next room: monsters, a strong monster, a campfire, a chest or the merchant. Every road passes a campfire before each boss." },
  { ART .. "ui_mana.blp", "Fights", "Every turn you get 3 mana and draw 5 cards. Red cards attack, blue cards give block, which stays for the whole fight until monsters break it, and green cards help. The sign above a monster shows what it does when you end your turn. Blood mana: pay 2 health for 1 extra mana." },
  { ART .. "i_chain.blp", "Chains", "Play cards of one colour in a row. From the third red card in a row, red cards hit 50% harder. Blue cards then block 50% more, and green cards become free." },
  { ART .. "ic_rage.blp", "Bleed, burn and rage", "Bleed hurts a monster at the start of its turn, 1 less each time. Burn hurts it at the end of your turn, then halves. Block stops neither. Rage makes every hit deal more, and you lose 1 rage each turn." },
  { ART .. "ic_curse.blp", "Bad omen", "A curse that hurts you if it is still in your hand when your turn ends. Pay 1 mana to burn it for the fight. Monsters' curses fade after the fight; a boss's stays until a campfire or the merchant takes it." },
  { ART .. "i_sword.blp", "Your deck", "After each fight you can add a card, or skip it: fewer cards means you draw your best ones more often. Campfires make a card better (+)." },
  { ART .. "a_deep.blp", "Bosses and the Deep Crypt", "The Crypt drake waits in room 6, the Bone King or the Hollow Queen in room 12. Then leave with your win, or go deeper: 12 more rooms with the Abyss Wyrm and the Archlich, then Endless acts that get harder each time." },
}

ns.RegisterGame(game)
