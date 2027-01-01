-- Self-tests for a quest's things in your bank (Nav/BankFetch.lua, 26.53.137): why they come out, when, and never once
-- you've skipped it. "I should leave the encrusted tail fins? why does flow keep thinking I should take them out?"

local _, ns = ...
local with = ns.tests.With

local QID, ITEM, OTHER, TAKER = 990141, 990142, 990143, 990144
local TITLE, FIN = "Test Tail Fins", "Test Tail Fin"
local KEY, DONE = QID .. ":bank", QID .. ":done"
local BANKER = { map = 990145, x = 0.5, y = 0.5, cont = 1, wx = 0, wy = 0 }

-- The quest's steps as the route makes them. o: { need, have, bank (how many are there), rats (an objective still to do: "0/3") }
local function steps(o)
    local Q, by = ns.quests, {}
    local need, have = o.need or 10, o.have or 0
    local db = {
        GetQuest = function(id)
            return id == QID and { name = TITLE, level = 35, Finisher = { NPC = { TAKER } }, ObjectiveData = { { Type = "item", Id = ITEM }, o.rats and { Type = "event" } or nil } } or nil
        end,
        GetNPC = function(id) return id == TAKER and { name = "Test Wizzle" } or nil end,
        GetItem = function(id) return id == ITEM and { name = FIN } or nil end,
    }
    local q = { id = QID, title = TITLE, complete = false, objectives = { { text = FIN .. ": " .. have .. "/" .. need, have = have, need = need, finished = have >= need } } }
    if o.rats then q.objectives[2] = { text = "Rats scared: " .. o.rats, have = 0, need = 3, finished = false } end
    local goals = {}
    with(ns.db, "bank", { items = { [ITEM] = o.bank } }, function()
        with(ns.db.banker, "parked", {}, function()
            with(ns.skillPlan, "BankerPoints", function() return { BANKER }, { "Test Banker" } end, function()
                with(ns.questBags, "MapName", function() return "Test Needles" end, function()
                    with(ns.learnedSpots, "Points", function() return { { map = 990145, x = 0.78, y = 0.77 } } end, function() Q.QuestGoals(db, q, goals, { level = 43 }) end)
                end)
            end)
        end)
    end)
    for _, g in ipairs(goals) do by[g.key] = g end
    return by
end
local function waits(g, key) for _, d in ipairs(g and g.deps or {}) do if d == key then return true end end return false end

ns:Register("test", "quest things in the bank: the step says the quest is finished, who takes it and where", function(t)
    local by = steps({ bank = 10 })
    t:eq(by[KEY] and by[KEY].text, "Take 10 Test Tail Fin out of your bank: the quest is finished, hand it in to Test Wizzle in Test Needles", "all of them there")
    t:ok(by[KEY] and by[KEY].toHand and by[KEY].fetch[ITEM] == 10 and waits(by[DONE], KEY), "ten, before the hand-in")
    by = steps({ bank = 12, have = 6 })
    t:eq(by[KEY] and by[KEY].text, "Take 4 Test Tail Fin out of your bank: the quest is finished, hand it in to Test Wizzle in Test Needles", "six in your bags: the other four")
    t:eq(steps({ bank = 4 })[KEY], nil, "four of ten and none on you: nothing to take out for a hand-in yet")
    by = steps({ bank = 10, rats = "0/3" })
    t:eq(by[KEY] and by[KEY].text, "Take 10 Test Tail Fin out of your bank: for Test Tail Fins, handed in to Test Wizzle in Test Needles once the rest is done", "something else still to do: not called finished")
    local T = ns.bankFetch.Text
    t:eq(T({ things = "1 Key", title = "Q", first = true }), "Take 1 Key out of your bank: Q needs it before the rest can be done", "what it needs first")
    t:eq(T({ things = "1 Key", title = "Q", finished = true }), "Take 1 Key out of your bank: the quest is finished, hand it in", "no taker known")
end)

-- A line of places along a road, a step or a bank at each.
local function at(x, more)
    local pt = { cont = 1, map = 990145, wx = x, wy = 0 }
    for k, v in pairs(more or {}) do pt[k] = v end
    return pt
