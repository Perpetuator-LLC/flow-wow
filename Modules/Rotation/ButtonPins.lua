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
-- (0.35.990) One rule now: a press casts your choice for the situation you're in (the form, and in a
-- fight or out: Situations.lua), else Flow's default. The wider pins (Always, a form in any situation,
-- a situation in any form) were written out into each situation they covered, once.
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
-- Pure: what a condition is called: "Cat Form, in a fight" (a situation: Situations.lua); for the wider
-- ones from before 0.35.990: "Always", "In a fight", "Cat Form".
function P.CondName(key)
    local S = ns.situations
    if S and S.IsKey(key) then return S.Name(key) end
    local f, s = P.Split(key)
    local fw = f == "none" and "No form" or f
    local sw = s and P.SIT_WORDS[s] or s
    if fw and sw then return fw .. ", " .. sw end
    if fw then return fw end
    if sw then return (sw:gsub("^%l", string.upper)) end
    return "Always"
end
-- Pure: the one condition that holds in a form (its name, "stealth"; nil: none) and situation. (0.35.990:
-- it was four, most specific first: form and situation, the form, the situation, always. Now a press is
-- your choice for the situation you're in, else Flow's default: Situations.lua.)
function P.Order(form, sit)
    return { P.Key(form or "none", sit or "calm") }
end
function P.IsPin(p) return type(p) == "table" and (p.spell ~= nil or p.item ~= nil or p.pick == true) end
-- Pure: the pin that wins. conds: { [key] = pin }; usable(pin) -> bool (nil: any pin will do).
-- -> pin, its key (nil: Flow's choice)
function P.Resolve(conds, form, sit, usable)
    if type(conds) ~= "table" then return nil end
    for _, key in ipairs(P.Order(form, sit)) do
        local pin = conds[key]
        -- (0.35.996: none while the situation is set to "Use Flow's choices"; "follow Flow's pick" is always usable)
        local S = ns.situations
        if S and S.MineOn and not S.MineOn(key) then pin = nil end
        if P.IsPin(pin) and (pin.pick or not usable or usable(pin)) then return pin, key end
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

-- (26.51.17) One time, a player's own layout, asked for in words: "I'd like to see Dash move to Ctrl + Shift in my
-- button 1, and then my Feral Charge should move to Ctrl. And Alt for Faerie Fire is pretty good." Only where this
-- character already gave button 1's Alt Faerie Fire for Cat Form in a fight (that player's own choice), and only
-- on a press with nothing of theirs for it; written as their choices, so Flow Buttons shows and changes them.
-- Each holds in all of Cat Form's situations (S.Effective). -> how many presses it set
P.ONCE_CAT = "26.51.17 cat presses"
P.CAT_PRESSES = { { slot = "ctrl", spell = "Feral Charge (Cat)" }, { slot = "more", spell = "Dash" } }
function P.CatPresses(s)
    local key = "Cat Form|fight"
    local row = type(s) == "table" and s[1] or nil
    local alt = type(row) == "table" and type(row.alt) == "table" and row.alt[key] or nil
    if not (type(alt) == "table" and alt.spell == "Faerie Fire") then return 0 end
    local n = 0
    for _, e in ipairs(P.CAT_PRESSES) do
        row[e.slot] = type(row[e.slot]) == "table" and row[e.slot] or {}
        if not P.IsPin(row[e.slot][key]) then
            -- (One press per spell in a situation: off any other press of yours for it, as P.Set does.)
            for _, r in pairs(s) do
                for _, conds in pairs(type(r) == "table" and r or {}) do
                    local p = type(conds) == "table" and conds[key]
                    if type(p) == "table" and p.spell == e.spell then conds[key] = nil end
                end
            end
            row[e.slot][key] = { spell = e.spell }
            n = n + 1
        end
    end
    return n
end
-- Runs the one-time changes not yet run for this character. done: its { [name] = true }, marked. -> how many presses
function P.RunOnce(s, done)
    if type(done) ~= "table" or done[P.ONCE_CAT] then return 0 end
    done[P.ONCE_CAT] = true
    return P.CatPresses(s)
end
ns:PerCharacter("buttonsOnce")

