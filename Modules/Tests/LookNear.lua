-- Self-tests for 26.53.296: the button that does Flow Look is up only where a press can be of use (Modules/Nav/LookNear.lua),
-- and your own missing buffs are on their key while you ride. Same harness as Modules/Tests.lua; what they touch is put back.
--   "Why does button 4 [Faerie Fire] stay active all the time?" (its mob was 1,296 yards away)
--   "I was just riding around and it ... wasn't telling me to buff even though I don't have my buffs on."

local _, ns = ...
local with = ns.tests.With
local function has(t, s, words, msg) t:ok(type(s) == "string" and s:find(words, 1, true) ~= nil, msg .. ": " .. tostring(s)) end
local function withAll(list, fn)
    local function at(i) local w = list[i]; if not w then return fn() end return with(w[1], w[2], w[3], function() return at(i + 1) end) end
    return at(1)
end
local function pt(x, y, cont) return { cont = cont or 1, wx = x, wy = y or 0 } end

ns:Register("test", "look near: far away it isn't up; it comes at one distance and goes at a larger one", function(t)
    local L = ns.look
    local st = {}
    local function at(yards, now) return L.NearStep(st, { key = "Test Ogre", yards = yards, name = "Test Ogre" }, now) end
    t:eq(at(1296, 0), false, "1,296 yards: no")
    t:eq(at(L.NEAR_COME + 1, 1), false, "just outside: not yet")
    local on, why = at(L.NEAR_COME - 1, 2)
    t:ok(on and why == "Test Ogre is near", "inside: up, and why")
    -- To and fro over the edge: it stays up, and its words don't change.
    local flips = 0
    for i = 1, 20 do
        local o, w = at(L.NEAR_COME + (i % 2 == 0 and 5 or -5), 2 + i)
        if not o or w ~= why then flips = flips + 1 end
    end
    t:eq(flips, 0, "walking along the edge: no flicker")
    t:eq(at(L.NEAR_GO + 1, 30), false, "well away: gone")
    t:eq(at(L.NEAR_COME + 5, 31), false, "and not back until you're near again")
    t:ok(L.NEAR_COME == ns.nav.HERE_YARDS and L.NEAR_GO > L.NEAR_COME, "\"around you\" as the Flow Tracker has it")
end)

ns:Register("test", "look near: one in sight brings it up wherever its places are, and a while after", function(t)
    local L = ns.look
    local st = {}
    local function f(seen, key) return { key = key or "A", yards = 900, name = "Test Ogre", seen = seen } end
    t:eq(L.NearStep(st, f(), 0), false, "none in sight, far")
    local on, why = L.NearStep(st, f("Test Ogre"), 1)
    t:ok(on and why == "Test Ogre is in sight", "one in sight: up")
    on, why = L.NearStep(st, f(), 2)
    t:ok(on and why == "Test Ogre is in sight", "it went behind a hill: still up, the same words")
    t:eq(L.NearStep(st, f("Test Ogre"), 9), true, "there again")
    t:eq(L.NearStep(st, f(), 9 + L.NEAR_SEEN - 1), true, "counted from the last time")
    t:eq(L.NearStep(st, f(), 9 + L.NEAR_SEEN), false, "then gone")
    L.NearStep(st, f("Test Ogre"), 30)
    t:eq(L.NearStep(st, f(nil, "B"), 31), false, "another name: what was seen doesn't count for it")
end)

ns:Register("test", "look near: a name of yours with no place stays up; the steps being made anew change nothing", function(t)
    local L = ns.look
    local on, why = L.NearStep({}, { key = "A", free = true, name = "Test Rare" }, 0)
    t:ok(on and why == L.NEAR_ANY, "typed, no place known: up, as it always was")
    t:eq(L.NearStep({}, { key = "A", here = true }, 0), true, "in the step's own dungeon: up")
    t:eq(L.NearStep({}, { key = "A", far = true }, 0), false, "on another continent: no")
    local st = {}
    t:eq(L.NearStep(st, { key = "A" }, 0), false, "just after a login, no steps yet: it doesn't come up for a moment")
    t:eq(L.NearStep(st, { key = "A", yards = 1296, name = "x" }, 3), false, "and then it's known to be far")
    t:eq(L.NearStep(st, { key = "A" }, 4), false, "gone for a moment: as it was")
    t:eq(L.NearStep(st, { key = "A" }, 4 + L.NEAR_LOST), true, "still no place: up, as for any name without one")
    st = {}
    L.NearStep(st, { key = "A", yards = 20, name = "x" }, 0)
    t:eq(L.NearStep(st, { key = "A" }, 1), true, "near, and its step gone for a moment: it stays")
end)

