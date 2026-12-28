-------------------------------------------------------------------------------
-- Flow - Rotation/SteadyPress.lua
-- (26.52.115) A heal, a cure, a buff or bringing back the dead has one press, in every form, in a fight and out.
--
-- "The same buttons should be there every time": on 27 Dec 2026 Mark of the Wild was on Ctrl + Shift + F, Ctrl + F and
-- Alt + F in one evening. Each spell's press was learned once for each form (ButtonPlan.lua BP.homes), the first time
-- a plan was made there, and dealt with whatever was due at that moment first: pull with Thorns off and it had one
-- place, with a curse on you another, and a /reload dealt it all again.
--
-- A button without Fight has nothing to do with your form, so its layout is worked out once, from what doesn't change
-- from one moment to the next: your buttons' jobs, the spells you know, and whether you carry a potion. The deal is
-- the plan's own (BP.Allocate), given every spell of those jobs in a fixed order as if nothing were due. It changes
-- when you learn a spell, change a job, or first carry a potion: never with your form, a pull or a /reload.
--   * Buttons with Fight keep a layout for each form (FightOrder.lua).
--   * A press you gave a spell in Flow Buttons is yours: the spell that lives there steps aside, as before.
--   * What takes a key while it's due (a buff that's off, food) still does; the presses don't move.
--   * A spell that can't be cast now (Revive in a fight) leaves its press empty rather than lend it to another.
-------------------------------------------------------------------------------

local _, ns = ...
local BP = ns.buttonPlan

