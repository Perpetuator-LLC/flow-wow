-- Self-tests for a quest that counts other quests, begun by things in your bags (26.53.133, Quests/Writs.lua). Everything
-- stood in for is Flow's own.
--
-- The save of 31 December: Special Deliveries at "1/3 Craftsman's Writs fulfilled", two sealed writs and one for a Tranquil
-- Mechanical Yeti (over 20g) in the bags; the route's first step was to stand at Dokimi, and the hearthstone waited for it.

local _, ns = ...

local with = ns.tests.With

local YETI, POTION, SHEEP = 987655001, 987655002, 987655003      -- the writs
local ITEM = { [YETI] = 987655011, [POTION] = 987655012, [SHEEP] = 987655013 }
local QUEST = { [YETI] = 9876501, [POTION] = 9876502, [SHEEP] = 9876503 }
local NAME = { [YETI] = "Tranquil Mechanical Yeti", [POTION] = "Mana Potion", [SHEEP] = "Explosive Sheep" }
local JOURNEY, EXPERT = 987655021, 987655022
local WRIT = "Craftsman's Writ: "

local function writ(id) return { id = id, name = WRIT .. NAME[id], n = 1 } end
local function sealed() return { id = JOURNEY, name = "Sealed Journeyman's Writ", n = 1 }, { id = EXPERT, name = "Sealed Expert's Writ", n = 1 } end
local function goals()
    return {
        { key = "100363:1", title = "Special Deliveries", text = "Special Deliveries: 1 -> 3 Craftsman's Writs fulfilled", left = 2, kind = "talk",
            npcs = { "Dokimi" }, area = true, points = { { cont = 987651, wx = 0, wy = 0 } }, details = {} },
        { key = "100363:done", title = "Special Deliveries", text = "Dokimi: turn in \"Special Deliveries\"", deps = { "100363:1" },
            points = { { cont = 987651, wx = 0, wy = 0 } } },
        { key = "987:done", title = "Another", text = "Someone: turn in \"Another\"", points = { { cont = 987651, wx = 50, wy = 0 } } } }
end
local function byKey(list)
    local out = {}
    for _, g in ipairs(list) do out[g.key] = g end
    return out
end

-- The plan pass. o: { items, log = { [quest] = writ }, have = { [item] = n }, price = { [item] = copper }, make = { [item] = { .. } },
-- asks = { [quest] = n }, level, done = { [quest] }, noBuy, list, asked = { [quest] = true } (nil: Special Deliveries is on your
-- route by your own hand; {}: nothing is), who = { [writ] = { name, zone, wx } }, bases, leads, near, found, houses }
-- -> the steps by key, the list, the plan, the diagnostics' lines, what was saved
local function pass(t, o)
    local WR, Q = ns.writs, ns.quests
    local was = { last = WR.last, watch = WR.watch, saved = ns.db.writs, on = WR.on, asked = WR.asked, found = WR.found }
    ns.db.writs = { families = {}, near = o.near or {}, buying = o.buying or {} }
    WR.found = o.found or {}
    local list = o.list or goals()
    local stand = {
        { WR, "Items", function() return o.items or {} end },
        { WR, "QuestOf", function(id) return QUEST[id] end },
        { WR, "Raw", function(q)
            for id, quest in pairs(QUEST) do
                if quest == q then
                    return { name = WRIT .. NAME[id], requiredLevel = 35, ObjectiveData = { { Type = "item", Id = id }, { Type = "item", Id = ITEM[id] } } }
                end
            end
        end },
        { WR, "Objectives", function(q) local n = o.asks and o.asks[q]; return n and { { numRequired = 1 }, { numRequired = n } } or {} end },
        { WR, "Have", function(id) return o.have and o.have[id] or NAME[id] and 1 or 0 end },
        { WR, "Price", function(id) return o.price and o.price[id] end },
        { WR, "Make", function(id, n)
            local m = o.make and o.make[id]
            return m and { prof = m.prof, recipe = m.recipe, reagents = m.reagents or {}, short = m.short or {}, n = n } or nil
        end },
        { WR, "Level", function() return o.level or 43 end },
        { WR, "Asked", function() return o.asked or { [100363] = true } end },
        { WR, "Customer", function(q)
            for id, quest in pairs(QUEST) do
                local w = quest == q and o.who and o.who[id]
                if w then return { name = w[1], zone = w[2], points = { { cont = 987651, wx = w[3], wy = 0 } } } end
            end
        end },
        { WR, "Bases", function() return o.bases or { { cont = 987651, wx = 0, wy = 0 } }, not o.noPlan, o.leads end },
        { WR, "Houses", function() return o.houses or {} end },
        { WR, "Look", function() end },
        { WR, "Settle", function() end },
        { ns.rareDrops, "Fits", function(cost) return cost <= 50000 end },
        { ns.questBuy, "On", function() return not o.noBuy end },
        { Q, "LogIds", function() return o.log or {} end },
        { Q, "IsCompleted", function(_, q) return o.done and o.done[q] or false end },
        { Q, "QuestieGet", function(_, _, id)
            for w, it in pairs(ITEM) do if it == id or w == id then return { name = (it == id and "" or WRIT) .. NAME[w] } end end
        end },
        { ns.crateSteps, "Placed", function(s) s.points = { { cont = 987651, wx = 0, wy = 0 } } return s end },
    }
    local function run(i)
        local s = stand[i]
        if not s then WR.Apply(list) return end
        with(s[1], s[2], s[3], function() run(i + 1) end)
    end
    local ok, err = pcall(run, 1)
    local plan = WR.last[1] and WR.last[1].plan
    local lines, saved = ok and WR.Lines() or {}, ns.db.writs
    saved.on = WR.on
    WR.last, WR.watch, ns.db.writs, WR.on, WR.asked, WR.found = was.last, was.watch, was.saved, was.on, was.asked, was.found
    t:ok(ok, "the pass runs: " .. tostring(err))
    return byKey(list), list, plan, lines, saved
