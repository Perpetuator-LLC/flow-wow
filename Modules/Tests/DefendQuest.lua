-- Self-tests for a quest where you keep someone alive through waves of attackers (26.53.232): what its step and its page say
-- and where the arrow goes (Quests/DefendQuest.lua), what's kept of a try and why it failed (Quests/StartedLog.lua), and that
-- the buttons come up though none of the attackers is on you. Same harness as Modules/Tests.lua; the quests are made up.
local _, ns = ...
local with = ns.tests.With

local GUN, BARE, CAMP, PLAIN = 900711, 900712, 900713, 900714   -- with a thing to use, without, a place, an ordinary quest
local CAPTAIN, MATE = 900721, 900722
local AT_GUN, AT_MAN, MAP = { { 33, 80 } }, { { 32, 81 } }, 987804

local function quest(name, words, more)
    local r = { name = name, level = 30, Starts = { NPC = { CAPTAIN } }, Finisher = { NPC = { MATE } }, objectivesText = { words },
        triggerEnd = { name, { [45] = AT_MAN } }, ObjectiveData = { { Type = "event", Text = name, Coordinates = { [45] = AT_MAN } } } }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end
local GUNS = { extraObjectives = { { { [45] = AT_GUN }, 4, "Use the test gun", 0, { { "object", 900731 } } } } }
local RECORDS = {
    [GUN] = quest("Defend Captain Testa", "Protect Captain Testa from the boarders, then speak with Mate Testo.", GUNS),
    [BARE] = quest("Defend Captain Testa", "Protect Captain Testa while he sleeps."),
    [CAMP] = quest("The Camp", "Defend the Test Camp against the raiders."),
    [PLAIN] = { name = "Plain", objectivesText = { "Bring 5 Test Hides to Captain Testa." } },
}
local NPCS = { [CAPTAIN] = { name = "Captain Testa", spawns = { [45] = AT_MAN } }, [MATE] = { name = "Mate Testo", spawns = { [45] = { { 34, 79 } } } } }
local function data(kind, id) return kind == "GetQuest" and RECORDS[id] or kind == "GetNPC" and NPCS[id] or nil end
-- The data's instruction, as HowTo.lua reads it.
local PART = { at = 1, desc = "Use the test gun", icon = 4, index = 0, kind = "object", names = { "Test Gun" }, ids = { 900731 }, spawns = { { [45] = AT_GUN } }, spots = 1 }

