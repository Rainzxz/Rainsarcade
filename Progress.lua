-- Rain's Arcade: achievements, points, the point shop and the Christmas looks.
local _, ns = ...
local SIEGE = "Interface\\AddOns\\RainsArcade\\Media\\Siege\\"
local DIGGER = "Interface\\AddOns\\RainsArcade\\Media\\Digger\\"
local ALCHEMIST = "Interface\\AddOns\\RainsArcade\\Media\\Alchemist\\"
local CRYPT = "Interface\\AddOns\\RainsArcade\\Media\\Crypt\\"
local SHARED = "Interface\\AddOns\\RainsArcade\\Media\\Shared\\"
local STAR = SHARED .. "star.tga"
ns.SHARED = SHARED

local function db(name)
  RainsArcadeDB[name] = RainsArcadeDB[name] or {}
  return RainsArcadeDB[name]
end

-- ---------------------------------------------------------------- looks
-- The original looks follow the seasons by the date of the computer: Christmas from
-- 1 December to 6 January, then snow until March, spring, summer and autumn.
function ns.Season()
  if not RainsArcadeDB.seasons then return nil end
  local month, day = tonumber(date("%m")), tonumber(date("%d"))
  if month == 12 or (month == 1 and day <= 6) then return "xmas" end
  if month <= 2 then return "snow" end
  return month <= 5 and "spring" or month <= 8 and "summer" or "autumn"
end
function ns.IsChristmas() return ns.Season() == "xmas" end
local SEASON_TEXT = { xmas = "Dressed for Christmas", snow = "Dressed for winter", spring = "Dressed for spring",
                      summer = "Dressed for summer", autumn = "Dressed for autumn" }
-- The picture of a look right now, and the season if it wears one.
function ns.LookArt(look)
  local season = look.seasonal and ns.Season() or nil
  if season then return SIEGE .. "road_" .. season .. ".blp", season end
  return look.art
end

-- For looks you can't buy: true once all these achievements are earned.
local function earned(...)
  local ids = { ... }
  return function()
    for _, id in ipairs(ids) do if not db("earned")[id] then return false end end
    return true
  end
end
ns.LOOKS = {
  siege = {
    { id = "forest", name = "Forest", text = "The original", price = 0, art = SIEGE .. "road.blp", seasonal = true },
    { id = "beach", name = "Sunny beach", text = "Sand, palms and sea", price = 60, art = SIEGE .. "road_beach.blp" },
    { id = "canyon", name = "Red canyon", text = "Cactuses and totems", price = 80, art = SIEGE .. "road_canyon.blp" },
    { id = "marsh", name = "Mushroom marsh", text = "Giant glowing mushrooms", price = 80, art = SIEGE .. "road_marsh.blp" },
    { id = "volcano", name = "Volcano", text = "Ash and lava", price = 100, art = SIEGE .. "road_volcano.blp" },
    { id = "moon", name = "Moonlit forest", text = "Your reward", reward = "Clear wave 30", art = SIEGE .. "road_moon.blp" },
  },
  drill = {
    { id = "green", name = "Copper green", text = "The original", price = 0, art = DIGGER .. "pod_r1.tga", file = "pod_" },
    { id = "red", name = "Ember red", text = "Fresh paint", price = 25, art = DIGGER .. "red_r1.tga", file = "red_" },
    { id = "purple", name = "Shadow purple", text = "Fresh paint", price = 25, art = DIGGER .. "purple_r1.tga", file = "purple_" },
    { id = "gold", name = "Golden drill", text = "Your reward", reward = "Open the gate 1,000 m down", art = DIGGER .. "gold_r1.tga", file = "gold_" },
  },
  mine = {
    { id = "old", name = "Old mine", text = "The original", price = 0, art = DIGGER .. "mine_classic.tga" },
    { id = "frozen", name = "Frozen mine", text = "Icicles and snow", price = 60, art = DIGGER .. "mine_frozen.tga" },
    { id = "jungle", name = "Overgrown mine", text = "Moss and vines", price = 60, art = DIGGER .. "mine_jungle.tga" },
    { id = "crystal", name = "Crystal cave", text = "Glowing crystals", price = 80, art = DIGGER .. "mine_crystal.tga" },
  },
  room = {
    { id = "old_workshop", name = "Old workshop", text = "The original", price = 0, art = ALCHEMIST .. "shop_old.blp", file = "" },
    { id = "ws_ice", name = "Ice cave", text = "Icicles and snow", price = 60, art = ALCHEMIST .. "shop_ice.blp", file = "_ice" },
    { id = "ws_swamp", name = "Swamp hut", text = "Vines and fireflies", price = 60, art = ALCHEMIST .. "shop_swamp.blp", file = "_swamp" },
    { id = "ws_forge", name = "Lava forge", text = "Glowing cracks", price = 80, art = ALCHEMIST .. "shop_forge.blp", file = "_forge" },
    { id = "ws_crystal", name = "Crystal grotto", text = "Crystals everywhere", price = 80, art = ALCHEMIST .. "shop_crystal.blp", file = "_crystal" },
    { id = "ws_royal", name = "Royal hall", text = "Your reward", reward = "Reach the rank of Master", got = earned("M12"), art = ALCHEMIST .. "shop_royal.blp", file = "_royal" },
  },
  pot = {
    { id = "pot_iron", name = "Iron", text = "The original", price = 0, art = ALCHEMIST .. "pot.blp", file = "" },
    { id = "pot_copper", name = "Copper", text = "Warm and shiny", price = 20, art = ALCHEMIST .. "pot_copper.blp", file = "_copper" },
    { id = "pot_skull", name = "Skull", text = "Glowing eyes", price = 40, art = ALCHEMIST .. "pot_skull.blp", file = "_skull" },
    { id = "pot_crystal", name = "Crystal", text = "Cut like a gem", price = 40, art = ALCHEMIST .. "pot_crystal.blp", file = "_crystal" },
    { id = "pot_rune", name = "Rune", text = "Glowing signs", price = 40, art = ALCHEMIST .. "pot_rune.blp", file = "_rune" },
    { id = "pot_dragon", name = "Dragon", text = "Scales and horns", price = 60, art = ALCHEMIST .. "pot_dragon.blp", file = "_dragon" },
    { id = "pot_gold", name = "Golden", text = "Your reward", reward = "Reach Master, then brew the legendary potion", got = earned("M13"), art = ALCHEMIST .. "pot_gold.blp", file = "_gold" },
  },
  robe = {
    { id = "robe_purple", name = "Purple", text = "The original", price = 0, art = ALCHEMIST .. "alchemist.blp", file = "" },
    { id = "robe_green", name = "Forest green", text = "Golden stars", price = 20, art = ALCHEMIST .. "alchemist_green.blp", file = "_green" },
    { id = "robe_red", name = "Fire red", text = "Dark hat band", price = 20, art = ALCHEMIST .. "alchemist_red.blp", file = "_red" },
    { id = "robe_night", name = "Night sky", text = "Stars all over", price = 40, art = ALCHEMIST .. "alchemist_night.blp", file = "_night" },
    { id = "robe_gold", name = "Golden", text = "Your reward", reward = "Earn all 16 Master Alchemist achievements", got = earned("M1", "M2", "M3", "M4", "M5", "M6", "M7", "M8", "M9", "M10", "M11", "M12", "M13", "M14", "M15", "M16"), art = ALCHEMIST .. "alchemist_gold.blp", file = "_gold" },
  },
}
-- Crypt Cards: a weapon for each hero. The pictures are the hero holding it (see Art.lua for the used part of each file).
-- The Ghostfire weapon: beat both last bosses (one comes up each run) with that hero.
local function slew(hero, boss) local t = RainsArcadeDB and RainsArcadeDB.stats and RainsArcadeDB.stats.cryptSlay return (t and t[hero .. "_" .. boss]) and true or false end
function ns.SlewBoth(hero) return slew(hero, "king") and slew(hero, "queen") end
function ns.SlayText(hero)
  local function part(boss, name) return slew(hero, boss) and ("|cff7fdc6f" .. name .. " (done)|r") or name end
  return "Beat " .. part("king", "the Bone King") .. " and " .. part("queen", "the Hollow Queen") .. " with this hero"
