-- Self-tests for lists you point along (Modules/HoverList.lua, 0.35.857): no gap between rows,
-- and going back to your step waits a moment after the mouse leaves. Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); everything changed is put back.

local _, ns = ...

local with = ns.tests.With

-- A row as the lists make them, without a frame: a top anchor, a height, insets.
local function fakeRow(y, h, parent)
    local r = { y = y, h = h, insets = { 0, 0, 0, 0 } }
    function r:GetPoint() return "TOPLEFT", parent, "TOPLEFT", 8, self.y end
    function r:GetHeight() return self.h end
    function r:IsShown() return true end
    function r:SetHitRectInsets(l, rr, tp, b) self.insets = { l, rr, tp, b } end
    function r:GetHitRectInsets() return unpack(self.insets) end
    return r
end

-- Every timer a test's hover lists start, kept to be run when the test says.
local function timers()
    local q = {}
    q.After = function(_, fn) q[#q + 1] = fn end
    q.Run = function() local n = #q; for i = 1, n do q[i]() end; for i = n, 1, -1 do table.remove(q, i) end end
    return q
end

ns:Register("test", "hover list: neighbouring rows' mouse areas touch, in every list you point along", function(t)
    local HL = ns.hoverList
    local parent = {}
    -- A row 16 tall every 18: a 2-pixel gap until its area covers it.
    local a, b = fakeRow(-100, 16, parent), fakeRow(-118, 16, parent)
    t:eq((HL.WidestGap({ a, b })), 2, "16 tall every 18: a gap of 2 the mouse falls into")
    t:eq(HL.Cover(a, 18, 16), 2, "the row's area reaches down 2")
    HL.Cover(b, 18, 16)
    t:eq((HL.WidestGap({ a, b })), 0, "covered: the rows' areas touch")
    local top, bottom = HL.HitSpan(a)
    t:eq(top, -100, "its top where it was")
    t:eq(bottom, -118, "its bottom where the next row starts")
    t:eq(HL.Cover(fakeRow(0, 18, parent), 18, 18), 0, "rows that touch: nothing to cover")
    -- (26.53.43) A heading between two groups of rows is no gap; a hidden one, another list's or one elsewhere explains none.
    local above, under, head = fakeRow(0, 32, parent), fakeRow(-52, 32, parent), fakeRow(-36, 12, parent)
    t:eq((HL.WidestGap({ above, under })), 20, "20 with nothing in it: a gap")
    t:eq((HL.WidestGap({ above, under }, false, { head })), 0, "a heading stands there: none")
    t:eq((HL.WidestGap({ above, under, fakeRow(-90, 32, parent) }, false, { head })), 6, "the gap after it still counts")
    t:eq((HL.WidestGap({ above, under }, false, { fakeRow(4, 12, parent), fakeRow(-36, 12, {}) })), 20, "a heading over the list, or in another: still a gap")
    head.IsShown = function() return false end
    t:eq((HL.WidestGap({ above, under }, false, { head })), 20, "one that's hidden: still a gap")
    -- The lists themselves, as built (all rows: the ones past the end stand where they'd go).
    local function check(name, rows, shownOnly, heads)
        if not rows or #rows < 2 then return end
        local gap, n = HL.WidestGap(rows, not shownOnly, heads)
        -- (0.35.863) Within a hundredth of a pixel: the game's sizes come back with float noise
        -- (7e-05 in Flow Router at UI scale 0.64), a gap no mouse falls into.
        if n >= 2 then t:near(gap, 0, 0.01, name .. ": no gap between rows (" .. n .. " rows)") end
    end
    local M = ns.mapOverlay
    check("Flow Router", M and M._ListRows and M._ListRows())
    -- (26.53.43: only the rows shown. Since "On your way" the others stay where they last were, above or under its heading.)
    local FT = _G.FlowTracker
    check("Flow Tracker", FT and FT.rows, true, FT and { FT.way })
    for i, r in ipairs(FT and FT.rows or {}) do
        local from, to = HL.HitSpan(r)
        if from then t:near(from - to, 17, 0.01, "Flow Tracker: row " .. i .. " reaches down to the next") end
    end
    local QRf = ns.questReview and ns.questReview._Frame and ns.questReview._Frame()
    check("Flow Quest Log", QRf and QRf.rows)
    local QLf = ns.questLine and ns.questLine._Frame and ns.questLine._Frame()
    check("Flow Quest Line", QLf and QLf.rows)
    local DWf = ns.dungeonWindow and ns.dungeonWindow._Frame and ns.dungeonWindow._Frame()
    if DWf then
        local both = {}
        for _, h in ipairs(DWf.headers or {}) do both[#both + 1] = h end
        for _, r in ipairs(DWf.rows or {}) do both[#both + 1] = r end
        check("Flow Dungeon Quests", both, true)
        check("Flow Dungeon Quests' dungeons", DWf.listRows, true, DWf.listHeads)
    end
    -- A menu with a line across, as it's laid out.
    local Menu = ns.menu
    if Menu and Menu._Rows then
        local ok = pcall(Menu.Open, Menu, { { title = true, text = "Test" }, { text = "One", func = function() end },
            { sep = true }, { text = "Two", func = function() end } })
        if ok then check("menus", (Menu._Rows()), true) end
        pcall(Menu.Close, Menu)
    end
end)

ns:Register("test", "hover list: moving to the next row within the grace doesn't go back to your step; leaving does", function(t)
    local HL = ns.hoverList
    local q = timers()
    local cleared = 0
    with(HL, "After", q.After, function()
        local h = HL.New("test", function() cleared = cleared + 1 end)
        local a, b = {}, {}
        h:Enter(a)
        h:Leave(a)
        t:eq(#q, 1, "leaving a row starts the wait")
        t:ok(h:Waiting(), "waiting to go back")
        t:eq(cleared, 0, "not back yet: the mouse may be on its way to the next row")
        h:Enter(b)
        t:ok(not h:Waiting(), "the next row entered: no longer waiting")
        q.Run()
        t:eq(cleared, 0, "the wait runs out after the next row was entered: nothing goes back")
        -- A late leave from the row already left behind changes nothing.
        h:Leave(a)
        t:eq(#q, 0, "a leave from a row the mouse already left: no wait")
        -- Off the list: back once the wait has run out.
        h:Leave(b)
        t:eq(cleared, 0, "just left: not yet")
        q.Run()
        t:eq(cleared, 1, "left the list: back to your step after the grace")
        q.Run()
        t:eq(cleared, 1, "once")
        -- Flush (tests) settles a wait now.
        h:Enter(a); h:Leave(a)
        HL.Flush()
        t:eq(cleared, 2, "Flush: back now")
        t:ok(HL.GRACE > 0 and HL.GRACE <= 0.3, "the grace is short: " .. tostring(HL.GRACE))
    end)
end)

-- The way a mouse does it: OnEnter on a row, OnLeave, OnEnter on the next; the steps the map
-- lights, and whether it went back between them.
ns:Register("test", "hover list: pointing down Flow Tracker's and Flow Router's rows, as a mouse does", function(t)
    local HL, M, RT = ns.hoverList, ns.mapOverlay, ns.routeTracker
    local plan = ns.nav and ns.nav.plan or {}
    local g1, g2 = plan[1] and plan[1].goal, plan[2] and plan[2].goal
    if not (g1 and g2 and g1.key and g2.key and g1.key ~= g2.key and M and M._HoverKey) then
        t:ok(true, "(no two steps on the route to point at)") return
    end
    local was = M._HoverKey()
    local q = timers()
    local function script(r, name, ...)
        local fn = r:GetScript(name)
        if not fn then return true end
        local ok, err = pcall(fn, r, ...)
        if not ok then t:ok(false, name .. ": " .. tostring(err)) end
        return ok
    end
    with(HL, "After", q.After, function()
        -- Flow Tracker.
        local rows = _G.FlowTracker and _G.FlowTracker.rows
        if RT and rows and rows[1] and rows[2] then
            local r1, r2 = rows[1], rows[2]
            local keep = { r1.goal, r1.key, r1.blocked, r2.goal, r2.key, r2.blocked }
            r1.goal, r1.key, r1.blocked = g1, g1.key, nil
            r2.goal, r2.key, r2.blocked = g2, g2.key, nil
            local backs = 0
            with(RT, "HoverClear", function() backs = backs + 1; M.Hover(nil) end, function()
                script(r1, "OnEnter")
                t:eq(M._HoverKey(), g1.key, "tracker: the first row's step is lit")
                script(r1, "OnLeave")
                t:eq(M._HoverKey(), g1.key, "tracker: just left it, still lit (no flash back to your step)")
                script(r2, "OnEnter")
                t:eq(M._HoverKey(), g2.key, "tracker: the next row's step")
                q.Run()
                t:eq(backs, 0, "tracker: row to row, never back to your step")
                script(r2, "OnLeave")
                t:eq(backs, 0, "tracker: off the list, not at once")
                q.Run()
                t:eq(backs, 1, "tracker: off the list, back after the grace")
                t:eq(M._HoverKey(), nil, "tracker: nothing lit then")
            end)
            r1.goal, r1.key, r1.blocked, r2.goal, r2.key, r2.blocked = unpack(keep, 1, 6)
        end
        -- Flow Router: a row, its own dot, the next row.
        local lr = M._ListRows and M._ListRows()
        if lr and lr[1] and lr[2] then
            local r1, r2 = lr[1], lr[2]
            local fields = { "goal", "key", "blocked", "isHidden", "fold" }
            local keep = {}
            for i, r in ipairs({ r1, r2 }) do
                keep[i] = {}
                for _, k in ipairs(fields) do keep[i][k] = r[k] end
                r.blocked, r.isHidden, r.fold = nil, nil, nil
            end
            r1.goal, r1.key = g1, g1.key
            r2.goal, r2.key = g2, g2.key
            local goActive = r1.go and r1.go.active
            if r1.go then r1.go.active = false end
            local backs = 0
            with(M, "HoverClear", function() backs = backs + 1 end, function()
                script(r1, "OnEnter")
                t:eq(M._HoverKey(), g1.key, "router: the first row's step is lit")
                if r1.go then
                    -- (0.35.904) The row's OnEnter redraws the map, and a redraw lists the rows again: the top
                    -- row's dot is "where you're heading" once more (an open map failed this). Not that dot.
                    script(r1, "OnLeave"); r1.go.active = false; script(r1.go, "OnEnter")
                    t:eq(M._PreviewKey(), g1.key, "router: its dot previews the route through it")
                    script(r1.go, "OnLeave"); script(r1, "OnEnter")
                    t:eq(M._PreviewKey(), nil, "router: back on the row, the preview goes")
                    t:eq(M._HoverKey(), g1.key, "router: and its step stays lit")
                end
                script(r1, "OnLeave")
                t:eq(M._HoverKey(), g1.key, "router: just left it, still lit")
                script(r2, "OnEnter")
                t:eq(M._HoverKey(), g2.key, "router: the next row's step")
                q.Run()
                t:eq(backs, 0, "router: row to row (and to its dot), never back to your step")
                script(r2, "OnLeave")
                q.Run()
                t:eq(backs, 1, "router: off the list, back after the grace")
            end)
            M.HoverClear()
            if r1.go then r1.go.active = goActive end
            for i, r in ipairs({ r1, r2 }) do
                for _, k in ipairs(fields) do r[k] = keep[i][k] end
            end
            if M._updateList then pcall(M._updateList) end
        end
    end)
    HL.Flush()
    M.Hover(was)
    GameTooltip:Hide()
    if ns.nav and ns.nav.ClickCursor then pcall(ns.nav.ClickCursor, ns.nav, false) end
end)
