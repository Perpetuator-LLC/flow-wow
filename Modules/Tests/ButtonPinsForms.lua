-- Self-tests for a spell per form and per situation on a press (Modules/Rotation/ButtonPins.lua, 0.35.910):
-- "I can't pick a spell per form or per situation ... when I click on a button to assign it, it should
-- show all of the different conditions, and then I can pick the spell for that condition." Same harness
-- as Modules/Tests.lua (ns:Register("test", ...)); the saved pins are put back after each. No game function
-- is stood in for (CLAUDE.md: it would taint the Flow key): only Flow's own (ns.api.Form, E.Knows,
-- FS.FormAbilities, ns.menu.Open).

local _, ns = ...

-- Runs fn with the pins, the form and what you know stood in for, and puts them all back.
local function withPins(pins, form, knows, abil, fn)
    local E, A, FS, BP = ns.rotation, ns.api, ns.formSpells, ns.buttonPlan
    local saved, oldForm, oldKnows = ns.db.buttonPins, A.Form, E.Knows
    local oldAbil = FS and FS.FormAbilities
    ns.db.buttonPins = pins
    A.Form = function() return form end
    E.Knows = function(_, s) return knows[s] == true end
    if FS then FS.FormAbilities = function() return abil or {} end end
    BP.Invalidate()
    local ok, err = pcall(fn)
    ns.db.buttonPins, A.Form, E.Knows = saved, oldForm, oldKnows
    if FS then FS.FormAbilities = oldAbil end
    BP.Invalidate()
    return ok, err
end