end
local function step(key, x, more)
    local g = { key = key, points = { at(x) }, provider = "questie" }
    for k, v in pairs(more or {}) do g[k] = v end
    return { goal = g, point = g.points[1], leg = 0, cum = 0 }
end
local function far(a, b) a = a.lands or a return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
local function bankStep(...)
    local g = { key = KEY, toHand = true, points = {} }
    for i, x in ipairs({ ... }) do g.points[i] = at(x, { npc = "Banker " .. x }) end
    return g
end
local HAND = { deps = { KEY } }

ns:Register("test", "quest things in the bank: they come out at the last bank on the way there", function(t)
    local BF, me = ns.bankFetch, at(0)
    local function place(plan, g, o)
        o = o or {}
        o.far = far
        local i, bank, cost = BF.Place(plan, g, me, o)
        return i, bank and bank.wx, cost
    end
    local i, bank = place({ step("a", 1000), step("b", 3000), step(DONE, 9000, HAND) }, bankStep(100, 4000))
    t:ok(i == 3 and bank == 4000, "a bank here and one on the way later: the later one, right before the hand-in")
    i, bank = place({ step("a", 1000), step(DONE, 9000, HAND) }, bankStep(100, 9200))
    t:ok(i == 2 and bank == 9200, "one 200 yards past the hand-in: nearer to it, and hardly out of the way")
    i, bank = place({ step("a", 1000), step(DONE, 9000, HAND) }, bankStep(100, 12000))
    t:ok(i == 1 and bank == 100, "one 3000 yards past it: the bank here is the last on the way")
    i = place({ step("a", -900), step("b", 100), step(DONE, 9000, HAND) }, bankStep(50))
    t:eq(i, 3, "you come through this town again before you leave: then, not now")
    t:eq(place({ step("a", 1000), step("b", 2000) }, bankStep(50)), nil, "nothing on the route needs them: no step")
    i = place({ step("cross:0", 60, { provider = "crossing" }), step(DONE, 9000, HAND) }, bankStep(50))
    t:eq(i, 2, "a crossing comes first: not before it")
    i = place({ step("mine", 5000), step(DONE, 9000, HAND) }, bankStep(50), { picks = { mine = true } })
    t:eq(i, 2, "nor before a step you put first")
    i = place({ step("fly", 600), step(DONE, 9000, HAND) }, bankStep(50), { first = "fly" })
    t:eq(i, 2, "a step asked to go first keeps its place while the way back costs little")
    i = place({ step("fly", 5000), step(DONE, 9000, HAND) }, bankStep(50), { first = "fly" })
    t:eq(i, 1, "and not when it costs a lot")
    local plan = { step("a", 1000), step(DONE, 9000, HAND) }
    t:eq(place(plan, bankStep(-100, 9150)), 2, "the bank behind you costs 200, the other 300: the later one")
    t:eq(place(plan, bankStep(-100, 9150), { kept = true }), 1, "but you were sent to the first already: it stays")
    t:eq(place(plan, bankStep(-900, 9150), { kept = true }), 2, "until the other is clearly better")
end)

