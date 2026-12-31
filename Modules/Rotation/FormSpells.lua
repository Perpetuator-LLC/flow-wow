-- Which spells take you out of a form (0.35.319).
--
-- "As I'm setting up my action bars, there's a lot of spells that will
-- change my form back to human, and there's a lot of spells that won't.
-- Faerie Fire does not change my form, but casting any of the heals seems
-- to change my form. Is there a clear way for me to know which ones will
-- and will not?"
--
-- The game doesn't say it of a spell, so Flow watches what happens: you cast
-- a spell in Bear Form and you're still in Bear Form after, the spell keeps
-- that form; the form drops as you cast it, the spell takes you out of it.
-- A form's own abilities (Maul and Bash in Bear Form: the class list's
-- `needs`) keep it from the start. A spell's tooltip (on your bars, in the
-- spellbook) then says "Flow: keeps you in Bear Form" or "Flow: takes you
-- out of Bear Form", or that Flow hasn't seen it cast in a form yet; and
-- /flow forms lists them all.
--
-- Kept for the whole account, by class (FlowDB.facts.forms): game facts
-- only, a class, a spell and a form. Only for classes whose rotation says
-- `shapeshifts = true` (the druid).

local _, ns = ...
local A = ns.api
local FS = {}
ns.formSpells = FS

FS.WINDOW = 1.0   -- seconds between a cast and its form dropping that belong together

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.forms = saved.facts.forms or {}
end)

local function myClass()
    local _, class = UnitClass("player")
    return ns.api.Safe(class)
end
-- Does this class shift? (Its rotation registration says so.)
function FS.Shifts(class)
    local rot = class and ns:Get("rotation", class)
    return rot ~= nil and rot.shapeshifts == true
end
-- This class's record: { [spell] = { keep = { [form] = true }, out = { [form] = true } } }.
function FS.Store(class)
    class = class or myClass()
    if not (class and ns.db and ns.db.facts) then return nil end
    ns.db.facts.forms = ns.db.facts.forms or {}
    ns.db.facts.forms[class] = ns.db.facts.forms[class] or {}
    return ns.db.facts.forms[class]
end

-- Pure: notes what a cast did. store: FS.Store's table; kept: still in the
-- form after it. -> true when it's news.
function FS.Note(store, spell, form, kept)
    if not (store and type(spell) == "string" and type(form) == "string") then return false end
    local r = store[spell] or {}
    store[spell] = r
    local side = kept and "keep" or "out"
    r[side] = r[side] or {}
    if r[side][form] then return false end
    r[side][form] = true
    -- (Seen both ways in one form: the latest wins; the game can change.)
    local other = kept and "out" or "keep"
    if r[other] then r[other][form] = nil end
    if kept and r.no then r.no[form] = nil end   -- (0.35.881: cast in it after all)
    return true
end
-- (0.35.881) Pure: the game refused the spell in this form ("You are in shapeshift form": FormsNoList.lua
-- learns it). It's kept off every press in that form, as one that drops it. -> true when it's news.
function FS.NoteNo(store, spell, form)
    if not (store and type(spell) == "string" and type(form) == "string") then return false end
    local r = store[spell] or {}
    store[spell] = r
    r.no = r.no or {}
    if r.no[form] then return false end
    r.no[form] = true
    if r.keep then r.keep[form] = nil end
    return true
end

