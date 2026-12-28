-------------------------------------------------------------------------------
-- Flow - Tests/FollowSwing.lua
-- (0.35.1044) What the buttons-by-situation lane had left: buttons 2 to 4 follow a change of form in a fight
-- (FormFollow.lua), the swing timer on every face (SwingEdge.lua), and whether Flow Buttons' View strip fits
-- (ButtonsSituations.lua V.Overflow).
-------------------------------------------------------------------------------
local _, ns = ...

ns:Register("test", "buttons: buttons 2 to 4's presses for every form, handed over at the pull", function(t)
    local FF = ns.formFollow
    local btn, p = {}, { shift = {}, alt = {} }
    -- Buttons 3 and 4: the key, each modifier's attributes on the button, and each small icon's own button.
    local list = FF.TargetsOf(3, btn, p, "extra")
    t:eq(#list, 12, "the key and four modifiers, each for its key's click and for the mouse, two small icons")
    t:ok(list[1].slot == "key" and list[1].pre == "" and list[1].suf == "", "the key: type, spell, unit")
    t:ok(list[2].slot == "key" and list[2].pre == "*" and list[2].suf == "-flowkey", "and as a key with a modifier in it clicks (EmptyPress.lua)")
    local more
    for _, e in ipairs(list) do if e.slot == "more" and e.frame == btn then more = e end end
    t:ok(more and more.pre == "ctrl-shift-" and more.suf == "1", "Ctrl + Shift: ctrl-shift-type1 (ExtraButton.lua X.Attrs)")
    -- Button 2: its modifiers by the click name its keys send (CareKeys.lua K.BUTTON).
    list = FF.TargetsOf(2, btn, nil, "self", { shift = "careshift", ctrl = "carectrl" })
    t:eq(#list, 4, "the key (under two names) and the two modifiers it has")
    t:ok(list[3].pre == "*" and list[3].suf == "-careshift", "Shift: *type-careshift")
    t:eq(#FF.TargetsOf(2, nil, nil, "self"), 0, "no button: nothing")
    -- The condition: each form by its number, else 0.
    t:eq(FF.Cond({ { name = "Bear Form", index = 1 }, { name = "Cat Form", index = 3 } }), "[form:1] 1; [form:3] 3; 0", "the forms, then none")
    t:eq(FF.Cond({}), nil, "no forms: no handler")
    t:eq(FF.Cond({ { name = "x", index = 9 } }), nil, "past the states the handler takes: none")
    -- Each press in each form.
    local cat = { [2] = { key = { step = { spell = "Ferocious Bite" } }, shift = { step = { spell = "Rip", unit = "target" } },
                          alt = { step = { spell = "Faerie Fire" }, pick = true }, ctrl = { step = { spell = "Mark of the Wild" } } } }
    local harmful = function(s) return s ~= "Mark of the Wild" end
    local s, u = FF.Entry(cat, 2, "key", nil, false, harmful)
    t:ok(s == "Ferocious Bite" and u == "target", "another form: its table's spell, on your target")
    s, u = FF.Entry(cat, 2, "ctrl", nil, false, harmful)
    t:ok(s == "Mark of the Wild" and u == "player", "a helpful one: on you")
    t:eq((FF.Entry(cat, 2, "alt", nil, false, harmful)), "", "following Flow's pick: left as it is (the key's own handler)")
    t:eq((FF.Entry(cat, 2, "more", nil, false, harmful)), "", "nothing in that form's table: left as it is")
    t:eq((FF.Entry({ [2] = { key = { step = { item = 5512 } } } }, 2, "key", nil, false, harmful)), "", "an item: left as it is")
    s, u = FF.Entry(cat, 2, "key", { spell = "Maul", unit = "target" }, true, harmful)
    t:ok(s == "Maul" and u == "target", "the form you pulled in: what the press holds, so going back puts it back")
    t:eq((FF.Entry(cat, 2, "key", nil, true, harmful)), "", "an empty press there: left empty")
    -- What a press holds, from its attributes.
    local attrs = { ["ctrl-shift-type1"] = "spell", ["ctrl-shift-spell1"] = "Rake", ["ctrl-shift-unit1"] = "target", type = "item" }
    local get = function(n) return attrs[n] end
    local held = FF.Held({ pre = "ctrl-shift-", suf = "1" }, get)
    t:ok(held and held.spell == "Rake" and held.unit == "target", "read back from the button")
    t:eq(FF.Held({ pre = "", suf = "" }, get), nil, "an item on the key: not a spell")
    t:ok(FF.SNIPPET:find("newstate", 1, true) and FF.SNIPPET:find("PlayerInCombat", 1, true), "the handler acts only in a fight, on the new state")
end)

ns:Register("test", "buttons: form follow arms at the pull for Fight buttons, and says so in the diagnostics", function(t)
    local FF = ns.formFollow
    t:ok(type(FF.Lines()[1]) == "string" and FF.Lines()[1]:find("form follow", 1, true) ~= nil, "a diagnostics line: " .. tostring(FF.Lines()[1]))
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local forms = ns.api.StanceSpells()
    local okA, n = pcall(FF.Arm)
    t:ok(okA, "arming doesn't fail: " .. tostring(n))
    if #forms == 0 then t:eq(n, false, "no forms: nothing to follow") return end
    local h = FF._Header()
    if n == false then t:ok(FF.last == nil or FF.last.off or FF.last.none, "not armed, and the line says why") return end
    t:ok(h and h:GetAttribute("count") == #FF.Targets(), "every press of every Fight button past button 1 is watched")
    t:ok(h:GetAttribute("_onstate-flowfollow") == FF.SNIPPET, "the handler's script is set")
end)

ns:Register("test", "buttons: the swing timer on every face", function(t)
    local SW = ns.swingEdge
    t:eq(SW.Progress(10, 2, 11), 0.5, "half way to the next swing")
    t:eq(SW.Progress(10, 2, 10), 0, "just swung")
    t:eq(SW.Progress(10, 2, 13), 1, "a swing seen, and none since: full")
    t:near(SW.Progress(10, 2, 13, true), 0.5, 0.001, "counted from the start: the next one's half way")
    t:eq(SW.Progress(nil, 2, 11), nil, "no swing yet: nothing")
    t:eq(SW.Progress(10, nil, 11), nil, "weapon speed hidden: nothing")
    t:eq(SW.Progress(12, 2, 11), nil, "a time ahead of now: nothing")
    if InCombatLockdown() then return end
    local saved = ns.db.rotation and ns.db.rotation.swingEdge
    local face = CreateFrame("Frame", nil, UIParent)
    face:SetSize(30, 30)
    face:Show()
    local ok, err = pcall(function()
        local l = SW.LineFor(face)
        t:ok(l and face.flowSwing == l, "a face gets a line")
        t:eq(SW.LineFor(face), l, "once")
        local P = ns.pressFace
        t:eq(P.PartsOf(face).swing, l, "the face's swing part is it")
        ns.db.rotation = ns.db.rotation or {}
        ns.db.rotation.swingEdge = nil
        SW.Paint(0.4)
        t:ok(l:IsShown() and math.abs(l:GetValue() - 0.4) < 0.01, "on by default: drawn, 0.4 along")
        ns.db.rotation.swingEdge = false
        SW.Paint(0.4)
        t:ok(not l:IsShown(), "unticked: not drawn")
        ns.db.rotation.swingEdge = nil
        SW.Paint(nil)
        t:ok(not l:IsShown(), "no swing: not drawn")
        t:ok(SW.Lines()[1]:find("swing timer", 1, true) ~= nil, "a diagnostics line that names its source")
    end)
    SW._lines[face] = nil
    face:Hide()
    if ns.db.rotation then ns.db.rotation.swingEdge = saved end
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: every control in Flow Buttons is measured against the window", function(t)
    local V = ns.buttonsView
    local over, name = V.Overflow(500, { pick = 480, all = 520, use = 300 })
    t:ok(over == 20 and name == "all", "the furthest one, 20 px out")
    over = V.Overflow(500, { pick = 480 })
    t:eq(over, -20, "inside: below zero")
    t:eq(V.Overflow(nil, { pick = 1 }), nil, "no window: no measure")
    t:ok(V.FitLines()[1]:find("Flow Buttons", 1, true) ~= nil, "a diagnostics line")
    if InCombatLockdown() then return end
    local BE = ns.buttonEdit
    local wasOpen = BE.active
    local ok, err = pcall(function()
        if not V:Open("all") then return end
        for _, at in ipairs({ "all", 1, 2, 3, 4 }) do
            if at == "all" or at <= ns.buttons.Count() then
                V.SetTab(at)
                local o, who = V.MeasureFit()
                t:ok(o == nil or o <= 1, string.format("tab %s fits inside the window (%s, %s px)", tostring(at), tostring(who), tostring(o and math.floor(o))))
            end
        end
    end)
    if not wasOpen and BE.active then BE.Leave() end
    t:ok(ok, "ran: " .. tostring(err))
end)
