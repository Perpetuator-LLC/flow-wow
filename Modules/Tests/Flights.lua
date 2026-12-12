-- Self-tests for flights on the route (Modules/Nav/FlightStep.lua, 0.35.807) and the Flight paths group
-- of the route's ticks. Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch
-- is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- The route's ticks as they were, put back after (your usual ones and a custom route's).
local function keepTicks(fn)
    local nav = ns.db.nav
    local kinds, groups, focusKinds, profs = nav.kinds, nav.kindGroups, nav.focusKinds, nav.professions
    local function copy(t)
        if type(t) ~= "table" then return t end
        local c = {}
        for k, v in pairs(t) do c[k] = v end
        return c
    end
    nav.kinds, nav.kindGroups, nav.focusKinds = copy(kinds), copy(groups), copy(focusKinds)
    ns.focus.kindsPaused = true   -- (your usual ticks, whether or not you're on a custom route)
    local ok, err = pcall(with, ns.nav, "Collect", function() end, fn)
    ns.focus.kindsPaused = nil
    nav.kinds, nav.kindGroups, nav.focusKinds, nav.professions = kinds, groups, focusKinds, profs
    if not ok then error(err, 0) end
end

ns:Register("test", "route: Flight paths is one tick with two under it, both on to start with", function(t)
    local N = ns.nav
    keepTicks(function()
        ns.db.nav.kinds, ns.db.nav.kindGroups = {}, {}
        local learn, fly = ns:Get("routeKind", "flightpaths"), ns:Get("routeKind", "flights")
        t:ok(ns:Get("routeKindGroup", "flights") ~= nil, "the Flight paths group is registered")
        t:ok(learn and learn.group == "flights" and fly and fly.group == "flights", "the ones to learn and the flights both belong to it")
        t:ok(N:GroupOn("flights") and N:Includes("flightpaths") and N:Includes("flights"), "all three on to start with")
        t:ok(fly.match({ provider = "flight" }) and not fly.match({ provider = "flightpath" }), "flights: the flight steps only")
        t:ok(learn.match({ provider = "flightpath" }) and not learn.match({ provider = "flight" }), "the ones to learn: the paths to learn only")
        -- Each on its own.
        N:SetKind("flights", false)
        t:ok(N:Includes("flightpaths") and not N:Includes("flights"), "flights off: the ones to learn stay")
        N:SetKind("flights", true)
        N:SetKind("flightpaths", false)
        t:ok(N:Includes("flights") and not N:Includes("flightpaths"), "the ones to learn off: flights stay")
        N:SetKind("flightpaths", true)
        -- The group off: nothing about flight paths, whatever the two say.
        N:SetGroup("flights", false)
        t:ok(not N:Includes("flightpaths") and not N:Includes("flights"), "Flight paths off: neither")
        t:ok(ns.db.nav.kinds.flightpaths == true and ns.db.nav.kinds.flights == true, "the two keep their own ticks for later")
        local kept = N.FilterKinds({ { key = "fly:A>B", provider = "flight" }, { key = "flightpath:X", provider = "flightpath" }, { key = "1:done", provider = "questie" } },
            function(kind) return N:Includes(kind) end, 30)
        t:eq(#kept, 1, "the route keeps only the quest step")
        -- Ticking one of them ticks the group again; the other comes back as it was.
        N:SetKind("flights", true)
        t:ok(N:GroupOn("flights") and N:Includes("flights") and N:Includes("flightpaths"), "ticking flights turns Flight paths on again")
        -- Clear all and Select all take the group too.
        N:SetAllKinds(false)
        t:ok(not N:GroupOn("flights"), "Clear all: Flight paths off")
        N:SetAllKinds(true)
        t:ok(N:GroupOn("flights") and N:Includes("flights") and N:Includes("flightpaths"), "Select all: on")
    end)
end)

ns:Register("test", "click: the route menu's Flight paths tick and the two under it", function(t)
    local N, M = ns.nav, ns.menu
    keepTicks(function()
        ns.db.nav.kinds, ns.db.nav.kindGroups = {}, {}
        local items = M.KindItems()
        local group, learn, fly, at = nil, nil, nil, {}
        for i, it in ipairs(items) do
            if it.kindGroup == "flights" then group = it; at.group = i end
            if it.kind == "flightpaths" then learn = it; at.learn = i end
            if it.kind == "flights" then fly = it; at.fly = i end
        end
        t:ok(group and group.text == "Flight paths" and group.checked, "a Flight paths tick, ticked")
        t:ok(learn and learn.text:find("Ones to learn", 1, true) and learn.checked and learn.indent, "Ones to learn under it, ticked")
        t:ok(fly and fly.text == "Add flights to the route" and fly.checked and fly.indent, "Add flights to the route under it, ticked")
        t:ok(at.group and at.learn and at.fly and at.group < at.learn and at.learn < at.fly, "the group first, its two right under it")
        local n = 0
        for _, it in ipairs(items) do if it.kind == "flights" then n = n + 1 end end
        t:eq(n, 1, "flights listed once")
        M:Open(items)
        t:ok(pcall(M.Click, group), "click Flight paths: no error")
        t:ok(not N:GroupOn("flights") and not N:Includes("flights") and not N:Includes("flightpaths"), "unticked: nothing about flight paths")
        t:ok(not group.checked and not learn.checked and not fly.checked, "all three show unticked at once")
        t:ok(_G.FlowMenu and _G.FlowMenu:IsShown(), "the menu stays open for the next tick")
        pcall(M.Click, fly)
        t:ok(N:GroupOn("flights") and N:Includes("flights"), "click Add flights to the route: on, and Flight paths with it")
        t:ok(group.checked and fly.checked, "both show ticked")
        pcall(M.Click, learn)
        t:ok(not N:Includes("flightpaths") and N:Includes("flights"), "click Ones to learn: off, flights stay on")
        t:ok(not learn.checked, "it shows unticked")
        pcall(M.Click, learn)
        t:ok(N:Includes("flightpaths"), "and on again")
        M:Close()
        -- The same three in Flow Settings, Finding your way.
        local sec
        for _, s in ipairs(M.SettingsSections()) do if s.title == "Flight paths on the route" then sec = s end end
        t:ok(sec and sec.group == "route", "Flow Settings has them under Finding your way")
        local rows = sec and sec.build() or {}
        local S = ns.settings
        local row = S.FindMenuItem(rows, "Add flights to the route")
        t:ok(row and S.MenuRowKind(row) == "check", "Add flights to the route is a tick there")
        if row then
            t:ok(pcall(row.func), "its click runs")
            t:ok(not N:Includes("flights"), "and turns flights off")
            pcall(S.FindMenuItem(sec.build(), "Add flights to the route").func)
            t:ok(N:Includes("flights"), "and on again")
        end
        local top = S.FindMenuItem(rows, "Flight paths")
        t:ok(top and S.MenuRowKind(top) == "check", "Flight paths is a tick there too")
    end)
end)

ns:Register("test", "route: a flight on the way to your next step is a step at the flight master", function(t)
    local FS = ns.flightStep
    t:eq(FS.Short("Freewind Post, Thousand Needles"), "Freewind Post", "a flight point's name without its zone")
    t:eq(FS.Short("Moonglade"), "Moonglade", "one without a zone stays")
    local fly = { kind = "fly", from = "Freewind Post, Thousand Needles", to = "Thunder Bluff, Mulgore", sec = 460, walkSec = 745,
                  hops = { { kind = "walk", a = "@you", b = "Freewind Post, Thousand Needles" }, { kind = "fly", a = "Freewind Post, Thousand Needles", b = "Thunder Bluff, Mulgore" } } }
    local f = FS.Flight(fly)
    t:ok(f and f.from == fly.from and f.to == fly.to, "a way with a flight: that flight")
    -- The player's: hearthstone to Freewind Post, then fly (the arrow stayed on the far step).
    local hearth = { kind = "hearth", from = fly.from, to = fly.to, sec = 465, walkSec = 745,
                     hops = { { kind = "hearth", a = "@you", b = "@inn" }, { kind = "walk", a = "@inn", b = fly.from }, { kind = "fly", a = fly.from, b = fly.to } } }
    f = FS.Flight(hearth)
    t:ok(f and f.from == fly.from, "hearthstone first, then a flight: the flight is still a step (Freewind Post)")
    t:eq(FS.Flight({ kind = "ride", from = "Grom'gol", to = "Undercity", hops = { { kind = "ride" }, { kind = "fly", a = "x", b = "y" } } }), nil, "a zeppelin first: the crossing's step, not this one")
    t:eq(FS.Flight({ kind = "hearth", hops = { { kind = "hearth" }, { kind = "walk" } } }), nil, "no flight in it: nothing")
    t:eq(FS.Flight(nil), nil, "walking: nothing")
    -- Its flight master: the NPC nearest the flight point, within 250 yd.
    local node = { cont = 1, wx = -5407.7, wy = -2414.3 }
    local npcs = { { name = "Far One", cont = 1, wx = -5000, wy = -2000, map = 1441, x = 0.5, y = 0.5 },
                   { name = "Nyse", cont = 1, wx = -5410, wy = -2420, map = 1441, x = 0.457, y = 0.491 },
                   { name = "Other Continent", cont = 0, wx = -5407, wy = -2414 } }
    local master = FS.Master(npcs, node)
    t:eq(master and master.name, "Nyse", "the flight master standing at the flight point")
    t:eq(FS.Master({ npcs[1] }, node), nil, "none near it: none")
    -- The step.
    local target = { key = "123:done", text = "Turn in: Parts for Kravel" }
    local g = FS.Goal(f, node, master, target, hearth)
    t:eq(g.text, "Fly from Freewind Post to Thunder Bluff", "what the Flow Tracker and Flow Router say")
    t:eq(g.key, "fly:Freewind Post, Thousand Needles>Thunder Bluff, Mulgore", "its key")
    t:ok(g.points[1].wx == -5410 and g.points[1].map == 1441, "its dot on the flight master, on the zone's map")
    t:ok(g.npcs and g.npcs[1] == "Nyse", "the NPC to talk to")
    t:ok(g.before == "123:done" and g.flightFor == "123:done", "the step it's for waits for it")
    t:eq(g.kind, "flight", "a flight's icon")
    local all = table.concat(g.details, " ")
    t:ok(all:find("Parts for Kravel", 1, true) and all:find("Nyse", 1, true) and all:find("hearthstone", 1, true), "its card says who, what for, and the quickest way of all")
    t:ok(ns:Get("routeKind", "flights").match(g) == false, "(the source's name is set when it's gathered)")
    g.provider = "flight"
    t:ok(ns:Get("routeKind", "flights").match(g), "gathered, it's of the flights kind")
    t:ok(ns.nav.NeverWaits(g.key), "it never waits behind your zones")
    t:eq(ns.transit.Text(g.fly, 0), "Talk to the flight master: fly to Thunder Bluff, Mulgore", "standing there, the arrow says what to do")
    g = FS.Goal(f, node, nil, nil, nil)
    t:ok(g.points[1].wx == node.wx and g.npcs == nil, "no NPC known: at the flight point itself")
end)

ns:Register("test", "route: the flight step comes first and its step waits for it; it's no broken promise", function(t)
    local FS, N, P, RW = ns.flightStep, ns.nav, ns.planner, ns.routeWatch
    local goals = { { key = "123:done" }, { key = "fly:A>B", flightFor = "123:done", before = "123:done" }, { key = "other" } }
    t:eq(FS.First(goals, "123:done", "settling"), "fly:A>B", "the step it's for asked first: the flight step instead")
    t:eq(FS.First(goals, "123:done", "you picked it"), "fly:A>B", "you picked it: the flight step on the way to it")
    t:eq(FS.First(goals, "123:done", "flight"), nil, "after you took the flight: the step itself")
    t:eq(FS.First(goals, "other", "urgent"), nil, "another step asked first: it stays")
    t:eq(FS.First(goals, nil, nil, "123:done"), "fly:A>B", "nothing asked first, its step was first: the flight step")
    t:eq(FS.First(goals, nil, nil, "fly:A>B"), "fly:A>B", "and it stays first once it is")
    t:eq(FS.First(goals, nil, nil, "other"), nil, "another step was first: no change")
    t:eq(FS.First({ { key = "x" } }, nil, nil, "x"), nil, "no flight step: no change")
    -- The planner: the far step only after the flight master, the flight step first as asked.
    local far = { key = "123:done", text = "far", points = { { cont = 0, wx = 3000, wy = 0 } } }
    local flight = { key = "fly:A>B", text = "Fly from A to B", flightFor = "123:done", before = "123:done", points = { { cont = 0, wx = -400, wy = 0 } } }
    local near = { key = "near", text = "near", points = { { cont = 0, wx = 100, wy = 0 } } }
    N.ApplyBefore({ far, flight, near })
    t:ok(far.deps and far.deps[1] == "fly:A>B", "the step waits for the flight step")
    local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { far, flight, near }, { areaFirst = false, first = "fly:A>B" })
    t:ok(plan and plan[1] and plan[1].goal.key == "fly:A>B", "the flight step first, though the flight master is behind you")
    local at = {}
    for i, e in ipairs(plan or {}) do at[e.goal.key] = i end
    t:ok(at["123:done"] and at["123:done"] > 1, "the step it's for after it")
    -- RouteWatch: turning to the flight master on the way to the step keeps the promise.
    t:ok(RW.WayTo(goals, "fly:A>B", "123:done"), "the flight step is the way to that step")
    t:ok(not RW.WayTo(goals, "other", "123:done"), "another step isn't")
    t:ok(not RW.WayTo(goals, "fly:A>B", "other"), "nor is the flight step the way to another step")
    t:ok(not RW.Broken({ progress = 900, elapsed = 120, onRoute = true, onTheWay = true }), "on the way: not broken")
    t:eq(RW.Theme({ newKey = "x", forcedBy = "flight step" }), "hold", "a flight step put first reads as a hold")
end)

ns:Register("test", "route: the flight step is the travel planner's flight, held a while, and goes once you take off", function(t)
    local FS, N, T = ns.flightStep, ns.nav, ns.transit
    t:ok(FS.Held({ forKey = "a", from = "X", to = "Y", at = 100 }, "a", 110) ~= nil, "chosen 10 s ago: still the way")
    t:eq(FS.Held({ forKey = "a", from = "X", to = "Y", at = 100 }, "a", 100 + FS.HOLD + 1), nil, "after the hold: not")
    t:eq(FS.Held({ forKey = "a", from = "X", to = "Y", at = 100 }, "b", 110), nil, "for another step: not")
    t:eq(FS.BegunFor({ forKey = "a", stepAt = 100 }, 150), "a", "a flight taken while its step was on the route: for that step")
    t:eq(FS.BegunFor({ forKey = "a", stepAt = 100 }, 100 + FS.KEEP + 1), nil, "long after: not")
    t:eq(FS.BegunFor(nil, 100), nil, "no flight step: nothing")
    -- (0.35.919) The flight waiting to settle lives only while each plan still wants it.
    local cand = { key = "train:class", since = 100, v = 1 }
    t:eq(FS.CandAfter(cand, true, false), cand, "still wanted, not settled: it keeps waiting")
    t:eq(FS.CandAfter(cand, true, true), nil, "settled and shown: nothing waits")
    t:eq(FS.CandAfter(cand, false, false), nil, "no flight wanted now: nothing waits (a later one starts afresh)")
    t:eq(FS.CandAfter(nil, true, false), nil, "nothing waiting: nothing")
    local tgt = FS.Target({ { goal = { key = "fly:A>B" } }, { goal = { key = "ride:x" } }, { goal = { key = "123:done" } } })
    t:eq(tgt and tgt.goal.key, "123:done", "the step the next leg is for: past the flight and zeppelin steps")
    -- The source, with the travel planner saying fly (Flow's own functions stood in for, never the game's).
    -- (Not while you're on a flight: then there's no step, by design.)
    if UnitOnTaxi and UnitOnTaxi("player") then return end
    local me = { cont = 1, wx = -5805.6, wy = -3406.7, map = 1441 }
    local point = { cont = 1, wx = -2000, wy = 100 }
    local way = { kind = "hearth", from = "Freewind Post, Thousand Needles", to = "Thunder Bluff, Mulgore", sec = 465, walkSec = 745,
                  hops = { { kind = "hearth" }, { kind = "walk" }, { kind = "fly", a = "Freewind Post, Thousand Needles", b = "Thunder Bluff, Mulgore" } } }
    local asked
    local saved = FS.current
    keepTicks(function()
        ns.db.nav.kinds, ns.db.nav.kindGroups = {}, {}
        with(N, "plan", { { goal = { key = "123:done", text = "Turn in: Parts for Kravel" }, point = point } }, function()
            with(N, "PlayerPos", function() return me end, function()
                with(T, "Way", function(_, pt, walk) asked = { pt = pt, walk = walk } return way end, function()
                    with(ns.db, "flights", { ["Freewind Post, Thousand Needles"] = { cont = 1, wx = -5407.7, wy = -2414.3 } }, function()
                        local collect = ns:Get("navGoal", "flight").collect
                        -- (0.35.853) A new flight waits until the route has settled on its step (RouteSettle.lua RS.TravelReady).
                        local RS = ns.routeSettle
                        local savedCand, savedPending = FS.cand, RS.pending
                        FS.cand, RS.pending = nil, nil
                        local okW, waiting = pcall(collect)
                        t:ok(okW and waiting == nil and FS.cand and FS.cand.key == "123:done", "a new flight waits for the route to settle on its step")
                        FS.cand = { key = "123:done", since = -10000, v = -1, asked = true }   -- (its step first long since)
                        local ok, list = pcall(collect)
                        -- (0.35.919) Shown: it no longer waits (910's "waiting to settle ... for 2601 s").
                        local candShown = FS.cand
                        FS.cand, RS.pending = savedCand, savedPending
                        t:eq(candShown, nil, "once the flight is shown, nothing waits to settle")
                        t:ok(ok and type(list) == "table" and list[1], "a step" .. (ok and "" or (": " .. tostring(list))))
                        local g = ok and list and list[1]
                        t:eq(g and g.text, "Fly from Freewind Post to Thunder Bluff", "fly from Freewind Post to Thunder Bluff")
                        t:ok(g and g.points[1].cont == 1 and math.abs(g.points[1].wx + 5407.7) < 300, "at Freewind Post's flight master")
                        t:ok(asked and asked.pt == point and asked.walk and asked.walk >= 3000, "weighed against the walk to the step, as the arrow weighs it")
                        t:ok(FS.current and FS.current.forKey == "123:done", "remembered for the flight it's for")
                        -- Off: no step.
                        N:SetKind("flights", false)
                        ok, list = pcall(collect)
                        t:ok(ok and list == nil, "Add flights to the route off: no step")
                        N:SetKind("flights", true)
                        N:SetGroup("flights", false)
                        ok, list = pcall(collect)
                        t:ok(ok and list == nil, "Flight paths off: no step")
                    end)
                end)
            end)
        end)
    end)
    FS.current, FS.last = saved, nil
    t:ok(type(FS.Lines()) == "table", "its diagnostics line builds")
end)

-- 0.35.909: at Camp Taurajo the first step flipped every minute (x15) between The Corrupter, held first by a
-- flight, and a step 14 yd away. The Corrupter waited for the flight on to Thunder Bluff, so the ask was
-- dropped, the flight step went with it, and the ask came back. And the flight taken (to Camp Taurajo) wasn't
-- the flight step's (to Sun Rock Retreat), yet The Corrupter was held first by it.
ns:Register("test", "route: a step asked first that waits for another puts that one first; a flight elsewhere holds nothing", function(t)
    local P, RW, FS = ns.planner, ns.routeWatch, ns.flightStep
    local fly = { key = "fly:A>B", goal = { key = "fly:A>B" } }
    local corr = { key = "1481:1", goal = { key = "1481:1", deps = { "fly:A>B" } } }
    local near = { key = "near", goal = { key = "near" } }
    t:eq(P.ReadyDep("1481:1", { near, fly, corr }), "fly:A>B", "what it waits for, ready: that one")
    local pick = { key = "pick", goal = { key = "pick" } }
    local obj = { key = "obj", goal = { key = "obj", deps = { "pick" } } }
    local done = { key = "done", goal = { key = "done", deps = { "obj" } } }
    t:eq(P.ReadyDep("done", { done, obj, pick }), "pick", "through what that waits for: the pickup")
    t:eq(P.ReadyDep("1481:1", { near, corr }), nil, "what it waits for isn't on the route: nothing")
    local loopA = { key = "x", goal = { key = "x", deps = { "y" } } }
    local loopB = { key = "y", goal = { key = "y", deps = { "x" } } }
    t:eq(P.ReadyDep("x", { loopA, loopB }), nil, "steps waiting for each other: nothing, and no endless walk")
    -- The whole plan: the near step is nearer, but the flight goes first, then the step it's for.
    local goals = {
        { key = "near", points = { { cont = 0, wx = 14, wy = 0 } } },
        { key = "fly:A>B", fly = { from = "A", to = "B" }, flightFor = "1481:1", points = { { cont = 0, wx = 20, wy = 0 } } },
        { key = "1481:1", deps = { "fly:A>B" }, points = { { cont = 0, wx = 3000, wy = 0 } } } }
    local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, goals, { first = "1481:1" })
    t:ok(plan and plan[1] and plan[1].goal.key == "fly:A>B", "planned with the flight first: " .. tostring(plan and plan[1] and plan[1].goal.key))
    t:ok(P.firstRefused and P.firstRefused.key == "1481:1" and P.firstRefused.via == "fly:A>B", "the planner says what went first in its place")
    t:ok(RW.MoreLine({ forced = "1481:1", forcedBy = "flight", waits = true, via = "fly:A>B" }):find("waits for fly:A>B: that goes first", 1, true) ~= nil,
        "route changes say so")
    t:ok(RW.MoreLine({ forced = "b", forcedBy = "arrived", waits = true }):find("planned without it", 1, true) ~= nil, "and when nothing can: as before")
    -- A flight elsewhere.
    t:ok(FS.Elsewhere("Sun Rock Retreat, Stonetalon Mountains", "Camp Taurajo, The Barrens"), "to Camp Taurajo, planned Sun Rock: elsewhere")
    t:ok(not FS.Elsewhere("Sun Rock Retreat, Stonetalon Mountains", "Sun Rock Retreat"), "the same place, named short: not")
    t:ok(not FS.Elsewhere("Sun Rock Retreat", nil), "the game didn't say where: not (held as before)")
    local cur = { forKey = "1481:1", stepAt = 100, to = "Sun Rock Retreat, Stonetalon Mountains" }
    t:eq(FS.BegunFor(cur, 150, nil, "Camp Taurajo, The Barrens"), nil, "a flight elsewhere: not for its step")
    t:eq(FS.BegunFor(cur, 150, nil, "Sun Rock Retreat, Stonetalon Mountains"), "1481:1", "the flight it was for: held")
end)
