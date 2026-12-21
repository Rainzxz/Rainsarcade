-- Elemental Siege: game rules only. No WoW API in this file, and the state is
-- plain data, so it can be written to SavedVariables in the middle of a wave.
local _, ns = ...
local TD = {}
ns.TD = TD

TD.SAVE_VERSION = 3
TD.COLS, TD.ROWS = 15, 13
TD.WAVES = 30
TD.WOOD_EVERY = 3        -- one wood after every third wave, one more for a boss wave
TD.BOSS_EVERY = 10
TD.LIVES_PER_WOOD = 3
TD.MAX_LEVEL = 3
TD.START_GOLD, TD.START_LIVES = 160, 20
TD.INTEREST, TD.INTEREST_STEP = 0.10, 0.05
TD.SELL_RATE = 0.75
TD.SHOT_SPEED = 9         -- squares per second

-- Each element deals double damage to the next one and half to the one before.
TD.ORDER = { "L", "S", "W", "F", "N", "E" }
TD.ELEMENTS = {
  L = { name = "Light",  color = { 1.00, 0.92, 0.45 } },
  S = { name = "Shadow", color = { 0.67, 0.38, 0.95 } },
  W = { name = "Water",  color = { 0.30, 0.65, 1.00 } },
  F = { name = "Fire",   color = { 1.00, 0.40, 0.15 } },
  N = { name = "Nature", color = { 0.35, 0.85, 0.30 } },
  E = { name = "Earth",  color = { 0.75, 0.55, 0.32 } },
}
local INDEX = {}
for i, k in ipairs(TD.ORDER) do INDEX[k] = i end

function TD.StrongAgainst(e) return TD.ORDER[INDEX[e] % 6 + 1] end
function TD.WeakAgainst(e) return TD.ORDER[(INDEX[e] + 4) % 6 + 1] end
function TD.Multiplier(attack, armor)
  if not attack or not armor then return 1 end
  if TD.StrongAgainst(attack) == armor then return 2 end
  if TD.WeakAgainst(attack) == armor then return 0.5 end
  return 1
end

