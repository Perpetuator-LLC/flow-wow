-- Tests: every place a step's mob can be, and a patrol's path (Modules/Nav/MobSpots.lua, 0.35.986).
-- Pure apart from the click test: nothing here depends on the character playing.
local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function at(x, y) return { cont = 1, wx = x, wy = y } end

ns:Register("test", "mob spots: the step's spots become pins, the lead first, been-there dimmed", function(t)
    local MS = ns.mobSpots
    local a, b, c = at(0, 0), at(480, 0), at(0, 300)
    local pins, nBeen = MS.Pins({ a, b, c }, b, function(pt) return pt == c end)
    t:eq(#pins, 3, "a pin a spot")
    t:eq(pins[1].pt, b, "the lead spot first")
    t:eq(pins[1].kind, "lead", "marked as the lead")
    t:eq(pins[2].kind, "spot", "another spot: a smaller pin")
    t:eq(pins[3].kind, "been", "a spot you've been to: dimmed")
    t:eq(nBeen, 1, "one been there")
    t:eq(MS.Pins({ a, b }, nil, nil)[1].kind, "spot", "no lead: none marked")
    t:eq(#MS.Pins({ a, b, c }, nil, nil, 2), 2, "capped")
    t:eq(MS.Drawing(2, 0), "spots", "two spots: pins")
    t:eq(MS.Drawing(8, 0), "area", "many: pins and an outline")
    t:eq(MS.Drawing(2, 5), "path", "waypoints: the path")
    t:eq(MS.Drawing(1, 0), "none", "one spot: nothing more")
end)

ns:Register("test", "mob spots: a patrol's path keeps the data's order, loops back when its ends meet", function(t)
    local MS = ns.mobSpots
    local function toWorld(_, x, y) return 1, x * 1000, y * 1000, 1441 end
    local wp = { [400] = { { { 10, 10 }, { 20, 10 }, { 20, 20 }, { 10, 10.5 } }, { { 50, 50 }, { 60, 50 } } } }
    local paths, n = MS.Paths(wp, toWorld)
    t:eq(n, 6, "every point placed")
    t:eq(#paths, 2, "two paths")
    t:eq(paths[1][2].wx, 200, "in the order it walks")
    t:ok(paths[1].loop, "ends 5 yd apart: a loop")
    t:ok(not paths[2].loop, "two points: there and back")
    local legs = MS.Legs(paths[1])
    t:eq(#legs, 4, "three legs and the one back to the start")
    t:eq(legs[4][2], paths[1][1], "the last leg ends at the start")
    t:eq(#MS.Legs(paths[2]), 1, "there and back: one leg")
    local flat = MS.Paths({ [400] = { { 10, 10 }, { 20, 10 } } }, toWorld)
    t:eq(#flat, 1, "a zone with one flat path")
    t:eq(#MS.Paths(nil, toWorld), 0, "no waypoints: no path")
    t:eq(#MS.Paths({ [400] = { { { 10, 10 } } } }, toWorld), 0, "one point isn't a path")
    local tx, ty, l1x = MS.Chevron(0, 0, 100, 0, 6)
    t:ok(tx > 50 and math.abs(ty) < 0.01, "the chevron's tip past the middle, the way it walks")
    t:ok(l1x < tx, "its arms point back")
    t:eq(MS.Chevron(0, 0, 5, 0, 6), nil, "a leg too short for one: none")
end)

ns:Register("test", "mob spots: the arrow goes to the nearest point of the path", function(t)
    local MS = ns.mobSpots
    local path = { at(0, 0), at(1000, 0), at(1000, 1000) }
    local pt, d, pi, li = MS.Nearest({ path }, 400, 120, 1)
    t:near(pt.wx, 400, 0.01, "straight across to the first leg")
    t:near(d, 120, 0.01, "120 yd")
    t:eq(pi, 1, "the first path"); t:eq(li, 1, "the first leg")
    pt = MS.Nearest({ path }, 1200, 600, 1)
    t:near(pt.wx, 1000, 0.01, "the second leg"); t:near(pt.wy, 600, 0.01, "beside you")
    pt, d = MS.Nearest({ path }, -300, -400, 1)
    t:eq(pt.wx, 0, "past the end: the end"); t:near(d, 500, 0.01, "500 yd")
    t:eq(MS.Nearest({ path }, 0, 0, 2), nil, "another continent: none")
    t:eq(MS.ArrowText(119.6, false), "On its path: 120 yd", "the arrow's line")
    t:eq(MS.ArrowText(10, true), "On its path: walk along it", "on it")
end)

ns:Register("test", "mob spots: the tooltip says where it's seen, whether it walks, and how many checked", function(t)
    local MS = ns.mobSpots
    t:eq(MS.Line("Rok'Alim the Pounder", "elite", 2, true, 0),
        "Rok'Alim the Pounder (elite): seen at 2 places, patrols between them (its path is on your map)", "two places and a path")
    t:eq(MS.Line("Rok'Alim the Pounder", "elite", 2, false, 1),
        "Rok'Alim the Pounder (elite): seen at 2 places (all on your map). Checked 1 of 2", "no path: the places, one checked")
    t:eq(MS.Line("Walker", nil, 1, true, 0), "Walker: walks a path (shown on your map)", "one spawn and a path")
    t:eq(MS.Line("Lone", nil, 1, false, 0), nil, "one place, no path: nothing to add")
    t:eq(MS.Line(nil, nil, 3, true, 0), nil, "no name: nothing")
end)

ns:Register("test", "mob spots: the outline pads round every spot", function(t)
    local MS, M = ns.mobSpots, ns.mapOverlay
    if not (M and M._hull) then t:ok(true, "(no map module)") return end
    local edge = MS.Outline({ { 0, 0 }, { 100, 0 }, { 50, 80 } }, 10, M._hull)
    t:ok(#edge >= 6, "an outline: " .. #edge .. " corners")
    local minX = math.huge
    for _, p in ipairs(edge) do if p[1] < minX then minX = p[1] end end
    t:near(minX, -10, 0.01, "padded 10 out from the leftmost spot")
    t:eq(#MS.Outline({}, 10, M._hull), 0, "no spots: none")
    local x1, y1, x2, y2 = MS.ClipCircle(-100, 0, 100, 0, 50)
    t:near(x1, -50, 0.01, "a line across the minimap starts at its edge"); t:near(x2, 50, 0.01, "and ends at it")
    t:eq(y1, 0); t:eq(y2, 0)
    t:eq(MS.ClipCircle(-100, 80, 100, 80, 50), nil, "a line outside it: none")
    t:eq(select(3, MS.ClipCircle(0, 0, 10, 0, 50)), 10, "inside: as it is")
end)

ns:Register("test", "mob spots: a patrolling mob's hop goes to its path (pure, with stand-in data)", function(t)
    local MS = ns.mobSpots
    local id = 987654986
    local was = MS._cache[id]
    MS._cache[id] = { id = id, name = "Patrol Tester", rank = 1, spawns = 2, zones = "400:2", wpRaw = 3, nPath = 3,
        paths = { { at(0, 0), at(1000, 0), at(1000, 1000) } } }
    local ok, err = pcall(function()
        local goal = { key = "test:patrol", area = true, mobIds = { id }, points = { at(0, 0), at(1000, 1000) } }
        local h = MS.Patrol(goal, { cont = 1, wx = 500, wy = 300 })
        t:eq(h and h.state, "go", "off the path: go to it")
        t:near(h and h.wx or 0, 500, 0.01, "to the nearest point, not an end")
        t:eq(h and h.text, "On its path: 300 yd", "and says so")
        h = MS.Patrol(goal, { cont = 1, wx = 500, wy = 20 })
        t:eq(h and h.state, "in", "on the path: the ring")
        t:eq(MS.Patrol(goal, { cont = 1, wx = 500, wy = 5000 }), nil, "far away: the route leads as usual")
        t:eq(MS.Patrol({ key = "x", area = true, mobIds = { id, 2 } }, { cont = 1, wx = 0, wy = 0 }), nil, "two mobs: no patrol")
        local lines = MS.DiagLines(goal)
        t:ok(lines[1]:find("waypoints 3", 1, true) ~= nil and lines[1]:find("drawing:", 1, true) ~= nil, "diagnostics: " .. lines[1])
    end)
    MS._cache[id] = was
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: pointing at a patrolling mob's step in the Flow Tracker shows where it walks", function(t)
    local frame = _G.FlowTracker
    local MS = ns.mobSpots
    if not (frame and frame.rows and ns.db.tracker and ns.routeTracker) then t:ok(true, "(no Flow Tracker yet)") return end
    local id = 987654987
    local was = MS._cache[id]
    MS._cache[id] = { id = id, name = "Patrol Tester", rank = 1, spawns = 2, zones = "400:2", wpRaw = 3, nPath = 3,
        paths = { { at(0, 0), at(1000, 0), at(1000, 1000) } } }
    local goal = { key = "test:patrolrow", kind = "kill", area = true, mobIds = { id }, title = "Test of Patrols",
        text = "Kill Patrol Tester (elite)", points = { at(0, 0), at(1000, 1000) } }
    local plan = { { goal = goal, point = goal.points[1], d = 100 } }
    local ok, err = pcall(function()
        with(ns.db.tracker, "enabled", true, function()
        with(ns.db.tracker, "open", "flow", function()
        with(ns.nav, "blockedGoals", {}, function()
        with(ns.nav, "plan", plan, function()
            ns.routeTracker:Refresh()
            local r
            for _, row in ipairs(frame.rows) do if row:IsShown() and row.goal == goal then r = row end end
            t:ok(r ~= nil, "the step has a row")
            if not r then return end
            local okE, errE = pcall(r:GetScript("OnEnter"), r)
            t:ok(okE, "pointing at it: " .. tostring(errE))
            local found = false
            for i = 1, GameTooltip:NumLines() do
                local fs = _G["GameTooltipTextLeft" .. i]
                local txt = fs and fs:GetText()
                if txt and txt:find("patrols between them", 1, true) then found = true end
            end
            t:ok(found, "its tooltip says it patrols between its places")
            if ns.mapOverlay and ns.mapOverlay._HoverKey then t:eq(ns.mapOverlay._HoverKey(), goal.key, "the map draws it as the step you point at") end
            pcall(r:GetScript("OnLeave"), r)
        end) end) end) end)
    end)
    MS._cache[id] = was
    pcall(ns.routeTracker.Refresh, ns.routeTracker)
    t:ok(ok, "no error: " .. tostring(err))
end)
