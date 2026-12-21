-- Self-tests for 26.51.17: a press's choice holds in every situation of its form, Flow's own placements stay put
-- (a swap, not "the next in the order"), one spell per press of a button, the one-time Cat Form presses, and the
-- pull's check (Situations.lua S.Kin / S.Effective / S.TableOf, ButtonPlan.lua BP.Allocate, ButtonPins.lua
-- P.Overlay / P.CatPresses / P.Set, PressWatch.lua). The player's words: "the Faerie Fire shows both for Alt and
-- Control ... on the opening it's for Control, but then when I'm in battle it switches to Alt."
-- Same harness as Modules/Tests.lua; saved choices are put back after each. Only Flow's own functions are stood
-- in for (ns.api.Form, E.Knows, FS.FormAbilities, S.Read, S.StealthBase), never the game's.

local _, ns = ...

local CAT = "Cat Form"
local function pin(s) return { spell = s } end
local function notKey1(b, slot) return not (b == 1 and slot == "key") end
-- Runs a test body with every situation using your choices (S.off: the player's own switches aren't read), put back.
local function mineOn(t, fn)
    local S = ns.situations
    local old = S.off
    S.off = {}
    local ok, err = pcall(fn)
    S.off = old
    t:ok(ok, "ran: " .. tostring(err))
end

ns:Register("test", "buttons: a press given a spell in one situation holds in its form's others", function(t) mineOn(t, function()
    local S = ns.situations
    t:eq(table.concat(S.Kin("stealth|fight", CAT), ","), "stealth|fight,stealth|calm,Cat Form|fight,Cat Form|calm", "hidden: itself, out of a fight, then Cat Form's")
    t:eq(table.concat(S.Kin("Cat Form|calm", CAT), ","), "Cat Form|calm,Cat Form|fight,stealth|calm,stealth|fight", "Cat Form: itself, in a fight, then hidden")
    t:eq(table.concat(S.Kin("Bear Form|fight", CAT), ","), "Bear Form|fight,Bear Form|calm", "Bear Form: its own two only")
    t:eq(table.concat(S.Kin("none|fight", nil), ","), "none|fight,none|calm,stealth|fight,stealth|calm", "a rogue: hidden is no form's")
    local store = { [1] = { alt = { ["Cat Form|fight"] = pin("Faerie Fire") }, key = { ["Cat Form|fight"] = pin("Shred") } } }
    local opts = { base = CAT, inherits = notKey1 }
    for _, key in ipairs({ "Cat Form|fight", "Cat Form|calm", "stealth|fight", "stealth|calm" }) do
        local eff, from = S.Effective(store, key, opts)
        t:eq(eff[1] and eff[1].alt and eff[1].alt.spell, "Faerie Fire", S.Name(key) .. ": Alt is Faerie Fire")
        t:eq(from[1] and from[1].alt, "Cat Form|fight", S.Name(key) .. ": from where it was chosen")
    end
    t:ok(S.Effective(store, "stealth|fight", opts)[1].key == nil, "button 1's key keeps to its own situation (hidden, it's the opener)")
    t:ok(next((S.Effective(store, "Bear Form|fight", opts))) == nil, "another form: nothing of Cat Form's")
    t:ok(next((S.Effective(store, "none|fight", opts))) == nil, "no form (a druid hides in Cat Form): nothing of Cat Form's")
    -- Yours there wins, and the same spell isn't put on a second press.
    store[1].alt["stealth|fight"] = pin("Shred")
    t:eq(S.Effective(store, "stealth|fight", opts)[1].alt.spell, "Shred", "chosen there yourself: that one")
    store[1].alt["stealth|fight"] = nil
    store[1].ctrl = { ["stealth|fight"] = pin("Faerie Fire") }
    local eff = S.Effective(store, "stealth|fight", opts)
    t:ok(eff[1].ctrl.spell == "Faerie Fire" and eff[1].alt == nil, "Faerie Fire put on Ctrl there: not held on Alt as well")
    store[1].ctrl = nil
    store[1].alt["stealth|fight"] = { flow = true }
    t:ok((S.Effective(store, "stealth|fight", opts)[1] or {}).alt == nil, "\"Flow's default\" chosen there: Flow's")
    store[1].alt["stealth|fight"] = nil
    t:ok((S.Effective(store, "stealth|calm", { base = CAT, castable = function() return false end })[1] or {}).alt == nil, "one that can't be cast there isn't held")
    S.off = { ["stealth|fight"] = true }
    t:ok(next((S.Effective(store, "stealth|fight", opts))) == nil, "a situation set to use Flow's choices: none of yours")
    t:eq(((S.Effective(store, "stealth|calm", opts)[1] or {}).alt or {}).spell, "Faerie Fire", "the others still hold Cat Form's")
    S.off = {}
    local rogue = { [2] = { shift = { ["none|fight"] = pin("Sinister Strike") } } }
    t:eq(((S.Effective(rogue, "stealth|fight", {})[2] or {}).shift or {}).spell, "Sinister Strike", "a rogue's choice holds while hidden too")
    local a, b = S.Effective(store, "stealth|fight", opts), S.Effective(store, "stealth|fight", opts)
    t:eq(a[1].alt, b[1].alt, "asked twice: the same")
end) end)

