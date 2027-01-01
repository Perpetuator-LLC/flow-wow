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

ns:Register("routeKind", XB.KIND, { order = 15, default = false, custom = false, profMode = false,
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

-- (26.51.45) The bank as Flow reads it everywhere (SkillPlan.lua SP.BankCount: Flow Banker's record, and what the
-- game says the bank holds when it knows more), not the record alone.
local function bankCount(id)
    local SP = ns.skillPlan
    if SP and SP.BankCount then
        local ok, n = pcall(SP.BankCount, id)
        if ok and type(n) == "number" then return n end
    end
    return ns.db.bank and ns.db.bank.items and ns.db.bank.items[id] or 0
end
local function have(id) return (A.Count and A.Count(id) or 0) + bankCount(id) end
XB.BankCount = bankCount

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
        -- (26.53.11: not one the bags let go, OneFood.lua: they'd be kept for this, or counted and then gone.)
        if it.fed and not ns.oneFood.Goes(it.id) then
            out[#out + 1] = { id = it.id, name = it.name, n = it.n }
        end
    end
    return out
end

-- Pure: that food in words, for the diagnostics, those the bags let go too (26.53.190: "none" was said while 83 dishes
-- were on their way to the vendor). items: BN.BagItems'; goes(id) -> is it on its way out?
function XB.FoodWords(items, goes)
    local out = {}
    for _, it in ipairs(items or {}) do
        if it.fed then
            out[#out + 1] = string.format("%d x %s%s%s", it.n or 0, tostring(it.name), it.xp and " (its tooltip says XP)" or "", goes(it.id) and " (on its way out: one food is enough)" or "")
        end
    end
    return #out > 0 and table.concat(out, ", ") or "none"
end

-- Your Cooking recipes: { { name, item, can, fed, reagents, where } }. where (26.51.28): what of the materials
-- for `can` is in your bank, in words ("the Raw Brilliant Smallfish is in your bank"; nil: all in your bags).
-- pause (26.52.36): N.Sliced's, called between them (nil: in one go).
function XB.Recipes(pause)
    local known = ns.recipes and ns.recipes:Known("Cooking") or {}
    local CB = ns.craftBank
    local out, names = {}, {}
    for name in pairs(known) do names[#names + 1] = name end   -- (a list of its own: a recipe may be learned between two pieces)
    for _, name in ipairs(names) do
        local r = known[name]
        if pause then pause() end
        if type(r) == "table" and r.item then
            local can = ns.heldMats and ns.heldMats.Can and (ns.heldMats.Can(r, have)) or 0
            local e = { name = name, item = r.item, can = can or 0, fed = XB.Feeds(r.item), reagents = r.reagents }
            if CB and e.can > 0 and type(r.reagents) == "table" then
                local okW, rows = pcall(CB.Takes, { reagents = r.reagents, makeCount = e.can }, CB.Stock(CB.BagsOf, CB.BankOf))
                e.rows = okW and rows or nil
                e.where = okW and CB.Where(rows, CB.ItemName) or nil
            end
            out[#out + 1] = e
        end
    end
    return out
end

-- (26.51.28) Is the trip worth the buff? The XP-bonus food went first on the route from a long way off: one
-- Brilliant Smallfish, about 45 seconds' worth of XP, ahead of a trip of minutes. The rule: a step for the
-- XP-bonus food may take you out of your way at most as long as the XP it gives is worth.
--   Each dish: its buff's minutes x its percent ("about +5% XP from kills for 15 min" = 45 seconds of XP),
--   counted as if you killed all through it (the most it can give: a fair upper bound).
--   Out of your way: what the step (and the bank visit for its materials) adds to the route, in running yards
--   (N.RUN_SPEED, 7 yd a second: a flight or the hearthstone counts as the running it saves). The planner
--   weighs that: the step is optional with goal.detour = these yards (Planner.lua prune), so it's on the route
--   when a fire (and a bank) is on your way, or a campfire where you stand, and off it otherwise.
XB.RUN = 7   -- yards a second (Nav.lua N.RUN_SPEED)
-- Pure: seconds of XP `count` dishes are worth. effect: BN.Effect's ({ pct, secs }).
function XB.WorthSecs(count, effect)
    local pct = type(effect) == "table" and tonumber(effect.pct) or nil
    local secs = type(effect) == "table" and tonumber(effect.secs) or nil
    if not (pct and secs) or pct <= 0 or secs <= 0 then return 0 end
    return math.max(0, tonumber(count) or 0) * secs * pct / 100
end
-- Pure: how many yards out of your way they're worth. speed: yards a second (XB.RUN).
function XB.WorthYards(count, effect, speed)
    return math.floor(XB.WorthSecs(count, effect) * (speed or XB.RUN) + 0.5)
end
-- Pure: the step's line about it.
function XB.WorthLine(count, effect)
    local secs = XB.WorthSecs(count, effect)
    return string.format("Only on your route when it's on your way: %d dish%s worth about %s of XP, so Flow lets it take you at most about %d yd out of your way (a bank visit for it included).",
        count or 0, (count or 0) == 1 and " is" or "es are", secs >= 90 and string.format("%d minutes", math.floor(secs / 60 + 0.5)) or string.format("%d seconds", math.floor(secs + 0.5)),
        XB.WorthYards(count, effect))
end
-- Pure: a food step made worth its trip (changed in place).
function XB.Worth(g, count, effect)
    if type(g) ~= "table" then return g end
    g.optional = true
    g.detour = XB.WorthYards(count, effect)
    g.details = g.details or {}
    g.details[#g.details + 1] = XB.WorthLine(count, effect)
    return g
end

-- (0.35.1036) Well Fed food to buy: every food Flow has seen at a merchant (ns.db.prices, the price you saw)
-- or at the auction house (its latest price), whose own tooltip says Well Fed. Only food and drink (class 0,
-- sub 5) is looked at, and each item's tooltip once (fedMemo), so a long auction list stays cheap.
local FOOD_SUB = 5
-- (26.51.32) Each item's answer kept for the session (an item's class never changes): "gather: xpbonus" took
-- 55 ms at worst, the game asked about every one of some 7,800 priced items each minute (XB.Buys' list is kept
-- 60 s) to find the few that are food. Now the game is asked once an item; an answer it couldn't give is asked again.
local foodMemo = {}
XB.foodAsked = 0   -- (tests: how often the game was asked)
local function isFood(id)
    local v = foodMemo[id]
    if v ~= nil then return v end
    if not (C_Item and C_Item.GetItemInfoInstant) then return false end
    XB.foodAsked = XB.foodAsked + 1
    local ok, itemID, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, id)
    v = ok and class == 0 and sub == FOOD_SUB or false
    if ok and itemID then foodMemo[id] = v end
    return v
end
XB._IsFood = isFood   -- (tests)
local function needLevel(id)
    if not A.ItemInfo then return nil end
    local ok, _, _, _, _, req = pcall(A.ItemInfo, id)
    return ok and tonumber(req) or nil
end
local buyCache, buyAt = nil, -999
XB.BUYS_PIECE = 16   -- items looked at between two looks at the clock
-- (26.52.36) pause: N.Sliced's (nil: in one go). The first look of a session asks the game about each of some 7,900
-- priced items, 50 ms in one frame ("bags: the route's keep list", 24 Dec 08:42); with it, a few ms a frame.
function XB.Buys(now, pause)
    now = now or GetTime()
    if buyCache and now - buyAt < 60 then return buyCache end
    local out = {}
    local function look(prices, from)
        -- (Its items first, as a list of their own: a price may be learned between two pieces. What's known not to be
        -- food is left out here.)
        local ids = {}
        for id, price in pairs(prices) do
            if type(id) == "number" and type(price) == "number" and foodMemo[id] ~= false then ids[#ids + 1] = id end
        end
        for i, id in ipairs(ids) do
            if pause and (i % XB.BUYS_PIECE == 0 or isFood(id)) then pause() end   -- (a food's tooltip is read next)
            local price = prices[id]
            if type(price) == "number" and isFood(id) and XB.Feeds(id) then
                out[#out + 1] = { id = id, name = A.ItemInfo and A.ItemInfo(id) or nil, price = price, from = from, level = needLevel(id) }
            end
        end
    end
    look(ns.db.prices or {}, "vendor")
    local AH = ns.auction
    local okL, list = pcall(function() return AH and AH.LatestPrices and AH.LatestPrices() end)
    look(okL and type(list) == "table" and list or {}, "ah")
    buyCache, buyAt = out, now
    return out
end
-- (Tests: the kept list out of the way for fn, and back.)
function XB._FreshBuys(fn)
    local c, at = buyCache, buyAt
    buyCache, buyAt = nil, -999
    local ok, err = pcall(fn, function() buyCache, buyAt = nil, -999 end)
    buyCache, buyAt = c, at
    if not ok then error(err, 0) end
end

-- (26.52.30) Well Fed food in your mailbox or bought and on its way: { { id, name, n } }.
function XB.MailFoods()
    local BL, out, seen = ns.buyLog, {}, {}
    if not (BL and BL.AnyMail and BL.AnyMail()) then return out end
    local function look(id, name)
        if not id or seen[id] then return end
        seen[id] = true
        if isFood(id) and XB.Feeds(id) then
            local n = BL.MailCount(id, name) + BL.Coming(id)
            if n > 0 then out[#out + 1] = { id = id, name = name or (A.ItemInfo and A.ItemInfo(id)) or nil, n = n } end
        end
    end
    local box = ns.db.ledger and ns.db.ledger.mailbox
    for _, l in ipairs(box and box.letters or {}) do for _, it in ipairs(l.items or {}) do look(it.id, it.name) end end
    for id, e in pairs(ns.db.buyLog and ns.db.buyLog.coming or {}) do look(id, e.name) end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- pause (26.52.36): N.Sliced's, for a caller that works a piece a frame (never inside a pcall of its own: Lua 5.1
-- can't stop there). What's slow comes first, your bags last, so they're of the frame the choice is made in.
function XB.Choice(pause)
    local AH = ns.auction
    local buys = XB.Buys(nil, pause)
    local recipes = XB.Recipes(pause)
    local c = BN.FoodChoice({ level = A.Safe(UnitLevel("player")), max = XB.MAX_LEVEL, foods = XB.Foods(), recipes = recipes, buys = buys,
        mail = XB.MailFoods(), hold = ns.db.boons.dish, atHouse = AH and AH.IsOpen and AH.IsOpen() or false })
    if c.kind == "buy" and not (ns.tests and ns.tests.running) then ns.db.boons.dish = c.buy.id end
    return c
end

-- Who sells an item, as the quest data has it (vendors who'll sell to you): points, names.
local function vendorPoints(id)
    local Q = ns.quests
    local item = Q and Q.QuestieGet and Q:QuestieGet("GetItem", id)
    local spawns, names = {}, {}
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local friendly = ns.places and ns.places.FriendlyTo
    for _, npcId in ipairs(item and item.vendors or {}) do
        local npc = Q:QuestieGet("GetNPC", npcId)
        if npc and npc.spawns and not (friendly and not friendly(npc.friendlyToFaction, mine)) then
            spawns[#spawns + 1] = npc.spawns; names[#names + 1] = npc.name
        end
    end
    local pts = #spawns > 0 and Q.SpreadPoints and Q.SpreadPoints(spawns, 8, {}) or {}
    return pts, names
end
local function auctionPoints()
    local S = ns.services
    local ok, list = pcall(function() return S and S.All and S:All("auction", 20) end)
    local pts = {}
    for _, a in ipairs(ok and list or {}) do pts[#pts + 1] = { map = a.map, x = a.x, y = a.y } end
    return pts
end

-- (26.52.4) What the XP-bonus food keeps in your bags (Items/RouteKeep.lua). "flow seller just sold my brilliant
-- smallfish it told me to build for the XP bonus!?": the rule for food too weak for your level sold the dish
-- this file had you cook. The dish Flow picked (the one you have, will cook or will buy) is kept up to
-- RK.FOOD; more than that follows the usual rules.
-- Pure: the words. effect: BN.Effect's.
function XB.KeepReason(effect)
    return "Well Fed food Flow picked for you: " .. BN.EffectText(effect)
end
-- Pure: choice: BN.FoodChoice's; keep: how many. -> { { id, count, reason } }
function XB.KeepWants(choice, effect, keep)
    local out = {}
    if type(choice) ~= "table" then return out end
    local reason = XB.KeepReason(effect)
    local id = (choice.kind == "cook" and type(choice.recipe) == "table" and choice.recipe.item)
        or ((choice.kind == "buy" or choice.kind == "mail") and type(choice.buy) == "table" and choice.buy.id) or nil
    if id then out[#out + 1] = { id = id, count = keep, reason = reason } end
    local food = type(choice.food) == "table" and choice.food.id or nil
    if food and food ~= id then out[#out + 1] = { id = food, count = keep, reason = reason } end
    return out
end

XB.BECAUSE = "\"Get my XP bonuses\" is on, and you're short of Well Fed food."   -- (why it's on the route: WhyHere.lua)
-- Pure: the buying step for a choice (nil: none to buy). points, names: where and who (vendor or auctioneers).
function XB.BuyGoal(choice, effect, points, names)
    if type(choice) ~= "table" or (choice.kind ~= "buy" and choice.kind ~= "mail") then return nil end
    local b = choice.buy
    local name = tostring(b.name or ns.itemName.InStep(b.id, true))
    local ah = b.from == "ah"
    local function words(n) return string.format("Buy %d %s (Well Fed: %s)", n, name, BN.EffectText(effect)) end
    local details = {
        string.format("Well Fed: %s%s.", BN.EffectText(effect), effect and effect.read and "" or " (guides say; not read in the game yet)"),
        string.format("You have %d Well Fed dish%s in your bags and no Cooking recipe you hold the materials for.", choice.have or 0,
            (choice.have or 0) == 1 and "" or "es"),
        ah and "At the auction house: the price is the last one Flow saw there, and may have changed."
            or "From a vendor: the price is the one you saw there.",
        "Eat one before you pull: the Flow key offers it when you're about to fight and not Well Fed.",
    }
    if names and #names > 0 then details[#details + 1] = "Sold by " .. table.concat(names, ", ", 1, math.min(#names, 3)) .. "." end
    local blocked
    if not points or #points == 0 then
        blocked = ah and "Flow doesn't know where an auctioneer is yet" or "Flow doesn't know who sells it (no quest data for it)"
    end
    return XB.Worth({
        key = "xpbonus:buy:" .. tostring(b.id), kind = ah and "merchant" or "buy", weight = 0.6,
        points = points or {}, npcs = names and #names > 0 and names or nil, cost = choice.cost, item = b.id, because = XB.BECAUSE,
        keeps = { id = b.id, count = choice.count, reason = XB.KeepReason(effect) },
        -- (26.52.30) What it buys (BuySteps.lua): Flow Auctions lists it by this, and takes off what's in your mail.
        -- (kind "mail": it's all bought, so this step becomes the mailbox's.)
        buys = { item = b.id, name = name, need = choice.count, price = b.price, from = ah and "ah" or "vendor", words = words },
        title = "Well Fed", text = words(choice.count),
        details = details, blockedBy = blocked,
    }, choice.count, effect)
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
        string.format("You have %d Well Fed dish%s in your bags; you hold the materials for %d %s%s.", choice.have or 0,
            (choice.have or 0) == 1 and "" or "es", r.can or 0, tostring(r.name), r.where and (" (" .. r.where .. ")") or ""),
        "Eat one before you pull: the Flow key offers it when you're about to fight and not Well Fed.",
    }
    if campfire then details[#details + 1] = "No fire needed: Flow's key can make a campfire where you stand." end
    local blocked
    if not points or #points == 0 then blocked = "needs a cooking fire (none known yet; a campfire needs Simple Wood and Flint and Tinder)" end
    return XB.Worth({
        key = "xpbonus:cook:" .. tostring(r.name), kind = "craft", weight = 0.5,
        points = points or {}, anywhere = campfire or nil,
        because = XB.BECAUSE,
        prof = "Cooking", recipe = r.name, makeCount = choice.count, planned = choice.count, station = "fire", reagents = r.reagents,
        keeps = r.item and { id = r.item, count = choice.count, reason = XB.KeepReason(effect) } or nil,
        title = "Well Fed", text = string.format("Cook %d %s (Well Fed: %s)", choice.count, tostring(r.name), BN.EffectText(effect)),
        details = details, blockedBy = blocked,
    }, choice.count, effect)
end

-- The steps for a choice, which is kept as the last one made.
local function stepsFor(choice)
    XB.lastChoice, XB.lastChoiceAt = choice, GetTime()
    local effect = BN.EffectNow("wellFed")
    if choice.kind == "buy" or choice.kind == "mail" then
        local pts, names
        if choice.buy.from == "ah" then pts = auctionPoints() else pts, names = vendorPoints(choice.buy.id) end
        local b = XB.BuyGoal(choice, effect, pts, names)
        return b and { b } or nil
    end
    local pts, camp = firePoints()
    local g = XB.CookGoal(choice, effect, pts, camp)
    return g and { g } or nil
end
ns:Register("navGoal", "xpbonus", {
    collect = function()
        if not XB.On() then return nil end
        local okC, choice = pcall(XB.Choice)
        return okC and stepsFor(choice) or nil
    end,
    -- (26.52.36) The route's own refresh takes it a piece a frame, with the same steps.
    slices = function()
        if not XB.On() then return nil end
        return ns.nav.Sliced(function(pause) return stepsFor(XB.Choice(pause)) end)
    end,
})

-- (26.52.4) The dish kept (Items/RouteKeep.lua): the choice the route last made, or made again when that's
-- over a minute old (the verdicts ask often; the choice reads recipes and prices).
local function choiceOld() return not XB.lastChoice or GetTime() - (XB.lastChoiceAt or -999) > 60 end
local function keepWants()
    local RK = ns.routeKeep
    local out = {}
    -- (26.53.190: a dish that gives XP is kept by its own rule, all of it: XpFood.lua.)
    for _, w in ipairs(XB.KeepWants(XB.lastChoice, BN.EffectNow("wellFed"), RK and RK.FOOD or 20)) do
        if not ns.xpFood.Counts(w.id) then out[#out + 1] = w end
    end
    return out
end
ns:Register("routeKeep", "xpbonus", {
    wants = function()
        if not XB.On() then return nil end
        if choiceOld() then
            local ok, c = pcall(XB.Choice)
            if ok then XB.lastChoice, XB.lastChoiceAt = c, GetTime() end
        end
        return keepWants()
    end,
    -- (26.52.36) A choice to make again is made a piece a frame (RouteKeep.lua RK.Step), with the same answer.
    slices = function()
        if not XB.On() or not choiceOld() then return nil end
        return ns.nav.Sliced(function(pause)
            XB.lastChoice, XB.lastChoiceAt = XB.Choice(pause), GetTime()
            return keepWants()
        end, ns.routeKeep and ns.routeKeep.SLICE_MS)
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
        resting = IsResting and IsResting() and true or false, still = ns.going.Flight() or false,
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

-- (0.35.1036) What only the game can settle, said in the diagnostics instead of guessed:
-- where a chain quest's pickup is placed (its giver, or the object QuestieDB names, or nothing).
function XB.PlaceText(q)
    if type(q) ~= "table" then return "the quest data doesn't have it" end
    if q.starter and q.starter.spawns then return "picked up from " .. tostring(q.starter.name or "its giver") end
    local o = q.objectStarter
    if o and o.spawns then
        local n = 0
        for _, list in pairs(o.spawns) do n = n + (type(list) == "table" and #list or 0) end
        return string.format("picked up at the object %s [%s], %d spot(s) from the quest data", tostring(o.name or "?"), tostring(o.id or "?"), n)
    end
    if type(q.raw) == "table" and q.raw.Starts and q.raw.Starts.GameObject then
        return "started by an object the quest data gives no place for (QuestieDB GetObject said nothing usable)"
    end
    return "no giver or object in the quest data (started by an item, or by the part before it)"
end
function XB.PlaceLine(id)
    local Q = ns.quests
    local okS, src = pcall(function() return Q and Q.Source and Q:Source() end)
    if not (okS and src and src.get) then return "no quest data" end
    local okG, q = pcall(src.get, id)
    return XB.PlaceText(okG and q or nil)
end

-- A buff's text read but not understood (no percent found): its words, so the reader can be fixed.
function XB.UnreadLines()
    local out = {}
    local seen = ns.db.boons and ns.db.boons.seen or {}
    for key in pairs(BN.GUIDE) do
        local b = ns:Get("boon", key)
        for _, s in pairs(seen) do
            if type(s) == "table" and b and s.name == b.aura and s.text then
                local e = BN.ReadEffect(s.text, s.dur)
                if not (e and e.pct) then
                    out[#out + 1] = string.format("    %s's text was read but Flow found no XP percent in it (still from guides): %s", tostring(b.aura), tostring(s.text))
                end
            end
        end
    end
    return out
end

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
        if n <= 8 then out[#out + 1] = string.format("    chain quest %d (%s): %s; %s", id, key, XB.On() and "let onto the route past the low-level filter" or "would be let on with the choice ticked", XB.PlaceLine(id)) end
    end
    if n == 0 then out[#out + 1] = "    chain quests still to do: none (done, or Questie hasn't the chain)" end
    local okC, choice = pcall(XB.Choice)
    if okC then
        out[#out + 1] = "    Well Fed food in your bags: " .. XB.FoodWords(BN.BagItems(), ns.oneFood.Goes)
        local recipes = {}
        for _, r in ipairs(XB.Recipes()) do
            -- (26.51.28: and where its materials are: "can make 1 (the Raw Brilliant Smallfish is in your bank)")
            if r.fed ~= false then recipes[#recipes + 1] = string.format("%s (%s, can make %d%s)", r.name, r.fed == nil and "tooltip not read yet" or "Well Fed", r.can,
                r.where and (": " .. r.where) or "") end
        end
        table.sort(recipes)
        out[#out + 1] = "    Cooking recipes whose dish makes you Well Fed: " .. (#recipes > 0 and table.concat(recipes, "; ") or "none known")
        out[#out + 1] = "    food choice: " .. tostring(choice.kind) .. (choice.recipe and (": cook " .. tostring(choice.count) .. " " .. tostring(choice.recipe.name)) or "")
        if choice.buy then
            out[#out + 1] = string.format("    to buy: %d x %s [%d] from %s at %d copper each (%d in all)", choice.count, tostring(choice.buy.name), choice.buy.id,
                choice.buy.from == "ah" and "the auction house" or "a vendor", choice.buy.price or 0, choice.cost or 0)
        end
        local okY, buys = pcall(XB.Buys)
        out[#out + 1] = string.format("    Well Fed food seen for sale (vendors' prices you saw, the auction house's latest): %d", okY and #buys or 0)
        for _, l in ipairs(XB.UnreadLines()) do out[#out + 1] = l end
        local def = ns:Get("navGoal", "xpbonus")
        local okG, goals = pcall(def.collect)
        local g = okG and type(goals) == "table" and goals[1] or nil
        out[#out + 1] = "    its step on the route: " .. (g and string.format("%s (kind %s, %d place(s)%s%s)", tostring(g.text), tostring(g.kind), #(g.points or {}),
            g.detour and string.format("; worth at most %d yd out of your way", g.detour) or "",
            g.blockedBy and ("; waits: " .. g.blockedBy) or "") or "none")
        -- (26.51.28) Where it went in the last plan: on the route, or dropped as not worth the way.
        local N = ns.nav
        local where = "not planned yet"
        if g and N then
            for i, e in ipairs(N.plan or {}) do if e.goal and e.goal.key == g.key then where = "step " .. i .. " of the route" break end end
            if where == "not planned yet" then
                for _, d in ipairs((N.plan and N.plan.dropped) or {}) do if d == g.text then where = "dropped: more out of your way than it's worth" break end end
            end
        end
        if g then out[#out + 1] = "    in the last plan: " .. where end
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
