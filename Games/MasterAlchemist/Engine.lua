-- Master Alchemist: the rules. No drawing here, and the state is plain data, so it can be saved as it is.
local _, ns = ...
local A = {}
ns.Alchemist = A

A.SAVE_VERSION = 1
-- rank: how many exams you need before this helper works for you.
A.HELPERS = {
  { id = "goblin", name = "Goblin stirrer", short = "Goblins", text = "Stirs the cauldron for you.", cost = 15, gps = 0.5,
    ups = { "Bigger spoons", "Goblin coffee", "Union breaks", "Golden spoons", "Goblin choir" } },
  { id = "herb", name = "Herb garden", short = "Herbs", text = "Fresh herbs, better potions.", cost = 150, gps = 3,
    ups = { "Rain barrels", "Glowing soil", "Friendly bees", "Moon seeds", "Talking trees" } },
  { id = "imp", name = "Imp", short = "Imps", text = "Flies in the rare ingredients.", cost = 1800, gps = 16,
    ups = { "Stronger wings", "Imp snacks", "Tiny backpacks", "Wing polish", "Imp academy" } },
  { id = "bottle", name = "Bottling machine", short = "Bottles", text = "Fills bottles without a break.", cost = 16e3, gps = 90,
    ups = { "Oiled wheels", "Faster belt", "Self-closing corks", "Crystal bottles", "Endless belt" } },
  { id = "cauldron", name = "Extra cauldron", short = "Cauldrons", text = "Brews next to the big one.", cost = 13e4, gps = 480,
    ups = { "Thicker iron", "Hotter coals", "Dragon fire", "Star iron", "Bottomless pot" } },
  { id = "still", name = "Copper still", short = "Stills", text = "Makes every drop stronger.", cost = 12e5, gps = 2600,
    ups = { "Wider pipes", "Clean copper", "Double boiler", "Frost coil", "Golden still" } },
  { id = "golem", name = "Flask golem", short = "Golems", text = "Works day and night.", cost = 3e7, gps = 19e3, rank = 1,
    ups = { "Softer corks", "Stone gloves", "Second brain", "Rune heart", "Golem friends" } },
  { id = "cat", name = "Black cat", short = "Cats", text = "Brings luck, if she feels like it.", cost = 5e8, gps = 16e4, rank = 1,
    ups = { "Softer cushion", "Fresh fish", "Second cushion", "Ninth life", "The whole sofa" } },
  { id = "portal", name = "Potion portal", short = "Portals", text = "Sells to other worlds.", cost = 6e9, gps = 9e5, rank = 2,
    ups = { "Signpost", "Wider portal", "Stable magic", "Market day", "Every world at once" } },
  { id = "phoenix", name = "Phoenix", short = "Phoenix", text = "Keeps every fire burning.", cost = 15e10, gps = 11e6, rank = 2,
    ups = { "Warm nest", "Ash bath", "Brighter feathers", "Sun feathers", "Endless flame" } },
  { id = "dragon", name = "Tiny dragon", short = "Dragons", text = "Guards the gold and finds more.", cost = 5e12, gps = 18e7, rank = 3,
    ups = { "Shiny spoon", "Bigger pile", "Fire lessons", "Golden scales", "Grown-up roar" } },
  { id = "treant", name = "Ancient treant", short = "Treants", text = "Grows herbs nobody remembers.", cost = 15e13, gps = 28e8, rank = 3,
    ups = { "Rain water", "Deeper roots", "Singing birds", "Moonlight", "First seed" } },
  { id = "hourglass", name = "Time hourglass", short = "Hourglass", text = "Brews tomorrow's potions today.", cost = 6e15, gps = 6e10, rank = 4,
    ups = { "Finer sand", "Golden sand", "Slow Mondays", "Star sand", "Eternity" } },
}
A.GROW = 1.15
-- Owning this many of a helper unlocks its next upgrade: it costs UP_COST times the first
-- helper and makes all of them UP_TIMES stronger.
A.UP_AT, A.UP_COST, A.UP_TIMES = { 10, 25, 50, 100, 150 }, { 12, 100, 2500, 1e5, 5e7 }, { 2, 3, 4, 5, 6 }
A.SPOONS = { { 100, "Wooden spoon" }, { 4e3, "Iron spoon" }, { 2e5, "Silver spoon" }, { 2e7, "Rune spoon" },
  { 4e9, "Dragonbone spoon" }, { 2e12, "Spoon of legends" } }
