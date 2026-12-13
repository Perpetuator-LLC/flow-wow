-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPins.lua
-- (0.35.879) Give any press a spell of your own: Flow Buttons shows what every button's key and presses
-- cast, and a click on one lets you choose.
--
-- "Edit buttons shows all the options, but I can't assign what each button holds. Add a column to the
-- key-binding table for what each button and press does, so I see the whole layout in one place and can
-- change any slot." Each press is Flow's choice (its jobs, your class's presses on button 1, each spell
-- on the press it had: ButtonPlan.lua) unless you give it a spell: then that press casts it, and no
-- other press does. Button 1's key stays Flow's own pick (your rotation, your route), as always.
--
-- (0.35.910) A spell per form and per situation. "I can't pick a spell per form or per situation ...
-- some of them are just dependent on my form for a druid: cat form, bear form, aquatic form, travel
-- form. When I click on a button to assign it, it should show all of the different conditions, and
-- then I can pick the spell for that condition." A press keeps a pin per condition: a form (the game's
-- own name, from the shapeshift bar: druid forms, warrior stances, rogue Stealth, Ghost Wolf,
-- Shadowform; or "No form"), a situation (in a fight, out of one: what the plan tells apart), or both.
-- The most specific one that can be cast wins: form and situation, then the form, then the situation,
-- then "Always" (every pin made before 0.35.910 is kept there).
--
-- A spell you can't cast in the form you're in (Claw as yourself) gives way to the next condition's,
-- then Flow's choice, and comes back with the form; one you've forgotten or an item you've run out of,
-- the same. A spell that takes you out of the form is yours to choose: it's allowed. A heal you give a
-- press goes on that button's heal target (a friendly target, else you; hover: whoever your mouse is
-- over). Kept per character (spells are). /flow buttons pins lists them; the diagnostics too.
--
-- When it applies: out of a fight as your form changes, and at the pull for the form you pull in. A
-- change of form in a fight swaps button 1's presses (the game's form handler, Cast.lua C.SetFormKeys:
-- spells only, not items); buttons 2 to 4 keep what they had at the pull until the fight ends (the
-- game lets nothing else change a button in a fight).
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local BP = ns.buttonPlan
if not (E and BP) then return end
local P = {}
ns.buttonPins = P

