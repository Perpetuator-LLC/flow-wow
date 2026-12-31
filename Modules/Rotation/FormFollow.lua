-------------------------------------------------------------------------------
-- Flow - Modules/Rotation/FormFollow.lua
-- (0.35.1044) Buttons 2 to 4 follow a change of form in a fight, as button 1 has since 0.35.326.
--
-- docs/BUTTONS.md said it plainly ("Not done yet"): "Buttons 2 to 4 don't follow a change of form in a fight.
-- Only button 1 has the game's form handler. Until they have one, what they hold in a fight is the table of the
-- situation you pulled in." So a druid who pulled in Cat Form and went Bear kept Ferocious Bite on button 2's key.
--
-- How: a secure button can't be told what to cast in a fight, but the game's own state handler can, when the
-- form changes (the same way button 1's form key works, Cast.lua C.SetFormKeys). At the pull (the last moment the
-- buttons can be set up) Flow hands one handler every form's table for each Fight button: the key and each press,
-- from the situation "<form>, in a fight" (Situations.lua S.Table: your choices there, else Flow's own fight
-- layout). The form you pulled in gets exactly what the buttons hold at that moment, so going back to it puts
-- them back. A press a form's table leaves empty is left as it was. Spells only (an item is the same in every
-- form). Only Fight buttons: the others hold heals, cures and buffs, which don't change with your form.
-- (26.52.117) And the Heal button's key, for a class with a form's own emergency heal (EmergencyHeals.lua):
-- Frenzied Regeneration in Bear Form, what it had before out of it. Its other presses stay as they are.
-- The tick "Change the key with your form in a fight" (C.FormKeyOn) turns it off with button 1's.
-------------------------------------------------------------------------------
local _, ns = ...
local FF = {}
ns.formFollow = FF

local C, A = ns.cast, ns.api

FF.STATES = 8          -- form numbers the handler is given (0 = no form), as Cast.lua's C.FORM_STATES
FF.SLOTS = { "key", "shift", "ctrl", "alt", "more" }
-- Button 2's press attributes go by the click name its modifier keys send (CareKeys.lua K.BUTTON); buttons 3 and 4's by
-- the same names, and by the modifier held as well (for the mouse: ExtraButton.lua X.Attrs, 26.53.23).
FF.X_MOD = { shift = "shift", ctrl = "ctrl", alt = "alt", more = "ctrl-shift" }

-- The handler's script. For every target (a frame and the attribute names one press uses on it), the spell for
-- the new state, when there is one. Runs in the game's secure environment: only what it allows.
FF.SNIPPET = [[
    if not PlayerInCombat() then return end
    local n = self:GetAttribute("count") or 0
    for i = 1, n do
        local spell = self:GetAttribute("s" .. i .. "-" .. newstate)
        if spell and spell ~= "" then
            local f = self:GetFrameRef("f" .. i)
            if f then
                local pre, suf = self:GetAttribute("pre" .. i) or "", self:GetAttribute("suf" .. i) or ""
                local u = self:GetAttribute("u" .. i .. "-" .. newstate)
                if u == "" then u = self:GetAttribute("nu" .. i) end
                f:SetAttribute(pre .. "item" .. suf, nil)
                f:SetAttribute(pre .. "type" .. suf, "spell")
                f:SetAttribute(pre .. "spell" .. suf, spell)
                f:SetAttribute(pre .. "unit" .. suf, u)
            end
        end
    end
]]

