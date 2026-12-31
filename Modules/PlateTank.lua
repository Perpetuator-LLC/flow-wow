-------------------------------------------------------------------------------
-- Flow - PlateTank.lua
-- (26.53.87) Who is the tank? The blue bar on each nameplate is this player's threat (PlateThreatBar.lua), so the
-- answer has to be right and has to stay put: a blue that jumps from one player to another says nothing.
--
--   you        while you're tanking (P.Tanking: a Tank role, Bear Form, Defensive Stance, Righteous Fury)
--   role       else whoever has the Tank role
--   form       else a druid in Bear Form or a paladin with Righteous Fury up (a warrior's stance can't be seen)
--   holds      else whoever the most mobs are on; people before pets when it's even
--   pet        else, with nobody but your pet, your pet
--
-- A change of the last three waits K.LEAD seconds (a bear who shifts out to heal itself is still the tank). Your own
-- change of form counts at once, as does a tank who dies or leaves.
-- Two with the Tank role: for each mob the one it's on, else the first (B.Read).
--
-- In a raid only you and those with the Tank role are asked about, K.RAID_TANKS of them at most: 40 players times
-- every mob in view is more than a plate is worth. With no role given out there, and not tanking yourself, the blue
-- stays away and your own bar still warns.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local K = {}
ns.plateTank = K

K.SECS, K.RAID_SECS = 1, 5      -- how long the list of who's there is good for (a change in the group asks at once)
K.LEAD = 3                      -- seconds someone else has to lead before the blue is theirs
K.RAID_TANKS = 4

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- o: { tanking = you are; units = { unit, ... } (not you); role, form, dead = { [unit] = true };
--      holds = { [unit] = how many mobs are on it }; prev = the tank until now } -> unit or nil, why
function K.Pick(o)
    if o.tanking then return "player", "you" end
    for pass = 1, 2 do
        local has = pass == 1 and o.role or o.form
        local first
        for _, u in ipairs(o.units) do
            if has[u] and not o.dead[u] then
                if u == o.prev then return u, pass == 1 and "role" or "form" end
                first = first or u
            end
        end
        if first then return first, pass == 1 and "role" or "form" end
    end
    local best, most, people = nil, 0, false
    for _, u in ipairs(o.units) do
        local n = not o.dead[u] and o.holds[u] or 0
        if not K.IsPet(u) then people = true end
        -- (Even: the one it was, then people before pets, then the first.)
        if n > most or (n == most and n > 0 and best ~= o.prev and (u == o.prev or (K.IsPet(best) and not K.IsPet(u)))) then
            best, most = u, n
        end
    end
    if best then return best, "holds" end
    if not people and o.units[1] and not o.dead[o.units[1]] then return o.units[1], "pet" end
    return nil, "nobody"
end
local PETS = { pet = true, partypet1 = true, partypet2 = true, partypet3 = true, partypet4 = true }
function K.IsPet(u) return PETS[u] == true end

-- s: { unit, why, next, since }, kept from look to look. gone: the one it was can't be it any more.
-- -> s.unit, s.why
function K.Settle(s, unit, why, gone, now)
    if unit == s.unit then
        s.why, s.next = why, nil
    elseif gone or s.unit == nil or why == "you" or why == "role" then
        s.unit, s.why, s.next = unit, why, nil
    elseif unit == nil then
        s.next = nil                 -- (nobody leads just now: it stays whose it was)
    elseif s.next ~= unit then
        s.next, s.since = unit, now
    elseif now - s.since >= K.LEAD then
        s.unit, s.why, s.next = unit, why, nil
    end
    return s.unit, s.why
end

-------------------------------------------------------------------------------
-- Who's there
-------------------------------------------------------------------------------
-- What the bars go by, one table used again and again (B.Read's o):
--   tank   you're the one meant to hold them         main    the tank's unit ("player" when it's you), or nil
--   units  who is asked about each mob besides you   tanks   those of them with the Tank role
--   raid   you're in one                             count   who the mobs are on has to be counted
--   top    the threat that fills the track (B.Top)
K.now = { tank = false, main = nil, units = {}, tanks = {}, raid = false, count = false, top = 100, holds = {} }
local pick = { units = K.now.units, role = {}, form = {}, dead = {}, holds = {} }
local settled = {}
K.settled = settled
local readAt
function K.Forget() readAt = nil end

local RAID = {}
for i = 1, 40 do RAID[i] = "raid" .. i end
local function yes(v) return ns.rotation.Yes(v, false) end
local function roleOf(u) return UnitGroupRolesAssigned and A.Safe(UnitGroupRolesAssigned(u)) or nil end
local function inForm(u)
    local _, class = UnitClass(u)
    class = A.Safe(class)
    if class == "DRUID" then return A.Safe(UnitPowerType(u)) == 1 end
    if class == "PALADIN" then return A.Buff(u, P.IsFury) and true or false end
    return false
end
local function isIn(list, u)
    for _, v in ipairs(list) do if v == u then return true end end
    return false
end
local function readGroup(raid)
    local o = K.now
    wipe(o.tanks); wipe(pick.role); wipe(pick.form)
    if raid then
        wipe(o.units)
        for i = 1, 40 do
            local u = RAID[i]
            if #o.units >= K.RAID_TANKS then break end
            if roleOf(u) == "TANK" and not yes(UnitIsUnit(u, "player")) then
                o.units[#o.units + 1] = u
                pick.role[u], o.tanks[#o.tanks + 1] = true, u
            end
        end
    else
        P.Others(o.units)
        for _, u in ipairs(o.units) do
            if not K.IsPet(u) then
                if roleOf(u) == "TANK" then pick.role[u], o.tanks[#o.tanks + 1] = true, u
                elseif inForm(u) then pick.form[u] = true end
            end
        end
    end
    local level = tonumber(A.Safe(UnitLevel("player")))
    o.top = P.bar.Top(level)
end
-- One look begins. tank: you're the one meant to hold them. -> K.now
function K.Look(tank, raid, now)
    local o = K.now
    if not readAt or raid ~= o.raid or now < readAt or now - readAt >= (raid and K.RAID_SECS or K.SECS) then
        readAt, o.raid = now, raid
        readGroup(raid)
    end
    o.tank = tank and true or false
    wipe(pick.dead)
    for _, u in ipairs(o.units) do if yes(UnitIsDeadOrGhost(u)) then pick.dead[u] = true end end
    pick.tanking, pick.prev = o.tank, settled.unit
    local gone = settled.unit == "player" and not o.tank
        or settled.unit ~= nil and settled.unit ~= "player" and (pick.dead[settled.unit] or not isIn(o.units, settled.unit))
    local unit, why = K.Pick(pick)
    o.main, K.why = K.Settle(settled, unit, why, gone, now)
    o.count = not raid and (why == "holds" or why == "nobody")
    wipe(o.holds)
    return o
end
-- And ends: who the mobs were on in it is what the next one goes by.
function K.Done()
    pick.holds, K.now.holds = K.now.holds, pick.holds
end
function K.Reset() wipe(settled); wipe(pick.holds); K.Forget() end
ns:On("GROUP_ROSTER_UPDATE", K.Forget)
ns:On("UNIT_PET", K.Forget)
ns:On("PLAYER_ROLES_ASSIGNED", K.Forget)

-- For the diagnostics (never a name).
function K.Line()
    local o = K.now
    return string.format("  the tank: %s (%s); asked about each mob besides you: %s%s", tostring(o.main or "nobody known"), tostring(K.why or "not looked yet"),
        #o.units > 0 and table.concat(o.units, " ") or "nobody", o.raid and " (a raid: the tanks only)" or "")
end