ns:Register("test", "look near: the nearest of a step's places counts, on your continent, in your dungeon", function(t)
    local L = ns.look
    local ogre = { name = "Test Ogre", goal = { key = "1:1" }, points = { pt(2000), pt(300), pt(100, 0, 0) } }
    local wolf = { name = "Test Wolf", goal = { key = "2:1" }, points = { pt(500) } }
    local me = pt(0)
    local f = L.NearPlace({ wolf, ogre }, me, nil, false)
    t:ok(f.yards == 300 and f.name == "Test Ogre" and not f.far, "the nearest spot of any of them")
    f = L.NearPlace({ ogre }, me, function() return 40 end, false)
    t:eq(f.yards, 40, "or where it walks")
    f = L.NearPlace({ wolf }, pt(0, 0, 0), nil, false)
    t:ok(f.far and not f.yards, "none on this continent")
    has(t, L.NearWords(f), "another continent", "said")
    f = L.NearPlace({ wolf }, nil, nil, true)
    t:ok(f.far and f.inside, "in a dungeon, a step from outside")
    f = L.NearPlace({ wolf, { name = "Test Boss", goal = { dungeonStep = true }, points = { pt(1) } } }, nil, nil, true)
    t:ok(f.here and not f.far, "in a dungeon, a dungeon's step")
    t:eq(next(L.NearPlace({ { name = "x", goal = {} } }, me, nil, false)), nil, "no place: nothing known")
    t:eq(L.NearWords({ yards = 1296.4, name = "Test Ogre" }), "Test Ogre is 1,296 yd away", "the yards in words")
    t:ok(L.Yards(12) == "12" and L.Yards(1234567) == "1,234,567", "small and large")
end)

