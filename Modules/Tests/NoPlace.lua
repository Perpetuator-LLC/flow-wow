-- Self-tests for pointing at something with no place known (26.53.61): the world map and the minimap are cleared for as
-- long as it's pointed at, one line says why, and all of it is back after (MapOverlay.lua's M.none, MinimapPin.lua's
-- P.empty). What's drawn is counted on the real map, open or not; the game's functions are never stood in for.
local _, ns = ...
local with = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
-- With the map taken for open, a route of one step on it, a profession step beside it and no waypoint.
local STEP = "test:noplace"
local function onMap(fn)
    local M = ns.mapOverlay
    local id = WorldMapFrame and WorldMapFrame:GetMapID()
    if not id then return end
    local was = M._HoverKey()
    local pt = { map = id, x = 0.4, y = 0.4 }
    local side = { map = id, x = 0.6, y = 0.6 }
    with(M, "MapOpen", function() return true end, function()
    with(M, "_updateList", function() end, function()
    with(ns.db.nav, "mapRoute", true, function() with(ns.db.nav, "mapLines", true, function()
    with(ns.waypoint, "Get", function() return nil end, function()
    with(M, "OverviewOn", function() return false end, function()
    with(ns.nav, "profChoice", nil, function()
    with(ns.nav, "plan", { { goal = { key = STEP, kind = "kill", text = "Step", points = { pt } }, point = pt } }, function()
        M.HoverClear()
        M:Focus(nil, 0)
        local ok, err = pcall(fn, M, side)
        M.HoverClear()
        M:Focus(nil, 0)
        if not ok then error(err, 0) end
    end) end) end) end) end) end) end) end)
    M.Hover(was)
    if M.MapOpen() then M:Redraw() else M.HideDrawn() end
end
local function drawn(M)
    local n = 0
    for _, k in ipairs({ M._Drawn() }) do n = n + k end
    return n
end

ns:Register("test", "map: pointing at something with no place known clears the map and says why, and it's all back after", function(t)
    onMap(function(M, side)
        M:Redraw()
        local before = drawn(M)
        t:ok(before > 0 and M.none == nil, "the route is on the map: " .. before)
        M.HoverStop(nil, "Fishing", "any water in this zone")
        t:eq(drawn(M), 0, "nothing known: nothing of the route, its steps or its areas")
        t:eq(M.Banner(WorldMapFrame:GetMapID()), "Fishing: any water in this zone.", "one line says why")
        t:eq(M._HoverKey(), nil, "nothing is lit")
        M.HoverClear()
        t:ok(M.none == nil and drawn(M) == before, "left: everything is back at once")
        t:eq(M.Banner(WorldMapFrame:GetMapID()), nil, "and the line is gone")
        -- One with a place: alone, as before.
        local herb = { point = side, goal = { key = "gather:Test:herb", text = "Herb", points = { side } } }
        M.HoverStop(herb)
        t:ok(M.none == nil and M._HoverKey() == herb.goal.key and drawn(M) > 0, "a place known: it's shown")
        M.HoverStop(nil, "Another")
        t:ok(drawn(M) == 0 and M._OffStop() == nil, "from it to one with none: cleared")
        t:eq(M.none, "Another: Flow knows no place for it yet.", "no reason given: that Flow knows none")
        M.HoverStop(herb)
        t:ok(M.none == nil and drawn(M) > 0, "and back to it")
        -- What a click holds: away while something with no place is pointed at, there again after.
        M.HoldProf(herb)
        M.HoverClear()
        local held = drawn(M)
        t:ok(held > 0 and M._PointedKey() == herb.goal.key, "a kind a click holds")
        M.HoverStop(nil, "Another")
        t:eq(drawn(M), 0, "pointing at one with no place clears that too")
        M.HoverClear()
        t:ok(drawn(M) == held and M._PointedKey() == herb.goal.key, "and it's back after")
    end)
end)

