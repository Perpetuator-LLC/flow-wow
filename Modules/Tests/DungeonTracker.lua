-- Self-tests for the Flow Tracker's dungeon group (Nav/DungeonTracker.lua, 0.35.916) and for Flow's windows in a
-- fight (Menu.lua's "Flow's menus open in a fight"). Same harness as Modules/Tests.lua. They stand in for Flow's
-- own functions only (ns.quests.Log, ns.dungeons.Of, ns.dungeonMap.Inside, ns.InFight, ns.menu.InFight), never
-- for a game function.

local _, ns = ...

local with = ns.tests.With

-- A quest log as ns.quests.Log gives it: inside Razorfen Kraul, one to do (filed under the dungeon by Flow's
-- data), one finished, one Flow's data doesn't know but the log files under the dungeon, one elsewhere.
local function log()
    return {
        { id = 555, title = "Fields of Grief", header = "The Barrens", objectives = { { text = "Fields: 1/4", finished = false } } },
        { id = 1221, title = "Blueleaf Tubers", level = 26, header = "The Barrens", objectives = {
            { text = "Blueleaf Tuber: 3/6", finished = false }, { text = "Snufflenose Gopher: 1/1", finished = true } } },
        { id = 1102, title = "A Vengeful Fate", level = 34, header = "Razorfen Kraul", complete = true,
          objectives = { { text = "Razorfen Battleguard Heart: 1/1", finished = true } } },
        { id = 999, title = "Going, Going, Guano!", header = "Razorfen Kraul", objectives = { { text = "Kraul Guano: 0/1", finished = false } } },
    }
end
local function dungeonOf(id) return (id == 1221 or id == 1102) and "Razorfen Kraul" or nil end
local function built()
    return { bosses = {
        { name = "Roogug", boss = { npcs = { 1 } }, rows = {} },
        { name = "Agathelos the Raging", note = "Turn him away from the group.", boss = { npcs = { 2 } }, rows = {
            { name = "Swine Fists", loaded = true, quality = 2, gain = 2.5, diffs = { tank = 2.5 } },
            { name = "Junk Shoulders", loaded = true, quality = 2 } } },
        { name = "Charlga Razorflank", boss = { npcs = { 3 } }, rows = {
            { name = "Charlga's Head", loaded = true, quality = 1, quest = "The Crone", inLog = true } } },
    } }
end

ns:Register("test", "dungeon tracker: the group lists this dungeon's quests from your log, ticks done ones, the next boss and drops for you", function(t)
    local DT = ns.dungeonTracker
    t:eq(DT.Short("Blueleaf Tuber: 3/6"), "3/6 Blueleaf Tuber", "a count reads first")
    t:eq(DT.Short("Free the prisoner"), "Free the prisoner", "words with no count stay")
    t:ok(DT.Belongs({ id = 1221, header = "The Barrens" }, "Razorfen Kraul", dungeonOf), "Flow's dungeon data files it here")
    t:ok(DT.Belongs({ id = 999, header = "Razorfen Kraul" }, "Razorfen Kraul", dungeonOf), "the log's own heading files it here")
    t:ok(DT.Belongs({ id = 1, header = "Deadmines" }, "The Deadmines", nil), "'The' doesn't count")
    t:ok(not DT.Belongs({ id = 555, header = "The Barrens" }, "Razorfen Kraul", dungeonOf), "a quest of another zone isn't")

    local rows, title = DT.Rows("Razorfen Kraul", log(), { dungeonOf = dungeonOf, built = built(), killed = { [1] = true }, max = 10 })
    t:eq(rows[1].kind, "head", "the group is headed by the dungeon")
    t:ok(rows[1].text:find("Razorfen Kraul", 1, true) and rows[1].text:find("2 to do", 1, true), "with what's left to do: " .. rows[1].text)
    t:eq(title, "in Razorfen Kraul, 2 to do", "the tracker's title says where")
    local quests = {}
    for _, r in ipairs(rows) do if r.kind == "quest" then quests[#quests + 1] = r end end
    t:eq(#quests, 3, "the three quests of the dungeon, not the Barrens one")
    t:eq(quests[1].quest, 1221, "to do first, in your log's order")
    t:ok(quests[1].text:find("3/6 Blueleaf Tuber", 1, true) ~= nil, "its objective with its count: " .. quests[1].text)
    t:ok(not quests[1].text:find("Gopher", 1, true), "a done objective ticks off the row")
    local ticked = false
    for _, l in ipairs(quests[1].tip) do if l:find("Snufflenose Gopher", 1, true) and l:find("ReadyCheck", 1, true) then ticked = true end end
    t:ok(ticked, "and shows ticked in its tooltip")
    t:eq(quests[1].key, "1221:1", "the row is keyed by its quest (its quest item sits on it)")
    t:eq(quests[2].quest, 999, "the one only the log files here is listed")
    t:eq(quests[3].quest, 1102, "a finished quest goes to the bottom")
    t:ok(quests[3].text:find("done", 1, true) ~= nil, "ticked off as done: " .. quests[3].text)
    local boss, loot = nil, {}
    for _, r in ipairs(rows) do
        if r.kind == "boss" then boss = r end
        if r.kind == "loot" then loot[#loot + 1] = r end
    end
    t:ok(boss and boss.text:find("Agathelos the Raging", 1, true) and boss.text:find("2 of 3", 1, true), "the next boss is the first not beaten: " .. tostring(boss and boss.text))
    t:eq(boss and boss.open, "map", "the boss opens Flow Dungeon Map")
    t:eq(#loot, 2, "an upgrade and a quest's drop, not the rest")
    t:ok(loot[1] and loot[1].text:find("Swine Fists", 1, true), "the next boss's upgrade first")
    t:ok(loot[2] and loot[2].text:find("Charlga's Head", 1, true), "then a drop a quest of yours needs")

    -- Everything beaten; few rows: the quests are cut with "and N more", the boss line kept.
    local all = DT.Rows("Razorfen Kraul", log(), { dungeonOf = dungeonOf, built = built(), killed = { [1] = true, [2] = true, [3] = true }, max = 3 })
    t:ok(#all <= 3, "never more rows than the tracker has")
    t:ok(all[#all].kind == "boss" and all[#all].text:find("All 3 bosses beaten", 1, true), "every boss beaten says so")
    t:eq(all[2].kind, "more", "the quests that don't fit are counted")
    local byName = DT.Rows("Razorfen Kraul", {}, { built = built(), killedNames = { roogug = true } })
    local nb
    for _, r in ipairs(byName) do if r.kind == "boss" then nb = r end end
    t:ok(nb and nb.text:find("Agathelos", 1, true), "a boss beaten by the game's encounter name counts too")
    t:eq(byName[2].kind, "more", "no quest here: it says so")
    local none = DT.Rows("Razorfen Kraul", {}, {})
    t:eq(#none, 2, "no boss list: the head and the note only")

    -- Leaving: once, as you come out alive.
    t:eq(DT.LeftLines("Razorfen Kraul", log(), dungeonOf)[1], "Blueleaf Tubers isn't done: 3/6 Blueleaf Tuber", "the words when you leave")
    t:eq(#DT.LeftLines("Razorfen Kraul", log(), dungeonOf), 2, "a finished quest isn't named")
    local was = DT.wasIn
    DT.wasIn = nil
    t:eq(DT.Moved("Razorfen Kraul", false, log(), dungeonOf), nil, "going in says nothing")
    t:eq(DT.Moved(nil, true, log(), dungeonOf), nil, "a release after a death isn't leaving")
    local left, lines = DT.Moved(nil, false, log(), dungeonOf)
    t:eq(left, "Razorfen Kraul", "coming out alive: said")
    t:eq(lines and #lines, 2, "with each quest not done")
    t:eq(DT.Moved(nil, false, log(), dungeonOf), nil, "once")
    DT.wasIn = was
end)

-- The view's own pieces, standing in for what Flow reads (never the game).
local function inRFK(fn)
    local DT, DM, Q, D = ns.dungeonTracker, ns.dungeonMap, ns.quests, ns.dungeons
    with(DM, "Inside", function() return "Razorfen Kraul" end, function()
      -- (Flow Dungeon Map learns the dungeon you stand in: not from a stand-in, over what it learned for real.)
      with(DM, "Learn", function() return nil end, function()
        with(Q, "Log", log, function()
            with(D, "Of", dungeonOf, function() with(D, "DoneIn", dungeonOf, function()
                with(DT, "Built", function() return built() end, function()
                    with(ns, "InFight", function() return true end, function()
                        with(ns.menu, "InFight", function() return true end, fn)
                    end)
                end)
            end) end)
        end)
      end)
    end)
end

ns:Register("test", "click: in a fight, the Flow Tracker's dungeon group opens Flow Dungeon Quests and Flow Dungeon Map", function(t)
    local RT, DW, DM = ns.routeTracker, ns.dungeonWindow, ns.dungeonMap
    local f = RT._Frame and RT._Frame()
    if not f then t:ok(true, "the Flow Tracker isn't built yet (4 s after login)") return end
    local tr = ns.db.tracker
    local wasOpen, wasEnabled, wasGroup = tr.open, tr.enabled, tr.dungeonGroup
    local qWas = DW._Frame and DW._Frame() and DW._Frame():IsShown()
    local mWas = DM._Frame and DM._Frame() and DM._Frame():IsShown()
    tr.open, tr.enabled, tr.dungeonGroup = "flow", true, nil
    local ok, err = pcall(inRFK, function()
      -- (0.35.928) At a reload the route is being worked out: the title said "updating route..." and this failed.
      with(ns.nav, "Busy", function() return true end, function() RT:Refresh() end)
        t:ok(RT.groupShown, "inside, the tracker shows the dungeon's group")
        local head = f.rows[1]
        t:eq(head.entry and head.entry.kind, "head", "its first row is the dungeon")
        t:ok(tostring(f.header.text:GetText()):find("in Razorfen Kraul", 1, true) ~= nil, "the title says where, while the route is redone too: " .. tostring(f.header.text:GetText()))
        local blue
        for i = 1, #f.rows do if f.rows[i].entry and f.rows[i].entry.quest == 1221 then blue = f.rows[i] end end
        t:ok(blue and blue:IsShown() and tostring(blue.text:GetText()):find("3/6", 1, true), "Blueleaf Tubers with its count")
        -- A click on the dungeon, in a fight: Flow Dungeon Quests.
        if DW._Frame() then DW._Frame():Hide() end
        local okC, errC = pcall(head:GetScript("OnClick"), head, "LeftButton")
        t:ok(okC, "the click runs: " .. tostring(errC))
        t:ok(DW._Frame() and DW._Frame():IsShown(), "Flow Dungeon Quests opens in a fight")
        -- The boss: Flow Dungeon Map.
        local bossRow
        for i = 1, #f.rows do if f.rows[i].entry and f.rows[i].entry.kind == "boss" then bossRow = f.rows[i] end end
        if DM._Frame() then DM._Frame():Hide() end
        local okB, errB = pcall(bossRow and bossRow:GetScript("OnClick") or error, bossRow, "LeftButton")
        t:ok(okB, "the boss click runs: " .. tostring(errB))
        t:ok(DM._Frame() and DM._Frame():IsShown(), "Flow Dungeon Map opens in a fight")
        -- Pointing at a row in a fight: its tooltip, no error.
        local okE = pcall(blue:GetScript("OnEnter"), blue)
        t:ok(okE, "a row's tooltip shows in a fight")
        pcall(blue:GetScript("OnLeave"), blue)
        -- Turned off: the route again.
        tr.dungeonGroup = false
        RT:Refresh()
        t:ok(not RT.groupShown and not f.rows[1].entry, "off: the tracker shows the route")
    end)
    tr.open, tr.enabled, tr.dungeonGroup = wasOpen, wasEnabled, wasGroup
    if DW._Frame() and not qWas then DW._Frame():Hide() end
    if DM._Frame() and not mWas then DM._Frame():Hide() end
    pcall(RT.Refresh, RT)
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: in a fight every Flow menu opens (26.51.47), unless unticked; then it says why once", function(t)
    local M = ns.menu
    t:ok(M.CanOpen(false) and not M.CanOpen(true), "pure: a fight with nothing allowing it waits")
    t:ok(M.CanOpen(true, true), "allowed: it opens in a fight")
    t:ok(M.FightNote(true, false) ~= nil and M.FightNote(true, true) == nil and M.FightNote(false, false) == nil, "the tooltip's note only when it waits")
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.label == "Flow's menus open in a fight" then def = d end
    end
    t:ok(def ~= nil and def.group == "screen" and def.topic == "general.windows", "the tick is in On your screen")
    local dg
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.label == "In a dungeon, the Flow Tracker shows its quests and bosses" then dg = d end
    end
    t:ok(dg ~= nil and dg.group == "group" and dg.topic == "party", "the dungeon group's tick is in In a group")
    ns.db.settings = ns.db.settings or {}
    local was, told, printWas = ns.db.settings.menusInFight, M.toldThisFight, ns.Print
    local said = 0
    local ok, err = pcall(function()
        with(M, "InFight", function() return true end, function()
            with(ns, "Print", function() said = said + 1 end, function()
                ns.db.settings.menusInFight = nil
                M.toldThisFight = nil
                t:ok(M.InFightOn() and def and def.get(), "on at first")
                local items = { { title = true, text = "Test" }, { text = "Nothing", func = function() end } }
                t:ok(M:Open(items, { fightOK = true }) ~= false, "a window's menu opens in a fight")
                M:Close()
                t:ok(M:Open(items) ~= false, "a button's menu too")
                M:Close()
                t:eq(said, 0, "without a word")
                if def then def.set(false) end
                t:eq(ns.db.settings.menusInFight, false, "unticked: saved as off")
                t:eq(M:Open(items, { fightOK = true }), false, "unticked: a window's menu waits in a fight")
                t:eq(said, 1, "and says why")
                t:eq(M:Open(items), false, "a button's menu waits too")
                t:eq(said, 1, "once a fight")
                if def then def.set(true) end
                t:eq(ns.db.settings.menusInFight, nil, "ticked again: back to the usual (nothing saved)")
            end)
        end)
    end)
    ns.db.settings.menusInFight, M.toldThisFight, ns.Print = was, told, printWas
    M:Close()
    t:ok(ok, "no error: " .. tostring(err))
end)

-------------------------------------------------------------------------------
-- (0.35.928) Flow Dungeon Map one press away inside a dungeon, on the quest you need next (DungeonFocus.lua).
-------------------------------------------------------------------------------
ns:Register("test", "dungeon focus: the map opens on your next quest here, with the boss that drops it or that it asks you to kill", function(t)
    local DF = ns.dungeonFocus
    local q = DF.Next("Razorfen Kraul", log(), dungeonOf)
    t:eq(q and q.id, 1221, "the first quest of your log done here and not finished")
    t:eq(DF.Next("Razorfen Kraul", { log()[1], log()[3] }, dungeonOf), nil, "only finished ones (or none) here: nothing")
    local drops = DF.Where("The Crone", {}, built())
    t:ok(drops and drops.name == "Charlga Razorflank" and drops.order == 3 and drops.why == "drops", "the boss whose drop the quest needs")
    local kill = DF.Where("Somebody's Head", { { kind = "npc", id = 2 }, { kind = "object", id = 2 } }, built())
    t:ok(kill and kill.name == "Agathelos the Raging" and kill.why == "kill", "the boss the quest asks you to kill")
    t:eq(DF.Where("Blueleaf Tubers", { { kind = "npc", id = 77 } }, built()), nil, "no boss of it: Flow doesn't say one")
    local focus = DF.Make("Razorfen Kraul", q, kill, true)
    local words = DF.Banner(focus, 0)
    t:ok(words:find("Blueleaf Tubers", 1, true) and words:find("3/6 Blueleaf Tuber", 1, true), "the bar says the quest and what's left: " .. words)
    t:ok(not words:find("Gopher", 1, true), "not what's done")
    t:ok(words:find("kill", 1, true) and words:find("Agathelos the Raging", 1, true) and words:find("(boss 2)", 1, true), "and where it's done")
    local noWhere = DF.Banner(DF.Make("Razorfen Kraul", q, nil, true), 3)
    t:ok(noWhere:find("the lit marks", 1, true) ~= nil, "no boss known but marks on the plan: it points to them")
    t:ok(DF.Banner(DF.Make("Razorfen Kraul", { id = 5, title = "Later" }, nil, false), 0):find("not in your quest log", 1, true) ~= nil, "a quest picked that you don't have says so")
    t:eq(DF.Banner(nil), nil, "no quest: no bar")
    t:ok(DF.Mine({ kind = "need", questId = 1221 }, focus), "a mark of the quest is lit")
    t:ok(DF.Mine({ kind = "giver", quest = "Blueleaf Tubers" }, focus), "by its name too")
    t:ok(not DF.Mine({ kind = "need", questId = 999, quest = "Going, Going, Guano!" }, focus), "another quest's mark isn't")
    t:ok(DF.Mine({ kind = "boss", npc = 2, name = "Agathelos the Raging" }, focus), "the boss where it's done is")
    t:ok(not DF.Mine({ kind = "boss", npc = 3, name = "Charlga Razorflank" }, focus), "another boss isn't")
end)

-- Restores what the focus tests change.
local function keepFocus(fn)
    local DF, DM = ns.dungeonFocus, ns.dungeonMap
    local asked, shown = DF.asked, DF.shown
    local mWas = DM._Frame and DM._Frame() and DM._Frame():IsShown()
    local ok, err = pcall(fn)
    DF.asked, DF.shown = asked, shown
    if DM._Frame() and not mWas then DM._Frame():Hide() end
    if not ok then error(err, 0) end
end

ns:Register("test", "click: in a fight, the Flow Tracker's map buttons open Flow Dungeon Map on your next quest and close it", function(t)
    local RT, DM, DF = ns.routeTracker, ns.dungeonMap, ns.dungeonFocus
    local f = RT._Frame and RT._Frame()
    if not f then t:ok(true, "the Flow Tracker isn't built yet (4 s after login)") return end
    local tr = ns.db.tracker
    local wasOpen, wasEnabled, wasGroup = tr.open, tr.enabled, tr.dungeonGroup
    tr.open, tr.enabled, tr.dungeonGroup = "flow", true, nil
    local ok, err = pcall(keepFocus, function()
        inRFK(function()
            RT:Refresh()
            local tb = f.header.groupBtn
            t:ok(tb and tb:IsShown() and tb.def == DF.BUTTON, "inside, the title bar has the map button")
            local rb = f.rows[1].btn
            t:ok(rb and rb:IsShown() and rb.def == DF.ROW_BUTTON, "and the dungeon's line has Map")
            t:ok(rb and tostring(rb.words:GetText()) == "Map", "in words")
            for _, b in ipairs({ tb, rb }) do
                if b then
                    if DM._Frame() then DM._Frame():Hide() end
                    DF.asked = { dungeon = "Razorfen Kraul", id = 999 }   -- (a quest picked earlier: the button goes back to your next)
                    local okC, errC = pcall(b:GetScript("OnClick"), b, "LeftButton")
                    t:ok(okC, "the click runs: " .. tostring(errC))
                    local m = DM._Frame()
                    t:ok(m and m:IsShown(), "Flow Dungeon Map opens in a fight")
                    t:eq(DF.shown and DF.shown.id, 1221, "on your next quest here")
                    t:ok(m and m.focusBar and m.focusBar:IsShown() and tostring(m.focusBar.text:GetText()):find("Blueleaf Tubers", 1, true),
                        "the bar across the map says it: " .. tostring(m and m.focusBar and m.focusBar.text:GetText()))
                    local okE = pcall(b:GetScript("OnEnter"), b)
                    t:ok(okE and GameTooltip:IsShown(), "its tooltip shows in a fight")
                    pcall(b:GetScript("OnLeave"), b)
                    pcall(b:GetScript("OnClick"), b, "LeftButton")
                    t:ok(not m:IsShown(), "a second click closes it")
                end
            end
            -- Shift-click on a quest's line: the map on that quest.
            local guano
            for i = 1, #f.rows do if f.rows[i].entry and f.rows[i].entry.quest == 999 then guano = f.rows[i] end end
            if guano then
                local okS = pcall(ns.dungeonTracker.Click, guano.entry, "LeftButton", true)
                t:ok(okS and DM._Frame():IsShown() and DF.shown and DF.shown.id == 999, "Shift-click on a quest: the map on that quest")
            end
        end)
        -- Out of a dungeon: no button.
        tr.dungeonGroup = false
        RT:Refresh()
        t:ok(not f.header.groupBtn:IsShown(), "the route again: no map button on the title bar")
    end)
    tr.open, tr.enabled, tr.dungeonGroup = wasOpen, wasEnabled, wasGroup
    pcall(RT.Refresh, RT)
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "click: the Flow Dungeon Map key opens and closes it in a fight, and is on the Flow Key Bindings panel", function(t)
    local DF, DM, B = ns.dungeonFocus, ns.dungeonMap, ns.bind
    local key = _G[DF.KEY_BUTTON]
    t:ok(key ~= nil and key:GetScript("OnClick") ~= nil, "Flow's key button is there for the binding")
    t:eq(_G["BINDING_NAME_" .. DF.BINDING], "Flow Dungeon Map (open or close)", "the game's Key Bindings name it, under Flow")
    local listed
    for _, k in ipairs(B.Keys()) do if k.def.cmd == DF.BINDING then listed = k end end
    t:ok(listed ~= nil and listed.def.label == "Flow Dungeon Map", "Flow Key Bindings lists it")
    t:ok(DF.KeyLine():find("key", 1, true) ~= nil, "the tooltips say your key, or where to set one")
    local ok, err = pcall(keepFocus, function()
        inRFK(function()
            if DM._Frame() then DM._Frame():Hide() end
            key:Click()
            t:ok(DM._Frame() and DM._Frame():IsShown(), "the key opens Flow Dungeon Map in a fight")
            t:eq(DF.shown and DF.shown.id, 1221, "on your next quest")
            key:Click()
            t:ok(not DM._Frame():IsShown(), "and closes it")
        end)
    end)
    t:ok(ok, "no error: " .. tostring(err))
    -- The panel: a button for it, under the help line (only out of a fight: bindings don't change in one).
    if InCombatLockdown() or B:Active() then t:ok(true, "in a fight or binding now: the panel isn't opened") return end
    local okP, errP = pcall(function()
        B:Start()
        local panel = _G.FlowBindPanel
        local btn = panel and panel.keys and panel.keys[1]
        t:ok(btn and btn:IsShown() and btn:GetText() == "Flow Dungeon Map", "the panel shows Flow Dungeon Map to hover")
        t:ok(btn and btn.flowBindOverlay and btn.flowBindOverlay:IsShown(), "ready for a key, like a bar's button")
    end)
    B:Stop()
    t:ok(okP, "no error: " .. tostring(errP))
end)

ns:Register("test", "click: a quest's Map button in Flow Dungeon Quests shows that quest on Flow Dungeon Map", function(t)
    local DW, DM, DF = ns.dungeonWindow, ns.dungeonMap, ns.dungeonFocus
    local qWas = DW._Frame and DW._Frame() and DW._Frame():IsShown()
    local runWas = DW.run
    local ok, err = pcall(keepFocus, function()
        inRFK(function()
            DW:Show("Razorfen Kraul")
            local w = DW._Frame()
            local row
            for _, b in ipairs(w and w.rows or {}) do if b:IsShown() and b.row and b.mapBtn then row = b break end end
            if row then
                if DM._Frame() then DM._Frame():Hide() end
                local okC, errC = pcall(row.mapBtn:GetScript("OnClick"), row.mapBtn, "LeftButton")
                t:ok(okC, "the click runs: " .. tostring(errC))
                t:ok(DM._Frame() and DM._Frame():IsShown(), "Flow Dungeon Map opens")
                t:eq(DF.shown and DF.shown.id, row.row.id, "on that quest")
            else
                t:ok(true, "no quest rows (no Questie): the button's own call instead")
            end
            -- The call itself, with a quest you don't have yet.
            DW.run = { name = "Razorfen Kraul" }
            if DM._Frame() then DM._Frame():Hide() end
            t:ok(DW:QuestOnMap({ id = 1100, name = "Lonebrow's Journal" }), "the Map button's call")
            t:eq(DF.shown and DF.shown.id, 1100, "on that quest, in your log or not")
            t:ok(DF.shown and not DF.shown.inLog, "and it knows you don't have it")
        end)
    end)
    DW.run = runWas
    if DW._Frame() and not qWas then DW._Frame():Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)
