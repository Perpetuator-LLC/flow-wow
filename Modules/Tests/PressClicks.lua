-------------------------------------------------------------------------------
-- Flow - Tests/PressClicks.lua
-- (26.53.23) Each key combination has a click of its own on all four buttons: the keys held as the key goes down decide the
-- spell, however soon they're let go.
--   "The Ctrl+Shift for F is showing Mark of the Wild, but it's casting Thorns": on 28 Dec CTRL-SHIFT-F went down with both
--   held, and the button was clicked with none.
-- EmptyPress.lua (EP.SLOT, EP.KEY, EP.RestKeys), ExtraButton.lua (X.Attrs, X.ClicksFor), FormFollow.lua, Cast.lua, Audit.lua.
-------------------------------------------------------------------------------
local _, ns = ...

-- A button that only holds attributes, as the secure ones do.
local function holder()
    local at = {}
    return { at = at, GetAttribute = function(_, n) return at[n] end, SetAttribute = function(_, n, v) at[n] = v or nil end }
end
-- What the game finds for a click, in its own order: the modifier held with the click's name, any modifier with it, the
-- modifier with any click, any with any, the plain name. held: "ctrl-shift-" ("" for none); click: "LeftButton" or a name.
local function find(at, name, click, held)
    local suf = click == "LeftButton" and "1" or ("-" .. click)
    for _, n in ipairs({ held .. name .. suf, "*" .. name .. suf, held .. name .. "*", "*" .. name .. "*", name }) do
        if at[n] ~= nil then return at[n] end
    end
end
local function spell(at, click, held)
    local ty = find(at, "type", click, held)
    if ty ~= "spell" then return ns.emptyPress.Empty(ty) and "nothing" or ty end
    return find(at, "spell", click, held)
end
-- Everything a hand may hold as the click runs.
local HELD = { "", "shift-", "ctrl-", "alt-", "ctrl-shift-", "alt-shift-", "alt-ctrl-", "alt-ctrl-shift-" }
local FIVE = { { spell = "Thorns", unit = "player" }, { spell = "Regrowth" }, { spell = "Abolish Poison", unit = "player" }, nil,
    { spell = "Mark of the Wild", unit = "player" } }
local WANT = { F = "Thorns", ["SHIFT-F"] = "Regrowth", ["CTRL-F"] = "Abolish Poison", ["ALT-F"] = "nothing", ["CTRL-SHIFT-F"] = "Mark of the Wild" }
-- Buttons 3 and 4 as made: every empty press quiet, then the five steps.
local function filled(list)
    local b = holder()
    for n, v in pairs(ns.emptyPress.Rest()) do b.at[n] = v or nil end
    for n, v in pairs(ns.extraButtons.Attrs(list, function(s) return s.unit end, "")) do b.at[n] = v or nil end
    return b
end

