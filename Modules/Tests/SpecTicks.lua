-- Self-tests for "Judge the drops for" as tick boxes (0.35.962: Nav/DungeonBosses.lua). Same harness as
-- Modules/Tests.lua; nothing of the game's is stood in for, and the saved table they touch is put back.
--
-- "The Judge the drops for should allow the user to check boxes for each spec in case they play more than 1."

local _, ns = ...

ns:Register("test", "boss tables: a drop is an upgrade when it's one for any spec ticked", function(t)
    local DB = ns.dungeonBosses
    local diffs = { dps = 12, tank = -2, heal = 4 }
    local both = { dps = true, heal = true }
    local g, at = DB.GainFor(diffs, both)
    t:ok(g == 12 and at == "dps", "the best of the specs ticked")
    t:eq(DB.GainFor(diffs, { tank = true }), nil, "ticked only where it's worse: no upgrade")
    g, at = DB.GainFor(diffs, { tank = true, heal = true })
    t:ok(g == 4 and at == "heal", "better for one of two ticked: an upgrade, and whose")
    local gains = DB.Gains(diffs, both)
    t:ok(#gains == 2 and gains[1].role == "dps" and gains[2].role == "heal", "each spec it's better for, the biggest first")
    t:eq(#DB.Gains(diffs, "tank"), 0, "none for a spec it's worse for")
    local names = { dps = "Feral (Cat)", tank = "Feral (Bear)", heal = "Restoration" }
    local nameOf = function(r) return names[r] end
    t:eq(DB.GainWords(gains, nameOf), "+12.0 Feral (Cat), +4.0 Restoration", "said for which spec")
    t:eq(DB.ShortName("dps", nameOf), "Cat", "a short name for a line")
    t:eq(DB.ShortName("heal", nameOf), "Restoration", "or the whole one")
    local row = DB.LootRow(1, { name = "X" }, { canUse = true, diffs = diffs }, nil, 0, both)
    t:ok(row.gain == 12 and #row.gains == 2, "the row carries both")
    local text = DB.UpText(row, both, nil, function(r) return DB.ShortName(r, nameOf) end)
    t:ok(text:find("+12.0", 1, true) and text:find("Cat", 1, true) and text:find("+4.0", 1, true) and text:find("Restoration", 1, true), "the column names each: " .. text)
    text = DB.UpText(row, both, function(r) return "<" .. r .. ">" end)
    t:ok(text:find("<dps> ", 1, true) and text:find("<heal> ", 1, true), "or shows each spec's icon: " .. text)
    t:ok(DB.UpText({ diffs = diffs }, { dps = true }):find("+12.0", 1, true), "one tick: as one spec")
    t:ok(DB.UpText({ diffs = { dps = -3, tank = -1 } }, { dps = true, tank = true }):find("-1.0", 1, true), "better for none: the nearest")
    local tips = DB.TipLines(row, nil, nameOf)
    t:ok(tips[1] and tips[1]:find("+12.0 for Feral (Cat), +4.0 for Restoration", 1, true), "the tooltip too: " .. tostring(tips[1]))
    -- Upgrades only goes by the same rule.
    local built = { bosses = { { name = "B", rows = { row, DB.LootRow(2, { name = "Y" }, { canUse = true, diffs = { dps = -1, heal = -1, tank = 9 } }, nil, 0, both) } } } }
    local shown = 0
    for _, l in ipairs(DB.Lines(built, "Test", { upOnly = true })) do if l.kind == "item" then shown = shown + 1 end end
    t:eq(shown, 1, "Upgrades only: what's better for a ticked spec, nothing else")
    -- The ticks.
    local set = DB.RolesFrom({}, nil, "heal")
    t:ok(set.heal and not set.dps, "nothing ticked yet: the spec Flow plays you as")
    set = DB.RolesFrom({ role = "tank" }, nil, "dps")
    t:ok(set.tank and not set.dps, "the one picked before is the one ticked")
    set = DB.RolesFrom({ role = "any" }, { dps = true, heal = true }, "dps")
    t:ok(set.dps and set.heal and not set.tank, "\"any\" from before: every spec your class has")
    set = DB.RolesFrom({ roles = { dps = true, heal = true } }, nil, "dps")
    t:ok(set.dps and set.heal, "the ticks as saved")
    local s2, changed = DB.Ticked({ dps = true }, "heal")
    t:ok(changed and s2.dps and s2.heal, "ticking adds a spec")
    s2, changed = DB.Ticked(s2, "dps")
    t:ok(changed and s2.heal and not s2.dps, "unticking takes one away")
    s2, changed = DB.Ticked(s2, "heal")
    t:ok(not changed and s2.heal, "the last tick stays")
end)

ns:Register("test", "click: ticking and unticking the specs the drops are judged for", function(t)
    local DB = ns.dungeonBosses
    local was = ns.db.bossView
    ns.db.bossView = { role = "dps", upOnly = was and was.upOnly }
    local ok, err = pcall(function()
        local specs = DB.Specs({ dps = { name = "Feral (Cat)" }, tank = { name = "Feral (Bear)" }, heal = { name = "Restoration" } })
        local function menu() return DB.SpecItems(specs, DB.ViewRoles(), DB.Toggle, function(r) return DB.ViewRoles()[r] end) end
        local items = menu()
        t:ok(items[2].checked and not items[3].checked and not items[4].checked, "at first: the one spec")
        t:ok(pcall(items[4].func), "a click on Restoration runs")
        t:ok(ns.db.bossView.roles and ns.db.bossView.roles.dps and ns.db.bossView.roles.heal, "both are ticked, kept for this character")
        pcall(items[4].refresh, items[4])
        t:eq(items[4].checked, true, "its row shows the tick with the menu still open")
        t:ok(type(DB.ViewRole()) == "table", "the drops are judged for both")
        t:ok(pcall(items[2].func), "a click on Feral (Cat) runs")
        t:ok(ns.db.bossView.roles.heal and not ns.db.bossView.roles.dps, "unticked")
        t:eq(DB.ViewRole(), "heal", "one left: judged for it alone")
        t:ok(pcall(items[4].func), "a click on the last tick runs")
        t:ok(ns.db.bossView.roles.heal == true, "and it stays ticked: one spec at least")
        local f = ns.dungeonMap and ns.dungeonMap._Frame and ns.dungeonMap._Frame()
        if f and f.bossSpec then t:ok(pcall(f.bossSpec:GetScript("OnClick"), f.bossSpec), "the For: button opens the menu"); pcall(ns.menu.Close, ns.menu) end
    end)
    ns.db.bossView = was
    t:ok(ok, "no error (" .. tostring(err) .. ")")
end)
