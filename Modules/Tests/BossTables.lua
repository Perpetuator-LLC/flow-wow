-- Self-tests for Flow Dungeon Map's boss tables (0.35.874): each boss's drops in columns under it, judged
-- for a spec you pick, "Upgrades only", drop chances learned from what you loot, and each boss's note
-- (BossNotes.lua: copied, said in your group's chat, edited). Same harness as Modules/Tests.lua; anything
-- they touch is put back, and only Flow's own functions are stood in for, never the game's.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "boss tables: the upgrade column follows the spec, drop chances are never made up", function(t)
    local DB = ns.dungeonBosses
    local diffs = { dps = 3, tank = -2, heal = 0.2 }
    t:eq(DB.GainFor(diffs, "dps"), 3, "better for damage")
    t:eq(DB.GainFor(diffs, "tank"), nil, "worse for the tank: no upgrade")
    local g, at = DB.GainFor({ dps = 1, tank = 4, heal = -1 }, "any")
    t:ok(g == 4 and at == "tank", "any spec: the best of them, and whose")
    t:ok(DB.UpText({ diffs = diffs }, "dps"):find("+3.0", 1, true), "the column says how much better: " .. DB.UpText({ diffs = diffs }, "dps"))
    t:ok(DB.UpText({ diffs = diffs }, "tank"):find("-2.0", 1, true), "and how much worse")
    t:ok(DB.UpText({ diffs = diffs }, "heal"):find("=", 1, true), "about the same: =")
    t:eq(DB.UpText({}, "dps"), "", "not gear for you: nothing")
    t:ok(DB.UpText({ diffs = { dps = 1, tank = 4 }, gain = 4, gainRole = "tank" }, "any", function(r) return "<" .. r .. ">" end):find("<tank> ", 1, true),
        "any spec: the best one's icon before it")
    -- Drop chances.
    t:eq(DB.DropText(nil, nil), "-", "nothing looted: -")
    t:eq(DB.DropText(0, 0), "-", "no corpse looted: - (never 0%)")
    local text, said = DB.DropText(2, 5, 10)
    t:eq(text, "2 of 5", "too few to say a share: the count")
    t:ok(said and said:find("2 of the 5 times", 1, true), "the tooltip says it in words: " .. tostring(said))
    t:eq(DB.DropText(4, 10, 10), "40%", "enough looted: a share")
    t:eq(DB.DropText(1, 200, 10), "<1%", "rare: under 1%")
    t:eq(DB.DropText(0, 12, 10), "0%", "never dropped in 12: 0%")
    -- The slot column.
    local names = { INVTYPE_HAND = "Hands", INVTYPE_FINGER = "Finger", INVTYPE_2HWEAPON = "Two-Hand" }
    local sn = function(loc) return names[loc] end
    t:eq(DB.SlotText("INVTYPE_HAND", "Armor", "Leather", 4, sn), "Leather Hands", "armour: its kind and slot")
    t:eq(DB.SlotText("INVTYPE_FINGER", "Armor", "Miscellaneous", 4, sn), "Finger", "a ring: its slot")
    t:eq(DB.SlotText("INVTYPE_2HWEAPON", "Weapon", "Two-Handed Maces", 2, sn), "Two-Handed Maces", "a weapon: its kind")
    t:eq(DB.SlotText("", "Recipe", "Leatherworking", 9, sn), "Recipe", "a pattern: Recipe")
    t:eq(DB.SlotText("", "Container", "Bag", 1, sn), "Bag", "a bag: Bag")
    -- The specs to pick from: the class's, then any.
    local specs = DB.Specs({ dps = { name = "Feral (Cat)" }, heal = { name = "Restoration" }, tank = { name = "Feral (Bear)" } })
    t:eq(#specs, 4, "a druid: three specs and any")
    t:ok(specs[1].name == "Feral (Cat)" and specs[2].name == "Feral (Bear)" and specs[3].name == "Restoration" and specs[4].role == "any", "damage, tank, healer, any")
    local plain = DB.Specs(nil, function(r) return ns.ROLE_LABEL[r] end)
    t:ok(#plain == 4 and plain[1].name == "DPS", "a class Flow has no data for: the plain roles")
    local picked
    local items = DB.SpecItems(specs, "tank", function(r) picked = r end)
    t:ok(#items == 4 and items[3].checked and not items[3].radio and items[3].stay and items[3].text == "Feral (Bear)", "a tick box a spec, the one judged for ticked (0.35.962)")
    t:ok(pcall(items[4].func), "ticking another runs")
    t:eq(picked, "heal", "and it's that spec")
end)

ns:Register("test", "boss tables: drops sit indented under their boss, and Upgrades only hides the rest", function(t)
    local DB = ns.dungeonBosses
    local up = { id = 1, gain = 2, diffs = { dps = 2 } }
    local down = { id = 2, diffs = { dps = -1 } }
    local built = { bosses = {
        { name = "First", rows = { up, down }, note = "Burn it." },
        { name = "Second", rows = { down } },
    } }
    local lines = DB.Lines(built, "Test Deeps", { spec = "Feral (Cat)" })
    t:eq(lines[2].kind, "boss", "the boss")
    t:ok(lines[3].kind == "note" and lines[3].text == "Burn it.", "its note under its name")
    t:eq(lines[4].kind, "cols", "then its table's header")
    t:ok(lines[5].row == up and lines[6].row == down, "then its drops")
    lines = DB.Lines(built, "Test Deeps", { upOnly = true, spec = "Feral (Cat)" })
    local items, nothing = 0, nil
    for _, l in ipairs(lines) do
        if l.kind == "item" then items = items + 1 end
        if l.kind == "none" and l.text:find("nothing better for Feral (Cat)", 1, true) then nothing = l end
    end
    t:eq(items, 1, "Upgrades only: only the upgrade is left")
    t:ok(nothing ~= nil, "a boss with none says so, for the spec")
end)

ns:Register("test", "boss notes: Flow's own, yours instead, and never one filed under another boss", function(t)
    local BN = ns.bossNotes
    local notes = function(npc) return npc == 11 and { name = "Old Shark", text = "A shark." } or nil end
    local boss = { npcs = { 11, 12 } }
    local text, src = BN.NoteOf(boss, "Old Shark", notes, {})
    t:ok(text == "A shark." and src == "flow", "Flow's note")
    text = BN.NoteOf(boss, nil, notes, {})
    t:ok(text == "A shark.", "no name known yet: still shown")
    local _, _, why = BN.NoteOf(boss, "Someone Else", notes, {})
    t:eq(why, "mismatch", "the game calls the boss something else: not shown")
    text, src = BN.NoteOf(boss, "Old Shark", notes, { [12] = "My words." })
    t:ok(text == "My words." and src == "yours", "your edit wins")
    t:eq(BN.NoteOf({ npcs = { 99 } }, "X", notes, {}), nil, "no note: none")
    -- Every note Flow ships: short, for a boss of the loot list, at most three sentences.
    local bosses = {}
    for _, inst in ipairs(ns.BossLootData and ns.BossLootData.instances or {}) do
        for _, b in ipairs(inst.bosses or {}) do for _, npc in ipairs(b.npcs or {}) do bosses[npc] = true end end
    end
    local n, bad = 0, {}
    for npc, nt in ns:Each("bossNote") do
        n = n + 1
        local _, stops = nt.text:gsub("[%.!?] ", "")
        if not bosses[npc] or stops + 1 > 3 or #nt.text > 330 or not nt.name then bad[#bad + 1] = tostring(npc) end
    end
    t:ok(n >= 100, "Flow has notes for the dungeons up to Maraudon: " .. n)
    t:eq(table.concat(bad, ", "), "", "every note is short and for a boss Flow lists")
end)

ns:Register("test", "boss notes: an edited note is saved for the account and Flow's words come back", function(t)
    local BN = ns.bossNotes
    with(ns.db, "bossNotes", {}, function()
        local boss = { npcs = { 4887 } }
        local flow = BN.Flow(4887)
        t:ok(flow and flow.name == "Ghamoo-ra", "Flow has a note for Ghamoo-ra")
        local text, src = BN.For(boss, "Ghamoo-ra")
        t:ok(text == flow.text and src == "flow", "Flow's words to start with")
        t:ok(BN.Save(boss, "  Turtle: use spells.  "), "saved")
        text, src = BN.For(boss, "Ghamoo-ra")
        t:ok(text == "Turtle: use spells." and src == "yours", "your words now, trimmed")
        t:eq(ns.db.bossNotes.edits[4887], "Turtle: use spells.", "kept in the account's saved data")
        BN.Reset(boss)
        t:eq(select(2, BN.For(boss, "Ghamoo-ra")), "flow", "Flow's words again")
        BN.Save(boss, flow.text)
        t:eq(ns.db.bossNotes.edits[4887], nil, "saving Flow's own words isn't an edit")
    end)
end)

ns:Register("test", "boss notes: said in the right chat, in lines the chat takes, only on a click", function(t)
    local BN = ns.bossNotes
    t:eq(BN.Channel(true, true), "RAID", "in a raid: raid")
    t:eq(BN.Channel(false, true), "PARTY", "in a party: party")
    t:eq(BN.Channel(false, false), nil, "alone: nowhere")
    local long = string.rep("Burn the boss and step out of the fire. ", 12)
    local lines = BN.ChatLines(long, 250)
    local ok = #lines >= 2
    for _, l in ipairs(lines) do if #l > 250 then ok = false end end
    t:ok(ok, "a long note: several lines, none over 250 letters (" .. #lines .. ")")
    t:ok(lines[1]:sub(-1) == ".", "split between sentences: " .. lines[1]:sub(-12))
    t:eq(BN.ChatLines("A|cffff0000red|r note.")[1], "A/cffff0000red/r note.", "no game codes said")
    t:eq(BN.ChatLines("Keep 1.5 yards away. Then run.")[1], "Keep 1.5 yards away. Then run.", "a number with a stop stays whole")
    local said = {}
    with(BN, "SendChat", function(msg, ch) said[#said + 1] = { msg, ch } end, function()
        t:eq(BN.Send("Ghamoo-ra", "Use spells.", "PARTY"), 1, "one line said")
        t:ok(said[1] and said[1][1] == "Ghamoo-ra: Use spells." and said[1][2] == "PARTY", "to the party, with the boss's name")
        t:eq(BN.Send("Ghamoo-ra", "Use spells.", nil), BN.ChannelNow() and 1 or 0, "alone: nothing said")
    end)
    -- The menu: copy, say (greyed out alone), edit.
    local items = BN.MenuItems({ name = "Ghamoo-ra", note = "Use spells.", source = "flow" }, { send = nil }, {})
    local sendItem, editItem
    for _, it in ipairs(items) do
        if it.text and it.text:find("party chat", 1, true) then sendItem = it end
        if it.text == "Edit the note" then editItem = it end
    end
    t:ok(sendItem and sendItem.disabled, "alone: saying it is greyed out")
    t:ok(editItem ~= nil, "it can be edited")
    items = BN.MenuItems({ name = "X" }, { send = "PARTY" }, {})
    t:ok(items[2] and items[2].text:find("Write a note", 1, true), "no note: write one")
end)

-- A made-up dungeon for the clicks: two bosses, the first with three drops.
local INST = 987654330
local function data()
    return { id = INST, bosses = {
        { npcs = { 987654331 }, items = { 201, 202, 203 } },
        { npcs = { 987654332 }, items = { 204 } },
    } }
end
local DIFFS = { [201] = { dps = 3, tank = -2, heal = 0 }, [202] = { dps = -1, tank = -1, heal = -1 } }

ns:Register("test", "click: Flow Dungeon Map's boss tables: spec, Upgrades only, copy, party", function(t)
    local DB, DA, DM, BN = ns.dungeonBosses, ns.dungeonArt, ns.dungeonMap, ns.bossNotes
    local wasShown = DM._Frame() and DM._Frame():IsShown()
    local art = function(name, fl) return name == "Test Deeps" and DA.MapOf({ name = name, base = "TestDeeps", floors = { 1 } }, fl) or nil end
    local inst = data()
    local read = function(id, _, role)
        local cmp = DIFFS[id] and { canUse = true, diffs = DIFFS[id] } or nil
        return DB.LootRow(id, { name = "Item " .. id, quality = 2, slot = "Leather Hands" }, cmp, nil, 0, role)
    end
    local note = function(boss) if boss.npcs[1] == 987654331 then return "Burn it. Then run.", "flow" end end
    local channel = nil
    local said = {}
    local function rowsOf(f, test)
        local out = {}
        for _, r in ipairs(f.bossRows or {}) do if r:IsShown() and test(r) then out[#out + 1] = r end end
        return out
    end
    with(ns.db, "bossView", { role = "dps" }, function()
    with(DA, "ArtFor", art, function()
    with(DB, "InstanceOf", function(name) if name == "Test Deeps" then return inst, "met" end end, function()
    with(DB, "ReadItem", read, function()
    with(BN, "For", note, function()
    with(BN, "ChannelNow", function() return channel end, function()
    with(BN, "SendChat", function(msg, ch) said[#said + 1] = { msg, ch } end, function()
        local ok, err = pcall(DM.ShowMap, DM, "Test Deeps", nil)
        t:ok(ok, "drawn (" .. tostring(err) .. ")")
        local f = DM._Frame()
        if not f then return end
        -- Indented under the boss, with the columns.
        local items = rowsOf(f, function(r) return r.item ~= nil end)
        t:eq(#items, 4, "every drop listed")
        local first = items[1]
        local _, _, _, x = first.icon:GetPoint(1)
        t:near(x, DB.INDENT, 0.01, "a drop's icon is indented under its boss")  --(GetPoint can come back as 16.000001)
        local boss = rowsOf(f, function(r) return r.lineKind == "boss" end)[1]
        local _, _, _, bx = boss.icon:GetPoint(1)
        t:ok(bx < DB.INDENT, "the boss's isn't")
        t:eq(#rowsOf(f, function(r) return r.lineKind == "cols" end), 2, "a header over each boss's drops")
        t:ok(first.item.id == 201 and first.up:GetText():find("+3.0", 1, true), "the upgrade first, its column says by how much: " .. tostring(first.up:GetText()))
        t:ok(first.slot:GetText():find("Leather Hands", 1, true), "its slot")
        t:ok(first.bg:IsShown(), "an upgrade's line is lit")
        -- Another spec: the column follows.
        t:ok(f.bossSpec and pcall(f.bossSpec:GetScript("OnClick"), f.bossSpec), "the spec button opens its menu")
        pcall(ns.menu.Close, ns.menu)
        DB.Pick("tank")
        local r201
        for _, r in ipairs(rowsOf(f, function(r) return r.item ~= nil end)) do if r.item.id == 201 then r201 = r end end
        t:ok(r201 and r201.up:GetText():find("-2.0", 1, true), "for the tank it's worse: " .. tostring(r201 and r201.up:GetText()))
        t:ok(f.bossSpec:GetText():find("For:", 1, true), "the button says the spec: " .. tostring(f.bossSpec:GetText()))
        DB.Pick("dps")
        -- Upgrades only.
        f.bossUpOnly:SetChecked(true)
        pcall(f.bossUpOnly:GetScript("OnClick"), f.bossUpOnly)
        items = rowsOf(f, function(r) return r.item ~= nil end)
        t:ok(#items == 1 and items[1].item.id == 201, "Upgrades only: just the upgrade (" .. #items .. ")")
        t:eq(ns.db.bossView.upOnly, true, "kept for this character")
        f.bossUpOnly:SetChecked(false)
        pcall(f.bossUpOnly:GetScript("OnClick"), f.bossUpOnly)
        t:eq(#rowsOf(f, function(r) return r.item ~= nil end), 4, "off again: every drop")
        -- The note, its buttons and the copy box.
        local noteRow = rowsOf(f, function(r) return r.isNote end)[1]
        t:ok(noteRow and noteRow.text:GetText():find("Burn it.", 1, true), "the note under the boss")
        boss = rowsOf(f, function(r) return r.lineKind == "boss" and r.boss and r.boss.note end)[1]
        t:ok(boss and boss.copy:IsShown() and boss.send:IsShown(), "copy and party buttons beside a boss with a note")
        t:ok(boss and not boss.send:IsEnabled(), "alone: the party button is greyed out")
        t:ok(pcall(boss.copy:GetScript("OnClick"), boss.copy), "copy runs")
        local box = f.noteBox
        t:ok(box and box:IsShown() and box.mode == "copy" and box.edit:GetText() == "Burn it. Then run.", "the copy box holds the note")
        if box then box:Hide() end
        t:ok(pcall(noteRow:GetScript("OnClick"), noteRow, "LeftButton"), "clicking the note copies it too")
        t:ok(box and box:IsShown(), "the box is up again")
        if box then box:Hide() end
        local opened
        with(ns.menu, "Open", function(_, its) opened = its end, function()
            pcall(boss:GetScript("OnClick"), boss, "RightButton")
        end)
        local hasEdit = false
        for _, it in ipairs(opened or {}) do if it.text == "Edit the note" then hasEdit = true end end
        t:ok(hasEdit, "right-click: a menu with Edit")
        t:ok(pcall(boss:GetScript("OnEnter"), boss), "pointing at a boss runs")
        pcall(boss:GetScript("OnLeave"), boss)
        -- In a party: the button lights, and says it there.
        channel = "PARTY"
        DB.Redraw()
        boss = rowsOf(f, function(r) return r.lineKind == "boss" and r.boss and r.boss.note end)[1]
        t:ok(boss and boss.send:IsEnabled() and boss.send:GetText() == "Party", "in a party: lit")
        t:ok(pcall(boss.send:GetScript("OnClick"), boss.send), "party runs")
        t:ok(said[1] and said[1][2] == "PARTY" and said[1][1]:find("Burn it. Then run.", 1, true), "said in party chat: " .. tostring(said[1] and said[1][1]))
        channel = "RAID"
        DB.Redraw()
        boss = rowsOf(f, function(r) return r.lineKind == "boss" and r.boss and r.boss.note end)[1]
        t:ok(boss and boss.send:GetText() == "Raid", "in a raid: Raid")
        -- The drop column only with drop chances on (off by default: not tested yet); "-" with nothing looted.
        ns.db.settings = ns.db.settings or {}
        with(ns.db.settings, "bossDropChance", nil, function()
            DB.Redraw()
            local r = rowsOf(f, function(x) return x.item ~= nil end)[1]
            t:eq(r and (r.drop:GetText() or ""), "", "off: no drop column")
            ns.db.settings.bossDropChance = true
            DB.Redraw()
            r = rowsOf(f, function(x) return x.item ~= nil end)[1]
            t:ok(r and r.drop:GetText() and r.drop:GetText():find("-", 1, true), "on, nothing looted: - (" .. tostring(r and r.drop:GetText()) .. ")")
        end)
        DB.Redraw()
        pcall(f.closeButton:GetScript("OnClick"), f.closeButton)
    end) end) end) end) end) end) end)
    if wasShown then pcall(DM.Show, DM) end
end)

ns:Register("test", "click: a note edited in the box is saved and shown as yours", function(t)
    local DM, BN = ns.dungeonMap, ns.bossNotes
    with(ns.db, "bossNotes", {}, function()
        local f = DM._Frame()
        if not f then
            pcall(DM.ShowMap, DM, nil, nil)
            f = DM._Frame()
            if f then f:Hide() end
        end
        t:ok(f ~= nil, "Flow Dungeon Map's window is there")
        if not f then return end
        local boss = { npcs = { 4887 } }
        local box = BN.OpenEdit(f, { boss = boss, name = "Ghamoo-ra", note = BN.Flow(4887).text, source = "flow" })
        t:ok(box and box.mode == "edit" and box.save:IsShown(), "the box opens to edit")
        box.edit:SetText("Spells, not swords.")
        t:ok(pcall(box.save:GetScript("OnClick"), box.save), "Save runs")
        local text, src = BN.For(boss, "Ghamoo-ra")
        t:ok(text == "Spells, not swords." and src == "yours", "the edit is kept: " .. tostring(text))
        t:ok(not box:IsShown(), "and the box closes")
    end)
end)
