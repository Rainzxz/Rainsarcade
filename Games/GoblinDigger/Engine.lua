-- Goblin Digger: game rules only. No WoW API here, and the state is plain data
-- that can be written to SavedVariables at any moment.
local _, ns = ...
local D = {}
ns.Digger = D

D.SAVE_VERSION = 1
D.COLS = 29            -- columns 1 to 29
D.SHAFT = 15           -- the only way in and out of town
D.BOTTOM = 250         -- last row; a row is 4 metres
D.GATE = 248           -- the gate, with a small vault behind it
D.METRES = 4
D.HALF = 0.38          -- half the size of the vehicle, in squares
D.PARK_Y = 0.12

-- price[i] buys level i. value[i] is what the part does at that level.
D.PARTS = {
  drill  = { name = "Drill", price = { 0, 300, 900, 2800, 8000, 20000 },
             value = { "Copper", "Iron", "Steel", "Mithril", "Thorium", "Diamond" } },
  tank   = { name = "Fuel tank", price = { 0, 200, 600, 1900, 5500, 14000 }, value = { 30, 50, 75, 110, 160, 240 } },
  cargo  = { name = "Cargo hold", price = { 0, 250, 750, 2300, 6500, 16000 }, value = { 12, 20, 30, 45, 65, 100 } },
  hull   = { name = "Hull", price = { 0, 350, 1100, 3200, 8500, 22000 }, value = { 60, 100, 150, 220, 320, 500 } },
  engine = { name = "Engine", price = { 0, 500, 1500, 4200, 11000, 26000 }, value = { 100, 120, 145, 175, 210, 260 } },
}
D.PART_ORDER = { "drill", "tank", "cargo", "hull", "engine" }
D.MAX_LEVEL = 6
D.BREAKS = { "dirt, copper, tin and iron", "mithril", "thorium and grey rocks", "rubies and sapphires", "obsidian", "everything, even darkstone" }

D.ORES = { "copper", "tin", "iron", "mithril", "thorium", "ruby", "saph" }
-- need: drill level. hard: digging time compared with dirt. from/to/best: rows.
D.TILES = {
  dirt      = { name = "Dirt", need = 1, hard = 1 },
  copper    = { name = "Copper", need = 1, hard = 1.3, value = 10, from = 2, to = 75, best = 10, much = 1.0 },
  tin       = { name = "Tin", need = 1, hard = 1.3, value = 15, from = 5, to = 95, best = 22, much = 0.9 },
  iron      = { name = "Iron", need = 1, hard = 1.6, value = 30, from = 12, to = 140, best = 42, much = 0.9 },
  mithril   = { name = "Mithril", need = 2, hard = 2.1, value = 75, from = 26, to = 185, best = 75, much = 0.8 },
  thorium   = { name = "Thorium", need = 3, hard = 2.3, value = 160, from = 55, to = 225, best = 125, much = 0.7 },
  ruby      = { name = "Ruby", need = 4, hard = 2.6, value = 400, from = 90, to = 249, best = 175, much = 0.45 },
  saph      = { name = "Sapphire", need = 4, hard = 2.6, value = 550, from = 125, to = 249, best = 225, much = 0.45 },
  rock      = { name = "Grey rock", need = 3, hard = 2.4 },
  obsidian  = { name = "Obsidian", need = 5, hard = 2.8 },
  darkstone = { name = "Darkstone", need = 6, hard = 3.0 },
  gas       = { name = "Gas", need = 1, hard = 0.6 },
  lava      = { name = "Lava", need = 1, hard = 0.8 },
  fossil    = { name = "Fossil", need = 1, hard = 1.2 },
  chest     = { name = "Old chest", need = 1, hard = 1.4 },
  gate      = { name = "Titan gate", hard = 2.5 },
  vault     = { name = "Titan chest", need = 1, hard = 2 },
  wall      = { name = "Bedrock" },
}
D.KIT_PRICE, D.KIT_HEALS, D.TELEPORT_PRICE = 120, 50, 250
D.FUEL_PRICE, D.REPAIR_PRICE = 1, 2

D.Emit = function() end -- the UI replaces this

