-- Self-tests: "Finish each zone before leaving it" does one zone at a time, and what you started before new quests
-- (Nav/FinishZone.lua), and the line as you leave quests behind (Nav/Leaving.lua).
-- Zones are made-up map numbers, and a map is its own zone here. A test starts with the setting off and no zone being
-- finished (the testAsides "finish zone" and "finish zone saved").
local _, ns = ...

local with = ns.tests.With
local function standIns(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() standIns(list, fn, i + 1) end)
end
local dist = ns.api.Dist

local VALE, DESERT, HILLS, COAST, CITY = 990001, 990002, 990003, 990004, 990005
local NAMES = { [VALE] = "The Vale", [DESERT] = "The Desert", [HILLS] = "The Hills", [COAST] = "The Coast", [CITY] = "The City" }
local function same(map) return map end
local function step(key, zone, cont, wx, wy, more)
    local g = { key = key, text = key, title = key, weight = 1, provider = key:find("^pickup:") and "pickups" or key:find("^%d") and "questie" or "errands",
        points = { { map = zone, cont = cont, wx = wx, wy = wy } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function keysOf(list) local out = {} for i, g in ipairs(list) do out[i] = g.key end table.sort(out) return table.concat(out, " ") end
local function setOf(set) local out = {} for k in pairs(set or {}) do out[#out + 1] = k end table.sort(out) return table.concat(out, " ") end
local function straight(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end
local function tally(list, held, o)
    local base = { zoneOf = same, cont = 1, crosses = { [0] = true } }
    for k, v in pairs(o or {}) do base[k] = v end
    local known = {}
    for _, g in ipairs(list) do known[g.key] = g end
    for _, g in ipairs(held or {}) do known[g.key] = g end
    return ns.finishZone.Tally(list, known, held, base)
end
local ALL = { [VALE] = true, [DESERT] = true, [HILLS] = true, [COAST] = true }

-- The player's evening, in short: in the city on continent 1, the hearthstone set in the Vale on continent 0.
local ME = { cont = 1, wx = 0, wy = 0, map = CITY }
local function evening()
    return {
        step("cross:0", CITY, 1, 0, 0, { toCont = 0, waits = 40, cast = { kind = "hearth" }, land = { cont = 0, wx = 0, wy = 0, map = VALE } }),
        step("1:1", VALE, 0, 100, 0), step("1:done", VALE, 0, 0, 50, { deps = { "1:1" } }),
        step("2:1", VALE, 0, 200, 0), step("3:done", VALE, 0, 300, 0, { finished = true }),
        step("4:done", COAST, 1, 3000, 0, { finished = true }),
        step("5:1", HILLS, 0, 9000, 0),
        step("6:done", DESERT, 1, 1500, 0, { deps = { "6:1" } }), step("6:1", HILLS, 0, 9100, 0),
        step("pickup:11", DESERT, 1, 1200, 0), step("pickup:12", DESERT, 1, 1300, 0), step("pickup:13", COAST, 1, 2900, 0),
        step("pickup:14", VALE, 0, 50, 0),
    }
end
local function held() return { step("7:1", VALE, 0, 0, 0, { blockedBy = "elite", heldWhy = "elite", heldAt = 46 }), step("7:done", VALE, 0, 0, 0, { heldAt = 46 }) } end

ns:Register("test", "finish zone: what can be done now, zone by zone", function(t)
    local r = tally(evening(), held())
    t:eq(r[VALE].n, 3, "three quests of yours in the Vale, each counted once")
    t:eq(r[VALE].finished, 1, "one of them ready to hand in")
    t:eq(r[VALE].hard, 1, "and one too hard for now")
    t:eq(r[VALE].new, 1, "one new")
    t:eq(tally({ step("pickup:14", VALE, 0, 50, 0, { level = 5 }) }, nil, { level = 40 })[VALE].new, 0, "a grey one isn't worth staying for")
    t:ok(not r[DESERT] or r[DESERT].n == 0, "a hand-in whose objective is in another zone isn't to do in its own yet")
    t:eq(r[HILLS].n, 2, "it counts where the objective is")
    r = tally(evening(), held(), { crosses = {} })
    t:eq(r[VALE], r[VALE] and r[VALE].n == 0 and r[VALE] or nil, "over a sea with no crossing on the route nothing can be done now")
    local list = { step("1:1", VALE, 1, 0, 0, { deps = { "pickup:9" } }) }
    r = tally(list, { step("pickup:9", VALE, 1, 0, 0, { blockedBy = "level 60 quest" }) })
    t:ok(not r[VALE] or r[VALE].n == 0, "one that waits for a held step can't be done now")
    r = tally({ step("1:1", VALE, 1, 0, 0, { optional = true }), step("2:1", VALE, 1, 0, 0) }, nil, { skip = { [2] = true } })
    t:ok(not r[VALE] or r[VALE].n == 0, "nor an optional step, nor a quest the route leaves out")
end)

ns:Register("test", "finish zone: the one you're in, else the one done soonest, and it stays until nothing is left", function(t)
    local FZ = ns.finishZone
    local function r(zone, n, new) return { zone = zone, n = n, new = new or 0, ids = {}, spots = {} } end
    local rows = { [VALE] = r(VALE, 7), [HILLS] = r(HILLS, 3), [DESERT] = r(DESERT, 0, 8), [COAST] = r(COAST, 1) }
    local far = { [VALE] = 200, [HILLS] = 7000, [COAST] = 3000 }
    local function choose(o)
        local base = { ticked = function(z) return ALL[z] == true end, city = function(z) return z == CITY end, cost = function(row) return far[row.zone] end }
        for k, v in pairs(o) do base[k] = v end
        local zone, why = FZ.Choose(rows, base)
        return zone, why
    end
    t:eq(choose({ here = CITY }), COAST, "one quest 3,000 yards off is done sooner than seven right here")
    far[COAST] = 6000
    t:eq(choose({ here = CITY }), VALE, "but not any distance for it")
    far[VALE] = 9000
    t:eq(choose({ here = CITY, saved = VALE }), VALE, "the one being finished stays, whatever the way")
    t:eq(choose({ here = DESERT, saved = VALE }), VALE, "a zone with only new quests never takes over")
    t:eq(choose({ here = HILLS, saved = VALE }), VALE, "passing through another doesn't change it")
    t:eq(choose({ here = HILLS, saved = VALE, settled = true }), HILLS, "staying in one of yours does")
    t:eq(choose({ here = HILLS, saved = VALE, settled = true, errand = true }), VALE, "not on an errand")
    rows[VALE] = r(VALE, 0, 2)
    t:eq(choose({ here = VALE, saved = VALE }), VALE, "yours done: the new ones where you are are its too")
    t:eq(choose({ here = VALE, saved = VALE, ticked = function() return false end }), COAST, "not in a zone you didn't tick")
    t:eq(choose({ here = CITY, saved = VALE }), COAST, "they don't call you back")
    rows[VALE] = r(VALE, 0); rows[VALE].hard = 2
    t:eq(choose({ here = VALE, saved = VALE }), COAST, "only hard ones left: the next zone")
    t:eq(choose({ here = CITY, heading = HILLS }), HILLS, "none yet: the one you're on your way to")
    -- What you started counts the same in a zone you didn't tick.
    local other = 990009
    rows[other], far[other] = r(other, 1), 500
    t:eq(choose({ here = CITY }), other, "one you didn't tick, nearer, comes first")
    -- The next one the route has shown stays the next, unless another is done much sooner.
    far[COAST] = 1000
    t:eq(choose({ here = CITY, next = { COAST, other } }), COAST, "1,840 yards' worth against 1,340: the one it said")
    far[COAST] = 6000
    t:eq(choose({ here = CITY, next = { COAST, other } }), other, "6,840 against it: no")
    t:eq(choose({ here = CITY, saved = COAST, next = { COAST, other } }), COAST, "and never before the one being finished is done")
    rows[HILLS], rows[COAST], rows[other] = nil, nil, nil
    t:eq(choose({ here = CITY }), nil, "nothing of yours to do: none")
    t:eq(choose({ here = DESERT }), DESERT, "but the new ones where you are, in a zone you ticked")
end)

ns:Register("test", "finish zone: one setting where there were three, and what you had is kept", function(t)
    local function one(nav) ns.finishZone.OneSetting(nav); return nav end
    local nav = one({ areaFirst = true, zoneFirst = false })
    t:ok(nav.zonesFirst == true and nav.areaFirst == nil and nav.zoneFirst == nil, "the area first: on")
    nav = one({ zoneFirst = false })
    t:ok(nav.zonesFirst == nil and nav.zoneFirst == false, "not held in the zone you're in: still not")
    nav = one({ zoneFirst = true, zonesFirst = true })
    t:ok(nav.zonesFirst == true and nav.zoneFirst == nil, "on stays on")
    t:eq(next(one({})), nil, "nothing chosen: nothing set")
end)

ns:Register("test", "finish zone: a change of zone says from which, to which, what was left and why", function(t)
    local FZ, N = ns.finishZone, ns.nav
    local s = { zone = VALE }
    local rows = { [VALE] = { n = 1, hard = 1, new = 2, ids = { [5] = true }, hardIds = { [7] = true } } }
    with(N, "ZoneNameOf", function(z) return NAMES[z] end, function()
        with(ns, "Log", function() end, function()
            FZ.Changed(s, HILLS, "here", rows)
            t:eq(s.changes[1].line, "finishing The Hills after The Vale (left there: 1 to do now, 1 too hard for now [5, 7], 2 new): " .. FZ.WHY.here, "the line")
            FZ.Changed(s, COAST, "soonest", rows, true)
            t:eq(s.changes[1].line, "finishing The Coast after The Hills (nothing of yours left there): you changed your zones; " .. FZ.WHY.soonest, "done there, and your own change")
            for _ = 1, FZ.CHANGES + 2 do FZ.Changed(s, VALE, "here", rows) end
        end)
    end)
    t:eq(#s.changes, FZ.CHANGES, "the last ones are kept")
    t:ok(s.zone == VALE and s.why == "here", "and it's the zone now")
end)

ns:Register("test", "finish zone: what you started comes before new quests elsewhere, with its exceptions", function(t)
    local FZ = ns.finishZone
    local list = evening()
    list[#list + 1] = step("8:1", VALE, 0, 10, 0, { deps = { "pickup:12" } })
    local function hold(may, busy)
        local kept, waits, _, let = FZ.HoldNew(list, { zone = VALE, may = may, zoneOf = function(g) return g.points[1].map end,
            busy = function(z) return (busy or {})[z] == true end })
        t:eq(#kept + #waits, #list, "every step is in one of the two")
        return keysOf(waits), let
    end
    local waits, let = hold()
    t:eq(waits, "pickup:11 pickup:13", "new ones elsewhere wait; not the zone's own, nor one a quest in your log needs")
    t:eq(let[1] and let[1].rule, "need", "and why that one doesn't is kept")
    t:eq(hold(nil, { [COAST] = true }), "pickup:11", "nor where something of yours is under way")
    for _, rule in ipairs({ "class", "run", "pick", "going", "beside" }) do
        waits, let = hold(function(g) return g.key == "pickup:11" and rule or nil end)
        t:eq(waits, "pickup:13", "nor for: " .. FZ.RULES[rule])
        t:eq(let[1].rule, rule, "said so")
    end
end)

ns:Register("test", "finish zone: its steps first, what lies on the way isn't passed by", function(t)
    local FZ = ns.finishZone
    local me = { cont = 1, wx = 0, wy = 0, map = HILLS }
    local list = {
        step("1:1", VALE, 1, 5000, 0), step("pickup:2", VALE, 1, 5100, 0),
        step("3:done", DESERT, 1, 2500, 700, { finished = true }), step("4:done", DESERT, 1, 2500, 4000, { finished = true }),
        step("5:1", DESERT, 1, 2500, 400), step("6:1", DESERT, 1, 2500, 1500), step("7:1", HILLS, 1, -900, 0),
        step("pickup:8", HILLS, 1, 400, 0), step("vendor", COAST, 1, 900, 900), step("vendor2", DESERT, 1, 3000, 900), step("9:1", COAST, 0, 0, 0),
    }
    local function split(o)
        local base = { zone = VALE, here = HILLS, me = me, zoneOf = same, ticked = function(z) return z == VALE or z == DESERT end, way = straight,
            stays = function() return false end, never = function() return false end }
        for k, v in pairs(o or {}) do base[k] = v end
        return FZ.Split(list, base)
    end
    local here, away, along = split()
    t:eq(setOf(here), "1:1 pickup:2", "the zone's own steps hold you")
    t:eq(setOf(along), "3:done 5:1", "a finished quest and a started one that cost little more are on the way")
    t:eq(setOf(away), "4:done 6:1 9:1 pickup:8 vendor", "the rest waits; not yours where you stand, nor an errand in one of your zones")
    here, away = split({ stays = function(key) return key == "6:1" end })
    t:ok(here and not away["6:1"], "a step you're on your way to stays")
    local _, _, still = split({ me = { cont = 1, wx = 0, wy = 0, map = HILLS }, was = { ["6:1"] = true }, way = function(a, b) return straight(a, b) * 0.99 end })
    t:ok(still["6:1"], "one that was on the way stays that until it costs half as much again")
    t:eq(split({ zone = COAST }), nil, "a zone over the sea holds nothing here: its crossing does the waiting")
end)

-- The whole of it, as the route is made: N:Collect's part, the crossing's and N:Options'.
local TICKED = { [VALE] = true, [DESERT] = true, [HILLS] = true }
local function live(o, fn)
    local N = ns.nav
    local nav = ns.db.nav
    local keepOn = nav.zonesOn
    nav.zonesOn, nav.zonesFirst = TICKED, o.off ~= true
    N.plan = nil
    local ok, err = pcall(standIns, {
        { N, "PlayerPos", function() return o.me or ME end }, { N, "ZoneOf", same }, { N, "ZoneNameOf", function(z) return NAMES[z] end },
        { N, "IsCity", function(z) return z == CITY end }, { N, "CityQuestLeadsTo", function(g) return o.leads and o.leads[g.key] or {} end },
        { ns.quests, "QuestieGet", function() return nil end }, { ns.quests, "handOver", {} }, { ns.flowPlan, "Wants", function() return false end },
        { ns.leanLog, "ForNext", function(id) return o.run == id end }, { ns.crossings, "OnwardFn", function() return function(a, b) return { yards = straight(a, b), how = "foot" } end end },
        { ns.finishZone, "Own", function() return o.own end }, { ns.crossings, "List", function() return o.list or {} end }, { N, "RequestCollect", function() end },
    }, fn)
    nav.zonesOn = keepOn
    if not ok then error(err, 0) end
end

ns:Register("test", "finish zone: the evening with 27 quests: your own first, not eight new ones, on both continents", function(t)
    local FZ = ns.finishZone
    live({}, function()
        local kept, waits = FZ.Hold(evening(), {}, held(), {})
        t:eq(FZ.now and FZ.now.zone, VALE, "the Vale: a hearthstone away, three quests")
        t:eq(keysOf(waits), "pickup:11 pickup:12", "every new quest where nothing of yours is under way waits")
        t:eq(waits[1].blockedBy, "waits: The Vale first", "and says for what")
        t:eq(waits[1].leanHeld, "zone", "listed with the new quests for later")
        t:ok(#kept == #evening() - 2, "nothing else left the route")
        local area = FZ.Area(kept, ME, CITY, true)
        t:eq(area.here, nil, "over the sea it holds nothing here")
        t:eq(area.note, "Finishing The Vale: 3 quests to go, 1 too hard for now, then The Coast", "the Flow Router's line")
        local text = table.concat(FZ.Lines(), "\n")
        t:ok(text:find("The Desert: 11, 12", 1, true) and text:find("done with soonest", 1, true), "the diagnostics say which were held, and why this zone")
        t:ok(FZ.TipLine(VALE):find("Being finished now", 1, true) and FZ.TipLine(HILLS):find("after The Vale", 1, true), "and the zones' tooltips")
        t:eq(FZ.Left(VALE), 3, "what you'd leave behind")
        -- All its steps left out by what the route is set to go for: it doesn't keep you.
        FZ.After({ step("5:1", HILLS, 0, 9000, 0), step("6:1", HILLS, 0, 9100, 0) })
        FZ.Hold(evening(), {}, held(), {})
        t:eq(FZ.now.zone, HILLS, "a zone whose steps the route leaves out isn't finished")
    end)
    -- A login: the first gathering has no crossing on it yet, and the zone over the sea stays the one being finished.
    live({}, function()
        local none = evening()
        table.remove(none, 1)
        FZ.gone, FZ.sure, ns.db.nav.finishing = nil, nil, { zone = VALE, why = "soonest", at = 1 }
        FZ.Hold(none, {}, held(), {})
        t:eq(FZ.now.zone, VALE, "no crossing known yet: it stays")
        FZ.Hold(none, {}, held(), {})
        t:eq(FZ.now.zone, COAST, "none on the route after that: what can be done on this side")
    end)
    live({ off = true }, function()
        FZ.Hold(evening(), {}, held(), {})
        local list = evening()
        local kept, waits = FZ.Hold(list, {}, held(), {})
        t:ok(kept == list and #waits == 0 and FZ.now == nil, "the setting off: nothing changes")
        t:eq(FZ.Area(list, ME, CITY, true), nil, "not the order")
        t:ok(ns.wholeWay.order and ns.wholeWay.order.head == nil, "but the way over the sea is known all the same")
    end)
    live({ own = "your plan" }, function()
        local list = evening()
        t:ok(FZ.Hold(list, {}, held(), {}) == list and FZ.Area(list, ME, CITY, true) == nil, "a plan, Auto or your custom route goes before it")
    end)
end)

ns:Register("test", "finish zone: what's picked, for the class or the next dungeon, or right here for the zone stays", function(t)
    local FZ = ns.finishZone
    live({ run = 13, leads = { ["pickup:21"] = { [VALE] = true }, ["pickup:22"] = { [DESERT] = true } } }, function()
        local list = evening()
        list[#list + 1] = step("pickup:21", CITY, 1, 100, 0)
        list[#list + 1] = step("pickup:22", CITY, 1, 100, 0)
        list[#list + 1] = step("pickup:23", CITY, 1, 900, 0, { classQuest = "Bear Form" })
        local _, waits = FZ.Hold(list, {}, {}, { ["pickup:11"] = true })
        t:eq(keysOf(waits), "pickup:12 pickup:22", "only those that nothing speaks for wait")
    end)
    live({}, function()
        ns.nav.trip = { key = "pickup:12" }
        local _, waits = FZ.Hold(evening(), {}, {}, {})
        ns.nav.trip = nil
        t:eq(keysOf(waits), "pickup:11", "the one you took a flight for stays")
    end)
    live({}, function()
        local _, waits = FZ.Hold({ step("pickup:11", DESERT, 1, 1200, 0), step("pickup:14", VALE, 1, 50, 0) }, {}, held(), {})
        t:eq(#waits, 0, "nothing you started can be done: new quests are on the route")
    end)
end)

ns:Register("test", "finish zone: away on an errand, and back to it", function(t)
    local FZ = ns.finishZone
    local list = { step("1:1", VALE, 1, 0, 0), step("5:1", HILLS, 1, 4000, 0), step("vendor", HILLS, 1, 4100, 0) }
    local there = { cont = 1, wx = 4050, wy = 0, map = HILLS }
    local function go(first)
        live({ me = { cont = 1, wx = 10, wy = 0, map = VALE } }, function() FZ.Look(VALE, false, 10) FZ.Hold(list, {}, {}, {}) end)
        t:eq(FZ.now.zone, VALE, "the Vale is being finished")
        live({ me = there }, function()
            ns.nav.plan = { { goal = first, point = first.points[1] } }
            FZ.Look(HILLS, false, 100)
            FZ.Look(HILLS, false, 100)
            FZ.stay.at = GetTime() - 1000
            ns.nav.plan = nil
            FZ.Hold(list, {}, {}, {})
        end)
        return FZ.now.zone
    end
    t:eq(go(list[3]), VALE, "a long stop at the vendor's: it's still the Vale")
    local here, away = FZ.Split(list, { zone = VALE, here = HILLS, me = there, zoneOf = same, ticked = function() return true end, way = straight,
        stays = function() return false end, never = function() return false end })
    t:ok(not here or here["1:1"] and not away["vendor"], "and the route goes back to it")
    FZ.Look(VALE, false, 200)
    t:eq(ns.db.nav.finishing.errand, nil, "back in it, the errand is over")
    FZ.now, FZ.stood, ns.db.nav.finishing = nil, nil, {}
    t:eq(go(list[2]), HILLS, "gone for good and staying: the zone you're in")
    -- (26.53.291) Your own hearthstone took you there, with a craft at hand next: no errand, and no minute to wait.
    FZ.now, FZ.stood, ns.db.nav.finishing = nil, nil, {}
    live({ me = { cont = 1, wx = 10, wy = 0, map = VALE } }, function() FZ.Look(VALE, false, 10) FZ.Hold(list, {}, {}, {}) end)
    live({ me = there }, function()
        ns.nav.plan = { { goal = { key = "craft:x", anywhere = true, points = {} }, point = {} } }
        ns.carried.own = { zone = HILLS, since = time() }
        FZ.Look(HILLS, false, GetTime())
        t:eq(ns.db.nav.finishing.errand, nil, "no errand")
        ns.nav.plan = nil
        FZ.Hold(list, {}, {}, {})
        t:eq(FZ.now.zone, HILLS, "the zone you brought yourself to, at once")
        ns.carried.own = nil
    end)
end)

ns:Register("test", "leaving a zone: how many quests you leave, once a departure", function(t)
    local L, FZ, N = ns.leaving, ns.finishZone, ns.nav
    local said = {}
    local vendor = step("vendor", COAST, 1, 9000, 0)
    live({ me = { cont = 1, wx = 0, wy = 0, map = VALE } }, function()
        with(ns, "Print", function(_, s) said[#said + 1] = s end, function()
            FZ.Hold({ step("1:1", VALE, 1, 0, 0), step("2:1", VALE, 1, 10, 0) }, {}, {}, {})
            L.ground = { zone = VALE, cont = 1, wx = 0, wy = 0 }
            L.Depart("flight", { zone = VALE, cont = 1, wx = 4000, wy = 0 })
            L.Depart("flight", { zone = HILLS, cont = 1, wx = 1500, wy = 0 })
            t:eq(#said, 0, "a flight in the zone, or a short one: nothing")
            L.Depart("cast", { zone = CITY, cont = 0, wx = 0, wy = 0 })
            t:eq(said[1], "Leaving The Vale with 2 quests you can do now.", "the hearthstone")
            L.Depart("cast", { zone = CITY, cont = 0, wx = 0, wy = 0 })
            L.Depart("crossing", nil)
            t:eq(#said, 1, "once a departure")
            L.gone = nil
            N.plan = { { goal = vendor, point = vendor.points[1] } }
            L.Depart("flight", { zone = COAST, cont = 1, wx = 8000, wy = 0 })
            t:eq(said[2], "Leaving The Vale on an errand: the route brings you back after it, for 2 quests you can do there now.", "an errand says you'll be back")
            L.gone = nil
            L.Depart("flight", { zone = HILLS, cont = 1, wx = -8000, wy = 0 })
            t:eq(said[3], "Leaving The Vale with 2 quests you can do now.", "a flight the other way isn't that errand")
            L.gone, FZ.now = nil, nil
            t:eq(L.Depart("cast", nil), nil, "nothing to do there: not a word")
        end)
        N.plan = nil
    end)
    t:eq(L.GoneWords("The Vale", 1), "Leaving The Vale with 1 quest you can do now.", "one")
    t:eq(L.CastTo("Healing Touch"), nil, "a spell that takes you nowhere")
    t:runs("the look runs", L.Look)
end)