local migrated
local function store()
    if not ns.db then return {} end
    if type(ns.db.buttonPins) ~= "table" then ns.db.buttonPins = {} end
    local s = ns.db.buttonPins
    if s ~= migrated then
        local n = P.Migrate(s)
        if n > 0 then ns:Log("buttons", string.format("pins: %d from before 0.35.910 kept as 'Always'", n)) end
        migrated = s
        -- (0.35.990) Then every wider pin is written into the situations it covered, once (Situations.lua).
        if ns.situations then pcall(ns.situations.Upgrade, s) end
    end
    -- (26.51.17) The one-time changes, on the character's own presses (never on a self-test's: they wait for its end).
    local once = ns.db.buttonsOnce
    if not (type(once) == "table" and once[P.ONCE_CAT]) and not (ns.tests and ns.tests.running) then
        if type(once) ~= "table" then once = {}; ns.db.buttonsOnce = once end
        local okO, m = pcall(P.RunOnce, s, once)
        if okO and (m or 0) > 0 then
            if BP.Invalidate then BP.Invalidate() end
            ns:Log("buttons", string.format("pins: %d press(es) set once, as asked (button 1 in Cat Form: Ctrl Feral Charge, Ctrl + Shift Dash)", m))
        end
    end
    return s
end
P.Store = store
-- The situation now, as a condition's key (nil cond everywhere below means this one).
local function nowKey(fight)
    local S = ns.situations
    return S and S.Now(fight) or P.Key("none", fight and "fight" or "calm")
end
-- A form the bar shows for the first time (learned, or the bar loaded late): its old pins are written out. What you
-- chose for a spell or form that another has taken the place of goes to that one first (Replaced.lua).
local function adoptForms()
    if not (ns.db and ns.situations and type(ns.db.buttonPins) == "table") then return end
    local okM, moved = pcall(ns.replaced.MoveChoices, store())
    moved = okM and moved or 0
    local ok, n = pcall(ns.situations.Upgrade, store())
    if ok and (n or 0) > 0 or moved > 0 then BP.Invalidate() end
    if moved > 0 then P.Changed() end
end
ns:On("PLAYER_ENTERING_WORLD", function() ns.perf.After(1, adoptForms) end)
ns:On("SPELLS_CHANGED", adoptForms)
-- Pure: can this press be given a spell? Every one (0.35.996: button 1's key too. It follows Flow's pick
-- unless you give it a spell, and any other press can be told to follow it: P.FollowsPick).
function P.Pinnable(b, slot) return b ~= nil and slot ~= nil end
-- Pure: is this press's default "Flow's pick" (your rotation, your route, resting)? Button 1's key.
function P.PickByDefault(b, slot) return b == 1 and slot == "key" end
-- Every condition's pin on button b's press: { [cond] = pin }, or nil.
-- Pure (0.35.1023): the note on a press a swap filled. moved: { spell, b, slot }, the choice that moved it;
-- b: this press's button. "Moved here when you put Faerie Fire on Alt" (on another button: "on button 2's Alt").
function P.MovedNote(moved, b, names, buttonName)
    if type(moved) ~= "table" or not moved.spell then return nil end
    local press = (names and names[moved.slot]) or tostring(moved.slot)
    if moved.b ~= b then press = (buttonName and buttonName(moved.b) or ("button " .. tostring(moved.b))) .. "'s " .. press end
    return string.format("Moved here when you put %s on %s", tostring(moved.spell), press)
end
-- The moved mark on a press for one situation, or nil.
function P.MovedOf(b, slot, cond)
    local c = P.Conds(b, slot)
    local pin = c and cond and c[cond]
    return type(pin) == "table" and pin.moved or nil
end
function P.Conds(b, slot)
    local row = store()[b]
    local c = type(row) == "table" and row[slot] or nil
    return type(c) == "table" and next(c) and c or nil
end
-- The pin on button b's press for one situation (nil: the one you're in), or nil: { spell = name } or { item = "item:123" }.
function P.Of(b, slot, cond)
    local c = P.Conds(b, slot)
    local p = c and c[cond or nowKey()]
    return P.IsPin(p) and p or nil
