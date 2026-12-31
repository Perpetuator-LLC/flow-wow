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
-- asks = { [quest] = n }, level, done = { [quest] }, noBuy, list } -> the steps by key, the list, the plan
local function pass(t, o)
    local WR, Q = ns.writs, ns.quests
    local was = { last = WR.last, watch = WR.watch, saved = ns.db.writs }
    ns.db.writs = { families = {} }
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
    local lines = ok and WR.Lines() or {}
    WR.last, WR.watch, ns.db.writs = was.last, was.watch, was.saved
    t:ok(ok, "the pass runs: " .. tostring(err))
    return byKey(list), list, plan, lines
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
    t:eq(s["100363:1"].blockedBy, "no writ you can fulfil: you have none", "none")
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