ns:Register("test", "map: a step, a group of rare things, a line with nothing to go to: one rule for all with no place", function(t)
    onMap(function(M)
        with(M, "Redraw", function() end, function()
            M.PointAt("test:rare", { key = "test:rare", rare = true, along = true, title = "Pages", text = "Pages", left = 4, points = {}, parts = { { points = {} } } })
            has(t, M.none, "Flow knows no place for it yet", "a rare drop with none known")
            M.Hover("test:none", { key = "test:none", text = "Find the ring", points = {} })
            t:eq(M.none, "Find the ring: Flow knows no place for it yet.", "a step held back, in the Flow Tracker")
            M.Hover("test:none", { key = "test:none", text = "Find the ring", points = {} })
            t:ok(M.none ~= nil, "the same row again: still")
            M.Hover(STEP, ns.nav.plan[1].goal)
            t:ok(M.none == nil and M._HoverKey() == STEP, "one of the route's: found there")
            M.Hover("test:none", { key = "test:none", points = {} })
            M.Hover(nil)
            t:ok(M.none == nil and M._HoverKey() == nil, "left")
            with(ns.nav, "plan", { { goal = { key = "test:any", text = "Learn it", anywhere = true, points = { {} } } } }, function()
                M.Hover("test:any", ns.nav.plan[1].goal)
                has(t, M.none, "Learn it: you do it where you are", "a step of the route done anywhere")
                local none = M.none
                M.Hover("test:any", ns.nav.plan[1].goal)
                t:eq(M.none, none, "again: still")
            end)
            M.HoverProf({ Target = function() return nil end })
            has(t, M.none, "nothing to go to right now", "the professions' line with nothing to go to")
            M.HoverProf({ Target = function() return { kind = "here", goal = { key = "k", text = "Read the book", anywhere = true } } end })
            has(t, M.none, "Read the book: you do it where you are", "a profession step done where you stand")
            -- A group with places on the map that's open, while you're in another zone: they're shown, nothing is cleared.
            local spot = ns.nav.plan[1].point
            local group = { key = "test:rare2", rare = true, along = true, title = "Pages", text = "Pages", left = 4, points = {},
                            parts = { { points = { { map = spot.map, cont = 0, wx = 1, wy = 1, x = 0.3, y = 0.3 } } } } }
            with(ns.nav, "PlayerPos", function() return { map = -9, cont = 0, wx = 0, wy = 0, x = 0.5, y = 0.5 } end, function()
                M.Hover(group.key, group)
                t:ok(M.none == nil and M._OffStop() ~= nil, "a group's places on this map, you elsewhere: shown")
            end)
            -- Places, but none on this map: said with where they are, and the minimap keeps its own.
            -- (By its map only. It had a spot in the world too, the middle of Kalimdor: on 30 Dec the map open had that on it.)
            local far = { map = -5, x = 0.5, y = 0.5 }
            M.Hover("test:far", { key = "test:far", text = "Tigers", points = { far } })
            has(t, M.none, "Tigers", "one on another map")
            has(t, M.none, "right-click the map to zoom out", "how to get to it")
            t:eq(ns.minimapPin.empty, nil, "its place is known: the minimap isn't cleared")
            M.HoverStop({ point = far, goal = { key = "gather:x", text = "Herb", points = { far } } })
            has(t, M.none, "Herb isn't on this map", "a kind the same way")
        end)
    end)
end)

ns:Register("test", "minimap: cleared while something with no place is pointed at, all of it back at once", function(t)
    local P, M = ns.minimapPin, ns.mapOverlay
    local me = ns.nav:PlayerPos()
    if not (Minimap and me and me.wx) then return end
    local wasP, wasGoal, wasHidden = P.lastP, P.lastGoal, P.hidden
    local step = { key = "test:mini", text = "Step", points = { { cont = me.cont, wx = me.wx + 8, wy = me.wy, map = me.map } } }
    with(ns.db.nav, "minimapPin", true, function()
        P:Update(me, step.points[1], step, { 1, 0.5, 0 }, false)
        local shown = P.Pin():IsShown()
        with(M, "Redraw", function() end, function()
            M.HoverStop(nil, "Fishing", "any water")
            t:ok(P.empty and not P.Pin():IsShown(), "the step's mark is off it")
            t:ok(not (P.ProfPin() and P.ProfPin():IsShown()) and (P.nodesShown or 0) == 0, "and the profession's, and the rings of herbs and ore")
            P:Update(me, step.points[1], step, { 1, 0.5, 0 }, false)
            t:ok(not P.Pin():IsShown(), "the next look doesn't bring it back")
            M.HoverClear()
            t:ok(P.empty == nil and P.Pin():IsShown() == shown, "left: back, without waiting for the next look")
        end)
    end)
    if wasHidden or not wasP then P:Hide() else P:Update(wasP, nil, wasGoal) end
end)
