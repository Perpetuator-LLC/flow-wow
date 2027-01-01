-- Fight types: what kind of fight is this right now? Rotations can use a
-- different priority list per type, and the profiler learns separately for
-- each type, because a boss fight isn't a pack of trash.
--
-- Add a type:
--   ns:Register("fightType", "key", { order = n, label = "...", match = function(info) ... end })
-- Lower order is checked first; the first match wins. "normal" is the fallback.

local _, ns = ...
local F = {}
ns.fight = F

-- Enemies near you that are in combat, counted from nameplates: how many you're fighting (you're on their threat list),
-- and how many of those are on you (threat 2 or 3). In a group the first counts what your tank holds too (26.53.84).
local function enemyPlatesInCombat()
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return 0, 0 end
    local n, onYou = 0, 0
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        -- Count only enemies fighting YOU, not ones fighting other players.
        if unit and UnitCanAttack("player", unit) and UnitAffectingCombat(unit) then
            local mine, on
            if UnitThreatSituation then
                local status = ns.api.Safe(UnitThreatSituation("player", unit))
                mine, on = status ~= nil, ns.groupFight.IsOn(status)
            else
                mine = UnitIsUnit(unit .. "target", "player")
                on = mine
            end
            if mine then n = n + 1 end
            if on then onYou = onYou + 1 end
        end
    end
    return n, onYou
end

function F:Info()
    local hasTarget = UnitExists("target") and UnitCanAttack("player", "target")
    local hitYou = ns.tracker and ns.tracker:AttackerCount() or 0
    local fighting, onYou = enemyPlatesInCombat()
    return {
        classification = hasTarget and UnitClassification("target") or nil,
        targetLevel = hasTarget and UnitLevel("target") or nil,
        playerLevel = UnitLevel("player"),
        bossFrame = UnitExists("boss1"),
        attackers = math.max(hitYou, fighting),
        onYou = math.max(hitYou, onYou),
        -- (26.53.232) Those on the one a quest has you protect: none of them is on you, and what hits several is right for them
        -- all the same (StartedLog.lua). Apart from `attackers`: nobody needs saving from them but the other.
        around = ns.startedLog.Around(),
        inGroup = IsInGroup and IsInGroup() or (GetNumPartyMembers and GetNumPartyMembers() > 0),
        inInstance = select(2, ns.inside.Where()) ~= "none",
    }
end

local sorted
local function types()
    if not sorted then
        sorted = {}
        for key, def in ns:Each("fightType") do sorted[#sorted + 1] = { key = key, def = def } end
        table.sort(sorted, function(a, b) return (a.def.order or 100) < (b.def.order or 100) end)
    end
    return sorted
end

function F:Classify(info)
    if not info then
        local ok, i = pcall(self.Info, self)
        info = ok and i or { attackers = 0 }
    end
    for _, t in ipairs(types()) do
        local ok, hit = pcall(t.def.match, info)
        if ok and hit then return t.key end
    end
    return "normal"
end

function F:Label(key)
    local def = ns:Get("fightType", key)
    return def and def.label or key
end

-- Built-in types -------------------------------------------------------------

ns:Register("fightType", "boss", {
    order = 10, label = "Boss",
    match = function(i)
        -- A skull-level elite inside a dungeon is almost always a boss; a
        -- skull-level mob out in the world is just much higher level.
        local eliteSkull = i.targetLevel == -1 and i.inInstance
            and (i.classification == "elite" or i.classification == "rareelite")
        return i.bossFrame or i.classification == "worldboss" or eliteSkull
    end,
})

ns:Register("fightType", "aoe", {
    order = 20, label = "Several enemies",
    match = function(i) return i.attackers + (i.around or 0) >= 3 end,
})

ns:Register("fightType", "elite", {
    order = 30, label = "Elite",
    match = function(i) return i.classification == "elite" or i.classification == "rareelite" end,
})

-- A mob well above you (0.35.463): not elite, but it takes far longer to kill
-- than one at your level (your hits miss and glance, it has more health).
-- F.TOUGH levels over yours, or a skull (the game hides its level: -1).
F.TOUGH = 3
function F.IsTough(targetLevel, playerLevel)
    if type(targetLevel) ~= "number" then return false end
    if targetLevel == -1 then return true end
    return type(playerLevel) == "number" and targetLevel >= playerLevel + F.TOUGH
end
ns:Register("fightType", "tough", {
    order = 35, label = "Tough mob",
    match = function(i) return F.IsTough(i.targetLevel, i.playerLevel) end,
})

-- "If we can tell it's going to be a longer fight ..." (0.35.463). What Flow
-- can see before the pull: a boss, an elite, a mob well above you. A class
-- gives those their own order (def.priorities.boss / elite / tough); several
-- enemies ("aoe") is its own kind. Pure.
F.LONG = { boss = true, elite = true, tough = true }
function F.IsLong(key) return F.LONG[key or ""] == true end

ns:Register("fightType", "normal", {
    order = 1000, label = "Normal mob",
    match = function() return true end,
})
