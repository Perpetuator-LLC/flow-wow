-------------------------------------------------------------------------------
-- Flow - Rotation/EmergencyHeals.lua
-- (26.52.117) Emergency heals: what saves you when a fight goes wrong, on the button with the Heal job.
--
-- "In bear form tanking ... Frenzied Regeneration should show up as one of my heals in that mode ... it's like that's
-- like a save me ... pots should be part of these ... bandages could be in there." (27 Dec 2026) Frenzied Regeneration
-- was one of the last fillers of a Fight button, the potion reached no button at all (CareKeys.lua K.Moved took it off
-- button 1's Alt and nothing put it elsewhere), and the Heal button's Ctrl + Shift stood empty in every fight.
--
-- In this order, on the first Heal button without Fight:
--   1. your form's own (Frenzied Regeneration): the button's KEY while you're in that form. The key, because it's the
--      press you find without looking, and what it holds otherwise (Rejuvenation) takes you out of the form you tank in.
--      The other heals keep their presses. Leaving the form gives the key back what it had, in a fight too
--      (FormFollow.lua: the game's own form handler).
--   2. your class's own (Lay on Hands): a press of its own, always the same (SteadyPress.lua).
--   3. a healthstone, then a healing potion, then a bandage you carry: each on a press that can do nothing in a fight,
--      Ctrl + Shift first: nothing lives there, or what does can't be cast then (Revive), or you lack its reagent
--      (Rebirth without a seed), or it only fills up. Out of a fight Revive has its press back.
-- A press you gave a spell in Flow Buttons is never taken. All of it is set at the pull and stays for that fight.
--
-- A class's or a form's emergency heal is a registration:
--   ns:Register("emergencyHeal", "<spell>", { order = n, forms = { "<form>", ... } })   (forms: only in these)
-------------------------------------------------------------------------------
local _, ns = ...
local A, BP = ns.api, ns.buttonPlan

local EH = {}
ns.emergencyHeals = EH

ns:Register("emergencyHeal", "Frenzied Regeneration", { order = 10, forms = { "Bear Form", "Dire Bear Form" } })
ns:Register("emergencyHeal", "Lay on Hands", { order = 20 })
ns:Register("emergencyHeal", "Last Stand", { order = 20 })
ns:Register("emergencyHeal", "Desperate Prayer", { order = 20 })

EH.NAME = "Emergency heals"
EH.ITEMS = { "healthstone", "potion", "bandage" }
EH.ITEM_WORDS = { healthstone = "your healthstone", potion = "your healing potion", bandage = "a bandage (stand still, and it stops when you're hit)" }
EH.SLOTS = { "key", "more", "alt", "ctrl", "shift" }   -- (the key only when no spell of yours lives there)

-- Pure: the emergency heals you know: form's own (form: the one you're in, nil: none), and your class's.
-- each: iterator of (spell, value). -> spell or nil, { spells }
function EH.Split(each, knows, form)
    local own, class = nil, {}
    local list = {}
    for spell, v in each do list[#list + 1] = { spell = spell, v = v } end
    table.sort(list, function(a, b)
        if (a.v.order or 50) ~= (b.v.order or 50) then return (a.v.order or 50) < (b.v.order or 50) end
        return a.spell < b.spell
    end)
    for _, e in ipairs(list) do
        if knows(e.spell) then
            if not e.v.forms then class[#class + 1] = e.spell
            else for _, f in ipairs(e.v.forms) do if f == form and not own then own = e.spell end end end
        end
    end
    return own, class
end
local function knows(spell) local E = ns.rotation; return E.Knows and E:Knows(spell) or false end
function EH.InForm(form) return (EH.Split(ns:Each("emergencyHeal"), knows, form)) end
function EH.ClassSpells() return (select(2, EH.Split(ns:Each("emergencyHeal"), knows, nil))) end
-- Is this spell only for a form? And do you know one that is?
function EH.FormOnly(spell)
    local v = ns:Get("emergencyHeal", spell)
    return v ~= nil and v.forms ~= nil
end
function EH.HasForms()
    for spell, v in ns:Each("emergencyHeal") do if v.forms and knows(spell) then return true end end
    return false
end
-- The button they're on: the first that heals and doesn't fight. nil: none (a button that does both keeps them among
-- its fight's spells, and the potion on Alt or Ctrl + Shift, as before).
function EH.Button()
    local J = ns.buttons
    for b = 2, J and J.Count and J.Count() or 0 do
        if J.KindsOf(b).emergency and not J.Has(b, "fight") then return b end
    end
    return nil
end
-- The spells that aren't dealt with the fight's any more: { [spell] = true }, or nil.
function EH.Taken()
    if not EH.Button() then return nil end
    local out = {}
    for spell in ns:Each("emergencyHeal") do out[spell] = true end
    return out
end
-- Do you lack what a spell uses up? (SpellReagents.lua reads it from the spell; not read, or no such item: no.)
function EH.Lacks(spell)
    local SR = ns.spellReagents
    if not (SR and SR.Ready and SR.Ready()) then return false end
    for _, r in ipairs(SR.read[spell] and SR.read[spell].items or {}) do
        local id = SR.IdOf(r.name)
        if id and (A.Count(id) or 0) < (r.count or 1) then return true end
    end
    return false
end
-- The ones you carry, in order: { { item = "item:929", what = "potion" }, ... }
function EH.Carried()
    local BI = ns.buffItems
    if not (BI and BI.Carry) or (ns.db and ns.db.rotation and ns.db.rotation.emergencyItems == false) then return {} end
    local out = {}
    for _, what in ipairs(EH.ITEMS) do
        local it = BI.Carry(what)
        if it then out[#out + 1] = { item = "item:" .. it.id, what = what } end
    end
    return out
end
function EH.ItemStep(it)
    return { item = it.item, kind = "emergency", unit = "player", standby = true, reason = "Emergency heal: " .. (EH.ITEM_WORDS[it.what] or it.what) .. "." }
end
function EH.SpellStep(spell, form)
    return { spell = spell, kind = "emergency", unit = "player", standby = true,
        reason = form and ("Emergency heal: you stay in " .. form .. " as you cast it. Out of it, this key has its other heal back.") or "Emergency heal: your own, for when a fight goes wrong." }
end

-- Pure: gives each its press. Changes nothing it's given.
-- o: { homes = the steady homes ({ [id] = { b, slot, kind } }), cands, buttons (BP.Buttons'), fight,
--      noFight(spell), lacks(spell) } ; a candidate has formHeal = true (your form's own) or spare = true (an item).
-- -> homes, cands, { b, keyStep = what the key holds out of the form, at = { [slot] = id } }
function EH.Place(o)
    local homes, cands, at = {}, {}, {}
    for id, h in pairs(o.homes or {}) do homes[id] = h end
    local btn
    for _, b in ipairs(o.buttons or {}) do
        if not btn and b.kinds and b.kinds.emergency and not b.fights and not b.keyHeld then btn = b end
    end
    if not btn then
        -- (No button of its own: the first item only, as it was.)
        local had = false
        for _, c in ipairs(o.cands or {}) do
            if not c.formHeal and not (c.spare and had) then cands[#cands + 1] = c end
            had = had or c.spare == true
        end
        return homes, cands, { at = at }
    end
    local owner, here = {}, {}
    for id, h in pairs(homes) do if h.b == btn.b then owner[h.slot] = id end end
    for _, c in ipairs(o.cands or {}) do here[BP.Id(c.step) or ""] = c end
    local pinned = btn.pinned or {}
    local gone = {}   -- (ids that give way for now)
    local function put(id, slot)
        homes[id] = { b = btn.b, slot = slot, kind = "emergency", steady = true, spare = true }
        at[slot] = id
    end
    local keyStep = owner.key and here[owner.key] and here[owner.key].step or nil
    for _, c in ipairs(o.cands or {}) do
        if c.formHeal and not pinned.key and not at.key then
            if owner.key then gone[owner.key] = true; homes[owner.key] = nil end
            put(BP.Id(c.step), "key")
        end
    end
    -- What lives on a press: nothing for a fight ("free"), a filler, or a spell of yours (nil).
    local function room(slot)
        if pinned[slot] or at[slot] then return nil end
        local id = owner[slot]
        if not id then return "free" end
        local spell = id:match("^spell:(.+)$")
        if spell and (o.noFight(spell) or o.lacks(spell)) then return "free" end
        return homes[id].kind == "filler" and "filler" or nil
    end
    for _, c in ipairs(o.cands or {}) do
        if c.spare then
            local slot
            for _, want in ipairs({ "free", "filler" }) do
                for _, s in ipairs(EH.SLOTS) do if not slot and room(s) == want then slot = s end end
            end
            local id, was = BP.Id(c.step), slot and owner[slot]
            local wasSpell = was and was:match("^spell:(.+)$")
            if not slot then gone[id] = "item"
            elseif not o.fight and was and here[was] and not o.lacks(wasSpell or "") and homes[was].kind ~= "filler" then
                at[slot] = id; gone[id] = "item"   -- (out of a fight Revive has it; the place is still this one's)
            else
                -- (A filler that gives way may fill another press; a spell that can't be cast has none to go to.)
                if was then
                    if homes[was].kind ~= "filler" then gone[was] = true end
                    homes[was] = nil
                end
                put(id, slot)
            end
        end
    end
    for _, c in ipairs(o.cands or {}) do
        local g = gone[BP.Id(c.step) or ""]
        -- (A bandage to rest with after a fight is a candidate of its own: only the emergency one goes.)
        if not g or (g == "item" and not c.spare) then cands[#cands + 1] = c end
    end
    return homes, cands, { b = btn.b, keyStep = keyStep, at = at }
end
EH.now = {}
-- The plan's: (BP.Plan) the homes and candidates with them in place.
function EH.Apply(homes, cands, buttons, fight)
    local NF = ns.noFight
    local h, c, now = EH.Place({ homes = homes, cands = cands, buttons = buttons, fight = fight,
        noFight = function(s) return NF ~= nil and NF.No(s) or false end, lacks = EH.Lacks })
    EH.now = now
    return h, c
end
-- What was placed, as text (BP.LayoutKey: pulls are compared only while it's the same).
function EH.Sig()
    local out = {}
    for slot, id in pairs(EH.now.at or {}) do if not EH.FormOnly(id:match("^spell:(.+)$") or "") then out[#out + 1] = slot .. "=" .. id end end
    table.sort(out)
    return table.concat(out, ",")
end

-- A button's row in another form (Situations.lua S.Default): the key is that form's own emergency heal, or what it
-- holds out of it. Changes row.
function EH.RowIn(b, row, form)
    if b ~= EH.now.b or not row then return row end
    local spell = EH.InForm(form)
    if spell then row.key = EH.SpellStep(spell, form)
    elseif row.key and row.key.spell and EH.FormOnly(row.key.spell) then
        local s = EH.now.keyStep
        if s then
            row.key = {}
            for k, v in pairs(s) do row.key[k] = v end
            if s.kind == "heal" then row.key.unit = ns.buttons.HealUnit(b) end
        else row.key = nil end
    end
    return row
end
-- Does this button's key follow your form in a fight (FormFollow.lua)?
function EH.Follows(b)
    local X = ns.extraButtons
    return b == EH.Button() and EH.HasForms() and not (X and X.Host and X.Host() == b)
end
-- The press of buttons 3 and 4 an item ("item:929") or a spell is on now ("Ctrl + Shift + R"), or nil.
function EH.PressOf(id)
    local J, X = ns.buttons, ns.extraButtons
    for b = J.FIRST_EXTRA, J.Count() do
        for slot, s in pairs(X.Casts(b) or {}) do
            if s.item == id or s.spell == id then
                local key = J.KeyWord(b)
                return key and (slot == "key" and key or (ns.emptyPress.HELD[slot] .. " + " .. key)) or nil
            end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Does the game let a form use them? Asked of the game, kept for the account (FlowDB.itemForms: a game fact)
-------------------------------------------------------------------------------
-- (26.53.19) Healing potions and bandages: yes, in Bear and Cat Form, and the form stays (43 uses in a player's combat
-- logs, none refused for it). A healthstone wasn't in those logs, so the answers are still kept.
ns:OnLoad(function(saved) saved.itemForms = saved.itemForms or {} end)
-- Pure: keep one answer. store: { [form] = { [what] = { usable, used, refused, words } } }
function EH.Note(store, form, what, field, value)
    form = form or "no form"
    store[form] = store[form] or {}
    local r = store[form][what] or {}
    store[form][what] = r
    if field == "used" or field == "refused" then r[field] = (r[field] or 0) + 1 else r[field] = value end
    if field == "refused" then r.words = value end
    return r
end
function EH.FormText(what, r)
    return string.format("%s: the game calls it %s; used %d time(s), refused %d%s", what,
        r.usable == nil and "neither usable nor not" or (r.usable and "usable" or "not usable"), r.used or 0, r.refused or 0, r.words and (" (\"" .. tostring(r.words) .. "\")") or "")
end
local function store() return ns.db and ns.db.itemForms end
local function ask()
    if not store() then return end
    for _, it in ipairs(EH.Carried()) do
        local ok, can = pcall(A.IsUsableItem, tonumber(it.item:match("%d+")))
        if ok then EH.Note(store(), A.Form(), it.what, "usable", ns.rotation.Yes(can, nil)) end
    end
end
ns:On("UPDATE_SHAPESHIFT_FORM", function() if C_Timer then C_Timer.After(0.3, function() pcall(ask) end) end end)
ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" or not store() then return end
    local id = A.Safe(spellID)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not (id and f) then return end
    for _, it in ipairs(EH.Carried()) do
        local ok, _, spell = pcall(f, tonumber(it.item:match("%d+")))
        if ok and spell == id then EH.Note(store(), A.Form(), it.what, "used") end
    end
end)
ns:On("UI_ERROR_MESSAGE", function(_, message)
    local text = A.Safe(message)
    if type(text) ~= "string" or not (C_Timer and store()) then return end
    local form, was = A.Form(), ns.keyTrail.pressed
    if not ns.keyTrail.ByFlow(was, GetTime()) then return end
    C_Timer.After(0.1, function()   -- (the press is written down once its click is over)
        local r = ns.audit.presses[#ns.audit.presses]
        for _, it in ipairs(r and r.set and EH.Carried() or {}) do
            if it.item == r.set and r.type == "item" and not r.sent then EH.Note(store(), form, it.what, "refused", text) end
        end
    end)
end)

function EH.Lines()
    local b = EH.Button()
    local out = { b and ("on button " .. b) or "no Heal button without Fight: among the fight's spells" }
    local mine = {}
    for spell, v in ns:Each("emergencyHeal") do if knows(spell) then mine[#mine + 1] = spell .. (v.forms and " (" .. table.concat(v.forms, ", ") .. ")" or "") end end
    out[#out + 1] = "  you know: " .. (#mine > 0 and table.concat(mine, ", ") or "none")
    local items = {}
    for _, it in ipairs(EH.Carried()) do items[#items + 1] = it.what .. " " .. it.item end
    out[#out + 1] = "  you carry: " .. (#items > 0 and table.concat(items, ", ") or "none")
    local places = {}
    for _, slot in ipairs(EH.SLOTS) do if EH.now.at and EH.now.at[slot] then places[#places + 1] = slot .. " " .. EH.now.at[slot] end end
    out[#out + 1] = "  their presses for a fight: " .. (#places > 0 and table.concat(places, ", ") or "none")
    for _, l in ipairs(ns.potionNow.Lines()) do out[#out + 1] = l end
    out[#out + 1] = "  Rebirth's reagent: " .. (EH.Lacks("Rebirth") and "none with you" or "there, or not read")
    out[#out + 1] = "  what the game lets each form use:"
    for form, list in pairs(store() or {}) do
        for _, what in ipairs(EH.ITEMS) do if list[what] then out[#out + 1] = "    " .. form .. ", " .. EH.FormText(what, list[what]) end end
    end
    return out
end