end
-- A reward pop-up that does not come from an achievement.
function ns.RewardPopup(name, text, icon) ns.QueuePopup({ head = "Reward unlocked", name = name, text = text, icon = icon }) end
local DEEP_IDS = { "C21", "C22", "C23", "C24", "C25" } -- the Deep Crypt: the Crystal abyss set
local CRYPT_IDS = { "C1", "C2", "C3", "C4", "C5", "C6", "C7", "C8", "C9", "C10", "C11", "C12", "C13", "C14", "C15", "C16", "C17", "C18", "C19", "C20" }
local WEAPONS = {
  knight = { "Goblin knight", "Sword", "Thunder fork", "Flame sword", "Coral blade", "Stone sword", "Ghostfire sword" },
  rogue = { "Shadow rogue", "Daggers", "Storm daggers", "Flame daggers", "Coral daggers", "Crystal daggers", "Ghostfire daggers" },
  mage = { "Goblin mage", "Staff", "Storm staff", "Brazier staff", "Trident staff", "Root staff", "Ghostfire staff" },
  berserker = { "Berserker", "Axe", "Storm axe", "Flame axe", "Coral axe", "Boulder axe", "Ghostfire axe" },
}
local ELEMENTS = { { "storm", "Crackling lightning" }, { "fire", "Red-hot, with embers" }, { "water", "Coral and water" }, { "earth", "Stone and crystals" } }
for _, hero in ipairs({ "knight", "rogue", "mage", "berserker" }) do
  local w = WEAPONS[hero]
  local list = { { id = hero .. "_plain", name = w[2], text = "The original", price = 0, art = CRYPT .. "h_" .. hero .. ".blp", file = "h_" .. hero } }
  for k, el in ipairs(ELEMENTS) do
    list[#list + 1] = { id = hero .. "_" .. el[1], name = w[k + 2], text = el[2], price = 25, art = CRYPT .. "lk_" .. el[1] .. "_" .. hero .. ".blp", file = "lk_" .. el[1] .. "_" .. hero, weapon = el[1] }
  end
  list[#list + 1] = { id = hero .. "_gf", name = w[7], text = "Your reward", reward = function() return ns.SlayText(hero) end, got = function() return ns.SlewBoth(hero) end, art = CRYPT .. "lk_gf_" .. hero .. ".blp", file = "lk_gf_" .. hero, weapon = "gf" }
  list[#list + 1] = { id = hero .. "_bone", name = "Ghostfire set", text = "With the bone outfit", reward = "Earn all 20 Crypt Cards achievements outside the Deep Crypt", got = earned(unpack(CRYPT_IDS)), art = CRYPT .. "lk_bone_" .. hero .. ".blp", file = "lk_bone_" .. hero, weapon = "gf", outfit = "bone" }
  list[#list + 1] = { id = hero .. "_cry", name = "Crystal abyss set", text = "Crystal armour", reward = "Earn all 5 Deep Crypt achievements", got = earned(unpack(DEEP_IDS)), art = CRYPT .. "lk_cry_" .. hero .. ".blp", file = "lk_cry_" .. hero, weapon = "cry", outfit = "crystal" }
  ns.LOOKS["cc_" .. hero] = list
  w.title = w[1]
end
ns.CRYPT_WEAPONS = WEAPONS
local function golden() return RainsArcadeDB.digger and RainsArcadeDB.digger.golden or false end
local function owns(look)
  if look.id == "moon" then return (RainsArcadeDB.siege and RainsArcadeDB.siege.best or 0) >= 30 end
  if look.got then return look.got() or db("owned")[look.id] or false end
  if look.reward then return golden() end
  return look.price == 0 or db("owned")[look.id] or false
end
-- The look in use for "siege", "drill", "mine", "room", "pot" or "robe".
function ns.Look(slot)
  local id = db("using")[slot] or (slot == "drill" and golden() and "gold") or nil
  for _, look in ipairs(ns.LOOKS[slot]) do
    if look.id == id and owns(look) then return look end
  end
  return ns.LOOKS[slot][1]
end
function ns.UseLook(slot, id) db("using")[slot] = id end
-- Deep winter was for sale until v1.0 and is now the free look of January and February.
-- Who bought it gets enough points for one of the new maps.
function ns.UpdateLooks()
  RainsArcadeDB.fullMaps = nil -- from a test version
  if db("owned").snow then
    db("owned").snow = nil
    RainsArcadeDB.spent = (RainsArcadeDB.spent or 0) - 80
  end
  if db("using").siege == "snow" then db("using").siege = nil end
  -- The golden robe needed 14 achievements in v1.1 and needs 16 now. Who had it keeps it.
  if not RainsArcadeDB.robe16 then
    RainsArcadeDB.robe16 = true
    local earned, all = RainsArcadeDB.earned or {}, true
    for i = 1, 14 do all = all and earned["M" .. i] end
    if all then db("owned").robe_gold = true end
  end
end

-- Falling snow over part of a game. Call the result's Fall(dt) every frame.
local FALLING = { spring = { { 1, 0.72, 0.84 }, { 1, 0.9, 0.95 } }, autumn = { { 0.95, 0.45, 0.15 }, { 0.98, 0.72, 0.2 }, { 0.82, 0.26, 0.14 } } }
function ns.Snow(parent, w, h, count)
  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("TOPLEFT")
  f:SetSize(w, h)
  f:SetClipsChildren(true)
  local inner = CreateFrame("Frame", nil, f)
  inner:SetAllPoints()
  local flakes, time = {}, 0
  for i = 1, count do
    local t = inner:CreateTexture(nil, "OVERLAY")
    t:SetTexture(SHARED .. "flake.tga")
    local size = 4 + math.random() * 7
    t:SetSize(size, size)
    t:SetAlpha(0.45 + math.random() * 0.45)
    flakes[i] = { t = t, x = math.random() * w, y = math.random() * h, size = size, speed = 14 + size * 3.2, sway = math.random() * 6 }
  end
  -- What falls: snow, or a few petals or leaves that turn as they come down.
  local kind = "snow"
  function f:Dress(what)
    if what == kind then return end
    kind = what
    local colours = FALLING[what]
    for i, k in ipairs(flakes) do
      local c = colours and colours[i % #colours + 1]
      k.t:SetTexture(SHARED .. (what == "spring" and "petal" or what == "autumn" and "leaf" or "flake") .. ".tga")
      k.t:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1)
      local size = colours and 8 + math.random() * 4 or k.size
      k.t:SetSize(size, size)
      k.t:SetAlpha(colours and 0.95 or 0.45 + math.random() * 0.45)
      k.t:SetRotation(0)
      k.t:SetShown(not colours or i % 2 == 0)
      k.speed = colours and 16 + math.random() * 14 or 14 + size * 3.2
      k.turn = colours and (math.random() - 0.5) * 3 or nil
    end
  end
  function f:Fall(dt)
    time = time + dt
    for _, k in ipairs(flakes) do
      k.y = k.y + k.speed * dt
      if k.y > h + 8 then k.y, k.x = -8, math.random() * w end
      if k.turn then k.t:SetRotation(k.sway + time * k.turn) end
      k.t:ClearAllPoints()
      k.t:SetPoint("CENTER", inner, "TOPLEFT", k.x + math.sin(time * 0.9 + k.sway) * (k.turn and 16 or 9), -k.y)
    end
  end
  return f
end

-- ---------------------------------------------------------------- keeping count
function ns.Bump(stat, n) local s = db("stats"); s[stat] = (s[stat] or 0) + (n or 1) end
function ns.Best(stat, n) local s = db("stats"); s[stat] = math.max(s[stat] or 0, n) end
function ns.Mark(stat, key)
  local s = db("stats")
  s[stat] = s[stat] or {}
  s[stat][key] = true
end
local function stat(name) return db("stats")[name] or 0 end
local function marks(name)
  local n = 0
  for _ in pairs(db("stats")[name] or {}) do n = n + 1 end
  return n
end
local function flag(name) return function() return db("stats")[name] and 1 or 0, 1 end end
local function siegeBest() return RainsArcadeDB.siege and RainsArcadeDB.siege.best or 0 end
local function deepest() return RainsArcadeDB.digger and RainsArcadeDB.digger.deepest or 0 end
local function upTo(get, goal) return function() return get(), goal end end
local function count(name, goal) return function() return stat(name), goal end end
local function kinds(name, goal) return function() return marks(name), goal end end

-- Master Alchemist: counted from its saved game, so what you did before counts too.
local function brew(goal, f)
  return function()
    local s = ns.Alchemist.Load(RainsArcadeDB.alchemist)
    return s and f(s) or 0, goal
  end
end
local function helpers(id) return function(s) return s.own[id] or 0 end end
local function branch(s) -- the most skills learned in one branch
  local best = 0
  for _, list in ipairs(ns.Alchemist.SKILLS) do
    local n = 0
    for _, skill in ipairs(list) do if s.skills[skill[1]] then n = n + 1 end end
    best = math.max(best, n)
  end
  return best
end
local function allHelpers(s)
  local n = 0
  for _, h in ipairs(ns.Alchemist.HELPERS) do if (s.own[h.id] or 0) > 0 then n = n + 1 end end
  return n
end

-- In how many games a look is in use that isn't the original.
local DRESSED = { { "siege" }, { "drill", "mine" }, { "room", "pot", "robe" }, { "cc_knight", "cc_rogue", "cc_mage", "cc_berserker" } }
local function dressed()
  local n = 0
  for _, slots in ipairs(DRESSED) do
    local new = false
    for _, slot in ipairs(slots) do new = new or ns.Look(slot) ~= ns.LOOKS[slot][1] end
    if new then n = n + 1 end
  end
  return n
end

-- Crypt Cards: marks set by its engine, so they count from any run.
local function crypt(key) return function() local t = db("stats").crypt return (t and t[key]) and 1 or 0, 1 end end
local function won(hero) return function() local t = db("stats").cryptWins return (t and t[hero]) and 1 or 0, 1 end end

local EASY, NORMAL, HARD = 10, 20, 40
local S, D = SIEGE, DIGGER
local M = ALCHEMIST
local C = CRYPT
-- bar: show the count in the list. secret: hidden until it is earned.
ns.ACHIEVEMENTS = {
  { id = "S1", tab = "siege", name = "First Blood", text = "Clear your first wave", points = EASY, icon = S .. "m_murloc1.tga", get = upTo(siegeBest, 1) },
  { id = "S2", tab = "siege", name = "Bear Necessities", text = "Beat the first boss", points = NORMAL, icon = S .. "m_boss1.tga", get = upTo(siegeBest, 10) },
  { id = "S3", tab = "siege", name = "Siege Breaker", text = "Clear all 30 waves", points = HARD, icon = S .. "m_boss3.tga", get = upTo(siegeBest, 30), bar = true },
  { id = "S4", tab = "siege", name = "No End in Sight", text = "Reach wave 40 in endless mode", points = HARD, icon = S .. "m_flyer3.tga",
    get = function() return math.max(siegeBest(), stat("siegeWave")), 40 end, bar = true },
  { id = "S5", tab = "siege", name = "Not One Step", text = "Clear 10 waves in a row without a leak", points = NORMAL, icon = S .. "m_turtle1.tga", get = count("siegeClean", 10), bar = true },
  { id = "S6", tab = "siege", name = "Untouchable", text = "Clear wave 30 without losing a life", points = HARD, icon = S .. "life.tga", get = flag("siegeUntouched") },
  { id = "S7", tab = "siege", name = "By a Thread", text = "Clear wave 30 with only 1 life left", points = NORMAL, icon = S .. "m_spider2.tga", get = flag("siegeThread"), secret = true },
  { id = "S8", tab = "siege", name = "Guardian Slayer", text = "Defeat a guardian of every element", points = NORMAL, icon = S .. "m_golem2.tga", get = kinds("guardians", 6), bar = true },
  { id = "S9", tab = "siege", name = "Mixologist", text = "Build all 15 combo towers", points = HARD, icon = S .. "t_LF.tga", get = kinds("combos", 15), bar = true },
  { id = "S10", tab = "siege", name = "Heart of the World", text = "Build a Worldheart", points = HARD, icon = S .. "t_top.tga", get = flag("worldheart") },
  { id = "S11", tab = "siege", name = "Purist", text = "Clear wave 30 with only one element", points = HARD, icon = S .. "t_W.tga", get = flag("siegePurist") },
  { id = "S12", tab = "siege", name = "Back to Basics", text = "Clear wave 10 with only basic towers", points = NORMAL, icon = S .. "t_arrow.tga", get = flag("siegeBasics") },
  { id = "S13", tab = "siege", name = "Gold Hoarder", text = "Earn 500 gold from interest in one wave", points = NORMAL, icon = S .. "coin.tga", get = count("siegeInterest", 500), bar = true },
  { id = "S14", tab = "siege", name = "Exterminator", text = "Kill 5,000 monsters", points = HARD, icon = S .. "m_raptor2.tga", get = count("siegeKills", 5000), bar = true },
  { id = "S15", tab = "siege", name = "All Together Now", text = "Have one tower helped by all three auras", points = NORMAL, icon = S .. "t_LN.tga", get = flag("siegeAuras") },
  { id = "S16", tab = "siege", name = "Half a Hundred", text = "Reach wave 50 in endless mode", points = HARD, icon = S .. "m_golem3.tga",
    get = function() return math.max(siegeBest(), stat("siegeWave")), 50 end, bar = true },

  { id = "D1", tab = "digger", name = "Breaking Ground", text = "Sell your first ore", points = EASY, icon = D .. "i_copper.tga", get = flag("oreSold") },
  { id = "D2", tab = "digger", name = "Going Deeper", text = "Reach 250 m", points = NORMAL, icon = D .. "i_drill.tga", get = upTo(deepest, 250), bar = true },
  { id = "D3", tab = "digger", name = "Rock Bottom", text = "Reach the gate", points = HARD, icon = D .. "o_gate.tga", get = upTo(deepest, 988), bar = true },
  { id = "D4", tab = "digger", name = "Open Sesame", text = "Open the gate and the chest", points = HARD, icon = D .. "o_vault.tga", get = function() return golden() and 1 or 0, 1 end },
  { id = "D5", tab = "digger", name = "Full House", text = "Come home with a full cargo hold", points = EASY, icon = D .. "i_cargo.tga", get = flag("fullHold") },
  { id = "D6", tab = "digger", name = "Running on Fumes", text = "Fly home with less than 1 fuel", points = NORMAL, icon = D .. "i_tank.tga", get = flag("fumes") },
  { id = "D7", tab = "digger", name = "Scratch and Dent", text = "Fly home with less than 5 hull", points = NORMAL, icon = D .. "i_hull.tga", get = flag("dented") },
  { id = "D8", tab = "digger", name = "Bone Collector", text = "Find 10 fossils", points = NORMAL, icon = D .. "o_fossil.tga", get = count("fossils", 10), bar = true },
  { id = "D9", tab = "digger", name = "Treasure Hunter", text = "Open 10 old chests", points = NORMAL, icon = D .. "o_chest.tga", get = count("chests", 10), bar = true },
  { id = "D10", tab = "digger", name = "Collector", text = "Mine all seven kinds of ore", points = NORMAL, icon = D .. "i_saph.tga", get = kinds("ores", 7), bar = true },
  { id = "D11", tab = "digger", name = "Diamond Tipped", text = "Buy the diamond drill", points = NORMAL, icon = D .. "i_engine.tga", get = flag("diamond") },
  { id = "D12", tab = "digger", name = "Hot Stuff", text = "Dig into lava and survive", points = EASY, icon = D .. "o_lava.tga", get = flag("hotStuff") },
  { id = "D13", tab = "digger", name = "Goblin Taxi", text = "Get towed home 5 times", points = EASY, icon = D .. "pod_r1.tga", get = count("towed", 5), secret = true },
  { id = "D14", tab = "digger", name = "Perfect Record", text = "Complete a mine without being towed", points = HARD, icon = D .. "i_kit.tga", get = flag("perfectMine") },
  { id = "D15", tab = "digger", name = "Ore Baron", text = "Mine 1,000 pieces of ore", points = HARD, icon = D .. "i_thorium.tga", get = count("oreMined", 1000), bar = true },
  { id = "D16", tab = "digger", name = "Back for More", text = "Complete 3 mines", points = HARD, icon = D .. "i_teleport.tga",
    get = function() return RainsArcadeDB.digger and RainsArcadeDB.digger.completed or 0, 3 end, bar = true },

  { id = "M1", tab = "alchemist", name = "Stirring Things Up", text = "Stir the cauldron 100 times", points = EASY, icon = M .. "i_spoon.blp", get = brew(100, function(s) return s.clicks + s.held end), bar = true },
  { id = "M2", tab = "alchemist", name = "Elbow Grease", text = "Stir the cauldron 10,000 times", points = NORMAL, icon = M .. "i_golem.blp", get = brew(10000, function(s) return s.clicks + s.held end), bar = true },
  { id = "M3", tab = "alchemist", name = "Helping Hands", text = "Hire your first goblin", points = EASY, icon = M .. "i_goblin.blp", get = brew(1, helpers("goblin")) },
  { id = "M4", tab = "alchemist", name = "Goblin Union", text = "Have 100 goblins at the same time", points = NORMAL, icon = M .. "goblin.blp", get = brew(100, helpers("goblin")), bar = true },
  { id = "M5", tab = "alchemist", name = "One of Each", text = "Have every kind of helper at once", points = HARD, icon = M .. "i_hourglass.blp", get = brew(13, allHelpers), bar = true },
  { id = "M6", tab = "alchemist", name = "A Watched Pot", text = "Catch the cauldron boiling over 10 times", points = NORMAL, icon = M .. "i_cauldron.blp", get = brew(10, function(s) return s.boils end), bar = true },
  { id = "M7", tab = "alchemist", name = "Quick Hands", text = "Catch it boiling over within 1 second", points = NORMAL, icon = M .. "i_phoenix.blp", get = flag("alchQuick") },
  { id = "M8", tab = "alchemist", name = "Full Range", text = "Brew all 8 potions in one round", points = NORMAL, icon = M .. "i_bottle.blp", get = brew(8, function(s) return ns.Alchemist.Potion(s) end), bar = true },
  { id = "M9", tab = "alchemist", name = "Explosive Results", text = "Pass your first exam", points = NORMAL, icon = M .. "i_imp.blp", get = brew(1, function(s) return s.rank end) },
  { id = "M10", tab = "alchemist", name = "Top Marks", text = "Earn 4 skill points at once", points = NORMAL, icon = M .. "i_still.blp",
    get = brew(1, function(s) return (stat("alchTop") > 0 or s.won) and 1 or 0 end) },
  { id = "M11", tab = "alchemist", name = "Specialist", text = "Learn every skill in one branch", points = NORMAL, icon = M .. "i_treant.blp", get = brew(4, branch), bar = true },
  { id = "M12", tab = "alchemist", name = "Old Master", text = "Reach the rank of Master", points = HARD, icon = M .. "alchemist.blp", get = brew(4, function(s) return s.rank end), bar = true },
  { id = "M13", tab = "alchemist", name = "Liquid Legend", text = "Brew the legendary potion", points = HARD, icon = M .. "i_dragon.blp", get = brew(1, function(s) return s.won and 1 or 0 end) },
  { id = "M14", tab = "alchemist", name = "Nine Lives", text = "Have 9 black cats", points = EASY, icon = M .. "i_cat.blp", get = brew(9, helpers("cat")), secret = true },
  { id = "M15", tab = "alchemist", name = "Hands Off", text = "Watch for 10 minutes without stirring", points = NORMAL, icon = M .. "i_herb.blp", get = brew(10, function(s) return math.floor(s.calm / 60) end), bar = true },
  { id = "M16", tab = "alchemist", name = "Sleeping on the Job", text = "Come back to a full gold chest", points = EASY, icon = M .. "i_portal.blp", get = flag("alchFull") },

  { id = "C1", tab = "crypt", name = "First Steps", text = "Win your first fight", points = EASY, icon = C .. "i_fight.blp", get = crypt("fight") },
  { id = "C2", tab = "crypt", name = "Keen Edge", text = "Sharpen a card at a campfire", points = EASY, icon = C .. "i_sword.blp", get = crypt("sharpen") },
  { id = "C3", tab = "crypt", name = "Good Business", text = "Buy something from the merchant", points = EASY, icon = C .. "i_shop.blp", get = crypt("buy") },
  { id = "C4", tab = "crypt", name = "Dragon Slayer", text = "Beat the Crypt drake", points = NORMAL, icon = C .. "a_drake.blp", get = crypt("drake") },
  { id = "C5", tab = "crypt", name = "Not a Scratch", text = "Win a fight without losing any health", points = NORMAL, icon = C .. "i_shield.blp", get = crypt("scratch") },
  { id = "C6", tab = "crypt", name = "Chain Reaction", text = "Play 5 cards of one colour in a row", points = NORMAL, icon = C .. "i_chain.blp", get = upTo(function() return stat("cryptChain") end, 5), bar = true },
  { id = "C7", tab = "crypt", name = "Overkill", text = "Deal 40 damage in one turn", points = NORMAL, icon = C .. "a_heavy.blp", get = upTo(function() return stat("cryptHit") end, 40), bar = true },
  { id = "C8", tab = "crypt", name = "Blood Price", text = "Use blood mana 50 times", points = NORMAL, icon = C .. "i_heartc.blp", get = count("cryptBlood", 50), bar = true },
  { id = "C9", tab = "crypt", name = "Charmed", text = "Carry 5 charms at once", points = NORMAL, icon = C .. "i_clover2.blp", get = upTo(function() return stat("cryptCharms") end, 5), bar = true },
  { id = "C10", tab = "crypt", name = "Monster Hunter", text = "Beat 150 monsters", points = NORMAL, icon = C .. "a_skeleton.blp", get = count("cryptKills", 150), bar = true },
  { id = "C11", tab = "crypt", name = "Crypt Crawler", text = "Enter 100 rooms", points = NORMAL, icon = C .. "a_crypt.blp", get = count("cryptRooms", 100), bar = true },
  { id = "C12", tab = "crypt", name = "Shield Bearer", text = "Win a run with the Goblin knight", points = NORMAL, icon = C .. "a_knight.blp", get = won("knight") },
  { id = "C13", tab = "crypt", name = "Shadow Walker", text = "Win a run with the Shadow rogue", points = NORMAL, icon = C .. "a_rogue.blp", get = won("rogue") },
  { id = "C14", tab = "crypt", name = "Archmage", text = "Win a run with the Goblin mage", points = NORMAL, icon = C .. "a_mage.blp", get = won("mage") },
  { id = "C15", tab = "crypt", name = "Unleashed", text = "Win a run with the Berserker", points = NORMAL, icon = C .. "a_berserker.blp", get = won("berserker") },
  { id = "C16", tab = "crypt", name = "Bone Breaker", text = "Beat the Bone King", points = HARD, icon = C .. "a_king.blp", get = crypt("king") },
  { id = "C17", tab = "crypt", name = "Queen's Fall", text = "Beat the Hollow Queen", points = HARD, icon = C .. "a_queen.blp", get = crypt("queen") },
  { id = "C18", tab = "crypt", name = "Full Party", text = "Win a run with every hero", points = HARD, icon = C .. "a_party.blp", get = kinds("cryptWins", 4), bar = true },
  { id = "C19", tab = "crypt", name = "Lean and Mean", text = "Win a run with 12 cards or fewer (Bad omens don't count)", points = HARD, icon = C .. "a_step.blp", get = crypt("lean") },
  { id = "C20", tab = "crypt", name = "Escape Artist", text = "Win 5 runs", points = HARD, icon = C .. "i_boss.blp", get = count("cryptWon", 5), bar = true },
  { id = "C21", tab = "crypt", name = "Into the Deep", text = "Go deeper after beating the last boss", points = NORMAL, icon = C .. "a_deep.blp", get = crypt("deeper") },
  { id = "C22", tab = "crypt", name = "Wyrm Slayer", text = "Beat the Abyss Wyrm", points = HARD, icon = C .. "a_wyrm.blp", get = crypt("wyrm") },
  { id = "C23", tab = "crypt", name = "The Last Page", text = "Beat the Archlich", points = HARD, icon = C .. "a_lich.blp", get = crypt("lich") },
  { id = "C24", tab = "crypt", name = "Further Down", text = "Reach Endless: Act 2", points = HARD, icon = C .. "a_cultist.blp", get = upTo(function() return math.max(0, stat("cryptAct") - 2) end, 2), bar = true },
  { id = "C25", tab = "crypt", name = "Bottomless", text = "Reach Endless: Act 4", points = HARD, icon = C .. "a_gargoyle.blp", get = upTo(function() return math.max(0, stat("cryptAct") - 2) end, 4), bar = true },

  { id = "A1", tab = "arcade", name = "Frequent Flyer", text = "Play during 25 flights or raid breaks", points = NORMAL, icon = S .. "m_flyer1.tga", get = count("flights", 25), bar = true },
  { id = "A2", tab = "arcade", name = "World Traveller", text = "Play during 100 flights or raid breaks", points = HARD, icon = S .. "m_flyer2.tga", get = count("flights", 100), bar = true },
  { id = "A3", tab = "arcade", name = "Variety Pack", text = "Play every game", points = EASY, icon = D .. "i_game.tga", get = function() return marks("games"), #ns.games end, bar = true },
  { id = "A5", tab = "arcade", name = "Snack Break", text = "Play during 5 raid breaks", points = EASY, icon = S .. "m_troll1.tga", get = count("breaks", 5), bar = true },
  { id = "A6", tab = "arcade", name = "Dressed to Impress", text = "Use a new look in three of the games", points = EASY, icon = M .. "alchemist_night.blp", get = function() return dressed(), 3 end, bar = true },
  { id = "A4", tab = "arcade", name = "Completionist", text = "Get every other achievement", points = HARD, icon = STAR, bar = true,
    get = function()
      local n = 0
      for _, a in ipairs(ns.ACHIEVEMENTS) do if a.id ~= "A4" and db("earned")[a.id] then n = n + 1 end end
      return n, #ns.ACHIEVEMENTS - 1
    end },
}

function ns.Points()
  local earned, n = 0, 0
  for _, a in ipairs(ns.ACHIEVEMENTS) do
    if db("earned")[a.id] then earned, n = earned + a.points, n + 1 end
  end
  return earned - (RainsArcadeDB.spent or 0), earned, n
end

-- ---------------------------------------------------------------- pop-up
local popup, waiting = nil, {}
local SHOW = 4.5
local function nextPopup()
  local a = table.remove(waiting, 1)
  if not a then popup:Hide(); return end
  popup.time = 0
  ns.SetIcon(popup.icon, a.icon)
  popup.head:SetText(a.head or "Achievement earned")
  popup.name:SetText(a.name)
  popup.text:SetText(a.text)
  popup:SetWidth(math.max(330, 62 + math.max(popup.name:GetStringWidth(), popup.text:GetStringWidth()) + (a.points and 80 or 14))) -- never cut the text off
  popup.worth:SetText(a.points or "")
  popup.star:SetShown(a.points ~= nil)
  popup:Show()
  ns.Sound("achieve")
end
function ns.QueuePopup(a)
  waiting[#waiting + 1] = a
  if popup and not popup:IsShown() then nextPopup() end
end
function ns.CreatePopup(win)
  popup = CreateFrame("Frame", nil, win)
  popup:SetSize(330, 60)
  popup:SetFrameLevel(win:GetFrameLevel() + 60)
  ns.Rect(popup, "BACKGROUND", 1, 0.83, 0.37):SetAllPoints()
  local fill = ns.Rect(popup, "BORDER", 0.20, 0.19, 0.115)
  fill:SetPoint("TOPLEFT", 2, -2)
  fill:SetPoint("BOTTOMRIGHT", -2, 2)
  popup.icon = ns.Icon(popup, "ARTWORK", STAR, 46)
  popup.icon:SetPoint("LEFT", 8, 0)
  popup.head = ns.Text(popup, 11)
  popup.head:SetPoint("TOPLEFT", 62, -8)
  popup.name = ns.Text(popup, 16)
  popup.name:SetPoint("TOPLEFT", 62, -21)
  popup.name:SetTextColor(1, 0.82, 0.35)
  popup.text = ns.Text(popup, 11)
  popup.text:SetPoint("TOPLEFT", 62, -42)
  local star = ns.Icon(popup, "ARTWORK", STAR, 20)
  star:SetPoint("RIGHT", -38, 0)
  popup.star = star
  popup.worth = ns.Text(popup, 16)
  popup.worth:SetPoint("LEFT", star, "RIGHT", 3, 0)
  popup.worth:SetTextColor(1, 0.82, 0.35)
  popup:SetScript("OnUpdate", function(self, dt)
    self.time = self.time + math.min(dt, 0.1)
    local t = self.time
    local k = math.min(1, t / 0.35, math.max(0, (SHOW - t) / 0.35))
    self:SetAlpha(math.max(0.01, k))
    self:ClearAllPoints()
    self:SetPoint("TOP", win, "TOP", 0, -66 + (1 - k) * 34)
    if t >= SHOW then nextPopup() end
  end)
  popup:Hide()
end

-- Looks for achievements that have just been reached.
function ns.CheckAchievements()
  local new = {}
  for _ = 1, 2 do -- twice, so the last one can complete the Completionist
    for _, a in ipairs(ns.ACHIEVEMENTS) do
      if not db("earned")[a.id] then
        local n, goal = a.get()
        if n >= goal then
          db("earned")[a.id] = true
          new[#new + 1] = a
        end
      end
    end
  end
  if #new == 0 or not popup then return end
  local last -- the last new one of Master Alchemist
  local lastCrypt
  local deepPart = false -- one of the 5 the Crystal abyss set needs
  local setPart = false -- one of the 20 achievements the Ghostfire set needs (not the Deep Crypt ones)
  for _, a in ipairs(new) do
    if a.tab == "alchemist" then last = a end
    if a.tab == "crypt" then lastCrypt = a end
    for _, id in ipairs(CRYPT_IDS) do if a.id == id then setPart = true end end
    for _, id in ipairs(DEEP_IDS) do if a.id == id then deepPart = true end end
  end
  local _, _, all = ns.Points()
  if #new > 3 then -- the first time, with progress from before achievements existed
    local points = 0
    for _, a in ipairs(new) do points = points + a.points end
    local more = all > #new -- some were earned before: these belong to a new game
    new = { { head = more and "New achievements" or "Welcome to achievements!", name = "You already earned " .. #new, text = "See them all from the game menu.", points = points, icon = STAR } }
  end
  for _, a in ipairs(new) do
    waiting[#waiting + 1] = a
    if a.tab == "alchemist" then
      local function reward(name, text, icon) waiting[#waiting + 1] = { head = "Reward unlocked", name = name, text = text .. ", find it in the shop.", icon = ALCHEMIST .. icon } end
      if a.id == "M12" then reward("Royal hall", "A new workshop", "shop_royal.blp") end
      if a.id == "M13" then reward("Golden cauldron", "A new look", "pot_gold.blp") end
      if a == last and not db("owned").robe_gold and ns.LOOKS.robe[5].got() then reward("Golden robe", "New clothes", "alchemist_gold.blp") end
    end
    if a.tab == "crypt" and a == lastCrypt and setPart and ns.LOOKS.cc_knight[7].got() then -- [7]: the set, which needs the first 20
      waiting[#waiting + 1] = { head = "Reward unlocked", name = "Ghostfire set", text = "Bone outfits for all heroes, in the shop.", icon = CRYPT .. "a_haunt.blp" }
    end
    if a.tab == "crypt" and a == lastCrypt and deepPart and ns.LOOKS.cc_knight[8].got() then -- [8]: the Crystal abyss set
      waiting[#waiting + 1] = { head = "Reward unlocked", name = "Crystal abyss set", text = "Crystal armour for all heroes, in the shop.", icon = CRYPT .. "a_deep.blp" }
    end
    if a.id == "S3" then
      waiting[#waiting + 1] = { head = "Reward unlocked", name = "Moonlit forest", text = "A new map theme, find it in the shop.", icon = SIEGE .. "r_S.tga" }
    end
  end
  if not popup:IsShown() then nextPopup() end
end

-- ---------------------------------------------------------------- pages
local function pointsText(parent, x, y)
  local t = ns.Text(parent, 14, "RIGHT")
  t:SetPoint("TOPRIGHT", x - 23, y)
  t:SetTextColor(1, 0.82, 0.35)
  local star = ns.Icon(parent, "ARTWORK", STAR, 18)
  star:SetPoint("TOPRIGHT", x, y + 2)
  return t
end
local function paint(b, on)
  if on then b.fill:SetColorTexture(0.56, 0.42, 0.11); b.edge:SetColorTexture(1, 0.83, 0.37)
  else b.fill:SetColorTexture(0.17, 0.14, 0.11); b.edge:SetColorTexture(0.45, 0.36, 0.18) end
end
ns.Gild = paint

local ROWS, ROW = 7, 71 -- rows of cards that fit on the page, and the height of one
ns.RegisterPage({
  id = "achievements", name = "Achievements",
  Create = function(self, f)
    self.tab, self.tabs, self.cards, self.first = "siege", {}, {}, 0
    local x = 4
    for _, t in ipairs({ { "siege", "Elemental Siege", 140 }, { "digger", "Goblin Digger", 128 }, { "alchemist", "Master Alchemist", 146 }, { "crypt", "Crypt Cards", 118 }, { "arcade", "Arcade", 80 } }) do
      local b = ns.Button(f, t[3], 28, "", function() self.tab, self.first = t[1], 0; self:Show() end)
      b:SetPoint("TOPLEFT", x, -4)
      b.title = t[2]
      self.tabs[t[1]] = b
      x = x + t[3] + 6
    end
    local shop = ns.Button(f, 70, 28, "Shop", function() ns.OpenPage("shop") end)
    shop:SetPoint("TOPRIGHT", -4, -4)
    paint(shop, true)
    self.points = pointsText(f, -84, -10)
    for i = 1, ROWS * 2 do
      local c = CreateFrame("Frame", nil, f)
      c:SetSize(384, 66)
      c:SetPoint("TOPLEFT", 4 + (i - 1) % 2 * 388, -40 - math.floor((i - 1) / 2) * ROW)
      c.edge = ns.Rect(c, "BACKGROUND", 0.27, 0.22, 0.14)
      c.edge:SetAllPoints()
      c.fill = ns.Rect(c, "BORDER", 0.13, 0.105, 0.08)
      c.fill:SetPoint("TOPLEFT", 1, -1)
      c.fill:SetPoint("BOTTOMRIGHT", -1, 1)
      c.icon = ns.Icon(c, "ARTWORK", STAR, 42)
      c.icon:SetPoint("LEFT", 9, 0)
      c.name = ns.Text(c, 14)
      c.name:SetPoint("TOPLEFT", 61, -10)
      c.text = ns.Text(c, 11)
      c.text:SetPoint("TOPLEFT", 61, -29)
      c.back = ns.Rect(c, "ARTWORK", 0.05, 0.04, 0.035)
      c.back:SetPoint("TOPLEFT", 61, -48)
      c.back:SetSize(190, 7)
      c.bar = ns.Rect(c, "OVERLAY", 0.85, 0.65, 0.22)
      c.bar:SetPoint("TOPLEFT", 61, -48)
      c.count = ns.Text(c, 11)
      c.count:SetPoint("TOPLEFT", 258, -45)
      c.worth = ns.Text(c, 14, "CENTER")
      c.worth:SetPoint("CENTER", c, "RIGHT", -30, 8)
      c.note = ns.Text(c, 11, "CENTER")
      c.note:SetPoint("CENTER", c, "RIGHT", -30, -9)
      self.cards[i] = c
    end
    -- more than fit: the mouse wheel or the bar on the right scrolls
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, way) self:Scroll(self.first - way) end)
    local track = CreateFrame("Frame", nil, f)
    track:SetSize(10, ROWS * ROW - 5)
    track:SetPoint("TOPLEFT", 781, -40)
    track:EnableMouse(true)
    ns.Rect(track, "BACKGROUND", 0.06, 0.05, 0.04):SetAllPoints()
    track.thumb = ns.Rect(track, "ARTWORK", 0.56, 0.42, 0.11)
    local function drag()
      local _, y = GetCursorPosition()
      local part = (track:GetTop() - y / track:GetEffectiveScale()) / (ROWS * ROW - 5)
      self:Scroll(math.floor(part * self.rows - ROWS / 2 + 0.5))
    end
    track:SetScript("OnMouseDown", function()
      drag()
      track:SetScript("OnUpdate", function()
        if IsMouseButtonDown("LeftButton") then drag() else track:SetScript("OnUpdate", nil) end
      end)
    end)
    self.track = track
    self.total = ns.Text(f, 12)
    self.total:SetPoint("BOTTOMLEFT", 6, 8)
    self.total:SetTextColor(0.79, 0.74, 0.62)
  end,
  Scroll = function(self, to) -- to: the number of rows above the page
    to = math.max(0, math.min(self.rows - ROWS, to))
    if to ~= self.first then self.first = to; self:Show() end
  end,
  Show = function(self)
    local free, earned, n = ns.Points()
    self.points:SetText(free)
    self.total:SetText(("%d of %d achievements, %d points earned in total, %d left to spend in the shop"):format(n, #ns.ACHIEVEMENTS, earned, free))
    for id, b in pairs(self.tabs) do
      local have, all = 0, 0
      for _, a in ipairs(ns.ACHIEVEMENTS) do
        if a.tab == id then all = all + 1; if db("earned")[a.id] then have = have + 1 end end
      end
      b.label:SetText(("%s %d/%d"):format(b.title, have, all))
      paint(b, id == self.tab)
      if id == self.tab then self.rows = math.ceil(all / 2) end
    end
    self.first = math.max(0, math.min(self.rows - ROWS, self.first))
    self.track:SetShown(self.rows > ROWS)
    local long = ROWS * ROW - 5
    self.track.thumb:ClearAllPoints()
    self.track.thumb:SetPoint("TOPLEFT", 1, -long * self.first / math.max(self.rows, ROWS))
    self.track.thumb:SetSize(8, long * ROWS / math.max(self.rows, ROWS))
    local i = -self.first * 2
    for _, a in ipairs(ns.ACHIEVEMENTS) do
      if a.tab == self.tab then
        i = i + 1
      end
      local c = a.tab == self.tab and self.cards[i]
      if c then
        local done = db("earned")[a.id] and true or false
        local hidden = a.secret and not done
        local value, goal = a.get()
        ns.SetIcon(c.icon, hidden and SHARED .. "secret.tga" or a.icon)
        c.icon:SetAlpha((done or hidden) and 1 or 0.45)
        c.name:SetText(hidden and "???" or a.name)
        c.text:SetText(hidden and "A secret. Keep playing to find it." or a.text)
        if done then
          c.name:SetTextColor(1, 0.82, 0.35); c.worth:SetTextColor(1, 0.82, 0.35)
          c.edge:SetColorTexture(0.78, 0.60, 0.21); c.fill:SetColorTexture(0.20, 0.19, 0.115)
        else
          c.name:SetTextColor(0.93, 0.89, 0.78); c.worth:SetTextColor(0.79, 0.74, 0.62)
          c.edge:SetColorTexture(0.27, 0.22, 0.14); c.fill:SetColorTexture(0.13, 0.105, 0.08)
        end
        c.worth:SetText(a.points)
        c.note:SetText(done and "|cffa9dba0Earned|r" or "|cffc9bd9fpoints|r")
        local bar = a.bar and not done and not hidden or false
        c.back:SetShown(bar); c.bar:SetShown(bar); c.count:SetShown(bar)
        if bar then
          c.bar:SetSize(math.max(1, 190 * math.min(1, value / goal)), 7)
          c.count:SetText(ns.Comma(math.min(value, goal)) .. " / " .. ns.Comma(goal))
        end
        c:Show()
      end
    end
    for k = math.max(1, i + 1), #self.cards do self.cards[k]:Hide() end
  end,
})

-- Each tab of the shop: rows of cards. h is the height of a picture.
local SHOP = {
  siege = { { slot = "siege", title = "Map themes, for every road", columns = 3, w = 260, h = 172 } },
  digger = { { slot = "drill", title = "Drills", columns = 4, w = 194, h = 124 },
             { slot = "mine", title = "Mines", columns = 4, w = 194, h = 124 } },
  workshop = { top = -80, { slot = "room", columns = 3, w = 260, h = 178 } },
  clothes = { top = -78, { slot = "pot", title = "Cauldrons", columns = 4, w = 194, h = 84, size = { 108, 87 } },
              { slot = "robe", title = "Robes", columns = 5, w = 154, h = 106, size = { 82, 102 } } },
}
local PARTS = { workshop = "alchemist", clothes = "alchemist" } -- these belong to one tab
local SUBTABS = { alchemist = { { "workshop", "Workshops" }, { "clothes", "Cauldrons and robes" } }, crypt = {} }
for _, hero in ipairs({ "knight", "rogue", "mage", "berserker" }) do
  SHOP["cc_" .. hero] = { top = -78, { slot = "cc_" .. hero, columns = 4, w = 194, h = 176, crypt = true } }
  PARTS["cc_" .. hero] = "crypt"
  table.insert(SUBTABS.crypt, { "cc_" .. hero, ns.CRYPT_WEAPONS[hero].title })
end
ns.RegisterPage({
  id = "shop", name = "Point shop",
  Create = function(self, f)
    self.tab, self.tabs, self.cards, self.titles = "siege", {}, {}, {}
    local x = 4
    for _, t in ipairs({ { "siege", "Elemental Siege" }, { "digger", "Goblin Digger" }, { "alchemist", "Master Alchemist" }, { "crypt", "Crypt Cards" } }) do
      local b = ns.Button(f, 120, 28, t[2], function() self.tab = SUBTABS[t[1]] and SUBTABS[t[1]][1][1] or t[1]; self:Show() end)
      b:SetPoint("TOPLEFT", x, -4)
      self.tabs[t[1]] = b
      x = x + 126
    end
    local list = ns.Button(f, 106, 28, "Achievements", function() ns.OpenPage("achievements") end)
    list:SetPoint("TOPRIGHT", -4, -4)
    self.points = pointsText(f, -120, -10)
    local intro = ns.Text(f, 12)
    intro:SetPoint("BOTTOMLEFT", 6, 8)
    intro:SetText("Looks only. Nothing here makes the games easier.")
    intro:SetTextColor(0.79, 0.74, 0.62)
    self.parts = {}
    for _, list in pairs(SUBTABS) do
      for i, t in ipairs(list) do
        local b = ns.Button(f, 160, 24, t[2], function() self.tab = t[1]; self:Show() end)
        b:SetPoint("TOPLEFT", 4 + (i - 1) * 166, -44)
        self.parts[t[1]] = b
      end
    end
    for tab, rows in pairs(SHOP) do
      local y = rows.top or -44
      for _, row in ipairs(rows) do
        local title = ns.Text(f, 13)
        title:SetPoint("TOPLEFT", 6, y)
        title:SetText(row.title or "")
        title:SetTextColor(1, 0.82, 0.35)
        title.tab = tab
        self.titles[#self.titles + 1] = title
        if row.title then y = y - 20 end
        for i, look in ipairs(ns.LOOKS[row.slot]) do
          local c = CreateFrame("Frame", nil, f)
          c:SetSize(row.w, row.h + 42)
          c:SetPoint("TOPLEFT", 4 + (i - 1) % row.columns * (row.w + 4), y - math.floor((i - 1) / row.columns) * (row.h + 48))
          c.edge = ns.Rect(c, "BACKGROUND", 0.45, 0.36, 0.18)
          c.edge:SetAllPoints()
          local fill = ns.Rect(c, "BORDER", 0.13, 0.105, 0.08)
          fill:SetPoint("TOPLEFT", 1, -1)
          fill:SetPoint("BOTTOMRIGHT", -1, 1)
          c.picture = c:CreateTexture(nil, "ARTWORK")
          if row.size then
            c.picture:SetSize(row.size[1], row.size[2])
            c.picture:SetPoint("CENTER", c, "TOP", 0, -row.h / 2 - 1)
          elseif row.crypt then -- the hero with the weapon, at the size of the picture
            local a = ns.CryptArt[look.file]
            local high = row.h - 6
            c.picture:SetSize(high * a[3] / a[4], high)
            -- the hero stands at x 150 (160 with the Ghostfire and crystal weapons) in the picture, not in its middle: centre the hero
            local ox = look.weapon and ((look.weapon == "gf" or look.weapon == "cry") and 160 or 150) or a[3] / 2
            c.picture:SetPoint("TOP", (a[3] / 2 - ox) * high / a[4], -3)
            c.coords = { 0, a[1], 0, a[2] }
          elseif row.slot == "drill" then
            c.picture:SetSize(132, 132)
            c.picture:SetPoint("TOP", 0, 3)
          else
            c.picture:SetSize(row.w - 2, row.h)
            c.picture:SetPoint("TOP", 0, -1)
          end
          c.name = ns.Text(c, 12)
          c.name:SetText(look.name)
          c.text = ns.Text(c, 11)
          c.text:SetPoint("BOTTOMLEFT", 8, 7)
          c.text:SetWidth(row.w - 16)
          c.text:SetTextColor(0.79, 0.74, 0.62)
          c.button = ns.Button(c, 58, 28, "", function() self:Click(row.slot, look) end)
          c.button:SetPoint("BOTTOMRIGHT", -6, 6)
          c.star = ns.Icon(c.button, "OVERLAY", STAR, 14)
          c.star:SetPoint("LEFT", 8, 0)
          c.state = ns.Text(c, 11, "RIGHT")
          c.state:SetPoint("BOTTOMRIGHT", -8, 14)
          if row.crypt and ns.CryptPreview then -- see the look move, with its effects, before you buy it
            local hero = row.slot:sub(4)
            c.preview = ns.Button(c, 66, 20, "Preview", function() ns.CryptPreview(f, look, hero) end)
            c.preview:SetPoint("TOPRIGHT", -4, -4)
          end
          c.slot, c.look, c.tab = row.slot, look, tab
          self.cards[#self.cards + 1] = c
        end
        y = y - math.ceil(#ns.LOOKS[row.slot] / row.columns) * (row.h + 48) - 10
      end
    end
  end,
  Click = function(self, slot, look)
    if not owns(look) then
      if look.reward or ns.Points() < look.price then return end
      RainsArcadeDB.spent = (RainsArcadeDB.spent or 0) + look.price
      db("owned")[look.id] = true
    end
    ns.UseLook(slot, look.id)
    ns.CheckAchievements()
    self:Show()
  end,
  Show = function(self)
    local free = ns.Points()
    self.points:SetText(free .. " points to spend")
    for id, b in pairs(self.tabs) do paint(b, id == (PARTS[self.tab] or self.tab)) end
    for id, b in pairs(self.parts) do b:SetShown(PARTS[id] == PARTS[self.tab]); paint(b, id == self.tab) end
    for _, t in ipairs(self.titles) do t:SetShown(t.tab == self.tab) end
    for _, c in ipairs(self.cards) do
      c:SetShown(c.tab == self.tab)
      local look, mine = c.look, owns(c.look)
      local used = ns.Look(c.slot) == look
      local art, season = ns.LookArt(look)
      c.picture:SetTexture(art)
      if c.slot == "siege" then c.picture:SetTexCoord(0, 1, 0, 0.667) end
      if c.coords then c.picture:SetTexCoord(unpack(c.coords)) end
      local goal = look.reward and not mine -- what you have to do for it, on two lines if it is long
      local goalText = type(look.reward) == "function" and look.reward() or look.reward
      c.text:SetText(goal and goalText or season and SEASON_TEXT[season] or look.text)
      if goal then c.text:SetTextColor(1, 0.82, 0.35) else c.text:SetTextColor(0.79, 0.74, 0.62) end
      c.name:ClearAllPoints()
      c.name:SetPoint("BOTTOMLEFT", 8, goal and 10 + c.text:GetStringHeight() or 22)
      c.button:SetShown(not used and (mine or not look.reward))
      c.star:SetShown(not mine)
      c.button.label:ClearAllPoints()
      c.button.label:SetPoint("CENTER", mine and 0 or 8, 0)
      c.button.label:SetText(mine and "Use" or tostring(look.price))
      local ok = mine or (look.price or 0) <= free
      c.button:SetOn(ok); paint(c.button, ok and not mine)
      c.state:SetText(used and "|cffa9dba0In use|r" or "")
      if used then c.edge:SetColorTexture(0.37, 0.68, 0.43) else c.edge:SetColorTexture(0.45, 0.36, 0.18) end
    end
  end,
})