ns:Register("test", "buttons: a press's spell per form and situation, the more specific one wins", function(t)
    local P = ns.buttonPins
    t:ok(P and P.Resolve, "loaded")
    if not P then return end
    t:eq(P.Key("Cat Form", "fight"), "Cat Form|fight", "a condition's key: form and situation")
    t:eq(P.Key(nil, nil), P.ALWAYS, "neither: always")
    local f, s = P.Split("Cat Form|fight")
    t:ok(f == "Cat Form" and s == "fight", "split back")
    f, s = P.Split(P.ALWAYS)
    t:ok(f == nil and s == nil, "always: any form, any situation")
    t:eq(P.CondName(P.ALWAYS), "Always", "named: Always")
    t:eq(P.CondName("*|fight"), "In a fight", "named: In a fight")
    t:eq(P.CondName("none|*"), "No form", "named: No form")
    t:eq(P.CondName("Bear Form|calm"), "Bear Form, out of a fight", "named: the form, the situation")
    local conds = { [P.ALWAYS] = { spell = "Wrath" }, ["*|fight"] = { spell = "Moonfire" },
                    ["Cat Form|*"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" } }
    t:eq(P.Resolve(conds, "Cat Form", "fight").spell, "Rip", "form and situation first")
    t:eq(P.Resolve(conds, "Cat Form", "calm").spell, "Rake", "then the form")
    t:eq(P.Resolve(conds, "Bear Form", "fight").spell, "Moonfire", "then the situation")
    t:eq(P.Resolve(conds, nil, "calm").spell, "Wrath", "then always")
    local pin, key = P.Resolve(conds, "Cat Form", "fight", function(p) return p.spell ~= "Rip" end)
    t:ok(pin and pin.spell == "Rake" and key == "Cat Form|*", "one that can't be cast gives way to the next")
    t:ok(P.Resolve({}, "Cat Form", "fight") == nil, "nothing of yours: Flow's choice")
    t:ok(P.Resolve({ ["none|*"] = { spell = "Wrath" } }, nil, "fight").spell == "Wrath", "no form is 'none'")
    -- Every class's forms: what the game's shapeshift bar lists, plus No form; none for a class without.
    local list = P.CondList({ "Battle Stance", "Defensive Stance" })
    local seen = {}
    for _, c in ipairs(list) do seen[c.key] = true end
    t:ok(seen[P.ALWAYS] and seen["*|fight"] and seen["*|calm"], "always and both situations")
    t:ok(seen["none|*"] and seen["Battle Stance|*"] and seen["Defensive Stance|fight"] and seen["Defensive Stance|calm"], "a warrior's stances and no form, each by situation")
    t:eq(#P.CondList({}), 3, "a class with no forms: always and the two situations")
end)

ns:Register("test", "buttons: pins from before a press had conditions are kept, as Always", function(t)
    local P = ns.buttonPins
    local old = { [2] = { shift = { spell = "Rip" }, alt = { item = "item:929" } }, [3] = { ctrl = { [P.ALWAYS] = { spell = "Maul" } } } }
    t:eq(P.Migrate(old), 2, "two old pins moved")
    t:eq(old[2].shift[P.ALWAYS].spell, "Rip", "a spell: under Always")
    t:eq(old[2].alt[P.ALWAYS].item, "item:929", "an item too")
    t:eq(old[3].ctrl[P.ALWAYS].spell, "Maul", "one already new: left as it is")
    t:eq(P.Migrate(old), 0, "a second time: nothing")
    -- The saved pins: read through the store, migrated the first time.
    local ok, err = withPins({ [2] = { shift = { spell = "Rip" } } }, nil, { Rip = true }, nil, function()
        t:eq(P.Of(2, "shift") and P.Of(2, "shift").spell, "Rip", "an old pin reads as Always")
        t:ok(type(ns.db.buttonPins[2].shift[P.ALWAYS]) == "table", "saved in the new shape")
        t:ok(P.Lines()[1]:find("button 2 Shift: Rip", 1, true) ~= nil, "/flow buttons pins names it as before")
    end)
    t:ok(ok, "ran: " .. tostring(err))
    t:ok(ns:Get("charData", "buttonPins") ~= nil, "kept per character")
end)

ns:Register("test", "buttons: the plan casts the pin for your form, in a fight or out", function(t)
    local P, BP = ns.buttonPins, ns.buttonPlan
    local pins = { [1] = { ctrl = { [P.ALWAYS] = { spell = "Wrath" }, ["*|fight"] = { spell = "Moonfire" },
        ["Cat Form|*"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" }, ["Bear Form|*"] = { spell = "Claw" } } } }
    local knows = { Wrath = true, Moonfire = true, Rake = true, Rip = true, Claw = true }
    local abil = { Rake = "Cat Form", Rip = "Cat Form", Claw = "Cat Form" }
    local function ctrl(form, fight)
        local got
        withPins(pins, form, knows, abil, function()
            local p = BP.PinsNow({}, fight)
            got = p and p[1] and p[1].ctrl and p[1].ctrl.spell
        end)
        return got
    end
    t:eq(ctrl("Cat Form", true), "Rip", "Cat Form in a fight: Rip")
    t:eq(ctrl("Cat Form", false), "Rake", "Cat Form out of one: Rake")
    t:eq(ctrl(nil, true), "Moonfire", "no form in a fight: Moonfire")
    t:eq(ctrl(nil, false), "Wrath", "no form out of one: Wrath (always)")
    t:eq(ctrl("Bear Form", true), "Moonfire", "Claw for Bear Form can't be cast there: the next one (in a fight)")
    t:eq(ctrl("Travel Form", false), "Wrath", "a form with nothing of its own: always (it takes you out: your choice)")
end)

ns:Register("test", "buttons: a change of form in a fight swaps button 1's presses to yours (the form handler)", function(t)
    local P, C = ns.buttonPins, ns.cast
    local forms = { { name = "Bear Form", index = 1 }, { name = "Cat Form", index = 3 } }
    local plan = { [0] = { key = "Wrath", ctrl = "Moonfire" }, [3] = { key = "Claw", ctrl = "Rake", more = "Rip" }, stealthForm = 3 }
    local row = { ctrl = { ["Cat Form|fight"] = { spell = "Rip" }, ["*|calm"] = { spell = "Thorns" } },
                  alt = { ["Bear Form|*"] = { spell = "Bash" } }, shift = { [P.ALWAYS] = { item = "item:929" } } }
    local n = P.Overlay(plan, forms, row, { "ctrl", "shift", "alt", "more" }, nil, 8, 9)
    t:ok(n >= 3, "set " .. tostring(n))
    t:eq(plan[3].ctrl, "Rip", "Cat Form: Rip on Ctrl")
    t:ok(plan[3].more == nil, "and off Ctrl + Shift, where the class's list had it")
    t:eq(plan[3].key, "Claw", "the key stays the class's")
    t:eq(plan[9] and plan[9].ctrl, "Rip", "prowling in Cat Form too")
    t:eq(plan[1] and plan[1].alt, "Bash", "Bear Form: Bash on Alt (a form with no class list gets one)")
    t:eq(plan[0].ctrl, "Moonfire", "no form: an out-of-a-fight pin isn't for a fight")
    t:ok(plan[0].shift == nil, "an item: the handler leaves the press as the pull set it")
    t:eq(P.Overlay({}, forms, nil, { "ctrl" }), 0, "nothing of yours: nothing")
    t:ok(C and C._FormSnippet and C._FormSnippet():find("u-", 1, true) ~= nil, "the handler reads who each press goes on")
    if not InCombatLockdown() then
        local ok, err = withPins({ [1] = { ctrl = { ["Cat Form|fight"] = { spell = "Rip" } } } }, nil, { Rip = true }, nil, function()
            local okS, e = pcall(C.SetFormKeys)
            if not okS then error(e, 0) end
        end)
        t:ok(ok, "the handler is set up with a pin per form: " .. tostring(err))
        pcall(C.SetFormKeys)   -- (as it was)
        t:ok(issecurevariable("RegisterStateDriver"), "the game's own function stays untainted")
    end
end)

ns:Register("test", "buttons: one spell per press for each condition, kept per condition", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local P = ns.buttonPins
    local ok, err = withPins({}, nil, {}, nil, function()
        t:ok(P.Set(2, "shift", { spell = "Rip" }, "Cat Form|*"), "Rip on button 2's Shift for Cat Form")
        t:ok(P.Set(3, "ctrl", { spell = "Rip" }, "Bear Form|*"), "and on button 3's Ctrl for Bear Form")
        t:ok(P.Of(2, "shift", "Cat Form|*") and P.Of(3, "ctrl", "Bear Form|*"), "both kept: two conditions")
        P.Set(3, "ctrl", { spell = "Rip" }, "Cat Form|*")
        t:ok(P.Of(2, "shift", "Cat Form|*") == nil and P.Of(3, "ctrl", "Cat Form|*") ~= nil, "the same condition: it leaves the first press")
        t:ok(P.HasFormPins(3) and not P.HasFormPins(4), "a press with a form's pin")
        local line = P.Lines()[1]
        t:ok(line:find("button 3 Ctrl (Bear Form): Rip", 1, true) ~= nil and line:find("button 3 Ctrl (Cat Form): Rip", 1, true) ~= nil, "/flow buttons pins lists each condition")
        t:ok(P.ClearPress(3, "ctrl") and P.Conds(3, "ctrl") == nil, "this press back to Flow's choice in every condition")
        t:ok(ns.db.buttonPins[3] == nil, "nothing left behind")
    end)
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: a press's cell lists every form and situation; each opens the spells; a right-click gives it back", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local V, P, J, BE, M = ns.buttonsView, ns.buttonPins, ns.buttons, ns.buttonEdit, ns.menu
    local wasOpen = BE.active
    local saved = ns.db.buttonPins
    local oldOpen = M.Open
    local ok, err = pcall(function()
        ns.db.buttonPins = {}
        local f = V:Open()
        t:ok(f and f:IsShown(), "Flow Buttons opens")
        if not f then return end
        local b = J.Count() >= 2 and 2 or 1
        local cell = f.rows[b].cells.shift
        local got
        M.Open = function(_, items) got = items; return true end
        local okC, e = pcall(cell:GetScript("OnClick"), cell, "LeftButton")
        t:ok(okC, "the click: " .. tostring(e))
        local rows = {}
        for _, it in ipairs(got or {}) do if it.opens and it.text then rows[#rows + 1] = it end end
        local want = P.CondList(P.Forms(b, "shift"))
        t:eq(#rows, #want, "a row for every condition (" .. #want .. ")")
        local byName = {}
        for _, it in ipairs(rows) do byName[it.text:match("^(.-):")] = it end
        for _, c in ipairs(want) do
            t:ok(byName[P.CondName(c.key)] ~= nil, "listed: " .. P.CondName(c.key))
        end
        t:ok(rows[1] and rows[1].text:find("Flow's choice", 1, true) ~= nil, "each says Flow's choice while nothing is yours")
        -- A condition that isn't the one now: a form's fight, else "In a fight".
        local forms = P.Forms(b, "shift")
        local cond = forms[1] and P.Key(forms[1], "fight") or P.Key(nil, "fight")
        local crow = byName[P.CondName(cond)]
        got = nil
        if crow then pcall(crow.func) end
        t:ok(got and got[1] and got[1].title and got[1].text:find(P.CondName(cond), 1, true) ~= nil, "it opens the spells for " .. P.CondName(cond))
        local pick
        for _, it in ipairs(got or {}) do
            if not pick and it.radio and it.func and it.text and not it.text:find("^Flow's choice") and not it.text:find("^Yours") then pick = it end
        end
        if pick then
            pcall(pick.func)
            t:ok(P.Of(b, "shift", cond) ~= nil, "choosing " .. tostring(pick.text) .. ": that condition's now")
            t:ok(P.Of(b, "shift") == nil, "and only that condition's")
            V.FillCells()
            t:ok((cell.others or 0) >= 1 and cell.more and cell.more:IsShown(), "the cell marks that another condition has one")
            local tip = table.concat(V.CellTip(b, "shift"), "\n")
            t:ok(tip:find(P.CondName(cond), 1, true) ~= nil, "its tooltip lists it")
            -- The menu again: the condition shows the spell; a right-click on it gives it back.
            got = nil
            pcall(cell:GetScript("OnClick"), cell, "LeftButton")
            local again
            for _, it in ipairs(got or {}) do
                if it.opens and it.text and it.text:find("^" .. P.CondName(cond):gsub("%p", "%%%0") .. ":") then again = it end
            end
            t:ok(again and again.checked and again.text:find(tostring(pick.text), 1, true) ~= nil, "the condition shows your spell")
            t:ok(again and M.RightClick(again), "a right-click on it")
            t:ok(P.Of(b, "shift", cond) == nil, "gives it back to Flow")
        else
            t:ok(true, "(no spell to choose on this character)")
        end
        t:ok(not M.RightClick({ text = "x" }), "a row without a right-click does nothing")
        -- Button 1's key: still Flow's own pick, nothing to choose.
        local items = P.CondMenu(1, "key", { spell = "Claw" })
        t:ok(#items == 2 and items[2].disabled, "button 1's key: Flow's own pick")
    end)
    M.Open = oldOpen
    ns.db.buttonPins = saved
    ns.buttonPlan.Invalidate()
    if not wasOpen and BE.active then BE.Leave() end
    t:ok(ok, "ran: " .. tostring(err))
end)
