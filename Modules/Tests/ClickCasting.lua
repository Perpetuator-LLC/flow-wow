-- Self-tests for Flow Click Casting (26.53.116, Modules/ClickCasting.lua) and what it asks of Modules/ClickCheck.lua. The game's
-- side is made up and passed in: a list of clicks, and a macro list in a table (`io`, `store`). No game function is stood in for,
-- and no macro or click of the player's is read or touched.

local _, ns = ...

local with = ns.tests.With

local function click(mods, button, kind, id) return { type = kind, actionID = id, button = button, modifiers = mods } end
local TARGET, MENU = click(0, "LeftButton", 3, 1), click(0, "RightButton", 3, 2)
local IDS = { [10] = { "Thorns", 3 }, [11] = { "Rebirth", 3 }, [12] = { "Swipe" } }
local BEST = { Thorns = 4, Rebirth = 3, ["Healing Touch"] = 7 }
local DEF = { heals = { "Regrowth", "Healing Touch" }, groupBuffs = { { spell = "Thorns" } } }
local function yes() return true end

-- A macro list of the game's, made up. refuse: { [name] = true }, an edit it takes no notice of.
local function game(spells, max)
    local CC, g = ns.clickCheck, { macros = {}, refuse = {}, writes = 0 }
    local n = 120
    for _, s in ipairs(spells or {}) do n = n + 1; g.macros["F " .. s] = { idx = n, icon = 1, body = CC.MacroBody(s, s == "Thorns" and "buff" or "heal") } end
    g.io = { can = yes, reaches = function() end, icon = function() return 1 end, max = function() return max or 18 end, busy = function() return g.busy or false end,
        find = function(name) local m = g.macros[name] return m and { idx = m.idx, icon = m.icon, body = m.body } end,
        count = function() local c = 0 for _ in pairs(g.macros) do c = c + 1 end return c end,
        create = function(name, icon, body) g.writes = g.writes + 1; n = n + 1; g.macros[name] = { idx = n, icon = icon, body = body } return true end,
        edit = function(idx, name, icon, body)
            g.writes = g.writes + 1
            if not g.refuse[name] then g.macros[name] = { idx = idx, icon = icon, body = body } end
            return true
        end }
    g.store = {}
    function g.sync(more)
        local o = { io = g.io, store = g.store, def = DEF, knows = yes, rez = {}, extra = {} }
        for k, v in pairs(more or {}) do o[k] = v end
        return CC.Sync(o)
    end
    return g
end

-- What Flow keeps of the clicks and macros, and the window, are put back after.
local function keep(fn)
    local CC, C, db = ns.clickCheck, ns.clickCasting, ns.db
    local was = { CC.written, CC.last, CC.lastAt, CC.pending, CC.InCombat, db.clickMacros, C.at }
    CC.written, CC.InCombat, db.clickMacros = {}, function() return false end, { card = db.clickMacros and db.clickMacros.card }
    local open = C.IsOpen()
    C._Plan(nil)
    local ok, err = pcall(fn, CC, C)
    CC.written, CC.last, CC.lastAt, CC.pending, CC.InCombat, db.clickMacros, C.at = was[1], was[2], was[3], was[4], was[5], was[6], was[7]
    C._Plan(nil)
    if C._Frame() then C._Frame():SetShown(open) end
    if not ok then error(err, 0) end
end

local function source(g, bindings, more)
    local s = { bindings = bindings, press = ns.clickCheck.PressWords, plan = g and g.sync({ dry = true }), old = {},
        macroOf = function(i) for name, m in pairs(g.macros) do if m.idx == i then return { name = name, icon = 2, spell = "Moonfire" } end end end,
        indexOf = function(name) return g.macros[name] and g.macros[name].idx end,
        spellName = function(id) return IDS[id] and IDS[id][1] end, spellIcon = function() return 1 end,
        rankOf = function(id) return IDS[id] and IDS[id][2] end, bestOf = function(name) return BEST[name] end }
    for k, v in pairs(more or {}) do s[k] = v end
    return s
end
local function pick(rows, kind, left)
    for _, r in ipairs(rows) do if r.kind == kind and (left == nil or r.left == left) then return r end end
end