A.HOLD_COST, A.HOLD_EVERY = 5e4, 0.25 -- Steady hand: bought once, kept for good
-- Potions come by themselves once this much gold was earned since the last exam.
A.POTIONS = {
  { 0, "Healing Potion", 0.25, 0.75, 0.29 }, { 500, "Swiftness Potion", 0.23, 0.48, 0.94 },
  { 8e3, "Mana Potion", 0.16, 0.78, 0.69 }, { 2e5, "Potion of Rage", 0.88, 0.19, 0.23 },
  { 6e6, "Invisibility Potion", 0.72, 0.79, 0.87 }, { 3e8, "Elixir of Giants", 0.94, 0.44, 0.11 },
  { 4e10, "Dreamless Sleep", 0.63, 0.29, 0.88 }, { 1e13, "Liquid Luck Flask", 0.94, 0.69, 0.13 },
}
A.RANKS = { [0] = "Apprentice", "Journeyman", "Expert", "Artisan", "Master" }
A.EXAMS = { [0] = 2e7, 1e10, 2e13, 8e16 }
A.LEGEND, A.RANK_TIMES = 6e20, 3
A.AWAY_PART, A.AWAY_MAX = 0.5, 20 * 60 -- with the window closed: half speed, for this many seconds
A.BOIL_STAY, A.BOIL_WORTH = 14, 45
-- Three branches, each learned from the top down: id, name, points, text.
A.SKILLS = {
  { name = "Goblins", { "loyal", "Loyal goblins", 1, "You start every round with 10 goblins." },
    { "team", "Team spirit", 1, "All helpers earn 40% more." },
    { "haggle", "Haggling", 2, "All helpers cost 15% less." },
    { "boss", "Head goblin", 2, "Every goblin you own makes all helpers 0.5% stronger." } },
  { name = "Stirring", { "arms", "Strong arms", 1, "Stirring gives 3x as much." },
    { "keep", "Own spoons", 1, "Get your last spoons back, and keep them from now on." },
    { "often", "Wild brew", 2, "The cauldron boils over twice as often." },
    { "splash", "Big splash", 2, "Boiling over gives 3x as much." } },
  { name = "Alchemy", { "sale", "Bulk buyer", 1, "All upgrades cost half." },
    { "night", "Night shift", 1, "While you are away, the chest holds twice as much." },
    { "recipe", "Old recipes", 2, "Every new potion adds 60% instead of 25%." },
    { "short", "Exam tricks", 2, "Exams need 30% less gold." } },
}
local BY_ID = {}
for i, h in ipairs(A.HELPERS) do h.index, BY_ID[h.id] = i, h end
A.Helper = BY_ID

function A.New()
  return {
    v = A.SAVE_VERSION, gold = 0, run = 0, total = 0, own = {}, ups = {}, spoons = 0, oldSpoons = 0, hold = false,
    rank = 0, points = 0, skills = {}, clicks = 0, held = 0, played = 0, boils = 0, won = false, boil = 90,
    paid = false, -- the skill points for the legendary potion
    calm = 0, -- seconds with the window open since the last stir
  }
end
function A.Load(s)
  if type(s) ~= "table" or s.v ~= A.SAVE_VERSION then return nil end
  for k, v in pairs(A.New()) do if s[k] == nil then s[k] = v end end
  A.Reward(s) -- for who brewed the legendary potion before it gave points
  return s
end

-- The legendary potion gives as many skill points as the best exam, but never more than
-- there is left to learn. Without it you could run out of points halfway down every branch.
A.LEGEND_POINTS = 4
function A.Reward(s)
  if not s.won or s.paid then return end
  local left = -s.points
  for _, list in ipairs(A.SKILLS) do
    for _, skill in ipairs(list) do if not s.skills[skill[1]] then left = left + skill[3] end end
  end
  s.paid, s.points = true, s.points + math.max(0, math.min(A.LEGEND_POINTS, left))
end

function A.Own(s, id) return s.own[id] or 0 end
function A.Has(s, skill) return s.skills[skill] or false end
function A.Potion(s)
  local n = 1
  for i, p in ipairs(A.POTIONS) do if s.run >= p[1] then n = i end end
  return n
end
local function times(s) return A.RANK_TIMES ^ s.rank * (1 + (A.Potion(s) - 1) * (s.skills.recipe and 0.6 or 0.25)) end
-- What one of this helper earns in a second.
local function each(s, h, all)
  local n = h.gps * all
  for i = 1, s.ups[h.id] or 0 do n = n * A.UP_TIMES[i] end
  return n
end
local function forAll(s)
  return times(s) * (s.skills.team and 1.4 or 1) * (s.skills.boss and 1 + A.Own(s, "goblin") * 0.005 or 1)
end
function A.Each(s, h) return each(s, h, forAll(s)) end
function A.PerSecond(s)
  local sum, all = 0, forAll(s)
  for _, h in ipairs(A.HELPERS) do
    local n = s.own[h.id]
    if n then sum = sum + n * each(s, h, all) end
  end
  return sum
end
function A.PerStir(s)
  return (2 ^ s.spoons * times(s) + A.PerSecond(s) * 0.03 * s.spoons) * (s.skills.arms and 3 or 1)
end

local function base(s, h) return h.cost * (s.skills.haggle and 0.85 or 1) * A.GROW ^ A.Own(s, h.id) end
function A.Price(s, h, n) return math.ceil(base(s, h) * (A.GROW ^ (n or 1) - 1) / (A.GROW - 1)) end
-- How many you can pay for now.
function A.Most(s, h)
  return math.max(0, math.floor(math.log(s.gold * (A.GROW - 1) / base(s, h) + 1) / math.log(A.GROW) + 1e-9))
