-------------------------------------------------------------------------------
-- Flow - Rotation/FightOrder.lua
-- Your fight spells in priority order across the buttons that fight (0.35.983).
--
-- "It's putting all of my attack buttons on button 2 instead of evenly
-- distributing them between button 1 and button 2 ... button 1 Q is the highest
-- priority for me to cast, and then button 2 is the second highest priority, E,
-- and then shift Q would be the third, and shift E would be the fourth."
--
-- What was wrong (a level 1 warlock, 13 Dec 2026): the class's first rotation was
-- off, so Flow had no rotation at all for it. Button 1's key is "Flow's own pick",
-- and with no rotation there was no pick, out of a fight or at the pull: the key
-- was empty and a press cast nothing. The plan then had no fight spells to place,
-- only "every other spell you can cast", which it deals by name: Corruption,
-- Curse of Weakness, Immolate, Shadow Bolt, Will of the Forsaken, press by press.
--
-- The rule now, for every class: the fight's spells have one order, best first
-- (FO.Order), and they fill the easiest presses first across the buttons with
-- Fight, in button order: every key, then every Shift, then Ctrl, Ctrl + Shift
-- and Alt (FO.Deal; ButtonPlan.lua's BP.Allocate does the same among your pins).
-- Button 1's key holds the first of them for the fight: what the pull locks it to
-- (the class's pullLock where it has one, else the first of the order).
--
-- Where the order comes from:
--   def.fightOrder    a list, or function(engine, form, stealthed) -> list
--   else              the class's own presses for the form (formKeys / fightKeys:
--                     the key, then its second attack, third ...), then its
--                     priority list's attacks (Queue.lua Q.Attacks)
-- A class whose rotation is off because it's a first guess (Engine.lua E.InUse)
-- still gets its order from that first guess: an empty key helps nobody. Flow
-- suggests nothing for it (that is what the setting turns on); the presses say
-- "not checked in game yet".
--
-- In a fight no press can change, so the order is fixed at the pull. What tells
-- you which one to press now is the ring (FightMark.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local A = ns.api
local FO = {}
ns.fightOrder = FO

-- The setting (on): off, button 1's presses are the class's own for your form and the other
-- buttons take what's left, as 0.35.878 to 0.35.952 had it.
function FO.On() return not (ns.db and ns.db.buttonsFightOrder == false) end
-- (0.35.988) "Keep my fight presses where they are" (on): each fight spell keeps the press it was given
-- (FightKinds.lua FK.Keep), saved per character and form. Off: laid out by kind afresh each time.
function FO.KeepOn() return not (ns.db and ns.db.buttonsFightKeep == false) end
ns:PerCharacter("fightKeep")   -- (your presses are your character's)

-- The presses in the order they're easiest to reach (ButtonPlan.lua BP.SPLIT).
FO.SPLIT = { "key", "shift", "ctrl", "more", "alt" }
-- A button that also heals keeps Shift and Alt for its heal and your potion (BP.ClassSlots, as the
-- key's form handler leaves them).
FO.HEAL_KEEPS = { shift = true, alt = true }

-- Pure: may the order take this press of a button? heals: the button has the job Heal.
function FO.Takes(slot, heals)
    return not (heals and FO.HEAL_KEEPS[slot])
end

-- Pure: the presses in dealing order. buttons: the ones with Fight, in number order:
-- { { b = 1, heals = bool } }. -> { { b, slot }, ... }
function FO.Cells(buttons)
    local out = {}
    for _, slot in ipairs(FO.SPLIT) do
        for _, btn in ipairs(buttons or {}) do
            if FO.Takes(slot, btn.heals) then out[#out + 1] = { b = btn.b, slot = slot } end
        end
    end
    return out
end

-- Pure: an order dealt onto the buttons. order: spells, best first; the first is button 1's key
-- (the lock). -> { [b] = { [slot] = spell } }
function FO.Deal(order, buttons)
    local out = {}
    for _, btn in ipairs(buttons or {}) do out[btn.b] = {} end
    local at = 1
    for _, cell in ipairs(FO.Cells(buttons)) do
        local spell = order and order[at]
        if spell == nil then break end
        if spell then out[cell.b][cell.slot] = spell end   -- (false: no spell for that press, it stays empty)
        at = at + 1
    end
    return out
end

-- Pure: what isn't a fight spell even when a class's press lists name it (they were filled so no
-- press sat empty): its buffs and heals, its cures, and the rare ones kept for Alt and Ctrl + Shift
-- (Hibernate, Soothe Animal). -> { [spell] = true }
function FO.Skips(def, rare)
    local out = {}
    -- (26.52.117) Emergency heals (Frenzied Regeneration) are the Heal button's, when there is one.
    for spell in pairs(ns.emergencyHeals and ns.emergencyHeals.Taken() or {}) do out[spell] = true end
    local function name(v) return type(v) == "table" and (v.spell or v[1]) or v end
    for _, field in ipairs({ "heals", "hots", "groupBuffs", "dispels" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            local s = name(v)
            if type(s) == "string" then out[s] = true end
        end
    end
    local function rules(list)
        for _, r in ipairs(type(list) == "table" and list or {}) do
            if type(r) == "table" and r.spell and (r.kind == "buff" or r.kind == "heal") then out[r.spell] = true end
        end
    end
    rules(type(def) == "table" and def.priority)
    for _, u in ipairs(rare or {}) do
        if type(u) == "table" and u.rare and u.spell then out[u.spell] = true end
    end
    return out
end

local function listOf(v)
    if type(v) == "string" then return { v } end
    return type(v) == "table" and v or {}
end

-- Pure: the class's own presses for a form as one order: the key's spell, then the first of each
-- press's list (Ctrl's list is its second attack, Shift's the third, then Alt's and Ctrl + Shift's:
-- the order Cast.lua C.FormPlan picks them in), then the second of each, and so on.
-- entry: { key, ctrl, shift, alt, more } (a spell or a list each).
function FO.FromEntry(entry, knows)
    local out, used = {}, {}
    if type(entry) ~= "table" then return out end
    -- Turn about through the key's, Ctrl's and Shift's lists (the attacks); then Alt's and Ctrl + Shift's,
    -- which hold what stops or holds a target (Hammer of Justice, War Stomp, Enrage): after the attacks.
    local function rounds(lists)
        local any = true
        while any do
            any = false
            for _, list in ipairs(lists) do
                for _, spell in ipairs(list) do
                    if type(spell) == "string" and not used[spell] and (not knows or knows(spell)) then
                        used[spell] = true
                        out[#out + 1] = spell
                        any = true
                        break
                    end
                end
            end
        end
    end
    rounds({ listOf(entry.key), listOf(entry.ctrl), listOf(entry.shift) })
    rounds({ listOf(entry.alt), listOf(entry.more) })
    return out
end

-- Pure: a class's entry for a form. form: nil / "none" as yourself; stealthed: prowling in it.
function FO.EntryFor(def, form, stealthed, engine)
    if type(def) ~= "table" then return nil end
    if type(def.formKeys) == "function" then
        local ok, all = pcall(def.formKeys, engine)
        if ok and type(all) == "table" then
            local e = all[form or "none"] or all.none
            if stealthed and type(all.stealth) == "table" and all.stealth.form == form then e = all.stealth end
            return e
        end
    end
    if type(def.fightKeys) == "function" then
        local ok, k = pcall(def.fightKeys, engine)
        if ok and type(k) == "table" then return { ctrl = k.ctrl, shift = k.shift, alt = k.alt, more = k.more } end
    end
    return nil
end

-- Pure: the fight's spells for a form, best first, only the ones you know, none twice.
--   o.form, o.stealthed   the form (nil: none)
--   o.knows(spell)        nil: every spell counts as known
--   o.engine              handed to the class's functions
--   o.lock                the spell the key holds for the fight: put first (nil: the order's own first)
--   o.rare                ButtonPlan's utility list (its rare ones are left out)
function FO.Order(def, o)
    o = o or {}
    local knows = o.knows
    local out, seen = {}, {}
    local skip = FO.Skips(def, o.rare)
    local function add(spell)
        if type(spell) == "string" and not seen[spell] and not skip[spell] and spell ~= "Attack" and spell ~= "Auto Attack"
            and (not knows or knows(spell)) then
            seen[spell] = true
            out[#out + 1] = spell
        end
    end
    if type(def) ~= "table" then return out end
    -- (0.35.988) Not a spell your form can't cast ("Feral Charge: Requires Bear Form" as a cat): it's on
    -- that form's presses. Only when the form is known (a warrior's stance unread drops nothing).
    if type(o.form) == "string" and ns.fightKinds and ns.spellRoles then
        local inner = add
        add = function(spell)
            local needs = ns.fightKinds.Needs(spell)
            if needs and not ns.spellRoles.FormOK(needs, o.form) then return end
            inner(spell)
        end
    end
    if o.lock and not skip[o.lock] then add(o.lock) end
    local fo = def.fightOrder
    if type(fo) == "function" then
        local ok, l = pcall(fo, o.engine, o.form, o.stealthed)
        fo = ok and l or nil
    end
    if type(fo) == "table" then
        for _, spell in ipairs(fo) do add(spell) end
    else
        for _, spell in ipairs(FO.FromEntry(FO.EntryFor(def, o.form, o.stealthed, o.engine), knows)) do add(spell) end
        -- (A class with forms has every form's attacks in its priority list: only its presses count.)
        if type(def.formKeys) ~= "function" and ns.queue and ns.queue.Attacks then
            for _, spell in ipairs(ns.queue.Attacks(def)) do add(spell) end
        end
    end
    return out
end

-- Pure: what the key holds for the fight, the way the pull picks it. s: Flow's pick at that moment
-- (E.current; nil: none); order: FO.Order without a lock.
--   a class with a pullLock: its answer (Wrath as yourself, Claw as a cat, Judgement);
--   else Flow's pick when it's one of the fight's spells (never a buff it was about to suggest);
--   else the first of the order.
function FO.LockOf(def, s, order, engine)
    if type(def) == "table" and type(def.pullLock) == "function" then
        local ok, spell = pcall(def.pullLock, s, engine)
        if ok and spell then return spell end
    end
    if type(s) == "table" and s.spell then
        for _, spell in ipairs(order or {}) do if spell == s.spell then return spell end end
    end
    return order and order[1] or nil
end

-- Pure: the builder after the opener on button 1's key: the first spell you know of the form's own key list
-- (as a cat, Claw: Ravage while you prowl, then Claw). It takes no other press.
function FO.MateOf(def, form, knows, engine)
    local e = FO.EntryFor(def, form, false, engine)
    for _, spell in ipairs(listOf(e and e.key)) do
        if type(spell) == "string" and (not knows or knows(spell)) then return spell end
    end
    return nil
end

-- The saved presses for a form (FK.Keep's prev): { [spell] = "b:slot" }, per character.
function FO.Saved(formKey)
    if not (ns.db and FO.KeepOn()) then return nil end
    return type(ns.db.fightKeep) == "table" and ns.db.fightKeep[formKey] or nil
end

-- Pure: the kind a spell is laid out by: an opener has no press of its own ("none").
function FO.PressKind(kind) if kind == "opener" then return "none" end return kind end

-- The layout for an order: lock and mate on button 1's key, the rest by kind, kept where they were (the
-- setting on). save: remember it (out of a fight only: in one nothing may move). -> { [spell] = "b:slot" | false }
function FO.LayoutFor(order, buttons, lock, mate, form, save, drops)
    local FK = ns.fightKinds
    local reserved = {}
    if lock then reserved[lock] = true end
    if mate then reserved[mate] = true end
    local formKey = tostring(form or "none")
    local prev = FO.Saved(formKey)
    -- (drops(spell): it would take you out of your form, Moonfire as a cat: no press of its own here.)
    -- (0.35.995) An opener (Ravage, Cheap Shot: only from stealth) never takes a press of its own in a fight's
    -- layout: it's button 1's key while you're hidden, and the builder owns that key from the first press after.
    local kindOf = function(spell)
        if drops and drops(spell, "attack") then return "none" end
        return FO.PressKind(FK.Of(spell))
    end
    local layout = FK.Keep(order, buttons, kindOf, reserved, prev)
    if save and FO.KeepOn() and ns.db then
        local keep = {}
        for spell, id in pairs(prev or {}) do keep[spell] = id end   -- (a spell that's away keeps its claim)
        for spell, id in pairs(layout) do if type(id) == "string" then keep[spell] = id end end
        for spell in pairs(reserved) do keep[spell] = nil end
        ns.db.fightKeep = type(ns.db.fightKeep) == "table" and ns.db.fightKeep or {}
        ns.db.fightKeep[formKey] = keep
    end
    return layout
end

-- Pure: the mid-fight tables for button 1 (Cast.lua C.FormPlan's input), each form's order dealt
-- across the buttons that fight, so a change of form in a fight gives button 1 the presses the plan
-- would. keys: the class's formKeys; buttons: FO.Cells' input; slots: the presses the handler fills.
-- C.FormPlan puts what it's given as "ctrl" on Shift and "shift" on Ctrl when it fills Shift (the
-- second attack nearest the key): they're handed over crossed, so each lands on its own press.
function FO.FormKeys(keys, def, buttons, knows, engine, slots, rare)
    if type(keys) ~= "table" then return keys end
    local fillsShift = false
    for _, slot in ipairs(slots or {}) do if slot == "shift" then fillsShift = true end end
    local out = {}
    local function entry(form, stealthed, base)
        local key
        for _, spell in ipairs(listOf(base.key)) do
            if not knows or knows(spell) then key = spell break end
        end
        local order = FO.Order(def, { form = form, stealthed = stealthed, knows = knows, engine = engine, lock = key, rare = rare })
        local row
        if ns.fightKinds then
            -- (0.35.988) The presses by kind, kept where they were (FightKinds.lua), as the plan has them.
            -- (Prowling too the form's own order: stealth changes only the key, FO.Now.)
            local first = buttons and buttons[1] and buttons[1].b or 1
            local own = FO.Order(def, { form = form, stealthed = false, knows = knows, engine = engine, lock = key, rare = rare })
            row = ns.fightKinds.Rows(FO.LayoutFor(own, buttons, key, FO.MateOf(def, form, knows, engine), form))[first] or {}
        else
            if not key then table.insert(order, 1, false) end   -- (no key spell known: the key's place stays empty)
            row = FO.Deal(order, buttons)[1] or {}
        end
        -- (0.35.995) The key is the form's own: the opener while you prowl, else the builder (Claw). The layout
        -- gives neither a press (they're button 1's key's), so the row had no key and the handler was told "",
        -- which it reads as "leave the key alone": Ravage stayed on the key all fight (pulls #294, #295).
        local e = { key = row.key or key or nil, ctrl = row.ctrl, shift = row.shift, alt = row.alt, more = row.more, form = base.form }
        if fillsShift then e.ctrl, e.shift = e.shift, e.ctrl end
        return e
    end
    for name, base in pairs(keys) do
        if type(base) == "table" then
            if name == "stealth" then out[name] = entry(base.form, true, base)
            else out[name] = entry(name ~= "none" and name or nil, false, base) end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
-- The class's rotation: the one in use, else its first guess that is switched off. -> def, untested
function FO.Def()
    local def = E.Definition and E:Definition() or nil
    if def then return def, false end
    local _, class = UnitClass("player")
    local raw = class and ns:Get("rotation", class) or nil
    if type(raw) == "table" then return raw, true end
    return nil, false
end

-- The buttons with Fight, as FO.Cells takes them.
function FO.FightButtons()
    local J = ns.buttons
    local out = {}
    if not (J and J.Count and J.Has) then return { { b = 1, heals = false } } end
    for b = 1, J.Count() do
        if b == 1 or J.Has(b, "fight") then out[#out + 1] = { b = b, heals = J.Has(b, "heal") and true or false } end
    end
    return out
end

local function knows(spell) return E.Knows and E:Knows(spell) or false end
local function formNow()
    local okF, form = pcall(function() return A and A.Form and A.Form() end)
    form = okF and type(form) == "string" and form or nil
    local okS, st = pcall(function() return IsStealthed and IsStealthed() end)
    return form, (okS and A and A.Safe and A.Safe(st) == true) or false
end

local memo = { at = -1 }
-- The order now: spells (the lock first), the lock, and whether it's from a first guess that's off.
-- Kept a moment: the plan, the ring and the key all ask.
function FO.Now()
    local now = GetTime()
    if memo.order and now - memo.at < 0.2 then return memo.order, memo.lock, memo.untested end
    local def, untested = FO.Def()
    local order, lock, layout, mate = {}, nil, nil, nil
    if def then
        local form, stealthed = formNow()
        local rare = ns.buttonPlan and ns.buttonPlan.UTILITY or nil
        -- (0.35.988) The form's own order, prowling or not: stealth changes only what button 1's key opens
        -- with (the lock: Ravage), never the other presses. The prowl list put Ravage and Shred at the front
        -- and every press moved along ("in the middle of the fight E becomes Rake").
        local o = { form = form, stealthed = false, knows = knows, engine = E, rare = rare }
        local o2 = { form = form, stealthed = stealthed, knows = knows, engine = E, rare = rare }
        lock = FO.LockOf(def, E.current, FO.Order(def, o2), E)
        if lock and not knows(lock) then lock = nil end
        o.lock = lock
        order = FO.Order(def, o)
        if ns.fightKinds then
            mate = FO.MateOf(def, form, knows, E)
            local okC, inFight = pcall(InCombatLockdown)
            local okD, drops = pcall(function() return ns.buttonPlan and ns.buttonPlan.DropsNow and ns.buttonPlan.DropsNow() end)
            local okL, l = pcall(FO.LayoutFor, order, FO.FightButtons(), lock, mate, form, not (okC and inFight), okD and drops or nil)
            layout = okL and l or nil
        end
    end
    memo.at, memo.order, memo.lock, memo.untested, memo.layout, memo.mate = now, order, lock, untested, layout, mate
    return order, lock, untested
end
function FO.Forget() memo.at, memo.order = -1, nil end

-- (0.35.988) A spell's press by kind: { b, slot }; false: none (no room, Prowl, or the builder after the
-- opener on button 1's key); nil: no layout (the plan deals it as before).
function FO.CellOf(spell)
    FO.Now()
    if spell == memo.mate and spell ~= memo.lock then return false end
    -- (26.51.17) An opener has no press of its own (FO.PressKind), lock or not: a layout read while you were still
    -- hidden leaves Ravage out (it was the lock), and the pull, after you came out, dealt it Ctrl (pulls #346, #347).
    if FO.PressKind(FO.KindOf(spell)) == "none" then return false end
    local id = memo.layout and memo.layout[spell]
    if id == nil then return nil end
    if id == false then return false end
    local b, slot = id:match("^(%d+):(%a+)$")
    return { b = tonumber(b), slot = slot }
end
function FO.KindOf(spell) return ns.fightKinds and ns.fightKinds.Of(spell) or nil end

-- { [spell] = its place in the order }
function FO.Index()
    local order = FO.Now()
    if memo.index and memo.indexOf == order then return memo.index end
    local idx = {}
    for i, spell in ipairs(order) do idx[spell] = i end
    memo.index, memo.indexOf = idx, order
    return idx
end

FO.UNTESTED_WORDS = "from a first list for your class, not checked in game yet"
-- Pure: a press's reason, for its tooltip. i: its place in the order.
-- kind: FightKinds.lua's, the "why this press" line (0.35.988).
function FO.Reason(i, untested, kind)
    local words = i == 1 and "Your first fight spell: on button 1's key for the fight"
        or string.format("Number %d of your fight spells, best first", i)
    if kind and ns.fightKinds then words = ns.fightKinds.Why(kind) .. ". " .. words end
    if untested then words = words .. " (" .. FO.UNTESTED_WORDS .. ")" end
    return words
end

-- At the pull (Cast.lua): the spell for button 1's key. spell: what the pull picked the old way. A
-- class with a pullLock keeps its answer; one without takes FO.LockOf (never empty while you know one
-- of the fight's spells, never the buff Flow was about to suggest).
function FO.PullLock(def, s, spell)
    if not FO.On() then return spell end
    if type(def) == "table" and type(def.pullLock) == "function" then return spell end
    FO.Forget()
    local _, lock = FO.Now()
    return lock or spell
end

-- An enemy you could attack is targeted (hidden values count as no).
function FO.Enemy()
    if not (UnitExists and UnitExists("target")) then return false end
    local yes = E.Yes or function(v, d) if v == nil then return d end return v and true or false end
    local ok, can = pcall(function() return yes(UnitCanAttack("player", "target"), false) and not yes(UnitIsDead("target"), false) end)
    return ok and can or false
end

-- Out of a fight, with an enemy targeted and nothing picked for button 1's key: the spell the pull
-- would lock it to, so the press that starts the fight casts ("14 key presses: 14 cast nothing").
-- Only for a class without a pullLock (the others' pick is their rotation's). -> step or nil
function FO.KeyStep()
    if not FO.On() then return nil end
    local def, untested = FO.Def()
    if not def or type(def.pullLock) == "function" then return nil end
    if not FO.Enemy() then return nil end
    local _, lock = FO.Now()
    if not lock then return nil end
    return { spell = lock, kind = "damage", unit = "target", fightOrder = true, reason = FO.Reason(1, untested) }
end

-------------------------------------------------------------------------------
-- Is a spell worth pressing now? (the ring, FightMark.lua)
-------------------------------------------------------------------------------
FO.DOT_LEFT = 1.5   -- seconds: your own effect on the target with more than this left steps aside
FO.CD_LEFT = 0.3    -- seconds of its own cooldown (not the global one) it may still have

-- Pure. known; usable (the game's word: false when you lack the mana, rage or energy, or it can't be
-- cast now); cooldown: seconds of its own left; dotLeft: seconds your own effect of that name has left
-- on your target (0 / nil: not there).
function FO.DueOf(known, usable, cooldown, dotLeft)
    if not known or not usable then return false end
    if (cooldown or 0) > FO.CD_LEFT then return false end
    if (dotLeft or 0) > FO.DOT_LEFT then return false end
    return true
end
function FO.Due(spell)
    if type(spell) ~= "string" then return false end
    local okU, usable = pcall(A.Usable, spell)
    local okC, cd = pcall(A.Cooldown, spell)
    local left = 0
    if UnitExists and UnitExists("target") then
        local okD, found, secs = pcall(A.Debuff, "target", spell)
        if okD and found then left = tonumber(secs) or 0 end
    end
    return FO.DueOf(knows(spell), okU and usable and true or false, okC and tonumber(cd) or 0, left)
end

-- The diagnostics' "fight order".
function FO.Lines()
    local out = {}
    local def, untested = FO.Def()
    local order, lock = FO.Now()
    out[#out + 1] = string.format("fight spells in priority order across the Fight buttons: %s", FO.On() and "on" or "off")
    if not def then
        out[#out + 1] = "  your class has no rotation or list: the buttons deal what you can cast"
        return out
    end
    local form, stealthed = formNow()
    out[#out + 1] = string.format("  from: %s; form: %s%s", untested and "your class's first list (its rotation is off; not checked in game yet)"
        or (def.fightOrder and "your class's fight order" or "your class's presses for this form, then its priority list"),
        tostring(form or "none"), stealthed and ", stealthed" or "")
    out[#out + 1] = "  button 1's key for the fight: " .. tostring(lock or "nothing (you know none of them)")
    local parts = {}
    for i, spell in ipairs(order) do
        local okD, due = pcall(FO.Due, spell)
        parts[#parts + 1] = string.format("%d %s%s", i, spell, (okD and due) and "*" or "")
    end
    out[#out + 1] = "  order: " .. (#parts > 0 and table.concat(parts, ", ") or "none") .. "   (* could be pressed now)"
    local cells, names = {}, { key = "key", shift = "Shift", ctrl = "Ctrl", more = "Ctrl+Shift", alt = "Alt" }
    for _, c in ipairs(FO.Cells(FO.FightButtons())) do cells[#cells + 1] = string.format("b%d %s", c.b, names[c.slot]) end
    out[#out + 1] = "  presses in order: " .. table.concat(cells, ", ")
    local FK = ns.fightKinds
    if FK then
        local kinds = {}
        for _, spell in ipairs(order) do
            local c = FO.CellOf(spell)
            kinds[#kinds + 1] = string.format("%s=%s%s", spell, FK.Of(spell),
                type(c) == "table" and (" b" .. c.b .. " " .. (names[c.slot] or c.slot)) or ((spell == lock or spell == memo.mate) and " b1 key" or ""))
        end
        out[#out + 1] = string.format("  by kind (%s): %s", FO.KeepOn() and "kept where they are" or "laid out afresh",
            #kinds > 0 and table.concat(kinds, ", ") or "none")
        local bound = FO.FormBound(form, knows)
        if #bound > 0 then out[#out + 1] = "  known, placed only in their form: " .. table.concat(bound, ", ") end
    end
    return out
end

-- (0.35.988) Spells you know that your form can't cast (Feral Charge: "Requires Bear Form"): placed only
-- there. A press casts one spell, and Flow can't change your form and cast in one press in a fight (macros
-- are ignored on Forever, a secure button can't change in combat), so it isn't offered in Cat Form.
-- -> { "Feral Charge (Bear Form, Dire Bear Form)" }
function FO.FormBound(form, knowsFn)
    local SR, out = ns.spellRoles, {}
    if not (SR and SR.All) then return out end
    for _, r in ipairs(SR.All()) do
        if r.needs and r.role ~= "form" and r.role ~= "stealth" and not SR.FormOK(r.needs, form) and (not knowsFn or knowsFn(r.spell)) then
            out[#out + 1] = string.format("%s (%s)", r.spell, table.concat(r.needs, ", "))
        end
    end
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "fight",
        label = "Keep my fight presses where they are",
        tip = "Ticked: each fight spell keeps the press it was given, by what it's for: your opener then builder on button 1's key, "
            .. "the debuffs you keep up on its Shift and Ctrl, your finishers on button 2, the rare ones (getting away, staying alive) on Alt "
            .. "and Ctrl + Shift. A spell you learn takes a free press; prowling changes only button 1's key. Untick and tick again to lay them out afresh.",
        synonyms = { "stable", "keep presses", "don't move", "fight layout" },
        get = function() return FO.KeepOn() end,
        set = function(on)
            ns.db.buttonsFightKeep = on and true or false
            ns.db.fightKeep = {}
            FO.Forget()
            local BP, C = ns.buttonPlan, ns.cast
            if BP and BP.Invalidate then BP.Invalidate() end
            if C and C.SetFormKeys and not InCombatLockdown() then pcall(C.SetFormKeys) end
        end }
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "fight", short = "Fight spells best first across the buttons",
        label = "Fight spells in priority order across your Fight buttons",
        tip = "Ticked: your fight spells go best first onto the easiest presses of every button with Fight: each button's key, then each one's Shift, then Ctrl, "
            .. "Ctrl + Shift and Alt (two buttons on Q and E: Q, E, Shift + Q, Shift + E ...). Button 1's key holds the first for the whole fight. "
            .. "Not ticked: button 1's presses are your class's own for your form and the other buttons take what's left, as before. "
            .. "Either way a spell you gave a press in Flow Buttons stays there.",
        synonyms = { "priority", "fight order", "rotation order", "spread", "distribute" },
        get = function() return FO.On() end,
        set = function(on)
            ns.db.buttonsFightOrder = on and true or false
            FO.Forget()
            local BP, C = ns.buttonPlan, ns.cast
            if BP and BP.ForgetHomes then BP.ForgetHomes() end
            if BP and BP.Invalidate then BP.Invalidate() end
            if C and C.SetFormKeys and not InCombatLockdown() then pcall(C.SetFormKeys) end
        end }
end
