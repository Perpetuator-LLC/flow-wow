-- Self-tests for the click-cast macros Flow keeps by itself (26.51.20, Modules/ClickCheck.lua). Same harness
-- as Modules/Tests.lua (ns:Register("test", ...)); everything they touch is put back.
--
-- "can we have flow keep my click cast spells up-to-date and the latest at all times?" Flow can't read or
-- change the game's click bindings on Forever, so it keeps one macro per spell ("F Thorns"), cast by name
-- (always the best rank), and the player binds each once. The game's side is a table passed in (fakeIO):
-- never a game function stood in for. The class is a definition passed in.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- Puts back what a sync remembers for the session.
local function keepState(CC, fn)
    local saved = { CC.written, CC.last, CC.lastAt, CC.pending, CC.rankTold, CC.InCombat }
    CC.written, CC.rankTold = {}, {}
    CC.InCombat = function() return false end   -- (Flow's own check: a /flow test in a fight still runs these)
    local ok, err = pcall(fn)
    CC.written, CC.last, CC.lastAt, CC.pending, CC.rankTold, CC.InCombat = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    if not ok then error(err, 0) end
end

-- The game's macros, as a table: [name] = { idx, icon, body }.
local function fakeIO(macros, opts)
    opts = opts or {}
    local io = { calls = { create = 0, edit = 0 } }
    function io.can() return true end
    function io.find(name)
        local m = macros[name]
        if not m then return nil end
        return { idx = m.idx, icon = m.icon, body = m.body }
    end
    function io.count()
        local n = 0
        for _ in pairs(macros) do n = n + 1 end
        return n
    end
    function io.max() return opts.max or 18 end
    function io.create(name, icon, body)
        io.calls.create = io.calls.create + 1
        macros[name] = { idx = 120 + io.calls.create, icon = icon, body = body }
        return true
    end
    function io.edit(idx, name, icon, body)
        io.calls.edit = io.calls.edit + 1
        macros[name] = { idx = idx, icon = icon, body = body }
        return true
    end
    function io.busy() return opts.busy or false end
    function io.icon(spell) return opts.icons and opts.icons[spell] or 1000 end
    function io.reaches(spell) return opts.reach and opts.reach[spell] end
    return io
end
local function all() return true end

-- A druid as its definition has it (Classes/Druid/Rotation.lua), with two buffs of its rotation: Prowl
-- (yourself only) and Innervate (reaches another player).
local DRUID = {
    heals = { "Regrowth", "Healing Touch", "Rejuvenation" }, hots = { "Rejuvenation" },
    dispels = { canCast = all, { spell = "Remove Curse" }, { spell = "Abolish Poison" }, { spell = "Cure Poison" } },
    groupBuffs = { canCast = all, { spell = "Mark of the Wild" }, { spell = "Thorns" } },
    priority = { { spell = "Mark of the Wild", kind = "buff" }, { spell = "Prowl", kind = "buff" },
                 { spell = "Innervate", kind = "buff" }, { spell = "Wrath" } },
}

ns:Register("test", "clicks: macros: heals, then cures, then buffs for others, then the resurrection, from the definition", function(t)
    local CC = ns.clickCheck
    local spells, kind = CC.MacroSpells(DRUID, function(s) return s ~= "Abolish Poison" end,
        { reaches = function(s) return s == "Innervate" end, rez = { "Revive" } })
    t:eq(table.concat(spells, ","), "Regrowth,Healing Touch,Rejuvenation,Remove Curse,Cure Poison,Mark of the Wild,Thorns,Innervate,Revive",
        "heals, cures, group buffs, a rotation buff that reaches others, the resurrection; once each, only those you know")
    t:eq(kind["Rejuvenation"], "heal", "a heal over time is a heal")
    t:eq(kind["Cure Poison"], "cure", "a dispel is a cure")
    t:eq(kind["Thorns"], "buff", "a group buff is a buff")
    t:eq(kind["Revive"], "rez", "the resurrection")
    t:eq(kind["Prowl"], nil, "a buff on yourself only (no range) gets no macro")
    -- Another class's first guess (Classes/Others/Rotations.lua): its buffs are only in its rotation.
    local priest = { heals = { "Flash Heal", "Heal" },
                     priority = { { spell = "Power Word: Fortitude", kind = "buff" }, { spell = "Inner Fire", kind = "buff" } } }
    spells = CC.MacroSpells(priest, all, { reaches = function(s) return s == "Power Word: Fortitude" end, rez = { "Resurrection" } })
    t:eq(table.concat(spells, ","), "Flash Heal,Heal,Power Word: Fortitude,Resurrection", "a priest: Fortitude reaches others, Inner Fire doesn't")
    spells = CC.MacroSpells(priest, all, { reaches = function() return nil end })
    t:eq(table.concat(spells, ","), "Flash Heal,Heal", "the game doesn't say a buff's range: no macro for it")
    t:eq(table.concat(CC.MacroSpells(nil, all), ","), "", "no definition: nothing")
    -- Every class registered: runs, and the druid's and paladin's buffs are there.
    for class, def in ns:Each("rotation") do
        local ok, list = pcall(CC.MacroSpells, def, all, { reaches = all })
        t:ok(ok and type(list) == "table", class .. ": its macros are worked out without error")
    end
    local druid = ns:Get("rotation", "DRUID")
    if druid then
        local _, k = CC.MacroSpells(druid, all)
        t:ok(k["Thorns"] == "buff" and k["Mark of the Wild"] == "buff", "the druid's own definition: Thorns and Mark of the Wild")
    end
    local paladin = ns:Get("rotation", "PALADIN")
    if paladin then
        local list, k = CC.MacroSpells(paladin, all)
        local kings = 0
        for _, s in ipairs(list) do if s == "Blessing of Kings" then kings = kings + 1 end end
        t:ok(k["Blessing of Might"] == "buff" and kings == 1, "the paladin's: its blessings, Kings once")
    end
    -- Words and names.
    t:ok(CC.MacroBody("Thorns", "buff"):find("/cast [@mouseover,help,nodead][help,nodead][@player] Thorns", 1, true) ~= nil, "a buff: on whoever your mouse is over")
    local rez = CC.MacroBody("Revive", "rez")
    t:ok(rez:find("[@mouseover,help,dead][help,dead] Revive", 1, true) ~= nil and not rez:find("nodead", 1, true), "a resurrection: only on the dead")
    local names = CC.MacroNames({ "Blessing of Sanctuary", "Blessing of Salvation", "Thorns" })
    t:eq(names["Blessing of Sanctuary"], "F Blessing of Sa", "cut to 16 letters")
    t:eq(names["Blessing of Salvation"], "F Blessing of S2", "two cut the same: the later one ends in a number")
    t:eq(names["Thorns"], "F Thorns", "a short one as it is")
end)

ns:Register("test", "clicks: macros: room short, the most useful first, and what didn't fit is named", function(t)
    local CC = ns.clickCheck
    t:eq(select(1, CC.Room(15, 18)), 3, "15 of 18 used: 3 places")
    t:eq(select(1, CC.Room(20, 18)), 0, "over the limit: none")
    t:eq(select(2, CC.Room(4, nil)), 18, "the game doesn't say: 18, as on classic clients")
    local spells, kind = CC.MacroSpells(DRUID, all, { reaches = function(s) return s == "Innervate" end, rez = { "Revive" } })
    local plan = CC.MacroPlan(spells, kind, function() return nil end, 4, nil, function() return 1 end)
    local made = {}
    for _, e in ipairs(plan.make) do made[#made + 1] = e.spell end
    t:eq(table.concat(made, ","), "Regrowth,Healing Touch,Rejuvenation,Remove Curse", "4 places: the heals and the first cure")
    t:eq(#plan.full, #spells - 4, "the rest don't fit")
    t:eq(plan.full[1] and plan.full[1].spell, "Abolish Poison", "the next cure first in the list of what didn't fit")
    t:eq(plan.full[#plan.full].spell, "Revive", "the resurrection last")
    t:eq(plan.room, 0, "no place left")
    -- One already there needs no place.
    plan = CC.MacroPlan({ "Regrowth", "Thorns" }, { Thorns = "buff" },
        function(name) return name == "F Regrowth" and { body = CC.MacroBody("Regrowth") } or nil end, 1, nil, nil)
    t:ok(#plan.keep == 1 and #plan.make == 1 and #plan.full == 0, "one kept, one made in the one place")
    local text = CC.TellWords(CC.MacroPlan({ "Regrowth", "Thorns" }, nil, function() return nil end, 1, nil, nil), {})
    t:ok(text and text:find("'F Regrowth'", 1, true) and text:find("No room", 1, true) and text:find("Thorns", 1, true),
        "said once: what was made, and what didn't fit: " .. tostring(text))
    t:ok(text:find("Key Bindings > Click Casting", 1, true) ~= nil and text:find("best rank", 1, true) ~= nil, "and where to drag them")
    plan.max = 18
    local lines = table.concat(CC.MacroLines(plan, true, false), "\n")
    t:ok(lines:find("F Regrowth (heal) up to date", 1, true) and lines:find("F Thorns (buff) made", 1, true), "the diagnostics: each macro and its state: " .. lines)
    t:ok(lines:find("0 of 18 character macro places left", 1, true) ~= nil, "and the room left")
    t:ok(lines:find("SetProfileByInfo isn't on this client", 1, true) ~= nil, "and whether the client has SetProfileByInfo")
    t:ok(table.concat(CC.MacroLines(nil, false, true), "\n"):find("not looked at yet", 1, true) ~= nil, "not looked at yet: said")
end)

ns:Register("test", "clicks: macros: one already right isn't written again; one that changed is", function(t)
    local CC = ns.clickCheck
    keepState(CC, function()
        local def = { heals = { "Regrowth", "Healing Touch" } }
        local macros = { ["F Regrowth"] = { idx = 121, icon = 1000, body = CC.MacroBody("Regrowth") .. "\n" } }
        local io = fakeIO(macros)
        local store = {}
        local plan, why = CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:eq(why, nil, "it ran")
        t:eq(#plan.keep, 1, "F Regrowth already right (a line break more at the end is the same)")
        t:eq(io.calls.edit, 0, "so it isn't written again")
        t:eq(io.calls.create, 1, "F Healing Touch made")
        t:ok(store.made["F Regrowth"] and store.made["F Healing Touch"], "both remembered as Flow's")
        plan = CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:ok(#plan.keep == 2 and io.calls.create == 1 and io.calls.edit == 0, "again: nothing written")
        macros["F Regrowth"].body = "/cast Regrowth(Rank 1)"
        plan = CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:ok(#plan.edit == 1 and io.calls.edit == 1, "words changed: written back")
        t:ok(CC.SameBody(macros["F Regrowth"].body, CC.MacroBody("Regrowth")), "with Flow's words")
        macros["F Regrowth"].icon = 134400
        CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:eq(io.calls.edit, 2, "the question mark: given the spell's own icon")
        macros["F Regrowth"].icon = "Interface\\Icons\\Spell_Nature_ResistNature"
        CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:eq(io.calls.edit, 2, "an icon given back as a path isn't compared: no rewrite for it")
        -- One you deleted stays deleted, unless you ask (/flow clicks macros).
        macros["F Healing Touch"] = nil
        plan = CC.Sync({ io = io, store = store, def = def, knows = all, rez = {} })
        t:ok(#plan.gone == 1 and io.calls.create == 1, "deleted by you: left alone")
        plan = CC.Sync({ io = io, store = store, def = def, knows = all, rez = {}, manual = true })
        t:ok(#plan.make == 1 and io.calls.create == 2, "/flow clicks macros: made again")
        -- None listed at all where Flow made some: the game hasn't loaded them yet.
        local plan2, why2 = CC.Sync({ io = fakeIO({}), store = { made = { ["F Regrowth"] = true } }, def = def, knows = all, rez = {} })
        t:ok(plan2 == nil and why2 == "your macros aren't loaded yet", "an empty list after login: wait, don't make doubles")
        -- The macro window open: wait (unless you asked).
        local busy = fakeIO({}, { busy = true })
        local plan3, why3 = CC.Sync({ io = busy, store = {}, def = def, knows = all, rez = {} })
        t:ok(plan3 == nil and why3 == "once the macro window is closed" and busy.calls.create == 0, "the macro window open: nothing changed under your hands")
        t:ok(CC.Sync({ io = busy, store = {}, def = def, knows = all, rez = {}, manual = true }) ~= nil, "unless you asked")
        -- A dry look (the diagnostics) writes nothing.
        local dry = fakeIO({})
        plan = CC.Sync({ io = dry, store = {}, def = def, knows = all, rez = {}, dry = true })
        t:ok(#plan.make == 2 and dry.calls.create == 0, "a dry look: says what it would make, makes nothing")
    end)
end)

ns:Register("test", "clicks: macros: nothing is made or written in a fight; it waits for the fight's end", function(t)
    local CC = ns.clickCheck
    keepState(CC, function()
        local io = fakeIO({})
        with(CC, "InCombat", function() return true end, function()
            local plan, why = CC.Sync({ io = io, store = {}, def = { heals = { "Regrowth" } }, knows = all, rez = {} })
            t:ok(plan == nil and why == "after this fight", "in a fight: nothing done")
            t:ok(io.calls.create == 0 and io.calls.edit == 0, "no macro made or written")
            t:ok(CC.pending == true, "and it waits for the fight's end")
            plan = CC.Sync({ io = io, store = {}, def = { heals = { "Regrowth" } }, knows = all, rez = {}, manual = true })
            t:ok(plan == nil and io.calls.create == 0, "not even when you ask")
        end)
        with(CC, "InCombat", function() return false end, function()
            local plan = CC.Sync({ io = io, store = {}, def = { heals = { "Regrowth" } }, knows = all, rez = {} })
            t:ok(plan ~= nil and io.calls.create == 1 and CC.pending == nil, "out of the fight: made, nothing waiting")
        end)
    end)
end)

ns:Register("test", "clicks: macros: a lower rank that went off names the macro to bind", function(t)
    local CC = ns.clickCheck
    keepState(CC, function()
        local made = CC.RankWords("Thorns", 3, 4, "F Thorns", true)
        t:ok(made:find("Thorns went off at Rank 3 (you know Rank 4)", 1, true) ~= nil, "says the rank: " .. made)
        t:ok(made:find("Bind 'F Thorns' in Click Casting instead", 1, true) ~= nil, "and names the macro to bind")
        local none = CC.RankWords("Thorns", 3, 4, "F Thorns", false)
        t:ok(none:find("/flow clicks macros makes 'F Thorns'", 1, true) ~= nil, "no macro yet: how to make it: " .. none)
        CC.last = CC.MacroPlan({ "Blessing of Sanctuary", "Blessing of Salvation" }, nil, function() return nil end, 2, nil, nil)
        t:eq(CC.NameFor("Blessing of Salvation"), "F Blessing of S2", "the name Flow gave it, not a guess")
        t:eq(CC.NameFor("Thorns"), "F Thorns", "one Flow hasn't made: the name it would")
        local note = ns.ranks and ns.ranks.FromWords and ns.ranks.FromWords(nil, "F Thorns") or ""
        t:ok(note:find("bind Flow's macro 'F Thorns' in Click Casting", 1, true) ~= nil, "Flow Problems' note names it too: " .. note)
        local said = 0
        with(ns, "Print", function() said = said + 1 end, function()
            local first = CC.TellRank("Flow Test Spell", 1, 2)
            local again = CC.TellRank("Flow Test Spell", 1, 2)
            t:ok(first and first:find("'F Flow Test Spe", 1, true) ~= nil, "told: " .. tostring(first))
            t:ok(again == nil and said == 1, "once a session")
        end)
    end)
end)

ns:Register("test", "clicks: macros: the setting on keeps them, off leaves them; click test on its box", function(t)
    local CC = ns.clickCheck
    local was = ns.db.clickMacrosAuto
    keepState(CC, function()
        local ok, err = pcall(function()
            local io = fakeIO({})
            ns.db.clickMacrosAuto = false
            t:eq(CC.Auto(), false, "off")
            local plan, why = CC.AutoSync({ io = io, store = {}, def = { heals = { "Regrowth" } }, knows = all, rez = {}, quiet = true })
            t:ok(plan == nil and why == "turned off" and io.calls.create == 0, "off: nothing made")
            ns.db.clickMacrosAuto = nil
            t:eq(CC.Auto(), true, "on unless turned off")
            local store = {}
            local text
            plan, _, text = CC.AutoSync({ io = io, store = store, def = { heals = { "Regrowth" } }, knows = all, rez = {}, quiet = true })
            t:ok(plan ~= nil and io.calls.create == 1, "on: made")
            t:ok(text and text:find("'F Regrowth'", 1, true) ~= nil, "and told: " .. tostring(text))
            io.create("F Thorns", 1, "x")   -- (another macro of yours, so the list isn't empty)
            plan, _, text = CC.AutoSync({ io = io, store = store, def = { heals = { "Regrowth" } }, knows = all, rez = {}, quiet = true })
            t:ok(plan ~= nil and text == nil, "told once only")
            -- The box in Flow Settings (In a group).
            local box
            for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
                if d.label == "Keep click-cast macros up to date" then box = d end
            end
            t:ok(box ~= nil, "Flow Settings has the box")
            if box then
                t:eq(box.group, "group", "in In a group")
                local scheduled = 0
                with(CC, "Schedule", function() scheduled = scheduled + 1 end, function()
                    local okS = pcall(box.set, false)
                    t:ok(okS and box.get() == false and ns.db.clickMacrosAuto == false, "clicked off: off")
                    okS = pcall(box.set, true)
                    t:ok(okS and box.get() == true and scheduled == 1, "clicked on: on, and Flow looks soon")
                end)
            end
        end)
        ns.db.clickMacrosAuto = was
        if not ok then error(err, 0) end
    end)
end)