end
-- Gives the press a spell or item for a situation (nil: the one you're in; pin nil: Flow's default again).
-- In a fight too (26.51.47): it is saved now; the buttons cast it once the game lets them change (P.Changed). -> true when it changed
function P.Set(b, slot, pin, cond)
    if not P.Pinnable(b, slot) then return false end
    cond = cond or nowKey()
    if ns.situations and not ns.situations.IsKey(cond) then return false end   -- (one situation, never a wider condition)
    local s = store()
    s[b] = type(s[b]) == "table" and s[b] or {}
    s[b][slot] = type(s[b][slot]) == "table" and s[b][slot] or {}
    -- (Flow's pick on the press that follows it anyway is no choice at all.)
    if pin and pin.pick and P.PickByDefault(b, slot) then pin = nil end
    if pin then
        -- (Never on two presses for one condition: the same spell given to another press for it leaves
        -- that one. Another condition may have it on another press: that's another layout.)
        local idOf = ns.situations and ns.situations.IdOf or BP.Id
        local id = idOf(pin)
        for ob, row in pairs(s) do
            for os, conds in pairs(type(row) == "table" and row or {}) do
                local p = type(conds) == "table" and conds[cond]
                if p and id ~= nil and idOf(p) == id and not (ob == b and os == slot) then conds[cond] = nil end
            end
        end
        s[b][slot][cond] = (pin.pick and { pick = true }) or (pin.spell and { spell = pin.spell }) or { item = pin.item }
        -- (0.35.1023) Moved here by a swap: why, kept with it (P.MovedNote). A choice made on this press itself has none.
        local m = pin.moved
        if type(m) == "table" and m.spell and m.b and m.slot then
            s[b][slot][cond].moved = { spell = tostring(m.spell), b = tonumber(m.b), slot = tostring(m.slot) }
        end
    else
        s[b][slot][cond] = nil
        -- (26.51.17) A choice for this press in another situation of the form would hold here (S.Effective):
        -- "Flow's default" chosen here is kept as such, so it stays Flow's here.
        local S = ns.situations
        local okH, eff = pcall(function() return S and S.Held and (S.Held(cond, s)) end)
        if okH and type(eff) == "table" and eff[b] and eff[b][slot] then s[b][slot][cond] = { flow = true } end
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
        pin and tostring(pin.spell or pin.item or "Flow's pick") or "Flow's choice"))
    return true
end
-- (0.35.996) Chooses a press's spell the way the editor does: a swap. What the press had goes to the press
-- the chosen spell was on, in that situation (Situations.lua S.Swap). -> true when it changed, how many presses
function P.Choose(b, slot, pin, cond)
    local S = ns.situations
    cond = cond or nowKey()
    if not (S and pin) then return P.Set(b, slot, pin, cond), 1 end
    local okT, tab = pcall(S.Table, cond)
    local sets = S.Swap(okT and tab or nil, b, slot, pin)
    local any = false
    for _, e in ipairs(sets) do
        if P.Set(e.b, e.slot, e.pin, cond) then any = true end
    end
    -- (0.35.1023) The swap's other half, said in Flow Buttons: "Dash moved to Ctrl when you put Faerie Fire on Alt".
    local other = sets[2]
    if any and other and other.pin and other.pin.moved then
        local V = ns.buttonsView
        local what = P.Name and P.Name(other.pin) or tostring(other.pin.spell or other.pin.item)
        local note = P.MovedNote(other.pin.moved, other.b, P.NAMES, V and V.Title)
        P.lastMoved = string.format("%s: %s (blue edge).", what, note and note:gsub("^M", "m") or "moved")
        if V and V.Say then pcall(V.Say, P.lastMoved) end
    end
    return any, #sets