-- Pure: the targets for one button: { b, slot, frame, pre, suf } each. btn: the button; presses: its small icons'
-- own secure buttons by slot (nil: none); kind: "self" (button 2: modifiers by click name) or "extra" (3 and 4).
function FF.TargetsOf(b, btn, presses, kind, careButton)
    local out = {}
    if not btn then return out end
    out[#out + 1] = { b = b, slot = "key", frame = btn, pre = "", suf = "" }
    -- (26.52.25: the click its key makes; the one above is the mouse's: EmptyPress.lua.)
    out[#out + 1] = { b = b, slot = "key", frame = btn, pre = "*", suf = "-" .. ns.emptyPress.KEY }
    for _, slot in ipairs(FF.SLOTS) do
        if slot ~= "key" then
            if kind == "extra" then
                out[#out + 1] = { b = b, slot = slot, frame = btn, pre = "*", suf = "-" .. ns.emptyPress.SLOT[slot], press = true }
                out[#out + 1] = { b = b, slot = slot, frame = btn, pre = FF.X_MOD[slot] .. "-", suf = "1", press = true }
            elseif careButton and careButton[slot] then
                out[#out + 1] = { b = b, slot = slot, frame = btn, pre = "*", suf = "-" .. careButton[slot], press = true }
            end
            local p = presses and presses[slot]
            if p then out[#out + 1] = { b = b, slot = slot, frame = p, pre = "", suf = "" } end
        end
    end
    return out
end

-- Pure: the state driver's condition: each form by its number (as button 1's handler), else 0.
function FF.Cond(forms)
    local cond = {}
    for _, f in ipairs(forms or {}) do
        if f.index and f.index <= FF.STATES then cond[#cond + 1] = string.format("[form:%d] %d", f.index, f.index) end
    end
    if #cond == 0 then return nil end
    cond[#cond + 1] = "0"
    return table.concat(cond, "; ")
end

-- Pure: the spell and unit for one press in one state. tab: that form's table (S.Table); now: what the press holds
-- at the pull, for the form you pulled in ({ spell, unit } or nil); isNow: this state is that form.
-- harmful(spell) -> bool. -> spell or "", unit or ""
function FF.Entry(tab, b, slot, now, isNow, harmful)
    if isNow then
        if now and now.spell then return now.spell, now.unit or "" end
        return "", ""
    end
    local cell = tab and tab[b] and tab[b][slot]
    local step = cell and cell.step
    if not (step and step.spell) or cell.pick then return "", "" end
    local unit = step.unit
    if unit == nil then unit = (harmful and harmful(step.spell)) and "target" or "player" end
    if unit == "auto" then unit = "" end
    return step.spell, unit or ""
end

-- Pure: what one target holds now, read from its attributes. get(name) -> value
function FF.Held(t, get)
    local kind = get(t.pre .. "type" .. t.suf)
    if kind ~= "spell" then return nil end
    local spell = get(t.pre .. "spell" .. t.suf)
    if not spell then return nil end
    return { spell = spell, unit = get(t.pre .. "unit" .. t.suf) }
end

-- Does button b's key alone follow your form?
function FF.KeyOnly(b) return not ns.buttons.Has(b, "fight") and ns.emergencyHeals ~= nil and ns.emergencyHeals.Follows(b) end
-- The Fight buttons past button 1 (and that key), with their frames.
function FF.Targets()
    local J = ns.buttons
    local out = {}
    if not (J and J.Count and J.Has) then return out end
    local X, K = ns.extraButtons, ns.careKeys
    local xb = X and X._Buttons and X._Buttons() or {}
    for b = 2, J.Count() do
        local keyOnly = FF.KeyOnly(b)
        if J.Has(b, "fight") or keyOnly then
            local list
            if b < J.FIRST_EXTRA then
                local presses = {}
                for _, e in ipairs(K and K.DeckEntries and K.DeckEntries() or {}) do presses[e.slot] = e.frame end
                list = FF.TargetsOf(b, _G.FlowBuffButton, presses, "self", K and K.BUTTON)
            else
                local btn = xb[b]
                local presses = {}
                for i, p in ipairs(btn and btn.presses or {}) do
                    local slot = FF.SLOTS[i + 1]
                    if slot then presses[slot] = p end
                end
                list = FF.TargetsOf(b, btn, presses, "extra")
            end
            for _, t in ipairs(list) do if not keyOnly or t.slot == "key" then out[#out + 1] = t end end
        end
    end
    return out
end

local header, headerCond
FF.last = nil   -- what the last pull handed over (the diagnostics)

-- At the pull: every form's spells for every Fight button. -> how many presses were handed over, or false.
function FF.Arm()
    if InCombatLockdown() then return false end
    if not (C and C.FormKeyOn and C.FormKeyOn()) then FF.last = { off = true }; return false end
    local forms = A and A.StanceSpells and A.StanceSpells() or {}
    local cond = FF.Cond(forms)
    if not cond then FF.last = nil; return false end
    local targets = FF.Targets()
    if #targets == 0 then FF.last = { none = true }; return false end
    local S = ns.situations
    local nowIndex = 0
    for _, f in ipairs(forms) do if f.active then nowIndex = f.index end end
    local tabs = {}
    local function tabFor(state)
        if tabs[state] == nil then
            local name = S and S.NONE or "none"
            for _, f in ipairs(forms) do if f.index == state then name = f.name end end
            local ok, tab = pcall(function() return S and S.Table and S.Table(S.Key(name, "fight")) end)
            tabs[state] = ok and type(tab) == "table" and tab or false
        end
        return tabs[state] or nil
    end
    local harmful = A and A.Harmful
    local handed, states = 0, { 0 }
    for _, f in ipairs(forms) do if f.index and f.index <= FF.STATES then states[#states + 1] = f.index end end
    local rows = {}
    ns.pullReady.Together(function()
        for _, t in ipairs(targets) do
            local okH, now = pcall(FF.Held, t, function(name) return t.frame:GetAttribute(name) end)
            now = okH and now or nil
            local row = {}
            for _, st in ipairs(states) do
                -- (26.53.85: the form you're in goes by what the press holds: no table of its own to work out.)
                local spell, unit = FF.Entry(st ~= nowIndex and tabFor(st) or nil, t.b, t.slot, now, st == nowIndex, harmful)
                row["s" .. st], row["u" .. st] = spell, unit
                if spell ~= "" and st ~= nowIndex then handed = handed + 1 end
            end
            rows[FF.RowKey(t)] = row
        end
    end)
    if not FF.Write(targets, rows, cond) then return false end
    FF.last = { at = GetTime(), targets = #targets, handed = handed, form = nowIndex, cond = cond }
    return handed
end
-- A target's name among the rows: the same button and press after a reload.
function FF.RowKey(t) return table.concat({ t.b, t.slot, t.pre, t.suf }, ":") end
local written = {}   -- the forms that ever had a row
-- Hands the rows to the game's handler (made once). rows: { [FF.RowKey] = { s0 = spell in no form, u0 = its unit, s1 = ... } }
function FF.Write(targets, rows, cond)
    if not header then
        local ok, h = pcall(CreateFrame, "Frame", "FlowFormFollow", UIParent, "SecureHandlerStateTemplate")
        if not ok or not h or not h.SetFrameRef then
            if not FF.failed then ns:Log("buttons", "form follow: this client has no secure state handler") end
            FF.failed = true
            return false
        end
        header = h
        h:SetAttribute("_onstate-flowfollow", FF.SNIPPET)
    end
    local n = 0
    for _, t in ipairs(targets) do
        local row = rows[FF.RowKey(t)]
        if row then
            n = n + 1
            header:SetFrameRef("f" .. n, t.frame)
            header:SetAttribute("pre" .. n, t.pre)
            header:SetAttribute("suf" .. n, t.suf)
            -- (26.52.25: a press with no unit says so, or it takes the key's own: EmptyPress.lua.)
            header:SetAttribute("nu" .. n, t.press and ns.emptyPress.NoUnit() or nil)
            for st = 0, FF.STATES do
                if row["s" .. st] ~= nil then written[st] = true end
                if written[st] then
                    header:SetAttribute("s" .. n .. "-" .. st, row["s" .. st])
                    header:SetAttribute("u" .. n .. "-" .. st, row["u" .. st])
                end
            end
        end
    end
    header:SetAttribute("count", n)
    if cond ~= headerCond then
        if headerCond and UnregisterStateDriver then UnregisterStateDriver(header, "flowfollow") end
        RegisterStateDriver(header, "flowfollow", cond)
        headerCond = cond
    end
    FF.rows = { cond = cond, rows = rows }
    return true
end
-- (FirstUp.lua) As the last pull handed it over.
ns:Register("firstUp", "every button's change of form", { order = 60, words = "their change with your form",
    keep = function() return C and C.FormKeyOn and C.FormKeyOn() and FF.rows or nil end,
    run = function(k)
        local targets = k and k.rows and k.cond and FF.Targets() or {}
        if #targets > 0 then FF.Write(targets, k.rows, k.cond) end
        return true
    end })
FF._Header = function() return header end   -- (tests)

-- After every other button's pull handler (this file loads after them): they set what the form you pulled in
-- holds, and this reads it.
ns:On("PLAYER_REGEN_DISABLED", function()
    local ok, err = pcall(FF.Arm)
    if not ok then ns:Log("buttons", "form follow: " .. tostring(err)) end
end)

-------------------------------------------------------------------------------
-- (26.52.115) The icons follow too
-------------------------------------------------------------------------------
-- The handler changed what the buttons cast and nothing told their icons: after a change of form in a fight the small
-- icons (and buttons 3 and 4's big one) kept the pictures of the form you pulled in. And after the fight Flow still
-- took the buttons for what it had written at the pull, so what the handler had put there could stay. Now each Fight
-- button's icons are read from the button: at the change, and five times a second while you fight.
-- What button b casts now ({ key = step, shift = step, ... }), or nil.
function FF.Casts(b)
    if b < ns.buttons.FIRST_EXTRA then return ns.careKeys.Casts() end
    return ns.extraButtons.Casts(b)
end
FF.followed = 0
function FF.Follow()
    local J = ns.buttons
    if not (InCombatLockdown() and J and J.Count) then return 0 end
    local n = 0
    for b = 2, J.Count() do
        if J.Has(b, "fight") or FF.KeyOnly(b) then
            local moved
            if b < J.FIRST_EXTRA then moved = ns.careKeys.Follow() else moved = ns.extraButtons.Follow(b) end
            if moved then n = n + 1 end
        end
    end
    FF.followed = FF.followed + n
    return n
end
function FF.Forget()
    ns.extraButtons.Forget()
    ns.careKeys.Forget()
    ns.buffButton.Forget()
end
FF.TICK = 0.2
local watcher = CreateFrame("Frame")
local lookNow = ns.perf.SetOnUpdate(watcher, function()
    if InCombatLockdown() then
        local ok, err = pcall(FF.Follow)
        if not ok and err ~= FF.lastError then FF.lastError = err; ns:Log("buttons", "form follow, icons: " .. tostring(err)) end
    end
end, ns.calm.Gap(FF.TICK))
-- (The game's handler runs a moment after the event: looked at on the next frame.)
ns:On("UPDATE_SHAPESHIFT_FORM", function() lookNow() end)
ns:On("PLAYER_REGEN_ENABLED", function()
    FF.Forget()
    -- (Buttons 3 and 4, and button 2's key, look again at the next frame: X.Poke. 26.53.85: button 2's presses in a
    -- frame after this one too; it was 8 ms on top of all else a fight's end brings.)
    ns.perf.Soon("after a fight: button 2's presses", function() pcall(ns.careKeys.Apply) end)
end)

-- The diagnostics: whether it was armed at the last pull, and what each press holds now. Tells "it didn't follow"
-- apart: not armed (no forms, not a Fight button, the tick off), or armed and the handler didn't run.
function FF.Lines()
    local l = FF.last
    local out = {}
    if not l then
        out[1] = "form follow (buttons 2 to 4): not armed yet (no pull since login, or no forms)"
    elseif l.off then
        out[1] = "form follow (buttons 2 to 4): off (\"Change the key with your form in a fight\" unticked)"
    elseif l.none then
        out[1] = "form follow (buttons 2 to 4): no Fight button past button 1"
    else
        out[1] = string.format("form follow (buttons 2 to 4): at the last pull %d presses watched, %d spells for other forms, pulled in form %d (%s)",
            l.targets or 0, l.handed or 0, l.form or 0, tostring(l.cond))
    end
    if header and header.GetAttribute then
        local okS, st = pcall(header.GetAttribute, header, "state-flowfollow")
        out[#out + 1] = "  the handler's state now: " .. tostring(okS and st or "?")
    end
    out[#out + 1] = string.format("  icons changed to follow it this session: %d%s", FF.followed, FF.lastError and ("; last error: " .. tostring(FF.lastError)) or "")
    return out
end
