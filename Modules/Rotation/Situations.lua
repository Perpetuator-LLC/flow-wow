-------------------------------------------------------------------------------
-- Flow - Rotation/Situations.lua
-- (0.35.990) The situations a Flow button can be in, and the one rule for what a press casts.
--
-- "It's great when it switches based on my stance (bear, aquatic, cat, travel form), and based on
-- what's happening at the time. So understand those cases, document them and make them clean ...
-- That makes it all deterministic based on the conditions; reduce the conditions so it's very
-- predictable what happens and the casts actually work."
--
-- A situation is two things a player can name, and nothing else:
--   the form    No form, each form or stance on the game's own bar (Cat Form, Bear Form, Travel
--               Form, Battle Stance ...), and "Hidden" (Prowl, Stealth) as its own
--   the mode    in a fight, or out of one
-- Its key is "<form>|<mode>": "Cat Form|fight", "none|calm", "stealth|fight".
--
-- Every press is: your own choice for this situation (S.Choice), else Flow's default for it
-- (S.Default: the fight layout by kind, the button's jobs). Nothing else: no "any form", no "any
-- situation", no falling through to a wider condition (0.35.910's Always / form / situation pins
-- are written out once into each situation they covered: S.Adopt). docs/BUTTONS.md has the whole list.
--
-- Kept per character in ns.db.buttonPins[b][slot][key] = { spell } | { item } (ButtonPins.lua's store),
-- with ns.db.buttonSit = { old = the pins from before, seen = { [form] = true } } beside it.
-------------------------------------------------------------------------------

local _, ns = ...
local S = {}
ns.situations = S

ns:PerCharacter("buttonSit")
S.MODES = { "fight", "calm" }
S.MODE_WORDS = { fight = "in a fight", calm = "out of a fight" }
S.NONE, S.STEALTH = "none", "stealth"
S.FORM_WORDS = { none = "No form", stealth = "Hidden (Prowl, Stealth)" }

-------------------------------------------------------------------------------
-- Pure: keys and names
-------------------------------------------------------------------------------
-- form: a form's name, "none" or "stealth" (nil: none); mode: "fight" or "calm".
function S.Key(form, mode) return tostring(form or S.NONE) .. "|" .. tostring(mode or "calm") end
-- -> form, mode; nil for a key that isn't one situation (0.35.910's "*|*", "Cat Form|*", "*|fight").
function S.Split(key)
    local f, m = tostring(key or ""):match("^(.*)|([^|]*)$")
    if not f or f == "*" or f == "" or not S.MODE_WORDS[m] then return nil, nil end
    return f, m
end
function S.IsKey(key) return (S.Split(key)) ~= nil end
-- "Cat Form, in a fight"; "No form, out of a fight".
function S.Name(key)
    local f, m = S.Split(key)
    if not f then return tostring(key) end
    return (S.FORM_WORDS[f] or f) .. ", " .. S.MODE_WORDS[m]
end
function S.FormName(form) return S.FORM_WORDS[form or S.NONE] or form end
-- The form part of the situation you're in. form: the game's (nil: none); stealthed: hidden now.
-- Hidden wins: prowling in Cat Form is "stealth", a rogue's Stealth too.
function S.FormKey(form, stealthed)
    if stealthed then return S.STEALTH end
    return type(form) == "string" and form or S.NONE
