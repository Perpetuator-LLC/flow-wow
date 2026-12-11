-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPins.lua
-- (0.35.879) Give any press a spell of your own: Flow Buttons shows what every button's key and presses
-- cast, and a click on one lets you choose.
--
-- "Edit buttons shows all the options, but I can't assign what each button holds. Add a column to the
-- key-binding table for what each button and press does, so I see the whole layout in one place and can
-- change any slot." Each press is Flow's choice (its jobs, your class's presses on button 1, each spell
-- on the press it had: ButtonPlan.lua) unless you give it a spell: then that press casts it, in a fight
-- and out of one, and no other press does. Button 1's key stays Flow's own pick (your rotation, your
-- route), as always.
--
-- A spell you can't cast in the form you're in (Claw as yourself) gives way to Flow's choice there and
-- comes back with the form; one you've forgotten or an item you've run out of, the same. A heal you give
-- a press goes on that button's heal target (a friendly target, else you; hover: whoever your mouse is
-- over). Kept per character (spells are). /flow buttons pins lists them; the diagnostics too.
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

local function store()
    if not ns.db then return {} end
    if type(ns.db.buttonPins) ~= "table" then ns.db.buttonPins = {} end
    return ns.db.buttonPins
end
-- Pure: can this press be given a spell? (Button 1's key is Flow's own pick.)
function P.Pinnable(b, slot) return not (b == 1 and slot == "key") end
-- The pin on button b's press, or nil: { spell = name } or { item = "item:123" }.
function P.Of(b, slot)
    local row = store()[b]
    local p = type(row) == "table" and row[slot] or nil
    return type(p) == "table" and (p.spell or p.item) and p or nil
