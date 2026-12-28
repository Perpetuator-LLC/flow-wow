-- Self-tests for this visit's and your runs' lines in Flow Dungeon Quests (the idea is pull request 70's; the
-- visit and the last run are DungeonVisit.lua's, the average Dungeons.lua's), and for the Flow Dungeon Map tab
-- on the game's group finder (pull request 65's idea, as a "gameButton"). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); values are passed in, and anything touched is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "dungeon runs: Flow Dungeon Quests says the bosses beaten this visit, your last run and what your runs take", function(t)
    local DW = ns.dungeonWindow
    local day = 86400
    local last = { secs = 38 * 60, kills = 4, at = 0 }
    t:eq(DW.VisitText(nil, nil, nil, 0), "", "a dungeon never run: nothing at all")
    t:eq(DW.VisitText({}, nil, nil, 0), "", "inside for the first time, no boss beaten yet: nothing")
    t:eq(DW.VisitText({ "Mutanus", "Kresh" }, nil, nil, 0), "Bosses beaten this visit: Mutanus, Kresh", "the bosses, in order")
    t:eq(DW.VisitText(nil, last, { avg = 42, n = 3 }, 2 * day),
        "Last run here: 38 minutes, 4 bosses, 2 days ago\nYour runs here: about 42 minutes (3 runs)", "the last run, then what your runs take")
    t:eq(DW.VisitText({ "Kresh" }, last, { avg = 65, n = 1 }, day),
        "Bosses beaten this visit: Kresh\nLast run here: 38 minutes, 4 bosses, yesterday\nYour runs here: about 1 hour 5 minutes (1 run)",
        "all three, each on a line of its own")
    t:eq(DW.VisitText(nil, nil, { avg = 30, n = 1, last = 12 }, 0), "Your runs here: about 30 minutes (1 run)",
        "a record from before, with a field nothing reads now")
    t:eq(DW.VisitText(nil, { secs = 30, kills = 0, at = 0 }, {}, 0), "", "a door and back out isn't a run")
    t:ok(DW.TimeText == nil and DW.KillsText == nil and DW.RunsText == nil, "one way to say a time and a kill: DungeonVisit's")
end)

ns:Register("test", "dungeon runs: this visit's bosses and the last run, by the dungeon's name", function(t)
    local V = ns.dungeonVisit
    local last = { secs = 900, kills = 2, at = 5 }
    with(ns.db, "dungeonVisits", { cur = { name = "The Deadmines", start = 1, seen = 2, kills = { "Rhahk'Zor" } },
        last = { deadmines = last } }, function()
        local kills, was = V.For("Deadmines")
        t:eq(kills and kills[1], "Rhahk'Zor", "the visit you're on, whether or not the name has its The")
        t:ok(was == last, "and the last run kept there")
        t:eq(V.Beaten(), 1, "one boss beaten this visit")
        local k2, l2 = V.For("Wailing Caverns")
        t:ok(k2 == nil and l2 == nil, "another dungeon: neither")
        t:ok(V.For(nil) == nil, "no name: nothing")
        -- The window's own lines, from the same record.
        local text = ns.dungeonWindow.VisitTextFor("no such key", "The Deadmines")
        t:ok(text:find("Bosses beaten this visit: Rhahk'Zor", 1, true) ~= nil, "Flow Dungeon Quests names the boss")
        t:ok(text:find("Last run here: 15 minutes, 2 bosses", 1, true) ~= nil, "and the last run")
    end)
    with(ns.db, "dungeonVisits", { last = {} }, function()
        t:eq(V.Beaten(), 0, "no visit: none")
        t:eq(ns.dungeonWindow.VisitTextFor("no such key", "The Deadmines"), "", "never run: no lines")
    end)
end)

-- Where a frame's TOPLEFT is anchored, down from its parent's top (its y offset).
local function topOf(frame)
    for i = 1, frame:GetNumPoints() do
        local point, _, _, _, y = frame:GetPoint(i)
        if point == "TOPLEFT" then return y end
    end
end

