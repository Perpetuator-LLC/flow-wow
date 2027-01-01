-- Self-tests for rows you drag (UI/DragRows.lua) and Flow Planner's search (Nav/PlanFind.lua, 26.52.52). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local FP, V, F, U = ns.flowPlan, ns.planView, ns.planFind, ns.ui
local PL, PM = ns.planList, ns.planMoves

ns:Register("test", "drag rows: where a thing let go lands, up, down, past the end and between a stop's own rows", function(t)
    local spans = { { item = 1, top = 100, bottom = 90 }, { item = 1, top = 90, bottom = 80 }, { item = 2, top = 80, bottom = 60 }, { item = 3, top = 60, bottom = 40 } }
    t:eq(U.DropAt(spans, 95, 3), 1, "the last to the top")
    t:eq(U.DropAt(spans, 75, 3), 2, "between the first two")
    t:eq(U.DropAt(spans, 45, 1), 3, "the first past the last")
    t:eq(U.DropAt(spans, 65, 1), 2, "the first after the second")
    t:eq(U.DropAt(spans, 85, 1), 1, "on itself: it stays")
    t:eq(U.DropAt(spans, 0, 2), 3, "under them all")
    t:eq(U.DropAt({ { item = 4, top = 50, bottom = 40 } }, 0, 7), 5, "from further down than the list shows: after the last one seen")
    t:eq(U.DropAt({}, 10, 1), nil, "no rows, no place")
end)

ns:Register("test", "plan find: a part of a name, best fit first, capitals and apostrophes aside", function(t)
    local rows = { { name = "Ruins of Stromgarde", id = 1 }, { name = "Strom's Honor", id = 2 }, { name = "The Stromic Key", id = 3 }, { name = "Mulgore", id = 4 } }
    local out, more = F.Pick(rows, F.Plain("STROM"), 2)
    t:ok(#out == 2 and out[1].id == 2, "it begins with it: first")
    t:eq(more, 1, "one more fits")
    t:eq(F.Match(F.Plain("Zul'Farrak"), F.Plain("zulf")), 1, "without its apostrophe")
    t:eq(F.Match("the stromic key", "omic"), 3, "in the middle of a word")
    t:eq(F.Match("mulgore", "xyz"), nil, "not at all")
    t:ok(F.Find("a").short, "one letter: type more")
end)

ns:Register("test", "plan find: a quest you have, one done, one you can take and one you can't, each says so", function(t)
    local Q, db = ns.quests, ns.db.plan
    ns.db.plan = {}
    local ok, err = pcall(with, ns.nav, "selection", { queue = FP.WithQuests({}, { [3] = "Third" }) }, function()
        with(Q, "InLog", function(_, id) return id == 1 end, function() with(Q, "IsCompleted", function(_, id) return id == 2 end, function()
        with(Q, "QuestieGet", function(_, _, id) return { name = "Q" .. id, level = 30 } end, function()
        with(Q, "WhyNot", function(_, raw) if raw.name == "Q4" then return "high", 40 end end, function()
            t:eq(F.QuestRow(1, "First").words, "in your log", "yours")
            t:eq(F.QuestRow(2, "Second").no, "done already", "done")
            local r = F.QuestRow(3, "Third")
            t:ok(r.on and r.words == "level 30, to pick up" and not r.no, "to take, and ticked: " .. tostring(r.words))
            t:ok(tostring(F.QuestRow(4, "Fourth").no):find("level 40", 1, true), "too high, with its level")
            local rows = FP.Quests()
            t:ok(#rows == 1 and rows[1].words == "to pick up", "what you added is listed")
        end) end) end) end)
    end)
    ns.db.plan = db
    t:ok(ok, tostring(err))
end)

-- (26.53.146: the numbers are nobody's, and whether the quest is done is the test's own. It was quest 900, a real one: the test
-- failed for whoever had done it.)
ns:Register("test", "click: Flow Planner: the search box finds, a tick adds, and the list comes back", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local QUEST, ZONE, done = 900001, 990001, false
    PL._with(PL._case.route(), function()
        with(F, "Runs", function() return { { key = "a:", name = "Test Keep", words = "2 quests", n = 2 }, { name = "Test Tower", no = "not at your level" } } end, function()
        with(F, "Zones", function() return { { zone = ZONE, name = "Testing Fields", words = "2 steps" } } end, function()
        with(F, "Quests", function() return { { id = QUEST, name = "A test", words = "to pick up" } }, 4 end, function()
        with(ns.quests, "MarkDirty", function() end, function() with(ns.nav, "Ticked", function() end, function()
        with(ns.quests, "InLog", function() return false end, function() with(ns.quests, "IsCompleted", function() return done end, function()
            local ran, zoned
            local f = V.Show()
            f.find:SetText("test")
            f.find.flowOpts.onChange(f.find, "test", true)
            local function row(has) return FP._rowWith("left", has) end
            local run, zone, quest = row(function(l) return l.run == "a:" end), row(function(l) return l.zone == ZONE end), row(function(l) return l.quest == QUEST end)
            t:ok(run and zone and quest, "a dungeon, a zone and a quest")
            t:ok(row(function(l) return l.say and l.say:find("not at your level", 1, true) end) ~= nil, "one you can't do says why")
            t:ok(row(function(l) return l.say and l.say:find("4 more fit", 1, true) end) ~= nil, "and how many more there are")
            with(FP, "SetRun", function(key, on) ran = on and key end, function() with(FP, "SetZone", function(z, on) zoned = on and z end, function()
                for _, b in ipairs({ run or false, zone or false, quest or false }) do
                    if b then local okC, e = pcall(b:GetScript("OnClick"), b, "LeftButton"); t:ok(okC, "a click answers: " .. tostring(e)) end
                end
            end) end)
            t:ok(ran == "a:" and zoned == ZONE and FP.Wants(QUEST), "all three are ticked")
            t:ok(row(function(l) return l.only == QUEST end) ~= nil, "and the quest can be the only one")
            local back = row(function(l) return l.link and not l.only end)
            if back then back:GetScript("OnClick")(back, "LeftButton") end
            t:ok(V.typed == nil and row(function(l) return l.kindOf == "quests" end) ~= nil, "the whole list again")
            t:ok(row(function(l) return l.quest == QUEST end) ~= nil, "with the quest you added")
            done = true
            V.Paint()
            t:eq(row(function(l) return l.quest == QUEST end), nil, "handed in: not listed any more")
            f:Hide()
        end) end)
        end) end) end) end) end)
        PM.Forget()
    end)
    if shown then V.Show() end
end)