ns:PerCharacter("buttonPins")
P.SLOTS = { "key", "shift", "ctrl", "alt", "more" }
P.NAMES = { key = "Key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }

-------------------------------------------------------------------------------
-- Conditions (0.35.910)
-- A condition's key is "<form>|<situation>", either one "*" for any: "Cat Form|fight", "Cat Form|*",
-- "*|calm", "*|*". The form is the game's name for it, or "none"; the situation "fight" or "calm".
-------------------------------------------------------------------------------
P.ALWAYS = "*|*"
P.SITUATIONS = { "fight", "calm" }
P.SIT_WORDS = { fight = "in a fight", calm = "out of a fight" }
-- Pure: a condition's key. form: a form's name or "none" (nil: any); sit: "fight" or "calm" (nil: any).
function P.Key(form, sit) return tostring(form or "*") .. "|" .. tostring(sit or "*") end
-- Pure: a key's form and situation (nil: any).
function P.Split(key)
    local f, s = tostring(key or P.ALWAYS):match("^(.*)|([^|]*)$")
    if f == nil then return nil, nil end
    return (f ~= "*" and f or nil), (s ~= "*" and s or nil)
end
-- Pure: what a condition is called: "Always", "In a fight", "Cat Form", "No form, out of a fight".
function P.CondName(key)
    local f, s = P.Split(key)
    local fw = f == "none" and "No form" or f
    local sw = s and P.SIT_WORDS[s] or s
    if fw and sw then return fw .. ", " .. sw end
    if fw then return fw end
    if sw then return (sw:gsub("^%l", string.upper)) end
    return "Always"
end
-- Pure: the conditions that hold in a form (its name; nil: none) and situation, most specific first.
function P.Order(form, sit)
    form = form or "none"
    return { P.Key(form, sit), P.Key(form, nil), P.Key(nil, sit), P.ALWAYS }
end
function P.IsPin(p) return type(p) == "table" and (p.spell ~= nil or p.item ~= nil) end
-- Pure: the pin that wins. conds: { [key] = pin }; usable(pin) -> bool (nil: any pin will do).
-- -> pin, its key (nil: Flow's choice)
function P.Resolve(conds, form, sit, usable)
    if type(conds) ~= "table" then return nil end
    for _, key in ipairs(P.Order(form, sit)) do
        local pin = conds[key]
        if P.IsPin(pin) and (not usable or usable(pin)) then return pin, key end
    end
    return nil
end
-- Pure: pins from before 0.35.910 ({ [b] = { [slot] = pin } }) become "Always" pins, in place.
-- -> how many were moved
function P.Migrate(s)
    local n = 0
    for _, row in pairs(type(s) == "table" and s or {}) do
        if type(row) == "table" then
            for slot, v in pairs(row) do
                if P.IsPin(v) then
                    row[slot] = { [P.ALWAYS] = v }
                    n = n + 1
                elseif type(v) ~= "table" then
                    row[slot] = nil
                end
            end
        end
    end
    return n
end

local migrated
local function store()
    if not ns.db then return {} end
    if type(ns.db.buttonPins) ~= "table" then ns.db.buttonPins = {} end
    local s = ns.db.buttonPins
    if s ~= migrated then
        local n = P.Migrate(s)
        if n > 0 then ns:Log("buttons", string.format("pins: %d from before 0.35.910 kept as 'Always'", n)) end
        migrated = s
    end
    return s
end
P.Store = store
-- Pure: can this press be given a spell? (Button 1's key is Flow's own pick.)
function P.Pinnable(b, slot) return not (b == 1 and slot == "key") end
-- Every condition's pin on button b's press: { [cond] = pin }, or nil.
function P.Conds(b, slot)
    local row = store()[b]
    local c = type(row) == "table" and row[slot] or nil
    return type(c) == "table" and next(c) and c or nil
end
-- The pin on button b's press for one condition (nil: Always), or nil: { spell = name } or { item = "item:123" }.
function P.Of(b, slot, cond)
    local c = P.Conds(b, slot)
    local p = c and c[cond or P.ALWAYS]
    return P.IsPin(p) and p or nil
end
-- Gives the press a spell or item for a condition (nil: Always; pin nil: Flow's choice again). Out of a
-- fight only: what the buttons cast can't change in one. -> true when it changed
function P.Set(b, slot, pin, cond)
    if InCombatLockdown() or not P.Pinnable(b, slot) then return false end
    cond = cond or P.ALWAYS
    local s = store()
    s[b] = type(s[b]) == "table" and s[b] or {}
    s[b][slot] = type(s[b][slot]) == "table" and s[b][slot] or {}
    if pin then
        -- (Never on two presses for one condition: the same spell given to another press for it leaves
        -- that one. Another condition may have it on another press: that's another layout.)
        local id = BP.Id(pin)
        for ob, row in pairs(s) do
            for os, conds in pairs(type(row) == "table" and row or {}) do
                local p = type(conds) == "table" and conds[cond]
                if p and BP.Id(p) == id and not (ob == b and os == slot) then conds[cond] = nil end
            end
        end
        s[b][slot][cond] = pin.spell and { spell = pin.spell } or { item = pin.item }
    else
        s[b][slot][cond] = nil
    end
    -- (Empty ones go: a press with nothing of yours is Flow's.)
    for ob, row in pairs(s) do
        if type(row) == "table" then
            for os, conds in pairs(row) do
                if type(conds) ~= "table" or not next(conds) then row[os] = nil end
            end
            if not next(row) then s[ob] = nil end
        end
    end
    BP.Invalidate()
    ns:Log("buttons", string.format("button %d's %s (%s): %s", b, P.NAMES[slot] or slot, P.CondName(cond),
        pin and tostring(pin.spell or pin.item) or "Flow's choice"))
    return true
end
-- This press back to Flow's choice in every condition.
function P.ClearPress(b, slot)
    if InCombatLockdown() then return false end
    local s = store()
    local row = s[b]
    if type(row) ~= "table" or row[slot] == nil then return false end
    row[slot] = nil
    if not next(row) then s[b] = nil end
    BP.Invalidate()
    return true
end
-- Every press back to Flow's choice.
function P.Clear()
    if InCombatLockdown() or not ns.db then return false end
    ns.db.buttonPins = {}
    BP.Invalidate()
    return true
end
-- Has button b a pin that names a form? (The form handler is set up for one: Cast.lua C.SetFormKeys.)
function P.HasFormPins(b)
    local row = store()[b]
    for _, conds in pairs(type(row) == "table" and row or {}) do
        for key in pairs(type(conds) == "table" and conds or {}) do
            if P.Split(key) then return true end
        end
    end
    return false
end

-- Pure: can a pinned spell be cast now? known(spell); abilityForm: the form whose own ability it is (nil:
-- anyone's); form: the one you're in (nil: none). An item: count(item) > 0.
function P.Usable(pin, known, abilityForm, form, count)
    if type(pin) ~= "table" then return false end
    if pin.item then return count ~= nil and (count(pin.item) or 0) > 0 end
    if not (pin.spell and known(pin.spell)) then return false end
    if abilityForm and abilityForm ~= form then return false end
    return true
end
-- The form you're in now (its name), or nil.
function P.FormNow()
    local A = ns.api
    local ok, form = pcall(function() return A and A.Form and A.Form() end)
    return ok and form or nil
end
-- usable(pin, form): can the pin be cast in that form (nil: none)? Reads what you know and carry now.
function P.UsableNow()
    local A, FS = ns.api, ns.formSpells
    local okA, abil = pcall(function() return FS and FS.FormAbilities and FS.FormAbilities() end)
    abil = okA and type(abil) == "table" and abil or {}
    local function known(spell) return E.Knows and E:Knows(spell) or false end
    local function have(item)
        local id = tonumber(tostring(item):match("(%d+)"))
        local ok, n = pcall(function() return id and A.Count and A.Count(id) end)
        return ok and tonumber(n) or 0
    end
    return function(pin, form) return P.Usable(pin, known, pin.spell and abil[pin.spell], form, have) end
end
-- Pure: the step a pinned spell casts. cand: the plan's own candidate for it (kept: its kind and unit);
-- def: your class's (heals); harmful: the game's word (nil: unknown). -> step
function P.StepFor(pin, cand, def, harmful)
    if cand and cand.step then return cand.step end
    -- (0.35.935: pinned: a press to have, never by itself a reason for its button to show: ExtraButton.lua X.DueWhy.)
    if pin.item then return { item = pin.item, kind = "item", unit = "player", pinned = true, reason = "You gave this press it (Flow Buttons)" } end
    local spell = pin.spell
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            if (type(v) == "table" and (v.spell or v[1]) or v) == spell then
                return { spell = spell, kind = "heal", unit = "auto", pinned = true, reason = "You gave this press it (Flow Buttons)" }
            end
        end
    end
    if harmful == true then return { spell = spell, kind = "damage", unit = "target", pinned = true, reason = "You gave this press it (Flow Buttons)" } end
    return { spell = spell, kind = "other", unit = BP.OtherUnit(spell, def), pinned = true, reason = "You gave this press it (Flow Buttons)" }
end

-- For the plan (ButtonPlan.lua BP.Plan): every pin that holds now (your form, in a fight or not) and can
-- be cast, as the step it casts. cands: the plan's candidates. -> { [b] = { [slot] = step } } or nil
function BP.PinsNow(cands, fight)
    if not (ns.db and type(ns.db.buttonPins) == "table" and next(ns.db.buttonPins)) then return nil end
    local s = store()
    local J = ns.buttons
    local count = J and J.Count() or 1
    local def = E.Definition and E:Definition()
    local byId = {}
    for _, c in ipairs(cands or {}) do
        local id = BP.Id(c.step)
        if id and not byId[id] then byId[id] = c end
    end
    local A = ns.api
    local form = P.FormNow()
    local sit = fight and "fight" or "calm"
    local can = P.UsableNow()
    local function usable(pin) return can(pin, form) end
    local out = {}
    for b, row in pairs(s) do
        if type(b) == "number" and b <= count and type(row) == "table" then
            for slot, conds in pairs(row) do
                local pin = P.Pinnable(b, slot) and P.Resolve(conds, form, sit, usable) or nil
                if pin then
                    local harmful = pin.spell and A.Harmful and A.Harmful(pin.spell) or nil
                    out[b] = out[b] or {}
                    out[b][slot] = P.StepFor(pin, byId[BP.Id(pin)], def, harmful)
                end
            end
        end
    end
    return next(out) and out or nil
end

-- Pure: your pins on button 1's presses, put in the form handler's states (Cast.lua C.FormPlan's plan),
-- for a change of form in a fight. forms: { name, index } each; row: button 1's { [slot] = { [cond] = pin } };
-- slots: the presses the handler may set; usable(pin, form); maxState: the last form number it's given;
-- stealthState: the state for stealthed in plan.stealthForm (nil: none). Spells only (the handler casts a
-- spell; an item of yours stays as it was at the pull). A spell of yours leaves any other press of that
-- state that the class's list gave it. -> how many presses it set
function P.Overlay(plan, forms, row, slots, usable, maxState, stealthState)
    if type(plan) ~= "table" or type(row) ~= "table" then return 0 end
    local states = { { i = 0 } }
    for _, f in ipairs(forms or {}) do
        if f.index and f.index <= (maxState or 8) then
            states[#states + 1] = { i = f.index, form = f.name }
            if stealthState and plan.stealthForm == f.index then states[#states + 1] = { i = stealthState, form = f.name } end
        end
    end
    local n = 0
    for _, st in ipairs(states) do
        local mine = {}
        for _, slot in ipairs(slots or {}) do
            local pin = P.Resolve(row[slot], st.form, "fight", function(p) return usable == nil or usable(p, st.form) end)
            if pin and pin.spell then
                local e = plan[st.i] or {}
                plan[st.i] = e
                for _, o in ipairs(slots) do
                    if o ~= slot and not mine[o] and e[o] == pin.spell then e[o] = nil end
                end
                e[slot], mine[slot] = pin.spell, true
                n = n + 1
            elseif pin and pin.item and plan[st.i] then
                plan[st.i][slot], mine[slot] = nil, true   -- (your item stays: the class's spell doesn't go over it)
            end
        end
    end
    return n
end
-- The unit a pinned spell of button 1 is cast on by the form handler: "auto" for a heal (the game's
-- choice: a friendly target, else you), else nil (the handler's own: your target).
function P.OverlayUnit(spell)
    local def = E.Definition and E:Definition()
    local step = P.StepFor({ spell = spell }, nil, def, nil)
    if step.kind == "heal" then
        local J = ns.buttons
        return J and J.HealUnit and J.HealUnit(1) or "auto"
    end
    return nil
end

-------------------------------------------------------------------------------
-- The choices for one press (Flow Buttons' cells)
-------------------------------------------------------------------------------
-- Pure: the section a spell goes in. heals: { [spell] = true } (your class's heals); cures: likewise;
-- role: ns.spellRoles'; harmful: the game's word.
function P.SectionOf(spell, heals, cures, role, harmful)
    if heals[spell] or role == "heal" then return "Heals" end
    if cures[spell] then return "Cures and buffs" end
    local kind = BP.OtherKind(role, harmful)
    if kind == "attack" or kind == "utility" then return "Your fight" end
    return "Cures and buffs"
end
P.SECTIONS = { "Your fight", "Heals", "Cures and buffs", "Items" }
-- Every spell you know that a press could cast, by section, each sorted: { [section] = { spell, ... } }.
function P.Choices(cands)
    local def = E.Definition and E:Definition()
    local heals, cures = {}, {}
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do heals[type(v) == "table" and (v.spell or v[1]) or v] = true end
    end
    for _, d in ipairs(type(def) == "table" and type(def.dispels) == "table" and def.dispels or {}) do if type(d) == "table" and d.spell then cures[d.spell] = true end end
    local out = {}
    for _, name in ipairs(P.SECTIONS) do out[name] = {} end
    for spell in pairs(E.KnownSpells and E:KnownSpells() or {}) do
        if type(spell) == "string" and not BP.NOT_PRESSED[spell] then
            local role = ns.spellRoles and ns.spellRoles.Of and ns.spellRoles.Of(spell) or nil
            local harmful = ns.api.Harmful and ns.api.Harmful(spell) or nil
            local list = out[P.SectionOf(spell, heals, cures, role, harmful)]
            list[#list + 1] = { spell = spell }
        end
    end
    -- Items: what the plan has now (your potion, food, a bandage, a buff item).
    local seen = {}
    for _, c in ipairs(cands or {}) do
        local it = c.step and c.step.item
        local id = it and tonumber(tostring(it):match("(%d+)"))
        if id and not seen[id] then
            seen[id] = true
            local name = ns.api.ItemInfo and select(1, ns.api.ItemInfo(id)) or nil
            out.Items[#out.Items + 1] = { item = "item:" .. id, name = type(name) == "string" and name or ("item " .. id) }
        end
    end
    for _, name in ipairs(P.SECTIONS) do
        table.sort(out[name], function(a, b) return tostring(a.spell or a.name) < tostring(b.spell or b.name) end)
    end
    return out
end
-- What a step is called.
function P.Name(s)
    if type(s) ~= "table" then return "nothing" end
    if s.spell then return s.spell end
    local id = s.item and tonumber(tostring(s.item):match("(%d+)"))
    local name = id and ns.api.ItemInfo and select(1, ns.api.ItemInfo(id)) or nil
    return type(name) == "string" and name or (s.name or ("item " .. tostring(id)))
end
local function pressTitle(b, slot)
    local J = ns.buttons
    return string.format("%s, %s", J and J.Title and J.Title(b) or ("Button " .. b), P.NAMES[slot] or slot)
end
-- The spells for button b's press in one condition (nil: Always): Flow's choice, yours, then every spell
-- by section (each its own pop-out). now: what it casts now (the plan's step), or nil.
function P.MenuItems(b, slot, now, cond)
    cond = cond or P.ALWAYS
    local title = pressTitle(b, slot)
    local items = { { title = true, text = cond == P.ALWAYS and title or (title .. ": " .. P.CondName(cond)) } }
    if not P.Pinnable(b, slot) then
        items[#items + 1] = { text = "Flow's own pick: " .. P.Name(now), disabled = true,
            tip = "Button 1's key is the Flow key: your rotation, your route, resting after a kill. Its presses can be yours." }
        return items
    end
    local pin = P.Of(b, slot, cond)
    local fight = InCombatLockdown()
    items[#items + 1] = { text = "Flow's choice" .. ((not pin and now and cond == P.ALWAYS) and (": " .. P.Name(now)) or ""), radio = true, checked = pin == nil, disabled = fight,
        tip = cond == P.ALWAYS and "What the button's jobs give it: your class's press for your form on button 1, else the next of its jobs, each spell keeping its press."
            or ("Nothing of yours for " .. P.CondName(cond) .. ": a spell you gave a wider condition (Always, the form, or the situation), else Flow's choice."),
        func = function() P.Set(b, slot, nil, cond); P.Changed() end }
    if pin then
        items[#items + 1] = { text = "Yours: " .. P.Name(pin), radio = true, checked = true, disabled = fight,
            tip = "You gave this press it for " .. P.CondName(cond) .. ". Where it can't be cast (another form's ability), the next condition's spell or Flow's choice stands in." }
    end
    local okC, cands = pcall(BP.Candidates, false)
    local choices = P.Choices(okC and cands or nil)
    for _, section in ipairs(P.SECTIONS) do
        local list = choices[section]
        if #list > 0 then
            items[#items + 1] = { title = true, text = section }
            for _, c in ipairs(list) do
                local id = BP.Id(c)
                items[#items + 1] = { text = c.spell or c.name, radio = true, checked = pin ~= nil and BP.Id(pin) == id, disabled = fight,
                    func = function() P.Set(b, slot, c, cond); P.Changed() end }
            end
        end
    end
    return items
end

-- (0.35.910) The forms a press can have a spell for: the game's shapeshift bar (every form, stance or
-- aura this character has there), then any form a pin names that isn't on it now (so it can be cleared).
-- A class with none: no forms. -> { name, ... } in the bar's order
function P.Forms(b, slot)
    local out, seen = {}, {}
    local A = ns.api
    local ok, list = pcall(function() return A and A.StanceSpells and A.StanceSpells() end)
    for _, s in ipairs(ok and type(list) == "table" and list or {}) do
        if s.name and not seen[s.name] then seen[s.name] = true; out[#out + 1] = s.name end
    end
    for key in pairs(b and P.Conds(b, slot) or {}) do
        local f = P.Split(key)
        if f and f ~= "none" and not seen[f] then seen[f] = true; out[#out + 1] = f end
    end
    return out
end
-- Pure: the conditions a press's menu lists, as { key, group }: Always and each situation; then, with
-- forms, No form and each form (any situation); then each form's own fight and out-of-a-fight.
-- group: nil for the first section, else the form's name (its own folded section).
function P.CondList(forms)
    local out = { { key = P.ALWAYS } }
    for _, s in ipairs(P.SITUATIONS) do out[#out + 1] = { key = P.Key(nil, s) } end
    if type(forms) ~= "table" or #forms == 0 then return out end
    local all = { "none" }
    for _, f in ipairs(forms) do all[#all + 1] = f end
    for _, f in ipairs(all) do out[#out + 1] = { key = P.Key(f, nil) } end
    for _, f in ipairs(all) do
        for _, s in ipairs(P.SITUATIONS) do out[#out + 1] = { key = P.Key(f, s), group = f } end
    end
    return out
end
-- The condition that holds now for button b's press, and its pin (out of a fight in Flow Buttons).
function P.Now(b, slot, fight)
    local conds = P.Conds(b, slot)
    if not conds then return nil end
    local form = P.FormNow()
    local can = P.UsableNow()
    local pin, key = P.Resolve(conds, form, fight and "fight" or "calm", function(p) return can(p, form) end)
    return pin, key
end
-- Pure-ish: the other conditions with a pin of their own (not the one in effect, nowKey). -> n
function P.Others(b, slot, nowKey)
    local n = 0
    for key, pin in pairs(P.Conds(b, slot) or {}) do
        if key ~= nowKey and P.IsPin(pin) then n = n + 1 end
    end
    return n
end
-- What a press casts now, for a menu built again (going back to it): Flow Buttons' own reading.
local function nowOf(b, slot, fallback)
    local V = ns.buttonsView
    local ok, s = pcall(function() return V and V.CellStep and V.CellStep(b, slot) end)
    return ok and s or fallback
end
-- (0.35.910) The menu for button b's press: every condition with what it casts there (yours, or Flow's
-- choice); a click opens the spells for it, a right-click gives it back to Flow. now: what it casts now.
function P.CondMenu(b, slot, now)
    if not P.Pinnable(b, slot) then return P.MenuItems(b, slot, now) end
    local fight = InCombatLockdown()
    local _, nowKey = P.Now(b, slot, fight)
    local items = { { title = true, text = pressTitle(b, slot) } }
    local function row(key)
        local pin = P.Of(b, slot, key)
        local text = P.CondName(key) .. ": " .. (pin and P.Name(pin) or "Flow's choice")
        if key == nowKey then text = text .. "  |cff999999(now)|r" end
        return { text = text, opens = true, disabled = fight, checked = pin ~= nil,
            tip = (pin and ("Yours for " .. P.CondName(key) .. ". Click: choose another spell. Right-click: Flow's choice again.")
                or ("Click: choose the spell this press casts " .. (key == P.ALWAYS and "whatever your form, in a fight or out" or ("for " .. P.CondName(key))) .. "."))
                .. (b > 1 and P.Split(key) and "\nIn a fight a change of form doesn't change buttons 2 to 4: they keep what they had at the pull." or ""),
            func = function()
                if ns.menu then ns.menu:Open(P.MenuItems(b, slot, now, key), { again = function() return P.MenuItems(b, slot, nowOf(b, slot, now), key) end }) end
            end,
            right = function()
                if P.Of(b, slot, key) and P.Set(b, slot, nil, key) then P.Changed() end
            end }
    end
    local lastGroup
    for _, c in ipairs(P.CondList(P.Forms(b, slot))) do
        if c.group and c.group ~= lastGroup then
            items[#items + 1] = { title = true, text = (c.group == "none" and "No form" or c.group) .. ", in a fight or out" }
            lastGroup = c.group
        end
        items[#items + 1] = row(c.key)
    end
    items[#items + 1] = { title = true, text = "Every press" }
    items[#items + 1] = { text = "This press back to Flow's choice", disabled = fight or P.Conds(b, slot) == nil,
        tip = "Forget every spell you gave this press, in every condition.", func = function() P.ClearPress(b, slot); P.Changed() end }
    items[#items + 1] = { text = "Every press back to Flow's choice", disabled = fight,
        tip = "Forget every spell you gave a press (every button, every condition).", func = function() P.Clear(); P.Changed() end }
    return items
end
-- After a change: Flow Buttons, the buttons themselves and the form handler show it.
function P.Changed()
    if ns.buttonsView and ns.buttonsView.Fill then pcall(ns.buttonsView.Fill, ns.buttonsView) end
    if ns.extraButtons and ns.extraButtons.Refresh then pcall(ns.extraButtons.Refresh) end
    if ns.rotation and ns.rotation.Poke then pcall(ns.rotation.Poke) end
    if not InCombatLockdown() and ns.cast and ns.cast.SetFormKeys then pcall(ns.cast.SetFormKeys) end
end

-- /flow buttons pins and the diagnostics: every press's pins, by condition ("Always" ones as before).
function P.Lines()
    local s = ns.db and store() or {}
    local parts = {}
    for b = 1, 4 do
        for _, slot in ipairs(P.SLOTS) do
            local conds = type(s[b]) == "table" and s[b][slot]
            if type(conds) == "table" then
                local keys = {}
                for key, p in pairs(conds) do if P.IsPin(p) then keys[#keys + 1] = key end end
                table.sort(keys, function(x, y)
                    if x == P.ALWAYS or y == P.ALWAYS then return x == P.ALWAYS and y ~= P.ALWAYS end
                    return x < y
                end)
                for _, key in ipairs(keys) do
                    local where = key == P.ALWAYS and "" or (" (" .. P.CondName(key) .. ")")
                    parts[#parts + 1] = string.format("button %d %s%s: %s", b, P.NAMES[slot], where, P.Name(conds[key]))
                end
            end
        end
    end
    return { "presses you gave a spell (Flow Buttons): " .. (#parts > 0 and table.concat(parts, "; ") or "none, every press is Flow's choice") }
end
