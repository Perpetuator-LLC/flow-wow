-- Self-tests for the ends of a walking giver's path (26.51.7: Quests/GiverEnds.lua). Same harness as
-- Modules/Tests.lua; the map's arithmetic is passed in, and every table they touch is put back.
--
-- "Flow just keeps pointing me to the beginning of the escort, not down here at the bottom of the trail where
-- they're sitting. If I need to run up there, it'd be great to know that now." A caravan walks back and forth;
-- each end has its own giver and its own quest.

local _, ns = ...

-- A flat test map: 1000 yd a side.
local function toWorld(_, x, y) return 1, x * 1000, y * 1000 end
local ROAD = { [405] = { { { 66.5, 37.5 }, { 60, 45 }, { 50, 60 }, { 45.4, 75.3 }, { 40.6, 79.3 } } } }
local CORK = { id = 987655001, name = "Cork Tester", spawns = { [405] = { { 66.5, 37.5 } } }, waypoints = ROAD }
local RIGGER = { id = 987655002, name = "Rigger Tester", spawns = { [405] = { { 45.4, 75.3 } } }, waypoints = ROAD }
local BODY, CARAVAN = 987655011, 987655012
local LIST = {
    { id = BODY, name = "Test Bodyguard", level = 35, starter = CORK, raw = { triggerEnd = { "Escort the Test Caravan past the village" } } },
    { id = CARAVAN, name = "Test Caravan", level = 38, starter = RIGGER, raw = { triggerEnd = { "Escort the Test Caravan past the coven" } } },
}
local NORTH = { map = 1, x = 0.665, y = 0.375 }
local SOUTH_STOP = { map = 1, x = 0.406, y = 0.793 }   -- where they sit at the south end: not right on the spawn
local MIDDLE = { map = 1, x = 0.55, y = 0.55 }