ns:Register("test", "click: Flow Dungeon Quests shows this visit's lines whole and starts its quests under them", function(t)
    local DW, V = ns.dungeonWindow, ns.dungeonVisit
    if InCombatLockdown() then return end
    local f0 = DW._Frame()
    local was = f0 and f0:IsShown()
    local ok, err = pcall(DW.Show, DW)
    t:ok(ok, "Flow Dungeon Quests opens" .. (ok and "" or (": " .. tostring(err))))
    local f = DW._Frame()
    if f and f.visit then
        t:ok(f.visit:CanWordWrap(), "the lines wrap: a long list of bosses isn't cut off")
        t:ok((f.visit:GetWidth() or 0) > 300, "across the right side")
        -- A dungeon picked, as a click on its row does: with nothing known the quests stand where they always did.
        -- (0.35.1050) The dungeon and its quests are stood in for (the last one shown): with Questie's index still
        -- being read at a reload, the window rightly says "Reading..." and draws no lines, and this failed.
        local run, D = DW.run, ns.dungeons
        if run and run.name and D then
            local key = DW.selected or run.dungeon or "flowtest"
            local function pinned(fn)
                with(D, "Available", function() return true end, function()
                with(D, "Catalog", function() return { { key = key, name = run.name } } end, function()
                with(D, "QuestList", function() return run end, function()
                -- (26.52.110: nor a dungeon the map asked for that waits for Questie's list.)
                with(DW, "follow", nil, function() with(DW, "missing", nil, function()
                with(DW, "selected", key, fn) end) end) end) end) end)
            end
            pinned(function()
            with(V, "For", function() return nil, nil end, function()
                with(ns.db.nav, "dungeonTimes", {}, function()
                    DW:Refresh()
                    t:eq(f.visit:GetText() or "", "", "a dungeon never run: no line")
                    local y = topOf(f.questScroll)
                    t:near(y or 0, -DW.QUESTS_Y, 0.5, "and the quests where they always were")
                end)
            end)
            with(V, "For", function() return { "First Boss", "Second Boss" }, { secs = 1800, kills = 5, at = time() } end, function()
                DW:Refresh()
                local text = f.visit:GetText() or ""
                t:ok(text:find("First Boss, Second Boss", 1, true) ~= nil, "this visit's bosses are shown: " .. text)
                t:ok(text:find("Last run here: 30 minutes", 1, true) ~= nil, "and the last run")
                local y = topOf(f.questScroll)
                t:ok((y or 0) <= -(DW.QUESTS_Y + 20), "the quests start under both lines (" .. tostring(y) .. ")")
            end)
            end)
            DW:Refresh()
        end
    end
    if f and not was then f:Hide() end
end)

ns:Register("test", "click: the Flow Dungeon Map tab on the group finder opens Flow Dungeon Map and closes it", function(t)
    local DM, GB = ns.dungeonMap, ns.gameButtons
    local def = ns:Get("gameButton", "groupfinder")
    t:ok(def and def.label == "Flow Dungeon Map", "registered with Flow's other buttons on the game's windows")
    if not def then return end
    t:ok(#def.frames >= 2 and def.icon ~= nil, "on the group finder, whichever of its names this client has, with the dungeon key")
    t:ok(ns.groupFinderTab == nil, "no tab of its own making")
    -- The game's windows as a table of our own: the first of its frames that's there is the one.
    local win = { IsShown = function() return true end }
    local found, path = GB.Find(def, { LFGParentFrame = win })
    t:ok(found == win and path == "LFGParentFrame", "a client with the classic group finder: found")
    t:eq(GB.Find(def, {}), nil, "a client with none of them: no tab, nothing else")
    with(ns.db.settings, "gameButtons", false, function()
        t:eq(GB.ShownNow(GB.On(), def.when), false, "\"Flow buttons on WoW's windows\" off: this one too")
    end)
    -- The click: Flow Dungeon Map's own Show (stood in for: with no run it opens a menu a moment later).
    local f = DM._Frame()
    local was = f and f:IsShown()
    if was then f:Hide() end
    local opened = 0
    with(DM, "Show", function() opened = opened + 1 end, function()
        t:ok(GB.Click("groupfinder"), "click: runs")
        t:eq(opened, 1, "closed: Flow Dungeon Map opens")
        t:ok(not def.isOpen(), "the tab isn't lit while it's closed")
        if f and not InCombatLockdown() then
            f:Show()
            t:ok(def.isOpen(), "lit while Flow Dungeon Map is open")
            t:ok(pcall(def.click), "click again: runs")
            t:ok(not f:IsShown(), "open: the click closes it")
            t:eq(opened, 1, "and doesn't open it again")
        end
    end)
    if f then if was then f:Show() else f:Hide() end end
end)
