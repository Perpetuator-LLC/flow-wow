-- Self-tests for 26.53.72: the Flow Router's rows written only when they're new and over frames, the map drawn once for
-- what's pointed at, and a click that changes the route gathering it over frames.

local _, ns = ...
local with = ns.tests.With
local PJ, TU = ns.planJob, ns.turns

-- What's put in Flow's line waits in q; step() = one turn. A keyed one waits once.
local function held(fn)
    local q, keyed = {}, {}
    local function put(f) q[#q + 1] = f end
    local function once(key, f)
        if keyed[key] then return false end
        keyed[key] = true
        put(function() keyed[key] = nil; f() end)
        return true
    end
    with(PJ, "stand", true, function() with(TU, "Next", put, function() with(TU, "Once", once, function() with(TU, "After", function(_, f) put(f) end, function()
        fn(q, function() local f = table.remove(q, 1); if f then f() return true end return false end)
    end) end) end) end)
end
local function steps(name, n)
    local out = {}
    for i = 1, n do
        local g = { key = "test:" .. name .. i, text = "Step " .. name .. i, points = {} }
        out[i] = { goal = g, point = { cont = 1, wx = i, wy = 0, map = 1412 }, leg = i, cum = i }
    end
    return out
end
-- The Router open on a plan of its own. fn(rows, setPlan)
local function router(t, plan, fn)
    local M, N, nav = ns.mapOverlay, ns.nav, ns.db.nav
    local offset = M.listOffset
    with(nav, "mapListCollapsed", false, function() with(nav, "wayFolded", true, function() with(nav, "profRows", false, function()
    with(M, "MapOpen", function() return true end, function() with(M, "HeadFit", function(_, _, most) return math.min(most, 10) end, function()
    with(N, "PlayerPos", function() return { cont = 1, map = 1412, wx = 0, wy = 0, x = 0.5, y = 0.5 } end, function()
    with(N, "plan", plan, function() with(N, "blockedGoals", {}, function() with(N, "hiddenGoals", {}, function() with(N, "profChoice", nil, function()
    with(ns.rareDrops, "OnWay", function() return {} end, function() with(ns.onYourWay, "List", function() return {} end, function()
        M.listOffset = 0
        M._updateList()
        fn(M._ListRows(), function(p) N.plan = p end)
    end) end) end) end) end) end) end) end) end) end) end) end)
    M.listOffset = offset
    M._updateList()
    if not M.MapOpen() and _G.FlowMapRoute then _G.FlowMapRoute:Hide() end
end

ns:Register("test", "ui: only what's new is written on a frame", function(t)
    local U, n = ns.ui, { text = 0, set = 0, clear = 0 }
    local f = { SetText = function() n.text = n.text + 1 end, SetPoint = function() n.set = n.set + 1 end, ClearAllPoints = function() n.clear = n.clear + 1 end }
    t:ok(U.Say(f, "a") and not U.Say(f, "a") and U.Say(f, "b"), "words: new, the same, new")
    t:eq(n.text, 2, "written twice")
    t:ok(U.Across(f, -10) and not U.Across(f, -10) and U.Across(f, -28), "a place: new, the same, new")
    t:ok(n.clear == 2 and n.set == 4, "fastened twice")
    t:ok(U.New(f, "look", true, nil, 3) and not U.New(f, "look", true, nil, 3) and U.New(f, "look", true, false, 3), "a look: nil isn't false")
    t:ok(U.New(f, "other", true, nil, 3), "each look by its own name")
end)

ns:Register("test", "map: filling the Flow Router again writes nothing that's there already", function(t)
    router(t, steps("a", 6), function(rows, setPlan)
        t:ok(rows[1]:IsShown() and tostring(rows[1].text:GetText()):find("Step a1", 1, true) ~= nil, "the first step is on top: " .. tostring(rows[1].text:GetText()))
        local writes = 0
        for i = 1, 8 do
            for _, w in ipairs({ rows[i], rows[i].text, rows[i].leg }) do
                w.SetText = function(self, ...) writes = writes + 1; self.SetText = nil; self:SetText(...) end
                w.SetPoint = function() writes = writes + 1 end
            end
        end
        local ok, err = pcall(ns.mapOverlay._updateList)
        local same = writes
        local other = steps("a", 6)
        other[2] = steps("b", 2)[2]
        setPlan(other)
        local ok2, err2 = pcall(ns.mapOverlay._updateList)
        for i = 1, 8 do for _, w in ipairs({ rows[i], rows[i].text, rows[i].leg }) do w.SetText, w.SetPoint = nil, nil end end
        t:ok(ok and ok2, "ran: " .. tostring(err or err2))
        t:eq(same, 0, "nothing new: nothing written")
        t:eq(writes, 1, "one step another: one row's words")
        t:ok(tostring(rows[2].text:GetText()):find("Step b2", 1, true) ~= nil, "and it's the new one: " .. tostring(rows[2].text:GetText()))
    end)
end)

ns:Register("test", "map: the Flow Router fills over frames from the top, and opens on the right first step", function(t)
    local M = ns.mapOverlay
    router(t, steps("a", 6), function(rows, setPlan)
        held(function(q, step)
            with(TU, "Share", function() return 0 end, function()   -- (no room at all: it rests wherever it may)
                local function first() return tostring(rows[1].text:GetText()):match("Step (%w+)") end
                setPlan(steps("b", 6))
                M.FillRows()
                t:eq(first(), "a1", "asked for while you play: not in this frame")
                M.FillRows(); M.FillRows()
                t:eq(#q, 1, "asked again meanwhile: one fill")
                local n, both = 0, true
                while step() and n < 200 do
                    n = n + 1
                    for i = 1, 6 do   -- (a row's words and its step go together)
                        if tostring(rows[i].text:GetText()):match("Step (%w+)") ~= tostring(rows[i].key):match("test:(%w+)") then both = false end
                    end
                end
                t:ok(n > 6 and n < 200, "over frames: " .. n)
                t:ok(both, "no row said one step and led to another")
                t:ok(first() == "b1" and rows[6].key == "test:b6" and not rows[7]:IsShown(), "whole at the end")
                -- Shut, another route meanwhile, and open again.
                setPlan(steps("c", 5))
                M.RouterShown()
                t:eq(first(), "c1", "opened: the right first step in that very frame")
                t:ok(rows[1]:IsShown() and not rows[3]:IsShown(), "and no step of the old route under it")
                n = 0
                while step() and n < 200 do n = n + 1 end
                t:ok(rows[5].key == "test:c5" and rows[5]:IsShown() and not rows[6]:IsShown(), "the rest a moment later")
                M.RouterShown()
                t:ok(rows[5]:IsShown(), "opened again with the same route: nothing goes away")
                while step() and n < 400 do n = n + 1 end
            end)
        end)
    end)
end)

ns:Register("test", "map: pointing at six rows in a frame draws the map once, and fills no row", function(t)
    local M, MP = ns.mapOverlay, ns.minimapPin
    local drawn, whole, fills, areas = 0, 0, 0, 0
    local was = M._HoverKey()
    held(function(_, step)
        with(M, "MapOpen", function() return true end, function() with(M, "Redraw", function(_, mapOnly) drawn = drawn + 1; if not mapOnly then whole = whole + 1 end end, function()
        with(M, "FillRows", function() fills = fills + 1 end, function() with(MP, "UpdateAreas", function() areas = areas + 1 end, function()
            for i = 1, 6 do
                local g = { key = "test:p" .. i, text = "P" .. i, points = { { cont = 1, wx = i, wy = 0, map = 1412 } } }
                M.PointAt(g.key, g)
                if i < 6 then M.HoverClear() end
            end
            t:eq(drawn + areas, 0, "nothing in the mouse's own frame")
            while step() do t:ok(drawn <= 1, "once") end
            t:ok(drawn == 1 and areas == 1, "the map once, the minimap once: " .. drawn .. ", " .. areas)
            t:ok(whole == 0 and fills == 0, "the rows beside it as they were")
            M.HoverClear()
            while step() do drawn = drawn + 0 end
        end) end) end) end)
    end)
    M.Hover(was)
end)

ns:Register("test", "route: hiding a step, or bringing it back, gathers the route over frames", function(t)
    local N, nav = ns.nav, ns.db.nav
    local whole, asked = 0, 0
    with(nav, "hidden", {}, function() with(nav, "kindGroups", {}, function() with(ns, "Print", function() end, function()
    with(N, "Collect", function() whole = whole + 1 end, function() with(N, "Ticked", function() asked = asked + 1 end, function()
        N:Hide("test:h1")
        t:eq(nav.hidden["test:h1"], true, "hidden")
        N:HideLevels("test:h2")
        N:Unhide("test:h1")
        t:eq(nav.hidden["test:h1"], nil, "back")
        N:SetGroup("flights", true)
    end) end) end) end) end)
    t:eq(whole, 0, "never whole, in the click's own frame")
    t:eq(asked, 4, "each asks for it a source a frame")
end)
