-- Profession skill plans as route steps. For each profession you need to
-- raise (a quest such as "Raise your blacksmithing skill to 20", or a planned
-- profession that's behind your level) it works out, from what you have NOW:
--   what to make     cheapest skill-ups per material at your skill (Guides.lua,
--                    corrected by your real profession window, Recipes.lua)
--   what that needs  materials, minus what's in your bags and your bank
--   how to get them  take them out of the bank, smelt the ore you have, mine
--                    veins / kill mobs on this map, buy from a vendor
-- and hands the route planner the steps: gather, smelt, craft, learn, buy.
-- The planner mixes them with your quests by distance, so you mine the veins
-- that are on the way. Bags change -> plan changes (re-planned live).
-- Steps that can't happen yet (no Mining, no hammer, skill too low) are
-- listed as blocked, with the reason, instead of disappearing.

local _, ns = ...
local SP = {}
ns.skillPlan = SP

local A = ns.api
local MAX_POINTS = 60

local function count(id) return A.Count(id) end
local function free(id) return ns.shopAhead.Bags(id) end   -- (26.53.194: not what a step of the route hands in)

local SIMPLE_WOOD = 4470                                  -- Basic Campfire uses one
local BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
-- A profession's own icon (its spell), for the arrow when you're at its step.
-- (Flow's own icon for the profession first, Disposition.lua: the game's icon
-- for a profession's spell isn't the profession's picture on WoW: Forever.)
local function profIcon(prof)
    local _, icon = A.SpellInfo(prof)
    local D = ns.disposition
    return D and D.ProfIcon and D.ProfIcon(prof, icon) or icon
end
SP.ProfIcon = profIcon
-- (0.35.944) Pure: the words of a step that sends you to someone for a quest: the person first, the
-- quest's name in quotes, what it's for after ('Nat Pagle: accept "Nat Pagle, Angler Extreme" (Artisan
-- Fishing)'; nobody known: 'Accept: "X" (...)'). It was "Accept X (Nat Pagle): Artisan Fishing", where
-- the quest's name read as the one to find. The same words as every Accept step (WhoGives.lua WG.Say).
function SP.QuestWords(quest, giver, what)
    local WG = ns.whoGives
    local words
    if type(quest) == "string" and quest ~= "" then
        words = WG and WG.Say and WG.Say("from", quest, giver) or ((giver and (giver .. ": accept ") or "Accept: ") .. '"' .. quest .. '"')
    else
        words = giver and (giver .. ": accept their quest") or "Accept: the quest"   -- (its name isn't known: nothing to quote)
    end
    return words .. ((type(what) == "string" and what ~= "") and (" (" .. what .. ")") or "")
end
-- A tool for this profession in your bags or equipped (any version of it).
-- The tool's own profession decides what counts: an engineer's Blacksmith
-- Hammer is any Blacksmith Hammer, not an Arclight Spanner.
local function hasTool(prof, id)
    if id and count(id) > 0 then return true end
    local D = ns.disposition
    if not (D and D.HasTool) then return false end
    return D:HasTool(id and D.ToolProfession and D:ToolProfession(id) or prof)
end
local function src(id) return ns:Get("itemSource", id) end
local function itemName(id)
    local s = src(id)
    return (s and s.name) or ns.itemName.InStep(id, true)
end
SP.ItemName = itemName   -- (HeldMats.lua)

-- Do you carry the tool one step needs (an enchanter's rod, the Gyromatic
-- Micro-Adjustor)? By its item ID, else by its name in your bags: Forever's
-- items can have other IDs than the classic ones (review of pull request 22:
-- by ID alone, every enchant stayed blocked on a client with other IDs).
local function haveStepTool(id)
    if count(id) > 0 then return true end
    local s = src(id)
    local D = ns.disposition
    if not (s and s.name and D and D.EachBagItem) then return false end
    local found = false
    D:EachBagItem(function(_, _, link)
        if link and link:find("[" .. s.name .. "]", 1, true) then found = true end
    end)
    return found
end
SP._haveStepTool = haveStepTool   -- (tests)

-- Profession name as the guides spell it ("first aid" -> "First Aid").
local function profName(lower)
    for name in ns:Each("profGuide") do
        if name:lower() == lower then return name end
    end
    for _, p in ipairs(A.Professions()) do
        if p.name:lower() == lower then return p.name end
    end
end

-- "Raise your blacksmithing skill to 20" -> "Blacksmithing", 20
function SP.ParseObjective(text)
    if type(text) ~= "string" then return nil end
    local what, n = text:lower():match("raise your ([%a ]-) skill to (%d+)")
    if not what then n, what = text:lower():match("reach (%d+) ([%a ]-) skill") end
    if not what then return nil end
    local name = profName(what)
    if name then return name, tonumber(n) end
end

-------------------------------------------------------------------------------
-- Places
-------------------------------------------------------------------------------

local function here()
    return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

local function playerPoint()
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if p then return { map = p.map, x = p.x, y = p.y, cont = p.cont, wx = p.wx, wy = p.wy } end
end

-- Questie spawns -> map points; on this map if any are here, else anywhere.
-- Spread over all the spawns, not the first MAX_POINTS (ns.quests.SpreadPoints).
local function spawnPoints(spawnTables)
    local pts, onMap = ns.quests.SpreadPoints(spawnTables, MAX_POINTS, { map = here(), onlyMap = true })
    return pts, onMap
end

-- names (optional, same order as ids): an object whose Questie name differs
-- is skipped, so a wrong ID never sends you to the wrong thing.
local function objectPoints(ids, names)
    local spawns = {}
    for i, id in ipairs(ids or {}) do
        local o = ns.quests:QuestieGet("GetObject", id)
        if o and o.spawns and not (names and names[i] and o.name ~= names[i]) then spawns[#spawns + 1] = o.spawns end
    end
    return spawnPoints(spawns)
end

-- The gathering nodes Flow knows for a profession (gatherNode, Nearby.lua)
-- that still raise your skill: object IDs and their names.
function SP.NodeObjects(prof, rank, nodes, skillUp)
    local ids, names = {}, {}
    for name, nd in pairs(nodes) do
        if nd.prof == prof and rank >= (nd.skill or 1) and (not skillUp or skillUp(nd.skill or 1, rank)) then
            for _, id in ipairs(nd.objects or {}) do ids[#ids + 1] = id; names[#names + 1] = name end
        end
    end
    return ids, names
end

-- What this zone asks of a gathering skill (0.35.252).
-- "I'm running around the Barrens, and there's Mageroyal all over, and I'm
-- missing it because I'm not high enough. One of our aims was to be high
-- enough to do everything in the next zone." The skill-up step was optional
-- (only when on the way) and, on Kalimdor, had no spots at all, so nothing
-- was planned. Now: a node that grows on the map you're on and that you
-- can't gather yet sets a target, and reaching it is a step like any other,
-- at the nodes here that you can gather and that still raise your skill.
-- Pure: the easiest node here that's beyond you ({ name, skill }), or nil.
function SP.ZoneNeed(rank, nodesHere)
    local best
    for _, n in ipairs(nodesHere or {}) do
        if n.skill > rank and (not best or n.skill < best.skill) then best = n end
    end
    return best
end
-- Which ones to pick (0.35.276). "It says my Herbalism is 35 and I need 50,
-- but it doesn't show me what plants to pick up." The step named the skill
-- and the herb you can't pick yet, not the ones you can. Pure: the names of
-- the nodes here that you can gather and that still raise your skill, the
-- hardest (the best for skill) first.
--   nodesHere: { { name, skill } }; raises(nodeSkill, rank) -> bool.
function SP.PickNames(nodesHere, rank, raises)
    local list = {}
    for _, n in ipairs(nodesHere or {}) do
        if n.skill <= rank and (not raises or raises(n.skill, rank)) then list[#list + 1] = n end
    end
    table.sort(list, function(a, b)
        if a.skill ~= b.skill then return a.skill > b.skill end
        return a.name < b.name
    end)
    local out = {}
    for _, n in ipairs(list) do out[#out + 1] = n.name end
    return out
end
-- Pure: "Earthroot, Silverleaf or Peacebloom" (at most `max` named, then "...").
function SP.NameList(names, max)
    max = max or 3
    local n = math.min(#names, max)
    if n == 0 then return nil end
    if n == 1 then return names[1] end
    local head = table.concat(names, ", ", 1, n - 1)
    return head .. " or " .. names[n]
end

-- An object's spots on a given map (as objectPoints, for a map you aren't on).
function SP.ObjectPointsOn(ids, names, map)
    local spawns = {}
    for i, id in ipairs(ids or {}) do
        local o = ns.quests:QuestieGet("GetObject", id)
        if o and o.spawns and not (names and names[i] and o.name ~= names[i]) then spawns[#spawns + 1] = o.spawns end
    end
    return ns.quests.SpreadPoints(spawns, MAX_POINTS, { map = map, onlyMap = true })
end
-- Pure: the first step of a plan that isn't gathering for a skill (those
-- are the steps this very rule adds: looking past them keeps it from
-- flipping on and off).
function SP.NextRealStep(plan)
    for _, s in ipairs(plan or {}) do
        local key = s.goal and s.goal.key or ""
        if not (type(key) == "string" and key:find("^skill:")) then return s end
    end
    return nil
end
-- Before you leave (0.35.283). "One of our aims was to be high enough to do
-- everything in the next zone." When your next step is in another zone, what
-- grows THERE counts too: the easiest herb there that's beyond you sets the
-- skill to reach, and the step is to gather here (what you can) first.
-- Pure: the map your route takes you to next when it's another zone than
-- yours; nil when the next step is in your zone (or unknown).
--   zoneOf(map) -> the zone a map belongs to.
function SP.AheadMap(hereMap, nextMap, zoneOf)
    if not (hereMap and nextMap) then return nil end
    local a, b = zoneOf(hereMap), zoneOf(nextMap)
    if not (a and b) or a == b then return nil end
    return b
end

-- The nodes of a profession that grow on the map you're on: { { name, skill } }.
local nodesHereCache = {}
-- map: another map than the one you're on (the zone you're headed for).
-- (26.53.68) rest: called between two kinds, by who works this out over frames (WhereNext.lua: P.Spread's breathe).
function SP.NodesHere(prof, map, rest)
    local other = map ~= nil and map ~= here()
    map = map or here()
    if not map then return {} end
    local key = prof .. ":" .. map
    if nodesHereCache[key] then return nodesHereCache[key] end
    local out = {}
    for name, nd in ns:Each("gatherNode") do
        if nd.prof == prof then
            local names = {}
            for i = 1, #(nd.objects or {}) do names[i] = name end
            local ok, pts, onMap
            if other then ok, pts, onMap = pcall(SP.ObjectPointsOn, nd.objects, names, map)
            else ok, pts, onMap = pcall(objectPoints, nd.objects, names) end
            if ok and onMap and pts and #pts > 0 then out[#out + 1] = { name = name, skill = nd.skill or 1 } end
            if rest then rest(); other = map ~= here() end   -- (you may have crossed into another zone meanwhile)
        end
    end
    -- (Kept only once Questie's data is there to ask.)
    if ns.quests.QuestieDB and ns.quests.QuestieDB() then nodesHereCache[key] = out end
    return out
end

-- Only the points on the continent you stand on: a trainer or vendor across
-- the sea is no stop while you level here (a flight or boat isn't a detour
-- worth sending you on for a recipe). Unknown continent (no position yet):
-- nothing is dropped.
local function sameContinent(pts)
    local p = playerPoint()
    local mine = p and p.cont
    if not mine then return pts end
    local out = {}
    for _, pt in ipairs(pts or {}) do
        local c = pt.cont
        if not c and pt.map and ns.nav and ns.nav.ToWorld then c = ns.nav:ToWorld(pt.map, pt.x, pt.y) end
        if not c or c == mine then out[#out + 1] = pt end
    end
    return out
end
SP._sameContinent = sameContinent  -- for /flow test

local function npcPoints(names)
    if ns.quests.NPCsByName then ns.quests:NPCsByName(names) end
    local map, mine, all = here(), {}, {}
    for _, n in ipairs(names or {}) do
        for _, pt in ipairs(ns.places:Points(n)) do
            pt.npc = n   -- (26.53.42: who stands there, so a step can name the one the route goes to: TrainStop.lua)
            if pt.map == map then mine[#mine + 1] = pt end
            all[#all + 1] = pt
        end
    end
    all = sameContinent(all)
    mine = sameContinent(mine)
    return #mine > 0 and mine or all, #mine > 0, all
end

-- What an item costs at a vendor (copper): the price you last saw there,
-- else the guide's estimate. Buy steps carry it as `cost`, so the route
-- lists them as blocked until you can pay (Nav.lua).
function SP.Price(id)
    local seen = ns.db.prices and ns.db.prices[id]
    if seen then return seen end
    local s = src(id)
    return s and s.price
end

local function recordPrices()
    -- (0.35.535: through ns.api.MerchantItem: GetMerchantItemInfo isn't on this
    -- client, so nothing was ever recorded here.)
    local A = ns.api
    if not (A and A.MerchantItem) then return end
    ns.db.prices = ns.db.prices or {}
    for i = 1, A.MerchantCount() do
        local it = A.MerchantItem(i)
        if it and it.price > 0 then ns.db.prices[it.id] = math.ceil(it.price / math.max(it.stack or 1, 1)) end
    end
end
ns:On("MERCHANT_SHOW", function() ns.perf.Later(0.3, function() pcall(recordPrices) end) end)

-- Who sells an item, by Questie: { { name, spawns, faction } }. (26.52.38) Read once a session: Questie builds an
-- item and every one of its sellers anew each time it's asked, dozens for a common spice, and the plan asked at
-- every gather ("First Aid: sellers' places", 11 of its 22 ms). Kept only once Questie has everything, and what
-- depends on you (your side, your map, your continent) is still worked out each time.
SP.sellers = {}
function SP.SellersOf(itemId)
    local kept = SP.sellers[itemId]
    if kept then return kept end
    local out = {}
    local item = ns.quests:QuestieGet("GetItem", itemId)
    for _, id in ipairs(item and item.vendors or {}) do
        local npc = ns.quests:QuestieGet("GetNPC", id)
        if npc and npc.spawns then out[#out + 1] = { name = npc.name, spawns = npc.spawns, faction = npc.friendlyToFaction } end
    end
    local questie = ns:Get("questSource", "questie")
    if item and questie and questie.available() then SP.sellers[itemId] = out end
    return out
end
local function vendorPoints(itemId)
    local spawns, names = {}, {}
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local friendly = ns.places and ns.places.FriendlyTo
    for _, npc in ipairs(SP.SellersOf(itemId)) do
        -- Only vendors who'll sell to you: the other faction's would send you
        -- across the world to someone who attacks you.
        if not (friendly and not friendly(npc.faction, mine)) then
            spawns[#spawns + 1] = npc.spawns; names[#names + 1] = npc.name
        end
    end
    local pts, onMap = spawnPoints(spawns)
    -- (26.53.11) And the vendors whose window said they sell it (Sellers.lua), yours or another player's.
    local named, mapNow = {}, here()
    for _, n in ipairs(names) do named[n] = true end
    for _, s in ipairs(ns.sellers.Known(itemId)) do
        if not named[s.name] then
            names[#names + 1] = s.name
            pts[#pts + 1] = { map = s.map, x = s.x, y = s.y }
            onMap = onMap or s.map == mapNow
        end
    end
    -- (4th: every place, the ones across the sea too: a crossing gets you there.)
    return sameContinent(pts), onMap, names, pts
end

-- Pure: where to buy it: on this continent, else anywhere (a crossing gets
-- you there). 0.35.495: "blocked, Flow doesn't know who sells Recipe:
-- Curiously Tasty Omelet": its sellers for the Horde are across the sea, and
-- only the profession books looked there (0.35.386).
function SP.PickPoints(here, everywhere)
    if #(here or {}) == 0 and everywhere and #everywhere > 0 then return everywhere end
    return here or {}
end
local function vendorAnywhere(itemId)
    local pts, onMap, sellers, everywhere = vendorPoints(itemId)
    return SP.PickPoints(pts, everywhere), onMap, sellers
end

-- Cooking fires: you can make one anywhere (Basic Campfire) only with Simple
-- Wood AND Flint and Tinder in your bags; otherwise Flow plans the cooking at
-- a real fire: the cooking trainers cook by one (Tomas in Goldshire's inn).
local FLINT = 4471
function SP.CanCampfire()
    return A.SpellInfo("Basic Campfire") ~= nil and count(SIMPLE_WOOD) > 0 and count(FLINT) > 0
end
-- Where a station stands: every forge, anvil or fire Flow has seen work
-- for you (Actions.lua learns them when a recipe's "Requires Forge" is met),
-- plus the trainers that work by one (anvils and forges by the
-- blacksmiths, a fire by the cooks). All of them, in every zone: the route
-- picks the one quickest to reach, flights counted (Planner: air), not the
-- nearest of this zone's few.
SP.STATION_KINDS = { forge = { forge = true }, anvil = { anvil = true, forge = true }, fire = { fire = true } }
function SP.LearnedStationPoints(station, learned)
    local kinds, out = SP.STATION_KINDS[station], {}
    if not kinds then return out end
    for _, s in ipairs(learned or {}) do
        if kinds[s.kind] and s.cont and s.wx then
            -- (a copy: the route marks its points; these are saved)
            out[#out + 1] = { cont = s.cont, wx = s.wx, wy = s.wy, map = s.map, x = s.x, y = s.y, learned = true }
        end
    end
    return out
end
local function stationPoints(station)
    local trainers
    if station == "fire" then
        if SP.CanCampfire() then return nil end   -- make one where you stand
        trainers = "Cooking"
    elseif station == "anvil" or station == "forge" then
        trainers = "Blacksmithing"
    else
        return nil
    end
    local learned = ns.db.actions and ns.db.actions.stations
    local pts = SP.LearnedStationPoints(station, learned)
    local _, _, all = npcPoints(ns.places:TrainersFor(trainers))
    for _, pt in ipairs(all) do pts[#pts + 1] = pt end
    return pts
end

-------------------------------------------------------------------------------
-- Skill-up maths
-------------------------------------------------------------------------------

-- Chance of a skill point per craft at `rank`. The colour your profession
-- window showed wins when Flow saw it at this same skill.
-- (26.51.37: one table for SkillPlan and HeldMats, H.CHANCE.)
SP.CHANCE = { optimal = 1, medium = 0.6, easy = 0.2, trivial = 0 }
local CHANCE = SP.CHANCE
local function chance(prof, step, rank)
    local known, seenRank = ns.recipes:Known(prof)
    local r = known and known[step.recipe]
    if r and seenRank == math.floor(rank) and CHANCE[r.diff] then return CHANCE[r.diff] end
    if rank < step.learn then return 0 end
    if rank < step.yellow then return 1 end
    if rank < step.green then return 0.6 end
    if rank < step.grey then return 0.2 end
    return 0
end
SP.Chance = chance   -- (26.53.103: how much of a material is kept is counted with it too, PlanKeeps.lua)

-- What one of an item costs (copper): the auction house price Flow last saw,
-- else a vendor's price, else what a vendor pays you for it (a low guess,
-- but it still ranks rare materials above common ones). nil: no idea.
function SP.MatCost(id)
    local ok, ah = pcall(function() return ns.auction and ns.auction:PriceAt(id) end)   -- (your own side's, wherever you stand)
    if ok and ah and ah > 0 then return ah end
    local v = SP.Price(id)
    if v and v > 0 then return v end
    -- (ns.api.ItemInfo: some item globals are gone on Forever.)
    local ok2, sell = pcall(function() return A.ItemInfo and select(11, A.ItemInfo(id)) end)
    if ok2 and sell and sell > 0 then return sell end
end

-- The recipes that still give skill, cheapest materials per skill point
-- first. `known`: what your profession window showed (recipes:Known);
-- costOf(itemID) -> copper or nil (SP.MatCost unless given).
-- -> { { recipe, item, reagents, diff, cost, perPoint, unpriced } }
function SP.CheapSkillUps(known, costOf)
    costOf = costOf or SP.MatCost
    local out = {}
    for name, r in pairs(known or {}) do
        local c = type(r) == "table" and CHANCE[r.diff] or 0
        if c > 0 and r.reagents and next(r.reagents) and not r.partial then
            local cost, unpriced = 0, false
            for id, q in pairs(r.reagents) do
                local p = costOf(id)
                if p then cost = cost + p * q else unpriced = true end
            end
            out[#out + 1] = { recipe = name, item = r.item, reagents = r.reagents, diff = r.diff,
                              cost = cost, perPoint = cost / c, unpriced = unpriced or nil }
        end
    end
    table.sort(out, function(a, b)
        if (a.unpriced or false) ~= (b.unpriced or false) then return not a.unpriced end
        if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end
        return a.recipe < b.recipe
    end)
    return out
end

-- The recipes you can make right now from your bags that still give skill,
-- most expected skill points first. Points = how many you can make x the
-- chance each gives a point (it ignores colours shifting as you climb).
-- Ranked by whole points, and on a tie the surer recipe first: orange gives
-- a point every time, while 2 yellows can give none (owner made 2 yellow
-- Copper Chain Pants, listed above 2 orange belts, and got nothing).
-- bagsOf(itemID) -> count (tests); default: your bags. skip(recipe, its row) -> true: not this one (26.53.11: its
-- materials wait for a better recipe, BetterRecipe.lua BR.Skipper).
-- -> { { recipe, item, reagents, diff, count, points, chance } }
function SP.MakeNowSkillUps(known, bagsOf, skip)
    bagsOf = bagsOf or count
    local out = {}
    for name, r in pairs(known or {}) do
        local c = type(r) == "table" and CHANCE[r.diff] or 0
        if c > 0 and r.reagents and next(r.reagents) and not r.partial and not (skip and skip(name, r)) then
            local n
            for id, q in pairs(r.reagents) do
                local can = q > 0 and math.floor((bagsOf(id) or 0) / q) or 0
                n = n and math.min(n, can) or can
            end
            if n and n > 0 then
                out[#out + 1] = { recipe = name, item = r.item, reagents = r.reagents, diff = r.diff,
                                  count = n, points = n * c, chance = c }
            end
        end
    end
    table.sort(out, SP.PointsFirst)
    return out
end
function SP.PointsFirst(a, b)
    local pa, pb = math.floor(a.points + 1e-9), math.floor(b.points + 1e-9)
    if pa ~= pb then return pa > pb end
    if a.chance ~= b.chance then return a.chance > b.chance end
    if a.points ~= b.points then return a.points > b.points end
    return a.recipe < b.recipe
end

local function matUnits(step)
    local n = 0
    for _, q in pairs(step.mats or {}) do n = n + q end
    return math.max(n, 1)
end

-- A step your faction can use (a guide step may name one: its recipe or
-- meat is only sold or found on that side).
local function forYou(s)
    if not s.faction then return true end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    return not mine or mine == s.faction
end

-- The guide's own path: the steps it says to use at this skill (`use =
-- { from, to }`, from public levelling guides). Only where the guide says
-- nothing does any recipe that still gives skill count, so the plan never
-- grinds a recipe on to grey when the proven path has moved on (owner: 105
-- Charred Wolf Meat for Cooking 62 -> 100).
-- `use` is one range or a list of them ({ { 110, 125 }, { 140, 160 } }).
local function inUse(use, rank)
    if type(use[1]) == "table" then
        for _, u in ipairs(use) do if rank >= u[1] and rank < u[2] then return true end end
        return false
    end
    return rank >= use[1] and rank < use[2]
end
local function onPath(steps, rank)
    local out, any = {}, false
    for _, s in ipairs(steps) do
        if s.use and forYou(s) then
            any = true
            if inUse(s.use, rank) then out[#out + 1] = s end
        end
    end
    if #out > 0 then return out end
    if any then
        -- Past what the guide covers, or a gap: whatever still gives skill.
        local rest = {}
        for _, s in ipairs(steps) do if forYou(s) then rest[#rest + 1] = s end end
        return rest
    end
    return steps
end
SP._onPath = onPath

-- Expected crafts per step to go from rank to target: at each point, of the
-- steps the guide uses there, the one with the most skill per material. When
-- two are as good (Charred Wolf Meat, Roasted Boar Meat), the one whose
-- materials are in your bags wins, so what you already carry gets used before
-- anything is farmed.
-- `have` (optional): item ID -> count in bags; defaults to your bags.
local simulate
function simulate(prof, steps, rank, target, have)
    local crafts, order, spans = {}, {}, {}   -- spans: step -> { from, to } skill it covers
    local left = {}
    local function bag(id)
        if left[id] == nil then left[id] = (have and have[id]) or (not have and free(id)) or 0 end
        return left[id]
    end
    local function canMake(s)
        for id, q in pairs(s.mats or {}) do if bag(id) < q then return false end end
        return true
    end
    local guard = 0
    local function pick(cands)
        local best, bestV, bestC, bestHave
        for _, s in ipairs(cands) do
            local c = chance(prof, s, rank)
            local v = c / matUnits(s)
            local h = canMake(s)
            if c > 0 and forYou(s) and (not bestV or v > bestV or (v == bestV and h and not bestHave)) then
                best, bestV, bestC, bestHave = s, v, c, h
            end
        end
        return best, bestC, bestHave
    end
    while rank < target and guard < 2000 do
        guard = guard + 1
        local path = onPath(steps, rank)
        local best, bestC, bestHave = pick(path)
        -- The guide's step for here gives nothing (grey early in your game):
        -- any recipe that still does.
        if not best and path ~= steps then best, bestC, bestHave = pick(steps) end
        if not best then break end
        if not crafts[best] then crafts[best] = 0; order[#order + 1] = best; spans[best] = { math.floor(rank) } end
        crafts[best] = crafts[best] + 1
        if bestHave then for id, q in pairs(best.mats or {}) do left[id] = bag(id) - q end end
        rank = rank + bestC
        spans[best][2] = math.min(math.floor(rank + 1e-9), target)
    end
    return crafts, order, rank >= target, spans
end

-- Materials that stand in for `id`: dropped materials of other steps that
-- skill up exactly like the step using `id` (same colours, one material each).
-- `id` itself comes first.
function SP.Alternatives(steps, id)
    local mine
    for _, s in ipairs(steps or {}) do
        if s.mats and s.mats[id] then mine = s break end
    end
    local out = { id }
    if not mine then return out end
    local function single(s)
        local only, n = nil, 0
        for mid in pairs(s.mats or {}) do only = mid; n = n + 1 end
        return n == 1 and only or nil
    end
    if not single(mine) then return out end
    for _, s in ipairs(steps) do
        local other = single(s)
        local os = other and src(other)
        if s ~= mine and other and other ~= id and os and os.drops
            and s.learn == mine.learn and s.yellow == mine.yellow and s.green == mine.green and s.grey == mine.grey then
            out[#out + 1] = other
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Drop rates: how many kills a dropped material really takes. Starts from the
-- guide's rough rate and moves to yours as you loot those mobs.
-------------------------------------------------------------------------------

local PRIOR_KILLS = 5           -- how much the guide's rate counts, in kills
local DEFAULT_RATE = 0.4

function SP.DropRate(id)
    local s = src(id)
    local prior = (s and s.rate) or DEFAULT_RATE
    local d = ns.db.crafting.drops and ns.db.crafting.drops[id]
    local kills, got = d and d.kills or 0, d and d.got or 0
    return (got + prior * PRIOR_KILLS) / (kills + PRIOR_KILLS), kills
end

-- Looting a mob that's listed as dropping a material: one kill for each such
-- material, and one "got" for each that was in the loot. Once per corpse.
local lastCorpse
function SP.RecordLoot(mob, guid, looted)
    -- (In a group the game hides a corpse's name and ID: comparing a hidden
    -- value is an error, 0.35.209. Nothing to count then.)
    mob, guid = A.Safe(mob), A.Safe(guid)
    if type(mob) ~= "string" or (guid and guid == lastCorpse) then return end
    lastCorpse = guid
    ns.db.crafting.drops = ns.db.crafting.drops or {}
    local lower = mob:lower()
    for id, s in ns:Each("itemSource") do
        if type(id) == "number" and s.drops then
            for _, n in ipairs(s.drops) do
                if n:lower() == lower then
                    local d = ns.db.crafting.drops[id] or { kills = 0, got = 0 }
                    ns.db.crafting.drops[id] = d
                    d.kills = d.kills + 1
                    if looted[id] or (s.name and looted[s.name:lower()]) then d.got = d.got + 1 end
                    break
                end
            end
        end
    end
end

ns:On("LOOT_OPENED", function() pcall(function()
    if not (UnitExists("target") and UnitIsDead("target")) then return end
    local looted = {}
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local link = GetLootSlotLink and GetLootSlotLink(slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then looted[id] = true end
        local _, name = GetLootSlotInfo(slot)
        if name then looted[name:lower()] = true end
    end
    SP.RecordLoot(A.Safe and A.Safe(UnitName("target")) or UnitName("target"), UnitGUID("target"), looted)
end) end)

-------------------------------------------------------------------------------
-- Targets: quests first, then planned professions behind your level.
-------------------------------------------------------------------------------


-- The skill a profession goes to: what's right for your level (75 by level 10, 300 by 60), or what its aim says.
-- (Fishing on "Enough for the zone I'm in" has no number here: FishZone.lua has the water's. It had marks of its own by level
-- until 26.53.206, which said nothing of the zone.)
-- (0.35.1026) A profession on "Level it fast" (ProfChoice.lua): as high as its trainer lets you now (300
-- at most; the cap below is applied by the callers), not your level's pace: "just get me levelled".
SP.FAST_TARGET = 300
function SP.Pace(prof, level)
    if ns.profFocus and ns.profFocus.Picked(prof) then return ns.profFocus.TARGET end   -- (professions mode: to 300)
    -- (26.53.98: "Push to the cap" with the buying tick on; with "Keep pace" it buys up to your level's skill, below.)
    if ns.profChoice and prof and ns.profChoice.IsFast(prof) and ns.craftAim.Get(prof) == "cap" then return SP.FAST_TARGET end
    local g = prof and ns:Get("profGuide", prof)
    if g and g.aims and ns.craftAim.Get(prof) == "cap" then   -- (26.53.172: Fishing)
        local _, max = A.Skill(prof)
        return type(max) == "number" and max > 0 and max or SP.FAST_TARGET
    end
    return A.ProfessionTarget(level)
end
-- The errands' own skill-up step (Goals.lua, at a spot they know): the skill to go to, or nil: none. A profession with an aim has its
-- steps from here alone (SP:Targets): the lake in Elwynn Forest was one all the same (26.53.206).
function SP.Errand(prof, level)
    local rank, max = A.Skill(prof)
    if not rank or rank >= max or ns.craftAim.Has(prof) then return nil end
    local want = SP.Pace(prof, level)
    return rank + 10 < want and not SP:Handles(prof) and want or nil
end
-- What Flow Improvements says of a profession well behind its aim ({ name, rank, unsure }), or nil. (26.53.172: by the number of
-- the aim you chose, the one the steps go to; on "Not now" nothing. 26.53.206: by the zone's water where that's the aim.)
-- -> words, and what it's hidden as when that isn't its words
function SP.Behind(p, level)
    local aims = ns.craftAim.Has(p.name)
    if p.unsure or aims and ns.profChoice.IsNotNow(p.name) then return nil end
    if aims and ns.craftAim.Get(p.name) == ns.fishZone.AIM and not ns.profFocus.Picked(p.name) then return ns.fishZone.Words(p.rank), ns.fishZone.HIDE end
    local want = SP.Pace(p.name, level)
    if p.rank + 15 >= want then return nil end
    if aims and ns.profChoice.GATHER[p.name] and ns.craftAim.Get(p.name) == "cap" and not ns.profFocus.Picked(p.name) then
        return string.format("%s is %d; your training cap is %d", p.name, p.rank, want)
    end
    return string.format("%s is %d; aim for about %d at level %d", p.name, p.rank, want, level)
end
function SP:Targets()
    -- Professions switched off (map list, arrow menu): no profession steps at all,
    -- not even for quests that ask for a skill, nor tools to buy.
    if not ns.nav:Includes("professions") then return {} end
    local out = {}
    -- (26.52.3) Professions mode (ProfFocus.lua): the ticked ones, to 300, as steps in their own right
    -- (not "optional": nothing else is on the route). One you don't have yet is the errands' "Learn"
    -- step, or listed here as locked when Flow knows no trainer.
    local PF = ns.profFocus
    if PF and PF.On() then
        for _, p in ipairs(PF.Plan()) do
            if A.Skill(p.name) or #ns.places:TrainersFor(p.name) == 0 then out[p.name] = { target = PF.TARGET, mode = true } end
        end
        return out
    end
    for _, q in ipairs(ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        for _, o in ipairs(q.objectives or {}) do
            local prof, n = SP.ParseObjective(o.text)
            if prof and not o.finished and (not out[prof] or out[prof].target < n) then
                out[prof] = { target = n, quest = q.title, required = true }
            end
        end
    end
    if ns.nav:Includes("professions") then
        local level = UnitLevel("player")
        for _, p in ipairs(ns:ActiveProfessionPlan() or {}) do
            local g = ns:Get("profGuide", p.name)
            local rank = A.Skill(p.name)
            local want = SP.Pace(p.name, level)
            -- Gathering behind your level is the errands' optional skill-up step.
            -- A craft plan starts when you're 10+ behind and then holds until
            -- you reach its target (it used to vanish once you were within
            -- 10, halfway through crafting, so you didn't know when to stop).
            local active = ns.db.crafting.active or {}
            ns.db.crafting.active = active
            -- Gathering: what grows where you are and is beyond you.
            if g and g.kind == "gather" and g.spots and rank and not out[p.name] then
                local okN, need = pcall(function() return SP.ZoneNeed(rank, SP.NodesHere(p.name)) end)
                -- What's beyond you HERE: gathered on the way, behind your quests
                -- (0.35.285: "I'm not ready to leave the area: that should be
                -- bumped down so I'm doing the actual quests"): optional, so the
                -- route only takes it in when it's near the way you're going.
                if okN and need then out[p.name] = { target = need.skill, zone = need.name, optional = true } end
                -- Nothing here is beyond you: the zone your route goes to next.
                -- That one comes first, before you leave ("if they're about to
                -- leave the area, that's when it should focus on their skills").
                local nextStep = ns.nav and ns.nav.plan and SP.NextRealStep(ns.nav.plan)
                if not out[p.name] and nextStep and ns.nav.ZoneOf then
                    local pt = nextStep.point
                    local ahead = SP.AheadMap(here(), pt and pt.map, ns.nav.ZoneOf)
                    if ahead then
                        local okA, needA = pcall(function() return SP.ZoneNeed(rank, SP.NodesHere(p.name, ahead)) end)
                        if okA and needA then
                            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(ahead)
                            out[p.name] = { target = needA.skill, zone = needA.name, ahead = info and info.name or "the next zone" }
                        end
                    end
                end
            end
            -- (0.35.720) "Push to the cap" (CraftAim.lua): the target is your training cap, and the plan
            -- keeps going there (gathering and buying included).
            local aim = ns.craftAim and ns.craftAim.Get(p.name)
            local _, cap = A.Skill(p.name)
            -- (26.53.172) Fishing too, once it has an aim past the zone's water.
            local aims = g and g.aims
            local climbs = g and (g.kind == "craft" or aims and aim ~= aims[1])
            -- (26.53.209) "Enough for the zone I'm in": only while its water asks more than you have, by the line in Flow Improvements.
            if aims and rank and not out[p.name] and aim == ns.fishZone.AIM then out[p.name] = ns.fishZone.Target(rank, cap) end
            if climbs and rank and not out[p.name] and aim == "cap" and type(cap) == "number" and cap > rank then
                -- (26.53.98: bought for, it plans on past the cap, the next tier's training too, as "Level it fast" did.)
                out[p.name] = { target = ns.profChoice.IsFast(p.name) and math.max(cap, want) or cap, optional = true, aim = "cap" }
            end
            if climbs and rank and not out[p.name] then
                if rank + 10 < want then
                    out[p.name] = { target = want, optional = true }
                    active[p.name] = want
                elseif active[p.name] and rank < active[p.name] then
                    out[p.name] = { target = active[p.name], optional = true }
                else
                    active[p.name] = nil
                end
            end
        end
    end
    return out
end

-- Professions whose steps come from here (Goals.lua skips its own skill-up).
local handled = {}
function SP:Handles(prof)
    if handled[prof] then return true end
    local ok, t = pcall(SP.Targets, SP)
    return ok and t[prof] ~= nil or false
end

-------------------------------------------------------------------------------
-- Steps
-------------------------------------------------------------------------------

local function why(t, prof, rank)
    if t.water then return string.format("%s %d -> %d, for the water in %s", prof, rank, t.target, ns.fishZone.Name(t.water.zone)) end
    if t.quest then return string.format("%s: %s %d -> %d", t.quest, prof, rank, t.target) end
    return string.format("%s %d -> %d (%s)", prof, rank, t.target, t.mode and "professions mode" or "right for your level")
end

-- Pure: why a profession step is on the route, for its card (WhyHere.lua). t: SP:Targets' entry; rank: yours now.
function SP.Because(t, prof, rank)
    if t.quest then return string.format("Your quest %s asks for %s %d.", t.quest, prof, t.target) end
    if t.mode then return string.format("You're levelling %s: professions mode is on.", prof) end
    if t.water then return ns.fishZone.Why(t, rank) end
    local now = type(rank) == "number" and string.format(" (you have %d)", rank) or ""
    if t.aim == "cap" then return string.format("You're taking %s to its cap, %d%s.", prof, t.target, now) end
    if t.zone and t.ahead then return string.format("Your %s is short of the %d that %s in %s takes%s.", prof, t.target, t.zone, t.ahead, now) end
    if t.zone then return string.format("Your %s is short of the %d that %s here takes%s.", prof, t.target, t.zone, now) end
    return string.format("It's for your %s: %d is right for your level%s.", prof, t.target, now)
end

local watched = {}  -- item IDs whose counts change the plan

-- The next skill tier: how you learn it, and whether you can now.
-- Journeyman (cap 75 -> 150) needs level 10 and skill 50, Expert (150 -> 225)
-- level 20 and 125, Artisan (225 -> 300) level 35 and 200: the trainer teaches
-- it from 25 below the cap, so it goes on the route then, not once you're stuck.
-- Cooking, First Aid and Fishing learn Expert from a book and Artisan from a
-- quest; everything else from its trainer.
SP.TIER_LEVEL = { [75] = 10, [150] = 20, [225] = 35 }
local TIER_NAME = { [75] = "Journeyman", [150] = "Expert", [225] = "Artisan" }
local TIER_BOOK = { Cooking = 16072, ["First Aid"] = 16084, Fishing = 16083 }
-- Clamlette Surprise; Triage (Horde, Alliance); Nat Pagle, Angler Extreme.
local TIER_QUEST = { Cooking = { 6610 }, ["First Aid"] = { 6622, 6624 }, Fishing = { 6607 } }
--
-- What the trainer itself says wins over those numbers: each time you open a
-- profession trainer, Flow reads what the next tier asks for and what it
-- costs (Trainer.lua, kept per character in ns.db.prof.tierSeen) and goes by
-- that from then on. Read on WoW: Forever on 2026-11-13: "Journeyman
-- Herbalism: asks for Herbalism 50; costs 500" (5 silver), no level asked:
-- classic's skill rule holds here.
--
-- A tier has a PRICE, and that was the trouble behind "Journeyman Skinning
-- ... I don't have it, but it is taking me there": the skill was there (58),
-- the 5 silver wasn't (2s 30c), and Flow sent the route to the trainer
-- anyway. The step now carries the price (SP.TierCost), so the route waits
-- until you can pay, as it does for your class trainer. (0.35.173 blamed the
-- profession list and 0.35.174 a level rule; both were wrong.)
--   seen: { cap, level, skill, cost, category, atLevel, atRank } as read at
--         the trainer for this cap, or nil / false (never looked).
--   -> { name, cap, level, skill, cost, how = "trainer" | "book" | "quest", book, quests, ready, wait } or nil
function SP.TierName(max) return max and TIER_NAME[max] or nil end
-- Pure: the line Flow Improvements shows for a tier you can learn now. It
-- says how (0.35.386: "it's telling me to learn Expert First Aid, but I went
-- to the trainer in Thunder Bluff and I can't learn it": that tier is a book).
--   book: the book's name; sellers: who sells it ({ names })
function SP.TierAdvice(prof, rank, max, tier, book, sellers)
    local what = tostring(tier.name) .. " " .. tostring(prof)
    local head = rank >= max and string.format("%s is capped at %d", prof, max) or string.format("%s %d of %d", prof, rank, max)
    if tier.how == "book" then
        local who = (sellers and #sellers > 0) and (" from " .. table.concat(sellers, " or ")) or ""
        return string.format("%s: %s is a book, not at a trainer: buy %s%s", head, what, tostring(book or "its book"), who)
    elseif tier.how == "quest" then
        return string.format("%s: %s is taught by a quest, not at a trainer", head, what)
    end
    return rank >= max and string.format("%s: learn %s", head, what) or string.format("%s: you can learn %s now", head, what)
end
-- The book of a tier and who sells it to you: name, { sellers }.
function SP.TierBook(tier)
    if not (tier and tier.book) then return nil, {} end
    local _, _, sellers = vendorPoints(tier.book)
    return itemName(tier.book), sellers or {}
end
function SP.TierSeen(prof, max)
    local s = ns.db and ns.db.prof and ns.db.prof.tierSeen and ns.db.prof.tierSeen[prof]
    return (s and s.cap == max) and s or nil
end
-- What a trainer charges for the tier after this cap, in copper: what this
-- profession's trainer said, else what any profession's trainer said for the
-- same tier (they charge alike), else the one price Flow has seen for itself
-- (Journeyman, 5 silver). nil: not known, so nothing to wait for.
--   seenAll: ns.db.prof.tierSeen ({ [profession] = { cap, cost } })
SP.TIER_COST = { [75] = 500 }
function SP.TierCost(prof, max, seenAll)
    local mine = seenAll and seenAll[prof]
    if mine and mine.cap == max and (mine.cost or 0) > 0 then return mine.cost end
    for _, s in pairs(seenAll or {}) do
        if s.cap == max and (s.cost or 0) > 0 then return s.cost end
    end
    return SP.TIER_COST[max]
end
function SP.Tier(prof, rank, max, level, seen)
    if not (rank and max and max > 0 and max < 300) then return nil end
    local t = { name = TIER_NAME[max] or "next", cap = max, level = SP.TIER_LEVEL[max] or 0, skill = max - 25 }
    if max == 150 and TIER_BOOK[prof] then t.how, t.book = "book", TIER_BOOK[prof]
    elseif max == 225 and TIER_QUEST[prof] then
        -- (The Artisan quests ask for the cap itself, 225, not 25 below it.)
        t.how, t.quests, t.skill = "quest", TIER_QUEST[prof], max
    else t.how = "trainer" end
    if seen and t.how == "trainer" then
        if (seen.level or 0) > 0 then t.level = seen.level end
        if (seen.skill or 0) > 0 then t.skill = seen.skill end
        if (seen.cost or 0) > 0 then t.cost = seen.cost end
        t.seen = true
    end
    t.ready = rank >= t.skill and (level or 0) >= t.level
    -- Red at the trainer although the level and skill it named were met:
    -- something else is in the way. Not on the route again until you've
    -- gained a level or five skill points since.
    if t.ready and seen and t.how == "trainer" and seen.category == "unavailable"
        and (level or 0) <= (seen.atLevel or 0) and rank < (seen.atRank or 0) + 5 then
        t.ready, t.wait = false, "it was red at the trainer"
    end
    return t
end

-- Where a quest's giver stands, from Questie: points (nil if unknown), the
-- giver's name and the quest.
local function questGiver(id)
    local Q = ns.quests
    local q = Q:QuestieGet("GetQuest", id)
    local giver = q and q.Starts and q.Starts.NPC and q.Starts.NPC[1]
    local npc = giver and Q:QuestieGet("GetNPC", giver)
    if not (npc and npc.spawns) then return nil, nil, q end
    return spawnPoints({ npc.spawns }), npc.name, q
end

-- The route step that learns the next tier (key "train:<prof>"), once you
-- can: the trainer, the book (buy it, then read it) or the quest's giver.
-- nil while you can't yet, or while the quest is already in your log.
-- deps: the craft steps past your cap wait for it.
function SP.TierGoal(prof, level, optional)
    local rank, max = A.Skill(prof)
    local tier = SP.Tier(prof, rank, max, level, SP.TierSeen(prof, max))
    if not (tier and tier.ready) then return nil, tier end
    local key, title = "train:" .. prof, tier.name .. " " .. prof
    local why = string.format("%s %d of %d: %s raises the cap to %d.", prof, rank, max, title, max + 75)
    -- (cost: what a trainer charges for this tier; the route waits until you can pay.
    -- A book or a quest has its own price or none.)
    local cost = tier.how == "trainer" and SP.TierCost(prof, max, ns.db and ns.db.prof and ns.db.prof.tierSeen) or nil
    local base = { key = key, title = title, optional = optional, weight = optional and 1.4 or 1.0, cost = cost,
        because = string.format("Your %s is at %d of %d, and %s raises the cap.", prof, rank, max, title) }
    local function goal(g)
        for k, v in pairs(base) do if g[k] == nil then g[k] = v end end
        return g
    end
    if tier.how == "book" then
        local id = tier.book
        watched[id] = true
        local name = itemName(id)
        if count(id) > 0 then
            return goal({ kind = "skill", points = { playerPoint() }, anywhere = true,
                          icon = BAG_ICON, useItem = id, reads = true,   -- (26.53.109: the (o) on it in your bags, as on a recipe)
                          text = string.format("Read %s (in your bags): %s", name, title),
                          details = { why, "Right-click it in your bags to learn it." } }), tier
        end
        local pts, _, sellers, everywhere = vendorPoints(id)
        -- (0.35.386: the Horde's seller of Expert First Aid is in Kalimdor; from the
        -- Eastern Kingdoms the step had no place and said "Flow doesn't know who
        -- sells" it, though it does. Across the sea is a place too.)
        if #pts == 0 and everywhere and #everywhere > 0 then pts = everywhere end
        return goal({ kind = "merchant", points = pts, npcs = sellers, cost = SP.Price(id), buys = SP.VendorBuys(id, name),
                      text = string.format("Buy %s: %s", name, title),
                      details = { why, "No trainer teaches it: the book does. Read it once you have it.",
                                  #sellers > 0 and ("Sold by " .. table.concat(sellers, " or ") .. ".") or nil },
                      blockedBy = #pts == 0 and ("Flow doesn't know who sells " .. name) or nil }), tier
    end
    if tier.how == "quest" then
        local Q = ns.quests
        for _, id in ipairs(tier.quests) do
            if Q:IsCompleted(id) or Q:InLog(id) then return nil, tier end
        end
        for _, id in ipairs(tier.quests) do
            local pts, giver, q = questGiver(id)
            local fits = q and (not ns.dungeons or not ns.dungeons.Eligible or ns.dungeons.Eligible(q))
            if fits and giver then
                return goal({ kind = "accept", points = pts, npcs = { giver }, takesQuest = id, takesName = q.name, teaches = prof,   -- (TakeStep.lua; teaches: what it asks for, ShopAhead.lua)
                              text = SP.QuestWords(q.name, giver, title),
                              details = { why, string.format("No trainer teaches it: %s's quest does.", giver) },
                              blockedBy = #pts == 0 and ("Flow doesn't know where " .. giver .. " stands") or nil }), tier
            end
        end
        return goal({ kind = "skill", points = { playerPoint() },
                      text = title .. ": a quest teaches it",
                      details = { why },
                      blockedBy = "Flow needs Questie to find the quest's giver" }), tier
    end
    -- Artisan is taught by one trainer per side (guide `artisan`), not the
    -- city's (Enchanting: Annora, inside Uldaman).
    local g = ns:Get("profGuide", prof)
    local names = (tier.cap == 225 and g and g.artisan) and SP.StepTrainers(prof, { trainer = g.artisan })
        or SP.TeachTier(ns.places:TrainersFor(prof), prof, max)
    return goal(SP.AtTrainer({ details = { why } }, "Train " .. title, names, prof)), tier
end

-- (26.53.42) A step at one of these trainers: it names one, the nearest you can use, not all of them ("Train Artisan
-- Herbalism (nine names)"); the rest are in its tooltip. After the plan it names the one the route goes to (TS.AfterPlan).
-- words: the step's, without the name. -> g
function SP.AtTrainer(g, words, names, prof)
    local placed
    names, placed = ns.places:NearestFirst(names)
    g.points, g.npcs, g.text, g.trainText = npcPoints(names), names, words .. " (trainer)", words
    if placed > 0 then ns.trainStop.Name(g, names[1]) end
    if #g.points == 0 then g.blockedBy = "no known " .. prof .. " trainer" end
    return g
end
-- (26.53.42) Trainers whose window had no line for the tier you were ready for (Trainer.lua TR.ReadTier) don't teach it: left out,
-- unless that leaves none.
function SP.TeachTier(names, prof, max)
    local lacks = ns.db and ns.db.prof and ns.db.prof.tierLacks or nil
    if not lacks then return names end
    local out = {}
    for _, n in ipairs(names) do if not (lacks[n] and lacks[n][prof] == max) then out[#out + 1] = n end end
    return #out > 0 and out or names
end
-- lacks: did this trainer's whole list have no line for it?
function SP.NoteTeaches(name, prof, max, lacks)
    if not name then return end
    local all = ns.db.prof.tierLacks or {}
    ns.db.prof.tierLacks = all
    all[name] = all[name] or {}
    all[name][prof] = lacks and max or nil
    if not next(all[name]) then all[name] = nil end
end

-- The tool a profession needs (guide `tool`: Mining Pick, Blacksmith Hammer,
-- Fishing Pole) when you don't have one: a "Buy a X" step, and X's name so
-- the steps that need it can say "needs a X". Nothing when you have it.
-- Also used for the optional skill-ups in Goals.lua.
function SP:ToolGoal(prof)
    local g = ns:Get("profGuide", prof)
    if not (g and g.tool) or hasTool(prof, g.tool) then return nil, nil end
    local name = itemName(g.tool)
    watched[g.tool] = true
    local pts, _, sellers = vendorAnywhere(g.tool)
    return {
        key = "buy:" .. g.tool, kind = "merchant", points = pts, npcs = sellers, cost = SP.Price(g.tool),
        buys = SP.VendorBuys(g.tool, name),
        title = prof, text = "Buy a " .. name, because = string.format("%s needs one, and you have none.", prof),
        details = { "Needed for " .. prof .. "." },
        blockedBy = #pts == 0 and ("Flow doesn't know who sells a " .. name .. " (try a trade supplies vendor)") or nil,
    }, name
end

-- A lure for a profession that uses one (Fishing: guide `lure`), only when it pays: fish get away where you're going, and
-- it saves more time than buying it takes (26.53.96, FishPlan.lua). "Have me stop and get a bubble or whatever ... And only
-- if I am missing things." It was a Shiny Bauble whenever you carried no lure.
-- place: the profession's own answer to where it goes (registry "profSpots": buy, buyN, lure); nil: asked for here.
function SP:LureGoal(prof, place)
    local g = ns:Get("profGuide", prof)
    if not (g and g.lure) then return nil end
    for _, id in ipairs(ns.actions and ns.actions.LURES or { g.lure }) do watched[id] = true end
    if not place then
        local source, rank, _, unsure = ns:Get("profSpots", prof), A.Skill(prof)
        local ok, res = pcall(source or function() end, rank)
        place = rank and not unsure and ok and res or nil
    end
    local boost, n = place and place.buy, place and place.buyN or 1
    if not boost then return nil end
    local pts, _, sellers = vendorPoints(boost.id)
    if boost.at then pts = { { map = boost.at.map, x = boost.at.x, y = boost.at.y } } end
    if #pts == 0 then return nil end
    return {
        key = "buy:" .. boost.id, kind = "merchant", points = pts, npcs = boost.who and { boost.who } or sellers, cost = boost.price and boost.price * n,
        buys = SP.VendorBuys(boost.id, boost.name, n),
        title = prof, text = string.format("Buy %d %s (lure)", n, boost.name),
        because = place.lure and string.format("Fish would get away in %s. %s", place.where, ns.fishPlan.LureWords(place.lure)) or "Fish would get away where you're going.",
        details = { string.format("On your pole it's %s.", ns.fishSkill.Gain(boost)), "Flow's key puts it on when you're fishing." },
    }
end

-------------------------------------------------------------------------------
-- Chaining professions: fish you'll catch levelling Fishing cook just as well
-- as wolf or boar meat, so they count against the meat Cooking would farm.
-------------------------------------------------------------------------------

local CATCH_PER_POINT = 1   -- low Fishing skill: about one catch per skill point

-- Catches still to come on the way to your Fishing target (0 if Fishing
-- isn't on the plan).
function SP.PlannedCatch(targets)
    local t = targets and targets.Fishing
    local rank, max = A.Skill("Fishing")
    if not (t and rank) or rank >= t.target then return 0 end
    if t.optional then return 0 end   -- (26.53.172: only on your way, by its aim: those fish may never come, and Cooking would wait for them)
    -- (26.52.3: professions mode aims at 300: past your cap none come until you've trained.)
    local to = (t.mode and max and max > 0) and math.min(t.target, max) or t.target
    return math.max(0, math.floor((to - rank) * CATCH_PER_POINT))
end

-- A fished material whose step skills up exactly like the step using `id`.
-- Returns the step, the fish's source entry and its item ID.
function SP.FishAlternative(steps, id)
    local mine
    for _, s in ipairs(steps or {}) do
        if s.mats and s.mats[id] then mine = s break end
    end
    if not mine then return nil end
    for _, s in ipairs(steps) do
        for mid in pairs(s.mats or {}) do
            local ms = src(mid)
            if s ~= mine and ms and ms.fished and s.learn == mine.learn and s.yellow == mine.yellow
                and s.green == mine.green and s.grey == mine.grey then
                return s, ms, mid
            end
        end
    end
end

-- A recipe that's a quest's reward (step `quest = { id, npc }`): accept the
-- quest at its giver. Nothing once it's in your log (the quest's own steps
-- take over) or done.
local function questRecipeStop(s)
    local Q, id = ns.quests, s.quest.id
    if Q:IsCompleted(id) or Q:InLog(id) then return nil end
    local pts, giver, q = questGiver(id)
    giver = giver or s.quest.npc
    if not pts and giver then pts = npcPoints({ giver }) end
    pts = pts or {}
    local who = giver or "its giver"
    local need = q and q.requiredLevel
    local low = need and UnitLevel and (UnitLevel("player") or 0) < need
    return { key = "recipequest:" .. id, kind = "accept", takesQuest = id, takesName = q and q.name, points = pts, npcs = giver and { giver } or nil,
             text = SP.QuestWords(q and q.name, giver, s.recipe .. " plans"),
             details = { string.format("The levelling guides make %s here. No vendor or trainer has it: %s's quest gives it.", s.recipe, who) },
             blockedBy = (low and string.format("needs level %d", need))
                 or (#pts == 0 and ("Flow doesn't know where " .. who .. " stands")) or nil }
end

-- A bought recipe goes on the route once your skill is within this many
-- points of what it needs, not before: "Longjaw Mud Snapper requires 50" and
-- Flow sent a cook at 32 to buy it, then asked to use a recipe the game
-- wouldn't let them learn (0.35.172). Pure: rank nil = unknown, so yes.
SP.BUY_AHEAD = 10
SP.BUY_ALONG = 25   -- (26.53.129: the next one too when the vendor you're going to anyway has it)
function SP.RecipeDue(learn, rank, ahead)
    if not (learn and rank) then return true end
    return rank >= learn - (ahead or SP.BUY_AHEAD)
end

-- Pure: buy a craft's vendor materials now? Only when the craft is
-- otherwise ready: you know the recipe and nothing else is missing.
--   recipeKnown: you can make it; shorts: { [itemID] = how many you lack };
--   fromVendor(id) -> true for what a vendor sells.
function SP.BuyNow(recipeKnown, shorts, fromVendor)
    if not recipeKnown then return false end
    for id, short in pairs(shorts or {}) do
        if short > 0 and not fromVendor(id) then return false end
    end
    return true
end

-- Pure: why a "Make X" step waits on its recipe, in a few words. A recipe
-- you own (bags or bank) never reads "buy ... first" ("I bought it, and Flow
-- tells me to buy the recipe", 0.35.205).
function SP.RecipeWait(inBags, inBank, fromQuest, name, prof, learn, rank, inMail)
    local tooLow = learn and rank and rank < learn
    if inBags then
        return tooLow and string.format("you have the recipe: learn it at %s %d", prof, learn) or "use the recipe in your bags first"
    end
    if inBank then
        return tooLow and string.format("the recipe is in your bank: learn it at %s %d", prof, learn) or ("take " .. name .. " out of your bank first")
    end
    if inMail then return "take " .. name .. " out of your mailbox first" end
    if fromQuest then return "get the plans from the quest first" end
    return "buy " .. name .. " first"
end

-- How many of an item are in your mailbox, or on their way there (BuyLog.lua).
function SP.InMail(id)
    local name = ns.itemName.Known(id)
    return ns.buyLog.MailCount(id, name) + ns.buyLog.Coming(id)
end

-- "Buy Recipe: X" for a bought recipe you don't have (as far as Flow knows).
-- rank: your skill in the profession (nil: not looked at). banked: how many
-- are in your bank (nil: Flow looks).
-- ahead: how many points before you can learn it (nil: SP.BUY_AHEAD).
local function recipeStop(prof, s, known, rank, banked, ahead)
    if not s.recipeItem or (known and known[s.recipe]) then return nil end
    local name = itemName(s.recipeItem)
    watched[s.recipeItem] = true
    if count(s.recipeItem) > 0 then
        -- In your bags but your skill is too low to learn it: nothing to do yet.
        if not SP.RecipeDue(s.learn, rank, 0) then return nil end
        return { key = "use:" .. s.recipeItem, kind = "craft", points = { playerPoint() }, anywhere = true,
                 icon = BAG_ICON, useItem = s.recipeItem,   -- in your bags: the arrow shows a bag
                 text = "Learn " .. s.recipe .. ": use the recipe in your bags" }
    end
    -- In your bank: you own it. ("I bought the recipe, Flow told me to put it
    -- in the bank, and now Flow tells me to stop and buy it", 0.35.203.)
    -- Nothing until you can learn it, then a step at the bank to fetch it.
    banked = banked or SP.BankCount(s.recipeItem)
    if banked > 0 then
        if not SP.RecipeDue(s.learn, rank, 0) then return nil end
        local pts, names = SP.BankerPoints()
        return { key = "bankget:" .. s.recipeItem, kind = "merchant", points = pts, npcs = names, fetch = { [s.recipeItem] = 1 },
                 text = "Bank: take out " .. name,
                 details = { "It's in your bank and your skill is high enough to learn " .. s.recipe .. " now." },
                 blockedBy = #pts == 0 and "Flow doesn't know where a bank is" or nil }
    end
    if s.quest then return questRecipeStop(s) end
    -- (26.53.135) In your mail: this step takes it out (Nav/BuyWays.lua makes it so), whatever your skill.
    if SP.InMail(s.recipeItem) == 0 and not SP.RecipeDue(s.learn, rank, ahead) then return nil end   -- (too early to buy: it waits until you're nearly there)
    local fish = false
    for mid in pairs(s.mats or {}) do
        local ms = src(mid)
        if ms and ms.fished then fish = true end
    end
    local pts, _, sellers = vendorAnywhere(s.recipeItem)
    return { key = "buy:" .. s.recipeItem, kind = "merchant", points = pts, npcs = sellers,
             cost = SP.Price(s.recipeItem), buys = SP.VendorBuys(s.recipeItem, name, 1, prof, s.learn),
             text = "Buy " .. name,
             details = { fish and ("So you can cook what you catch (skip it if you already know " .. s.recipe .. ").")
                             or ("The levelling guides make " .. s.recipe .. " here. A vendor sells it; the trainer doesn't teach it.") },
             blockedBy = #pts == 0 and ("Flow doesn't know who sells " .. name) or nil }
end

-- Who teaches a trained step: its own trainer for your side (`trainer =
-- { Horde = .., Alliance = .. }`, the Triage doctors) or the profession's.
--   -> names, label ("Doctor Gregory Victor" / "First Aid trainer")
function SP.StepTrainers(prof, s)
    local t = s and s.trainer
    if not t then return (ns.places:NearestFirst(ns.places:TrainersFor(prof))), prof .. " trainer" end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    if mine and t[mine] then return { t[mine] }, t[mine] end
    local both = {}
    for _, n in pairs(t) do both[#both + 1] = n end
    table.sort(both)
    return both, table.concat(both, " / ")
end
SP._recipeStop = recipeStop  -- for /flow test
-- Pure: do two buying steps share a seller?
function SP.SameSeller(a, b)
    local has = {}
    for _, n in ipairs(a and a.npcs or {}) do has[n] = true end
    for _, n in ipairs(b and b.npcs or {}) do if has[n] then return true end end
    return false
end

-------------------------------------------------------------------------------
-- Gear you can make: recipes you know whose item would be an upgrade for
-- you (the same verdict as your bags: at least +0.5 score for your levelling
-- role, or another whose set you keep (26.52.123), and wearable at your level). Shown beside the skill plan, never
-- instead of it: the fastest way up stays the route either way.
-------------------------------------------------------------------------------

-- Blacksmithing gear is made at an anvil. (Recipes Flow read from your
-- profession window don't say where; the guide's own steps do.)
local PROF_STATION = { Blacksmithing = "anvil" }
local gainCache = {}      -- item ID -> { gain, role, link, slot } or false (not an upgrade)
local gainRoles           -- the specs it was filled for: other ones (a tick, a role chosen), and it's read again
local pendingItems = {}   -- item IDs the game hadn't loaded: re-plan once it has

-- How much better item `id` is for you than what you wear: gain, role, link,
-- slot; nil when it isn't an upgrade (or you already carry one).
function SP.UpgradeGain(id)
    if not (id and ns.gear) or count(id) > 0 then return nil end
    local roles = ns.keepSets.CountRoles()
    local key = table.concat(roles, ",") .. (roles.placed and "!" or "")
    if key ~= gainRoles then gainRoles = key; wipe(gainCache) end
    local c = gainCache[id]
    if c == nil then
        local link = A.ItemInfo and select(2, A.ItemInfo(id))
        if not link then
            pendingItems[id] = true
            if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            return nil
        end
        c = false
        local cmp = ns.gear:Compare(link)
        local role, gain = ns.keepSets.BestGain(cmp and cmp.canUse and cmp.diffs or nil, roles)
        if role and (cmp.item.minLevel or 0) <= UnitLevel("player") then
            c = { gain, role, link, cmp.item.equipLoc }
        end
        gainCache[id] = c
    end
    if c then return c[1], c[2], c[3], c[4] end
end

-- The best upgrade per slot and spec (26.52.123: your bear set's belt doesn't hide your own) from `cands` ({ recipe, item, reagents, diff,
-- station }), biggest gain first. gainOf(itemID) -> gain, role, link, slot.
function SP.PickUpgrades(cands, gainOf)
    local best = {}
    for _, c in ipairs(cands) do
        local gain, role, link, slot = gainOf(c.item)
        if gain then
            slot = (slot or c.item) .. "|" .. tostring(role)
            if not best[slot] or gain > best[slot].gain then
                best[slot] = { recipe = c.recipe, item = c.item, reagents = c.reagents or {}, diff = c.diff,
                               station = c.station, gain = gain, role = role, link = link, partial = c.partial }
            end
        end
    end
    local out = {}
    for _, u in pairs(best) do out[#out + 1] = u end
    table.sort(out, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.recipe < b.recipe
    end)
    return out
end

-- Upgrades you can make in `prof`, from the recipes your profession window
-- showed. gainOf: SP.UpgradeGain unless given (tests).
function SP.Upgrades(prof, gainOf)
    local known = ns.recipes and ns.recipes:Known(prof)
    if not known then return {} end
    local g = ns:Get("profGuide", prof)
    local stepOf = {}
    for _, s in ipairs(g and g.steps or {}) do stepOf[s.recipe] = s end
    local cands = {}
    for name, r in pairs(known) do
        if type(r) == "table" and r.item then
            cands[#cands + 1] = { recipe = name, item = r.item, reagents = r.reagents, diff = r.diff, partial = r.partial,
                                  station = (stepOf[name] and stepOf[name].station) or PROF_STATION[prof] }
        end
    end
    return SP.PickUpgrades(cands, gainOf or SP.UpgradeGain)
end

-- What you wear or your level changed: every verdict may have.
for _, ev in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED", "EQUIPMENT_SETS_CHANGED" }) do
    ns:On(ev, function() wipe(gainCache) end)
end

-- The game answered about an item an upgrade check asked for. Loaded: re-plan
-- with it. "No such item" (item IDs differ on Forever): it's not an upgrade.
-- Asking again would only fail again, and each answer refreshed the whole
-- route, which asked again (0.35.152).
function SP.ItemInfoArrived(id, success)
    if not (id and pendingItems[id]) then return false end
    pendingItems[id] = nil
    if success == false then gainCache[id] = false return false end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("an item's info loaded (skill plan)") end
    return true
end
SP._pendingItems, SP._gainCache = pendingItems, gainCache   -- (tests)
ns:On("GET_ITEM_INFO_RECEIVED", function(id, success) SP.ItemInfoArrived(id, success) end)

-------------------------------------------------------------------------------
-- Your bank, remembered per character (read while it's open), so the plan
-- takes materials out of it instead of sending you to gather them again.
-------------------------------------------------------------------------------

ns:OnLoad(function(saved) saved.bank = saved.bank or {} end)
ns:PerCharacter("bank")

local bankOpen = false

-- The bank's containers on this client: the main bank, the reagent bank,
-- bank bags, and the newer bank tabs (not the warband bank).
-- (26.52.119) Never the keyring: on Forever its number is -1, the main bank's in classic, so its 32 slots were read
-- as bank slots, and its room as room in your bank. Pure: is this container the bank's? keyring: the keyring's
-- number, bank: the number the game itself gives the main bank (nil: it names none)
function SP.IsBank(id, keyring, bank) return id ~= nil and (id ~= keyring or id == bank) end
local function bankContainers()
    local ids, seen = {}, {}
    local main = BANK_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or nil
    local function add(b)
        if SP.IsBank(b, ns.infoBar and ns.infoBar.KEYRING, main) and not seen[b] then seen[b] = true; ids[#ids + 1] = b end
    end
    add(main or -1)
    add(REAGENTBANK_CONTAINER)
    local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do add(b) end
    for k, v in pairs(Enum and Enum.BagIndex or {}) do
        if type(k) == "string" and (k == "Bank" or k == "Reagentbank" or k:find("^CharacterBankTab")) then add(v) end
    end
    return ids
end

local function containerSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function containerItem(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then return info.itemID, info.stackCount end
        return nil
    end
    if GetContainerItemInfo then
        local _, n, _, _, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
        return id or (link and tonumber(link:match("item:(%d+)"))), n
    end
end

-- Pure: the bank slot by slot, for Flow Banker's picture of it. parts: one
-- list of slots per container ({ id, count } or false), in the game's order.
-- A container with nothing in it goes after the ones that hold something
-- (0.35.270: "why are there 3 rows of empty spaces? In my bank the items
-- start from the top left": this client still reports its old main bank as
-- a container of empty slots, ahead of the tabs your things are really in).
function SP.BankLayout(parts)
    local out = {}
    for pass = 1, 2 do
        for _, part in ipairs(parts or {}) do
            local holds = false
            for _, s in ipairs(part) do if s then holds = true break end end
            if holds == (pass == 1) then
                for _, s in ipairs(part) do out[#out + 1] = s end
            end
        end
    end
    return out
end

-- The open bank's slots that hold one of these items (Flow Banker takes
-- them out): want = { [itemID] = true } -> { { bag, slot, id, count } }.
function SP.BankSlotsWith(want)
    local out = {}
    if not bankOpen then return out end
    for _, bag in ipairs(bankContainers()) do
        local okSlots, n = pcall(containerSlots, bag)
        for slot = 1, okSlots and n or 0 do
            local okI, id, c = pcall(containerItem, bag, slot)
            if okI and id and want[id] then out[#out + 1] = { bag, slot, id, c or 1 } end
        end
    end
    return out
end

-- Reads the bank while it's open. True when what's in it changed.
function SP.ReadBank()
    if not bankOpen then return false end
    local items = {}
    -- layout: every slot in the bank's own order, { itemID, count } or false
    -- for an empty one, so Flow Banker can draw the bank as it looks (0.35.215).
    local parts = {}
    local gear = {}   -- (26.52.126: links of what can be worn, so a gear set can say what's better in here)
    local linkAt = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    for _, bag in ipairs(bankContainers()) do
        local okSlots, n = pcall(containerSlots, bag)
        local part = { bag = bag, used = 0 }
        for slot = 1, okSlots and n or 0 do
            local id, c = containerItem(bag, slot)
            if id and c then items[id] = (items[id] or 0) + c; part.used = part.used + 1 end
            part[#part + 1] = (id and c) and { id, c } or false
            if id and ns.keepSets.IsGear(id) then
                local okL, link = pcall(linkAt, bag, slot)
                if okL and link then gear[#gear + 1] = link end
            end
        end
        if #part > 0 then parts[#parts + 1] = part end
    end
    local layout = SP.BankLayout(parts)
    local summary = {}
    for _, part in ipairs(parts) do summary[#summary + 1] = { bag = part.bag, slots = #part, used = part.used } end
    local old = ns.db.bank and ns.db.bank.items or {}
    local changed = false
    for id, c in pairs(items) do if old[id] ~= c then changed = true end end
    for id in pairs(old) do if items[id] == nil then changed = true end end
    local before = ns.db.bank
    ns.db.bank = { items = items, layout = layout, seenAt = time(), parts = summary, gear = gear }
    -- (26.52.119) The bags in its bag slots, so a bigger one you carry goes there and isn't sold (BankBags.lua).
    local BB = ns.bankBags
    if BB then
        local okB, bags, asked = pcall(BB.ReadNow, bankContainers(), summary)
        ns.db.bank.bags, ns.db.bank.asked = okB and bags or nil, okB and asked or { "reading the bank's bags failed: " .. tostring(bags) }
        BB.Was(before)
    end
    ns.infoBar.Again("bags")   -- (26.53.254: its free slots may stand on Flow Top Bar)
    return changed
end

local function rereadBank()
    local ok, changed = pcall(SP.ReadBank)
    if ok and changed and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("bank changed") end
end
ns:On("BANKFRAME_OPENED", function() bankOpen = true; ns.perf.Later(0.3, rereadBank) end)
ns:On("BANKFRAME_CLOSED", function() bankOpen = false end)
SP.BankOpen = function() return bankOpen end   -- (0.35.645: the item tooltip says your bank's worth while it's open)
for _, ev in ipairs({ "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED" }) do
    ns:On(ev, function() if bankOpen then rereadBank() end end)
end

-- How many of an item are in your bank: what Flow saw there, or what the
-- game counts beyond your bags (whichever is more).
function SP.BankCount(id)
    local items = ns.db.bank and ns.db.bank.items
    local n = items and items[id] or 0
    if A.ItemCount then
        local ok, total = pcall(A.ItemCount, id, true)
        if ok and type(total) == "number" then n = math.max(n, total - count(id)) end
    end
    return n
end

-- What's on hand for a plan, shared by its steps so nothing is counted
-- twice: your bags first, then your bank, then bars smelted from the ore in
-- either. bagsOf / bankOf(id) -> count; smeltOf(id) -> { from, n } or nil.
function SP.Stock(bagsOf, bankOf, smeltOf)
    local st = { bags = {}, bank = {} }
    local function left(t, f, id)
        if t[id] == nil then t[id] = f(id) or 0 end
        return t[id]
    end
    -- How many of `id` you could have in hand.
    function st:Avail(id)
        local n = left(self.bags, bagsOf, id) + left(self.bank, bankOf, id)
        local sm = smeltOf(id)
        if sm then n = n + math.floor((left(self.bags, bagsOf, sm.from) + left(self.bank, bankOf, sm.from)) / sm.n) end
        return n
    end
    -- Sets `want` of `id` aside: how many from your bags, your bank, smelted
    -- (and the ore that takes, from bags / bank), and how many are still short.
    function st:Take(id, want)
        local r = { need = want, bags = 0, bank = 0, smelt = 0, oreBags = 0, oreBank = 0, short = 0 }
        r.bags = math.min(want, left(self.bags, bagsOf, id))
        self.bags[id] = self.bags[id] - r.bags
        r.bank = math.min(want - r.bags, left(self.bank, bankOf, id))
        self.bank[id] = self.bank[id] - r.bank
        local rest = want - r.bags - r.bank
        local sm = smeltOf(id)
        if sm and rest > 0 then
            r.from = sm.from
            local lb, lk = left(self.bags, bagsOf, sm.from), left(self.bank, bankOf, sm.from)
            r.smelt = math.min(rest, math.floor((lb + lk) / sm.n))
            local ore = r.smelt * sm.n
            r.oreBags = math.min(ore, lb)
            r.oreBank = ore - r.oreBags
            self.bags[sm.from] = lb - r.oreBags
            self.bank[sm.from] = lk - r.oreBank
            rest = rest - r.smelt
        end
        r.short = rest
        return r
    end
    -- A copy that starts from what's left here (to try something out).
    function st:Fork()
        return SP.Stock(function(id) return left(self.bags, bagsOf, id) end,
                        function(id) return left(self.bank, bankOf, id) end, smeltOf)
    end
    return st
end

-- (0.35.1049) Pure: does the route ask you to talk to a profession trainer to see what you can learn?
-- Only while recipes you hold the materials for can't be judged (ask) and no trainer's list of that
-- profession stands (list: HeldMats' ctx.list, nil when none was read or it's out of date). Any read
-- answers it, an empty window too. (26.53.204) And so does having been there (visited: ctx.visited), read or not.
function SP.AskTrainer(ask, list, visited)
    return (ask or 0) > 0 and list == nil and not visited
end
SP.ASK_NAMES = 12   -- recipes its tooltip names
-- Pure: recipe names as HeldMats.NameList takes them.
function SP.Named(names)
    local out = {}
    for _, n in ipairs(names or {}) do out[#out + 1] = { recipe = n } end
    return out
end

-- One line per material: "Copper Bar x8: 2 in your bags, 6 from your bank".
function SP.SourceLine(name, r, oreName)
    local parts = {}
    if r.bags > 0 then parts[#parts + 1] = r.bags .. " in your bags" end
    if r.bank > 0 then parts[#parts + 1] = r.bank .. " from your bank" end
    if r.smelt > 0 then
        local where = (r.oreBags > 0 and r.oreBank > 0) and "bags and bank" or (r.oreBank > 0 and "bank" or "bags")
        parts[#parts + 1] = string.format("smelt %d from %d %s (%s)", r.smelt, r.oreBags + r.oreBank, oreName or "ore", where)
    end
    if r.short > 0 then parts[#parts + 1] = r.short .. " still to get" end
    return string.format("%s x%d: %s", name, r.need, #parts > 0 and table.concat(parts, ", ") or "none needed")
end

-- Where your bank is: bankers you've talked to, else the nearest one Flow
-- knows (Services.lua). Points and names.
function SP.BankerPoints()
    local names = {}
    for name, spot in pairs(ns.db.places or {}) do
        -- (0.35.1012) Not a bank that's away now: a "sometimes bank" spot or one marked Not here (Nav/ServiceSwap.lua).
        if ns.places.HasRole(spot, "bank") and not (ns.places.CanUse and not ns.places.CanUse(name, "bank")) then names[#names + 1] = name end
    end
    table.sort(names)
    if #names > 0 then
        local pts = npcPoints(names)
        if #pts > 0 then return pts, names end
    end
    local b = ns.services and ns.services.Nearest and ns.services:Nearest("bank")
    if b and b.map then return { { map = b.map, x = b.x, y = b.y, npc = b.name } }, { b.name } end
    return {}, names
end

-- (26.53.107) Pure but for the map: is this step beside a bank? (One trip then does both.) goal: a step; banks: points
function SP.SameTrip(goal, banks)
    if not goal or goal.blockedBy or (goal.cost and goal.cost > (GetMoney and GetMoney() or 0)) then return false end
    if goal.useItem then return true end   -- (it's in your bags)
    local function world(pt)
        if pt.wx then return pt end
        local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
        return { map = pt.map, cont = cont, wx = wx, wy = wy }
    end
    for _, b in ipairs(banks or {}) do
        local at = world(b)
        for _, pt in ipairs(goal.points or {}) do
            if ns.trainStop.Same(at, world(pt)) then return true end   -- (one town: a walled city is one all over)
        end
    end
    return false
end

-- Buying a material at the auction house (0.35.282). "Get 57 Wool Cloth"
-- sat in the blocked list ("Flow doesn't know where Wool Cloth comes from
-- (Auction House?)"). When Flow has seen a price for it there and knows an
-- auctioneer, that's a step: at the auctioneer, with what it should cost, so
-- the route waits until you can pay (as it does for a trainer).
function SP.AuctionPoints()
    local names = {}
    for name, spot in pairs(ns.db.places or {}) do
        if ns.places.HasRole(spot, "auction") then names[#names + 1] = name end
    end
    table.sort(names)
    if #names > 0 then
        local pts = npcPoints(names)
        if #pts > 0 then return pts, names end
    end
    local a = ns.services and ns.services.Nearest and ns.services:Nearest("auction")
    if a and a.map then return { { map = a.map, x = a.x, y = a.y, npc = a.name } }, { a.name } end
    return {}, names
end
-- Pure: what buying n at `price` each comes to (copper), or nil with no price.
function SP.AuctionCost(n, price)
    if type(price) ~= "number" or price <= 0 or type(n) ~= "number" or n <= 0 then return nil end
    return math.ceil(n * price)
end
-- Pure (0.35.1025): why a material with no known source isn't a step to buy it.
--   cost: what it would cost there (nil: no price seen); auctioneer: one known; fast: "Buy what's missing" is ticked for the profession
function SP.NeedWhy(name, cost, auctioneer, fast)
    if cost and auctioneer and not fast then
        return "Flow doesn't know where " .. name .. " comes from. To buy it at the auction house, aim to keep pace or for the cap and tick \"Buy what's missing at the auction house\" for this profession (right-click one of its steps, or Flow Professions)"
    end
    if cost then return "Flow doesn't know where " .. name .. " comes from, and knows no auctioneer yet: talk to one once" end
    return "Flow doesn't know where " .. name .. " comes from, and has seen no price for it at an auction house"
end
-- (26.52.30) What a step buys (goal.buys, Nav/BuySteps.lua): Flow Auctions lists the auction house's by it.
-- From a vendor: n (nil: 1) of an item.
-- prof (26.53.129): the profession it's for, when the auction house will do as well (Nav/BuyWays.lua weighs the two);
-- learn: the skill a recipe asks for.
function SP.VendorBuys(id, name, n, prof, learn)
    return { item = id, name = name, need = n or 1, price = SP.Price(id), from = "vendor", profs = prof and { prof } or nil, learn = learn }
end
-- At the auction house, for the plan (n: your bags are off it already, and your bank where the plan counts it).
function SP.AuctionBuys(id, name, n, price, money, prof)
    return { item = id, name = name, need = n, price = price, from = "ah", bank = "counted", same = "craft", profs = prof and { prof } or nil,
             words = function(k, cost) return SP.AuctionText(k, name, cost or 0, money) end }
end
-- Pure: the step's words.
function SP.AuctionText(n, name, cost, money)
    return string.format("Buy %d %s at the auction house (about %s)", n, name, (money or ns.Money)(cost))
end

local function smeltOf(id)
    local s = src(id)
    return s and s.smelt
end

-- The bank is a trip. Its stock only counts for a plan when the banker is
-- close, or when the material can't be had on this map anyway (no mob here
-- drops it, you can't gather it, nobody here sells it). Otherwise the plan
-- farms it where you are: the wolves around you, not 2 meat from a bank
-- across the zone.
SP.BANK_NEAR = 300   -- yards
-- inBank: how many the bank holds (nil: not known). A big stock is worth the
-- trip whatever the distance: 40 bars in the bank beat mining 40 ore.
SP.BANK_PLENTY = 10
function SP.UseBank(bankYards, farmHere, inBank)
    if bankYards and bankYards <= SP.BANK_NEAR then return true end
    if inBank and inBank >= SP.BANK_PLENTY then return true end
    return not farmHere
end

-- Yards from you to the nearest of these points (nil: unknown / another continent).
function SP.YardsTo(points)
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if not (p and p.wx) then return nil end
    local best
    for _, pt in ipairs(points or {}) do
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx and pt.map then cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y) end
        if wx and cont == p.cont then
            local d = math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2)
            if not best or d < best then best = d end
        end
    end
    return best
end

-- Can you get this material on this map without the bank? You can gather
-- or fish it, a mob here drops it, a vendor here sells it, or it smelts
-- from an ore you can get here.
-- env: source(id) -> the item's source entry; skill(name) -> your rank or
-- nil; dropsHere(names) / soldHere(id) -> is one on this map.
function SP.Farmable(id, env, depth)
    local s = env.source(id)
    if not s then return false end
    if s.gather then
        local r = env.skill(s.gather)
        if r and r >= (s.skill or 1) then return true end   -- (too low a skill: you can't gather it)
    end
    if s.fished and env.skill("Fishing") then return true end
    if s.drops and env.dropsHere(s.drops) then return true end
    if s.vendor and env.soldHere(id) then return true end
    local sm = s.smelt
    if sm and sm.from and sm.from ~= id and (depth or 0) < 2 then
        return SP.Farmable(sm.from, env, (depth or 0) + 1)
    end
    return false
end

local hereEnv = {
    source = src,
    skill = function(name) return (A.Skill(name)) end,
    dropsHere = function(names) local _, here = npcPoints(names); return here and true or false end,
    soldHere = function(id) local _, here = vendorPoints(id); return here and true or false end,
}
-- Remembered per material until the next route gather (which wipes it):
-- looking up every spawn and vendor of each material on every gather made
-- the skill-plan gather 8 times slower in 0.35.140.
local farmMemo = {}
function SP.FarmableHere(id)
    local v = farmMemo[id]
    if v == nil then
        v = SP.Farmable(id, hereEnv) and true or false
        farmMemo[id] = v
    end
    return v
end
function SP.ForgetFarmable() wipe(farmMemo) end

-- How sure Flow is of your bank, for the bank step: seenAt = when Flow last
-- read it (nil: never). Never read, or read days ago, is said as such: the
-- counts are what Flow last knew, not what is certainly there.
SP.BANK_STALE = 3 * 24 * 3600
function SP.BankNote(seenAt, now)
    if not seenAt then
        return "Flow hasn't seen inside your bank yet: these counts are the game's and may be off. Open your bank once."
    end
    local age = (now or time()) - seenAt
    if age >= SP.BANK_STALE then
        return string.format("Your bank as Flow saw it %d days ago: it may have changed (open it to update).", math.floor(age / 86400))
    end
    return "Your bank as Flow last saw it (open it to update)."
end

-- pause (26.52.41): N.Sliced's, called between its pieces (nil: all in one go).
local function planProfession(prof, t, out, pause)
    pause = pause or function() end
    local g = ns:Get("profGuide", prof)
    local rank, max, unsure = A.Skill(prof)
    local label = why(t, prof, rank or 0)
    local weight = t.optional and 1.5 or 1.0
    -- (26.51.28: stocked: this plan set your bags and bank against its steps and made its own bank step, so
    -- CraftBank.lua leaves them be.)
    local base = { title = t.quest or prof, optional = t.optional, weight = weight, stocked = true }
    local function add(goal)
        for k, v in pairs(base) do if goal[k] == nil then goal[k] = v end end
        goal.details = goal.details or {}
        table.insert(goal.details, 1, label)
        if goal.because == nil then goal.because = SP.Because(t, prof, rank) end
        out[#out + 1] = goal
    end

    if not rank then
        add({ key = "skillplan:" .. prof, kind = "proftrainer", points = { playerPoint() },
              text = prof .. ": learn it at a trainer first",
              blockedBy = "you don't have " .. prof })
        return
    end
    -- You have it, but the game doesn't give Flow its skill here (a third
    -- profession on WoW: Forever): nothing is planned from a number Flow
    -- would have to make up. It's listed with the reason, not routed.
    if unsure then
        add({ key = "skillplan:" .. prof, kind = "skill", points = { playerPoint() }, anywhere = true,
              text = prof .. ": Flow can't read your skill yet",
              blockedBy = "the game doesn't report your " .. prof .. " skill to add-ons here (/flow skills shows what it does report)" })
        return
    end
    if rank >= t.target then return end
    -- Past your cap: plan only up to it (skill can't go higher, so no
    -- crafting or buying for the points above it), and put the next tier on
    -- the route. Once you've trained it the plan goes on from there.
    if max and max > 0 and t.target > max then
        local planned = ns.craftCap.Asked(prof)   -- (26.53.196: asked for by a click: the errands have it)
        if ns.nav:Includes("professions") then   -- (the route menu's Professions tick)
            for _, p in ipairs(ns:ActiveProfessionPlan() or {}) do if p.name == prof then planned = true end end
        end
        local tg, tier = SP.TierGoal(prof, UnitLevel("player"), t.optional)
        -- (Planned professions get theirs from the errands, which skip a step Flow
        -- can't place: then it is listed here, blocked with the reason, not lost.)
        if tg and (not planned or not (tg.points and #tg.points > 0)) then out[#out + 1] = tg end
        local after = tier and tier.name and (tier.name .. " " .. prof) or "the next tier"
        t = setmetatable({ target = max }, { __index = t })
        label = string.format("%s%s %d -> %d, then %s", t.quest and (t.quest .. ": ") or "", prof, rank, max, after)
        if tier and not tier.ready then
            label = label .. string.format(" (needs level %d and skill %d)", tier.level, tier.skill)
        end
        if rank >= max then
            -- Capped and the next tier can't be learned yet: say why. (When it
            -- can, the "train:" step above is the next step.)
            if tier and not tier.ready then
                add({ key = "skillplan:cap:" .. prof, kind = "skill", points = { playerPoint() }, anywhere = true,
                      text = string.format("%s is capped at %d: %s next", prof, max, after),
                      blockedBy = tier.wait and string.format("%s: %s", after, tier.wait) or string.format("%s needs level %d", after, tier.level) })
            end
            return
        end
    end
    if not g then
        add({ key = "skillplan:" .. prof, kind = "skill", points = { playerPoint() },
              text = string.format("Raise %s to %d", prof, t.target),
              blockedBy = "Flow has no levelling data for " .. prof .. " yet" })
        return
    end
    handled[prof] = true

    -- Fishing, Herbalism: go to the known spots.
    if g.spots then
        local points = {}
        for _, spot in ipairs(ns.places:SpotsFor(prof)) do
            local p = npcPoints(spot.npcs or {})
            for _, pt in ipairs(p) do points[#points + 1] = pt end
            local o = objectPoints((function()
                local ids = {}
                for _, ob in ipairs(spot.objects or {}) do if rank >= (ob.skill or 1) then ids[#ids + 1] = ob.id end end
                return ids
            end)())
            for _, pt in ipairs(o) do points[#points + 1] = pt end
        end
        -- Every node Flow knows for it: Kalimdor's herbs have their own object
        -- IDs, so Mulgore had no Herbalism spot at all ("no known spot").
        local nodes = {}
        for name, nd in ns:Each("gatherNode") do nodes[name] = nd end
        local ids, names = SP.NodeObjects(prof, rank, nodes, ns.nearby and ns.nearby.SkillUp)
        for _, pt in ipairs((objectPoints(ids, names))) do points[#points + 1] = pt end
        -- (0.35.616) And every spot you've gathered one of them at (GatherSpots.lua): where Questie's
        -- data has none, the herb beside you is one now.
        if ns.gatherSpots and here() then
            local unique, seenName = {}, {}
            for _, n in ipairs(names) do if not seenName[n] then seenName[n] = true; unique[#unique + 1] = n end end
            for _, pt in ipairs(ns.gatherSpots.Points(unique, here())) do points[#points + 1] = pt end
        end
        -- (26.52.3) A profession with a source of its own says where to go (registry "profSpots":
        -- FishSpots.lua, the nearest water your skill can fish), in place of the spots above.
        local source, place = ns:Get("profSpots", prof), nil
        if source then
            local okS, res = pcall(source, rank, t.optional == true, t.water and t.water.to)
            if okS and type(res) == "table" and res.points then place, points = res, res.points
            elseif not okS then ns:Log("skillplan", prof .. " spots: " .. tostring(res)) end
        end
        if t.water and not place then return end   -- (no way to that water from here: nothing in its place)
        local tool, missing = SP:ToolGoal(prof)
        if tool then add(tool) end
        local lure = SP:LureGoal(prof, place or {})
        if lure then add(lure) end
        -- (26.53.96) What comes before the water: the lure, and the next tier when its trainer or book is nearer.
        local deps = {}
        if lure then deps[1] = lure.key end
        if place and place.train then deps[#deps + 1] = place.train end
        -- What to pick here, by name ("Pick Earthroot, Silverleaf or Peacebloom").
        local okP, picks = pcall(function() return SP.PickNames(SP.NodesHere(prof), rank, ns.nearby and ns.nearby.SkillUp) end)
        local what = okP and SP.NameList(picks) or nil
        -- (An area, as a kill step is: the world map draws where its spots are,
        -- and inside it the arrow goes from spot to spot. 0.35.279: "I really
        -- wish it would show me where I needed to go to get these herbs".)
        local placeDetails
        if place then
            placeDetails = {}
            for _, d in ipairs(place.details or {}) do placeDetails[#placeDetails + 1] = d end
        end
        add({ key = "skill:" .. prof, kind = "skill", prof = prof, points = points, area = (#points > 1) or nil,
              anywhere = place and place.anywhere or nil, along = place and place.passing or nil, inPassing = place and place.passing or nil, canPick = place and place.passing or nil,
              deps = #deps > 0 and deps or nil, fishZone = place and place.zone or nil, forWater = t.water and true or nil,
              text = (what and ("Pick " .. what .. ": ") or "") .. string.format("%s %d -> %d", prof == "Fishing" and "Fish" or prof, rank, t.target)
                  .. (t.zone and string.format(t.ahead and (" (%s in " .. t.ahead .. " needs %d)") or " (%s here needs %d)", t.zone, t.target)
                      or (place and place.where and (", " .. place.where)) or ""),
              details = (t.zone and { string.format(t.ahead and ("%s grows in " .. t.ahead .. ", where your route goes next, and needs %s %d. Gather what you can here before you leave.")
                        or "%s grows in this zone and needs %s %d. Gather what you can here until you're there.", t.zone, prof, t.target),
                    what and ("Here that's " .. what .. ": the arrow leads to the nearest spot, then the next. The green clouds on your minimap are these.") or "Nothing you can pick grows on this map.",
                    "The spots are where it can grow, not what's up now: Flow isn't told that. Stand at an empty one a few seconds and the arrow goes on to the next; the game's Find Herbs dots are the ones that are up." })
                  or placeDetails or (g.tip and { g.tip }) or nil,
              blockedBy = (missing and ("needs a " .. missing)) or (place and place.blockedBy)
                  or (#points == 0 and ("no known " .. prof .. " spot on this map")) or nil })
        return
    end

    -- Tool in your bags?
    local toolGoal, toolMissing = SP:ToolGoal(prof)
    if toolGoal then add(toolGoal) end

    -- Mining also levels from the veins themselves.
    local steps = g.steps or {}
    -- (0.35.952: worked out further down, once what you hold has been made: simulate starts from there.)
    local crafts, order, reaches, spans
    -- Each step's share of the climb, and what the guide does after it.
    local function stepTo(s) return spans[s] and spans[s][2] or t.target end
    local function after(s)
        for i, o in ipairs(order) do if o == s then return order[i + 1] end end
    end

    -- One stock for the whole plan: bags, then bank, then smelting. What it
    -- takes from the bank becomes a bank step, what it smelts a smelt step;
    -- the crafts that need them come after (deps).
    local bankPts, bankNames = SP.BankerPoints()
    local bankYards = SP.YardsTo(bankPts)
    local function bankOf(id)
        local inBank = ns.shopAhead.Bank(id)
        if SP.UseBank(bankYards, SP.FarmableHere(id), inBank) then return inBank end
        return 0
    end
    local stock = SP.Stock(free, bankOf, smeltOf)
    local bankPull, smeltWant, smeltBankOre = {}, {}, {}
    local bankNeeded, smeltNeeded = false, {}   -- false: only an optional upgrade wants it
    local function pull(r, id, optional)
        if r.bank > 0 then
            bankPull[id] = (bankPull[id] or 0) + r.bank
            bankNeeded = bankNeeded or not optional
        end
        if r.smelt > 0 then
            smeltWant[id] = (smeltWant[id] or 0) + r.smelt
            smeltNeeded[id] = smeltNeeded[id] or not optional
            if r.oreBank > 0 then
                bankPull[r.from] = (bankPull[r.from] or 0) + r.oreBank
                smeltBankOre[id] = (smeltBankOre[id] or 0) + r.oreBank
                bankNeeded = bankNeeded or not optional
            end
        end
    end
    -- (26.53.107) What a step takes out of the bank: the one bank visit reads it from the step (CraftBank.lua).
    local function bankTakes(takes)
        local out
        for _, tk in ipairs(takes) do
            if tk.r.bank > 0 then out = out or {}; out[tk.id] = (out[tk.id] or 0) + tk.r.bank end
        end
        return out
    end
    -- Nothing to cook at and none to make a campfire with: the craft waits, and its materials stay where they are.
    local function noFire(at)
        if at ~= "fire" or SP.CanCampfire() then return false end
        local pts = stationPoints(at)
        return not pts or #pts == 0
    end
    local bankBlocked = #bankPts == 0 and "no known banker" or nil
    local function smeltBlocked(id)
        local sm = smeltOf(id)
        local mining = A.Skill("Mining")
        if not mining then return "needs Mining to smelt" end
        if mining < (sm.skill or 1) then return string.format("needs Mining %d to smelt", sm.skill) end
        if #(stationPoints("forge") or {}) == 0 then return "no known forge" end
    end
    -- What has to happen before a craft: the bank, the smelting (and why
    -- it can't, if it can't).
    local function before(takes)
        local deps, seenDep, blocked = {}, {}, nil
        local function dep(k) if not seenDep[k] then seenDep[k] = true; deps[#deps + 1] = k end end
        for _, tk in ipairs(takes) do
            local r = tk.r
            if r.bank > 0 or r.oreBank > 0 then
                dep("bank:" .. prof)
                blocked = blocked or (bankBlocked and ("get " .. itemName(tk.id) .. " from your bank first: " .. bankBlocked))
            end
            if r.smelt > 0 then
                dep("smelt:" .. prof .. ":" .. tk.id)
                local why = smeltBlocked(tk.id)
                blocked = blocked or (why and ("smelt " .. itemName(tk.id) .. " first: " .. why))
            end
        end
        return #deps > 0 and deps or nil, blocked
    end
    local function sourceLines(takes)
        local lines = {}
        for _, tk in ipairs(takes) do
            lines[#lines + 1] = SP.SourceLine(itemName(tk.id), tk.r, tk.r.from and itemName(tk.r.from))
        end
        return lines
    end
    local function sortedIds(mats)
        local ids = {}
        for id in pairs(mats or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        return ids
    end
    local raw = {}
    local known = ns.recipes:Known(prof)

    -- (0.35.952, HeldMats.lua) What you hold comes first. "I also have a lot of cooking stuff, and
    -- it's like, why have we not told me to go sit down and do cooking stuff for a while?" The plan
    -- made only the levelling guide's recipes, whatever lay in the bank. Now, before the guide:
    --   * every recipe you know that still gives skill and whose materials you hold (bags, bank) is
    --     made, the surest colour first, with the bank fetch before it and what a vendor sells
    --     (spices) bought on the way;
    --   * the recipes you hold the materials for and haven't learned are learned at the trainer, at
    --     its price, when its list says it teaches them now;
    --   * with no trainer's list read yet, one step asks you to talk to a trainer, so the game says.
    -- The guide's plan then starts from the skill that leaves you at.
    local HM = ns.heldMats
    local heldRank, heldKeys = rank, {}
    local station
    for _, s in ipairs(steps) do
        if s.station then
            if station == nil then station = s.station elseif station ~= s.station then station = false end
        end
    end
    station = station or nil   -- (every step of the guide at one kind of place: so are the rest)
    pause()
    local ctx = HM and HM.Ctx and HM.Ctx(prof, function(id) return stock:Avail(id) end) or nil
    pause()
    if ctx and known then
        local function sold(id)
            local sr = src(id)
            return (sr and sr.vendor) and true or false
        end
        local onNow = {}
        for _, s in ipairs(onPath(steps, rank)) do onNow[s.recipe] = true end   -- (the guide's own for here: it plans them)
        local names = {}
        for name in pairs(known) do names[#names + 1] = name end
        table.sort(names)
        local cands = {}
        for _, name in ipairs(names) do
            local kr = known[name]
            local c = type(kr) == "table" and HM.CHANCE[kr.diff] or 0
            if c > 0 and not onNow[name] and not kr.partial and type(kr.reagents) == "table" and next(kr.reagents)
                -- (26.53.11) "Make 8 Silk Bandage (First Aid 202 to about 203)": not while the guide's better recipe
                -- for the same material only wants learning (BetterRecipe.lua).
                and not ns.betterRecipe.Waits(kr, c, steps, rank, max, known) then
                -- (26.53.103) As many as their materials are kept for.
                local most = ns.planKeeps.Most(prof, name, kr, rank)
                if most > 0 then cands[#cands + 1] = { recipe = name, reagents = kr.reagents, chance = c, diff = kr.diff, cap = most } end
            end
        end
        pause()
        local function wanted(name) return HM.Needed(name, known[name] and known[name].item, known, steps) end
        local held, endRank = HM.HeldWorth(rank, t.target, cands, function(id) return stock:Avail(id) end, sold, wanted)
        for _, h in ipairs(held) do
            pause()
            local takes, buys = {}, {}
            for _, id in ipairs(sortedIds(h.reagents)) do
                watched[id] = true
                local r = stock:Take(id, h.count * h.reagents[id])
                if not (toolMissing or noFire(station)) then pull(r, id) end
                takes[#takes + 1] = { id = id, r = r }
                -- (Only what a vendor sells can be short here: it becomes a "Buy" step, with its price.)
                if r.short > 0 then raw[id] = (raw[id] or 0) + r.short; buys[#buys + 1] = "buy:" .. id end
            end
            local deps, depBlocked = before(takes)
            for _, k in ipairs(buys) do deps = deps or {}; deps[#deps + 1] = k end
            local pts, anywhere = stationPoints(station), false
            if not pts or #pts == 0 then pts, anywhere = { playerPoint() }, true end
            local blocked = (toolMissing and ("needs a " .. toolMissing)) or depBlocked
            local _, seenRank = ns.recipes:Known(prof)
            local details = {
                string.format("You hold the materials for %d: %s.", h.count,
                    h.chance >= 1 and "it's orange, so each one gives a skill point"
                    or string.format("it's %s, so only some give a point (about %d in all)", HM.COLOUR[h.diff] or "not orange", math.floor(h.points + 1e-9))),
                seenRank and seenRank ~= math.floor(rank) and string.format("Its colour is the one your %s window showed at skill %d: open the window to read it again.", prof, seenRank)
                    or "Made before anything is bought or farmed: these are already yours.",
            }
            for _, line in ipairs(sourceLines(takes)) do details[#details + 1] = line end
            if station == "fire" then
                watched[SIMPLE_WOOD] = true; watched[FLINT] = true
                if anywhere and SP.CanCampfire() then
                    details[#details + 1] = "No fire nearby: Flow's key makes a campfire (Basic Campfire, uses 1 Simple Wood), opens Cooking, then makes them."
                elseif anywhere then
                    blocked = blocked or "needs a cooking fire (none known nearby; a campfire needs Simple Wood and Flint and Tinder)"
                else
                    details[#details + 1] = "At the fire by the cooking trainer (a campfire needs Simple Wood and Flint and Tinder)."
                end
            end
            heldKeys["craft:" .. prof .. ":" .. h.recipe] = true
            add({ key = "craft:" .. prof .. ":" .. h.recipe, kind = "craft", points = pts, anywhere = anywhere,
                  weight = 0.5, deps = deps, reagents = h.reagents, bankTakes = bankTakes(takes), held = true,
                  icon = profIcon(prof), station = station,
                  prof = prof, recipe = h.recipe, makeCount = h.count, planned = h.count, rank = rank, target = t.target,
                  stepTo = h.to,
                  text = HM.MakeText(prof, h, "|cffffd100" .. h.count .. "|r"),
                  details = details,
                  blockedBy = blocked or nil })
        end
        heldRank = math.min(endRank, t.target)

        -- A recipe learned since the window was read has no colour yet: the window says it.
        local fresh = 0
        for _, name in ipairs(names) do
            local kr = known[name]
            if type(kr) == "table" and kr.diff == nil and not kr.partial and HM.Can(kr, ctx.have, sold) > 0 then fresh = fresh + 1 end
        end
        if fresh > 0 then
            add({ key = "readwindow:" .. prof, kind = "craft", points = { playerPoint() }, anywhere = true, held = true, opens = prof,   -- (0.35.1029: button 1 opens it, Actions.lua craft:window)
                  icon = profIcon(prof), prof = prof,
                  text = string.format("Open your %s window (%d new recipe%s you hold materials for)", prof, fresh, fresh == 1 and "" or "s"),
                  details = { "Flow reads each recipe's colour from the window, then plans what to make from what you hold." } })
        end

        -- The recipes you hold the materials for and haven't learned.
        local learn, ask, _, asked = HM.ToLearn(HM.RecipesOf(prof), ctx)
        pause()
        local trainers = ns.places:NearestFirst(ns.places:TrainersFor(prof))
        local tpts = npcPoints(trainers)
        pause()
        if #learn > 0 then
            local cost, lines = 0, {}
            local money = ns.Money
            for _, e in ipairs(learn) do
                cost = cost + (e.cost or 0)
                lines[#lines + 1] = string.format("%s: you hold the materials for %d%s%s.", e.recipe, e.can,
                    e.cost and e.cost > 0 and (", " .. tostring(money(e.cost))) or "",
                    next(e.buy) and "; the rest a vendor sells" or "")
                for id in pairs(e.reagents) do watched[id] = true end
            end
            table.insert(lines, 1, (ctx.npc or ("Your " .. prof .. " trainer")) .. " teaches them, as its list showed. Once learned, Flow plans the making.")
            add({ key = "learnheld:" .. prof, kind = "proftrainer", points = tpts, npcs = trainers, held = true,
                  cost = cost > 0 and cost or nil,
                  text = string.format("%s trainer: learn %s (you hold the materials)", prof, HM.NameList(learn)),
                  details = lines,
                  blockedBy = #tpts == 0 and ("no known " .. prof .. " trainer") or nil })
        elseif SP.AskTrainer(ask, ctx.list, ctx.visited) then
            -- (0.35.1049) The recipes are named, and the step goes the moment the trainer's window is
            -- read, an empty one too (RecipeSources.lua RS.Take): it isn't asked again until your skill
            -- or cap rises (RS.Stale), and a recipe a trainer's whole list didn't have isn't counted
            -- (Facts.lua F.ProfNotTaught).
            -- (26.53.204) Which ones, in the step: "Slagg: ask about Breakfast Omelette, Skywall Souffle, Venomous Smoothie".
            local askFor = ns.recipeSources.AskWords(asked)
            add({ key = "trainerlist:" .. prof, kind = "proftrainer", points = tpts, npcs = trainers, held = true,
                  text = prof .. " trainer: " .. askFor, trainAsk = askFor,
                  details = { (ctx.stale and ("Your " .. prof .. " has risen since Flow last read a trainer's list")
                                  or ("Flow hasn't read a " .. prof .. " trainer's list on this character"))
                              .. ", so it can't say whether you can learn " .. HM.NameList(SP.Named(asked), SP.ASK_NAMES) .. ", or for how much.",
                              "Talk to the trainer: Flow reads the list, even an empty one, then plans what to learn and make, and stops keeping materials for recipes the trainer doesn't teach." },
                  asks = asked,
                  blockedBy = #tpts == 0 and ("no known " .. prof .. " trainer") or nil })
            if #tpts > 0 then ns.trainStop.Name(out[#out], trainers[1]) end
        end
    end
    pause()
    crafts, order, reaches, spans = simulate(prof, steps, heldRank, t.target)
    pause()

    -- Learn recipes the plan uses that your profession window doesn't list.
    local lessons = {}   -- { [guide step] = the step that gets you its recipe }
    local buying         -- the recipe you buy first: the next one at the same visit when you can learn it soon
    for _, s in ipairs(order) do
        if s.recipeItem then
            -- Bought, not trained (Recipe: Brilliant Smallfish).
            local r = recipeStop(prof, s, known, rank)
            if not r and buying then
                r = recipeStop(prof, s, known, rank, nil, SP.BUY_ALONG)
                if r and not SP.SameSeller(buying, r) then r = nil end
            end
            if r and r.buys and not r.blockedBy then buying = buying or r end
            if r then add(r); lessons[s] = r end
        elseif known and not known[s.recipe] and s.learn <= rank then
            local names, who = SP.StepTrainers(prof, s)
            local pts = npcPoints(names)
            add({ key = "learn:" .. prof .. ":" .. s.recipe, kind = "proftrainer", points = pts, npcs = names,
                  text = string.format("Learn %s (%s)", s.recipe, who), trainText = #pts > 0 and "Learn " .. s.recipe or nil,
                  blockedBy = #pts == 0 and (s.trainer and ("Flow doesn't know where " .. who .. " stands") or ("no known " .. who)) or nil })
            lessons[s] = out[#out]
            if #pts > 0 then ns.trainStop.Name(out[#out], (ns.places:NearestFirst(names))[1]) end   -- (26.53.42: which of them)
        end
        pause()
    end

    -- Craft what you can now (bags, bank, smelting); the rest is gathered.
    for _, s in ipairs(order) do
        local planned = math.ceil(crafts[s])
        local n = planned
        if heldKeys["craft:" .. prof .. ":" .. s.recipe] then planned, n = 0, 0 end   -- (already a step, from what you hold)
        local ids = sortedIds(s.mats)
        for _, id in ipairs(ids) do
            watched[id] = true
            local sm = smeltOf(id)
            if sm then watched[sm.from] = true end
            n = math.min(n, math.floor(stock:Avail(id) / s.mats[id]))
        end
        -- (26.53.204) Too few to expect a point from, and the rest still to gather: made with the rest, not on a trip of their own.
        if n > 0 and n < planned and known and known[s.recipe] and not s.recipe:find("^Smelt ")
            and n * chance(prof, s, spans[s] and spans[s][1] or rank) < HM.POINT and not HM.Needed(s.recipe, s.item, known, steps) then n = 0 end
        local takes = {}
        -- (26.53.107) Only what you can use comes out: "Get from your bank: 7 Mageweave Cloth" stood there while the manual
        -- for the bandage was still to be bought. Unless you get the recipe on that same trip, beside the bank.
        local toLearn = (known and not known[s.recipe]) and true or false
        local trip = toLearn and rank >= (s.learn or 0) and SP.SameTrip(ns.buyWays.AsPlanned(lessons[s]), bankPts) and lessons[s].key or nil
        local use = (not toLearn or trip ~= nil) and not toolMissing and not (s.tool and not haveStepTool(s.tool)) and not noFire(s.station)
        if n > 0 then
            for _, id in ipairs(ids) do
                local r = stock:Take(id, n * s.mats[id])
                if use then pull(r, id) end
                takes[#takes + 1] = { id = id, r = r }
            end
        end
        -- The crafts that wait for more: set aside what you have for them,
        -- gather the rest (ore for what smelts).
        -- A recipe you don't have yet (its learn/buy stop is above) gets no
        -- mats stops: the recipe comes first, then the plan re-forms and
        -- tells you what to gather for it.
        local unlearned = known and not known[s.recipe]
        if planned > n and not unlearned then
            local shorts = {}
            for _, id in ipairs(ids) do
                shorts[id] = stock:Take(id, (planned - n) * s.mats[id]).short
            end
            -- Things a vendor sells are bought when the craft is otherwise
            -- ready, not carried for levels ("you had me buy apples and carry
            -- them while levelling for a future profession item: we could buy
            -- those right when we need them", 0.35.234).
            local function fromVendor(id)
                local sr = src(id)
                return (sr and sr.vendor) and true or false
            end
            local buyNow = SP.BuyNow(not (known and not known[s.recipe]), shorts, fromVendor)
            for _, id in ipairs(ids) do
                local short = shorts[id]
                if short > 0 and not (fromVendor(id) and not buyNow) then
                    local sm = smeltOf(id)
                    if sm then raw[sm.from] = (raw[sm.from] or 0) + short * sm.n
                    else raw[id] = (raw[id] or 0) + short end
                elseif short > 0 then
                    SP.buyLater = SP.buyLater or {}
                    SP.buyLater[id] = (SP.buyLater[id] or 0) + short
                end
            end
        end
        -- Nothing to make it from yet: no step, but the profession window
        -- still names it and what to gather (CraftHint.lua).
        if n == 0 and planned > 0 then
            SP.lastWaiting = SP.lastWaiting or {}
            local list = SP.lastWaiting[prof] or {}
            SP.lastWaiting[prof] = list
            local nx = after(s)
            list[#list + 1] = { prof = prof, recipe = s.recipe, makeCount = planned, planned = planned,
                                rank = rank, target = t.target, stepTo = stepTo(s), nextRecipe = nx and nx.recipe,
                                reagents = s.mats,
                                unlearned = (known and not known[s.recipe]) or nil }
        end
        if n > 0 then
            local deps, depBlocked = before(takes)
            local pts, anywhere = stationPoints(s.station), false
            if not pts or #pts == 0 then pts, anywhere = { playerPoint() }, true end
            if s.tool then watched[s.tool] = true end
            local blocked = toolMissing and ("needs a " .. toolMissing)
                or (s.tool and not haveStepTool(s.tool) and ("needs a " .. itemName(s.tool) .. " (make it first)"))
                or (known and not known[s.recipe] and ((s.recipeItem and SP.RecipeWait(count(s.recipeItem) > 0, SP.BankCount(s.recipeItem) > 0,
                        s.quest ~= nil, itemName(s.recipeItem), prof, s.learn, rank, SP.InMail(s.recipeItem) > 0))
                    or ("learn " .. s.recipe .. " first")))
            blocked = blocked or depBlocked
            -- The count is the point: exactly what reaches your target, so
            -- it's highlighted, and the details say why that many.
            local num = "|cffffd100" .. n .. "|r"
            local c = chance(prof, s, rank)
            local from = spans[s] and spans[s][1] or rank
            local nx = after(s)
            local details = {
                string.format("%d takes %s %d -> %d: %s.", planned, prof, from, stepTo(s),
                    c >= 1 and "each one gives a skill point while it's orange"
                    or "it isn't orange, so only some give a point (Flow counted on that)"),
                nx and string.format("Then the levelling guides switch to %s: past %d this one gives too little.", nx.recipe, stepTo(s))
                    or "More than that won't raise the skill further for now, so it'd be wasted materials.",
            }
            if n < planned then
                details[#details + 1] = string.format("You have materials for %d now; the rest comes after you gather more.", n)
            end
            for _, line in ipairs(sourceLines(takes)) do details[#details + 1] = line end
            details[#details + 1] = (anywhere and not deps) and "You have the materials: do it now, wherever you are."
                or (anywhere and "Then make them wherever you are.")
                or (s.station == "fire" and "At the fire by the cooking trainer (a campfire needs Simple Wood and Flint and Tinder)."
                    or ("At the " .. s.station .. " (by the blacksmith)."))
            -- Cooking: where you stand only if you can make a campfire (Simple
            -- Wood and Flint and Tinder); then Flow's key makes it, opens
            -- Cooking and makes them. Otherwise it's planned at a real fire
            -- (stationPoints), and with no known fire it waits (blocked).
            if s.station == "fire" then
                watched[SIMPLE_WOOD] = true; watched[FLINT] = true
                if anywhere and SP.CanCampfire() then
                    details[#details + 1] = "No fire nearby: Flow's key makes a campfire (Basic Campfire, uses 1 Simple Wood), opens Cooking, then makes them."
                elseif anywhere then
                    blocked = blocked or "needs a cooking fire (none known nearby; a campfire needs Simple Wood and Flint and Tinder)"
                end
            end
            add({ key = "craft:" .. prof .. ":" .. s.recipe, kind = "craft", points = pts, anywhere = anywhere,
                  weight = 0.5, deps = deps, reagents = s.mats, bankTakes = use and bankTakes(takes) or nil, byTrip = trip,
                  -- The arrow shows the profession's icon (bouncing) when you're there.
                  icon = profIcon(prof), station = s.station,
                  -- For the profession window hint (CraftHint.lua).
                  prof = prof, recipe = s.recipe, makeCount = n, planned = planned, rank = rank, target = t.target,
                  stepTo = stepTo(s), nextRecipe = nx and nx.recipe,
                  text = s.recipe:find("^Smelt ") and string.format("%s x%s at a forge", s.recipe, num)
                      or string.format("Make %s x %s", num, s.recipe),
                  details = details,
                  blockedBy = blocked or nil })
        end
    end

    -- Gear you can make that's an upgrade for you. When the plan already
    -- makes it, its craft step says so. Otherwise, with everything it needs
    -- on hand (bags, bank, smelting), it's an extra, optional step: the route
    -- takes it only when it's on the way and it never changes what the plan
    -- makes. Missing materials: not a step at all, only listed in the
    -- profession window (SP.lastUpgrades), so it never steers you.
    local lacking = {}
    SP.lastUpgrades = SP.lastUpgrades or {}
    SP.lastUpgrades[prof] = lacking
    for _, u in ipairs(SP.Upgrades(prof)) do
        watched[u.item] = true
        local tag = string.format("+%d %s", math.floor(u.gain + 0.5), ns.ROLE_LABEL[u.role] or u.role)
        -- (26.52.123) For another spec whose set you keep: named, and kept for it, not put on.
        local mine = ns.keepSets.ForText(u.role, ns:LevelingRole()) == ""
        local whom = mine and "you" or ns:RoleName(u.role)
        local onPlan
        for _, goal in ipairs(out) do
            if goal.key == "craft:" .. prof .. ":" .. u.recipe then onPlan = goal end
        end
        if onPlan then
            onPlan.text = onPlan.text .. " (an upgrade for " .. whom .. ")"
            onPlan.upgrade = u.link
            onPlan.details[#onPlan.details + 1] = string.format("One of them is an upgrade for %s (%s): %s.", whom, tag, mine and "equip it" or "keep it for that set")
        else
            local try, takes, missing = stock:Fork(), {}, {}
            for _, id in ipairs(sortedIds(u.reagents)) do
                watched[id] = true
                local sm = smeltOf(id)
                if sm then watched[sm.from] = true end
                local r = try:Take(id, u.reagents[id])
                takes[#takes + 1] = { id = id, r = r }
                if r.short > 0 then missing[#missing + 1] = string.format("%d %s", r.short, itemName(id)) end
            end
            local unread = u.partial or next(u.reagents) == nil
            if #missing > 0 or unread then
                lacking[#lacking + 1] = { recipe = u.recipe, link = u.link, tag = tag, role = u.role, missing = missing,
                                          unread = unread or nil, reagents = u.reagents }
            else
                local deps, depBlocked = before(takes)
                local anywhere = not u.station
                local pts = u.station and stationPoints(u.station) or (anywhere and { playerPoint() }) or nil
                local details = {
                    string.format("%s is an upgrade for %s (%s). %s once it's made.", u.link or u.recipe, whom, tag, mine and "Equip it" or "Keep it for that set"),
                    string.format("Not needed for %s %d: the fastest way there is planned without it, so skip it if you like.",
                        prof, t.target),
                }
                if u.diff and u.diff ~= "trivial" then
                    details[#details + 1] = "It also gives skill while the recipe isn't grey."
                end
                for _, line in ipairs(sourceLines(takes)) do details[#details + 1] = line end
                local blocked = (toolMissing and ("needs a " .. toolMissing))
                    or ((not pts or #pts == 0) and ("no known " .. (u.station or "spot"))) or depBlocked
                -- Only a step you can actually make sets its materials aside.
                if not blocked then
                    for _, tk in ipairs(takes) do pull(stock:Take(tk.id, tk.r.need), tk.id, true) end
                end
                add({ key = "upgrade:" .. prof .. ":" .. u.recipe, kind = "craft", points = pts or {}, anywhere = anywhere,
                      optional = true, weight = 1.5, upgrade = u.link, extra = "upgrade", deps = deps, reagents = u.reagents,
                      bankTakes = bankTakes(takes),
                      icon = profIcon(prof), station = u.station,
                      prof = prof, recipe = u.recipe, makeCount = 1, planned = 1, rank = rank,
                      text = string.format("Make |cffffd1001|r x %s: an upgrade for %s (%s)", u.recipe, whom, tag),
                      details = details,
                      blockedBy = blocked })
            end
        end
    end

    -- Smelt steps: bars from the ore you have (bags or bank), at a forge,
    -- before the crafts that use them.
    for _, id in ipairs(sortedIds(smeltWant)) do
        local sm, n = smeltOf(id), smeltWant[id]
        local pts = stationPoints("forge") or {}
        local bar = itemName(id)
        add({ key = "smelt:" .. prof .. ":" .. id, kind = "craft", points = pts, extra = "smelt",
              -- (weight 1: a far forge counts as far; at 0.5 the route would
              -- cross the zone to smelt before the steps on the way)
              optional = not smeltNeeded[id] or nil, weight = smeltNeeded[id] and 1 or 1.5,
              deps = smeltBankOre[id] and { "bank:" .. prof } or nil,
              icon = profIcon("Mining"), station = "forge",
              -- Done in the Mining (smelting) window: the hint shows it there.
              prof = "Mining", serves = prof, recipe = "Smelt " .. bar:gsub(" Bar$", ""),
              makeCount = n, planned = n, reagents = { [sm.from] = sm.n }, bankTakes = smeltBankOre[id] and { [sm.from] = smeltBankOre[id] } or nil,
              text = string.format("Smelt |cffffd100%d|r %s at a forge", n, bar),
              details = { string.format("%d %s for your %s crafts, from %d %s%s.", n, bar, prof, n * sm.n,
                              itemName(sm.from), smeltBankOre[id] and " (some from your bank)" or ""),
                          "Flow sends you to the forge quickest to reach (flights counted): one you've used, or the one by a blacksmith." },
              blockedBy = smeltBlocked(id) })
    end

    -- Bank step: what the plan takes out of your bank, first.
    local fromBank, fetch = {}, {}
    for _, id in ipairs(sortedIds(bankPull)) do
        local n = math.min(bankPull[id], SP.BankCount(id))
        if n > 0 then
            fromBank[#fromBank + 1] = string.format("%d %s", n, itemName(id))
            fetch[id] = n   -- (Flow Banker's Take out reads this: Banker.lua, 0.35.353)
        end
    end
    if #fromBank > 0 then
        local seen = ns.db.bank and ns.db.bank.seenAt
        add({ key = "bank:" .. prof, kind = "merchant", points = bankPts, npcs = bankNames,   -- (a town errand, not an item drop: near first and the buff steps read "collect" as killing)
              optional = not bankNeeded or nil, weight = bankNeeded and 0.5 or 1.5, fetch = fetch, craftFetch = true,
              text = "Get from your bank: " .. table.concat(fromBank, ", "),
              details = { string.format("For your %s crafts. Take them out at the banker.", prof),
                          SP.BankNote(seen) },
              blockedBy = bankBlocked })
    end

    -- Still short: group by where it comes from: one step per node type / mob group.
    local nodes = {}
    for id, n in pairs(raw) do
        pause()
        watched[id] = true
        local s = src(id)
        local name = itemName(id)
        if s and s.gather then
            local key = s.node or s.gather
            local nd = nodes[key] or { src = s, items = {}, count = 0 }
            nodes[key] = nd
            nd.items[#nd.items + 1] = string.format("%d %s", n, name)
            nd.count = math.max(nd.count, math.ceil(n / (s.yield or 1)))
        elseif s and s.fished then
            -- Comes from your Fishing step; nothing to farm for it.
            watched[id] = true
        elseif s and s.drops then
            -- Fish you'll catch levelling Fishing anyway cook just as well:
            -- they come off the meat to farm (and the recipe goes on the route).
            local fishStep, fishSrc, fishId = SP.FishAlternative(steps, id)
            if fishStep and ns.profChoice.SoldFrom(prof, { id = fishId }) then fishStep = nil end   -- (26.53.95: you sell your fish)
            local fromFish = 0
            if fishStep then
                fromFish = math.min(n, math.floor(SP.PlannedCatch(SP.lastTargets) * (fishSrc.share or 0.7)))
                if fromFish > 0 then
                    watched[fishId] = true
                    local r = recipeStop(prof, fishStep, known, rank)
                    if r then add(r) end
                end
            end
            n = n - fromFish
            SP.lastFromFish = fromFish  -- (for /flow prof plan and tests)
            if n > 0 then
            -- Other materials that level the same (wolf meat or boar meat): any of them will
            -- do, so their mobs count too.
            local ids = SP.Alternatives(steps, id)
            local names, mobs, rates = {}, {}, 0
            for _, aid in ipairs(ids) do
                local as = src(aid)
                names[#names + 1] = itemName(aid)
                for _, m in ipairs(as.drops) do mobs[#mobs + 1] = m end
                rates = rates + SP.DropRate(aid)
            end
            local rate = rates / #ids
            local kills = math.ceil(n / math.max(rate, 0.05))
            local _, seenKills = SP.DropRate(id)
            for _, m in ipairs(mobs) do ns.places:Warm(m); pause() end   -- (26.53.55: 12 ms of one frame, all of them at once)
            local pts = npcPoints(mobs)
            pause()
            local details = {
                string.format("About %d kills: roughly 1 in %d drops one%s.", kills, math.floor(1 / rate + 0.5),
                    seenKills >= 5 and " (from your own loot)" or ""),
                "Drops from: " .. table.concat(mobs, ", ") .. ".",
            }
            if t.optional then
                table.insert(details, 1, prof .. " isn't needed for a quest: loot these as you quest. No need to stop just for this.")
            end
            if fromFish > 0 then
                details[#details + 1] = string.format("%d fewer than without fishing: about %d %s from your Fishing step cook just as well.",
                    fromFish, fromFish, itemName(fishId))
            end
            local have = 0
            for _, aid in ipairs(ids) do watched[aid] = true; have = have + count(aid) end
            add({ key = "farm:" .. id, kind = "kill", points = pts, npcs = mobs, area = true,
                  -- Optional (no quest needs it): never a step of its own; loot the
                  -- mobs your quests and travel bring you to (Nav.lua: alongGoals).
                  along = t.optional or nil,
                  -- Which profession, what it drops and how many: the mobs get the
                  -- profession's icon over their nameplates, and a line in their
                  -- tooltip (QuestMarks.lua, 0.35.319).
                  prof = prof, loot = table.concat(names, " or "), have = have, need = have + n,
                  farm = ids,   -- (26.52.92: the item numbers, for how long one takes from each mob: KillCost.lua)
                  -- Progress like a quest objective: what you carry / what the plan uses.
                  text = string.format("Loot %s %s (~%d kills)", table.concat(names, " or "), ns.Progress(have, have + n), kills),
                  details = details,
                  blockedBy = #pts == 0 and ("no known " .. name .. " drops nearby") or nil })
            end
        elseif s and s.vendor then
            pause()
            local pts, _, sellers = vendorPoints(id)
            add({ key = "buy:" .. id, kind = "merchant", points = pts, npcs = sellers,
                  cost = SP.Price(id) and SP.Price(id) * n or nil, buys = SP.VendorBuys(id, name, n, prof),
                  text = string.format("Buy %d %s", n, name),
                  blockedBy = #pts == 0 and ("Flow doesn't know who sells " .. name) or nil })
        elseif s and s.made then
            -- You make it yourself (Heavy Grinding Stone for Green Iron Leggings).
            add({ key = "need:" .. id, kind = "collect", points = { playerPoint() },
                  text = string.format("Make %d %s (%s)", n, name, s.made),
                  blockedBy = string.format("make %d %s first (%s)", n, name, s.made) })
        else
            -- Nothing drops or sells it in Flow's data: the auction house, on a price Flow has seen there.
            local price = ns.buyWays.Prices()(id)
            local cost = SP.AuctionCost(n, price)
            local okA, ahPts = pcall(SP.AuctionPoints)
            -- (0.35.1025) Only for a profession you chose "Level it fast" for (ProfChoice.lua): "As I go"
            -- never sends you to buy (a contributor's wish), and says how to have it bought.
            local fast = not ns.profChoice or ns.profChoice.IsFast(prof)
            if cost and okA and #ahPts > 0 and fast then
                local money = ns.auction.Money
                add({ key = "need:" .. id, kind = "buy", points = ahPts, cost = cost, buys = SP.AuctionBuys(id, name, n, price, money, prof),
                      text = SP.AuctionText(n, name, cost, money),
                      details = { string.format("Nothing Flow knows of drops or sells %s. At the auction house it was about %s each when Flow last looked.",
                                      name, (money or ns.Money)(math.floor(price))),
                                  "The price there changes: look before you buy. The route waits until you have the money." } })
            else
                add({ key = "need:" .. id, kind = "collect", points = { playerPoint() },
                      text = string.format("Get %d %s", n, name),
                      blockedBy = SP.NeedWhy(name, cost, okA and #ahPts > 0, fast) })
            end
        end
    end
    for node, nd in pairs(nodes) do
        pause()
        local s = nd.src
        local gr = A.Skill(s.gather)
        local pts, onMap = objectPoints(s.objects)
        local blocked
        if not gr then blocked = "needs " .. s.gather .. " (or buy them)"
        elseif gr < (s.skill or 1) then blocked = string.format("needs %s %d", s.gather, s.skill)
        elseif #pts == 0 then blocked = "no known " .. node .. " in Flow's data"
        end
        if s.gather == "Mining" and not hasTool("Mining", 2901) and not blocked then blocked = "needs a Mining Pick" end
        handled[s.gather] = true
        add({ key = "gather:" .. node, kind = "gather", prof = s.gather, points = pts,
              text = string.format("%s %s (about %d) for %s", s.gather == "Mining" and "Mine" or "Gather",
                  node, nd.count, table.concat(nd.items, ", ")),
              details = { onMap and "Nearest ones on this map; the route picks the ones on your way."
                              or "None on this map: these are elsewhere." },
              blockedBy = blocked })
    end

    -- Gathering profession with nodes (Mining): the veins themselves skill up.
    if g.nodes then
        local best
        for _, nd in ipairs(g.nodes) do
            if rank >= nd.learn and rank < nd.grey then best = nd end
        end
        if best and not nodes[src(best.item).node] then
            local s = src(best.item)
            local c = rank < best.yellow and 1 or (rank < best.green and 0.6 or 0.2)
            local pts = objectPoints(s.objects)
            add({ key = "gather:" .. s.node, kind = "gather", prof = "Mining", points = pts,
                  text = string.format("Mine %s (about %d) for skill", s.node, math.ceil((t.target - rank) / c)),
                  details = { "Smelting the ore at a forge raises Mining too." },
                  blockedBy = (not hasTool("Mining", 2901) and "needs a Mining Pick")
                      or (#pts == 0 and ("no known " .. s.node .. " in Flow's data")) or nil })
        end
    end

    if not reaches then
        add({ key = "skillplan:more:" .. prof, kind = "skill", points = { playerPoint() }, anywhere = true, opens = prof,   -- (0.35.1029: button 1 opens it)
              text = string.format("%s past %d: open the %s window so Flow learns your recipes", prof, rank, prof),
              blockedBy = "Flow's guide data runs out here" })
    end
end

-- (26.51.32) Within a profession, the lookups that take time, each its own part of "gather: skillplan"
-- ("First Aid: NPCs' places"): First Aid took 35 ms and Cooking 31 at worst and nothing said whether that was
-- the mobs that drop their materials, the sellers, the nodes or the working out of the crafts.
SP.LOOKS = { npc = "NPCs' places", vendor = "sellers' places", object = "objects' places", simulate = "the crafts worked out" }
local lookMs = {}
local lookClock = debugprofilestop
local function timedLook(kind, fn)
    return function(...)
        if not lookClock then return fn(...) end
        local t0 = lookClock()
        local a, b, c, d = fn(...)
        lookMs[kind] = (lookMs[kind] or 0) + lookClock() - t0
        return a, b, c, d
    end
end
npcPoints = timedLook("npc", npcPoints)
vendorPoints = timedLook("vendor", vendorPoints)
objectPoints = timedLook("object", objectPoints)
-- (26.52.79) Who sells it, for other parts of Flow: its sellers' spots on your continent, whether on this map, their names.
function SP.VendorPoints(itemId) return vendorPoints(itemId) end
simulate = timedLook("simulate", simulate)

-- (26.51.32) The gathering in three kinds of piece: the start (what to raise), one profession, the end (one
-- step for what two professions want). "gather: skillplan" took 55 ms in one frame (Cooking and First Aid
-- together): the route's spread-out gathering now gives it a frame a profession (provider.slices, Nav.lua).
local function gatherBegin()
    handled, watched = {}, {}   -- (new ones, not emptied: a gathering that waits for its next frame keeps its own)
    SP.lastTargets = SP:Targets()   -- (fishing feeds cooking: SP.PlannedCatch)
    SP.lastFromFish = 0
    SP.lastUpgrades = {}
    SP.lastWaiting = {}
    SP.buyLater = {}      -- (vendor materials left for when their craft is ready: SP.BuyNow)
    SP.ForgetFarmable()   -- (you may have moved zone since the last gather)
    local profs = {}
    for prof, t in pairs(SP.lastTargets) do profs[#profs + 1] = { prof = prof, t = t } end
    return {}, profs
end
-- (Each profession's time is listed under "gather: skillplan" in /flow perf, so a slow gather says which
-- profession costs; and its lookups, SP.LOOKS.)
local function timedPart(prof, fn)
    local clock, addPart = debugprofilestop, ns.perf and ns.perf.AddPart
    wipe(lookMs)
    local t0 = clock and addPart and clock()
    local ok, res = pcall(fn)
    if not ok then ns:Log("skillplan", prof .. ": " .. tostring(res)) end
    if t0 then
        addPart("gather: skillplan", prof, clock() - t0)
        for kind, ms in pairs(lookMs) do addPart("gather: skillplan", prof .. ": " .. (SP.LOOKS[kind] or kind), ms) end
    end
    return not ok or res
end
local function gatherOne(prof, t, out)
    timedPart(prof, function() planProfession(prof, t, out) return true end)
end
-- (26.52.41) One profession over as many frames as it needs: Cooking alone took 36 ms, more than two frames at 60 a
-- second. What it works out along the way is this gathering's own: a gathering in one go in between (N:Collect) starts
-- fresh, and this one goes on with its own.
local KEEPS = { "lastTargets", "lastFromFish", "lastUpgrades", "lastWaiting", "buyLater" }
local function gatherSliced(prof, t, out)
    local step = ns.nav.Sliced(function(pause) planProfession(prof, t, out, pause) end)
    local mine
    local function keep()
        mine = { handled = handled, watched = watched }
        for _, k in ipairs(KEEPS) do mine[k] = SP[k] end
    end
    keep()
    return function()
        handled, watched = mine.handled, mine.watched
        for _, k in ipairs(KEEPS) do SP[k] = mine[k] end
        local done = timedPart(prof, step)
        keep()
        return done
    end
end
-- (26.53.115) What the last gathering found, back after a self-test that gathered: it went by the usual choices for the
-- professions, not yours (ProfChoice.lua).
ns:Register("testAside", "skill plan", {
    take = function()
        local was = { handled = handled, watched = watched, lastStops = SP.lastStops }
        for _, k in ipairs(KEEPS) do was[k] = SP[k] end
        return was
    end,
    back = function(was)
        handled, watched, SP.lastStops = was.handled, was.watched, was.lastStops
        for _, k in ipairs(KEEPS) do SP[k] = was[k] end
    end,
})
local function gatherEnd(out)
    -- Drop steps with no place at all, unless blocked (those are listed, not routed).
    local kept, seen = {}, {}
    for _, g in ipairs(out) do
        g.points = g.points or {}
        if seen[g.key] then
            -- Two professions want the same step (e.g. Copper Veins): one step, both reasons.
            for _, d in ipairs(g.details or {}) do table.insert(seen[g.key].details, d) end
            local a, b = seen[g.key].because, g.because
            if type(a) == "string" and type(b) == "string" and a ~= b then seen[g.key].because = a .. " " .. b end
        elseif #g.points > 0 or g.blockedBy then
            kept[#kept + 1] = g; seen[g.key] = g
        end
    end
    SP.lastStops = kept
    -- The profession window's panel shows this plan: bring it up to date
    -- (the upgrade you just made is in your bags, so it's off the plan).
    if ns.craftHint and ns.craftHint.PlanChanged then ns.craftHint.PlanChanged() end
    return kept
end
-- Pure but for the three above: a gathering a piece at a time. -> step() -> done, the steps (when done)
-- one may return a step of its own (-> true when that profession is done): it's called once a frame until then.
function SP.Slices(begin, one, finish)
    local out, profs, k, part
    return function()
        if not out then
            out, profs, k = begin()
            k = 0
            if #profs > 0 then return false end
        end
        if not part then
            k = k + 1
            local e = profs[k]
            part = e and one(e.prof, e.t, out) or nil
        end
        if part and not part() then return false end
        part = nil
        if k < #profs then return false end
        return true, finish(out)
    end
end

ns:Register("navGoal", "skillplan", {
    collect = function()
        local out, profs = gatherBegin()
        for _, e in ipairs(profs) do gatherOne(e.prof, e.t, out) end
        return gatherEnd(out)
    end,
    slices = function() return SP.Slices(gatherBegin, gatherSliced, gatherEnd) end,
})

-- Re-plan when an item the plan counts changes (ore mined, bar smelted...).
local lastCounts = {}
ns:On("BAG_UPDATE_DELAYED", function()
    if ns.Paused() then return end   -- (in a dungeon: the route is gathered when you're out)
    local changed = false
    for id in pairs(watched) do
        local c = count(id)
        if lastCounts[id] ~= c then lastCounts[id] = c; changed = true end
    end
    if changed and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("bag count of a planned item") end
    -- Moving things in or out of the bank: read it again.
    if bankOpen then rereadBank() end
end)
ns:On("SKILL_LINES_CHANGED", function() if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("SKILL_LINES_CHANGED") end end)

-- /flow prof plan: what the planner thinks, profession by profession.
function SP:Explain()
    local any = false
    for prof, t in pairs(SP:Targets()) do
        any = true
        local rank, max = A.Skill(prof)
        local to = (max and max > 0) and math.min(t.target, max) or t.target
        ns:Print(string.format("%s %s -> %d%s%s", prof, tostring(rank), to, to < t.target and (" (cap; wants " .. t.target .. ")") or "",
            t.quest and (" (" .. t.quest .. ")") or ""))
        local g = ns:Get("profGuide", prof)
        if g and g.steps and rank then
            local crafts, order = simulate(prof, g.steps, rank, to)
            for _, s in ipairs(order) do
                local mats = {}
                for id, q in pairs(s.mats or {}) do
                    mats[#mats + 1] = string.format("%d %s (have %d)", math.ceil(crafts[s]) * q, itemName(id), count(id))
                end
                print(string.format("  %d x %s: %s", math.ceil(crafts[s]), s.recipe, table.concat(mats, ", ")))
            end
        end
    end
    if not any then ns:Print("no profession needs raising right now.") end
    for _, g in ipairs(SP.lastStops or {}) do
        print(string.format("  step: %s%s", g.text or g.key, g.blockedBy and ("  [blocked: " .. g.blockedBy .. "]") or ""))
    end
end

SP._simulate = simulate  -- for /flow test
SP._plan = planProfession