-- Questie-style spawn tables to map spots, as the route does.
local function points(tables)
    local out = {}
    for _, tb in ipairs(tables) do for _, cs in pairs(tb) do for _, c in ipairs(cs) do
        if type(c[1]) == "number" then out[#out + 1] = { map = 1, x = c[1] / 100, y = c[2] / 100 }
        else for _, cc in ipairs(c) do out[#out + 1] = { map = 1, x = cc[1] / 100, y = cc[2] / 100 } end end
    end end end
    return out
end

local function keep(fn)
    local GE, WG = ns.giverEnds, ns.whoGives
    local WL = ns.walkerLog   -- (26.51.26)
    local was = { GE.groups, GE.shown, GE.last, WG.watch, WG.interest, WG.offerAt, WL.last }
    GE.groups, GE.shown, GE.last = {}, {}, {}
    WG.watch, WG.interest, WG.offerAt, WL.last = {}, {}, {}, {}
    local ok, err = pcall(fn)
    GE.groups, GE.shown, GE.last, WG.watch, WG.interest, WG.offerAt = was[1], was[2], was[3], was[4], was[5], was[6]
    WL.last = was[7]
    if not ok then error(err, 0) end
end

local function any(details, words)
    for _, d in ipairs(details or {}) do if type(d) == "string" and d:find(words, 1, true) then return d end end
    return nil
end

-- The step of one of the two quests, decorated as the route does, with a sighting of `who` at `where`.
local function step(q, who, where, here, store)
    local WG = ns.whoGives
    local g = { key = "pickup:" .. q.id, title = q.name, text = "Accept: " .. q.name .. " (escort)", details = { "Level quest." } }
    local seen = where and { map = where.map, x = where.x, y = where.y, t = 5000 } or nil
    local okE, err = pcall(WG.Decorate, g, q, points, nil, nil, 5060, { toWorld = toWorld, own = {}, shared = {},
        companions = WG.Companions(LIST), here = here, walkers = store or {}, sharedWalk = {},
        seenOf = function(id) return id == who and seen or nil end, talkOf = function() return nil end })
    return g, okE, err
end

ns:Register("test", "giver ends: a caravan's two givers, each quest at its own end, sides named", function(t)
    keep(function()
        local GE, WG = ns.giverEnds, ns.whoGives
        local group = WG.Companions(LIST)[WG.PathKey(ROAD)]
        local startOf = function(sp) return points({ sp })[1] end
        local ends, radius, mine = GE.Ends(CORK, BODY, "Test Bodyguard", group, startOf, nil, toWorld)
        t:ok(ends and #ends == 2, "two ends: one a giver (" .. tostring(ends and #ends) .. ")")
        t:eq(ends[mine].givers[1].name, "Cork Tester", "the quest's own giver's end is its end")
        t:eq(ends[mine].side, "north", "named by its side: north")
        t:eq(ends[3 - mine].side, "south", "and the other: south")
        t:ok(radius >= GE.END_YARDS, "an end reaches at least " .. GE.END_YARDS .. " yd")
        t:eq(GE.Where(SOUTH_STOP, ends, radius, toWorld), 3 - mine, "where they sit at the south end, off the spawn, is the south end")
        t:eq(GE.Where(MIDDLE, ends, radius, toWorld), nil, "halfway along: out on the road")
        t:eq(GE.Where(NORTH, ends, radius, toWorld), mine, "where Cork starts: the north end")
        local re, _, rmine = GE.Ends(RIGGER, CARAVAN, "Test Caravan", group, startOf, nil, toWorld)
        t:eq(re[rmine].side, "south", "the other quest's end is the south end")
        -- Each quest's step goes to its own giver's start.
        local b = step(LIST[1])
        local c = step(LIST[2])
        t:ok(math.abs(b.points[1].x - 0.665) < 1e-6 and math.abs(c.points[1].x - 0.454) < 1e-6, "Bodyguard at the north end, Caravan at the south end")
        t:eq(b.text, "Accept: Test Bodyguard (escort, at the north end of their path)", "the step's words say which end")
        t:eq(c.text, "Accept: Test Caravan (escort, at the south end of their path)", "and the other's")
        -- Walking alone: the start and the path's far point.
        local lone = { id = 987655003, name = "Loner", spawns = { [405] = { { 66.5, 37.5 } } }, waypoints = ROAD }
        local le = GE.Ends(lone, 987655013, "Lone", nil, startOf, points({ (WG.PathSpawns(ROAD)) }), toWorld)   -- (one value: it also returns a count)
        t:ok(le and #le == 2 and math.abs(le[2].spot.x - 0.406) < 1e-6 and le[1].side == "north", "one who walks alone: the far end of the path is the other end")
        t:eq(GE.Side({ map = 1, x = 0.2, y = 0.5 }, { map = 1, x = 0.6, y = 0.55 }, toWorld), "west", "a side can be east or west too")
    end)
end)

ns:Register("test", "giver ends: seen at the wrong end, the step says where it's offered and what's offered here", function(t)
    keep(function()
        local south = { map = 1, x = 0.41, y = 0.79 }
        local g, ok, err = step(LIST[1], CORK.id, SOUTH_STOP, south)
        t:ok(ok, "decorated: " .. tostring(err))
        local line = g.details[1]
        t:ok(line and line:find('"Test Bodyguard" is offered only at the north end of their path (66.5, 37.5), by Cork Tester: the arrow points there.', 1, true),
            "first on the card: where it's offered: " .. tostring(line))
        t:ok(line and line:find('Here at the south end (seen ', 1, true) and line:find('Rigger Tester offers "Test Caravan".', 1, true),
            "and what's offered where you are: " .. tostring(line))
        t:ok(math.abs(g.points[1].x - 0.665) < 1e-6, "the arrow points at the north end")
        -- Seen there, but you've gone: "At", not "Here".
        local away = step(LIST[1], CORK.id, SOUTH_STOP, MIDDLE)
        t:ok(away.details[1]:find("At the south end (seen ", 1, true) ~= nil, "not there now: 'At the south end': " .. tostring(away.details[1]))
        -- Out on the road.
        local road = step(LIST[1], RIGGER.id, MIDDLE, MIDDLE)
        t:ok(road.details[1]:find("You saw them out on their path at ", 1, true) and road.details[1]:find("they don't offer it on the way", 1, true),
            "seen between the ends: says they don't offer it on the way: " .. tostring(road.details[1]))
        -- At the right end: says they're there.
        local there = step(LIST[2], CORK.id, SOUTH_STOP, south)
        t:ok(there.details[1]:find("They're at the south end of their path", 1, true) ~= nil, "the caravan at the south end, for its quest: there: "
            .. tostring(there.details[1]))
        t:eq(ns.giverEnds.WrongEndLine("X", {}, 1, nil, 0), nil, "no ends known: nothing said")
        -- Not seen lately: nothing about where they are.
        local quiet = step(LIST[1])
        t:ok(any(quiet.details, "(seen ") == nil and any(quiet.details, "seen there") == nil and any(quiet.details, "You saw them") == nil,
            "not seen: no line about where they are")
    end)
end)

ns:Register("test", "giver ends: visits make a lap, the step says when they're next at its end; a new spawn is a reset", function(t)
    local GE = ns.giverEnds
    local store = {}
    local n, s = "1:665:375", "1:454:753"
    GE.NoteVisit(store, 7, n, nil, "Kormek's Hut", 1, "Creature-0-1-2-3-11625-AAA", 1000)
    t:eq(GE.Next(store[7], nil, n, 3000), nil, "one visit: nothing about time yet")
    GE.NoteVisit(store, 7, n, nil, nil, 1, "Creature-0-1-2-3-11625-AAA", 1400)
    t:eq(store[7].ends[n].at, 1000, "sightings close together are one visit")
    local _, reset = GE.NoteVisit(store, 7, s, nil, nil, 1, "Creature-0-1-2-3-11625-BBB", 3280)
    t:eq(reset, "reset", "a new GUID for the same NPC: they despawned and came back")
    t:eq(store[7].ends[s].reset, 3280, "kept at that end")
    t:eq(store[7].half, 2280, "one end to the other: 38 min")
    t:eq(GE.Next(store[7], nil, n, 3400), 3280 + 2280 - 3400, "half a lap after they reached the other end")
    GE.NoteVisit(store, 7, n, nil, nil, 1, nil, 5560)
    t:eq(store[7].period, 4560, "back at the north end: a lap of 76 min")
    t:eq(GE.Next(store[7], nil, n, 5800), 0, "seen there just now: about now")
    local secs = GE.Next(store[7], nil, n, 7000)
    t:eq(secs, 5560 + 4560 - 7000, "then a lap after their arrival")
    t:eq(GE.NextLine("north", secs, 4560), "Next at the north end in about 52 min (they come round about every 76 min, from what Flow has seen).",
        "the step's words")
    t:ok(GE.NextLine("north", 60, 4560):find("They should be at the north end about now", 1, true) ~= nil, "within two minutes: about now")
    t:eq(GE.Next(store[7], nil, n, 5560 + GE.STALE + 1), nil, "visits older than six hours predict nothing")
    t:eq(GE.Next({ ends = {} }, { period = 4560 }, n, 7000), nil, "a shared lap alone, no visit seen: nothing")
    t:ok(GE.Next({ ends = { [s] = { at = 6000 } } }, { period = 4560 }, n, 7000) == 6000 + 2280 - 7000,
        "a shared lap and a visit at the other end: half a lap after it")
    -- On the step.
    keep(function()
        -- Seen at the north end at 1000, a lap of 76 min: at 5060 (the step's clock), next there at 5560.
        local seenNorth = { [CORK.id] = { period = 4560, ends = { [n] = { at = 1000, last = 1000 } } } }
        local g = step(LIST[1], nil, nil, nil, seenNorth)
        t:ok(any(g.details, "Next at the north end in about 8 min (they come round about every 76 min") ~= nil,
            "the step says when they're next at its end: " .. tostring(g.details[1]))
        local none = step(LIST[1], nil, nil, nil, {})
        t:eq(any(none.details, "Next at"), nil, "nothing seen: nothing about time")
    end)
end)

ns:Register("test", "giver ends: both quests on the route say one trip; one a level past the limit comes with the other", function(t)
    local GE = ns.giverEnds
    local wanted = function(q) return (q.level or 0) <= 37 end
    local isEscort = function(raw) return type(raw) == "table" and raw.triggerEnd ~= nil end
    local m = GE.CycleMates(LIST, wanted, 37, isEscort)
    t:eq(m[CARAVAN], "Test Bodyguard", "the level 38 escort from the other end comes with the level 35 one")
    t:eq(m[BODY], nil, "the one already on the route isn't a mate")
    t:eq(GE.CycleMates(LIST, wanted, 36, isEscort)[CARAVAN], nil, "two levels past the limit: not")
    t:eq(next(GE.CycleMates(LIST, function() return false end, 37, isEscort)), nil, "nothing on the route on that path: nothing")
    t:eq(GE.CycleMates(LIST, wanted, 37, function() return false end)[CARAVAN], nil, "not escorts: not")
    t:ok(GE.MateLine(38, 37, "Test Bodyguard"):find('walks the same road as "Test Bodyguard"', 1, true) ~= nil, "its step says why")
    local a = { title = "Test Bodyguard", giver = "Cork Tester", walkGroup = 7, walkEnd = "n", walkSide = "north", escortQuest = BODY, details = { "x" } }
    local b = { title = "Test Caravan", giver = "Rigger Tester", walkGroup = 7, walkEnd = "s", walkSide = "south", escortQuest = CARAVAN, details = { "y" } }
    local c = { title = "Other", walkGroup = 8, walkEnd = "n", escortQuest = 1, details = {} }
    t:eq(GE.OneTrip({ a, b, c }), 2, "the two at either end of one path are told")
    t:ok(a.details[2]:find('"Test Bodyguard" (Cork Tester, the north end) and "Test Caravan" (Rigger Tester, the south end)', 1, true)
        and a.details[2]:find("both in one trip", 1, true), "one trip: " .. tostring(a.details[2]))
    t:ok(b.oneTrip and not c.oneTrip, "one alone on its path isn't")
    b.blockedBy = "held"
    a.details, a.oneTrip = { "x" }, nil
    t:eq(GE.OneTrip({ a, b }), 0, "one of them held: not")
end)

ns:Register("test", "giver ends: the time round is shared as a W line and read back", function(t)
    local GE, F = ns.giverEnds, ns.facts
    local lines = GE.ShareLines({ [11] = { period = 4560, half = 2280, ends = { x = { at = 5 } } }, [12] = { ends = {} } })
    t:eq(#lines, 1, "only a group with a time known")
    t:eq(lines[1], "W|11|4560|2280", "lap and half, in seconds; no clock times")
    local has
    for _, l in ipairs(F.ShareLines({ walkers = { [11] = { half = 2280 } } })) do if l == "W|11|0|2280" then has = true end end
    t:ok(has, "in Flow's shared facts, 0 for not known")
    local into = GE.SharedInto({}, { walkers = { [11] = { period = 0, half = 2280 } } })
    t:ok(into.walkers[11].period == nil and into.walkers[11].half == 2280, "read back: 0 is not known")
    t:ok(pcall(ns.escorts.Lines), "the diagnostics' escorts and givers section builds")
    t:ok(pcall(GE.Lines), "and its walking groups' lines")
end)
