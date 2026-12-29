-- Self-tests: training as a step of the route (Modules/Nav/TrainStop.lua, 26.53.42).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case (28 Dec): Undercity, the first step "Zeppelin to Grom'gol", Herbalism 210/225 and a trainer 67 yd away.
-- On a line: you at 0, the zeppelin at 480, the quest it leads to at 9000.

local _, ns = ...
local with = ns.tests.With

local function at(x, y) return { cont = 0, wx = x, wy = y or 0 } end
local function goal(key, x, more, y)
    local g = { key = key, text = key, points = { at(x, y) } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function train(x, more, y)
    local g = goal("train:Herbalism", x, { provider = "skillplan", kind = "proftrainer", trains = true }, y)
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function keys(plan)
    local out = {}
    for i, e in ipairs(plan or {}) do out[i] = e.goal.key end
    return table.concat(out, ",")
end
local function quietly(fn)
    local P, B, RS, TS = ns.planner, ns.beside, ns.routeSettle, ns.trainStop
    local was = { P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt, B.camp, RS.frozen, TS.town }
    B.active, B.owed, B.under, B.loadedAt, RS.frozen, TS.town = nil, nil, nil, nil, nil, nil
    local ok, err = pcall(with, ns, "Log", function() end, fn)
    P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt, B.camp, RS.frozen, TS.town = unpack(was, 1, 10)
    if not ok then error(err, 0) end
end
-- town: are two spots in one? leaving: are you walking out of it already?
local function plan(me, goals, by, town, leaving)
    local o = ns.beside.Opts(by, nil)
    o.town, o.leaving = town or ns.trainStop.Same, leaving or function() return false end
    return keys(ns.planner:Plan(me, goals, { areaFirst = false, first = "ride:gromgol", air = false, beside = o }))
end
local function city(a, b) return math.abs(a.wx - b.wx) < 2000 end   -- (one walled city, all of it)
local function trip(...)
    local list = { goal("ride:gromgol", 480, { before = "629:done" }), goal("629:done", 9000, { deps = { "ride:gromgol" } }) }
    for _, g in ipairs({ ... }) do list[#list + 1] = g end
    return list
end

ns:Register("test", "training: in the town you're in it comes before the zeppelin out of it", function(t)
    quietly(function()
        local TRIP = "ride:gromgol,629:done"
        t:eq(plan(at(0), trip(train(-67)), "settling", city), "train:Herbalism," .. TRIP, "67 yd away, the zeppelin first until now: the trainer, then the zeppelin")
        t:eq(plan(at(0), trip(train(-380)), "settling", city), "train:Herbalism," .. TRIP, "at the other end of the city: as well")
        t:eq(plan(at(470), trip(train(420)), "arrived", city), "train:Herbalism," .. TRIP, "arrived at the zeppelin, a trainer beside you: before you board")
        t:eq(plan(at(0), trip(train(-380, { trains = false })), "settling", city):sub(1, #TRIP), TRIP, "one you can't do now (blocked, or nothing to learn): not before it")
        t:eq(plan(at(0), trip(train(-1500)), "settling", ns.trainStop.Same):sub(1, #TRIP), TRIP, "in no town, 1500 yd the other way: the trip stays first")
        t:eq(plan(at(0), trip(train(-67)), "you picked it", city):sub(1, #TRIP), TRIP, "you picked the zeppelin: it stays first")
        ns.beside.under = { key = "ride:gromgol" }
        local gone = function() return true end
        t:eq(plan(at(300), trip(train(-67)), "settling", city, gone):sub(1, #TRIP), TRIP, "walking out of the town already: not turned round")
        t:eq(plan(at(300), trip(train(340, nil, 20)), "settling", city, gone), "train:Herbalism," .. TRIP, "but one you pass on the way out is done")
    end)
end)

ns:Register("test", "training: walking out of a town is told from where you came in", function(t)
    local TS = ns.trainStop
    local town = { city = 1, cont = 0, wx = 0, wy = 0 }
    t:ok(not TS.Leaving(town, at(0), at(480)), "just in: not leaving")
    t:ok(not TS.Leaving(town, at(60), at(480)), "60 yd nearer: not yet")
    t:ok(TS.Leaving(town, at(120), at(480)), "120 yd nearer the zeppelin: leaving")
    t:ok(TS.Leaving(nil, at(0), at(480)), "no walls: a trip under way is one")
end)

ns:Register("test", "training: which steps wait for a trainer you pass", function(t)
    local TS = ns.trainStop
    local tier, recipe, class = { key = "train:Herbalism" }, { key = "learn:Alchemy:x" }, { key = "train:class" }
    t:eq(TS.When(tier, "Herbalism", 210, 225), "passing", "210/225: it can still rise, so it waits for a trainer you pass")
    t:eq(TS.When(tier, "Herbalism", 225, 225), "stuck", "225/225: a step of its own, as before")
    t:eq(TS.When(recipe, "Alchemy", 225, 225), "passing", "a recipe never holds you up")
    t:eq(TS.When(class), "step", "your class trainer: as before")
    local PF = ns.profFocus
    with(PF, "On", function() return false end, function()
        with(ns.api, "Skill", function() return 210, 225 end, function()
            local g = train(0, { routeKind = "training" })
            local herb = goal("skill:Herbalism", 0, { routeKind = "professions" })
            TS.Mark({ g, herb })
            t:ok(g.optional and g.detour == TS.DETOUR and g.trains, "marked: optional, within the detour, and it can be done now")
            t:ok(not herb.optional and herb.trains == nil, "a herb isn't touched")
            TS.Mark({ g }, function(x) return x == g end)
            t:ok(not g.optional and g.detour == nil, "picked by you: a step like any other")
            TS.Mark({ g, { key = "craft:x", deps = { g.key }, routeKind = "professions" } })
            t:ok(not g.optional, "another step waits for it: a step like any other")
            local poor = train(0, { routeKind = "training", blockedBy = "costs 5 gold" })
            TS.Mark({ poor })
            t:ok(not poor.trains, "one you can't pay for isn't done before you leave")
            -- In a trainer's town it's no longer optional; out of it, it is again.
            TS.Mark({ g })
            with(TS, "InTown", function() return true end, function() TS.AtPlan({ g }, at(0)) end)
            t:ok(not g.optional, "a trainer in this town: on the route")
            with(TS, "InTown", function() return false end, function() TS.AtPlan({ g }, at(0)) end)
            t:ok(g.optional, "none here: it waits for the next town the route passes")
            t:ok(TS.Why(g):find("Trainers tick", 1, true) and TS.Why(g):find("passes a trainer", 1, true), "the diagnostics say which rule: " .. TS.Why(g))
        end)
    end)
end)

ns:Register("test", "training: far away it's left for later, at the cap it isn't", function(t)
    quietly(function()
        local far = { goal("a", 300), goal("b", 700), train(-3000, { optional = true, detour = ns.trainStop.DETOUR }) }
        local got = keys(ns.planner:Plan(at(0), far, { areaFirst = false, air = false }))
        t:eq(got, "a,b", "a trainer 3000 yd the other way: the route isn't pulled there")
        far[3] = train(500, { optional = true, detour = ns.trainStop.DETOUR }, 150)
        got = keys(ns.planner:Plan(at(0), far, { areaFirst = false, air = false }))
        t:eq(got, "a,train:Herbalism,b", "passed on the way: done there")
        far[3] = train(-3000)
        got = keys(ns.planner:Plan(at(0), far, { areaFirst = false, air = false }))
        t:ok(got:find("train:Herbalism", 1, true) ~= nil, "at its cap: on the route wherever the trainer is")
    end)
end)

ns:Register("test", "training: on the route in every way profession steps show, off it with the Trainers tick off", function(t)
    local N = ns.nav
    local herb = { key = "skill:Herbalism", provider = "skillplan" }
    for _, prof in ipairs({ "Herbalism", "Skinning", "Fishing", "Cooking", "Tailoring" }) do
        local step = { key = "train:" .. prof, provider = "skillplan" }
        local both = N.FilterKinds({ step, herb }, function() return true end, 40)
        t:ok(#both == 2 and step.routeKind == "training" and herb.routeKind == "professions", prof .. ": training's kind and gathering's")
        for _, on in ipairs({ true, false }) do
            t:eq(N.ProfPlace(step, on), "route", prof .. ": training is on the route")
        end
        t:eq(N.ProfPlace(herb, true), "beside", "gathering is split off")
        t:eq(#N.FilterKinds({ step }, function(kind) return kind ~= "training" end, 40), 0, prof .. ": Trainers unticked, not on the route")
    end
    for _, key in ipairs({ "learn:Tailoring:Bolt", "learnheld:Cooking", "trainerlist:First Aid" }) do
        t:eq(N.ProfPlace({ key = key, provider = "skillplan" }, true), "route", key .. ": a trainer's too")
    end
    local tips = ""
    for _, w in ipairs(N.PROF_WAYS) do
        t:ok(w.tip:find("its tick is Trainers", 1, true) ~= nil, w.mode .. ": its tip says where training goes")
        tips = tips .. w.tip
    end
end)

ns:Register("test", "training: the step names one trainer, the nearest your side can use", function(t)
    local PL, TS, SP = ns.places, ns.trainStop, ns.skillPlan
    local spots = { Far = { map = 1, x = 0.9, y = 0 }, Near = { map = 1, x = 0.1, y = 0 }, Mid = { map = 1, x = 0.5, y = 0 } }
    with(PL, "Points", function(_, n) return { spots[n] and { map = 1, x = spots[n].x, y = 0 } or nil } end, function()
        with(ns.nav, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = 1 } end, function()
            with(ns.nav, "ToWorld", function(_, _, x, y) return 0, x * 1000, y * 1000 end, function()
                local names, placed = PL:NearestFirst({ "Far", "Nowhere", "Near", "Mid" })
                t:eq(table.concat(names, ","), "Near,Mid,Far,Nowhere", "nearest first, the ones with no place last")
                t:eq(placed, 3, "three have a place")
                local g = SP.AtTrainer({ details = { "why" } }, "Train Artisan Herbalism", { "Far", "Near", "Mid" }, "Herbalism")
                t:eq(g.text, "Train Artisan Herbalism (Near)", "one name in the step")
                local tip = table.concat(g.details, " ")
                t:ok(tip:find("At Near", 1, true) and tip:find("Others: Mid", 1, true) and tip:find("Far", 1, true), "the others in its tooltip: " .. tip)
                g.text = g.text .. " (High Level Area)"
                TS.AfterPlan({ { goal = g, point = { npc = "Mid" } } })
                t:eq(g.text, "Train Artisan Herbalism (Mid) (High Level Area)", "the route goes to another one: that one is named")
                t:eq(#g.details, 2, "and the tooltip's line is said once")
                g = SP.AtTrainer({}, "Train Artisan Herbalism", { "Nowhere" }, "Herbalism")
                t:ok(g.blockedBy ~= nil and g.text == "Train Artisan Herbalism (trainer)", "nobody Flow can place: it says so")
            end)
        end)
    end)
    local side = PL.side
    PL.side = { Ally = "A", Horde = "H", Both = "AH" }
    local mine = ns.api.Safe(UnitFactionGroup("player"))
    local ok, err = pcall(function()
        t:ok(PL.OtherSide(mine == "Horde" and "Ally" or "Horde"), "the other side's trainer")
        t:ok(not PL.OtherSide(mine == "Horde" and "Horde" or "Ally") and not PL.OtherSide("Both"), "yours, and one that serves both")
        for _, prof in ipairs({ "Herbalism", "Mining", "Cooking" }) do
            for _, n in ipairs(PL:TrainersFor(prof)) do t:ok(not PL.OtherSide(n), prof .. ": " .. n .. " serves your side") end
        end
    end)
    PL.side = side
    if not ok then error(err, 0) end
end)

ns:Register("test", "training: a trainer whose whole list has no line for a tier isn't named for it", function(t)
    local SP, was = ns.skillPlan, ns.db.prof.tierLacks
    ns.db.prof.tierLacks = nil
    local ok, err = pcall(function()
        SP.NoteTeaches("One", "Herbalism", 225, true)
        t:eq(table.concat(SP.TeachTier({ "One", "Two" }, "Herbalism", 225), ","), "Two", "left out")
        t:eq(#SP.TeachTier({ "One", "Two" }, "Herbalism", 150), 2, "another tier: both")
        t:eq(#SP.TeachTier({ "One" }, "Herbalism", 225), 1, "the only one Flow knows: kept")
        SP.NoteTeaches("One", "Herbalism", 225, false)
        t:eq(#SP.TeachTier({ "One", "Two" }, "Herbalism", 225), 2, "seen teaching it after all: back")
    end)
    ns.db.prof.tierLacks = was
    if not ok then error(err, 0) end
end)

ns:Register("test", "training: a hub's business takes a profession's training with its price", function(t)
    local N = ns.nav
    t:eq(N.HubBusiness({ key = "train:Herbalism", cost = 50000 }, 40, {}, false), "train", "a price you can pay is no reason against it")
    t:eq(N.HubBusiness({ key = "learnheld:Cooking" }, 40, {}, false), "train", "a recipe at a trainer too")
    t:eq(N.HubBusiness({ key = "train:class", cost = 100 }, 40, {}, false), nil, "a class trainer you can't pay yet: no")
end)
