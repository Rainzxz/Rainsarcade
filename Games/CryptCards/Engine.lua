-- Crypt Cards: the rules. No drawing here, so it can be tested on its own.
-- The UI tells the engine what the player does and listens to its events (sounds, numbers, messages).
local _, ns = ...
local C = {}
ns.Crypt = C

C.ROOMS = 12
local function pick(t) return t[math.random(#t)] end
local function R(a, b) return math.random(a, b) end
local function shuffle(t)
  for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end
  return t
end
local function copy(c) return { id = c.id, up = c.up, uid = c.uid, tmp = c.tmp } end
local function clone(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
local function find(t, v) for i, x in ipairs(t) do if x == v then return i end end end
C.pick, C.shuffle = pick, shuffle

-- ---------------------------------------------------------------- the cards
-- kind: red attacks, blue blocks, green helps. t: "one" needs a target, "all" hits everyone.
-- n / u: the number on the card, normal and sharpened. once: gone for the rest of the fight.
C.CARDS = {
  slash = { name = "Slash", cost = 1, kind = "red", art = "slash", r = "start", t = "one", n = 6, u = 9, text = "Deal %d damage." },
  guard = { name = "Guard", cost = 1, kind = "blue", art = "shield", r = "start", n = 5, u = 8, text = "Gain %d block." },
  lucky = { name = "Lucky find", cost = 0, kind = "green", art = "lantern", r = "start", n = 2, u = 3, text = "Draw %d cards." },
  heavy = { name = "Heavy blow", cost = 2, kind = "red", art = "n_heavy", r = "common", t = "one", n = 14, u = 20, text = "Deal %d damage." },
  knives = { name = "Three knives", cost = 1, kind = "red", art = "knives", r = "common", t = "one", n = 4, u = 5, text = "Deal %d damage three times." },
  bash = { name = "Shield bash", cost = 1, kind = "red", art = "n_bash", r = "common", t = "one", n = 3, u = 6, text = "Deal %d damage, plus your block%s. Then lose all your block." },
  brace = { name = "Brace", cost = 1, kind = "blue", art = "n_brace", r = "common", n = 8, u = 11, text = "Gain %d block." },
  step = { name = "Quick step", cost = 0, kind = "blue", art = "n_step", r = "common", n = 3, u = 5, text = "Gain %d block. Draw 1 card." },
  bandage = { name = "Bandage", cost = 1, kind = "green", art = "n_bandage", r = "common", once = true, n = 5, u = 8, text = "Heal %d. Once per fight." },
  fireball = { name = "Fireball", cost = 2, kind = "red", art = "n_fireball", r = "uncommon", t = "all", n = 12, u = 16, text = "Deal %d damage to everyone." },
  bomb = { name = "Bomb", cost = 1, kind = "red", art = "bomb", r = "uncommon", t = "all", once = true, n = 10, u = 14, text = "Deal %d damage to everyone. Once per fight." },
  wall = { name = "Iron wall", cost = 2, kind = "blue", art = "wall", r = "uncommon", n = 15, u = 20, text = "Gain %d block." },
  trap = { name = "Spike trap", cost = 1, kind = "blue", art = "n_trap", r = "uncommon", n = 6, u = 8, text = "Gain %d block. Monsters that hit you this turn take 4 damage." },
  lash = { name = "Chain lash", cost = 1, kind = "red", art = "chain", r = "uncommon", t = "one", n = 5, u = 7, text = "Deal %d damage, +4 for each card in your chain." },
  wind = { name = "Second wind", cost = 1, kind = "green", art = "n_wind", r = "uncommon", once = true, n = 2, u = 3, text = "Gain %d mana. Once per fight." },
  potion = { name = "Healing potion", cost = 1, kind = "green", art = "heal", r = "uncommon", once = true, n = 10, u = 14, text = "Heal %d. Once per fight." },
  smoke = { name = "Smoke lantern", cost = 1, kind = "green", art = "n_smoke", r = "uncommon", n = 2, u = 3, text = "Monsters deal 25%% less for %d turns." },
  whirl = { name = "Whirlwind", cost = 2, kind = "red", art = "whirl", r = "rare", t = "all", n = 7, u = 10, text = "Deal %d damage to everyone, twice." },
  fortress = { name = "Fortress", cost = 2, kind = "blue", art = "n_fortress", r = "rare", once = true, n = 6, u = 10, text = "Gain %d block, then double your block. Once per fight." },
  golden = { name = "Golden luck", cost = 0, kind = "green", art = "n_golden", r = "rare", once = true, n = 3, u = 4, text = "Draw %d cards and gain 1 mana. Once per fight." },
  execute = { name = "Execute", cost = 2, kind = "red", art = "n_execute", r = "rare", t = "one", n = 18, u = 24, text = "Deal %d damage, double if the monster is below half health." },
  -- bleed: lose that much health at the start of its turn, then 1 less. burn: hurts at the end of your turn, then halves.
  -- rage: every hit deals 1 more per rage; you lose 1 rage at the start of each of your turns. x: the card's second number.
  dagger = { name = "Rusty dagger", cost = 1, kind = "red", art = "n_dagger", r = "common", t = "one", n = 4, u = 5, x = { 3, 4 }, text = "Deal %d damage and give %d bleed." },
  wound = { name = "Open wound", cost = 1, kind = "red", art = "n_wound", r = "uncommon", t = "one", n = 3, u = 5, text = "Deal %d damage, then double the monster's bleed." },
  bloodlet = { name = "Bloodletting", cost = 2, kind = "red", art = "n_bloodlet", r = "rare", t = "all", n = 5, u = 7, text = "Give every monster %d bleed." },
  warcry = { name = "War cry", cost = 1, kind = "green", art = "n_warcry", r = "uncommon", n = 3, u = 4, text = "Gain %d rage." },
  frenzy = { name = "Frenzy", cost = 1, kind = "red", art = "n_frenzy", r = "common", t = "one", n = 6, u = 8, text = "Deal %d damage. Gain 1 rage." },
  bloodlust = { name = "Bloodlust", cost = 1, kind = "green", art = "n_bloodlust", r = "rare", once = true, n = 5, u = 6, text = "Lose 6 health. Gain %d rage. Once per fight." },
  ignite = { name = "Ignite", cost = 1, kind = "red", art = "n_ignite", r = "common", t = "one", n = 3, u = 3, x = { 5, 7 }, text = "Deal %d damage and give %d burn." },
  firestorm = { name = "Firestorm", cost = 2, kind = "red", art = "n_firestorm", r = "uncommon", t = "all", n = 6, u = 9, text = "Give every monster %d burn." },
  fan = { name = "Fan the flames", cost = 1, kind = "green", art = "n_fan", r = "rare", n = 0, u = 0, text = "Double the burn on every monster." },
  omen = { name = "Bad omen", cost = -1, kind = "curse", art = "curse", r = "curse", n = 2, u = 2, text = "Burn it for 1 mana. Lose 2 health if it's in your hand when your turn ends." },
}
C.ORDER = { "slash", "guard", "lucky", "heavy", "knives", "bash", "brace", "step", "bandage", "fireball", "bomb", "wall", "trap", "lash",
  "wind", "potion", "smoke", "whirl", "fortress", "golden", "execute", "dagger", "wound", "bloodlet", "warcry", "frenzy", "bloodlust",
  "ignite", "firestorm", "fan", "omen" }

C.HEROES = {
  knight = { name = "Goblin knight", hp = 60, deck = { { "slash", 5 }, { "guard", 4 }, { "lucky", 1 } }, skill = "Starts every fight with 6 block." },
  rogue = { name = "Shadow rogue", hp = 50, deck = { { "slash", 4 }, { "guard", 3 }, { "knives", 2 }, { "lucky", 1 } }, skill = "Can use blood mana twice every turn." },
  mage = { name = "Goblin mage", hp = 48, deck = { { "slash", 3 }, { "guard", 4 }, { "fireball", 1 }, { "lucky", 2 } }, skill = "1 more mana on the first turn of every fight." },
  berserker = { name = "Berserker", hp = 66, deck = { { "slash", 5 }, { "guard", 3 }, { "heavy", 1 }, { "lucky", 1 } }, skill = "Red chains start one card sooner." },
}
C.HERO_ORDER = { "knight", "rogue", "mage", "berserker" }

C.CHARMS = {
  coin = { name = "Lucky coin", icon = "i_coin", text = "You find 50% more gold." },
  candle = { name = "Mana pot", icon = "i_potion2", text = "Every third turn of a fight, gain 1 extra mana." },
  clover = { name = "Four-leaf clover", icon = "i_clover2", text = "Draw 1 extra card on the first turn of each fight." },
  heart = { name = "Troll heart", icon = "i_trollheart", text = "Heal 4 after every fight." },
  ring = { name = "Iron ring", icon = "i_ring", text = "Whenever you gain block, gain 2 more." },
  whet = { name = "Grindstone", icon = "i_grind", text = "Slash cards deal 3 more damage." },
  chain = { name = "Golden chain", icon = "i_chain", text = "In a chain, red cards deal 75% more damage and blue cards give 75% more block (normally 50%)." },
  bone = { name = "Bone necklace", icon = "i_bonelace", text = "8 more health." },
  fang = { name = "Serrated fang", icon = "j_fang", text = "Whenever you give a monster bleed, give it 2 more." },
  pouch = { name = "Ember pouch", icon = "j_pouch", text = "Burn on monsters only drops by a quarter each turn, not by half." },
  paint = { name = "War paint", icon = "j_paint", text = "Start every fight with 3 rage." },
  thorns = { name = "Briar's Band", icon = "j_thorns", text = "Whenever a monster attacks you, it takes 3 damage." },
  chalice = { name = "Blood chalice", icon = "j_chalice", text = "Heal 2 whenever you defeat a monster." },
  hourglass = { name = "Hourglass", icon = "j_hourglass", text = "The first card you play in each fight costs 0." },
  vial = { name = "Blood vial", icon = "j_vial", text = "Blood mana costs 1 health instead of 2." },
  seal = { name = "Merchant's seal", icon = "j_seal", text = "Everything at the merchant costs 25% less." },
}
C.CHARM_ORDER = { "coin", "candle", "clover", "heart", "ring", "whet", "chain", "bone", "fang", "pouch", "paint", "thorns", "chalice", "hourglass", "vial", "seal" }

-- Monsters. a: attack (x times), b: block, s: stronger, c: curse, w: weaken you, p: poison, t: steal a card
C.MON = {
  slime = { name = "Slime", hp = 24, img = "slime", w = 130, moves = { { a = 7 }, { a = 7 }, { b = 6 } } },
  bat = { name = "Bat", hp = 13, img = "bat", w = 110, fly = true, moves = { { a = 3, x = 2 }, { a = 3, x = 2 }, { a = 6 } } },
  spider = { name = "Spider", hp = 18, img = "spider", w = 130, moves = { { a = 5 }, { p = 3 }, { a = 6 } } },
  imp = { name = "Imp", hp = 20, img = "imp", w = 100, moves = { { a = 4, x = 2 }, { s = 2 }, { a = 4, x = 2 } } },
  frost = { name = "Frost imp", hp = 22, img = "frostimp", w = 100, moves = { { a = 6 }, { w = 2 }, { a = 7 } } },
  skel = { name = "Skeleton", hp = 32, img = "skeleton", w = 130, moves = { { a = 9 }, { b = 8 }, { a = 11 } } },
  ghost = { name = "Wraith", hp = 26, img = "ghost", w = 110, moves = { { a = 8 }, { c = 1 }, { a = 8 } } },
  ooze = { name = "Ooze", hp = 38, img = "ooze", w = 130, moves = { { a = 10 }, { s = 3 }, { a = 10 }, { b = 10 } } },
  magma = { name = "Magma slime", hp = 30, img = "magma", w = 130, moves = { { a = 5, x = 2 }, { a = 12 } } },
  golem = { name = "Stone golem", hp = 62, img = "golem", w = 150, elite = true, moves = { { b = 14 }, { a = 16 }, { a = 8, x = 2 } } },
  drake = { name = "Crypt drake", hp = 72, img = "drake", w = 210, boss = true, moves = { { a = 11 }, { a = 4, x = 3 }, { b = 10, s = 2 } } },
  king = { name = "Bone King", hp = 140, img = "king", w = 150, boss = true, moves = { { a = 13 }, { c = 1, b = 12 }, { a = 5, x = 3 }, { s = 3 }, { a = 18 } } },
  queen = { name = "Hollow Queen", hp = 140, img = "queen", w = 150, boss = true, moves = { { a = 12 }, { t = 1, a = 6 }, { b = 10, s = 2 }, { a = 4, x = 3 }, { t = 1, a = 8 } } },
  shade = { name = "Hollow shade", hp = 36, img = "queen", w = 105, moves = { { a = 7 }, { t = 1 }, { a = 5, x = 2 } } },
  -- the Deep Crypt (act 2). r: rally (the other monsters get stronger), z: summon a cultist, d: drain half your block
  ghoul = { name = "Ghoul", hp = 34, img = "ghoul", w = 150, moves = { { a = 3, x = 3 }, { a = 4, x = 3 }, { b = 8, a = 4 } } },
  hound = { name = "Bone hound", hp = 32, img = "hound", w = 160, moves = { { a = 5, x = 2 }, { p = 3, a = 5 }, { a = 10 } } },
  cultist = { name = "Cultist", hp = 30, img = "cultist", w = 100, moves = { { c = 1 }, { r = 2, a = 5 }, { a = 9 } } },
  gargoyle = { name = "Gargoyle", hp = 62, img = "gargoyle", w = 160, elite = true, moves = { { b = 20 }, { a = 20 }, { a = 8, x = 2 } } },
  wyrm = { name = "Abyss Wyrm", hp = 120, img = "wyrm", w = 170, boss = true, moves = { { a = 13 }, { a = 5, x = 3 }, { b = 12, s = 2 }, { p = 4, a = 8 } } },
  lich = { name = "Archlich", hp = 180, img = "lich", w = 180, boss = true, moves = { { z = 1, a = 7 }, { d = 1, a = 10 }, { a = 5, x = 3 }, { c = 1, b = 14 }, { a = 22 } } },
}
C.FIGHTS = {
  { { "slime" }, { "bat", "bat" }, { "spider" }, { "imp" } },
  { { "slime", "bat" }, { "skel" }, { "ghost" }, { "imp", "spider" }, { "magma" } },
  { { "skel", "imp" }, { "ghost", "bat" }, { "ooze" }, { "frost", "magma" }, { "skel", "spider" }, { "ooze", "bat" } },
}
C.DEEP = { -- act 2 and later: the Deep Crypt monsters, with some old faces
  { { "ghoul" }, { "hound" }, { "cultist", "bat" }, { "skel", "hound" } },
  { { "ghoul", "cultist" }, { "hound", "hound" }, { "ghost", "ghoul" }, { "cultist", "ooze" }, { "magma", "hound" } },
  { { "ghoul", "hound" }, { "cultist", "cultist", "bat" }, { "ooze", "cultist" }, { "hound", "skel", "imp" }, { "ghoul", "ghoul" } },
}
C.DOORS = {
  fight = { name = "Monsters", icon = "i_fight", text = "A fight. Win a new card and some gold." },
  elite = { name = "Strong monster", icon = "i_elite", text = "A hard fight. Wins a charm and a better card." },
  camp = { name = "Campfire", icon = "i_camp", text = "Rest to heal, or make a card better." },
  chest = { name = "Old chest", icon = "i_chest", text = "Gold, and maybe a charm." },
  shop = { name = "Merchant", icon = "i_shop", text = "Buy cards and charms, or get rid of a card." },
  boss = { name = "Boss", icon = "i_boss", text = "" },
}
C.MERCH_LINES = { "Bones? Gold? I take gold.", "Few walk this deep. Fewer walk out.", "Everything here had an owner once. Some still want it back.",
  "Coin for power. A fair trade... mostly.", "Ah. You again. Still breathing, I see.", "Look closely. The cards look back.",
  "I don't haggle. The dead tried.", "Spend it now. Gold is heavy in a grave.", "The Bone King knows my prices. He pays them.",
  "Hush. The walls are listening. Now, buy something." }
C.PRICES = { common = 45, uncommon = 70, rare = 110 }
C.CHARM_PRICE, C.REMOVE_PRICE = 90, 50

-- ---------------------------------------------------------------- events for the UI
local listener
function C.Listen(f) listener = f end
local function ev(kind, ...) if listener then listener(kind, ...) end end

-- ---------------------------------------------------------------- a new run
local S
function C.State() return S end
function C.Set(s) S = s end

local function mk(id, up)
  S.uid = (S.uid or 0) + 1
  return { id = id, up = up or nil, uid = S.uid }
end
C.Make = function(id, up) return mk(id, up) end

function C.Has(c) for _, x in ipairs(S.charms) do if x == c then return true end end return false end
-- Spikes this turn: from the Trap card, plus 3 always from Briar's Band.
function C.Spikes() return S.f and ((S.f.thorns or 0) + (C.Has("thorns") and 3 or 0)) or 0 end
-- What the merchant asks, with the Merchant's seal 25% less.
function C.Price(p) return C.Has("seal") and math.floor(p * 0.75 + 0.5) or p end
-- Blood mana's price in health (the Blood vial makes it 1).
function C.BloodCost() return C.Has("vial") and 1 or 2 end
-- Bleed from a card, with the Serrated fang's 2 more.
local function addBleed(e, n) e.bleed = (e.bleed or 0) + n + (C.Has("fang") and 2 or 0) end
-- A monster was defeated: the Blood chalice heals 2.
local function chalice() if C.Has("chalice") then S.hp = math.min(S.max, S.hp + 2); ev("heal", 2) end end
local has = C.Has

function C.ChooseHero() S = { screen = "hero", charms = {}, deck = {}, room = 0, hp = 0, max = 0, gold = 0, stats = { kills = 0, dares = 0, curses = 0 } } end

function C.NewRun(hero)
  local H = C.HEROES[hero]
  S = { hero = hero, hp = H.hp, max = H.hp, gold = 20, room = 0, deck = {}, charms = {}, path = {}, screen = "map", walk = {}, at = 1,
    stats = { kills = 0, dares = 0, curses = 0 }, uid = 0, boss12 = math.random() < 0.5 and "queen" or "king" }
  for _, d in ipairs(H.deck) do for _ = 1, d[2] do S.deck[#S.deck + 1] = mk(d[1]) end end
  S.map = C.MakeMap()
  C.MakeDoors()
  ev("newrun", hero)
end

function C.Val(c)
  local d = C.CARDS[c.id]
  local v = c.up and d.u or d.n
  if c.id == "slash" and has("whet") then v = v + 3 end
  return v
end
local function chainMul() return has("chain") and 1.75 or 1.5 end
function C.ChainBonus(kind)
  local f = S.f
  return f and f.chainKind == kind and f.chain >= ((kind == "red" and S.hero == "berserker") and 1 or 2) or false
end
function C.Cost(c)
  local d = C.CARDS[c.id]
  if c.id == "omen" then return 1 end
  local k = (c.up and (c.id == "wind" or c.id == "fan")) and 0 or d.cost
  if S.f and d.kind == "green" and C.ChainBonus("green") then k = 0 end
  if S.f and not S.f.firstPlayed and C.Has("hourglass") then k = 0 end -- the Hourglass: the first card of the fight is free
  return k
end
function C.Text(c)
  local d = C.CARDS[c.id]
  local v = S and S.hero and C.Val(c) or (c.up and d.u or d.n)
  if c.id == "bash" then return d.text:format(v, S and S.f and (" (" .. S.f.block .. ")") or "") end
  if c.id == "omen" then return d.text .. (c.tmp and " Fades after this fight." or "") end
  if d.x then return d.text:format(v, d.x[c.up and 2 or 1]) end
  return d.text:format(v)
end
function C.MaxDares() return S.hero == "rogue" and 2 or 1 end
function C.King() return S.boss12 == "queen" and "The Hollow Queen" or S.boss12 == "lich" and "The Archlich" or "The Bone King" end
function C.Act() return S.act or 1 end
-- How an act is called: Act 1, Act 2, then Endless: Act 1, Endless: Act 2 and on.
function C.ActName(act)
  act = act or C.Act()
  return act <= 2 and ("Act %d"):format(act) or ("Endless: Act %d"):format(act - 2)
end
-- After act 2 (endless), odd acts walk the old crypt and even acts the Deep Crypt.
local function deepAct() local a = C.Act() return a >= 2 and a % 2 == 0 end
-- Each boss has its own room: the drake its lair, the Wyrm the crystal abyss, the Archlich his library.
local BOSS_ZONE = { drake = "lair", wyrm = "deep", king = "throne", queen = "haunt", lich = "library" }
function C.Zone(r)
  if r == 6 or r >= 12 then return BOSS_ZONE[C.Boss(r)] end
  if deepAct() then return r <= 5 and "fungal" or "frozen" end
  return r <= 5 and "catacombs" or "flooded"
end
-- The boss of room 6 and room 12 in this act.
function C.Boss(r)
  if r <= 6 then return S.boss6 or (C.Act() == 2 and "wyrm") or "drake" end
  return S.boss12 or "king"
end

-- ---------------------------------------------------------------- the map
-- 12 columns (rooms), each with 1-4 spots. Roads fork and join and never cross;
-- every road meets at the bosses in rooms 6 and 12, and passes a campfire just before each boss.
local function pickKind(r, prev)
  local w = { { "fight", 45 }, { "elite", r >= 3 and 16 or 0 }, { "camp", (r >= 3 and prev ~= "camp") and 13 or 0 }, { "chest", 12 }, { "shop", (r >= 3 and prev ~= "shop") and 12 or 0 } }
  local sum = 0
  for _, x in ipairs(w) do sum = sum + x[2] end
  local t = math.random() * sum
  for _, x in ipairs(w) do t = t - x[2]; if t < 0 then return x[1] end end
  return "fight"
end
-- How many spots each room has: a new shape every run. The bosses (rooms 6 and 12) stand alone.
local function sizes()
  local t = {}
  for r = 1, C.ROOMS do
    if r == 6 or r == 12 then t[r] = 1
    elseif r == 1 or r == 5 or r == 7 or r == 11 then t[r] = math.random(2, 3)
    else t[r] = math.random(2, 4) end
  end
  return t
end
-- How the spots of one room lead to the next: every way to do it where roads never cross, each spot
-- has a way on, each next spot can be reached and no spot splits more than three ways. One is picked
-- at random, simpler ones (fewer roads) a bit more often, so no shape keeps coming back.
local SHAPES = {}
local function linkShapes(na, nb)
  local key = na * 10 + nb
  if not SHAPES[key] then
    local list, total = {}, 0
    local function walk(i, prev, acc, roads)
      if i > na then
        if prev == nb then
          local w = 0.55 ^ (roads - math.max(na, nb))
          local copy = {}
          for j, r in ipairs(acc) do copy[j] = { r[1], r[2] } end
          list[#list + 1] = { w = w, shape = copy }
          total = total + w
        end
        return
      end
      for lo = (i == 1 and 1 or prev), (i == 1 and 1 or prev + 1) do
        if lo <= nb then
          for hi = lo, math.min(nb, lo + 2) do
            acc[i] = { lo, hi }
            walk(i + 1, hi, acc, roads + hi - lo + 1)
          end
        end
      end
      acc[i] = nil
    end
    walk(1, 0, {}, 0)
    SHAPES[key] = { list = list, total = total }
  end
  local t = SHAPES[key]
  local r = math.random() * t.total
  for _, e in ipairs(t.list) do
    r = r - e.w
    if r <= 0 then return e.shape end
  end
  return t.list[#t.list].shape
end
function C.MakeMap()
  local M, size = {}, sizes()
  for r = 1, C.ROOMS do
    M[r] = {}
    for j = 1, size[r] do M[r][j] = { k = "fight", to = {} } end
  end
  for c = 1, C.ROOMS - 1 do
    local A, B = M[c], M[c + 1]
    local na, nb = #A, #B
    if na == 1 or nb == 1 then
      for _, nd in ipairs(A) do for k = 1, nb do nd.to[k] = k end end
    else
      local pick = linkShapes(na, nb)
      for i, nd in ipairs(A) do for k = pick[i][1], pick[i][2] do nd.to[#nd.to + 1] = k end end
    end
  end
  for c = 2, C.ROOMS do
    local any = false
    for j, nd in ipairs(M[c]) do
      if c == 6 or c == 12 then nd.k = "boss"
      else
        local prev
        for _, p in ipairs(M[c - 1]) do
          if find(p.to, j) then
            if p.k == "camp" then prev = "camp" elseif p.k == "shop" and prev ~= "camp" then prev = "shop" end
          end
        end
        nd.k = pickKind(c, prev)
      end
      if nd.k == "fight" or nd.k == "elite" then any = true end
    end
    if c ~= 6 and c ~= 12 and not any then M[c][#M[c]].k = "fight" end
  end
  for _, c in ipairs({ 4, 10 }) do
    for _, nd in ipairs(M[c]) do
      local ok = false
      for _, j in ipairs(nd.to) do if M[c + 1][j].k == "camp" then ok = true end end
      if not ok then M[c + 1][nd.to[1]].k = "camp" end
    end
  end
  return M
end
-- The spots you can go to next.
function C.Reach()
  if S.room == 0 then
    local t = {}
    for j = 1, #S.map[1] do t[j] = j end
    return t
  end
  return clone(S.map[S.room][S.at].to)
end
function C.MakeDoors() S.opts = C.Reach(); S.screen = "map" end

-- ---------------------------------------------------------------- moving through the crypt
local function gold(n)
  n = math.floor(n * (has("coin") and 1.5 or 1) + 0.5)
  S.gold = S.gold + n
  return n
end
function C.NewCharm()
  local left = {}
  for _, c in ipairs(C.CHARM_ORDER) do if not has(c) then left[#left + 1] = c end end
  return #left > 0 and pick(left) or nil
end
function C.AddCharm(c)
  S.charms[#S.charms + 1] = c
  if c == "bone" then S.max, S.hp = S.max + 8, S.hp + 8 end
  ns.Best("cryptCharms", #S.charms)
  ev("charm", c)
end
local function rollCard(r)
  local t = {}
  for _, id in ipairs(C.ORDER) do if C.CARDS[id].r == r then t[#t + 1] = id end end
  return pick(t)
end
local function rewardCards(kind)
  local used, out = {}, {}
  while #out < 3 do
    local t, r = math.random() * 100
    if kind == "boss" then r = "rare" elseif kind == "elite" then r = t < 45 and "common" or t < 85 and "uncommon" or "rare"
    else r = t < 60 and "common" or t < 92 and "uncommon" or "rare" end
    local id = rollCard(r)
    if not used[id] then used[id] = true; out[#out + 1] = id end
  end
  return out
end

function C.Go(j)
  if S.screen ~= "map" or not S.opts or not find(S.opts, j) then return end
  ev("step")
  S.at = j
  S.walk[#S.walk + 1] = j
  C.Enter(S.map[S.room + 1][j].k)
end
function C.Enter(kind)
  S.room = S.room + 1
  S.path[#S.path + 1] = kind
  ns.Bump("cryptRooms")
  S.opts = nil
  if kind == "fight" or kind == "elite" or kind == "boss" then C.StartFight(kind)
  elseif kind == "camp" then S.screen = "camp"
  elseif kind == "chest" then
    local g = gold(R(25, 45))
    S.chest = { gold = g, charm = math.random() < 0.35 and C.NewCharm() or nil }
    if S.chest.charm then C.AddCharm(S.chest.charm) end
    S.screen = "chest"
    ev("gold")
  elseif kind == "shop" then
    local ids
    repeat ids = { rollCard("common"), rollCard("uncommon"), rollCard(math.random() < 0.4 and "rare" or "uncommon") }
    until ids[1] ~= ids[2] and ids[2] ~= ids[3] and ids[1] ~= ids[3]
    S.shop = { line = pick(C.MERCH_LINES), cards = {}, charm = C.NewCharm(), removed = false }
    for i, id in ipairs(ids) do S.shop.cards[i] = { id = id, price = C.PRICES[C.CARDS[id].r] } end
    S.screen = "shop"
  end
end
function C.NextRoom()
  S.reward, S.chest, S.shop = nil, nil, nil
  if S.room >= C.ROOMS then C.Win(); return end
  C.MakeDoors()
end

-- ---------------------------------------------------------------- fights
function C.StartFight(kind)
  local r, list = S.room
  local act = C.Act()
  local pools = deepAct() and C.DEEP or C.FIGHTS
  if act >= 3 and math.random() < 0.5 then pools = act % 2 == 0 and C.FIGHTS or C.DEEP end -- endless mixes both crypts
  if kind == "boss" then list = { C.Boss(r) }; ev("boss")
  elseif kind == "elite" then
    if deepAct() then list = r >= 7 and { "gargoyle", "ghoul" } or { "gargoyle" }
    else list = r >= 7 and { "golem", "bat" } or { "golem" } end
  else list = pick(pools[r <= 3 and 1 or r <= 5 and 2 or 3]) end
  -- later acts: everyone has more health and hits harder
  local k = (1 + (r - 1) * 0.05) * (act >= 2 and (1.15 + 0.25 * (act - 2)) or 1)
  local bossK = act >= 3 and (1 + 0.2 * (act - 2)) or 1
  local extra = act >= 3 and (act - 2) or 0
  -- bonus: block stays the whole fight, so after the drake monsters hit 1 harder
  local foes = {}
  for i, id in ipairs(list) do
    local m = C.MON[id]
    local hp = m.boss and math.floor(m.hp * bossK + 0.5) or math.floor(m.hp * k * R(92, 108) / 100 + 0.5)
    local bonus = ((m.boss or (r < 7 and act == 1)) and 0 or 1) + ((m.boss and act < 3) and 0 or extra)
    foes[i] = { id = id, hp = hp, max = hp, block = 0, str = 0, bonus = bonus, weak = 0, step = m.boss and 0 or R(0, #m.moves - 1), stolen = {} }
  end
  local pile = {}
  for i, c in ipairs(S.deck) do pile[i] = copy(c) end
  S.f = { kind = kind, foes = foes, draw = shuffle(pile), hand = {}, disc = {}, gone = {}, block = S.hero == "knight" and 6 or 0, keep = false,
    mana = 0, turn = 0, chain = 0, thorns = 0, weak = 0, poison = 0, dared = 0, hurt = false, dealt = 0,
    rage = C.Has("paint") and 3 or 0 } -- War paint: 3 rage from the start
  S.screen = "fight"
  C.StartTurn()
end
function C.Draw(n)
  local f = S.f
  for _ = 1, n do
    if #f.hand >= 10 then return end
    if #f.draw == 0 then
      if #f.disc == 0 then return end
      f.draw, f.disc = shuffle(f.disc), {}
    end
    f.hand[#f.hand + 1] = table.remove(f.draw)
  end
end
function C.StartTurn()
  local f = S.f
  f.turn = f.turn + 1
  if C.RESET_BLOCK and not f.keep and f.turn > 1 then f.block = 0 end -- block now stays the whole fight
  f.keep, f.thorns, f.dared, f.chain, f.chainKind, f.dealt = false, 0, 0, 0, nil, 0
  if (f.rage or 0) > 0 and f.turn > 1 then f.rage = f.rage - 1 end
  f.mana = 3 + ((f.turn % 3 == 0 and has("candle")) and 1 or 0) + ((f.turn == 1 and S.hero == "mage") and 1 or 0)
  if f.poison > 0 then
    ev("poison")
    S.hp = S.hp - f.poison
    f.hurt = true
    ev("hero", -f.poison)
    f.poison = f.poison - 1
    if S.hp <= 0 then C.Lose(); return end
  end
  for _, e in ipairs(f.foes) do
    if e.hp > 0 then
      local m = C.MON[e.id]
      e.move = clone(m.moves[e.step % #m.moves + 1])
      e.step = e.step + 1
      -- a monster curses at most once a fight, and the Archlich's summoned cultists never do: they strike instead
      if e.move.c and not m.boss and (e.cursed or e.summoned) then e.move = { a = 6 } end
    end
  end
  C.Draw(5 + ((f.turn == 1 and has("clover")) and 1 or 0))
end
function C.Alive()
  local t = {}
  for _, e in ipairs(S.f.foes) do if e.hp > 0 then t[#t + 1] = e end end
  return t
end
local function dmgOut(v, raw)
  local d = ((raw or not C.ChainBonus("red")) and v or v * chainMul()) + (S.f.rage or 0)
  if S.f.weak > 0 then d = d * 0.75 end
  return math.floor(d)
end
local function block(v)
  local b = (C.ChainBonus("blue") and math.floor(v * chainMul() + 0.5) or v) + (has("ring") and 2 or 0)
  S.f.block = S.f.block + b
  ev("block", b)
end
local function heal(v)
  local h = math.min(v, S.max - S.hp)
  S.hp = S.hp + h
  ev("heal", h)
end
local function giveBack(e)
  if #e.stolen > 0 then
    for _, c in ipairs(e.stolen) do S.f.disc[#S.f.disc + 1] = c end
    ev("say", ("You get back %d stolen card%s"):format(#e.stolen, #e.stolen > 1 and "s" or ""))
    e.stolen = {}
  end
end
local function hurt(e, d)
  local f = S.f
  local i = find(f.foes, e)
  if not i or e.hp <= 0 then return end
  local b = math.min(e.block, d)
  e.block = e.block - b
  d = d - b
  e.hp = e.hp - d
  if e.id == "queen" and e.hp < 1 then d, e.hp = d + e.hp - 1, 1 end -- she always splits: one big hit can't skip that
  f.dealt = f.dealt + d
  ev("foe", i, d)
  if e.hp <= 0 then
    e.hp = 0
    S.stats.kills = S.stats.kills + 1
    ns.Bump("cryptKills")
    giveBack(e)
    chalice()
    ev("kill", i)
    return
  end
  if e.id == "queen" and e.hp <= e.max / 2 then
    giveBack(e)
    local each = math.ceil(math.max(e.hp, e.max / 4) * 0.55) -- a huge hit still leaves two real shades (20 health or more)
    local function shade(k) return { id = "shade", hp = each, max = each, block = 0, str = 0, weak = 0, step = k + 1, move = clone(C.MON.shade.moves[k + 1]), stolen = {} } end
    e.hp = 0 -- she is gone: the shades take her place, and further hits of this card stop
    table.remove(f.foes, i)
    table.insert(f.foes, i, shade(1))
    table.insert(f.foes, i, shade(0))
    f.target = i
    ev("split", i)
  end
end
local function wither(e, d) -- bleed and burn: block doesn't stop them
  local b = e.block
  e.block = 0
  hurt(e, d)
  if e.hp > 0 then e.block = b end
end
local function hit(v, times, raw)
  local e = S.f.foes[S.f.target or 0]
  if not e then return end
  for _ = 1, times or 1 do if e.hp > 0 then hurt(e, dmgOut(v, raw)) end end
  ev("lunge")
end
local function hitAll(v, times)
  for _ = 1, times or 1 do
    for _, e in ipairs(S.f.foes) do if e.hp > 0 then hurt(e, dmgOut(v)) end end
  end
  ev("lunge")
end

local PLAY = {
  slash = function(v) hit(v) end, heavy = function(v) hit(v) end, knives = function(v) hit(v, 3) end,
  bash = function(v) local b = S.f.block; S.f.block = 0; hit(v + b, 1, true) end, -- the block goes into the hit
  guard = function(v) block(v) end, brace = function(v) block(v) end, wall = function(v) block(v) end,
  lucky = function(v) C.Draw(v) end,
  step = function(v) block(v); C.Draw(1) end,
  bandage = function(v) heal(v) end, potion = function(v) heal(v) end,
  fireball = function(v) hitAll(v) end, bomb = function(v) hitAll(v) end, whirl = function(v) hitAll(v, 2) end,
  trap = function(v) block(v); S.f.thorns = S.f.thorns + 4 end,
  lash = function(v) hit(v + 4 * S.f.chain) end,
  wind = function(v) S.f.mana = S.f.mana + v end,
  smoke = function(v) for _, e in ipairs(S.f.foes) do if e.hp > 0 then e.weak = math.max(e.weak, v) end end end,
  fortress = function(v) block(v); local f = S.f; ev("block", f.block); f.block = f.block * 2 end,
  golden = function(v) C.Draw(v); S.f.mana = S.f.mana + 1 end,
  execute = function(v) local e = S.f.foes[S.f.target or 0]; hit((e and e.hp < e.max / 2) and v * 2 or v) end,
  dagger = function(v, c) local e = S.f.foes[S.f.target or 0]; if e then addBleed(e, C.CARDS.dagger.x[c.up and 2 or 1]) end; hit(v) end,
  wound = function(v) hit(v); local e = S.f.foes[S.f.target or 0]; if e and e.hp > 0 then e.bleed = (e.bleed or 0) * 2 end end,
  bloodlet = function(v) for _, e in ipairs(S.f.foes) do if e.hp > 0 then addBleed(e, v) end end; ev("lunge") end,
  warcry = function(v) S.f.rage = (S.f.rage or 0) + v; ev("rage", v) end,
  frenzy = function(v) hit(v); S.f.rage = (S.f.rage or 0) + 1; ev("rage", 1) end,
  bloodlust = function(v) S.hp = math.max(1, S.hp - 6); S.f.hurt = true; ev("hero", -6); S.f.rage = (S.f.rage or 0) + v; ev("rage", v) end,
  ignite = function(v, c) local e = S.f.foes[S.f.target or 0]; if e then e.burn = (e.burn or 0) + C.CARDS.ignite.x[c.up and 2 or 1] end; hit(v) end,
  firestorm = function(v) for _, e in ipairs(S.f.foes) do if e.hp > 0 then e.burn = (e.burn or 0) + v end end; ev("lunge") end,
  fan = function() for _, e in ipairs(S.f.foes) do if e.hp > 0 then e.burn = (e.burn or 0) * 2 end end end,
}
-- Is a target needed before this card can be played?
function C.NeedsTarget(i)
  local c = S.f.hand[i]
  return c and C.CARDS[c.id].t == "one" and #C.Alive() > 1
end
-- Plays the card in hand slot i at foe slot target (or the only one alive). Returns false and a reason when it can't.
function C.Play(i, target)
  local f = S.f
  if not f or S.screen ~= "fight" then return false end
  local c = f.hand[i]
  if not c then return false end
  local d = C.CARDS[c.id]
  if c.id == "omen" then -- burn it: 1 mana, and it is gone for the rest of the fight
    if f.mana < 1 then return false, "Not enough mana" end
    f.mana = f.mana - 1
    table.remove(f.hand, i)
    f.gone[#f.gone + 1] = c
    ev("burnomen")
    return true
  end
  if d.cost < 0 then return false, "This card can't be played" end
  local k = C.Cost(c)
  if k > f.mana then return false, "Not enough mana" end
  if d.t == "one" then
    local e = target and f.foes[target]
    if not e or e.hp <= 0 then e = C.Alive()[1] end
    f.target = find(f.foes, e)
  end
  f.mana = f.mana - k
  f.firstPlayed = true
  table.remove(f.hand, i)
  local hadChain = C.ChainBonus(d.kind)
  PLAY[c.id](C.Val(c), c)
  if f.chainKind == d.kind then f.chain = f.chain + 1 else f.chainKind, f.chain = d.kind, 1 end
  ev("card", d.kind)
  if not hadChain and C.ChainBonus(d.kind) then ev("chain") end
  ns.Best("cryptChain", f.chain)
  ns.Best("cryptHit", f.dealt)
  local pile = d.once and f.gone or f.disc
  pile[#pile + 1] = c
  f.target = nil
  if #C.Alive() == 0 then C.WonFight() end
  return true
end
function C.Dare()
  local f = S.f
  if not f or f.dared >= C.MaxDares() then return false end
  f.dared = f.dared + 1
  S.stats.dares = S.stats.dares + 1
  ns.Bump("cryptBlood")
  f.mana = f.mana + 1
  S.hp = math.max(1, S.hp - C.BloodCost())
  f.hurt = true
  ev("blood")
  return true
end

-- The monsters' turn, one step at a time, so the UI can show each move with a pause between.
-- Returns a list of functions; call them in order. Each returns true when the fight is over.
function C.EndTurn()
  local f = S.f
  local steps = {}
  steps[1] = function()
    ev("endturn")
    local omens = 0
    for _, c in ipairs(f.hand) do if c.id == "omen" then omens = omens + 1 end end
    if omens > 0 then
      S.hp = S.hp - 2 * omens
      f.hurt = true
      ev("hero", -2 * omens)
      if S.hp <= 0 then C.Lose(); return true end
    end
    for _, c in ipairs(f.hand) do f.disc[#f.disc + 1] = c end
    f.hand = {}
    if f.weak > 0 then f.weak = f.weak - 1 end
    for _, e in ipairs({ unpack(f.foes) }) do
      if e.hp > 0 and (e.burn or 0) > 0 then
        local n = e.burn
        e.burn = C.Has("pouch") and math.floor(n * 3 / 4) or math.floor(n / 2) -- the Ember pouch: it only drops by a quarter
        ev("burn")
        wither(e, n)
      end
    end
    if #C.Alive() == 0 then C.WonFight(); return true end
  end
  for i, e in ipairs(f.foes) do
    steps[#steps + 1] = function()
      if e.hp <= 0 or S.f ~= f then return end
      if (e.bleed or 0) > 0 then
        local n = e.bleed
        e.bleed = n - 1
        ev("bleed")
        wither(e, n)
        if #C.Alive() == 0 then C.WonFight(); return true end
        if e.hp <= 0 then return end
      end
      e.block = 0
      local m = e.move or {}
      if m.b then e.block = e.block + m.b end
      if m.s then e.str = e.str + m.s end
      if m.c then
        -- bosses' curses stay for the run; other monsters' only for this fight
        local c = mk("omen")
        local boss = C.MON[e.id].boss
        if not boss then c.tmp = true end
        e.cursed = true
        f.disc[#f.disc + 1] = c
        if boss then S.deck[#S.deck + 1] = copy(c) end
        S.stats.curses = S.stats.curses + 1
        ev("curse", C.MON[e.id].name .. (boss and " curses you: Bad omen joins your deck" or " curses you: a Bad omen for this fight"))
      end
      if m.t then
        local pool = {}
        for _, c in ipairs(f.disc) do if c.id ~= "omen" then pool[#pool + 1] = c end end
        for _, c in ipairs(f.draw) do if c.id ~= "omen" then pool[#pool + 1] = c end end
        if #pool > 0 then
          local c = pick(pool)
          for _, t in ipairs({ f.disc, f.draw }) do local k = find(t, c); if k then table.remove(t, k) end end
          e.stolen[#e.stolen + 1] = c
          ev("steal", i, ("%s steals your %s%s!"):format(C.MON[e.id].name, C.CARDS[c.id].name, c.up and "+" or ""))
        end
      end
      if m.w then f.weak = math.max(f.weak, m.w) end
      if m.p then f.poison = f.poison + m.p end
      if m.r then
        for _, o in ipairs(f.foes) do if o ~= e and o.hp > 0 then o.str = o.str + m.r end end
        ev("rally", i, m.r)
      end
      if m.z then -- a cultist takes an empty place: a fallen monster's, or a new one while there are fewer than three
        local slot
        for j, o in ipairs(f.foes) do if o.hp <= 0 and o ~= e then slot = j; break end end
        if not slot and #f.foes < 3 then slot = #f.foes + 1 end
        if slot then
          local c = C.MON.cultist
          local hp = math.floor(c.hp * (1.15 + 0.25 * math.max(0, C.Act() - 2)) + 0.5)
          f.foes[slot] = { id = "cultist", hp = hp, max = hp, block = 0, str = 0, bonus = 1, weak = 0, step = 2, stolen = {}, move = { r = 2, a = 5 }, summoned = true }
          ev("summon", slot)
        end
      end
      if m.d and f.block > 0 then
        local lost = math.ceil(f.block / 2)
        f.block = f.block - lost
        ev("drain", lost)
      end
      if m.a then
        for _ = 1, m.x or 1 do
          if e.hp <= 0 then break end
          local d = m.a + e.str + (e.bonus or 0)
          if e.weak > 0 then d = math.floor(d * 0.75) end
          local b = math.min(f.block, d)
          f.block = f.block - b
          d = d - b
          S.hp = S.hp - d
          if d > 0 then f.hurt = true end
          ev("attack", i, d)
          local spikes = C.Spikes()
          if spikes > 0 then
            e.hp = e.hp - spikes
            ev("foe", i, spikes)
            if e.hp <= 0 then e.hp = 0; S.stats.kills = S.stats.kills + 1; ns.Bump("cryptKills"); giveBack(e); chalice(); ev("kill", i) end
          end
          if S.hp <= 0 then C.Lose(); return true end
        end
      end
      if e.weak > 0 then e.weak = e.weak - 1 end
    end
  end
  steps[#steps + 1] = function()
    if S.f ~= f then return true end
    if #C.Alive() == 0 then C.WonFight(); return true end
    C.StartTurn()
    return S.screen ~= "fight"
  end
  return steps
end

function C.WonFight()
  local f = S.f
  local kind = f.kind
  if not f.hurt then ns.Mark("crypt", "scratch") end
  if kind == "boss" then ns.Mark("crypt", C.Boss(S.room)) end
  if kind == "boss" and S.room > 6 and ns.SlewBoth and (S.boss12 == "king" or S.boss12 == "queen") then -- both last bosses with one hero: that hero's Ghostfire weapon
    local had = ns.SlewBoth(S.hero)
    ns.Mark("cryptSlay", S.hero .. "_" .. S.boss12)
    if not had and ns.SlewBoth(S.hero) then
      local w = ns.CRYPT_WEAPONS[S.hero]
      ns.RewardPopup(w[7], "A new weapon, find it in the shop.", "Interface\\AddOns\\RainsArcade\\Media\\Crypt\\a_" .. S.hero .. ".blp")
    end
  end
  ns.Mark("crypt", "fight")
  local g = gold(kind == "boss" and 60 or kind == "elite" and R(30, 40) or R(12, 18) + S.room)
  if has("heart") then S.hp = math.min(S.max, S.hp + 4) end
  local charm
  if kind == "elite" or (kind == "boss" and S.room < C.ROOMS) then
    charm = C.NewCharm()
    if charm then C.AddCharm(charm) end
  end
  S.f = nil
  if S.room >= C.ROOMS then C.Win(); return end
  S.reward = { gold = g, charm = charm, cards = rewardCards(kind) }
  S.screen = "reward"
  ev("won")
end
function C.Lose()
  S.best = math.max(S.best or 0, S.room)
  local depth = (C.Act() - 1) * C.ROOMS + S.room
  S.bestDepth = math.max(S.bestDepth or 0, depth)
  ns.Best("cryptDepth", depth)
  S.screen, S.f = "lost", nil
  ev("lost")
end
function C.Win()
  S.screen, S.f = "won", nil
  local act = C.Act()
  ns.Best("cryptAct", act)
  ns.Best("cryptDepth", act * C.ROOMS)
  S.bestDepth = math.max(S.bestDepth or 0, act * C.ROOMS)
  if act >= 2 then
    if act == 2 then ns.Mark("crypt", "deepwin") end
    ev("victory")
    return
  end
  ns.Mark("cryptWins", S.hero)
  ns.Bump("cryptWon")
  local own = 0 -- Bad omens are forced on you (the Bone King curses you in the last fight), so they don't count
  for _, c in ipairs(S.deck) do if c.id ~= "omen" then own = own + 1 end end
  if own <= 12 then ns.Mark("crypt", "lean") end
  ev("victory")
end

-- After a won act: on into the next act with the same deck, charms and gold, a third of your health back.
function C.Deeper()
  if S.screen ~= "won" then return end
  S.act = C.Act() + 1
  ns.Best("cryptAct", S.act)
  if S.act == 2 then ns.Mark("crypt", "deeper") end
  S.room, S.at, S.walk = 0, 1, {}
  S.hp = math.min(S.max, S.hp + math.floor(S.max / 2 + 0.5))
  if S.act == 2 then S.boss6, S.boss12 = "wyrm", "lich"
  else
    S.boss6 = math.random() < 0.5 and "drake" or "wyrm"
    S.boss12 = ({ "king", "queen", "lich" })[math.random(3)]
  end
  S.map = C.MakeMap()
  C.MakeDoors()
  ev("deeper", S.act)
end

-- ---------------------------------------------------------------- dev tools (testing only, from /arcade ccdev)
local function devRun()
  if not S or not S.hero then C.NewRun("knight") end
  if S.hp <= 0 then S.hp = S.max end
end
local function devClear() S.f, S.reward, S.chest, S.shop, S.opts = nil, nil, nil, nil, nil end
local function devRoom(r) -- stand on the map, about to enter room r
  devRun(); devClear()
  S.room, S.at = r - 1, 1
  S.walk = {}
  for i = 1, r - 1 do S.walk[i] = 1 end
  C.MakeDoors()
end
local function devAt(r, kind) devRun(); devClear(); S.room, S.at = r - 1, 1; C.Enter(kind) end
local function devAct(act)
  devRun(); devClear()
  S.act = act
  if act == 1 then S.boss6, S.boss12 = nil, math.random() < 0.5 and "queen" or "king"
  elseif act == 2 then S.boss6, S.boss12 = "wyrm", "lich"
  else S.boss6, S.boss12 = math.random() < 0.5 and "drake" or "wyrm", ({ "king", "queen", "lich" })[math.random(3)] end
  S.room, S.at, S.walk = 0, 1, {}
  S.map = C.MakeMap()
  C.MakeDoors()
end
local DEV = {
  act1 = function() devAct(1) end, act2 = function() devAct(2) end, endless1 = function() devAct(3) end,
  room1 = function() devRoom(1) end, room6 = function() devRoom(6) end, room7 = function() devRoom(7) end, room12 = function() devRoom(12) end,
  fight = function() devAt(math.max(1, S and S.room or 1), "fight") end,
  elite = function() devAt(math.max(3, S and S.room or 3), "elite") end,
  boss6 = function() devAt(6, "boss") end, boss12 = function() devAt(12, "boss") end,
  drake = function() devRun(); S.boss6 = "drake"; devAt(6, "boss") end, wyrm = function() devRun(); S.boss6 = "wyrm"; devAt(6, "boss") end,
  king = function() devRun(); S.boss12 = "king"; devAt(12, "boss") end, queen = function() devRun(); S.boss12 = "queen"; devAt(12, "boss") end,
  lich = function() devRun(); S.boss12 = "lich"; devAt(12, "boss") end,
  camp = function() devAt(math.max(1, S and S.room or 1), "camp") end, shop = function() devAt(math.max(1, S and S.room or 1), "shop") end,
  chest = function() devAt(math.max(1, S and S.room or 1), "chest") end,
  reward = function() devRun(); devClear(); S.reward = { gold = 15, cards = rewardCards("fight") }; S.screen = "reward" end,
  winfight = function() if S.f then for _, e in ipairs(S.f.foes) do e.hp = 0 end; C.WonFight() end end,
  mana = function() if S.f then S.f.mana = S.f.mana + 5 end end,
  draw = function() if S.f then C.Draw(3) end end,
  curse = function() if S.f then S.f.hand[#S.f.hand + 1] = mk("omen") end end,
  poison = function() if S.f then S.f.poison = S.f.poison + 3 end end,
  rage = function() if S.f then S.f.rage = (S.f.rage or 0) + 5 end end,
  bleed = function() if S.f then for _, e in ipairs(S.f.foes) do if e.hp > 0 then e.bleed = (e.bleed or 0) + 5 end end end end,
  burn = function() if S.f then for _, e in ipairs(S.f.foes) do if e.hp > 0 then e.burn = (e.burn or 0) + 5 end end end end,
  heal = function() devRun(); S.hp = S.max end, gold = function() devRun(); S.gold = S.gold + 100 end,
  charms = function() devRun(); for _, c in ipairs(C.CHARM_ORDER) do if not has(c) then C.AddCharm(c) end end end,
  nocharms = function() devRun(); if has("bone") then S.max = S.max - 8; S.hp = math.min(S.hp, S.max) end; S.charms = {} end,
  upall = function()
    devRun()
    local function sharpen(list) for _, c in ipairs(list or {}) do if C.CARDS[c.id].cost >= 0 then c.up = true end end end
    sharpen(S.deck)
    if S.f then sharpen(S.f.hand); sharpen(S.f.draw); sharpen(S.f.disc); sharpen(S.f.gone) end -- the fight has its own copies of the cards
  end,
  lose = function() devRun(); S.f = nil; S.hp = 0; C.Lose() end,
  winact = function() devRun(); devClear(); S.room = C.ROOMS; C.Win() end,
}
for _, h in ipairs({ "knight", "rogue", "mage", "berserker" }) do DEV["hero_" .. h] = function() C.NewRun(h) end end
-- a card for the deck; in a fight, a copy goes straight into your hand too
for id in pairs(C.CARDS) do if id ~= "omen" then DEV["card_" .. id] = function() devRun(); S.deck[#S.deck + 1] = mk(id); if S.f then S.f.hand[#S.f.hand + 1] = mk(id) end end end end
-- one charm: add it, or take it away if you have it
for _, id in ipairs(C.CHARM_ORDER) do
  DEV["charm_" .. id] = function()
    devRun()
    if has(id) then
      for i, x in ipairs(S.charms) do if x == id then table.remove(S.charms, i) break end end
      if id == "bone" then S.max = S.max - 8; S.hp = math.min(S.hp, S.max) end
    else C.AddCharm(id) end
  end
end
function C.Dev(k) if DEV[k] then DEV[k]() return true end end

-- ---------------------------------------------------------------- after a fight and between rooms
function C.Take(id)
  S.deck[#S.deck + 1] = mk(id)
  ns.Best("cryptDeck", #S.deck)
  ev("take")
  C.NextRoom()
end
function C.Skip() C.NextRoom() end
function C.Rest()
  S.hp = math.min(S.max, S.hp + math.floor(S.max * 0.3 + 0.5))
  ev("rest")
  C.NextRoom()
end
function C.Cleanse()
  for i, c in ipairs(S.deck) do if c.id == "omen" then table.remove(S.deck, i); break end end
  C.NextRoom()
end
function C.Sharpen(uid)
  for _, c in ipairs(S.deck) do
    if c.uid == uid then c.up = true; ns.Mark("crypt", "sharpen"); ev("sharpen"); C.NextRoom(); return end
  end
end
function C.Buy(i)
  local it = S.shop.cards[i]
  if not it or it.sold or S.gold < C.Price(it.price) then return false end
  S.gold = S.gold - C.Price(it.price)
  it.sold = true
  S.deck[#S.deck + 1] = mk(it.id)
  ns.Best("cryptDeck", #S.deck)
  ns.Mark("crypt", "buy")
  ev("buy")
  return true
end
function C.BuyCharm()
  local s = S.shop
  if not s.charm or s.charmSold or S.gold < C.Price(C.CHARM_PRICE) then return false end
  S.gold = S.gold - C.Price(C.CHARM_PRICE)
  s.charmSold = true
  C.AddCharm(s.charm)
  ns.Mark("crypt", "buy")
  ev("buy")
  return true
end
function C.Remove(uid)
  if S.shop.removed or S.gold < C.Price(C.REMOVE_PRICE) then return false end
  for i, c in ipairs(S.deck) do
    if c.uid == uid then
      table.remove(S.deck, i)
      S.gold = S.gold - C.Price(C.REMOVE_PRICE)
      S.shop.removed = true
      S.screen = "shop"
      return true
    end
  end
end

-- Old saves from the test page or a broken state: start over cleanly.
function C.Check(s)
  if type(s) ~= "table" or not s.screen then return nil end
  if s.screen ~= "hero" and (not s.hero or not C.HEROES[s.hero] or type(s.map) ~= "table" or #s.map ~= C.ROOMS) then return nil end
  if s.screen == "fight" and (type(s.f) ~= "table" or type(s.f.foes) ~= "table") then return nil end
  return s
end
