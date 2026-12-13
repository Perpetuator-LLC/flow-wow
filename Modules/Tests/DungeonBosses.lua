-- Self-tests for Flow Dungeon Map's boss list (Modules/Nav/DungeonBosses.lua, 0.35.819): the bosses of a
-- dungeon in the order you beat them, each with what it drops and what fits you. Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back, and the game's own
-- functions are never stood in for (only Flow's).

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- A made-up dungeon: three bosses (the third two creatures), instance 987654320.
local INST = 987654320
local function data()
    return { instances = { { id = INST, area = 987654321, bosses = {
        { npcs = { 987654301 }, items = { 101, 102 } },
        { e = 5, npcs = { 987654302 }, items = { 103 } },
        { npcs = { 987654303, 987654304 }, items = {} },
    } } } }
end

ns:Register("test", "dungeon bosses: which dungeon, each boss's name, and the order you beat them", function(t)
    local DB = ns.dungeonBosses
    t:eq(DB.NpcOf("Creature-0-1-2-3-4887-0000ABCD12"), 4887, "a creature's number from its GUID")
    t:eq(DB.NpcOf("Player-1-0ABC1234"), nil, "a player: none")
    t:eq(DB.NpcOf(nil), nil, "nothing: none")
    local d = data()
    local idx = DB.Index(d)
    t:eq(idx[987654304] and idx[987654304].i, 3, "every creature of a boss leads to it")
    -- Which instance a dungeon's name is: where you met its boss, Questie's areas, the game's journal.
    local inst, how = DB.InstanceFor(d, "Test Deeps", { learned = { [DB.Plain("The Test Deeps")] = INST } })
    t:ok(inst and inst.id == INST and how == "met", "met one of its bosses there (\"The\" or not): " .. tostring(how))
    _, how = DB.InstanceFor(d, "Test Deeps", { areas = { [987654321] = true } })
    t:eq(how, "areas", "else by its areas")
    _, how = DB.InstanceFor(d, "Test Deeps", { journalName = function(id) return id == INST and "The Test Deeps" or nil end })
    t:eq(how, "journal", "else by the journal's name")
    t:eq(DB.InstanceFor(d, "Elsewhere", {}), nil, "none of these: no list")
    -- A name: what the game showed, else the journal, else Questie.
    local b2 = d.instances[1].bosses[2]
    local journal = function(e) return e == 5 and "Journal Name" or nil end
    local questie = function(npc) return npc == 987654302 and "Questie Name" or nil end
    local n, src = DB.NameOf(b2, { learned = { [987654302] = "Seen Name" }, journal = journal, questie = questie })
    t:ok(n == "Seen Name" and src == "game", "the game's word first")
    n, src = DB.NameOf(b2, { learned = {}, journal = journal, questie = questie })
    t:ok(n == "Journal Name" and src == "journal", "then the journal")
    n, src = DB.NameOf(b2, { questie = questie })
    t:ok(n == "Questie Name" and src == "questie", "then Questie")
    t:eq(DB.NameOf(d.instances[1].bosses[1], {}), nil, "nobody knows: no name")
    -- Runs: one goes on while you're back soon; another dungeon or hours later is a new one.
    local run, new = DB.RunFor(nil, "Test Deeps", 1000)
    t:ok(new and run.name == "Test Deeps", "the first time in: a new run")
    t:eq(select(2, DB.RunFor(run, "Test Deeps", 1000 + 600)), false, "back after ten minutes: the same run")
    t:ok(select(2, DB.RunFor(run, "Other Deeps", 1100)), "another dungeon: a new run")
    t:ok(select(2, DB.RunFor(run, "Test Deeps", 1000 + DB.RUN_GAP + 1)), "hours later: a new run")
    -- The order: boss 2 beaten before boss 1 comes first; one not beaten keeps the list's place after them.
    local order = {}
    t:ok(DB.Beat(run, order, 987654302, 1010), "beaten: learned")
    t:ok(not DB.Beat(run, order, 987654302, 1011), "its corpse again: not twice")
    DB.Beat(run, order, 987654301, 1020)
    local o = DB.Ordered(d.instances[1], order)
    t:eq(o[1].boss, b2, "the one you beat first is first")
    t:eq(o[2].boss, d.instances[1].bosses[1], "then the next")
    t:ok(o[3].place == nil and o[3].i == 3, "the one not beaten after them, in the list's place")
    -- A second run the other way round: a tie keeps the list's order.
    local run2 = DB.RunFor(nil, "Test Deeps", 9000)
    DB.Beat(run2, order, 987654301, 9001)
    DB.Beat(run2, order, 987654302, 9002)
    o = DB.Ordered(d.instances[1], order)
    t:eq(o[1].i, 1, "a tie (1.5 each): the list's order")
    t:eq(#DB.Ordered(d.instances[1], nil), 3, "nothing learned: every boss, as listed")
end)

ns:Register("test", "dungeon bosses: the drops that fit you come first, and say why", function(t)
    local DB = ns.dungeonBosses
    local up = DB.LootRow(1, { name = "Big Sword", quality = 3 }, { canUse = true, diffs = { dps = 4, heal = -1, tank = 0 } }, nil, 0, "dps")
    t:ok(up.loaded and up.gain == 4, "better for the spec you level as: an upgrade")
    local down = DB.LootRow(2, { name = "Small Sword" }, { canUse = true, diffs = { dps = -2 } }, nil, 0, "dps")
    t:eq(down.gain, nil, "worse: no upgrade")
    t:ok(down.diffs ~= nil, "but its spec marks are kept")
    local cant = DB.LootRow(3, { name = "Plate" }, { canUse = false }, nil, 0, "dps")
    t:eq(cant.diffs, nil, "gear you can't wear: no marks")
    local quest = DB.LootRow(4, { name = "Head" }, nil, { quest = "The Head", inLog = true }, 2, "dps")
    t:ok(quest.quest == "The Head" and quest.inLog and quest.have == 2, "a quest of yours needs it, and you carry 2")
    local later = DB.LootRow(5, nil, nil, { quest = "Later Quest", inLog = false }, 0, "dps")
    t:ok(not later.loaded and later.name == nil, "not sent by the game yet: loading")
    local rows = DB.SortLoot({ down, later, quest, up, cant })
    t:eq(rows[1], up, "the upgrade first")
    t:eq(rows[2], quest, "then what a quest in your log needs")
    t:eq(rows[3], later, "then a quest you can take soon")
    t:eq(rows[4], down, "then the rest as listed")
    t:ok(DB.RowNote(quest):find("Quest", 1, true) and DB.RowNote(quest):find("2 in bags", 1, true), "the row says Quest and how many you carry")
    local tips = DB.TipLines(up, "Feral")
    t:ok(tips[1] and tips[1]:find("+4.0 for Feral", 1, true), "the tooltip says by how much: " .. tostring(tips[1]))
    local odd = DB.LootRow(6, { name = "Odd" }, nil, nil, 0, "dps", 3)
    odd.notListed = true
    t:ok(table.concat(DB.TipLines(odd), " "):find("dropped it for you 3 times", 1, true), "a drop the list didn't have: the game's count")
    t:ok(DB.RowNote(odd):find("dropped for you", 1, true), "and the row says so")
    -- The list's lines.
    t:ok(DB.Lines(nil, "Elsewhere")[1].text:find("no list of Elsewhere", 1, true), "no list for a dungeon: said")
    local built = { bosses = {
        { name = "First", place = 1, rows = { up } },
        { name = nil, rows = {} },
    } }
    local lines = DB.Lines(built, "Test Deeps")
    t:ok(lines[1].kind == "head" and lines[1].text:find("1 of 2 learned", 1, true), "the order learned so far: " .. tostring(lines[1].text))
    t:eq(lines[2].text, "1. First", "the boss, numbered")
    t:eq(lines[3].kind, "cols", "a header over its drops (0.35.874)")
    t:eq(lines[4].row, up, "its drop under it")
    t:ok(lines[5].kind == "head" and lines[5].text:find("Not beaten yet", 1, true), "then the ones not beaten yet")
    t:ok(lines[6].text:find("can't name yet", 1, true), "one with no name yet says so")
    t:ok(lines[7].kind == "none", "one with no drops says so")
end)

ns:Register("test", "dungeon bosses: a boss beaten counts once a run, kept for the account", function(t)
    local DB = ns.dungeonBosses
    with(ns.db, "dungeonBosses", {}, function()
        with(ns.db, "bossRun", {}, function()
            DB.Beaten("Test Deeps", INST, 987654302)
            DB.Beaten("Test Deeps", INST, 987654302)
            DB.Beaten("Test Deeps", INST, 987654301)
            local cur = ns.db.bossRun.cur
            t:ok(cur and cur.name == "Test Deeps" and #cur.kills == 2, "two bosses this run, the first not twice")
            local o = DB.Store().order[INST]
            t:ok(o and o[987654302].s == 1 and o[987654301].s == 2, "their places in the run")
            t:ok(pcall(ns.dungeonMap.BossLines), "the diagnostics lines are made")
            local lines = ns.dungeonMap.BossLines()
            t:ok(lines[1]:find("bosses and loot", 1, true) and lines[3] and lines[3]:find("Test Deeps", 1, true), "they say the run: " .. tostring(lines[3]))
        end)
    end)
end)

ns:Register("test", "click: Flow Dungeon Map lists the bosses and their drops beside the picture", function(t)
    local DB, DA, DM = ns.dungeonBosses, ns.dungeonArt, ns.dungeonMap
    local wasShown = DM._Frame() and DM._Frame():IsShown()
    local art = function(name, fl) return name == "Test Deeps" and DA.MapOf({ name = name, base = "TestDeeps", floors = { 1 } }, fl) or nil end
    local inst = data().instances[1]
    local read = function(id, boss, role) return DB.LootRow(id, { name = "Item " .. id, quality = 2 }, nil, nil, 0, role) end
    -- (0.35.938) Your own "upgrades only" tick is put aside: with it on, the made-up drops (no upgrade for
    -- anyone) were all left out, and the test read 0 drops for 3 (it failed on the player who had ticked it).
    with(DB.View(), "upOnly", nil, function()
    with(DA, "ArtFor", art, function()
        with(DB, "InstanceOf", function(name) if name == "Test Deeps" then return inst, "met" end end, function()
            -- (A fresh view: a saved "Upgrades only" would hide these stubbed drops, which judge as no gain.)
            with(ns.db, "bossView", {}, function() with(DB, "ReadItem", read, function()
                local ok, err = pcall(DM.ShowMap, DM, "Test Deeps", nil)
                t:ok(ok, "drawn (" .. tostring(err) .. ")")
                local f = DM._Frame()
                if not f then return end
                t:ok(f.bossScroll and f.bossScroll:IsShown(), "the list is beside the picture")
                local rows, items, bosses = f.bossRows or {}, 0, 0
                local itemRow
                for _, r in ipairs(rows) do
                    if r:IsShown() and r.item then items = items + 1; itemRow = itemRow or r end
                    if r:IsShown() and r.boss then bosses = bosses + 1 end
                end
                t:eq(bosses, 3, "three bosses")
                t:eq(items, 3, "three drops")
                t:ok(itemRow and itemRow.text:GetText():find("Item 10", 1, true), "a drop by its name")
                if itemRow then
                    t:ok(pcall(itemRow:GetScript("OnEnter"), itemRow), "pointing at a drop runs")
                    t:ok(pcall(itemRow:GetScript("OnClick"), itemRow, "LeftButton"), "clicking one runs")
                    pcall(itemRow:GetScript("OnLeave"), itemRow)
                end
                t:ok(f.note:GetText():find("listed at the right", 1, true), "the words say where the bosses are")
                pcall(f.closeButton:GetScript("OnClick"), f.closeButton)
            end) end)
        end)
    end)
    end)
    if wasShown then pcall(DM.Show, DM) end
end)