ns:Register("test", "click casting: the clicks in the order of the keys, then of the mouse; what's free in one short line", function(t)
    local C = ns.clickCasting
    local list = { click(48, "RightButton", 1, 10), click(15, "LeftButton", 1, 10), click(3, "RightButton", 1, 10), MENU, click(12, "Button4", 1, 10),
        click(3, "MiddleButton", 1, 10), click(51, "LeftButton", 1, 10), TARGET, click(12, "LeftButton", 1, 10) }
    local out = {}
    for i, b in ipairs(C.Sort(list)) do out[i] = ns.clickCheck.PressWords(b) end
    t:eq(table.concat(out, "; "), "Left click; Right click; Shift + Middle click; Shift + Right click; Ctrl + Left click; Ctrl + Button 4; "
        .. "Alt + Right click; Shift + Ctrl + Left click; Shift + Alt + Left click", "none, Shift, Ctrl, Alt, then two together")
    t:eq(list[1].modifiers, 48, "the list given is left as it was")
    local press = ns.clickCheck.PressWords
    local used = { ["Left click"] = true, ["Right click"] = true }
    t:eq(C.Free(used, press), "Nothing on: Middle click, Shift + Left click, Shift + Middle click, Shift + Right click and 6 more", "a few named")
    for _, m in ipairs({ 3, 12, 48 }) do for _, b in ipairs({ "BUTTON1", "BUTTON2", "BUTTON3" }) do used[press({ button = b, modifiers = m })] = true end end
    t:eq(C.Free(used, press), "Nothing on: Middle click", "one left")
    used["Middle click"] = true
    t:eq(C.Free(used, press), nil, "none: no line")
end)