end
-- The forms a class has situations for, in order: none, the bar's (a bar form that is itself stealth
-- left out: it's "stealth"), then stealth when the class can hide.
--   bar: { name, ... }; isStealth(name) -> bool; canHide: knows Prowl / Stealth
function S.FormsOf(bar, isStealth, canHide)
    local out, seen = { S.NONE }, { [S.NONE] = true, [S.STEALTH] = true }
    for _, name in ipairs(bar or {}) do
        if type(name) == "string" and not seen[name] then
            seen[name] = true
            if isStealth and isStealth(name) then canHide = true else out[#out + 1] = name end
        end
    end
    if canHide then out[#out + 1] = S.STEALTH end
    return out
end
-- Every situation's key for those forms: each form in a fight, then out of one.
function S.KeysOf(forms)
    local out = {}
    for _, f in ipairs(forms or { S.NONE }) do
        for _, m in ipairs(S.MODES) do out[#out + 1] = S.Key(f, m) end
    end
    return out
end

-------------------------------------------------------------------------------
-- Pure: the rule
-------------------------------------------------------------------------------
-- (0.35.996) A choice is a spell, an item, or "follow Flow's pick" (pick = true): what button 1's key does unless
-- you say otherwise, and what any other press can be told to do. "I don't like button 1 being special and
-- unmodifiable. It should be a setting ... that can be put on any button, toggled and changed."
local function isPin(p) return type(p) == "table" and (p.spell ~= nil or p.item ~= nil or p.pick == true) end
S.IsPin = isPin
-- Pure: one name for what a choice or a step casts ("pick" for Flow's pick), to tell two apart.
function S.IdOf(p)
    if type(p) ~= "table" then return nil end
    if p.spell then return "spell:" .. tostring(p.spell) end
    if p.item then return "item:" .. tostring(p.item):match("(%d+)") end
    if p.pick then return "pick" end
    return nil
end
-- (0.35.996) "Use Flow's choices" / "Use my changes", per situation: off keeps your choices and uses none.
-- off: { [key] = true } (ns.db.buttonSit.off).
S.off = nil
function S.OffTable()
    if S.off then return S.off end
    local d = ns.db and ns.db.buttonSit
    return type(d) == "table" and type(d.off) == "table" and d.off or nil
end
function S.MineOn(key)
    local off = S.OffTable()
    return not (off and off[key])
end
function S.SetMine(key, on)
    if not (ns.db and S.IsKey(key)) then return false end
    ns.db.buttonSit = type(ns.db.buttonSit) == "table" and ns.db.buttonSit or {}
    local d = ns.db.buttonSit
    d.off = type(d.off) == "table" and d.off or {}
    d.off[key] = (not on) and true or nil
    return true
end
-- (26.53.218) Your choices for the presses, and where you said "Use Flow's choices", are put aside for each self-test and back after
-- it: a druid had that on for Cat Form in a fight, the very situation four tests give their own choices for, and all four failed.
-- The plan made with one isn't the other's.
ns:Register("testAside", "your choices for the buttons", { of = function() return ns.db end, empty = { "buttonPins", "buttonSit" } })
local function planAgain() ns.buttonPlan.Invalidate() end
ns:Register("testAside", "the buttons as planned", { take = planAgain, back = planAgain })
-- Your choice for a press in a situation. conds: the press's { [key] = pin }. -> pin or nil
function S.Choice(conds, key)
    local p = type(conds) == "table" and conds[key] or nil
    return isPin(p) and p or nil
end
-- The same, but none while the situation is set to "Use Flow's choices".
function S.ChoiceInUse(conds, key)
    if not S.MineOn(key) then return nil end
    return S.Choice(conds, key)
end
-- What a press casts: your choice when it can be cast (usable(pin), nil: always), else Flow's default.
-- -> step-or-pin, "yours" | "flow" | nil (nothing)
function S.Resolve(conds, key, default, usable)
    local pin = S.ChoiceInUse(conds, key)
    if pin and (pin.pick or not usable or usable(pin)) then return pin, "yours" end
    if default ~= nil then return default, "flow" end
    return nil, nil
end

-------------------------------------------------------------------------------
-- (26.51.17) Pure: a choice holds across its form
-- "Faerie Fire shows both for Alt and Control ... on the opening it's for Control, but then when I'm in
-- battle it switches to Alt." The player gave button 1's Alt Faerie Fire for "Cat Form, in a fight" only;
-- prowling ("Hidden") and out of a fight were other situations, so Flow's own order put it on Ctrl there.
-- Now a press you give a spell in one situation holds in every situation of that form (in a fight or out,
-- hidden or not: being hidden is its form's), unless you chose something for that press there yourself
-- ({ flow = true }: "Flow's default", chosen there). Another form (Bear Form) is another layout.
-------------------------------------------------------------------------------
-- The situations a choice for `key` comes from, nearest first: the situation itself, the same form in the
-- other mode, then its hidden / not hidden twin in the same mode and the other. base: the form a hidden
-- character is in (Cat Form for Prowl; nil: none, a rogue's). -> { key, ... }
function S.Kin(key, base)
    local f, m = S.Split(key)
    if not f then return { key } end
    local other = m == "fight" and "calm" or "fight"
    local out = { key, S.Key(f, other) }
    local home = base or S.NONE
    local twin = (f == S.STEALTH and home) or (f == home and S.STEALTH) or nil
    if twin then
        out[#out + 1] = S.Key(twin, m)
        out[#out + 1] = S.Key(twin, other)
    end
    return out
end
S.SLOT_ORDER = { "key", "shift", "ctrl", "alt", "more" }
local function slotsOf(row)
    local out, seen, extra = {}, {}, {}
    for _, s in ipairs(S.SLOT_ORDER) do if row[s] ~= nil then out[#out + 1] = s; seen[s] = true end end
    for s in pairs(row) do if not seen[s] then extra[#extra + 1] = s end end
    table.sort(extra, function(x, y) return tostring(x) < tostring(y) end)
    for _, s in ipairs(extra) do out[#out + 1] = s end
    return out
end
-- Every press's choice in a situation, yours there or held from its form's others. store: { [b] = { [slot] =
-- { [key] = pin } } }; opts: base (S.Kin's); inherits(b, slot): may this press take one from another situation
-- (nil: every press); castable(pin): can one from another situation be cast here (nil: any). A spell already
-- on a press here (yours here, or nearer) isn't taken onto a second. Nothing while the situation uses Flow's
-- choices (S.MineOn), and none from a situation that does.
--   -> { [b] = { [slot] = pin } }, { [b] = { [slot] = the situation's key it's from } }
function S.Effective(store, key, opts)
    local eff, from = {}, {}
    if type(store) ~= "table" or not S.IsKey(key) or not S.MineOn(key) then return eff, from end
    opts = opts or {}
    local bs = {}
    for b, row in pairs(store) do if type(b) == "number" and type(row) == "table" then bs[#bs + 1] = b end end
    table.sort(bs)
    local used = {}
    for i, k in ipairs(S.Kin(key, opts.base)) do
        if i == 1 or S.MineOn(k) then
            for _, b in ipairs(bs) do
                local row = store[b]
                for _, slot in ipairs(slotsOf(row)) do
                    local conds = row[slot]
                    local p = type(conds) == "table" and conds[k] or nil
                    local taken = eff[b] and eff[b][slot] ~= nil
                    if i > 1 then
                        local here = type(conds) == "table" and conds[key] or nil
                        if type(here) == "table" and here.flow then taken = true end   -- (Flow's default, chosen here)
                        if opts.inherits and not opts.inherits(b, slot) then taken = true end
                    end
                    if not taken and isPin(p) then
                        local id = S.IdOf(p)
                        local twice = i > 1 and id ~= nil and id ~= "pick" and used[id]
                        if not twice and (i == 1 or not opts.castable or opts.castable(p)) then
                            eff[b], from[b] = eff[b] or {}, from[b] or {}
                            eff[b][slot], from[b][slot] = p, k
                            if id then used[id] = true end
                        end
                    end
                end
            end
        end
    end
    return eff, from
end

-------------------------------------------------------------------------------
-- Pure: the old pins, written out (0.35.910: "*|*" Always, "Cat Form|*", "*|fight")
-------------------------------------------------------------------------------
-- The old pin that held for a form and mode: form and mode, the form, the mode, always. base: the form
-- a hidden character is in (Cat Form for Prowl; nil: none), whose old pins covered being hidden.
function S.OldFor(conds, form, mode, base)
    if type(conds) ~= "table" then return nil end
    local f = form
    if form == S.STEALTH then f = base or S.NONE end
    for _, key in ipairs({ f .. "|" .. mode, f .. "|*", "*|" .. mode, "*|*" }) do
        if isPin(conds[key]) then return conds[key] end
    end
    return nil
end
local function copyPin(p)
    if p.pick then return { pick = true } end
    return p.spell and { spell = p.spell } or { item = p.item }
end
S.CopyPin = copyPin
-- Takes every key that isn't one situation out of the store, in place. -> a copy of the store as it
-- was when it had any (nil: it had none)
function S.Strip(store)
    local had, old = false, {}
    for b, row in pairs(type(store) == "table" and store or {}) do
        if type(row) == "table" then
            for slot, conds in pairs(row) do
                if type(conds) == "table" then
                    for key, pin in pairs(conds) do
                        if isPin(pin) then
                            old[b] = old[b] or {}
                            old[b][slot] = old[b][slot] or {}
                            old[b][slot][key] = copyPin(pin)
                        end
                        if not S.IsKey(key) then had = true; conds[key] = nil end
                    end
                    if not next(conds) then row[slot] = nil end
                end
            end
            if not next(row) then store[b] = nil end
        end
    end
    return had and old or nil
end
-- Writes the old pins into each situation of forms not seen yet, where you chose nothing since.
-- seen: { [form] = true }, marked. -> how many presses were written
function S.Adopt(store, old, seen, forms, base)
    local n = 0
    for _, form in ipairs(forms or {}) do
        if not seen[form] then
            seen[form] = true
            for b, row in pairs(type(old) == "table" and old or {}) do
                for slot, conds in pairs(type(row) == "table" and row or {}) do
                    for _, mode in ipairs(S.MODES) do
                        local pin = S.OldFor(conds, form, mode, base)
                        local key = S.Key(form, mode)
                        if pin and not (store[b] and store[b][slot] and store[b][slot][key]) then
                            store[b] = type(store[b]) == "table" and store[b] or {}
                            store[b][slot] = type(store[b][slot]) == "table" and store[b][slot] or {}
                            store[b][slot][key] = copyPin(pin)
                            n = n + 1
                        end
                    end
                end
            end
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- Pure: copy and reset
-------------------------------------------------------------------------------
-- Every press's choice in `from` becomes `to`'s (and a press with none in `from` has none in `to`).
-- pinnable(b, slot): may this press be chosen. -> how many presses `to` now has of yours
function S.Copy(store, from, to, pinnable)
    if type(store) ~= "table" or from == to or not (S.IsKey(from) and S.IsKey(to)) then return 0 end
    local n = 0
    for b, row in pairs(store) do
        if type(row) == "table" then
            for slot, conds in pairs(row) do
                if type(conds) == "table" and (not pinnable or pinnable(b, slot)) then
                    conds[to] = isPin(conds[from]) and copyPin(conds[from]) or nil
                    if conds[to] then n = n + 1 end
                    if not next(conds) then row[slot] = nil end
                end
            end
            if not next(row) then store[b] = nil end
        end
    end
    return n
end
-- Back to Flow's default: one situation (key), or every one (nil). -> how many choices went
function S.Reset(store, key)
    local n = 0
    for b, row in pairs(type(store) == "table" and store or {}) do
        if type(row) == "table" then
            for slot, conds in pairs(row) do
                if type(conds) == "table" then
                    for k in pairs(conds) do
                        if key == nil or k == key then conds[k] = nil; n = n + 1 end
                    end
                    if not next(conds) then row[slot] = nil end
                end
            end
            if not next(row) then store[b] = nil end
        end
    end
    return n
end
-- How many presses are yours in a situation.
function S.Count(store, key)
    local n = 0
    for _, row in pairs(type(store) == "table" and store or {}) do
        for _, conds in pairs(type(row) == "table" and row or {}) do
            if S.Choice(conds, key) then n = n + 1 end
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
local function roleOf(spell)
    local SR = ns.spellRoles
    return SR and SR.Of and (SR.Of(spell)) or nil
end
-- The game's bar of forms: names, in its order.
function S.Bar()
    local A, out = ns.api, {}
    local ok, list = pcall(function() return A and A.StanceSpells and A.StanceSpells() end)
    for _, s in ipairs(ok and type(list) == "table" and list or {}) do
        if s.name then out[#out + 1] = s.name end
    end
    return out
end
-- Can this character hide (knows a spell whose role is stealth)?
function S.CanHide()
    local SR, E = ns.spellRoles, ns.rotation
    if not (SR and SR.All and E and E.Knows) then return false end
    for _, r in ipairs(SR.All()) do
        if r.role == "stealth" then
            local ok, k = pcall(E.Knows, E, r.spell)
            if ok and k then return true end
        end
    end
    return false
end
-- The form a hidden character is in (the class's formKeys().stealth.form: Cat Form), or nil.
function S.StealthBase()
    local FO, E = ns.fightOrder, ns.rotation
    local ok, base = pcall(function()
        local def = FO and FO.Def and FO.Def() or nil
        local all = def and type(def.formKeys) == "function" and def.formKeys(E) or nil
        return type(all) == "table" and type(all.stealth) == "table" and all.stealth.form or nil
    end)
    return ok and type(base) == "string" and base or nil
end
function S.Forms() return S.FormsOf(S.Bar(), function(n) return roleOf(n) == "stealth" end, S.CanHide()) end
function S.Keys() return S.KeysOf(S.Forms()) end
-- -> the game's form (nil: none), hidden now
function S.Read()
    local A = ns.api
    local okF, form = pcall(function() return A and A.Form and A.Form() end)
    form = okF and type(form) == "string" and form or nil
    local okS, st = pcall(function() return IsStealthed and IsStealthed() end)
    return form, (okS and A and A.Safe and A.Safe(st) == true) or false
end
-- The situation now. fight: in one (nil: the game's word).
function S.Now(fight)
    if fight == nil then fight = InCombatLockdown() and true or false end
    local form, hidden = S.Read()
    return S.Key(S.FormKey(form, hidden), fight and "fight" or "calm")
end

-- (26.51.17) S.Effective's options for a situation in this game: the hidden form's base, button 1's key kept to
-- its own situation (it follows Flow's pick, and opens from hiding: a key spell of yours doesn't cross), and a
-- spell held from another situation only where it can be cast (Prowl chosen out of a fight isn't put on a press
-- in one).
function S.Opts(key)
    local P = ns.buttonPins
    return {
        base = S.StealthBase(),
        inherits = function(b, slot) return not (P and P.PickByDefault and P.PickByDefault(b, slot)) end,
        castable = function(p) return p.spell == nil or S.Castable(p.spell, key) end,
    }
end
-- Every press's choice in a situation (S.Effective) from the saved ones. -> eff, from
function S.Held(key, store)
    if store == nil then
        local P = ns.buttonPins
        store = P and P.Store and P.Store() or {}
    end
    return S.Effective(store, key, S.Opts(key))
end

-- The pins from before, written out for every form the bar has now (a form learned later is done when
-- it first shows). store: ButtonPins.lua's. -> how many presses were written
function S.Upgrade(store)
    if not ns.db then return 0 end
    local d = type(ns.db.buttonSit) == "table" and ns.db.buttonSit or {}
    ns.db.buttonSit = d
    d.seen = type(d.seen) == "table" and d.seen or {}
    local old = S.Strip(store)
    if old then d.old = old end   -- (kept: what a form you learn later takes, and what was there before)
    if type(d.old) ~= "table" then return 0 end
    local n = S.Adopt(store, d.old, d.seen, S.Forms(), S.StealthBase())
    if n > 0 then
        ns:Log("buttons", string.format("situations: %d press(es) of yours from before 0.35.990 written into the situations they covered", n))
    end
    return n
end

-------------------------------------------------------------------------------
-- Flow's default for a situation
-------------------------------------------------------------------------------
-- Pure: a fight layout's rows ({ [b] = { [slot] = spell } }) with the lock on the first button's key.
function S.FightRows(rows, first, lock)
    local out = {}
    for b, row in pairs(rows or {}) do
        out[b] = {}
        for slot, spell in pairs(row) do out[b][slot] = { spell = spell, kind = "damage", unit = "target" } end
    end
    if lock then
        out[first or 1] = out[first or 1] or {}
        out[first or 1].key = { spell = lock, kind = "damage", unit = "target" }
    end
    return out
end
-- Flow's default for the Fight buttons in a form (its name, "none" or "stealth"): FightOrder.lua's
-- layout by kind, the very tables the pull writes. -> { [b] = { [slot] = step } }
-- (26.53.85) Kept while nothing it goes by has changed: PullReady.lua. S.WorkOut works it out.
function S.FightDefault(form)
    if ns.pullReady then return ns.pullReady.Fight(form) end
    return S.WorkOut(form)
end
function S.WorkOut(form)
    local FO, FK, E = ns.fightOrder, ns.fightKinds, ns.rotation
    if not (FO and FK and FO.Def) then return {} end
    local def = FO.Def()
    if not def then return {} end
    local hidden = form == S.STEALTH
    local real = hidden and S.StealthBase() or (form ~= S.NONE and form or nil)
    local function knows(spell) return E.Knows and E:Knows(spell) or false end
    local rare = ns.buttonPlan and ns.buttonPlan.UTILITY or nil
    local buttons = FO.FightButtons()
    local lock = FO.LockOf(def, nil, FO.Order(def, { form = real, stealthed = hidden, knows = knows, engine = E, rare = rare }), E)
    if lock and not knows(lock) then lock = nil end
    local order = FO.Order(def, { form = real, stealthed = false, knows = knows, engine = E, rare = rare, lock = lock })
    local layout = FO.LayoutFor(order, buttons, lock, FO.MateOf(def, real, knows, E), real)
    return S.FightRows(FK.Rows(layout), buttons[1] and buttons[1].b or 1, lock)
end
-- Flow's default for every button in a situation. The one you're in: the plan itself (what the buttons
-- hold). Another: its fight layout on the Fight buttons; the other buttons (heals, cures, buffs, rest)
-- as they are now, since their jobs don't go by form. -> { [b] = { [slot] = step } }, exact (true: the
-- plan itself)
function S.Default(key)
    local BP = ns.buttonPlan
    local form, mode = S.Split(key)
    local out = {}
    local now = S.Now()
    local okP, plan = pcall(function() return BP and BP.Plan and BP.Plan(mode == "fight") end)
    for b, row in pairs(okP and type(plan) == "table" and plan or {}) do
        if type(row) == "table" then
            out[b] = {}
            for slot, step in pairs(row) do
                if type(step) == "table" and (step.spell or step.item) then out[b][slot] = step end
            end
        end
    end
    if key == now or not form then return out, true end
    local okF, fight = pcall(S.FightDefault, form)
    local FO = ns.fightOrder
    for _, fb in ipairs(FO and FO.FightButtons and FO.FightButtons() or {}) do
        local keep = out[fb.b] or {}
        out[fb.b] = {}
        -- (A healing Fight button keeps its heals on Shift and Alt: FO.Takes.)
        for slot, step in pairs(keep) do
            if fb.heals and FO.Takes and not FO.Takes(slot, true) then out[fb.b][slot] = step end
        end
        for slot, step in pairs(okF and fight[fb.b] or {}) do out[fb.b][slot] = step end
    end
    -- (26.52.117) The Heal button's key is a form's own emergency heal there (EmergencyHeals.lua).
    local EH = ns.emergencyHeals
    for b, row in pairs(EH and out or {}) do EH.RowIn(b, row, S.RealForm(form)) end
    return out, false
end

-- /flow buttons situations and the diagnostics.
function S.Lines()
    local P = ns.buttonPins
    local store = P and P.Store and P.Store() or {}
    local out = { "situation now: " .. S.Name(S.Now()) .. "  (a press casts your choice for it, else Flow's default)" }
    -- (0.35.1044) What the game itself says: a rogue's Stealth was never seen (is it a form, a stance, or neither?).
    local okR, form, hidden = pcall(S.Read)
    local okF, raw = pcall(function() return ns.api.Form() end)
    local okB, bar = pcall(function() return GetShapeshiftForm and GetShapeshiftForm() end)
    out[#out + 1] = string.format("  the game says: form %s, stealthed %s, form bar %s (read as %s)", tostring(okF and raw), tostring(okR and hidden),
        tostring(okB and ns.api.Safe(bar)), tostring(okR and form))
    for _, key in ipairs(S.Keys()) do
        local n = S.Count(store, key)
        if n > 0 then out[#out + 1] = string.format("  %s: %d press(es) of yours", S.Name(key), n) end
    end
    if #out == 1 then out[#out + 1] = "  every press in every situation is Flow's default" end
    local d = ns.db and ns.db.buttonSit
    if type(d) == "table" and type(d.old) == "table" then
        local seen = {}
        for f in pairs(type(d.seen) == "table" and d.seen or {}) do seen[#seen + 1] = S.FormName(f) end
        table.sort(seen)
        out[#out + 1] = "  pins from before 0.35.990 written out for: " .. (#seen > 0 and table.concat(seen, ", ") or "nothing yet")
    end
    return out
end

-------------------------------------------------------------------------------
-- (0.35.991) A whole situation at once, for Flow Buttons' editor
-------------------------------------------------------------------------------
-- The form the game is in for a situation's form: nil for none, the hidden one's base (Cat Form) for stealth.
function S.RealForm(form)
    if form == S.NONE or form == nil then return nil end
    if form == S.STEALTH then return S.StealthBase() end
    return form
end
-- Pure: can a spell be cast in a situation? known; needs: the forms it asks for (nil: any); abilityForm: the
-- form whose own ability it is; real: the game's form there; hidden; fight; noFight: the game refuses it in one.
function S.CastableOf(known, needs, abilityForm, real, hidden, fight, noFight, isStealth)
    if not known then return false end
    if fight and noFight then return false end
    if fight and isStealth and not hidden then return false end   -- (Prowl, Stealth: not once the fight is on)
    if abilityForm and not ns.replaced.FormIs(abilityForm, real) then return false end
    if type(needs) == "table" and #needs > 0 then
        local ok = false
        for _, f in ipairs(needs) do if f == real then ok = true end end
        if not ok then return false end
    end
    return true
end
function S.Castable(spell, key)
    local form, mode = S.Split(key)
    if not form or type(spell) ~= "string" then return true end   -- (an item, or no situation: no saying)
    local E, FS, SR, NF = ns.rotation, ns.formSpells, ns.spellRoles, ns.noFight
    local ok, res = pcall(function()
        local role, needs
        if SR and SR.Of then role, needs = SR.Of(spell) end
        local abil = FS and FS.FormAbilities and FS.FormAbilities() or {}
        return S.CastableOf(E.Knows and E:Knows(spell) or false, needs, abil[spell], S.RealForm(form), form == S.STEALTH,
            mode == "fight", NF and NF.No and NF.No(spell) or false, role == "stealth")
    end)
    return not ok or res
end
-- Pure: a list with the entries castable(entry) says yes to first, each group in its own order.
function S.CastableFirst(list, castable)
    local yes, no = {}, {}
    for _, e in ipairs(list or {}) do
        if castable(e) then yes[#yes + 1] = e else no[#no + 1] = e end
    end
    for _, e in ipairs(no) do yes[#yes + 1] = e end
    return yes, #yes - #no
end
-- Pure: a situation's table. def: Flow's default { [b] = { [slot] = step } }; store: your choices; slots;
-- count: how many buttons; pinnable(b, slot); usable(pin); opts: S.Effective's (26.51.17: a choice held from
-- another situation of the form counts as yours, with from = that situation's key).
--   -> { [b] = { [slot] = { step, mine, pick, from } } }
function S.TableOf(key, def, store, slots, count, pinnable, usable, opts)
    local out = {}
    local eff, whence = S.Effective(store, key, opts)
    for b = 1, count or 1 do
        out[b] = {}
        for _, slot in ipairs(slots or {}) do
            local pin = eff[b] and eff[b][slot] or nil
            local flow = def and def[b] and def[b][slot] or nil
            if pinnable and not pinnable(b, slot) then pin = nil end
            if pin and (pin.pick or not usable or usable(pin)) then
                local k = whence[b][slot]
                out[b][slot] = { step = pin, mine = true, pick = pin.pick or nil, from = k ~= key and k or nil }
            elseif flow ~= nil then
                out[b][slot] = { step = flow, mine = false }
            end
        end
    end
    -- (0.35.996) In one situation a spell sits on one press only: one you put somewhere leaves the press
    -- Flow's default had it on ("Faerie Fire on Alt ... showed Faerie Fire still on Ctrl too").
    local mine = {}
    for _, row in pairs(out) do
        for _, c in pairs(row) do if c.mine then mine[S.IdOf(c.step) or ""] = true end end
    end
    for _, row in pairs(out) do
        for slot, c in pairs(row) do
            if not c.mine and mine[S.IdOf(c.step) or "?"] then row[slot] = nil end
        end
    end
    -- (26.51.17) And a swap, as the pull makes it (ButtonPlan.lua BP.Allocate): what Flow had on a press you gave
    -- a spell goes to the press Flow had your spell on, when that one is free. Dash, Flow's on Alt, went to Ctrl
    -- in one situation and button 2's Ctrl + Shift in another when Faerie Fire took Alt.
    local defAt, shown = {}, {}
    for b = 1, count or 1 do
        for _, slot in ipairs(slots or {}) do
            local id = S.IdOf(def and def[b] and def[b][slot])
            if id and not defAt[id] then defAt[id] = { b = b, slot = slot } end
            local c = out[b][slot]
            if c then shown[S.IdOf(c.step) or ""] = true end
        end
    end
    for b = 1, count or 1 do
        for _, slot in ipairs(slots or {}) do
            local c = out[b][slot]
            local had = c and c.mine and def and def[b] and def[b][slot] or nil
            local hid = S.IdOf(had)
            local at = c and defAt[S.IdOf(c.step) or ""]
            if hid and not shown[hid] and at and out[at.b] and out[at.b][at.slot] == nil and not (pinnable and not pinnable(at.b, at.slot)) then
                out[at.b][at.slot] = { step = had, mine = false, swapped = true }
                shown[hid] = true
            end
        end
    end
    return out
end

-- (0.35.996) Pure: a swap, not a copy. "Putting Faerie Fire on Alt moves what was on Alt (Dash) to where Faerie
-- Fire was": no whack-a-mole. tab: the situation's table (S.TableOf); pin: the choice for press b, slot.
--   -> the choices to save, in order: { { b, slot, pin }, ... } (pin nil: Flow's default again)
function S.Swap(tab, b, slot, pin)
    local out = { { b = b, slot = slot, pin = pin } }
    local id = S.IdOf(pin)
    if not id or id == "pick" then return out end
    local here = tab and tab[b] and tab[b][slot] or nil
    if here and S.IdOf(here.step) == id then return out end   -- (it's already there)
    for ob, row in pairs(tab or {}) do
        for os, c in pairs(row) do
            if not (ob == b and os == slot) and S.IdOf(c.step) == id then
                -- What this press had goes to where the chosen one was; with nothing here, that press is Flow's again.
                local had = here and here.step or nil
                local back = had and (had.pick and { pick = true } or had.spell and { spell = had.spell } or had.item and { item = had.item }) or nil
                -- (0.35.1023) "It doesn't show that Ctrl got filled with Dash in exchange: show that as an effect of
                -- my change": the moved one remembers why (Flow Buttons draws it apart, with a note).
                if back then back.moved = { spell = pin.spell or pin.item or "Flow's pick", b = b, slot = slot } end
                out[#out + 1] = { b = ob, slot = os, pin = back }
                return out
            end
        end
    end
    return out
end
function S.Table(key)
    local P, J = ns.buttonPins, ns.buttons
    if not (P and J) then return {} end
    local form = S.Split(key)
    local real = S.RealForm(form)
    local can = P.UsableNow()
    local def = S.Default(key)
    return S.TableOf(key, def, P.Store(), P.SLOTS, J.Count(), P.Pinnable, function(pin) return can(pin, real) end, S.Opts(key))
end