end
-- Gives the press a spell or item (nil: Flow's choice again). Out of a fight only: what the buttons cast
-- can't change in one. -> true when it changed
function P.Set(b, slot, pin)
    if InCombatLockdown() or not P.Pinnable(b, slot) then return false end
    local s = store()
    s[b] = type(s[b]) == "table" and s[b] or {}
    if pin then
        -- (Never on two presses: the same spell given to another press leaves that one.)
        local id = BP.Id(pin)
        for ob, row in pairs(s) do
            for os, p in pairs(type(row) == "table" and row or {}) do
                if BP.Id(p) == id and not (ob == b and os == slot) then row[os] = nil end
            end
        end
        s[b][slot] = pin.spell and { spell = pin.spell } or { item = pin.item }
    else
        s[b][slot] = nil
    end
    if not next(s[b]) then s[b] = nil end
    BP.Invalidate()
    ns:Log("buttons", string.format("button %d's %s: %s", b, P.NAMES[slot] or slot, pin and tostring(pin.spell or pin.item) or "Flow's choice"))
    return true
end
-- Every press back to Flow's choice.
function P.Clear()
    if InCombatLockdown() or not ns.db then return false end
    ns.db.buttonPins = {}
    BP.Invalidate()
    return true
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
-- Pure: the step a pinned spell casts. cand: the plan's own candidate for it (kept: its kind and unit);
-- def: your class's (heals); harmful: the game's word (nil: unknown). -> step
function P.StepFor(pin, cand, def, harmful)
    if cand and cand.step then return cand.step end
    if pin.item then return { item = pin.item, kind = "item", unit = "player", reason = "You gave this press it (Flow Buttons)" } end
    local spell = pin.spell
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            if (type(v) == "table" and (v.spell or v[1]) or v) == spell then
                return { spell = spell, kind = "heal", unit = "auto", reason = "You gave this press it (Flow Buttons)" }
            end
        end
    end
    if harmful == true then return { spell = spell, kind = "damage", unit = "target", reason = "You gave this press it (Flow Buttons)" } end
    return { spell = spell, kind = "other", unit = BP.OtherUnit(spell, def), reason = "You gave this press it (Flow Buttons)" }
end

-- For the plan (ButtonPlan.lua BP.Plan): every pin that can be cast now, as the step it casts.
-- cands: the plan's candidates. -> { [b] = { [slot] = step } } or nil
function BP.PinsNow(cands)
    local s = ns.db and ns.db.buttonPins
    if type(s) ~= "table" or not next(s) then return nil end
    local J = ns.buttons
    local count = J and J.Count() or 1
    local def = E.Definition and E:Definition()
    local byId = {}
    for _, c in ipairs(cands or {}) do
        local id = BP.Id(c.step)
        if id and not byId[id] then byId[id] = c end
    end
    local A, FS = ns.api, ns.formSpells
    local okF, form = pcall(function() return A.Form and A.Form() end)
    form = okF and form or nil
    local okA, abil = pcall(function() return FS and FS.FormAbilities and FS.FormAbilities() end)
    abil = okA and type(abil) == "table" and abil or {}
    local function known(spell) return E.Knows and E:Knows(spell) or false end
    local function have(item)
        local id = tonumber(tostring(item):match("(%d+)"))
        local ok, n = pcall(function() return id and A.Count and A.Count(id) end)
        return ok and tonumber(n) or 0
    end
    local out = {}
    for b, row in pairs(s) do
        if type(b) == "number" and b <= count and type(row) == "table" then
            for slot, pin in pairs(row) do
                if P.Pinnable(b, slot) and P.Usable(pin, known, pin.spell and abil[pin.spell], form, have) then
                    local harmful = pin.spell and A.Harmful and A.Harmful(pin.spell) or nil
                    out[b] = out[b] or {}
                    out[b][slot] = P.StepFor(pin, byId[BP.Id(pin)], def, harmful)
                end
            end
        end
    end
    return next(out) and out or nil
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
-- The menu for button b's press: Flow's choice, yours, then every spell by section (each its own pop-out).
-- now: what it casts now (the plan's step), or nil.
function P.MenuItems(b, slot, now)
    local J = ns.buttons
    local title = string.format("%s, %s", J and J.Title and J.Title(b) or ("Button " .. b), P.NAMES[slot] or slot)
    local pin = P.Of(b, slot)
    local fight = InCombatLockdown()
    local items = { { title = true, text = title } }
    if not P.Pinnable(b, slot) then
        items[#items + 1] = { text = "Flow's own pick: " .. P.Name(now), disabled = true,
            tip = "Button 1's key is the Flow key: your rotation, your route, resting after a kill. Its presses can be yours." }
        return items
    end
    items[#items + 1] = { text = "Flow's choice" .. ((not pin and now) and (": " .. P.Name(now)) or ""), radio = true, checked = pin == nil, disabled = fight,
        tip = "What the button's jobs give it: your class's press for your form on button 1, else the next of its jobs, each spell keeping its press.",
        func = function() P.Set(b, slot, nil); P.Changed() end }
    if pin then
        items[#items + 1] = { text = "Yours: " .. P.Name(pin), radio = true, checked = true, disabled = fight,
            tip = "You gave this press it. It casts it in a fight and out of one (in a form that can't cast it, Flow's choice stands in)." }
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
                    func = function() P.Set(b, slot, c); P.Changed() end }
            end
        end
    end
    items[#items + 1] = { title = true, text = "Every press" }
    items[#items + 1] = { text = "Every press back to Flow's choice", disabled = fight,
        tip = "Forget every spell you gave a press (on every button).", func = function() P.Clear(); P.Changed() end }
    return items
end
-- After a change: Flow Buttons and the buttons themselves show it.
function P.Changed()
    if ns.buttonsView and ns.buttonsView.Fill then pcall(ns.buttonsView.Fill, ns.buttonsView) end
    if ns.extraButtons and ns.extraButtons.Refresh then pcall(ns.extraButtons.Refresh) end
    if ns.rotation and ns.rotation.Poke then pcall(ns.rotation.Poke) end
end

-- /flow buttons pins and the diagnostics.
function P.Lines()
    local s = ns.db and ns.db.buttonPins or {}
    local parts = {}
    for b = 1, 4 do
        for _, slot in ipairs(P.SLOTS) do
            local p = type(s[b]) == "table" and s[b][slot]
            if type(p) == "table" then parts[#parts + 1] = string.format("button %d %s: %s", b, P.NAMES[slot], P.Name(p)) end
        end
    end
    return { "presses you gave a spell (Flow Buttons): " .. (#parts > 0 and table.concat(parts, "; ") or "none, every press is Flow's choice") }
end
