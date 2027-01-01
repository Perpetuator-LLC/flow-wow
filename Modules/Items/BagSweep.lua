-------------------------------------------------------------------------------
-- Flow - Items/BagSweep.lua
-- Bags that stay clean (26.52.11).
--
-- "I have a ton of different potions, and I think we should probably only keep like the latest set. And then
-- on the bandages, we still have wool, heavy wool. We could get rid of those ... I think 1 stack of silk bandages
-- in my bank and 1 stack in my bags is probably enough ... there's a ton of different food that I have. We don't
-- need all these different kinds. We should just keep the most powerful stack ... help me clear out my bags ...
-- and then build rules so we keep our bags really clean."
--
-- Registrations only (Disposition.lua's "disposition" kind, Nav's "navGoal"): each rule keeps the best of a kind
-- and lets the rest go, with a reason that names the better one.
--   * bestTier: potions, elixirs, flasks and bandages, grouped by what they do (the "Use:" words with every number
--     taken out: "Restores # to # health." is one kind, "Heals # damage over # sec." another). The best one you
--     can use (its numbers, then its level) is kept, a stack (bandages: a stack with you and a stack in the bank);
--     the weaker ones of that kind go once you hold BS.MIN_BEST of the best.
--   * (the same rule) food and drink, by what they restore: one food (26.53.11: OneFood.lua picks it, for the Eat button
--     and the XP bonuses too) and the best drink, a stack each. What a step of your route just made is kept before this
--     (RouteKeep.lua), and so is what a quest, Flow Trader or your own choice holds.
--   * questStarter: something that begins a quest keeps one copy; all of it goes once you've done that quest, or
--     its quest asks for a profession you don't have (the quest data's requiredSkill).
--   * unusedReagent: a reagent (Fish Oil, Shiny Fish Scales) no profession or spell of yours takes goes the way of
--     any material nobody uses (Flow Auctions' one rule: the auction house when it pays, else a vendor).
--   * libraryBooks (navGoal): the library books you carry are a step on your route, to your faction's librarian.
-- A profession that uses a thing (its own rule, after these) still keeps it. Your own keep or sell choice comes
-- first, as always. Each rule is a tick in Flow Settings (Loot and selling, Flow Seller's part).
-------------------------------------------------------------------------------

local _, ns = ...
local D = ns.disposition
if not D then return end
local BS = {}
ns.bagSweep = BS

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------
BS.DEFAULTS = { potions = true, bandages = true, food = true, questItems = true, books = true }
-- How many stacks of the best are kept, and how many of the best you hold before the weaker ones go.
BS.STACKS = { potion = 1, bandage = 1, bandageBank = 1, food = 1 }
BS.MIN_BEST = 3

ns:OnLoad(function(saved)
    saved.sell = saved.sell or {}
    saved.sell.sweep = saved.sell.sweep or {}
end)
function BS.On(key)
    local s = ns.db and ns.db.sell and ns.db.sell.sweep
    local v = s and s[key]
    if v == nil then return BS.DEFAULTS[key] == true end
    return v == true
end
function BS.Set(key, on)
    ns.db.sell = ns.db.sell or {}
    ns.db.sell.sweep = ns.db.sell.sweep or {}
    ns.db.sell.sweep[key] = on and true or false
    D:Invalidate()
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end
-- (Leftovers.lua asks this: let go of quest items no quest of yours needs.)
function BS.LetGoQuestItems() return BS.On("questItems") end

if ns.settings and ns.settings.AddCheck then
    local function check(key, label, tip)
        ns.settings:AddCheck{ group = "loot", topic = "bags", window = "seller", label = label, tip = tip,
            get = function() return BS.On(key) end, set = function(on) BS.Set(key, on) end }
    end
    check("potions", "Keep only your best potion of each kind",
        "A stack of the best healing potion, the best mana potion, the best of each elixir you can use. The weaker ones of a "
            .. "kind are sold (or posted, when the auction house pays) once you hold a few of the best.")
    check("bandages", "Keep only your best bandage: a stack with you, a stack in the bank",
        "Older bandages (Wool when you make Silk) are sold, and more than a stack of the best in your bags or in your bank too.")
    check("food", "Keep only your best food and drink",
        "One food and one drink, a stack of each: the food that heals about as well as your best and gives a Well Fed bonus, "
            .. "else the one that heals most, and the drink that gives most mana back. Nearly out of it, another food stays to be "
            .. "eaten up. The rest is sold, or posted when the auction house pays. Food that gives XP is kept as long as you level.")
    check("questItems", "Let go of quest items no quest on your route needs",
        "Ticked: a quest item whose quest isn't in your log, isn't on your route and isn't a repeatable you do is sold, posted, "
            .. "or marked to drop when you need the room. Unticked: Flow keeps it when it can't tell (as before 26.52.11).")
    ns.settings:AddCheck{ group = "loot", topic = "bags", window = "banker", label = "Library books: a step to turn them in",
        tip = "The library books you carry (\"a fine addition to any library's collection\") are a step on your route, to your "
                .. "faction's librarian. Every 10, 20 and 25 books turned in earns a reward.",
        get = function() return BS.On("books") end, set = function(on) BS.Set("books", on) end }
end

-------------------------------------------------------------------------------
-- What a consumable is, and how good
-------------------------------------------------------------------------------
-- Consumable subclasses (classID 0).
BS.SUB = { [1] = "potion", [2] = "elixir", [3] = "flask", [5] = "food", [7] = "bandage" }
-- Which tick a kind answers to.
BS.SETTING = { potion = "potions", elixir = "potions", flask = "potions", bandage = "bandages", food = "food", drink = "food" }
-- Pure: the kind. foodOrDrink: "food" or "drink" for subclass 5 (Disposition's reading of its spell).
function BS.KindOf(subclassID, foodOrDrink)
    local k = BS.SUB[subclassID or -1]
    if k == "food" then return foodOrDrink == "drink" and "drink" or "food" end
    return k
end
-- Pure: what a "Use:" line does with its numbers taken out, and its first number (how much).
--   "Restores 455 to 585 health." -> "restores # to # health.", 455
function BS.Effect(use)
    if type(use) ~= "string" or use == "" then return nil end
    local n = use:match("%d[%d,]*")
    local power = n and tonumber((n:gsub(",", ""))) or nil
    local t = (use:lower():gsub("%d[%d,%.]*", "#"))
    t = (t:gsub("%s+", " "))
    t = (t:gsub("^%s+", ""))
    t = (t:gsub("%s+$", ""))
    return t, power
end
-- Pure: the skill a tooltip asks for ("Requires First Aid (150)"), or nil.
function BS.SkillNeed(lines, prof)
    for _, l in ipairs(lines or {}) do
        local t = type(l) == "table" and l.left or l
        local n = type(t) == "string" and t:match("^Requires " .. prof .. " %((%d+)%)")
        if n then return tonumber(n) end
    end
    return nil
end
-- Pure: can you use it? level: yours; skill: your First Aid for a bandage (nil: not known, taken as yes).
function BS.Usable(e, level, skill)
    if type(e) ~= "table" then return false end
    if (e.level or 0) > (level or 0) then return false end
    if e.need and skill and skill < e.need then return false end
    return true
end
-- Pure: is a better than b? What it does first (its number), then the level it asks, then more of it, then the ID.
function BS.Better(a, b)
    local pa, pb = a.power or 0, b.power or 0
    if pa ~= pb then return pa > pb end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) > (b.count or 0) end
    return (a.id or 0) < (b.id or 0)
end
-- Pure: the best of a group you can use and hold. entries: { { id, power, level, need, count } }.
function BS.Best(entries, level, skill)
    local best
    for _, e in ipairs(entries or {}) do
        if (e.count or 0) > 0 and BS.Usable(e, level, skill) and (not best or BS.Better(e, best)) then best = e end
    end
    return best
end
-- Pure: one item of a group against the best: "best", "lower", or nil (better but not usable yet, or the best is
-- held in too few to let the others go: fewer than minBest).
function BS.Place(e, best, minBest)
    if type(e) ~= "table" or type(best) ~= "table" then return nil end
    if e.id == best.id then return "best" end
    if BS.Better(e, best) then return nil end
    if (best.count or 0) < (minBest or BS.MIN_BEST) then return nil end
    return "lower"
end

-- Pure: words for a kind.
BS.WORD = { potion = "potion", elixir = "elixir", flask = "flask", bandage = "bandage", food = "food", drink = "drink" }
-- Pure: the verdict for the best of its kind. e: its entry ({ kind, stack, power }).
function BS.KeepVerdict(e)
    local stack = math.max(1, tonumber(e.stack) or 1)
    local word = BS.WORD[e.kind] or "thing"
    local v = { action = "keep", bankOver = true }
    if e.kind == "bandage" then
        v.keepCount, v.bagKeep = stack * BS.STACKS.bandageBank, stack * BS.STACKS.bandage
        v.reason = string.format("the best bandage you can use (Flow keeps %d with you and %d in the bank)", v.bagKeep, v.keepCount)
        v.keepWords = "more than the stack of your best bandage Flow keeps"
    elseif e.kind == "food" or e.kind == "drink" then
        v.keepCount = stack * BS.STACKS.food
        v.reason = string.format("the best %s you can eat%s (Flow keeps %d)", word,
            e.power and string.format(", restores %d %s", e.power, e.kind == "drink" and "mana" or "health") or "", v.keepCount)
        v.keepWords = "more than the stack of your best " .. word .. " Flow keeps"
    else
        v.keepCount = stack * BS.STACKS.potion
        v.reason = string.format("the best %s of its kind you can use (Flow keeps %d)", word, v.keepCount)
        v.keepWords = "more than the stack of your best " .. word .. " Flow keeps"
    end
    local BP = ns.bagPurpose
    local icon = BP and BP.ICON and BP.ICON[(e.kind == "elixir" or e.kind == "flask") and "potion" or e.kind]
    v.icon = icon
    return v
end
-- Pure: what's said of a weaker one. better: the best's entry ({ name, count, power, kind }).
function BS.LowerText(e, better)
    local word = BS.WORD[e.kind] or "thing"
    if e.kind == "food" or e.kind == "drink" then
        return string.format("weaker %s than your %s (%s)", word, tostring(better.name or "best " .. word),
            better.power and string.format("restores %d", better.power) or string.format("%d held", better.count or 0))
    end
    return string.format("a weaker %s of its kind: you have %s (%d)", word, tostring(better.name or "a better one"), better.count or 0)
end
-- Pure: the verdict for something that goes. sale(what) -> the auction house or a vendor (D.SaleOf).
function BS.Goes(i, what, sale)
    if (i.sellPrice or 0) <= 0 then
        return { action = "keep", destroy = true, reason = what .. ", and vendors won't take it: drop it when you need the room" }
    end
    if i.bound or not sale then return { action = "sell", reason = what } end
    return sale(what)
end

-------------------------------------------------------------------------------
-- The live side: what you hold, grouped
-------------------------------------------------------------------------------
local function tipLines(id)
    local G = ns.gear
    local ok, out, whole = pcall(function() if G and G.TooltipLines then return G:TooltipLines("item:" .. id) end end)
    return ok and type(out) == "table" and out or nil, whole
end
local function bankCount(id)
    local items = ns.db and ns.db.bank and ns.db.bank.items
    local n = type(items) == "table" and items[id]
    return type(n) == "number" and n or 0
end
local function bagCount(id)
    local A = ns.api
    local ok, n = pcall(function() return A and A.Count and A.Count(id) end)
    return ok and tonumber(n) or 0
end

-- One item's entry, or nil (not a consumable this file judges, or not loaded yet).
-- (26.52.29) What its tooltip says is read once a session (BS.Static): only how many you hold is counted again.
-- "bestTier" took 11 ms at its worst (23 Dec 23:59), every tooltip in your bags and bank read again each time.
local statics = {}
ns:Register("tipReadAgain", "bagSweep", function(id) if id then statics[id] = nil end end)
function BS.Static(id)
    local s = statics[id]
    if s ~= nil then return s or nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local ok, name, _, _, _, minLevel, _, _, maxStack, _, _, sellPrice, classID, subclassID = pcall(get, id)
    -- (Not loaded yet: asked again next time.)
    if not (ok and type(name) == "string") then return nil end
    if classID ~= 0 then statics[id] = false return nil end
    local kind = BS.KindOf(subclassID, subclassID == 5 and D.ConsumableKind and D.ConsumableKind(id) or nil)
    if not kind then statics[id] = false return nil end
    local lines, whole = tipLines(id)
    s = { id = id, name = name, kind = kind, level = tonumber(minLevel) or 0, stack = tonumber(maxStack) or 1 }
    if kind == "food" or kind == "drink" then
        s.group, s.power = kind, D.RestoreOf and D.RestoreOf(lines, kind) or nil
        s.percent = not s.power and D.RestorePercent(lines, kind) or nil   -- (26.53.11: a share of your health: BS.Entry)
        s.noSale = (tonumber(sellPrice) or 0) <= 0
        s.gives = lines and ns.xpFood.Read(lines) or nil   -- (26.53.190: experience: XpFood.lua)
        s.half = (not lines or whole == false) or nil
        if kind == "food" and lines then
            local BI, text = ns.buffItems, {}
            for _, l in ipairs(lines) do text[#text + 1] = type(l) == "table" and l.left or l end
            s.fed = BI.IsBuffFood(text)
            s.gain = s.fed and BI.WellFedGain(text) or nil
        end
    else
        local BP = ns.bagPurpose
        local template, power = BS.Effect(BP and BP.UseText and BP.UseText(lines) or nil)
        if not template then if lines then statics[id] = false end return nil end
        s.group, s.power = kind .. ":" .. template, power
        if kind == "bandage" then s.need = BS.SkillNeed(lines, "First Aid") end
    end
    -- (A tooltip the game hasn't sent yet: judged as before, read again next time.)
    if lines and not s.half then statics[id] = s end
    return s
end
function BS.Entry(id)
    local s = BS.Static(id)
    if not s then return nil end
    local e = { count = bagCount(id) + bankCount(id) }
    for k, v in pairs(s) do e[k] = v end
    if e.percent then e.power = math.floor(e.percent / 100 * D.FullBar(e.kind) + 0.5) end
    return e
end

-- Everything you hold (bags, and the bank as last read), grouped: { [group] = { entries } }, { [id] = entry }.
-- Worked out again when the verdicts are forgotten for anything but a price (D.keyGen, 26.52.29: every price
-- read at the auction house worked it out again), at most every BS.CACHE seconds.
BS.CACHE = 3
local memo, memoById, memoGen, memoAt = nil, nil, -1, -100
function BS.Groups()
    local now = GetTime and GetTime() or 0
    local key = D.keyGen or D.gen
    if memo and memoGen == key and now - memoAt < BS.CACHE then return memo, memoById end
    local ids = {}
    D:EachBagItem(function(_, _, link)
        local id = tonumber(link:match("item:(%d+)"))
        if id then ids[id] = true end
    end)
    local items = ns.db and ns.db.bank and ns.db.bank.items
    for id, n in pairs(type(items) == "table" and items or {}) do
        if type(id) == "number" and type(n) == "number" and n > 0 then ids[id] = true end
    end
    local groups, byId = {}, {}
    for id in pairs(ids) do
        local ok, e = pcall(BS.Entry, id)
        if ok and e then
            groups[e.group] = groups[e.group] or {}
            table.insert(groups[e.group], e)
            byId[id] = e
        end
    end
    memo, memoById, memoGen, memoAt = groups, byId, key, now
    return groups, byId
end

-- A profession that keeps it outranks these rules (Sweet Nectar in a cooking plan).
local function professionKeeps(i)
    local L = ns.leftovers
    return L and L.ProfessionKeeps and L.ProfessionKeeps(i, ns:Get("disposition", "professionMaterial")) or false
end

-- The rule for potions, elixirs, flasks, bandages, food and drink.
function BS.Check(i)
    if i.classID ~= 0 or not i.id then return nil end
    local groups, byId = BS.Groups()
    local e = byId[i.id]
    if not e or not BS.On(BS.SETTING[e.kind] or "") then return nil end
    if e.gives and ns.xpFood.Levelling() then return nil end   -- (26.53.190: kept by its own rule, xpFood)
    -- (A hunter's pet eats what its master wouldn't: food is left to the other rules.)
    if e.kind == "food" and select(2, UnitClass("player")) == "HUNTER" then return nil end
    -- (26.53.11) One food, the one the Eat button and the XP bonuses go by too (OneFood.lua).
    if e.kind == "food" then
        if professionKeeps(i) then return nil end
        return ns.oneFood.Verdict(i, e, function(what) return D.SaleOf(i, what) end)
    end
    local skill
    if e.kind == "bandage" then
        local okS, rank = pcall(ns.api.Skill, "First Aid")
        skill = okS and type(rank) == "number" and rank > 0 and rank or nil
    end
    local best = BS.Best(groups[e.group], UnitLevel("player"), skill)
    local place = BS.Place(e, best, BS.MIN_BEST)
    if not place or professionKeeps(i) then return nil end
    if place == "best" then return BS.KeepVerdict(e) end
    return BS.Goes(i, BS.LowerText(e, best), function(what) return D.SaleOf(i, what) end)
end
-- (Before the food rules that sell an outgrown or weak food, 22 and 25.5; after your choice, the route's keep, the
-- quest rules and Flow Trader's resale, 0.5 to 8.)
ns:Register("disposition", "bestTier", { order = 21.5, check = BS.Check })

-------------------------------------------------------------------------------
-- Things that begin a quest
-------------------------------------------------------------------------------
BS.STARTS = "This Item Begins a Quest"
BS.PROFESSION = {
    [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy",
    [182] = "Herbalism", [185] = "Cooking", [186] = "Mining", [197] = "Tailoring",
    [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning",
}
-- Pure: does its tooltip say it begins a quest?
function BS.StartsQuest(lines)
    for _, l in ipairs(lines or {}) do
        local t = type(l) == "table" and l.left or l
        if type(t) == "string" and t:find(BS.STARTS, 1, true) then return true end
    end
    return false
end
-- Pure: the verdict. facts: { done = you did its quest, prof = a profession its quest asks for that you don't have }.
-- One copy is kept (the bags' copies over it, and the bank's, go); all of it once its quest can't be yours.
-- sale(what): D.SaleOf.
function BS.StarterVerdict(i, facts, sale)
    facts = facts or {}
    local what
    if facts.done then what = "it begins a quest you've done"
    elseif facts.prof then what = string.format("it begins a quest for %s, which you don't have", facts.prof) end
    if what then return BS.Goes(i, what, sale) end
    return { action = "keep", reason = "it begins a quest: right-click it to read it (Flow keeps 1)", keepCount = 1, bankOver = true,
        keepWords = "more than the one copy its quest takes" }
end
-- What the quest data says of the quest it begins.
function BS.StarterFacts(id)
    local Q = ns.quests
    if not (Q and Q.QuestieGet) then return {} end
    local okI, item = pcall(Q.QuestieGet, Q, "GetItem", id)
    local qid = okI and type(item) == "table" and tonumber(item.startQuest) or nil
    if not qid or qid <= 0 then return {} end
    local facts = {}
    local okD, done = pcall(function() return Q.IsCompleted and Q:IsCompleted(qid) end)
    facts.done = okD and done and true or nil
    local okQ, raw = pcall(Q.QuestieGet, Q, "GetQuest", qid)
    local skill = okQ and type(raw) == "table" and type(raw.requiredSkill) == "table" and raw.requiredSkill[1] or nil
    local prof = skill and BS.PROFESSION[skill]
    if prof then
        local okS, rank, _, has = pcall(ns.api.Skill, prof)
        if not (okS and (rank ~= nil or has)) then facts.prof = prof end
    end
    return facts
end
ns:Register("disposition", "questStarter", { order = 1.96, check = function(i)
    if not i.id or i.gear then return nil end
    -- (Soulbound and no vendor price: nothing to do with a spare but drop it; the "vendors won't buy it" rule says
    -- what it is, as before.)
    if i.bound and (i.sellPrice or 0) <= 0 then return nil end
    if not BS.StartsQuest(tipLines(i.id)) then return nil end
    return BS.StarterVerdict(i, BS.StarterFacts(i.id), function(what) return D.SaleOf(i, what) end)
end })

-------------------------------------------------------------------------------
-- Reagents nobody of yours uses
-------------------------------------------------------------------------------
-- Pure: is it a reagent (the Reagent class, or Miscellaneous: Reagent)?
function BS.IsReagent(classID, subclassID) return classID == 5 or (classID == 15 and subclassID == 1) end
ns:Register("disposition", "unusedReagent", { order = 29.7, check = function(i)
    if i.gear or not BS.IsReagent(i.classID, i.subclassID) or (i.sellPrice or 0) <= 0 then return nil end
    -- (Your professions' rule, 25, and your class's reagents, 26.5, came first and didn't keep it.)
    local what = "a reagent none of your professions or spells use"
    if i.bound then return { action = "sell", reason = what } end
    local P = ns.posting
    local unsold
    if P and P.GaveUp then
        local gave, why = P.GaveUp(i.id)
        if gave then unsold = why end
    end
    local ah, at = D:AuctionQuote(i.link)
    return D.MaterialVerdict(what, ah, unsold, ns.auction and ns.auction.Money or nil, D.NoCopper(), D.CheckOf(i.id, ah, i.sellPrice, i.name, at))
end })

-------------------------------------------------------------------------------
-- Library books: a step to the librarian
-------------------------------------------------------------------------------
BS.LIBRARIAN = { Horde = "Owen Thadd", Alliance = "Garion Wendell" }
-- Pure: the step. n: books you carry; who: the librarian; where: BagPurpose's words for where he stands;
-- points: his spots ({ map, x, y }; empty: not known).
function BS.BookStep(n, who, where, points)
    if (n or 0) < 1 or not who then return nil end
    local g = { key = "books:turnin", title = "Library books", weight = 0.8,
        because = { words = string.format("You carry %d library book%s, and only %s takes them.", n, n == 1 and "" or "s", who) },
        text = string.format("Turn in %d library book%s to %s", n, n == 1 and "" or "s", who),
        details = { string.format("%s (%s) takes library books: every 10, 20 and 25 turned in earns a reward.", who, tostring(where or "your faction's librarian")),
            "Vendors won't buy them, so this is the only place they go." } }
    if type(points) == "table" and #points > 0 then
        g.points = points
    else
        g.blockedBy = string.format("Flow doesn't know where %s stands yet (%s): talk to him once and Flow learns the spot", who, tostring(where or "?"))
        g.blockedShort = "place not known"
    end
    return g
end
-- How many library books you carry.
function BS.BooksHeld()
    local BP = ns.bagPurpose
    if not (BP and BP.IsLibraryBook) then return 0 end
    local n, seen = 0, {}
    D:EachBagItem(function(_, _, link)
        local id = tonumber(link:match("item:(%d+)"))
        if id and seen[id] == nil then seen[id] = BP.IsLibraryBook(tipLines(id)) end
        if id and seen[id] then n = n + 1 end
    end)
    return n
end
ns:Register("navGoal", "libraryBooks", { collect = function()
    if not BS.On("books") then return nil end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local who = BS.LIBRARIAN[faction or ""]
    if not who then return nil end
    local n = BS.BooksHeld()
    if n < 1 then return nil end
    local okP, points = pcall(function() return ns.places and ns.places.Points and ns.places:Points(who) end)
    local BP = ns.bagPurpose
    local where = BP and BP.LIBRARIAN and BP.LIBRARIAN[faction]
    local g = BS.BookStep(n, who, where, okP and points or nil)
    return g and { g } or nil
end })

-------------------------------------------------------------------------------
-- The diagnostics ("--- bag sweep"): the best of each kind, and every bank item's verdict (the bank's things
-- weren't in the diagnostics at all: the sweep of 23 Dec had to read them from the saved data by ID).
-------------------------------------------------------------------------------
function BS.Lines()
    local out = {}
    local groups = BS.Groups()
    local keys = {}
    for k in pairs(groups) do keys[#keys + 1] = k end
    table.sort(keys)
    out[#out + 1] = string.format("  ticks: potions %s, bandages %s, food %s, quest items let go %s, library book step %s",
        tostring(BS.On("potions")), tostring(BS.On("bandages")), tostring(BS.On("food")), tostring(BS.On("questItems")), tostring(BS.On("books")))
    for _, k in ipairs(keys) do
        local okS, rank = pcall(ns.api.Skill, "First Aid")
        local best = BS.Best(groups[k], UnitLevel("player"), okS and type(rank) == "number" and rank > 0 and rank or nil)
        local parts = {}
        for _, e in ipairs(groups[k]) do
            parts[#parts + 1] = string.format("%s [%d] x%d (%s, level %d%s)", tostring(e.name), e.id, e.count or 0, tostring(e.power or "?"),
                e.level or 0, e.need and (", First Aid " .. e.need) or "")
        end
        if k == "food" then
            out[#out + 1] = ns.oneFood.Line()
            for _, l in ipairs(ns.xpFood.Lines()) do out[#out + 1] = l end
        end
        out[#out + 1] = string.format("  %s: %s %s; %s", k, k == "food" and "heals most" or "best", best and tostring(best.name) or "none", table.concat(parts, "; "))
    end
    -- (26.52.15) What vendors wouldn't take (D.NoteRefused): never offered to one again.
    local refused = ns.db and ns.db.sell and ns.db.sell.refused
    for id, r in pairs(type(refused) == "table" and refused or {}) do
        if type(r) == "table" then
            out[#out + 1] = string.format("  a vendor didn't take %s [%s]: %d time(s), last %s%s", tostring(r.name or "?"), tostring(id), tonumber(r.n) or 0,
                r.at and date("%d %b %H:%M", r.at) or "?", D.Refused(id) and " (not offered to a vendor again)" or " (tried once more)")
        end
    end
    local items = ns.db and ns.db.bank and ns.db.bank.items
    local ids = {}
    for id, n in pairs(type(items) == "table" and items or {}) do
        if type(id) == "number" and type(n) == "number" and n > 0 then ids[#ids + 1] = id end
    end
    table.sort(ids)
    out[#out + 1] = string.format("  your bank (read %s): %d kind(s)", ns.db.bank and ns.db.bank.seenAt and date("%d %b %H:%M", ns.db.bank.seenAt) or "never", #ids)
    for _, id in ipairs(ids) do
        local ok, v = pcall(D.DecideId, D, id)
        local name = v and v.item and v.item.name
        out[#out + 1] = string.format("    %s %3d x %s [%d]: %s {%s}", ok and v and string.upper(tostring(v.action)) or "?", items[id], tostring(name or "not loaded"), id,
            ok and v and tostring(v.reason) or "not decided yet", ok and v and tostring(v.rule) or "?")
    end
    return out
end
