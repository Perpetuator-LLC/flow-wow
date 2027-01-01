-- Self-tests for Flow Click Casting (26.53.144, Modules/ClickCasting.lua), the way it opens the game's window (Modules/ClickOpen.lua)
-- and what they ask of Modules/ClickCheck.lua. The game's side is made up and passed in: a list of clicks, a macro list in a table
-- (`io`, `store`), its window and its page (`g`). No game function is stood in for, and no macro or click of the player's is read or touched.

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

-- What Flow keeps of the clicks and macros, and the panel, are put back after.
local function keep(fn)
    local CC, C, O, db = ns.clickCheck, ns.clickCasting, ns.clickOpen, ns.db
    local was = { CC.written, CC.last, CC.lastAt, CC.pending, CC.InCombat, db.clickMacros, CC.open, CC.savedNow, O.marked, O.passed, O.last }
    CC.written, CC.InCombat, db.clickMacros = {}, function() return false end, { card = db.clickMacros and db.clickMacros.card }
    CC.open, CC.savedNow, O.marked, O.passed, O.last = nil, false, nil, nil, nil
    local open = C.IsOpen()
    C._Plan(nil)
    local ok, err = pcall(fn, CC, C, O)
    O.Disarm()
    CC.written, CC.last, CC.lastAt, CC.pending, CC.InCombat, db.clickMacros, CC.open, CC.savedNow, O.marked, O.passed, O.last =
        was[1], was[2], was[3], was[4], was[5], was[6], was[7], was[8], was[9], was[10], was[11]
    C._Plan(nil)
    if C._Frame() then C._Frame():SetShown(open) end
    if not ok then error(err, 0) end
end

local function source(g, bindings, more)
    local s = { bindings = bindings, whole = true, press = ns.clickCheck.PressWords, plan = g.sync({ dry = true }), old = {},
        macroOf = function(i) for name, m in pairs(g.macros) do if m.idx == i then return { name = name, icon = 2 } end end end,
        spellName = function(id) return IDS[id] and IDS[id][1] end, spellIcon = function() return 1 end,
        rankOf = function(id) return IDS[id] and IDS[id][2] end, bestOf = function(name) return BEST[name] end }
    for k, v in pairs(more or {}) do s[k] = v end
    return s
end

-- The game's side of opening it, made up: a page with its button, its window. Flags: fight, shown, none, norow, mark (before the page), rowMark.
local function door(more)
    local d = { pages = 0, button = {}, x = {} }
    for k, v in pairs(more or {}) do d[k] = v end
    d.g = { Fight = function() return d.fight or false end, Shown = function() return d.shown or false end, Close = function() return d.x end,
        Can = function() return not d.none end, Page = function() d.pages = d.pages + 1 return true end,
        Row = function() if not d.norow then return { Button = d.button } end end,
        Marked = function(row) if d.mark or (row and d.rowMark) then return "data", "SomeAddon" end end }
    return d
end

ns:Register("test", "click casting: the clicks in the order of the keys, then of the mouse", function(t)
    local C = ns.clickCasting
    local list = { click(48, "RightButton", 1, 10), click(15, "LeftButton", 1, 10), click(3, "RightButton", 1, 10), MENU, click(12, "Button4", 1, 10),
        click(3, "MiddleButton", 1, 10), click(51, "LeftButton", 1, 10), TARGET, click(12, "LeftButton", 1, 10) }
    local out = {}
    for i, b in ipairs(C.Sort(list)) do out[i] = ns.clickCheck.PressWords(b) end
    t:eq(table.concat(out, "; "), "Left click; Right click; Shift + Middle click; Shift + Right click; Ctrl + Left click; Ctrl + Mouse button 4; "
        .. "Alt + Right click; Shift + Ctrl + Left click; Shift + Alt + Left click", "none, Shift, Ctrl, Alt, then two together")
    t:eq(list[1].modifiers, 48, "the list given is left as it was")
end)

