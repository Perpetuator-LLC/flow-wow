-------------------------------------------------------------------------------
-- Flow - PlateMissing.lua
-- (26.53.263) Somebody you target or point at has no nameplate, or one that shows nothing: why? Only a record for the diagnostics ("---
-- nameplates"); it changes nothing on the screen. First for mobs that sneak (26.53.253), since then for players too: "I'm sitting next to some Alliance and they have
-- no nameplate", while the combat log had hostile players all round.
--
--   your target         a mob without a health bar; a player without a nameplate, or with one that can't be seen
--   whom you point at   players only
--   the other side      always noted, whatever there is: does the game give them a nameplate, and what did Flow make of it?
--
-- (26.53.288) ANSWERED for the other side: a player who isn't flagged for PvP is neither an enemy nor a friend to the game (you can't attack each other), and gets no
-- nameplate. None of this client's settings is for them (read in the client itself, January 2027; docs/ARCHITECTURE.md has the list). The record stays: should the game
-- hand one out after all, M.sides counts "a player of the other side, not flagged".
--
-- The last M.KEEP are saved (plateOwn.noBar). NEVER A PLAYER'S NAME: a player is "a player of the other side", and nothing else tells them apart.
-- M.sides counts the players' nameplates the game handed out, by side and by what Flow took them for.
-- An error in here is the extra "record" (O.EXTRAS, PlateOwn.lua): the record alone goes off.
-------------------------------------------------------------------------------

local _, ns = ...
local M = {}
ns.plateMissing = M
local A, O = ns.api, ns.plateOwn
M.KEEP, M.AGAIN = 10, 20          -- how many; how many seconds before the same one is noted again
M.sides = {}

