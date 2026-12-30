-- Self-tests for "an area's kills on one row" (Modules/Nav/Areas.lua, AR.Fold, 0.35.861).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case: Hate the Hatefury and Befouled by Satyr in Desolace, nine "kill this kind of satyr"
-- objectives in the same camps. They were one area group (planned together), and the Flow Tracker
-- showed one line for each.

local _, ns = ...

local with = ns.tests.With
local function at(x, y) return { cont = 1, wx = x, wy = y, map = 1443, x = 0.5, y = 0.5 } end

local BEFOULED, HATEFURY, OTHER = 987654601, 987654602, 987654603
local GROUP = "area:" .. BEFOULED .. ":1"

-- One objective step: kill `need` of `name` for quest `qid`, done in the satyr camps.
local function kill(qid, i, title, name, have, need, x, y)
    return { key = qid .. ":" .. i, kind = "kill", title = title, level = 33, areaGroup = GROUP, areaSize = 9,
        text = string.format("%s: %d -> %d %s slain", title, have, need, name), target = name,
        npcs = { name }, points = { at(x, y), at(x + 40, y + 10), at(x + 20, y + 40) },
        details = { "Quest: " .. title, "Objective: " .. name, name .. ": level 33-34, 1 in 2 drop" } }
end

-- The route: two quests' kills in one camp, a hand-in there, a named mob there, then a step elsewhere.
local function satyrPlan()
    local g = {
        kill(BEFOULED, 1, "Befouled by Satyr", "Hatefury Rogue", 3, 7, 0, 0),
        kill(HATEFURY, 4, "Hate the Hatefury", "Hatefury Felsworn", 1, 2, 60, 0),
        { key = OTHER .. ":done", kind = "turnin", title = "Other", text = "Turn in: Other", areaGroup = GROUP, points = { at(30, 30) } },
        kill(BEFOULED, 2, "Befouled by Satyr", "Hatefury Felsworn", 0, 7, 70, 20),
        { key = OTHER .. ":1", kind = "kill", title = "Other", text = "Other: 0 -> 1 Prince Kaz slain", target = "Prince Kaz",
          areaGroup = GROUP, npcs = { "Prince Kaz" }, points = { at(90, 90) }, details = {} },
        kill(HATEFURY, 3, "Hate the Hatefury", "Hatefury Shadowstalker", 0, 2, 100, 10),
        { key = "987654604:1", kind = "kill", title = "Far", text = "Far: 0 -> 5 Boar slain", target = "Boar",
          npcs = { "Boar" }, points = { at(4000, 0), at(4050, 0) }, details = {} },
        kill(BEFOULED, 3, "Befouled by Satyr", "Hatefury Betrayer", 7, 7, 120, 0),   -- done: drops from the text
    }
    local plan = {}
    for i, goal in ipairs(g) do plan[i] = { goal = goal, point = goal.points[1], leg = 10 * i, cum = 0 } end
    return plan, g
end

local function keys(plan)
    local out = {}
    for i, s in ipairs(plan) do out[i] = s.goal.key end
    return table.concat(out, ",")
end

