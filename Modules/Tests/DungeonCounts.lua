-- Self-tests for Flow Dungeon Quests' counts, map icon and route choices (Nav/DungeonWindow.lua, 0.35.933).
-- Same harness as Modules/Tests.lua. They stand in for Flow's own functions only (ns.dungeons.Run,
-- ns.dungeons.SetRunMode, ns.dungeonFocus.Show), never for a game function, so no saved data is changed.

local _, ns = ...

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

ns:Register("test", "dungeons: Flow Dungeon Quests' whole count, this run's line, the route choice", function(t)
    local DW = ns.dungeonWindow
    local c = DW.WholeCounts(list(), {}, 22)
    t:eq(c.forYou, 6, "the quests for you: all but the one not for you")
    t:eq(c.done, 1, "done")
    t:eq(c.log, 1, "in your log")
    t:eq(c.get, 3, "to get for a run now: to pick up, after a short lead-in, inside")
    t:eq(c.cant, 1, "not for you")
    t:eq(DW.WholeText(c), "1 of 6 done", "the whole dungeon: done of those for you")
    local left = DW.LeftLine(c)
    t:ok(left:find("1 of 6 done", 1, true) and left:find("1 in log", 1, true) and left:find("3 to get", 1, true),
        "the left list's line says all three: " .. left)
    t:eq(DW.WholeCounts(list(), { [2] = true }, 22).log, 1, "a finished quest in your log is still in your log")
    t:eq(DW.WholeCounts(list(), {}, 15).get, 0, "far below the quests: nothing to get now")
    t:eq(DW.WholeText({ forYou = 0, done = 0 }), "no quests for you", "none for you")
    t:eq(DW.LeftLine({ done = 2, forYou = 4, log = 0, get = 0 }), "2 of 4 done", "only what there is")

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

    -- Which of the three is ticked.
    t:eq(DW.ModeOf({}), "off", "no run on your route: off")
    t:eq(DW.ModeOf({ "off", "with" }), "with", "a wing on your route: with my questing")
    t:eq(DW.ModeOf({ "with", "only" }), "only", "the custom route is the dungeon: only")
end)

ns:Register("test", "click: Flow Dungeon Quests' map icon and its three route choices", function(t)
    local DW, D, DF = ns.dungeonWindow, ns.dungeons, ns.dungeonFocus
    if not (DW and D) then t:ok(false, "Flow Dungeon Quests loaded") return end
    if InCombatLockdown() then return end
    local had = DW._Frame() and DW._Frame():IsShown()
    local runWas, selWas = DW.run, DW.selected
    local runFn, setFn = D.Run, D.SetRunMode
    local dfShow = DF and DF.Show
    local shown, calls = nil, {}
    local runs = {
        ["test:a"] = { key = "test:a", dungeon = "test", name = "Test Dungeon" },
        ["test:b"] = { key = "test:b", dungeon = "test", name = "Test Dungeon" },
    }
    local fake = { dungeon = "test", name = "Test Dungeon", list = {}, runKeys = { "test:a", "test:b" } }
    local ok, err = pcall(function()
        if DF then DF.Show = function(name) shown = name return true end end
        D.Run = function(self, key) if runs[key] then return runs[key] end return runFn(self, key) end
        D.SetRunMode = function(_, run, mode) calls[#calls + 1] = run.key .. "=" .. mode end
        DW:Show()
        local f = DW._Frame()
        t:ok(f and #f.modes == 3, "three route choices")

        -- The map icon on a dungeon on the left (or its call, without Questie).
        local left
        for _, b in ipairs(f and f.listRows or {}) do if b:IsShown() and b.mapIcon then left = b break end end
        if left and DF then
            local ran, why = pcall(left.mapIcon:GetScript("OnClick"), left.mapIcon, "LeftButton")
            t:ok(ran, "click: the map icon runs" .. (ran and "" or (": " .. tostring(why))))
            t:eq(shown, left.dungeonName, "and opens Flow Dungeon Map on that dungeon")
            local tip = pcall(left:GetScript("OnEnter"), left)
            GameTooltip:Hide()
            t:ok(tip, "pointing at a dungeon shows its counts")
        elseif DF then
            t:ok(DW:DungeonOnMap("Test Dungeon"), "the map icon's call")
            t:eq(shown, "Test Dungeon", "opens Flow Dungeon Map on it")
        end
        t:eq(DW:DungeonOnMap(nil), false, "no dungeon: nothing opens")

        -- The three choices, each a click, on a dungeon with two wings.
        for _, b in ipairs(f and f.modes or {}) do
            calls = {}
            DW.run = fake
            local ran, why = pcall(b:GetScript("OnClick"), b, "LeftButton")
            t:ok(ran, "click: " .. b.label:GetText() .. " runs" .. (ran and "" or (": " .. tostring(why))))
            if b.mode == "only" then
                t:eq(table.concat(calls, ","), "test:a=only", "the custom route becomes the first wing at your level")
            else
                t:eq(table.concat(calls, ","), "test:a=" .. b.mode .. ",test:b=" .. b.mode, b.mode .. ": every wing")
            end
        end
        -- Nothing to plan: no choice is made.
        calls = {}
        DW.run = { dungeon = "nothing", name = "Nothing Here", list = {}, runKeys = {} }
        t:eq(DW:SetMode("with"), false, "a dungeon with no run: nothing to plan")
        t:eq(#calls, 0, "and nothing changes")
    end)
    D.Run, D.SetRunMode = runFn, setFn
    if DF then DF.Show = dfShow end
    DW.run, DW.selected = runWas, selWas
    if DW._Frame() and not had then DW._Frame():Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)