ns:Register("test", "quest things in the bank: the route is planned without the step and has it in its place", function(t)
    local BF, P = ns.bankFetch, ns.planner
    local goals = { bankStep(100, 4000) }
    for _, e in ipairs({ step("a", 1000), step("b", 3000), step(DONE, 9000, HAND) }) do goals[#goals + 1] = e.goal end
    local function keys(plan) local out = {} for i, e in ipairs(plan or {}) do out[i] = e.goal.key end return table.concat(out, " ") end
    local plan = P:Plan(at(0), goals, { areaFirst = false })
    t:eq(keys(plan), "a b " .. KEY .. " " .. DONE, "the order")
    t:eq(plan and plan[3].point.wx, 4000, "at the bank on the way")
    t:near(plan and plan[4].cum or 0, 9000, 1, "the yards add up")
    plan = P:Plan(at(0), goals, { areaFirst = false, first = KEY })
    t:eq(plan and plan[1].goal.key, KEY, "you asked for it first: it's first")
    table.remove(goals)
    plan = P:Plan(at(0), goals, { areaFirst = false })
    t:eq(keys(plan), "a b", "no hand-in on the route: no bank step")
    t:ok(ns.whyOff.Words(plan.left[KEY], {}) ~= nil, "and /flow nav why says it")
    t:eq(#(BF.Take({ goals[2] }, nil) or {}), 0, "nothing of a quest's in the bank: the steps as they were")
    local craft = { key = "bank:Cooking", fetch = { [1] = 1 }, points = { at(100) } }
    t:eq(BF.Take({ craft }, nil), nil, "a bank step for a craft isn't one of these")
end)

ns:Register("test", "quest things in the bank: Withdraw gives them when the route is about to go there, and never once skipped", function(t)
    local BF, N, B, QG = ns.bankFetch, ns.nav, ns.banker, ns.questBags
    local same = function(a, b) return math.abs(a.wx - b.wx) < 200 end
    local bank, town = bankStep(100), step("errand", 150)
    local take = { goal = bank, point = bank.points[1] }
    t:ok(BF.DueIn({ take, step(DONE, 9000, HAND) }, KEY, at(90), same), "first on the route, at this bank: now")
    t:ok(BF.DueIn({ town, take }, KEY, at(90), same), "after an errand in this town: now too")
    t:ok(not BF.DueIn({ step("a", 3000), take }, KEY, at(90), same), "you come back here first: not yet")
    t:ok(not BF.DueIn({ take }, KEY, at(5000), same), "another town's bank is the one: not at this one")
    t:ok(not BF.DueIn({ step("a", 3000) }, KEY, at(90), same), "not on the route: no")
    bank.fetch, bank.text = { [ITEM] = 10 }, "Take them"
    local quests = { { id = QID, title = TITLE, items = { [ITEM] = true } } }
    local function world(plan, fn)
        with(N, "plan", plan, function()
            with(N, "Goals", function() return { bank } end, function()
                with(QG, "Now", function() return { needs = { [ITEM] = TITLE }, quests = quests } end, function()
                    with(B, "AtBank", function() return false end, fn)
                end)
            end)
        end)
    end
    world({ take }, function()
        t:eq(B.RouteFetch()[ITEM], "Take them", "due: the step's things come out")
        t:eq(QG.StayWhy(ITEM), nil, "nothing holds them")
        ns.db.nav.hidden[KEY] = true
        t:eq(QG.NeededHere(ITEM), nil, "skipped: the quest doesn't ask for them either")
        t:eq(QG.StayWhy(ITEM), BF.SKIPPED, "and Withdraw's tooltip says so")
        ns.db.nav.hidden[KEY] = nil
    end)
    world({ step("a", 3000), take }, function()
        t:eq(B.RouteFetch()[ITEM], nil, "later on the route: they stay in")
        t:eq(QG.NeededHere(ITEM), nil, "by the quest's own rule too")
        t:eq(QG.StayWhy(ITEM), BF.LATER, "with why")
    end)
end)

ns:Register("test", "click: a quest whose bank step you skipped reads finished and waiting, and its menu brings the step back", function(t)
    local BF, QR, T, QH, N = ns.bankFetch, ns.questReview, ns.tidy, ns.questHeld, ns.nav
    local row = { id = QID, title = TITLE, inLog = true, had = "bank", handTo = "Test Wizzle", handZone = "Test Needles", level = 35 }
    local bankGoal = { key = KEY, toHand = true, text = "Take 10 Test Tail Fin out of your bank" }
    -- What holds the hand-in, as the route's own cut says it; and where it stands, for the row.
    local _, waiting = N.HoldForHidden({ { key = DONE, deps = { KEY } } }, { bankGoal })
    local function stands()
        with(N, "Goals", function() return {} end, function() with(N, "blockedGoals", waiting, function()
            row.stand, row.standWhy = ns.handIns.Now(QID, {}, 1, 1, "bank")
        end) end)
    end
    local held = { { id = ITEM, name = FIN, quest = QID, title = TITLE, bank = 10, bags = 0 } }
    local function tidy() return T.Build({ row }, held, { skipped = BF.Skipped }).handin[1].text end
    local function back() for _, i in ipairs(QR.RowItems(row)) do if i.text == BF.BACK then return i end end end
    t:ok(tidy():find("first take 10 x " .. FIN .. " out of your bank", 1, true) and back() == nil, "not skipped: the tidy list says to take them out, nothing to bring back")
    ns.db.nav.hidden[KEY] = true
    stands()
    local text = tidy()
    t:eq(select(2, text:gsub("you skipped", "")), 1, "the reason once")
    t:ok(not text:find("first take", 1, true) and text:find(BF.SKIPPED, 1, true) ~= nil, "skipped: the tidy list doesn't ask: " .. text)
    local word, why = QR.Verdict({ id = QID, had = "bank", level = 35, myLevel = 43, stand = row.stand, standWhy = row.standWhy })
    t:ok(word == "later" and why:find("ready to hand in", 1, true) and why:find(BF.SKIPPED, 1, true), "Flow Quest Log: finished and waiting: " .. tostring(why))
    t:ok(not QH.Line("bank", QID):find("take it out", 1, true), "Flow Quest Text doesn't ask either")
    local link
    for _, b in ipairs(ns.questText.Blocks({ id = QID, title = TITLE, inLog = true, hadAll = "bank", back = BF.MenuItem(QID) })) do if b.kind == "link" and b.text == BF.BACK then link = b end end
    t:ok(link and type(link.click) == "function", "and has a link that brings the step back")
    t:ok(QH.Line("bank", OTHER):find("take it out", 1, true) ~= nil, "another quest's line as before")
    t:eq(row.stand, "you", "its hand-in: your choice, nothing to nag about")
    t:eq(select(2, ns.questGroups.Reason(row):gsub("you skipped", "")), 1, "the row itself says it, once: " .. tostring(ns.questGroups.Reason(row)))
    local item = back()
    t:ok(item ~= nil, "its right-click menu has the way back")
    if item then
        with(N, "Ticked", function() end, function() t:runs("the click", item.func) end)
        t:eq(ns.db.nav.hidden[KEY], nil, "the skip is cleared")
        t:eq(back(), nil, "and the line is gone from the menu")
    end
end)

ns:Register("test", "quest things in the bank: the row in Flow Quest Log, the quest's text and its hover say the same of a hand-in that waits", function(t)
    local N, H, QP, QT, BF = ns.nav, ns.handIns, ns.questSteps, ns.questTip, ns.bankFetch
    local entry = { id = QID, title = TITLE, level = 35, objectives = { { text = FIN .. ": 0/10", type = "item" } } }
    local env = setmetatable({ entry = function() return entry end, data = function() return nil end, held = function() return { "bank" } end, reading = function() return false end,
        learned = function() return nil end, objectives = function() return {} end, pos = function() return nil end, points = function() return {} end }, { __index = QT.env })
    -- lists: the plan, the held steps, the skipped ones; had: where its thing is. -> the row's state and reason, the hover's two lines
    local function say(plan, blocked, hidden, had)
        local state, why, tip
        local on = {}
        for _, s in ipairs(plan) do on[s.goal.key] = true end
        with(N, "Goals", function() return {} end, function() with(N, "plan", plan, function() with(N, "blockedGoals", blocked, function() with(N, "hiddenGoals", hidden, function()
            with(N, "PlanLabels", function() return { "1", "2" } end, function()
                state, why = H.Now(QID, on, 1, 1, had or "bank")
                tip = QT.Of(QID, {}, env)
            end)
        end) end) end) end)
        local fin, hand = tip.rows[2], tip.rows[3]
        return state, why, fin, hand
    end
    local bank, hand = { key = KEY, toHand = true, text = "Take 10 out" }, { key = DONE, deps = { KEY }, text = "Turn in" }
    -- Both on the route.
    local state, why, fin, done = say({ { goal = bank }, { goal = hand } }, {}, {})
    t:ok(state == "route" and why == nil, "on the route")
    t:ok(fin.held and fin.next and fin.step.words == "step 1" and done.step.words == "step 2" and not done.next, "the bank is the next step, then the hand-in, by the Flow Router's numbers")
    -- The bank step skipped.
    local _, held = N.HoldForHidden({ hand }, { bank })
    ns.db.nav.hidden[KEY] = true
    state, why, fin, done = say({}, held, { bank })
    ns.db.nav.hidden[KEY] = nil
    t:ok(state == "you" and why:find(BF.SKIPPED, 1, true) ~= nil, "skipped: the row says so: " .. tostring(why))
    t:ok(fin.step.words == "skipped" and not fin.next, "the thing's own step is the skipped one")
    t:eq(done.step.words, "waits: " .. BF.SKIPPED_SHORT, "the hand-in waits for that, in a few words")
    t:ok(table.concat(done.step.tip, "\n"):find(why, 1, true) ~= nil, "and with Ctrl in the row's own words")
    t:ok(#BF.SKIPPED_SHORT <= N.BLOCKED_MAX, "short enough for a row")
    -- In your mail.
    local _, mailed = N.HoldForDropped({ { key = DONE, deps = { QID .. ":1" } } }, { [QID .. ":1"] = { key = QID .. ":1", mailed = true, blockedBy = "x" } })
    state, why = say({}, mailed, {}, "mail")
    t:ok(state == "wait" and why == "take it out of your mail first", "in your mail: what to do, and it waits: " .. tostring(why))
    -- Held for a reason of its own, or cut with its zone.
    state, why = say({}, { { key = DONE, text = "Turn in", blockedBy = "Flow doesn't know where it's handed in." } }, {})
    t:ok(state == "none" and why == "Flow doesn't know where it's handed in", "anything else that holds it: that, never \"still reading\"")
    with(ns.whyOff, "cut", { [DONE] = { goal = hand, stage = "zones" } }, function()
        state, why = say({}, {}, {})
        t:ok(state == "you" and why == ns.whyOff.STAGES.zones, "a zone you left out: your choice, no mistake of Flow's: " .. tostring(why))
    end)
    t:ok(QP.Which(2, "mail") == 2 and QP.Which(2, nil) == 2, "only what's in the bank stands for its bank step")
end)

ns:Register("test", "quest things in the bank: Flow Quest Log files the quest where it's handed in, not where the bank is, with why it waits", function(t)
    local N, QR, QH, BF = ns.nav, ns.questReview, ns.questHeld, ns.bankFetch
    local BANK, THERE = 990146, 990147
    local bank = { key = KEY, toHand = true, provider = "questie", points = { { map = BANK, x = 0.5, y = 0.5, cont = 1 } } }
    local hand = { key = DONE, deps = { KEY }, provider = "questie", npcs = { "Test Wizzle" }, points = { { map = THERE, x = 0.5, y = 0.5, cont = 1 } } }
    local quest = { id = QID, title = TITLE, objectives = { { text = FIN .. ": 0/10", type = "item" } } }
    local function fact(plan, goals, blocked, hidden)
        local f
        with(ns.quests, "LogEntries", function() return { quest } end, function() with(QH, "Items", function() return { ITEM } end, function() with(QH, "InBank", function() return 10 end, function()
            with(N, "plan", plan, function() with(N, "Goals", function() return goals end, function() with(N, "blockedGoals", blocked, function() with(N, "hiddenGoals", hidden, function()
                f = QR.Facts()[QID]
            end) end) end) end)
        end) end) end)
        return f or {}
    end
    local f = fact({ { goal = bank, point = bank.points[1] }, { goal = hand, point = hand.points[1] } }, { bank, hand }, {}, {})
    t:ok(f.had == "bank" and f.stand == "route" and f.stepMap == THERE, "both on the route, the bank first: filed where it's handed in: " .. tostring(f.stepMap))
    local _, held = N.HoldForHidden({ hand }, { bank })
    ns.db.nav.hidden[KEY] = true
    f = fact({}, {}, held, { bank })
    ns.db.nav.hidden[KEY] = nil
    t:ok(f.stand == "you" and f.stepMap == THERE and tostring(f.standWhy):find(BF.SKIPPED, 1, true) ~= nil, "the bank step skipped: there too, and it says so: " .. tostring(f.standWhy))
end)
