-------------------------------------------------------------------------------
-- Flow - Roles.lua
-- The roles Flow knows, in one place (26.53.179). There were eight copies of "dps, heal, tank".
--
-- "We can support boomkin too! That is like 4 different specs/ways to play for a druid."
--
-- Three roles every class is held against: damage, healing, tanking. And a fourth, `caster`: the second kind of damage of a
-- class whose two kinds wear different gear. A druid's cat wants agility, Balance wants spell power; a shaman's
-- Enhancement and Elemental the same. No other class has one: each has one kind of damage (Shadow is a priest's, Arms and
-- Fury wear the same), so its `dps` says it all. A class has the fourth role when its class data names a spec for it
-- (specs.caster, and weights.caster).
--
-- It costs nothing until it's yours (ns.roles.Judged): no score, no mark, no word, nothing kept.
--   * Judged: you play it (your talents, or "Your role"), you ticked "Keep set for" it, or named a set for it.
--   * Kept and shown: you play it or ticked it. Never ticked or unticked means no; for the other three it means yes.
-- For a fight, a group and the game it's damage like any other: ask R.IsDamage(role), or R.Fight(role) for the role a
-- fight goes by. Only gear, food and a few hand-ins tell the two apart.
-------------------------------------------------------------------------------

local _, ns = ...
local R = {}
ns.roles = R

-- In the order they're shown. The fourth comes last: a set named for two of them goes to the first.
R.LIST = { "dps", "heal", "tank", "caster" }
-- The dungeon pages' order: damage, then tank, then healer.
R.DUNGEON = { "dps", "caster", "tank", "heal" }
-- color: its name and its icon's rim. It says which spec, never better or worse (that's green, red, yellow, grey).
-- second: only for a class with a spec for it, and only when it's yours (above). words: a set with one of these in its name is its set.
R.DEF = {
    dps    = { label = "DPS", color = "ff4040", damage = true, words = { "dps", "ret", "damage" } },
    heal   = { label = "Heal", color = "40ff40", words = { "heal", "holy" } },
    tank   = { label = "Tank", color = "4090ff", words = { "tank", "prot" } },
    caster = { label = "Caster", color = "c070ff", damage = true, second = true, words = { "caster", "balance", "boomkin", "moonkin", "elemental" } },
}
ns.ROLE_COLOR, ns.ROLE_LABEL = {}, {}
local THREE = {}
for _, r in ipairs(R.LIST) do
    ns.ROLE_COLOR[r], ns.ROLE_LABEL[r] = R.DEF[r].color, R.DEF[r].label
    if not R.DEF[r].second then THREE[#THREE + 1] = r end
end

-- A role's colour as three numbers, for a rim.
function R.Rgb(role)
    local hex = ns.ROLE_COLOR[role] or "ffffff"
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- Pure: is it damage? (Your fights, your group and the game go by this.)
function R.IsDamage(role) return R.DEF[role] ~= nil and R.DEF[role].damage == true end
-- Pure: the role a fight goes by: "dps" for either kind of damage.
function R.Fight(role) return R.IsDamage(role) and "dps" or role end
-- Pure: a role that's yours only when you say so, or play it.
function R.Second(role) return R.DEF[role] ~= nil and R.DEF[role].second == true end

local function specs()
    local d = ns.ClassData and ns:ClassData()
    return d and d.specs or nil
end
-- Pure: the roles a class can choose from: the three, and the fourth when it has a spec for it. s: class data's specs.
function R.For(s) return s and s.caster and R.LIST or THREE end
-- Pure: a class's roles in the dungeon pages' order: the ones it has a spec for (nil, or none: the three). s: as R.For's
function R.InDungeon(s)
    local out = {}
    for pass = 1, 2 do
        for _, r in ipairs(R.DUNGEON) do
            if (pass == 1 and type(s) == "table" and s[r]) or (pass == 2 and not R.Second(r)) then out[#out + 1] = r end
        end
        if #out > 0 then return out end
    end
end
-- The same for your class.
function R.Mine() return R.For(specs()) end

-- Pure: is the fourth role yours? gear: ns.db.gear; role: the one you play
function R.Yours(gear, role)
    if role == "caster" then return true end
    return (gear and ((gear.keepSet and gear.keepSet.caster) or (gear.setRoles and gear.setRoles.caster)
        or (gear.mySets and gear.mySets.caster))) and true or false
end
-- The roles gear is scored for now. Asked several times for every thing in your bags: no new table, and the role you play
-- is asked for once a frame (R.Forget: it changed just now). A test may change it at any moment, so not in one.
local playedAt, played
R.gen = 0
function R.Forget() playedAt = nil; R.gen = R.gen + 1 end
function R.Now()
    if not R.aside and playedAt == GetTime() then
        if not played then return THREE end
        return (played == "caster" or R.Yours(ns.db and ns.db.gear)) and R.LIST or THREE
    end
    local s = specs()
    playedAt, played = GetTime(), s and s.caster and (ns:LevelingRole() or "") or false
    return played and R.Yours(ns.db and ns.db.gear, played) and R.LIST or THREE
end
-- Is this one scored now?
function R.Judged(role) return not R.Second(role) or R.Now() == R.LIST end
-- Does it get a mark, a word, a place in a list? (Scored for a set you named but don't keep: no.)
function R.Shown(role)
    return not R.Second(role) or (R.Judged(role) and ns.keepSets ~= nil and ns.keepSets.Keeps(role))
end
-- Your class's specs, without a fourth that isn't yours.
function R.Specs()
    local s = specs()
    if not (s and s.caster) or R.Shown("caster") then return s end
    local out = {}
    for r, v in pairs(s) do if r ~= "caster" then out[r] = v end end
    return out
end

-- Pure: the role a typed word means ("dps", "caster", "balance"), or nil. s: class data's specs
function R.Word(word, s)
    word = tostring(word or ""):lower()
    for _, r in ipairs(R.For(s)) do
        if word == r or (word ~= "" and s and s[r] and tostring(s[r].name):lower() == word) then return r end
    end
    return nil
end
function R.FromWord(word) return R.Word(word, specs()) end
-- "dps, heal, tank", "dps/heal/tank": your class's, for a line on what to type.
function R.Names(sep, last)
    local list = R.Mine()
    return table.concat(list, sep or "/", 1, #list - 1) .. (last or sep or "/") .. list[#list]
end

-- A test starts with three roles, whoever you are: what it knows of scores and sets is for those. One about the fourth
-- plays it or ticks it itself. (Your talents say nothing of it meanwhile: ns:TalentRole.)
local function fields()
    local g, s = ns.db and ns.db.gear or {}, ns.db and ns.db.spec
    return { { g.keepSet, "caster" }, { g.setRoles, "caster" }, { g.mySets, "caster" }, { s and s.role == "caster" and s or nil, "role" } }
end
ns:Register("testAside", "second kind of damage", {
    take = function()
        local had = {}
        for _, f in pairs(fields()) do
            if f[1] and f[1][f[2]] ~= nil then had[#had + 1] = { f[1], f[2], f[1][f[2]] }; f[1][f[2]] = nil end
        end
        R.aside = true
        R.Forget()
        return had
    end,
    back = function(had)
        R.aside = nil
        R.Forget()
        for _, h in ipairs(had or {}) do h[1][h[2]] = h[3] end
    end,
})
