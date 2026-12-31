-- Self-tests for the quests a hand-in opens, weighed before you have them (Modules/Nav/LookAhead.lua, 26.52.114).
-- "This is the kind of thing where I would expect the route optimizer to figure out that there's going to be 2 quests in that area"
-- Same harness as Modules/Tests.lua. The places are those of the report, in yards from Drum Fel; the rest is made up.

local _, ns = ...
local with = ns.tests.With

local function at(x, y) return { cont = 0, wx = x, wy = y } end
local RAPTORS = { at(-886, -845), at(-688, -806), at(-853, -737), at(-958, -991), at(-788, -821), at(-738, -813) }
local BRUTES = { at(-749, -936), at(-803, -962), at(-788, -902) }
local MAGI = { at(-727, -910), at(-857, -969) }
local DRUM, TORGAN = at(0, 0), at(18, -58)
local CAMP, COVE = at(-439, -938), at(-1451, -1121)

local function step(key, points, more)
    local g = { key = key, text = key, kind = key:find(":done$") and "turnin" or "kill", points = points, details = {} }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function zone(more)
    local out = {
        step("701:1", RAPTORS, { npcs = { "Highland Fleshstalker" }, text = "Kill Highland Fleshstalker for Raptor Heart 0/12" }),
        step("677:done", { DRUM }, { npcs = { "Drum Fel" } }), step("701:done", { TORGAN }, { deps = { "701:1" } }),
    }
    for _, g in ipairs(more or {}) do out[#out + 1] = g end
    return out
end
-- What LA.Judge gives for the next part (its own test is below).
local function boulderfist(more)
    local rec = { id = 678, name = "Call to Arms", counted = true, giver = { DRUM }, ends = { DRUM },
        steps = { { key = "678:1", what = "Boulderfist Brute", spots = BRUTES }, { key = "678:2", what = "Boulderfist Magus", spots = MAGI } } }
    for k, v in pairs(more or {}) do rec[k] = v end
    return rec
end

-- The route's own plan, with everything the module keeps standing on tables of the test's.
local function world(o, fn)
    local LA, N = ns.lookAhead, ns.nav
    with(ns.db.nav, "lookWaits", {}, function()
    with(ns.db.nav, "lookAhead", o.on, function()
    with(LA, "books", { [677] = { o.rec or boulderfist() } }, function()
    with(LA, "old", nil, function() with(LA, "last", {}, function() with(LA, "refused", {}, function() with(LA, "settling", {}, function()
    with(LA, "asked", {}, function() with(LA, "guesses", {}, function()
    with(ns.xpValue, "Objective", function() return "distance" end, function()
    with(N, "Goals", function() return o.goals or {} end, function()
        fn(LA, function(me, goals, opts)
            opts = opts or {}
            opts.main, opts.areaFirst = opts.main ~= false, false
            return ns.planner:Plan(me, goals, opts)
        end)
    end) end) end) end) end) end) end) end) end) end) end)
end
local function keys(plan)
    local out = {}
    for i, s in ipairs(plan or {}) do out[i] = s.goal.key end
    return table.concat(out, " ")
end
local BOTH, APART = "677:done 701:1 701:done", "701:1 701:done 677:done"

ns:Register("test", "look ahead: Drum Fel's next quest is by the raptors, so the hand-in goes first and both are done in one visit", function(t)
    world({ on = false }, function(_, plan)
        t:eq(keys(plan(CAMP, zone())), APART, "without it, as on the day: the raptors, back, and down there again")
    end)
    world({}, function(LA, plan)
        t:eq(keys(plan(CAMP, zone())), BOTH, "from where 677's mobs were finished")
        local r = LA.last[1]
        t:ok(r and r.first < r.now - 100, string.format("it's shorter: %d yd against %d", math.floor(r and r.first or 0), math.floor(r and r.now or 0)))
        t:eq(LA.Waits()["701:1"] and LA.Waits()["701:1"].h, "677:done", "kept")
    end)
    world({}, function(LA, plan)
        t:eq(keys(plan(COVE, zone())), BOTH, "from Faldir's Cove, where both come to about the same")
        local r = LA.last[1]
        t:ok(r and math.abs(r.first - r.now) <= r.margin, "a near tie, inside the margin")
    end)
    -- Its hand-in still waits for mobs of its own beside you: known since both quests were in the log.
    world({}, function(_, plan)
        local goals = zone({ step("677:2", { at(-420, -940) }) })
        goals[2].deps = { "677:2" }
        plan(CAMP, goals)   -- (it's weighed on this one: the step first now stays, so the next plan has the order)
        t:eq(keys(plan(CAMP, goals)), "677:2 " .. BOTH, "677's own mobs, Drum Fel, then both")
    end)
end)

ns:Register("test", "look ahead: the expected quest is in no step, plan, count or saved wait", function(t)
    local goals = zone()
    world({ goals = goals }, function(LA, plan)
        local out = plan(CAMP, goals)
        t:eq(#out, 3, "three steps, as many as there are")
        t:eq(#goals, 3, "and none added to the route's")
        for _, s in ipairs(out) do
            t:ok(not s.goal.key:find("678") and not s.goal.key:find("^%+"), "a step of yours: " .. s.goal.key)
            for _, dep in ipairs(s.goal.deps or {}) do t:ok(not dep:find("678"), "waits for steps of yours: " .. dep) end
        end
        for _, h in ipairs(out.hops or {}) do t:ok(not h.key:find("678"), "no stop of the arrow's") end
        t:eq(goals[1].deps, nil, "the order is taken off again after the plan")
        t:ok(goals[1].softDeps == nil and goals[1].behind == nil, "all of it")
    end)
end)

ns:Register("test", "look ahead: what's far off, not yours to do, or already under your feet changes nothing", function(t)
    local function same(o, me, msg, opts, goals)
        world(o, function(LA, plan) t:eq(keys(plan(me, goals or zone(), opts)), APART, msg); t:eq(next(LA.Waits()), nil, msg .. ": nothing waits") end)
    end
    same({ rec = boulderfist({ steps = { { key = "678:1", what = "x", spots = { at(900, 900) } } } }) }, CAMP, "its next quest is done far from the raptors")
    same({ rec = boulderfist({ counted = false, why = "for another class" }) }, CAMP, "one that wouldn't be on your route")
    same({ rec = boulderfist({ steps = { { key = "678:1", what = "x", spots = BRUTES, spread = true } } }) }, CAMP, "mobs all over the zone are no place to come back to")
    same({}, at(-780, -800), "you stand among the raptors")
    same({}, CAMP, "you put the raptors first", { first = "701:1", picks = { ["701:1"] = true } })
    same({}, COVE, "you're on your way to them and it would save nothing", { keep = "701:1" })
    local urgent = zone()
    urgent[1].urgentYards = 500
    same({}, CAMP, "a step that can't wait", nil, urgent)
    -- The hand-in across the country.
    local LA = ns.lookAhead
    local farOff = zone()
    farOff[2].points = { at(4000, 4000) }
    world({}, function(_, plan)
        plan(CAMP, farOff)
        t:eq(next(LA.Waits()), nil, "a hand-in 2,000 yards off or more: nothing waits for it")
    end)
end)

ns:Register("test", "look ahead: the order holds as you walk, and is let go for a reason", function(t)
    local goals = zone()
    local function walk(LA, plan, spots)
        for i, p in ipairs(spots) do t:eq(keys(plan(p, goals, { keep = "677:done" })), BOTH, "place " .. i) end
        t:ok(LA.Waits()["701:1"] ~= nil, "still waiting")
    end
    world({ goals = goals }, function(LA, plan)
        plan(COVE, goals)
        walk(LA, plan, { at(-1100, -900), at(-800, -760), at(-600, -500), at(-100, -100) })   -- (past the raptors)
        -- A preview of the raptors first isn't held up, and leaves the wait alone.
        t:eq(plan(CAMP, goals, { main = false, first = "701:1" })[1].goal.key, "701:1", "a preview with it first")
        t:ok(LA.Waits()["701:1"] ~= nil, "the route's own order is as it was")
        -- You start on them all the same.
        goals[1].text = "Kill Highland Fleshstalker for Raptor Heart 2/12"
        t:eq(keys(plan(at(-700, -790), goals)), APART, "you're killing them: they no longer wait")
        t:eq(next(LA.Waits()), nil, "let go")
    end)
    goals = zone()
    world({ goals = goals }, function(LA, plan)
        plan(CAMP, goals)
        LA.books[677] = {}
        t:eq(keys(plan(CAMP, goals)), APART, "the quest doesn't count any more: as planned without it")
    end)
    -- Handed in, and the next one is somebody else's to give.
    world({}, function(LA, plan)
        plan(CAMP, zone())
        local after = { zone()[1], step("pickup:678", { at(60, 40) }), step("701:done", { TORGAN }, { deps = { "701:1" } }) }
        t:eq(keys(plan(DRUM, after)), "pickup:678 701:1 701:done", "its pickup is what they wait for then")
        LA.Check({ zone()[1] }, {}, time())
        LA.Check({ zone()[1] }, {}, time() + LA.GONE + 1)
        t:eq(next(LA.Waits()), nil, "and with neither there, they wait a minute at most")
    end)
end)

ns:Register("test", "look ahead: a step you're heading for waits only when that's clearly shorter, and has settled", function(t)
    local LA = ns.lookAhead
    t:ok(LA.Verdict({ now = 4000, first = 4200, margin = 250 }), "close: one visit is worth 200 yards")
    t:ok(not LA.Verdict({ now = 4000, first = 4300, margin = 250 }), "not 300")
    t:ok(LA.Verdict({ now = 4000, first = 4450, margin = 250, waiting = true }), "waiting already: twice that before it changes back")
    local yes, settle = LA.Verdict({ now = 4000, first = 4600, margin = 250, waiting = true })
    t:ok(yes == false and settle, "more: let go, once it has settled")
    yes, settle = LA.Verdict({ now = 4000, first = 3700, margin = 250, heading = true })
    t:ok(not yes and settle, "on your way there: 300 yards aren't enough")
    t:ok(LA.Verdict({ now = 4000, first = 3000, margin = 250, heading = true }), "1,000 are")
    t:ok(not LA.Verdict({ now = 24000, first = 23700, rest = 20000, margin = 250, heading = true }), "by this part of the trip")
    t:eq(LA.Margin(600), 60, "a short trip: a tenth of it")
    t:eq(LA.Margin(9000), LA.MORE, "a long one: no more than that")
    -- In the route: the saving is there at once, the change after LA.SETTLE plans.
    local goals = zone()
    goals[1].points = { at(-700, -100), at(-700, -140) }
    local rec = boulderfist({ steps = { { key = "678:1", what = "x", spots = { at(-690, -120) } } } })
    world({ rec = rec }, function(_, plan)
        with(LA, "STAND", 10, function()
            local n = 0
            repeat n = n + 1; plan(at(0, -40), goals, { keep = "701:1" }) until next(LA.Waits()) or n > 5
            t:eq(n, LA.SETTLE, "from beside the hand-in: the third plan")
        end)
    end)
end)

ns:Register("test", "look ahead: a next quest given by somebody else is a stop on the way to it", function(t)
    local LA = ns.lookAhead
    local wait = { { key = "701:1", pts = RAPTORS, deps = {} } }
    local after = { { key = "701:done", pts = { TORGAN }, deps = { ["701:1"] = true } } }
    local _, first = LA.Trips({ me = CAMP, seq = { { key = "677:done", pt = DRUM } }, h = "677:done", wait = wait, after = after,
        giver = { at(-200, 300) }, new = { { key = "+678:1", pts = BRUTES } }, ends = { DRUM } })
    local out = {}
    for i, s in ipairs(first) do out[i] = s.key end
    local said = table.concat(out, " ")
    t:ok(said:find("^677:done %+giver ") ~= nil, "the hand-in, then the one who gives it: " .. said)
    t:ok(said:find("701:1.*701:done") ~= nil and said:find("%+678:1.*%+ends") ~= nil, "each hand-in after its own")
    t:eq(LA.Trips({ me = CAMP, seq = {}, h = "677:done", wait = wait, after = {}, new = {} }), nil, "no hand-in in the order: no answer")
    t:ok(LA.Shares(BRUTES, RAPTORS) and not LA.Shares(BRUTES, { DRUM }), "one place, two places")
end)

ns:Register("test", "look ahead: raptors done on the way wait too, and don't stop being done on the way", function(t)
    local SP = ns.spread
    -- The raptors all over the area, with other work among them.
    local wide = {}
    for x = -1400, -400, 200 do for y = -1300, -500, 200 do wide[#wide + 1] = at(x, y) end end
    local goals = zone({ step("5:1", { at(-820, -700) }) })
    goals[1].points, goals[1].area = wide, true
    world({ goals = goals }, function(LA, plan)
        with(ns.db.nav, "leadSpread", nil, function()
            LA.Waits()["701:1"] = { h = "677:done", q = 678, have = 0, at = time() }
            local out = plan(CAMP, goals)
            local r = out.along and out.along["701:1"]
            t:ok(r ~= nil, "still done on the way: " .. keys(out))
            local pos = {}
            for i, s in ipairs(out) do pos[s.goal.key] = i end
            t:ok(pos["677:done"] < pos["701:1"] and pos["701:1"] < pos["701:done"], "what's left of them after the hand-in, and before their own hand-in: " .. keys(out))
            t:ok(r and r.ready, "and they count as you go already")
        end)
        SP.Undo()
    end)
end)

-- The quests, by numbers of the test's own: 677 is handed in, 678 is the next in its line, 679 asks for it first.
local function judged(o, fn)
    local LA, Q, N = ns.lookAhead, ns.quests, ns.nav
    local HAND, NEXT, ALSO = 90000677, 90000678, 90000679
    local level = UnitLevel("player") or 1
    local quests = {
        [HAND] = { Id = HAND, name = "Call to Arms", nextQuestInChain = NEXT },
        [NEXT] = { Id = NEXT, name = "Call to Arms 2", preQuestSingle = { HAND }, ObjectiveData = { {} } },
        [ALSO] = { Id = ALSO, name = "Another", preQuestGroup = { HAND, 90000001 }, ObjectiveData = { {} } },
    }
    for k, v in pairs(o.next or {}) do quests[NEXT][k] = v end
    local list = {}
    for id, raw in pairs(quests) do
        list[id] = { id = id, name = raw.name, level = level + (o.above or 0), raw = raw, starter = { id = 1, name = "Drum Fel", spawns = { 1 } } }
    end
    with(Q, "Source", function() return { get = function(id) return list[id] end } end, function()
    with(Q, "QuestieGet", function(_, _, id) return quests[id] end, function()
    with(Q, "QuestieDB", function() return {} end, function()
    with(Q, "NextOf", function(_, raw) return raw and raw.nextQuestInChain end, function()
    with(Q, "SpawnPoints", function() return { DRUM } end, function()
    with(Q, "QuestGoals", function(_, q, goals)
        goals[1] = step(q.id .. ":1", BRUTES, { npcs = { "Boulderfist Brute" }, blockedBy = o.blocked })
        goals[2] = step(q.id .. ":done", { DRUM })
    end, function()
    with(ns.questPurpose, "Follows", function() return { NEXT, ALSO } end, function()
    with(N, "Includes", function(_, kind) return kind == "newQuests" and o.new ~= false end, function()
    with(ns.flowPlan, "Wants", function() return false end, function()
    with(ns.routeMode, "Ask", function() return nil end, function()
    with(ns.focus, "Active", function() return false end, function()
    with(ns.dungeons, "RunOnly", function() return false end, function()
    with(ns.db.nav, "hidden", o.hidden or {}, function()
        fn(LA.Open(HAND, step(HAND .. ":done", { DRUM })), Q, HAND, NEXT, ALSO)
    end) end) end) end) end) end) end) end) end) end) end) end) end)
end

ns:Register("test", "look ahead: what a hand-in opens is judged as any quest is, as if it were handed in", function(t)
    if ns.profFocus and ns.profFocus.On() then return end
    judged({}, function(list, Q, hand, nextId, also)
        t:eq(#list, 2, "the next in its line, and one that asks for it first, each once")
        local r = list[1]
        t:ok(r.id == nextId and r.counted, "the next one counts: " .. tostring(r.why))
        t:ok(r.steps and r.steps[1].what == "Boulderfist Brute" and #r.steps[1].spots == #BRUTES and #r.ends == 1, "with its places and who takes it")
        t:ok(list[2].id == also and not list[2].counted and tostring(list[2].why):find("^after "), "one that needs another quest too doesn't: " .. tostring(list[2].why))
        t:ok(not Q:CompletedIds()[hand], "and nothing is done that isn't")
    end)
    local function not_(o, words, msg)
        judged(o, function(list) t:ok(not list[1].counted and tostring(list[1].why):find(words, 1, true) ~= nil, msg .. ": " .. tostring(list[1].why)) end)
    end
    not_({ next = { requiredLevel = 99 } }, "from level 99", "above what the game asks")
    not_({ above = 30 }, "above your level", "too hard for you")
    not_({ new = false }, "", "new quests aren't ticked")
    not_({ blocked = "an elite" }, "an elite", "a step you couldn't do")
    not_({ hidden = { ["pickup:90000678"] = true } }, "you skipped it", "one you skipped")
    not_({ hidden = { ["90000678:1"] = true } }, "you skipped it", "one whose step you skipped")
    not_({ next = { exclusiveTo = { 90000677 } } }, "instead", "one the hand-in closes")
end)

ns:Register("test", "look ahead: a wrong guess is noted and holds nothing", function(t)
    local goals = zone()
    world({ goals = goals }, function(LA, plan)
        plan(CAMP, goals)
        with(ns.quests, "QuestieGet", function() return { name = "Call to Arms" } end, function()
        with(ns.quests, "InLog", function() return false end, function()
            LA.HandedIn(677)
            with(ns.quests, "Offered", function() return true end, LA.Judged)
            t:eq(#LA.guesses, 0, "not taken yet: nothing is said")
            with(ns.quests, "Offered", function() return false end, LA.Judged)
            t:ok(LA.guesses[1] and LA.guesses[1].right == false, "the giver's list doesn't have it: a wrong guess")
            t:eq(next(LA.Waits()), nil, "the raptors wait for nothing")
            t:eq(keys(plan(CAMP, zone())), APART, "and aren't put off again")
            LA.HandedIn(677)
            LA.Accepted(678)
            t:ok(LA.guesses[1].right == true, "taken: right")
        end) end)
        t:ok(table.concat(LA.Lines(), "\n"):find("guess: Call to Arms opens Call to Arms: wrong", 1, true) ~= nil, "the diagnostics say so")
    end)
end)

ns:Register("test", "look ahead: both cards say why, and the setting turns it off", function(t)
    local goals = zone()
    world({ goals = goals }, function(LA, plan)
        plan(CAMP, goals)
        local a, b = LA.Notes(goals[2]), LA.Notes(goals[1])
        t:eq(a and a[1], "Opens Call to Arms: Boulderfist Brute and Boulderfist Magus, in the same place as Highland Fleshstalker.", "the hand-in's")
        t:eq(b and b[1], "Waits for Drum Fel: the next quest there (Call to Arms) is done in the same place, so one visit does both.", "the raptors'")
        t:eq(LA.Notes(goals[3]), nil, "nothing on another step")
        local said = table.concat(LA.Lines(), "\n")
        t:ok(said:find("677:done opens Call to Arms [678]: counted", 1, true) and said:find("yd with the hand-in first", 1, true), "the diagnostics: what, and both trips: " .. said)
        LA.Undo()
    end)
    local item
    for _, c in ipairs(ns.settings.extraChecks or {}) do if c.label == "Look ahead to the quests a hand-in opens" then item = c end end
    t:ok(item ~= nil, "it's in Flow Settings")
    if item then
        with(ns.db.nav, "lookAhead", nil, function()
        with(ns.db.nav, "lookWaits", { x = { h = "y" } }, function()
        with(ns.nav, "RequestCollect", function() end, function()
            t:ok(item.get(), "on as it comes")
            t:runs("a click turns it off", item.set, false)
            t:ok(not item.get() and next(ns.lookAhead.Waits()) == nil, "off, and nothing waits")
            t:runs("and on", item.set, true)
            t:ok(item.get(), "on again")
        end) end) end)
    end
end)
