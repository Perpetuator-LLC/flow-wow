-- Self-tests for a quest's objectives and the route's steps, tied together (Quests/QuestSteps.lua, 26.53.134).
-- Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local QP = ns.questSteps

-- Runs fn with a route of our own: two steps planned, one held, one skipped, one in passing.
local function route(t, fn)
    local N = ns.nav
    local kept = { N.plan, N.blockedGoals, N.hiddenGoals, N.alongGoals }
    N.plan = { { goal = { key = "zz:repair", text = "Repair" } }, { goal = { key = "88001:1", text = "Loot eyes 4/10", points = { { map = 1, x = 0.5, y = 0.5 } } } } }
    N.blockedGoals = { { key = "88001:2", text = "Deliver crates", blockedBy = "you have 9 of 40 cloth", blockedShort = "get materials" } }
    N.hiddenGoals = { { key = "88001:3", text = "Kill the chief" } }
    N.alongGoals = { { key = "rare:x", text = "Pages: 15 to get", parts = { { key = "88001:4" } } } }
    with(N, "Goals", function() return {} end, function() with(N, "PlanLabels", function(_, plan)
        local out = {}
        for i in ipairs(plan) do out[i] = i .. " [30]" end
        return out
    end, function() t:runs("ran", fn, N) end) end)
    N.plan, N.blockedGoals, N.hiddenGoals, N.alongGoals = kept[1], kept[2], kept[3], kept[4]
end

ns:Register("test", "quest steps: each objective says which step it is, or why it's none", function(t)
    route(t, function()
        local a = QP.Of(88001, 1)
        t:ok(a.words == "step 2" and a.on and a.map == 1 and a.key == "88001:1", "on the route: its number there: " .. tostring(a.words))
        t:ok(a.tip[1] == "Loot eyes 4/10" and a.tip[#a.tip]:find("map", 1, true) ~= nil, "pointed at: the step's own words, and what a click does")
        local b = QP.Of(88001, 2)
        t:eq(b.words, "waits: get materials", "one that's held: for what")
        t:ok(table.concat(b.tip, "\n"):find("you have 9 of 40 cloth", 1, true) ~= nil and not b.map, "whole when you point at it; no place, no click")
        t:eq(QP.Of(88001, 3).words, "skipped", "one you skipped")
        t:eq(QP.Of(88001, 4).words, "comes as you go", "one that's part of another step")
        t:ok(QP.Of(88001, 5).words == "not on your route" and #QP.Of(88001, 5).tip > 0, "none: it says so")
        t:ok(QP.Say({ state = "route", n = 7, label = "3 [30]" }) == "step 3" and QP.Say({ state = "route", n = 7, label = "!2" }) == "on your route, !2",
            "the number the Flow Router shows: an area's row counts once, a quest to pick up has its own")
        t:eq(QP.Key(5, "pickup") .. " " .. QP.Key(5, "done"), "pickup:5 5:done", "the pickup and the hand-in are steps too")
    end)
end)

ns:Register("test", "quest steps: the line shows the quests around the one that's open", function(t)
    local function w(n, at) local a, b = QP.Window(n, at, 3) return a .. "-" .. b end
    t:eq(w(10, 5), "2-8", "in the middle")
    t:eq(w(10, 1), "1-7", "at the start: more of what follows")
    t:eq(w(10, 10), "4-10", "at the end: more of what came before")
    t:eq(w(3, 2), "1-3", "a short one whole")
end)

ns:Register("test", "click: a quest in Flow Quest Log shows its steps, its line and its text in one place; an objective is shown on the map", function(t)
    local QR, QT, QL, OQ = ns.questReview, ns.questText, ns.questLine, ns.onlyQuest
    if InCombatLockdown() then return end
    local none = function() end
    local quest = { title = "Eyes and Crates", level = 30, objectives = { { text = "4/10 Eye" }, { text = "1/3 Crates delivered" }, { text = "1/1 Lock", finished = true } } }
    local env = { entry = function(id) return id == 88001 and quest or nil end, index = function(id) return id == 88001 and 1 or nil end,
        text = function() return true, "A story.", "Do both." end, canSelect = function() return false end, fetch = none, done = function() return false end,
        name = function(id) return id == 88002 and "What Follows" or nil end, asks = none, rewards = function() return { choices = {}, items = {}, spells = {}, missing = 0 } end,
        step = QP.Of, line = QP.Line, only = QT.env.only }
    local marked, opened, started
    ns.tests.QuestLogAside(function()
        route(t, function()
            with(QT, "env", env, function() with(QL, "ChainOf", function(id) return { 88001, 88002 }, id == 88001 and 1 or 2 end, function()
            with(QL, "Rows", function(ids)
                local out = {}
                for i, id in ipairs(ids) do out[i] = { id = id, name = id == 88001 and "Eyes and Crates" or "What Follows", state = id == 88001 and "on" or "todo" } end
                return out
            end, function() with(ns.mapOverlay, "Focus", function(_, key) marked = key end, function() with(QL, "Show", function(_, id) opened = id end, function()
            with(OQ, "Start", function(id) started = id end, function() with(ns, "Print", none, function()
                QR.filters, QR.sortBy = { log = {}, zones = {} }, { log = "what", zones = "what" }
                local f = QR:Show()
                f.list = { { id = 88001, title = "Eyes and Crates", word = "now", why = "on your route", level = 30, inLog = true } }
                QR.offset = 0
                QR.Paint()
                local lineUp = QL._Frame() and QL._Frame():IsShown()
                f.rows[1]:GetScript("OnClick")(f.rows[1], "LeftButton")
                t:ok(QT.IsOpen() and QT.id == 88001, "a click on its row: the quest beside the list")
                t:ok(opened == nil or lineUp, "and no window more")
                local p = QT._Panel()
                local function block(has) for _, b in ipairs(p.blocks) do if b.text:find(has, 1, true) then return b end end end
                local function press(has)
                    for _, h in ipairs(p.hits) do if h:IsShown() and h.block and h.block.text:find(has, 1, true) then
                        t:runs(has, function() h:GetScript("OnEnter")(h); h:GetScript("OnClick")(h, "LeftButton"); h:GetScript("OnLeave")(h) end)
                        return true
                    end end
                end
                t:ok(block("4 -> 10 Eye") and block("4 -> 10 Eye").text:find("step 2", 1, true) ~= nil, "the objective says it's step 2")
                t:ok(block("Crates delivered").text:find("waits: get materials", 1, true) ~= nil, "the other what it waits for")
                t:eq(block("1 -> 1 Lock").step, nil, "a finished one is no step")
                t:ok(press("4 -> 10 Eye") and marked == "88001:1", "clicked: lit on the map")
                marked = nil
                t:ok(press("Crates delivered") and marked == nil, "one with no place: nothing to light")
                t:ok(block("Quest line: 1 of 2") and block("2. What Follows"), "its quest line")
                opened = nil
                t:ok(press(QP.WHOLE) and opened == 88001, "and the whole line's own window, when you ask for it")
                t:ok(press(OQ.WORDS) and started == 88001, "Only this quest is there too")
                t:ok(press("2. What Follows") and QT.id == 88002, "another quest of the line: that one, in the same place")
                t:ok(block("Pick it up") ~= nil, "one you haven't got: where it stands on the route")
                -- The route moved on.
                QR.ShowText(88001)
                ns.nav.plan = { ns.nav.plan[2] }
                QT.Paint()
                t:ok(block("4 -> 10 Eye").text:find("step 1", 1, true) ~= nil, "the route changed: so did the number")
            end) end) end) end) end) end) end)
        end)
    end)(t)
end)