BP.POTION = "item:0"   -- (the potion's place, whichever one you carry)

-- Pure: every spell of the jobs that aren't fighting, in the one order they're dealt in, none of it due.
-- o: { quick = your quick heal, hots = {}, heals = {}, potion = bool, utility = { { spell, rare } }, res = {} (the one
-- you can cast in a fight first), cures = {}, others = { spells }, kindOf(spell) -> kind, isBuff(spell) -> bool }
function BP.SteadyCands(o)
    local out = {}
    local function add(step, kind, score, from, rare, filler)
        out[#out + 1] = { step = step, kind = kind, score = score, from = from, rare = rare or nil, filler = filler or nil }
    end
    if o.quick then add({ spell = o.quick }, "heal", 95, "quick") end
    for i, s in ipairs(o.hots or {}) do add({ spell = s }, "heal", 90 - i, "hot") end
    for i, s in ipairs(o.heals or {}) do add({ spell = s }, "heal", 85 - i, "heal") end
    -- (The first res over the potion, so it has the same press with a potion in your bags or none.)
    for i, s in ipairs(o.res or {}) do add({ spell = s }, "rez", i == 1 and 82 or 40, "rez", true) end
    if o.potion then add({ item = BP.POTION }, "emergency", 80, "potion", true) end
    for i, u in ipairs(o.utility or {}) do add({ spell = u.spell }, "utility", 74 - i, "utility", u.rare) end
    for i, s in ipairs(o.cures or {}) do add({ spell = s }, "cure", 60 - i, "cure") end
    for i, s in ipairs(o.others or {}) do
        local buff = o.isBuff and o.isBuff(s) or false
        add({ spell = s }, buff and "buff" or (o.kindOf and o.kindOf(s)) or "other", (buff and 50 or 20) - i * 0.01, buff and "buff" or "other", nil, not buff)
    end
    return out
end

-- Pure: the press each of them lives on. buttons: BP.Buttons'. -> { [id] = { b, slot, kind, steady = true } }, only
-- on buttons without Fight. (Buttons with Fight are in the deal, for the jobs they share, and take no filler.)
function BP.SteadyHomes(cands, buttons)
    local bare, fights = {}, {}
    for _, btn in ipairs(buttons or {}) do
        fights[btn.b] = btn.fights and true or false
        bare[#bare + 1] = { b = btn.b, kinds = btn.kinds, only = btn.fights or btn.only or nil, fights = btn.fights, keyHeld = btn.keyHeld }
    end
    local homes, out = {}, {}
    BP.Allocate(cands, bare, {}, homes, true)   -- (as in a fight: a buff's place is a press, never the key)
    for id, h in pairs(homes) do
        if not fights[h.b] then out[id] = { b = h.b, slot = h.slot, kind = h.kind, steady = true } end
    end
    return out
end

-- The candidates now, made again only when your spells, your class plan, your quick heal or having a potion change.
-- others: BP.OtherSpellsNow's list; classBuffs: { [spell] = true }.
local memo = {}
function BP.SteadyNow(def, others, classBuffs, quick, potion)
    potion = potion and true or false
    if memo.cands and memo.def == def and memo.others == others and memo.quick == quick and memo.potion == potion then return memo.cands end
    local E, X, A = ns.rotation, ns.actions, ns.api
    local function knows(spell) return E.Knows and E:Knows(spell) or false end
    local function known(list)
        local out = {}
        for _, s in ipairs(list or {}) do if knows(s) then out[#out + 1] = s end end
        return out
    end
    local res, cures, utility = known({ "Rebirth" }), {}, {}
    res[#res + 1] = X and X.ResSpell and X.ResSpell(select(2, UnitClass("player")), knows) or nil
    for _, d in ipairs(BP.Cures(def and def.dispels, knows, nil)) do cures[#cures + 1] = d.spell end
    local formOnly = BP.FormOnly(def)
    for _, u in ipairs(BP.UTILITY) do if knows(u.spell) and not formOnly[u.spell] then utility[#utility + 1] = u end end
    memo.def, memo.others, memo.quick, memo.potion = def, others, quick, potion
    memo.cands = BP.SteadyCands({ quick = quick, hots = known(def and def.hots), heals = known(def and def.heals), res = res, potion = potion,
        cures = cures, utility = utility, others = others, isBuff = function(s) return classBuffs and classBuffs[s] or false end,
        kindOf = function(s) return BP.OtherKind(ns.spellRoles and ns.spellRoles.Of(s) or nil, A.Harmful and A.Harmful(s) or nil, false) end })
    return memo.cands
end
-- Those candidates' homes on these buttons (kept while both stay the same).
local laid = {}
function BP.SteadyFor(cands, buttons)
    if not cands then return nil end
    local parts = {}
    for _, btn in ipairs(buttons) do
        local kinds = {}
        for k in pairs(btn.kinds or {}) do kinds[#kinds + 1] = k end
        table.sort(kinds)
        parts[#parts + 1] = btn.b .. table.concat(kinds, ",") .. (btn.only and "!" or "") .. (btn.keyHeld and "k" or "")
    end
    local sig = table.concat(parts, "|")
    if laid.cands ~= cands or laid.sig ~= sig then laid.cands, laid.sig, laid.homes = cands, sig, BP.SteadyHomes(cands, buttons) end
    return laid.homes
end

-- Pure: the homes the plan goes by, put together (changes homes and any). homes: this form's; any: what buttons
-- without Fight learned besides (one for all forms); steady: BP.SteadyFor's (nil: none); potion: the id of the one
-- you carry; fights: { [b] = true }.
function BP.HomesPut(homes, any, steady, potion, fights)
    local taken = {}
    if steady then
        for _, h in pairs(steady) do taken[h.b .. ":" .. h.slot] = true end
        for id, h in pairs(any) do if steady[id] or taken[h.b .. ":" .. h.slot] then any[id] = nil end end
    end
    for id, h in pairs(homes) do
        if h.steady or not fights[h.b] or any[id] or (steady and steady[id]) then homes[id] = nil end
    end
    for id, h in pairs(any) do homes[id] = h end
    for id, h in pairs(steady or {}) do homes[id] = h end
    if potion and steady and steady[BP.POTION] then homes[potion] = steady[BP.POTION] end
    return homes
end
-- Pure: after a plan: what a button without Fight learned holds in every form.
function BP.HomesKeep(homes, any, fights)
    for id, h in pairs(homes) do
        if not h.steady and not fights[h.b] and not any[id] then any[id] = h end
    end
end

-- What the layout was worked out from, as text, kept with each pull: only pulls with the same one are compared
-- (PressWatch.lua PW.Strays).
function BP.LayoutKey()
    return string.format("%s|%d spells|%s", laid.sig or "", #(memo.others or {}), memo.potion and "a potion" or "no potion")
end
-- The spell a press of button b is kept for, or nil (an empty place's tooltip: EmptyPress.lua).
function BP.PlaceFor(b, slot)
    for id, h in pairs(laid.homes or {}) do
        if h.b == b and h.slot == slot then return id ~= BP.POTION and id:match("^spell:(.+)$") or (id == BP.POTION and "your potion") or nil end
    end
    return nil
end
