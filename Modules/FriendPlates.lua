-------------------------------------------------------------------------------
-- Flow - FriendPlates.lua
-- The nameplates of those you don't fight: does the game show them? The one place that asks the game, and that switches them (26.53.192).
--
-- Older clients have one setting for all of them, nameplateShowFriends. WoW: Forever has two in its place, one for friendly players (the key
-- FRIENDNAMEPLATES, Shift-V as it comes) and one for everybody else, the people in a town (the game's options only). Six places of Flow's still
-- asked for the old one and got no answer: the nameplates a quest's NPCs need to be healed never came on, and an escort was never "not in sight".
--
--   F.On(who)        true, false, or nil: the game doesn't say
--   F.Set(who, on)   -> true: it's so now (never in a fight: the game locks them)
--   F.Off(who)       what to say while they're off and how to have them back, or nil
--
-- who: "players", or "people" (the people in a town, a quest's NPCs, an escort: nobody a player plays). On a client with one setting both are that one.
-- Everything asks here (tools\lint.ps1 refuses the settings' names elsewhere). A self-test never sees or changes yours: F.stand, empty then.
-------------------------------------------------------------------------------

local _, ns = ...
local F = {}
ns.friendPlates = F

F.BOTH = "nameplateShowFriends"
F.EACH = { players = "nameplateShowFriendlyPlayers", people = "nameplateShowFriendlyNpcs" }
F.stand = nil     -- (self-tests: { [setting] = "0" or "1" }, in place of the game's)

function F.Get(cvar)
    if F.stand then return F.stand[cvar] end
    return GetCVar and ns.api.Safe(GetCVar(cvar)) or nil
end
function F.Put(cvar, value)
    if F.stand then F.stand[cvar] = value else SetCVar(cvar, value) end
end
-- The setting this client has for them, or nil: none of these.
function F.Name(who)
    if F.Get(F.EACH.players) ~= nil then return F.EACH[who] end
    return F.Get(F.BOTH) ~= nil and F.BOTH or nil
end
function F.On(who)
    local cvar = F.Name(who)
    local v = cvar and F.Get(cvar)
    if v == nil then return nil end
    return v == "1"
end
function F.Set(who, on)
    local cvar = F.Name(who)
    if not cvar or InCombatLockdown() then return false end
    F.Put(cvar, on and "1" or "0")
    return F.On(who) == (on and true or false)
end
-- As the game comes: on or off.
function F.Default(who)
    local cvar = F.Name(who)
    return cvar ~= nil and GetCVarDefault ~= nil and GetCVarDefault(cvar) == "1"
end
-- The key that switches the players' (all of them, with one setting), in the game's words, or nil.
function F.Key()
    local key = GetBindingKey and GetBindingKey("FRIENDNAMEPLATES")
    return key and (GetBindingText and GetBindingText(key) or key) or nil
end

-- Pure: what to say of those that are off. players, people: as F.On has them; key: F.Key's; one: the client has one setting for both.
function F.Words(players, people, key, one)
    local options = "the game's options show them, under Nameplates."
    local how = key and key .. " shows them." or options
    if one then
        return (players == false or people == false) and "Friendly players and the people of your towns have no nameplates now: " .. how or nil
    end
    local out = {}
    if players == false then out[1] = "Friendly players have no nameplates now: " .. how end
    if people == false then
        out[#out + 1] = (out[1] and "The people of your towns haven't either: " or "The people of your towns have no nameplates now: ") .. options
    end
    return out[1] and table.concat(out, " ") or nil
end
-- who: nil for both.
function F.Off(who)
    local players, people
    if who ~= "people" then players = F.On("players") end
    if who ~= "players" then people = F.On("people") end
    return F.Words(players, people, F.Key(), F.Name("people") == F.BOTH)
end

ns:Register("testAside", "friendly nameplates", {
    of = function() return F end,
    keep = { "stand" },
    start = function() F.stand = {} end,
})
