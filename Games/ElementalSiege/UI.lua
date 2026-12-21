-- Elemental Siege: drawing and input.
local _, ns = ...
local TD = ns.TD
local CELL = 34
local EDGE = CELL * 56 / 60            -- scenery around the build squares
local MAP_W, MAP_H = TD.COLS * CELL + EDGE * 2, TD.ROWS * CELL + EDGE * 2
local ART = "Interface\\AddOns\\RainsArcade\\Media\\Siege\\"
local CIRCLE = ART .. "disc.tga"
local TOWER_SIZE, CREEP_SIZE = CELL * 1.24, CELL * 1.3

local game = {
  id = "elementalsiege", name = "Elemental Siege", icon = ART .. "t_top.tga",
  text = "Tower defense. Collect elements and combine them into stronger towers.",
}

local S                     -- the running game; this table is what gets saved
local paused, selected      -- selected is a cell id
local placing, hovered      -- placing is a tower key, hovered a shop button
local map, snow, lastWave
local portals = {}
local root, board, ground, field, hud, panel, bar, grid, ghost, pauseBar, chooser
local towerPool, creepPool, shotPool, fx = {}, {}, {}, {}
local ring, marker, hoverMark, banner
local dirty, autoWait, message, messageFor = true, 0, nil, 0

local function store()
  RainsArcadeDB.siege = RainsArcadeDB.siege or { best = 0, bestScore = 0, auto = false, speed = 1 }
  local db = RainsArcadeDB.siege
  db.roads = db.roads or { winding = db.best } -- the best wave on each road
  return db
end
local function colorOf(elem)
  if elem then return unpack(TD.ELEMENTS[elem].color) end
  return 0.85, 0.82, 0.74
end
local function colored(elem, text)
  local r, g, b = colorOf(elem)
  return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, text or TD.ELEMENTS[elem].name)
end
local function short(n)
  if n >= 1e6 then return ("%.1fm"):format(n / 1e6) end
  if n >= 1e4 then return ("%.1fk"):format(n / 1e3) end
  return tostring(math.floor(n))
end
local function place(region, x, y)
  region:ClearAllPoints()
  region:SetPoint("CENTER", field, "TOPLEFT", EDGE + (x - 0.5) * CELL, -EDGE - (y - 0.5) * CELL)
end
local function towerIcon(key) return ART .. "t_" .. key .. ".tga" end
local function creepIcon(trait, theme) return ART .. "m_" .. TD.TRAITS[trait].art .. theme .. ".tga" end
local function say(text) message, messageFor = text, 3.5 end

-- The map picture of a road in the look that is in use.
local function mapPicture(road)
  local look = ns.Look("siege")
  local art, season = ns.LookArt(look)
  return (art:gsub("%.blp$", road.file .. ".blp")), season == "xmas" or season == "snow"
