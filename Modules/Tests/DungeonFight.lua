-- Self-tests for the dungeon visit words (Nav/DungeonVisit.lua) and the boss fight panel's words
-- (Nav/BossFight.lua). Same harness as Modules/Tests.lua; only Flow's own pure functions are used, never
-- the game's frames or events.

local _, ns = ...

ns:Register("test", "dungeon visit: the run's time, the last run's line, and the bosses beaten this visit", function(t)
    local V = ns.dungeonVisit
    t:eq(V.TimeText(45), "45 seconds", "under a minute: seconds")
    t:eq(V.TimeText(60), "1 minute", "one minute")
    t:eq(V.TimeText(32 * 60), "32 minutes", "minutes")
    t:eq(V.TimeText(3600), "1 hour", "one hour")
    t:eq(V.TimeText(3600 + 5 * 60), "1 hour 5 minutes", "an hour and minutes")
    t:eq(V.AgoText(1000, 1000 + 3 * 86400 + 5), "3 days ago", "days ago")
    t:eq(V.AgoText(1000, 1100), "today", "today")
    t:eq(V.AgoText(1000, 1000 + 86400), "yesterday", "yesterday")
    local line = V.LastLine({ secs = 32 * 60, kills = 3, at = 0 }, 2 * 86400)
    t:eq(line, "Last run here: 32 minutes, 3 bosses, 2 days ago", "the last run in words")
    t:ok(V.LastLine({ secs = 10, kills = 0, at = 0 }, 5) == nil, "a door and back out is not a run")
    t:ok(V.LastLine(nil, 5) == nil, "no run: no line")
    t:ok(not V.LastLine({ secs = 600, kills = 0, at = 0 }, 5):find("boss", 1, true), "no boss beaten: none named")
    t:eq(V.KillLine({ "A", "B" }, 8), "Bosses beaten this visit: A, B (2 of 8)", "kills so far, of how many")
    t:eq(V.KillLine({ "A" }, nil), "Bosses beaten this visit: A", "the total unknown: left out")
    t:ok(V.KillLine({}, 8) == nil, "none beaten: no line")

    -- Visits: a short step outside is the same run; a long one is a new run and the old one is kept.
    local cur = V.Step(nil, "Deadmines", 1000)
    t:eq(cur.name, "Deadmines", "a visit starts")
    t:ok(V.Beat(cur, "Rhahk'Zor"), "a boss beaten")
    t:ok(not V.Beat(cur, "Rhahk'Zor"), "the same boss twice counts once")
    t:ok(not V.Beat(cur, ""), "no name: nothing")
    local again, ended = V.Step(cur, "Deadmines", 1000 + 600)
    t:ok(again == cur and ended == nil, "back within the grace: the same run")
    local nxt, done = V.Step(cur, "Deadmines", 1600 + V.VISIT_GRACE + 1)
    t:ok(nxt ~= cur and done ~= nil, "back after a long time: a new run, the old one ended")
    t:eq(done.secs, 600, "the old run's length is start to last seen")
    t:eq(done.kills, 1, "and its bosses")
    local _, other = V.Step({ name = "Deadmines", start = 0, seen = 30, kills = {} }, "Wailing Caverns", 40)
    t:ok(other == nil, "another dungeon after a visit under two minutes: nothing kept")
    t:ok(V.Close(nil) == nil, "no visit: nothing to close")
end)

ns:Register("test", "boss fight panel: the boss is found by its encounter number or name, and the lines say upgrades", function(t)
    local F, DB = ns.bossFight, ns.dungeonBosses
    local built = { role = "dps", bosses = {
        { name = "Edwin VanCleef", boss = { e = 594 }, rows = { { id = 1, name = "Cape", loaded = true, quality = 3, gain = 2.5, diffs = { dps = 2.5 } },
            { id = 2, loaded = false }, { id = 3, name = "Ring", loaded = true, quality = 2, have = 2 } } },
        { name = "The Lich King", boss = { e = 1 }, rows = {} },
    } }
    t:eq(F.Find(built, 594, nil).name, "Edwin VanCleef", "found by its encounter number")
    t:eq(F.Find(built, 99999, "edwin vancleef").name, "Edwin VanCleef", "else by its name")
    t:eq(F.Find(built, 1, nil).name, "The Lich King", "a boss with no drops is still found")
    t:eq(F.Find(built, 5, "Nobody"), nil, "an unknown boss: nothing")
    t:eq(F.Find(nil, 594, nil), nil, "no list: nothing")
    local title, lines, more = F.Lines(built.bosses[1], "dps", 2)
    t:eq(title, "Edwin VanCleef", "the title is the boss")
    t:eq(#lines, 2, "the lines are cut to the most")
    t:eq(more, 1, "and the rest is counted")
    t:ok(lines[1]:find("Cape", 1, true) and lines[1]:find("+2.5", 1, true), "an upgrade shows how much better: " .. lines[1])
    t:ok(lines[2]:find("Loading...", 1, true), "an item the game hasn't sent yet says so")
    local _, all = F.Lines(built.bosses[1], "dps")
    t:ok(all[3]:find("2 in bags", 1, true), "what you carry is said: " .. all[3])
    t:eq(select(1, F.Lines(nil, "dps")), nil, "no boss: no panel")
    t:ok(DB.UpText ~= nil, "it reads the dungeon map's own upgrade words")
end)

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- (0.35.898, review of pull request 60) The setting is filed under Loot and selling and starts off; the panel is a
-- Flow window named Flow Boss Drops, with the theme's title bar, and goes away when the fight ends.
ns:Register("test", "click: the boss drops setting, and Flow Boss Drops opens as a Flow window", function(t)
    local F, DM, DB = ns.bossFight, ns.dungeonMap, ns.dungeonBosses
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.get == F.On then def = d end
    end
    t:ok(def ~= nil, "the setting is there")
    if not def then return end
    t:eq(def.group, "loot", "in Loot and selling")
    t:eq(def.topic, "gear.loot", "filed under Loot")
    local was = ns.db.settings and ns.db.settings.bossFightLoot
    local ok = pcall(def.set, false)
    t:ok(ok and not F.On(), "unticked: off")
    t:ok(F.Show(594, "Edwin VanCleef") == false, "off: no panel")
    pcall(def.set, true)
    t:ok(F.On(), "ticked: on")
    local built = { role = "dps", bosses = { { name = "Edwin VanCleef", boss = { e = 594 },
        rows = { { id = 1, name = "Cape", loaded = true, quality = 3 } } } } }
    local shown
    with(DM, "Inside", function() return "The Deadmines" end, function()
        with(DB, "Build", function() return built end, function() shown = F.Show(594, nil) end)
    end)
    t:ok(shown and F.Shown(), "a pull of a boss Flow knows shows the panel")
    local f = _G.FlowBossFight
    t:ok(f and f.head and f.head.flowTitleBar, "with the theme's title bar")
    t:ok(f and tostring(f.title:GetText()):find("^Flow Boss Drops") ~= nil, "named Flow Boss Drops")
    t:ok(f and not f:IsMouseEnabled(), "look only: it takes no clicks")
    F.Hide()
    t:ok(not F.Shown(), "the fight's end hides it")
    if ns.db.settings then ns.db.settings.bossFightLoot = was end
end)
