-------------------------------------------------------------------------------
-- Flow - Tests/PressTruth.lua
-- (26.52.115) A press casts what its icon shows, after a change of form in a fight too; the held press's ring; an empty
-- press keeps its place; a heal, a cure or a buff has one press in every form.
--   "The Ctrl+Shift for F is showing Mark of the Wild, but it's casting Thorns" (27 Dec 2026): the game had read Alt.
-- FormFollow.lua, ExtraButton.lua X.Truth, CareKeys.lua K.Casts, EmptyPress.lua EP.Place, SteadyPress.lua, Audit.lua.
-------------------------------------------------------------------------------
local _, ns = ...

-- A button that only holds attributes, as the secure ones do.
local function holder()
    local at = {}
    return { at = at, GetAttribute = function(_, n) return at[n] end, SetAttribute = function(_, n, v) at[n] = v end }
end
local function reader(btn) return function(n) local v = btn.at[n]; if v == "" then return nil end return v end end
-- The form handler's own script, run on such buttons: head holds what FF.Arm would have handed it.
local function changeForm(head, refs, state)
    head.GetFrameRef = function(_, name) return refs[name] end
    local fn = loadstring("local self, newstate, PlayerInCombat = ...\n" .. ns.formFollow.SNIPPET)
    fn(head, state, function() return true end)
end