ns:Register("test", "press clicks: on buttons 3 and 4 the keys held as the key goes down decide the spell, whatever is held by the click", function(t)
    local X = ns.extraButtons
    local at, n = filled(FIVE).at, 0
    for _, e in ipairs(X.ClicksFor("F")) do
        for _, held in ipairs(HELD) do
            n = n + 1
            local got = spell(at, e[2], held)
            if got ~= WANT[e[1]] then t:eq(got, WANT[e[1]], e[1] .. ", and at the click \"" .. held .. "\"") end
        end
    end
    t:eq(n, 40, "five combinations, eight ways to have let go or gone on")
    t:eq(find(at, "unit", "careshift", ""), "", "a heal with no unit of its own: the game's choice, not the key's \"player\"")
    -- A key with a modifier in it is the key, and brings only itself.
    local own = X.ClicksFor("SHIFT-E")
    t:ok(#own == 1 and own[1][2] == ns.emptyPress.KEY, "Shift + E as the key: one click, the key's")
    t:eq(spell(at, own[1][2], "shift-"), "Thorns", "the key's spell, not Shift's")
end)

ns:Register("test", "press clicks: the mouse, and your own bindings and macros, still go by the modifier held", function(t)
    local at = filled(FIVE).at
    for held, want in pairs({ [""] = "Thorns", ["shift-"] = "Regrowth", ["ctrl-"] = "Abolish Poison", ["alt-"] = "nothing",
            ["ctrl-shift-"] = "Mark of the Wild", ["alt-shift-"] = "nothing", ["alt-ctrl-"] = "nothing", ["alt-ctrl-shift-"] = "nothing" }) do
        t:eq(spell(at, "LeftButton", held), want, "a click with \"" .. held .. "\" held")
    end
end)

ns:Register("test", "press clicks: buttons 1 and 2 the same: no modifier pressed or let go changes a press", function(t)
    local EP, K, C = ns.emptyPress, ns.careKeys, ns.cast
    local b = holder()
    for n, v in pairs(EP.Rest()) do b.at[n] = v or nil end
    b.at["type"], b.at["spell"], b.at["*type-" .. EP.KEY], b.at["*spell-" .. EP.KEY] = "spell", "Wrath", "spell", "Wrath"
    for slot, s in pairs({ shift = "Regrowth", more = "Rejuvenation" }) do
        for n, v in pairs(K.SlotAttrs(K.BUTTON[slot], "spell", s, "player", "")) do b.at[n] = v end
    end
    for n, v in pairs(K.SlotAttrs(K.BUTTON.alt, nil)) do b.at[n] = v end
    for _, held in ipairs(HELD) do
        t:eq(spell(b.at, EP.KEY, held), "Wrath", "the key, \"" .. held .. "\"")
        t:eq(spell(b.at, "careshift", held), "Regrowth", "Shift, \"" .. held .. "\"")
        t:eq(spell(b.at, "caremore", held), "Rejuvenation", "Ctrl + Shift, \"" .. held .. "\"")
        t:eq(spell(b.at, "carealt", held), "nothing", "Alt with nothing on it, \"" .. held .. "\"")
    end
    -- Button 1 itself: what its key clicks is what the button holds, in a change of form too.
    local real = _G.FlowCastButton
    if real then
        for _, a in ipairs({ "type", "spell", "item", "unit" }) do
            t:eq(real:GetAttribute("*" .. a .. "-" .. EP.KEY), real:GetAttribute(a), "button 1's key: " .. a)
        end
    end
    t:ok(C._FormSnippet():find('"*spell-' .. EP.KEY .. '"', 1, true) ~= nil, "the form handler sets the key's click")
end)

ns:Register("test", "press clicks: a change of form in a fight sets both names of every press", function(t)
    local FF, X = ns.formFollow, ns.extraButtons
    local b, head, refs = filled(FIVE), holder(), {}
    local tab = { [4] = { key = { step = { spell = "Maul" } }, alt = { step = { spell = "Growl" } }, more = { step = { spell = "Bash" } } } }
    local list = FF.TargetsOf(4, b, nil, "extra")
    for i, tg in ipairs(list) do
        refs["f" .. i] = tg.frame
        head.at["pre" .. i], head.at["suf" .. i], head.at["nu" .. i] = tg.pre, tg.suf, tg.press and "" or nil
        head.at["s" .. i .. "-1"], head.at["u" .. i .. "-1"] = FF.Entry(tab, tg.b, tg.slot, FF.Held(tg, function(a) return b.at[a] end), false, function() return true end)
    end
    head.at.count = #list
    head.GetFrameRef = function(_, name) return refs[name] end
    loadstring("local self, newstate, PlayerInCombat = ...\n" .. FF.SNIPPET)(head, 1, function() return true end)
    local want = { F = "Maul", ["SHIFT-F"] = "Regrowth", ["CTRL-F"] = "Abolish Poison", ["ALT-F"] = "Growl", ["CTRL-SHIFT-F"] = "Bash" }
    for _, e in ipairs(X.ClicksFor("F")) do
        local pre = ns.emptyPress.PrefixOf(e[1])
        t:eq(spell(b.at, e[2], ""), want[e[1]], e[1] .. ", its keys let go")
        t:eq(spell(b.at, "LeftButton", pre), want[e[1]], e[1] .. ", with the mouse")
    end
end)

ns:Register("test", "press clicks: a combination with nothing on it does nothing, and yours are never taken", function(t)
    local EP = ns.emptyPress
    local four, mine = "CLICK FlowButton4:" .. EP.KEY, "CLICK " .. EP.NOTHING .. ":LeftButton"
    local now = { F = four, ["SHIFT-F"] = "CLICK FlowButton4:careshift", ["CTRL-F"] = "CLICK FlowButton4:carectrl", ["ALT-F"] = "CLICK FlowButton4:carealt",
        ["CTRL-SHIFT-F"] = "CLICK FlowButton4:caremore", ["ALT-SHIFT-F"] = "TOGGLEBAG1", Q = "INTERACTTARGET", ["SHIFT-E"] = "CLICK FlowBuffButton:" .. EP.KEY }
    local yours = {}
    local function rest(keys) return table.concat(EP.RestKeys(keys, function(k) return now[k] or "" end, function(k) return yours[k] or "" end), " ") end
    t:eq(rest({ "F" }), "ALT-CTRL-F ALT-CTRL-SHIFT-F", "the two nobody has; the one you gave a bag stays yours")
    now["ALT-CTRL-F"], now["ALT-CTRL-SHIFT-F"] = mine, mine
    t:eq(rest({ "F" }), "ALT-CTRL-F ALT-CTRL-SHIFT-F", "looked at again: the same")
    yours["ALT-CTRL-F"] = "TOGGLEMAP"
    t:eq(rest({ "F" }), "ALT-CTRL-SHIFT-F", "you bind one: given back")
    t:eq(rest({ "Q" }), "", "a key that is a game command now: left alone")
    t:eq(rest({ "SHIFT-E" }), "", "a key with a modifier in it: left alone")
    now.R = "CLICK FlowCastButton:" .. EP.KEY
    t:eq(rest({ "R" }), "SHIFT-R CTRL-R ALT-R CTRL-SHIFT-R ALT-SHIFT-R ALT-CTRL-R ALT-CTRL-SHIFT-R", "button 1 with no press filled: each does nothing, as before")
end)

-- The real buttons and bindings, read and not clicked.
ns:Register("test", "press clicks: your own keys, each bound to a click of its own that holds what the mouse gets", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local EP, X, J = ns.emptyPress, ns.extraButtons, ns.buttons
    local inGame = type(SecureButton_GetModifiedAttribute) == "function"
    t:runs("the combinations nobody has", EP.BindRest)
    for b, btn in pairs(X._Buttons()) do
        for _, p in ipairs(X.PRESSES) do
            for _, a in ipairs({ "type", "spell", "item", "unit" }) do
                local key, mouse = btn:GetAttribute("*" .. a .. "-" .. EP.SLOT[p.slot]), btn:GetAttribute(p.mod .. "-" .. a .. "1")
                if key ~= mouse then t:eq(key, mouse, "button " .. b .. ", " .. p.name .. ", " .. a) end
            end
        end
        for n = 1, 2 do
            local key = b <= J.Count() and J.KeyOf(b, n) or nil
            for _, e in ipairs(inGame and X.ClicksFor(key) or {}) do
                if not (e[1] == key and (b == X.Host() or btn.flowCommand)) then
                    t:eq(GetBindingAction(e[1], true), "CLICK " .. btn:GetName() .. ":" .. e[2], "button " .. b .. ", " .. e[1])
                end
            end
        end
    end
    t:ok(#EP.FlowKeys() >= 0, "your keys: " .. table.concat(EP.FlowKeys(), ", "))
end)

ns:Register("test", "press audit: a press is named by its click, not by what's held when it ends", function(t)
    local Au, EP = ns.audit, ns.emptyPress
    for slot, words in pairs({ shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }) do
        local click = EP.SLOT[slot]
        t:eq(Au.PressName(Au.PressId(click, nil)), words, words .. ", its keys let go")
        t:eq(Au.PressId(click, "alt"), Au.PressId(click, nil), words .. ": the same press going down and coming up")
        t:eq(Au.StepFor(click, nil, { [ns.extraButtons.HeldIndex(slot)] = words }, "key"), words, words .. ": its own step")
    end
    t:eq(Au.PressId(EP.KEY, "shift"), Au.PressId(EP.KEY, nil), "the key, and Shift pressed after it: still the key")
    t:eq(Au.StepFor(EP.KEY, "shift", { [2] = "shift step" }, "key"), "key", "its own step too")
    t:eq(ns.keyTrail.ClickWords("caremore"), "Ctrl + Shift (caremore)", "the trail says both"); t:eq(ns.keyTrail.ClickWords("LeftButton"), "LeftButton", "the mouse as it is")
end)

ns:Register("test", "press audit: a self-test's presses leave nothing in yours: no line, no count, no problem, no screenshot", function(t)
    local Au, A, d = ns.audit, ns.testAside, ns.db.audit
    local btn = _G.FlowButton4
    if InCombatLockdown() or not btn or Au._Other() then t:ok(true, "no button 4, or a press waiting: skipped") return end
    local list, presses, trail, noted, steps = d.list, Au.presses, ns.keyTrail.list, 0, btn.flowSteps
    local n = #list
    local note = ns.problems.Note
    ns.problems.Note = function() noted = noted + 1 end
    A.Take()   -- (as before each test)
    btn.flowSteps = { [2] = { spell = "Flow test spell" } }
    local ok, err = pcall(function()
        Au._OnClick(btn, "careshift", true)
        t:ok(d.list ~= list and Au.presses ~= presses and ns.keyTrail.list ~= trail, "the lists it writes to are the test's own")
        t:eq(#Au.presses, 1, "it was written down there")
        local r = d.list[#d.list]
        t:ok(r == nil or r.shot == nil, "no screenshot")
    end)
    btn.flowSteps = steps
    Au._ForgetOther()
    A.Back()
    ns.problems.Note = note
    t:ok(ok, tostring(err))
    t:ok(d.list == list and #list == n and Au.presses == presses and ns.keyTrail.list == trail, "yours as they were")
    t:eq(noted, 0, "no problem noted")
end)