ns:Register("test", "click casting: the panel says all is well, or only the clicks that aren't", function(t)
    keep(function(_, C)
        local g = game({ "Regrowth", "Healing Touch", "Thorns" })
        local d = C.Say(source(g, { TARGET, MENU, click(3, "LeftButton", 2, 121), click(3, "RightButton", 2, 122), click(12, "LeftButton", 2, 123), click(12, "RightButton", 1, 11) }))
        t:ok(d.good and d.head == "All your clicks cast your best ranks." and #d.rows == 0 and #d.free == 0, "nine right clicks are one line: " .. d.head)
        d = C.Say(source(g, { TARGET, click(3, "LeftButton", 2, 121), click(12, "LeftButton", 1, 10) }))
        local r = d.rows[1]
        t:ok(#d.rows == 1 and d.head == "1 click doesn't cast your best rank:" and not d.good, d.head)
        t:ok(r.press == "Ctrl + Left click" and r.says == "Thorns: Rank 3, not 4" and r.want == "Thorns" and not r.cant, "what it casts, what it should, and a macro to take")
        t:ok(#d.free == 2 and d.free[1].spell == "Healing Touch" and d.free[2].spell == "Thorns", "Flow's macros on no click: two to take")
        d = C.Say(source(g, { click(3, "LeftButton", 1, 10), click(48, "RightButton", 2, 135) }))
        t:ok(#d.rows == 2 and d.head == "2 clicks don't cast your best rank:" and d.rows[2].says == "its macro is gone" and d.rows[2].cant and not d.rows[2].want, "a macro that's gone")
        d = C.Say(source(game({ "Regrowth" }, 1), { click(3, "LeftButton", 1, 10) }))
        t:ok(d.rows[1].cant:find("No macro place left", 1, true) and not d.rows[1].want, "no room for its macro: why, and nothing to press")
        d = C.Say(source(g, { click(3, "LeftButton", 1, 10) }, { plan = false }))
        t:ok(d.rows[1].cant:find("can't read your macros", 1, true), "no macros to be had: said")
        t:eq(C.Say(source(g, { TARGET, MENU })).head, "No spell is on a click yet.", "none yet")
        t:ok(C.Say(source(g, { TARGET, MENU }, { whole = false })).head:find("hasn't said", 1, true), "the game's bare list isn't taken for none")
        g.sync = function() return { all = {} } end
        t:ok(C.Say(source(g, nil)).head:find("no click casting", 1, true), "a client without it")
    end)
end)

ns:Register("test", "click casting: what you wrote yourself and what you deleted are said with Ctrl only", function(t)
    keep(function(_, C)
        local g = game({ "Healing Touch", "Thorns" })
        g.store.made = { ["F Regrowth"] = true }
        local old = { { spell = "Healing Touch", best = 7, places = { { kind = "macro", macro = "Small", press = "Alt + Left click", cast = 1 }, { kind = "bar", words = "slot 5", cast = 4 } } } }
        local d = C.Say(source(g, { click(3, "LeftButton", 2, 121), click(3, "RightButton", 2, 122) }, { old = old }))
        t:ok(d.good and #d.notes == 2, "neither is called wrong")
        t:ok(#C.HeadTip(d) == 3 and C.HeadTip(d)[3] == ns.tipRows.HINT, "the tooltip is short")
        local all = table.concat(C.HeadTip(d, true), "\n")
        t:ok(all:find("'Small', which asks for Healing Touch Rank 1", 1, true) and all:find("You deleted 'F Regrowth'", 1, true), "with Ctrl: both")
        t:eq(C.FreeTip({ spell = "Thorns", name = "F Thorns" })[3], ns.tipRows.HINT, "an icon's: Ctrl for its macro's name")
    end)
end)

ns:Register("test", "click casting: macros out of date are one line, and why it waits", function(t)
    keep(function(_, C)
        local function look(g, now) return C.UpdateLook(g.sync({ dry = true }), now or {}) end
        t:eq(look(game({ "Regrowth", "Healing Touch", "Thorns" })), nil, "all right: no line at all")
        local words, button, can = look(game({ "Regrowth", "Healing Touch" }))
        t:ok(words == "1 of Flow's macros isn't up to date." and button == "Update" and can, words)
        words, button, can = look(game(), { fight = true })
        t:ok(words == "3 of Flow's macros aren't up to date." and button == "After this fight" and not can, "in a fight")
        words, button, can = look(game(), { busy = true })
        t:ok(words:find("Close the macro window", 1, true) and button == "Update" and not can, "the macro window is open")
        t:eq(look(game({ "Regrowth" }, 1)), nil, "no room for the rest: nothing to press")
    end)
end)

ns:Register("test", "click casting: a press does what the dry look said, a second changes nothing, and it stays when the game refuses", function(t)
    keep(function(CC, C)
        local g = game({ "Healing Touch", "Thorns" })
        g.macros["F Thorns"].body = "/cast Thorns(Rank 1)"
        with(C, "Sync", function(o) return g.sync(o) end, function()
            local dry = C.Look()
            t:ok(C.ToDo(dry) == 2 and g.writes == 0, "the dry look writes nothing")
            t:eq(C.Look(), dry, "and is kept until something changes")
            local did = C.Update()
            t:ok(#did.make == 1 and #did.edit == 1 and g.writes == 2, "the press: one made, one corrected")
            C.Update()
            t:ok(C.ToDo(C.Look()) == 0 and g.writes == 2, "a second press writes nothing")
            t:eq(C.DoneWords(did), "1 made, 1 brought up to date.", "said in few words")
            g.macros["F Thorns"].body, g.refuse["F Thorns"] = "/cast Thorns(Rank 2)", true
            C.Dirty()
            did = C.Update()
            t:eq(C.DoneWords(did), "The game refused: F Thorns.", "refused: said by name")
            t:ok(C.ToDo(C.Look()) == 1 and C.StateOf(C.Look().edit[1]) == "refused", "and it still counts")
            local n = g.writes
            g.sync()
            t:eq(g.writes, n, "Flow by itself doesn't try it over and over")
            g.refuse = {}
            C.Update()
            t:ok(g.writes == n + 1 and C.ToDo(C.Look()) == 0, "a press of yours does")
            g.macros["F Healing Touch"].body, n = "old", g.writes
            C.Dirty()
            CC.InCombat = yes
            t:ok(C.Update() == nil and C.Update("Thorns") == nil and g.writes == n, "nothing is written in a fight")
        end)
    end)
end)

ns:Register("test", "click casting: where a press on Flow's tab goes, and where it stops", function(t)
    keep(function(_, C, O)
        local d = door()
        local b, how = O.Aim(d.g)
        t:ok(b == d.button and how == "open" and d.pages == 1, "the game's own button on its Options page")
        d = door({ shown = true })
        b, how = O.Aim(d.g)
        t:ok(b == d.x and how == "close" and d.pages == 0, "its window is open: its own X, which asks about unsaved changes")
        d = door({ fight = true })
        b, how = O.Aim(d.g)
        t:ok(b == nil and how == "fight" and d.pages == 0, "a fight: nothing is asked of the game")
        d = door({ norow = true })
        b, how = O.Aim(d.g)
        t:ok(b == nil and how == "row", "the page has no such button to press")
        t:ok(O.WhyNot("row"):find("Press the game's", 1, true), "said there")
        d = door({ none = true })
        t:ok(select(2, O.Aim(d.g)) == "none" and d.pages == 0 and not O.Ready(d.g), "a client without it")
        d = door({ mark = true })
        b, how = O.Aim(d.g)
        t:ok(b == nil and how == "marked" and d.pages == 0, "a mark on the way: Options isn't even opened")
        O.marked = nil
        d = door({ rowMark = true })
        local _, h, by = O.Aim(d.g)
        t:ok(h == "marked" and by == "SomeAddon" and d.pages == 1, "a mark on the button itself: the press stops there")
        t:ok(select(2, O.Aim(door().g)) == "marked" and not O.Ready(door().g), "remembered until a reload")
        local words = O.WhyNot("marked", by, "/clickcasting")
        t:ok(words:find("type /clickcasting", 1, true) and words:find("SomeAddon", 1, true), "what to do, and who: " .. words)
        t:ok(O.WhyNot("none", nil, nil):find("Escape, Options, Key Bindings", 1, true), "no command on this client: none said")
        t:ok(O.Lines(door().g)[1]:find("marked by SomeAddon", 1, true), "the diagnostics say it")
        O.passed = { at = 100, from = "by Flow's tab" }
        t:ok(O.WayNow(101) == "by Flow's tab" and O.WayNow(110) == "by hand", "a window that comes up right after a press is that press's")
        local a, e, why = C.Way("fight")
        t:ok(a and not e and why:find("After it", 1, true), "the panel in a fight: a grey button, and why")
        t:ok(C.Way("marked", "X", "/clickcasting") == false and C.Way() == true, "a mark: no button; else a button")
    end)
end)

ns:Register("test", "click casting: the game's own way there is what Flow goes by on this client", function(t)
    local G = ns.clickOpen.G
    if not (G.Can() and _G.ToggleClickBindingFrame) then t:ok(true, "no click casting here") return end
    t:eq(type(_G.Settings.ClickCastInitializer.data.buttonClick), "function", "the row on Options, Key Bindings has its press")
    t:ok(issecurevariable("ToggleClickBindingFrame"), "nobody has put a function of their own in its place")
end)

ns:Register("test", "click: Flow Click Casting: the tab, its secure button, the panel by itself, a fight", function(t)
    keep(function(CC, C, O)
        local g, d = game({ "Healing Touch", "Thorns", "Regrowth" }), door()
        with(C, "Sync", function(o) return g.sync(o) end, function()
        with(C, "Source", function() return source(g, { TARGET, click(12, "LeftButton", 1, 10) }, { plan = C.Look() }) end, function()
        with(C, "Busy", function() return false end, function()
        with(C, "WindowOpen", function() return d.shown or false end, function()
            local was = {}
            for k, fn in pairs(d.g) do was[k] = O.G[k]; O.G[k] = fn end
            local ok, err = pcall(function()
                if C.IsOpen() then C.Toggle() end
                local tab = ns:Get("gameButton", "clickCasting")
                t:ok(tab.beside == "spellbook" and tab.label == "Flow Click Casting" and tab.arm, "a tab beside Flow Key Bindings")
                t:eq(ns:Get("gameButton", "clickCastingGame"), nil, "none on the game's own window: the panel comes with it")
                -- The secure button over it.
                local link, tips = CreateFrame("Button", nil, UIParent), 0
                link:SetSize(80, 20); link:SetPoint("BOTTOMLEFT", 10, 10)
                function link.GetLeft() return 10 end
                function link.GetBottom() return 10 end
                link:SetScript("OnEnter", function() tips = tips + 1 end)
                if not InCombatLockdown() then
                    t:ok(tab.arm(link) and O.ArmedOn(link), "the mouse on the tab: the secure button lies over it")
                    local b = O._Over()
                    t:runs("its tooltip", b:GetScript("OnEnter"), b)
                    t:eq(tips, 1, "the tab's own tooltip")
                    t:runs("press", O.Pre, b)
                    t:ok(d.pages == 1 and O.passed.from == "by Flow's tab" and b.how == "open", "the page is opened and the press passed on")
                    d.shown = true
                    t:runs("after", O.Post, b)
                    t:ok(O.last.opened and not O.ArmedOn(link), "it opened, and the button is gone")
                    t:ok(not tab.arm(link), "Flow's panel closed meanwhile: a press on the tab is the tab's own")
                    d.shown = false
                    link:Hide()
                    t:ok(not tab.arm(link), "a hidden tab is never covered")
                end
                -- The panel by itself.
                t:runs("/flow clicking", ns.commands.clicking)
                local f = C._Frame()
                t:ok(C.IsOpen() and tab.isOpen() and f.open:IsShown() and f.open:IsEnabled(), "a typed command: the panel, with a button that opens the game's window")
                t:ok(f.head.text:GetText() == "1 click doesn't cast your best rank:" and f.rows[1]:IsShown() and not f.rows[1].go:IsShown(), "what's wrong, and nothing to take yet")
                CC.InCombat, d.fight = yes, true
                C.Paint()
                t:ok(f:IsShown() and not f.open:IsEnabled() and f.status:GetText():find("in a fight", 1, true), "in a fight: the button grey, and why")
                CC.InCombat, d.fight = function() return false end, false
                C.Paint()
                t:ok(f.open:IsEnabled(), "after it: back")
                t:runs("X", f.close:GetScript("OnClick"), f.close)
                t:ok(not C.IsOpen(), "the X closes it")
                ns.gameButtons.Click("clickCasting")
                t:ok(C.IsOpen(), "the tab where the secure button isn't: the panel")
                C.Toggle()
            end)
            for k in pairs(d.g) do O.G[k] = was[k] end
            if not ok then error(err, 0) end
        end) end) end) end)
    end)
end)

ns:Register("test", "click: Flow Click Casting beside the game's window: taking a macro, one made first, a mark", function(t)
    keep(function(CC, C)
        local g = game({ "Healing Touch", "Regrowth" })
        local taken, realTake = nil, C.Take
        with(C, "Sync", function(o) return g.sync(o) end, function()
        with(C, "Source", function() return source(g, { TARGET, click(12, "LeftButton", 1, 10) }, { plan = C.Look() }) end, function()
        with(C, "Busy", function() return false end, function()
        with(C, "WindowOpen", yes, function()
        with(C, "IndexOf", function(name) return g.macros[name] and g.macros[name].idx end, function()
        with(C, "Take", function(row) return realTake(row, function(i) taken = i end) end, function()
            C.Open()
            local f = C._Frame()
            local r = f.rows[1]
            t:ok(r.go:IsShown() and r.says:GetText() == "Thorns: Rank 3, not 4" and not f.open:IsShown(), "the one that's wrong, with Take")
            t:ok(f.icons[1]:IsShown() and f.icons[2]:IsShown() and not (f.icons[3] and f.icons[3]:IsShown()), "two macros on no click")
            t:runs("Take", r.go:GetScript("OnClick"), r.go)
            t:ok(g.macros["F Thorns"] and taken == g.macros["F Thorns"].idx, "its macro wasn't there: made, and on your cursor")
            t:ok(f.status:GetText():find("Now click the Ctrl + Left click line there, then Save", 1, true), "and the next step: " .. tostring(f.status:GetText()))
            taken = nil
            t:runs("an icon", f.icons[1]:GetScript("OnClick"), f.icons[1])
            t:ok(taken == g.macros[f.icons[1].row.name].idx and f.status:GetText():find("empty line", 1, true), "an icon's macro")
            taken = nil
            t:runs("drag", r:GetScript("OnDragStart"), r)
            t:ok(taken ~= nil, "dragging a line takes it too")
            for _, part in ipairs({ r, f.icons[1], f.head }) do
                t:runs("tooltip", part:GetScript("OnEnter"), part)
                part:GetScript("OnLeave")(part)
            end
            CC.InCombat, taken = yes, nil
            C.Paint()
            t:ok(not r.go:IsEnabled() and not C.Take(r.row) and taken == nil and f.status:GetText():find("in a fight", 1, true), "in a fight nothing is taken, and it says why")
            CC.InCombat = function() return false end
            ns.db.clickMacros.window = { at = 1, way = "by Flow's tab", by = "Flow" }
            C.Paint()
            t:ok(f.status:GetText():find("Don't change anything here yet", 1, true), "a mark on the game's window: said before you change anything")
            C.Closed()
            t:ok(not C.IsOpen(), "it goes with the game's window")
        end) end) end) end) end) end)
    end)
end)

ns:Register("test", "click casting: what came of the game's window, and whether it's still there after a reload", function(t)
    keep(function(CC, C)
        local a, b = { TARGET, click(3, "LeftButton", 2, 121) }, { TARGET, click(3, "LeftButton", 2, 122), click(12, "LeftButton", 1, 10) }
        local st, list = ns.db.clickMacros, a
        local function lines() return table.concat(CC.ReadLines(st, tostring), "\n") end
        with(CC, "Read", function() return list end, function()
        with(CC, "NoteWindow", function() end, function()
        with(C, "Opened", function() end, function()
            CC.WindowOpened({})
            t:ok(lines():find("opened %d+ by hand: clean, its Save is the game's own; still open"), lines())
            t:eq(CC.WindowDone(a), "closed with nothing changed", "only looked at")
            t:ok(st.saved == nil and CC.WindowDone(a) == nil, "nothing to look for later")
            CC.WindowOpened({})
            CC.open.pending = true
            t:eq(CC.WindowDone(a), "closed with changes that weren't saved", "closed without Save")
            CC.WindowOpened({})
            CC.open.pending = true
            CC._Refused("Flow", "SomethingElse()")
            CC._Refused("Flow", "C_ClickBindings.SetProfileByInfo()")
            t:eq(CC.WindowDone(a), "its Save was refused (Flow blamed)", "the game blocked it")
            ns.clickOpen.passed = { at = GetTime(), from = "by Flow's tab" }
            CC.WindowOpened({})
            CC.open.pending = true
            t:eq(CC.WindowDone(b), "a change went through", "saved")
            t:ok(lines():find("by Flow's tab", 1, true) and lines():find("not looked for since", 1, true), lines())
        end) end) end)
        local s = st.saved
        t:eq(CC.CheckKept(st, b, s.spec), nil, "the same session: nothing to tell yet")
        CC.savedNow = false
        t:eq(CC.CheckKept(st, b, "another"), nil, "another specialization has a list of its own")
        t:ok(CC.CheckKept(st, b, s.spec) == true and lines():find("still there", 1, true), "after a reload: still there")
        s.kept = nil
        t:eq(CC.CheckKept(st, { TARGET, click(3, "LeftButton", 2, 125), click(12, "LeftButton", 1, 10) }, s.spec), true, "its macro stands elsewhere in the list now: the same click")
        s.kept = nil
        t:ok(CC.CheckKept(st, a, s.spec) == false and lines():find("not the same any more", 1, true), "gone: said")
        st.window.by = "Flow"
        t:ok(lines():find("marked by Flow", 1, true), "whose mark the game's window carried")
    end)
end)

ns:Register("test", "click casting: the old-rank rows in Flow Improvements and /flow ranks fix", function(t)
    local O = ns.oldRanks
    local function entry(spell, ...) return { spell = spell, best = 4, cast = 3, places = { ... } } end
    local onClick, onBar = { kind = "click", words = "Ctrl + Left click", cast = 3 }, { kind = "bar", words = "slot 5", slot = 5, cast = 3, id = 1 }
    local own = { kind = "macro", macro = "Small", words = "your macro", cast = 1 }
    local put, open, armed = 0, 0, nil
    local rows = O.Advice({ entry("Thorns", onClick), entry("Rebirth", onClick, onBar), entry("Swipe", own) },
        function() put = put + 1 end, function() open = open + 1 end, function(_, after, still) armed = { after = after, still = still } return true end)
    t:runs("a click of yours", ns.advisor.Open, rows[1])
    t:ok(open == 1 and put == 0 and rows[1].openLabel:find("the game's Click Casting", 1, true), "opens it")
    t:runs("with a bar slot too", ns.advisor.Open, rows[2])
    t:ok(open == 2 and put == 1, "the bar at once, and opens it")
    t:ok(rows[2].arm({}, yes) and armed.still == yes, "its row hands the press to the secure button")
    armed.after()
    t:eq(put, 2, "and the bar is put right after that press as well")
    t:eq(ns.advisor.LinkOf(rows[3], function() end), nil, "a rank in a macro you wrote: no link, only how to change it")
    local said = 0
    with(ns, "Print", function() said = said + 1 end, function()
    with(ns.clickCasting, "Open", function() open = open + 1 end, function()
    with(O, "PutOnBars", function() return 1, "done" end, function()
        with(O, "List", function() return { entry("Rebirth", onClick, onBar) } end, function() t:eq(table.concat({ O.Fix() }, " "), "1 1", "one slot put right, one click left") end)
        t:ok(open == 3 and said == 1, "the panel for the click")
        with(O, "List", function() return { entry("Rebirth", onBar) } end, O.Fix)
        t:eq(open, 3, "only bars: nothing to open")
        with(O, "List", function() return {} end, O.Fix)
        t:ok(open == 3 and said == 3, "nothing at all: said")
    end) end) end)
end)

ns:Register("test", "click casting: where the panel stands beside the game's window", function(t)
    local C = ns.clickCasting
    local left, top = C.Beside({ { left = 0, right = 460, top = 900 }, { left = 500, right = 1260, top = 880 } }, 290, 2133)
    t:ok(left == 1268 and top == 900, "right of the last window open")
    t:eq((C.Beside({ { left = 700, right = 1900, top = 900 } }, 290, 2133)), 402, "no room there: left of it")
    t:eq(C.Beside({ { left = 100, right = 1900, top = 900 } }, 290, 2133), nil, "nor there: it stays where it is")
    t:ok(not (ns.infoBar and ns.infoBar.GameHasIcon) or ns.infoBar.GameHasIcon(C.ICON) ~= false, "its picture is one the game has")
end)
