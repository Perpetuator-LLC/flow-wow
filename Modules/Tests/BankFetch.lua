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
    local asked
    i, bank = place(plan, bankStep(-900, 9150), { kept = true, stays = function(best, cost) asked = string.format("%d %d", best, cost) return true end })
    t:ok(i == 1 and bank == -900 and asked == "300 1800", "and how much better is for the rule every first step has: " .. tostring(asked))
    i, bank = place(plan, bankStep(-250, -100), { kept = at(-250) })
    t:ok(i == 1 and bank == -250, "kept at the bank you were sent to, not one a little nearer")
    local many = bankStep(-900, 8700, 8800, 8900, 9100, 9200, 9300)
    i, bank = place(plan, many, { kept = at(-900), stays = function() return true end })
    t:ok(i == 1 and bank == -900, "however many banks there are where its things are needed")
    i, bank = place({ step("fly:A>B", -50, { before = KEY, points = { at(-50) } }), step("a", 1000), step(DONE, 9000, HAND) }, bankStep(-60, 9100))
    t:ok(i == 2 and bank == -60, "a flight that takes you to the bank: the bank right after it")
end)

-- (26.53.291) On 1 Jan, 15:17, a flight to the bank in Booty Bay was first; nine seconds and a /reload later another step was, "another bank
-- on the way is nearer". It was the same bank, 400 yards its margin, and that it had been sent to was forgotten.
ns:Register("test", "quest things in the bank: the step and its bank are the same after a /reload, with the bank's data late", function(t)
    local BF, P, LP = ns.bankFetch, ns.planner, ns.loginPromise
    local bank, rest = bankStep(-1500, 3100), {}
    for _, e in ipairs({ step("a", 500), step("b", 3000), step(DONE, 20000, HAND) }) do rest[#rest + 1] = e.goal end
    local function all() local out = { bank } for _, g in ipairs(rest) do out[#out + 1] = g end return out end
    local function plan(goals, opts)
        opts.areaFirst, opts.main = false, true
        return P:Plan(at(0), goals, opts)
    end
    local function first(p) return p and p[1] and p[1].goal.key .. " " .. p[1].point.wx or "nothing" end
    with(P, "keepWhy", nil, function() with(P, "steady", nil, function()
        t:eq(first(plan(all(), {})), "a 500", "nothing sent you there yet: it's for later")
        BF.sent = { [KEY] = at(-1500) }
        t:eq(first(plan(all(), { keep = KEY, keepCostly = "a flight" })), KEY .. " -1500", "you were on your way to it: it stays, 3000 yards though it costs")
        t:ok(P.keepWhy.code == "weighed" and P.steady.kept and P.steady.costly == "a flight", "by the rule of every first step")
        -- The /reload: what's kept is what was saved, and the bank isn't read yet.
        local nav = {}
        BF.Save(nav)
        BF.sent, BF.on = {}, {}
        BF.Load(nav)
        plan(rest, {})
        t:ok(BF.sent[KEY] and BF.sent[KEY].wx == -1500, "its step isn't there yet: where you were sent isn't forgotten")
        local key = LP.KeepKey({ key = "fly:A>B", leads = KEY }, { [KEY] = bank }, 9)
        t:eq(first(plan(all(), { keep = key, keepCostly = "a flight" })), KEY .. " -1500", "the step and the bank you had")
        -- Later on, one that's really gone is let go.
        BF.loadedAt = GetTime() - LP.WAIT - 1
        plan(rest, {})
        t:eq(next(BF.sent), nil, "the things are out: nothing to remember")
        -- Clearly worse: it goes, once what takes its place has settled, and it says by how much.
        bank = bankStep(-4000, 3100)
        BF.sent = { [KEY] = at(-4000) }
        local asked, may = nil, false
        local function challenger(k) asked = k; return may, 1 end
        t:eq(first(plan(all(), { keep = KEY, challenger = challenger })), KEY .. " -4000", "8000 yards for nothing: it stays while the other settles")
        t:ok(asked == "a" and P.steady.settling == 1, "the other was asked about: " .. tostring(asked))
        may = true
        t:eq(first(plan(all(), { keep = KEY, challenger = challenger })), "a 500", "then it goes")
        t:ok(tostring(LP.Because(KEY, "a", nil, P.keepWhy, P.steady, P.SteadyWords)):find("saves 8000 yd", 1, true) ~= nil, "and the yards are said: "
            .. tostring(LP.Because(KEY, "a", nil, P.keepWhy, P.steady, P.SteadyWords)))
        bank = bankStep(-100, 3100)
        plan({ bank, rest[1], rest[2] }, { keep = KEY, challenger = challenger })
        t:ok(P.keepWhy.text == "nothing on the route needs its things now" and asked == nil, "no hand-in on the route: said so, never \"another bank\": " .. tostring(P.keepWhy.text))
    end) end)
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

-------------------------------------------------------------------------------
-- 26.53.217: what needs them never leads before a step that takes them out. "Hand in A Quick Grocery Run", its haunch in the
-- bank of another zone, led the route with no step for the bank at all.
-------------------------------------------------------------------------------
ns:Register("test", "quest things in the bank: a bank step from across the sea doesn't make its quest one that waits over there", function(t)
    local QG = ns.questBags
    -- Just landed in the Eastern Kingdoms: the route's bank step still has Kalimdor's bankers.
    local stale = { { key = KEY, conts = { [1] = true }, placed = true, bank = true }, { key = DONE, deps = { KEY }, conts = { [0] = true }, placed = true } }
    t:eq(QG.Away(stale, 0), false, "a bank isn't where a quest goes on")
    t:ok(QG.Away({ { key = QID .. ":1", conts = { [1] = true } }, { key = DONE, deps = { QID .. ":1" }, conts = { [0] = true } } }, 0), "an objective over there is")
    t:ok(not QG.StillAway({ stale[2] }, 0) and QG.StillAway({ stale[2] }, 1), "the hand-in says which side needs the thing")
    t:ok(QG.StillAway({ { key = DONE, conts = {} } }, 0) and QG.StillAway({ stale[2] }, nil), "no place, or yours not known: as it was")
end)

ns:Register("test", "quest things in the bank: a thing marked for the wrong side of the sea comes out at a bank here, and the hand-in waits for it", function(t)
    local Q, N = ns.quests, ns.nav
    local db = {
        GetQuest = function(id) return id == QID and { name = TITLE, level = 35, Finisher = { NPC = { TAKER } }, ObjectiveData = { { Type = "item", Id = ITEM } } } or nil end,
        GetNPC = function(id) return id == TAKER and { name = "Test Skonk" } or nil end,
        GetItem = function(id) return id == ITEM and { name = FIN } or nil end,
    }
    local q = { id = QID, title = TITLE, complete = false, objectives = { { text = FIN .. ": 0/1", have = 0, need = 1, finished = false } } }
    local parked = { [ITEM] = { quest = QID, title = TITLE, cont = 1 } }
    local function build(cont)
        local goals, by = {}, {}
        with(ns.db, "bank", { items = { [ITEM] = 1 } }, function() with(ns.db.banker, "parked", parked, function()
            with(ns.skillPlan, "BankerPoints", function() return { BANKER }, { "Test Banker" } end, function() with(ns.questBags, "MapName", function() return "Test Highlands" end, function()
                with(N, "PlayerPos", function() return { cont = cont } end, function() with(N, "ToWorld", function() return 0, 10, 10 end, function()
                    with(ns.learnedSpots, "Points", function() return { { map = 990145, x = 0.78, y = 0.77 } } end, function() Q.QuestGoals(db, q, goals, { level = 43 }) end)
                end) end)
            end) end)
        end) end)
        for _, g in ipairs(goals) do by[g.key] = g end
        return by
    end
    parked[ITEM].cont = 0
    local by = build(1)
    t:ok(by[KEY] == nil and by[DONE] and by[DONE].parkedFor == 1 and #by[DONE].deps == 0, "handed in across the sea: no bank step here, and the hand-in stays planned, so the crossing comes")
    t:ok(parked[ITEM] ~= nil, "and the mark stays")
    parked[ITEM].cont = 1
    by = build(0)
    t:ok(by[KEY] ~= nil and by[KEY].fetch[ITEM] == 1, "handed in on this side, whatever the mark says: a step takes it out")
    t:ok(waits(by[DONE], KEY) and by[DONE].parkedFor == nil, "and the hand-in waits for that step")
    t:eq(parked[ITEM], nil, "the wrong mark is gone")
end)

local function keysOf(plan) local out = {} for i, e in ipairs(plan or {}) do out[i] = e.goal.key end return table.concat(out, " ") end
-- A plan of these steps with the route's own rules for the bank; main: what it remembers is kept.
local function planOf(list, o)
    local goals = {}
    for i, e in ipairs(list) do goals[i] = e.goal or e end
    o = o or {}
    o.areaFirst = false
    return ns.planner:Plan(o.me or at(0), goals, o)
end

ns:Register("test", "quest things in the bank: no bank on the way: the hand-in waits, says so, and never leads", function(t)
    local BF, P = ns.bankFetch, ns.planner
    local hand = step(DONE, 1160, HAND)
    -- (Nothing you can do in its zone, for "finish each zone": FinishZone.lua.)
    local zone = { zoneOf = function() return 990145 end }
    local one = { { key = DONE, provider = "questie", points = { { map = 990145, x = 0.5, y = 0.5 } } } }
    t:eq(ns.finishZone.Tally(one, nil, nil, zone)[990145].n, 1, "a hand-in to do there")
    with(BF, "waiting", { [DONE] = true }, function() t:eq(ns.finishZone.Tally(one, nil, nil, zone)[990145], nil, "not while it waits for a bank") end)
    with(ns.questBags, "MapName", function() return "Test City" end, function()
        local plan = planOf({ bankStep(-9000), hand, step("a", 2500) }, { main = true })
        t:eq(keysOf(plan), "a", "the rest of the route")
        t:eq(ns.whyOff.Words(plan.left[DONE], {}), "its item is in your bank: Test City is the nearest", "the hand-in says why")
        t:ok(tostring(ns.whyOff.Words(plan.left[KEY], {})):find("no bank is on your way: Test City", 1, true) ~= nil, "the bank step too")
        t:ok(BF.waiting[DONE] and not BF.on[KEY], "noted for the zone being finished")
        t:eq(ns.whyOff.Words({ code = "bank", wait = true, n = 2 }, {}), "its items are in your bank", "two things, no bank known")
        -- First until now, or put first by a rule of Flow's (beside you, urgent, arrived at): the same.
        plan = planOf({ bankStep(-9000), hand, step("a", 2500) }, { keep = DONE })
        t:eq(keysOf(plan), "a", "it led until now: no more")
        t:ok(P.keepWhy and P.keepWhy.key == DONE and P.keepWhy.text:find("its item is in your bank", 1, true) ~= nil, "and the record says why")
        plan = planOf({ bankStep(-9000), step(DONE, 20, HAND), step("a", 2500) }, { first = DONE })
        t:eq(keysOf(plan), "a", "beside you: it waits all the same")
        t:eq(P.firstRefused and P.firstRefused.key, DONE, "the record says it was refused")
        -- What waits for the hand-in waits with it; an objective that needs the thing does as well.
        plan = planOf({ bankStep(-9000), hand, step("next", 1200, { deps = { DONE } }), step(QID .. ":1", 900, HAND), step("a", 2500) })
        t:eq(keysOf(plan), "a", "nothing that hangs on it goes")
        t:eq(plan.left["next"].key, DONE, "with what it waits for")
    end)
end)

ns:Register("test", "quest things in the bank: with a bank near the way, one you were sent to, your own pick, or nothing else to do, the bank comes first", function(t)
    local BF = ns.bankFetch
    local hand = step(DONE, 1160, HAND)
    t:eq(keysOf(planOf({ bankStep(600), hand, step("a", 2500) })), KEY .. " " .. DONE .. " a", "a bank on the way")
    t:eq(keysOf(planOf({ bankStep(-9000), hand, step("a", 2500) }, { picks = { [DONE] = true }, first = DONE })):match(KEY .. ".*" .. DONE) ~= nil, true, "you picked the hand-in: the bank, then it")
    t:eq(keysOf(planOf({ bankStep(-9000), hand })), KEY .. " " .. DONE, "nothing else to do on this side: worth the way")
    t:eq(keysOf(planOf({ bankStep(-9000), hand, step("rider", 50, { optional = true }) })):match("^.*" .. KEY .. ".* " .. DONE) ~= nil, true, "something on the way isn't something else to do")
    -- Sent there once: a new quest doesn't turn you round.
    planOf({ bankStep(-5000), hand }, { main = true })
    t:ok(BF.sent[KEY], "it led: you were sent there")
    local plan = planOf({ bankStep(-5000), hand, step("new", 2500) }, { main = true, me = at(-2000), keep = KEY })
    t:eq(plan[1].goal.key, KEY, "halfway there, and something else comes up: still the bank")
    t:eq(keysOf(plan):match(KEY .. ".*" .. DONE) ~= nil, true, "before the hand-in")
    -- A bank the route passes on its way to something else: the step comes there, and the hand-in once it's done.
    BF.sent = {}
    plan = planOf({ bankStep(9000), hand, step("a", 2500), step("b", 9100) })
    t:eq(keysOf(plan), "a " .. KEY .. " b", "the route goes near one later: there")
    t:ok(ns.whyOff.Words(plan.left[DONE], {}):find("once you've taken it out", 1, true) ~= nil, "and the hand-in says so")
    -- Across the sea: as it was, so that the crossing comes.
    local there = step(DONE, 100, { deps = { KEY } })
    there.goal.points[1].cont = 0
    t:eq(BF.Hold({ bankStep(-9000) }, { there.goal, step("a", 50).goal }, at(0), { far = far }), nil, "handed in across the sea: not held for a bank here")
end)

ns:Register("test", "quest things in the bank: a cut that keeps the hand-in keeps the bank step, in every mode", function(t)
    local BF = ns.bankFetch
    local bank, hand, other = bankStep(-9000), step(DONE, 1160, HAND).goal, step("a", 50).goal
    local out = BF.Bring({ hand, other }, { bank, hand, other })
    t:ok(#out == 3 and out[3] == bank, "brought back")
    local list = { other }
    t:ok(BF.Bring(list, { bank, hand, other }) == list, "not for a hand-in that was cut too")
    list = { bank, hand }
    t:ok(BF.Bring(list, { bank, hand, other }) == list, "nothing missing: the list as it was")
    t:ok(BF.Ready(hand, { [KEY] = bank }) and not BF.Ready({ deps = { KEY, "1:1" } }, { [KEY] = bank }) and not BF.Ready(other, {}), "ready but for the bank")
end)

ns:Register("test", "quest things in the bank: Flow Quest Log says once that its item is in the bank, and which is the nearest", function(t)
    local N, QR = ns.nav, ns.questReview
    local state, why
    with(N, "plan", { left = { [DONE] = { code = "bank", wait = true, n = 1, at = "Undercity" } } }, function()
        with(N, "blockedGoals", {}, function() state, why = ns.handIns.Now(QID, {}, 0, 0, "bank") end)
    end)
    t:ok(state == "wait" and why == "its item is in your bank: Undercity is the nearest", tostring(why))
    local row = { id = QID, title = TITLE, inLog = true, had = "bank", handTo = "Test Skonk", level = 35, stand = state, standWhy = why }
    t:eq(select(2, tostring(ns.questGroups.Reason(row)):gsub("in your bank", "")), 1, "the row: " .. tostring(ns.questGroups.Reason(row)))
    local _, verdict = QR.Verdict({ id = QID, had = "bank", level = 35, myLevel = 43, stand = state, standWhy = why })
    t:eq(select(2, tostring(verdict):gsub("in your bank", "")), 1, "its reason: " .. tostring(verdict))
end)
