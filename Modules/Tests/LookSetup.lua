-------------------------------------------------------------------------------
-- Flow - Tests/LookSetup.lua
-- The Flow Look window (26.51.11): the macro's lines, the whole names seen for a part of one, the two steps,
-- the "someone else's" warning, Flow Top Bar's Look item, and nothing of the game's tainted.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
-- Several stand-ins at once: list { { tbl, key, value } }.
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end

ns:Register("test", "Flow Look: the macro's lines for one mob, several, too long, and odd characters", function(t)
    local L = ns.look
    local one = { { name = "Hatefury Shadowstalker", whole = true } }
    local body, dropped, fits = L.SetupBody(one, "Faerie Fire", { exact = true })
    t:eq(body, "#showtooltip\n/cleartarget [dead][help]\n/targetexact Hatefury Shadowstalker\n/cast [harm,nodead] Faerie Fire", "one mob: the lines asked for")
    t:ok(fits and #dropped == 0, "it fits")
    body = L.SetupBody(one, "Faerie Fire", { exact = true, click = true })
    t:ok(body:find("#showtooltip\n/click FlowLookButton\n/cleartarget", 1, true) == 1, "the press counted on Flow Look's button, after #showtooltip")
    t:ok(L.SetupBody(one, "Faerie Fire", { exact = false }):find("\n/target Hatefury Shadowstalker\n", 1, true) ~= nil, "no /targetexact on the client: /target")
    t:eq(L.SetupBody(one, nil, { exact = true }), "/cleartarget [dead][help]\n/targetexact Hatefury Shadowstalker", "no spell: no #showtooltip, no /cast")
    -- Several: the first choice goes last, so it's the one you end up with when both are in reach.
    body = L.SetupBody({ { name = "Rak'shiri", whole = true }, { name = "Echeyakee", whole = true } }, "Moonfire", { exact = true })
    t:ok(body:find("/targetexact Echeyakee\n/targetexact Rak'shiri\n/cast [harm,nodead] Moonfire", 1, true) ~= nil, "several: one line each, the first choice last: " .. body)
    t:ok(body:find("/targetexact Rak'shiri", 1, true) ~= nil, "an apostrophe stays")
    -- A part of a name not seen yet: /target, whatever the client has.
    t:ok(L.SetupBody({ { name = "rak", whole = false } }, nil, { exact = true }):find("/target rak", 1, true) ~= nil, "a part: /target")
    -- Too long: the press line goes first, then the last choices; the first stays.
    local many = {}
    for i = 1, 12 do many[i] = { name = "Very Long Mob Name Number " .. i, whole = true } end
    body, dropped, fits = L.SetupBody(many, "Faerie Fire (Feral)", { exact = true, click = true })
    t:ok(#body <= L.MACRO_MAX, "never over 255 characters (" .. #body .. ")")
    t:ok(fits and #dropped > 0, "fits, with some left out")
    t:ok(not body:find("/click", 1, true), "the press line went first")
    t:ok(body:find("/targetexact Very Long Mob Name Number 1\n/cast", 1, true) ~= nil, "the first choice is kept")
    t:eq(dropped[#dropped], "Very Long Mob Name Number 12", "the last choice left out")
    local _, _, huge = L.SetupBody({ { name = string.rep("x", 300), whole = true } }, "Faerie Fire", {})
    t:ok(huge == false, "one name too long for any macro: doesn't fit")
    -- Odd characters: never a new line, a condition or a second command from a name.
    t:eq(L.CleanName("Evil;\n/run Bad[x]"), "Evil /run Bad x", "line breaks, ; [ ] taken out")
    body = L.SetupBody({ "Evil;\n/run X", "" }, nil, { exact = true })
    local lines = 0
    for _ in body:gmatch("[^\n]+") do lines = lines + 1 end
    t:eq(lines, 2, "one /targetexact line for it, an empty name dropped: " .. body)
    t:eq(L.MacroSpell("Faerie Fire (Feral)"), "Faerie Fire (Feral)()", "a spell ending in brackets gets () so the game doesn't read a rank")
    t:eq(L.MacroSpell("Moonfire"), "Moonfire", "a plain spell as it is")
    t:ok(L.SameBody("a\nb\n", "a\nb") and not L.SameBody("a", "b"), "a line break at the end doesn't count")
    t:ok(L.IsOurs("#showtooltip\n/click FlowLookButton") and not L.IsOurs("/say hi"), "Flow's own macro: its press line")
end)

ns:Register("test", "Flow Look: a part of a name becomes the whole name seen (the Shadowstalker report)", function(t)
    local L = ns.look
    local full = {}
    t:ok(L.LearnFull(full, "shadowstalker", "Hatefury Shadowstalker"), "seen: learned")
    t:ok(not L.LearnFull(full, "shadowstalker", "Hatefury Shadowstalker"), "once")
    t:ok(not L.LearnFull(full, "Echeyakee", "echeyakee"), "the whole name already: nothing to learn")
    t:ok(not L.LearnFull(full, "wolf", "Kobold Miner"), "a name that doesn't hold it: never")
    t:ok(not L.LearnFull(nil, "a", "ab") and not L.LearnFull(full, nil, "x"), "nothing to keep it in: no error")
    for i = 1, 6 do L.LearnFull(full, "gnoll", "Gnoll " .. i) end
    t:eq(#full.gnoll, L.FULL_MAX, "at most " .. L.FULL_MAX .. " for one part")
    local e, unseen = L.MacroEntries({ "shadowstalker", "rak" }, false, false, full)
    t:eq(e[1].name, "Hatefury Shadowstalker", "the whole name goes into the macro")
    t:ok(e[1].whole and not e[2].whole, "whole, and the part not seen yet stays a part")
    t:eq(unseen[1], "rak", "and is named as not seen")
    local body = L.SetupBody(e, "Faerie Fire", { exact = true })
    t:ok(body:find("/target rak\n/targetexact Hatefury Shadowstalker\n", 1, true) ~= nil, "the whole name with /targetexact, the part with /target: " .. body)
    e = L.MacroEntries({ "Echeyakee" }, true, false, full)
    t:ok(e[1].name == "Echeyakee" and e[1].whole, "Exact name only: as typed, whole")
    e = L.MacroEntries({ "Hogger" }, false, true, full)
    t:ok(e[1].whole, "the step's mob: its whole name")
    e = L.MacroEntries({ "Hogger", "hogger" }, true, false, full)
    t:eq(#e, 1, "the same name twice: once")
    -- The old macro (not set up) gets the whole names too.
    local d = ns.db.look
    local was = d.full
    d.full = { shadowstalker = { "Hatefury Shadowstalker" } }
    local ok, err = pcall(function()
        local names, exact = L.Resolved({ "shadowstalker" }, false, false)
        t:eq(names[1], "Hatefury Shadowstalker", "the old macro: the whole name")
        t:ok(exact, "and /targetexact")
        local mb = L.PickBody({ how = "look" }, names, exact, "Faerie Fire")
        t:ok(mb:find("/targetexact Hatefury Shadowstalker", 1, true) ~= nil, "its lines: " .. mb)
    end)
    d.full = was
    t:ok(ok, "resolved" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "Flow Look: the set-up's two steps say done, or what the button will do", function(t)
    local L = ns.look
    local want = "#showtooltip\n/click FlowLookButton\n/cleartarget [dead][help]\n/targetexact X\n/cast [harm,nodead] Faerie Fire"
    local s = L.MacroStep(nil, nil)
    t:ok(not s.done and not s.button, "nothing to look for: pick a mob")
    s = L.MacroStep(want, nil, nil, false)
    t:ok(not s.done and s.button == "Make it" and s.text:find("this character's", 1, true), "no macro: Make it (this character's)")
    s = L.MacroStep(want, want .. "\n", true)
    t:ok(s.done and not s.button, "the same lines: done")
    s = L.MacroStep(want, "/click FlowLookButton\n/cleartarget", true)
    t:eq(s.button, "Update", "Flow's own, older: Update")
    s = L.MacroStep(want, "/say hi", false)
    t:ok(s.button == "Overwrite" and s.text:find("other lines", 1, true) and s.text:find("the account's", 1, true), "another macro of that name: says it overwrites it: " .. s.text)
    t:ok(L.MacroStep(want, nil, nil, true).disabled, "in a fight: the button waits")
    s = L.KeyStep("", nil, true)
    t:ok(not s.done and not s.button, "no key: pick one")
    s = L.KeyStep("F12", "MACRO " .. L.MACRO, true)
    t:ok(s.done, "the key runs the macro: done")
    s = L.KeyStep("F12", nil, false)
    t:ok(not s.button and s.text:find("Make the macro first", 1, true), "no macro yet: make it first")
    s = L.KeyStep("F12", "", true)
    t:ok(s.button == "Bind it" and s.text:find("F12 does nothing", 1, true), "a free key: Bind")
    s = L.KeyStep("F12", "MACRO Mine", true, L.ActionWords("MACRO Mine"))
    t:ok(s.text:find("the macro \"Mine\"", 1, true) and s.button == "Bind it", "a key in use: says what it does now: " .. s.text)
    t:eq(L.ActionWords("SPELL Moonfire"), "Moonfire", "a spell in words")
    t:eq(L.ActionWords(nil), "nothing", "nothing on it")
end)

ns:Register("test", "Flow Look: says once when your target is someone else's; Flow Top Bar's words", function(t)
    local L = ns.look
    t:ok(L.TagWarn(true, true, false, "g1", nil), "tagged by someone else: said")
    t:ok(not L.TagWarn(true, true, false, "g1", "g1"), "once for that mob")
    t:ok(L.TagWarn(true, true, false, "g2", "g1"), "another one: said again")
    t:ok(not L.TagWarn(true, false, false, "g1", nil), "free: nothing")
    t:ok(not L.TagWarn(true, true, true, "g1", nil), "dead: nothing")
    t:ok(not L.TagWarn(false, true, false, "g1", nil), "not one Flow Look looks for: nothing")
    t:eq(L.BarText(nil), nil, "nothing read: n/a, as every item of the bar")
    t:eq(L.BarText({}), nil, "a value of the wrong kind: n/a too")
    t:eq(L.BarText({ looking = false }), "Off", "not looking: Off")
    t:eq(L.BarText({ looking = true, who = { "Hatefury Shadowstalker" }, key = "F12" }), "Hatefury Shadowstalker · F12", "who and the key")
    t:eq(L.BarText({ looking = true, who = { "A", "B" } }), "A +1", "several, no key")
end)

ns:Register("test", "click: Flow Look's window: Pick, the spell, Make it, Bind and Look do what they say", function(t)
    local L = ns.look
    if InCombatLockdown() then return end
    local d = ns.db.look
    local keep = {}
    local fields = { "names", "exact", "key", "spell", "macro", "shown", "history", "boundKey" }
    for _, k in ipairs(fields) do keep[k] = d[k] end
    local wrote, bound, said = {}, {}, {}
    local rows
    local f
    local ok, err = pcall(withAll, {
        { L, "WriteMacro", function(body) wrote[#wrote + 1] = body; return true end },
        { L, "BindMacroKey", function(key) bound[#bound + 1] = key; return true end },
        { L, "SafeApply", function() return true end },
        { L, "ScanPlates", function() return 0 end },
        { L, "_Vignettes", function() end },
        { ns, "Print", function(_, s) said[#said + 1] = s end },
        { ns.menu, "Open", function(_, r) rows = r end },
    }, function()
        d.names, d.exact, d.key, d.spell = { "Hatefury Shadowstalker" }, true, "F12", "Faerie Fire"
        f = L.OpenAsk()
        t:ok(f and f:IsShown(), "the Flow Look window opens")
        t:eq(f.box:GetText(), "Hatefury Shadowstalker", "with the mob")
        t:ok(f.mobNote:GetText():find("In the macro: Hatefury Shadowstalker", 1, true) ~= nil, "it says what goes into the macro: " .. f.mobNote:GetText())
        t:eq(f.spellBtn:GetText(), "Faerie Fire", "the spell you picked")
        t:ok(f.lines:GetText():find("/targetexact Hatefury Shadowstalker", 1, true) ~= nil or not L.HasTargetExact(), "the lines are shown")
        -- Pick...
        rows = nil
        f.pickBtn:GetScript("OnClick")(f.pickBtn)
        t:ok(type(rows) == "table" and rows[1] and rows[1].title, "Pick... opens the list of mobs")
        -- The spell's list: Flow's pick first; choosing it shows it.
        rows = nil
        f.spellBtn:GetScript("OnClick")(f.spellBtn)
        t:ok(type(rows) == "table" and rows[2] and rows[2].text:find("Flow picks", 1, true), "the spell button opens the spells, Flow's pick first")
        if rows and rows[2] then rows[2].func() end
        t:eq(f.spell, nil, "Flow picks: chosen")
        t:ok(f.spellBtn:GetText():find("Flow picks", 1, true) ~= nil, "and shown")
        f.spell = "Faerie Fire"
        -- Step 1: Make it / Update / Overwrite.
        f.step1.btn:GetScript("OnClick")(f.step1.btn)
        t:eq(#wrote, 1, "step 1 writes the macro")
        t:ok(wrote[1] and wrote[1]:find("Hatefury Shadowstalker", 1, true) and wrote[1]:find("/cast [harm,nodead] Faerie Fire", 1, true), "with the mob and the spell: " .. tostring(wrote[1]))
        t:ok(d.macro == true, "Flow Look now keeps that macro")
        -- Step 2: Bind.
        f.step2.btn:GetScript("OnClick")(f.step2.btn)
        t:eq(bound[1], "F12", "step 2 puts the key on it")
        -- Look: saves and closes.
        f.box:SetText("Echeyakee")
        f.lookBtn:GetScript("OnClick")(f.lookBtn)
        t:eq(d.names and d.names[1], "Echeyakee", "Look saves what to look for")
        t:ok(not f:IsShown(), "and closes the window")
        -- Close.
        L.OpenAsk()
        f.closeBtn:GetScript("OnClick")(f.closeBtn)
        t:ok(not f:IsShown(), "Close closes it")
    end)
    if f then f:Hide() end
    for _, k in ipairs(fields) do d[k] = keep[k] end
    t:ok(ok, "the clicks ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: Flow Top Bar's Look item: a shut eye when off, who and the key when looking, a click opens Flow Look", function(t)
    local L, IB = ns.look, ns.infoBar
    local def = ns:Get("infoBarItem", "look")
    t:ok(def ~= nil, "Look is one of Flow Top Bar's items")
    if not (def and IB) then return end
    local _, class = UnitClass("player")
    local offered = false
    for _, id in ipairs(IB.Available(class)) do if id == "look" then offered = true end end
    t:ok(offered, "right-click the bar: Look is offered")
    local off = IB.Tiles({ "look" }, { look = { looking = false } })[1]
    t:ok(off and off.icon == L.EYE_SHUT and off.text == "Off", "not looking: a shut eye, Off")
    local on = IB.Tiles({ "look" }, { look = { looking = true, who = { "Hatefury Shadowstalker" }, key = "F12" } })[1]
    t:ok(on and on.icon == L.EYE_OPEN and on.text == "Hatefury Shadowstalker · F12", "looking: the eye open, who and the key")
    local okS, state = pcall(L.BarState)
    t:ok(okS and type(state) == "table", "it reads what Flow Look does now")
    local opened = false
    local okC, how
    with(L, "OpenAsk", function() opened = true end, function() okC, how = pcall(IB.ClickItem, "look", "LeftButton") end)
    t:ok(okC and how == "click" and opened, "a click opens the Flow Look window")
    local okR, rows = pcall(IB.ItemRows, "look")
    local text = ""
    if okR then for _, r in ipairs(rows) do text = text .. "|" .. tostring(r.text) end end
    t:ok(text:find("Set up Flow Look...", 1, true) and text:find("The mob your step names", 1, true), "its own right-click rows: " .. text)
    local setup
    for _, r in ipairs(okR and rows or {}) do if r.text == "Set up Flow Look..." then setup = r end end
    opened = false
    with(L, "OpenAsk", function() opened = true end, function() if setup then pcall(setup.func) end end)
    t:ok(opened, "its Set up row opens the window")
end)

ns:Register("test", "taint: Flow Look's set-up changes none of the game's macro, binding or slash functions", function(t)
    if not issecurevariable then return end
    for _, name in ipairs({ "CreateMacro", "EditMacro", "GetMacroIndexByName", "GetMacroInfo", "SetBindingMacro", "SetBinding",
                            "SaveBindings", "GetBindingAction", "GetCurrentBindingSet", "SecureCmdList", "SLASH_TARGET_EXACT1",
                            "ShowUIPanel", "MacroFrame_LoadUI" }) do
        if _G[name] ~= nil then t:ok(issecurevariable(name), name .. " stays the game's own") end
    end
    t:ok(_G.FlowLookAsk == nil or _G.FlowLookAsk ~= _G.MacroFrame, "the Flow Look window is Flow's own, never the game's macro window")
end)

ns:Register("test", "Flow Look: a mouse button is a key too, and keys in words", function(t)
    local L = ns.look
    t:eq(L.MouseKey("Button4"), "BUTTON4", "a side button")
    t:eq(L.MouseKey("Button12"), "BUTTON12", "one of a mouse with many")
    t:eq(L.MouseKey("MiddleButton"), "BUTTON3", "the wheel pressed")
    t:ok(L.MouseKey("LeftButton") == nil and L.MouseKey("RightButton") == nil, "left and right stay the game's")
    t:eq(L.KeyWords("BUTTON4"), "mouse button 4", "in words")
    t:eq(L.KeyWords("ALT-CTRL-SHIFT-F"), "Alt + Ctrl + Shift + F", "with keys held")
    t:eq(L.KeyWords("CTRL--"), "Ctrl + -", "the minus key")
    t:eq(L.KeyWords("MOUSEWHEELUP"), "mouse wheel up", "the wheel")
end)

ns:Register("test", "Flow Look: a free key is set up at once, one in use asks first", function(t)
    local L = ns.look
    local body, ours, mine = "/click FlowLookButton\n/targetexact A", "/click FlowLookButton\n/targetexact B", "MACRO " .. L.MACRO
    local p = L.KeyDo({ body = body })
    t:ok(p.macro and p.bind, "no macro, a free key: both, in one go")
    p = L.KeyDo({ body = body, have = body, action = "" })
    t:ok(p.bind and not p.macro, "the macro is right already: the key alone")
    p = L.KeyDo({ body = body, have = ours })
    t:ok(p.bind and p.macro, "Flow's own, older: brought up to date")
    p = L.KeyDo({ body = body, action = "MOVEFORWARD" })
    t:ok(not p.bind and not p.macro and p.why == "taken", "a key in use: nothing until you say so")
    p = L.KeyDo({ body = body, action = "MOVEFORWARD", force = true })
    t:ok(p.bind and p.macro, "Bind it: both")
    p = L.KeyDo({ body = body, have = "/say hi" })
    t:ok(not p.bind and p.why == "macro", "a macro of yours with that name: never written over by itself")
    t:eq(L.KeyDo({ body = body, have = "/say hi", force = true }).why, "macro", "nor by Bind it: Overwrite asks")
    t:eq(L.KeyDo({}).why, "mob", "nobody to look for and no macro")
    t:ok(L.KeyDo({ have = ours }).bind, "nobody to look for, its macro there: the key can go on it")
    t:eq(L.KeyDo({ body = body, have = body, action = mine }).why, "done", "on it already")
    t:eq(L.KeyDo({ body = body, owner = "button 2", force = true }).why, "owner", "a key of Flow's own buttons: never")
    local s = L.KeyStep("BUTTON4", "", true, nil, false, "button 2")
    t:ok(not s.button and s.text:find("button 2", 1, true), "and it says whose: " .. s.text)
    t:ok(L.KeyStep("BUTTON4", "", true, nil, false, "button 3", true).done, "the button whose job is Flow Look's key: done")
end)

ns:Register("test", "click: Flow Look's Key box: click it, press a key or a mouse button, Escape cancels", function(t)
    local L = ns.look
    if InCombatLockdown() then return end
    local AC = ns.afterCombat
    local d = { names = { "Echeyakee" }, exact = true }
    local wrote, bound, action = 0, {}, ""
    local f
    withAll({
        { ns.db, "look", d },
        { L, "WriteMacro", function() wrote = wrote + 1; return true end },
        { L, "BindMacroKey", function(key) bound[#bound + 1] = key; return true end },
        { L, "UnbindMacroKey", function() bound[#bound + 1] = "none"; return true end },
        { L, "MacroNow", function() return 0, nil, nil end },
        { L, "KeyAction", function() return action end },
        { L, "KeyOwner", function() return nil, false end },
        { L, "SafeApply", function() return true end },
        { L, "ScanPlates", function() return 0 end },
        { L, "_Vignettes", function() end },
        { ns, "Print", function() end },
    }, function()
        f = L.OpenAsk()
        t:ok(f.keyBtn:GetText():find("Click", 1, true) ~= nil, "no key: it says to click")
        f.keyBtn:GetScript("OnClick")(f.keyBtn, "LeftButton")
        t:ok(f.cap:IsShown() and not f.box:HasFocus(), "a click: it waits for a key, and the mob's box doesn't take it")
        f.cap:GetScript("OnMouseDown")(f.cap, "LeftButton")
        t:ok(f.cap:IsShown(), "a left click isn't a key: still waiting")
        f.cap:GetScript("OnKeyDown")(f.cap, "ESCAPE")
        t:ok(not f.cap:IsShown() and d.key == nil and #bound == 0, "Escape: nothing changed")
        L.AskKey(f)
        f.cap:GetScript("OnMouseDown")(f.cap, "Button4")
        t:ok(not f.cap:IsShown(), "a mouse button: taken")
        local key = d.key
        t:ok(type(key) == "string" and key:find("BUTTON4", 1, true), "kept: " .. tostring(key))
        t:ok(wrote == 1 and bound[1] == key, "a free one: its macro made and the key put on it, no other click")
        t:ok(f.keyBtn:GetText():find("mouse button 4", 1, true) ~= nil, "the box says it: " .. f.keyBtn:GetText())
        -- One in use: said, and Bind it takes it.
        action = "TOGGLEBACKPACK"
        L.TakeKey(f, "F12")
        t:ok(d.key == "F12" and #bound == 1, "in use: not taken by itself")
        t:ok(f.step2.btn:IsShown() and f.step2.text:GetText():find("F12 now does", 1, true) ~= nil, "it says what it does now: " .. f.step2.text:GetText())
        f.step2.btn:GetScript("OnClick")(f.step2.btn)
        t:eq(bound[2], "F12", "Bind it puts it there")
        -- In a fight: kept, and set up as it ends.
        if not AC.Waiting(L.KEY_JOB) then
            action = ""
            L.TakeKey(f, "F11", true)
            t:ok(d.key == "F11" and #bound == 2 and AC.Waiting(L.KEY_JOB), "in a fight: it waits")
            AC.Drop(L.KEY_JOB)
        end
        f.keyBtn:GetScript("OnClick")(f.keyBtn, "RightButton")
        t:ok(d.key == nil and bound[#bound] == "none", "a right click: no key")
        L.OpenAsk(true)
        t:ok(f.cap:IsShown(), "\"Key... (set it)\" in its menu: waits for the key at once")
        f:Hide()
        t:ok(not f.cap:IsShown(), "closing the window stops the waiting")
    end)
    if f then f:Hide() end
end)