ns:Register("test", "look near: whose places: the eyes' steps, your step's, a whole name you typed; any other name is free", function(t)
    local L = ns.look
    local ogre = { key = "900001:1", points = { pt(5) }, who = { "Test Ogre", "Test Shaman" } }
    local wolf = { key = "900002:1", points = { pt(9) }, who = { "Test Wolf" } }
    local waits = { key = "900003:1", who = { "Test Boar" } }
    local goals = { { ogre, wolf }, { waits } }
    local function of(g) return { names = g.who } end
    local track = { list = { { key = "900001:1", names = { "Test Ogre", "Test Shaman" } } } }
    local s, free = L.NearSteps({ "Test Ogre", "Test Shaman" }, track, nil, goals, of)
    t:ok(#s == 1 and s[1].goal == ogre and not free, "an eye's: its own step")
    s, free = L.NearSteps({ "Test Ogre", "Test Shaman", "test wolf" }, track, nil, goals, of)
    t:ok(#s == 2 and not free, "and a whole name you typed that a step has")
    free = select(2, L.NearSteps({ "Test Ogre", "Test Shaman", "Test Rare" }, track, nil, goals, of))
    t:eq(free, "Test Rare", "and one nobody has a place for: free")
    local none1
    none1, free = L.NearSteps({ "ogre" }, nil, nil, goals, of)
    t:ok(#none1 == 0 and free == "ogre", "a part of a name may be anybody's: free")
    free = select(2, L.NearSteps({ "Test Boar" }, nil, nil, goals, of))
    t:eq(free, "Test Boar", "a step with no place: free")
    s, free = L.NearSteps({ "Test Wolf" }, nil, "900002:1", goals, of)
    t:ok(#s == 1 and s[1].goal == wolf and not free, "the mob your step names")
    -- A step the route leaves out for now keeps its places.
    local had = L.NearKept(L.NearSteps({ "Test Ogre" }, track, nil, goals, of), {}, track, nil)
    local none = L.NearSteps({ "Test Ogre" }, track, nil, {}, of)
    had = L.NearKept(none, had, track, nil)
    t:ok(#none == 1 and none[1].goal == ogre and had["900001:1"] ~= nil, "hidden for now: its places are still known")
    had = L.NearKept({}, had, { list = {} }, nil)
    t:eq(next(had), nil, "the eye off: forgotten")
end)

ns:Register("test", "look near: asked for real, by your place and the route's steps", function(t)
    local L, N = ns.look, ns.nav
    local goals = { { key = "900001:1", points = { pt(0) } } }
    local track = { list = { { key = "900001:1", names = { "Test Ogre" } } } }
    local seen
    withAll({ { L, "Names", function() return { "Test Ogre" }, true, false end }, { ns.lookEye, "Track", function() return track end },
        { N, "Goals", function() return goals end }, { N, "alongGoals", {} }, { N, "blockedGoals", {} },
        { N, "standAt", { map = 900001, x = 0.5, y = 0.5, cont = 1, wx = 1296, wy = 0 } }, { L, "NearSeen", function() return seen end } }, function()
        local function ask() L.near.at = nil return L.Near() end
        t:eq(ask(), false, "far: no")
        t:eq(L.AwayWords(), L.NEAR_NONE, "why not, in words that don't change as you walk")
        has(t, L.NearLine(), "Test Ogre is 1,296 yd away", "and how far, for the tip")
        has(t, L.NearTip(), "key does the same", "its key works all the same")
        seen = "Test Ogre"
        t:eq(L.Near(), true, "one in sight: at once, not at the next look at the map")
        seen = nil
        L.near.st = {}
        N.standAt.wx = 100
        local on, why = ask()
        t:ok(on and why == "Test Ogre is near" and L.AwayWords() == nil, "near: yes")
        L.Names = function() return {}, nil, false end
        t:eq(L.Near(), nil, "nothing to look for: no answer")
        t:ok(L.NearTip() == "" and L.AwayWords() == nil and L.NearLine() == nil, "and nothing said")
    end)
end)

ns:Register("test", "look near: no button is up for one far away, whichever does Flow Look; its key is as it was", function(t)
    local X, L, BP = ns.extraButtons, ns.look, ns.buttonPlan
    -- The button with its key as a job.
    t:eq(X.HostWhy(nil, nil, false), nil, "buttons 3 and 4, far: nothing keeps it up")
    t:eq(X.Wanted(false, false, true), true, "\"Always show\" does, as before")
    t:eq(X.AwayWords("nothing due", L.NEAR_NONE), "nothing due; " .. L.NEAR_NONE, "hidden: why, in the diagnostics")
    t:eq(X.AwayWords("nothing due", nil), "nothing due", "nothing to look for: as it was")
    -- The button with "Out in the world": the step keeps the key, and is no reason to be up.
    local step = { type = "look", label = "Test", kind = "action", away = L.NEAR_NONE }
    t:eq(X.DueWhy({ step }, false, false), nil, "out in the world, far: not up for it")
    t:ok(X.DueWhy({ step, { spell = "Test Ward", kind = "buff" } }, false, false) ~= nil, "a buff that's off: up")
    step.away = nil
    has(t, X.DueWhy({ step }, false, false), "out in the world", "near: up for it")
    step.away = L.NEAR_NONE
    local cands = { { step = step, kind = "world", score = 200, from = "route", now = true, to = 4 } }
    local plan = BP.Allocate(cands, { { b = 4, kinds = { world = true } } }, {}, nil, false)
    t:ok(plan[4].key == step, "its key is Flow Look's all the same")
    t:eq(ns.stepPress.Command(step), "MACRO " .. L.MACRO, "and runs the macro")
    -- Its own small button.
    t:ok(not L.SmallUp(false, false, false) and L.SmallUp(false, true, false), "its small button: up when near only")
    t:ok(L.SmallUp(false, false, true) and L.SmallUp(false, nil, true), "opened with /flow look: it stays")
    t:ok(not L.SmallUp(true, true, true), "another button stands in: never")
end)

ns:Register("test", "look near: button 4 as you ride, far from the mob: a buff that's off takes the key, two are both seen", function(t)
    local BP, BC = ns.buttonPlan, ns.buffCycle
    local ward, skin = { spell = "Test Ward", kind = "buff", keepUp = true }, { spell = "Test Skin", kind = "buff", keepUp = true }
    local function plan(list)
        local cands = {}
        for i, s in ipairs(list) do cands[i] = { step = s, kind = "buff", score = 78 - i, due = true, from = "buff", now = "soft", drops = true, through = true } end
        local buttons = { { b = 4, kinds = { buff = true }, keyHeld = true, lookKey = true } }
        return BP.Allocate(cands, BP.Lend(buttons, true), {}, {}, false)[4]
    end
    local one = plan({ ward })
    t:ok(one.key == ward, "one off: on the key, though that is Flow Look's")
    local two = plan({ ward, skin })
    t:ok(two.key == ward and (two.shift == skin or two.ctrl == skin or two.alt == skin or two.more == skin), "two off: the other on a press of its own")
    has(t, ns.extraButtons.DueWhy({ two.key }, false, false), "Test Ward", "and the button is up for it")
    -- What it costs, for every kind of travelling.
    local W = BC.TakesOffWords
    has(t, W({ mounted = true, moving = true }), "off your mount", "riding")
    has(t, W({ travel = "Ghost Wolf", form = "Ghost Wolf" }), "out of Ghost Wolf", "a shaman's wolf")
    has(t, W({ form = "Test Form" }, true), "out of Test Form", "a form it takes you out of")
    t:ok(W({ form = "Test Stance" }, false) == nil and W({}) == nil, "a stance, on foot: nothing to say")
    BC.stand = { mounted = true, moving = true }
    has(t, BC.TakesOff(ward), "off your mount", "asked for the button's step")
    t:eq(BC.TakesOff({ spell = "Test Strike", kind = "damage" }), nil, "an attack: nothing said")
    local rows = ns.buttonTip.Rows(4, { step = ward, takes = BC.TakesOff(ward) }, false)
    local found = false
    for _, r in ipairs(rows) do if r[1] and r[1]:find("off your mount", 1, true) then found = true end end
    t:ok(found, "and in the tip")
    -- Riding holds none of yours; a flight, hiding and a fight do.
    t:eq(BC.HeldNow({}), nil, "riding")
    BC.stand = { travel = "Travel Form", moving = true }
    t:eq(BC.HeldNow({}), nil, "Travel Form")
    for _, s in ipairs({ { taxi = true }, { stealthed = true }, { busy = true } }) do
        BC.stand = s
        t:ok(BC.HeldNow({}) ~= nil, (next(s)) .. ": it waits")
    end
    BC.stand = BC.STILL
    t:ok(BC.HeldNow({ inCombat = true }) ~= nil, "a fight: it waits")
end)