-- The form abilities of the class list: { [spell] = form } (Maul = Bear Form). Not the form that takes its place
-- (Dire Bear Form needs Bear Form too, and is cast from any form).
-- (26.53.85: the class's list doesn't change while you play, so it's read once: this was a tenth of the frame a fight
-- begins in. Everybody gets the one table: read it, don't write in it.)
local abilities = {}   -- [class] = { list, n, out }
function FS.FormAbilities(class)
    class = class or myClass() or ""
    local list = ns:Get("classSpells", class) or {}
    local had = abilities[class]
    if had and had.list == list and had.n == #list then return had.out end
    local out = {}
    for _, s in ipairs(list) do
        if s.spell and type(s.needs) == "string" and s.needs:find(" Form$") and not ns.replaced.FormIs(s.needs, s.spell) then out[s.spell] = s.needs end
    end
    abilities[class] = { list = list, n = #list, out = out }
    return out
end

-- Pure: what a spell's tooltip says. rec: its record (or nil); ability: the
-- form it belongs to (or nil). -> text, r, g, b (nil when nothing to say).
local function names(set)
    local list = {}
    for f in pairs(set or {}) do list[#list + 1] = f end
    table.sort(list)
    if #list <= 1 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end
function FS.Words(rec, ability)
    local keep = rec and names(rec.keep)
    local out = rec and names(rec.out)
    local no = rec and names(rec.no)
    if no then
        local more = (out and ("; takes you out of " .. out) or "") .. (keep and ("; keeps you in " .. keep) or "")
        return string.format("Flow: the game won't cast it in %s%s", no, more), 1, 0.6, 0.2
    end
    if out and keep then return string.format("Flow: takes you out of %s; keeps you in %s", out, keep), 1, 0.6, 0.2 end
    if out then return string.format("Flow: takes you out of %s", out), 1, 0.6, 0.2 end
    if keep then return string.format("Flow: keeps you in %s", keep), 0.4, 1, 0.4 end
    if ability then return string.format("Flow: a %s ability (keeps you in it)", ability), 0.4, 1, 0.4 end
    return "Flow: not seen cast in a form yet (Flow learns it the first time you do)", 0.6, 0.6, 0.6
end

-------------------------------------------------------------------------------
-- Watching. Flow's own functions, fed by the game's events below (the tests
-- call them with forms and times of their own).
-------------------------------------------------------------------------------

FS.pending = nil   -- { spell, form, at }: a cast sent while in a form
FS.dropped = nil   -- { form, at }: the form you were in, and when it went
local function isFormSpell(spell)
    for _, s in ipairs(A.StanceSpells and A.StanceSpells() or {}) do
        if s.name == spell then return true end
    end
    return spell == "Cancel Form"
end
FS._isFormSpell = isFormSpell

local function record(spell, form, kept)
    local store = FS.Store()
    if FS.Note(store, spell, form, kept) then
        ns:Log("forms", string.format("%s %s %s", spell, kept and "keeps you in" or "takes you out of", form))
    end
end

-- A cast was sent: the form you're in now (nil: none).
function FS.Sent(spell, form, now)
    if type(spell) ~= "string" or isFormSpell(spell) then return end
    -- The form may already have dropped as the cast went out.
    if not form and FS.dropped and now - FS.dropped.at <= FS.WINDOW then
        record(spell, FS.dropped.form, false)
        FS.dropped = nil
        return
    end
    if form then FS.pending = { spell = spell, form = form, at = now } end
end
-- Your form changed from `from` to `to`.
function FS.FormChanged(from, to, now)
    if not from or from == to then return end
    local p = FS.pending
    if p and p.form == from and now - p.at <= FS.WINDOW then
        record(p.spell, from, false)
        FS.pending = nil
        return
    end
    FS.dropped = { form = from, at = now }
end
-- A cast went off (or began): the form you're in now.
function FS.Cast(spell, form, now)
    local p = FS.pending
    if not (p and p.spell == spell) then return end
    if now - p.at > FS.WINDOW * 4 then FS.pending = nil return end
    if form == p.form then
        record(spell, form, true)
        FS.pending = nil
    end
end

local formNow
local function watching() return FS.Shifts(myClass()) end
ns:On("PLAYER_LOGIN", function() formNow = A.Form() end)
ns:On("UPDATE_SHAPESHIFT_FORM", function()
    if not watching() then return end
    local f = A.Form()
    if f ~= formNow then FS.FormChanged(formNow, f, GetTime()) end
    formNow = f
end)
local function spellOf(id)
    id = A.Safe(id)
    local name = id and A.SpellInfo(id)
    return type(name) == "string" and name or nil
end
ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" or not watching() then return end
    local spell = spellOf(spellID)
    if spell then FS.Sent(spell, A.Form(), GetTime()) end
end)
for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED" }) do
    ns:On(ev, function(unit, _, spellID)
        if unit ~= "player" or not watching() then return end
        local spell = spellOf(spellID)
        if spell then FS.Cast(spell, A.Form(), GetTime()) end
    end)
end

-------------------------------------------------------------------------------
-- The tooltip line, and /flow forms.
-------------------------------------------------------------------------------
-- Would it drop you out of what you're in? (0.35.838)
--
-- "E cast a heal in combat that pulled me out of cat form." In a fight, a spell that would drop your
-- form, stance or stealth isn't put on an easy key, or suggested, unless the danger is worth it (your
-- health critical: Engine E.Critical). Every class's: Flow's own record of what each spell did in each
-- form first, then what kind of thing it is.
-------------------------------------------------------------------------------
-- Pure. step: { spell, kind } or { item }; form: the form or stance you're in (A.Form(), nil: none);
-- stealthed: hidden now (Prowl, Stealth); rec: this spell's record (FS.Store()[spell]); ability: the
-- form it's an ability of (FS.FormAbilities()[spell]); role: its ns.spellRoles role. -> true / false
-- (0.35.881) bare: a shapeshift your class has no spell list for (Aquatic Form, Travel Form, Ghost Wolf:
-- FormsNoList.lua FN.For); casts: { [spell] = true }, what the class says that form casts (its formCasts).
-- In one, a spell not seen to keep it, not its own ability and not on that list counts as dropping it,
-- attacks too: "an attack in a form is the form's own" holds only for a form with a list (the pull record
-- had Wrath on the key and caster spells on every press in Aquatic Form).
FS.KEEPS_KINDS = { damage = true, attack = true }   -- (an attack in a form is the form's own, or refused: it never drops it)
function FS.DropsOf(step, form, stealthed, rec, ability, role, bare, casts)
    if type(step) ~= "table" or type(step.spell) ~= "string" then return false end   -- (an item: a potion, a bandage, food keep it)
    local spell = step.spell
    if isFormSpell(spell) or role == "form" then return false end   -- (changing form is the point of it)
    if stealthed then
        -- (Casting anything but a stealth spell shows you.)
        return not (role == "stealth" or role == "hide")
    end
    if type(form) ~= "string" then return false end
    if rec and rec.out and rec.out[form] then return true end
    if rec and rec.no and rec.no[form] then return true end   -- (0.35.881: the game refused it here)
    if rec and rec.keep and rec.keep[form] then return false end
    if ns.replaced.FormIs(ability, form) then return false end
    if bare then return not (type(casts) == "table" and casts[spell]) end
    -- Not seen yet: a shapeshift (a druid's forms, Ghost Wolf) is left by a heal or a buff; a stance,
    -- an aura or Shadowform isn't left by casting.
    local shapeshift = form:find(" Form$") ~= nil or form == "Ghost Wolf"
    if not shapeshift then return false end
    return not FS.KEEPS_KINDS[step.kind or ""]
end
-- Would this step drop your form, stance or stealth now?
function FS.Drops(step)
    if type(step) ~= "table" or not step.spell then return false end
    local form = A.Form and A.Form() or nil
    local stealthed = false
    if IsStealthed then
        local ok, v = pcall(IsStealthed)
        stealthed = (ok and A.Safe(v)) and true or false
    end
    if not form and not stealthed then return false end
    local store = FS.Store() or {}
    local role = ns.spellRoles and ns.spellRoles.Of(step.spell) or nil
    local bare, casts = false, nil
    local FN = ns.formsNoList
    if form and FN and FN.For then
        local okB, b, c = pcall(FN.For, form)
        if okB then bare, casts = b, c end
    end
    return FS.DropsOf(step, form, stealthed, store[step.spell], FS.FormAbilities()[step.spell], role, bare, casts)
end
-- Pure: the step for an easy key's plain press in a fight: nil when it would drop your form and the
-- danger isn't worth it (critical), else the step. -> step, true when it was held back
-- (0.35.876) own: the step is the button's own job, not a fight's (a heal on your heal button, a cure on
-- your cure button): it stays on the key, unless hold (the setting "In a form, a heal button's key waits")
-- says otherwise. "R and F show a question mark in Cat Form": both keys were held all fight, so the heal
-- button couldn't heal. 0.35.838 held them for "E cast a heal in combat that pulled me out of cat form",
-- a heal that had landed on a fight button's key; since 0.35.845 the plan never puts one there
-- (ButtonPlan.lua BP.Allocate), so only a button's own heal or cure was still being held.
function FS.KeyStep(step, drops, critical, own, hold)
    if step and drops and not critical and (not own or hold) then return nil, true end
    return step, false
end
-- (0.35.876) Off by default: a heal button heals, a cure button cures, in a form too (pressing it leaves
-- the form, as it would from your bar). On: 0.35.838's way, its key does nothing that fight in a form until
-- your health is critical (its Shift, Ctrl and the rest stay).
function FS.HoldOwn() return ns.db and ns.db.buttonsFormHold == true end
-- At the pull: what button b's plain key holds for the fight (nil: nothing, and why in the log).
FS.heldBack = nil   -- { [b] = spell } this fight (diagnostics)
-- (0.35.989) Stealth doesn't count here: a pull from Prowl or Stealth ends it with the first hit, so
-- "would drop your stealth" emptied the key for the whole fight. "Ferocious Bite on E, I'm smashing it
-- and nothing happens": pull #290 was from Prowl; E's key held nothing all fight while its icon still
-- showed Ferocious Bite. Only a real form or stance is kept at the pull.
function FS.FormOnlyDrops(step)
    if type(step) ~= "table" or not step.spell then return false end
    local form = A.Form and A.Form() or nil
    if not form then return false end
    local store = FS.Store() or {}
    local role = ns.spellRoles and ns.spellRoles.Of(step.spell) or nil
    local bare, casts = false, nil
    local FN = ns.formsNoList
    if FN and FN.For then
        local okB, bb, c = pcall(FN.For, form)
        if okB then bare, casts = bb, c end
    end
    return FS.DropsOf(step, form, false, store[step.spell], FS.FormAbilities()[step.spell], role, bare, casts)
end
function FS.FightKey(step, b)
    local okD, drops = pcall(FS.FormOnlyDrops, step)
    drops = okD and drops or false
    local E = ns.rotation
    local critical = false
    if drops and E and E.Critical then
        local okC, c = pcall(E.Critical)
        critical = okC and c or false
        -- (26.53.30) You tank with a healer there: no danger of yours puts a heal on a fight button's key (TankHeal.lua).
        if critical and step.kind == "heal" and ns.tankHeal and ns.tankHeal.Healer(E:Definition()) then critical = false end
    end
    local own = false
    if drops and b and ns.buttonPlan and ns.buttonPlan.OwnJob then
        local okO, o = pcall(ns.buttonPlan.OwnJob, b, step, true)
        own = okO and o or false
    end
    local out, held = FS.KeyStep(step, drops, critical, own, FS.HoldOwn())
    if held then
        FS.heldBack = FS.heldBack or {}
        FS.heldBack[b or 0] = step.spell
        ns:Log("buttons", string.format("the pull: button %s's key holds nothing this fight: %s would take you out of %s (your health isn't critical; its presses stay)",
            tostring(b), tostring(step.spell), tostring((A.Form and A.Form()) or "stealth")))
    end
    return out, held
end
ns:On("PLAYER_REGEN_ENABLED", function() FS.heldBack = nil end)

-------------------------------------------------------------------------------

-- The line for a spell, for your class: text, r, g, b; nil for a form
-- spell itself, or a class that doesn't shift.
function FS.LineFor(spell)
    local class = myClass()
    if type(spell) ~= "string" or not FS.Shifts(class) or isFormSpell(spell) then return nil end
    local store = FS.Store(class) or {}
    return FS.Words(store[spell], FS.FormAbilities(class)[spell])
end
local function addLine(tt, spell)
    local text, r, g, b = FS.LineFor(spell)
    if text then tt:AddLine(text, r, g, b, true) end
end
FS._addLine = addLine   -- (tests)
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tt, data)
        if tt ~= GameTooltip then return end
        local id = data and A.Safe(data.id)
        local spell = id and A.SpellInfo(id)
        if type(spell) == "string" then pcall(addLine, tt, spell) end
    end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetSpell", function(tt)
        local ok, spell = pcall(tt.GetSpell, tt)
        spell = ok and A.Safe(spell) or nil
        if type(spell) == "string" then pcall(addLine, tt, spell) end
    end)
end

function FS.Lines()
    local class = myClass()
    if not FS.Shifts(class) then return { "forms: your class doesn't shift form" } end
    local store = FS.Store(class) or {}
    local keep, out, no = {}, {}, {}
    for spell, r in pairs(store) do
        for form in pairs(r.out or {}) do out[#out + 1] = spell .. " (" .. form .. ")" end
        for form in pairs(r.keep or {}) do keep[#keep + 1] = spell .. " (" .. form .. ")" end
        for form in pairs(r.no or {}) do no[#no + 1] = spell .. " (" .. form .. ")" end
    end
    table.sort(keep); table.sort(out); table.sort(no)
    local lines = { "forms: what Flow has seen your spells do (cast one in a form and it's learned)" }
    lines[#lines + 1] = "  takes you out of the form: " .. (#out > 0 and table.concat(out, ", ") or "none seen yet")
    lines[#lines + 1] = "  keeps you in it: " .. (#keep > 0 and table.concat(keep, ", ") or "none seen yet")
    if #no > 0 then lines[#lines + 1] = "  the game won't cast it in the form: " .. table.concat(no, ", ") end
    local abil = {}
    for spell, form in pairs(FS.FormAbilities(class)) do abil[#abil + 1] = spell .. " (" .. form .. ")" end
    table.sort(abil)
    if #abil > 0 then lines[#lines + 1] = "  form abilities (keep it): " .. table.concat(abil, ", ") end
    return lines
end
ns.commands.forms = function()
    for i, l in ipairs(FS.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-- (0.35.876) Both ways the buttons have had: a heal button heals in a form (the default, what the player
-- asked for: "heals should always be where I expect them"), or waits (0.35.838's).
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "heal", short = "In a form, heal key only at critical health",
        label = "In a form, a heal button's key waits until your health is critical",
        tip = "Ticked: in Cat Form, Bear Form, Ghost Wolf or stealth, a button whose job is healing or curing does nothing on its plain key in a fight "
            .. "until your health is critical (its Shift, Ctrl and the rest still cast). Not ticked: it heals or cures as on your bar, which takes you out of the form.",
        get = function() return FS.HoldOwn() end,
        set = function(on) ns.db.buttonsFormHold = on and true or false end }
end