-- total = gold value of the tower at each level; an upgrade costs the difference.
local ONE, TWO = { 140, 440, 1300 }, { 420, 1400, 4000 }
TD.TOWERS = {
  arrow  = { name = "Arrow Tower",  total = { 40, 130, 420 }, dmg = { 8, 25, 76 },  cd = 0.8, range = 2.8 },
  cannon = { name = "Cannon Tower",  total = { 60, 190, 600 }, dmg = { 10, 32, 98 }, cd = 1.4, range = 2.4, splash = 0.9, ground = true },
  sky    = { name = "Sky Tower", total = { 50, 260, 1100 }, dmg = { 34, 150, 640 }, cd = 0.8, range = 3.8, air = true, volley = 3 },
  -- The top tower needs all six elements and hits every element equally.
  top    = { name = "Worldheart", total = { 3000, 7500 }, dmg = { 2600, 6200 }, cd = 1.3, range = 5.0, all = true },

  L = { name = "Light Tower",  elem = "L", total = ONE, dmg = { 36, 118, 380 },  cd = 1.0, range = 3.8 },
  S = { name = "Shadow Tower", elem = "S", total = ONE, dmg = { 88, 290, 930 },  cd = 2.0, range = 3.0 },
  W = { name = "Water Tower",  elem = "W", total = ONE, dmg = { 25, 82, 265 },   cd = 1.2, range = 2.8, splash = 1.0 },
  F = { name = "Fire Tower",   elem = "F", total = ONE, dmg = { 21, 69, 220 },   cd = 0.45, range = 2.3 },
  N = { name = "Nature Tower", elem = "N", total = ONE, dmg = { 22, 72, 232 },   cd = 0.6, range = 3.0 },
  E = { name = "Earth Tower",  elem = "E", total = ONE, dmg = { 46, 150, 480 },  cd = 2.0, range = 2.6, splash = 1.2 },

  LS = { name = "Eclipse Spire",  elem = "S", dmg = { 300, 960, 3000 }, cd = 2.0, range = 3.8 },
  LW = { name = "Icebinder",      elem = "W", dmg = { 75, 240, 750 },   cd = 1.2, range = 2.9, splash = 0.9, stun = { 0.20, 0.25, 0.30 }, stunFor = 1.0 },
  LF = { name = "Arc Spire",      elem = "L", dmg = { 92, 295, 920 },   cd = 1.1, range = 3.2, chain = 4 },
  LN = { name = "Sunpetal",       elem = "N", dmg = { 45, 144, 450 },   cd = 1.0, range = 2.5, sight = { 0.15, 0.25, 0.35 } },
  LE = { name = "Crystal Lance",  elem = "L", dmg = { 480, 1530, 4800 }, cd = 3.0, range = 5.0 },
  SW = { name = "Blightspring",   elem = "W", dmg = { 40, 128, 400 },   cd = 1.2, range = 3.0, splash = 1.0, dot = 1.8, dotFor = 4 },
  SF = { name = "Soulburn",       elem = "F", dmg = { 48, 154, 480 },   cd = 0.35, range = 2.3 },
  SN = { name = "Witherroot",     elem = "N", dmg = { 110, 352, 1100 }, cd = 1.0, range = 3.0, execute = 1.5 },
  SE = { name = "Tombshaker",     elem = "E", dmg = { 190, 610, 1900 }, cd = 2.6, range = 4.2, splash = 1.4 },
  WF = { name = "Steamvent",      elem = "F", dmg = { 82, 262, 820 },   cd = 1.2, range = 2.6, splash = 1.2 },
  WN = { name = "Moonspring",     elem = "N", dmg = { 45, 144, 450 },   cd = 1.0, range = 2.5, haste = { 0.20, 0.35, 0.50 } },
  WE = { name = "Mudcaller",      elem = "E", dmg = { 62, 198, 620 }, cd = 1.2, range = 3.0, splash = 1.0, slow = { 0.35, 0.42, 0.50 }, slowFor = 2 },
  FN = { name = "Wildfire",       elem = "F", dmg = { 60, 192, 600 },   cd = 1.0, range = 2.2, nova = true },
  FE = { name = "Runeforge",      elem = "E", dmg = { 45, 144, 450 },   cd = 1.0, range = 2.5, power = { 0.20, 0.35, 0.50 } },
  NE = { name = "Bramblekeep",    elem = "N", dmg = { 95, 304, 950 },   cd = 1.2, range = 3.0, amp = { 0.25, 0.32, 0.40 }, ampFor = 3 },
}
for key, d in pairs(TD.TOWERS) do
  if #key == 2 then d.total = TWO end
end

TD.VOLLEY_GAP = 0.1 -- seconds between the bolts of one volley; they share the damage

-- Every level adds a tenth of the tower's basic range.
TD.RANGE_STEP = 0.10
function TD.Range(key, level)
  return TD.TOWERS[key].range * (1 + TD.RANGE_STEP * (level - 1))
end
-- The towers that help others. They don't reach farther themselves, so they can't push each other up.
function TD.IsAura(key)
  local d = TD.TOWERS[key]
  return d.haste and "haste" or d.power and "power" or d.sight and "sight" or nil
end
-- How far this tower on the map reaches, with the help of others.
function TD.Reach(t)
  return TD.Range(t.key, t.level) * (1 + (not TD.IsAura(t.key) and t.sight or 0))
end

TD.TRAITS = {
  normal = { name = "Murlocs", art = "murloc", count = 10, hp = 1,    speed = 1.2 },
  fast   = { name = "Raptors", art = "raptor", count = 10, hp = 0.75, speed = 1.9,  note = "fast" },
  swarm  = { name = "Spiders", art = "spider", count = 20, hp = 0.5,  speed = 1.3,  gap = 0.35, note = "swarm" },
  tough  = { name = "Turtles", art = "turtle", count = 5,  hp = 2.4,  speed = 0.95, gap = 1.4, note = "tough" },
  regen  = { name = "Trolls",  art = "troll",  count = 8,  hp = 1.1,  speed = 1.15, regen = 0.02, note = "regenerate" },
  air    = { name = "Wyverns", art = "flyer",  count = 10, hp = 0.8,  speed = 1.3,  air = true, note = "flying" },
  immune = { name = "Golems",  art = "golem",  count = 8,  hp = 1.3,  speed = 1.1,  immune = true, note = "can't be slowed" },
  boss   = { name = "Dire Bear", art = "boss", count = 1,  hp = 9.5,   speed = 0.85, immune = true, note = "boss" },
}
-- Harder kinds join the mix as the game goes on.
local TRAIT_LIST = { "normal", "fast", "swarm", "tough", "regen", "air", "immune" }