end
-- As N:Collect parts them: what's on the route, what isn't.
local function route(list)
    local kept, off = {}, {}
    for _, g in ipairs(list) do if g.blockedBy then off[#off + 1] = g else kept[#kept + 1] = g end end
    return ns.nav.HoldTurnIns(kept, off), off
end

ns:Register("test", "writs: two sealed and one too dear: the delivery is off the route and says so, and nothing is to buy", function(t)
    local a, b = sealed()
    local s, list, _, lines = pass(t, { items = { a, b, writ(YETI) }, price = { [ITEM[YETI]] = 220000 } })
    local why = s["100363:1"].blockedBy or ""
    t:ok(why:find("no writ you can fulfil: open the 2 sealed ones to see what they ask", 1, true) == 1, "the sealed ones, in plain words: " .. why)
    t:ok(why:find("Tranquil Mechanical Yeti costs about 22", 1, true) ~= nil, "and what the read one costs: " .. why)
    t:eq(#list, 3, "no step to read it, open one or buy anything")
    for _, g in ipairs(list) do t:ok(g.useItem == nil, "nothing for the Flow key to open") end
    local kept = byKey((route(list)))
    t:ok(kept["100363:done"] == nil and kept["100363:1"] == nil, "neither the delivery nor the hand-in is on the route")
    t:ok(kept["987:done"] ~= nil, "the rest is")
    t:ok(table.concat(lines, "\n"):find("dear", 1, true) ~= nil, "the diagnostics say how each was judged")
end)

ns:Register("test", "writs: a delivery nothing can be done for holds no crossing", function(t)
    local a, b = sealed()
    local _, list = pass(t, { items = { a, b, writ(YETI) }, price = { [ITEM[YETI]] = 220000 } })
    local C = ns.crossings
    local function holds(steps)
        local out = {}
        local h = C.Holds({ key = "cross:0", waits = 3, points = { { cont = 987651, wx = 10, wy = 0 } } }, steps,
            { me = { cont = 987651, wx = 0, wy = 0 }, awayOf = function() return nil end, picked = function() return false end, way = function() return 10 end })
        for _, k in ipairs(h.keys) do out[k] = true end
        return out
    end
    local before, after = holds(goals()), holds((route(list)))
    t:ok(before["100363:1"] and before["987:done"], "as it was, the crossing waited for it")
    t:ok(not after["100363:1"] and not after["100363:done"], "now for neither of the quest's steps")
    t:ok(after["987:done"], "still for what can be done here")
end)

ns:Register("test", "writs: one you have what it asks for is read, and the delivery waits for its own quest", function(t)
    local a = sealed()
    local s, list, plan = pass(t, { items = { a, writ(YETI), writ(POTION) }, price = { [ITEM[YETI]] = 220000 }, have = { [ITEM[POTION]] = 5 }, asks = { [QUEST[POTION]] = 5 } })
    local read = s["writ:read:" .. POTION]
    t:ok(read and not read.blockedBy and read.anywhere and read.useItem == nil, "a step in your bags, and not the key's to press")
    t:ok(read and read.because:find("you have the 5 Mana Potion it asks for", 1, true) ~= nil, "it says why: " .. tostring(read and read.because))
    t:eq(#plan.read, 1, "only that one")
    t:ok((s["100363:1"].blockedBy or ""):find("first: read Craftsman's Writ: Mana Potion", 1, true) == 1, "the delivery says what comes first: " .. tostring(s["100363:1"].blockedBy))
    t:ok(byKey((route(list)))["writ:read:" .. POTION] ~= nil, "on the route")
    -- Four of the five it asks for, and none for sale: not done with those.
    s = pass(t, { items = { writ(POTION) }, have = { [ITEM[POTION]] = 4 }, asks = { [QUEST[POTION]] = 5 } })
    t:ok(s["writ:read:" .. POTION] == nil, "too few isn't enough")
    -- The game doesn't say how many before it's read: it says that.
    s = pass(t, { items = { writ(POTION) }, have = { [ITEM[POTION]] = 2 } })
    t:ok((s["writ:read:" .. POTION] or {}).because:find("how many it asks for shows when you read it", 1, true) ~= nil, "a number not known is said to be")
end)

ns:Register("test", "writs: one you can make or cheaply buy counts; the easiest first, and no more than the quest wants", function(t)
    local WR = ns.writs
    local make = { [ITEM[SHEEP]] = { prof = "Engineering", recipe = "Explosive Sheep" } }
    local s, _, plan = pass(t, { items = { writ(YETI), writ(POTION), writ(SHEEP) }, price = { [ITEM[YETI]] = 220000, [ITEM[POTION]] = 600 }, make = make })
    t:ok(s["writ:read:" .. SHEEP] and s["writ:read:" .. POTION] and not s["writ:read:" .. YETI], "both, and not the dear one")
    t:eq(plan.read[1].id, SHEEP, "made before bought")
    local list = goals()
    list[1].left = 1
    s = pass(t, { list = list, items = { writ(POTION), writ(SHEEP) }, price = { [ITEM[POTION]] = 600 }, make = make })
    t:ok(s["writ:read:" .. SHEEP] and not s["writ:read:" .. POTION], "one to go: one to read")
    make[ITEM[SHEEP]].short = { { n = 2, name = "Mechanical Parts" } }
    s = pass(t, { items = { writ(SHEEP) }, make = make })
    t:ok(s["writ:read:" .. SHEEP] == nil and s["100363:1"].blockedBy:find("you can make it, with 2 more Mechanical Parts", 1, true) ~= nil,
        "without what it's made from it isn't, and it says what's missing: " .. tostring(s["100363:1"].blockedBy))
    -- Ten at 60s is within what the quest gives, but 6g isn't cheap.
    s = pass(t, { items = { writ(POTION) }, price = { [ITEM[POTION]] = 6000 }, asks = { [QUEST[POTION]] = 10 } })
    t:ok(s["writ:read:" .. POTION] == nil, "never over " .. ns.Money(WR.CHEAP))
    s = pass(t, { items = { writ(POTION) }, price = { [ITEM[POTION]] = 600 }, noBuy = true })
    t:ok(s["writ:read:" .. POTION] == nil and s["100363:1"].blockedBy:find("told Flow not to offer", 1, true) ~= nil, "nor with buying for quests off")
end)

ns:Register("test", "writs: done before, too low for it, none at all: each says so", function(t)
    local s = pass(t, { items = { writ(POTION) }, have = { [ITEM[POTION]] = 9 }, done = { [QUEST[POTION]] = true } })
    t:ok(s["100363:1"].blockedBy:find("Mana Potion is done, and each counts once", 1, true) ~= nil, tostring(s["100363:1"].blockedBy))
    s = pass(t, { items = { writ(POTION) }, have = { [ITEM[POTION]] = 9 }, level = 30 })
    t:ok(s["100363:1"].blockedBy:find("asks for level 35", 1, true) ~= nil, tostring(s["100363:1"].blockedBy))
    s = pass(t, {})
    t:ok(s["100363:1"].blockedBy:find("no writ you can fulfil: none to buy at a price Flow has seen", 1, true) == 1, "none: " .. s["100363:1"].blockedBy)
end)

ns:Register("test", "writs: one in your quest log is what comes first; one that's too dear waits, and isn't bought", function(t)
    local WR = ns.writs
    local function list()
        local l, q = goals(), QUEST[YETI]
        l[#l + 1] = { key = q .. ":2", title = WRIT .. NAME[YETI], text = "0 -> 1 Tranquil Mechanical Yeti", item = ITEM[YETI], points = {}, details = {} }
        l[#l + 1] = { key = q .. ":done", title = WRIT .. NAME[YETI], text = "Someone: turn in the writ", points = {}, deps = { q .. ":2" } }
        l[#l + 1] = { key = "qbuy:" .. q .. ":2", kind = "buy", cost = 220000, item = ITEM[YETI], points = {} }
        return l
    end
    local q = QUEST[YETI]
    local s, all = pass(t, { list = list(), log = { [q] = true }, items = { writ(YETI) }, price = { [ITEM[YETI]] = 220000 }, asks = { [q] = 1 } })
    t:ok(s["qbuy:" .. q .. ":2"] == nil, "never a step to buy something dear for it")
    t:ok(s[q .. ":2"].blockedBy and s[q .. ":done"].blockedBy, "its quest's steps wait")
    t:ok(s["100363:1"].blockedBy:find("no writ you can fulfil: Tranquil Mechanical Yeti costs about 22", 1, true) == 1, tostring(s["100363:1"].blockedBy))
    t:eq(#(route(all)), 1, "only the other quest is left on the route")
    -- Cheap: its own steps stand.
    s = pass(t, { list = list(), log = { [q] = true }, items = { writ(YETI) }, price = { [ITEM[YETI]] = 900 }, asks = { [q] = 1 } })
    t:ok(s["qbuy:" .. q .. ":2"] and not s[q .. ":done"].blockedBy, "bought when it's cheap")
    t:ok(s["100363:1"].blockedBy:find("first: Craftsman's Writ: Tranquil Mechanical Yeti, in your quest log", 1, true) == 1, tostring(s["100363:1"].blockedBy))
    t:ok(s["writ:read:" .. YETI] == nil, "one in your log isn't read again")
    -- Yours to make: made, not bought as well.
    s = pass(t, { list = list(), log = { [q] = true }, items = { writ(YETI) }, price = { [ITEM[YETI]] = 900 }, asks = { [q] = 1 },
        make = { [ITEM[YETI]] = { prof = "Engineering", recipe = "Tranquil Mechanical Yeti", reagents = { [987655031] = 1 } } } })
    local m = s["writ:make:" .. q .. ":" .. ITEM[YETI]]
    t:ok(m and m.kind == "craft" and m.makeCount == 1 and s["qbuy:" .. q .. ":2"] == nil, "a step to make it stands for the buying one")
    t:eq(WR.Block({}, q, "x", "x"), 0, "nothing to hold is fine")
end)

ns:Register("test", "writs: in your bank it's taken out first, and another family is known by its quest", function(t)
    local w = writ(POTION)
    w.inBank = true
    local s = pass(t, { items = { w }, have = { [ITEM[POTION]] = 5 } })
    local bank, read = s["writ:bank:" .. POTION], s["writ:read:" .. POTION]
    t:ok(bank and bank.bank and bank.fetch[POTION] == 1 and read and read.deps[1] == bank.key, "the bank, then the reading")
    -- "Ranger's Orders: ..." begins a quest and an objective counts them: the same rule, whoever's quest it is.
    local function orders()
        local l = goals()
        l[1].text, l[1].title = "Field Work: 0 -> 2 Ranger's Orders completed", "Field Work"
        return l
    end
    local it = { id = POTION, name = "Ranger's Order: Mana Potion", n = 1 }
    s = pass(t, { list = orders(), items = { it }, have = { [ITEM[POTION]] = 5 } })
    t:ok(s["writ:read:" .. POTION] ~= nil and s["100363:1"].blockedBy ~= nil, "found by what the objective counts")
    it.id = 987655099   -- (it begins nothing)
    s = pass(t, { list = orders(), items = { it } })
    t:ok(s["100363:1"].blockedBy == nil, "a thing that begins no quest is none of these")
end)

ns:Register("test", "writs: an objective to collect a writ, or a writ's own, isn't one that counts them", function(t)
    local l = goals()
    l[1].item = POTION
    local s = pass(t, { list = l, items = {} })
    t:ok(s["100363:1"].blockedBy == nil, "collecting a thing is left as it is")
    l = goals()
    l[1].title, l[1].text = WRIT .. NAME[POTION], WRIT .. NAME[POTION] .. ": 0 -> 1 " .. WRIT .. NAME[POTION]
    s = pass(t, { list = l, items = {} })
    t:ok(s["100363:1"].blockedBy == nil, "so is the writ's own quest")
end)

ns:Register("test", "writs: names, sealed ones, and what changes in the bags", function(t)
    local WR = ns.writs
    local f, what = WR.Split("Craftsman's Writ - Major Mana Potion")
    t:eq(f, "Craftsman's Writ", "the older names too"); t:eq(what, "Major Mana Potion", "and what it's for")
    t:ok(WR.IsSealed("Sealed Expert's Writ", "Craftsman's Writ"), "sealed")
    t:ok(not WR.IsSealed("Craftsman's Writ: Mana Potion", "Craftsman's Writ") and not WR.IsSealed("Sealed Expert Crate", "Craftsman's Writ"), "a read one isn't, nor a crate")
    local a = sealed()
    local before = WR.Signature({ a, { id = 5, name = "Rock", n = 1 } }, {}, { "Craftsman's Writ" })
    t:eq(WR.Signature({ a, { id = 5, name = "Rock", n = 9 } }, {}, { "Craftsman's Writ" }), before, "other things don't matter")
    t:ok(WR.Signature({ writ(POTION) }, {}, { "Craftsman's Writ" }) ~= before, "opening one does")
    t:ok(WR.Signature({ a, { id = 5, name = "Rock", n = 1 } }, { [5] = true }, { "Craftsman's Writ" }) ~= before, "and so does what one asks for")
    t:runs("the lines for the diagnostics", WR.Lines)
    t:ok(ns.rareDrops.Fits(0), "nothing to pay always fits")
end)

-------------------------------------------------------------------------------
-- Left to you by default, and what happens when you ask for it (26.53.139)
-------------------------------------------------------------------------------
-- The save of 31 December, 16:39: one writ's quest finished and its customer in Ashenvale, 2,345 yards off and first on the
-- route; two more in the log had put a 3.8g axe and a 2.22g potion on it to buy.
local FAR = { [POTION] = { "Ash'alari", "Ashenvale", 2345 }, [YETI] = { "Scout Raroul", "Desolace", 5000 }, [SHEEP] = { "Kirala Fairgrass", "Ashenvale", 2400 } }
local function withLog(...)
    local l = goals()
    for _, id in ipairs({ ... }) do
        local q = QUEST[id]
        l[#l + 1] = { key = q .. ":2", title = WRIT .. NAME[id], text = "0 -> 1 " .. NAME[id], item = ITEM[id], points = {}, details = {} }
        l[#l + 1] = { key = q .. ":done", title = WRIT .. NAME[id], text = "Someone: turn in the writ", points = {} }
        l[#l + 1] = { key = "qbuy:" .. q .. ":2", title = WRIT .. NAME[id], kind = "buy", cost = 38000, item = ITEM[id], points = {} }
    end
    return l
end

ns:Register("test", "writs: left to you by default: no step, nothing to buy, and the reason has the cost, the customer and the pay", function(t)
    local s, all, _, _, saved = pass(t, { asked = {}, list = withLog(POTION, YETI), log = { [QUEST[POTION]] = true, [QUEST[YETI]] = true },
        items = { writ(POTION), writ(YETI), writ(SHEEP) }, have = { [ITEM[POTION]] = 1 }, asks = { [QUEST[POTION]] = 1, [QUEST[YETI]] = 1 },
        price = { [ITEM[YETI]] = 38000, [ITEM[SHEEP]] = 900 }, who = FAR })
    local kept = route(all)
    t:eq(#kept, 1, "only the other quest is on the route: no customer to run to, nobody to talk to")
    for _, g in ipairs(all) do t:ok(g.kind ~= "buy", "nothing to buy: " .. g.key) end
    local why = s["100363:1"].blockedBy
    t:ok(why:find("left to you: each writ is handed in to a customer of its own, and it pays reputation and Favor", 1, true) == 1, why)
    t:ok(why:find("Mana Potion: you have what it asks for, to Ash'alari in Ashenvale", 1, true) ~= nil, "what you have, and where it goes: " .. why)
    t:ok(why:find("Tranquil Mechanical Yeti: about " .. ns.Money(38000) .. ", to Scout Raroul in Desolace", 1, true) ~= nil, "what the dear one costs: " .. why)
    local one = s[QUEST[POTION] .. ":done"].blockedBy
    t:eq(one, "left to you: its customer is Ash'alari in Ashenvale, it pays reputation and Favor", "the writ's own hand-in says the same")
    t:ok(s["100363:1"].canPick and s[QUEST[POTION] .. ":done"].canPick, "each can be put on the route by hand")
    t:ok(s["100363:1"].details[2] == ns.writs.HOW, "and it says how")
    t:ok(next(saved.near) == nil and next(saved.on) == nil, "none counts as wanted")
    -- With no quest that counts them the writs' own are left to you too.
    local alone = withLog(POTION)
    table.remove(alone, 1); table.remove(alone, 1)
    s = pass(t, { asked = {}, list = alone, log = { [QUEST[POTION]] = true }, items = {}, have = { [ITEM[POTION]] = 1 }, who = FAR })
    t:ok(s[QUEST[POTION] .. ":done"].blockedBy ~= nil, "a writ's quest by itself as well")
end)

ns:Register("test", "writs: one whose customer is on your way is a step, and stays one until it's done", function(t)
    local WR = ns.writs
    local q = QUEST[POTION]
    local function go(o)
        o.asked, o.list, o.log, o.items, o.who = {}, withLog(POTION), { [q] = true }, {}, FAR
        o.have, o.asks = o.have or { [ITEM[POTION]] = 1 }, { [q] = 1 }
        local s, _, _, _, saved = pass(t, o)
        return s[q .. ":done"].blockedBy == nil, saved
    end
    local function at(x) return { { cont = 987651, wx = 0, wy = 0 }, { cont = 987651, wx = x, wy = 0 } } end
    local on, saved = go({ bases = at(2345 - WR.NEAR + 5) })
    t:ok(on and saved.near[q], "a step of yours beside it: on the route")
    t:ok(not go({ bases = at(2345 - WR.NEAR - 5) }), "further than that isn't")
    t:ok(go({ bases = at(2345 - WR.NEAR_KEEP + 5), near = { [q] = true } }), "once on it, it stays while that step is still near")
    t:ok(go({ near = { [q] = true }, leads = q }), "and once you're on your way to it")
    t:ok(go({ near = { [q] = true }, noPlan = true }), "and right after a reload, before there's a plan")
    t:ok(not go({ near = { [q] = true } }), "else it's left to you again")
    t:ok(not go({ bases = at(2345), have = {}, price = { [ITEM[POTION]] = 38000 } }), "never one that asks for something dear")
    t:ok(not WR.IsNear({ { cont = 987652, wx = 0, wy = 0 } }, at(0)), "another continent is never near")
end)

-- Two houses with their own prices. The writs: Mana Potion's is dear to buy, the Yeti's cheap but not what it asks for.
local function market()
    local found = {}
    for id, quest in pairs(QUEST) do found[id] = { id = id, name = WRIT .. NAME[id], what = NAME[id], family = "Craftsman's Writ", quest = quest, level = 35 } end
    return found
end
local function house(x, prices) return { points = { { cont = 987651, wx = x, wy = 0 } }, secs = 10, price = function(id) return prices[id] end } end

ns:Register("test", "writs: put on your route: the cheapest are bought, writ and item, then each customer", function(t)
    local prices = { [YETI] = 100, [ITEM[YETI]] = 220000, [POTION] = 1900, [ITEM[POTION]] = 500, [SHEEP] = 2400, [ITEM[SHEEP]] = 8 }
    local s, all, plan, lines, saved = pass(t, { items = {}, found = market(), houses = { house(20, prices) }, who = FAR })
    t:eq(#plan.buy, 2, "two are missing: two to buy, and never the one whose item is dear")
    local buy, thing, to = s["writ:buy:" .. POTION], s["writ:item:" .. QUEST[POTION] .. ":" .. ITEM[POTION]], s["writ:to:" .. QUEST[POTION]]
    t:ok(buy and thing and to and s["writ:buy:" .. SHEEP] and s["writ:to:" .. QUEST[SHEEP]], "the writ, what it asks for, its customer; the same for the other")
    t:ok(buy.text:find("Buy Craftsman's Writ: Mana Potion at the auction house (about " .. ns.Money(1900) .. ", " .. ns.Money(2400) .. " with what it asks for)", 1, true) == 1, buy.text)
    t:ok(buy.buys.item == POTION and buy.buys.need == 1 and buy.buys.from == "ah" and thing.buys.item == ITEM[POTION], "Flow Auctions lists both")
    t:ok(ns.buySteps.FieldOf(buy) ~= nil and buy.points[1].wx == 20, "at the house whose prices they are")
    t:ok(to.deps[1] == buy.key and to.deps[2] == thing.key and to.points[1].wx == 2345 and to.text:find("Ash'alari", 1, true) == 1, "its customer after both")
    t:ok(s["100363:1"].blockedBy:find("first: buy ", 1, true) == 1, "nobody to talk to at Dokimi meanwhile: " .. s["100363:1"].blockedBy)
    t:ok(byKey((route(all)))["100363:done"] == nil, "nor a hand-in")
    t:ok(saved.buying[QUEST[POTION]] and saved.on[QUEST[POTION]], "what was chosen is remembered, and wanted")
    t:ok(table.concat(lines, "\n"):find("to buy: Craftsman's Writ: Mana Potion", 1, true) ~= nil, "the diagnostics have it")
    -- Put first, its steps lead.
    local PK = ns.picks
    local o = PK.Order({ { key = "100363:1" } }, function(e) return PK.StepsOf(e, (route(all))) end)
    t:ok(o and o.first == nil and o.keys[buy.key] and o.keys[to.key] and not o.keys["987:done"], "put first, all of them go first, as a group")
    -- What you hold is free, and one you have isn't bought.
    s, _, plan = pass(t, { items = { writ(SHEEP) }, have = { [ITEM[SHEEP]] = 1, [ITEM[POTION]] = 1 }, found = market(), houses = { house(20, prices) }, who = FAR })
    t:ok(s["writ:read:" .. SHEEP] and s["writ:buy:" .. SHEEP] == nil and s["writ:to:" .. QUEST[SHEEP]].deps[1] == "writ:read:" .. SHEEP, "yours is read, then its customer")
    t:ok(#plan.buy == 1 and plan.buy[1].money == 1900 and s["writ:item:" .. QUEST[POTION] .. ":" .. ITEM[POTION]] == nil, "one to buy, its potion is yours")
    -- Done before, too dear, no price: none, with the reason.
    s = pass(t, { items = {}, found = market(), houses = { house(20, prices) }, who = FAR, done = { [QUEST[POTION]] = true, [QUEST[SHEEP]] = true } })
    t:ok(s["writ:buy:" .. YETI] == nil and s["100363:1"].blockedBy:find("the cheapest to buy, Tranquil Mechanical Yeti, comes to about 22", 1, true) ~= nil, s["100363:1"].blockedBy)
    s = pass(t, { items = {}, found = market(), houses = { house(20, {}) }, who = FAR })
    t:ok(s["100363:1"].blockedBy:find("open the auction house once", 1, true) ~= nil, "no prices: " .. s["100363:1"].blockedBy)
    -- The neutral house has them for less: there.
    s = pass(t, { items = {}, found = market(), houses = { house(20, prices), house(70, { [POTION] = 100, [ITEM[POTION]] = 50, [SHEEP] = 100, [ITEM[SHEEP]] = 8 }) }, who = FAR })
    t:eq(s["writ:buy:" .. POTION].points[1].wx, 70, "at the house where all of it is cheapest")
end)

ns:Register("test", "writs: the trip to its customer counts, and two customers side by side are one trip", function(t)
    local WR = ns.writs
    local function c(q, money, x) return { quest = q, name = "w" .. q, writ = money, items = 0, who = { points = { { wx = x } } } } end
    local cands = { c(1, 1000, 3000), c(2, 1500, 100), c(3, 1200, 3010), c(4, 1300, -2000) }
    local function trip(a, chosen)
        local best = math.abs(a.who.points[1].wx)
        for _, x in ipairs(chosen) do best = math.min(best, math.abs(a.who.points[1].wx - x.who.points[1].wx)) end
        return best
    end
    local o = { limit = 5000, fits = function() return true end, trip = trip }
    local list = WR.Pick(cands, 1, o)
    t:eq(list[1].quest, 2, "a dearer one close by beats a cheap one far off")
    list = WR.Pick({ cands[1], cands[3], cands[4] }, 2, o)
    t:ok(list[1].quest == 4 and list[2].quest == 1, "the second goes by its own trip")
    list = WR.Pick({ cands[1], cands[3], c(5, 1300, -2900) }, 2, o)
    t:ok(list[1].quest == 1 and list[2].quest == 3, "beside one already chosen it costs no trip")
    o.kept = { [1] = true }
    t:eq(WR.Pick({ cands[1], c(6, 1000, 2900) }, 1, o)[1].quest, 1, "a choice doesn't change for a little")
    o.fits = function(all) return all <= 1600 end
    t:eq(#WR.Pick(cands, 3, o), 1, "no more than you can spare in all")
    local none, _, _, low = WR.Pick(cands, 1, { limit = 900, fits = o.fits, trip = trip })
    t:ok(#none == 0 and low.quest == 1, "over the limit: none, and the cheapest is named")
end)

ns:Register("test", "writs: a writ's own quest you put on your route stands, whatever it costs", function(t)
    local q = QUEST[YETI]
    local s = pass(t, { asked = { [q] = true }, list = withLog(YETI, POTION), log = { [q] = true, [QUEST[POTION]] = true }, items = {}, who = FAR,
        price = { [ITEM[YETI]] = 38000 }, have = { [ITEM[POTION]] = 1 }, asks = { [q] = 1, [QUEST[POTION]] = 1 } })
    t:ok(s["qbuy:" .. q .. ":2"] and not s[q .. ":done"].blockedBy, "you asked for that one: buying it and handing it in")
    t:ok(s[QUEST[POTION] .. ":done"].blockedBy ~= nil, "the other is still left to you")
    t:runs("which quests you put on your route, from the game", ns.writs.Asked)
end)

ns:Register("test", "writs: \"Only this quest\" on the quest that counts them has the steps of those in your log", function(t)
    local WR = ns.writs
    local list = withLog(POTION)
    WR.Link(list)
    local s, q = byKey(list), QUEST[POTION]
    local with = ns.picks.WithDeps({ ["100363:1"] = 1 }, list)
    t:ok(with[q .. ":done"] and with["qbuy:" .. q .. ":2"] and not with["987:done"], "they come with it")
    t:eq(s[q .. ":done"].inGroup, "100363:1", "and lead when it's put first")
    local n = #s["100363:1"].deps
    WR.Link(list)
    t:eq(#s["100363:1"].deps, n, "once each")
end)

ns:Register("test", "writs: before you take one: its tooltip, auto accept, and selling what you don't want", function(t)
    local WR, AT, D = ns.writs, ns.autoTurnIn, ns.disposition
    local a = { family = "Craftsman's Writ", what = "Lesser Mana Potion", who = { name = "Ash'alari", zone = "Ashenvale" }, short = true, cost = 29,
        needs = { { id = 1, name = "Lesser Mana Potion" } } }
    local line, more = WR.TipLines(a, 9800, ns.Money)
    t:eq(line, "To Ash'alari in Ashenvale; asks for Lesser Mana Potion (about " .. ns.Money(29) .. "); sells for about " .. ns.Money(9800), "one line: where, what, what it's worth")
    t:ok(#more == 2 and more[1]:find("reputation and Favor", 1, true) ~= nil, "the rest under Ctrl")
    a.short, a.done = nil, true
    t:ok(WR.TipLines(a, 9800, ns.Money):find("each counts once", 1, true) ~= nil, "one done says so")
    -- Auto accept.
    local v, why = AT.Decide({ route = true, all = true, fromItem = true, free = 5, yours = "yours to take or not: x" })
    t:ok(v == "leave" and why == "yours to take or not: x", "a writ's quest isn't taken for you, \"Accept everything\" or not")
    t:eq((AT.Decide({ route = true, fromItem = true, free = 5 })), "accept", "another item's quest still is")
    -- Is it wanted? For sale only while it isn't, and only when it's worth that.
    local on, asked = WR.on, WR.asked
    WR.on, WR.asked = {}, {}
    local bag = { id = POTION, name = WRIT .. "Mana Potion", link = "item:" .. POTION, sellPrice = 1 }
    local sale = "ah"
    with(WR, "QuestOf", function() return QUEST[POTION] end, function()
        with(WR, "Customer", function() return a.who end, function()
            with(WR, "Needs", function() return { { id = 1, name = "Mana Potion", have = 0, price = 29 } } end, function()
                with(D, "SaleOf", function(_, what) return { action = sale, reason = what } end, function()
                    t:eq(WR.OfferWords(QUEST[POTION], WRIT .. "Mana Potion"),
                        "yours to take or not: its customer is Ash'alari in Ashenvale, what it asks for costs about " .. ns.Money(29) .. ", it pays reputation and Favor", "what auto accept says")
                    t:ok(WR.OfferWords(5, "The Defias Brotherhood") == nil, "nothing about another quest")
                    t:ok((WR.Verdict(bag) or {}).action == "ah", "not wanted: to the auction house")
                    sale = "sell"
                    t:ok(WR.Verdict(bag) == nil, "a vendor's copper isn't worth it: kept as before")
                    sale = "ah"
                    WR.on = { [QUEST[POTION]] = true }
                    t:ok(WR.Verdict(bag) == nil and WR.OfferWords(QUEST[POTION], bag.name) == nil, "on your route: kept, and taken when you read it")
                    WR.on, WR.asked = {}, { ["Craftsman's Writ"] = true }
                    t:ok(WR.Verdict(bag) == nil, "and while a quest you asked for counts them")
                    WR.asked, bag.bound = {}, true
                    t:ok(WR.Verdict(bag) == nil, "a soulbound one isn't sold")
                end)
            end)
        end)
    end)
    WR.on, WR.asked = on, asked
end)

ns:Register("test", "writs: who takes one, where you go anyway, and the houses, as the game and the quest data say", function(t)
    local WR, Q, AH = ns.writs, ns.quests, ns.auction
    local quest = 98765077
    with(WR, "Raw", function() return { Finisher = { NPC = { 5 } } } end, function()
        with(Q, "QuestieGet", function(_, what, id) return what == "GetNPC" and id == 5 and { name = "Ash'alari", spawns = { [331] = { { 60.2, 72.7 } } } } or nil end, function()
            with(Q, "SpreadPoints", function() return { { map = 987, x = 0.602, y = 0.727 } } end, function()
                with(ns.nav, "ToWorld", function() return 987651, 10, 20 end, function()
                    with(ns.mapOverlay, "ZoneName", function() return "Ashenvale" end, function()
                        local who = WR.Customer(quest)
                        t:ok(who and who.name == "Ash'alari" and who.zone == "Ashenvale" and who.points[1].wx == 10, "its customer, with a place")
                    end)
                end)
            end)
        end)
    end)
    t:ok(WR.Customer(nil) == nil, "no quest, no customer")
    local N, plan = ns.nav, ns.nav.plan
    N.plan = { { goal = { key = "55:done" }, point = { cont = 1, wx = 1, wy = 1 } }, { goal = { key = "66:1" }, point = { cont = 1, wx = 2, wy = 2 } },
        { goal = { key = "writ:to:66", writ = 66 }, point = { cont = 1, wx = 3, wy = 3 } } }
    local ok, bases, planned, leads = pcall(WR.Bases, { [55] = "Craftsman's Writ" })
    N.plan = plan
    t:ok(ok and planned and leads == 55, "a writ's own step leads: " .. tostring(bases))
    local n = 0
    for _, b in ipairs(ok and bases or {}) do if b.wx == 2 then n = n + 1 end t:ok(b.wx ~= 1 or b.cont ~= 1, "a writ's own steps aren't a place you go anyway") end
    t:eq(n, 1, "the others are")
    with(ns.craftPlan, "HousePoints", function() return { { map = 987, x = 0.5, y = 0.5 } } end, function()
        with(N, "ToWorld", function() return 987651, 10, 20 end, function()
            with(AH, "NeutralSpot", function() return false end, function()
                local at = time()
                with(AH, "PriceAt", function() return 500, at end, function()
                    local h = WR.Houses({ { cont = 987651, wx = 0, wy = 20 } })
                    t:ok(#h == 1 and h[1].price(1) == 500 and h[1].points[1].wx == 10, "your side's house, with its prices")
                    at = time() - WR.FRESH - 60
                    t:ok(h[1].price(1) == nil, "an old price is none")
                end)
            end)
        end)
    end)
    t:runs("what's in your bags", WR.Items)
    t:runs("the tooltip of a thing that is no writ", function() return WR.About("Rock", 1, 1) end)
end)
