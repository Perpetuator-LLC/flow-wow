-------------------------------------------------------------------------------
-- Flow - Modules/Rotation/Reach.lua
-- Does your weapon reach the enemy you target? (26.53.100, for the swing timer: SwingEdge.lua)
--
-- No call of the game's says so to an add-on, but it says of a spell whether its target is in range, and every class has
-- spells with a weapon's reach: Attack itself, Claw, Heroic Strike. A.InRange counts "the game won't say" as in range,
-- which is right for a spell you might press and wrong here, so this one keeps the three answers apart.
--   ns.reach.Now() -> true, false, or nil (the game doesn't say)
-------------------------------------------------------------------------------

local _, ns = ...
local E, A = ns.rotation, ns.api
local R = {}
ns.reach = R

R.MELEE = 8       -- a spell that hurts and reaches no further than this has your weapon's reach (0: "melee range")
R.KEEP = 0.15     -- seconds an answer stands
R.SILENT = 2      -- seconds until it's asked again when no spell had an answer
R.ANSWERS = 2     -- spells asked when the first says no: one may be refused for another reason
R.said = { yes = 0, no = 0, unknown = 0 }   -- (the diagnostics)

-- Pure: the spells to ask, Attack first. known: { [name] = true }; info(name) -> does it hurt?, how far it reaches (nil: not said)
function R.Spells(known, info)
    local out, rest = {}, {}
    for _, name in ipairs({ "Attack", "Auto Attack" }) do if known[name] then out[#out + 1] = name end end
    for name in pairs(known) do
        if name ~= "Attack" and name ~= "Auto Attack" then
            local hurts, far = info(name)
            if hurts and far and far <= R.MELEE then rest[#rest + 1] = name end
        end
    end
    table.sort(rest)
    for _, name in ipairs(rest) do out[#out + 1] = name end
    return out
end
-- Pure: ask(spell) -> true, false, nil; near: within about ten yards? (nil: not said). One yes is enough; no is the word of
-- all asked. -> reach, the spell that said it
function R.Of(spells, ask, near)
    if near == false then return false, "the game's ten yards" end
    local no, n = nil, 0
    for _, spell in ipairs(spells) do
        local r = ask(spell)
        if r then return true, spell end
        if r == false then
            no, n = no or spell, n + 1
            if n >= R.ANSWERS then break end
        end
    end
    if no then return false, no end
    return nil
end

local function info(name)
    if A.Harmful(name) ~= true then return false end
    if not (C_Spell and C_Spell.GetSpellInfo) then return true, GetSpellInfo and A.Safe((select(6, GetSpellInfo(name)))) or nil end
    local i = C_Spell.GetSpellInfo(name)
    return true, i and A.Safe(i.maxRange) or nil
end
local spells, spellsOf
local function ask(spell) return ns.look.RangeOf(spell, "target") end
local at, is = -1, nil
function R.Now()
    if R.stand then return R.stand.reach end
    local now = GetTime()
    if now < at then return is end
    local known = E:KnownSpells()
    if spellsOf ~= known then spells, spellsOf = R.Spells(known, info), known end
    local who
    is, who = R.Of(spells, ask, E.Near("target"))
    at = now + (is == nil and R.SILENT or R.KEEP)
    if who then R.who = who end
    local word = is == nil and "unknown" or is and "yes" or "no"
    R.said[word] = R.said[word] + 1
    return is
end
function R.Forget() at = -1 end
ns:On("PLAYER_TARGET_CHANGED", R.Forget)
-- (A self-test says how far the enemy stands: { reach = true | false | nil }.)
R.stand = nil
ns:Register("testAside", "reach", { of = function() return R end, none = { "stand" } })

function R.Line()
    return string.format("  in reach, as the game says: yes %d, no %d, not said %d; last told by %s", R.said.yes, R.said.no, R.said.unknown, tostring(R.who or "nothing yet"))
end
