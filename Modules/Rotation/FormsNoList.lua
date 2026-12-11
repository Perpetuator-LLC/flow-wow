-------------------------------------------------------------------------------
-- Flow - Rotation/FormsNoList.lua (0.35.881)
-- Forms your class has no spell list for: nothing on a press that drops them.
--
-- The pull record (0.35.866) in Aquatic Form: button 1's key was Wrath, its presses War Stomp, Faerie
-- Fire and Shred, button 2's Nature's Grasp, Starfire and Ferocious Bite. The druid's lists
-- (Classes/Druid/Rotation.lua formKeys) have Cat Form, Bear Form, Moonkin Form and no form; Aquatic Form
-- fell back to the caster's list, and FormSpells.lua counted any attack in a form as "the form's own"
-- (it never drops it). Pressed in Aquatic Form, every one of them takes you out of it, or does nothing.
--
-- So, for every class: a shapeshift (a "... Form", Ghost Wolf) that the class's formKeys don't describe
-- is a form with no list ("bare"). In one, a spell is offered on a press only if
--   * Flow has seen it cast there and the form stayed (FormSpells.lua's record, FlowDB.facts.forms),
--   * it's the form's own ability (the class list's `needs`), or
--   * the class says the form casts it: its rotation's `formCasts = { [form] = { spells } }` (the druid:
--     Aquatic Form and Travel Form cast nothing; a form left out gets the same).
-- Anything else counts as dropping the form (FS.DropsOf's `bare`): the plan keeps it off every press
-- (BP.Allocate), unless it's the button's own job that isn't fighting (your heal button heals) or you
-- pinned it in Flow Buttons. The pull's lock on button 1's key too (FN.PullLock): empty beats a guess
-- that throws you out of the water.
--
-- And what the game says: a spell that failed in a form while the game said "You are in shapeshift form"
-- is noted as refused in that form (FS.NoteNo), in any form, and kept off its presses from then on.
--
-- The pull record says it: "no list: Aquatic Form, kept off Wrath, Moonfire, ..." (PR.Line), and the
-- snapshot's "--- forms without a list".
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FN = {}
ns.formsNoList = FN

-- Shapeshifts not named "... Form".
FN.SHAPESHIFTS = { ["Ghost Wolf"] = true }
FN.MAX_NAMES = 12   -- spells named in a pull record's line

-- Pure: is it a shapeshift (casting another spell may drop it), not a stance or an aura?
function FN.IsShapeshift(form)
    return type(form) == "string" and (form:find(" Form$") ~= nil or FN.SHAPESHIFTS[form] == true)
end

-- Pure: def: the class's rotation; form: the form you're in. -> bare (a shapeshift the class has no list
-- for), casts ({ [spell] = true }: what the class says it casts there; nil when not bare).
function FN.Of(def, form)
    if not FN.IsShapeshift(form) then return false, nil end
    local keys
    if type(def) == "table" and type(def.formKeys) == "function" then
        local ok, k = pcall(def.formKeys, ns.rotation)
        keys = ok and type(k) == "table" and k or nil
    end
    if keys and keys[form] ~= nil then return false, nil end
    local casts = {}
    local list = type(def) == "table" and type(def.formCasts) == "table" and def.formCasts[form] or nil
    for _, spell in ipairs(type(list) == "table" and list or {}) do casts[spell] = true end
    return true, casts
end

local function definition()
    local E = ns.rotation
    local ok, def = pcall(function() return E and E.Definition and E:Definition() end)
    return ok and def or nil
end
-- For your class: bare, casts.
function FN.For(form) return FN.Of(definition(), form) end
-- Your form now: form, bare, casts.
function FN.Now()
    local ok, form = pcall(function() return A and A.Form and A.Form() end)
    form = ok and form or nil
    local bare, casts = FN.For(form)
    return form, bare, casts
end

-- The key's lock in your form now: spell, or nil (and the spell left out) when you're in a form with no
-- list and it would take you out of it.
function FN.LockOf(spell)
    if type(spell) ~= "string" then return spell, nil end
    local form, bare, casts = FN.Now()
    if not bare then return spell, nil end
    local FS = ns.formSpells
    if not (FS and FS.DropsOf) then return spell, nil end
    local store = (FS.Store and FS.Store()) or {}
    local okA, abil = pcall(function() return FS.FormAbilities and FS.FormAbilities() end)
    abil = okA and type(abil) == "table" and abil or {}
    local role = ns.spellRoles and ns.spellRoles.Of and ns.spellRoles.Of(spell) or nil
    local ok, drops = pcall(FS.DropsOf, { spell = spell, kind = "damage" }, form, false, store[spell], abil[spell], role, bare, casts)
    if ok and drops then return nil, spell end
    return spell, nil
end
-- At the pull (Cast.lua): the lock, kept or left out; what was left out is kept for the pull record.
FN.lockGone = nil
function FN.PullLock(spell)
    local kept, gone = FN.LockOf(spell)
    FN.lockGone = gone
    if gone then
        ns:Log("buttons", string.format("the pull: button 1's key holds nothing: %s would take you out of %s (Flow has no spell list for it)",
            tostring(gone), tostring(select(1, FN.Now()))))
    end
    return kept
end
ns:On("PLAYER_REGEN_ENABLED", function() FN.lockGone = nil end)

-------------------------------------------------------------------------------
-- The pull record
-------------------------------------------------------------------------------
-- Pure: the spells kept off the presses in a form with no list. byId: the plan's candidates by id
-- (BP.Explain), each with `drops`; lockGone: the key's lock left out. -> { spell, ... }, the lock first.
function FN.Dropped(byId, lockGone)
    local list, seen = {}, {}
    if type(lockGone) == "string" then list[1] = lockGone; seen[lockGone] = true end
    local rest = {}
    for _, c in pairs(byId or {}) do
        local spell = type(c) == "table" and c.drops and type(c.step) == "table" and c.step.spell or nil
        if spell and not seen[spell] then seen[spell] = true; rest[#rest + 1] = spell end
    end
    table.sort(rest)
    for _, spell in ipairs(rest) do list[#list + 1] = spell end
    return list
end
-- Now, for a pull record: { form, spells } or nil (not in a form with no list).
function FN.Record(byId)
    local form, bare = FN.Now()
    if not bare then return nil end
    local list = FN.Dropped(byId, FN.lockGone)
    local out = {}
    for i = 1, math.min(#list, FN.MAX_NAMES) do out[i] = list[i] end
    return { form = form, spells = out, more = math.max(0, #list - FN.MAX_NAMES) }
end
-- Pure: as words for the pull record's line.
function FN.Text(r)
    if type(r) ~= "table" or not r.form then return nil end
    local names = #(r.spells or {}) > 0 and table.concat(r.spells, ", ") or "nothing"
    if (r.more or 0) > 0 then names = names .. string.format(" (and %d more)", r.more) end
    return string.format("no list: %s, kept off %s", tostring(r.form), names)
end

-------------------------------------------------------------------------------
-- What the game says: "You are in shapeshift form"
-------------------------------------------------------------------------------
-- The game's words for "not in this form" (its own strings, so any language).
function FN.Words() return { _G.SPELL_FAILED_NOT_SHAPESHIFT } end
FN.state = {}
function FN.Refused(spell, form)
    local FS = ns.formSpells
    if not (spell and FN.IsShapeshift(form) and FS and FS.NoteNo and FS.Store) then return false end
    if not FS.NoteNo(FS.Store(), spell, form) then return false end
    ns:Log("forms", string.format("%s: the game won't cast it in %s (\"%s\"): kept off its presses there",
        spell, form, tostring(_G.SPELL_FAILED_NOT_SHAPESHIFT or "You are in shapeshift form")))
    local BP = ns.buttonPlan
    if BP and BP.ForgetDrops then BP.ForgetDrops() end
    if BP and BP.Invalidate then BP.Invalidate() end
    return true
end
local function pairUp(kind, value)
    local NF = ns.noFight
    if not (NF and NF.Pair) then return nil end
    return NF.Pair(FN.state, kind, value, GetTime())
end
ns:On("UNIT_SPELLCAST_FAILED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local form = select(1, FN.Now())
    if not FN.IsShapeshift(form) then return end
    local name = A and A.SpellInfo and A.SpellInfo(A.Safe(spellID) or 0)
    FN.Refused(pairUp("spell", type(name) == "string" and name or nil), form)
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    local form = select(1, FN.Now())
    if not FN.IsShapeshift(form) then return end
    local NF = ns.noFight
    if not (NF and NF.IsCombatError and NF.IsCombatError(A and A.Safe and A.Safe(msg) or nil, FN.Words())) then return end
    FN.Refused(pairUp("error", true), form)
end)

-- The snapshot's lines ("--- forms without a list").
function FN.Lines()
    local def = definition()
    local form, bare = FN.Now()
    local out = {}
    out[1] = string.format("form now: %s%s", tostring(form or "none"),
        bare and " (no spell list: only what keeps it goes on a press)" or (form and " (your class's list)" or ""))
    local said = {}
    for f, list in pairs(type(def) == "table" and type(def.formCasts) == "table" and def.formCasts or {}) do
        local some = type(list) == "table" and #list > 0
        said[#said + 1] = string.format("%s: %s", tostring(f), some and table.concat(list, ", ") or "nothing but a change of form")
    end
    table.sort(said)
    out[2] = "  what your class says they cast: " .. (#said > 0 and table.concat(said, "; ") or "none (a form with no list casts what Flow has seen keep it)")
    local FS = ns.formSpells
    local refused = {}
    for spell, r in pairs(FS and FS.Store and FS.Store() or {}) do
        for f in pairs(type(r) == "table" and r.no or {}) do refused[#refused + 1] = spell .. " (" .. f .. ")" end
    end
    table.sort(refused)
    out[3] = "  the game refused in a form: " .. (#refused > 0 and table.concat(refused, ", ") or "none yet")
    local last = ns.pullRecord and ns.pullRecord.Last and ns.pullRecord.Last()
    local text = last and FN.Text(last.noList)
    if text then out[4] = string.format("  the last pull (#%s): %s", tostring(last.id or "?"), text) end
    return out
end