function D.New(seed)
  return {
    v = D.SAVE_VERSION, seed = seed or math.random(1, 100000), gold = 0, earned = 0,
    level = { drill = 1, tank = 1, cargo = 1, hull = 1, engine = 1 },
    fuel = 30, hull = 60, cargo = {}, kits = 1, teleports = 0,
    dug = {}, x = D.SHAFT, y = D.PARK_Y, vx = 0, vy = 0, parked = true, deepest = 0, won = false, tracked = true,
  }
end
function D.Load(s)
  return type(s) == "table" and s.v == D.SAVE_VERSION and s or nil
end

function D.Value(s, part) return D.PARTS[part].value[s.level[part]] end
function D.DrillSpeed(s) return 1.35 ^ (s.level.drill - 1) end
function D.Speed(s) return 3.3 * D.Value(s, "engine") / 100 end
function D.CargoCount(s)
  local n, worth = 0, 0
  for k, c in pairs(s.cargo) do n, worth = n + c, worth + c * D.TILES[k].value end
  return n, worth
end
-- Upgrades bought, and how many there are. All of them open the gate.
function D.Progress(s)
  local n = 0
  for _, part in ipairs(D.PART_ORDER) do n = n + s.level[part] - 1 end
  return n, #D.PART_ORDER * (D.MAX_LEVEL - 1)
end
function D.GateOpens(s)
  local n, all = D.Progress(s)
  return n == all
end

-- ---------------------------------------------------------------- the mine
local floor = math.floor
-- Squaring keeps neighbouring squares from following a visible pattern.
local PRIME = 67108859
local function random(seed, c, r, salt)
  local h = (seed * 7919 + 12345) % PRIME
  h = (h * h + c * 374761 + 101) % PRIME
  h = (h * h + r * 668265 + 211) % PRIME
  h = (h * h + salt * 982451 + 307) % PRIME
  h = (h * h + 409) % PRIME
  return h / PRIME
end
D.Random = random

local function original(s, c, r)
  if c < 1 or c > D.COLS or r > D.BOTTOM then return "wall" end
  if r == 1 then return c == D.SHAFT and "dirt" or "wall" end -- keeps the town standing
  if r == D.GATE and c == D.SHAFT then return "gate" end
  if r == D.BOTTOM and c == D.SHAFT then return "vault" end
  if r >= D.GATE then return "wall" end
  if r > D.GATE - 7 then return "darkstone" end
  if c == D.SHAFT and r < 5 then return "dirt" end

  local roll = random(s.seed, c, r, 1)
  if r > 14 then
    if roll < 0.05 then return "rock" end
    roll = roll - 0.05
  end
  if r > 35 then
    if roll < 0.02 then return "gas" end
    roll = roll - 0.02
  end
  if r > 55 then
    local n = 0.015 + r * 0.0001
    if roll < n then return "lava" end
    roll = roll - n
  end
  if r > 150 then
    if roll < 0.11 then return "obsidian" end
    roll = roll - 0.11
  end
  if r > 8 then
    if roll < 0.004 then return "fossil" end
    if roll < 0.007 then return "chest" end
    roll = roll - 0.007
  end
  if roll >= 0 and roll < 0.18 then
    local total, weight = 0, {}
    for _, k in ipairs(D.ORES) do
      local t, w = D.TILES[k], 0
      if r >= t.from and r <= t.to then
        w = r < t.best and (r - t.from + 1) / (t.best - t.from + 1) or (t.to - r + 1) / (t.to - t.best + 1)
        w = w * t.much
      end
      weight[k], total = w, total + w
    end
    local pick = random(s.seed, c, r, 2) * total
    for _, k in ipairs(D.ORES) do
      pick = pick - weight[k]
      if pick < 0 then return k end
    end
  end
  return "dirt"
end

-- Dug squares are kept as one number per row, one bit per column.
function D.IsDug(s, c, r)
  if r < 1 then return c >= 1 and c <= D.COLS end
  if r > D.GATE and r <= D.BOTTOM and math.abs(c - D.SHAFT) <= 2 and (r < D.BOTTOM or c ~= D.SHAFT) then return true end -- the vault
  local row = s.dug[r]
  return row ~= nil and c >= 1 and c <= D.COLS and floor(row / 2 ^ c) % 2 == 1
