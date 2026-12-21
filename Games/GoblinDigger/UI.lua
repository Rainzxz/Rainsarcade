-- Goblin Digger: drawing and input.
local _, ns = ...
local D = ns.Digger
local ART = "Interface\\AddOns\\RainsArcade\\Media\\Digger\\"
local COIN = "Interface\\AddOns\\RainsArcade\\Media\\Siege\\coin.tga"
local VIEW_W, VIEW_H = 573.5, 505.5
local CELL = VIEW_W / 11
local VIEW_ROWS = VIEW_H / CELL
local TOWN_CAM = -0.83
local GOLD, GREEN, RED, GREY = "|cffffd45e", "|cff8fd67a", "|cffff6a5d", "|cffc9bd9f"

local game = {
  id = "goblindigger", name = "Goblin Digger", icon = ART .. "i_game.tga",
  text = "Dig for ore, get home in time, buy upgrades and open the gate at the bottom.",
}

local S, paused
local showX, showY = D.SHAFT, D.PARK_Y -- where the vehicle is drawn
local root, view, world, surface, front, shade, hud, panel, bar, banner, pauseBar
local tiles, corners, skies, houses, windows = {}, {}, {}, {}, {}
local bits, puffs, floats = {}, {}, {}
local pod, flames = nil, {}
local camX, camY, originC, originR = D.SHAFT, TOWN_CAM, nil, nil
local holding, face, clock, dirty, panelDirty = false, "r", 0, true, true
local message, messageFor, homeFuel, homeCheck, lastBlocked = nil, 0, 0, 0, 0

local function store()
  RainsArcadeDB.digger = RainsArcadeDB.digger or { deepest = 0 }
  return RainsArcadeDB.digger
end
local floor, comma = math.floor, ns.Comma
local function say(text, time) message, messageFor = text, time or 3 end
local function newGame()
  S = D.New()
  store().run = S
  camX, camY, paused, dirty, panelDirty = D.SHAFT, TOWN_CAM, false, true, true
end

-- ---------------------------------------------------------------- the mine on screen
local function place(region, x, y)
  region:ClearAllPoints()
  region:SetPoint("CENTER", view, "TOPLEFT", VIEW_W / 2 + (x - camX) * CELL, -VIEW_H / 2 - (y - camY) * CELL)
end

-- Each mine look: tint of the ground and tunnels, and what hangs in the tunnels.
local SKINS = {
  old = {},
  frozen = { ground = { 0.44, 0.74, 1.00 }, hole = { 0.72, 0.88, 1.00 }, top = "ice", floor = "snowfloor" },
  jungle = { ground = { 0.47, 0.80, 0.40 }, hole = { 0.62, 0.74, 0.50 }, top = "vines", floor = "grass" },
  crystal = { ground = { 0.62, 0.46, 0.92 }, hole = { 0.74, 0.58, 0.95 }, dots = "crystals" },
}
local skin, drillFile, christmas, season, hat, snow, arrow = SKINS.old, "pod_", false, nil, nil, nil, nil
local LAYERS = { { 1, 1.00, 0.90, 0.80 }, { 28, 0.92, 0.74, 0.62 }, { 75, 0.70, 0.56, 0.62 }, { 150, 0.50, 0.46, 0.68 },
                 { 236, 0.42, 0.36, 0.58 }, { 241, 0.62, 0.30, 0.28 } }
