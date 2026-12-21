-- Self-tests for a spell per form and per situation on a press (Modules/Rotation/ButtonPins.lua, 0.35.910;
-- 0.35.990: one situation per choice, Situations.lua): "I can't pick a spell per form or per situation".
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); the saved pins are put back after each.
-- No game function is stood in for (CLAUDE.md: it would taint the Flow key): only Flow's own (ns.api.Form,
-- E.Knows, FS.FormAbilities, ns.situations.Read, ns.menu.Open).

local _, ns = ...

-- Runs fn with the pins, the form and what you know stood in for, and puts them all back.
-- hidden: prowling / stealthed (the situation's own reading, stood in for).
local function withPins(pins, form, knows, abil, fn, hidden)
    local E, A, FS, BP, S = ns.rotation, ns.api, ns.formSpells, ns.buttonPlan, ns.situations
    local saved, oldForm, oldKnows = ns.db.buttonPins, A.Form, E.Knows
    local savedSit, oldRead, oldBase = ns.db.buttonSit, S.Read, S.StealthBase
    local oldAbil = FS and FS.FormAbilities
    ns.db.buttonPins = pins
    ns.db.buttonSit = {}
    A.Form = function() return form end
    S.Read = function() return form, hidden == true end
    S.StealthBase = function() return "Cat Form" end   -- (26.51.17: a druid's, whatever class runs the tests)
    E.Knows = function(_, s) return knows[s] == true end
    if FS then FS.FormAbilities = function() return abil or {} end end
    BP.Invalidate()
    local ok, err = pcall(fn)
    ns.db.buttonPins, A.Form, E.Knows = saved, oldForm, oldKnows
    ns.db.buttonSit, S.Read, S.StealthBase = savedSit, oldRead, oldBase
    if FS then FS.FormAbilities = oldAbil end
    BP.Invalidate()
    return ok, err
end

ns:Register("test", "buttons: a press's spell is yours for the one situation, nothing wider", function(t)
    local P = ns.buttonPins
    t:ok(P and P.Resolve, "loaded")
    if not P then return end
    t:eq(P.Key("Cat Form", "fight"), "Cat Form|fight", "a situation's key: form and mode")
    local f, s = P.Split("Cat Form|fight")
    t:ok(f == "Cat Form" and s == "fight", "split back")
    t:eq(P.CondName("Bear Form|calm"), "Bear Form, out of a fight", "named: the form, the mode")
    t:eq(P.CondName("none|fight"), "No form, in a fight", "no form")
    t:eq(P.CondName("*|*"), "Always", "an old wide one still has its name (the upgrade's log)")
    t:eq(#P.Order("Cat Form", "fight"), 1, "one condition holds, not four")
    local conds = { ["*|*"] = { spell = "Wrath" }, ["*|fight"] = { spell = "Moonfire" },
                    ["Cat Form|*"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" } }
    t:eq(P.Resolve(conds, "Cat Form", "fight").spell, "Rip", "the situation's own")
    t:ok(P.Resolve(conds, "Cat Form", "calm") == nil, "nothing for this situation: Flow's default, not a wider pin")
    t:ok(P.Resolve(conds, "Bear Form", "fight") == nil, "another form: Flow's default")
    t:ok(P.Resolve(conds, "Cat Form", "fight", function(p) return p.spell ~= "Rip" end) == nil, "one that can't be cast: Flow's default, not the next condition's")
    t:ok(P.Resolve({ ["none|fight"] = { spell = "Wrath" } }, nil, "fight").spell == "Wrath", "no form is 'none'")
end)

ns:Register("test", "buttons: pins from before 0.35.910 and the wide ones are written into situations", function(t)
    local P, S = ns.buttonPins, ns.situations
    local old = { [2] = { shift = { spell = "Rip" }, alt = { item = "item:929" } }, [3] = { ctrl = { ["*|*"] = { spell = "Maul" } } } }
    t:eq(P.Migrate(old), 2, "two pre-0.35.910 pins take the 'always' shape first")
    t:eq(P.Migrate(old), 0, "a second time: nothing")
    -- The saved pins: read through the store, upgraded the first time.
    local ok, err = withPins({ [2] = { shift = { spell = "Rip" } } }, nil, { Rip = true }, nil, function()
        t:eq(P.Of(2, "shift") and P.Of(2, "shift").spell, "Rip", "an old pin holds in the situation you're in")
        t:ok(ns.db.buttonPins[2].shift["*|*"] == nil, "the wide key is gone")
        t:ok(type(ns.db.buttonPins[2].shift["none|calm"]) == "table" and type(ns.db.buttonPins[2].shift["none|fight"]) == "table", "written for No form, in a fight and out")
        t:ok(type(ns.db.buttonSit.old) == "table" and ns.db.buttonSit.old[2].shift["*|*"].spell == "Rip", "what was there before is kept")
        t:ok(ns.db.buttonSit.seen.none == true, "and the form is marked done")
        t:ok(P.Lines()[1]:find("button 2 Shift (No form, ", 1, true) ~= nil, "/flow buttons pins names the situation")
        t:ok(not P.Set(2, "ctrl", { spell = "Rip" }, "*|*"), "a wide condition can't be set any more")
    end)
    t:ok(ok, "ran: " .. tostring(err))
    t:ok(ns:Get("charData", "buttonPins") ~= nil and ns:Get("charData", "buttonSit") ~= nil, "kept per character")
    t:ok(S.IsKey("Cat Form|fight") and not S.IsKey("*|fight") and not S.IsKey("Cat Form|*"), "a situation is a form and a mode")
end)

ns:Register("test", "buttons: the plan casts your choice for the situation, else nothing of yours", function(t)
    local BP = ns.buttonPlan
    local pins = { [1] = { ctrl = { ["none|calm"] = { spell = "Wrath" }, ["none|fight"] = { spell = "Moonfire" },
        ["Cat Form|calm"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" }, ["Bear Form|fight"] = { spell = "Claw" },
        ["stealth|fight"] = { spell = "Rake" } } } }
    local knows = { Wrath = true, Moonfire = true, Rake = true, Rip = true, Claw = true }
    local abil = { Rake = "Cat Form", Rip = "Cat Form", Claw = "Cat Form" }
    local function ctrl(form, fight, hidden)
        local got
        withPins(pins, form, knows, abil, function()
            local p = BP.PinsNow({}, fight)
            got = p and p[1] and p[1].ctrl and p[1].ctrl.spell
        end, hidden)
        return got
    end
    t:eq(ctrl("Cat Form", true), "Rip", "Cat Form in a fight: Rip")
    t:eq(ctrl("Cat Form", false), "Rake", "Cat Form out of one: Rake")
    t:eq(ctrl(nil, true), "Moonfire", "no form in a fight: Moonfire")
    t:eq(ctrl(nil, false), "Wrath", "no form out of one: Wrath")
    t:ok(ctrl("Bear Form", true) == nil, "Claw for Bear Form can't be cast there: Flow's default")
    t:ok(ctrl("Travel Form", false) == nil, "a form with nothing of yours: Flow's default")
    t:eq(ctrl("Cat Form", true, true), "Rake", "prowling in Cat Form is its own situation")
    t:eq(ctrl("Cat Form", false, true), "Rake", "and out of a fight, hidden: hidden in a fight's choice holds (26.51.17)")
end)

ns:Register("test", "buttons: a change of form in a fight swaps button 1's presses to yours (the form handler)", function(t)
    local P, C = ns.buttonPins, ns.cast
    local forms = { { name = "Bear Form", index = 1 }, { name = "Cat Form", index = 3 } }
    local plan = { [0] = { key = "Wrath", ctrl = "Moonfire" }, [3] = { key = "Claw", ctrl = "Rake", more = "Rip" }, stealthForm = 3 }
    local row = { ctrl = { ["Cat Form|fight"] = { spell = "Rip" }, ["none|calm"] = { spell = "Thorns" }, ["stealth|fight"] = { spell = "Pounce" } },
                  alt = { ["Bear Form|fight"] = { spell = "Bash" } }, shift = { ["none|fight"] = { item = "item:929" } } }
    local n = P.Overlay(plan, forms, row, { "ctrl", "shift", "alt", "more" }, nil, 8, 9)
    t:ok(n >= 3, "set " .. tostring(n))
    t:eq(plan[3].ctrl, "Rip", "Cat Form: Rip on Ctrl")
    t:ok(plan[3].more == "Rake", "and off Ctrl + Shift, where the class's list had it: Rake, Ctrl's, goes there (26.51.17: a swap)")
    t:eq(plan[3].key, "Claw", "the key stays the class's")
    t:eq(plan[9] and plan[9].ctrl, "Pounce", "prowling: its own situation's spell")
    t:eq(plan[1] and plan[1].alt, "Bash", "Bear Form: Bash on Alt (a form with no class list gets one)")
    t:eq(plan[0].ctrl, "Thorns", "no form: the choice out of a fight holds in one too (26.51.17: a choice holds across its form)")
    t:ok(plan[0].shift == nil, "an item: the handler leaves the press as the pull set it")
    t:eq(P.Overlay({}, forms, nil, { "ctrl" }), 0, "nothing of yours: nothing")
    t:ok(C and C._FormSnippet and C._FormSnippet():find("u-", 1, true) ~= nil, "the handler reads who each press goes on")
    if not InCombatLockdown() then
        local ok, err = withPins({ [1] = { ctrl = { ["Cat Form|fight"] = { spell = "Rip" } } } }, nil, { Rip = true }, nil, function()
            local okS, e = pcall(C.SetFormKeys)
            if not okS then error(e, 0) end
        end)
        t:ok(ok, "the handler is set up with a choice per form: " .. tostring(err))
        pcall(C.SetFormKeys)   -- (as it was)
        t:ok(issecurevariable("RegisterStateDriver"), "the game's own function stays untainted")
    end
end)

ns:Register("test", "buttons: one spell per press for each situation, kept per situation", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local P = ns.buttonPins
    local ok, err = withPins({}, nil, {}, nil, function()
        t:ok(P.Set(2, "shift", { spell = "Rip" }, "Cat Form|fight"), "Rip on button 2's Shift for Cat Form in a fight")
        t:ok(P.Set(3, "ctrl", { spell = "Rip" }, "Bear Form|fight"), "and on button 3's Ctrl for Bear Form in a fight")
        t:ok(P.Of(2, "shift", "Cat Form|fight") and P.Of(3, "ctrl", "Bear Form|fight"), "both kept: two situations")
        P.Set(3, "ctrl", { spell = "Rip" }, "Cat Form|fight")
        t:ok(P.Of(2, "shift", "Cat Form|fight") == nil and P.Of(3, "ctrl", "Cat Form|fight") ~= nil, "the same situation: it leaves the first press")
        t:ok(P.HasFormPins(3) and not P.HasFormPins(4), "a press with a form's choice")
        P.Set(4, "alt", { spell = "Thorns" }, "none|calm")
        t:ok(not P.HasFormPins(4), "No form isn't a form's choice (no form handler for it)")
        local line = P.Lines()[1]
        t:ok(line:find("button 3 Ctrl (Bear Form, in a fight): Rip", 1, true) ~= nil and line:find("button 3 Ctrl (Cat Form, in a fight): Rip", 1, true) ~= nil, "/flow buttons pins lists each situation")
        t:ok(P.ClearPress(3, "ctrl") and P.Conds(3, "ctrl") == nil, "this press back to Flow's default in every situation")
        t:ok(ns.db.buttonPins[3] == nil, "nothing left behind")
    end)
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: a press's cell opens the spells for the situation you're in; a right-click gives it back", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local V, P, J, BE, M, S = ns.buttonsView, ns.buttonPins, ns.buttons, ns.buttonEdit, ns.menu, ns.situations
    local wasOpen = BE.active
    local saved, savedSit = ns.db.buttonPins, ns.db.buttonSit
    local oldOpen = M.Open
    local ok, err = pcall(function()
        ns.db.buttonPins = {}
        ns.db.buttonSit = {}
        local f = V:Open()
        t:ok(f and f:IsShown(), "Flow Buttons opens")
        if not f then return end
        local b = J.Count() >= 2 and 2 or 1
        local cell = f.rows[b].cells.shift
        local got
        M.Open = function(_, items) got = items; return true end
        local okC, e = pcall(cell:GetScript("OnClick"), cell, "LeftButton")
        t:ok(okC, "the click: " .. tostring(e))
        local now = S.Now()
        t:ok(got and got[1] and got[1].title and got[1].text:find(S.Name(now), 1, true) ~= nil, "it opens the spells for " .. S.Name(now))
        local pick
        local can, form = P.UsableNow(), P.FormNow()
        for _, it in ipairs(got or {}) do
            if not pick and it.radio and it.func and it.text and not it.text:find("^Flow's default") and not it.text:find("^Yours") and not it.text:find("^Follow")
                and can({ spell = it.text }, form) then pick = it end
        end
        if pick then
            pcall(pick.func)
            t:ok(P.Of(b, "shift", now) ~= nil, "choosing " .. tostring(pick.text) .. ": this situation's now")
            local n = 0
            for _ in pairs(P.Conds(b, "shift") or {}) do n = n + 1 end
            t:eq(n, 1, "and only this situation's")
            local tip = table.concat(V.CellTip(b, "shift"), "\n")
            t:ok(tip:find(S.Name(now), 1, true) ~= nil, "its tooltip names the situation")
            pcall(cell:GetScript("OnClick"), cell, "RightButton")
            t:ok(P.Of(b, "shift", now) == nil, "a right-click gives it back to Flow")
        else
            t:ok(true, "(no spell to choose on this character)")
        end
        t:ok(not M.RightClick({ text = "x" }), "a row without a right-click does nothing")
        local items = P.MenuItems(1, "key", { spell = "Claw" })
        t:ok(#items >= 2 and items[2].text:find("^Follow Flow's pick") ~= nil and items[2].checked and not items[2].disabled, "button 1's key follows Flow's pick until you choose (0.35.996: it can be changed)")
    end)
    M.Open = oldOpen
    ns.db.buttonPins, ns.db.buttonSit = saved, savedSit
    ns.buttonPlan.Invalidate()
    if not wasOpen and BE.active then BE.Leave() end
    t:ok(ok, "ran: " .. tostring(err))
end)
