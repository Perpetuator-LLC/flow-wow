-------------------------------------------------------------------------------
-- Flow - Nav/LookNear.lua
-- Can a press of Flow Look's key be of use here? (26.53.296)
--
-- "Why does button 4 stay active all the time?" Its key was Flow Look's, and the mob 1,296 yards away: the button with that
-- job was up for as long as there was a name to look for, wherever you were. Now it comes up for Flow Look when
--   in sight   one of them has a nameplate, is your target, under your mouse or a mark on the minimap, and a while after;
--   near       you're within L.NEAR_COME yards of one of the places the step has for it (every spot counts, so a camp that's
--              spread out is near all over). It goes at L.NEAR_GO, so standing at the edge never makes it come and go;
--   no place   Flow knows none for it, as for most names you type: it stays up, as it always was.
-- The same for the button with "Out in the world" and for Flow Look's own small button. Only what's SHOWN goes by this: the
-- key, the macro and whose key it is are as they were, near or far, in a fight and out of one.
-- Yards are from where you stand to the step's places, never to a nameplate (the game doesn't let those be measured).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

L.NEAR_COME = ns.nav.HERE_YARDS or 150   -- yards: "around you", as the Flow Tracker has it
L.NEAR_GO = L.NEAR_COME + 50             -- and this far before it goes again
L.NEAR_SEEN = 10                         -- seconds one that was in sight counts after you last saw it
L.NEAR_LOST = 10                         -- seconds the steps may be without it (they're made anew) before its place counts as unknown
L.NEAR_LOOK = 1                          -- the yards are worked out this often at most (seconds)
L.NEAR_ANY = "Flow Look has a name to look for"
L.NEAR_NONE = "Flow Look: none of those it looks for is near"

-- Pure: a whole number of yards as you'd write it ("1,296").
function L.Yards(n)
    local s = string.format("%d", math.floor((tonumber(n) or 0) + 0.5))
    local k = 1
    while k > 0 do s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2") end
    return s
end

-- Pure but for the state it keeps. st: { key, on, why, near, seenAt, noneAt }; f: {
--   key    what's looked for, as one text (other names: everything here starts over)
--   seen   the name of one in sight now, or nil
--   free   a name you gave yourself that no step has a place for
--   yards, name   the nearest place, and who it is for
--   here   you're in the dungeon the step is in
--   far    they have places, none on this continent (or outside, while you're in a dungeon)
-- } none of those: no place known. -> is it of use?, why (words that don't change as you walk: the log goes by them)
function L.NearStep(st, f, now)
    if st.key ~= f.key then
        st.key, st.on, st.why, st.near, st.seenAt, st.noneAt = f.key, false, nil, nil, nil, nil
    end
    if f.seen then st.seenAt = now end
    st.near = f.yards ~= nil and f.yards <= (st.near and L.NEAR_GO or L.NEAR_COME) or nil
    local known = f.yards ~= nil or f.far or f.here
    if known then st.noneAt = nil else st.noneAt = st.noneAt or now end
    local why
    if f.seen then why = f.seen .. " is in sight"
    elseif st.near then why = tostring(f.name) .. " is near"
    elseif f.here or f.free then why = L.NEAR_ANY
    elseif not known then
        -- (Just after a login the steps aren't made yet: as it was until then, never up for a moment and gone again.)
        if now - st.noneAt >= L.NEAR_LOST or st.on then why = L.NEAR_ANY end
    end
    if not why and st.seenAt and now - st.seenAt < L.NEAR_SEEN then why = st.why or L.NEAR_ANY end
    st.why = why and (st.on and st.why or why) or nil
    st.on = why ~= nil
    return st.on, st.why
end
-- Pure: where the nearest is, as it is this moment (the button's tip, the diagnostics): "Boulderfist Lord is 1,296 yd away".
function L.NearWords(f)
    if f.seen then return f.seen .. " is in sight" end
    if f.yards then return string.format("%s is %s yd away", tostring(f.name), L.Yards(f.yards)) end
    if f.here then return "it's in this dungeon" end
    if f.far then return tostring(f.name or "it") .. " is " .. (f.inside and "not in here" or "on another continent") end
    return "Flow knows no place for " .. tostring(f.name or "it")
end

-- Pure but for the places it's given: how far the nearest place is. steps: { { name, goal, points } } (points: nil = it has none);
-- p: where you are ({ cont, wx, wy }); paths(goal, p): yards to where it walks, or nil; inside: you're in a dungeon.
-- -> { yards, name, here, far, inside }
function L.NearPlace(steps, p, paths, inside)
    local out = {}
    for _, s in ipairs(steps) do
        if inside then
            if s.goal and s.goal.dungeonStep then out.here, out.name = true, s.name
            elseif s.points then out.far, out.inside, out.name = true, true, out.name or s.name end
        elseif p and s.points then
            local best = paths and s.goal and paths(s.goal, p) or nil
            for _, pt in ipairs(s.points) do
                if pt.wx and pt.cont == p.cont then
                    local d = A.Dist(pt.wx, pt.wy, p.wx, p.wy)
                    if not best or d < best then best = d end
                end
            end
            if best and (not out.yards or best < out.yards) then out.yards, out.name = best, s.name end
            if not best then out.far, out.name = true, out.name or s.name end
        end
    end
    if out.yards or out.here then out.far, out.inside = nil, nil end
    return out
end

-- Pure: the steps behind the names. names: what's looked for; track: what the eyes set (LookEye.lua E.Track) or nil; stepKey:
-- the key of the step Flow Look follows by itself, or nil; goals: lists of the route's steps; specOf(goal) -> { names } or nil.
-- -> { { name, goal, points } }, free (a name of yours that is nobody's on any step)
function L.NearSteps(names, track, stepKey, goals, specOf)
    local byKey, want, out = {}, {}, {}
    for _, e in ipairs(track and track.list or {}) do
        byKey[e.key] = e.names and e.names[1] or "it"
        for _, n in ipairs(e.names or {}) do want[n:lower()] = false end
    end
    if stepKey then byKey[stepKey] = names[1] end
    local typed = 0
    for _, n in ipairs(names) do
        local low = n:lower()
        if want[low] == nil and not stepKey then want[low] = { name = n }; typed = typed + 1 end
    end
    for _, list in ipairs(goals) do
        for _, g in ipairs(list) do
            local name = g.key and byKey[g.key]
            if not name and typed > 0 then
                -- (A whole name you typed that a step has too: its place is known after all.)
                local s = specOf(g)
                for _, n in ipairs(s and s.names or {}) do
                    if want[n:lower()] then name = n; if g.points and g.points[1] then want[n:lower()].placed = true end end
                end
            end
            if name then
                local pts = g.points
                out[#out + 1] = { name = name, goal = g, points = pts and #pts > 0 and pts or nil }
            end
        end
    end
    for _, n in ipairs(names) do
        local v = want[n:lower()]
        if v and not v.placed then return out, v.name end
    end
    return out, nil
end

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------
local function dead(unit)
    local ok, d = pcall(UnitIsDead, unit)
    return ok and A.Safe(d) == true
end
-- One of them in sight now -> its name, or nil. (Someone else's counts: you're where they are.)
function L.NearSeen(names, exact)
    for unit, name in pairs(L.plates) do
        if L.Match(name, names, exact) and not dead(unit) then return name end
    end
    for _, unit in ipairs({ "target", "mouseover" }) do
        local ok, name = pcall(UnitName, unit)
        name = ok and A.Safe(name) or nil
        if name and L.Match(name, names, exact) and not dead(unit) then return name end
    end
    local mark = L.markSeen   -- (the minimap's: Look.lua)
    return mark and L.Match(mark, names, exact) and mark or nil
end
local function walked(goal, p)
    local MS = ns.mobSpots
    local ok, paths = pcall(MS.PathsOf, goal)
    if not (ok and paths and #paths > 0) then return nil end
    local _, d = MS.Nearest(paths, p.wx, p.wy, p.cont)
    return d
end
-- Pure: a step an eye is on that the route hasn't at the moment (you hid it, or the steps are being made anew) keeps the places it
-- had. had: { [step's key] = the row it was }. -> what to keep for the next time
function L.NearKept(steps, had, track, stepKey)
    local now, keep = {}, {}
    for _, s in ipairs(steps) do now[s.goal.key] = s end
    local keys = { stepKey }
    for _, e in ipairs(track and track.list or {}) do keys[#keys + 1] = e.key end
    for _, k in ipairs(keys) do
        keep[k] = now[k] or had[k]
        if not now[k] and had[k] then steps[#steps + 1] = had[k] end
    end
    return keep
end
-- The places of what's looked for, and how far the nearest is from you.
function L.NearWhere(names, fromStep)
    local N, eye = ns.nav, ns.lookEye
    local track = not fromStep and eye and eye.Track() or nil
    local key
    if fromStep then
        local spec = L.StepNow()
        key = spec and spec.quest and spec.objective and (spec.quest .. ":" .. spec.objective) or "?"
    end
    local steps, free = L.NearSteps(names, track, key, { N:Goals() or {}, N.alongGoals or {}, N.blockedGoals or {} }, eye and eye.For or function() end)
    L.near.had = L.NearKept(steps, L.near.had, track, key)
    for _, s in ipairs(steps) do
        for _, pt in ipairs(s.points or {}) do
            if pt.wx == nil and pt.map then   -- (a step that waits isn't placed in the world yet: as Nav.lua does it)
                pt.cont, pt.wx, pt.wy = N:ToWorld(pt.map, pt.x, pt.y)
                if not pt.wx then pt.wx = false end
            end
        end
    end
    local inside = ns.inside.Where()
    local out = L.NearPlace(steps, not inside and N:PlayerPos() or nil, walked, inside)
    out.free, out.name = free and true or nil, out.name or free or names[1]
    return out
end

L.near = { st = {}, had = {} }
-- -> is a press of use here?, why, what's known this moment ({ seen, yards, name, ... }); nil: nothing to look for
function L.Near()
    local names, exact, fromStep = L.Names()
    if #names == 0 then return nil end
    local now, keep = GetTime(), L.near
    local key = table.concat(names, ",") .. (fromStep and ":step" or "")
    if keep.key ~= key or not keep.at or now - keep.at >= L.NEAR_LOOK or now < keep.at then
        keep.key, keep.at = key, now
        local ok, f = pcall(L.NearWhere, names, fromStep)
        keep.f = ok and f or { free = true, name = names[1] }   -- (an error of Flow's: up, as it always was)
        if not ok then ns.problems.Note("data", "how near what Flow Look looks for is", ns.problems.Safe(tostring(f), ns.problems.Names())) end
    end
    local f = keep.f
    f.key = key
    f.seen = L.NearSeen(names, exact)
    local on, why = L.NearStep(keep.st, f, now)
    return on, why, f
end
-- Why the button that does Flow Look isn't up for it now, in words that stay the same as you walk; nil: it is, or nothing to look for.
function L.AwayWords()
    return L.Near() == false and L.NEAR_NONE or nil
end
-- A line for a tip and the diagnostics: where the nearest is this moment.
function L.NearLine()
    local on, _, f = L.Near()
    if on == nil then return nil end
    return L.NearWords(f) .. (on and "" or string.format(": its button comes up within %d yd, or when it's in sight", L.NEAR_COME))
end

-- The same for the button's tip, as a sentence after what its key does.
function L.NearTip()
    local line = L.NearLine()
    if not line then return "" end
    return " " .. line:sub(1, 1):upper() .. line:sub(2) .. "." .. (L.near.st.on and "" or " Its key does the same here.")
end

-- Pure: is Flow Look's own small button up? standsIn: another button does its work; near: L.Near's; opened: you opened it yourself
-- (/flow look: it stays until /flow look off).
function L.SmallUp(standsIn, near, opened) return not standsIn and (near ~= false or opened == true) end
-- Once a second: that one comes and goes as you walk. Never in a fight. -> true when it asked for it
function L.NearTick()
    if InCombatLockdown() then return false end
    local up = L.Near()
    if up == L.near.told then return false end
    L.near.told = up
    if up == nil then return false end
    L.Ask()
    return true
end

ns:Register("testAside", "how near what Flow Look looks for is", {
    take = function() local was = { L.near, L.markSeen }; L.near, L.markSeen = { st = {}, had = {} }, nil; return was end,
    back = function(was) L.near, L.markSeen = was[1], was[2] end,
})
ns:OnLoad(function() ns.perf.NewTicker(1, function() pcall(L.NearTick) end) end)