end
function A.Locked(s, h) return (h.rank or 0) > s.rank end
function A.Earn(s, n) s.gold, s.run, s.total = s.gold + n, s.run + n, s.total + n end
function A.Buy(s, h, n)
  local price = A.Price(s, h, n)
  if A.Locked(s, h) or n < 1 or s.gold < price then return false end
  s.gold = s.gold - price
  s.own[h.id] = A.Own(s, h.id) + n
  return true
end

-- Every upgrade that is for sale, the cheapest first:
-- { cost, name, text, label, helper or spoon or hold }
function A.Upgrades(s)
  local list, part = {}, s.skills.sale and 0.5 or 1
  if not s.hold and s.run >= A.HOLD_COST * 0.3 then
    list[1] = { hold = true, cost = A.HOLD_COST * part, name = "Steady hand", label = "Hold to stir",
      text = "Hold the mouse button on the cauldron to keep stirring, 4 times a second. You keep this forever." }
  end
  local spoon = A.SPOONS[s.spoons + 1]
  if spoon and s.run >= spoon[1] * 0.4 then
    list[#list + 1] = { spoon = true, cost = spoon[1] * part, name = spoon[2], label = "Stir x2",
      text = "Stirring gives twice as much" .. (s.spoons == 0 and ", and more as your workshop grows." or ".") }
  end
  for _, h in ipairs(A.HELPERS) do
    local k = (s.ups[h.id] or 0) + 1
    if A.UP_AT[k] and A.Own(s, h.id) >= A.UP_AT[k] then
      list[#list + 1] = { helper = h, cost = h.cost * A.UP_COST[k] * part, name = h.ups[k],
        label = h.short .. " x" .. A.UP_TIMES[k],
        text = h.name .. " x" .. A.UP_TIMES[k] .. ", for every one you have and will buy." }
    end
  end
  table.sort(list, function(a, b) if a.cost ~= b.cost then return a.cost < b.cost end return a.name < b.name end)
  return list
end
function A.Upgrade(s, u)
  if s.gold < u.cost then return false end
  s.gold = s.gold - u.cost
  if u.hold then s.hold = true
  elseif u.spoon then s.spoons = s.spoons + 1
  else s.ups[u.helper.id] = (s.ups[u.helper.id] or 0) + 1 end
  return true
end

-- The skill tree.
function A.CanLearn(s, branch, i)
  local list = A.SKILLS[branch]
  return not s.skills[list[i][1]] and (i == 1 or s.skills[list[i - 1][1]] or false) and s.points >= list[i][3]
end
function A.Learn(s, branch, i)
  if not A.CanLearn(s, branch, i) then return false end
  local id, _, points = unpack(A.SKILLS[branch][i])
  s.points = s.points - points
  s.skills[id] = true
  if id == "loyal" then s.own.goblin = A.Own(s, "goblin") + 10 end
  if id == "keep" then s.spoons = math.max(s.spoons, s.oldSpoons) end
  return true
end

-- The exam: the workshop blows up, everything earns more and you get skill points.
function A.Goal(s)
  local exam = A.EXAMS[s.rank]
  return exam and exam * (s.skills.short and 0.7 or 1) or A.LEGEND
end
function A.CanExam(s) return A.EXAMS[s.rank] ~= nil and s.run >= A.Goal(s) end
-- 2 points, 1 more for staying until 5 times the goal, 1 more for 25 times.
function A.Prize(s)
  local goal = A.Goal(s)
  return 2 + (s.run >= goal * 5 and 1 or 0) + (s.run >= goal * 25 and 1 or 0)
end
function A.Exam(s)
  if not A.CanExam(s) then return false end
  s.points = s.points + A.Prize(s)
  s.rank = s.rank + 1
  s.oldSpoons = s.spoons
  if not s.skills.keep then s.spoons = 0 end
  s.gold, s.run, s.boil = 0, 0, 90
  s.own, s.ups = {}, {}
  if s.skills.loyal then s.own.goblin = 10 end
  return true
end

-- Boiling over: now and then, for a few seconds. A click in time pays A.BoilWorth.
function A.BoilWait(s) return (75 + math.random() * 75) / (s.skills.often and 2 or 1) end
function A.BoilWorth(s)
  return math.max(15 * A.PerStir(s), A.PerSecond(s) * A.BOIL_WORTH) * (s.skills.splash and 3 or 1)
end

-- What the helpers earned while the window was closed: gold, and whether the chest was full.
function A.AwayMax(s) return A.AWAY_MAX * (s.skills.night and 2 or 1) end
function A.Away(s, seconds)
  local gold = A.PerSecond(s) * math.min(seconds, A.AwayMax(s)) * A.AWAY_PART
  A.Earn(s, gold)
  return gold, seconds >= A.AwayMax(s)
end

-- Time goes by. Returns true in the moment the legendary potion is done.
function A.Tick(s, dt)
  s.played = s.played + dt
  A.Earn(s, A.PerSecond(s) * dt)
  if not s.won and not A.EXAMS[s.rank] and s.run >= A.LEGEND then
    s.won = true
    A.Reward(s)
    return true
  end
end
