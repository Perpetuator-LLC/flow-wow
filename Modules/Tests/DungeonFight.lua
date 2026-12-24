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

local with = ns.tests.With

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

ns:Register("test", "boss fight card: your spec's drops first, other specs' faded, what the class can't use left out", function(t)
    local F = ns.bossFight
    local roles = { "dps", "tank" }
    local function item(id, usable, diffs, extra)
        local r = { id = id, name = "Item" .. id, loaded = true, quality = 3, usable = usable, roleDiffs = diffs }
        for k, v in pairs(extra or {}) do r[k] = v end
        return r
    end
    local mineRow = item(1, true, { dps = 3, tank = 0.2 })
    local otherRow = item(2, true, { dps = 0.1, tank = 4 })
    local closeRow = item(3, true, { dps = 2, tank = 2.3 })
    local noRow = item(4, false, nil)
    local trainRow = item(5, true, { dps = 1, tank = 0 })
    local plainRow = { id = 6, name = "Recipe", loaded = true }
    local loadingRow = { id = 7, loaded = false }
    t:eq(F.Classify(mineRow, "dps", roles), "mine", "better for your spec: yours")
    local kind, at = F.Classify(otherRow, "dps", roles)
    t:eq(kind, "other", "clearly better for another spec: faded")
    t:eq(at, "tank", "and it says which spec")
    t:eq(F.Classify(closeRow, "dps", roles), "mine", "within the 'better' step of the other spec: still yours")
    t:eq(F.Classify(noRow, "dps", roles), "no", "a class that can never use it: not shown")
    t:eq(F.Classify(trainRow, "dps", roles), "mine", "a weapon to train for is the class's")
    t:eq(F.Classify(plainRow, "dps", roles), "mine", "not gear: not judged out")
    t:eq(F.Classify(loadingRow, "dps", roles), "mine", "not loaded yet: not judged out")
    t:eq(F.Classify(otherRow, "tank", roles), "mine", "the same item for a tank is hers")
    t:eq(F.Classify(otherRow, "dps", { "dps" }), "mine", "a role the class has no spec for isn't compared")

    local entry = { name = "Boss", rows = { otherRow, noRow, mineRow, plainRow } }
    local title, items, _, hidden = F.Card(entry, "dps", roles, 8, function(r) return r == "tank" and "Protection" or r end)
    t:eq(title, "Boss", "the title")
    t:eq(#items, 3, "the class's three, not the fourth")
    t:eq(hidden, 1, "one the class can't use, counted and not shown")
    t:ok(items[1].text:find("Item1", 1, true) and not items[1].faded, "your spec's first, full strength")
    t:ok(not items[2].faded, "all of yours before any other spec's")
    t:ok(items[3].faded and items[3].text:find("Item2", 1, true), "another spec's last, faded")
    t:ok(items[3].text:find("Protection", 1, true), "named for its spec: " .. items[3].text)
    local _, cut, left = F.Card(entry, "dps", roles, 1)
    t:eq(#cut, 1, "cut to the most")
    t:eq(left, 2, "the rest counted")
    t:eq(select(1, F.Card({ name = "B", rows = { noRow } }, "dps", roles)), "B", "a boss with only unusable drops still has a title")
    t:eq(#select(2, F.Card({ name = "B", rows = { noRow } }, "dps", roles)), 0, "and no lines (no card)")

    -- what the card judges by, on a row as the list builds it
    local DB = ns.dungeonBosses
    local trained = DB.LootRow(9, { name = "Sword", quality = 3 }, { canUse = false, needsTraining = true, diffs = { dps = 2 } })
    t:ok(trained.usable == true and trained.diffs == nil and trained.roleDiffs.dps == 2, "a weapon to train for: usable, its score kept")
    local never = DB.LootRow(10, { name = "Plate", quality = 3 }, { canUse = false, diffs = { dps = 2 } })
    t:eq(never.usable, false, "armour the class never wears: not usable")
    t:eq(DB.LootRow(11, { name = "Recipe" }).usable, nil, "not gear: not judged")
    local _, card = F.Card({ name = "B", rows = { trained } }, "dps", roles)
    t:ok(card[1] and card[1].text:find("+2.0", 1, true), "and the card shows that score")

    local r = F.RolesOf({ dps = { name = "Arms" }, tank = { name = "Protection" } })
    t:eq(#r, 2, "a class's roles are the ones it names a spec for")
    t:eq(#F.RolesOf(nil), 3, "no class data: all three")

    -- the fallback: which boss a fight is with
    local built = { bosses = {
        { name = "Edwin VanCleef", boss = { e = 594, npcs = { 639 } }, rows = { mineRow } },
        { name = "Cookie", boss = { npcs = { 645 } }, rows = { mineRow } },
    } }
    t:eq(F.FindByNpc(built, 645).name, "Cookie", "a boss by its creature number")
    t:eq(F.FindByNpc(built, 1), nil, "an unknown creature: none")
    t:eq(F.FindByNpc(built, nil), nil, "no creature: none")
    t:eq(F.FightWith(built, { { npc = 639 } }, true).name, "Edwin VanCleef", "in combat with a boss target: its card")
    t:eq(F.FightWith(built, { { name = "cookie" } }, true).name, "Cookie", "else by its name")
    t:eq(F.FightWith(built, { { npc = 639 } }, false), nil, "out of combat: no card")
    t:eq(F.FightWith(built, { { npc = 639, dead = true } }, true), nil, "the boss dead: no card")
    t:eq(F.FightWith(built, { { npc = 1, name = "Defias Pillager" } }, true), nil, "a target that isn't a boss: no card")
    t:eq(F.FightWith(built, { { npc = 1 }, { npc = 645 } }, true).name, "Cookie", "a boss on a boss frame counts when the target isn't one")
    t:eq(F.FightWith(nil, { { npc = 639 } }, true), nil, "no list: no card")
end)

ns:Register("test", "click: the class-only boss drops tick: off until ticked", function(t)
    local F = ns.bossFight
    ns.db.settings = ns.db.settings or {}
    local was = ns.db.settings.bossFightMine
    local def
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == F.MINE_LABEL then def = d end end
    t:ok(def and def.get and def.set, "the tick is in Flow Settings")
    if def and def.get and def.set then
        ns.db.settings.bossFightMine = nil
        t:eq(def.get(), false, "off as it comes")
        t:ok(pcall(def.set, true) and F.Mine(), "a click ticks it")
        t:ok(pcall(def.set, false) and not F.Mine(), "a click unticks it")
    end
    ns.db.settings.bossFightMine = was
end)

ns:Register("test", "boss drops: with several of your specs ticked, a drop for any of them is yours", function(t)
    local F = ns.bossFight
    local roles = { "dps", "tank", "heal" }
    local row = { id = 1, name = "Staff", loaded = true, usable = true, roleDiffs = { dps = 0.1, tank = 0, heal = 4 } }
    t:eq(F.Classify(row, "dps", roles), "other", "only damage ticked: a healer's staff is another spec's")
    t:eq(F.Classify(row, { dps = true, heal = true }, roles), "mine", "damage and healing ticked: yours")
    local kind, at = F.Classify({ id = 2, loaded = true, usable = true, roleDiffs = { dps = 0.1, tank = 5, heal = 0.2 } }, { dps = true, heal = true }, roles)
    t:ok(kind == "other" and at == "tank", "and what only the third wants is still faded, named for it")
end)

-- (26.52.28, review of pull request 80) What the panel does from one event to the next, with Flow's own reads stood in for.
ns:Register("test", "boss drops: a target brings the panel up only when ticked, in a fight, in a dungeon; and the fight's end takes it away", function(t)
    local F, DM, DB = ns.bossFight, ns.dungeonMap, ns.dungeonBosses
    ns.db.settings = ns.db.settings or {}
    local wasOn, wasMine = ns.db.settings.bossFightLoot, ns.db.settings.bossFightMine
    ns.db.settings.bossFightMine = nil
    local vc, cookie = { e = 594, npcs = { 639 } }, { e = 595, npcs = { 645 } }
    local fight, inside, units, running = false, "The Deadmines", {}, false
    local built, asked = 0, 0
    local function list(want)
        local out = { role = "dps", bosses = {} }
        for _, b in ipairs({ { name = "Edwin VanCleef", boss = vc }, { name = "Cookie", boss = cookie } }) do
            if not want or want(b.boss, b.name) then
                out.bosses[#out.bosses + 1] = { name = b.name, boss = b.boss, rows = { { id = 1, name = "Cape", loaded = true, quality = 3 } } }
            end
        end
        return out
    end
    F.Hide()
    F.Forget()
    local ok, err = pcall(function()
        with(F, "InFight", function() return fight end, function()
        with(F, "Units", function() asked = asked + 1 return units end, function()
        with(F, "Running", function() return running end, function()
        with(DM, "Inside", function() return inside end, function()
        with(DB, "Names", function() return list() end, function()
        with(DB, "Build", function(_, _, want)
            built = built + 1
            local out = list(want)
            t:ok(want and #out.bosses == 1, "only the one boss's drops are read, not the dungeon's")
            return out
        end, function()
            ns.db.settings.bossFightLoot = nil
            fight, units = true, { { npc = 639 } }
            F.Poll()
            t:ok(asked == 0 and built == 0 and not F.Shown(), "unticked: no unit is asked about and nothing is read")
            ns.db.settings.bossFightLoot = true
            fight = false; F.Poll()
            t:ok(asked == 0 and not F.Shown(), "out of a fight: nothing")
            fight, inside = true, nil; F.Poll()
            t:ok(asked == 0 and not F.Shown(), "outside a dungeon: nothing")
            inside, units = "The Deadmines", { { npc = 1, name = "Defias Pillager" } }
            F.Poll()
            t:ok(built == 0 and not F.Shown(), "a pull of something else: no drops are read")
            units = { { npc = 639 } }
            F.Poll()
            t:ok(F.Shown() and built == 1, "the boss targeted: its panel")
            F.Poll()
            t:eq(built, 1, "still that boss: not read again")
            units = { {} }
            F.Poll()
            t:ok(F.Shown(), "a target the game hides: what's up stays")
            units = { { npc = 1, name = "Defias Pillager" } }
            F.Poll()
            t:ok(not F.Shown(), "another target: it goes")
            units = { { npc = 639 } }; F.Poll()
            units = { { npc = 639, dead = true } }; F.Poll()
            t:ok(not F.Shown(), "the boss dead: it goes")
            units = { { npc = 639 } }; F.Poll()
            t:ok(F.Shown(), "(up again)")
            F.FightOver()
            t:ok(not F.Shown() and F.state.by == nil, "your fight over: it goes")
            -- The encounter's own.
            t:ok(F.Show(595, "Cookie") and F.state.by == "encounter", "an encounter's panel")
            units = { { npc = 639 } }; F.Poll()
            t:ok(F.state.by == "encounter" and F.state.key == 595, "a target doesn't change it")
            running = true; F.FightOver()
            t:ok(F.Shown(), "you left the fight, the encounter goes on: it stays")
            running = nil; F.FightOver()
            t:ok(F.Shown(), "the game doesn't say: it stays for the end event, as before")
            running = false; F.FightOver()
            t:ok(not F.Shown(), "no encounter running: it goes, end event or not")
        end)
        end)
        end)
        end)
        end)
        end)
    end)
    F.Hide()
    F.Forget()   -- (the made-up names)
    ns.db.settings.bossFightLoot, ns.db.settings.bossFightMine = wasOn, wasMine
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)