ns:Register("test", "area row: an area's kills from two quests are one row, with every count", function(t)
    local AR = ns.areas
    local plan = satyrPlan()
    local fold = AR.Fold(plan, true)
    t:eq(#fold.rows, 4, "four rows: the kills, the hand-in, the named mob, the far step")
    t:eq(fold.rows[1].i, 1, "the row stands where its first step is")
    local members = fold.members[1]
    t:eq(members and #members, 5, "every kill of the camp is on it (the finished one too, till the game drops it)")
    for _, i in ipairs({ 2, 4, 6, 8 }) do t:eq(fold.leadOf[i], 1, "step " .. i .. " is on the first row") end
    t:eq(fold.rowOf[3], 2, "the hand-in in the same camp is its own row")
    t:eq(fold.rowOf[5], 3, "the named mob (one spot, one to kill) is its own row")
    t:eq(fold.rowOf[7], 4, "the step elsewhere is its own row")
    local text, quests = AR.FoldText(members)
    t:eq(text, "Kill Hatefury: Rogue 3/7, Felsworn 1/2 + 0/7, Shadowstalker 0/2", "one line, every kind's count")
    t:eq(quests and table.concat(quests, ", "), "Befouled by Satyr, Hate the Hatefury", "and both quests")
    t:ok(AR.FoldShort(members) == "Kill Hatefury: 3 kinds (2 quests)", "the arrow's words: " .. tostring(AR.FoldShort(members)))
    local line = ns.nav:FormatStop(1, members[1], "19", members)
    t:ok(line:find("Kill Hatefury: Rogue 3/7", 1, true) and line:find("(Befouled by Satyr, Hate the Hatefury)", 1, true),
        "the Flow Tracker's and Flow Router's line: " .. line)
    t:ok(not line:find("this area:", 1, true), "no \"this area: n steps\" on it")
    -- Off (Do everything in an area together): a row each, as before.
    t:eq(#AR.Fold(plan, false).rows, #plan, "area groups off: a row for every step")
end)

ns:Register("test", "area row: a finished objective drops from the row's text; the last one left is a row of its own", function(t)
    local AR = ns.areas
    local plan = satyrPlan()
    local members = AR.Fold(plan, true).members[1]
    local text = AR.FoldText(members)
    t:ok(not text:find("Betrayer", 1, true), "Betrayer 7/7 is done: not on the row")
    members[1].text = "Befouled by Satyr: 7 -> 7 Hatefury Rogue slain"
    text = AR.FoldText(members)
    t:ok(not text:find("Rogue", 1, true), "the Rogues killed: gone from the row: " .. text)
    t:ok(text:find("Felsworn", 1, true) ~= nil, "the rest stay")
    -- The game drops finished objectives from the route: with one kill left the row is that step's own.
    local left = { plan[3], plan[6], plan[7] }
    local fold = AR.Fold(left, true)
    t:eq(fold.members[2], nil, "one kill left: no folded row")
    t:eq(#fold.rows, 3, "a row each")
end)

ns:Register("test", "area row: only what's shown changes, the route is planned the same", function(t)
    local AR, N, P = ns.areas, ns.nav, ns.planner
    local plan = satyrPlan()
    local before = keys(plan)
    AR.Fold(plan, true)
    pcall(AR.FoldOf, plan)
    N:PlanLabels(plan)
    t:eq(keys(plan), before, "folding leaves the plan's steps and order as they were")
    t:eq(#plan, 8, "and every step is still on it")
    -- Through the planner: each objective is still its own step of the plan.
    local _, goals = satyrPlan()
    local okP, planned = pcall(P.Plan, P, at(-100, 0), goals, {})
    t:ok(okP and planned, "the planner takes them: " .. tostring(okP or planned))
    local on = {}
    for _, s in ipairs(okP and planned or {}) do on[s.goal.key] = (on[s.goal.key] or 0) + 1 end
    for _, k in ipairs({ BEFOULED .. ":1", HATEFURY .. ":4", BEFOULED .. ":2", HATEFURY .. ":3" }) do
        t:eq(on[k], 1, k .. ": one step of the plan, as before")
    end
end)

ns:Register("test", "area row: the row's steps share its number on the map; the rows after it count on", function(t)
    local plan = satyrPlan()
    local labels
    with(ns.db.nav, "areaGroups", nil, function() labels = ns.nav:PlanLabels(plan) end)
    local function num(l) return tostring(l):match("^(%d+)") end
    t:eq(num(labels[1]), "1", "the row is 1")
    t:eq(num(labels[4]), "1", "a later kill of it is 1 on the map too")
    t:eq(num(labels[3]), "2", "the hand-in is 2")
    t:eq(num(labels[5]), "3", "the named mob 3")
    t:eq(num(labels[7]), "4", "the far step 4")
end)

ns:Register("test", "area row: the row's tooltip names each objective and quest, Ctrl the details", function(t)
    local AR = ns.areas
    local members = AR.Fold(satyrPlan(), true).members[1]
    local function texts(lines)
        local out = {}
        for _, l in ipairs(lines) do out[#out + 1] = l[1] end
        return table.concat(out, "\n")
    end
    local short = texts(AR.FoldLines(members, false))
    t:ok(short:find("Befouled by Satyr", 1, true) and short:find("Hate the Hatefury", 1, true), "both quests")
    t:ok(short:find("Hatefury Rogue 3/7", 1, true) and short:find("Hatefury Shadowstalker 0/2", 1, true), "each objective with its count")
    t:ok(not short:find("1 in 2 drop", 1, true) and short:find("Hold Ctrl", 1, true), "details wait for Ctrl")
    local long = texts(AR.FoldLines(members, true))
    t:ok(long:find("Hatefury Rogue: level 33-34, 1 in 2 drop", 1, true) ~= nil, "Ctrl: each one's mobs and drop rates")
    t:ok(not long:find("Quest: ", 1, true), "not the card's own Quest: line again")
    -- Any of the row's steps, pointed at anywhere (map, minimap), gives the row's tooltip.
    local lines = {}
    local tt = { AddLine = function(_, text) lines[#lines + 1] = tostring(text) end, AddDoubleLine = function() end }
    local plan = satyrPlan()
    with(ns.db.nav, "areaGroups", nil, function()
        with(ns.nav, "plan", plan, function()
            with(ns.nav, "MoreHeld", function() return true end, function() ns.nav:FillTooltip(tt, plan[4].goal, "Click: open it.") end)
        end)
    end)
    local all = table.concat(lines, "\n")
    t:ok(all:find("In this area", 1, true) and all:find("Hatefury Shadowstalker 0/2", 1, true), "a step of the row: the row's tooltip")
    lines = {}
    with(ns.db.nav, "areaGroups", nil, function()
        with(ns.nav, "plan", plan, function() ns.nav:FillTooltip(tt, plan[3].goal) end)
    end)
    t:ok(not table.concat(lines, "\n"):find("In this area", 1, true), "the hand-in keeps its own tooltip")
end)

ns:Register("test", "area row: the arrow goes to the nearest spot of any kind still to do, marks every kind", function(t)
    local AR, N = ns.areas, ns.nav
    local members = AR.Fold(satyrPlan(), true).members[1]
    local function spotOf(g) return g.points[1], math.abs(g.points[1].wx - 95) end
    local g, pt = AR.Nearest(members, spotOf)
    t:eq(g and g.target, "Hatefury Shadowstalker", "nearest to 95: the Shadowstalkers at 100")
    t:eq(pt and pt.wx, 100, "their spot")
    local function nearBetrayer(goal) return goal.points[1], math.abs(goal.points[1].wx - 120) end
    g = AR.Nearest(members, nearBetrayer)
    t:ok(g and g.target ~= "Hatefury Betrayer", "a finished kind isn't pointed at")
    t:ok(AR.Nearer(200, 100) and not AR.Nearer(200, 180) and not AR.Nearer(40, 20), "only a clearly nearer spot takes over")
    local names = table.concat(AR.FoldNpcs(members), ",")
    t:ok(names:find("Hatefury Rogue", 1, true) and names:find("Hatefury Shadowstalker", 1, true), "every kind is marked: " .. names)
    local plan = satyrPlan()
    local marks = ns.routeMarks.Names({ plan = plan, choice = { goal = plan[1].goal }, fold = AR.Fold(plan, true), here = function(i) return N.IsHere(plan, i, nil, 1) end })
    t:eq((marks["hatefury shadowstalker"] or {}).rank, "here", "the marks over heads take every kind of the first row")
end)

ns:Register("test", "area row: Flow Router lists the row once, with the yards of all its steps", function(t)
    local M = ns.mapOverlay
    if not (M and M.RouteEntries) then t:ok(false, "M.RouteEntries is missing") return end
    local plan = satyrPlan()
    local entries = M.RouteEntries(plan, ns.areas.Fold(plan, true))
    t:eq(#entries, 4, "four rows for eight steps")
    t:eq(entries[1].members and #entries[1].members, 5, "the first is the camp's kills")
    t:eq(entries[1].leg, 10 + 20 + 40 + 60 + 80, "its yards are all of theirs")
    t:eq(entries[2].stop.goal.key, OTHER .. ":done", "then the hand-in")
    t:eq(#M.RouteEntries(plan, nil), 8, "unfolded: a row a step")
end)

ns:Register("test", "click: the Flow Tracker shows an area's kills as one row, and its tooltip lists them", function(t)
    local frame = _G.FlowTracker
    if not (frame and frame.rows and ns.db.tracker and ns.routeTracker) then t:ok(true, "(no Flow Tracker yet)") return end
    local plan = satyrPlan()
    local function rowsShown()
        local n = 0
        for _, r in ipairs(frame.rows) do if r:IsShown() then n = n + 1 end end
        return n
    end
    with(ns.db.nav, "areaGroups", nil, function()
    with(ns.db.nav, "stopsArea", false, function()
    with(ns.db.tracker, "enabled", true, function()
    with(ns.db.tracker, "open", "flow", function()
    with(ns.nav, "blockedGoals", {}, function()
    with(ns.nav, "plan", plan, function()
        with(ns.db.nav, "stopsShown", 1, function()
            ns.routeTracker:Refresh()
            -- (0.35.431: next step only shows the whole area group it leads: here the kills, the hand-in and
            -- the named mob, three rows where there were six.)
            t:eq(rowsShown(), 3, "next step only: the area's three rows")
            local r = frame.rows[1]
            t:eq(r.members and #r.members, 5, "the first row is the camp's kills")
            t:ok(tostring(r.text:GetText()):find("Kill Hatefury", 1, true) ~= nil, "its words: " .. tostring(r.text:GetText()))
            t:ok(ns.nav:StopVisible(8, false), "a kill of the row after the far step is on the map")
            t:ok(not ns.nav:StopVisible(7, false), "the far step isn't, with next step only")
            -- (An overview without Ctrl, the whole text with it (StepTip.lua, 26.53.52), whatever key you're holding.)
            local function pointAt(ctrl)
                local okE, err
                with(ns.nav, "MoreHeld", function() return ctrl end, function() okE, err = pcall(r:GetScript("OnEnter"), r) end)
                t:ok(okE, "pointing at it: " .. tostring(err))
                local texts, n = ns.markTip.TipTexts(GameTooltip)
                for i = 1, n do texts[i] = texts[i] or "" end
                return ns.stepTip.Plain(table.concat(texts, "\n"))
            end
            local all = pointAt(false)
            for _, s in ipairs({ "Hatefury Rogue 3 of 7", "Hatefury Shadowstalker 0 of 2" }) do t:ok(all:find(s, 1, true), "its tooltip lists each objective, " .. s .. ": " .. all) end
            t:ok(not all:find("Hate the Hatefury", 1, true) and all:find(ns.nav.MORE_HINT, 1, true), "whose they are waits for Ctrl: " .. all)
            all = pointAt(true)
            t:ok(all:find("Hatefury Shadowstalker 0/2", 1, true) and all:find("Hate the Hatefury", 1, true), "with Ctrl, each under its quest: " .. all)
            pcall(r:GetScript("OnLeave"), r)
        end)
        with(ns.db.nav, "stopsShown", 4, function()
            ns.routeTracker:Refresh()
            t:eq(rowsShown(), 4, "next 4: four rows, the whole route of eight steps")
            t:eq(frame.rows[2].key, OTHER .. ":done", "the hand-in is the second row")
            t:eq(frame.rows[2].members, nil, "a row of its own")
        end)
    end) end) end) end) end) end)
    pcall(ns.routeTracker.Refresh, ns.routeTracker)
end)

ns:Register("test", "area row: the route tracker's rows, counted in rows (pure)", function(t)
    local RT = ns.routeTracker
    if not (RT and RT.RowIndexes) then t:ok(false, "RT.RowIndexes is missing") return end
    local plan = satyrPlan()
    local fold = ns.areas.Fold(plan, true)
    local idx = RT.RowIndexes(plan, fold, false, 2, 1)
    t:eq(table.concat(idx, ","), "1,3", "next 2: the kills' row, then the hand-in")
    idx = RT.RowIndexes(plan, fold, false, 1, 2)
    t:eq(table.concat(idx, ","), "1", "the group your step leads, in rows")
    idx = RT.RowIndexes(plan, fold, true, nil, 1, { 1, 2, 4, 3 })
    t:eq(table.concat(idx, ","), "1,3", "here: each row once")
end)
