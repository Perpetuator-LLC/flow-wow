-- Quests you'll grow into (0.35.821): "Pick up quests I'll grow into", the
-- Flow menu's Quests section, off as it comes.
--
-- "I only want quests 2 levels above me, but if I'm going to grow into that
-- while I'm questing here, I should pick up the couple of quests right next
-- to it." (Level 32 in Desolace, 58% through the level, its level-35 and 36
-- quests not offered: the limit was 34.)
--
-- A quest above your limit (Flow menu, Quests) isn't offered, and one in your
-- log waits off the route, locked, until you're within the limit (the hold,
-- Goals.lua). So the question isn't "what level will I be when the route gets
-- to its work" (it never gets there early), but "will I reach the level that
-- opens it before the route takes me out of this zone?"
--   yes: pick it up now, while you pass its giver; its work opens while
--        you're still here, and you saved a trip back.
--   no:  wait. Carried away, it would open somewhere else and the route
--        would send you back across the map for one quest. Left alone, it
--        comes back as an ordinary pickup once you're in range.
-- The projection only decides which pickups are offered; the hold stays the
-- safety net. It errs on the side of waiting: pickups count half, kills
-- count what you've earned from kills before, and a fifth of the steps are
-- taken as skipped.
--
-- Decided once per level, zone and setting (PJ.Key), never on every route
-- refresh, so the offers don't come and go as you hand in or skip things.
-- After a level-up the limit itself rises by one, and a quest offered ahead
-- becomes an ordinary one.

local _, ns = ...
local PJ = {}
ns.projection = PJ