local function yes(v, unknown) return ns.rotation.Yes(v, unknown) end
local function asked(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return A.Safe(v) end
end
local function says(v) if v == nil then return "hidden" end return v and "yes" or "no" end

-- The game's calls, by themselves (a self-test stands in for these).
function M.Alive(unit) return yes(UnitExists(unit), false) and not yes(UnitIsDead(unit), false) end
-- (The same one again? Only ever compared, in this session.)
function M.Id(unit) return A.Safe(UnitGUID(unit)) end
-- What there is to know of anybody. side: of a player, "own", "other" or "hidden".
function M.Facts(unit)
    local k, e = O.Facts(unit), {}
    e.player, e.owned, e.me = k.player, k.owned, k.me
    e.attack, e.feels, e.wanted = k.attack, k.feels, k.wanted or nil
    if k.player then
        local mine, its = O.SideOf("player"), O.SideOf(unit)
        e.side = not (mine and its) and "hidden" or mine == its and "own" or "other"
        e.attacks, e.pvp = yes(UnitCanAttack(unit, "player"), nil), yes(UnitIsPVP(unit), nil)
    end
    e.fight = yes(UnitAffectingCombat(unit), nil)
    e.near = (ns.howNear.Within(unit, ns.howNear.TWENTY_EIGHT))
    e.seen = asked(UnitIsVisible, unit)
    return e
end
-- Which nameplates the game's settings show now.
function M.Settings()
    local F, all = ns.friendPlates, O.Setting("nameplateShowAll")
    return string.format("always %s, enemies %s, friendly players %s, friendly people %s, name only %s", tostring(all or "none"), tostring(O.Setting("nameplateShowEnemies") or "none"),
        says(F.On("players")), says(F.On("people")), tostring(O.Setting(O.NAME_ONLY) or "none"))
end
-- What shows of a nameplate. rec: Flow's drawing on it, if there's one. -> can it be seen (nil: can't be told), and that in words
function M.Shows(plate, rec)
    if not plate then return false, "the game gives it no nameplate" end
    local f = rec and rec.f or plate.UnitFrame
    if type(f) ~= "table" then return nil, "the game's own, whose frame Flow can't find" end
    local shown, alpha = asked(f.IsVisible, f), tonumber(asked(f.GetEffectiveAlpha, f))
    local words = rec and "Flow's, taken for " .. tostring(rec.kind) .. (rec.f.has.bare and ", its name alone" or ", with a health bar")
        or "the game's own (" .. tostring(select(2, O.Whose(O.Facts(rec and rec.unit or M.unit or "target"), O.Everyone())) or (O.On() and "Flow hasn't drawn it" or "Flow's are off")) .. ")"
    local bar
    if not rec and type(f.HealthBarsContainer) == "table" then bar = tonumber(asked(f.HealthBarsContainer.GetAlpha, f.HealthBarsContainer)) end
    words = words .. string.format(", shown %s, strength %s%s", says(shown), alpha and string.format("%.2f", alpha) or "hidden", bar and string.format(", its health bar %.2f", bar) or "")
    if shown == false or alpha and alpha < 0.05 or bar and bar < 0.05 then return false, words end
    return shown, words
end

-- Pure: who it is, in words. Never a player's name.
M.SIDES = { own = "a player of your side", other = "a player of the other side", hidden = "a player whose side the game hides" }
function M.Who(e)
    if not e.player then return tostring(e.name) end
    return (M.SIDES[e.side] or M.SIDES.hidden) .. (e.pvp == nil and ", flagged: hidden" or e.pvp and ", flagged for PvP" or ", not flagged")
end
-- Pure: one in words.
function M.Words(e)
    local out = string.format("%s %s%s: %s; can you attack it: %s%s, its reaction to you: %s, in a fight: %s, near: %s, in sight: %s", tostring(e.at), e.pointed and "pointed at " or "", M.Who(e), tostring(e.how),
        says(e.attack), e.player and ", can it attack you: " .. says(e.attacks) or "", e.feels and tostring(e.feels) or "hidden", says(e.fight), says(e.near), says(e.seen))
    if e.wanted then out = out .. ", a quest of yours wants it killed" end
    if e.came then out = out .. string.format("; a nameplate came %.0f s later", e.came) end
    return out .. "; the game's nameplates: " .. tostring(e.set)
end
-- Pure: is it worth a line? shows: M.Shows' first answer; bare: Flow has its name alone there.
function M.Worth(e, shows, bare, pointed)
    if e.me or e.owned then return false end
    if e.player then return e.side ~= "own" or shows == false end
    if pointed then return false end
    -- (A mob: no health bar on it. Somebody of the town has none, as it should be.)
    if shows and not bare then return false end
    return not ((e.feels or 0) >= 5 and not e.attack)
end

local last, lastAt, lastId = nil, nil, nil
local noted = {}                   -- [who] = when, in this session
function M.Look(unit, pointed)
    if unit == "target" then last = nil end
    if not O.On() or not M.Alive(unit) then return end
    local e = M.Facts(unit)
    if pointed and not e.player then return end
    local plate = O.PlateOf(unit)
    local rec = plate and O._mine[plate] or nil
    M.unit = unit
    local shows, how = M.Shows(plate, rec)
    if not M.Worth(e, shows, rec and rec.f.has.bare or false, pointed) then return end
    local now, id = GetTime(), M.Id(unit)
    if id and pointed and noted[id] and now - noted[id] < M.AGAIN then return end
    if id then noted[id] = now end
    e.at, e.how, e.set, e.pointed, e.plate = date and date("%d %b %H:%M:%S") or "?", how, M.Settings(), pointed or nil, plate and true or false
    if not e.player then e.name = A.Safe(O.NameOf(unit)) or "a name the game hides" end
    local list = ns.db.plateOwn.noBar or {}
    ns.db.plateOwn.noBar = list
    for i = #list, 1, -1 do if not list[i].how then table.remove(list, i) end end        -- (as they were kept before 26.53.263)
    table.insert(list, 1, e)
    list[M.KEEP + 1] = nil
    if unit == "target" then last, lastAt, lastId = e, now, id end
end
-- A nameplate came up. Whose, for the count; and your target's, that had none?
function M.Count(unit, kind)
    local e = M.Facts(unit)
    if e.player and not e.me then
        local who = M.Who(e) .. (kind and ", taken for " .. tostring(kind) or ", left to the game")
        M.sides[who] = (M.sides[who] or 0) + 1
    end
    if last and not last.plate and not last.came and lastId and M.Id(unit) == lastId then last.came = GetTime() - lastAt end
end

function M.Lines()
    local list, whos = ns.db.plateOwn.noBar or {}, {}
    for who in pairs(M.sides) do whos[#whos + 1] = who end
    table.sort(whos)
    for i, who in ipairs(whos) do whos[i] = who .. " " .. M.sides[who] end
    local out = { "  players' nameplates the game handed out: " .. (#whos == 0 and "none yet" or table.concat(whos, "; ")), "  who you targeted or pointed at without one, and everybody of the other side: " }
    local n = 0
    for _, e in ipairs(list) do if e.how then n = n + 1; out[#out + 1] = "    " .. M.Words(e) end end
    if n == 0 then out[2] = out[2] .. "none" end
    out[#out + 1] = "  which the game's settings show: " .. M.Settings()
    return out
end

ns:On("PLAYER_TARGET_CHANGED", function() O.Extra("record", M.Look, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() O.Extra("record", M.Look, "mouseover", true) end)
ns:Register("testAside", "nameplates missing", { of = function() return M end, keep = { "sides" }, start = function(t) t.sides = {} end })