-- The cat of 20 Dec 2026 (pulls #347, #348): Flow's layout by kind, and the player's Faerie Fire on Alt.
local LAYOUT = {
    { "Claw", false }, { "Rake", { b = 1, slot = "shift" } }, { "Faerie Fire", { b = 1, slot = "ctrl" } },
    { "Ferocious Bite", { b = 2, slot = "key" } }, { "Rip", { b = 2, slot = "shift" } }, { "Shred", { b = 2, slot = "ctrl" } },
    { "Dash", { b = 1, slot = "alt" } }, { "Feral Charge (Cat)", { b = 1, slot = "more" } }, { "Cower", { b = 2, slot = "alt" } },
    { "Ravage", false },
}
local function catPlan(lock, pins)
    local BP = ns.buttonPlan
    local cands = {}
    for i, e in ipairs(LAYOUT) do
        cands[#cands + 1] = { step = pin(e[1]), kind = "attack", score = 100 - i * 0.05, order = i, cell = e[2], due = true, lock = (e[1] == lock) or nil }
    end
    local fight = BP.KindsOf({ "fight" })
    local pinned, why = { key = pin(lock) }, {}
    for slot, s in pairs(pins or {}) do pinned[slot], why[slot] = pin(s), "yours" end
    return BP.Allocate(cands, { { b = 1, kinds = fight, fights = true, keyHeld = true, keyRepeat = true, pinned = pinned, pinWhy = why },
        { b = 2, kinds = fight, fights = true } }, {})
end
local function rowIds(row)
    local BP, out = ns.buttonPlan, {}
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do out[#out + 1] = BP.Id(row and row[slot]) or "-" end
    return table.concat(out, ",")
end

ns:Register("test", "buttons: no spell on two presses of a button, and Flow's own presses the same in the opener and the fight", function(t)
    local BP = ns.buttonPlan
    local fight = catPlan("Claw", { alt = "Faerie Fire" })
    local opener = catPlan("Ravage", { alt = "Faerie Fire" })
    t:eq(fight[1].alt and fight[1].alt.spell, "Faerie Fire", "yours on Alt")
    t:eq(fight[1].ctrl and fight[1].ctrl.spell, "Dash", "Dash, Flow's on Alt, takes Ctrl where Flow had Faerie Fire (a swap, not the next in the order)")
    t:eq(fight[1].more and fight[1].more.spell, "Feral Charge (Cat)", "Feral Charge stays on Ctrl + Shift")
    for b = 1, 2 do
        t:eq(rowIds(fight[b]), rowIds(opener[b]), "button " .. b .. ": the opener's presses are the fight's")
        for _, plan in ipairs({ fight, opener }) do
            local seen, twice = {}, nil
            for _, slot in ipairs(BP.SLOTS) do
                local id = BP.Id(plan[b] and plan[b][slot])
                if id and seen[id] then twice = id end
                if id then seen[id] = true end
            end
            t:ok(twice == nil, "button " .. b .. ": no spell on two presses (" .. tostring(twice) .. ")")
        end
    end
    for _, slot in ipairs(BP.SLOTS) do
        t:ok(BP.Id(fight[1][slot]) ~= "spell:Ravage" and BP.Id(fight[2][slot]) ~= "spell:Ravage", "in the fight the opener has no press (" .. slot .. ")")
    end
    -- The same without a choice of yours: Flow's layout as it is, in both.
    local plain, plainOpener = catPlan("Claw"), catPlan("Ravage")
    t:ok(plain[1].ctrl.spell == "Faerie Fire" and plain[1].alt.spell == "Dash", "nothing of yours: Flow's own layout")
    t:eq(rowIds(plain[1]), rowIds(plainOpener[1]), "and the same in the opener")
    t:eq(ns.fightOrder.PressKind(ns.fightOrder.KindOf("Ravage")), "none", "an opener's kind: no press of its own (FO.CellOf)")
end)

ns:Register("test", "buttons: Flow Buttons' table and the form handler hold the choice across the form, with the swap", function(t) mineOn(t, function()
    local S, P = ns.situations, ns.buttonPins
    local def = { [1] = { key = pin("Ravage"), shift = pin("Rake"), ctrl = pin("Faerie Fire"), alt = pin("Dash"), more = pin("Feral Charge (Cat)") } }
    local store = { [1] = { alt = { ["Cat Form|fight"] = pin("Faerie Fire") } } }
    local tab = S.TableOf("stealth|fight", def, store, P.SLOTS, 1, nil, nil, { base = CAT, inherits = notKey1 })
    t:ok(tab[1].alt.mine and tab[1].alt.step.spell == "Faerie Fire" and tab[1].alt.from == "Cat Form|fight", "hidden: Alt is yours, from Cat Form in a fight")
    t:ok(tab[1].ctrl and tab[1].ctrl.step.spell == "Dash" and not tab[1].ctrl.mine, "Dash goes to Ctrl, where Faerie Fire was Flow's")
    t:eq(tab[1].more and tab[1].more.step.spell, "Feral Charge (Cat)", "Ctrl + Shift as it was")
    local own = S.TableOf("Cat Form|fight", def, store, P.SLOTS, 1, nil, nil, { base = CAT, inherits = notKey1 })
    t:ok(own[1].alt.from == nil and own[1].ctrl.step.spell == "Dash", "in its own situation: the same, no 'from'")
    -- The form handler: Cat Form and hidden in it the same.
    local forms = { { name = CAT, index = 3 } }
    local plan = { [3] = { key = "Claw", shift = "Rake", ctrl = "Faerie Fire", alt = "Dash", more = "Feral Charge (Cat)" },
                   [9] = { key = "Ravage", shift = "Rake", ctrl = "Faerie Fire", alt = "Dash", more = "Feral Charge (Cat)" }, stealthForm = 3 }
    P.Overlay(plan, forms, store[1], { "ctrl", "shift", "alt", "more" }, nil, 8, 9)
    for _, i in ipairs({ 3, 9 }) do
        t:ok(plan[i].alt == "Faerie Fire" and plan[i].ctrl == "Dash" and plan[i].more == "Feral Charge (Cat)",
            "state " .. i .. ": Alt Faerie Fire, Ctrl Dash, Ctrl + Shift Feral Charge (" .. tostring(plan[i].ctrl) .. ", " .. tostring(plan[i].alt) .. ")")
    end
    t:eq(plan[9].key, "Ravage", "hidden: the key is still the opener")
end) end)

ns:Register("test", "buttons: the one-time Cat Form presses, only for a Faerie Fire on button 1's Alt", function(t) mineOn(t, function()
    local P, S = ns.buttonPins, ns.situations
    local key = "Cat Form|fight"
    local s = { [1] = { alt = { [key] = pin("Faerie Fire") } }, [2] = { more = { [key] = pin("Dash") } } }
    t:eq(P.CatPresses(s), 2, "two presses set")
    t:eq(s[1].ctrl[key].spell, "Feral Charge (Cat)", "Ctrl: Feral Charge")
    t:eq(s[1].more[key].spell, "Dash", "Ctrl + Shift: Dash")
    t:ok(s[2].more[key] == nil, "and Dash off button 2, where it was yours for that situation")
    t:eq(s[1].alt[key].spell, "Faerie Fire", "Alt kept")
    local eff = S.Effective(s, "stealth|fight", { base = CAT, inherits = notKey1 })
    t:ok(eff[1].alt.spell == "Faerie Fire" and eff[1].ctrl.spell == "Feral Charge (Cat)" and eff[1].more.spell == "Dash", "and hidden in Cat Form the same")
    local other = { [1] = { alt = { [key] = pin("Rake") } } }
    t:eq(P.CatPresses(other), 0, "Alt isn't Faerie Fire: nothing")
    t:ok(other[1].ctrl == nil and P.CatPresses({}) == 0 and P.CatPresses(nil) == 0, "nothing chosen: nothing")
    local theirs = { [1] = { alt = { [key] = pin("Faerie Fire") }, ctrl = { [key] = pin("Claw") } } }
    t:eq(P.CatPresses(theirs), 1, "a press with a choice of theirs keeps it")
    t:ok(theirs[1].ctrl[key].spell == "Claw" and theirs[1].more[key].spell == "Dash", "Claw stays on Ctrl; Dash on Ctrl + Shift")
    local done, once = {}, { [1] = { alt = { [key] = pin("Faerie Fire") } } }
    t:eq(P.RunOnce(once, done), 2, "the first time: it runs")
    t:ok(done[P.ONCE_CAT] == true, "and is marked")
    once[1].ctrl = nil
    t:eq(P.RunOnce(once, done), 0, "never again (a change of yours after it stays)")
    t:ok(once[1].ctrl == nil, "nothing written the second time")
    t:ok(ns:Get("charData", "buttonsOnce") ~= nil, "marked per character")
end) end)

-- Runs fn with the choices, the form and what you know stood in for (Flow's own functions), all put back.
local function withChoices(pins, form, knows, abil, fn)
    local E, A, FS, BP, S = ns.rotation, ns.api, ns.formSpells, ns.buttonPlan, ns.situations
    local saved, savedSit, oldForm, oldKnows, oldRead, oldBase = ns.db.buttonPins, ns.db.buttonSit, A.Form, E.Knows, S.Read, S.StealthBase
    local oldAbil = FS and FS.FormAbilities
    ns.db.buttonPins, ns.db.buttonSit = pins, {}
    A.Form = function() return form end
    S.Read = function() return form, false end
    S.StealthBase = function() return CAT end
    E.Knows = function(_, s) return knows[s] == true end
    if FS then FS.FormAbilities = function() return abil or {} end end
    BP.Invalidate()
    local ok, err = pcall(fn)
    ns.db.buttonPins, ns.db.buttonSit, A.Form, E.Knows, S.Read, S.StealthBase = saved, savedSit, oldForm, oldKnows, oldRead, oldBase
    if FS then FS.FormAbilities = oldAbil end
    BP.Invalidate()
    if ns.buttonsView and ns.buttonsView.Fill then pcall(ns.buttonsView.Fill, ns.buttonsView) end
    return ok, err
end

ns:Register("test", "click: a press's menu shows a choice held from its form, and \"Flow's default\" makes it Flow's there", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local P = ns.buttonPins
    local pins = { [2] = { shift = { ["Cat Form|fight"] = pin("Rake") } } }
    local ok, err = withChoices(pins, CAT, { Rake = true }, { Rake = CAT }, function()
        local held, from = P.Held(2, "shift", "stealth|fight")
        t:ok(held and held.spell == "Rake" and from == "Cat Form|fight", "hidden in a fight: Rake, from Cat Form in a fight")
        local items = P.MenuItems(2, "shift", nil, "Cat Form|calm")
        local yours, flow
        for _, it in ipairs(items or {}) do
            if it.text and it.text:find("^Yours: Rake %(from Cat Form, in a fight%)") then yours = it end
            if it.text and it.text:find("^Flow's default") and it.func then flow = it end
        end
        t:ok(yours ~= nil and yours.checked, "the menu for Cat Form out of a fight: \"Yours: Rake (from Cat Form, in a fight)\", ticked")
        t:ok(flow ~= nil and not flow.checked, "and \"Flow's default\" not ticked")
        if not flow then return end
        local okC, e = pcall(flow.func)
        t:ok(okC, "the click: " .. tostring(e))
        t:ok(P.Held(2, "shift", "Cat Form|calm") == nil, "Cat Form out of a fight: Flow's default now")
        t:ok(type(pins[2].shift["Cat Form|calm"]) == "table" and pins[2].shift["Cat Form|calm"].flow == true, "kept as Flow's default chosen there")
        t:eq((P.Held(2, "shift", "stealth|fight") or {}).spell, "Rake", "the other situations still hold Rake")
        t:ok(P.Lines()[1]:find("button 2 Shift (Cat Form, out of a fight): Flow's default (chosen there)", 1, true) ~= nil, "/flow buttons pins says so")
        -- Rake chosen there again, then "Flow's default" with nothing held: no mark left.
        t:ok(P.Set(2, "shift", nil, "Cat Form|fight"), "Cat Form in a fight back to Flow's")
        t:ok(P.Held(2, "shift", "stealth|fight") == nil, "nothing of yours left to hold")
    end)
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "buttons: the pull's check finds a spell on two presses and one of Flow's that moved", function(t)
    local PW = ns.pressWatch
    t:ok(PW ~= nil, "loaded")
    if not PW then return end
    local function rec(id, stealthed, pins, rows, v)
        local r = { id = id, v = v or "26.51.13", pins = pins, sit = { form = CAT, stealthed = stealthed }, buttons = {} }
        for b, row in pairs(rows) do
            r.buttons[b] = { presses = {} }
            for slot, e in pairs(row) do r.buttons[b].presses[slot] = { what = e[1], rule = e[2] } end
        end
        return r
    end
    -- Pulls #347 and #348 of 20 Dec, as the diagnostics had them.
    local fight = rec(347, false, 11, { [1] = { key = { "Claw", "lock" }, shift = { "Rake", "order" }, ctrl = { "Ravage", "order" }, alt = { "Faerie Fire", "yours" },
        more = { "Feral Charge (Cat)", "order" } }, [2] = { key = { "Ferocious Bite", "order" }, more = { "Dash", "order" } } })
    local opener = rec(348, true, 11, { [1] = { key = { "Ravage", "stealth" }, shift = { "Rake", "order" }, ctrl = { "Faerie Fire", "order" }, alt = { "Dash", "order" },
        more = { "Feral Charge (Cat)", "order" } }, [2] = { key = { "Ferocious Bite", "order" }, more = { "War Stomp", "deal" } } })
    local moved = PW.MovedNow({ fight, opener }, opener)
    t:eq(#moved, 1, "one spell of Flow's moved")
    t:ok(moved[1] and moved[1].what == "Dash" and moved[1].a.b == 2 and moved[1].z.b == 1 and moved[1].z.slot == "alt", "Dash: button 2's Ctrl + Shift, then button 1's Alt")
    t:ok(moved[1] and PW.MoveText(moved[1]):find("Hidden", 1, true) ~= nil, "said with the situation: " .. tostring(moved[1] and PW.MoveText(moved[1])))
    t:eq(PW.MoveText(moved[1] or {}), PW.MoveText({ what = moved[1] and moved[1].what, a = moved[1] and moved[1].z, z = moved[1] and moved[1].a }), "said the same either way round")
    local mine = rec(349, true, 12, { [1] = { alt = { "Dash", "order" } } })
    t:eq(#PW.MovedNow({ fight, mine }, mine), 0, "other choices of yours: not compared")
    local later = rec(350, true, 11, { [1] = { alt = { "Dash", "order" } } }, "26.51.17")
    t:eq(#PW.MovedNow({ fight, later }, later), 0, "another version: not compared")
    t:eq(#PW.Moves({ fight, opener }), 1, "the kept pulls: one move")
    local two = rec(351, false, 11, { [1] = { ctrl = { "Faerie Fire", "order" }, alt = { "Faerie Fire", "yours" } } })
    local twice = PW.Twice(two)
    t:ok(#twice == 1 and twice[1].b == 1 and twice[1].what == "Faerie Fire", "Faerie Fire on Ctrl and Alt: found")
    t:eq(PW.TwiceText(twice[1] or {}), "Faerie Fire on Ctrl and Alt of one button at the pull", "in words")
    t:eq(#PW.Twice(fight), 0, "one spell a press: nothing")
    local lines = PW.Lines({ fight, opener, two })
    t:ok(lines[1]:find("1 time(s) a spell on two presses", 1, true) ~= nil and lines[1]:find("1 spell(s) of Flow's moved", 1, true) ~= nil, "the diagnostics' line: " .. tostring(lines[1]))
    -- (26.51.18) The pulls were 26.51.13's: a move in them is an older Flow's, and the count says none is this one's.
    -- (Flow's own ns.Version stood in for, put back.)
    local realVersion = ns.Version
    ns.Version = function() return "26.51.18" end
    local okV, l2 = pcall(PW.Lines, { fight, opener })
    ns.Version = function() return "26.51.13" end
    local okW, l3 = pcall(PW.Lines, { fight, opener })
    ns.Version = realVersion
    t:ok(okV and l2[1]:find("(0 in this version, 26.51.18)", 1, true) ~= nil, "none of this version's: " .. tostring(okV and l2[1] or l2))
    t:ok(okV and l2[2] ~= nil and l2[2]:find("v26.51.13 (an older Flow): Dash", 1, true) ~= nil, "the move marked an older Flow's: " .. tostring(okV and l2[2]))
    t:ok(okW and l3[1]:find("(1 in this version, 26.51.13)", 1, true) ~= nil and l3[2]:find("an older Flow", 1, true) == nil, "this version's: counted, not marked old")
    t:eq(PW.PinSig({ [1] = { alt = { ["Cat Form|fight"] = pin("Faerie Fire") } } }), PW.PinSig({ [1] = { alt = { ["Cat Form|fight"] = pin("Faerie Fire") } } }), "the same choices: the same number")
    t:ok(PW.PinSig({ [1] = { alt = { ["Cat Form|fight"] = pin("Faerie Fire") } } }) ~= PW.PinSig({ [1] = { ctrl = { ["Cat Form|fight"] = pin("Faerie Fire") } } }), "others: another")
    t:eq(PW.PinSig({}), 0, "none: 0")
    -- Into Flow Problems, at the pull (its saved list put back).
    local d = ns.db and ns.db.diag
    if d then
        local saved = d.problems
        d.problems = {}
        local okC, n = pcall(PW.Check, opener, { fight, opener })
        local found = false
        for _, e in ipairs(d.problems) do if e.kind == "press" and e.text:find("Dash", 1, true) then found = true end end
        d.problems = saved
        t:ok(okC and n == 1 and found, "a Flow Problems entry of kind \"press\" for Dash (" .. tostring(n) .. ")")
    end
end)

-- 26.51.18: "button 2 (key): icon Ferocious Bite, key set to Ferocious Bite on target, cast Claw", x22: Ferocious
-- Bite was refused, and button 1's Claw, sent before button 1's own PostClick, was given to it.
ns:Register("test", "press audit: a press of another Flow button ends the one waiting; a lower rank says which press", function(t)
    local Au, R = ns.audit, ns.ranks
    local fb = { b = 2, press = Au.PressId("LeftButton", nil), t = 10 }
    t:ok(Au.Ends(fb, 1, "LeftButton", 10.1), "button 1's key right after button 2's: ends it (Claw isn't button 2's)")
    t:ok(Au.Ends(fb, 3, Au.PressId("LeftButton", nil), 10.1), "button 3's key: ends it (Rejuvenation isn't button 2's)")
    t:ok(Au.Ends(fb, 2, Au.PressId("LeftButton", "shift"), 10.1), "another press of button 2: ends it")
    t:ok(not Au.Ends(fb, 2, Au.PressId("LeftButton", nil), 10.1), "the same press's key up: doesn't")
    t:ok(not Au.Ends(nil, 1, "LeftButton", 10), "nothing waiting: nothing to end")
    t:eq(Au.PressWords(4, Au.PressId("LeftButton", "alt")), "button 4's Alt", "button 4's Alt, in words")
    t:eq(Au.PressWords(1, "heal"), "button 1's Shift", "button 1's Shift press is its \"heal\" click")
    t:eq(Au.PressWords(1, "LeftButton"), "button 1's key", "and its key")
    t:ok(Au.PRESSES.FlowCastButton == 1 and Au.PRESSES.FlowBuffButton == 2 and Au.PRESSES.FlowButton3 == 3 and Au.PRESSES.FlowButton4 == 4,
        "all four buttons are watched")
    t:ok(R.FromWords("button 4's Alt, set to \"Thorns\""):find("a Flow press: button 4's Alt", 1, true) ~= nil, "a Flow press: said which")
    local outside = R.FromWords(nil)
    t:ok(outside:find("not a Flow press", 1, true) ~= nil and outside:find("action bars", 1, true) ~= nil, "not Flow's: an action bar or a click binding: " .. outside)
    local okL, lines = pcall(R.Lines)
    t:ok(okL and type(lines) == "table" and lines[1] ~= nil, "the diagnostics' \"spell ranks\" lines")
end)