-- The made-up data in the place of the real, on a map that's a yard a hundredth (so a spot's numbers are yards apart); you at (33, 90).
local function stand(fn)
    local H, Q, N = ns.howTo, ns.quests, ns.nav
    local function read(raw)
        if raw ~= RECORDS[GUN] then return {} end
        local p = {}
        for k, v in pairs(PART) do p[k] = v end
        return { p }
    end
    local function spots(tables)
        local out = {}
        for _, t in ipairs(tables) do for _, list in pairs(t) do for _, c in ipairs(list) do out[#out + 1] = { map = MAP, x = c[1] / 100, y = c[2] / 100 } end end end
        return out
    end
    with(H, "Read", read, function()
        with(Q, "QuestieGet", function(_, kind, id) return data(kind, id) end, function()
            with(Q, "SpreadPoints", spots, function()
                with(N, "ToWorld", function(_, map, x, y) if map == MAP then return 0, x * 100, y * 100 end end, function()
                    with(N, "PlayerPos", function() return { map = MAP, x = 0.33, y = 0.9, cont = 0, wx = 33, wy = 90 } end, fn)
                end)
            end)
        end)
    end)
end
local function facts(fn) with(ns.db.facts, "started", {}, fn) end
-- The steps Goals.lua makes of it. -> { [key] = step }, what went wrong
local function made(id, log)
    local goals, wrong = {}, {}
    local q = { id = id, title = RECORDS[id].name, complete = false, objectives = { { text = "Defend Captain Testa", type = "event", finished = false } } }
    for k, v in pairs(log or {}) do q[k] = v end
    ns.quests.QuestGoals({ GetQuest = function(n) return RECORDS[n] end, GetNPC = function(n) return NPCS[n] end }, q, goals,
        { level = 30, grouped = false, unplaced = wrong, waypoint = function() end })
    local out = {}
    for _, g in ipairs(goals) do out[g.key] = g end
    return out, wrong[1] and wrong[1].why
end
local function work(goals, id) return goals[id .. ":1"] or goals[id .. ":wp"] end
local function has(list, what)
    for _, l in ipairs(list or {}) do if l:find(what, 1, true) then return true end end
    return false
end
-- A try of GUN's, begun at 0 on a clock of its own. foe(n, more): one of the attackers
local function begin(id)
    return ns.startedLog.Begin(id or GUN, { title = "Defend Captain Testa", who = "Captain Testa", things = { "Test Gun" }, at = time(), now = GetTime() })
end
local function foe(more)
    local f = { name = "Test Boarder", level = 41 }
    for k, v in pairs(more or {}) do f[k] = v end
    return f
end
-- The player's first try, as it was seen: three at 34 s on the deckhands, four at 75 to 80 s on him, dead at 102.
local function firstTry(live)
    local SL = ns.startedLog
    local foes = {}
    for i = 1, 3 do foes["a" .. i] = foe({ near = true }) end
    SL.Step(live, { foes = foes }, 34)
    for i = 1, 2 do foes["b" .. i] = foe({ near = true }) end
    SL.Step(live, { foes = foes }, 75)
    for i = 3, 4 do foes["b" .. i] = foe({ on = true }) end
    SL.Step(live, { foes = foes, hp = 0.62 }, 80)
    return foes
end

ns:Register("test", "defend quest: whom you protect is read from the quest's words", function(t)
    local DQ = ns.defendQuest
    local function whom(text, people) local n, known = DQ.Whom({ text }, people); return tostring(n) .. (known and "!" or "") end
    t:eq(whom("Protect Captain Testa from the boarders, then speak with Mate Testo.", { "Mate Testo", "Captain Testa" }), "Captain Testa!", "the one the sentence names")
    t:eq(whom("Defend Tess O'Test 0/1", { "Tess O'Test" }), "Tess O'Test!", "the quest log's line")
    t:eq(whom("Speak with him. Protect him while he works.", { "Captain Testa" }), "Captain Testa!", "him: who gives it")
    t:eq(whom("Protect him while he works.", { "A", "B" }), "nil", "him, of two: not guessed")
    t:eq(whom("Defend the Test Camp against the raiders.", { "Captain Testa" }), "the Test Camp", "a place")
    t:eq(whom("Speak with the Defender. Bring Protective Hides.", { "Captain Testa" }), "nil", "an ordinary quest")
end)

ns:Register("test", "defend quest: the step says whom to keep alive, what to use, and what to kill; each row fits", function(t)
    local DQ = ns.defendQuest
    local a = { who = "Captain Testa", person = true, lead = "Use the test gun" }
    t:eq(DQ.Row(a), "Keep Captain Testa alive: use the test gun as the attackers come, and kill any that get through", "with a thing to use")
    t:eq(DQ.Row({ who = "Captain Testa", person = true }), "Keep Captain Testa alive: kill the attackers as they come", "without one")
    t:eq(DQ.Row(a, true), "Keep Captain Testa alive: kill what's attacking now", "attackers on them")
    t:eq(DQ.Row({ who = "the Test Camp" }), "Protect the Test Camp: kill the attackers as they come", "a place")
    a.who = "Commander Testina of the Long Name"
    t:ok(#DQ.Row(a) <= DQ.ROW_MAX and DQ.Row(a):find("test gun", 1, true), "a long name: shorter words, the gun still in them: " .. DQ.Row(a))
    stand(function() facts(function()
        local goals, wrong = made(GUN)
        local g = work(goals, GUN)
        t:eq(wrong, nil, "nothing went wrong")
        t:ok(g and g.text:find("^Keep Captain Testa alive: use the test gun"), "its step: " .. tostring(g and g.text))
        t:ok(g and g.guard == GUN and has(g.details, "It starts the moment you accept it."), "and that it starts at once")
        t:ok(g and has(g.details, "doesn't know yet how soon"), "how soon the gun works again isn't known, and it says so")
        g = work(made(BARE), BARE)
        t:eq(g and g.text, "Keep Captain Testa alive: kill the attackers as they come", "nothing to use")
        t:ok(not work(made(CAMP), CAMP).text:find("alive", 1, true), "a camp isn't kept alive")
        t:eq(ns.defendQuest.About(PLAIN), nil, "an ordinary quest: not one of these")
    end) end)
end)

ns:Register("test", "defend quest: the arrow is at the thing, then at the one you protect while they're attacked, then back", function(t)
    stand(function() facts(function()
        local DQ, asked, painted = ns.defendQuest, {}, 0
        local function at() local p = work(made(GUN), GUN).points[1]; return string.format("%d,%d", p.x * 100 + 0.5, p.y * 100 + 0.5) end
        t:eq(at(), "33,80", "before it starts: the gun")
        local live = begin()
        with(ns.nav, "GotIt", function(why) asked[#asked + 1] = why end, function()
            with(ns.routeTracker, "Refresh", function() painted = painted + 1 end, function()
                DQ.Changed(GUN)
                t:eq(#asked, 0, "nobody there: nothing is asked for")
                firstTry(live)
                DQ.Changed(GUN)
                DQ.Changed(GUN)
                t:eq(#asked, 1, "attacked: the steps are gathered again, once")
                t:eq(at(), "32,81", "and the arrow is at them")
                t:ok(work(made(GUN), GUN).text:find("kill what's attacking now", 1, true), "which the step says too")
                t:eq(painted, 1, "the row is drawn again when its words change, not each time")
                ns.startedLog.Step(live, { foes = {} }, 80 + DQ.LATCH - 1)
                DQ.Changed(GUN)
                t:eq(#asked, 1, "a few seconds without: it stays")
                ns.startedLog.Step(live, { foes = {} }, 80 + DQ.LATCH + 1)
                DQ.Changed(GUN)
                t:eq(#asked .. " " .. at(), "2 33,80", "then back to the gun")
                live.t0 = GetTime() - 91
                ns.startedLog.Use(live, 91, { yd = 40 })
                t:eq(at(), "33,80", "a click from far off did nothing")
                ns.startedLog.Use(live, 94, { yd = 3 })
                DQ.Changed(GUN)
                t:eq(#asked .. " " .. at(), "3 32,81", "used: to the one you protect")
                t:eq(work(made(GUN), GUN).text, "Keep Captain Testa alive: kill the attackers as they come", "and no word of using it")
                ns.db.facts.started[GUN] = { n = {}, gaps = {}, again = 10 }
                live.t0 = GetTime() - 105
                t:eq(at(), "33,80", "known to work again after 10 s: back to it then")
            end)
        end)
    end) end)
end)

ns:Register("test", "defend quest: its row has their health and the wave, and nothing when neither is known", function(t)
    local DQ, N = ns.defendQuest, ns.nav
    local goal = { key = GUN .. ":1", text = "Keep Captain Testa alive", points = {}, guard = GUN }
    t:eq(DQ.Tail(goal), nil, "not started")
    local live = begin()
    ns.startedLog.Step(live, { foes = { a = foe({ on = true }) } }, 30)
    t:eq(DQ.Tail(goal), nil, "the first wave, their health hidden by the game: nothing")
    live = begin()
    firstTry(live)
    t:eq(DQ.Tail(goal), "60% health, second wave", "both")
    t:ok(N:FormatStop(1, goal):find("(60% health, second wave)", 1, true), "on its row: " .. N:FormatStop(1, goal))
    t:eq(DQ.Tail({ key = PLAIN .. ":1" }), nil, "not on another quest's")
end)

ns:Register("test", "defend quest: its page says what will be asked, how far the thing is, and the waves seen before", function(t)
    stand(function() facts(function()
        local SN, SL = ns.startsNow, ns.startedLog
        SN.page = { id = GUN, title = "Defend Captain Testa", kind = "event" }
        local line = SN.PageLine()
        t:ok(line:find("Accept it when", 1, true), "what it said before: " .. line)
        t:ok(line:find("You keep Captain Testa alive: use the test gun, 10 yd north from here. Go straight there once you accept.", 1, true), "and what's asked: " .. line)
        t:ok(not line:find("Seen before", 1, true), "nothing seen yet")
        SL.Learn(ns.db.facts.started, GUN, { uses = {}, waves = { { t = 34, n = 3, lo = 41, hi = 41 }, { t = 75, n = 4, lo = 41, hi = 41 } } })
        t:ok(SN.PageLine():find("Seen before: two waves, 3 then 4, level 41, the first after 34 seconds.", 1, true), "then the waves: " .. SN.PageLine())
        SN.page = { id = BARE, kind = "event" }
        t:ok(SN.PageLine():find("You keep Captain Testa alive: kill the attackers as they come.", 1, true), "nothing to use")
        SN.page = { id = PLAIN, kind = "event" }
        t:ok(not SN.PageLine():find("You ", 1, true), "a quest whose words don't tell: as before")
    end) end)
end)

ns:Register("test", "defend quest: the attackers are counted in waves, and only those that came for the others", function(t)
    local SL = ns.startedLog
    local live = begin()
    SL.Step(live, { foes = { x = foe({ name = "Test Crab", you = true }), y = foe({ name = "Test Crab", ally = true }) } }, 5)
    t:eq(#live.run.waves, 0, "a mob you ran past, on you, and one on another player: not of them")
    local foes = firstTry(live)
    local w = live.run.waves
    t:eq(#w, 2, "two waves")
    t:eq(w[1].n .. " " .. w[1].t .. " " .. w[2].n .. " " .. w[2].t, "3 34 4 75", "3 at 34 s, 4 at 75 s, those a few seconds apart together")
    t:eq(live.on .. " " .. live.free, "2 7", "two on him, seven fighting your side")
    foes.a1.dead = true
    foes.c1 = foe({ you = true })
    SL.Step(live, { foes = foes }, 84)
    SL.Step(live, { foes = foes }, 85)
    t:eq(live.run.dead .. " of " .. live.run.seen, "1 of 8", "one died, counted once; one more of their kind is on you")
    SL.Step(live, { foes = {}, dead = true }, 102)
    SL.Step(live, { foes = {}, dead = true }, 103)
    t:eq(live.run.lost, 102, "when he died")
    -- The second try, 1 January: the first wave went for another player, and one shot felled all three.
    live = begin()
    local first = { a = foe({ ally = true }), b = foe({ ally = true }), c = foe({ you = true }) }
    SL.Step(live, { foes = first }, 20)
    t:eq(#live.run.waves, 0, "on players only: not known yet to be of them")
    SL.Use(live, 22, { yd = 3 })
    for _, guid in ipairs({ "a", "b", "c", "c", "zz" }) do SL.Died(live, guid, 22.5) end
    SL.Step(live, { foes = { d = foe({ on = true }) } }, 77)
    w = live.run.waves
    t:ok(#w == 2 and w[1].n == 3 and w[1].t == 20 and w[2].n == 1, "known by the next wave: the first one counts from when it came")
    t:ok(live.run.uses[1].dead == 3 and live.run.dead == 3, "and three died of the one use")
end)

-- Both tries of 1 January as the game's combat log has them: seconds since it was accepted. Each look sees who lives and has come.
local function replay(live, comes, falls, last)
    local SL = ns.startedLog
    for s = 1, last do
        local foes = {}
        for id, c in pairs(comes) do if c[1] <= s and not (falls[id] and falls[id] <= s) then foes[id] = foe({ near = not c[2], ally = c[2] }) end end
        for id, d in pairs(falls) do if d > s - 1 and d <= s then SL.Fell(id, d) end end
        SL.Step(live, { foes = foes }, s)
    end
end
ns:Register("test", "defend quest: both tries of 1 January are recorded as they went, and a kill with nobody named as its source", function(t)
    facts(function()
        local SL = ns.startedLog
        local live = begin()
        replay(live, { a = { 34.1 }, b = { 35.3 }, c = { 35.3 }, d = { 81.5 }, e = { 81.5 }, f = { 83.7 }, g = { 83.9 } }, {}, 101)
        local w = live.run.waves
        t:eq(#w .. ": " .. w[1].n .. " then " .. w[2].n, "2: 3 then 4", "the first: two waves")
        t:eq(live.run.dead, 0, "none died")
        SL.Over("failed", 102)
        live = begin()
        local comes = { a = { 20.2, true }, b = { 20.2, true }, c = { 20.8, true }, d = { 78 }, e = { 81.4 }, f = { 83.4 }, g = { 85 }, h = { 165.9 }, i = { 165.9 }, j = { 165.9 } }
        local falls = { a = 22.7, b = 22.7, c = 22.7, d = 95.7, e = 110.4, f = 111.2, g = 122.5, h = 186.9, i = 203.5, j = 206 }
        replay(live, comes, falls, 206)
        local run = live.run
        w = run.waves
        t:eq(#w .. ": " .. w[1].n .. ", " .. w[2].n .. ", " .. w[3].n, "3: 3, 4, 3", "the second: three waves")
        t:ok(run.dead == 10 and #run.uses == 0, "all ten died, and no use of the gun was yours")
        t:ok(run.fell[1].n == 3 and run.fell[1].t == 22.7 and run.fell[2].n == 1, "three fell at once: " .. SL.RunWords(run))
        t:ok(SL.RunWords(run):find("they fell: 3 at 22.7 s, 1 at 95.7 s", 1, true), "and the diagnostics say so")
        SL.Over("done", 206)
        local e = ns.db.facts.started[GUN]
        t:eq(table.concat(e.n, ",") .. " " .. tostring(e.again), "3,4,3 nil", "learned: the waves, and not how soon the gun works again")
        -- Two shots that each felled several, no cast reported: that's how soon.
        live = begin()
        SL.Step(live, { foes = { a = foe({ on = true }), b = foe({ on = true }) } }, 20)
        SL.Use(live, 21, { yd = 2 })
        with(SL, "DeadPlate", function(unit) return unit end, function()
            t:ok(SL.PlateGone("a", 22) and SL.PlateGone("b", 22), "by their nameplates, when the game's word of it has no name")
            t:ok(not SL.PlateGone("a", 23), "each once")
        end)
        SL.Fell(nil, 22)
        t:eq(run ~= live.run and live.run.unnamed, 1, "a death the game wouldn't name is counted apart")
        SL.Step(live, { foes = { c = foe({ on = true }), d = foe({ on = true }) } }, 60)
        SL.Use(live, 61, { yd = 2 })
        SL.Fell("c", 62); SL.Fell("d", 62)
        SL.Over("done", 70)
        t:eq(e.again or ns.db.facts.started[GUN].again, 40, "40 seconds between two shots that hit")
    end)
end)

ns:Register("test", "defend quest: uses of its thing are kept, with the cast or what followed the click", function(t)
    stand(function() facts(function()
        local SL = ns.startedLog
        local live = begin()
        with(SL, "Yours", function(id) return id == 1 end, function()
            t:eq(SL.Clicked("Somebody", 10), nil, "a click on anything else")
            t:ok(SL.Clicked("test gun", 36), "a click on the gun")
            SL.Casted(1, "Moonfire", nil, 37)
            SL.Then(live, 36.5, { form = true })
            SL.Then(live, 37, { said = "Not ready yet" })
            SL.Then(live, 50, { said = "Out of range" })
            local u = live.run.uses
            t:ok(#u == 1 and not u[1].cast and u[1].form and u[1].said == "Not ready yet" and u[1].yd == 10, "no cast of the gun's: " .. SL.RunWords(live.run))
            SL.Clicked("Test Gun", 55)
            SL.Casted(900741, "Fire Test Gun", nil, 55.4)
            SL.Casted(900741, "Fire Test Gun", "Test Gun", 75.5)
            t:ok(#u == 3 and u[2].cast == "Fire Test Gun" and u[3].id == 900741, "the click and its cast are one use; the next is another")
        end)
        SL.Over("done", 120)
        local e = ns.db.facts.started[GUN]
        t:ok(e and e.again == 21 and e.thing == "Test Gun", "so it's learned how soon it can be used again: " .. tostring(e and e.again))
        t:eq(SL.live, nil, "it's over")
    end) end)
end)

ns:Register("test", "defend quest: failed, its step says why, when Flow saw it", function(t)
    stand(function() facts(function()
        local SL = ns.startedLog
        local function failed() return made(GUN, { failed = true })[GUN .. ":failed"] end
        t:eq(failed().failWhy, nil, "nothing was seen: nothing is said")
        local live = begin()
        firstTry(live)
        SL.Step(live, { foes = {}, dead = true }, 102)
        SL.Over("failed", 103)
        local g = failed()
        t:ok(has(g.details, "Last try: Captain Testa died in the second wave; Flow saw none of the 7 attackers die."), "why: " .. table.concat(g.details, " / "))
        t:eq(ns.defendQuest.Tail(g), "Captain Testa died in the second wave", "the short of it on its row")
        t:eq(ns:Get("stepNote", "why it failed").now(g), g.failWhy.long, "and in its tooltip without Ctrl")
        t:eq((SL.FailWhy({ over = "failed", you = 50, seen = 3, dead = 3, waves = { {} } })), "you died; Flow saw all of the 3 attackers die", "you died")
        t:eq((SL.FailWhy({ over = "failed", who = "Testa", under = true, seen = 1, dead = 0, waves = { {} } })),
            "Testa was under attack when it failed; Flow didn't see its attacker die", "only as much as was seen")
        t:eq(SL.FailWhy({ over = "failed", who = "Testa", waves = {} }), nil, "nothing that tells: no guess")
        t:eq(SL.FailWhy({ over = "done", lost = 3, who = "Testa", waves = {} }), nil, "done: no failure")
    end) end)
end)

ns:Register("test", "defend quest: one look a second: whom to protect when the log says it, and a failure told at once", function(t)
    stand(function() facts(function()
        local SL, DQ, asked = ns.startedLog, ns.defendQuest, {}
        local live = SL.Begin(GUN, { title = "Defend Captain Testa" })
        local stands
        with(ns.nav, "GotIt", function(why) asked[#asked + 1] = why end, function()
            with(SL, "Read", function(who) return { foes = { a = foe({ on = who == "Captain Testa" }) }, dead = stands == "failed" } end, function()
                with(SL, "Stands", function() return stands end, function()
                    SL.Look()
                    t:eq(live.run.who .. ", " .. tostring(live.run.thing), "Captain Testa, Test Gun", "whom, and with what")
                    t:ok(live.on == 1 and DQ.On(GUN), "attacked")
                    stands = "failed"
                    SL.Look()
                    t:ok(SL.live == nil and live.run.over == "failed" and live.run.lost, "failed, and he had died")
                    t:ok(table.concat(asked, " "):find("why a quest failed", 1, true), "its step is made again, with the reason")
                end)
            end)
        end)
    end) end)
end)

ns:Register("test", "defend quest: two tries are kept, a /reload goes on with the one that runs, and the diagnostics show them", function(t)
    facts(function()
        local SL, now = ns.startedLog, time()
        for i = 1, 3 do begin().run.title = "Try " .. i; SL.Over("left", 10 + i) end
        local runs = SL.Store()[GUN]
        t:eq(#runs .. " " .. runs[1].title, "2 Try 3", "the last two, the newest first")
        for i = 1, SL.QUESTS + 3 do begin(900800 + i); SL.Over("done", 1) end
        local n = 0
        for _ in pairs(SL.Store()) do n = n + 1 end
        t:eq(n, SL.QUESTS, "not more quests than that")
        begin(BARE)
        firstTry(SL.live)
        SL.live = nil
        with(ns.startedQuest, "Running", function(id) return id == BARE end, function() SL.Resume(now + 90, 1000) end)
        t:ok(SL.live and SL.live.quest == BARE and SL.live.run.cut, "after a /reload: the same try")
        SL.Over("failed", 102)
        t:eq(ns.db.facts.started[BARE], nil, "half of it unseen: nothing is learned")
        local text = table.concat(SL.Lines(), "\n")
        t:ok(text:find("wave 2 at 75 s: 4 Test Boarder (level 41)", 1, true) and text:find("no use of Test Gun seen", 1, true), "the diagnostics: " .. text:sub(1, 300))
    end)
end)

ns:Register("test", "defend quest: what's learned is shared as numbers and names, and comes together from two players", function(t)
    local SL, F = ns.startedLog, ns.facts
    local mine = {}
    SL.Learn(mine, GUN, { uses = {}, waves = { { t = 34, n = 3, lo = 41, hi = 41, name = "Test Boarder" }, { t = 75, n = 2, lo = 40, hi = 41 } } })
    local lines = F.ShareLines({ started = mine })
    t:eq(lines[1], "U|" .. GUN .. "|34|3,2|41|40|41|Test Boarder||0", "the line")
    t:eq(#F.ShareLines({ started = { [GUN] = { n = {} } } }), 0, "nothing seen: no line")
    local shared = { started = {} }
    SL.SharedInto(shared, { started = { [GUN] = { first = 30, n = { 3, 4, 2 }, gaps = { 45, 60 }, lo = 41, hi = 42, thing = "Test Gun", again = 20 } } })
    local e = SL.Seen(GUN, mine, shared.started)
    t:eq(SL.SeenWords(e) .. ", again " .. e.again, "three waves, 3 then 4 then 2, level 40 to 42, the first after 30 seconds, again 20", "the two together")
    t:eq(mine[GUN].n[2], 2, "yours isn't changed by it")
    t:eq(SL.Seen(BARE, mine, shared.started), nil, "nothing known of another")
end)

ns:Register("test", "defend quest: attackers on the one you protect bring up the buttons, and count as several for area spells", function(t)
    local SL, X = ns.startedLog, ns.extraButtons
    t:ok(not SL.Attacked() and SL.Around() == 0, "none runs")
    local live = begin()
    live.t0 = GetTime() - 80
    firstTry(live)
    t:ok(SL.Attacked(), "attacked now")
    t:eq(SL.Around(), 7, "seven to hit")
    t:eq(ns.fight:Classify({ attackers = 0, around = 7 }), "aoe", "none on you: still several")
    t:eq(ns.fight:Classify({ attackers = 1, around = 1 }), "normal", "two aren't")
    t:eq(ns.fight:Classify({ attackers = 3 }), "aoe", "as it was")
    t:eq(ns.fight:Info().around, 7, "the fight's own count has them apart from those on you")
    local due
    for _, c in ipairs(ns.buttonPlan.Candidates(false)) do if c.from == "order" or c.from == "list" then due = due or c.due or false end end
    t:ok(due ~= false, "your attacks are due, with nothing targeted")
    live.t0 = GetTime() - 80 - SL.FRESH - 1
    t:ok(not SL.Attacked() and SL.Around() == 0, "not for what was seen a while ago")
    t:ok(X ~= nil and X.GUARD ~= nil, "the buttons say why they're up")
end)
