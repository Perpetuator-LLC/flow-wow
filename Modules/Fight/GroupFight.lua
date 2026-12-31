-------------------------------------------------------------------------------
-- Flow - Fight/GroupFight.lua
-- (26.53.84) Who the enemies are on when you fight in a group, for the advice that goes by it.
--
-- The Drowned City, 30 Dec 2026, a druid dealing damage in Cat Form with a paladin tanking: "Several on you: Bear Form takes
-- far less damage", 16% of all Flow showed, while the game had none of them on the druid for the whole of it ("an enemy on
-- you ~0 s"). Flow counted every enemy whose threat list you're on, and in a dungeon that's the pull. Alone it's the same as "on you";
-- in a group it isn't.
--
-- So, for every class:
--   how many are on you    alone, or while you tank, all you're fighting, as before; in a group, for anyone else, those the
--                          game says are on you (threat 2 or 3: the one thing about threat it tells in a dungeon)
--   is there a tank        someone else in the group, alive and near, by the role they chose or a druid's Bear Form. What a
--                          class advises may go by it: with one there, a damage dealer gives an enemy back, and doesn't
--                          become a second tank.
-- Nothing here runs by itself: it's asked while the engine picks your next spell, only when several are in the fight or
-- your target is on you, and an answer is good for GF.SECS.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api

local GF = {}
ns.groupFight = GF

-- Pure: the game's threat status of one enemy (0 to 3, nil: hidden, or you aren't in its fight): is it on you?
function GF.IsOn(status) return type(status) == "number" and status >= 2 end

-- Pure: how many to call "on you". fighting: all you're in a fight with; onYou: those on you (nil: not counted).
function GF.Count(fighting, onYou, inGroup, tanking)
    if inGroup and not tanking and onYou then return onYou end
    return fighting or 0
end

-- Pure: are you a tank here, or meant to be? me: ns.tankHeal.Me's. A druid who chose Tank and isn't in Bear Form yet is.
function GF.IsTank(me)
    if me.kind == "tank" then return true end
    if (me.assigned or "NONE") == "NONE" and me.role == "tank" then return true end
    return ns.tankHeal.Tank(me)
end
-- Pure: does someone of these (E.GroupUnits: alive, online and near already) tank?
function GF.HasTank(units)
    for _, u in ipairs(units or {}) do if u.kind == "tank" then return true end end
    return false
end

GF.SECS = 2      -- (the tank may die, or run out of reach)
GF.now = nil     -- { at, tanking, tanked (nil: the group not asked yet) }
local function look(def)
    local now, n = GetTime(), GF.now
    if n and now >= n.at and now - n.at < GF.SECS then return n end
    n = { at = now }
    GF.now = n
    local ok, tanking = pcall(function() return GF.IsTank(ns.tankHeal.Me(def or {})) end)
    n.tanking = ok and tanking or false
    return n
end
local function tanked(def)
    local n = look(def)
    if n.tanked == nil then
        local ok, has = pcall(function() return not n.tanking and GF.HasTank(ns.rotation.GroupUnits()) end)
        n.tanked = ok and has or false
    end
    return n.tanked
end

-- How many are on you now, for the advice against several (E:Overwhelmed). ctx: the engine's look at the fight.
function GF.OnYou(ctx, def)
    local fighting = ctx.attackers or 0
    -- (Not a fight with several, or alone: nothing to ask.)
    if not ctx.inCombat or not ctx.inGroup or fighting < (def.overwhelmedAt or ns.rotation.OVERWHELMED) then return fighting end
    return GF.Count(fighting, ctx.onYou, true, look(def).tanking)
end

-- Does somebody else hold the enemies for you?
function GF.Tanked(ctx)
    if ctx.tanked ~= nil then return ctx.tanked end   -- (one look at the fight asks once; a test says)
    ctx.tanked = ctx.inGroup and tanked(ns.rotation:Definition()) or false
    return ctx.tanked
end

-- Your target: true it's on you, false it's on somebody else, nil the game doesn't say (or you're not in its fight).
function GF.TargetOnYou()
    local status = A.Safe(UnitThreatSituation and UnitThreatSituation("player", "target"))
    if status == nil then return nil end
    return GF.IsOn(status)
end

-- Not behind it: the game said so to your last try on this target ("You must be behind your target."). Which way an enemy
-- faces can't be asked, so a spell that lands only from behind steps aside then, till you target another.
GF.notBehind = false
-- Pure: is that what the game said? said: its message (nil: hidden); own: its own text for it, in your language.
function GF.SaysBehind(said, own)
    if type(said) ~= "string" then return false end
    return said == own or said == "You must be behind your target."
end
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    if GF.SaysBehind(A.Safe(msg), _G.SPELL_FAILED_NOT_BEHIND) then GF.notBehind = true end
end)
ns:On("PLAYER_TARGET_CHANGED", function() GF.notBehind = false end)

function GF.Forget() GF.now = nil end
ns:On("GROUP_ROSTER_UPDATE", GF.Forget)
ns:On("UPDATE_SHAPESHIFT_FORM", GF.Forget)
ns:On("PLAYER_REGEN_DISABLED", GF.Forget)

ns:Register("testAside", "group fight", { of = function() return GF end, none = { "now", "notBehind" } })