local function groundColor(r)
  local a, b = LAYERS[1], LAYERS[#LAYERS]
  for i = 1, #LAYERS - 1 do
    if r >= LAYERS[i][1] and r <= LAYERS[i + 1][1] then a, b = LAYERS[i], LAYERS[i + 1] end
  end
  if r > b[1] then a = b end
  local t = a == b and 0 or (r - a[1]) / (b[1] - a[1])
  local red, green, blue = a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
  local g = skin.ground
  if g then return red * g[1], green * g[2], blue * g[3] end
  return red, green, blue
end

-- The square being dug opens up halfway through.
local function isOpen(c, r)
  local g = S.dig
  return D.IsDug(S, c, r) or (g and g.c == c and g.r == r and g.t > g.dur * 0.5) or false
end

local function drawTiles()
  for j = 0, 11 do
    for i = 0, 12 do
      local w = tiles[j * 13 + i + 1]
      local c, r = originC + i, originR + j
      local ground = r >= 1
      w.dirt:SetShown(ground)
      local open = ground and isOpen(c, r)
      w.hole:SetShown(open)
      w.thing:SetShown(false); w.top:SetShown(false); w.floor:SetShown(false)
      if ground then
        local u, v = c % 4 / 4, r % 4 / 4
        w.dirt:SetTexCoord(u, u + 0.25, v, v + 0.25)
        w.dirt:SetVertexColor(groundColor(r))
        if open then
          local k = (isOpen(c, r - 1) and 1 or 0) + (isOpen(c + 1, r) and 2 or 0) + (isOpen(c, r + 1) and 4 or 0) + (isOpen(c - 1, r) and 8 or 0)
          local x, y = k % 4 * 128, floor(k / 4) * 128
          w.hole:SetTexCoord((x + 0.5) / 512, (x + 127.5) / 512, (y + 0.5) / 512, (y + 127.5) / 512)
          if skin.top and r > 1 and not isOpen(c, r - 1) then w.top:SetShown(true) end
          if skin.floor and not isOpen(c, r + 1) then w.floor:SetShown(true) end
        else
          local kind = D.Tile(S, c, r)
          if kind ~= "dirt" and kind ~= "wall" then
            w.thing:SetTexture(ART .. "o_" .. kind .. ".tga")
            local flip = D.Random(S.seed, c, r, 5) < 0.5
            w.thing:SetTexCoord(flip and 1 or 0, flip and 0 or 1, 0, 1)
            w.thing:SetShown(true)
          elseif skin.dots and D.Random(S.seed, c, r, 6) < 0.13 then
            w.top:SetShown(true)
          end
        end
      end
      -- Where four open squares meet, cover the bit of earth in the middle.
      corners[j * 13 + i + 1]:SetShown(open and isOpen(c + 1, r) and r + 1 >= 1 and isOpen(c, r + 1) and isOpen(c + 1, r + 1) or false)
    end
  end
end

local function moveCamera(dt, jump)
  showX, showY = D.Shown(S)
  local x = math.max(6, math.min(D.COLS - 5, showX))
  -- Near the surface the view moves up to show the whole town.
  local lift = (D.PARK_Y - TOWN_CAM) * math.max(0, 1 - (showY - D.PARK_Y) / 4)
  local y = math.max(TOWN_CAM, math.min(D.BOTTOM + 1.5 - VIEW_ROWS / 2, showY - lift))
  local k = jump and 1 or math.min(1, dt * 7)
  camX, camY = camX + (x - camX) * k, camY + (y - camY) * k
  local c, r = floor(camX + 0.5) - 6, floor(camY + 0.5) - 5
  if c ~= originC or r ~= originR then originC, originR, dirty = c, r, true end
  world:ClearAllPoints()
  world:SetPoint("TOPLEFT", view, "TOPLEFT", VIEW_W / 2 + (originC - 0.5 - camX) * CELL, -VIEW_H / 2 - (originR - 0.5 - camY) * CELL)
  local sky = camY - VIEW_ROWS / 2 < 1.2
  surface:SetShown(sky)
  if sky then
    for i, t in ipairs(skies) do place(t, D.SHAFT + (i - 2) * 11, -2.35) end
    place(houses.picture, D.SHAFT, -2.35)
  end
end

-- ---------------------------------------------------------------- vehicle and small effects
local function particle(pool, limit, make)
  for _, p in ipairs(pool) do if p.left <= 0 then return p end end
  if #pool >= limit then return end
  local p = { left = 0, t = make() }
  pool[#pool + 1] = p
  return p
end
local function throwBit(x, y, vx, vy)
  local p = particle(bits, 40, function()
    local t = front:CreateTexture(nil, "OVERLAY")
    t:SetTexture(ART .. "bit.tga")
    return t
  end)
  if not p then return end
  p.x, p.y, p.vx, p.vy, p.left = x, y, vx, vy, 0.5
  local r, g, b = groundColor(floor(y))
  p.t:SetVertexColor(0.75 * r, 0.52 * g, 0.34 * b)
  local size = 4 + math.random() * 5
  p.t:SetSize(size, size)
  p.t:Show()
end
local function puffSmoke(x, y)
  local p = particle(puffs, 16, function()
    local t = front:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(ART .. "puff.tga")
    return t
  end)
  if p then p.x, p.y, p.left = x, y, 1; p.t:Show() end
end
local function floatText(text, x, y)
  local p = particle(floats, 6, function() return ns.Text(shade, 14, "CENTER") end)
  if p then
    p.x, p.y, p.left = x, y, 1.3
    p.t:SetText(text)
    p.t:Show()
  end
end
local function drawEffects(dt)
  for _, p in ipairs(bits) do
    if p.left > 0 then
      p.left = p.left - dt
      p.vy = p.vy + 14 * dt
      p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
      place(p.t, p.x, p.y)
      if p.left <= 0 then p.t:Hide() end
    end
  end
  for _, p in ipairs(puffs) do
    if p.left > 0 then
      p.left = p.left - dt
      p.y, p.x = p.y - 0.55 * dt, p.x - 0.2 * dt
      local size = 10 + (1 - p.left) * 20
      p.t:SetSize(size, size)
      p.t:SetAlpha(math.max(0, p.left) * 0.5)
      place(p.t, p.x, p.y)
      if p.left <= 0 then p.t:Hide() end
    end
  end
  for _, p in ipairs(floats) do
    if p.left > 0 then
      p.left = p.left - dt
      p.y = p.y - 0.7 * dt
      p.t:SetAlpha(math.min(1, math.max(0, p.left) * 2))
      place(p.t, p.x, p.y)
      if p.left <= 0 then p.t:Hide() end
    end
  end
end

local function drawPod(dt, active)
  clock = clock + dt
  local g = S.dig
  local aim = g and g.dir or nil
  if aim == "l" or aim == "r" then face = aim
  elseif not g and math.abs(S.vx) > 0.3 then face = S.vx > 0 and "r" or "l" end
  local turning = g and active and floor(clock * 14) % 2 == 1
  local art = drillFile .. ((aim == "d" or aim == "u") and aim or "r") .. (turning and 2 or 1)
  if pod.art ~= art then
    pod.art = art
    pod:SetTexture(ART .. art .. ".tga")
  end
  pod:SetTexCoord(face == "l" and 1 or 0, face == "l" and 0 or 1, 0, 1)
  local shake = g and active and 0.012 or 0
  local x, y = showX + math.sin(clock * 71) * shake, showY + math.cos(clock * 57) * shake
  place(pod, x, y)
  hat:SetShown(christmas)
  if christmas then
    hat:SetTexCoord(face == "l" and 1 or 0, face == "l" and 0 or 1, 0, 1)
    place(hat, x + (face == "l" and 0.02 or -0.02), y - 0.25)
  end
  local flying = active and holding and not S.parked and not g and (S.vy < -0.2 or D.IsDug(S, floor(S.x + 0.5), floor(S.y + 0.5) + 1))
  for i, f in ipairs(flames) do
    f:SetShown(flying and true or false)
    if flying then
      place(f, x + (i == 1 and -0.24 or 0.16), y + 0.5)
      f:SetSize(16, 20 + math.sin(clock * 40 + i) * 5)
    end
  end
  if active then
    pod.smoke = (pod.smoke or 0) - dt
    if pod.smoke <= 0 then
      pod.smoke = g and 0.14 or 0.35
      puffSmoke(x + (face == "l" and 0.23 or -0.23), y - 0.42)
    end
    if g then
      pod.dust = (pod.dust or 0) - dt
      if pod.dust <= 0 then
        pod.dust = 0.05
        local dx, dy = aim == "r" and 1 or aim == "l" and -1 or 0, aim == "d" and 1 or aim == "u" and -1 or 0
        throwBit(x + dx * 0.5 + (math.random() - 0.5) * 0.5, y + dy * 0.5 + (math.random() - 0.5) * 0.5,
          -dx * 2 + (math.random() - 0.5) * 3, -dy * 1.5 - 1 - math.random() * 2)
      end
    end
  end
  local deep = math.max(0, math.min(1, (showY - 1) / 14))
  shade.dark:SetAlpha(deep * 0.88)
  place(shade.dark, showX, showY)
end

local function pointer()
  local scale = view:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  return (cx / scale - view:GetLeft() - VIEW_W / 2) / CELL + camX, (view:GetTop() - cy / scale - VIEW_H / 2) / CELL + camY
end

-- The arrow next to the vehicle: where it is heading, or where it would go.
local function drawArrow(dt, active)
  local px, py = pointer()
  local dx, dy = px - S.x, py - S.y
  local g = S.dig
  if g then -- it digs straight, whatever the pointer says
    dx, dy = g.dir == "r" and 1 or g.dir == "l" and -1 or 0, g.dir == "d" and 1 or g.dir == "u" and -1 or 0
  end
  local inside = math.abs(px - camX) * CELL < VIEW_W / 2 and math.abs(py - camY) * CELL < VIEW_H / 2
  local show = active and (g or inside and dx * dx + dy * dy > 0.09 and (not S.parked or py > 0.9)) and true or false
  if S.parked and show then dx, dy = 0, 1 end -- the only way out of town is down
  arrow:SetShown(show)
  if not show then arrow.angle = nil; return end
  local want = math.atan2(-dy, dx)
  local turn = (want - (arrow.angle or want) + math.pi) % (2 * math.pi) - math.pi
  arrow.angle = (arrow.angle or want) + turn * math.min(1, dt * 18)
  arrow:SetRotation(arrow.angle)
  arrow:SetAlpha((holding or g) and 1 or 0.45)
  local far = 1.0 + ((holding or g) and math.sin(clock * 7) * 0.05 or 0)
  place(arrow, showX + math.cos(arrow.angle) * far, showY - math.sin(arrow.angle) * far)
end

-- What you hear all the time: drilling and flying, for as long as they last.
local warned -- the low fuel warnings given on this trip
local function drawSound(active)
  local g = active and S.dig
  local kind = g and D.Tile(S, g.c, g.r)
  ns.Loop("drill", g and (kind and D.TILES[kind].hard >= 2 and "d_rock" or "d_dirt") or nil)
  ns.Loop("fly", active and holding and not g and not S.parked and "d_fly" or nil, 0.12)
  if S.parked then warned = 0 end
end
local ORE_SOUND = { copper = "d_ore1", tin = "d_ore1", iron = "d_ore1", mithril = "d_ore2", thorium = "d_ore2", ruby = "d_ore3", saph = "d_ore3" }
local DAMAGE_SOUND = { lava = "d_lava", gas = "d_gas", fall = "d_crash" }

local openWindow
local function achieve(what, a, b)
  if what == "ore" then ns.Mark("ores", a); ns.Bump("oreMined")
  elseif what == "find" then ns.Bump(a == "fossil" and "fossils" or "chests")
  elseif what == "damage" then
    if b ~= "lava" or S.hull <= 0 then return end
    ns.Bump("hotStuff")
  elseif what == "towed" then
    S.towed = true
    ns.Bump("towed")
  elseif what == "town" then
    if D.CargoCount(S) >= D.Value(S, "cargo") then ns.Bump("fullHold") end
    if a and a < 1 then ns.Bump("fumes") end
    if b and b < 5 then ns.Bump("dented") end
  elseif what == "won" then
    if S.tracked and not S.towed then ns.Bump("perfectMine") end
  elseif what ~= "dug" then return end
  if what == "dug" and b % 5 ~= 0 and b < 246 then return end -- depth only changes the list now and then
  ns.CheckAchievements()
end
function D.Emit(what, a, b, c)
  if what == "dug" then
    dirty, panelDirty = true, true
    for _ = 1, 7 do throwBit(a + (math.random() - 0.5) * 0.7, b + (math.random() - 0.5) * 0.7, (math.random() - 0.5) * 4, -math.random() * 3) end
  elseif what == "ore" then
    ns.Sound(ORE_SOUND[a], 3)
    floatText("+1 " .. D.TILES[a].name, S.x, S.y - 0.6)
    if D.CargoCount(S) >= D.Value(S, "cargo") then say("Your cargo hold is full. Time to go home.") end
  elseif what == "full" then
    if clock - lastBlocked > 1.2 then
      lastBlocked = clock
      ns.Sound("d_full", 2)
      floatText(RED .. "Hold full|r", S.x, S.y - 0.6)
      say("Your cargo hold is full, so the " .. D.TILES[a].name:lower() .. " stays in the ground. Sell your ore in town, then come back for it.")
    end
  elseif what == "find" then
    ns.Sound(a == "fossil" and "d_fossil" or "d_find", 2) -- bones for fossils, the chest sound for chests
    floatText(GOLD .. "+" .. comma(b) .. " gold|r", S.x, S.y - 0.6)
    say((a == "fossil" and "A fossil! A collector pays " or "An old chest with ") .. comma(b) .. " gold.")
  elseif what == "gateshut" then
    if clock - lastBlocked > 1.2 then
      lastBlocked = clock
      ns.Sound("d_shut")
      say(("The gate stays shut. It opens when you own every upgrade (%d of 25)."):format(a), 4)
    end
  elseif what == "gateopen" then
    ns.Sound("d_open")
    say("The Titan gate swings open!", 5)
  elseif what == "won" then
    ns.Sound("d_treasure")
    local db = store()
    db.golden, db.completed = true, (db.completed or 0) + 1
    ns.UseLook("drill", "gold")
    drillFile = "gold_"
    db.fastest = math.min(db.fastest or S.time, S.time)
    holding, dirty, panelDirty = false, true, true
    openWindow("done")
  elseif what == "damage" then
    ns.Sound(DAMAGE_SOUND[b], 2)
    floatText(RED .. "-" .. a .. " hull|r", S.x, S.y - 0.6)
    panelDirty = true
    if b == "gas" then say("A gas pocket!") elseif b == "lava" then say("Lava!") end
  elseif what == "blocked" then
    if clock - lastBlocked > 1.2 then
      lastBlocked = clock
      ns.Sound("d_blocked", 2)
      floatText(RED .. (b and ("Needs a " .. D.PARTS.drill.value[b] .. " drill") or "Bedrock") .. "|r", S.x, S.y - 0.6)
    end
  elseif what == "towed" then
    ns.Sound("d_towed")
    say(a == "fuel" and "Out of fuel! The goblins towed you home. Your ore is lost."
      or "Your hull broke! The goblins towed you home. Your ore is lost.", 6)
    holding, dirty, panelDirty = false, true, true
  elseif what == "town" then
    holding, dirty, panelDirty = false, true, true
  end
  if S then
    store().deepest = math.max(store().deepest, S.deepest)
    achieve(what, a, b)
  end
end

-- ---------------------------------------------------------------- side panel and shop windows
local function partValue(part, level)
  local v = D.PARTS[part].value[level]
  return part == "engine" and v .. "%" or tostring(v)
end
local function buy(ok, what, sound)
  if ok then ns.Sound(sound or "d_coins", sound and 1 or 2); say(what, 2) else say("Not enough gold") end
  panelDirty = true
end
local function upgrade(part)
  local level = S.level[part]
  if level >= D.MAX_LEVEL then return end
  buy(D.Upgrade(S, part), D.PARTS[part].name .. " upgraded!", "d_part")
  if S.level.drill == D.MAX_LEVEL then ns.Bump("diamond"); ns.CheckAchievements() end
end
local function sell(kind)
  local got = D.SellOre(S, kind)
  if got > 0 then ns.Bump("oreSold"); ns.CheckAchievements() end
  if got > 0 then ns.Sound("d_coins", 2); say("Sold for " .. comma(got) .. " gold", 2) end
  panelDirty = true
end
local function closeWindows() for _, w in pairs(windows) do w:Hide() end end
function openWindow(name)
  closeWindows()
  windows[name]:Show()
  panelDirty = true
end

local function heading(parent, text, y)
  local t = ns.Text(parent, 13)
  t:SetPoint("TOPLEFT", 8, y)
  t:SetText(text)
  t:SetTextColor(1, 0.82, 0.35)
  return t
end
local function sideText(parent, size, y)
  local t = ns.Text(parent, size, "RIGHT")
  t:SetPoint("TOPRIGHT", -8, y)
  return t
end
local function rule(parent, y)
  local t = ns.Rect(parent, "ARTWORK", 0.27, 0.22, 0.14)
  t:SetPoint("TOPLEFT", 8, y)
  t:SetSize(194, 1)
end
local function gild(b, on) -- gold buttons are the ones worth pressing
  if on then b.fill:SetColorTexture(0.56, 0.42, 0.11); b.edge:SetColorTexture(1, 0.83, 0.37)
  else b.fill:SetColorTexture(0.17, 0.14, 0.11); b.edge:SetColorTexture(0.45, 0.36, 0.18) end
end

local function buildMinePanel(p)
  heading(p, "Cargo", -9)
  p.count = sideText(p, 12, -10)
  p.rows = {}
  for i, kind in ipairs(D.ORES) do
    local row = { icon = ns.Icon(p, "ARTWORK", ART .. "i_" .. kind .. ".tga", 23), name = ns.Text(p, 12), worth = ns.Text(p, 12, "RIGHT") }
    local y = -28 - (i - 1) * 25
    row.icon:SetPoint("TOPLEFT", 8, y)
    row.name:SetPoint("TOPLEFT", 37, y - 5)
    row.worth:SetPoint("TOPRIGHT", -8, y - 5)
    row.worth:SetTextColor(1, 0.82, 0.35)
    p.rows[i] = row
  end
  local t = ns.Text(p, 12)
  t:SetPoint("TOPLEFT", 8, -208)
  t:SetText("Worth")
  p.worth = sideText(p, 12, -208)
  p.worth:SetTextColor(1, 0.82, 0.35)
  rule(p, -228)
  heading(p, "At the pointer", -238)
  p.look = ns.Icon(p, "ARTWORK", ART .. "o_rock.tga", 30)
  p.look:SetPoint("TOPLEFT", 7, -257)
  p.lookName = ns.Text(p, 12)
  p.lookName:SetPoint("TOPLEFT", 43, -265)
  p.lookWorth = sideText(p, 12, -265)
  p.lookWorth:SetTextColor(1, 0.82, 0.35)
  p.lookText = ns.Text(p, 11)
  p.lookText:SetPoint("TOPLEFT", 8, -292)
  p.lookText:SetWidth(194)
  rule(p, -326)
  heading(p, "Way home", -336)
  p.home = ns.Text(p, 11)
  p.home:SetPoint("TOPLEFT", 8, -355)
  p.home:SetWidth(194)
  p.home:SetSpacing(3)
  p.teleport = ns.Button(p, 194, 27, "", function()
    if not paused and D.UseTeleport(S) then ns.Sound("d_teleport") end
    panelDirty = true
  end)
  p.teleport:SetPoint("BOTTOMLEFT", 8, 8)
  p.kit = ns.Button(p, 194, 27, "", function()
    if D.UseKit(S) then ns.Sound("d_repair"); floatText(GREEN .. "Hull repaired|r", S.x, S.y - 0.6) end
    panelDirty = true
  end)
  p.kit:SetPoint("BOTTOMLEFT", 8, 40)
end

local function buildTownPanel(p)
  heading(p, "Cargo", -9)
  p.count = sideText(p, 12, -10)
  p.sell = ns.Button(p, 194, 28, "", function() sell() end)
  p.sell:SetPoint("TOPLEFT", 8, -28)
  p.refuel = ns.Button(p, 95, 27, "", function() buy(D.Refuel(S), "Tank filled", "d_refuel") end)
  p.refuel:SetPoint("TOPLEFT", 8, -61)
  p.repair = ns.Button(p, 95, 27, "", function() buy(D.Repair(S), "Hull repaired", "d_repair") end)
  p.repair:SetPoint("TOPLEFT", 107, -61)
  rule(p, -97)
  heading(p, "Workshop", -107)
  p.parts = {}
  for i, part in ipairs(D.PART_ORDER) do
    local y = -126 - (i - 1) * 41
    local back = ns.Rect(p, "BORDER", 0.17, 0.14, 0.11)
    back:SetPoint("TOPLEFT", 8, y)
    back:SetSize(194, 38)
    local icon = ns.Icon(p, "ARTWORK", ART .. "i_" .. part .. ".tga", 28)
    icon:SetPoint("TOPLEFT", 12, y - 5)
    local name = ns.Text(p, 12)
    name:SetPoint("TOPLEFT", 46, y - 5)
    name:SetText(D.PARTS[part].name)
    local change = ns.Text(p, 11)
    change:SetPoint("TOPLEFT", 46, y - 20)
    local b = ns.Button(p, 56, 28, "", function() upgrade(part) end)
    b:SetPoint("TOPLEFT", 141, y - 5)
    p.parts[part] = { change = change, button = b }
  end
  rule(p, -337)
  heading(p, "Supplies", -347)
  p.kit = ns.Button(p, 95, 27, "Repair kit " .. D.KIT_PRICE, function() buy(D.BuyKit(S), "Repair kit bought") end)
  p.kit:SetPoint("TOPLEFT", 8, -366)
  p.teleport = ns.Button(p, 95, 27, "Teleport " .. D.TELEPORT_PRICE, function() buy(D.BuyTeleport(S), "Teleport bought") end)
  p.teleport:SetPoint("TOPLEFT", 107, -366)
  p.have = ns.Text(p, 11)
  p.have:SetPoint("TOPLEFT", 8, -399)
  p.have:SetTextColor(0.79, 0.74, 0.62)
  rule(p, -420)
  heading(p, "Upgrades", -430)
  p.progress = sideText(p, 12, -431)
  local back = ns.Rect(p, "BORDER", 0.43, 0.33, 0.16)
  back:SetPoint("TOPLEFT", 8, -450)
  back:SetSize(194, 12)
  local dark = ns.Rect(p, "ARTWORK", 0.05, 0.04, 0.035)
  dark:SetPoint("TOPLEFT", 9, -451)
  dark:SetSize(192, 10)
  p.progressBar = ns.Rect(p, "OVERLAY", 1, 0.82, 0.35)
  p.progressBar:SetPoint("TOPLEFT", 9, -451)
  p.gateText = ns.Text(p, 11)
  p.gateText:SetPoint("TOPLEFT", 8, -469)
  p.gateText:SetWidth(194)
  p.gateText:SetTextColor(0.79, 0.74, 0.62)
end

local function refreshPanel()
  local n, worth = D.CargoCount(S)
  local count = n .. " / " .. D.Value(S, "cargo")
  panel.mine:SetShown(not S.parked)
  panel.town:SetShown(S.parked)
  if not S.parked then
    local p = panel.mine
    for name, w in pairs(windows) do if name ~= "done" then w:Hide() end end
    p.count:SetText((n >= D.Value(S, "cargo") and RED or "") .. count)
    for i, kind in ipairs(D.ORES) do
      local c, row = S.cargo[kind] or 0, p.rows[i]
      row.icon:SetAlpha(c > 0 and 1 or 0.25)
      row.name:SetText(c > 0 and (c .. " " .. D.TILES[kind].name) or "")
      row.worth:SetText(c > 0 and comma(c * D.TILES[kind].value) or "")
    end
    p.worth:SetText(comma(worth) .. " gold")
    p.kit.label:SetText(("Repair kit (%d left)"):format(S.kits))
    p.kit:SetOn(S.kits > 0 and S.hull < D.Value(S, "hull"))
    p.teleport.label:SetText(("Teleport home (%d left)"):format(S.teleports))
    p.teleport:SetOn(S.teleports > 0)
    return
  end
  local p = panel.town
  p.count:SetText(count)
  p.sell.label:SetText(n > 0 and ("Sell all ore for " .. comma(worth)) or "No ore to sell")
  p.sell:SetOn(n > 0); gild(p.sell, n > 0)
  local fuel, repair = D.RefuelCost(S), D.RepairCost(S)
  p.refuel.label:SetText(fuel > 0 and ("Refuel " .. fuel) or "Tank full")
  p.refuel:SetOn(fuel > 0 and S.gold > 0); gild(p.refuel, fuel > 0 and S.gold > 0)
  p.repair.label:SetText(repair > 0 and ("Repair " .. repair) or "Hull fine")
  p.repair:SetOn(repair > 0 and S.gold >= D.REPAIR_PRICE); gild(p.repair, repair > 0 and S.gold >= D.REPAIR_PRICE)
  for part, w in pairs(p.parts) do
    local level, price = S.level[part], D.NextPrice(S, part)
    local ok = price and S.gold >= price
    w.change:SetText(GREY .. partValue(part, level) .. "|r" .. (price and (GREEN .. " to " .. partValue(part, level + 1) .. "|r") or ""))
    w.button.label:SetText(price and comma(price) or "Max")
    w.button:SetOn(ok or false); gild(w.button, ok)
  end
  p.kit:SetOn(S.gold >= D.KIT_PRICE)
  p.teleport:SetOn(S.gold >= D.TELEPORT_PRICE)
  p.have:SetText(("You have %d repair kit%s and %d teleport%s."):format(S.kits, S.kits == 1 and "" or "s", S.teleports, S.teleports == 1 and "" or "s"))
  local done, all = D.Progress(S)
  p.progress:SetText(done .. " / " .. all)
  p.progressBar:SetSize(math.max(1, 192 * done / all), 10)
  p.gateText:SetText(S.won and GREEN .. "Mine complete! The golden drill is yours.|r"
    or done == all and GREEN .. "The gate at the bottom will open for you now!|r"
    or "Own them all to open the gate at the very bottom, 1,000 m down.")
  for _, w in pairs(windows) do if w:IsShown() then w.Refresh() end end
end

local function refreshPointer()
  local p = panel.mine
  local x, y = pointer()
  local c, r = floor(x + 0.5), floor(y + 0.5)
  local inside = math.abs(x - camX) < 5.5 and math.abs(y - camY) < VIEW_ROWS / 2
  local kind = inside and r >= 1 and D.Tile(S, c, r) or nil
  if p.kind == kind and p.row == r and p.drill == S.level.drill then return end
  p.kind, p.row, p.drill = kind, r, S.level.drill
  local t = kind and D.TILES[kind]
  p.look:SetShown(t and kind ~= "dirt" and kind ~= "wall" or false)
  if not t then
    p.lookName:SetText(GREY .. "Open space|r"); p.lookWorth:SetText(""); p.lookText:SetText("")
    return
  end
  if kind ~= "dirt" and kind ~= "wall" then p.look:SetTexture(ART .. "o_" .. kind .. ".tga") end
  p.lookName:SetText(t.name)
  p.lookWorth:SetText(t.value and (t.value .. " gold") or "")
  local text
  if kind == "gate" then
    local n, all = D.Progress(S)
    text = n == all and GREEN .. "You own every upgrade. It will open!|r" or RED .. ("Opens with every upgrade: %d of %d.|r"):format(n, all)
  elseif kind == "vault" then text = GOLD .. "What could be inside?|r"
  elseif not t.need then text = "Nothing gets through this."
  elseif S.level.drill < t.need then text = RED .. "You need a " .. D.PARTS.drill.value[t.need] .. " drill.|r"
  elseif kind == "gas" then text = RED .. "Costs " .. D.GasDamage(r) .. " hull if you dig into it.|r"
  elseif kind == "lava" then text = RED .. "Costs " .. D.LavaDamage(r) .. " hull if you dig into it.|r"
  else text = ("Your drill takes %.1f seconds."):format(D.DigTime(S, kind, r)) end
  p.lookText:SetText(text)
end

local function makeWindow(name, title, w, h)
  local f = CreateFrame("Frame", nil, view)
  f:SetFrameLevel(shade:GetFrameLevel() + 4)
  f:SetAllPoints()
  f:EnableMouse(true)
  ns.Rect(f, "BACKGROUND", 0.04, 0.03, 0.02, 0.62):SetAllPoints()
  local box = CreateFrame("Frame", nil, f)
  box:SetSize(w, h)
  box:SetPoint("CENTER")
  ns.Rect(box, "BACKGROUND", 0.71, 0.60, 0.36):SetAllPoints()
  local fill = ns.Rect(box, "BORDER", 0.13, 0.105, 0.08)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  local top = ns.Rect(box, "ARTWORK", 0.23, 0.19, 0.155)
  top:SetPoint("TOPLEFT", 1, -1)
  top:SetSize(w - 2, 36)
  local t = ns.Text(box, 16)
  t:SetPoint("TOPLEFT", 13, -11)
  t:SetText(title)
  t:SetTextColor(1, 0.82, 0.35)
  f.sub = ns.Text(box, 12, "RIGHT")
  f.sub:SetPoint("TOPRIGHT", -44, -13)
  local x = ns.Button(box, 26, 24, "X", function() f:Hide() end)
  x:SetPoint("TOPRIGHT", -7, -7)
  f.box = box
  f:Hide()
  windows[name] = f
  return f, box
end

local function buildWorkshop()
  local w, box = makeWindow("workshop", "Workshop", 556, 352)
  local pick = "drill"
  for i, label in ipairs({ "Start", "Level 2", "Level 3", "Level 4", "Level 5", "Level 6" }) do
    local t = ns.Text(box, 11, "CENTER")
    t:SetPoint("TOP", box, "TOPLEFT", 152 + (i - 1) * 70, -45)
    t:SetText(label)
    t:SetTextColor(0.79, 0.74, 0.62)
  end
  local cells = {}
  for j, part in ipairs(D.PART_ORDER) do
    local y = -63 - (j - 1) * 46
    local icon = ns.Icon(box, "ARTWORK", ART .. "i_" .. part .. ".tga", 30)
    icon:SetPoint("TOPLEFT", 11, y - 5)
    local name = ns.Text(box, 12)
    name:SetPoint("TOPLEFT", 46, y - 14)
    name:SetText(D.PARTS[part].name)
    cells[part] = {}
    for i = 1, D.MAX_LEVEL do
      local b = ns.Button(box, 66, 42, nil, function() pick = part; w.Refresh() end)
      b:SetPoint("TOPLEFT", 119 + (i - 1) * 70, y)
      b.label:ClearAllPoints()
      b.label:SetPoint("CENTER", 0, 7)
      b.label:SetText(partValue(part, i))
      b.price = ns.Text(b, 11, "CENTER")
      b.price:SetPoint("CENTER", 0, -8)
      cells[part][i] = b
    end
  end
  local line = ns.Rect(box, "ARTWORK", 0.43, 0.33, 0.16)
  line:SetPoint("BOTTOMLEFT", 1, 54)
  line:SetSize(554, 1)
  local icon = ns.Icon(box, "ARTWORK", ART .. "i_drill.tga", 36)
  icon:SetPoint("BOTTOMLEFT", 12, 9)
  local title = ns.Text(box, 13)
  title:SetPoint("BOTTOMLEFT", 58, 31)
  local info = ns.Text(box, 12)
  info:SetPoint("BOTTOMLEFT", 58, 13)
  local go = ns.Button(box, 120, 32, "", function() upgrade(pick) end)
  go:SetPoint("BOTTOMRIGHT", -11, 11)

  local INFO = {
    tank = function(n) return ("Holds %d fuel, for longer trips."):format(D.PARTS.tank.value[n]) end,
    cargo = function(n) return ("Carries %d pieces of ore."):format(D.PARTS.cargo.value[n]) end,
    hull = function(n) return ("%d hull against gas, lava and falls."):format(D.PARTS.hull.value[n]) end,
    engine = function(n) return ("Drives and flies at %d%% speed."):format(D.PARTS.engine.value[n]) end,
    drill = function(n) return "Breaks " .. D.BREAKS[n] .. ". " .. GREEN .. "Digs 35% faster.|r" end,
  }
  function w.Refresh()
    w.sub:SetText("You have " .. comma(S.gold) .. " gold")
    for part, row in pairs(cells) do
      for i, b in ipairs(row) do
        local level, price = S.level[part], D.PARTS[part].price[i]
        b.price:SetText(i < level and "Owned" or i == level and "In use" or comma(price))
        b:SetAlpha(i > level + 1 and 0.55 or 1)
        local ok = i == level + 1 and S.gold >= price
        if i <= level then b.fill:SetColorTexture(0.14, 0.22, 0.17); b.edge:SetColorTexture(0.28, 0.47, 0.35)
        else gild(b, ok) end
        if i == level + 1 and part == pick then b.edge:SetColorTexture(1, 1, 1) end
        if i == level + 1 and not ok then b.price:SetTextColor(1, 0.55, 0.50) else b.price:SetTextColor(0.93, 0.89, 0.78) end
      end
    end
    local level, price = S.level[pick], D.NextPrice(S, pick)
    icon:SetTexture(ART .. "i_" .. pick .. ".tga")
    local shown = price and level + 1 or level
    title:SetText(pick == "drill" and D.PARTS.drill.value[shown] .. " drill" or D.PARTS[pick].name .. " " .. partValue(pick, shown))
    info:SetText(INFO[pick](shown))
    go.label:SetText(price and ("Buy for " .. comma(price)) or "Top level")
    local ok = price and S.gold >= price or false
    go:SetOn(ok); gild(go, ok)
  end
end

local function buildBuyer()
  local w, box = makeWindow("buyer", "Ore buyer", 454, 352)
  local COLS = { { "Ore", 14, "LEFT" }, { "Price each", 210, "RIGHT" }, { "In cargo", 278, "RIGHT" }, { "Value", 344, "RIGHT" } }
  for _, c in ipairs(COLS) do
    local t = ns.Text(box, 11, c[3])
    t:SetPoint(c[3] == "LEFT" and "TOPLEFT" or "TOPRIGHT", box, "TOPLEFT", c[2], -46)
    t:SetText(c[1])
    t:SetTextColor(0.79, 0.74, 0.62)
  end
  local rows = {}
  for i, kind in ipairs(D.ORES) do
    local y = -62 - (i - 1) * 33
    local row = { icon = ns.Icon(box, "ARTWORK", ART .. "i_" .. kind .. ".tga", 28), name = ns.Text(box, 13) }
    row.icon:SetPoint("TOPLEFT", 12, y - 1)
    row.name:SetPoint("TOPLEFT", 48, y - 9)
    row.name:SetText(D.TILES[kind].name)
    for k = 2, 4 do
      row[k] = ns.Text(box, 13, "RIGHT")
      row[k]:SetPoint("TOPRIGHT", box, "TOPLEFT", COLS[k][2], y - 9)
    end
    row[2]:SetText(D.TILES[kind].value)
    row[4]:SetTextColor(1, 0.82, 0.35)
    row.sell = ns.Button(box, 78, 26, "", function() sell(kind) end)
    row.sell:SetPoint("TOPLEFT", 363, y - 2)
    rows[kind] = row
  end
  local line = ns.Rect(box, "ARTWORK", 0.43, 0.33, 0.16)
  line:SetPoint("BOTTOMLEFT", 1, 54)
  line:SetSize(452, 1)
  local total = ns.Text(box, 13)
  total:SetPoint("BOTTOMLEFT", 14, 21)
  local all = ns.Button(box, 170, 32, "", function() sell() end)
  all:SetPoint("BOTTOMRIGHT", -12, 11)
  function w.Refresh()
    local n, worth = D.CargoCount(S)
    w.sub:SetText("Cargo " .. n .. " / " .. D.Value(S, "cargo"))
    for kind, row in pairs(rows) do
      local c = S.cargo[kind] or 0
      for _, t in ipairs({ row.icon, row.name, row[2], row[3], row[4] }) do t:SetAlpha(c > 0 and 1 or 0.55) end
      row[3]:SetText(c)
      row[4]:SetText(comma(c * D.TILES[kind].value))
      row.sell:SetShown(c > 0)
      row.sell.label:SetText("Sell " .. c)
    end
    total:SetText(n .. (n == 1 and " piece" or " pieces") .. ", worth " .. GOLD .. comma(worth) .. " gold|r")
    all.label:SetText(n > 0 and ("Sell all for " .. comma(worth)) or "Nothing to sell")
    all:SetOn(n > 0); gild(all, n > 0)
  end
end

local function buildSupplies()
  local w, box = makeWindow("supplies", "Fuel and supplies", 454, 300)
  local rows = {}
  local function row(i, icon, title, text, click)
    local y = -44 - (i - 1) * 63
    local back = ns.Rect(box, "ARTWORK", 0.17, 0.14, 0.11)
    back:SetPoint("TOPLEFT", 10, y)
    back:SetSize(434, 58)
    local pic = ns.Icon(box, "OVERLAY", ART .. "i_" .. icon .. ".tga", 36)
    pic:SetPoint("TOPLEFT", 18, y - 11)
    local t = ns.Text(box, 13)
    t:SetPoint("TOPLEFT", 64, y - 8)
    t:SetText(title)
    local d = ns.Text(box, 11)
    d:SetPoint("TOPLEFT", 64, y - 27)
    d:SetWidth(250)
    d:SetText(text)
    local b = ns.Button(box, 110, 30, "", click)
    b:SetPoint("TOPLEFT", 326, y - 14)
    rows[i] = { text = d, button = b }
  end
  row(1, "tank", "Fill the tank", "", function() buy(D.Refuel(S), "Tank filled", "d_refuel") end)
  row(2, "hull", "Repair the hull", "", function() buy(D.Repair(S), "Hull repaired", "d_repair") end)
  row(3, "kit", "Repair kit", "", function() buy(D.BuyKit(S), "Repair kit bought") end)
  row(4, "teleport", "Teleport", "", function() buy(D.BuyTeleport(S), "Teleport bought") end)
  function w.Refresh()
    w.sub:SetText("You have " .. comma(S.gold) .. " gold")
    local fuel, repair = D.RefuelCost(S), D.RepairCost(S)
    rows[1].text:SetText(("%d of %d fuel. %d gold per unit."):format(floor(S.fuel), D.Value(S, "tank"), D.FUEL_PRICE))
    rows[2].text:SetText(("%d of %d hull. %d gold per point."):format(floor(S.hull), D.Value(S, "hull"), D.REPAIR_PRICE))
    rows[3].text:SetText(("Restores %d hull down in the mine. You have %d."):format(D.KIT_HEALS, S.kits))
    rows[4].text:SetText(("Straight back to town with your cargo. You have %d."):format(S.teleports))
    local function set(i, label, ok, gold)
      rows[i].button.label:SetText(label)
      rows[i].button:SetOn(ok); gild(rows[i].button, gold and ok)
    end
    set(1, fuel > 0 and ("Refuel " .. fuel) or "Full", fuel > 0 and S.gold > 0, true)
    set(2, repair > 0 and ("Repair " .. repair) or "Fine", repair > 0 and S.gold >= D.REPAIR_PRICE, true)
    set(3, "Buy for " .. D.KIT_PRICE, S.gold >= D.KIT_PRICE)
    set(4, "Buy for " .. D.TELEPORT_PRICE, S.gold >= D.TELEPORT_PRICE)
  end
end

local function buildDone()
  local w, box = makeWindow("done", "Mine complete!", 400, 250)
  local pic = ns.Icon(box, "OVERLAY", ART .. "gold_r1.tga", 130)
  pic:SetPoint("TOPLEFT", 12, -46)
  local text = ns.Text(box, 13)
  text:SetPoint("TOPLEFT", 150, -56)
  text:SetWidth(236)
  text:SetSpacing(4)
  local stay = ns.Button(box, 180, 32, "Keep digging", function() w:Hide() end)
  stay:SetPoint("BOTTOMLEFT", 12, 12)
  gild(stay, true)
  local again = ns.Button(box, 180, 32, "Start a new mine", function()
    w:Hide()
    newGame()
    say("A new mine, and you still have the golden drill!", 4)
  end)
  again:SetPoint("BOTTOMRIGHT", -12, 12)
  function w.Refresh()
    local m = floor((S.time or 0) / 60)
    local took = m >= 60 and ("%d h %d min"):format(floor(m / 60), m % 60) or m .. " min"
    text:SetText(GOLD .. "The chest holds a golden drill!|r\nYou keep it in every mine from now on.\n\nTime digging: " .. took
      .. "\nGold earned: " .. comma(S.earned) .. "\nMines completed: " .. (store().completed or 1))
  end
end

-- ---------------------------------------------------------------- status line and main loop
local function gauge(parent, label, x, r, g, b)
  local t = ns.Text(parent, 13)
  t:SetPoint("LEFT", x, 0)
  t:SetText(label)
  local back = ns.Rect(parent, "BACKGROUND", 0.43, 0.33, 0.16)
  back:SetSize(122, 17)
  back:SetPoint("LEFT", x + 34, 0)
  local dark = ns.Rect(parent, "BORDER", 0.05, 0.04, 0.035)
  dark:SetSize(120, 15)
  dark:SetPoint("LEFT", x + 35, 0)
  local fill = ns.Rect(parent, "ARTWORK", r, g, b)
  fill:SetPoint("LEFT", x + 35, 0)
  local text = ns.Text(parent, 11, "CENTER")
  text:SetPoint("CENTER", back)
  return function(v, max)
    local k = math.max(0.01, math.min(1, v / max))
    fill:SetSize(120 * k, 15)
    if k < 0.25 and floor(clock * 4) % 2 == 0 then fill:SetColorTexture(0.9, 0.2, 0.15) else fill:SetColorTexture(r, g, b) end
    text:SetText(math.ceil(v) .. " / " .. max)
  end
end

local function refreshHud(dt)
  hud.gold:SetText(comma(S.gold) .. " gold")
  hud.depth:SetText(S.parked and "In town" or "Depth " .. math.max(0, floor(S.y * D.METRES)) .. " m")
  hud.fuel(S.fuel, D.Value(S, "tank"))
  hud.hull(S.hull, D.Value(S, "hull"))
  if S.parked then
    bar.text:SetText("Deepest so far: " .. store().deepest .. " m")
  else
    bar.text:SetText("Hold the left mouse button to dig and fly towards the pointer.")
    homeCheck = homeCheck - dt
    if homeCheck <= 0 then
      homeCheck, homeFuel = 0.7, D.FuelHome(S)
      local spare = floor(S.fuel - homeFuel)
      local level = spare < 0 and 2 or spare < 5 and 1 or 0 -- beeps once at each step
      if level > (warned or 0) and not paused then warned = level; ns.Sound("d_fuel") end
      panel.mine.home:SetText(("You need about %d fuel to get back up.\n%s|r"):format(homeFuel,
        spare >= 5 and (GREEN .. "You have " .. spare .. " to spare.") or spare >= 0 and (RED .. "Turn back now!")
        or (RED .. "Not enough fuel to fly home!")))
    end
    refreshPointer()
  end
  bar.pause:SetShown(not S.parked)
  bar.pause.label:SetText(paused and "Resume" or "Pause")
  bar.go:SetShown(S.parked)
  pauseBar:SetShown(paused)
  local text = messageFor > 0 and message or nil
  banner:SetShown(text ~= nil)
  if text then banner.label:SetText(text) end
end

local function onUpdate(_, dt)
  dt = math.min(dt, 0.1)
  if holding and not IsMouseButtonDown("LeftButton") then holding = false end
  local was, half = S.parked, S.dig and S.dig.t > S.dig.dur * 0.5
  if windows.done:IsShown() then
    holding = false
    windows.done.Refresh()
  elseif not paused then
    local x, y = pointer()
    D.Update(S, dt, holding, x, y)
  end
  if was ~= S.parked then dirty, panelDirty = true, true end
  if (S.dig and S.dig.t > S.dig.dur * 0.5) ~= half then dirty = true end
  messageFor = math.max(0, messageFor - dt)
  moveCamera(dt, false)
  if dirty then dirty = false; drawTiles() end
  drawPod(dt, not paused)
  drawArrow(dt, not paused and not windows.done:IsShown())
  drawSound(not paused and not windows.done:IsShown())
  drawEffects(paused and 0 or dt)
  local inTown = S.parked and math.abs(camY - TOWN_CAM) < 0.05
  snow:SetShown(inTown and season ~= nil and season ~= "summer")
  if snow:IsShown() then snow:Fall(dt) end
  for _, b in ipairs(houses) do b:SetShown(inTown) end
  if panelDirty then panelDirty = false; refreshPanel() end
  refreshHud(dt)
end

function game:Create(frame)
  root = frame
  hud = CreateFrame("Frame", nil, root)
  hud:SetPoint("TOPLEFT")
  hud:SetSize(794, 24)
  local coin = ns.Icon(hud, "ARTWORK", COIN, 18)
  coin:SetPoint("LEFT", 2, 0)
  hud.gold = ns.Text(hud, 14)
  hud.gold:SetPoint("LEFT", 24, 0)
  hud.gold:SetTextColor(1, 0.82, 0.35)
  hud.depth = ns.Text(hud, 14)
  hud.depth:SetPoint("LEFT", 150, 0)
  hud.fuel = gauge(hud, "Fuel", 270, 0.84, 0.55, 0.17)
  hud.hull = gauge(hud, "Hull", 450, 0.18, 0.60, 0.53)

  view = CreateFrame("Frame", nil, root)
  view:SetPoint("TOPLEFT", 0, -28)
  view:SetSize(VIEW_W, VIEW_H)
  view:SetClipsChildren(true)
  view:EnableMouse(true)
  view:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" and not paused then holding = true end
  end)
  view:SetScript("OnMouseUp", function() holding = false end)

  local level = view:GetFrameLevel()
  world = CreateFrame("Frame", nil, view)
  world:SetSize(1, 1)
  world:SetFrameLevel(level + 1)
  for j = 0, 11 do
    for i = 0, 12 do
      local n = j * 13 + i + 1
      local w = { dirt = world:CreateTexture(nil, "BACKGROUND"), hole = world:CreateTexture(nil, "BORDER"), thing = world:CreateTexture(nil, "ARTWORK"),
                  top = world:CreateTexture(nil, "OVERLAY"), floor = world:CreateTexture(nil, "OVERLAY") }
      for _, t in pairs(w) do
        t:SetSize(CELL + 0.5, CELL + 0.5)
        t:SetPoint("TOPLEFT", i * CELL, -j * CELL)
      end
      tiles[n] = w
      local k = world:CreateTexture(nil, "OVERLAY")
      k:SetTexture(ART .. "core.tga")
      k:SetSize(CELL * 0.3, CELL * 0.3)
      k:SetPoint("CENTER", world, "TOPLEFT", (i + 1) * CELL, -(j + 1) * CELL)
      corners[n] = k
    end
  end

  surface = CreateFrame("Frame", nil, view)
  surface:SetAllPoints()
  surface:SetFrameLevel(level + 2)
  for i = 1, 3 do
    local t = surface:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(ART .. "air.blp")
    t:SetSize(CELL * 11 + 0.5, CELL * 6.7)
    if i ~= 2 then t:SetTexCoord(1, 0, 0, 1) end
    skies[i] = t
  end
  houses.picture = surface:CreateTexture(nil, "ARTWORK")
  houses.picture:SetTexture(ART .. "village.blp")
  houses.picture:SetSize(CELL * 11, CELL * 6.7)

  front = CreateFrame("Frame", nil, view)
  front:SetAllPoints()
  front:SetFrameLevel(level + 3)
  pod = front:CreateTexture(nil, "ARTWORK")
  pod:SetSize(CELL * 1.3, CELL * 1.3)
  hat = front:CreateTexture(nil, "OVERLAY")
  hat:SetTexture(ART .. "hat.tga")
  hat:SetSize(CELL * 0.42, CELL * 0.42)
  for i = 1, 2 do
    flames[i] = front:CreateTexture(nil, "BORDER")
    flames[i]:SetTexture(ART .. "flame.tga")
  end

  snow = ns.Snow(view, VIEW_W, VIEW_H * 0.635, 30)
  snow:SetFrameLevel(level + 4)

  shade = CreateFrame("Frame", nil, view)
  shade:SetAllPoints()
  shade:SetFrameLevel(level + 4)
  shade.dark = shade:CreateTexture(nil, "BACKGROUND")
  shade.dark:SetTexture(ART .. "dark.tga")
  shade.dark:SetSize(VIEW_W * 2, VIEW_W * 2)
  arrow = shade:CreateTexture(nil, "OVERLAY") -- above the darkness
  arrow:SetTexture(ART .. "arrow.tga")
  arrow:SetSize(20, 20)

  -- Clickable buildings: left edge, top, width and height in squares.
  for _, h in ipairs({ { "buyer", 10.0, -1.5, 2.2, 2.0 }, { "supplies", 12.65, -1.3, 1.4, 1.8 }, { "workshop", 16.0, -1.75, 2.8, 2.25 } }) do
    local b = CreateFrame("Button", nil, view)
    b:SetFrameLevel(level + 5)
    b:SetSize(h[4] * CELL, h[5] * CELL)
    b:SetPoint("TOPLEFT", VIEW_W / 2 + (h[2] - D.SHAFT) * CELL, -VIEW_H / 2 - (h[3] - TOWN_CAM) * CELL)
    ns.Rect(b, "HIGHLIGHT", 1, 0.9, 0.6, 0.16):SetAllPoints()
    b:SetScript("OnClick", function() openWindow(h[1]) end)
    houses[#houses + 1] = b
  end

  panel = CreateFrame("Frame", nil, root)
  panel:SetPoint("TOPLEFT", VIEW_W + 10, -28)
  panel:SetSize(210.5, VIEW_H)
  ns.Rect(panel, "BACKGROUND", 0.13, 0.115, 0.095):SetAllPoints()
  for _, name in ipairs({ "mine", "town" }) do
    panel[name] = CreateFrame("Frame", nil, panel)
    panel[name]:SetAllPoints()
  end
  buildMinePanel(panel.mine)
  buildTownPanel(panel.town)
  buildWorkshop()
  buildBuyer()
  buildSupplies()
  buildDone()

  banner = CreateFrame("Frame", nil, view)
  banner:SetFrameLevel(level + 12)
  banner:SetSize(VIEW_W, 30)
  banner:SetPoint("TOP", 0, -26)
  ns.Rect(banner, "BACKGROUND", 0, 0, 0, 0.75):SetAllPoints()
  banner.label = ns.Text(banner, 14, "CENTER")
  banner.label:SetPoint("CENTER")
  banner.label:SetTextColor(1, 0.82, 0.35)
  pauseBar = ns.PauseBar(view, "Start all over", "Click again: lose all", function() paused = false end, newGame)
  pauseBar:SetFrameLevel(level + 12)
  pauseBar:SetPoint("BOTTOM", 0, 8)

  bar = CreateFrame("Frame", nil, root)
  bar:SetPoint("BOTTOMLEFT")
  bar:SetSize(794, 32)
  bar.text = ns.Text(bar, 12)
  bar.text:SetPoint("LEFT", 4, 0)
  bar.pause = ns.Button(bar, 90, 26, "Pause", function() paused = not paused end)
  bar.pause:SetPoint("RIGHT")
  bar.go = ns.Button(bar, 150, 26, "Back to the mine", function()
    closeWindows()
    D.Depart(S)
  end)
  bar.go:SetPoint("RIGHT")
  gild(bar.go, true)

  S = D.Load(store().run)
  if not S then newGame() end
  moveCamera(0, true)
  root:SetScript("OnUpdate", onUpdate)
end

-- The town and its sky wear the season; the mine below stays the same all year.
function game:Repaint()
  local name = season and "_" .. season or ""
  for _, t in ipairs(skies) do t:SetTexture(ART .. "air" .. name .. ".blp") end
  houses.picture:SetTexture(ART .. "village" .. name .. ".blp")
end
function game:Show()
  paused = not S.parked -- a trip in progress waits for Resume
  season = ns.Season()
  christmas = season == "xmas"
  if season then snow:Dress((season == "spring" or season == "autumn") and season or "snow") end
  drillFile = ns.Look("drill").file
  local id = ns.Look("mine").id
  skin = SKINS[id]
  if id == "old" and christmas then skin = { top = "lights" } end
  local grey = skin.ground and "_grey" or ""
  for i, w in ipairs(tiles) do
    w.dirt:SetTexture(ART .. "dirt" .. grey .. ".tga")
    w.hole:SetTexture(ART .. "tunnel" .. grey .. ".tga")
    local h = skin.hole
    if h then w.hole:SetVertexColor(h[1], h[2], h[3]); corners[i]:SetVertexColor(h[1], h[2], h[3])
    else w.hole:SetVertexColor(1, 1, 1); corners[i]:SetVertexColor(1, 1, 1) end
    local top = skin.top or skin.dots
    if top then w.top:SetTexture(ART .. "deco_" .. top .. ".tga"); w.top:SetAlpha(skin.dots and 0.45 or 1) end
    if skin.floor then w.floor:SetTexture(ART .. "deco_" .. skin.floor .. ".tga") end
  end
  self:Repaint()
  dirty, panelDirty = true, true
  moveCamera(0, true)
end
function game:Pause()
  holding = false
  if S then paused = not S.parked end
end
function game:Status()
  local db = store()
  if not D.Load(db.run) then return "Not played yet" end
  if db.run.won then return "Mine complete! The golden drill is yours." end
  return ("Deepest: %d m. Upgrades: %d of %d."):format(db.deepest, D.Progress(db.run))
end

game.help = {
  about = "Dig for ore below the town, fly it home before the fuel runs out and buy a better vehicle. At the very bottom waits a gate with a chest behind it.",
  { ART .. "arrow.tga", "Move and dig", "Hold the left mouse button. You fly towards the pointer and dig when there is earth in the way. The arrow shows where you are heading." },
  { ART .. "i_tank.tga", "Watch your fuel", "Flying and digging burn fuel. Way home on the right shows how much you need to get back. If you run dry, the goblins tow you home and you lose your ore." },
  { ART .. "i_cargo.tga", "Sell your ore", "Fly up the shaft to the town, then sell your ore, fill the tank and repair the hull. The deeper you dig, the more the ore is worth." },
  { ART .. "i_drill.tga", "Upgrade", "A better drill is faster and gets through harder ore and rock. You can also upgrade your fuel tank, cargo hold, hull and engine." },
  { ART .. "o_lava.tga", "Dangers", "Lava and gas damage your hull, more so the deeper you are. So do hard falls: hold the button to fly and slow down." },
  { ART .. "i_kit.tga", "Supplies", "A repair kit mends your hull down in the mine. A teleport takes you and your ore straight home. Buy both in town." },
  { ART .. "o_chest.tga", "Finds", "Fossils and old chests pay gold the moment you dig them out. They take no room in your cargo hold." },
  { ART .. "o_gate.tga", "Win", "The gate is about 1,000 m down. It opens when you own all 25 upgrades. Dig up the chest behind it to complete the mine." },
}

ns.RegisterGame(game)