end
local function setDug(s, c, r)
  if not D.IsDug(s, c, r) then s.dug[r] = (s.dug[r] or 0) + 2 ^ c end
end
-- What is in a square: nil when it is open.
function D.Tile(s, c, r)
  if D.IsDug(s, c, r) then return nil end
  if r < 1 then return "wall" end
  return original(s, c, r)
end
function D.DigTime(s, kind, r)
  return 0.7 * (1 + r * 0.013) * D.TILES[kind].hard / D.DrillSpeed(s)
end
function D.GasDamage(r) return floor(8 + r * 0.14) end
function D.LavaDamage(r) return floor(12 + r * 0.26) end
function D.FossilValue(r) return floor(40 + r * 6) end
function D.ChestValue(r) return floor(60 + r * 9) end

-- ---------------------------------------------------------------- town
function D.SellOre(s, kind)
  local got = 0
  for k, c in pairs(s.cargo) do
    if not kind or k == kind then got = got + c * D.TILES[k].value end
  end
  if kind then s.cargo[kind] = nil else s.cargo = {} end
  s.gold, s.earned = s.gold + got, s.earned + got
  return got
end
function D.RefuelCost(s) return math.ceil(D.Value(s, "tank") - s.fuel) * D.FUEL_PRICE end
function D.RepairCost(s) return math.ceil(D.Value(s, "hull") - s.hull) * D.REPAIR_PRICE end
-- Both fill up as far as the gold reaches.
function D.Refuel(s)
  local pay = math.min(D.RefuelCost(s), s.gold)
  if not s.parked or pay <= 0 then return false end
  s.gold = s.gold - pay
  s.fuel = math.min(D.Value(s, "tank"), s.fuel + pay / D.FUEL_PRICE)
  return true
end
function D.Repair(s)
  local points = math.min(math.ceil(D.Value(s, "hull") - s.hull), floor(s.gold / D.REPAIR_PRICE))
  if not s.parked or points <= 0 then return false end
  s.gold = s.gold - points * D.REPAIR_PRICE
  s.hull = math.min(D.Value(s, "hull"), s.hull + points)
  return true
end
function D.NextPrice(s, part) return D.PARTS[part].price[s.level[part] + 1] end
function D.Upgrade(s, part)
  local price = D.NextPrice(s, part)
  if not s.parked or not price or s.gold < price then return false end
  local before = part == "tank" and D.Value(s, "tank") or part == "hull" and D.Value(s, "hull")
  s.gold = s.gold - price
  s.level[part] = s.level[part] + 1
  -- A bigger tank or hull comes with the new part of it filled.
  if part == "tank" then s.fuel = s.fuel + D.Value(s, "tank") - before end
  if part == "hull" then s.hull = s.hull + D.Value(s, "hull") - before end
  return true
end
function D.BuyKit(s)
  if not s.parked or s.gold < D.KIT_PRICE then return false end
  s.gold, s.kits = s.gold - D.KIT_PRICE, s.kits + 1
  return true
end
function D.BuyTeleport(s)
  if not s.parked or s.gold < D.TELEPORT_PRICE then return false end
  s.gold, s.teleports = s.gold - D.TELEPORT_PRICE, s.teleports + 1
  return true
end

local function park(s)
  s.parked, s.dig = true, nil
  s.x, s.y, s.vx, s.vy = D.SHAFT, D.PARK_Y, 0, 0
end
-- The goblins lend a new digger enough to get going again.
local function lend(s)
  s.fuel = math.max(s.fuel, 20)
  s.hull = math.max(s.hull, 30)
end
function D.UseKit(s)
  if s.kits < 1 or s.hull >= D.Value(s, "hull") then return false end
  s.kits, s.hull = s.kits - 1, math.min(D.Value(s, "hull"), s.hull + D.KIT_HEALS)
  return true
end
function D.UseTeleport(s)
  if s.teleports < 1 or s.parked then return false end
  s.teleports = s.teleports - 1
  park(s)
  D.Emit("town")
  return true
end
local function towed(s, why)
  s.cargo = {}
  park(s)
  lend(s)
  D.Emit("towed", why)
end
local function damage(s, n, why)
  s.hull = s.hull - n
  D.Emit("damage", n, why)
  if s.hull <= 0 then
    s.hull = 0
    towed(s, "hull")
    return true
  end