end
-- (0.35.996) Button 1's key, given a spell of yours for the situation you're in: the step it casts (nil: it
-- follows Flow's pick). fight: at the pull.
function P.KeyStep(fight)
    if not (ns.db and type(ns.db.buttonPins) == "table" and type(ns.db.buttonPins[1]) == "table") then return nil end
    local conds = store()[1] and store()[1].key
    if type(conds) ~= "table" then return nil end
    local key = nowKey(fight and true or false)
    local S = ns.situations
    local pin = conds[key]
    if S and S.MineOn and not S.MineOn(key) then pin = nil end
    if not P.IsPin(pin) or pin.pick then return nil end
    if not P.UsableNow()(pin, P.FormNow()) then return nil end
    local A = ns.api
    return P.StepFor(pin, nil, E.Definition and E:Definition(), pin.spell and A.Harmful and A.Harmful(pin.spell) or nil)
end
-- This press back to Flow's choice in every condition.
function P.ClearPress(b, slot)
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
    if not ns.db then return false end
    ns.db.buttonPins = {}
    BP.Invalidate()
    return true
end
-- Has button b a pin that names a form? (The form handler is set up for one: Cast.lua C.SetFormKeys.)
function P.HasFormPins(b)
    local row = store()[b]
    for _, conds in pairs(type(row) == "table" and row or {}) do
        for key in pairs(type(conds) == "table" and conds or {}) do
            local f = P.Split(key)
            if f and f ~= "none" then return true end
        end
    end
    return false
end

-- Pure: can a pinned spell be cast now? known(spell); abilityForm: the form whose own ability it is (nil:
-- anyone's); form: the one you're in (nil: none). An item: count(item) > 0.
function P.Usable(pin, known, abilityForm, form, count)
    if type(pin) ~= "table" then return false end
    if pin.pick then return true end   -- (0.35.996: "follow Flow's pick" needs nothing known)
    if pin.item then return count ~= nil and (count(pin.item) or 0) > 0 end
    if not (pin.spell and known(pin.spell)) then return false end
    if abilityForm and not ns.replaced.FormIs(abilityForm, form) then return false end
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
function BP.PinsNow(cands, fight, keyStep)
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
    -- (0.35.990) The situation's form: hidden (Prowl, Stealth) is its own.
    local S = ns.situations
    local sitForm = form
    if S then
        local f, hidden = S.Read()
        sitForm = S.FormKey(f, hidden)
    end
    -- (26.51.17) Each press's choice for the situation, yours there or held from the form's others (S.Held).
    local eff
    if S and S.Held then eff = S.Held(S.Key(sitForm, sit), s) end
    local out = {}
    for b, row in pairs(eff or s) do
        if type(b) == "number" and b <= count and type(row) == "table" then
            for slot, conds in pairs(row) do
                -- (0.35.996: button 1's key is set where the key is: P.KeyStep, Display.lua and the pull.)
                local pin
                if eff then
                    pin = conds
                    if P.PickByDefault(b, slot) or not (pin.pick or usable(pin)) then pin = nil end
                else
                    pin = not P.PickByDefault(b, slot) and P.Resolve(conds, sitForm, sit, usable) or nil
                end
                if pin and pin.pick then
                    -- This press follows Flow's pick: what button 1's key would cast now.
                    if type(keyStep) == "table" and (keyStep.spell or keyStep.item) then
                        local copy = {}
                        for k, v in pairs(keyStep) do copy[k] = v end
                        copy.pinned, copy.followsPick = true, true
                        out[b] = out[b] or {}
                        out[b][slot] = copy
                    end
                elseif pin then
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
-- state that the class's list gave it, and (26.51.17) what that press had takes the press your spell left: a swap,
-- as the pull makes it. A press's choice holds in every situation of its form (Situations.lua S.Effective): hidden
-- in Cat Form takes Cat Form's, unless you chose for hidden yourself. castable(pin, key): can a choice held from
-- another situation be cast in this one (nil: any). -> how many presses it set
function P.Overlay(plan, forms, row, slots, usable, maxState, stealthState, castable)
    if type(plan) ~= "table" or type(row) ~= "table" then return 0 end
    local S = ns.situations
    local states, base = { { i = 0 } }, nil
    for _, f in ipairs(forms or {}) do
        if f.index and f.index <= (maxState or 8) then
            states[#states + 1] = { i = f.index, form = f.name }
            -- (0.35.990: hidden in that form is its own situation, "stealth")
            if stealthState and plan.stealthForm == f.index then
                states[#states + 1] = { i = stealthState, form = f.name, key = "stealth" }
                base = f.name
            end
        end
    end
    local n = 0
    for _, st in ipairs(states) do
        local mine = {}
        local function can(p) return usable == nil or usable(p, st.form) end
        local key = P.Key(st.key or st.form or "none", "fight")
        -- (0.35.996) The key itself, when you gave it a spell for that form in a fight (its own situation only).
        local kp = P.Resolve(row.key, st.key or st.form, "fight", can)
        if kp and kp.spell then
            local e = plan[st.i] or {}
            plan[st.i] = e
            for _, o in ipairs(slots or {}) do if e[o] == kp.spell then e[o] = nil end end
            e.key = kp.spell
            n = n + 1
        end
        local eff = S and S.Effective({ [1] = row }, key, { base = base,
            inherits = function(_, slot) return slot ~= "key" end,
            castable = castable and function(p) return castable(p, key) end or nil })
        for _, slot in ipairs(slots or {}) do
            local pin
            if eff then
                pin = eff[1] and eff[1][slot] or nil
                if pin and not can(pin) then pin = nil end
            else
                pin = P.Resolve(row[slot], st.key or st.form, "fight", can)
            end
            if pin and pin.spell then
                local e = plan[st.i] or {}
                plan[st.i] = e
                local had, left = e[slot], nil
                for _, o in ipairs(slots) do
                    if o ~= slot and not mine[o] and e[o] == pin.spell then e[o], left = nil, o end
                end
                e[slot], mine[slot] = pin.spell, true
                -- (26.51.17) The swap: Dash, the class's on Alt, goes to Ctrl where Faerie Fire was, not away.
                if had and had ~= pin.spell and left and e[left] == nil and e.key ~= had then
                    local elsewhere = false
                    for _, o in ipairs(slots) do if e[o] == had then elsewhere = true end end
                    if not elsewhere then e[left] = had end
                end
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
    if s.pick then return "Flow's pick" end
    if s.spell then return s.spell end
    local id = s.item and tonumber(tostring(s.item):match("(%d+)"))
    local name = id and ns.api.ItemInfo and select(1, ns.api.ItemInfo(id)) or nil
    return type(name) == "string" and name or (s.name or ("item " .. tostring(id)))
end
local function pressTitle(b, slot)
    local J = ns.buttons
    return string.format("%s, %s", J and J.Title and J.Title(b) or ("Button " .. b), P.NAMES[slot] or slot)
end
-- The spells for button b's press in one situation (nil: the one you're in): Flow's default, yours, then
-- every spell by section (each its own pop-out). now: what it casts now (the plan's step), or nil.
function P.MenuItems(b, slot, now, cond)
    local here = nowKey()
    cond = cond or here
    local title = pressTitle(b, slot)
    local items = { { title = true, text = title .. ": " .. P.CondName(cond) } }
    -- (26.51.17) Yours here, or held from another situation of the form (from: where you chose it).
    local pin, from = P.Held(b, slot, cond)
    if from == cond then from = nil end
    local byDefault = P.PickByDefault(b, slot)
    local PICK_TIP = "This press casts whatever Flow would have you press next: your rotation's spell, your route's thing to use, resting after a kill. "
        .. "Button 1's key does unless you give it a spell; any other press can too. In a fight it's the spell the fight was started with."
    if byDefault then
        items[#items + 1] = { text = "Follow Flow's pick" .. ((not pin and now and cond == here) and (" (now " .. P.Name(now) .. ")") or ""), radio = true, checked = pin == nil,
            tip = PICK_TIP, func = function() P.Set(b, slot, nil, cond); P.Changed() end }
    else
    items[#items + 1] = { text = "Flow's default" .. ((not pin and now and cond == here) and (": " .. P.Name(now)) or ""), radio = true, checked = pin == nil,
        tip = "What Flow gives this press in this situation: your fight spells by what they're for, else the next of the button's jobs, each spell keeping its press.",
        func = function() P.Set(b, slot, nil, cond); P.Changed() end }
    items[#items + 1] = { text = "Follow Flow's pick", radio = true, checked = pin ~= nil and pin.pick == true,
        tip = PICK_TIP, func = function() P.Set(b, slot, { pick = true }, cond); P.Changed() end }
    end
    if pin and not pin.pick then
        items[#items + 1] = { text = "Yours: " .. P.Name(pin) .. (from and (" (from " .. P.CondName(from) .. ")") or ""), radio = true, checked = true,
            tip = (from and ("You gave this press it for " .. P.CondName(from) .. "; a press you give a spell holds in every situation of that form "
                .. "unless you choose otherwise here. ") or ("You gave this press it for " .. P.CondName(cond) .. ". "))
                .. "If it can't be cast there (a spell you forgot, an item you ran out of), Flow's default stands in." }
    end
    local okC, cands = pcall(BP.Candidates, false)
    local choices = P.Choices(okC and cands or nil)
    -- (0.35.991) The spells that can be cast in that situation first; the others after, greyed (yours to choose all the same).
    local S = ns.situations
    local function castable(c) return not (S and c.spell) or S.Castable(c.spell, cond) end
    for _, section in ipairs(P.SECTIONS) do
        local list, nYes = choices[section], nil
        if S then list, nYes = S.CastableFirst(list, castable) end
        if #list > 0 then
            items[#items + 1] = { title = true, text = section }
            for i, c in ipairs(list) do
                local id = BP.Id(c)
                local grey = nYes ~= nil and i > nYes
                items[#items + 1] = { text = grey and ("|cff808080" .. tostring(c.spell or c.name) .. "|r") or (c.spell or c.name), radio = true,
                    tip = grey and ("Not castable in " .. P.CondName(cond) .. " (another form's, or not in a fight). You can still choose it; Flow's default stands in while it can't be cast.") or nil, checked = pin ~= nil and BP.Id(pin) == id,
                    -- (0.35.996: a swap. What this press had goes to where the chosen spell was.)
                    func = function() P.Choose(b, slot, c, cond); P.Changed() end }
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
-- The situation that holds now for button b's press, and its pin (out of a fight in Flow Buttons).
-- (26.51.17) A third answer: the situation the choice is from, when it's held from another of the form.
function P.Now(b, slot, fight)
    local key = nowKey(fight and true or false)
    local pin, from = P.Held(b, slot, key)
    if not pin then return nil, key end
    if pin.pick or P.UsableNow()(pin, P.FormNow()) then return pin, key, from ~= key and from or nil end
    return nil, key
end
-- (26.51.17) The choice that holds for button b's press in a situation (nil: the one you're in): yours there, or
-- held from another situation of its form (Situations.lua S.Held; button 1's key: its own only). -> pin, the
-- situation's key it's from; nil: Flow's default
function P.Held(b, slot, cond)
    cond = cond or nowKey()
    local S = ns.situations
    if not (S and S.Held) then
        local p = P.Of(b, slot, cond)
        if p and S and S.MineOn and not S.MineOn(cond) then p = nil end
        return p, p and cond or nil
    end
    if not P.Conds(b, slot) then return nil end
    local eff, from = S.Held(cond, store())
    local p = eff[b] and eff[b][slot]
    return p, p and from[b][slot] or nil
end
-- Pure-ish: the other conditions with a pin of their own (not the one in effect, nowKey). -> n
function P.Others(b, slot, nowKey)
    local n = 0
    for key, pin in pairs(P.Conds(b, slot) or {}) do
        if key ~= nowKey and P.IsPin(pin) then n = n + 1 end
    end
    return n
end
-- After a change: Flow Buttons, the buttons themselves and the form handler show it.
function P.Changed()
    if ns.buttonsView and ns.buttonsView.Fill then pcall(ns.buttonsView.Fill, ns.buttonsView) end
    if ns.extraButtons and ns.extraButtons.Refresh then ns.AfterCombat("buttons:extra", ns.extraButtons.Refresh) end
    if ns.rotation and ns.rotation.Poke then pcall(ns.rotation.Poke) end
    if ns.cast and ns.cast.SetFormKeys then ns.AfterCombat("buttons:formKeys", ns.cast.SetFormKeys) end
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
                -- (26.51.17: "Flow's default" chosen in one situation, so the form's choice isn't held there, is listed too.)
                for key, p in pairs(conds) do if P.IsPin(p) or (type(p) == "table" and p.flow) then keys[#keys + 1] = key end end
                table.sort(keys)
                for _, key in ipairs(keys) do
                    local where = " (" .. P.CondName(key) .. ")"
                    local p = conds[key]
                    parts[#parts + 1] = string.format("button %d %s%s: %s", b, P.NAMES[slot], where, p.flow and "Flow's default (chosen there)" or P.Name(p))
                end
            end
        end
    end
    return { "presses you gave a spell (Flow Buttons): " .. (#parts > 0 and table.concat(parts, "; ") or "none, every press is Flow's choice") }
end
