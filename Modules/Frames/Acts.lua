-------------------------------------------------------------------------------
-- Flow - Frames/Acts.lua
-- (Flow Unit Frames) What you can do for somebody: "the things I buff my team with, and the things I can decurse and poison". From the
-- class's own lists (Classes/: def.dispels, def.groupBuffs), which the target button goes by too: no second list. By the spells you know now.
-------------------------------------------------------------------------------

local _, ns = ...
local AC = {}
ns.frameActs = AC

-- The lists of your class. (Not only when its rotation is in use: what removes a curse is no guess at how to fight.)
function AC.Of(class) return ns:Get("rotation", class) or {} end
function AC.Mine()
    local _, class = UnitClass("player")
    return AC.Of(class)
end
function AC.Knows(spell) return ns.rotation:Knows(spell) end
-- Pure: the kinds of debuff these spells take off, as the game names them: { Curse = true, ... }; n: how many.
function AC.Kinds(dispels, knows)
    local out, n = {}, 0
    for _, rule in ipairs(dispels or {}) do
        if knows(rule.spell) then
            for kind in pairs(rule.types) do
                if not out[kind] then out[kind] = true; n = n + 1 end
            end
        end
    end
    return out, n
end
function AC.Removes() return AC.Kinds(AC.Mine().dispels, AC.Knows) end

-------------------------------------------------------------------------------
-- (Stage b) Your buffs for others: "I can see that they have Mark of the Wild, they have thorns, and if not, then I know I got to fix that"
-------------------------------------------------------------------------------
-- Every rank of them by number: in a fight the game tells an add-on nothing of somebody's buffs, and its own container takes numbers
-- only. Read from combat logs; the class's list (def.groupBuffs) names them. One Flow meets itself is learned (AC.Learn).
AC.IDS = {
    ["Mark of the Wild"] = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 1310503, 364163 }, ["Gift of the Wild"] = { 21849, 21850 },
    ["Thorns"] = { 467, 782, 1075, 8914, 9756, 9910, 21335 },
    ["Power Word: Fortitude"] = { 1243, 1244, 1245, 2791, 10937, 10938, 23947, 23948 }, ["Prayer of Fortitude"] = { 21562, 21564 },
    ["Divine Spirit"] = { 14752, 14818, 14819, 27841 }, ["Prayer of Spirit"] = { 27681 },
    ["Arcane Intellect"] = { 1459, 1460, 1461, 10156, 10157, 13326, 364161 }, ["Arcane Brilliance"] = { 23028 },
    ["Blessing of Kings"] = { 20217 }, ["Greater Blessing of Kings"] = { 25898 },
    ["Blessing of Might"] = { 19740, 19834, 19835, 19836, 19837, 19838 }, ["Greater Blessing of Might"] = { 25782 },
    ["Blessing of Wisdom"] = { 19742, 19850, 19852, 19853, 19854 }, ["Greater Blessing of Wisdom"] = { 25894 },
}
-- Pure: what to look for on somebody: one for each buff you know, and one for all of a group of them (a paladin's blessings).
-- -> { { spell (the first you know: its picture), names = { [aura] = true }, rules = { the ones you know } } }
function AC.Spots(list, knows)
    local out, of = {}, {}
    for _, rule in ipairs(list or {}) do
        if knows(rule.spell) then
            local key = rule.group or rule.spell
            local spot = of[key]
            if not spot then
                spot = { spell = rule.spell, names = {}, rules = {} }
                of[key] = spot
                out[#out + 1] = spot
            end
            spot.rules[#spot.rules + 1] = rule
        end
    end
    -- (Another's blessing of the group counts, known to you or not.)
    for _, rule in ipairs(list or {}) do
        local spot = of[rule.group or rule.spell]
        if spot then for _, n in ipairs(rule.aura or { rule.spell }) do spot.names[n] = true end end
    end
    return out
end
-- Pure: is it one for this person? u: as the rules have it (Engine.lua, "Buffing your group")
function AC.For(spot, u)
    for _, rule in ipairs(spot.rules) do if rule.who(u) then return true end end
    return false
end
-- The numbers of these auras -> { [number] = true }. info(number) -> its name here; a number that is something else here is left out.
function AC.IdsOf(names, info, learned)
    local out = {}
    for name in pairs(names) do
        for _, id in ipairs(AC.IDS[name] or {}) do
            local is = info(id)
            if is == nil or is == name then out[id] = true end
        end
        for id in pairs(learned and learned[name] or {}) do out[id] = true end
    end
    return out
end
function AC.Learned()
    local d = ns.db and ns.db.screen
    return d and type(d.buffNumbers) == "table" and d.buffNumbers or nil
end
-- A number Flow didn't have, seen on somebody. -> true: it's new
function AC.Learn(name, id)
    if type(id) ~= "number" or AC.IdsOf({ [name] = true }, function() end, AC.Learned())[id] then return false end
    ns.db.screen = ns.db.screen or {}
    local all = AC.Learned() or {}
    ns.db.screen.buffNumbers = all
    all[name] = all[name] or {}
    all[name][id] = true
    return true
end
-- Yours now, with their numbers and pictures. Made again when you know other spells (AC.Forget).
local spots
function AC.Forget() spots = nil end
function AC.Gives()
    if not spots then
        spots = AC.Spots(AC.Mine().groupBuffs, AC.Knows)
        for _, s in ipairs(spots) do
            s.ids = AC.IdsOf(s.names, ns.api.SpellInfo, AC.Learned())
            s.icon = select(2, ns.api.SpellInfo(s.spell))
        end
    end
    return spots
end
-- What the frames go by, in one word: have your spells changed it?
function AC.Mark()
    local out = {}
    for _, s in ipairs(AC.Gives()) do
        out[#out + 1] = s.spell
        for _, r in ipairs(s.rules) do out[#out + 1] = r.spell end
    end
    local kinds = AC.Removes()
    for _, k in ipairs({ "Curse", "Disease", "Magic", "Poison" }) do if kinds[k] then out[#out + 1] = k end end
    return table.concat(out, ",")
end
-- Somebody, as the rules ask for them.
function AC.Person(unit)
    local safe = ns.api.Safe
    local _, class = UnitClass(unit)
    class = safe(class)
    local role = safe(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)) or "NONE"
    return { unit = unit, guid = safe(UnitGUID(unit)), name = safe((UnitName(unit))), class = class, kind = ns.rotation.UnitKind(class, role, safe((UnitPowerType(unit)))) }
end
