-- Self-tests for every dungeon at your level in the Dungeons menu (Modules/Nav/Dungeons.lua,
-- 0.35.929): "I just don't see Scarlet Monastery in my list at all. How do I add that?" The menu
-- and the diagnostics stopped after 6 runs (10 fitted), and a dungeon or wing with no quest for
-- you was dropped. Same harness as Modules/Tests.lua; anything a test changes is put back.

local _, ns = ...

local function menuShown() return _G.FlowMenu and _G.FlowMenu:IsShown() end
local function closeMenu() if ns.menu then ns.menu:Close() end end
local with = ns.tests.With

ns:Register("test", "dungeons: a dungeon or wing with no quest for you is kept, not dropped", function(t)
    local D = ns.dungeons
    local runs, finished, empty = D.CutRuns({
        { id = 1, name = "Hearts of Zeal", level = 33, dungeon = 796, dungeonName = "Scarlet Monastery", wing = "Graveyard", state = "pickup" },
        { id = 2, name = "Compendium of the Fallen", level = 38, dungeon = 796, dungeonName = "Scarlet Monastery", wing = "Library", state = "nextrun" },
        { id = 3, name = "Mythology of the Titans", level = 38, dungeon = 796, dungeonName = "Scarlet Monastery", wing = "Library",
          state = "notforyou", info = "Alliance" },
        { id = 4, name = "Old quest", level = 20, dungeon = 719, dungeonName = "Blackfathom Deeps", state = "done" },
    }, 34, 29)
    t:eq(#runs, 1, "one run with a quest for you")
    t:eq(runs[1] and runs[1].name, "Scarlet Monastery Graveyard", "the Graveyard")
    t:eq(#finished, 1, "a finished dungeon is still finished")
    t:eq(#empty, 1, "the wing with no quest for you is kept")
    local lib = empty[1]
    t:ok(lib and lib.empty == true and lib.key == "796:Library" and lib.name == "Scarlet Monastery Library", "as its own run: the Library")
    t:eq(lib and #lib.list, 2, "with its quests, to say why")
    local why = lib and D.EmptyWhy(lib) or ""
    t:ok(why:find("1 for later", 1, true) ~= nil, "why: one for later (" .. why .. ")")
    t:ok(why:find("1 not for you (Alliance)", 1, true) ~= nil, "and one not for you, with the reason")
    t:eq(D.EmptyWhy(D.NewRun(16919, "The Hall of Thanes")), "Flow knows no quest in there", "no quests at all: says so")
    local bare = D.NewRun(796, "Scarlet Monastery", "Armory")
    t:ok(bare.key == "796:Armory" and bare.name == "Scarlet Monastery Armory" and bare.count == 0, "a wing's run is made the same way CutRuns makes one")
    t:eq(D.NewRun(1583, "Blackrock Spire", "Upper", "Upper Blackrock Spire").name, "Upper Blackrock Spire", "a wing's own title")
end)

ns:Register("test", "dungeons: a run's level range and where its entrance is, in words", function(t)
    local D = ns.dungeons
    t:eq(select(1, D.MergeRange(33, 42, 32, 34)), 32, "the lower of the two")
    t:eq(select(2, D.MergeRange(33, 42, 32, 34)), 42, "the higher of the two")
    t:eq(select(1, D.MergeRange(nil, nil, 40, 40)), 40, "one missing: the other")
    t:eq(D.RangeText(32, 34), "32-34", "a range")
    t:eq(D.RangeText(40, 40), "40", "one level")
    t:eq(D.RangeText(nil, nil), nil, "none known")
    local run = D.NewRun(796, "Scarlet Monastery", "Library")
    run.list = { { level = 38 }, { level = 36 }, { level = 0 } }
    local lo, hi = D.RunRange(run, 34, 37)
    t:ok(lo == 34 and hi == 38, "its quests (38, 36) and its bosses (34-37): 34-38, got " .. tostring(lo) .. "-" .. tostring(hi))
    lo, hi = D.RunRange(D.NewRun(796, "Scarlet Monastery", "Armory"), 40, 40)
    t:ok(lo == 40 and hi == 40, "no quests: its bosses alone")
    -- A dungeon or wing fits you when its range does (the same rule as its quests: 2 above, 5 below).
    t:eq(D.Band(32, 34, 34), "now", "Graveyard 32-34 at 34: at your level")
    t:eq(D.Band(34, 38, 34), "now", "Library 34-38 at 34: at your level")
    t:eq(D.Band(40, 42, 34), "high", "Cathedral 40-42 at 34: later")
    t:eq(D.Band(15, 16, 34), "low", "Hall of Thanes 15-16 at 34: lower level")
    -- Directions: east and south in yards.
    t:eq(D.Compass(0, -10), "north", "north")
    t:eq(D.Compass(10, -10), "northeast", "northeast")
    t:eq(D.Compass(10, 0), "east", "east")
    t:eq(D.Compass(-10, 10), "southwest", "southwest")
    t:eq(D.Compass(-10, 0), "west", "west")
    t:eq(D.Compass(0, 0), nil, "no way at all")
    t:eq(D.WhereText("Tirisfal Glades", "Brill", "northeast", 1100), "Tirisfal Glades, northeast of Brill", "a zone and a town")
    t:eq(D.WhereText("Tirisfal Glades", "Brill", "east", 100), "Tirisfal Glades, by Brill", "right by a town")
    t:eq(D.WhereText("Ironforge", "Ironforge", "west"), "Ironforge, west side", "in a city: which side")
    t:eq(D.WhereText("Alterac Mountains", nil, nil), "Alterac Mountains", "no town near: the zone")
    t:eq(D.WhereText(nil, nil, nil), nil, "nothing known: nothing")
    -- The row: name, level, quests, where.
    t:eq(D.RowText("Blackfathom Deeps", "Ashenvale", "22-30", "0 of 7"), "Blackfathom Deeps 22-30: 0 of 7 (Ashenvale)", "a row says its level and where it is")
    t:eq(D.RowText("Ragefire Chasm", nil, nil, "6 of 6"), "Ragefire Chasm: 6 of 6", "or just its name")
    run.lo, run.hi, run.where = 34, 38, "Tirisfal Glades, northeast of Brill"
    t:eq(D.RunLabel(run), "Scarlet Monastery Library 34-38 (Tirisfal Glades, northeast of Brill)", "the diagnostics' label")
end)

ns:Register("test", "dungeons: an empty run on your custom route stays while it's on your route", function(t)
    local F = ns.focus
    local run = { key = "796:Graveyard", empty = true }
    local fakeD = { Run = function(_, key) return key == run.key and run or nil end, IsPrepared = function(_, key) return key == run.key end }
    t:ok(F.EmptyRunStays({ dungeon = "796:Graveyard" }, 0, fakeD), "no quests, on your route: it stays")
    t:ok(not F.EmptyRunStays({ dungeon = "796:Graveyard" }, 2, fakeD), "with quests: the usual rule (done when they are)")
    t:ok(not F.EmptyRunStays({ dungeon = "796:Library" }, 0, fakeD), "a run Flow doesn't know: the usual rule")
    fakeD.IsPrepared = function() return false end
    t:ok(not F.EmptyRunStays({ dungeon = "796:Graveyard" }, 0, fakeD), "off your route (been in and out): it goes")
    t:ok(not F.EmptyRunStays({ quest = 12 }, 0, fakeD), "not a dungeon line: the usual rule")
end)

ns:Register("test", "click: a dungeon with no quest for you is in the Dungeons menu and opens", function(t)
    local D = ns.dungeons
    local run = D.NewRun(-927, "Test Halls", "Annex")
    run.empty, run.lo, run.hi, run.where = true, 33, 35, "Tirisfal Glades, northeast of Brill"
    run.next = 1
    run.list = {}
    local row = D._runRow(run)
    t:ok(row.opens == true and row.run == run.key and type(row.func) == "function", "its row opens its menu")
    t:ok(row.text:find("Test Halls Annex", 1, true) ~= nil, "the row names it")
    t:ok(row.text:find("33-35", 1, true) ~= nil, "with its level range: " .. row.text)
    t:ok(row.text:find(D.EMPTY_TEXT, 1, true) ~= nil, "says it has no quests for you")
    t:ok(row.text:find("northeast of Brill", 1, true) ~= nil, "and where its entrance is")
    local tip = table.concat(row.tipLines, "\n")
    t:ok(tip:find("1 for later", 1, true) ~= nil, "its tooltip says why")
    local okI, items = pcall(D.RunItems, run)
    t:ok(okI and type(items) == "table", "its menu builds" .. (okI and "" or (": " .. tostring(items))))
    local add, entrance, place
    for _, it in ipairs(okI and items or {}) do
        if it.text == ns.nav.CustomAddLabel(false, "dungeon") then add = it end
        if it.text == "Straight to the entrance" then entrance = it end
        if type(it.text) == "string" and it.text:find("Entrance: Tirisfal Glades", 1, true) then place = it end
    end
    if ns.focus and ns.focus.AddDungeon then t:ok(add and type(add.func) == "function", "it can be added to your custom route") end
    t:ok(entrance ~= nil, "with the way to its entrance")
    t:ok(place ~= nil, "and a line saying where that is")
    -- In the Dungeons menu itself (with Questie read): every run at your level, and this one.
    if not (D:Available() and D:Runs()) then t:ok(true, "(no Questie, or still reading: the menu itself isn't checked)") return end
    -- (26.52.53) What's ticked is the test's own: a ticked dungeon whose quests are all done has a row too (26.52.52), so
    -- with yours the count was off by as many as you had.
    local over = D.NewRun(-928, "Test Cellar")
    over.finished, over.done, over.list = true, 2, {}
    local ticked = {}
    with(D, "dirty", false, function()
        local list = D:Runs()
        with(D, "PreparedKeys", function() return ticked end, function()
        with(D, "finished", { over }, function()
        with(D, "empty", { run }, function()
            local okM, menu = pcall(D.MenuItems, D)
            t:ok(okM, "the Dungeons section builds" .. (okM and "" or (": " .. tostring(menu))))
            local mine, n = nil, 0
            for _, it in ipairs(okM and menu or {}) do
                if it.run then n = n + 1 end
                if it.run == run.key then mine = it end
            end
            t:eq(n, #list + 1, "every run at your level is a row (it stopped at 6), and the empty one")
            local per = {}
            for _, it in ipairs(okM and menu or {}) do if it.run then per[it.run] = (per[it.run] or 0) + 1 end end
            for _, r in ipairs(list) do t:eq(per[r.key], 1, "one row for " .. tostring(r.name)) end
            t:eq(per[over.key], nil, "a finished one that isn't ticked has none")
            -- Ticked: the finished one gets its row, a run with quests for you keeps the one it has.
            ticked = { over.key, run.key, list[1] and list[1].key }
            local okT, more = pcall(D.MenuItems, D)
            t:ok(okT, "it builds with some ticked" .. (okT and "" or (": " .. tostring(more))))
            local m, stale = 0, nil
            for _, it in ipairs(okT and more or {}) do
                if it.run then m = m + 1 end
                if it.run == over.key then stale = it end
            end
            t:eq(m, #list + 2, "one row more, for the ticked one you've finished")
            t:ok(stale and stale.stale and stale.text:find(D.StaleText(over), 1, true) ~= nil, "which says its quests are all done")
            ticked = {}
            t:ok(mine ~= nil, "the dungeon with no quest for you is a row")
            t:ok(D:Run(run.key) == run, "found by its key, so its menu and your route can use it")
            t:ok(D.Find(D:AtLevel(), "test halls") == run, "and by name (/flow dungeons test halls)")
            t:ok(mine and type(mine.func) == "function", "and a click opens it (its menu, below)")
            closeMenu()
            local okR, errR = pcall(D._runMenu, run)
            t:ok(okR and menuShown(), "its menu opens" .. (okR and "" or (": " .. tostring(errR))))
            closeMenu()
        end)
        end)
        end)
    end)
end)

ns:Register("test", "dungeons: every dungeon and wing at your level is listed (Scarlet Monastery at 30-36)", function(t)
    local D = ns.dungeons
    if not (D:Available() and D:Runs()) then t:ok(true, "(no Questie, or still reading)") return end
    local level = UnitLevel("player")
    local seen = {}
    for _, run in ipairs(D:AtLevel()) do
        t:ok(not seen[run.key], "listed once: " .. tostring(run.name))
        seen[run.key] = true
        t:ok(D:Run(run.key) == run, "found by its key: " .. tostring(run.name))
    end
    for _, run in ipairs(D.empty or {}) do
        t:ok(run.empty == true and run.count == 0, "an empty run has no quest for you: " .. tostring(run.name))
        t:eq(D.Band(run.lo, run.hi, level), "now", "and fits your level: " .. D.RunLabel(run))
    end
    for _, run in ipairs(D.lowEmpty or {}) do
        t:eq(D.Band(run.lo, run.hi, level), "low", "a lower level one is below you: " .. D.RunLabel(run))
    end
    -- The report: a level 34 Horde druid had no Scarlet Monastery at all.
    local lo, hi = D._dungeonRange(796)
    if lo and D.Band(lo, hi, level) == "now" and level >= 30 and level <= 36 then
        local sm
        for _, run in ipairs(D:AtLevel()) do if run.dungeon == 796 then sm = run end end
        t:ok(sm ~= nil, "a Scarlet Monastery wing is listed at level " .. level)
    else
        t:ok(true, "(Scarlet Monastery isn't at your level: not checked)")
    end
    local okW, why = pcall(D.WhyLines)
    t:ok(okW and type(why) == "table", "the diagnostics say why each dungeon is listed or not" .. (okW and "" or (": " .. tostring(why))))
end)
