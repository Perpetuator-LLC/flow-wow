-- "Get my XP bonuses" (0.35.1030): one route choice for the lasting XP bonuses (Boons.lua's "boon"
-- registrations), off as it comes and not checked in game yet.
--
-- "A box somewhere on the route that tells me to go get the mats and the cooking stuff to make the Well
-- Fed that gives me the XP bonus, and how to get my sleeping bag, and whatever else I should be doing to
-- maximize XP." (the maintainer, 13 Dec 2026)
--
-- Ticked, it does three things:
--   * a boon's quest chain (the Cozy Sleeping Bag's six quests) is let onto the route though its quests
--     are low level for you: the chain only, never every low quest (Goals.lua's pickups ask XB.Allows).
--     Its pickups started by an object (the bag's are all objects) are placed from the quest data
--     (QuestData.lua: objectStarter), and a leg in the other faction's land says so.
--   * Well Fed upkeep: with fewer than BN.FOOD_WANT Well Fed dishes in your bags, a step to cook some
--     from a Cooking recipe you know whose dish makes you Well Fed (its tooltip says so) and whose
--     materials you hold. Eating one before a pull is the Flow key's food rule (BuffItems.lua), as before.
--   * the sleeping bag's buff kept up, lightly: a status icon above the key only when lying down a minute
--     costs nothing (in an inn or city, or on a flight) and the bag is ready. Never a route step, never a sound.
-- How much each bonus gives is the game's word once Flow has read the buff's text (Boons.lua BN.Effect);
-- until then every line says "about" and the diagnostics say "from guides".

local _, ns = ...
local A = ns.api
local BN = ns.boons
local XB = {}
ns.xpBonus = XB

XB.KIND = "xpBonuses"
XB.MAX_LEVEL = 60

-- (Ticking or unticking it asks for a fresh look at the quests on offer: the chain's are in zones the
-- usual scan leaves out.)
local wasOn
function XB.On()
    local on = ns.nav and ns.nav.Includes and ns.nav:Includes(XB.KIND) and true or false
    if wasOn ~= nil and on ~= wasOn then
        XB.Forget()
        if ns.quests and ns.quests.MarkDirty then ns.quests:MarkDirty() end
    end
    wasOn = on
    return on
end

ns:Register("routeKind", XB.KIND, { order = 15, default = false, custom = false,
    label = "Get my XP bonuses (sleeping bag, Well Fed; not checked in game yet)", short = "XP bonuses",
    tip = "The Cozy Sleeping Bag's quest chain, though its quests are low level for you (only that chain), "
        .. "cooking Well Fed food when you're low on it, and a quiet reminder to lie in your bag when it costs nothing. "
        .. "Guides say about +3% XP from the bag and +5% from kills while Well Fed; Flow says \"about\" until it has read the buffs on you. "
        .. "Not checked in game yet.",
    match = function(g) return g.boon ~= nil or g.provider == "xpbonus" end })

-------------------------------------------------------------------------------
-- The chains
-------------------------------------------------------------------------------

local chainCache, chainAt = nil, -999
-- { [questID] = boonKey } for every quest of a boon's chain still to do (asked of Questie; kept 30 s).
function XB.ChainSet(now)
    now = now or GetTime()
    if chainCache and now - chainAt < 30 then return chainCache end
    local Q = ns.quests
    local chains = {}
    if Q and Q.QuestieGet then
        local function get(id) return Q:QuestieGet("GetQuest", id) end
        for key, b in ns:Each("boon") do
            if b.quest and get(b.quest) then
                local ok, chain = pcall(BN.Chain, b.quest, get, function(id) return Q:IsCompleted(id) end, function(id) return Q:InLog(id) end)
                if ok then chains[key] = chain end
            end
        end
    end
    chainCache, chainAt = BN.ChainSet(chains), now
    return chainCache
end
function XB.Forget() chainCache = nil end   -- (tests)

-- Pure: is a quest let past the low-level filter? on: the choice; set: XB.ChainSet().
function XB.AllowsIn(on, set, id)
    return on and type(set) == "table" and set[id] or nil
end
function XB.Allows(id)
    if not XB.On() then return nil end
    return XB.AllowsIn(true, XB.ChainSet(), id)
end

-- Whose land a zone is (Questie's zone numbers, the ones a boon's chain goes through and their neighbours).
XB.LAND = {
    [12] = "Alliance", [1] = "Alliance", [40] = "Alliance", [38] = "Alliance", [44] = "Alliance", [10] = "Alliance",
    [11] = "Alliance", [141] = "Alliance", [148] = "Alliance", [1519] = "Alliance", [1537] = "Alliance", [1657] = "Alliance",
    [14] = "Horde", [215] = "Horde", [85] = "Horde", [130] = "Horde", [17] = "Horde", [1637] = "Horde", [1497] = "Horde", [1638] = "Horde",
}
-- Pure: a line for a step in the other faction's land (nil: your own or shared land).
function XB.LandLine(zone, faction)
    local land = XB.LAND[tonumber(zone) or 0]
    if not land or not faction or land == faction then return nil end
    return land .. " land: its guards attack you (guides advise level 30 or more for the bag's legs there)."
end

-- A chain step's lines: what it's for, how sure, and whose land.
function XB.Decorate(g, key, zone)
    local b = ns:Get("boon", key)
    if not (g and b) then return g end
    g.boon, g.milestone = key, true
    g.details = g.details or {}
    local e = BN.EffectNow(key)
    g.details[#g.details + 1] = string.format("For the %s: %s%s. On your route by Get my XP bonuses, though it's low level for you.",
        tostring(b.name), BN.EffectText(e), e.read and "" or " (guides say; not read in the game yet)")
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local land = XB.LandLine(zone, faction)
    if land then g.details[#g.details + 1] = land end
    return g
end

-------------------------------------------------------------------------------
-- Well Fed food
-------------------------------------------------------------------------------

local function bankCount(id) return ns.db.bank and ns.db.bank.items and ns.db.bank.items[id] or 0 end
local function have(id) return (A.Count and A.Count(id) or 0) + bankCount(id) end

local fedMemo = {}
-- Does an item make you Well Fed? Its tooltip says (nil until the game has the tooltip).
function XB.Feeds(id)
    if not id then return nil end
    if fedMemo[id] ~= nil then return fedMemo[id] end
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if not (ok and data and data.lines and #data.lines > 0) then return nil end
    local lines = {}
    for _, l in ipairs(data.lines) do lines[#lines + 1] = A.Safe(l.leftText) end
    local fed = ns.buffItems.IsBuffFood(lines)
    fedMemo[id] = fed
    return fed
end

-- Well Fed food in your bags: { { id, name, n } }.
function XB.Foods()
    local out = {}
    for _, it in ipairs(BN.BagItems()) do
        if type(it.line) == "string" and it.line:lower():find("well fed", 1, true) then
            out[#out + 1] = { id = it.id, name = it.name, n = it.n }
        end
    end
    return out
end

-- Your Cooking recipes: { { name, item, can, fed, reagents } }.
function XB.Recipes()
    local known = ns.recipes and ns.recipes:Known("Cooking")
    local out = {}
    for name, r in pairs(known or {}) do
        if type(r) == "table" and r.item then
            local can = ns.heldMats and ns.heldMats.Can and (ns.heldMats.Can(r, have)) or 0
            out[#out + 1] = { name = name, item = r.item, can = can or 0, fed = XB.Feeds(r.item), reagents = r.reagents }
        end
    end
    return out
end

function XB.Choice()
    return BN.FoodChoice({ level = A.Safe(UnitLevel("player")), max = XB.MAX_LEVEL, foods = XB.Foods(), recipes = XB.Recipes() })
end

-- Where to cook: a campfire where you stand when you can make one, else every fire Flow has seen work.
local function firePoints()
    local SP = ns.skillPlan
    if SP and SP.CanCampfire and SP.CanCampfire() then
        local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
        if p then return { { map = p.map, x = p.x, y = p.y, cont = p.cont, wx = p.wx, wy = p.wy } }, true end
    end
    local pts = SP and SP.LearnedStationPoints and SP.LearnedStationPoints("fire", ns.db.actions and ns.db.actions.stations) or {}
    return pts, false
end

-- Pure: the cooking step for a choice (nil: none to make). points, campfire: where (firePoints).
function XB.CookGoal(choice, effect, points, campfire)
    if type(choice) ~= "table" or choice.kind ~= "cook" then return nil end
    local r = choice.recipe
    local details = {
        string.format("Well Fed: %s%s.", BN.EffectText(effect), effect and effect.read and "" or " (guides say; not read in the game yet)"),
        string.format("You have %d Well Fed dish%s in your bags; you hold the materials for %d %s.", choice.have or 0,
            (choice.have or 0) == 1 and "" or "es", r.can or 0, tostring(r.name)),
        "Eat one before you pull: the Flow key offers it when you're about to fight and not Well Fed.",
    }
    if campfire then details[#details + 1] = "No fire needed: Flow's key can make a campfire where you stand." end
    local blocked
    if not points or #points == 0 then blocked = "needs a cooking fire (none known yet; a campfire needs Simple Wood and Flint and Tinder)" end
    return {
        key = "xpbonus:cook:" .. tostring(r.name), kind = "craft", weight = 0.5,
        points = points or {}, anywhere = campfire or nil,
        prof = "Cooking", recipe = r.name, makeCount = choice.count, planned = choice.count, station = "fire", reagents = r.reagents,
        title = "Well Fed", text = string.format("Cook %d %s (Well Fed: %s)", choice.count, tostring(r.name), BN.EffectText(effect)),
        details = details, blockedBy = blocked,
    }
end

ns:Register("navGoal", "xpbonus", {
    collect = function()
        if not XB.On() then return nil end
        local okC, choice = pcall(XB.Choice)
        if not okC then return nil end
        local pts, camp = firePoints()
        local g = XB.CookGoal(choice, BN.EffectNow("wellFed"), pts, camp)
        return g and { g } or nil
    end,
})

-------------------------------------------------------------------------------
-- The sleeping bag, kept up quietly
-------------------------------------------------------------------------------

local BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
function XB.BagState()
    local b = ns:Get("boon", "sleepingBag")
    if not b then return {} end
    local up, left = A.Buff("player", b.aura)
    local ready = A.Count(b.item) > 0 and BN.NoteCooldown("sleepingBag", b.item) or 0
    return {
        own = A.Count(b.item) > 0, left = up and (left or 0) or 0, ready = ready or 0,
        fighting = UnitAffectingCombat("player") and true or false, dead = UnitIsDeadOrGhost("player") and true or false,
        resting = IsResting and IsResting() and true or false, still = UnitOnTaxi and UnitOnTaxi("player") and true or false,
    }
end
ns:Register("status", "sleepingBag", { order = 40, get = function()
    if not XB.On() then return nil end
    local s = XB.BagState()
    if not BN.BagMoment(s) then return nil end
    local e = BN.EffectNow("sleepingBag")
    return { icon = BAG_ICON, text = "", color = ns.theme and ns.theme.muted or { 0.7, 0.7, 0.7 },
        tip = string.format("Lie in your Cozy Sleeping Bag for a minute (use it from your bags): %s%s.%s", BN.EffectText(e),
            e.read and "" or " (guides say; not read in the game yet)",
            (s.left or 0) > 0 and string.format(" Yours has %d min left.", math.floor(s.left / 60)) or "") }
end })

-------------------------------------------------------------------------------
-- The diagnostics ("--- xp bonuses", with Boons.lua's lines)
-------------------------------------------------------------------------------

local function clock(s)
    if type(s) ~= "number" or s <= 0 then return "none" end
    if s == math.huge then return "no end" end
    if s >= 3600 then return string.format("%.1f h", s / 3600) end
    return string.format("%d min", math.floor(s / 60 + 0.5))
end
function XB.Lines()
    local out = { "  Get my XP bonuses (route choice): " .. (XB.On() and "ON" or "off") }
    for key in pairs(BN.GUIDE) do
        local e = BN.EffectNow(key)
        out[#out + 1] = string.format("    %s gives %s: %s%s", key, BN.EffectText(e),
            e.from == "game" and "read from the game here" or (e.from == "shared" and "read from the game by a player who shared it" or "from guides"),
            e.cd and string.format("; ready again after %s (%s)", clock(e.cd), (ns.db.boons.cd or {})[key] and "the game's wait" or "from guides") or "")
        local b = ns:Get("boon", key)
        if b and b.aura then
            local up, left = A.Buff("player", b.aura)
            out[#out + 1] = string.format("    %s on you: %s", b.aura, up and clock(left) .. " left" or "no")
        end
    end
    local set = XB.ChainSet()
    local n = 0
    for id, key in pairs(set) do
        n = n + 1
        if n <= 8 then out[#out + 1] = string.format("    chain quest %d (%s): %s", id, key, XB.On() and "let onto the route past the low-level filter" or "would be let on with the choice ticked") end
    end
    if n == 0 then out[#out + 1] = "    chain quests still to do: none (done, or Questie hasn't the chain)" end
    local okC, choice = pcall(XB.Choice)
    if okC then
        local foods = {}
        for _, f in ipairs(XB.Foods()) do foods[#foods + 1] = string.format("%d x %s", f.n or 0, tostring(f.name)) end
        out[#out + 1] = "    Well Fed food in your bags: " .. (#foods > 0 and table.concat(foods, ", ") or "none")
        local recipes = {}
        for _, r in ipairs(XB.Recipes()) do
            if r.fed ~= false then recipes[#recipes + 1] = string.format("%s (%s, can make %d)", r.name, r.fed == nil and "tooltip not read yet" or "Well Fed", r.can) end
        end
        table.sort(recipes)
        out[#out + 1] = "    Cooking recipes whose dish makes you Well Fed: " .. (#recipes > 0 and table.concat(recipes, "; ") or "none known")
        out[#out + 1] = "    food choice: " .. tostring(choice.kind) .. (choice.recipe and (": cook " .. tostring(choice.count) .. " " .. tostring(choice.recipe.name)) or "")
    else
        out[#out + 1] = "    food choice failed: " .. tostring(choice)
    end
    local okB, s = pcall(XB.BagState)
    if okB then
        out[#out + 1] = string.format("    sleeping bag: %s, ready %s, a good moment to lie in it now: %s", s.own and "in your bags" or "not in your bags",
            (s.ready or 0) > 0 and ("in " .. clock(s.ready)) or "now", BN.BagMoment(s) and "yes" or "no")
    end
    return out
end
