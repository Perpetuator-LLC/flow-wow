-- Self-tests for a step's regions on the world map (Nav/AreaShapes.lua, Nav/MapOverlay.lua) and for "On your way" in the
-- Flow Tracker and the Flow Router (Nav/OnYourWay.lua), 26.53.37.

local _, ns = ...
local with = ns.tests.With

-- { x, y } from a corner, `gap` apart, `across` a row
local function field(x, y, n, gap, across)
    local out = {}
    for i = 0, n - 1 do out[#out + 1] = { x + (i % across) * gap, y + math.floor(i / across) * gap } end
    return out
end
local function add(a, b) for _, p in ipairs(b) do a[#a + 1] = p end return a end

-------------------------------------------------------------------------------
-- Regions
-------------------------------------------------------------------------------

ns:Register("test", "map regions: a few regions, not eighty circles; one spot is a small one; thick groups are said", function(t)
    local SH = ns.areaShapes
    local one = SH.Regions({ { 100, 100 } }, 45)
    t:ok(#one == 1 and one[1].n == 1 and #one[1].thick == 0 and #one[1].edge >= 8, "one spot: one region round it")
    local few = SH.Regions({ { 0, 0 }, { 80, 0 }, { 1500, 0 } }, 45)
    t:eq(#few, 2, "two together and one far off: two regions")
    -- A quest all over a zone: 40 spots, 200 yd apart, each a circle of its own as the minimap has it.
    local wide = field(0, 0, 40, 200, 8)
    t:eq(#SH.Group(wide, 45, 45 * SH.GAP), 40, "the minimap's patches: one a spot")
    t:ok(#SH.Regions(wide, 45) <= SH.FEW, "the world map: joined to a few")
    t:eq(#SH.Regions(wide, 45, nil, true), 40, "herbs and ore: places of their own, never joined")
    -- Thick and thin.
    local r = SH.Regions(add(field(0, 0, 12, 50, 4), { { 280, 0 } }), 45)
    t:eq(#r, 1, "twelve close together and one near them: one region")
    t:ok(#r[1].thick == 1 and r[1].thick[1].n == 12 and not r[1].thick[1].whole, "the twelve stand thick in it")
    t:ok(SH.Weight(12) > SH.Weight(4) and SH.Weight(4) > 0 and SH.Weight(1) == 0 and SH.Weight(500) == 1, "the more, the more solid")
    t:eq(#SH.Regions({ { 0, 0 }, { 80, 0 } }, 45)[1].thick, 0, "two aren't a crowd")
end)

ns:Register("test", "map regions: patches join as you zoom out, a step at a time", function(t)
    local SH = ns.areaShapes
    local pts = { { 0, 0 }, { 200, 0 } }
    t:eq(SH.Join(45, 0), 135, "close in: as on the minimap")
    t:eq(#SH.Regions(pts, 45, SH.Join(45, 0)), 2, "two patches")
    local far = SH.Join(45, 230)
    t:ok(far >= 230 and far <= 45 * SH.WIDEST, "far out: what can't be told apart is joined")
    t:eq(#SH.Regions(pts, 45, far), 1, "one patch")
    t:eq(SH.Join(45, 210), SH.Join(45, 230), "a little further out: the same shape, kept")
    t:ok(SH.Join(45, 99999) <= 45 * SH.WIDEST, "never the whole map")
end)

ns:Register("test", "map regions: the fill covers the outline, with no strip over another", function(t)
    local SH = ns.areaShapes
    local edge = SH.Group({ { 100, 100 }, { 180, 140 } }, 45, 200)[1].edge
    local s = SH.Strips(edge, 5)
    t:ok(#s >= 40 and #s % 4 == 0, "strips: " .. #s / 4)
    local touch, inside, area = true, true, 0
    for i = 1, #s, 4 do
        if i > 1 and s[i + 1] ~= s[i - 1] then touch = false end
        inside = inside and s[i] < s[i + 2]
        area = area + (s[i + 2] - s[i]) * (s[i + 3] - s[i + 1])
    end
    t:ok(touch, "each begins exactly where the one before ends: no seam, nothing darker")
    t:ok(inside, "left to right")
    local real = 0
    for i, a in ipairs(edge) do local b = edge[i % #edge + 1]; real = real + a[1] * b[2] - b[1] * a[2] end
    t:near(area, math.abs(real) / 2, math.abs(real) / 2 * 0.03, "the whole outline, no more")
    t:runs("a flat one", SH.Strips, { { 0, 0 }, { 10, 0 } }, 5)
end)

ns:Register("test", "map regions: a step's shape on the map: one place, another map, kept while you go down the list", function(t)
    local M = ns.mapOverlay
    local canvas = { GetWidth = function() return 1000 end, GetHeight = function() return 660 end }
    local MAP = 1429
    local g = { key = "test:region", area = true, points = {} }
    for i = 1, 24 do g.points[i] = { map = MAP, x = 0.3 + (i % 6) * 0.01, y = 0.3 + math.floor(i / 6) * 0.012 } end
    local n0 = M._shapeBuilds
    local s = M._areaShape(canvas, MAP, g, g.points[1], true)
    t:ok(s.regions == 1 and #s.discs == 48 and #s.fills == 2 and s.fills[2].weight ~= nil, "one filled region, more solid where they stand thick")
    t:ok(#s.edges >= 32, "with its outline")
    local list = { g }
    for i = 2, 6 do list[i] = { key = "test:region" .. i, area = true, points = { g.points[i], g.points[i + 9] } } end
    for _ = 1, 3 do for _, step in ipairs(list) do M._areaShape(canvas, MAP, step, step.points[1], true) end end
    t:eq(M._shapeBuilds - n0, 6, "up and down the list: each worked out once")
    local lone = M._areaShape(canvas, MAP, { key = "test:lone", points = { g.points[1] } }, g.points[1], true)
    t:ok(#lone.discs == 2 and lone.lone[1] and #lone.fills == 0 and #lone.edges > 0, "a step at one place: a small region round it")

    local away = M._areaShape(canvas, MAP, { key = "test:away", area = true, points = { { map = 99999901, x = 0.5, y = 0.5 } } }, nil, true)
    t:eq(#away.discs, 0, "all on another map: nothing here")
end)

-------------------------------------------------------------------------------
-- The list both windows show
-------------------------------------------------------------------------------

-- A step done in passing: an item of a quest
local function way(i, points)
    return { key = "77:" .. i, item = 1, kind = "collect", area = points and true or nil, target = "Tiger Fang " .. i, left = i + 1, text = "Loot Tiger Fang", points = points or {} }
end
local GROUP = { key = "rare:x", rare = true, along = true, kind = "collect", title = "Green Hills pages", left = 15, points = {} }
-- `steps` steps to go to and `ways` in passing (the last ones); fn(plan, along)
local function planned(steps, ways)
    local plan, along = {}, {}
    for i = 1, steps do plan[#plan + 1] = { goal = { key = "test:step" .. i, kind = "turnin", text = "Hand in " .. i, points = {} }, d = 10 } end
    for i = 1, ways do
        local g = way(i)
        plan[#plan + 1] = { goal = g, along = true, d = 10 }
        along[g.key] = { key = g.key, goal = g }
    end
    return plan, along
end

ns:Register("test", "on your way: the steps done in passing, the same in both windows, without 'On the way'", function(t)
    local OW, M, RT = ns.onYourWay, ns.mapOverlay, ns.routeTracker
    local plan, along = planned(3, 5)
    local list = OW.List(plan, { GROUP })
    t:eq(#list, 6, "five of the plan and a group")
    t:ok(list[1].i == 4 and list[6].goal == GROUP and list[6].i == nil, "in the route's order, then the group")
    t:eq(#OW.List({ { goal = way(1), along = true } }), 0, "the arrow leads to the first step, whatever it is")
    local rows = M.WayRows(list, false, 20)
    t:eq(#rows, OW.FEW + 1, "the Flow Router: a few and the rest behind one row")
    t:eq(rows[4].more, "and 3 more on the way", "which says how many")
    local tracker = RT.Rows(plan, { 1, 2, 3 }, 3, { GROUP })
    for k = 1, OW.FEW do t:eq(tracker[3 + k].goal, rows[k].goal, "the Flow Tracker lists the same: " .. k) end
    t:ok(tracker[7].more == 3 and tracker[4].way and not tracker[3].way, "and counts the same, under its heading")
    t:eq(#M.WayRows(list, true, 20), 7, "opened: all of them and a row that closes them")
    local cut = M.WayRows(list, true, 5)
    t:ok(#cut == 5 and table.concat(cut[5].tip, "\n"):find("Green Hills pages", 1, true), "no room for all: the last row names the rest")
    t:eq(#M.WayRows(list, false, 0), 0, "no room at all: none")
    t:eq(#M.WayRows({}, false, 20), 0, "none: no rows")
    t:eq(#M.WayRows(OW.List(planned(1, 3)), false, 20), 3, "three: no row for more")
    with(ns.spread, "now", along, function()
        for _, e in ipairs(list) do
            local s = OW.Row(e.goal)
            t:ok(not s:find("On the way", 1, true) and s:find(e.goal.rare and "Green Hills pages, 15 to get" or e.goal.target, 1, true) ~= nil, "a row: " .. s)
        end
        t:ok(ns.nav:FormatStop(0, list[1].goal):find("On the way: ", 1, true) ~= nil, "anywhere else it still says so")
    end)
end)

ns:Register("test", "on your way: what's done in passing in another zone waits among that zone's steps", function(t)
    local OW, RT = ns.onYourWay, ns.routeTracker
    local far, near = way(1, { { map = 2, cont = 0, wx = 9000, wy = 0 } }), way(2, { { map = 1, cont = 0, wx = 2000, wy = 0 } })
    local border = way(3, { { map = 2, cont = 0, wx = 60, wy = 0 } })
    local plan = { { goal = { key = "test:a", points = {} } }, { goal = far, along = true }, { goal = near, along = true }, { goal = border, along = true } }
    with(ns.nav, "ZoneOf", function(map) return map end, function()
    with(ns.nav, "PlayerPos", function() return { map = 1, cont = 0, wx = 0, wy = 0 } end, function()
        local list = OW.List(plan, {})
        t:ok(#list == 2 and list[1].goal == near and list[2].goal == border, "this zone's, and one just over the border")
        local rows = RT.Rows(plan, { 1, 2, 3, 4 }, 4, {})
        t:ok(#rows == 4 and rows[2].i == 2 and not rows[2].way and rows[3].way and rows[4].way, "the Flow Tracker: the far one stays in the route's order")
    end) end)
    with(ns.nav, "ZoneOf", function(map) return map end, function()
    with(ns.nav, "PlayerPos", function() return { map = 2, cont = 0, wx = 8900, wy = 0 } end, function()
        t:ok(OW.Here(far) and not OW.Here(near), "there: it's on your way, and the other isn't")
    end) end)
end)

ns:Register("test", "on your way: your professions' line: near you first, what you need or raises a skill first, by name", function(t)
    local OW = ns.onYourWay
    local counts = { { name = "Silverleaf", prof = "Herbalism", n = 5 }, { name = "Goldthorn", prof = "Herbalism", n = 3, skillUp = true } }
    local zone = { { name = "Goldthorn", prof = "Herbalism", up = true }, { name = "Fadeleaf", prof = "Herbalism", up = true }, { name = "Kingsblood", prof = "Herbalism" },
        { name = "Khadgar's Whisker", prof = "Herbalism" }, { name = "Iron Deposit", prof = "Mining", up = true }, { name = "Tin Vein", prof = "Mining" } }
    local kinds = OW.Kinds(counts, zone, { ["Khadgar's Whisker"] = true })
    local names = {}
    for i, k in ipairs(kinds) do names[i] = k.name end
    t:eq(table.concat(names, ", "), "Goldthorn, Silverleaf, Fadeleaf, Iron Deposit, Khadgar's Whisker, Kingsblood, Tin Vein", "the order")
    t:ok(kinds[1].n == 3 and kinds[3].n == nil, "how many only for what's near")
    local line = OW.KindLine(kinds, nil, 4)
    t:ok(line:find("Goldthorn x3 |cff40ff40+skill|r, Silverleaf x5, Fadeleaf, ", 1, true) ~= nil and line:find("Iron Deposit", 1, true) and not line:find("Kingsblood", 1, true), line)
    t:eq(select(2, line:gsub("|T", "")), 2, "a picture where the profession changes")
    t:eq(OW.KindLine({}, nil), nil, "nothing: no line")
    t:ok(OW.KindLine({}, { item = "A Torn Page", mob = "Pirates" }):find("quest drop", 1, true) ~= nil, "a quest that drops near you is said")
end)

ns:Register("test", "on your way: the tooltip says where the biggest group is", function(t)
    local OW, SH = ns.onYourWay, ns.areaShapes
    local pts = add(field(0, 0, 3, 40, 3), field(1000, 0, 9, 40, 3))
    local groups = SH.Group(pts, SH.YARDS, SH.YARDS * SH.GAP)
    for _, g in ipairs(groups) do g.core = g.edge end
    local q, here, d = OW.Thick(groups, 0, 0)
    t:ok(q.n == 9 and not here and d > 900, "the nine, not the three you stand by")
    t:ok(select(2, OW.Thick(groups, 1040, 40)), "you're in it")
    t:eq(OW.Thick({}, 0, 0), nil, "no place known: nothing")
    t:eq(OW.ThickWords(9, 12, 2, false, 1041, "northwest", true), "The biggest group: about 1040 yd northwest of you, 9 of the 12 places they stand.", "the words")
    t:eq(OW.ThickWords(9, 12, 2, true, 10, "north", true), "The biggest group: right here, around you, 9 of the 12 places they stand.", "in it")
    t:eq(OW.ThickWords(200, 200, 1, false, 300, "south", false), "Where they are: about 300 yd south of you.", "a group of things nearly everything drops: no count")
    local g = way(1, {})
    for i, p in ipairs(pts) do g.points[i] = { cont = 1, map = 1, wx = p[1], wy = p[2] } end
    with(ns.spread, "now", { [g.key] = { key = g.key, goal = g } }, function()
        with(ns.nav, "PlayerPos", function() return { cont = 1, map = 1, wx = 0, wy = 0 } end, function() with(ns.nav, "Offset", function(_, _, wx, wy) return wx, wy end, function()
            local found
            for _, l in ipairs((ns.nav.StepNotes(g, false))) do found = found or l:find("The biggest group", 1, true) end
            t:ok(found, "it's in the step's tooltip")
            t:eq(ns:Get("stepNote", "thickest").lines({ key = "test:other", points = {} }), nil, "not in another step's")
        end) end)
    end)
end)

ns:Register("test", "on your way: a group of rare things shows the places of the steps in it, on this map only", function(t)
    local OW, M = ns.onYourWay, ns.mapOverlay
    local MAP = 1429
    local parts = { { key = "a", points = {} }, { key = "b", points = {} } }
    for i = 1, 300 do
        parts[1].points[i] = { map = MAP, cont = 0, wx = i * 7, wy = 0, x = 0.2 + i / 1000, y = 0.4 }
        parts[2].points[i] = { map = MAP, cont = 0, wx = i * 7, wy = 500, x = 0.2 + i / 1000, y = 0.6 }
    end
    local g = { key = "rare:test", rare = true, along = true, title = "Pages", text = "Pages", left = 4, points = {}, parts = parts }
    local function here(pt) return pt.map == MAP end
    local stop = OW.StopFor(g, MAP, here)
    t:ok(stop ~= nil and stop.goal.key == g.key and stop.goal.title == "Pages", "a step to show, that reads as the group")
    t:ok(stop and stop.goal.area and #stop.goal.points > 0 and #stop.goal.points <= OW.SPOTS, "with places, thinned out")
    t:eq(#g.points, 0, "the group itself is left as it was")
    t:ok(OW.StopFor(g, MAP, here).goal == stop.goal, "kept")
    t:eq(OW.StopFor(g, MAP, function() return false end), nil, "none on the map shown: nothing")
    t:eq(OW.StopFor({ key = "test:none", points = {} }, MAP, here), nil, "a step with no known place: nothing")
    local locked = { key = "test:locked", points = { parts[1].points[1] } }
    t:ok(OW.StopFor(locked, MAP, here).goal == locked, "a locked step with a place: its own")
    -- Pointing at them: the map shows them alone, and what has no place clears it.
    local id = WorldMapFrame and WorldMapFrame:GetMapID() or MAP
    for _, p in ipairs(parts) do for _, pt in ipairs(p.points) do pt.map = id end end
    local own = { key = "rare:test2", rare = true, along = true, title = "Pages", text = "Pages", left = 4, points = {}, parts = parts }
    local was = M._HoverKey()
    with(M, "Redraw", function() end, function() with(M, "MapOpen", function() return true end, function() with(ns.nav, "plan", {}, function()
        M.Hover(own.key, own)
        t:ok(M._OffStop() ~= nil and M._OffStop().goal.key == own.key, "a group's row lights its places")
        M.Hover(own.key, own)
        t:ok(M._OffStop() ~= nil, "still, on the same row again")
        M.Hover("test:none", { key = "test:none", points = {} })
        t:ok(M._OffStop() == nil and M._HoverKey() == nil and M.none ~= nil, "a step with none: nothing lit, and the map is cleared (NoPlace.lua)")
        with(ns.nav, "plan", { { goal = { key = "test:in" } } }, function()
            M.Hover("test:in", { key = "test:in", points = {} })
            t:ok(M._HoverKey() == "test:in" and M._OffStop() == nil, "one on the route: found there, as before")
        end)
        M.Hover(nil)
    end) end) end)
    M.Hover(was)
end)

-------------------------------------------------------------------------------
-- The Flow Tracker
-------------------------------------------------------------------------------

ns:Register("test", "on your way: the Flow Tracker's places: no heading with nothing under it, no taller than before", function(t)
    local RT, OW = ns.routeTracker, ns.onYourWay
    local p = RT.Places(0, 4, 0, false)
    t:ok(p.head == nil and p.tail == 4 + 4 * 17, "steps only: no heading, no room for one")
    p = RT.Places(0, 4, 3, true)
    t:ok(p.steps == 4 and p.head > 4 + 4 * 17 - 1 and p.ways == p.head + OW.HEAD_H and p.prof == p.ways + 51 and p.tail == p.prof + 17, "steps, heading, what's on the way, professions")
    -- Before: 8 + rows, the line and its room above it, and the zone's note.
    t:ok(p.tail + 4 <= 8 + 7 * 17 + 17 + RT.NEARBY_PAD + RT.NOTE_ROOM, "no taller than with the zone's note")
    p = RT.Places(RT.NearbyTop(true, true), 4, 0, true)
    t:ok(p.head == nil and p.prof < p.steps, "professions above the steps, if you ticked that: no heading for nothing")
    p = RT.Places(0, 0, 2, false)
    t:eq(p.head, 4, "nothing to go to: the heading is first")
end)

-- The tracker filled with these; fn(frame)
local function tracker(t, plan, along, o, fn)
    local RT, N, f = ns.routeTracker, ns.nav, _G.FlowTracker
    if not (f and f.rows and f.way and ns.db.tracker) then t:ok(true, "(no Flow Tracker yet)") return end
    with(ns.db.tracker, "enabled", true, function() with(ns.db.tracker, "open", "flow", function() with(ns.db.tracker, "nearbyBelow", nil, function()
    with(RT, "Group", function() return nil end, function() with(RT, "Here", function() return false end, function()
    with(N, "plan", plan, function() with(N, "blockedGoals", o.blocked or {}, function() with(ns.spread, "now", along, function()
    with(ns.rareDrops, "OnWay", function() return o.groups or {} end, function() with(N, "StopsShown", function() return nil end, function()
    with(N, "zoneNote", o.note, function() with(N, "zoneNoteDone", o.done, function() with(N, "profChoice", o.choice, function() with(N, "ProfMode", function() return "minimap" end, function()
    with(ns.onYourWay, "Prof", function() return o.line, {}, {}, nil end, function() with(RT, "waysOpen", false, function()
        t:runs("the tracker", RT.Refresh, RT)
        fn(f)
    end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end)
    pcall(RT.Refresh, RT)
end

ns:Register("test", "on your way: the Flow Tracker: a heading, what's done in passing, your professions; no zone line", function(t)
    local plan, along = planned(2, 5)
    local locked = { key = "test:locked", text = "Train skinning", blockedBy = "no money", points = {} }
    tracker(t, plan, along, { note = "Finishing Desolace first", line = "Goldthorn x3", blocked = { locked },
        choice = { goal = { text = "Learn Expert Herbalism" }, d = 120 } }, function(f)
        t:ok(not f.zone:IsShown(), "\"Finishing Desolace first\" isn't here: it's in the Flow Router")
        t:ok(f.way:IsShown() and f.way:GetText() == "On your way", "the heading")
        t:eq(f.rows[1].key, "test:step1", "your step first")
        local first
        for i = 1, 10 do if f.rows[i]:IsShown() and f.rows[i].key == "77:1" then first = i end end
        t:ok(first and f.rows[first].text:GetText():find("Tiger Fang 1", 1, true) and not f.rows[first].text:GetText():find("On the way", 1, true), "under it the first thing, without those words")
        for i = 1, first and first - 1 or 0 do t:ok(not tostring(f.rows[i].key):find("^77:"), "none above it") end
        t:ok(first and f.rows[first + 3].entry ~= nil and f.rows[first + 3].text:GetText():find("and 2 more on the way", 1, true), "three, then the rest")
        t:ok(f.nearby:IsShown() and f.nearby.text:GetText():find("Learn Expert Herbalism, 120 yd", 1, true) and f.nearby.text:GetText():find("Goldthorn x3", 1, true), "one line for your professions, the step the arrow would lead to first")
    end)
    tracker(t, (planned(2, 0)), {}, { note = "Finishing Desolace first" }, function(f)
        t:ok(not f.way:IsShown() and not f.nearby:IsShown() and not f.zone:IsShown(), "nothing in passing: no heading, no line")
    end)
    tracker(t, (planned(2, 0)), {}, { note = "Your picked zones are done: next, Desolace", done = true }, function(f)
        t:ok(f.zone:IsShown() and f.zone:GetText():find("next, Desolace", 1, true) ~= nil, "what needs you is still said")
    end)
end)

ns:Register("test", "click: on your way: a row of the Flow Tracker lights its region, opens and has its menu", function(t)
    local plan, along = planned(2, 2)
    local M, N = ns.mapOverlay, ns.nav
    local was = M._HoverKey()
    tracker(t, plan, along, { groups = { GROUP } }, function(f)
        local rows = {}
        for i = 1, 10 do if f.rows[i]:IsShown() then rows[f.rows[i].key] = f.rows[i] end end
        for _, key in ipairs({ "test:step1", "77:1", "77:2", "rare:x" }) do
            local lit, opened, menu
            local way = key ~= "test:step1"
            local r = rows[key]
            t:ok(r ~= nil, "a row for " .. key)
            if r then
                with(M, "Hover", function(k, g) lit = k == key and g == r.goal end, function() with(N, "OpenStop", function(_, g) opened = g end, function() with(ns.menu, "Open", function(_, items) menu = items end, function()
                    t:runs(key .. " pointed at", r:GetScript("OnEnter"), r)
                    t:runs(key .. " clicked", r:GetScript("OnClick"), r, "LeftButton")
                    t:runs(key .. " right-clicked", r:GetScript("OnClick"), r, "RightButton")
                    t:runs(key .. " left", r:GetScript("OnLeave"), r)
                end) end) end)
                t:ok(lit and menu and #menu > 3, key .. ": lit, its menu")
                t:eq(opened, not way and r.goal or nil, key .. (way and ": in passing: a click opens the menu, not its card (26.53.95)" or ": a step: a click opens it"))
            end
        end
    end)
    ns.hoverList.Flush()
    M.Hover(was)
    GameTooltip:Hide()
end)

-------------------------------------------------------------------------------
-- The Flow Router
-------------------------------------------------------------------------------

ns:Register("test", "on your way: the Flow Router's section over the steps takes room only when it's there", function(t)
    local M = ns.mapOverlay
    t:eq(M.HeadLayout(13).rows, -102, "nothing standing: the steps begin where they did")
    local h = M.HeadLayout(13, false, false, true, 0, { rows = 3 })
    t:ok(h.way > h.tabs and h.tabs > h.ways and h.ways > h.rows, "heading, your professions, what's on the way, then the steps")
    t:ok(h.foot < h.ways - 3 * M.ROW_H and h.rows == h.foot - M.WAY_PAD and M.WAY_PAD > 2, "room for three rows, the panel's end under them, and a gap before the steps")
    local folded = M.HeadLayout(13, false, false, false, 0, { rows = 0, folded = true })
    t:ok(folded.tabs == nil and folded.foot == nil and folded.rows == folded.way - M.WAY_HEAD - M.WAY_PAD, "folded: its heading only, no panel")
    t:eq(M.HeadLayout(13, false, false, false, 0, { rows = 0 }).foot, nil, "open with nothing there's room for: no empty panel")
    t:eq(M.HeadLayout(13, false, false, true, 0, { rows = 0 }).foot, h.ways - M.WAY_IN, "professions only: the panel is round them")
    t:eq(M.HeadLayout(13, false, false, true, 60, { rows = 3 }).foot, h.foot - 60, "a profession's list kept open: the panel is as much taller")
    local more = M.HeadLayout(13, false, false, true, 0, { rows = 8 })
    t:ok(more.way == h.way and more.tabs == h.tabs and more.ways == h.ways and more.rows == h.rows - 5 * M.ROW_H, "a longer list: only what's under it moves")
    t:eq(M.HeadLayout(13, false, false, true).foot, nil, "no section: no panel")
    t:ok(M.HeadLayout(13, true, false, true, 40, { rows = 1 }).ways < h.ways, "your waypoint and an open drawer move it down")
end)

-- The Router filled with these, its map not drawn. fn(rows by key, the ways' rows, the heading)
local function router(t, plan, along, o, fn)
    local M, N = ns.mapOverlay, ns.nav
    local nav, was = ns.db.nav, M._HoverKey()
    ns.hoverList.Flush()
    with(nav, "mapListCollapsed", false, function() with(nav, "wayFolded", o.folded, function() with(nav, "profRows", o.tabs or false, function() with(nav, "profPinned", nil, function()
    with(M, "Redraw", function() end, function() with(M, "MapOpen", function() return false end, function() with(M, "waysOpen", false, function()
    with(M, "HeadFit", function(_, _, most) return math.min(most, 14) end, function() with(N, "PlayerPos", function() return { cont = 1, map = 1412, wx = 0, wy = 0, x = 0.5, y = 0.5 } end, function()
    with(N, "plan", plan, function() with(N, "blockedGoals", {}, function() with(N, "hiddenGoals", {}, function() with(ns.spread, "now", along, function()
    with(ns.rareDrops, "OnWay", function() return o.groups or {} end, function() with(ns.rareDrops, "Here", function() return true end, function()
    with(N, "profChoice", nil, function() with(ns.nearby, "NearYou", function() return {} end, function()
    with(ns.zoneGather, "Now", function() return o.tabs and { { prof = "Herbalism", rank = 200, max = 225, kinds = {}, note = "nothing here" } } or {} end, function()
        local ok = pcall(M._updateList)
        local ways, head = M._WayRows()
        if not (ok and ways and M._ListRows) then t:ok(ok, "the list fills") return end
        local function look()
            local by = {}
            for _, r in ipairs(M._ListRows()) do if r:IsShown() and r.key then by[r.key] = r end end
            return by
        end
        fn(look, ways, head)
    end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end)
    ns.hoverList.Flush()
    M.Hover(was)
    pcall(M._updateList)
    if not M.MapOpen() and _G.FlowMapRoute then _G.FlowMapRoute:Hide() end
    GameTooltip:Hide()
end

ns:Register("test", "click: on your way: the Flow Router lists it over the steps, out of the numbered list", function(t)
    local M, N = ns.mapOverlay, ns.nav
    local plan, along = planned(3, 5)
    table.insert(plan, 2, table.remove(plan, 4))   -- (one in passing stands between steps 1 and 2)
    router(t, plan, along, { groups = { GROUP } }, function(look, ways, head)
        t:ok(head:IsShown() and head.text:GetText():find("On your way", 1, true) ~= nil, "the heading")
        local by = look()
        t:ok(by["test:step1"] and by["test:step2"] and by["test:step3"] and not by["77:1"], "the steps you go to in the list, the others not")
        t:eq(ways[1].key, "77:1", "it's in the section")
        t:ok(ways[4]:IsShown() and ways[4].more ~= nil and ways[4].text:GetText():find("and 3 more on the way", 1, true) ~= nil, "three, and a row for the rest")
        local label = N:PlanLabels(plan)[3]
        t:ok(by["test:step2"] and by["test:step2"].text:GetText():find(label, 1, true) ~= nil, "a step keeps its number, " .. tostring(label))
        -- A row: pointed at, clicked, right-clicked.
        local lit, opened, menu
        with(M, "PointAt", function(k, g) lit = k == "77:1" and g == ways[1].goal end, function() with(N, "OpenStop", function(_, g) opened = g end, function() with(ns.menu, "Open", function(_, items) menu = items end, function()
            t:runs("pointed at", ways[1]:GetScript("OnEnter"), ways[1])
            t:runs("right-clicked", ways[1]:GetScript("OnClick"), ways[1], "RightButton")
            t:runs("clicked", ways[1]:GetScript("OnClick"), ways[1], "LeftButton")
            t:runs("left", ways[1]:GetScript("OnLeave"), ways[1])
        end) end) end)
        t:ok(lit, "its region lights")
        t:ok(menu and #menu > 3, "its menu")
        t:ok(opened == nil and menu and menu[2].text:find("^Only ") and menu[3].customAdd, "a click opens the menu too, your custom route first: only this, then do it first (26.53.214)")
        -- The rest, opened and closed.
        t:runs("more, pointed at", ways[4]:GetScript("OnEnter"), ways[4])
        t:runs("more, clicked", ways[4]:GetScript("OnClick"), ways[4], "LeftButton")
        local n = 0
        for _, r in ipairs(ways) do if r:IsShown() then n = n + 1 end end
        t:ok(M.waysOpen and n > 4, "all of them: " .. n .. " rows")
        -- Folded away, and back.
        local d, SIGN = _G.FlowMapRoute.wayDrawer, ns.ui.FOLD_SIGN
        t:ok(d and d.lid:IsShown() and d.panel:IsShown() and d.edge:IsShown(), "a panel under the heading, with an end")
        t:ok(head.sign.flowLooks.fold[1] == false and not head.text:GetText():find("^[-+]"), "its fold sign is a picture, not a letter")
        t:runs("the heading pointed at", head:GetScript("OnEnter"), head)
        t:runs("the heading clicked", head:GetScript("OnClick"), head, "LeftButton")
        t:ok(M.WayFolded() and head:IsShown() and not ways[1]:IsShown(), "folded: only the heading")
        t:ok(d.lid:IsShown() and not d.panel:IsShown() and not d.edge:IsShown(), "no empty panel under it")
        t:ok(head.sign.flowLooks.fold[1] == true and SIGN.shut ~= SIGN.open and head.text:GetText():find("(6)", 1, true) ~= nil, "a +, and how many: " .. tostring(head.text:GetText()))
        t:runs("clicked again", head:GetScript("OnClick"), head, "LeftButton")
        t:ok(not M.WayFolded() and ways[1]:IsShown() and d.panel:IsShown(), "and back")
        -- A panel that can't be drawn: the rows stand without it.
        local put, noted = d.Put, nil
        d.Put = function() error("test: no panel", 0) end
        with(M, "NoteError", function(what) noted = what end, function() t:runs("the list", M._updateList) end)
        d.Put = put
        t:ok(noted ~= nil, "an error in the panel is noted, and stops nothing")
        t:ok(head:IsShown() and ways[1]:IsShown() and look()["test:step3"] and not d.lid:IsShown() and not d.panel:IsShown(), "heading, rows and steps are there, without it")
        M._updateList()
        t:ok(d.lid:IsShown() and d.panel:IsShown(), "and it's back with the next fill")
    end)
    router(t, (planned(3, 0)), {}, {}, function(_, ways, head)
        t:ok(not head:IsShown() and not (ways[1] and ways[1]:IsShown()), "nothing in passing and no professions: no section")
    end)
    router(t, (planned(3, 0)), {}, { tabs = true }, function(_, _, head) t:ok(head:IsShown(), "professions only: under the same heading") end)
    plan, along = planned(3, 1)
    router(t, plan, along, { tabs = false }, function(_, ways, head) t:ok(head:IsShown() and ways[1]:IsShown(), "the tabs' setting off: only they are gone") end)
end)

ns:Register("test", "click: on your way: its chevrons point down, a step's up; a click puts it at the top, with Ctrl it's all of it", function(t)
    local M, N = ns.mapOverlay, ns.nav
    local plan, along = planned(3, 2)
    router(t, plan, along, {}, function(look, ways)
        local go, own = ways[1].go, look()["test:step2"].go
        t:ok(go.down and not own.down, "down to the steps under it; up on a step's own row")
        t:ok(go:IsShown() and go.arms[1]:IsShown(), "it's there")
        for _, ctrl in ipairs({ false, true }) do
            local put, clear, lines
            with(N, "CtrlHeld", function() return ctrl end, function() with(N, "PutFirst", function(_, key, all) put, clear = key, all end, function()
                local tip = M.UpTipLines
                with(M, "UpTipLines", function(...) lines = tip(...) return lines end, function()
                    t:runs("pointed at", go:GetScript("OnEnter"), go)
                    t:eq(go.under:IsShown(), ctrl, "the line under it with Ctrl only")
                    t:runs("clicked", go:GetScript("OnClick"), go, "LeftButton")
                    t:runs("left", go:GetScript("OnLeave"), go)
                end)
            end) end)
            t:ok(put == "77:1" and (clear and true or false) == ctrl, "what a click did before")
            t:ok(lines and lines[1] == N.CustomAddLabel(ctrl) and (ctrl and lines[2] == N.CLICK_ONLY or not ctrl and lines[2]:find("top of your steps", 1, true) ~= nil), "its words: " .. tostring(lines and lines[2]))
        end
    end)
    t:eq(M.UpTipLines("x", false, true, true)[2], M.DOWN_JOINS, "on a custom route of picked lines: it joins them, under it")
    t:ok(M.UpTipLines("x", false, false)[2]:find(N.CLICK_ADDS, 1, true) ~= nil, "a step's own ^ says what it did")
    M:Preview(nil)
end)

ns:Register("test", "on your way: the Flow Tracker has the same panel round it, and no more than that", function(t)
    local RT = ns.routeTracker
    local plan, along = planned(2, 2)
    tracker(t, plan, along, { line = "Goldthorn x3" }, function(f)
        local d = f.body.wayDrawer
        t:ok(d and d.lid:IsShown() and d.panel:IsShown() and d.edge == nil, "a panel, without the line at its end")
        local put = d.Put
        d.Put = function() error("test: no panel", 0) end
        with(ns.problems, "Note", function() end, function() t:ok(RT.PaintWay(f.body, { head = 10, tail = 50 }) == false and not d.panel:IsShown(), "one that can't be drawn is left out") end)
        d.Put = put
    end)
    tracker(t, (planned(2, 0)), {}, {}, function(f)
        local d = f.body.wayDrawer
        t:ok(not d or not (d.lid:IsShown() or d.panel:IsShown()), "nothing in passing: no panel")
    end)
end)

ns:Register("test", "ui: a drawer: its bar, its panel, folded, and written again only when it moves", function(t)
    local U, f = ns.ui, CreateFrame("Frame", nil, UIParent)
    f:SetSize(200, 200); f:SetPoint("CENTER", UIParent, "CENTER", 0, -3000)   -- (off the screen)
    local d = U.Drawer(f, { left = 4, right = 4, edge = true })
    t:ok(not d.lid:IsShown() and not d.panel:IsShown(), "nothing before it's put somewhere")
    d:Put(-10, 18, -80)
    t:near(d.lid:GetHeight(), 18, 0.5, "the bar")
    t:near(d.panel:GetHeight(), 52, 0.5, "the panel, from the bar to its end")
    t:near(f:GetTop() - d.panel:GetBottom(), 80, 0.5, "ends where it's told")
    t:near(d.edge:GetBottom(), d.panel:GetBottom(), 0.5, "the line is its last one")
    local n = 0
    d.panel.SetPoint = function() n = n + 1 end
    d:Put(-10, 18, -80)
    d.panel.SetPoint = nil
    t:eq(n, 0, "the same again: nothing written")
    d:Put(-10, 18, nil)
    t:ok(d.lid:IsShown() and not d.panel:IsShown() and not d.edge:IsShown(), "folded: the bar alone")
    d:Put(-10, 18, -28)
    t:ok(not d.panel:IsShown(), "nothing in it: no panel")
    d:Hide()
    t:ok(not d.lid:IsShown(), "gone")
    local tex = f:CreateTexture()
    t:ok(U.FoldSign(tex, true) and not U.FoldSign(tex, true) and U.FoldSign(tex, nil), "the fold sign: +, the same, -")
    local L = ns.theme.DRAWER
    t:ok(L.panel[4] < L.lid[4] and L.panel[4] >= 0.06 and L.lid[4] <= 0.3, "a light tint, the bar a little stronger")
    f:Hide()
end)

-------------------------------------------------------------------------------
-- "Map" in the Flow menu
-------------------------------------------------------------------------------

-- (26.53.312) "I think we should have the show flight paths setting there. I can right click on it over on the actual map ...
-- but it doesn't show in the actual route, like the flows map options."
ns:Register("test", "click: 'Map' in the Flow menu has every row the map button has, in the same words, none twice", function(t)
    local OM, MB, late = ns.onMap, ns.mapButton, { on = false }
    local def = { order = 99, label = "A layer of a later day", tip = "x", get = function() return late.on end, set = function(on) late.on = on end }
    local get, list = ns.Get, MB.List
    local saved = { ns.db.nav.mapRoute, ns.db.nav.mapFlights }
    local function read(items)
        local o = { layers = {}, by = {}, texts = {} }
        for _, it in ipairs(items) do
            if it.layer then o.layers[#o.layers + 1] = it.layer .. "=" .. it.text; o.by[it.layer] = it end
            if it.all then o.all = it end
            if it.text and it.func and not it.radio then
                local words = it.same or it.text
                t:ok(not o.texts[words], "not twice: " .. words)
                o.texts[words] = true
            end
        end
        return o
    end
    with(MB, "List", function(kind)
        local out = list(kind)
        if kind == "mapLayer" then out[#out + 1] = { key = "late", def = def } end
        return MB.Sorted(out)
    end, function() with(ns, "Get", function(self, kind, key) if kind == "mapLayer" and key == "late" then return def end return get(self, kind, key) end, function()
        local flow, map = read(OM.Items()), read(MB.SafeMenuItems())
        t:eq(table.concat(flow.layers, "; "), table.concat(map.layers, "; "), "the same layers, in the same order and words")
        for key in ns:Each("mapLayer") do t:ok(flow.by[key], "a tick for " .. key) end
        t:ok(flow.by.late and map.by.late, "one registered later: in both by itself")
        t:ok(flow.all and map.all, "and all of it at once, in both")
        -- A tick in the one is the tick of the other.
        MB.SetAll(true)
        for _, two in ipairs({ { flow.by.late, map.by.late }, { map.by.late, flow.by.late }, { flow.by.flights, map.by.flights } }) do
            local a, b = two[1], two[2]
            b.refresh(b)
            local was = b.checked
            t:runs("a click", a.func)
            a.refresh(a); b.refresh(b)
            t:ok(b.checked == not was and a.checked == b.checked, a.text .. ": ticked in one, ticked in the other")
            a.func()
        end
        MB.SetAll(false)
        t:runs("a click while Flow is off the map", flow.by.late.func)
        t:ok(late.on and MB.AllOn(), "shows it again")
    end) end)
    ns.db.nav.mapRoute, ns.db.nav.mapFlights = saved[1], saved[2]
    MB.Refresh()
    -- What the map draws first, then how much of the route, the path, the minimap.
    local at, items = {}, OM.Items()
    for i, it in ipairs(items) do
        if it.layer then at.layers = i end
        if it.mapView then at.route = at.route or i end
        if it.text == "Path opacity" then at.path = i end
        if it.text == "Minimap" then at.minimap = i end
        t:ok(not it.view and not it.title, "no window's row, and no title inside the section")
        t:ok(not (it.rule and (i == 1 or i == #items or items[i - 1].rule)), "no line at an end, no two together")
    end
    t:ok(at.layers < at.route and at.route < at.path and at.path < at.minimap, "in that order")
    t:eq(ns:Get("mapLayer", "areas").label, "Quest areas", "the game's words")
    -- Flight masters on the map, and flights on the route: told apart by their words.
    t:ok(ns:Get("mapLayer", "flights").label:find("on the map", 1, true) and not ns:Get("routeKindGroup", "flights").label:find("on the map", 1, true), "two things, two names")
    local found
    for _, it in ipairs(ns.menu:RouteItems()) do found = found or it.layer == "flights" end
    t:ok(found, "in the menu the Flow Router and the arrow open")
end)

ns:Register("test", "map menu: a menu of sections as one: a heading a section, but for one that has its own", function(t)
    local function said(items, leave)
        local o = {}
        for i, it in ipairs(ns.onMap.AsOne(items, leave or function() return false end)) do o[i] = it.rule and "-" or (it.caption and "#" or "") .. it.text end
        return table.concat(o, " ")
    end
    local R = { rule = true }
    t:eq(said({ { title = true, text = "T" }, R, { text = "a" }, R, R, { text = "b" }, R, { title = true, text = "U" }, { text = "c" }, R,
        { title = true, text = "V" }, { text = "own", caption = true }, { text = "d" }, R }), "a - b - #U c - #own d", "lines between, never two")
    t:eq(said({ { text = "a" }, { title = true, text = "U" }, { text = "c" } }, function(it) return it.text == "c" end), "a", "a section with nothing left: gone, its heading too")
end)
