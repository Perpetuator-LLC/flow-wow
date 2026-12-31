-------------------------------------------------------------------------------
-- Flow - Quests/Writs.lua (26.53.133)
-- A quest that counts other quests, the ones that things in your bags begin: a step only while one of them can be done.
--
-- The save of 31 December: Special Deliveries, "1/3 Craftsman's Writs fulfilled". The quest data has no place for that, so
-- its step stood at the quest's own NPC, as the first of the route, with nothing to do there; the hearthstone to the other
-- continent waited for it too. A writ is fulfilled somewhere else: it begins a quest of its own, that quest asks for one
-- made thing and is handed in to a customer. In the bags were two sealed writs, which say nothing until they're opened, and
-- one that asks for a Tranquil Mechanical Yeti, over 20g at the auction house.
--
-- The kind of case: an objective, not one to collect a thing, whose words name a family of things that begin a quest
-- ("Craftsman's Writs", "Craftsman's Writ: Mana Potion"). Before each plan (Nav.lua N:Collect) each one you have is judged by
-- its own quest: is it still to be done, are you high enough, and do you have what it asks for, can you make it from what
-- you have, or is it cheap to buy (WR.CHEAP, and Nav/RareDrops.lua's own limit: what its quest gives and what you can spare)?
--   * One that can: "Read Craftsman's Writ: Mana Potion", in your bags. Its quest has steps of its own from there.
--   * None: the objective is off the route and says why. What's off the route holds nothing: not a crossing, not the hand-in.
--   * The objective itself is never a place to go: the game counts it when a writ's own quest is handed in.
-- One in your log that asks for something dear is off the route too, with its "buy it" step.
-- Flow never opens a sealed one or reads one for you: these steps give the Flow key nothing to press.
-------------------------------------------------------------------------------

local _, ns = ...
local WR = {}
ns.writs = WR

WR.CHEAP = 10000      -- copper: more than 1 gold for one of these is never "cheap", however much you have
WR.KNOWN = { "Craftsman's Writ" }   -- the family Flow has seen (its quest is known for what it is with none in your bags)
WR.WHY = "writs or what they ask for in your bags"

ns:OnLoad(function(saved)
    saved.writs = saved.writs or {}
    saved.writs.families = saved.writs.families or {}   -- [family] = true: others seen in bags (a game fact, every character's)
end)

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function safe(x) return ns.api.Safe(x) end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- "Craftsman's Writ: Mana Potion", "Craftsman's Writ - Mana Potion" -> "Craftsman's Writ", "Mana Potion"; nil: no such name
function WR.Split(name)
    if type(name) ~= "string" then return nil end
    local family, what = name:match("^(.-):%s+(.+)$")
    if not family then family, what = name:match("^(.-)%s+%-%s+(.+)$") end
    return family, what
end

-- "writ", "writs"
local function noun(family, n) return (ns.filledCrates.Noun(family) or "one") .. (n == 1 and "" or "s") end

-- Is this one still sealed ("Sealed Expert's Writ")? It names no quest until it's opened.
function WR.IsSealed(name, family)
    return WR.Split(name) == nil and ns.filledCrates.Named(name, ns.filledCrates.Noun(family)) and lower(name):find("^sealed%f[%A]") ~= nil
end

-- One thing its quest asks for. need: { name, n (nil: not known before it's read), have, price (each), make = { prof, recipe,
-- short = { { n, name } } } }; fits(cost): is that cheap enough? noBuy: the auction house isn't offered for quests.
-- -> "held", "make", "buy" (these three can be done), "short", "dear", "off" or "none"; words; cost
function WR.JudgeNeed(need, fits, coin, noBuy)
    local n = math.max(1, tonumber(need.n) or 1)
    local miss = n - (tonumber(need.have) or 0)
    if miss <= 0 then
        return "held", need.n and string.format("you have the %d %s it asks for", n, need.name)
            or string.format("you have %d %s; how many it asks for shows when you read it", need.have, need.name), 0
    end
    local make = need.make
    if make and #(make.short or {}) == 0 then return "make", string.format("you can make %d %s with your %s", miss, need.name, make.prof), 0 end
    local cost = need.price and math.ceil(need.price * miss) or nil
    if cost and not noBuy and fits(cost) then return "buy", string.format("%d %s cost%s about %s", miss, need.name, miss == 1 and "s" or "", coin(cost)), cost end
    if make then
        local parts = {}
        for _, s in ipairs(make.short) do parts[#parts + 1] = s.n .. " more " .. s.name end
        return "short", string.format("%s: you can make it, with %s", need.name, table.concat(parts, " and ")), cost
    end
    if cost and noBuy then return "off", need.name .. ": to buy, and you've told Flow not to offer that", cost end
    if cost then return "dear", string.format("%s costs about %s", need.name, coin(cost)), cost end
    return "none", string.format("%s: you have none, and Flow has seen none for sale", need.name), nil
end

WR.CAN = { held = 1, make = 2, buy = 3 }   -- the easiest first
-- One writ. w: { name, what, done, level (asked), needs }; me: { level }. -> state, words, cost
function WR.Judge(w, me, fits, coin, noBuy)
    if w.done then return "done", tostring(w.what) .. " is done, and each counts once" end
    if (w.level or 0) > (me.level or 0) then return "level", string.format("%s asks for level %d", tostring(w.what), w.level) end
    local state, words, total, spent = "held", {}, 0, false
    for _, need in ipairs(w.needs or {}) do
        local s, say, cost = WR.JudgeNeed(need, fits, coin, noBuy)
        if not WR.CAN[s] then return s, say, cost end   -- (one that can't be had is enough)
        if WR.CAN[s] > WR.CAN[state] then state = s end
        words[#words + 1], total, spent = say, total + (cost or 0), spent or s == "buy"
    end
    if #words == 0 then return "unread", tostring(w.what) .. ": Flow doesn't know what it asks for" end
    -- (Two things to buy, each cheap: together they have to be, too.)
    if spent and not fits(total) then return "dear", string.format("%s: what it asks for costs about %s", tostring(w.what), coin(total)), total end
    return state, table.concat(words, "; "), total
end

-- The objective's plan. o: { left, family, writs = { { id, name, what, quest, inLog, inBank, state, words, cost } }, sealed = n }
-- -> { read = { writs to read, the easiest first }, why, short }
function WR.Plan(o)
    local can, inLog, cant = {}, nil, {}
    local left = math.max(1, o.left or 1)
    for _, w in ipairs(o.writs or {}) do
        if not WR.CAN[w.state] then cant[#cant + 1] = w.words
        elseif w.inLog then inLog = inLog or w; left = left - 1
        else can[#can + 1] = w end
    end
    table.sort(can, function(a, b)
        if a.state ~= b.state then return WR.CAN[a.state] < WR.CAN[b.state] end
        if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) < (b.cost or 0) end
        return a.name < b.name
    end)
    local plan = { read = {}, left = o.left, sealed = o.sealed or 0 }
    for i = 1, math.min(#can, math.max(0, left)) do plan.read[i] = can[i] end
    local one = noun(o.family, 1)
    if inLog then
        plan.why, plan.short = string.format("first: %s, in your quest log: handing it in is what counts here", inLog.name), "its " .. one .. " first"
    elseif plan.read[1] then
        plan.why, plan.short = string.format("first: read %s: its own quest is what counts here", plan.read[1].name), "read the " .. one
    else
        local parts = {}
        if plan.sealed > 0 then
            parts[1] = plan.sealed == 1 and "open the sealed one to see what it asks" or string.format("open the %d sealed ones to see what they ask", plan.sealed)
        end
        for i = 1, math.min(3, #cant) do parts[#parts + 1] = cant[i] end
        if #cant > 3 then parts[#parts + 1] = string.format("and %d more you can't do now", #cant - 3) end
        if #parts == 0 then parts[1] = "you have none" end
        plan.why = string.format("no %s you can fulfil: %s", one, table.concat(parts, "; "))
        plan.short = plan.sealed > 0 and "open the sealed " .. noun(o.family, plan.sealed) or "no " .. one .. " to fulfil"
    end
    return plan
end

-- The steps for a writ to read: out of the bank first when it lies there. -> steps
function WR.ReadSteps(w, title)
    local why = string.format("%s counts the %s you fulfil: %s.", tostring(title or "Your quest"), noun((WR.Split(w.name)), 2), w.words)
    local key = "writ:read:" .. w.id
    local read = { key = key, kind = "use", anywhere = true, writ = w.id, title = title, text = "Read " .. w.name,
        because = why, keeps = { id = w.id, count = 1, reason = "for " .. tostring(title or "your quest") },
        details = { why, "Right-click it in your bags: it begins a quest, and that quest has steps of its own.", "Flow doesn't read it for you." } }
    if not w.inBank then return { read } end
    read.deps = { "writ:bank:" .. w.id }
    return { { key = read.deps[1], kind = "merchant", bank = true, writ = w.id, title = title, fetch = { [w.id] = 1 },
        text = string.format("Bank: take out %s", w.name), because = why, details = { why } }, read }
end

-- The steps of a writ's quest in your log (its objectives, its hand-in) wait with this reason; what it would buy goes (a
-- step to buy that waits says "you have the money now" when you do, and Flow doesn't send you to buy this). -> how many
function WR.Block(list, quest, why, short)
    local n = 0
    for i = #list, 1, -1 do
        local g = list[i]
        local key = type(g.key) == "string" and g.key or ""
        if tonumber(key:match("^qbuy:(%d+):")) == quest then table.remove(list, i)
        elseif tonumber(key:match("^(%d+):")) == quest and not g.helping then
            g.blockedBy, g.blockedShort, g.blockIcon, n = why, short, nil, n + 1
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- The game
-------------------------------------------------------------------------------

local function families()
    local out, seen = {}, {}
    local function add(f) if not seen[f] then seen[f] = true; out[#out + 1] = f end end
    for _, f in ipairs(WR.KNOWN) do add(f) end
    for f in pairs(ns.db.writs and ns.db.writs.families or {}) do add(f) end
    return out, seen
end

-- What you have, by number: { { id, name, inBank } }, your bags first.
function WR.Items()
    local out, seen = {}, {}
    ns.disposition:EachBagItem(function(_, _, link)
        local id, name = tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")
        if id and name and not seen[id] then seen[id] = true; out[#out + 1] = { id = id, name = name, n = tonumber(safe(ns.api.Count(id))) or 1 } end
    end)
    for id, n in pairs(ns.db.bank and ns.db.bank.items or {}) do
        if type(id) == "number" and not seen[id] and (tonumber(n) or 0) > 0 then
            local name = ns.itemName.Game(id)
            if name then seen[id] = true; out[#out + 1] = { id = id, name = name, n = n, inBank = true } end
        end
    end
    return out
end

-- The quest a thing begins, or nil.
function WR.QuestOf(id)
    local ok, list = pcall(ns.starterItems.QuestsOf, id)
    return ok and type(list) == "table" and list[1] or nil
end
function WR.Raw(quest)
    local ok, raw = pcall(ns.quests.QuestieGet, ns.quests, "GetQuest", quest)
    return ok and type(raw) == "table" and raw or nil
end
-- The game's own objectives of a quest, in your log or not (it may have to fetch them: asked once).
local asked = {}
function WR.Objectives(quest)
    local ok, objs = pcall(ns.stepTip.Objectives, quest)
    if ok and type(objs) == "table" and #objs > 0 then return objs end
    if not asked[quest] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then asked[quest] = true; pcall(C_QuestLog.RequestLoadQuestByID, quest) end
    return {}
end

-- How many of an item are yours to use, bags and bank: not what your crafting plans or another step count on. own: its quest
-- is in your log, so what's kept is kept for it.
function WR.Have(id, own)
    local bags, bank = tonumber(safe(ns.api.Count(id))) or 0, tonumber(ns.skillPlan.BankCount(id)) or 0
    if own then return bags + bank end
    local fb, fk = ns.crateShare.Free(bags, bank, (ns.crateShare.Held(id)))
    return fb + fk
end

-- How you'd make `n` of an item, by a recipe of yours, or nil: { prof, recipe, reagents, short = what's missing }.
function WR.Make(id, n)
    local prof, recipe = ns.keepCorner.MadeBy(id, ns.db.crafting)
    local r = prof and ns.db.crafting[prof].recipes[recipe]
    if not (r and type(r.reagents) == "table" and next(r.reagents)) or r.partial then return nil end
    local make = { prof = prof, recipe = recipe, reagents = r.reagents, n = n, short = {} }
    for rid, q in pairs(r.reagents) do
        local miss = q * n - WR.Have(rid)
        if miss > 0 then make.short[#make.short + 1] = { n = miss, name = ns.itemName.InStep(rid, true) } end
    end
    table.sort(make.short, function(a, b) return a.name < b.name end)
    return make
end
function WR.Price(id) return ns.disposition.BuyBackEach(id, "item:" .. id) end

-- What a writ's quest asks for besides the writ. { { id, name, n, have, price, make } }; without quest data, by the writ's own
-- name ("Craftsman's Writ: Mana Potion").
function WR.Needs(w)
    local raw, objs, out = w.quest and WR.Raw(w.quest), w.quest and WR.Objectives(w.quest) or {}, {}
    local function add(id, name, n)
        local have = id and WR.Have(id, w.inLog) or 0
        local miss = math.max(1, (n or 1) - have)
        out[#out + 1] = { id = id, name = name, n = n, have = have, price = id and WR.Price(id), make = id and WR.Make(id, miss) }
    end
    for i, od in ipairs(raw and raw.ObjectiveData or {}) do
        if od.Type == "item" and od.Id and (w.inLog or od.Id ~= w.id) then
            local okI, item = pcall(ns.quests.QuestieGet, ns.quests, "GetItem", od.Id)
            local name = okI and type(item) == "table" and item.name or od.Id ~= w.id and w.what
            add(od.Id, name or ns.itemName.InStep(od.Id, true), tonumber(objs[i] and safe(objs[i].numRequired)))
        end
    end
    if #out == 0 and w.what then
        local _, _, id = ns.crateSteps.Stock(w.what)
        add(id, w.what, nil)
    end
    return out
end

local function judged(w, me)
    local raw = w.quest and WR.Raw(w.quest)
    w.done = w.quest and not w.inLog and ns.quests:IsCompleted(w.quest) and true or nil
    w.level = not w.inLog and raw and tonumber(raw.requiredLevel) or nil
    w.needs = WR.Needs(w)
    w.state, w.words, w.cost = WR.Judge(w, me, function(cost) return cost <= WR.CHEAP and ns.rareDrops.Fits(cost, w.quest) end, ns.Money, not ns.questBuy.On())
    return w
end

-- The making of what a writ in your log asks for: a step while everything for it is yours. -> step or nil
function WR.MakeStep(w, title)
    for _, need in ipairs(w.needs) do
        local m = need.make
        if m and #m.short == 0 and need.have < (need.n or 1) then
            return { key = string.format("writ:make:%d:%d", w.quest, need.id), kind = "craft", anywhere = true, weight = 0.5, writ = w.id or w.quest,
                prof = m.prof, recipe = m.recipe, makeCount = m.n, planned = m.n, reagents = m.reagents, title = title,
                keeps = { id = need.id, count = need.n or 1, reason = "for " .. w.name },
                text = string.format("Make %d x %s for %s", m.n, m.recipe, w.name), because = "Its quest asks for it, and you have what it's made from.",
                details = { "Quest: " .. w.name, string.format("With your %s, from what you have.", m.prof) } }, need.id
        end
    end
end

function WR.Level() return tonumber(safe(UnitLevel("player"))) or 0 end

WR.last, WR.watch = {}, {}

-- Before each plan (Nav.lua N:Collect).
function WR.Apply(list)
    local last, watch, words = {}, {}, {}
    for _, g in ipairs(list) do
        if type(g.key) == "string" and g.key:match("^%d+:%d+$") and not g.helping and not g.item then words[#words + 1] = g end
    end
    if #words == 0 then WR.last, WR.watch = last, watch return end
    local items = WR.Items()
    local fams, known = families()
    -- (A family not seen before: things that begin a quest, by the words of an objective of yours.)
    for _, it in ipairs(items) do
        local f = WR.Split(it.name)
        if f and not known[f] and not ns.crates.Kind(it.name) then
            for _, g in ipairs(words) do
                if #ns.crateSteps.FamiliesIn(ns.crateSteps.Words(g), { f .. "s" }) > 0 and WR.Split(g.title) ~= f and WR.QuestOf(it.id) then
                    known[f], fams[#fams + 1] = true, f
                    ns.db.writs.families[f] = true
                    break
                end
            end
        end
    end
    local me = { level = WR.Level() }
    local present = {}
    for _, g in ipairs(list) do if type(g.key) == "string" then present[g.key] = true end end
    for _, g in ipairs(words) do
        local family = ns.crateSteps.FamiliesIn(ns.crateSteps.Words(g), fams)[1]
        -- (Not a writ's own quest, whose words name the writ too.)
        if family and WR.Split(g.title) ~= family then
            local o = { left = ns.crateSteps.Left(g), family = family, writs = {}, sealed = 0 }
            local took = {}
            for q in pairs(ns.quests:LogIds() or {}) do
                local raw = WR.Raw(q)
                local name = raw and raw.name or ns.filledCrates.Title(q)
                local f, what = WR.Split(name)
                if f == family then
                    took[q] = true
                    o.writs[#o.writs + 1] = judged({ name = name, what = what, quest = q, inLog = true }, me)
                end
            end
            for _, it in ipairs(items) do
                local f, what = WR.Split(it.name)
                if f == family then
                    local q = WR.QuestOf(it.id)
                    if not (q and took[q]) then
                        o.writs[#o.writs + 1] = judged({ id = it.id, name = it.name, what = what, quest = q, inBank = it.inBank }, me)
                    end
                elseif WR.IsSealed(it.name, family) then o.sealed = o.sealed + math.max(1, it.n or 1) end
            end
            table.sort(o.writs, function(a, b) return a.name < b.name end)
            local plan = WR.Plan(o)
            g.blockedBy, g.blockedShort = plan.why, plan.short
            g.details = g.details or {}
            local line = string.format("Nothing to do at the one who gave you this: each %s begins a quest of its own, and handing that in counts.", noun(family, 1))
            if g.details[1] ~= line then table.insert(g.details, 1, line) end
            local function put(s)
                if present[s.key] then return end
                present[s.key] = true
                s = ns.crateSteps.Placed(s)
                s.provider = "writs"
                list[#list + 1] = s
            end
            for _, w in ipairs(plan.read) do for _, s in ipairs(WR.ReadSteps(w, g.title)) do put(s) end end
            for _, w in ipairs(o.writs) do
                for _, need in ipairs(w.needs) do
                    if need.id then watch[need.id] = true end
                    for rid in pairs(need.make and need.make.reagents or {}) do watch[rid] = true end
                end
                if w.inLog and w.state == "dear" then WR.Block(list, w.quest, w.words .. ": more than Flow sends you to spend on it", "too dear")
                elseif w.inLog and w.state == "make" then
                    local s, id = WR.MakeStep(w, w.name)
                    if s then
                        -- (Not bought as well.)
                        for i = #list, 1, -1 do
                            if list[i].item == id and type(list[i].key) == "string" and list[i].key:find("^qbuy:" .. w.quest .. ":") then table.remove(list, i) end
                        end
                        put(s)
                    end
                end
            end
            last[#last + 1] = { g = g, o = o, plan = plan }
        end
    end
    WR.last, WR.watch = last, watch
end

-- A writ opened, read, bought or put away, or what one asks for: the route is worked out again. -> the bags' signature
function WR.Signature(items, watch, fams)
    local out = {}
    for _, it in ipairs(items) do
        local mine = watch[it.id]
        for _, f in ipairs(fams) do mine = mine or WR.Split(it.name) == f or WR.IsSealed(it.name, f) end
        if mine then out[#out + 1] = it.id .. "=" .. tostring(it.n) .. (it.inBank and "b" or "") end
    end
    table.sort(out)
    return table.concat(out, ";")
end
local sig
ns:On("BAG_UPDATE_DELAYED", function()
    if #WR.last == 0 then sig = nil return end
    local now, was = WR.Signature(WR.Items(), WR.watch, (families())), sig
    sig = now
    if was and was ~= now then ns.nav.RequestCollect(WR.WHY) end
end)

-- The diagnostics ("--- writs").
function WR.Lines()
    local out = { string.format("Flow: quests that count other quests, begun by things in your bags: %d; cheap to buy is %s at most, and within %s", #WR.last,
        ns.Money(WR.CHEAP), ns.rareDrops.BudgetWords()) }
    for _, l in ipairs(WR.last) do
        out[#out + 1] = string.format("  %s [%s]: %d to go, %d sealed; %s", tostring(l.g.title), tostring(l.g.key), l.o.left, l.o.sealed, l.plan.why)
        for _, w in ipairs(l.o.writs) do
            out[#out + 1] = string.format("    %s [%s] quest %s%s: %s, %s", w.name, tostring(w.id or "not looked up"), tostring(w.quest or "not known"),
                w.inLog and ", in your log" or w.inBank and ", in your bank" or "", w.state, w.words)
            for _, n in ipairs(w.needs) do
                out[#out + 1] = string.format("      asks for %s %s [%s]: %d free to use, %s", n.n and tostring(n.n) or "(the game hasn't said how many)", tostring(n.name),
                    tostring(n.id or "no number"), n.have, n.price and ns.Money(n.price) .. " each" or "no price seen")
            end
        end
        for _, w in ipairs(l.plan.read) do out[#out + 1] = "    to read: " .. w.name end
    end
    return out
end