end

-- ---------------------------------------------------------------- moving and digging
local function finishDig(s)
  local g = s.dig
  local kind = D.Tile(s, g.c, g.r)
  s.dig = nil
  setDug(s, g.c, g.r)
  s.x, s.y, s.vx, s.vy = g.tx, g.ty, 0, 0
  s.deepest = math.max(s.deepest, g.r * D.METRES)
  local t = D.TILES[kind]
  D.Emit("dug", g.c, g.r, kind)
  if t.value then
    if D.CargoCount(s) < D.Value(s, "cargo") then
      s.cargo[kind] = (s.cargo[kind] or 0) + 1
      D.Emit("ore", kind)
    else
      D.Emit("full", kind)
    end
  elseif kind == "fossil" or kind == "chest" then
    local gold = kind == "fossil" and D.FossilValue(g.r) or D.ChestValue(g.r)
    s.gold, s.earned = s.gold + gold, s.earned + gold
    D.Emit("find", kind, gold)
  elseif kind == "gate" then
    D.Emit("gateopen")
  elseif kind == "vault" then
    s.won = true
    D.Emit("won")
  elseif kind == "gas" then
    damage(s, D.GasDamage(g.r), "gas")
  elseif kind == "lava" then
    damage(s, D.LavaDamage(g.r), "lava")
  end
end

local function tryDig(s, c, r, dir)
  local kind = D.Tile(s, c, r)
  if not kind then return false end
  local t = D.TILES[kind]
  if kind == "gate" then
    if not D.GateOpens(s) then
      D.Emit("gateshut", D.Progress(s))
      return false
    end
  elseif not t.need or s.level.drill < t.need then
    D.Emit("blocked", kind, t.need)
    return false
  elseif t.value and D.CargoCount(s) >= D.Value(s, "cargo") then
    D.Emit("full", kind) -- a full hold leaves the ore in the ground instead of wasting it
    return false
  end
  local ty = dir == "u" and r or r + 0.5 - D.HALF
  s.dig = { c = c, r = r, dir = dir, t = 0, dur = D.DigTime(s, kind, r), fx = s.x, fy = s.y, tx = c, ty = ty }
  s.vx, s.vy = 0, 0
  return true
end

local function open(s, x, y)
  local h = D.HALF - 0.001
  for c = floor(x - h + 0.5), floor(x + h + 0.5) do
    for r = floor(y - h + 0.5), floor(y + h + 0.5) do
      if not D.IsDug(s, c, r) then return false end
    end
  end
  return true
end
local GAP = 0.5 - D.HALF -- room on each side of the vehicle in a tunnel
local function slide(v, target, step)
  if math.abs(target - v) <= step then return target end
  return v + (target > v and step or -step)
end

local GRAVITY, FALL, SAFE_FALL = 15, 11, 7.5
D.BURN_FLY, D.BURN_DIG, D.BURN_IDLE = 0.34, 0.36, 0.03