PJ.ONE_PAST = 1          -- offered at most this many levels past your limit
PJ.MARGIN = 0.1          -- and only if you'll be this far into the level that opens it
PJ.PICKUP_SHARE = 0.5    -- an in-range pickup on the route counts half its XP (you may not finish it here)
PJ.KEEP = 0.8            -- the share of the route's steps you're taken to do
PJ.KILL_FALLBACK = 0.5   -- kill XP per quest XP until your own is known (Flow's journal: 0.67 on one character)
PJ.GIVER_YARDS = 200     -- the giver stands this near a step you're visiting anyway
PJ.FREE_SLOTS = 10       -- quest log slots that must stay free
PJ.MAX_AHEAD = 5         -- quests offered ahead at once
PJ.NEXT_MAX = 1.06       -- next level's XP, when it's never been seen: this level's x this
PJ.SETTLE = 20           -- seconds in a new zone before it counts (riding through doesn't)

local LEAVE = { "^cross:", "^tour:", "^ride:", "^fly:" }

-------------------------------------------------------------------------------
-- Pure parts (the tests call these with values passed in)
-------------------------------------------------------------------------------

-- How many of the route's first steps are in this area: up to the first
-- crossing, boat or zeppelin, flight, or step on another continent or in
-- another zone. plan: { { goal = { key }, point = { cont, map } } };
-- here = { cont, map }; zoneOf(map) -> zone map (default: the map itself).
function PJ.Horizon(plan, here, zoneOf)
    local n = 0
    for i, s in ipairs(plan or {}) do
        local key = s.goal and s.goal.key or ""
        for _, pat in ipairs(LEAVE) do if key:find(pat) then return n end end
        local pt = s.point
        if pt then
            if here.cont and pt.cont and pt.cont ~= here.cont then return n end
            local m = pt.map and (zoneOf and zoneOf(pt.map) or pt.map)
            if here.map and m and m ~= here.map then return n end
        end
        n = i
    end
    return n
end

-- The quest XP the first n steps bring: { { xp, kind = "done" | "pickup" } },
-- one per quest. A quest of yours on the route ("123:done", "123:2") pays
-- in full; an in-range pickup half (PICKUP_SHARE, in LevelAt). A pickup
-- offered ahead counts nothing: what's offered can't depend on itself.
function PJ.Gains(plan, n)
    local out, seen = {}, {}
    for i = 1, math.min(n or 0, #(plan or {})) do
        local g = plan[i].goal or {}
        local key = g.key or ""
        local pick = key:match("^pickup:(%d+)$")
        local mine = key:match("^(%d+):done$") or key:match("^(%d+):%d+$")
        local id = tonumber(pick or mine)
        if id and not g.ahead and type(g.xp) == "number" and g.xp > 0 then
            local e = seen[id]
            if not e then
                e = { id = id, xp = g.xp, kind = pick and "pickup" or "done" }
                seen[id] = e
                out[#out + 1] = e
            else
                e.xp = math.max(e.xp, g.xp)
                if mine then e.kind = "done" end
            end
        end
    end
    return out
end

-- Your level, with the fraction, after the gains.
-- start = { level, xp, max }; o = { kill, keep, pickupShare, maxAt(level, lastMax) }.
-- Kills while doing them: the quest XP x kill.
function PJ.LevelAt(gains, start, o)
    o = o or {}
    local level, xp, max = start.level or 1, start.xp or 0, start.max or 0
    if max <= 0 then return level end
    local mul = (1 + (o.kill or 0)) * (o.keep or 1)
    for _, s in ipairs(gains or {}) do
        local share = (s.kind == "done" and 1) or (s.kind == "pickup" and (o.pickupShare or 0)) or 0
        xp = xp + (s.xp or 0) * share * mul
        while xp >= max do
            xp = xp - max
            level = level + 1
            max = o.maxAt and o.maxAt(level, max) or max
            if not max or max <= 0 then return level end
        end
    end
    return level + xp / max
end

-- Kill XP for each quest XP, from what you earned: rows = { { q = quest XP,
-- a = all XP } } (your last levels). Too little to go by (under `need` XP
-- in all): the fallback.
function PJ.KillFactor(rows, need, fallback)
    local q, a = 0, 0
    for _, r in ipairs(rows or {}) do
        q, a = q + (tonumber(r.q) or 0), a + (tonumber(r.a) or 0)
    end
    if q <= 0 or a < (need or 0) or a <= q then return fallback end
    return math.min(3, (a - q) / q)
end

-- The level a quest opens at with your limit (`above` levels above you).
function PJ.Opens(questLevel, above) return questLevel - above end

-- Which of the candidates to offer.
-- cands = { { id, level, elite, dungeon, yards (giver to the route) } };
-- o = { at (projected level), above, ceiling, free (log slots) }.
-- -> { [id] = opens-at level }, count
function PJ.Pick(cands, o)
    local out, n = {}, 0
    if (o.free or 0) < PJ.FREE_SLOTS then return out, 0 end
    local ok = {}
    for _, c in ipairs(cands or {}) do
        local past = (c.level or 0) - (o.ceiling or 0)
        local opens = PJ.Opens(c.level or 0, o.above or 0)
        if past >= 1 and past <= PJ.ONE_PAST and not c.elite and not c.dungeon
            and c.yards and c.yards <= PJ.GIVER_YARDS and (o.at or 0) >= opens + PJ.MARGIN then
            ok[#ok + 1] = { id = c.id, opens = opens, yards = c.yards }
        end
    end
    table.sort(ok, function(x, y) if x.yards ~= y.yards then return x.yards < y.yards end return x.id < y.id end)
    for i = 1, math.min(#ok, PJ.MAX_AHEAD) do out[ok[i].id] = ok[i].opens; n = n + 1 end
    return out, n
end

-- Why it's off now (nil: it's on). s = { on, level, max, hold, grouped, above, any }.
function PJ.Off(s)
    if not s.on then return "off" end
    if s.max and s.level and s.level >= s.max then return "max level" end
    if not s.hold then return "holding hard quests is off" end
    if s.grouped then return "in a group" end
    if s.above and s.any and s.above >= s.any then return "any level picked" end
end

function PJ.Key(level, zone, above) return tostring(level) .. "|" .. tostring(zone) .. "|" .. tostring(above) end

-- The shortest distance from any of `points` to a step's point among the
-- first n (same continent). nil: none on this continent.
function PJ.Yards(points, plan, n)
    local best
    for i = 1, math.min(n or 0, #(plan or {})) do
        local sp = plan[i].point
        if sp and sp.wx then
            for _, p in ipairs(points or {}) do
                if p.wx and p.cont == sp.cont then
                    local d = math.sqrt((p.wx - sp.wx) ^ 2 + (p.wy - sp.wy) ^ 2)
                    if not best or d < best then best = d end
                end
            end
        end
    end
    return best
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------

-- (26.51.42) A value the game may hide, or nil when it does (not `Safe(v) or v`, which gave it back).
local function safe(v)
    local S = ns.api and ns.api.Safe
    if S then return S(v) end
    return v
end
PJ.Safe = safe

function PJ.On() return ns.db and ns.db.nav and ns.db.nav.questsAhead == true or false end
function PJ.Set(on)
    if not (ns.db and ns.db.nav) then return end
    ns.db.nav.questsAhead = on and true or nil
    PJ.state = nil
    if ns.nav then
        ns.nav.planDirty = true
        if ns.nav.Collect then ns.nav:Collect() end
    end
end

-- This character's quest and all XP per level, outside dungeons:
-- { [level] = { q, a } } (the kill share is learned from it).
ns:PerCharacter("nav.xpSplit")
local function split()
    ns.db.nav.xpSplit = ns.db.nav.xpSplit or {}
    return ns.db.nav.xpSplit
end
-- What each level asks for (every character levels the same way): { [level] = XP }.
local function maxes()
    ns.db.nav.xpMax = ns.db.nav.xpMax or {}
    return ns.db.nav.xpMax
end

-- The zone a map is in (a cave or a city's district counts as its zone).
local zoneCache = {}
function PJ.ZoneOf(map)
    if not map then return nil end
    if zoneCache[map] ~= nil then return zoneCache[map] or nil end
    local m, zone = map, map
    if C_Map and C_Map.GetMapInfo then
        for _ = 1, 6 do
            local info = C_Map.GetMapInfo(m)
            if not info then break end
            zone = m
            if (info.mapType or 0) <= 3 or not info.parentMapID or info.parentMapID == 0 then break end   -- (3: a zone)
            m = info.parentMapID
        end
    end
    zoneCache[map] = zone or false
    return zone
end
local function zoneName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or "this zone"
end

-- The zone you've been in for SETTLE seconds (riding through one doesn't count).
local seen = { map = nil, since = 0, settled = nil }
function PJ.Here()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local zone = PJ.ZoneOf(map)
    local now = GetTime()
    if zone ~= seen.map then seen.map, seen.since = zone, now end
    if seen.settled == nil or now - seen.since >= PJ.SETTLE then seen.settled = zone end
    return seen.settled, zone
end

-- Elite (group) quests are never offered ahead: Questie's quest tag.
function PJ.IsGroupQuest(id)
    if not (QuestieLoader and QuestieLoader.ImportModule) then return false end
    local ok, db = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
    if not (ok and type(db) == "table" and type(db.IsGroupQuest) == "function") then return false end
    local okG, yes = pcall(db.IsGroupQuest, id)
    return okG and yes == true
end

function PJ.Status()
    local level = UnitLevel("player")
    local Q = ns.quests
    return {
        on = PJ.On(), level = level,
        max = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60,
        hold = Q and Q.HoldHard and Q.HoldHard(),
        grouped = IsInGroup and IsInGroup() or false,
        above = Q and Q.Above and Q.Above(), any = Q and Q.ANY_ABOVE,
    }
end

-- Your XP into this level and what the level asks for.
function PJ.XP() return safe(UnitXP("player")), safe(UnitXPMax("player")) end

-- What a level asks for: as seen on any character, else the last one's x NEXT_MAX.
function PJ.MaxAt(level, last) return maxes()[level] or last * PJ.NEXT_MAX end

-- Your kill XP per quest XP (this level and the three before it).
function PJ.Kill(level, max)
    local s, rows = split(), {}
    for l = level - 3, level do if s[l] then rows[#rows + 1] = s[l] end end
    return PJ.KillFactor(rows, (max or 0) * 0.5, PJ.KILL_FALLBACK)
end

-- The pickups to offer ahead: { [questId] = opens-at level }. list: the
-- quests you could pick up (Q:Missed()); ceiling: the highest level offered
-- as it is. Decided once per level, zone and setting.
function PJ:Ahead(list, ceiling)
    local st = PJ.Status()
    local why = PJ.Off(st)
    if why then PJ.state = { off = why } return {} end
    local zone = PJ.Here()
    local key = PJ.Key(st.level, zone, st.above)
    if PJ.state and PJ.state.key == key then return PJ.state.ids end
    local plan = ns.nav and ns.nav.plan
    if not zone then return {} end   -- (no map here, a dungeon: nothing to decide)
    if not plan then
        -- (No route yet, at login: decided once it's planned, a few seconds on.)
        if not PJ.retrying and C_Timer then
            PJ.retrying = true
            C_Timer.After(5, function()
                PJ.retrying = false
                if PJ.On() and ns.nav and ns.nav.plan and ns.nav.Collect then ns.nav.planDirty = true; pcall(ns.nav.Collect, ns.nav) end
            end)
        end
        return {}
    end
    local p = ns.nav.PlayerPos and ns.nav:PlayerPos()
    local here = { cont = p and p.cont, map = zone }
    local n = PJ.Horizon(plan, here, PJ.ZoneOf)
    local xp, max = PJ.XP()
    if type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then return {} end
    local kill = PJ.Kill(st.level, max)
    local gains = PJ.Gains(plan, n)
    local at = PJ.LevelAt(gains, { level = st.level, xp = xp, max = max }, {
        kill = kill, keep = PJ.KEEP, pickupShare = PJ.PICKUP_SHARE,
        maxAt = PJ.MaxAt })
    local cands = {}
    for _, q in ipairs(list or {}) do
        local past = (q.level or 0) - ceiling
        if past >= 1 and past <= PJ.ONE_PAST and q.starter and q.starter.spawns
            and not (ns.quests.handOver and ns.quests.handOver[q.id]) then
            local pts = ns.quests.SpawnPoints and ns.quests.SpawnPoints(q.starter.spawns) or {}
            cands[#cands + 1] = { id = q.id, level = q.level, name = q.name,
                yards = PJ.Yards(pts, plan, n),
                -- (26.52.43: a dungeon decides about its own quests, now, not ahead: D.Fit.)
                dungeon = ns.dungeons and ((ns.dungeons.Claims and ns.dungeons:Claims(q.id)) or (ns.dungeons.Fit and ns.dungeons.Fit(q.id) ~= nil)) or false,
                elite = PJ.IsGroupQuest(q.id) }
        end
    end
    local free = ns.quests.FreeSlots and ns.quests:FreeSlots() or 0
    local ids, count = PJ.Pick(cands, { at = at, above = st.above, ceiling = ceiling, free = free })
    PJ.state = { key = key, ids = ids, count = count, at = at, zone = zone, zoneName = zoneName(zone),
        steps = n, gains = #gains, kill = kill, cands = cands, free = free, ceiling = ceiling }
    return ids
end

-- The line on a pickup offered ahead.
function PJ.Line(id)
    local s = PJ.state
    local opens = s and s.ids and s.ids[id]
    if not opens then return nil end
    return string.format("Picked up ahead (Pick up quests I'll grow into): Flow expects you to reach level %d before you leave %s. It waits in your log until then.",
        opens, s.zoneName or "this zone")
end

-- Quests taken ahead, to say so on their locked steps: { [id] = opens at }.
ns:PerCharacter("nav.aheadTaken")
function PJ.Taken(id)
    local t = ns.db and ns.db.nav and ns.db.nav.aheadTaken
    return t and t[id]
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

local lastXP, lastMax, lastLevel
local function inInstance() return IsInInstance and IsInInstance() and true or false end
local function onXP()
    local xp, max, level = safe(UnitXP("player")), safe(UnitXPMax("player")), UnitLevel("player")
    if type(xp) ~= "number" or type(max) ~= "number" then return end
    if max > 0 then maxes()[level] = max end
    if lastXP and not inInstance() then
        local gained = (level > lastLevel) and ((lastMax - lastXP) + xp) or (xp - lastXP)
        if gained > 0 then
            local row = split()[level] or { q = 0, a = 0 }
            row.a = row.a + gained
            split()[level] = row
        end
    end
    lastXP, lastMax, lastLevel = xp, max, level
end
ns:On("PLAYER_XP_UPDATE", onXP)
ns:On("PLAYER_ENTERING_WORLD", onXP)
ns:On("QUEST_TURNED_IN", function(questID, xp)
    local id, gained = safe(questID), safe(xp)
    if type(gained) == "number" and gained > 0 and not inInstance() then
        local level = UnitLevel("player")
        local row = split()[level] or { q = 0, a = 0 }
        row.q = row.q + gained
        split()[level] = row
    end
    local t = ns.db.nav.aheadTaken
    if t and type(id) == "number" then t[id] = nil end
end)
ns:On("QUEST_ACCEPTED", function(...)
    local s = PJ.state
    if not (s and s.ids) then return end
    for i = 1, select("#", ...) do
        local id = safe((select(i, ...)))
        if type(id) == "number" and s.ids[id] then
            ns.db.nav.aheadTaken = ns.db.nav.aheadTaken or {}
            ns.db.nav.aheadTaken[id] = s.ids[id]
        end
    end
end)
-- A new zone is decided once you've settled in it.
ns:On("ZONE_CHANGED_NEW_AREA", function()
    if not PJ.On() then return end
    C_Timer.After(PJ.SETTLE + 1, function()
        if PJ.On() and ns.nav and ns.nav.Collect then ns.nav.planDirty = true; pcall(ns.nav.Collect, ns.nav) end
    end)
end)
ns:On("PLAYER_LEVEL_UP", function() PJ.state = nil end)

-------------------------------------------------------------------------------
-- The Flow menu (Quests) and the diagnostics
-------------------------------------------------------------------------------

function PJ.MenuItems()
    local st = PJ.Status()
    local off = PJ.Off({ on = true, level = st.level, max = st.max, hold = st.hold, grouped = false, above = st.above, any = st.any })
    return {
        { rule = true },
        { text = "Pick up quests I'll grow into", stay = true, minor = true, ahead = true,
          checked = PJ.On(), disabled = off ~= nil,
          refresh = function(it) it.checked = PJ.On() end,
          tipLines = { "Pick up quests I'll grow into",
              "Offers a quest one level past your limit when Flow expects you to reach your limit before you leave this zone, and its giver is on your way. It waits in your log, locked, until then.",
              "Flow counts the quests on your route here, and the kills that come with them, the way you've levelled so far. Not in a group, not for elite or dungeon quests, and only with 10 quest log slots free.",
              off and ("Off now: " .. off .. ".") or "Not tested much yet: off as it comes." },
          func = function() PJ.Set(not PJ.On()) end },
    }
end

function PJ.Lines()
    local s = PJ.state
    if not PJ.On() then return { "quests ahead: off (Flow menu, Quests: Pick up quests I'll grow into)" } end
    if not s then return { "quests ahead: on, not decided yet" } end
    if s.off then return { "quests ahead: on, not now: " .. s.off } end
    local out = { string.format("quests ahead: level %.2f projected before leaving %s (%d steps here, %d quests' XP, kills x%.2f); ceiling %d, %d log slots free; %d offered",
        s.at or 0, tostring(s.zoneName), s.steps or 0, s.gains or 0, s.kill or 0, s.ceiling or 0, s.free or 0, s.count or 0) }
    for _, c in ipairs(s.cands or {}) do
        out[#out + 1] = string.format("  %s [%d] level %d: %s%s%s, giver %s yd from the route", tostring(c.name), c.id, c.level or 0,
            s.ids[c.id] and "offered" or "not offered", c.elite and ", elite" or "", c.dungeon and ", dungeon" or "",
            c.yards and string.format("%.0f", c.yards) or "?")
    end
    return out
end
