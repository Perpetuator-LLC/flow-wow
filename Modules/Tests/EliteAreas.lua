-------------------------------------------------------------------------------
-- Self-tests for steps in the middle of elites (Modules/Nav/EliteAreas.lua, 26.52.127). "Should your route warn you
-- about elite areas like the Vile Reef?" "Yes, warn me."
-- Same harness as Modules/Tests.lua. The mobs round the reef's tablet are counted as the quest data has them.
-------------------------------------------------------------------------------

local _, ns = ...
local EA = ns.eliteAreas
local with = ns.tests.With

local function kind(name, min, max, elite, n) return { name = name, min = min, max = max, elite = elite, n = n } end
local function reef()
    return { kind("Saltscale Warrior", 35, 36, true, 4), kind("Saltscale Hunter", 35, 36, true, 3), kind("Saltscale Oracle", 36, 37, true, 3),
        kind("Saltscale Tide Lord", 37, 37, true, 1), kind("Brinescale Skirmisher", 36, 38, false, 7) }
end
local function step(key, more)
    local g = { key = key, text = "The Vile Reef: 0 -> 1 Tablet Shard", target = "Tablet Shard", level = 37, details = { "one" },
        points = { { map = 1434, cont = 0, wx = 0, wy = 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function opts(more)
    local o = { level = 39, hold = true, group = false, picked = false, stay = false, door = false, cap = 60 }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
end
local function text(g) return table.concat(g.details, " / ") end

-- The route's own pass over some steps, with what it keeps standing on tables of the test's. known: { [spot] = kinds }
local function route(list, known, o, fn)
    o = o or {}
    local facts = {}
    for i, g in ipairs(list) do
        for _, pt in ipairs(g.points or {}) do facts[EA.SpotKey(pt)] = known[i] or {} end
    end
    with(EA, "facts", facts, function() with(EA, "judged", {}, function()
    with(EA, "Picked", function() return o.picked or {} end, function()
    with(ns.quests, "HoldHard", function() return o.hold ~= false end, function()
    with(EA, "InGroup", function() return o.group or false end, function()
    with(ns.db.nav, "eliteDeaths", o.deaths, function()
        fn(EA.Apply(list))
    end) end) end) end) end) end)
end

ns:Register("test", "elite areas: the Vile Reef's tablet is among elites, a camp with one elite walking through isn't", function(t)
    local v = EA.Judge(reef(), 37)
    t:ok(v.among, "the reef is")
    t:eq(v.elite, 11, "elites"); t:eq(v.all, 18, "of all the hostile ones")
    t:eq(v.top, 37, "their level: the Oracles'")
end)
ns:Register("test", "elite areas: what doesn't make a place one of elites", function(t)
    t:ok(not EA.Judge({ kind("Gnoll", 18, 19, false, 14), kind("Hogger", 20, 20, true, 1) }).among, "one elite in a camp")
    t:ok(not EA.Judge({ kind("Invader", 50, 50, true, 9) }).among, "one kind alone, seen at many places")
    t:ok(not EA.Judge({ kind("A", 30, 30, true, 2), kind("B", 30, 30, true, 1) }).among, "three of them")
    t:ok(not EA.Judge({ kind("A", 30, 30, true, 2), kind("B", 30, 30, true, 2), kind("C", 30, 30, false, 5) }).among, "fewer than half")
    t:ok(not EA.Judge({ kind("A", 30, 30, true, 5), kind("B", 30, 30, true, 5) }, 10).among, "twenty levels above the quest: an event's")
    t:ok(not EA.Judge({}).among, "nobody there")
end)
ns:Register("test", "elite areas: who counts as living there", function(t)
    local function npc(more)
        local n = { name = "X", minLevel = 35, maxLevel = 36, rank = 1, npcFlags = 0, spawns = { [33] = { { 1, 1 } } } }
        for k, v in pairs(more or {}) do n[k] = v end
        return n
    end
    t:ok(EA.Lives(npc(), true), "a hostile mob")
    t:ok(not EA.Lives(npc(), false), "a guard of your side")
    t:ok(not EA.Lives(npc({ npcFlags = 8192 }), true), "a flight master")
    t:ok(not EA.Lives(npc({ maxLevel = 0 }), true), "no level")
    t:ok(not EA.Lives(npc({ spawns = { [1] = { { 1, 1 } }, [2] = { { 1, 1 } }, [3] = { { 1, 1 } }, [4] = { { 1, 1 } } } }), true), "in four zones")
    t:ok(EA.Hostile(1, "AH", "Horde"), "an enemy of every player"); t:ok(EA.Hostile(4, nil, "Horde"), "of the Horde")
    t:ok(not EA.Hostile(4, nil, "Alliance"), "not of the Alliance"); t:ok(not EA.Hostile(0, nil, "Horde"), "neutral")
    t:ok(not EA.Hostile(nil, "H", "Horde"), "no template: friendly by its mark"); t:ok(EA.Hostile(nil, nil, "Horde"), "nor a mark: hostile")
    t:ok(EA.IsElite(1) and EA.IsElite(2) and EA.IsElite(3) and not EA.IsElite(0) and not EA.IsElite(4) and not EA.IsElite(nil), "ranks")
end)
ns:Register("test", "elite areas: the count is of what's within reach of the spot", function(t)
    local grid = EA.Grid(0)
    local a, b = kind("A", 30, 31, true), kind("B", 30, 30, false)
    EA.Put(grid, a, 100, 100); EA.Put(grid, a, -30, 0); EA.Put(grid, a, 0, EA.NEAR - 1); EA.Put(grid, b, 0, -EA.NEAR); EA.Put(grid, b, 0, EA.NEAR + 1)
    local n = {}
    for _, k in ipairs(EA.Count(grid, 0, 0)) do n[k.name] = k.n end
    t:eq(n.A, 2, "two of A"); t:eq(n.B, 1, "one of B")
    t:eq(#EA.Count(grid, 5000, 5000), 0, "nobody far off")
end)
ns:Register("test", "elite areas: a step goes by its easiest spot, and one not counted yet isn't judged", function(t)
    t:eq(EA.Step({ reef() }, 37).state, "among", "one spot, among them")
    t:eq(EA.Step({ reef(), {} }, 37).state, "some", "a safe one too")
    t:eq(EA.Step({ {}, {} }, 37).state, "clear", "none")
    t:eq(EA.Step({ reef(), false }, 37).state, "unknown", "not counted yet")
end)
ns:Register("test", "elite areas: alone the step is held by the kill steps' own rule, and says why and until when", function(t)
    local g = step("629:1")
    local s = EA.Step({ reef() }, 37)
    local c, held = EA.Dress(g, s, nil, opts({ level = 38 }))
    t:ok(held, "held")
    t:eq(c.heldAt, s.v.top + ns.quests.ELITE_SOLO_ABOVE, "the kill steps' level")
    t:ok(c.blockedBy:find("among elites (Saltscale", 1, true) and c.blockedBy:find("in a group", 1, true), c.blockedBy)
    t:ok(c.text:find("(elites)", 1, true), c.text)
    t:ok(text(c):find("Saltscale Oracle (36-37)", 1, true), "its tooltip names them with levels: " .. text(c))
    t:ok(g.blockedBy == nil and g.text:find("elites") == nil and #g.details == 1, "the source's own step is as it was")
    local free, h2 = EA.Dress(g, s, nil, opts({ level = c.heldAt }))
    t:ok(free == g and not h2, "at that level it's an ordinary step")
end)
ns:Register("test", "elite areas: in a group, with the setting off, or picked by you it stays, with the warning", function(t)
    local s = EA.Step({ reef() }, 37)
    for _, o in ipairs({ { group = true }, { hold = false }, { picked = true }, { stay = true }, { door = true } }) do
        o.level = 37
        local c, held = EA.Dress(step("629:1"), s, nil, opts(o))
        t:ok(not held and not c.blockedBy, "on the route: " .. tostring(next(o)))
        t:ok(c.amongElites ~= nil and c.text:find("(elites)", 1, true), "and it says so")
    end
end)
ns:Register("test", "elite areas: alone, a step's spots among elites are left out when it has safe ones", function(t)
    local far = { map = 1434, cont = 0, wx = 900, wy = 0 }
    local g = step("9:1"); g.points[2] = far
    local s = EA.Step({ reef(), {} }, 37)
    local c, held = EA.Dress(g, s, nil, opts({ level = 37 }))
    t:ok(not held, "not held"); t:eq(#c.points, 1, "one spot left"); t:ok(c.points[1] == far, "the safe one")
    t:eq(#g.points, 2, "the source's step keeps both")
    t:ok(EA.Dress(g, s, nil, opts({ level = 37, group = true })) == g, "in a group nothing changes")
end)
ns:Register("test", "elite areas: a step you died at says so, and isn't sent again alone at that level", function(t)
    local d = { name = "Saltscale Hunter", mob = 36, me = 39, n = 2 }   -- (39 is high enough for them: EliteDeaths.lua)
    local clear = EA.Step({ {} }, 37)
    local c, held = EA.Dress(step("629:1"), clear, d, opts())
    t:ok(held, "held, though the data shows nobody there"); t:eq(c.heldAt, 40, "until the next level")
    t:ok(c.blockedBy:find("you died here twice to Saltscale Hunter (36, elite)", 1, true), c.blockedBy)
    local on, h2 = EA.Dress(step("629:1"), clear, d, opts({ level = 40 }))
    t:ok(not h2 and text(on):find("You died here twice to Saltscale Hunter", 1, true), "a level later it's back, and still says so")
    t:ok(not select(2, EA.Dress(step("629:1"), clear, d, opts({ picked = true }))), "picked by you, it stays")
    t:ok(select(2, EA.Dress(step("629:1"), EA.Step({ reef() }, 37), d, opts({ stay = true }))), "being near it doesn't keep it after a death")
end)
ns:Register("test", "elite areas: which step you died at", function(t)
    t:eq(EA.DiedAt({ { key = "a", yards = 150, among = true }, { key = "b", yards = 20 } }), "a", "the first, among elites, from further off")
    t:eq(EA.DiedAt({ { key = "a", yards = 150 }, { key = "b", yards = 60 }, { key = "c", yards = 20 } }), "c", "else the nearest")
    t:eq(EA.DiedAt({ { key = "a", yards = 400, among = true }, { key = "b" } }), nil, "on the way to none")
end)
ns:Register("test", "elite areas: the warning comes on the way, once, and not when it's no danger", function(t)
    local v = EA.Judge(reef(), 37)
    local function now(more)
        local i = { yards = EA.AHEAD - 50, said = false, fight = false, level = 37, at = EA.SoloAt(v), n = 1, top = v.top }
        for k, x in pairs(more or {}) do i[k] = x end
        return EA.WarnNow(i)
    end
    t:ok(EA.AHEAD > EA.NEAR, "said before you're among them")
    t:ok(now(), "on the way"); t:ok(not now({ yards = EA.AHEAD + 1 }), "not from far off")
    t:ok(not now({ said = true }), "once a visit"); t:ok(not now({ fight = true }), "not in a fight")
    t:ok(not now({ level = 45 }), "not far above them"); t:ok(not now({ n = 4 }), "not with a group")
    t:ok(now({ n = 2, level = v.top - 1 }) and not now({ n = 2, level = v.top }), "two of you, by level")
    local line = EA.Warning(v, 1, false)
    t:ok(line:find("^Elites ahead: Saltscale Warrior %(35%-36%)") and line:find("Hard alone.", 1, true), line)
end)
ns:Register("test", "elite areas: the warning is said for the first step only, and again on a new visit", function(t)
    local N, said = ns.nav, {}
    local v = EA.Judge(reef(), 60)
    v.top = 200   -- (above you, whoever runs this)
    local g = step("629:1", { amongElites = v })
    local me = { map = 1434, cont = 0, wx = 1000, wy = 0 }
    with(N, "current", { goal = g }, function() with(N, "PlayerPos", function() return me end, function()
    with(ns, "InFight", function() return false end, function() with(EA, "WarnNow", function(i) return not i.said and i.yards <= EA.AHEAD end, function()
    with(EA, "Say", function(l) said[#said + 1] = l end, function()
        EA._Forget()
        EA.Look(); t:eq(#said, 0, "far off: nothing")
        me.wx = 200; EA.Look(); EA.Look(); t:eq(#said, 1, "on the way: once")
        me.wx = 10; EA.Look(); t:eq(#said, 1, "not again among them")
        me.wx = 2000; EA.Look(); me.wx = 200; EA.Look(); t:eq(#said, 2, "another visit: again")
        g.amongElites = nil; EA._Forget(); EA.Look(); t:eq(#said, 2, "an ordinary step: nothing")
    end) end) end) end) end)
    EA._Forget()
end)
ns:Register("test", "elite areas: in the route's list the whole quest waits, and other steps don't", function(t)
    local me = UnitLevel("player")
    local high = { kind("A", me + 1, me + 1, true, 4), kind("B", me + 1, me + 1, true, 4) }
    if IsInGroup and IsInGroup() then t:ok(true, "in a group: nothing is held") return end
    local function list()
        return { step("900001:1", { level = me, points = { { map = 1434, cont = 0, wx = 1, wy = 1 } } }),
            step("900001:2", { level = me, points = { { map = 1434, cont = 0, wx = 5000, wy = 1 } } }),
            step("900002:1", { level = me, points = { { map = 1434, cont = 0, wx = 9000, wy = 1 } } }),
            step("900003:1", { level = me, mobIds = { 1 }, points = { { map = 1434, cont = 0, wx = 20000, wy = 1 } } }) }
    end
    local src = list()
    local first = src[1]
    route(src, { high, nil, nil, high }, {}, function(out)
        t:ok(out[1].blockedBy ~= nil and out[1].heldWhy == "elites", "among elites: held")
        t:ok(out[2].blockedBy ~= nil and out[2].blockedBy:find("waits", 1, true), "its quest's other objective waits too")
        t:ok(not out[3].blockedBy, "another quest doesn't")
        t:ok(not out[4].blockedBy and out[4].amongElites == nil, "a step with a mob of its own is Goals.lua's")
        t:ok(first.blockedBy == nil, "the source's step is as it was")
    end)
    route(list(), { high }, { picked = { ["900001:1"] = true } }, function(out)
        t:ok(not out[1].blockedBy and out[1].amongElites ~= nil, "picked by you: on the route, with the warning")
    end)
    route(list(), { high }, { hold = false }, function(out) t:ok(not out[1].blockedBy and out[1].amongElites ~= nil, "the setting off: the same") end)
end)
ns:Register("test", "elite areas: what waits behind a held step says why", function(t)
    local N = ns.nav
    local held = EA.Dress(step("629:1"), EA.Step({ reef() }, 37), nil, opts({ level = 37 }))
    local blocked = { held }
    N.HoldTurnIns({ step("629:done", { kind = "turnin", deps = { "629:1" }, finished = nil }) }, blocked)
    t:eq(#blocked, 2, "the hand-in waits with it")
    t:ok(tostring(blocked[2] and blocked[2].blockedBy):find("among elites", 1, true), "and says so: " .. tostring(blocked[2] and blocked[2].blockedBy))
end)
ns:Register("test", "elite areas: Flow Quest Log says a quest waits among elites", function(t)
    local long, short = ns.questReview.HeldWords({ heldAt = 40, heldWhy = "elites" })
    t:ok(long:find("among elites", 1, true) and long:find("40", 1, true), long); t:ok(short:find("among elites", 1, true), short)
end)
ns:Register("test", "elite areas: mobs you meet that the quest data doesn't have are kept, each place once", function(t)
    local store = {}
    local function near(a, b) return math.abs(a.x - b.x) < 0.01 end
    local function met(x, level, elite) return EA.Keep(store, { id = 5, name = "New One", level = level, elite = elite, new = true, map = 1, x = x, y = 0 }, near, 9) end
    t:ok(met(0.5, 30, true), "the first is news"); t:ok(not met(0.5, 30, true), "the same again isn't")
    t:ok(met(0.6, 32, true), "another place is")
    t:eq(#store[5].spots, 2, "two places"); t:eq(store[5].min, 30, "from"); t:eq(store[5].max, 32, "to"); t:ok(store[5].elite, "elite")
    local list = { a = { at = 1 }, b = { at = 3 }, c = { at = 2 } }
    EA.Trim(list, 2)
    t:ok(list.a == nil and list.b and list.c, "the oldest goes first")
end)
ns:Register("test", "elite areas: the diagnostics name each step judged, its mobs and the verdict", function(t)
    local s = EA.Step({ reef() }, 37)
    local line = EA.Line({ key = "629:1", text = "The Vile Reef", s = s, held = 40 })
    t:ok(line:find("11 of 18", 1, true) and line:find("Saltscale Warrior 35-36 x4", 1, true) and line:find("held until level 40", 1, true), line)
    t:runs("the section", EA.Lines)
end)
ns:Register("test", "elite areas: a new spot is counted from the quest data, and one among elites is kept over a reload", function(t)
    local N, Q = ns.nav, ns.quests
    local function many(n) local out = {}; for i = 1, n do out[i] = { 50, 50 + i / 10 } end return out end
    local npcs = {
        [1] = { name = "Reef Hunter", minLevel = 35, maxLevel = 36, rank = 1, spawns = { [9001] = many(3) } },
        [2] = { name = "Reef Oracle", minLevel = 36, maxLevel = 37, rank = 1, spawns = { [9001] = many(3) } },
        [3] = { name = "Guard", minLevel = 55, maxLevel = 55, rank = 1, friendlyToFaction = "AH", spawns = { [9001] = many(9) } },
    }
    local pt, off = { map = 7, cont = 0, wx = 50, wy = 50 }, { map = 7, cont = 0, wx = 9000, wy = 50 }
    with(EA, "byArea", {}, function() with(EA, "grids", {}, function() with(EA, "waiting", {}, function() with(EA, "facts", {}, function()
    with(EA, "Start", function() end, function() with(EA, "judged", {}, function() with(ns.db.nav, "eliteSpots", {}, function()
    with(ns.db.nav, "eliteMet", {}, function() with(ns.db.nav, "eliteDeaths", nil, function()
    with(EA, "AreasOf", function(map) return map == 7 and { 9001 } or nil end, function()
    with(Q, "QuestieGet", function(_, _, id) return npcs[id] end, function()
    with(N, "ToWorld", function(_, _, x, y) return 0, x * 100, y * 100 end, function()
        for id, npc in pairs(npcs) do EA.Offer(id, npc) end
        t:eq(#(EA.byArea[9001] or {}), 2, "the guard isn't one of them")
        local function list() return { step("900001:1", { points = { pt } }), step("900002:1", { points = { off } }) } end
        local out = EA.Apply(list())
        t:ok(not out[1].blockedBy, "not known yet: an ordinary step")
        t:ok(EA.waiting[7] ~= nil, "and it's asked for")
        t:ok(EA.Work(function() end), "some have elites near")
        t:ok(next(EA.waiting) == nil, "all counted")
        t:eq(EA.Judge(EA.facts[EA.SpotKey(pt)]).elite, 6, "six round the first")
        t:eq(#EA.facts[EA.SpotKey(off)], 0, "none round the second")
        t:ok(ns.db.nav.eliteSpots[EA.SpotKey(pt)] ~= nil and ns.db.nav.eliteSpots[EA.SpotKey(off)] == nil, "only the first is kept")
        EA.facts, EA.grids = {}, {}   -- (as after a reload)
        EA.Apply(list())
        t:eq(EA.judged[1].s.state, "among", "known at once after a reload")
        t:eq(EA.judged[2].s.state, "unknown", "the other is counted again")
    end) end) end) end) end) end) end) end) end) end) end) end)
end)
ns:Register("test", "click: a step held among elites can be put on your route from its menu", function(t)
    local N, picked, asked = ns.nav, nil, nil
    local held = EA.Dress(step("629:1"), EA.Step({ reef() }, 37), nil, opts({ level = 37 }))
    t:ok(not N.CustomStepItem(held, true).disabled, "its entry isn't grey")
    t:ok(N.CustomStepItem(step("5:1", { blockedBy = "needs Mining" }), true).disabled, "one that can't be done yet stays grey")
    with(N, "Select", function(_, key) picked = key return true end, function()
    with(N, "RequestCollect", function(why) asked = why end, function()
        t:runs("the click", N.CustomStep, held, true)
    end) end)
    t:eq(picked, "629:1", "picked"); t:ok(asked ~= nil, "and the steps are gathered again, so it comes back")
end)
ns:Register("test", "elite areas: picking one step of a quest among elites isn't undone by its other steps", function(t)
    if IsInGroup and IsInGroup() then t:ok(true, "in a group: nothing is held") return end
    local me = UnitLevel("player")
    local high = { kind("A", me + 1, me + 1, true, 4), kind("B", me + 1, me + 1, true, 4) }
    route({ step("900001:1", { level = me, points = { { map = 1434, cont = 0, wx = 1, wy = 1 } } }),
        step("900001:2", { level = me, points = { { map = 1434, cont = 0, wx = 5000, wy = 1 } } }) }, { high, high },
        { picked = { ["900001:1"] = true } }, function(out)
            t:ok(not out[1].blockedBy, "the one you picked stays"); t:ok(out[2].blockedBy ~= nil, "the other waits")
        end)
end)
