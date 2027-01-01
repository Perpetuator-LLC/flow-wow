-- Self-tests for the Flow Router's professions line (26.52.64): where it stands under the title, the one place
-- it, the arrow and the map go by (Nav/ProfTarget.lua), and what pointing at it does. Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); everything changed is put back.

local _, ns = ...

local with = ns.tests.With

local function herb(name, d, prof)
    return { d = d, spot = { name = name, prof = prof or "Herbalism", skill = 125, cont = 1, wx = d, wy = 0, map = 1443 } }
end
local FISH = { goal = { key = "skill:Fishing", prof = "Fishing", text = "Fish: Fishing 150 -> 175", area = true,
    points = { { cont = 1, wx = 500, wy = 0 }, { cont = 1, wx = 520, wy = 0 } } }, point = { cont = 1, wx = 500, wy = 0 }, d = 500 }
local COOK = { goal = { key = "skill:Cooking", prof = "Cooking", text = "Cook 5 x Roast Raptor", anywhere = true }, point = { cont = 1, wx = 0, wy = 0 }, d = 0 }

local function timers()
    local q = {}
    q.After = function(_, fn) q[#q + 1] = fn end
    q.Run = function() local n = #q; for i = 1, n do q[i]() end; for i = n, 1, -1 do table.remove(q, i) end end
    return q
end
-- Your professions as a test wants them: how their steps show, the step, what's near.
-- (With the professions' own lines off: they take this line's place for a herb or a vein, ProfDrawer.lua.)
local function profs(mode, choice, near, fn)
    local N = ns.nav
    with(ns.db.nav, "profRows", false, function()
    with(N, "ProfShow", function() return mode end, function()
    with(N, "profChoice", choice, function()
    with(ns.nearby, "NearYou", function() return near or {} end, fn) end) end) end)
end

ns:Register("test", "router: your waypoint's line, the professions' line and the rows each go under the title's last line", function(t)
    local M = ns.mapOverlay
    t:eq(M.HeadLayout(13).rows, -102, "one line, nothing standing: the rows where they always were")
    for _, h in ipairs({ 13, 17, 18, 26, 34, 39, 52 }) do   -- (one line, bigger letters, two and three lines, narrow)
        for _, on in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
            local at = M.HeadLayout(h, on[1], on[2])
            local what = string.format("title %d high, waypoint %s, professions %s: ", h, tostring(on[1]), tostring(on[2]))
            local y = -(M.TITLE_TOP + h)   -- the title's foot
            t:ok((at.wp ~= nil) == on[1] and (at.prof ~= nil) == on[2], what .. "a place for each line that's there, and no other")
            for _, name in ipairs({ "wp", "prof", "rows" }) do
                if at[name] then
                    t:ok(at[name] <= y, what .. name .. " starts under what's above it")
                    y = at[name] - (M.ROW_H - 2)
                end
            end
            -- The rows and the line that says there's more agree with it.
            for _, tall in ipairs({ 200, 420, 777 }) do
                local fit = M.HeadFit(tall, at, M.MAX_ROWS)
                t:ok(-at.rows + fit * M.ROW_H <= tall, what .. "the last row stands inside a Router " .. tall .. " tall")
                if fit > 1 then t:ok(-at.rows + (fit - 1) * M.ROW_H <= tall - 20, what .. "one row less leaves room for the line that says there's more") end
            end
        end
    end
    t:eq(M.HeadFit(100, M.HeadLayout(39, true, true), M.MAX_ROWS), 0, "a Router too short for any: none, not fewer than none")
end)

ns:Register("test", "router: the professions line never lies on the title, however long the title is", function(t)
    local M, N = ns.mapOverlay, ns.nav
    if not N:PlayerPos() then t:ok(true, "(your place isn't known here)") return end
    local nav = ns.db.nav
    with(nav, "mapListCollapsed", false, function()
    with(N, "blockedGoals", {}, function()
    with(N, "zoneNote", nil, function()
        for _, note in ipairs({ "", "Finishing The Barrens, Desolace and Thunder Bluff first",
            "Finishing The Barrens, Desolace, Stranglethorn Vale, Thousand Needles, Hillsbrad Foothills and Thunder Bluff first, then the next zone" }) do
            N.zoneNote = note ~= "" and note or nil
            profs("minimap", nil, { herb("Kingsblood", 85) }, function() M._updateList() end)
            local f = _G.FlowMapRoute
            local row, title = f.profRow, f.title
            t:ok(row:IsShown(), "the line is there")
            local _, _, _, _, y = row:GetPoint(1)
            local h = title:GetStringHeight() or 0
            t:ok(y <= -(M.TITLE_TOP + h), string.format("under a title %.0f high: at %.0f", h, y))
            local _, _, _, _, first = M._ListRows()[1]:GetPoint(1)
            t:ok(first <= y - row:GetHeight(), "and the first row under the line")
        end
    end) end) end)
    M._updateList()
    if not M.MapOpen() then _G.FlowMapRoute:Hide() end
end)

ns:Register("test", "professions: one place for the arrow, the Flow Router's line and the map", function(t)
    local PT, N, P = ns.profTarget, ns.nav, ns.minimapPin
    local near = { herb("Kingsblood", 85), herb("Liferoot", 120), herb("Kingsblood", 300), herb("Goldthorn", 400), herb("Fadeleaf", 500) }
    t:eq(PT.Pick("route", FISH, near), nil, "on the route: they're steps like any other")
    t:eq(PT.Pick("off", nil, near), nil, "off: nowhere")
    t:eq(PT.Pick("minimap", nil, {}), nil, "nothing near and no step: nothing to go to")
    local T = PT.Pick("minimap", nil, near)
    t:ok(T.kind == "node" and T.goal.text == "Pick Kingsblood" and T.d == 85 and T.pointer, "on the minimap only: the nearest herb, the minimap's pointer on it")
    T = PT.Pick("minimap", FISH, near)
    t:ok(T.kind == "node" and T.next == FISH, "a step 500 yd off and a herb at 85: the herb, the step after it")
    T = PT.Pick("minimap", FISH, { herb("Kingsblood", 301) })
    t:ok(T.kind == "step" and T.point == FISH.point and T.d == 500, "no herb within 300 yd: the step")
    t:eq(PT.Pick("minimap", COOK, {}).kind, "here", "a step you do where you stand: no place")
    for _, mode in ipairs({ "under", "beside", "echo" }) do
        T = PT.Pick(mode, FISH, near)
        t:ok(T.kind == "step" and T.pointer, mode .. ": the arrow follows the step, herbs near or not")
        T = PT.Pick(mode, nil, near)
        t:ok(T.kind == "node" and not T.pointer, mode .. " with no step: the nearest herb, and no arrow says otherwise")
    end
    -- The same place in all three.
    local f = N.arrowFrame
    if not (f and f.prof and N._updateProf and P and P.UpdateProf) or InCombatLockdown() then return end
    local p = { cont = 1, wx = 0, wy = 0, map = 1443 }
    local keepChoice = N.profChoice
    local keep = {}
    for _, k in ipairs({ "profX", "profY", "profPin", "profPt", "profGoal", "profColor", "profMini" }) do keep[k] = N.aim[k] end
    local sent
    with(P, "UpdateProf", function(_, _, pt, goal) sent = { pt = pt, goal = goal } end, function()
    with(N, "ProfPointerOn", function() return false end, function()
    with(N, "ProfMode", function() return "minimap" end, function()
        profs("minimap", nil, near, function()
            N._updateProf(p)
            local now = PT.Now()
            local stop = PT.Stop(now)
            t:ok(sent and sent.pt and sent.pt.wx == now.point.wx and sent.goal.key == now.goal.key, "the minimap's pointer goes to the target")
            t:ok(stop.point.wx == sent.pt.wx and stop.goal.key == sent.goal.key, "and so does the map")
            t:eq(table.concat(stop.names, ", "), "Kingsblood, Liferoot, Goldthorn", "the kinds the line names")
            t:eq(#stop.goal.points, 4, "every spot of those, not of the fourth kind")
        end)
        profs("minimap", nil, {}, function()
            N._updateProf(p)
            t:ok(sent.pt == nil and PT.Now() == nil and PT.Stop(nil) == nil, "nothing near: no pointer, and nothing on the map")
        end)
    end) end) end)
    N.profChoice = keepChoice
    for _, k in ipairs({ "profX", "profY", "profPin", "profPt", "profGoal", "profColor", "profMini" }) do N.aim[k] = keep[k] end
end)

ns:Register("test", "professions: the line's tooltip says what, how far, which zone and why", function(t)
    local PT = ns.profTarget
    local function words(T, o)
        local out = {}
        for _, l in ipairs(PT.Lines(T, o)) do
            t:ok(l[2] == nil or type(l[2][1]) == "number", "a colour from the theme: " .. l[1])
            out[#out + 1] = l[1]
        end
        return table.concat(out, "\n")
    end
    local function has(s, what, msg) t:ok(s:find(what, 1, true) ~= nil, msg .. ": " .. s) end
    local T = PT.Pick("minimap", FISH, { herb("Kingsblood", 85) })
    local s = words(T, { mode = "minimap", zone = "Desolace", spots = 12, names = { "Kingsblood", "Liferoot" }, rank = 163, prof = "Herbalism" })
    has(s, "Pick Kingsblood", "what")
    has(s, "85 yd away, in Desolace.", "how far and where")
    has(s, "Herbalism 163 (it needs 125): still raises your skill, until about 225.", "why")
    has(s, "Fish: Fishing 150 -> 175, 500 yd", "the step after it")
    has(s, "12 spots of Kingsblood, Liferoot", "what the map shows")
    has(s, "The minimap's pointer goes there.", "what points there")
    s = words(T, { mode = "minimap", zone = "Desolace", otherMap = true, spots = 12, names = { "Kingsblood" } })
    has(s, "then click Desolace", "on another map: how to get to it")
    t:ok(not s:find("On the map:", 1, true), "and nothing about spots you can't see")
    s = words(PT.Pick("beside", FISH, {}), { mode = "beside", rank = 150, prof = "Fishing", why = { "Why it's here: you chose it." }, after = "Cook 5 x Roast Raptor" })
    has(s, "500 yd away.", "a step: how far, with no zone known")
    has(s, "Your Fishing is 150 now.", "its skill")
    has(s, "Why it's here: you chose it.", "why it's there")
    has(s, "Cook 5 x Roast Raptor", "the one after it")
    has(s, "The profession arrow points there.", "what points there")
    has(words(PT.Pick("minimap", COOK, {}), {}), "Do it where you stand", "no place to go: says so")
    has(words(nil), "Nothing to go to right now", "nothing at all: says so")
end)

ns:Register("test", "hover list: pointing at the professions line puts its place on the map, and leaving takes it off", function(t)
    -- (26.53.105) In a dungeon too, where the game gives no place: it looked at nothing there, and passed.
    if not ns.nav:PlayerPos() then ns.nav.standAt = { map = 1443, x = 0.5, y = 0.5, cont = 1, wx = 0, wy = 0 } end
    local HL, M, RT = ns.hoverList, ns.mapOverlay, ns.routeTracker
    local was, collapsed = M._HoverKey(), ns.db.nav.mapListCollapsed
    ns.db.nav.mapListCollapsed = false
    M._updateList()
    local f = _G.FlowMapRoute
    local row, r1 = f.profRow, M._ListRows()[1]
    local fields, keep = { "goal", "key", "blocked", "isHidden", "fold" }, {}
    for _, k in ipairs(fields) do keep[k] = r1[k] end
    local q = timers()
    local near = { herb("Kingsblood", 85), herb("Liferoot", 120) }
    local function script(r, name, ...)
        local ok, err = pcall(r:GetScript(name), r, ...)
        t:ok(ok, name .. " runs: " .. tostring(err))
    end
    local redraws = 0
    with(HL, "After", q.After, function()
    with(M, "Redraw", function() redraws = redraws + 1 end, function()
    with(M, "MapOpen", function() return false end, function()
        profs("minimap", nil, near, function()
            script(row, "OnEnter")
            t:eq(M._HoverKey(), "nearby:Kingsblood", "on the line: the nearest herb is what the map lights")
            t:eq(M._OffStop().point.wx, 85, "at its own spot")
            t:eq(#M._OffStop().goal.points, 2, "with every spot of the kinds the line names")
            t:ok(not M.KeepProf(), "the same target a moment later: nothing worked out again")
            -- You walked: another one is nearest now.
            table.remove(near, 1)
            t:ok(M.KeepProf(), "another target: the map follows")
            t:eq(M._HoverKey(), "nearby:Liferoot", "to the one that's nearest now")
            -- To a row and back, without the map going back between them.
            r1.goal, r1.key, r1.blocked, r1.isHidden, r1.fold = FISH.goal, FISH.goal.key, nil, nil, nil
            script(row, "OnLeave")
            t:eq(M._HoverKey(), "nearby:Liferoot", "just left it: still lit")
            script(r1, "OnEnter")
            t:eq(M._HoverKey(), FISH.goal.key, "on the row under it: that row's step")
            q.Run()
            t:eq(M._HoverKey(), FISH.goal.key, "and no going back in between")
            t:ok(not M.KeepProf(), "the line isn't pointed at: it changes nothing on the map")
            script(r1, "OnLeave"); script(row, "OnEnter"); q.Run()
            t:eq(M._HoverKey(), "nearby:Liferoot", "from the row to the line: the same")
            script(row, "OnLeave"); q.Run()
            t:ok(M._HoverKey() == nil and M._OffStop() == nil and M.profHover == nil, "off the list: the map is as it was")
            -- A click with no step to open holds it.
            script(row, "OnClick", "LeftButton")
            t:ok(M._OffStop() ~= nil and M._PointedKey() == "nearby:Liferoot", "a click with no step: its place stays on the map")
            script(row, "OnEnter"); script(row, "OnLeave"); q.Run()
            t:ok(M._OffStop() ~= nil, "leaving the line doesn't take away what a click holds")
            M:Focus(nil, 0)
            M.HoverClear()
        end)
        -- (26.53.95) With a step a click opens that step's menu, your custom route first; "Open it" is on the right-click. The
        -- menu's Open is stood in for, so none is left on the screen.
        local function clicks(line, where)
            local menu, card
            with(ns.nav, "OpenStop", function(_, g) card = g end, function()
            with(ns.menu, "Open", function(_, items) menu = items end, function()
                local function has(text)
                    for _, it in ipairs(menu or {}) do if it.text == text then return true end end
                    return false
                end
                script(line, "OnClick", "LeftButton")
                t:eq(menu and menu[1].text, FISH.goal.text, where .. ", clicked: its step's menu")
                t:ok(menu and menu[3] and menu[2].text == "Only go here" and menu[3].customAdd and not has("Open it"), where .. ", clicked: your custom route first (only this, then do it first), and no Open it")
                menu = nil
                script(line, "OnClick", "RightButton")
                t:ok(menu and menu[1].text == FISH.goal.text and has("Open it"), where .. ", right-clicked: the same menu with Open it")
                t:eq(card, nil, where .. ": neither click opens the step's card by itself")
            end) end)
        end
        profs("minimap", FISH, {}, function()
            script(row, "OnEnter")
            t:ok(M._HoverKey() == FISH.goal.key and M._OffStop().goal == FISH.goal, "a step: its own area and point")
            clicks(row, "the Flow Router's line")
            t:eq(M._HoverKey(), FISH.goal.key, "and its place stays lit under the menu")
            script(row, "OnLeave"); q.Run()
        end)
        profs("minimap", nil, {}, function()
            script(row, "OnEnter")
            t:ok(M._HoverKey() == nil and M._OffStop() == nil, "nothing to go to: nothing lit")
            script(row, "OnClick", "LeftButton")
            t:ok(M._OffStop() == nil, "and a click holds nothing")
            script(row, "OnLeave"); q.Run()
        end)
        -- The Flow Tracker's line does the same.
        local nb = _G.FlowTracker and _G.FlowTracker.nearby
        if nb and RT then
            profs("beside", FISH, near, function()
                script(nb, "OnEnter")
                t:eq(M._HoverKey(), FISH.goal.key, "the Flow Tracker's line: the same place on the map")
                clicks(nb, "the Flow Tracker's line")
                script(nb, "OnLeave"); q.Run()
                t:eq(M._HoverKey(), nil, "and off again")
            end)
            profs("beside", nil, near, function()
                script(nb, "OnClick", "LeftButton")
                t:ok(M._OffStop() ~= nil and M._PointedKey() == "nearby:Liferoot", "the Flow Tracker's line with no step: a click holds its place on the map too")
                M:Focus(nil, 0)
                M.HoverClear()
            end)
        end
    end) end) end)
    HL.Flush()
    for _, k in ipairs(fields) do r1[k] = keep[k] end
    ns.db.nav.mapListCollapsed = collapsed
    M.Hover(was)
    M._updateList()
    if not M.MapOpen() then f:Hide() end
    GameTooltip:Hide()
    if ns.nav.ClickCursor then pcall(ns.nav.ClickCursor, ns.nav, false) end
end)

ns:Register("test", "tracker: the zone's note keeps its second line inside the Flow Tracker", function(t)
    local RT = ns.routeTracker
    t:eq(RT.NoteRoom(12), RT.NOTE_ROOM, "one line: as before")
    t:ok(RT.NoteRoom(24) >= 24 and RT.NoteRoom(36) >= 36, "two and three: as much room as they take")
    t:eq(RT.NoteRoom(nil), RT.NOTE_ROOM, "not known: one line's")
    local f = _G.FlowTracker
    if f and f.zone and f.zone:IsShown() and f.body:IsShown() then
        local _, _, _, _, y = f.zone:GetPoint(1)
        t:ok(f.body:GetHeight() >= -y + (f.zone:GetStringHeight() or 0), "the note ends inside the tracker now")
    end
end)
