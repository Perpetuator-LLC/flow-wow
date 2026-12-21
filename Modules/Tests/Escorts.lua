-- Self-tests for naming givers and planning escorts (0.35.860: WhoGives.lua, Escorts.lua). Same
-- harness as Modules/Tests.lua (ns:Register("test", ...)); what they stand in for is Flow's own, and
-- every saved table they touch is put back.
--
-- "Flow sent me to accept Bodyguard for Hire. The step only says 'Accept: Bodyguard for Hire': it doesn't
-- say who or where. I found Rexxar and the caravan, neither offered me a quest, then Flow switched. When a
-- quest is an escort, the route should start it before sending you into an area full of kills along its
-- path, so you do both at once."

local _, ns = ...

local function at(x, y) return { cont = 1, wx = x, wy = y } end

-- Saved quest tables these tests write, put back after.
local function keepQuests(fn)
    local q = ns.db.quests
    local was = {}
    for _, k in ipairs({ "giverTalk", "giverSeen", "notOffered", "timed" }) do
        was[k] = q[k]
        local copy = {}
        -- (Empty, not a copy of yours: with WG.MAX_KEPT talks kept, a test's talk at an early time is the
        -- oldest and trimmed at once.)
        q[k] = copy
    end
    local WG = ns.whoGives
    local watch, interest, offerAt = WG.watch, WG.interest, WG.offerAt
    WG.watch, WG.interest, WG.offerAt = {}, {}, {}
    local WL = ns.walkerLog   -- (26.51.26: what a step's giver was seen doing, for the diagnostics)
    local wlLast = WL.last
    WL.last = {}
    local ok, err = pcall(fn)
    for k, v in pairs(was) do q[k] = v end
    WG.watch, WG.interest, WG.offerAt = watch, interest, offerAt
    WL.last = wlLast
    if not ok then error(err, 0) end
end

ns:Register("test", "givers: an Accept step names its giver, a hand-in who takes it", function(t)
    local WG = ns.whoGives
    local g = WG.Name({ key = "pickup:5821", title = "Bodyguard for Hire", text = "Accept: Bodyguard for Hire (escort)",
        npcs = { "Cork Gizelton" } })
    t:eq(g.text, 'Cork Gizelton: accept "Bodyguard for Hire" (escort)', "the giver first, the quest's name in quotes, then its tags")
    WG.Name(g)
    t:eq(g.text, 'Cork Gizelton: accept "Bodyguard for Hire" (escort)', "named once, however often it's gathered")
    local done = WG.Name({ key = "5741:done", title = "Sceptre of Light", text = "Turn in: Sceptre of Light", npcs = { "Azore Aldamort" } })
    t:eq(done.text, 'Azore Aldamort: turn in "Sceptre of Light"', "a hand-in says who takes it")
    local obj = WG.Name({ key = "77:done", title = "Wanted", text = "Turn in: Wanted", npcs = { "Wanted Poster" } })
    t:eq(obj.text, 'Wanted Poster: turn in "Wanted"', "an object by its name")
    local bob = WG.Name({ key = "help:9:done", title = "Wolves", text = "Bob: Turn in: Wolves", npcs = { "Grull" } })
    t:eq(bob.text, 'Bob: Grull: turn in "Wolves"', "a party member's hand-in too")
    local kill = WG.Name({ key = "9:1", title = "Wolves", text = "Wolves: 0 -> 5 Wolf slain", npcs = { "Wolf" } })
    t:eq(kill.text, "Wolves: 0 -> 5 Wolf slain", "an objective's step is left as it is")
    local two = WG.Name({ key = "pickup:8", title = "Pair", text = "Accept: Pair", npcs = { "A", "B" } })
    t:eq(two.text, 'Accept: "Pair"', "two possible givers and no giver of its own: nobody guessed, the name in quotes")
    local own = WG.Name({ key = "pickup:8", title = "Pair", text = "Accept: Pair", npcs = { "A", "B" }, giver = "A" })
    t:eq(own.text, 'A: accept "Pair"', "the step's own giver wins")
    -- (0.35.863) A name found elsewhere in the text isn't "named already".
    local inTitle = WG.Name({ key = "pickup:9", title = "Rexxar's Errand", text = "Accept: Rexxar's Errand", npcs = { "Rexxar" } })
    t:eq(inTitle.text, "Rexxar: accept \"Rexxar's Errand\"", "a giver whose name is in the quest's title is still named")
    -- As the route gathers its steps, whoever made them.
    local list = {}
    local okG = pcall(ns.nav._gatherFrom, "test:givers", { collect = function()
        return { { key = "pickup:987654801", title = "Field Test", text = "Accept: Field Test", npcs = { "Tester" }, points = { at(10, 10) } } }
    end }, list)
    t:ok(okG and list[1] and list[1].text == 'Tester: accept "Field Test"', "every source's Accept steps are named as they're gathered: "
        .. tostring(list[1] and list[1].text))
end)

ns:Register("test", "givers: a giver who walks a path says it moves, and where you last saw them", function(t)
    keepQuests(function()
        local WG = ns.whoGives
        -- The quest data's waypoints: paths per zone (and a zone with one flat path).
        local spawns, n = WG.PathSpawns({ [405] = { { { 60, 30 }, { 62, 35 }, { 64, 40 } } }, [406] = { { 10, 10 }, { 11, 11 } } })
        t:eq(n, 5, "every point of every path")
        t:ok(spawns and #spawns[405] == 3 and #spawns[406] == 2, "as spawn tables, per zone")
        t:eq((WG.PathSpawns({ [405] = { { { 60, 30 } } } })), nil, "one point isn't a path")
        t:eq((WG.PathSpawns(nil)), nil, "no waypoints: none")
        -- (0.35.868) A giver who wanders and isn't an escort's: along the path. (An escort's giver has the
        -- step where the path starts: GiverOffers.lua.)
        local q = { id = 987654802, raw = {},
            starter = { id = 987654803, name = "Cork Tester", spawns = { [405] = { { 60, 30 } } },
                waypoints = { [405] = { { { 60, 30 }, { 62, 35 }, { 64, 40 } } } } } }
        local asked
        local function points(tables)
            asked = tables
            return { { map = 1443, x = 0.6, y = 0.3 }, { map = 1443, x = 0.62, y = 0.35 }, { map = 1443, x = 0.64, y = 0.4 } }
        end
        local g = { key = "pickup:987654802", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = { "Level 35 quest." } }
        WG.Decorate(g, q, points, nil, nil, 1000)
        t:ok(g.patrol and g.area and #g.points == 3, "its step lies along the path (an area on the map)")
        t:ok(asked and #asked == 2, "its spawn and its path both")
        t:eq(g.text, "Accept: Test Bodyguard (walks a path)", "its words say it walks a path")
        t:ok(g.details[1]:find("Cork Tester walks a path: it moves; look along the road", 1, true) ~= nil, "never seen: look along the road")
        t:eq(g.giver, "Cork Tester", "and its giver for the step's words")
        t:ok(WG.watch[987654803] ~= nil, "sightings of them are kept from now on")
        WG.Name(g)
        t:eq(g.text, 'Cork Tester: accept "Test Bodyguard" (walks a path)', "named, then tagged")
        -- Seen: where and how long ago.
        WG.NoteSeen(987654803, { map = 1443, x = 0.61, y = 0.33 }, "Kolkar Village", 1000)
        local seen = WG.Seen(987654803)
        t:ok(seen and seen.sub == "Kolkar Village", "the sighting is kept")
        local line = WG.MovesLine("Cork Tester", seen, 1240)
        t:ok(line:find("last seen near Kolkar Village, 4 min ago", 1, true) ~= nil, "last seen near: " .. line)
        t:ok(WG.MovesLine("Cork Tester", seen, 1000 + WG.SEEN_KEEP + 1):find("look along the road", 1, true) ~= nil, "an old sighting says nothing")
        local noSub = WG.MovesLine("X", { x = 0.61, y = 0.33, t = 1000 }, 1010)
        t:ok(noSub:find("near 61, 33", 1, true) ~= nil, "no place name: the map spot")
        -- A giver who stands still: as before.
        local still = { key = "pickup:987654804", title = "Stand", text = "Accept: Stand", details = {} }
        WG.Decorate(still, { id = 987654804, raw = {}, starter = { id = 1, name = "Stander", spawns = { [405] = { { 1, 1 } } } } }, points, nil, nil, 1000)
        t:ok(not still.patrol and not still.area and still.text == "Accept: Stand", "a giver with no path: nothing added")
    end)
end)

-- A road from (0, 0) to (2000, 0), a camp beside it, a camp far off it.
local function escortGoals()
    return {
        { key = "pickup:987654810", title = "Caravan Test", text = "Accept: Caravan Test", escortQuest = 987654810,
            points = { at(0, 0) }, details = { "Level 35 quest." } },
        { key = "987654811:1", title = "Raiders", text = "Raiders: 0 -> 7 Raider slain",
            points = { at(900, 60), at(1000, -40), at(1100, 80) }, details = { "Quest: Raiders" } },
        { key = "987654812:1", title = "Far Camp", text = "Far Camp: 0 -> 7 Satyr slain",
            points = { at(900, 1500), at(1000, 1600) }, details = { "Quest: Far Camp" } },
        { key = "987654811:done", title = "Raiders", points = { at(-200, 0) }, deps = { "987654811:1" } },
    }
end
local ROAD = { at(0, 0), at(1000, 0), at(2000, 0) }

ns:Register("test", "escorts: an escort is planned ahead of the kill steps along its path", function(t)
    local ES = ns.escorts
    local was = ns.db.nav.escortFirst
    ns.db.nav.escortFirst = nil
    -- The path, by segments: a camp beside the middle of a long leg counts.
    t:eq(ES.Along({ at(500, 150) }, { at(0, 0), at(1000, 0) }, 200), 1, "beside a leg of the path, not only its points")
    t:eq(ES.Along({ at(500, 400) }, { at(0, 0), at(1000, 0) }, 200), 0, "too far from it")
    local line = ES.Line(at(0, 0), at(1000, 0), 150)
    t:ok(#line >= 7 and line[1].wx == 0 and line[#line].wx == 1000, "no waypoints: a line from the giver to where it ends")
    -- Where the data's path comes from.
    local function pts(tables, cap)
        local out = {}
        for _, s in ipairs(tables) do
            for _, list in pairs(s) do for _, c in ipairs(list) do out[#out + 1] = at(c[1] * 10, c[2] * 10) end end
        end
        if cap and #out > cap then for i = #out, cap + 1, -1 do out[i] = nil end end
        return out
    end
    local npcs = { [1] = { spawns = { [405] = { { 0, 0 } } }, waypoints = { [405] = { { { 0, 0 }, { 100, 0 }, { 200, 0 } } } } },
        [2] = { spawns = { [405] = { { 0, 0 } } } } }
    local p, how = ES.PathFrom({ Starts = { NPC = { 1 } } }, function(id) return npcs[id] end, pts)
    t:ok(how == "waypoints" and #p == 3, "the giver's waypoints when the data has them")
    p, how = ES.PathFrom({ Starts = { NPC = { 2 } }, triggerEnd = { "Escort", { [405] = { { 100, 0 } } } } }, function(id) return npcs[id] end, pts)
    t:ok(how == "line" and #p >= 2, "else from the giver to the event's spot")
    -- The rule on the route's steps.
    local goals = escortGoals()
    local ok, n = pcall(ES.Apply, goals, function() return ROAD end, function() return nil end)
    t:ok(ok and n == 1, "one step along the road waits" .. (ok and "" or (": " .. tostring(n))))
    local pick, raid, far = goals[1], goals[2], goals[3]
    t:ok(raid.softDeps and raid.softDeps["pickup:987654810"] and raid.deps[#raid.deps] == "pickup:987654810",
        "the camp beside the road waits for the escort, in order only")
    t:ok(not far.softDeps and not far.deps, "the camp off the road doesn't")
    t:ok(pick.keep, "the escort always makes the plan")
    t:ok(pick.details[1]:find("Take it first: its path goes by 1 step", 1, true) ~= nil, "its card says why: " .. tostring(pick.details[1]))
    t:ok(raid.details[#raid.details]:find("After Caravan Test starts", 1, true) ~= nil, "the step's card says what it waits for")
    -- The planner keeps it: standing among the raiders, the escort still comes first.
    local okP, planned = pcall(ns.planner.Plan, ns.planner, at(1000, 0), goals, {})
    local order = {}
    for i, s in ipairs(okP and planned or {}) do order[s.goal.key] = order[s.goal.key] or i end
    t:ok(order["pickup:987654810"] and order["987654811:1"] and order["pickup:987654810"] < order["987654811:1"],
        "the escort's pickup before the kills along its path, even standing among them")
    -- Taken: the escort's own step (in your log) comes before them too.
    local log = escortGoals()
    log[1] = { key = "987654810:1", title = "Caravan Test", text = "Caravan Test: Escort the caravan", escort = true, escortQuest = 987654810,
        points = { at(2000, 0) }, details = {} }
    ES.Apply(log, function() return ROAD end, function() return nil end)
    t:ok(log[2].softDeps and log[2].softDeps["987654810:1"], "with the escort in your log, the kills along its path come after it")
    -- Off: nothing changes.
    ns.db.nav.escortFirst = false
    local plain = escortGoals()
    t:eq(ES.Apply(plain, function() return ROAD end, function() return nil end), 0, "turned off: no step waits")
    t:eq(plain[2].softDeps, nil, "and nothing is added")
    ns.db.nav.escortFirst = was
    t:ok(pcall(ES.Lines), "/flow escorts builds")
    t:ok(pcall(ns.commands.escorts, ""), "/flow escorts runs")
end)

ns:Register("test", "escorts: a timed escort isn't combined with other steps", function(t)
    local ES = ns.escorts
    local was = ns.db.nav.escortFirst
    ns.db.nav.escortFirst = nil
    local goals = escortGoals()
    local ok, n = pcall(ES.Apply, goals, function() return ROAD end, function(id) return id == 987654810 and 900 or nil end)
    ns.db.nav.escortFirst = was
    t:ok(ok and n == 0, "nothing waits for a timed escort" .. (ok and "" or (": " .. tostring(n))))
    t:ok(not goals[2].softDeps, "the camp beside the road is planned on its own")
    t:ok(not goals[1].keep, "and the escort isn't forced into the plan")
    t:ok(goals[1].details[1]:find("Timed (15 min): do it on its own", 1, true) ~= nil, "its card says why: " .. tostring(goals[1].details[1]))
    -- What the game says is kept: a quest the game gives a time limit to.
    local found = ES.ReadTimers({})
    t:ok(type(found) == "table", "reading the game's time limits works on this client (" .. tostring(select(2, ES.ReadTimers({}))) .. ")")
end)

ns:Register("test", "givers: a giver who offered nothing is recorded and said on the step", function(t)
    keepQuests(function()
        local WG, Q = ns.whoGives, ns.quests
        -- A talk that showed no quests at all (the game's gossip window, none on offer).
        WG.NoteTalk(987654820, "Cork Tester", "GOSSIP_SHOW", nil, 5000)
        local talk = WG.Talk(987654820)
        t:ok(talk and talk.n == 0 and talk.w == "GOSSIP_SHOW" and talk.name == "Cork Tester", "the talk is kept: which window, no quests")
        local line = WG.TalkLine("Cork Tester", talk, 5060)
        -- (0.35.867) No guess that someone else is on it without evidence (GiverOffers.lua tests that).
        t:ok(line and line:find("showed a gossip window with no quests on offer", 1, true) and not line:find("another player's escort", 1, true),
            "an escort's giver with nothing, nothing known: no guess: " .. tostring(line))
        t:eq(WG.TalkLine("Cork Tester", talk, 5000 + WG.TALK_KEEP + 1), nil, "an old talk says nothing")
        WG.NoteTalk(987654821, "Lister", "QUEST_GREETING", { [5] = true, ["Other"] = true }, 5000)
        t:eq(WG.TalkLine("Lister", WG.Talk(987654821), 5010), nil, "a list with quests: the not-offered check says the rest")
        -- On the step.
        local g = { key = "pickup:987654822", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = { "Level 35 quest." } }
        WG.Decorate(g, { id = 987654822, raw = { triggerEnd = { "Escort the caravan" } },
            starter = { id = 987654820, name = "Cork Tester", spawns = {} } }, nil, nil, talk, 5060)
        t:ok(g.details[1]:find("no quests on offer", 1, true) ~= nil, "the step's card says what the talk showed")
        -- A list without the quest: held with who and when, not dropped; an escort's never for a day.
        local T0 = 100000
        Q.NoteOffer(987654823, false, T0, { npc = "Cork Tester", escort = true })
        local e = ns.db.quests.notOffered[987654823]
        t:ok(e and e.npc == "Cork Tester" and e.escort, "who didn't offer it is kept")
        t:eq(Q.NoteOffer(987654823, false, T0 + 120, { npc = "Cork Tester", escort = true }), nil, "an escort's giver missing it again soon after: no day")
        t:eq(Q.NoteOffer(987654823, false, T0 + 700, { npc = "Cork Tester", escort = true }), "pause", "later: ten minutes more, never a day")
        Q.NoteOffer(987654824, false, T0, { npc = "Plain" })
        t:eq(Q.NoteOffer(987654824, false, T0 + 120, { npc = "Plain" }), "day", "any other quest: a day, as before")
        local text = WG.NotOfferedText("Cork Tester", e, Q.NotOfferedUntil(e))
        t:ok(text:find("Not offered when you talked to Cork Tester at", 1, true) and text:find("the game didn't say why", 1, true)
            and text:find("Flow looks again after", 1, true), "the held step's reason: " .. text)
        t:eq(Q.NotOfferedUntil(e), e.firstAt + 600, "looked at again ten minutes after")
        t:ok(type(Q:NotOfferedNow()) == "table", "the held quests can be listed")
    end)
end)

ns:Register("test", "escorts: what counts as one", function(t)
    local Q = ns.quests
    t:ok(Q.IsEscortQuest({ triggerEnd = { "Escort Gilthares Firebough back to Ratchet" } }), "an escort")
    t:ok(Q.IsEscortQuest({ triggerEnd = { "Protect the caravan to the end of the road" } }), "a caravan you protect")
    t:ok(not Q.IsEscortQuest({ triggerEnd = { "Investigate the cave" } }), "an event that isn't one")
    t:ok(not Q.IsEscortQuest({}), "no event objective: not one")
    t:ok(Q.IsEscort({ { text = "Protect Kanati Greycloud", finished = false } }), "in your log: protect")
    t:ok(not Q.IsEscort({ { text = "Caravan Raider slain: 0/7", finished = false } }), "a kill named after a caravan isn't one")
    t:ok(not Q.IsEscort({ { text = "Escort Perith out", finished = true } }), "a finished one isn't still to do")
end)

ns:Register("test", "click: the escorts tick in Flow Settings turns the rule off and back on", function(t)
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.label == "Start an escort before the steps along its path" then def = d end
    end
    t:ok(def and def.get and def.set and def.group == "quests", "the tick is under Quests")
    if not (def and def.get and def.set) then return end
    local was = ns.db.nav.escortFirst
    local okOff = pcall(def.set, false)
    t:ok(okOff and def.get() == false and not ns.escorts.On(), "clicked off: the rule is off")
    local okOn = pcall(def.set, true)
    t:ok(okOn and def.get() == true and ns.escorts.On(), "clicked on: back on")
    ns.db.nav.escortFirst = was
end)

-- (0.35.862) The switch the player saw: the /reload at 18:23:39 dropped the step they'd arrived at
-- (Accept: Bodyguard for Hire), and the first plan after it put Befouled by Satyr first.
ns:Register("test", "route: the step you'd arrived at is held again after a reload", function(t)
    local RW = ns.routeWatch
    local saved = { key = "pickup:5821", text = "Accept: Bodyguard for Hire", cont = 1, wx = 0, wy = 0, at = 10000 }
    local present = { ["pickup:5821"] = true, ["1434:2"] = true }
    local you = { cont = 1, wx = 300, wy = 0 }
    t:eq(RW.Restored(saved, present, you, 10030, 10020), "pickup:5821", "right after the reload, back on the route, you're near: held again")
    t:eq(RW.Restored(saved, { ["1434:2"] = true }, you, 10030, 10020), nil, "not on the route (yet, or done): not held")
    t:eq(RW.Restored(saved, present, you, 10020 + RW.RELOAD_WAIT + 1, 10020), nil, "a minute after the load: the route has moved on")
    t:eq(RW.Restored(saved, present, { cont = 1, wx = RW.FAR + 10, wy = 0 }, 10030, 10020), nil, "you've gone further than it holds")
    t:eq(RW.Restored(saved, present, you, 10000 + RW.RELOAD_KEEP + 5, 10000 + RW.RELOAD_KEEP), nil, "held long ago (a reload the next day): not")
    t:eq(RW.Restored(saved, present, { cont = 0, wx = 0, wy = 0 }, 10030, 10020), nil, "another continent: not")
    t:eq(RW.Restored(nil, present, you, 10030, 10020), nil, "nothing saved: nothing")
end)