ns:Register("test", "click casting: each click and macro, what it casts and how its macro stands", function(t)
    keep(function(CC, C)
        local g = game({ "Healing Touch", "Thorns" })
        g.macros.Mine = { idx = 130, icon = 2, body = "/cast Moonfire" }
        g.macros["F Thorns"].body = "/cast Thorns(Rank 1)"
        local rows = C.Rows(source(g, { TARGET, MENU, click(3, "LeftButton", 2, 121), click(3, "RightButton", 2, 122), click(12, "LeftButton", 1, 10),
            click(12, "RightButton", 1, 11), click(48, "LeftButton", 2, 130), click(48, "RightButton", 2, 135), click(48, "MiddleButton", 4, 1) }))
        local r = pick(rows, "click", "Left click")
        t:ok(r.spell == "Target" and r.note == "the game's own" and not r.button, "Target is the game's")
        r = pick(rows, "click", "Shift + Left click")
        t:ok(r.spell == "Healing Touch" and r.note == "up to date" and r.button == "Take" and r.index == 121, "a macro of Flow's that's right: take it")
        r = pick(rows, "click", "Shift + Right click")
        t:ok(r.note == "needs an update" and r.tone == "bad" and r.act == "sync" and r.want == "Thorns", "one that isn't: red, and its own button")
        r = pick(rows, "click", "Ctrl + Left click")
        t:ok(r.old and r.note == "Rank 3, you know Rank 4" and r.tone == "bad", "a spell at an old rank: " .. tostring(r.note))
        r = pick(rows, "click", "Ctrl + Right click")
        t:ok(r.note == "the spell itself, Rank 3" and not r.old and not r.button, "the best rank, with no macro for it: only said")
        r = pick(rows, "click", "Alt + Left click")
        t:ok(r.note == "your own macro" and r.macro == "Mine" and r.act == "take" and r.index == 130, "your own macro can be moved too")
        t:eq(pick(rows, "click", "Alt + Right click").note, "it isn't there any more", "a macro that's gone")
        t:eq(pick(rows, "click", "Alt + Middle click").spell, "a pet's action", "a pet's")
        r = pick(rows, "macro", "F Healing Touch")
        t:ok(r.note == "on Shift + Left click" and r.press == "Shift + Left click", "the macros say which click they're on")
        t:eq(pick(rows, "macro", "F Regrowth").note, "not made yet", "one you lack")
        t:ok(pick(rows, "macro", "F Regrowth").button == "Make", "with a button of its own")
        g.macros["F Regrowth"] = { idx = 140, icon = 1, body = CC.MacroBody("Regrowth", "heal") }
        rows = C.Rows(source(g, { TARGET, MENU }))
        t:ok(pick(rows, "macro", "F Regrowth").note == "on no click" and pick(rows, "macro", "F Regrowth").tone == "gold", "one that waits for a click stands out")
        rows = C.Rows(source(g, nil))
        t:ok(rows[2].left:find("no click casting", 1, true) and pick(rows, "macro"), "a client without click casting: said, the macros still there")
        rows = C.Rows(source(g, { TARGET }, { plan = { all = {} } }))
        t:ok(rows[#rows].left:find("No heal, cure or buff", 1, true), "a class or level with none: one line")
    end)
end)

ns:Register("test", "click casting: old ranks elsewhere come last, a line for all of a spell's slots", function(t)
    keep(function(_, C)
        local g = game({ "Healing Touch", "Thorns" })
        local function rows(old) return C.Rows(source(g, { TARGET, click(3, "LeftButton", 1, 10) }, { old = old })) end
        local thorns = { spell = "Thorns", best = 4, places = { { kind = "click", words = "Shift + Left click", cast = 3 } } }
        t:eq(pick(rows({ thorns }), "old"), nil, "on a click only: its own line says it")
        local heal = { spell = "Healing Touch", best = 7, places = { { kind = "bar", words = "slot 5", cast = 4 }, { kind = "bar", words = "slot 6", cast = 4 },
            { kind = "macro", macro = "Small", words = "your macro", cast = 1 }, { kind = "seen", words = "a click", cast = 2 } } }
        local list = rows({ thorns, heal })
        t:eq(#list, #rows({ thorns }) + 4, "a heading and three lines more")
        local bar, small, seen = list[#list - 2], list[#list - 1], list[#list]
        t:ok(bar.left == "slot 5 and 1 more" and bar.button == "Put Rank 7" and bar.act == "bars" and not bar.index, "the bar: " .. tostring(bar.left))
        t:ok(small.left == "Macro 'Small'" and not small.button and small.tone == "even" and small.why, "a rank you wrote yourself: only said, not in red")
        t:ok(seen.left == "A click or a button" and seen.act == "take" and seen.index == 121, "one seen going off: its macro to take")
    end)
end)

ns:Register("test", "click casting: the button's words and colour, for nothing, some and all to do, and why it can't", function(t)
    keep(function(_, C)
        local function look(g, now) return C.UpdateLook(g.sync({ dry = true }), now or {}) end
        local all = { "Regrowth", "Healing Touch", "Thorns" }
        local g = game(all)
        local words, can = look(g)
        t:ok(words == "Up to date" and not can, "all right: grey")
        t:ok(look(g, { fight = true }) == "Up to date" and look(g, { busy = true }) == "Up to date", "in a fight too: there's nothing to do")
        g = game({ "Regrowth", "Healing Touch" })
        words, can = look(g)
        t:ok(words == "Update 1 macro" and can, "one missing: red")
        g = game()
        words, can = look(g)
        t:ok(words == "Update 3 macros" and can, "all missing")
        words, can = look(g, { fight = true })
        t:ok(words == "After this fight" and not can, "in a fight")
        words, can = look(g, { busy = true })
        t:ok(words == "Close the macro window" and not can, "the macro window is open")
        g = game({ "Regrowth" }, 1)
        words, can = look(g)
        t:ok(words == "No macro place left" and not can, "no room for the rest: never called up to date")
        g = game({ "Regrowth", "Healing Touch" })
        g.store.made = { ["F Thorns"] = true }
        t:eq(look(g), "Up to date", "one you deleted: your choice, not red")
        t:eq(g.sync({ dry = true }).all[3].state, "gone", "its line says so")
        words, can = C.UpdateLook({ all = {}, keep = {}, full = {}, wait = { {} } }, {})
        t:ok(words ~= "Up to date" and not can, "one that would move another click's macro: " .. words)
        local tip
        words, can, tip = C.UpdateLook(nil, { why = "this client can't make macros" })
        t:ok(words == "Can't update" and not can and tip:find("can't make macros", 1, true), "no macros to be had: why")
    end)
end)

ns:Register("test", "click casting: a press does what the dry look said, a second changes nothing, and it stays red when the game refuses", function(t)
    keep(function(CC, C)
        local g = game({ "Healing Touch", "Thorns" })
        g.macros["F Thorns"].body = "/cast Thorns(Rank 1)"
        with(C, "Sync", function(o) return g.sync(o) end, function()
            local dry = C.Look()
            t:ok(C.ToDo(dry) == 2 and g.writes == 0, "the dry look writes nothing")
            t:eq(C.Look(), dry, "and is kept until something changes")
            local did = C.Update()
            t:ok(#did.make == 1 and #did.edit == 1 and g.writes == 2, "the press: one made, one corrected")
            t:ok(C.ToDo(C.Look()) == 0, "looked at again: all right")
            C.Update()
            t:eq(g.writes, 2, "a second press writes nothing")
            t:eq(C.DoneWords(did), "1 made, 1 brought up to date.", "said in few words")
            -- Refused.
            g.macros["F Thorns"].body, g.refuse["F Thorns"] = "/cast Thorns(Rank 2)", true
            C.Dirty()
            did = C.Update()
            t:eq(C.DoneWords(did), "The game refused: F Thorns.", "said by name")
            t:ok(C.ToDo(C.Look()) == 1 and C.StateOf(C.Look().edit[1]) == C.STATE.refused, "and it's still red")
            local n = g.writes
            g.sync()
            t:eq(g.writes, n, "Flow by itself doesn't try it over and over")
            g.refuse = {}
            C.Update()
            t:ok(g.writes == n + 1 and C.ToDo(C.Look()) == 0, "a press of yours does, and the game takes it this time")
            -- One of them only.
            g.macros["F Thorns"], g.macros["F Regrowth"] = nil, nil
            C.Dirty()
            t:eq(#C.Look().gone, 2, "two deleted")
            C.Update("Thorns")
            t:ok(g.macros["F Thorns"] and not g.macros["F Regrowth"], "Bring back: that one, not the other")
            -- In a fight.
            g.macros["F Healing Touch"].body, n = "old", g.writes
            C.Dirty()
            CC.InCombat = yes
            t:ok(C.Update() == nil and C.Update("Thorns") == nil and g.writes == n, "nothing is written in a fight")
            t:eq(C.ToDo(C.Look()), 1, "it still shows what there is to do")
        end)
    end)
end)

ns:Register("test", "click: Flow Click Casting: the tab, the update button, taking a macro, a fight, the wheel and the X", function(t)
    keep(function(CC, C)
        local g = game({ "Healing Touch", "Thorns" })
        local clicks, taken = { TARGET, MENU, click(3, "LeftButton", 2, 121), click(12, "LeftButton", 1, 10) }, nil
        local open, realTake = true, C.Take
        with(C, "Sync", function(o) return g.sync(o) end, function()
        with(C, "Source", function() return source(g, clicks, { plan = C.Look() }) end, function()
        with(C, "Busy", function() return false end, function()
        with(C, "WindowOpen", function() return open end, function()
        with(C, "Take", function(row) return realTake(row, function(i) taken = i end) end, function()
            if C.IsOpen() then C.Toggle() end
            local tab = ns:Get("gameButton", "clickCasting")
            t:ok(tab.beside == "spellbook" and tab.label == "Flow Click Casting", "a tab beside Flow Key Bindings")
            t:ok(ns.gameButtons.Click("clickCasting") and C.IsOpen() and tab.isOpen(), "a press opens it, and the tab is lit")
            local f = C._Frame()
            local function row(left) for _, r in ipairs(f.rows) do if r:IsShown() and r.row and r.row.left == left then return r end end end
            t:ok(f.go:GetText() == "Update 1 macro" and f.go:IsEnabled() and f.go.look == "red", "one to make: red")
            local take = row("Shift + Left click")
            t:ok(take.go:GetText() == "Take" and take.go.look == "plain", "Take isn't red: nothing is wrong there")
            t:runs("Take", take.go:GetScript("OnClick"), take.go)
            t:ok(taken == 121 and f.status:GetText():find("click the line it goes on", 1, true), "its macro is on your cursor, and the next step is said")
            taken = nil
            t:runs("drag", take:GetScript("OnDragStart"), take)
            t:eq(taken, 121, "so does dragging the line")
            t:runs("tooltip", take:GetScript("OnEnter"), take)
            take:GetScript("OnLeave")(take)
            open = false
            take.go:GetScript("OnClick")(take.go)
            t:ok(f.status:GetText():find("Open the game's Click Casting first", 1, true), "the game's window closed: said")
            t:runs("Update", f.go:GetScript("OnClick"), f.go)
            t:ok(g.macros["F Regrowth"] and f.go:GetText() == "Up to date" and not f.go:IsEnabled() and f.go.look == "grey", "after it: grey")
            t:eq(f.status:GetText(), "1 made.", "and what was done")
            t:runs("its tooltip", f.go:GetScript("OnEnter"), f.go)
            f.go:GetScript("OnLeave")(f.go)
            CC.InCombat = yes
            taken = nil
            C.Paint()
            t:ok(f:IsShown() and not take.go:IsEnabled(), "in a fight it shows, and its buttons are grey")
            take:GetScript("OnDragStart")(take)
            t:ok(taken == nil and f.status:GetText():find("in a fight", 1, true), "nothing is taken, and it says why")
            CC.InCombat = function() return false end
            t:runs("wheel", f:GetScript("OnMouseWheel"), f, -1)
            t:runs("X", f.close:GetScript("OnClick"), f.close)
            t:ok(not C.IsOpen(), "the X closes it")
            -- Flow Improvements and /flow ranks fix.
            local rows = ns.oldRanks.Advice({ { spell = "Thorns", best = 4, cast = 3, places = { { kind = "click", words = "Ctrl + Left click", cast = 3 } } } }, function() end, function() ns.oldRanks.Open() end)
            t:runs("the row in Flow Improvements", ns.advisor.Open, rows[1])
            t:ok(C.IsOpen() and row("Ctrl + Left click") and row("Ctrl + Left click").row.old, "opens it with that click in sight")
            ns.gameButtons.Click("clickCasting")
            t:ok(not C.IsOpen(), "the tab again closes it")
            t:runs("/flow clicking", ns.commands.clicking)
            t:ok(C.IsOpen(), "the command opens it")
        end) end) end) end) end)
    end)
end)

ns:Register("test", "click casting: the way to the game's window, where Flow's stands beside it, and its tooltips", function(t)
    local C = ns.clickCasting
    t:ok(C.Head(false, "/clickcasting"):find("type /clickcasting (or Escape, Options, Key Bindings, Click Casting)", 1, true), "closed: the way there")
    t:ok(not C.Head(false, nil):find("type", 1, true), "no command on this client: none said")
    t:ok(C.Head(true):find("Then Save", 1, true), "open: what to do there")
    local left, top = C.Beside({ { left = 0, right = 460, top = 900 }, { left = 500, right = 1260, top = 880 } }, 560, 2133)
    t:ok(left == 1268 and top == 900, "right of the last window open")
    t:eq((C.Beside({ { left = 700, right = 1900, top = 900 } }, 560, 2133)), 132, "no room there: left of it")
    t:eq(C.Beside({ { left = 100, right = 1900, top = 900 } }, 560, 2133), nil, "nor there: it stays where it is")
    local row = { kind = "macro", left = "F Thorns", spell = "Thorns", macro = "F Thorns", index = 5, want = "Thorns", act = "take" }
    t:ok(#C.TipLines(row) == 3 and C.TipLines(row)[3] == ns.tipRows.HINT, "short, and Ctrl for the rest")
    t:ok(table.concat(C.TipLines(row, true), "\n"):find("On no click", 1, true), "with Ctrl: the rest")
    t:eq(C.TipLines({ kind = "head", left = "Your clicks" }), nil, "a heading has none")
    t:ok(not (ns.infoBar and ns.infoBar.GameHasIcon) or ns.infoBar.GameHasIcon(C.ICON) ~= false, "its picture is one the game has")
    local st = { window = { at = 1, by = "Flow" } }
    t:ok(table.concat(ns.clickCheck.ReadLines(st, tostring), "\n"):find("marked by Flow", 1, true), "the diagnostics say whose mark the game's window carried")
    st.window.by = nil
    t:ok(table.concat(ns.clickCheck.ReadLines(st, tostring), "\n"):find("clean, its Save", 1, true), "or that it's clean")
end)
