-- Self-tests for Flow Dungeon Map's list of dungeons (Nav/DungeonWindow.lua): the counts (0.35.933), and since 26.53.7
-- its two filters, each row's box, and the picked dungeon's tick and custom route button (the dungeon menus' too).
-- Same harness as Modules/Tests.lua. They stand in for Flow's own functions only, never for a game function, and put
-- back the saved choices they change.

local _, ns = ...
local with = ns.tests.With

-- A dungeon's quests as D:QuestList gives them, one of each state.
local function list()
    return {
        { id = 1, name = "Did It", level = 20, state = "done" },
        { id = 2, name = "Carried", level = 21, state = "ready" },
        { id = 3, name = "Fetch", level = 21, state = "pickup" },
        { id = 4, name = "After Another", level = 22, state = "unlock" },
        { id = 5, name = "Inside", level = 22, state = "inside" },
        { id = 6, name = "Later On", level = 24, state = "nextrun" },
        { id = 7, name = "Not Yours", level = 20, state = "notforyou" },
    }
end

ns:Register("test", "dungeons: Flow Dungeon Quests' whole count, this run's line", function(t)
    local DW = ns.dungeonWindow
    local c = DW.WholeCounts(list(), {}, 22)
    t:eq(c.forYou, 6, "the quests for you: all but the one not for you")
    t:eq(c.done, 1, "done")
    t:eq(c.log, 1, "in your log")
    t:eq(c.get, 3, "to get for a run now: to pick up, after a short lead-in, inside")
    t:eq(c.cant, 1, "not for you")
    t:eq(DW.WholeText(c), "1 of 6 quests done", "the whole dungeon: done of those for you")
    local left = DW.LeftLine(c)
    t:ok(left:find("1 of 6 quests done", 1, true) and left:find("1 in log", 1, true) and left:find("3 to get", 1, true),
        "the left list's line says all three: " .. left)
    t:eq(DW.WholeCounts(list(), { [2] = true }, 22).log, 1, "a finished quest in your log is still in your log")
    t:eq(DW.WholeCounts(list(), {}, 15).get, 0, "far below the quests: nothing to get now")
    t:eq(DW.WholeText({ forYou = 0, done = 0 }), "no quests for you", "none for you")
    -- (26.53.7) "It says it had 5 of 5 done, so I don't know what that means."
    t:eq(DW.WholeText({ forYou = 5, done = 5, cant = 0 }), "all 5 quests done", "all of them: said in words")
    t:eq(DW.WholeText({ forYou = 2, done = 2 }), "both quests done", "two")
    t:eq(DW.WholeText({ forYou = 1, done = 1 }), "its 1 quest done", "one")
    t:eq(DW.WholeText({ forYou = 1, done = 0 }), "0 of 1 quest done", "one, not done")
    t:eq(DW.WholeText({ forYou = 0, done = 0, cant = 0 }), "no quests known", "none known at all")
    t:eq((DW.LeftLine({ done = 2, forYou = 4, log = 0, get = 0 })), "2 of 4 quests done", "only what there is")
    t:ok(select(2, DW.LeftLine({ done = 12, forYou = 15, log = 1, get = 2 })):find("3 to do", 1, true) ~= nil, "a shorter line where the long one doesn't fit")

    -- This run, on its own line.
    local run = { ready = { 2 }, pickups = { 3, 4 }, leadIns = {}, inside = {}, followups = {}, done = 1,
        worth = { ratio = 1.4 } }
    t:eq(DW.RunText({ run }), "This run: 1 in your log, 2 to pick up \194\183 about 1.4x your questing XP an hour",
        "this run's counts and worth")
    local wing = { ready = {}, pickups = {}, leadIns = {}, inside = { 5 }, followups = {}, done = 0 }
    t:eq(DW.RunText({ run, wing }),
        "This run (2 wings): 1 in your log, 2 to pick up, 1 starts inside \194\183 about 1.4x your questing XP an hour",
        "two wings added up, the best worth")
    t:eq(DW.RunText({}), "This run: none at your level now.", "no run at your level")
    t:eq(DW.RunText({ { done = 3 } }), "This run: nothing left to do", "a finished run")
end)

-- (26.53.7) The list's filters, by themselves.
ns:Register("test", "dungeons: the list shows your dungeons, those at your level, either, or all; a search and an empty list say why", function(t)
    local DW, D = ns.dungeonWindow, ns.dungeons
    local all = { { key = 1, name = "Alpha Halls" }, { key = 2, name = "Beta Mine" }, { key = 3, name = "Gamma Keep" }, { key = 4, name = "Delta Keep" } }
    local on, near = { [1] = {} }, { [1] = true, [2] = true }
    local function got(o)
        o.on, o.near = o.on or on, o.near or near
        local list, note, outside = DW.Listed(all, o)
        local names = {}
        for i, d in ipairs(list) do names[i] = d.name:match("^%a+") end
        return table.concat(names, " "), note, outside
    end
    t:eq(got({}), "Alpha Beta Gamma Delta", "neither: every dungeon")
    t:eq(got({ mine = true }), "Alpha", "My dungeons: those on your route")
    t:eq(got({ level = true }), "Alpha Beta", "My level: those at your level")
    t:eq(got({ mine = true, level = true, on = { [3] = {} } }), "Gamma Alpha Beta", "both: yours first, then those at your level")
    -- (26.53.9) "I'm not sure if there's a way to make it clear on which is showing which."
    local function heads(o)
        o.near = o.near or near
        local h = select(4, DW.Listed(all, o)) or {}
        return tostring(h[1]) .. "/" .. tostring(h[2]) .. "/" .. tostring(h[3])
    end
    t:eq(heads({ mine = true, level = true, on = { [1] = {}, [3] = {} } }), "My dungeons/nil/At my level", "a heading over each, a dungeon once though it's both")
    t:eq(heads({ mine = true, level = true, on = {} }), "At my level/nil/nil", "none of yours: only the other heading")
    t:eq(heads({ mine = true, level = true, on = { [1] = {}, [2] = {} } }), "My dungeons/nil/nil", "all of them yours: only that one")
    t:eq(heads({ mine = true, level = true, on = { [3] = {} }, text = "keep" }), "My dungeons/nil/nil", "a search: only what it found")
    t:eq(heads({ mine = true, on = on }) .. heads({ level = true }) .. heads({}), "nil/nil/nilnil/nil/nilnil/nil/nil", "one filter or none: no headings")
    t:eq(got({ mine = true, kept = { [4] = true } }), "Alpha Delta", "one unticked just now stays, to tick again")
    t:eq(got({ text = " keep " }), "Gamma Delta", "a search, without filters")
    t:eq(got({ level = true, text = "beta" }), "Beta", "a search among those shown")
    local names, note, outside = got({ level = true, text = "gam" })
    t:ok(names == "Gamma" and outside and note:find("every dungeon", 1, true), "one that isn't among them: found in every dungeon, and it says so: " .. tostring(note))
    names, note = got({ mine = true, text = "zeta" })
    t:ok(names == "" and note:find("zeta", 1, true), "no such name: " .. tostring(note))
    names, note = got({ mine = true, on = {} })
    t:ok(names == "" and note:find("Untick \"My dungeons\"", 1, true), "nothing on your route: what to untick: " .. tostring(note))
    names, note = got({ level = true, near = {} })
    t:ok(names == "" and note:find("Untick \"My level\"", 1, true), "nothing at your level: " .. tostring(note))
    names, note = got({ mine = true, level = true, on = {}, near = {} })
    t:ok(names == "" and note:find("Untick both", 1, true), "neither: " .. tostring(note))

    -- Every dungeon: this game's own. Its levels come from the game; a name only Questie has isn't here.
    t:ok(D.InThisGame({ quests = 3 }), "one with quests")
    t:ok(D.InThisGame({ quests = 0, lo = 52, from = "game" }), "one without, whose levels the game gives")
    t:ok(not D.InThisGame({ quests = 0 }) and not D.InThisGame({ quests = 0, lo = 80, from = "guess" }), "a later expansion's name: left out")
    t:ok(not D.InThisGame({ quests = 0, lo = 10, from = "game" }, true), "an outdoor zone the group finder lists: left out")

    -- Why a box can't be ticked, and which run the custom route button is for.
    t:ok(DW.WhyNoRun({ lo = 50, quests = 4 }, 40, 2):find("once you're level 48", 1, true), "above you: from which level")
    t:ok(DW.WhyNoRun({ lo = 50, quests = 0 }, 40, 2):find("no quest in there", 1, true), "no quest known: that, never a level that wouldn't help")
    local runs = { { key = "a", finished = true }, { key = "b", wing = "Library" }, { key = "c", wing = "Armory" } }
    local function none() return false end
    t:eq(DW.CustomRun(runs, "Armory", none).key, "c", "the wing shown")
    t:eq(DW.CustomRun(runs, nil, function(k) return k == "c" end).key, "c", "else the one in your custom route")
    t:eq(DW.CustomRun(runs, nil, none).key, "b", "else the first with something left")
    t:eq(DW.CustomRun({}, nil, none), nil, "no run: none")
end)

-- The window with four dungeons of its own: one with two wings and a finished third, one with one run, one finished, one
-- far above you with no run. fn(f, held, gathered): held.ctrl stands for Ctrl; gathered.n counts the times the route is gathered.
local A, B, C, E = -9001, -9002, -9003, -9004
local RUNS = {
    { key = A .. ":North", dungeon = A, wing = "North", name = "Test Abbey North", list = {}, ready = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, inside = {}, followups = {}, quests = {} },
    { key = A .. ":South", dungeon = A, wing = "South", name = "Test Abbey South", list = {}, ready = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, inside = {}, followups = {}, quests = {} },
    { key = B .. ":", dungeon = B, name = "Test Burrow", list = {}, ready = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, inside = {}, followups = {}, quests = {} },
}
local DONE = {
    { key = A .. ":East", dungeon = A, wing = "East", name = "Test Abbey East", finished = true, list = {}, done = 2, ready = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, quests = {} },
    { key = C .. ":", dungeon = C, name = "Test Crypt", finished = true, list = {}, done = 5, ready = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, quests = {} },
}
local CATALOG = {
    { key = A, name = "Test Abbey", quests = 7, lo = 20, hi = 24 }, { key = B, name = "Test Burrow", quests = 7, lo = 21, hi = 25 },
    { key = C, name = "Test Crypt", quests = 7, lo = 22, hi = 26 }, { key = E, name = "Test Eyrie", quests = 7, lo = 900, hi = 910 },
}
local SAVED = { "dungeonRun", "dungeonOnly", "dungeonLong", "focus", "focusLog", "sorter", "baseSorter", "selectedKey", "dungeonListMine", "dungeonListLevel" }
local function scene(t, fn)
    local DW, D, DM, N, F = ns.dungeonWindow, ns.dungeons, ns.dungeonMap, ns.nav, ns.focus
    if InCombatLockdown() then return end
    local nav, was = ns.db.nav, {}
    for _, k in ipairs(SAVED) do was[k] = nav[k] end
    local f0 = DM._Frame()
    local had, shown = f0 and f0:IsShown(), f0 and { f0.dungeon, f0.shown, f0.tab }
    local pick, search, sel, dirty, idle, stuck, empty = DW.selected, DW.searchText, N.selection, D.dirty, F.idle, F.stuck, F.empty
    local PK, RS = ns.picks, ns.routeSettle
    local before, back, plan, pending, frozen = PK.before, N.keepBack, N.planDirty, RS.pending, RS.frozen
    PK.before, N.keepBack = nil, nil
    nav.dungeonRun, nav.dungeonOnly, nav.dungeonLong, nav.focus, nav.focusLog = {}, nil, {}, {}, {}
    nav.sorter, nav.baseSorter, nav.selectedKey, nav.dungeonListMine, nav.dungeonListLevel = "distance", "distance", nil, nil, nil
    N.selection, DW.searchText = nil, ""
    local held, gathered = { ctrl = false }, { n = 0 }
    local stubs = {
        { D, "Available", function() return true end },
        { D, "Catalog", function() return CATALOG end },
        { D, "Every", function() return CATALOG end },
        { D, "Runs", function() return RUNS end },
        { D, "LowRuns", function() return {} end },
        { D, "RunRec", function() return nav.dungeonRun end },
        { D, "QuestList", function(_, key) return { dungeon = key, name = "Test", list = list(), runKeys = {} } end },
        { D, "finished", DONE }, { D, "lowFinished", {} }, { D, "empty", {} }, { D, "lowEmpty", {} },
        { ns.routeMode, "Ask", function() end }, { ns.routeMode, "On", function() return nil end },
        { N, "Ticked", function() gathered.n = gathered.n + 1 end }, { N, "RequestCollect", function() end },
        { N, "CtrlHeld", function() return held.ctrl end },
        { ns.dungeonWings, "Split", function() return nil end },
        { ns.dungeonNow, "Key", function() return B end },
        { ns, "Print", function() end }, { ns, "Log", function() end },
    }
    local function run(i)
        local s = stubs[i]
        if s then with(s[1], s[2], s[3], function() run(i + 1) end) return end
        if f0 then f0:Hide() end
        DM:Open("Test Burrow", "quests")
        DM:FitScreen()
        with(ns.db.nav, "dungeonList", true, function() DM:FitScreen(); DW:Refresh(); ns.tests.Only(function() fn(DM._Frame(), held, gathered) end) end)
    end
    local ok, err = pcall(run, 1)
    for _, k in ipairs(SAVED) do nav[k] = was[k] end
    for _, d in ipairs(CATALOG) do DW.counts[d.key] = nil end
    wipe(DW.kept)
    DW.selected, DW.searchText, N.selection, D.dirty, F.idle, F.stuck, F.empty = pick, search, sel, dirty, idle, stuck, empty
    PK.before, N.keepBack, N.planDirty, RS.pending, RS.frozen = before, back, plan, pending, frozen
    if DM._Frame() then DM:FitScreen() end
    if had then pcall(DM.ShowMap, DM, shown[1], shown[2]); DM:SetTab(shown[3]) elseif DM._Frame() then DM._Frame():Hide() end
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    t:ok(ok, "no error: " .. tostring(err))
end
local function rowsOf(f)
    local by, names = {}, {}
    for _, b in ipairs(f.listRows) do if b:IsShown() then by[b.key] = b; names[#names + 1] = b.dungeonName:match("(%a+)$") end end
    return by, table.concat(names, " ")
end
-- (26.53.43) Every row starts where the one above it ends, and what stands between two is the heading's own line.
local function noGap(t, f, what)
    local HL, DW = ns.hoverList, ns.dungeonWindow
    t:near((HL.WidestGap(f.listRows, false, f.listHeads)), 0, 0.01, what .. ": no gap to point at but where a heading stands")
    t:ok((HL.WidestGap(f.listRows)) <= DW.HEAD_H + 0.01, what .. ": and no wider there than its line")
end
local function click(t, b, what)
    b:SetChecked(not b:GetChecked())   -- (as the game does before the click is told)
    t:runs("a click runs: " .. what, b:GetScript("OnClick"), b, "LeftButton")
end

ns:Register("test", "click: the dungeon list's two filters, My dungeons and My level", function(t)
    local DW = ns.dungeonWindow
    scene(t, function(f)
        local nav, mine, level = ns.db.nav, f.filters[1], f.filters[2]
        t:eq(#f.filters, 2, "two filters, no more")
        t:eq(select(2, rowsOf(f)), "Abbey Burrow Crypt Eyrie", "both off: every dungeon")
        t:ok(not mine:GetChecked() and not level:GetChecked(), "and neither is ticked")
        noGap(t, f, "no filter")
        click(t, level, "My level")
        t:eq(select(2, rowsOf(f)), "Abbey Burrow", "those the Dungeons menu lists")
        t:ok(nav.dungeonListLevel == true, "remembered")
        noGap(t, f, "My level")
        click(t, mine, "My dungeons, with it")
        t:eq(select(2, rowsOf(f)), "Abbey Burrow", "nothing on your route: still those at your level")
        nav.dungeonRun = { key = C .. ":", dungeon = C, name = "Test Crypt" }
        DW:Refresh()
        t:eq(select(2, rowsOf(f)), "Crypt Abbey Burrow", "yours first, then those at your level")
        local h, by = f.listHeads, rowsOf(f)
        t:ok(h[1]:IsShown() and h[1]:GetText() == "My dungeons" and h[2]:IsShown() and h[2]:GetText() == "At my level", "a heading over each")
        local _, _, _, _, y1 = h[2]:GetPoint(1)
        local _, _, _, _, y2 = by[A]:GetPoint(1)
        local _, _, _, _, y0 = by[C]:GetPoint(1)
        t:ok(y0 - by[C]:GetHeight() >= y1 and y1 > y2, "the second between the two, over no row")
        noGap(t, f, "both, a heading over each")
        click(t, level, "My level off")
        t:eq(select(2, rowsOf(f)), "Crypt", "only your dungeons")
        t:ok(not f.listHeads[1]:IsShown() and not f.listHeads[2]:IsShown(), "one filter: no headings")
        noGap(t, f, "My dungeons")
        t:ok(nav.dungeonListLevel == nil, "remembered as off")
        t:ok(DW.selected == B and f.summary:GetText() ~= "" and f.addRoute:IsEnabled(), "the picked dungeon is still shown and usable, though its row isn't")
        DW.searchText = "burr"
        DW:Refresh()
        t:ok(select(2, rowsOf(f)) == "Burrow" and f.listNote:GetText():find("every dungeon", 1, true), "a search finds one the filter hides, and says so")
        DW.searchText = ""
        nav.dungeonRun = {}
        DW:Refresh()
        t:ok(select(2, rowsOf(f)) == "" and f.listNote:GetText():find("Untick \"My dungeons\"", 1, true), "none: why, and what to untick")
        t:runs("pointing at a filter says what both do", mine:GetScript("OnEnter"), mine)
        GameTooltip:Hide()
        click(t, mine, "My dungeons off")
        t:ok(select(2, rowsOf(f)) == "Abbey Burrow Crypt Eyrie" and (f.listNote:GetText() or "") == "", "all of them again")
    end)
end)

-- (26.53.220) "after DungeonWindow.lua:867", 122 ms in one frame as Flow Dungeon Map opened: six dungeons counted a pass, and the
-- whole window read and painted after each.
ns:Register("test", "dungeons: the counts at the left are read a dungeon at a time, each fills its own row, and the window is painted once", function(t)
    local DW, D = ns.dungeonWindow, ns.dungeons
    scene(t, function(f)
        if DW.job then DW.job.Stop() end
        ns.dungeons.dirty = false   -- (the scene puts it back: your own log may just have changed)
        for _, d in ipairs(CATALOG) do DW.counts[d.key] = nil end
        local read, sliced, whole = {}, 0, D.QuestList
        with(D, "QuestList", function(self, key, breathe)
            read[#read + 1] = key
            if breathe then sliced = sliced + 1; breathe() end
            return whole(self, key)
        end, function()
            DW:Refresh()
            t:eq(#read, 1, "painting the window reads the picked dungeon, no other")
            local by = rowsOf(f)
            t:ok(by[B].counts:GetText():find("quest", 1, true), "its row has its count: " .. tostring(by[B].counts:GetText()))
            t:eq(by[A].counts:GetText(), "counting...", "another's is still to come")
            local paints, h = DW.paints, DW.job
            t:ok(h and not h.over, "a job reads the rest, a few ms a frame")
            h.Rush()
            t:ok(#read == 4 and sliced == 3, "one dungeon after the other, each in steps of its own: " .. #read .. " read, " .. sliced .. " in steps")
            t:eq(DW.paints, paints, "and the window isn't painted for it")
            for _, k in ipairs({ A, C, E }) do t:ok(by[k].counts:GetText():find("quest", 1, true) and by[k].c, "counted: " .. tostring(by[k].counts:GetText())) end
            noGap(t, f, "once counted")
            t:eq(DW.Tick(), nil, "nothing moved: nothing to do")

            -- Your log changed and the runs were worked out again, with nothing different in the window.
            with(D, "gen", (D.gen or 0) + 1, function()
                t:ok(by[A].counts:GetText() ~= "counting...", "the last counts stand meanwhile")
                read = {}
                DW.Tick().Rush()
                t:ok(#read >= 4, "all of them counted again: " .. #read)
                t:eq(DW.paints, paints, "the same words: not painted again")
                t:eq(DW.Tick(), nil, "and that was all")
            end)
            -- And with something different: painted, once.
            DW.Tick().Rush()
            with(D, "gen", (D.gen or 0) + 2, function()
                with(DW, "VisitTextFor", function() return "Beaten this visit: Test Boss" end, function() DW.Tick().Rush() end)
                t:eq(DW.paints, paints + 1, "a new line: painted once")
                t:ok(f.visit:GetText():find("Test Boss", 1, true), "with it")
            end)
        end)
    end)
end)

ns:Register("test", "dungeons: turning the picture to another floor of the same dungeon leaves the lists alone", function(t)
    local DW = ns.dungeonWindow
    scene(t, function(f)
        f:Show()
        DW.Follow("Test Burrow")
        local paints = DW.paints
        DW.Follow("Test Burrow")
        t:eq(DW.paints, paints, "the same dungeon, nothing moved: not painted")
        with(f, "wing", "North", function() DW.Follow("Test Burrow") end)
        t:eq(DW.paints, paints + 1, "another wing: its quests go first, so painted")
        DW.Follow("Test Crypt")
        t:ok(DW.paints == paints + 2 and DW.selected == C, "another dungeon: painted, on that one")
    end)
end)

ns:Register("test", "dungeons: a dungeon's quests can be read a few ms a frame, with a stop after each", function(t)
    local D = ns.dungeons
    local least
    for _, d in ipairs(D:Catalog() or {}) do if d.quests > 1 and not (least and least.quests <= d.quests) then least = d end end
    if not least then return end   -- (no Questie here, or it's still being read)
    local stops, run = 0, nil
    with(D, "dirty", true, function() with(D, "Runs", function() end, function()
        run = D:QuestList(least.key, function() stops = stops + 1 end)
    end) end)
    -- (26.53.236 reads them twice: what each is, then its row, for those that have one.)
    t:eq(stops, least.quests + #run.list, least.name .. ": a stop after each of its quests, and after each of its rows")
end)

ns:Register("test", "click: a dungeon's row has the box that puts it on your route; the rest of the row picks it", function(t)
    local DW, D, DM = ns.dungeonWindow, ns.dungeons, ns.dungeonMap
    scene(t, function(f, _, gathered)
        local by = rowsOf(f)
        t:ok(not by[A].box:GetChecked() and by[A].box:IsEnabled(), "not on your route: an empty box")
        gathered.n = 0
        click(t, by[A].box, "the box")
        t:ok(D:IsPrepared(A .. ":North") and D:IsPrepared(A .. ":South"), "both wings with something left are on your route")
        t:ok(not D:IsPrepared(A .. ":East"), "the finished one isn't")
        t:eq(gathered.n, 1, "the route is gathered once")
        t:ok(by[A].box:GetChecked() and DW.selected == B, "ticked, and the dungeon you were looking at stays")
        t:ok(table.concat(by[A].box.lines, " "):find("North, South", 1, true) ~= nil, "its tooltip names the wings")
        -- The same tick as the menu's rows, both ways.
        t:ok(D._runRow(RUNS[1]).checked, "the Dungeons menu's row is ticked too")
        D._runRow(RUNS[1]).tick()
        DW:Refresh()
        t:ok(by[A].box:GetChecked() and not D:IsPrepared(A .. ":North"), "a wing unticked there: still ticked here for the other")
        click(t, by[A].box, "off")
        t:ok(not D:IsPrepared(A .. ":South") and not by[A].box:GetChecked(), "off your route")
        click(t, by[C].box, "a finished dungeon's")
        t:ok(D:IsPrepared(C .. ":"), "can be ticked as well (to meet friends there)")
        -- Unticked under "My dungeons": the row stays, to tick again.
        ns.db.nav.dungeonListMine = true
        DW:Refresh()
        click(t, rowsOf(f)[C].box, "off, under My dungeons")
        t:ok(rowsOf(f)[C] ~= nil and not D:IsPrepared(C .. ":"), "off, and still in the list")
        f.left:GetScript("OnHide")(f.left)
        DW:Refresh()
        t:eq(rowsOf(f)[C], nil, "gone the next time the window opens")
        ns.db.nav.dungeonListMine = nil
        DW:Refresh()
        -- One Flow can't plan.
        local e = rowsOf(f)[E]
        t:ok(not e.box:IsEnabled() and table.concat(e.box.lines, " "):find("starts at level 900", 1, true) ~= nil, "nothing to plan: greyed, and why")
        t:eq(DW:ToggleRoute(E), nil, "and its click changes nothing")
        t:runs("pointing at a box", e.box:GetScript("OnEnter"), e.box)
        GameTooltip:Hide()
        -- The rest of the row.
        local opened
        with(DM, "Open", function(_, name) opened = name end, function()
            local row = rowsOf(f)[A]
            t:runs("a click on the row", row:GetScript("OnClick"), row, "LeftButton")
            t:ok(opened == "Test Abbey" and not D:IsPrepared(A .. ":North"), "picks the dungeon, and ticks nothing")
            t:runs("pointing at the row", row:GetScript("OnEnter"), row)
            GameTooltip:Hide()
        end)
    end)
end)

ns:Register("test", "click: the picked dungeon has one tick and one custom route button, which follows Ctrl", function(t)
    local DW, D, F, N = ns.dungeonWindow, ns.dungeons, ns.focus, ns.nav
    scene(t, function(f, held)
        t:eq(f.routeTick.label:GetText(), D.TICK_TEXT, "one tick")
        click(t, f.routeTick, "the tick")
        t:ok(D:IsPrepared(B .. ":") and rowsOf(f)[B].box:GetChecked(), "on your route, and its row's box says so")
        click(t, f.routeTick, "the tick again")
        t:ok(not D:IsPrepared(B .. ":") and not rowsOf(f)[B].box:GetChecked(), "off")
        -- The button, on a custom route with another line.
        ns.db.nav.focus, ns.db.nav.sorter = { { key = "test:df-step", title = "A step you picked" } }, "custom"
        DW:Refresh()
        local add = f.addRoute
        t:eq(add:GetText(), "Add this dungeon to my custom route", "Ctrl up: add")
        t:runs("its click", add:GetScript("OnClick"), add)
        t:ok(#ns.db.nav.focus == 2 and F.HasDungeon(B .. ":") and D:IsPrepared(B .. ":"), "beside what was there, and ticked")
        t:ok(not D:LongLeadIns(B), "chains of the usual length")
        t:eq(add:GetText(), D.IN_TEXT, "it says it's in")
        held.ctrl = true
        N.CtrlChanged(true)
        t:eq(add:GetText(), "Only this dungeon", "Ctrl down: the button's words change")
        t:runs("pointing at it", add:GetScript("OnEnter"), add)
        GameTooltip:Hide()
        t:ok(add.item.tip:find("up to 6 quests", 1, true) ~= nil, "its tooltip says it takes the longer chains")
        t:runs("a Ctrl+click", add:GetScript("OnClick"), add)
        t:ok(#ns.db.nav.focus == 1 and F.OnlyDungeon(B .. ":") and D:IsPrepared(B .. ":"), "the custom route is this dungeon alone")
        t:ok(D:LongLeadIns(B), "with the longer chains")
        held.ctrl = false
        N.CtrlChanged(false)
        t:eq(add:GetText(), D.IN_TEXT, "Ctrl up: in your custom route (as the old third choice leaves it)")
        t:runs("a click takes it out", add:GetScript("OnClick"), add)
        t:ok(#ns.db.nav.focus == 1 and ns.db.nav.focus[1].key == "test:df-step" and not ns.onlyQuest.On(), "out of it, and your custom route from before is back, without it")
        t:ok(D:IsPrepared(B .. ":") and not D:LongLeadIns(B), "still ticked, chains of the usual length")
        ns.focus.RemoveLine("test:df-step")
        ns.db.nav.sorter = "distance"
        -- Unticking one that's in the custom route takes it off both.
        held.ctrl = true
        add:GetScript("OnClick")(add)
        held.ctrl = false
        click(t, rowsOf(f)[B].box, "its row's box off")
        t:ok(not D:IsPrepared(B .. ":") and not F.HasDungeon(B .. ":") and ns.db.nav.sorter == "distance", "off your route and out of your custom route")
        -- On your usual route a plain click puts it first, and taking it out leaves it as it was: not ticked.
        add:GetScript("OnClick")(add)
        t:ok(F.State() == "first" and D:IsPrepared(B .. ":") and add:GetText() == D.IN_TEXT, "on Shortest: first on your route, the rest after it")
        t:ok(D.OutTip(B .. ":"):find("unticked again", 1, true) ~= nil, "its tooltip says taking it out unticks it")
        add:GetScript("OnClick")(add)
        t:ok(not F.HasDungeon(B .. ":") and not D:IsPrepared(B .. ":") and not f.routeTick:GetChecked(), "and so it does")
        -- One with nothing to plan.
        DW.selected = E
        DW:Refresh()
        t:ok(not f.routeTick:IsEnabled() and not add:IsEnabled(), "nothing to plan: both greyed")
    end)
end)

ns:Register("test", "click: a dungeon's menu has one tick and one custom route entry, and no third choice", function(t)
    local D, F, M = ns.dungeons, ns.focus, ns.menu
    scene(t, function(_, held)
        local run = RUNS[3]
        with(D, "Summary", function() return { "x" } end, function()
        with(D, "PartyMissing", function() return {} end, function()
            local items = D.RunItems(run)
            local tick, add, radios
            for _, it in ipairs(items) do
                if it.onRoute then tick = it end
                if it.custom then add = it end
                if it.radio then radios = true end
                t:ok(not tostring(it.text):find("Clear custom route", 1, true), "not the old third choice: " .. tostring(it.text))
            end
            t:ok(tick and add and not radios, "a tick and an entry, no choice of three")
            t:ok(tick.stay and M.HasBox(tick) and not tick.checked, "a box, and the menu stays open")
            M:Open(items)
            t:runs("the tick", M.Click, tick)
            t:ok(D:IsPrepared(run.key) and tick.checked, "on your route")
            t:runs("the tick again", M.Click, tick)
            t:ok(not D:IsPrepared(run.key) and not tick.checked, "off")
            ns.db.nav.focus, ns.db.nav.sorter = { { key = "test:df-step", title = "A step you picked" } }, "custom"
            t:runs("add", M.Click, add)
            t:ok(#ns.db.nav.focus == 2 and F.HasDungeon(run.key) and not D:LongLeadIns(B), "beside what was there")
            held.ctrl = true
            add.refresh(add)
            t:ok(add.text == "Only this dungeon" and add.tip:find("up to 6 quests", 1, true), "Ctrl: only it, with longer chains: " .. add.tip)
            t:runs("Ctrl + add", add.func)
            t:ok(F.OnlyDungeon(run.key) and D:LongLeadIns(B), "that dungeon alone, with them")
            held.ctrl = false
            t:runs("the tick, off", D.SetRunMode, D, run, "off")
            t:ok(not D:IsPrepared(run.key) and not F.HasDungeon(run.key) and not D:LongLeadIns(B), "off your route, out of the custom route, usual chains")
            M:Close()
        end) end)
    end)
end)
