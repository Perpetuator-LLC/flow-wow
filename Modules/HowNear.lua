-------------------------------------------------------------------------------
-- Flow - HowNear.lua
-- How near is somebody? The one place that asks the game (26.53.281).
--
-- In a fight the game answers that only about an enemy you can attack. About yourself, a friend, a corpse or nobody the question itself is
-- forbidden: "Flow has been blocked from an action only available to the Blizzard UI". Flow asked anyway three times over: on every cast
-- (0.35.159), in a pull request (0.35.169), and since 26.53.263 about whoever you pointed at, for a line in the diagnostics: a druid healing
-- with clicks on their own unit frame was blocked each time the mouse came to it. The rule stood in one file, and each new caller had to
-- know of it.
--
-- So everything asks here, and tools\lint.ps1 refuses the game's own call elsewhere.
--
-- (Flow calls the game through pcall, and the game can't name a function called that way: it was "UNKNOWN()" on the record. Who asked is
-- there since: BarTaint.lua, BT.Blame.)
-------------------------------------------------------------------------------

local _, ns = ...
local N = {}
ns.howNear = N

N.TEN, N.TWENTY_EIGHT = 3, 4      -- the game's numbers for about 10 yards (a duel) and 28 (to follow somebody)

-- Pure: may the game be asked now?
function N.May(fight, exists, canAttack, dead)
    if not exists then return false end
    if not fight then return true end
    return canAttack == true and not dead
end

-- The game's answers, each by itself (self-tests stand in for these, never for the game's).
function N.Fight() return InCombatLockdown() and true or false end
function N.There(unit) return ns.rotation.Yes(UnitExists(unit), false) end
function N.Enemy(unit) return ns.rotation.Yes(UnitCanAttack("player", unit), false) end
function N.Dead(unit) return ns.rotation.Yes(UnitIsDead(unit), true) end
function N.Game(unit, far)
    if not CheckInteractDistance then return false end
    return pcall(CheckInteractDistance, unit, far)
end

-- Is this one within that (N.TEN, N.TWENTY_EIGHT)? -> true, false, or nil: it may not be asked now, or the game hides it.
-- And was there an answer at all: older clients say nothing where they mean no (then: nil, true).
function N.Within(unit, far)
    if not unit then return nil, false end
    local fight = N.Fight()
    if not N.May(fight, N.There(unit), not fight or N.Enemy(unit), fight and N.Dead(unit)) then return nil, false end
    local ok, v = N.Game(unit, far)
    if not ok then return nil, false end
    if type(v) == "nil" then return nil, true end
    v = ns.api.Safe(v)
    if v == nil then return nil, false end
    return v and true or false, true
end
