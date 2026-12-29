-- Self-tests for 0.35.991: Flow Buttons' editor by situation (Modules/ButtonsSituations.lua; the tables are
-- Modules/Rotation/Situations.lua's). Same harness as Modules/Tests.lua; the saved choices, the picked
-- situation and the list are put back after each. Only Flow's own functions are stood in for (ns.menu.Open).
--   "see what's assigned for each mode"                          -> V.SetSit, V.SitCell, S.Table
--   "a toggle to see all of them"                                -> V.SetAll, V.FillAll
--   "copy that to another mode ... a reset to default"           -> V.SitCopy, V.SitReset
--   "click a press to choose its spell (castable first)"         -> S.CastableOf, S.CastableFirst

local _, ns = ...

ns:Register("test", "situations: what can be cast where, castable spells first, a situation's table", function(t)
    local S = ns.situations
    t:ok(S.CastableOf(true, nil, nil, nil, false, true, false, false), "a known spell with no needs: anywhere")
    t:ok(not S.CastableOf(false, nil, nil, nil, false, false, false, false), "one you don't know: nowhere")
    t:ok(S.CastableOf(true, nil, "Cat Form", "Cat Form", false, true, false, false), "Claw in Cat Form")
    t:ok(not S.CastableOf(true, nil, "Cat Form", "Bear Form", false, true, false, false), "Claw in Bear Form: no")
    t:ok(not S.CastableOf(true, nil, "Cat Form", nil, false, false, false, false), "Claw in no form: no")
    t:ok(S.CastableOf(true, { "Bear Form", "Dire Bear Form" }, nil, "Bear Form", false, true, false, false), "Feral Charge where it's asked for")
    t:ok(not S.CastableOf(true, { "Bear Form", "Dire Bear Form" }, nil, "Cat Form", false, true, false, false), "and not elsewhere")
    t:ok(not S.CastableOf(true, nil, nil, "Cat Form", false, true, true, false), "a spell the game refuses in a fight: not in one")
    t:ok(S.CastableOf(true, nil, nil, "Cat Form", false, false, true, false), "but out of one")
    t:ok(not S.CastableOf(true, nil, "Cat Form", "Cat Form", false, true, false, true), "Prowl in a fight, not hidden: no")
    t:ok(S.CastableOf(true, nil, "Cat Form", "Cat Form", true, true, false, true), "hidden already: it's how you leave it")
    t:ok(S.CastableOf(true, nil, "Cat Form", "Cat Form", false, false, false, true), "Prowl out of a fight")
    local list, n = S.CastableFirst({ "Wrath", "Claw", "Moonfire", "Rake" }, function(s) return s == "Claw" or s == "Rake" end)
    t:eq(table.concat(list, ","), "Claw,Rake,Wrath,Moonfire", "castable first, each group in its own order")
    t:eq(n, 2, "and how many are")
    list, n = S.CastableFirst({}, function() return true end)
    t:ok(#list == 0 and n == 0, "an empty list")
    -- A table: yours where you chose and it can be cast, else Flow's default, else nothing.
    local def = { [1] = { key = { spell = "Claw" }, shift = { spell = "Rake" } }, [2] = { key = { spell = "Ferocious Bite" } } }
    local store = { [1] = { key = { ["Cat Form|fight"] = { spell = "Shred" } }, shift = { ["Cat Form|fight"] = { spell = "Rip" } } },
                    [2] = { ctrl = { ["Cat Form|fight"] = { spell = "Wrath" } }, key = { ["Bear Form|fight"] = { spell = "Swipe" } } } }
    local function pinnable(b, slot) return not (b == 1 and slot == "key") end
    local tab = S.TableOf("Cat Form|fight", def, store, { "key", "shift", "ctrl" }, 2, pinnable, function(p) return p.spell ~= "Wrath" end)
    t:ok(tab[1].key.step.spell == "Claw" and not tab[1].key.mine, "button 1's key: Flow's own, whatever the store says")
    t:ok(tab[1].shift.step.spell == "Rip" and tab[1].shift.mine, "its Shift: yours")
    t:ok(tab[2].key.step.spell == "Ferocious Bite" and not tab[2].key.mine, "button 2's key: Flow's default (yours is Bear Form's)")
    t:ok(tab[2].ctrl == nil, "yours can't be cast and Flow has nothing: the press holds nothing")
    t:ok(tab[1].ctrl == nil, "nothing of either: nothing")
    local again = S.TableOf("Cat Form|fight", def, store, { "key", "shift", "ctrl" }, 2, pinnable, function(p) return p.spell ~= "Wrath" end)
    t:ok(again[1].shift.step == tab[1].shift.step and again[2].key.step == tab[2].key.step, "asked twice: the same table")
end)

-- Runs fn with Flow Buttons open, the choices empty and the menu stood in for; everything put back.
local function inEditor(t, fn)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local V, BE, M, BP = ns.buttonsView, ns.buttonEdit, ns.menu, ns.buttonPlan
    local wasOpen = BE.active
    local saved, savedSit, sit, allOn, oldOpen = ns.db.buttonPins, ns.db.buttonSit, V.sit, V.allOn, M.Open
    local got = {}
    local ok, err = pcall(function()
        ns.db.buttonPins, ns.db.buttonSit = {}, {}
        V.sit, V.allOn = nil, false
        local f = V:Open(ns.buttons.Count() >= 2 and 2 or 1)
        t:ok(f and f:IsShown() and f.sitStrip ~= nil, "Flow Buttons opens with the situation strip")
        if not (f and f.sitStrip) then return end
        M.Open = function(_, items) got.items = items; return true end
        fn(f, got)
    end)
    M.Open = oldOpen
    ns.db.buttonPins, ns.db.buttonSit = saved, savedSit
    V.sit = sit
    pcall(V.SetAll, allOn)
    BP.Invalidate()
    if V.SitForget then V.SitForget() end
    if not wasOpen and BE.active then BE.Leave() elseif V.Fill then pcall(V.Fill, V) end
    t:ok(ok, "ran: " .. tostring(err))
end
-- A situation other than the one you're in (every character has two: in a fight, out of one).
local function another()
    local S = ns.situations
    local now = S.Now()
    for _, key in ipairs(S.Keys()) do if key ~= now then return key, now end end
end

ns:Register("test", "click: the situation picker lists every situation and shows the one picked", function(t)
    inEditor(t, function(f, got)
        local V, S = ns.buttonsView, ns.situations
        local other, now = another()
        t:ok(f.sitStrip.pick:GetText():find(S.Name(now), 1, true) ~= nil and f.sitStrip.pick:GetText():find("(now)", 1, true) ~= nil, "it starts on the situation you're in")
        local okC, e = pcall(f.sitStrip.pick:GetScript("OnClick"), f.sitStrip.pick, "LeftButton")
        t:ok(okC and got.items, "the click opens a menu: " .. tostring(e))
        local rows = {}
        for _, it in ipairs(got.items or {}) do if it.radio then rows[#rows + 1] = it end end
        t:eq(#rows, #S.Keys() + 1, "the one you're in, then every situation")
        t:ok(rows[1].checked, "following you is ticked")
        local row
        for _, it in ipairs(rows) do if it.text:find(S.Name(other), 1, true) == 1 then row = it end end
        t:ok(row ~= nil, "listed: " .. S.Name(other))
        if not row then return end
        local okF = pcall(row.func)
        t:ok(okF and V.sit == other and V.SitPicked(), "picking it shows it")
        t:ok(f.sitStrip.pick:GetText():find(S.Name(other), 1, true) ~= nil and f.sitStrip.pick:GetText():find("(now)", 1, true) == nil, "the strip names it")
        local picked, _, key = V.SitCell(2, "shift")
        t:ok(picked and key == other, "the cells read that situation's table")
        pcall(rows[1].func)
        t:ok(V.sit == nil and not V.SitPicked(), "back to the one you're in")
        t:ok(not V.SetSit("*|fight"), "a wide condition can't be picked")
    end)
end)

ns:Register("test", "click: a press's spell is chosen for the situation shown, not the one you're in", function(t)
    inEditor(t, function(f, got)
        local V, S, P, J = ns.buttonsView, ns.situations, ns.buttonPins, ns.buttons
        local other, now = another()
        V.SetSit(other)
        local b = J.Count() >= 2 and 2 or 1
        local cell = f.cells.shift
        got.items = nil
        local okC, e = pcall(cell:GetScript("OnClick"), cell, "LeftButton")
        t:ok(okC and got.items and got.items[1].title and got.items[1].text:find(S.Name(other), 1, true) ~= nil, "the press's menu is for " .. S.Name(other) .. ": " .. tostring(e))
        local pick
        for _, it in ipairs(got.items or {}) do
            if not pick and it.radio and it.func and it.text and not it.text:find("^Flow's default") and not it.text:find("^Yours") and not it.text:find("^Follow") then pick = it end
        end
        if not pick then t:ok(true, "(no spell to choose on this character)") return end
        pcall(pick.func)
        t:ok(P.Of(b, "shift", other) ~= nil, "chosen for the situation shown")
        t:ok(P.Of(b, "shift", now) == nil, "and not for the one you're in")
        pcall(cell:GetScript("OnClick"), cell, "RightButton")
        t:ok(P.Of(b, "shift", other) == nil, "a right-click there: Flow's default again")
    end)
end)

ns:Register("test", "click: Copy to and Reset, for one situation and for all", function(t)
    inEditor(t, function(f, got)
        local V, S, P, J = ns.buttonsView, ns.situations, ns.buttonPins, ns.buttons
        local other, now = another()
        local b = J.Count() >= 2 and 2 or 1
        t:ok(P.Set(b, "shift", { spell = "Flow Test Spell" }, now), "a choice in the situation you're in")
        t:eq(S.Count(P.Store(), now), 1, "one of yours here")
        -- Copy to...
        got.items = nil
        local okC = pcall(f.sitStrip.copy:GetScript("OnClick"), f.sitStrip.copy, "LeftButton")
        t:ok(okC and got.items, "Copy to... opens a menu")
        local n, row = 0, nil
        for _, it in ipairs(got.items or {}) do
            if it.func then n = n + 1; if it.text == S.Name(other) then row = it end end
        end
        -- (26.53.43: counted, not one less than all: hidden by Shadowmeld you're in one that isn't on your class's list.)
        local others = 0
        for _, k in ipairs(S.Keys()) do if k ~= now then others = others + 1 end end
        t:eq(n, others, "every other situation, not itself")
        if row then pcall(row.func) end
        t:eq(P.Of(b, "shift", other) and P.Of(b, "shift", other).spell, "Flow Test Spell", "copied: the other has it")
        t:ok(P.Of(b, "shift", now) ~= nil, "and this one keeps it")
        t:ok(not V.SitCopy(now), "onto itself: nothing")
        -- Reset...: this situation.
        got.items = nil
        okC = pcall(f.sitStrip.reset:GetScript("OnClick"), f.sitStrip.reset, "LeftButton")
        t:ok(okC and got.items and #got.items == 4, "Reset... opens a menu: this button, this situation, every one")
        if got.items and got.items[3] then
            t:ok(not got.items[3].disabled, "this situation has something to reset")
            pcall(got.items[3].func)
        end
        t:ok(P.Of(b, "shift", now) == nil and P.Of(b, "shift", other) ~= nil, "this situation: Flow's default; the other keeps yours")
        -- Reset...: every situation.
        got.items = nil
        pcall(f.sitStrip.reset:GetScript("OnClick"), f.sitStrip.reset, "LeftButton")
        if got.items and got.items[4] then pcall(got.items[4].func) end
        t:ok(next(P.Store()) == nil, "every situation: nothing of yours left")
        got.items = nil
        pcall(f.sitStrip.reset:GetScript("OnClick"), f.sitStrip.reset, "LeftButton")
        t:ok(got.items and got.items[2].disabled and got.items[3].disabled and got.items[4].disabled, "nothing to reset: all greyed")
        -- This button, every situation: the others keep theirs.
        if J.Count() >= 2 then
            P.Set(2, "shift", { spell = "Flow Test Spell" }, other)
            P.Set(1, "shift", { spell = "Flow Test Spell" }, other)
            pcall(f.sitStrip.reset:GetScript("OnClick"), f.sitStrip.reset, "LeftButton")
            if got.items and got.items[2] then pcall(got.items[2].func) end
            t:ok(P.Of(2, "shift", other) == nil and P.Of(1, "shift", other) ~= nil, "this button: Flow's default; button 1 keeps yours")
        end
    end)
end)

ns:Register("test", "click: All situations lists every one with its presses in the tab's place; a line shows it there, Back closes it", function(t)
    inEditor(t, function(f)
        local V, S = ns.buttonsView, ns.situations
        local other = another()
        t:ok(not (f.sitAll and f.sitAll:IsShown()), "the list starts closed")
        t:ok(f.cells.shift:IsShown(), "with the presses shown")
        local okC, e = pcall(f.sitStrip.all:GetScript("OnClick"), f.sitStrip.all, "LeftButton")
        t:ok(okC and V.allOn and f.sitAll:IsShown() and not f.cells.shift:IsShown(), "the click opens it, in the presses' place: " .. tostring(e))
        local keys = S.Keys()
        local shown = 0
        for _, r in ipairs(f.sitAll.rows) do if r:IsShown() then shown = shown + 1 end end
        t:eq(shown, #keys, "a line for every situation (" .. #keys .. ")")
        local r1 = f.sitAll.rows[1]
        t:ok(r1 and r1.key == keys[1] and r1.name:GetText():find(S.Name(keys[1]), 1, true) ~= nil, "named")
        t:ok(r1 and r1.icons[1][1] ~= nil and #r1.icons == 4 and #r1.icons[1] == 5, "four buttons, five presses each")
        local row
        for _, r in ipairs(f.sitAll.rows) do if r.key == other then row = r end end
        if row then
            local okR = pcall(row:GetScript("OnClick"), row, "LeftButton")
            t:ok(okR and V.sit == other and not V.allOn and f.cells.shift:IsShown(), "a click on a line shows that situation's presses")
            local okT = pcall(row:GetScript("OnEnter"), row)
            GameTooltip:Hide()
            t:ok(okT, "its tooltip")
        end
        pcall(f.sitStrip.all:GetScript("OnClick"), f.sitStrip.all, "LeftButton")
        t:ok(f.sitAll:IsShown(), "opened again")
        pcall(f.sitAll.back:GetScript("OnClick"), f.sitAll.back, "LeftButton")
        t:ok(not V.allOn and not f.sitAll:IsShown(), "Back: the button's tab again")
    end)
end)