ns:Register("test", "press truth: after a change of form in a fight each press shows what it casts", function(t)
    local X, K, FF = ns.extraButtons, ns.careKeys, ns.formFollow
    -- Buttons 2 and 3 as pulled in Cat Form (3): Alt with nothing on it.
    local two, three = holder(), holder()
    local cat = { { spell = "Ferocious Bite", unit = "target" }, { spell = "Rip", unit = "target" }, { spell = "Dash" }, nil, { spell = "Cower", unit = "target" } }
    for name, v in pairs(X.Attrs(cat, function(s) return s.unit end, "")) do three.at[name] = v or nil end
    for i, slot in ipairs(K.SLOTS) do
        local kind, what, unit = K.Attributes(cat[({ shift = 2, ctrl = 3, alt = 4, more = 5 })[slot]])
        for name, v in pairs(K.SlotAttrs(K.BUTTON[slot], kind, what, unit, "")) do two.at[name] = v end
        t:ok(i <= 4, "four presses")
    end
    -- Bear Form's (1) table: another spell on the key, Shift and Alt, nothing for Ctrl and Ctrl + Shift.
    local bear = { key = { step = { spell = "Maul" } }, shift = { step = { spell = "Bash" } }, alt = { step = { spell = "Growl" } } }
    local tab = { [2] = bear, [3] = bear }
    local head, refs, n = holder(), {}, 0
    local function hand(list)
        for _, tg in ipairs(list) do
            n = n + 1
            refs["f" .. n] = tg.frame
            head.at["pre" .. n], head.at["suf" .. n], head.at["nu" .. n] = tg.pre, tg.suf, tg.press and "" or nil
            local now = FF.Held(tg, function(a) return tg.frame:GetAttribute(a) end)
            head.at["s" .. n .. "-1"], head.at["u" .. n .. "-1"] = FF.Entry(tab, tg.b, tg.slot, now, false, function() return true end)
            head.at["s" .. n .. "-3"], head.at["u" .. n .. "-3"] = FF.Entry(nil, tg.b, tg.slot, now, true)
        end
    end
    hand(FF.TargetsOf(2, two, nil, "self", K.BUTTON))
    hand(FF.TargetsOf(3, three, nil, "extra"))
    head.at.count = n
    local shown = cat
    local function look(form, want)
        changeForm(head, refs, form)
        local list, off = X.Truth(shown, reader(three))
        shown = list
        for i = 1, 5 do
            t:eq(list[i] and list[i].spell, want[i], "button 3 in form " .. form .. ", " .. X.PRESS_NAME[i])
        end
        for _, slot in ipairs(K.SLOTS) do
            local c = K.CastOf(reader(two), K.BUTTON[slot])
            t:eq(c and c.spell, want[({ shift = 2, ctrl = 3, alt = 4, more = 5 })[slot]], "button 2 in form " .. form .. ", " .. slot)
        end
        t:eq(#(select(2, X.Truth(list, reader(three)))), 0, "looked at again: nothing differs")
        return #off
    end
    t:eq(look(3, { "Ferocious Bite", "Rip", "Dash", nil, "Cower" }), 0, "as pulled: every icon is right")
    t:eq(look(1, { "Maul", "Bash", "Dash", "Growl", "Cower" }), 3, "Bear Form: the key, Shift and the empty Alt follow; a press Bear has nothing for keeps its spell, and shows it")
    t:eq(look(3, { "Ferocious Bite", "Rip", "Dash", "Growl", "Cower" }), 2, "back in Cat Form: Alt still casts Growl, so it still shows it")
end)

ns:Register("test", "press truth: your four buttons now, icon against press", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local J, X, K = ns.buttons, ns.extraButtons, ns.careKeys
    pcall(K.Apply)
    local function same(b, slot, icon, cast)
        t:ok(X.SameStep(icon, cast), string.format("button %d %s: shows %s, casts %s", b, slot, ns.stepPress.Words(icon), ns.stepPress.Words(cast)))
    end
    local two = K.Active() and K.Casts() or nil
    for _, e in ipairs(two and K.DeckEntries() or {}) do same(2, e.slot, e.frame.step, two[e.slot]) end
    for b, btn in pairs(X._Buttons()) do
        if b <= J.Count() and btn.flowText then
            local casts = X.Casts(b)
            for i, p in ipairs(btn.presses) do
                local step = btn.flowSteps and btn.flowSteps[i + 1]
                same(b, p.slot, step, casts[p.slot])
                same(b, p.slot .. ", clicked", step, X.AttrStep(p))
            end
        end
    end
    t:ok(true, "looked at")
end)

ns:Register("test", "press truth: after a fight everything is written again", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: skipped") return end
    local X, K = ns.extraButtons, ns.careKeys
    t:runs("forgotten", ns.formFollow.Forget)
    for _, btn in pairs(X._Buttons()) do t:eq(btn.flowText, nil, "what a button was written with is forgotten") end
    for _, ic in pairs(K._icons) do t:eq(ic.set, "?", "a small icon of button 2 too") end
    t:runs("and button 2's presses written", K.Apply)
    for _, ic in pairs(K._icons) do t:ok(ic.set ~= "?" or not ic:IsShown(), "its icons as well") end
end)

ns:Register("test", "press truth: Ctrl + Shift held rings its press, whichever key came first", function(t)
    local HR, Q = ns.heldRing, ns.queue
    local deck = {}
    for _, slot in ipairs(Q.ORDER) do
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(20, 20)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        ns.emptyPress.Place(f, slot == "more")   -- (nothing on Ctrl + Shift: its place rings all the same)
        deck[#deck + 1] = { slot = slot, frame = f }
    end
    -- ctrl, shift, alt as the game says them, one step after another.
    local function step(ctrl, shift, alt, want, words)
        HR.PaintDeck(deck, Q.HeldMod(ctrl, shift, alt))
        for _, e in ipairs(deck) do t:eq(e.frame.ringState, e.slot == want and "held" or nil, words .. ": " .. e.slot) end
    end
    step(true, false, false, "ctrl", "Ctrl down")
    step(true, true, false, "more", "then Shift")
    step(false, true, false, "shift", "Ctrl let go first")
    step(true, true, false, "more", "Ctrl again, the second key this time")
    step(true, false, false, "ctrl", "Shift let go first")
    step(true, true, true, nil, "all three: none of Flow's presses")
    step(false, false, false, nil, "nothing held")
    for _, e in ipairs(deck) do e.frame:Hide() end
    -- Your own buttons: every small icon on screen for the held press.
    HR.Refresh("more")
    for _, fn in ns:Each("pressDeck") do
        for _, e in ipairs(fn()) do
            if e.frame:IsShown() then t:eq(e.frame.ringState == "held", e.slot == "more", "button " .. tostring(e.b) .. " " .. tostring(e.slot)) end
        end
    end
    HR.Refresh()
end)

ns:Register("test", "click: an empty press keeps its place and its name, and says what it's for", function(t)
    local EP = ns.emptyPress
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(20, 20)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.back = f:CreateTexture(nil, "BACKGROUND")
    EP.Place(f, true)
    t:ok(f:IsShown() and f.flowHole:IsShown() and not f.tex:IsShown(), "nothing on it: a faint square, no picture")
    EP.Place(f, false)
    t:ok(not f.flowHole:IsShown() and f.tex:IsShown(), "a spell on it again: its picture")
    f:Hide()
    local head, line = EP.PlaceWords("Ctrl + Shift", 3, "Revive")
    t:eq(head, "Ctrl + Shift + button 3's key: nothing on it now", "its tooltip")
    t:ok(line:find("Revive", 1, true) and line:find("does nothing", 1, true), "what it's kept for: " .. line)
    -- Yours: pointing at any small icon, full or empty.
    if InCombatLockdown() then return end
    for b, btn in pairs(ns.extraButtons._Buttons()) do
        for _, p in ipairs(btn.presses) do
            t:runs("button " .. b .. " " .. p.slot .. ": pointed at", p:GetScript("OnEnter"), p)
            p:GetScript("OnLeave")(p)
        end
        if btn.flowPlaces and ns.ShowDeck() and not ns.buttons.LookAlone(ns.buttons.JobsOf(b)) then
            for _, p in ipairs(btn.presses) do t:ok(p:IsShown(), "button " .. b .. " " .. p.slot .. ": its place is there") end
        end
    end
end)

-- A druid's buttons as the player has them: 1 and 2 fight, 3 heals, 4 cures, buffs and rests.
local function buttons(pins)
    local fight = { attack = true, utility = true }
    return { { b = 1, kinds = fight, fights = true, keyHeld = true }, { b = 2, kinds = fight, fights = true },
        { b = 3, kinds = { heal = true, emergency = true, rez = true }, only = true, pinned = pins, pinWhy = pins and { alt = "yours" } or nil },
        { b = 4, kinds = { cure = true, buff = true, group = true, food = true, bandage = true, world = true } } }
end
local KNOWN = { quick = "Rejuvenation", hots = { "Rejuvenation", "Regrowth" }, heals = { "Healing Touch" }, res = { "Rebirth", "Revive" },
    cures = { "Remove Curse", "Abolish Poison" }, others = { "Mark of the Wild", "Thorns", "Tranquility" },
    isBuff = function(s) return s == "Mark of the Wild" or s == "Thorns" end }
-- The plan's candidates at one moment. o: { fight, form = "Cat Form" or nil, curse, off = { [buff] = true } }
local function moment(o)
    local out = {}
    local function add(spell, kind, score, from, due, more)
        local c = { step = { spell = spell }, kind = kind, score = score, from = from, due = due or nil, now = due and "soft" or nil, drops = (o.form and kind ~= "attack") or nil }
        for k, v in pairs(more or {}) do c[k] = v end
        out[#out + 1] = c
    end
    if o.form then add("Rake", "attack", 98, "list") add("Rip", "attack", 97, "list") else add("Wrath", "attack", 98, "list") add("Moonfire", "attack", 97, "list") end
    add("Rejuvenation", "heal", 95, "quick") add("Regrowth", "heal", 88, "hot") add("Healing Touch", "heal", 84, "heal")
    add("Rebirth", "rez", 70, "rez", nil, { rare = true })
    if not o.fight then add("Revive", "rez", 40, "rez", nil, { rare = true }) end
    add("Remove Curse", "cure", o.curse and 85 or 59, "cure", o.curse) add("Abolish Poison", "cure", 58, "cure")
    for i, s in ipairs({ "Mark of the Wild", "Thorns" }) do
        local due = not o.fight and o.off and o.off[s]
        add(s, "buff", due and 75 - i * 0.1 or 20 - i * 0.01, due and "buff" or "other", due)
    end
    add("Tranquility", "other", 19, "other", nil, { filler = true })
    return out
end
local MOMENTS = {
    { "no form, all well", {} }, { "no form, buffs off", { off = { ["Mark of the Wild"] = true, Thorns = true } } }, { "no form, Thorns off", { off = { Thorns = true } } },
    { "no form, cursed", { curse = true } }, { "no form, in a fight", { fight = true } }, { "no form, in a fight, cursed", { fight = true, curse = true } },
    { "Cat Form", { form = "Cat Form" } }, { "Cat Form, Mark off", { form = "Cat Form", off = { ["Mark of the Wild"] = true } } },
    { "Cat Form, in a fight", { form = "Cat Form", fight = true } }, { "Cat Form, in a fight, cursed", { form = "Cat Form", fight = true, curse = true } },
}
-- The rows of buttons 3 and 4 at a moment, their homes from H (kept between moments, as in a session).
local steadyNow
local function deal(H, o, pins)
    local BP = ns.buttonPlan
    local list = buttons(pins)
    local fights = { [1] = true, [2] = true }
    local form = o.form or "none"
    H.form[form] = H.form[form] or {}
    steadyNow = steadyNow or BP.SteadyHomes(BP.SteadyCands(KNOWN), list)
    BP.HomesPut(H.form[form], H.any, steadyNow, nil, fights)
    local plan = BP.Allocate(moment(o), list, {}, H.form[form], o.fight)
    BP.HomesKeep(H.form[form], H.any, fights)
    return plan
end
local function text(row)
    local out = {}
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do out[#out + 1] = slot .. " " .. tostring(row[slot] and row[slot].spell or "-") end
    return table.concat(out, ", ")
end

ns:Register("test", "steady presses: heals, cures and buffs on one press in every form, in a fight and out", function(t)
    local want = "shift Remove Curse, ctrl Abolish Poison, alt Thorns, more Mark of the Wild"
    -- Whichever of them comes first in a session (a /reload in Cat Form, with a curse on you): the same.
    for _, first in ipairs({ 1, 4, 8 }) do
        local H = { form = {}, any = {} }
        for k = 0, #MOMENTS - 1 do
            local m = MOMENTS[(first + k - 1) % #MOMENTS + 1]
            local plan = deal(H, m[2])
            t:eq(text(plan[4]), want, "button 4, " .. m[1])
            t:eq(text(plan[3]), "shift Regrowth, ctrl Healing Touch, alt Rebirth, more " .. (m[2].fight and "-" or "Revive"), "button 3, " .. m[1])
            t:eq(plan[3].key and plan[3].key.spell, "Rejuvenation", "button 3's key, " .. m[1])
        end
    end
    -- What's due still takes the key, and keeps its press.
    local plan = deal({ form = {}, any = {} }, { off = { Thorns = true } })
    t:ok(plan[4].key.spell == "Thorns" and plan[4].alt.spell == "Thorns", "Thorns off: on the key, and on its own press")
    -- A press you gave a spell is yours, and nothing else but the one that lived there moves.
    plan = deal({ form = {}, any = {} }, {}, { alt = { spell = "Barkskin" } })
    t:eq(plan[3].alt.spell, "Barkskin", "your own choice stays")
    t:eq(text(plan[4]), want, "button 4 doesn't notice")
end)

ns:Register("test", "steady presses: a press kept for Revive is nobody else's in a fight, and the potion has its own", function(t)
    local BP, NF = ns.buttonPlan, ns.noFight
    t:ok(NF.No("Revive", {}) and NF.No("Redemption", {}) and not NF.No("Rebirth", {}), "Revive is for after a fight, Rebirth for one")
    -- A button that lends its empty presses (no "Only these jobs").
    local list = buttons()
    list[3].only = nil
    local homes = BP.SteadyHomes(BP.SteadyCands(KNOWN), list)
    local plan = BP.Allocate(moment({ fight = true }), list, {}, homes, true)
    t:eq(plan[3].more, nil, "in a fight its press is empty, not a filler's")
    -- A potion takes Revive's place, never Rebirth's.
    local with = {}
    for k, v in pairs(KNOWN) do with[k] = v end
    with.potion = true
    local steady = BP.SteadyHomes(BP.SteadyCands(with), buttons())
    homes = BP.HomesPut({}, {}, steady, "item:929", { true, true })
    t:ok(homes["item:929"].slot == "more" and homes["spell:Rebirth"].slot == "alt", "the potion on Ctrl + Shift, Rebirth still on Alt")
    -- No fighting button is given one.
    for id, h in pairs(steady) do t:ok(h.b >= 3, id .. " on a button without Fight") end
end)

ns:Register("test", "steady presses: the plan on your own buttons is the same twice, due or not", function(t)
    local BP = ns.buttonPlan
    t:ok(type(BP.LayoutKey()) == "string", "what the layout goes by: " .. BP.LayoutKey())
    local cands = BP.Candidates(false)
    t:ok(cands.steady ~= nil and cands.steady == BP.Candidates(true).steady, "one list, in a fight and out")
    local list = BP.Buttons(ns.buttons, false)
    t:eq(BP.SteadyFor(cands.steady, list), BP.SteadyFor(cands.steady, list), "worked out once")
end)

ns:Register("test", "press watch: a heal or a buff that moved between forms is said", function(t)
    local PW = ns.pressWatch
    local function pull(form, slot, steady, layout)
        return { v = "x", pins = 0, layout = layout or "a", sit = { form = form },
            buttons = { [4] = { steady = steady, presses = { [slot] = { what = "Mark of the Wild", rule = "home" }, key = { what = "Mark of the Wild", rule = "default" } } } } }
    end
    local a, b = pull("Cat Form", "more", true), pull(nil, "ctrl", true)
    t:eq(#PW.Strays({ a, b }), 1, "Ctrl + Shift in Cat Form, Ctrl in none: moved")
    t:eq(#PW.Strays({ a, pull(nil, "more", true) }), 0, "the same press: nothing (its key while it's due isn't one)")
    t:eq(#PW.Strays({ a, pull(nil, "ctrl", nil) }), 0, "a button with Fight has a layout for each form")
    t:eq(#PW.Strays({ a, pull(nil, "ctrl", true, "b") }), 0, "a spell learned or a job changed since: on purpose")
    t:ok(#PW.Strays({ a, b }, b) == 1 and #PW.Strays({ a, b }, a) == 0, "said at the pull that moved it")
end)

ns:Register("test", "press audit: every press of button 4 is kept under its own name, Ctrl + Shift too", function(t)
    local Au, HR = ns.audit, ns.heldRing
    local btn = _G.FlowButton4
    if InCombatLockdown() or not btn or Au._Other() then t:ok(true, "no button 4, or a press waiting: skipped") return end
    local mod, note, presses, trail = HR.Mod, ns.problems.Note, Au.presses, ns.keyTrail.list
    Au.presses, ns.keyTrail.list = {}, {}
    ns.problems.Note = function() end
    local ok, err = pcall(function()
        for _, m in ipairs({ { "shift", "Shift" }, { "ctrl", "Ctrl" }, { "alt", "Alt" }, { "more", "Ctrl + Shift" }, { nil, "key" } }) do
            HR.Mod = function() return m[1] end
            Au._OnClick(btn, "LeftButton", true)
            local r = Au.presses[#Au.presses]
            t:eq(r and Au.PressName(r.press), m[2], m[2] .. ": kept")
            Au._ForgetOther()
        end
        -- Ctrl + Shift let go before F: the click of the key coming up is no press of the plain key.
        Au._OnClick(btn, "LeftButton", false)
        Au._ForgetOther()
        local line = Au.PressLine(Au.presses[#Au.presses])
        t:ok(line:find("button 4 key (the key coming up)", 1, true) ~= nil, "the key coming up says so: " .. line)
        t:eq(#ns.keyTrail.list, 6, "and each click is on the trail")
    end)
    HR.Mod, ns.problems.Note, Au.presses, ns.keyTrail.list = mod, note, presses, trail
    Au._ForgetOther()
    t:ok(ok, tostring(err))
end)

ns:Register("test", "press audit: a key from the keyboard to the cast", function(t)
    local KT = ns.keyTrail
    t:eq(KT.Combo("F", true, true, false), "CTRL-SHIFT-F", "Ctrl + Shift")
    t:eq(KT.Combo("F", true, true, true), "ALT-CTRL-SHIFT-F", "all three, in the game's order")
    local mine = { { 2, "SHIFT-E" }, { 3, "R" }, { 4, "F" } }
    t:ok(KT.ButtonOf("F", mine) == 4 and KT.ButtonOf("E", mine) == 2 and KT.ButtonOf("W", mine) == nil, "whose key it is, whatever is held")
    local line = KT.KeyLine("19:49:58", "F", 4, "left Ctrl + left Shift", "CTRL-SHIFT-F", "")
    t:ok(line:find("CTRL-SHIFT-F bound to nothing", 1, true) ~= nil, "a combination nobody has: " .. line)
    t:ok(KT.ByFlow(10, 10.4) and not KT.ByFlow(10, 13) and not KT.ByFlow(nil, 10), "a cast 3 s after a press isn't that press's")
    local list = {}
    for i = 1, KT.KEEP + 5 do KT.Add("l" .. i, list) end
    t:ok(#list == KT.KEEP and list[1] == "l6", "the newest are kept")
    t:runs("the lines", KT.Lines)
end)

ns:Register("test", "press audit: the modifier keys the game says are down, each by itself", function(t)
    local Au = ns.audit
    t:eq(Au.HeldWords({}), "none", "none")
    t:eq(Au.HeldWords({ lctrl = true, lshift = true, lalt = true }), "left Ctrl + left Shift + left Alt", "all three, which Flow has no press for")
    local seen = {}
    Au.NoteCombo("left Ctrl", seen) Au.NoteCombo("left Ctrl + left Shift", seen) Au.NoteCombo("left Ctrl", seen) Au.NoteCombo("none", seen)
    t:ok(Au.ComboLine(seen):find("left Ctrl x2, left Ctrl + left Shift x1", 1, true) ~= nil, Au.ComboLine(seen))
    local line = Au.PressLine({ at = "19:49:52", b = 4, press = "LeftButton", type = "macro", held = "left Ctrl + left Alt" })
    t:ok(line:find("keys held: left Ctrl + left Alt", 1, true) ~= nil, "on each kept press: " .. line)
    t:eq(type(Au.HeldNow()), "string", "read from the game")
end)