-- The roads, in cell coordinates (cell 1,1 is top left). Monsters walk cell centres.
-- file: ending of the map pictures. hp: monster health, so all roads are about as hard.
TD.ROADS = {
  { id = "winding", name = "Winding Road", text = "Twists around the middle.", file = "", hp = 1,
    way = { {5,0.4}, {5,2}, {2,2}, {2,7}, {5,7}, {5,4}, {10,4}, {10,9}, {2,9}, {2,12}, {14,12}, {14,2}, {8,2}, {8,0.4} } },
  { id = "cross", name = "Crossroads", text = "Crosses itself twice.", file = "_cross", hp = 1.10,
    way = { {4,0.4}, {4,11}, {12,11}, {12,6}, {2,6}, {2,2}, {14,2}, {14,13.6} } },
  { id = "crown", name = "Crown", text = "Short, with long straight sides.", file = "_crown", hp = 0.95,
    way = { {8,0.4}, {8,3}, {2,3}, {2,12}, {6,12}, {6,5}, {10,5}, {10,12}, {14,12}, {14,3}, {11,3}, {11,0.4} } },
  { id = "hourglass", name = "Hourglass", text = "Two loops meet at a narrow waist.", file = "_hourglass", hp = 1.15,
    way = { {2,0.4}, {2,2}, {13,2}, {13,5}, {9,5}, {9,8}, {13,8}, {13,12}, {2,12}, {2,8}, {7,8}, {7,5}, {4,5}, {4,13.6} } },
}
local refreshAuras -- further down
local SEGMENTS, PATH
-- Switches to the road with this id. Games from before there was a choice have none.
function TD.UseRoad(id)
  TD.road = TD.ROADS[1]
  for _, road in ipairs(TD.ROADS) do if road.id == id then TD.road = road end end
  SEGMENTS, PATH, TD.PATH_LENGTH = {}, {}, 0
  local way = TD.road.way
  for i = 1, #way - 1 do
    local a, b = way[i], way[i + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len = math.abs(dx) + math.abs(dy)
    dx, dy = dx / len, dy / len
    SEGMENTS[i] = { x = a[1], y = a[2], dx = dx, dy = dy, from = TD.PATH_LENGTH, len = len }
    TD.PATH_LENGTH = TD.PATH_LENGTH + len
    for n = 0, len, 0.2 do
      PATH[math.floor(a[2] + dy * n + 0.5) * 100 + math.floor(a[1] + dx * n + 0.5)] = true
    end
    PATH[math.floor(b[2] + 0.5) * 100 + math.floor(b[1] + 0.5)] = true -- the end too: the steps can stop just short of it
  end
end
TD.UseRoad()

function TD.CellId(x, y) return y * 100 + x end
function TD.CellXY(id) return id % 100, math.floor(id / 100) end
function TD.IsPath(x, y) return PATH[y * 100 + x] or false end
function TD.PointAt(d)
  if d < 0 then d = 0 end
  for i = 1, #SEGMENTS do
    local s = SEGMENTS[i]
    if d <= s.from + s.len or i == #SEGMENTS then
      local n = math.min(d - s.from, s.len)
      return s.x + s.dx * n, s.y + s.dy * n
    end
  end
end

-- The UI replaces this to draw effects and messages.
TD.Emit = function() end

function TD.New(seed, road)
  TD.UseRoad(road)
  return {
    v = TD.SAVE_VERSION, road = TD.road.id, seed = seed or math.random(1, 100000),
    gold = TD.START_GOLD, lives = TD.START_LIVES, wave = 0, score = 0, kills = 0,
    wood = 1, freePick = true, interest = TD.INTEREST, tracked = true,
    elements = { L = 0, S = 0, W = 0, F = 0, N = 0, E = 0 },
    towers = {}, creeps = {}, shots = {}, nextId = 1, spawnIn = 0, toSpawn = 0,
    active = false, over = false, won = false,
  }
end

-- A saved game in today's format, or nil if it can't be used any more.
function TD.Load(s)
  if type(s) ~= "table" or s.over then return nil end
  if s.v == 2 then -- v1.1 counted element choices instead of wood
    s.v, s.wood, s.picks, s.livesBought = 3, s.picks, nil, nil
  end
  if s.v ~= TD.SAVE_VERSION then return nil end
  TD.UseRoad(s.road)
  -- Winding Road got a new first turn in v1.1: towers where the road is now give all their gold back.
  local moved = 0
  for id, t in pairs(s.towers) do
    if TD.IsPath(TD.CellXY(id)) then
      moved, s.gold = moved + 1, s.gold + TD.TOWERS[t.key].total[t.level]
      s.towers[id] = nil
    end
  end
  if moved > 0 then
    s.moved = moved -- until the game has told the player
  end
  refreshAuras(s) -- also after an update that changed what a tower does
  return s
end

function TD.WoodFor(n)
  return (n % TD.WOOD_EVERY == 0 and 1 or 0) + (n % TD.BOSS_EVERY == 0 and 1 or 0)
end
function TD.NextWoodWave(s)
  local n = s.active and s.wave or s.wave + 1
  while TD.WoodFor(n) == 0 do n = n + 1 end
  return n
end

function TD.WaveInfo(s, n)
  local r = (s.seed * 7919 + n * 104729) % 233280
  r = (r * 9301 + 49297) % 233280
  local elem = TD.ORDER[math.floor(r / 233280 * 6) + 1]
  r = (r * 9301 + 49297) % 233280
  local kinds = n <= 4 and 4 or n <= 7 and 6 or 7
  local trait = TRAIT_LIST[math.floor(r / 233280 * kinds) + 1]
  if n <= 2 then trait = "normal" elseif n % TD.BOSS_EVERY == 0 then trait = "boss" end
  local t = TD.TRAITS[trait]
  return { elem = elem, trait = trait, count = t.count,
           hp = math.floor(TD.BaseHP(n) * t.hp), bounty = TD.BaseGold(n) / t.count }
end
-- Look of the monsters: 1 forest, 2 undead, 3 demons, then round again.
function TD.Theme(n) return math.floor((math.max(n, 1) - 1) / 10) % 3 + 1 end
function TD.BaseHP(n)
  local hp = 34 * 1.225 ^ (n - 1) + 9 * (n - 1)
  if n > TD.WAVES then hp = hp * 1.12 ^ (n - TD.WAVES) end
  return hp * TD.road.hp
end
function TD.BaseGold(n) return 55 * 1.145 ^ (n - 1) end

local function spawn(s, c)
  c.id, s.nextId = s.nextId, s.nextId + 1
  c.max, c.d = c.hp, c.d or 0
  s.creeps[#s.creeps + 1] = c
end

function TD.CanStartWave(s)
  return not s.over and not s.active and not s.freePick
end
function TD.StartWave(s)
  if not TD.CanStartWave(s) then return false end
  s.wave, s.active, s.spawnIn = s.wave + 1, true, 0
  s.toSpawn = TD.WaveInfo(s, s.wave).count
  TD.Emit("wave")
  return true
end

-- Research costs one wood: an element key, "interest" or "lives".
function TD.CanResearch(s, key)
  if s.over then return false, "The siege is over" end
  local isElement = TD.ELEMENTS[key] ~= nil
  if isElement and s.elements[key] >= TD.MAX_LEVEL then return false, "Already at level " .. TD.MAX_LEVEL end
  if s.wood < 1 then return false, "You need 1 wood" end
  if not isElement then
    if s.freePick then return false, "Choose your first element first" end
    return true
  end
  for _, c in ipairs(s.creeps) do
    if c.boss then return false, "Defeat the current guardian first" end
  end
  return true
end
function TD.GuardianHP(s, key)
  return math.floor(TD.BaseHP(math.max(s.wave, 1)) * (5 + 2 * s.elements[key]))
end
function TD.Research(s, key)
  if not TD.CanResearch(s, key) then return false end
  s.wood = s.wood - 1
  if key == "interest" then
    s.interest = s.interest + TD.INTEREST_STEP
  elseif key == "lives" then
    s.lives = s.lives + TD.LIVES_PER_WOOD
  elseif s.freePick then
    s.freePick = false
    s.elements[key] = 1
  else
    spawn(s, { boss = key, elem = key, hp = TD.GuardianHP(s, key), speed = 0.9, gold = 0, immune = true, theme = TD.Theme(s.wave) })
  end
  return true
end

local function dist2(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return dx * dx + dy * dy
end

-- Support towers: only the best bonus of each kind counts.
function refreshAuras(s)
  for id, t in pairs(s.towers) do
    local x, y = TD.CellXY(id)
    t.haste, t.power, t.sight = 0, 0, 0
    for id2, o in pairs(s.towers) do
      local d = TD.TOWERS[o.key]
      if id ~= id2 and TD.IsAura(o.key) then
        local ox, oy = TD.CellXY(id2)
        local range = TD.Range(o.key, o.level)
        if dist2(x, y, ox, oy) <= range * range then
          if d.haste then t.haste = math.max(t.haste, d.haste[o.level]) end
          if d.power then t.power = math.max(t.power, d.power[o.level]) end
          if d.sight then t.sight = math.max(t.sight, d.sight[o.level]) end
        end
      end
    end
  end
end

-- Is there a tower that all three kinds of aura help?
function TD.AllAuras(s)
  for _, t in pairs(s.towers) do
    if not TD.IsAura(t.key) and t.haste > 0 and t.power > 0 and t.sight > 0 then return true end
  end
  return false
end

-- Why a tower can't have this level yet, or nil.
function TD.Locked(s, key, level)
  level = level or 1
  if key == "arrow" or key == "cannon" or key == "sky" then return nil end
  if key == "top" then
    for _, e in ipairs(TD.ORDER) do
      if s.elements[e] < 1 then return "Needs all six elements" end
    end
    return nil
  end
  local missing = {}
  for i = 1, #key do
    local e = key:sub(i, i)
    if s.elements[e] < level then missing[#missing + 1] = TD.ELEMENTS[e].name end
  end
  if #missing > 0 then return "Needs " .. table.concat(missing, " and ") .. " level " .. level end
end

function TD.CanBuild(s, x, y)
  return x >= 1 and x <= TD.COLS and y >= 1 and y <= TD.ROWS
    and not TD.IsPath(x, y) and not s.towers[TD.CellId(x, y)] and not s.over
end
function TD.Build(s, key, x, y)
  local d = TD.TOWERS[key]
  if not TD.CanBuild(s, x, y) or s.gold < d.total[1] or TD.Locked(s, key) then return false end
  s.gold = s.gold - d.total[1]
  s.towers[TD.CellId(x, y)] = { key = key, level = 1, cool = 0, haste = 0, power = 0 }
  refreshAuras(s)
  return true
end

-- The next level of a tower: level, cost, locked (reason or nil). Nothing at the top level.
function TD.NextLevel(s, id)
  local t = s.towers[id]
  local d = t and TD.TOWERS[t.key]
  if not d or t.level >= #d.total then return end
  return t.level + 1, d.total[t.level + 1] - d.total[t.level], TD.Locked(s, t.key, t.level + 1)
end
function TD.Upgrade(s, id)
  local level, cost, locked = TD.NextLevel(s, id)
  if not level or locked or s.gold < cost or s.over then return false end
  s.gold = s.gold - cost
  s.towers[id].level = level
  refreshAuras(s)
  return true
end
function TD.SellValue(s, id)
  local t = s.towers[id]
  return math.floor(TD.TOWERS[t.key].total[t.level] * TD.SELL_RATE)
end
function TD.Sell(s, id)
  if not s.towers[id] or s.over then return false end
  s.gold = s.gold + TD.SellValue(s, id)
  s.towers[id] = nil
  refreshAuras(s)
  return true
end

local function hurt(c, amount, elem)
  amount = amount * TD.Multiplier(elem, c.elem)
  if c.ampFor then amount = amount * (1 + c.amp) end
  c.hp = c.hp - amount
end
local function canHit(d, c)
  return c.hp > 0 and not (d.ground and c.air) and not (d.air and not c.air)
end
-- level: of the tower that hits. A weaker slow or curse never replaces a stronger one.
local function strike(c, d, dmg, level)
  if d.execute then dmg = dmg * (1 + d.execute * (1 - math.max(c.hp, 0) / c.max)) end
  hurt(c, dmg, d.elem)
  if d.slow and not c.immune and (not c.slowFor or d.slow[level] >= c.slow) then c.slow, c.slowFor = d.slow[level], d.slowFor end
  if d.amp and (not c.ampFor or d.amp[level] >= c.amp) then c.amp, c.ampFor = d.amp[level], d.ampFor end
  if d.stun and not c.immune and math.random() < d.stun[level] then c.stunFor = d.stunFor end
  if d.dot then
    local dps = dmg * d.dot / d.dotFor
    if not c.dotFor or dps >= c.dot then c.dot, c.dotElem, c.dotFor = dps, d.elem, d.dotFor end
  end
end
local function strikeArea(s, x, y, radius, d, dmg, level)
  for _, c in ipairs(s.creeps) do
    if canHit(d, c) and dist2(x, y, c.x, c.y) <= radius * radius then strike(c, d, dmg, level) end
  end
end

local function tick(c, field, dt)
  if c[field] then
    c[field] = c[field] - dt
    if c[field] <= 0 then c[field] = nil end
  end
end

local function fire(s, t, x, y, target, d)
  local dmg = d.dmg[t.level] * (1 + t.power)
  if d.nova then
    local range = TD.Reach(t)
    strikeArea(s, x, y, range, d, dmg, t.level)
    TD.Emit("ring", x, y, range, d.elem)
  elseif d.chain then
    local hit, fx, fy, c = {}, x, y, target
    for _ = 1, d.chain do
      if not c then break end
      hit[c.id] = true
      strike(c, d, dmg, t.level)
      TD.Emit("bolt", fx, fy, c.x, c.y, d.elem)
      fx, fy, dmg = c.x, c.y, dmg * 0.8
      local best, bestD
      for _, o in ipairs(s.creeps) do
        local q = dist2(fx, fy, o.x, o.y)
        if o.hp > 0 and not hit[o.id] and q <= 4 and (not bestD or q < bestD) then best, bestD = o, q end
      end
      c = best
    end
  else
    dmg = dmg / (d.volley or 1)
    s.shots[#s.shots + 1] = { x = x, y = y, target = target.id, tx = target.x, ty = target.y, key = t.key, dmg = dmg, level = t.level }
  end
end

local function finishWave(s)
  s.active = false
  local earned = math.floor(s.gold * s.interest)
  s.gold = s.gold + earned
  s.score = s.score + s.wave * 10
  local wood = TD.WoodFor(s.wave)
  s.wood = s.wood + wood
  if s.wave == TD.WAVES then s.won = true; TD.Emit("won") end
  TD.Emit("waveDone", s.wave, earned, wood)
end

local function step(s, dt)
  if s.toSpawn > 0 then
    s.spawnIn = s.spawnIn - dt
    if s.spawnIn <= 0 then
      local w = TD.WaveInfo(s, s.wave)
      local t = TD.TRAITS[w.trait]
      spawn(s, { elem = w.elem, trait = w.trait, hp = w.hp, speed = t.speed, gold = w.bounty, regen = t.regen,
        air = t.air, immune = t.immune, theme = TD.Theme(s.wave) })
      s.toSpawn = s.toSpawn - 1
      s.spawnIn = s.spawnIn + (t.gap or 0.75)
    end
  end

  local byId = {}
  for _, c in ipairs(s.creeps) do
    if c.dotFor then hurt(c, c.dot * dt, c.dotElem) end
    if c.regen and c.hp > 0 then c.hp = math.min(c.max, c.hp + c.max * c.regen * dt) end
    if not c.stunFor then
      c.d = c.d + c.speed * (c.slowFor and 1 - c.slow or 1) * dt
    end
    tick(c, "dotFor", dt); tick(c, "slowFor", dt); tick(c, "stunFor", dt); tick(c, "ampFor", dt)
    c.x, c.y = TD.PointAt(c.d)
    byId[c.id] = c
  end

  for id, t in pairs(s.towers) do
    t.cool = t.cool - dt
    if t.bolts then t.boltIn = t.boltIn - dt end
    local more = t.bolts and t.boltIn < 0.001 -- the rest of a volley
    if more or t.cool <= 0 then
      local d = TD.TOWERS[t.key]
      local x, y = TD.CellXY(id)
      local range = TD.Reach(t)
      local target
      for _, c in ipairs(s.creeps) do
        if canHit(d, c) and c.d > 0.3 and (not target or c.d > target.d)
          and dist2(x, y, c.x, c.y) <= range * range then target = c end
      end
      if target then
        t.aim = math.atan2(y - target.y, target.x - x)
        fire(s, t, x, y, target, d)
        TD.Emit("shot", t.key, id, more and true or false)
      end
      if more then
        t.bolts, t.boltIn = t.bolts - 1, t.boltIn + TD.VOLLEY_GAP
        if t.bolts < 1 or not target then t.bolts, t.boltIn = nil, nil end
      elseif target then
        t.cool = t.cool + d.cd / (1 + t.haste)
        if d.volley then t.bolts, t.boltIn = d.volley - 1, TD.VOLLEY_GAP end
      else
        t.cool = 0
      end
    end
  end

  for i = #s.shots, 1, -1 do
    local p = s.shots[i]
    local c, d = byId[p.target], TD.TOWERS[p.key]
    if d.volley and not (c and c.hp > 0) then -- the target died: turn to the nearest one left
      local near = 3 * 3
      for _, o in ipairs(s.creeps) do
        local q = dist2(p.x, p.y, o.x, o.y)
        if canHit(d, o) and q < near then c, near, p.target = o, q, o.id end
      end
    end
    if c then p.tx, p.ty = c.x, c.y end
    local dx, dy = p.tx - p.x, p.ty - p.y
    local len, move = math.sqrt(dx * dx + dy * dy), TD.SHOT_SPEED * dt
    if len <= move then
      if d.splash then
        strikeArea(s, p.tx, p.ty, d.splash, d, p.dmg, p.level or 1)
        TD.Emit("ring", p.tx, p.ty, d.splash, d.elem)
      elseif c and c.hp > 0 then
        strike(c, d, p.dmg, p.level or 1)
      end
      table.remove(s.shots, i)
    else
      p.x, p.y = p.x + dx / len * move, p.y + dy / len * move
    end
  end

  local waveCreeps = 0
  for i = #s.creeps, 1, -1 do
    local c = s.creeps[i]
    if c.hp <= 0 then
      table.remove(s.creeps, i)
      s.kills = s.kills + 1
      s.gold = s.gold + c.gold
      s.score = s.score + (c.boss and 100 or math.max(s.wave, 1))
      TD.Emit("killed", c.boss and "boss" or c.trait)
      if c.boss then
        s.elements[c.boss] = s.elements[c.boss] + 1
        TD.Emit("unlocked", c.boss, s.elements[c.boss])
      end
    elseif c.d >= TD.PATH_LENGTH then
      s.lives = math.max(0, s.lives - ((c.boss or c.trait == "boss") and 3 or 1))
      if c.boss then
        table.remove(s.creeps, i)
        s.wood = s.wood + 1
        TD.Emit("escaped", c.boss)
      else
        -- Leaked monsters step back out of the blue portal, as hurt as they were.
        c.d, waveCreeps = 0, waveCreeps + 1
        TD.Emit("leak", s.lives)
      end
    elseif not c.boss then
      waveCreeps = waveCreeps + 1
    end
  end

  if s.lives <= 0 then
    s.over, s.active = true, false
    TD.Emit("lost")
  elseif s.active and s.toSpawn == 0 and waveCreeps == 0 then
    finishWave(s)
  end
end

-- Fixed steps keep the result the same at any frame rate or game speed.
local STEP = 0.05
function TD.Update(s, dt)
  local acc = (s.acc or 0) + dt
  while acc >= STEP and not s.over do
    step(s, STEP)
    acc = acc - STEP
  end
  s.acc = acc
end