-- hold: is the button down; px, py: where it points, in squares.
local function step(s, dt, hold, px, py)
  if s.dig then
    local g = s.dig
    g.t = g.t + dt
    s.fuel = s.fuel - D.BURN_DIG * dt
    local k = math.min(1, g.t / g.dur)
    s.x, s.y = g.fx + (g.tx - g.fx) * k, g.fy + (g.ty - g.fy) * k
    if g.t >= g.dur then finishDig(s) end
  else
    local speed = D.Speed(s)
    local c, r = floor(s.x + 0.5), floor(s.y + 0.5)
    local dx, dy = 0, 0
    if hold then
      dx, dy = px - s.x, py - s.y
      local len = math.sqrt(dx * dx + dy * dy)
      if len < 0.3 then dx, dy = 0, 0 else dx, dy = dx / len, dy / len end
      s.vx, s.vy = slide(s.vx, dx * speed, 26 * dt), slide(s.vy, dy * speed, 26 * dt)
      s.fuel = s.fuel - D.BURN_FLY * dt
    else
      s.vx, s.vy = slide(s.vx, 0, 14 * dt), math.min(FALL, s.vy + GRAVITY * dt)
      s.fuel = s.fuel - D.BURN_IDLE * dt
    end

    -- sideways
    local nx = s.x + s.vx * dt
    if open(s, nx, s.y) then
      s.x = nx
    elseif s.vx ~= 0 then
      local side = s.vx > 0 and 1 or -1
      if not D.IsDug(s, c + side, r) then
        s.x, s.vx = c + side * GAP, 0
        if math.abs(dx) > math.abs(dy) and tryDig(s, c + side, r, side > 0 and "r" or "l") then return end
      elseif math.abs(dx) >= math.abs(dy) * 0.5 then
        -- The tunnel is open but the vehicle sits a little too high or low for it.
        s.y = slide(s.y, math.max(r - GAP, math.min(r + GAP, s.y)), speed * dt)
      end
    end
    -- up and down
    local ny = s.y + s.vy * dt
    if open(s, s.x, ny) then
      s.y = ny
    elseif s.vy ~= 0 then
      local side = s.vy > 0 and 1 or -1
      if not D.IsDug(s, c, r + side) then
        local fall = s.vy
        s.y, s.vy = r + side * GAP, 0
        if not hold and fall > SAFE_FALL then
          if damage(s, floor((fall - SAFE_FALL) * 4) + 2, "fall") then return end
        end
        if math.abs(dy) >= math.abs(dx) and dy ~= 0 and tryDig(s, c, r + side, side > 0 and "d" or "u") then return end
      elseif hold then
        s.x = slide(s.x, math.max(c - GAP, math.min(c + GAP, s.x)), speed * dt)
      else
        -- Resting on an edge.
        s.y, s.vy = r + GAP, 0
      end
    end
    if s.y < 0.3 then
      local fuel, hull = s.fuel, s.hull
      park(s)
      lend(s)
      D.Emit("town", fuel, hull)
      return
    end
  end
  if s.fuel <= 0 and not s.parked then
    s.fuel = 0
    towed(s, "fuel")
  end
end

local STEP = 1 / 60
function D.Update(s, dt, hold, px, py)
  s.time = (s.time or 0) + dt
  if s.parked then
    -- Pointing into the ground starts a trip.
    if not (hold and py > 0.9) then return end
    s.parked = false
    s.y = 0.31
    if D.IsDug(s, D.SHAFT, 1) then s.y = 0.5 else tryDig(s, D.SHAFT, 1, "d") end
  end
  s.acc = math.min(0.25, (s.acc or 0) + dt)
  while s.acc >= STEP and not s.parked do
    s.ox, s.oy = s.x, s.y
    step(s, STEP, hold, px, py)
    s.acc = s.acc - STEP
  end
end
-- Where to draw the vehicle: between the last two steps, so it glides.
function D.Shown(s)
  if s.parked or not s.ox then return s.x, s.y end
  local k = math.min(1, (s.acc or 0) / STEP)
  return s.ox + (s.x - s.ox) * k, s.oy + (s.y - s.oy) * k
end
function D.Depart(s)
  if s.parked then D.Update(s, 0.02, true, D.SHAFT, 5) end
end

-- Shortest way to the surface through the tunnels, as a list of squares.
function D.WayHome(s)
  local sc, sr = floor(s.x + 0.5), math.max(0, floor(s.y + 0.5))
  local from, queue, head = { [sr * 100 + sc] = 0 }, { sr * 100 + sc }, 1
  while queue[head] do
    local id = queue[head]
    head = head + 1
    local c, r = id % 100, floor(id / 100)
    if r == 0 then
      local path = {}
      while id ~= 0 do
        table.insert(path, 1, id)
        id = from[id]
      end
      return path
    end
    for i = 1, 4 do
      local nc = c + (i == 1 and 1 or i == 2 and -1 or 0)
      local nr = r + (i == 3 and 1 or i == 4 and -1 or 0)
      local nid = nr * 100 + nc
      if from[nid] == nil and D.IsDug(s, nc, nr) and (nr > 0 or nc == D.SHAFT) then
        from[nid] = id
        queue[#queue + 1] = nid
      end
    end
  end
  return nil
end
function D.FuelHome(s)
  if s.parked then return 0 end
  local path = D.WayHome(s)
  return math.ceil((path and #path or s.y) / D.Speed(s) * D.BURN_FLY * 1.25 + 0.5)
end
