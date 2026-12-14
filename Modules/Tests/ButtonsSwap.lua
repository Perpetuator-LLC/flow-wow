-------------------------------------------------------------------------------
-- Flow - Tests/ButtonsSwap.lua
-- (0.35.996) The editor as the maintainer asked for it on 14 Dec 2026: no special button (button 1's key can
-- be given a spell; "follow Flow's pick" is a choice any press can have), a spell on one press only in a
-- mode, a swap instead of a copy, and Flow's choices or your changes per mode.
-------------------------------------------------------------------------------
local _, ns = ...

local CAT = "Cat Form|fight"
-- Cat Form in a fight as Flow deals it (the maintainer's own case): Faerie Fire on Ctrl, Dash on Alt.
local function catDefault()
    return { [1] = { key = { spell = "Claw" }, shift = { spell = "Rake" }, ctrl = { spell = "Faerie Fire" }, alt = { spell = "Dash" } },
             [2] = { key = { spell = "Ferocious Bite" }, shift = { spell = "Rip" } } }
end
local SLOTS = { "key", "shift", "ctrl", "alt", "more" }
local function tableOf(store, def)
    local S = ns.situations
    return S.TableOf(CAT, def or catDefault(), store, SLOTS, 2, function() return true end, nil)
end
-- Saves the choices S.Swap asks for into a plain store, as P.Set does.
local function apply(store, sets)
    for _, e in ipairs(sets) do
        store[e.b] = store[e.b] or {}
        store[e.b][e.slot] = store[e.b][e.slot] or {}
        store[e.b][e.slot][CAT] = e.pin
    end
end
local function places(tab, spell)
    local out = {}
    for b = 1, 2 do
        for _, slot in ipairs(SLOTS) do
            local c = tab[b] and tab[b][slot]
            if c and c.step.spell == spell then out[#out + 1] = b .. ":" .. slot end
        end
    end
    return table.concat(out, ",")
end
-- Runs fn with the character's choices and switches set aside, and puts them back.
local function withStore(fn)
    local saved, savedSit = ns.db.buttonPins, ns.db.buttonSit
    ns.db.buttonPins, ns.db.buttonSit = {}, {}
    local ok, err = pcall(fn)
    ns.db.buttonPins, ns.db.buttonSit = saved, savedSit
    if ns.buttonPlan and ns.buttonPlan.Invalidate then ns.buttonPlan.Invalidate() end
    if not ok then error(err, 0) end
end

ns:Register("test", "buttons: choosing a spell swaps it with what the press had (Faerie Fire on Alt, Dash on Ctrl)", function(t)
    local S = ns.situations
    local store = {}
    local sets = S.Swap(tableOf(store), 1, "alt", { spell = "Faerie Fire" })
    t:eq(#sets, 2, "two presses change")
    t:ok(sets[1].b == 1 and sets[1].slot == "alt" and sets[1].pin.spell == "Faerie Fire", "Alt: Faerie Fire")
    t:ok(sets[2].b == 1 and sets[2].slot == "ctrl" and sets[2].pin.spell == "Dash", "Ctrl, where Faerie Fire was: Dash, what Alt had")
    apply(store, sets)
    local tab = tableOf(store)
    t:eq(places(tab, "Faerie Fire"), "1:alt", "Faerie Fire is on Alt and nowhere else (it showed on Ctrl too)")
    t:eq(places(tab, "Dash"), "1:ctrl", "Dash is on Ctrl and nowhere else")
    t:ok(tab[1].alt.mine and tab[1].ctrl.mine, "both are yours")
    t:eq(places(tab, "Rake"), "1:shift", "nothing else moved")
    -- Across buttons the same.
    sets = S.Swap(tab, 2, "key", { spell = "Rake" })
    apply(store, sets)
    tab = tableOf(store)
    t:eq(places(tab, "Rake"), "2:key", "Rake to button 2's key")
    t:eq(places(tab, "Ferocious Bite"), "1:shift", "Ferocious Bite to where Rake was")
    -- A spell that was on no press: only this press changes.
    sets = S.Swap(tab, 1, "more", { spell = "Cower" })
    t:eq(#sets, 1, "a spell from nowhere: one press")
    -- Onto an empty press: the press it was on is Flow's again, and Flow doesn't put it back there.
    store = {}
    sets = S.Swap(tableOf(store), 2, "ctrl", { spell = "Dash" })
    t:ok(#sets == 2 and sets[2].slot == "alt" and sets[2].pin == nil, "onto an empty press: the old one has no choice of yours")
    apply(store, sets)
    tab = tableOf(store)
    t:eq(places(tab, "Dash"), "2:ctrl", "Dash is only where you put it")
    t:eq(tab[1].alt, nil, "its old press shows nothing rather than Dash twice")
    -- Already there, and Flow's pick: nothing to swap.
    t:eq(#S.Swap(tableOf({}), 1, "ctrl", { spell = "Faerie Fire" }), 1, "the spell it already has: nothing else changes")
    t:eq(#S.Swap(tableOf({}), 2, "key", { pick = true }), 1, "follow Flow's pick: nothing to swap")
    -- Without a swap too (a choice from before): one press only.
    tab = tableOf({ [1] = { alt = { [CAT] = { spell = "Faerie Fire" } } } })
    t:eq(places(tab, "Faerie Fire"), "1:alt", "a choice made before this version: still on one press only")
end)

ns:Register("test", "buttons: Flow's choices or my changes, per mode; your changes are kept", function(t)
    local S = ns.situations
    withStore(function()
        local store = { [1] = { alt = { [CAT] = { spell = "Faerie Fire" } } } }
        t:ok(S.MineOn(CAT), "your changes are in use at first")
        t:eq(places(tableOf(store), "Faerie Fire"), "1:alt", "so Faerie Fire is on Alt")
        t:ok(S.SetMine(CAT, false) and not S.MineOn(CAT), "Use Flow's choices")
        local tab = tableOf(store)
        t:eq(places(tab, "Faerie Fire"), "1:ctrl", "Flow's own layout again")
        t:ok(not tab[1].alt.mine and tab[1].alt.step.spell == "Dash", "Alt is Flow's Dash")
        t:eq(store[1].alt[CAT].spell, "Faerie Fire", "your change is kept")
        t:ok(S.MineOn("Bear Form|fight"), "another mode isn't touched")
        t:ok(ns.buttonPins.Resolve(store[1].alt, "Cat Form", "fight") == nil, "the buttons read the same switch")
        t:ok(S.SetMine(CAT, true) and S.MineOn(CAT), "Use my changes")
        t:eq(places(tableOf(store), "Faerie Fire"), "1:alt", "yours again")
        t:ok(not S.SetMine("*|fight", false), "only one mode at a time")
    end)
end)

ns:Register("test", "buttons: no special button: button 1's key takes a spell, any press can follow Flow's pick", function(t)
    local S, P, BP, C = ns.situations, ns.buttonPins, ns.buttonPlan, ns.cast
    t:ok(S.IsPin({ pick = true }) and P.IsPin({ pick = true }), "\"follow Flow's pick\" is a choice")
    t:eq(S.IdOf({ pick = true }), "pick", "named apart from a spell")
    t:eq(P.Name({ pick = true }), "Flow's pick", "and in words")
    t:ok(P.Usable({ pick = true }, function() return false end), "it needs nothing known")
    local got, whose = S.Resolve({ [CAT] = { pick = true } }, CAT, { spell = "Rake" }, function() return false end)
    t:ok(got and got.pick and whose == "yours", "it wins over Flow's default for that press")
    -- The form handler: the key you chose for a form in a fight, the class's spell leaving its other press.
    local plan = { [3] = { key = "Claw", ctrl = "Faerie Fire", alt = "Dash", shift = "Shred" } }
    local row = { key = { [CAT] = { spell = "Shred" } }, alt = { [CAT] = { spell = "Faerie Fire" } }, ctrl = { [CAT] = { spell = "Dash" } } }
    withStore(function()
        local n = P.Overlay(plan, { { name = "Cat Form", index = 3 } }, row, C.FORM_SLOTS, nil, C.FORM_STATES, nil)
        t:eq(plan[3].key, "Shred", "Cat Form in a fight: the key is the spell you gave it")
        t:eq(plan[3].shift, nil, "and it isn't on Shift too")
        t:ok(plan[3].alt == "Faerie Fire" and plan[3].ctrl == "Dash", "Faerie Fire on Alt, Dash on Ctrl, in the fight")
        t:eq(n, 3, "three presses of yours")
    end)
    if InCombatLockdown() then return end
    withStore(function()
        local now = S.Now()
        local usable = P.UsableNow
        P.UsableNow = function() return function() return true end end   -- (Flow's own function: any spell counts as known)
        local ok, err = pcall(function()
            t:eq(P.KeyStep(false), nil, "nothing chosen: button 1's key follows Flow's pick")
            t:ok(P.Set(1, "key", { spell = "Flow Test Spell" }, now), "button 1's key can be given a spell")
            local step = P.KeyStep(false)
            t:ok(step and step.spell == "Flow Test Spell", "and that's what the key casts")
            S.SetMine(now, false)
            t:eq(P.KeyStep(false), nil, "Use Flow's choices: Flow's pick again")
            S.SetMine(now, true)
            P.Set(1, "key", { pick = true }, now)
            t:eq(P.Of(1, "key", now), nil, "Flow's pick on the press that follows it anyway: no choice kept")
            if ns.buttons.Count() >= 2 then
                t:ok(P.Set(2, "key", { pick = true }, now) and P.Of(2, "key", now).pick, "button 2's key told to follow Flow's pick")
                local pins = BP.PinsNow({}, false, { spell = "Claw", kind = "damage", unit = "target" })
                t:ok(pins and pins[2] and pins[2].key and pins[2].key.spell == "Claw" and pins[2].key.followsPick, "it casts what button 1's key casts now")
                t:ok(BP.PinsNow({}, false, nil) == nil or BP.PinsNow({}, false, nil)[2] == nil, "nothing picked: Flow's default stands in")
            end
            -- The menu: button 1's key has every spell to choose from.
            local items = P.MenuItems(1, "key", { spell = "Claw" }, now)
            t:ok(items[2].text:find("^Follow Flow's pick") ~= nil and not items[2].disabled, "button 1's key: Flow's pick first, and it can be changed")
        end)
        P.UsableNow = usable
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: a chosen spell is saved as a swap, and the mode's switch and View picker work", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local S, P, V, BE, M = ns.situations, ns.buttonPins, ns.buttonsView, ns.buttonEdit, ns.menu
    local wasOpen = BE.active
    local sit, allOn, oldOpen, oldTable = V.sit, V.allOn, M.Open, S.Table
    withStore(function()
        local ok, err = pcall(function()
            local now = S.Now()
            -- The swap, saved (the mode's table stood in for: the character's own spells differ).
            S.Table = function() return tableOf(ns.db.buttonPins) end
            local changed, n = P.Choose(1, "alt", { spell = "Faerie Fire" }, now)
            t:ok(changed and n == 2, "choosing Faerie Fire for Alt changes two presses")
            t:eq(P.Of(1, "alt", now) and P.Of(1, "alt", now).spell, "Faerie Fire", "Alt: Faerie Fire")
            t:eq(P.Of(1, "ctrl", now) and P.Of(1, "ctrl", now).spell, "Dash", "Ctrl: Dash")
            S.Table = oldTable
            -- The editor.
            V.sit, V.allOn = nil, false
            local f = V:Open()
            t:ok(f and f.sitStrip and f.sitStrip.use and f.sitStrip.pick, "Flow Buttons has the View picker and the switch")
            if not (f and f.sitStrip and f.sitStrip.use) then return end
            t:eq(f.sitStrip.label:GetText(), "View", "\"View\" stands where \"Casts (click to choose)\" was")
            t:eq(f.castsLabel and f.castsLabel:GetText() or "", "", "and that label is gone")
            t:ok(f.sitStrip.use:GetText() == "Using my changes" and V.SitUsing(), "it starts on your changes")
            local okC, e = pcall(f.sitStrip.use:GetScript("OnClick"), f.sitStrip.use, "LeftButton")
            t:ok(okC and not V.SitUsing() and not S.MineOn(now), "a click: Flow's choices " .. tostring(e or ""))
            t:eq(f.sitStrip.use:GetText(), "Using Flow's choices", "and the button says so")
            t:ok(P.Of(1, "alt", now) ~= nil, "your changes are kept")
            pcall(f.sitStrip.use:GetScript("OnClick"), f.sitStrip.use, "LeftButton")
            t:ok(V.SitUsing() and f.sitStrip.use:GetText() == "Using my changes", "a second click: yours again")
            local got
            M.Open = function(_, items) got = items; return true end
            pcall(f.sitStrip.pick:GetScript("OnClick"), f.sitStrip.pick, "LeftButton")
            t:ok(got and #got >= 2, "the View picker lists the modes")
            got = nil
            pcall(f.sitStrip.reset:GetScript("OnClick"), f.sitStrip.reset, "LeftButton")
            t:ok(got and got[2] and got[2].func, "Reset to Flow's opens its menu")
            if got and got[2] then pcall(got[2].func) end
            t:eq(P.Of(1, "alt", now), nil, "this mode is Flow's again")
        end)
        S.Table, M.Open = oldTable, oldOpen
        V.sit, V.allOn = sit, allOn
        if not ok then error(err, 0) end
    end)
    if not wasOpen and BE.active then BE.Leave() end
end)