end
local function applyRoad()
  local picture, snowing = mapPicture(TD.road)
  map:SetTexture(picture)
  snow:SetShown(snowing)
  local way = TD.road.way
  for i, p in ipairs(portals) do
    local at = i == 1 and way[1] or way[#way]
    p.x, p.y = at[1] + 0.017, at[2] < 1 and 0.463 or 13.743
    place(p.swirl, p.x, p.y)
  end
  dirty = true
end

local function newGame(road)
  S = TD.New(nil, road)
  store().run = S
  selected, placing, paused, autoWait, dirty = nil, nil, false, 0, true
  message, messageFor = nil, 0
  applyRoad()
end

-- A game nobody has touched yet; the road can still be chosen.
local function untouched() return S.wave == 0 and S.freePick and next(S.towers) == nil end

-- ---------------------------------------------------------------- descriptions
local function pct(n) return math.floor(n * 100 + 0.5) .. "%" end
local function effectText(d, level)
  local out = {}
  local function add(...) out[#out + 1] = string.format(...) end
  if d.ground then add("Can't hit flying monsters.") end
  if d.air then add("Only hits flying monsters.") end
  if d.volley then add("Fires %d bolts that share the damage.", d.volley) end
  if d.splash then add("Hits an area.") end
  if d.nova then add("Hits everything in range.") end
  if d.chain then add("Jumps to %d targets.", d.chain) end
  if d.dot then add("Burns for %s extra damage over %d sec.", pct(d.dot), d.dotFor) end
  if d.slow then add("Slows by %s.", pct(d.slow[level])) end
  if d.stun then add("%s chance to stun for %d sec.", pct(d.stun[level]), d.stunFor) end
  if d.execute then add("Up to %s more damage to wounded creeps.", pct(d.execute)) end
  if d.amp then add("Target takes %s more damage.", pct(d.amp[level])) end
  if d.haste then add("Towers in range attack %s faster.", pct(d.haste[level])) end
  if d.power then add("Towers in range deal %s more damage.", pct(d.power[level])) end
  if d.sight then add("Towers in range reach %s farther.", pct(d.sight[level])) end
  return table.concat(out, " ")
end
local function statText(key, level, t)
  local d = TD.TOWERS[key]
  local dmg = d.dmg[level] * (1 + (t and t.power or 0))
  local rate = (1 + (t and t.haste or 0)) / d.cd
  -- Green: a tower nearby makes this number better.
  local function boosted(text, by) return by and by > 0 and "|cff8fd67a" .. text .. "|r" or text end
  return ("%s, %s"):format(boosted("Damage " .. short(dmg), t and t.power), boosted(("range %.1f"):format(t and TD.Reach(t) or TD.Range(key, level)), t and not TD.IsAura(key) and t.sight)),
    boosted(("%.1f attacks per sec"):format(rate), t and t.haste)
end
local function matchText(elem)
  return ("Double vs %s, half vs %s"):format(colored(TD.StrongAgainst(elem)), colored(TD.WeakAgainst(elem)))
end

local GREEN, RED = "|cff8fd67a", "|cffff6a5d"
local function towerName(key, level)
  local d = TD.TOWERS[key]
  return #d.total > 1 and (d.name .. " " .. level) or d.name
end
local function towerText(key, level, tower)
  local d = TD.TOWERS[key]
  local lines = { statText(key, level, tower) }
  local effect = effectText(d, level)
  if effect ~= "" then lines[#lines + 1] = effect end
  lines[#lines + 1] = d.elem and matchText(d.elem) or "Same damage against every element."
  return lines
end

-- ---------------------------------------------------------------- side panel
local function researchInfo(key)
  local title, body
  if key == "interest" then
    title = "More interest"
    body = { ("Earn %s more on your saved gold after every wave."):format(pct(TD.INTEREST_STEP)),
             "You earn " .. pct(S.interest) .. " now." }
  elseif key == "lives" then
    title = "Extra lives"
    body = { ("Adds %d lives."):format(TD.LIVES_PER_WOOD) }
  else
    local level = S.elements[key]
    title = TD.ELEMENTS[key].name .. " level " .. math.min(level + 1, TD.MAX_LEVEL)
    body = { matchText(key) }
    if S.freePick then
      body[#body + 1] = "Your first element has no guardian."
    elseif level < TD.MAX_LEVEL then
      body[#body + 1] = ("Its guardian (%s health) attacks at once. Defeat it to gain the level. If it escapes you lose 3 lives and get the wood back.")
        :format(short(TD.GuardianHP(S, key)))
    end
  end
  local _, why = TD.CanResearch(S, key)
  if why then body[#body + 1] = RED .. why .. "|r" end
  return title, "1 wood", body
end

-- What the box at the top says: title, price, lines of text.
local function infoBox()
  local item = hovered
  if item and item.research then return researchInfo(item.research) end
  local key = item and item.tower or placing
  if key then
    local cost, body = TD.TOWERS[key].total[1], towerText(key, 1)
    local locked = TD.Locked(S, key)
    local d = TD.TOWERS[key]
    if TD.IsAura(key) and placing ~= key then -- no room for it next to the text about placing
      body[#body + 1] = ("Two %ss don't stack, only the best one counts."):format(d.name)
    end
    if locked then body[#body + 1] = RED .. locked .. "|r"
    elseif S.gold < cost then body[#body + 1] = RED .. "Not enough gold|r"
    elseif placing == key then
      body[#body + 1] = GREEN .. "Click a square to place it. Right-click cancels. Hold Shift to place several.|r"
    end
    return TD.TOWERS[key].name, cost .. " gold", body
  end
  if S.over then
    return "The siege is lost", "", { ("You reached wave %d with %d points."):format(S.wave, S.score), "Best: wave " .. store().best }
  end
  local tower = selected and S.towers[selected]
  if tower then
    local body = towerText(tower.key, tower.level, tower)
    local level, _, locked = TD.NextLevel(S, selected)
    if locked then body[#body + 1] = RED .. locked .. " to upgrade|r"
    elseif level then
      local d = TD.TOWERS[tower.key]
      local help = d.haste and (", others attack %s faster"):format(pct(d.haste[level]))
        or d.power and (", others deal %s more damage"):format(pct(d.power[level]))
        or d.sight and (", others reach %s farther"):format(pct(d.sight[level]))
        or d.slow and (", slows by %s"):format(pct(d.slow[level]))
        or d.stun and (", %s stun chance"):format(pct(d.stun[level]))
        or d.amp and (", target takes %s more"):format(pct(d.amp[level])) or ""
      body[#body + 1] = ("%sLevel %d: damage %s, range %.1f%s|r"):format(GREEN, level, short(d.dmg[level] * (1 + tower.power)), TD.Range(tower.key, level) * (1 + (not TD.IsAura(tower.key) and tower.sight or 0)), help)
    end
    return towerName(tower.key, tower.level), "", body, true
  end
  if S.freePick then
    return "Welcome", "", { "Start by choosing an element under Research. Your first one is free of guardians.",
      "Then click a tower and click the map to build it." }
  end
  return nil, "", { "Click a tower below, then click the map to build it.",
    "Click a tower on the map to see its stats and upgrade it.",
    GREEN .. "Next wood: after wave " .. TD.NextWoodWave(S) .. "|r" }
end

local function refreshPanel()
  local title, price, body, isTower = infoBox()
  panel.title:SetText(title or "")
  panel.price:SetText(price)
  panel.body:ClearAllPoints()
  panel.body:SetPoint("TOPLEFT", 9, title and -27 or -9)
  panel.body:SetText(table.concat(body, "\n"))

  panel.upgrade:SetShown(isTower or false)
  panel.sell:SetShown(isTower or false)
  if isTower then
    local level, cost, locked = TD.NextLevel(S, selected)
    panel.upgrade.label:SetText(level and ("Upgrade " .. cost) or "Top level")
    panel.upgrade:SetOn((level and not locked and S.gold >= cost) and true or false)
    panel.sell.label:SetText("Sell " .. TD.SellValue(S, selected))
  end

  for _, b in ipairs(panel.shop) do
    local open, rich
    if b.tower then
      open = not TD.Locked(S, b.tower)
      rich = S.gold >= TD.TOWERS[b.tower].total[1]
    else
      open = not (TD.ELEMENTS[b.research] and S.elements[b.research] >= TD.MAX_LEVEL)
      rich = TD.CanResearch(S, b.research) and true or false
      if b.badge then b.badge:SetText(S.elements[b.research]) end
    end
    b.icon:SetAlpha(not open and 0.25 or rich and 1 or 0.6)
    if b.tower and placing == b.tower then b.edge:SetColorTexture(0.72, 1, 0.48)
    elseif open and rich then b.edge:SetColorTexture(0.71, 0.60, 0.36)
    else b.edge:SetColorTexture(0.24, 0.20, 0.15) end
  end
end

local function shopClick(b)
  if S.over then return end
  if b.research then
    local key = b.research
    local ok, why = TD.CanResearch(S, key)
    if not ok then return say(why) end
    local first = S.freePick
    TD.Research(S, key)
    if first then ns.Sound("element") else ns.Sound(TD.ELEMENTS[key] and "wave" or "upgrade") end
    if TD.ELEMENTS[key] and not first then say("The " .. TD.ELEMENTS[key].name .. " guardian is here!") end
  else
    local why = TD.Locked(S, b.tower) or (S.gold < TD.TOWERS[b.tower].total[1] and "Not enough gold")
    if why then return say(why) end
    placing = placing ~= b.tower and b.tower or nil
    selected = nil
  end
  dirty = true
end

-- ---------------------------------------------------------------- board
local WEAPONS = { arrow = true, cannon = true, sky = true } -- these turn to face their target

local recoil = {} -- how far a Sky Tower is pushed back, by tower

-- The towers an aura tower helps from there are lit up.
local helped = {}
local function showHelped(key, level, x, y)
  local n, reach = 0, key and TD.IsAura(key) and TD.Range(key, level)
  if reach then
    for id, t in pairs(S.towers) do
      local tx, ty = TD.CellXY(id)
      local far = (tx - x) ^ 2 + (ty - y) ^ 2
      if far > 0 and far <= reach * reach and not (TD.IsAura(key) == "sight" and TD.IsAura(t.key)) then
        n = n + 1
        helped[n] = helped[n] or ns.Rect(ground, "BORDER", 0.35, 1, 0.45, 0.5)
        helped[n]:SetSize(CELL, CELL)
        place(helped[n], tx, ty)
        helped[n]:Show()
      end
    end
  end
  for k = n + 1, #helped do helped[k]:Hide() end
end

local function refreshTowers()
  local n = 0
  for id, t in pairs(S.towers) do
    n = n + 1
    local w = towerPool[n]
    if not w then
      w = { base = ground:CreateTexture(nil, "ARTWORK"), weapon = ground:CreateTexture(nil, "OVERLAY"), pips = {} }
      w.base:SetSize(TOWER_SIZE, TOWER_SIZE)
      w.weapon:SetSize(TOWER_SIZE, TOWER_SIZE)
      for i = 1, 3 do
        w.pips[i] = field:CreateTexture(nil, "BACKGROUND")
        w.pips[i]:SetColorTexture(1, 0.83, 0.3)
        w.pips[i]:SetSize(5, 5)
      end
      towerPool[n] = w
    end
    local x, y = TD.CellXY(id)
    local turns = WEAPONS[t.key] or false
    w.base:SetTexture(ART .. (turns and "base" or "t_" .. t.key) .. ".tga")
    place(w.base, x, y)
    w.base:Show()
    w.weapon:SetShown(turns)
    w.tower, w.angle, w.x, w.y = turns and t or nil, t.aim or 0.6, x, y
    if turns then
      w.weapon:SetTexture(ART .. "w_" .. t.key .. ".tga")
      w.weapon:SetRotation(w.angle)
      place(w.weapon, x, y)
    end
    local levels = #TD.TOWERS[t.key].total > 1 and t.level or 0
    for i = 1, 3 do
      place(w.pips[i], x + (i - (levels + 1) / 2) * 0.2, y + 0.42)
      w.pips[i]:SetShown(i <= levels)
    end
  end
  for i = n + 1, #towerPool do
    local w = towerPool[i]
    w.tower = nil
    w.base:Hide(); w.weapon:Hide()
    for p = 1, 3 do w.pips[p]:Hide() end
  end

  for id, tile in pairs(grid) do
    tile:SetShown(placing ~= nil and S.towers[id] == nil and not TD.IsPath(TD.CellXY(id)))
  end
  if selected then
    local x, y = TD.CellXY(selected)
    place(marker, x, y)
    marker:Show()
    local t = S.towers[selected]
    ring:SetShown(t ~= nil)
    if t then
      local size = TD.Reach(t) * CELL * 2 * 60 / 58
      ring:SetSize(size, size)
      place(ring, x, y)
    end
    showHelped(t and t.key, t and t.level, x, y)
  else
    marker:Hide(); ring:Hide()
    if not placing then showHelped() end
  end
end

local function aimWeapons(dt)
  for _, w in ipairs(towerPool) do
    if w.tower and w.tower.aim then
      local turn = (w.tower.aim - w.angle + math.pi) % (2 * math.pi) - math.pi
      if math.abs(turn) > 0.01 then
        w.angle = w.angle + turn * math.min(1, dt * 14)
        w.weapon:SetRotation(w.angle)
      end
    end
    local push = w.tower and recoil[w.tower]
    if push then
      push = push - dt * 1.6
      recoil[w.tower] = push > 0 and push or nil
      push = math.max(push, 0)
      place(w.weapon, w.x - math.cos(w.angle) * push, w.y + math.sin(w.angle) * push)
    end
  end
end

-- The rules run in steps of a twentieth of a second. S.acc is the time since the
-- last step, so everything is drawn that much further along and glides.
local function drawCreeps()
  local ahead = S.over and 0 or S.acc or 0
  for i, c in ipairs(S.creeps) do
    local w = creepPool[i]
    if not w then
      w = { disc = field:CreateTexture(nil, "BACKGROUND"), ring = field:CreateTexture(nil, "BORDER"),
            body = field:CreateTexture(nil, "ARTWORK"),
            back = ns.Rect(field, "ARTWORK", 0.06, 0.05, 0.03), hp = ns.Rect(field, "OVERLAY", 0.3, 0.9, 0.3) }
      w.disc:SetTexture(CIRCLE)
      w.disc:SetVertexColor(0.04, 0.06, 0.02, 0.42)
      w.ring:SetTexture(ART .. "ring.tga")
      creepPool[i] = w
    end
    local big = c.boss or c.trait == "boss"
    local size = CREEP_SIZE * (big and 1.4 or c.trait == "swarm" and 0.85 or 1)
    local art = creepIcon(c.boss and "boss" or c.trait, c.theme)
    if w.art ~= art then
      w.art = art
      w.body:SetTexture(art)
    end
    if c.stunFor then w.ring:SetVertexColor(1, 1, 1)
    else w.ring:SetVertexColor(colorOf(c.elem)) end
    w.body:SetVertexColor(c.slowFor and 0.5 or 1, c.slowFor and 0.75 or 1, 1)
    local d = c.d + (c.stunFor and 0 or c.speed * (c.slowFor and 1 - c.slow or 1) * ahead)
    local x, y = TD.PointAt(d)
    -- Face along the path, turn smoothly in the corners and waddle a little.
    local ax, ay = TD.PointAt(d - 0.3)
    local bx, by = TD.PointAt(d + 0.3)
    local walk = c.stunFor and 0 or math.sin(d * 7 + c.id)
    w.body:SetRotation(math.atan2(ay - by, bx - ax) + walk * 0.09)
    local bounce = size * (1 + math.abs(walk) * (c.air and 0.10 or 0.05))
    w.body:SetSize(bounce, bounce)
    local foot = size * (big and 1.02 or 0.8)
    w.disc:SetSize(foot, foot)
    w.ring:SetSize(foot, foot)
    place(w.disc, x, y); place(w.ring, x, y); place(w.body, x, y)
    local bar = big and 34 or 22
    w.back:SetSize(bar + 2, 5)
    place(w.back, x, y - (big and 0.86 or 0.6))
    local frac = math.max(0.03, math.min(1, c.hp / c.max))
    w.hp:SetSize(bar * frac, 3)
    w.hp:ClearAllPoints()
    w.hp:SetPoint("LEFT", w.back, "LEFT", 1, 0)
    w.hp:SetColorTexture(frac < 0.5 and 1 or 2 - 2 * frac, frac > 0.5 and 0.85 or 1.7 * frac, 0.2)
    w.disc:Show(); w.ring:Show(); w.body:Show(); w.back:Show(); w.hp:Show()
  end
  for i = #S.creeps + 1, #creepPool do
    local w = creepPool[i]
    w.disc:Hide(); w.ring:Hide(); w.body:Hide(); w.back:Hide(); w.hp:Hide()
  end
  for i, p in ipairs(S.shots) do
    local w = shotPool[i]
    if not w then
      w = field:CreateTexture(nil, "OVERLAY")
      w:SetTexture(ART .. "shot.tga")
      shotPool[i] = w
    end
    local d = TD.TOWERS[p.key]
    local size = d.all and 26 or d.splash and 19 or 14
    w:SetSize(size, size)
    w:SetVertexColor(colorOf(d.elem))
    local dx, dy = p.tx - p.x, p.ty - p.y
    local part = math.min(1, TD.SHOT_SPEED * ahead / math.max(0.01, math.sqrt(dx * dx + dy * dy)))
    place(w, p.x + dx * part, p.y + dy * part)
    w:Show()
  end
  for i = #S.shots + 1, #shotPool do shotPool[i]:Hide() end
end

-- Short-lived effects: rings for area hits, lines for chain lightning.
local function effect(kind)
  for _, e in ipairs(fx) do
    if e.kind == kind and e.left <= 0 then return e end
  end
  if #fx >= 60 then return end
  local e = { kind = kind, left = 0 }
  if kind == "ring" then
    e.t = field:CreateTexture(nil, "BACKGROUND")
    e.t:SetTexture(CIRCLE)
  else
    e.t = field:CreateLine(nil, "OVERLAY")
    e.t:SetThickness(2)
  end
  fx[#fx + 1] = e
  return e
end
local function drawEffects(dt)
  for _, e in ipairs(fx) do
    if e.left > 0 then
      e.left = e.left - dt
      if e.left <= 0 then e.t:Hide() else e.t:SetAlpha(e.left / 0.25 * (e.kind == "ring" and 0.35 or 1)) end
    end
  end
end

-- Keeps count for the achievements. The run remembers its own leaks.
local function achieve(what, a, b)
  if what == "leak" or what == "escaped" then
    S.leaked, S.lost, S.clean = true, true, 0
    return
  elseif what == "unlocked" then ns.Mark("guardians", a)
  elseif what == "waveDone" then
    S.clean = S.leaked and 0 or (S.clean or 0) + 1
    S.leaked = nil
    ns.Best("siegeClean", S.clean)
    ns.Best("siegeInterest", b)
    if a == 10 and S.tracked and not S.fancy then ns.Bump("siegeBasics") end
    if a == 30 then
      local elements = 0
      for _, n in pairs(S.elements) do if n > 0 then elements = elements + 1 end end
      if S.tracked and not S.lost then ns.Bump("siegeUntouched") end
      if S.lives == 1 then ns.Bump("siegeThread") end
      if elements == 1 then ns.Bump("siegePurist") end
    end
  elseif what ~= "lost" then return end
  if what == "waveDone" or what == "lost" then
    ns.Bump("siegeKills", S.kills - (S.counted or 0))
    S.counted = S.kills
  end
  ns.CheckAchievements()
end
local function builtTower(key)
  if #key == 2 then ns.Mark("combos", key) end
  if key == "top" then ns.Bump("worldheart") end
  if key ~= "arrow" and key ~= "cannon" and key ~= "sky" then S.fancy = true end
  if TD.AllAuras(S) then ns.Bump("siegeAuras") end
  ns.CheckAchievements()
end

function TD.Emit(what, a, b, c, d, e)
  if what == "ring" then
    local f = effect("ring")
    if f then
      f.left = 0.25
      f.t:SetSize(c * CELL * 2, c * CELL * 2)
      f.t:SetVertexColor(colorOf(d))
      place(f.t, a, b)
      f.t:Show()
    end
  elseif what == "bolt" then
    local f = effect("bolt")
    if f then
      f.left = 0.25
      f.t:SetColorTexture(colorOf(e))
      f.t:SetStartPoint("TOPLEFT", field, EDGE + (a - 0.5) * CELL, -EDGE - (b - 0.5) * CELL)
      f.t:SetEndPoint("TOPLEFT", field, EDGE + (c - 0.5) * CELL, -EDGE - (d - 0.5) * CELL)
      f.t:Show()
    end
  elseif what == "waveDone" then
    autoWait, dirty = 4, true
    if a ~= TD.WAVES then
      say(("Wave %d cleared. +%d gold interest%s"):format(a, b, c > 0 and (", +" .. c .. " wood") or ""))
    end
  elseif what == "unlocked" then
    say(TD.ELEMENTS[a].name .. " level " .. b .. " unlocked!")
    dirty = true
  elseif what == "escaped" then
    say("The " .. TD.ELEMENTS[a].name .. " guardian escaped. You got your wood back.")
    dirty = true
  elseif what == "leak" then
    say(a > 0 and ("A monster got through and walks again! Lives: " .. a) or "The last life is gone.")
  elseif what == "won" then
    say("Victory! All " .. TD.WAVES .. " waves held. How far can you go?")
  elseif what == "lost" then
    selected, placing, dirty = nil, nil, true
  end
  if what == "waveDone" or what == "lost" then
    local db = store()
    db.best = math.max(db.best, what == "lost" and S.wave - 1 or S.wave)
    db.bestScore = math.max(db.bestScore, S.score)
    local id = TD.road.id
    db.roads[id] = math.max(db.roads[id] or 0, what == "lost" and S.wave - 1 or S.wave)
  end
  achieve(what, a, b)
end

-- Every sound of the game. The number is how many versions there are.
local SHOTS = { arrow = { "arrow", 3 }, cannon = { "cannon", 3 }, top = { "worldheart", 3 },
                L = { "light", 3 }, S = { "shadow", 3 }, W = { "water", 3 }, F = { "fire", 3 }, N = { "nature", 3 }, E = { "earth", 3 } }
local DEATHS = { flyer = "wyvern" } -- the others are called the same as their picture
local showEvent = TD.Emit
function TD.Emit(what, a, b, c, d, e)
  if what == "shot" then
    if a == "sky" then
      recoil[S.towers[b]] = 0.13
      if not c then ns.Sound("sky" .. store().speed, 2) end -- one sound for the whole volley
    elseif SHOTS[a] then ns.Sound(SHOTS[a][1], SHOTS[a][2])
    else ns.Sound(a, 2) end
    return
  elseif what == "killed" then
    local art = TD.TRAITS[a].art
    return ns.Sound(DEATHS[art] or art, art == "boss" and 2 or 3)
  end
  if what == "wave" then ns.Sound("wave")
  elseif what == "waveDone" and a ~= TD.WAVES then ns.Sound("clear")
  elseif what == "won" then ns.Sound("win")
  elseif what == "lost" then ns.Sound("lose")
  elseif what == "unlocked" then ns.Sound("element")
  elseif what == "leak" or what == "escaped" then ns.Sound("leak") end
  showEvent(what, a, b, c, d, e)
end

local function cursorCell()
  local scale = board:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  local x = math.floor((cx / scale - board:GetLeft() - EDGE) / CELL) + 1
  local y = math.floor((board:GetTop() - cy / scale - EDGE) / CELL) + 1
  if x >= 1 and x <= TD.COLS and y >= 1 and y <= TD.ROWS then return x, y end
end

local function boardClick(_, button)
  local x, y = cursorCell()
  dirty = true
  if button == "RightButton" or not x or S.over then
    selected, placing = nil, nil
    return
  end
  local id = TD.CellId(x, y)
  if S.towers[id] then
    selected, placing = selected ~= id and id or nil, nil
  elseif placing then
    if TD.Build(S, placing, x, y) then
      builtTower(placing)
      ns.Sound("build", 2)
      if not IsShiftKeyDown() or S.gold < TD.TOWERS[placing].total[1] then placing = nil end
    else
      say(TD.IsPath(x, y) and "Monsters walk here. Choose a grass square." or "Not enough gold")
    end
  else
    selected = nil
  end
end

-- ---------------------------------------------------------------- status line and controls
local lastGold
local function refreshHud()
  hud.wave:SetText(S.wave > TD.WAVES and ("Wave " .. S.wave .. " (endless)") or ("Wave " .. S.wave .. " / " .. TD.WAVES))
  hud.lives:SetText(S.lives .. (S.lives == 1 and " life" or " lives"))
  if S.lives <= 5 then hud.lives:SetTextColor(1, 0.35, 0.3) else hud.lives:SetTextColor(1, 0.70, 0.65) end
  hud.gold:SetText(short(S.gold) .. " gold")
  hud.wood:SetText(S.wood .. " wood")
  hud.interest:SetText("Interest " .. pct(S.interest))
  hud.score:SetText("Score " .. short(S.score))

  local w = TD.WaveInfo(S, S.active and S.wave or S.wave + 1)
  local t = TD.TRAITS[w.trait]
  ns.SetIcon(bar.icon, creepIcon(w.trait, TD.Theme(S.active and S.wave or S.wave + 1)))
  bar.next:SetText(("%s %d %s %s%s. Use %s."):format(S.active and "Now:" or "Next:", w.count,
    colored(w.elem), t.name, t.note and (" (" .. t.note .. ")") or "", colored(TD.WeakAgainst(w.elem))))
  bar.start:SetOn(TD.CanStartWave(S))
  bar.start.label:SetText(S.freePick and "Choose an element" or "Start wave")
  bar.auto.label:SetText(store().auto and "Auto: on" or "Auto: off")
  bar.speed.label:SetText("Speed " .. store().speed .. "x")
  bar.pause.label:SetText(paused and "Resume" or "Pause")

  pauseBar:SetShown(paused or S.over)
  if paused or S.over then
    pauseBar.text:SetText(S.over and ("Lost at wave " .. S.wave) or "Paused")
    pauseBar.resume:SetShown(not S.over)
    pauseBar.restart.label:SetText(S.over and "New game" or "Start over")
  end

  local text = messageFor > 0 and message or nil
  banner:SetShown(text ~= nil)
  if text then banner.label:SetText(text) end
end

-- The two portals: a turning swirl, a slow glow, and sparks that leave the blue
-- one and get pulled into the red one.
local FRAMES, TURN = 32, 1.5 -- pictures in the sheet, seconds to play them
local function makePortal(sheet, x, y, r, g, b, inward)
  local p = { x = x, y = y, inward = inward, time = 0, sparks = {} }
  p.glow = ground:CreateTexture(nil, "BORDER")
  p.glow:SetTexture(ART .. "shot.tga")
  p.glow:SetVertexColor(r, g, b)
  p.swirl = ground:CreateTexture(nil, "ARTWORK")
  p.swirl:SetTexture(ART .. sheet)
  p.swirl:SetSize(CELL * 0.82, CELL * 0.82) -- fits inside the stone ring
  place(p.swirl, x, y)
  for i = 1, 7 do
    local t = ground:CreateTexture(nil, "OVERLAY")
    t:SetTexture(ART .. "shot.tga")
    t:SetVertexColor(r, g, b)
    p.sparks[i] = { t = t, at = i / 7, angle = i * 2.4 }
  end
  portals[#portals + 1] = p
end
local function drawPortals(dt)
  for _, p in ipairs(portals) do
    p.time = p.time + dt * (S.active and 1.6 or 1)
    local frame = FRAMES - 1 - math.floor(p.time / TURN * FRAMES) % FRAMES -- played backwards, so it spins inwards
    local col, row = frame % 8, math.floor(frame / 8)
    p.swirl:SetTexCoord(col / 8, (col + 1) / 8, row / 4, (row + 1) / 4)
    local beat = 0.5 + 0.5 * math.sin(p.time * 2.2)
    p.glow:SetSize(CELL * (2.2 + 0.5 * beat), CELL * (2.2 + 0.5 * beat))
    p.glow:SetAlpha(0.18 + 0.27 * beat)
    place(p.glow, p.x, p.y)
    for _, k in ipairs(p.sparks) do
      k.at = k.at + dt * 0.55
      if k.at >= 1 then k.at, k.angle = k.at - 1, math.random() * 6.28 end
      local far = p.inward and 1 - k.at or k.at
      local a = k.angle + k.at * 2.2
      local size = 5 + 5 * (1 - far)
      k.t:SetSize(size, size)
      k.t:SetAlpha(math.min(1, k.at * 5, (1 - k.at) * 3))
      place(k.t, p.x + math.cos(a) * (0.15 + far * 0.95), p.y + math.sin(a) * (0.15 + far * 0.95))
    end
  end
end

local function onUpdate(_, dt)
  dt = math.min(dt, 0.1)
  if chooser:IsShown() then return end
  local db = store()
  if not paused and not S.over then
    if S.active or #S.creeps > 0 or #S.shots > 0 then
      TD.Update(S, dt * db.speed)
    elseif db.auto and S.wave > 0 and TD.CanStartWave(S) and #S.creeps == 0 then
      autoWait = autoWait - dt
      if autoWait <= 0 then TD.StartWave(S) end
    end
  end
  if S.wave ~= lastWave then
    lastWave = S.wave
    ns.Best("siegeWave", S.wave)
    ns.CheckAchievements()
  end
  if snow:IsShown() then snow:Fall(dt) end
  drawPortals(dt)
  messageFor = math.max(0, messageFor - dt)
  drawCreeps()
  aimWeapons(dt)
  drawEffects(dt)

  local x, y
  if board:IsMouseOver() then x, y = cursorCell() end
  local free = x and TD.CanBuild(S, x, y)
  local tower = x and S.towers[TD.CellId(x, y)]
  hoverMark:SetShown((placing and free or not placing and tower) and true or false)
  if x then place(hoverMark, x, y) end
  ghost:SetShown((placing and free) and true or false)
  if placing and free then
    ghost:SetTexture(towerIcon(placing))
    place(ghost, x, y)
    local size = TD.Range(placing, 1) * CELL * 2 * 60 / 58
    ring:SetSize(size, size)
    place(ring, x, y)
    ring:Show()
    showHelped(placing, 1, x, y)
  elseif placing then
    ring:Hide()
    showHelped()
  end

  local gold = math.floor(S.gold)
  if dirty or gold ~= lastGold then
    lastGold = gold
    refreshPanel()
    if dirty then refreshTowers() end
    dirty = false
  end
  refreshHud()
end

-- ---------------------------------------------------------------- setup
-- The page that asks which road to defend, before every new game.
local function buildChooser()
  chooser = CreateFrame("Frame", nil, root)
  chooser:SetFrameLevel(field:GetFrameLevel() + 10)
  chooser:SetPoint("TOPLEFT", -8, 4)
  chooser:SetPoint("BOTTOMRIGHT", 8, -8)
  chooser:EnableMouse(true)
  ns.Rect(chooser, "BACKGROUND", 0.09, 0.08, 0.07):SetAllPoints()
  local title = ns.Text(chooser, 20)
  title:SetPoint("TOPLEFT", 22, -24)
  title:SetText("Choose a road")
  title:SetTextColor(1, 0.82, 0.35)
  chooser.note = ns.Text(chooser, 12)
  chooser.note:SetPoint("TOPLEFT", 22, -54)
  chooser.back = ns.Button(chooser, 130, 28, "Back to my game", function() chooser:Hide() end)
  chooser.back:SetPoint("TOPRIGHT", -20, -20)
  chooser.cards = {}
  local n = #TD.ROADS
  local w = n <= 3 and 246 or 180 -- the cards share the width
  local left = (794 + 16 - (n * w + (n - 1) * 12)) / 2 -- centred in the chooser (the game area and 8 on each side)
  local pic = w - 8
  for i, road in ipairs(TD.ROADS) do
    local c = ns.Button(chooser, w, pic + 98, nil, function()
      if chooser.running and chooser.sure ~= road then -- ending a game takes a second click
        chooser.sure = road
        chooser:Refresh()
        return
      end
      newGame(road.id)
      chooser:Hide()
    end)
    c:SetPoint("TOPLEFT", left + (i - 1) * (w + 12), -88)
    c.picture = c:CreateTexture(nil, "ARTWORK")
    c.picture:SetSize(pic, pic)
    c.picture:SetPoint("TOP", 0, -4)
    local name = ns.Text(c, 16)
    name:SetPoint("TOPLEFT", 12, -(pic + 14))
    name:SetText(road.name)
    name:SetTextColor(1, 0.82, 0.35)
    local text = ns.Text(c, 12)
    text:SetPoint("TOPLEFT", 12, -(pic + 38))
    text:SetWidth(w - 20)
    text:SetJustifyH("LEFT")
    text:SetText(road.text)
    c.best = ns.Text(c, 12)
    c.best:SetPoint("TOPLEFT", 12, -(pic + 72))
    c.best:SetTextColor(0.6, 0.85, 0.5)
    c.road = road
    chooser.cards[i] = c
  end
  function chooser:Open()
    self.running, self.sure = not S.over and not untouched(), nil
    paused = S.active or #S.creeps > 0
    self.back:SetShown(self.running)
    self.note:SetText(self.running and "|cffff8d7aThis ends the game you are playing now.|r" or "Every road keeps its own best wave.")
    for _, c in ipairs(self.cards) do
      c.picture:SetTexture((mapPicture(c.road)))
    end
    self:Refresh()
    self:Show()
  end
  function chooser:Refresh()
    local roads = store().roads
    for _, c in ipairs(self.cards) do
      local best, sure = roads[c.road.id] or 0, self.sure == c.road
      c.best:SetText(sure and "|cffff8d7aClick again to end your game|r" or best > 0 and "Best: wave " .. best or "Not played yet")
      if sure then c.edge:SetColorTexture(1, 0.55, 0.48) else c.edge:SetColorTexture(0.45, 0.36, 0.18) end
    end
  end
end

function game:Create(frame)
  root = frame
  local W, H = MAP_W, MAP_H

  hud = CreateFrame("Frame", nil, root)
  hud:SetPoint("TOPLEFT")
  hud:SetSize(794, 24)
  local x = 2
  for _, item in ipairs({ { "gold", 120, "coin" }, { "wood", 95, "wood" }, { "lives", 100, "life" },
                          { "wave", 150 }, { "interest", 115 }, { "score", 110 } }) do
    if item[3] then
      local icon = ns.Icon(hud, "ARTWORK", ART .. item[3] .. ".tga", 18)
      icon:SetPoint("LEFT", x, 0)
    end
    local t = ns.Text(hud, 14)
    t:SetPoint("LEFT", x + (item[3] and 22 or 0), 0)
    hud[item[1]] = t
    x = x + item[2]
  end
  hud.gold:SetTextColor(1, 0.82, 0.35)
  hud.wood:SetTextColor(0.56, 0.84, 0.48)

  board = CreateFrame("Button", nil, root)
  board:SetPoint("TOPLEFT", 0, -28)
  board:SetSize(W, H)
  board:SetClipsChildren(true)
  board:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  board:SetScript("OnClick", boardClick)
  ground = CreateFrame("Frame", nil, board)
  ground:SetAllPoints()
  field = CreateFrame("Frame", nil, board)
  field:SetAllPoints()
  field:SetFrameLevel(ground:GetFrameLevel() + 2)

  map = ground:CreateTexture(nil, "BACKGROUND")
  map:SetAllPoints()
  snow = ns.Snow(board, MAP_W, MAP_H, 34)
  snow:SetFrameLevel(field:GetFrameLevel() + 1)

  makePortal("portal_in.tga", 2.017, 0.463, 0.45, 0.78, 1, false)
  makePortal("portal_out.tga", 5.017, 0.463, 1, 0.45, 0.32, true)

  ring = field:CreateTexture(nil, "BACKGROUND")
  ring:SetTexture(ART .. "range.tga")
  ring:SetVertexColor(1, 0.85, 0.78)
  marker = ns.Rect(ground, "BORDER", 0.75, 1, 0.45, 0.45)
  marker:SetSize(CELL, CELL)
  hoverMark = ns.Rect(ground, "BORDER", 0.75, 1, 0.45, 0.28)
  hoverMark:SetSize(CELL, CELL)

  ghost = field:CreateTexture(nil, "OVERLAY")
  ghost:SetSize(TOWER_SIZE, TOWER_SIZE)
  ghost:SetAlpha(0.85)
  grid = {} -- shows the free squares while a tower is being placed
  for cy = 1, TD.ROWS do
    for cx = 1, TD.COLS do
      local tile = ns.Rect(ground, "BORDER", 0.82, 1, 0.6, 0.15)
      tile:SetSize(CELL - 2, CELL - 2)
      place(tile, cx, cy)
      grid[TD.CellId(cx, cy)] = tile
    end
  end

  pauseBar = CreateFrame("Frame", nil, board)
  pauseBar:SetFrameLevel(field:GetFrameLevel() + 3)
  pauseBar:SetSize(390, 42)
  pauseBar:SetPoint("BOTTOM", 0, 8)
  pauseBar:EnableMouse(true)
  ns.Rect(pauseBar, "BACKGROUND", 0.45, 0.36, 0.18):SetAllPoints()
  local pauseFill = ns.Rect(pauseBar, "BORDER", 0.09, 0.08, 0.07)
  pauseFill:SetPoint("TOPLEFT", 1, -1)
  pauseFill:SetPoint("BOTTOMRIGHT", -1, 1)
  pauseBar.text = ns.Text(pauseBar, 15)
  pauseBar.text:SetPoint("LEFT", 14, 0)
  pauseBar.text:SetTextColor(1, 0.82, 0.35)
  pauseBar.restart = ns.Button(pauseBar, 150, 28, "Restart", function()
    chooser:Open()
  end)
  pauseBar.restart:SetPoint("RIGHT", -7, 0)
  pauseBar.resume = ns.Button(pauseBar, 100, 28, "Resume", function() paused = false end)
  pauseBar.resume:SetPoint("RIGHT", pauseBar.restart, "LEFT", -6, 0)

  banner = CreateFrame("Frame", nil, board)
  banner:SetFrameLevel(field:GetFrameLevel() + 2)
  banner:SetSize(W, 30)
  banner:SetPoint("CENTER", 0, 60)
  ns.Rect(banner, "BACKGROUND", 0, 0, 0, 0.75):SetAllPoints()
  banner.label = ns.Text(banner, 16, "CENTER")
  banner.label:SetPoint("CENTER")
  banner.label:SetTextColor(1, 0.82, 0.35)

  panel = CreateFrame("Frame", nil, root)
  panel:SetPoint("TOPLEFT", W + 10, -28)
  panel:SetSize(210.5, H)
  ns.Rect(panel, "BACKGROUND", 0.13, 0.115, 0.095):SetAllPoints()
  local box = CreateFrame("Frame", nil, panel)
  box:SetPoint("TOPLEFT", 6, -6)
  box:SetSize(198.5, 149)
  ns.Rect(box, "BACKGROUND", 0.43, 0.33, 0.16):SetAllPoints()
  local boxFill = ns.Rect(box, "BORDER", 0.20, 0.17, 0.14)
  boxFill:SetPoint("TOPLEFT", 1, -1)
  boxFill:SetPoint("BOTTOMRIGHT", -1, 1)
  panel.title = ns.Text(box, 14)
  panel.title:SetPoint("TOPLEFT", 9, -8)
  panel.title:SetTextColor(1, 0.82, 0.35)
  panel.price = ns.Text(box, 12, "RIGHT")
  panel.price:SetPoint("TOPRIGHT", -9, -9)
  panel.price:SetTextColor(1, 0.82, 0.35)
  panel.body = ns.Text(box, 11)
  panel.body:SetWidth(182)
  panel.body:SetJustifyV("TOP")
  panel.body:SetSpacing(2)
  panel.upgrade = ns.Button(box, 92, 22, nil, function()
    if selected and TD.Upgrade(S, selected) then
      ns.Sound("upgrade")
      builtTower(S.towers[selected].key)
    end
    dirty = true
  end)
  panel.upgrade:SetPoint("BOTTOMLEFT", 6, 5)
  panel.upgrade.fill:SetColorTexture(0.45, 0.33, 0.09)
  panel.sell = ns.Button(box, 88, 22, nil, function()
    if selected and TD.Sell(S, selected) then ns.Sound("sell", 2) end
    selected, dirty = nil, true
  end)
  panel.sell:SetPoint("BOTTOMRIGHT", -6, 5)

  panel.shop = {}
  local top = -165
  -- column: where it starts, next to the section before.
  local GAP = 12
  local function section(title, note, items, column)
    local from = column or 0
    if column then top = top + 17 + 33 + GAP end
    local h = ns.Text(panel, 12)
    h:SetPoint("TOPLEFT", 8 + from * 33.2, top)
    h:SetText(title)
    if note then
      local n = ns.Text(panel, 11, "RIGHT")
      n:SetPoint("TOPRIGHT", -8, top)
      n:SetText(note)
      n:SetTextColor(0.79, 0.74, 0.62)
    end
    top = top - 17
    for i, item in ipairs(items) do
      local b = ns.Button(panel, 32, 32, nil, shopClick)
      b:SetPoint("TOPLEFT", 6 + (i - 1 + from) % 6 * 33.2, top - math.floor((i - 1) / 6) * 33)
      b.fill:SetColorTexture(0.05, 0.045, 0.035)
      b.tower, b.research = item.tower, item.research
      b.icon = ns.Icon(b, "ARTWORK", ART .. item.art .. ".tga", 29)
      b.icon:SetPoint("CENTER")
      local aura = item.tower and TD.IsAura(item.tower)
      if aura then -- a small sign for what it gives
        local sign = b:CreateTexture(nil, "OVERLAY")
        sign:SetTexture(ART .. "a_" .. aura .. ".tga")
        sign:SetSize(14, 14)
        sign:SetPoint("BOTTOMRIGHT", 0, 0)
      end
      if item.research and TD.ELEMENTS[item.research] then
        b.badge = ns.Text(b, 11, "RIGHT")
        b.badge:SetPoint("BOTTOMRIGHT", -3, 2)
      end
      b:SetScript("OnEnter", function(self) hovered = self; dirty = true end)
      b:SetScript("OnLeave", function(self) if hovered == self then hovered = nil; dirty = true end end)
      panel.shop[#panel.shop + 1] = b
    end
    top = top - math.ceil(#items / 6) * 33 - GAP
  end
  local function towers(...)
    local list = {}
    for i = 1, select("#", ...) do
      local key = select(i, ...)
      list[i] = { tower = key, art = "t_" .. key }
    end
    return list
  end
  section("Basic towers", nil, towers("arrow", "cannon", "sky"))
  section("Aura towers", nil, towers("FE", "WN", "LN"), 3)
  section("Elemental towers", nil, towers(unpack(TD.ORDER)))
  local combos = {}
  for i = 1, 5 do
    for j = i + 1, 6 do
      local key = TD.ORDER[i] .. TD.ORDER[j]
      if not TD.IsAura(key) then combos[#combos + 1] = key end
    end
  end
  combos[#combos + 1] = "top"
  section("Combo towers", nil, towers(unpack(combos)))
  local research = {}
  for i, e in ipairs(TD.ORDER) do research[i] = { research = e, art = "r_" .. e } end
  research[7] = { research = "interest", art = "coin" }
  research[8] = { research = "lives", art = "life" }
  section("Research", "1 wood each", research)

  bar = CreateFrame("Frame", nil, root)
  bar:SetPoint("BOTTOMLEFT")
  bar:SetSize(794, 32)
  bar.icon = ns.Icon(bar, "ARTWORK", nil, 32)
  bar.icon:SetPoint("LEFT", 1, 0)
  bar.next = ns.Text(bar, 12)
  bar.next:SetPoint("LEFT", 39, 0)
  bar.start = ns.Button(bar, 120, 26, "Start wave", function()
    if TD.StartWave(S) then paused = false end
  end)
  bar.start:SetPoint("RIGHT", 0, 0)
  bar.pause = ns.Button(bar, 76, 26, "Pause", function() paused = not paused end)
  bar.pause:SetPoint("RIGHT", bar.start, "LEFT", -6, 0)
  bar.speed = ns.Button(bar, 76, 26, "Speed 1x", function()
    store().speed = store().speed % 3 + 1
  end)
  bar.speed:SetPoint("RIGHT", bar.pause, "LEFT", -6, 0)
  bar.auto = ns.Button(bar, 76, 26, "Auto: off", function()
    store().auto = not store().auto
  end)
  bar.auto:SetPoint("RIGHT", bar.speed, "LEFT", -6, 0)

  S = TD.Load(store().run)
  if not S then S = TD.New() end -- the road is chosen first, see game:Show
  buildChooser()
  for _, t in pairs(S.towers) do builtTower(t.key) end -- towers from before achievements existed
  root:SetScript("OnUpdate", onUpdate)
end

function game:Show()
  -- A wave in progress waits for you to press Resume.
  paused = S.active or #S.creeps > 0
  applyRoad()
  chooser:SetShown(false)
  if untouched() then chooser:Open() end
  if S.moved then
    say("The road has changed. You got the gold back for " .. S.moved .. (S.moved == 1 and " tower." or " towers."))
    messageFor, S.moved = 7, nil
  end
end
function game:Pause()
  if S then paused = S.active or #S.creeps > 0 end
  placing, hovered = nil, nil
end
function game:Status()
  local db = store()
  local run = db.run
  local best = db.best > 0 and ("Best: wave " .. db.best) or "Not played yet"
  if TD.Load(run) and run.wave > 0 then return ("Continue at wave %d. %s"):format(run.wave, best) end
  return best
end

game.help = {
  about = "Monsters leave the blue portal and follow the road to the red one. Build towers next to the road and stop them before they get through.",
  { ART .. "t_arrow.tga", "Build towers", "Click a tower in the list, then a free square. Click a tower on the map to upgrade or sell it. Shift places several, right-click cancels." },
  { ART .. "m_murloc1.tga", "Start the waves", "First choose an element under Research, then press Start wave. The line at the bottom shows what comes next and which element hurts it. Auto starts waves for you." },
  { ART .. "t_F.tga", "Use the right element", "A tower does double damage to one element and half to another. Point at a tower to see which. Basic towers do the same damage to all." },
  { ART .. "wood.tga", "Research", "Every 3rd wave and every boss gives wood. Spend it on a new element, more interest or extra lives. Only your first element comes without a guardian to beat." },
  { ART .. "t_LF.tga", "Combo towers", "Own two elements to build the tower that mixes them. Three of the 15 are aura towers, which make the towers around them better. All six elements unlock the Worldheart." },
  { ART .. "coin.tga", "Save gold", "After every wave you earn interest on the gold you did not spend, 10% to begin with. Saving pays off, as long as your towers hold." },
  { ART .. "life.tga", "Protect your lives", "You have 20 lives. A monster that gets through costs 1, a boss or a guardian costs 3. Some fly, and the Cannon Tower can't hit those." },
  { ART .. "m_boss1.tga", "Win", "Clear all 30 waves. Every 10th wave is a boss. After that you can keep going for as long as you last. Then try another road." },
}

ns.RegisterGame(game)
