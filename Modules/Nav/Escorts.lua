-------------------------------------------------------------------------------
-- Flow - Nav/Escorts.lua
-- An escort first, the steps along its path during it (0.35.860).
--
-- "When a quest is an escort, or a moving NPC or caravan you travel with, the
-- route should start it before sending you into an area full of kills along
-- its path, so you do both at once." (Desolace, Bodyguard for Hire.)
--
-- The planner orders steps by the walk between them. To it the escort's pickup
-- was one more spot, and the kills along the road came before or after it as
-- the walk had it: you killed them, then walked the same road again with the
-- caravan.
--
-- So, before the route is planned (next to Overlap.lua's rule):
--   * an escort is a quest whose event objective says you go along with
--     someone (escort, caravan, accompany, protect: QuestNeeds.lua's words),
--     to pick up (WhoGives.lua marks its pickup) or in your log (Goals.lua
--     marks its steps);
--   * its path is the walk its NPC makes in the quest data (the giver's
--     waypoints), else a straight line from the giver to where it ends;
--   * a step of your log's quests whose spots lie along that path (within
--     ES.RADIUS yards of it) waits for the escort, in order only (when the
--     escort leaves the route, nothing waits), and the escort always makes the
--     plan: take it first and do them on the way;
--   * unless it's timed (the game says so once you've had it: ES.Timed, kept for
--     every character): then it's done alone and nothing is put with it, since
--     straying fails it. Its step says so.
-- Nothing here names a quest, an NPC or a zone: it reads the quest data's
-- objective, the NPC's path and what the game said about the time.
--
-- Flow Settings, Quests; /flow escorts (on | off).
-------------------------------------------------------------------------------

local _, ns = ...
local ES = {}
ns.escorts = ES

ES.RADIUS = 200      -- yards from the path: a step this near is along it
ES.STEP = 150        -- yards between the points of a straight path
ES.MAX_PATH = 60     -- points of a path kept
ES.MAX_LINKS = 8     -- steps put after escorts in one plan
ES.MAX_POINTS = 12   -- spots of a step looked at

function ES.On() return not (ns.db and ns.db.nav and ns.db.nav.escortFirst == false) end

local dist = ns.api.DistPt

-- Pure: the least distance from p to the segment a-b (world points, one continent).
function ES.SegDist(p, a, b)
    local vx, vy = b.wx - a.wx, b.wy - a.wy
    local len2 = vx * vx + vy * vy
    if len2 == 0 then return dist(p, a) end
    local t = ((p.wx - a.wx) * vx + (p.wy - a.wy) * vy) / len2
    t = math.max(0, math.min(1, t))
    local x, y = a.wx + t * vx, a.wy + t * vy
    local dx, dy = p.wx - x, p.wy - y
    return math.sqrt(dx * dx + dy * dy)
end

-- Pure: how many of a step's spots lie within `radius` of the path (its points
-- in order, each joined to the next on the same continent).
function ES.Along(stepPts, path, radius, max)
    local n = 0
    radius = radius or ES.RADIUS
    for i, p in ipairs(stepPts or {}) do
        if max and i > max then break end
        if p.wx then
            local near = false
            for j, a in ipairs(path or {}) do
                if a.wx and a.cont == p.cont then
                    local b = path[j + 1]
                    local d = (b and b.wx and b.cont == a.cont) and ES.SegDist(p, a, b) or dist(p, a)
                    if d <= radius then near = true break end
                end
            end
            if near then n = n + 1 end
        end
    end
    return n
end

-- Pure: is a step along the path? Two of its spots near it (one, when it has one or two).
function ES.IsAlong(stepPts, path, radius)
    local have = math.min(#(stepPts or {}), ES.MAX_POINTS)
    if have == 0 or #(path or {}) == 0 then return false end
    return ES.Along(stepPts, path, radius, ES.MAX_POINTS) >= math.min(2, have)
end

-- Pure: a straight path from a to b, a point every `step` yards.
function ES.Line(a, b, step)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return {} end
    local d = dist(a, b)
    local n = math.max(1, math.ceil(d / (step or ES.STEP)))
    local out = {}
    for i = 0, n do
        local t = i / n
        out[#out + 1] = { cont = a.cont, wx = a.wx + (b.wx - a.wx) * t, wy = a.wy + (b.wy - a.wy) * t }
    end
    return out
end

-- Map points -> world points ({ cont, wx, wy }).
local function world(pts)
    local N, out = ns.nav, {}
    for _, pt in ipairs(pts or {}) do
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx and pt.map and N then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
        if wx then out[#out + 1] = { cont = cont, wx = wx, wy = wy } end
    end
    return out
end
ES.World = world

-- Pure: the path an escort walks, from the quest data's record and its giver.
--   quest: { Starts = { NPC = { id } }, triggerEnd = { text, spawns } }
--   npcOf(id) -> { spawns, waypoints }; points(spawnTables, cap) -> world points
-- Returns world points and how it was made ("waypoints", "line" or nil).
function ES.PathFrom(quest, npcOf, points)
    if type(quest) ~= "table" then return {}, nil end
    local starts = type(quest.Starts) == "table" and quest.Starts or {}
    local WG = ns.whoGives
    local start
    for _, id in ipairs(type(starts.NPC) == "table" and starts.NPC or {}) do
        local npc = npcOf(id)
        if type(npc) == "table" then
            local spawns = WG and WG.PathSpawns(npc.waypoints)
            if spawns then
                local pts = points({ spawns }, ES.MAX_PATH)
                if #pts >= 2 then return pts, "waypoints" end
            end
            start = start or (npc.spawns and points({ npc.spawns }, 1)[1])
        end
    end
    local te = quest.triggerEnd
    local ends = type(te) == "table" and type(te[2]) == "table" and points({ te[2] }, 1)[1] or nil
    if start and ends then
        local line = ES.Line(start, ends, ES.STEP)
        if #line >= 2 then return line, "line" end
    end
    return {}, nil
end

local paths = {}   -- quest id -> { points, how }: the quest data doesn't change
function ES.PathOf(id)
    local have = paths[id]
    if have then return have.points, have.how end
    local Q = ns.quests
    local quest = Q and Q.QuestieGet and Q:QuestieGet("GetQuest", id)
    local pts, how = {}, nil
    if quest then
        local ok, p, h = pcall(ES.PathFrom, quest,
            function(n) return Q:QuestieGet("GetNPC", n) end,
            function(tables, cap)
                local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
                return world((Q.SpreadPoints(tables, cap or ES.MAX_PATH, { map = map })))
            end)
        if ok then pts, how = p, h end
    end
    paths[id] = { points = pts, how = how }
    return pts, how
end

-------------------------------------------------------------------------------
-- Timed quests: the game says so once you have one
-------------------------------------------------------------------------------

-- Seconds the game allows for quest `id`, as last read, or nil (not timed, or not known).
function ES.Timed(id)
    local t = ns.db and ns.db.quests and ns.db.quests.timed
    return t and id and t[id] or nil
end

-- The quests in your log the game gives a time limit to: { [id] = seconds }, and
-- which of the game's functions answered (for the diagnostics).
function ES.ReadTimers(entries)
    local out, how = {}, nil
    local get = C_QuestLog and C_QuestLog.GetTimeAllowed
    if get then
        how = "C_QuestLog.GetTimeAllowed"
        for _, q in ipairs(entries or {}) do
            local ok, total = pcall(get, q.id)
            total = ok and ns.api.Safe(total) or nil
            if type(total) == "number" and total > 0 then out[q.id] = total end
        end
        return out, how
    end
    if GetQuestTimers and GetQuestIndexForTimer and GetQuestLogTitle then
        how = "GetQuestTimers"
        local timers = { GetQuestTimers() }
        for i = 1, #timers do
            local okI, index = pcall(GetQuestIndexForTimer, i)
            if okI and index then
                local r = { pcall(GetQuestLogTitle, index) }
                local id = r[1] and r[9] or nil   -- (questID, the 8th of the title's returns)
                if type(id) == "number" and id > 0 then out[id] = tonumber(timers[i]) or 1 end
            end
        end
    end
    return out, how
end

local function noteTimers()
    local Q = ns.quests
    if not (Q and Q.LogEntries and ns.db and ns.db.quests) then return end
    local okE, entries = pcall(Q.LogEntries)
    if not okE then return end
    local found, how = ES.ReadTimers(entries)
    ES.timerApi = how or "none on this client"
    ns.db.quests.timed = ns.db.quests.timed or {}
    for id, secs in pairs(found) do
        if not ns.db.quests.timed[id] then
            ns:Log("quests", string.format("quest %d is timed: %s s (the game says)", id, tostring(secs)))
        end
        ns.db.quests.timed[id] = secs
    end
end
ES.NoteTimers = noteTimers
ns:On("QUEST_ACCEPTED", function()
    if C_Timer then ns.perf.Later(1, function() pcall(noteTimers) end) else pcall(noteTimers) end
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    if C_Timer then ns.perf.After(5, function() pcall(noteTimers) end) end
end)

-------------------------------------------------------------------------------
-- The rule
-------------------------------------------------------------------------------

local function questOf(key)
    return type(key) == "string" and tonumber(key:match("^pickup:(%d+)$") or key:match("^(%d+):")) or nil
end

-- Pure: which steps wait for which escorts.
--   escorts: { { key, id, path = { world points }, timed } }
--   steps:   { { key, id, points = { world points } } } your log's steps on the route
-- -> { { escort = key, step = key } }, at most ES.MAX_LINKS; a timed escort gets none.
function ES.Links(escorts, steps, radius)
    local out = {}
    for _, e in ipairs(escorts or {}) do
        if not e.timed and #(e.path or {}) >= 2 then
            for _, s in ipairs(steps or {}) do
                if #out >= ES.MAX_LINKS then return out end
                if s.id ~= e.id and ES.IsAlong(s.points, e.path, radius or ES.RADIUS) then
                    out[#out + 1] = { escort = e.key, step = s.key }
                end
            end
        end
    end
    return out
end

-- Puts the steps along an escort's path after it (see the top). goals: the
-- route's steps after the filters; changed in place. pathOf(id) -> world
-- points (tests pass their own).
ns:Register("stepNote", "timed", { rank = 35, now = function(goal) return goal.timed end })
function ES.Apply(goals, pathOf, timedOf)
    ES.last = {}
    if not ES.On() then return 0 end
    pathOf, timedOf = pathOf or ES.PathOf, timedOf or ES.Timed
    local O = ns.overlap
    local byKey, escorts, steps, seen = {}, {}, {}, {}
    for _, g in ipairs(goals or {}) do
        byKey[g.key] = g
        local id = questOf(g.key)
        local isPickup = type(g.key) == "string" and g.key:find("^pickup:") ~= nil
        local escortStep = g.escortQuest and not g.blockedBy and not g.helping and g.points and #g.points > 0
            and (isPickup or (g.escort and not g.key:find(":done$")))
        if escortStep and id and not seen[id] then
            seen[id] = true
            local timed = timedOf(id)
            escorts[#escorts + 1] = { key = g.key, id = id, timed = timed, path = (not timed) and pathOf(id) or {} }
            if timed and type(g.details) == "table" then
                g.timed = string.format("Timed (%s): do it on its own.", ns.whoGives and ns.whoGives.Ago(timed) or (timed .. " s"))
                table.insert(g.details, 1, g.timed .. " Flow doesn't put other steps with it, since straying from it fails it.")
                ES.last[#ES.last + 1] = string.format("%s: timed, done on its own", tostring(g.text or g.key))
            end
        elseif O and O.IsStep and O.IsStep(g) then
            steps[#steps + 1] = { key = g.key, id = id, points = world(g.points) }
        end
    end
    if #escorts == 0 or #steps == 0 then return 0 end
    local links = ES.Links(escorts, steps)
    local along = {}
    for _, l in ipairs(links) do
        local e, s = byKey[l.escort], byKey[l.step]
        local deps = {}
        for _, d in ipairs(s.deps or {}) do deps[#deps + 1] = d end
        deps[#deps + 1] = e.key
        s.deps = deps
        s.softDeps = s.softDeps or {}
        s.softDeps[e.key] = true
        e.keep = true   -- (it always makes the plan: the steps it's before are on it)
        s.afterEscort = e.title or e.text
        along[e.key] = along[e.key] or {}
        local names = along[e.key]
        names[#names + 1] = tostring(s.title or s.text)
        if type(s.details) == "table" then
            s.details[#s.details + 1] = string.format("After %s starts: its path goes by here, so do it on the way.", tostring(e.title or e.text))
        end
        ES.last[#ES.last + 1] = string.format("%s before %s", tostring(e.text or e.key), tostring(s.text or s.key))
    end
    for key, names in pairs(along) do
        local e = byKey[key]
        if type(e.details) == "table" then
            table.insert(e.details, 1, string.format("Take it first: its path goes by %d step(s) of yours (%s). Do them on the way.",
                #names, table.concat(names, "; ", 1, math.min(3, #names)) .. (#names > 3 and "..." or "")))
        end
    end
    return #links
end

-------------------------------------------------------------------------------
-- What Flow knows: /flow escorts and the diagnostics
-------------------------------------------------------------------------------

local function count(t)
    local n = 0
    for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
    return n
end

-- One quest's record as the quest data has it, and what the game said about it and its giver.
function ES.QuestLine(id)
    local Q, WG = ns.quests, ns.whoGives
    local quest = Q and Q.QuestieGet and Q:QuestieGet("GetQuest", id)
    if not quest then return string.format("quest %s: the quest data has no record of it", tostring(id)) end
    local starts = type(quest.Starts) == "table" and quest.Starts or {}
    local npcId = type(starts.NPC) == "table" and starts.NPC[1] or nil
    local npc = npcId and Q:QuestieGet("GetNPC", npcId)
    local nPath = 0
    if WG then nPath = select(2, WG.PathSpawns(npc and npc.waypoints)) or 0 end
    local te = type(quest.triggerEnd) == "table" and quest.triggerEnd or nil
    local path, how = ES.PathOf(id)
    local parts = {
        string.format("quest %d %s: level %s, needs level %s", id, tostring(quest.name), tostring(quest.level), tostring(quest.requiredLevel)),
        npcId and string.format("giver npc %d %s (level %s-%s): spawns in %d zone(s), a path of %d point(s)", npcId, tostring(npc and npc.name),
            tostring(npc and npc.minLevel), tostring(npc and npc.maxLevel), count(npc and npc.spawns), nPath or 0)
            or (type(starts.GameObject) == "table" and ("giver object " .. tostring(starts.GameObject[1])) or "no giver in the data"),
        string.format("event objective: %s", te and tostring(te[1]) or "none"),
        string.format("escort: %s", (Q.IsEscortQuest and Q.IsEscortQuest(quest)) and "yes" or "no"),
        string.format("flags %s / special %s", tostring(quest.questFlags), tostring(quest.specialFlags)),
        string.format("timed: %s", ES.Timed(id) and (ES.Timed(id) .. " s") or "not known"),
        string.format("path: %d point(s)%s", #path, how and (" from its " .. (how == "line" and "giver to where it ends" or "waypoints")) or ""),
    }
    local no = ns.db.quests and ns.db.quests.notOffered and ns.db.quests.notOffered[id]
    if type(no) == "table" then
        parts[#parts + 1] = string.format("not offered by %s at %s%s", tostring(no.npc or "?"), date("%H:%M", no.hiddenAt or no.firstAt or 0),
            no.hiddenAt and " (a day)" or " (ten minutes)")
    end
    return table.concat(parts, "; ")
end

function ES.Lines()
    local out = { string.format("Flow: escorts first, the steps along their path on the way: %s; %d in the last plan",
        ES.On() and "on" or "off", #(ES.last or {})) }
    for _, l in ipairs(ES.last or {}) do out[#out + 1] = "  " .. l end
    out[#out + 1] = "  time limits read by: " .. tostring(ES.timerApi or "not read yet")
    local timed = ns.db and ns.db.quests and ns.db.quests.timed or {}
    local tl = {}
    for id, secs in pairs(timed) do tl[#tl + 1] = id .. " (" .. tostring(secs) .. " s)" end
    table.sort(tl)
    out[#out + 1] = "  timed quests the game told of: " .. (#tl > 0 and table.concat(tl, ", ") or "none")
    local WG = ns.whoGives
    local ids = {}
    for id in pairs(WG and WG.interest or {}) do ids[#ids + 1] = id end
    local okL, log = false, nil
    if ns.quests.LogEntries then okL, log = pcall(ns.quests.LogEntries) end
    for _, q in ipairs(okL and type(log) == "table" and log or {}) do
        if type(q) == "table" and ns.quests.IsEscort(q.objectives) then ids[#ids + 1] = q.id end
    end
    table.sort(ids)
    local done = {}
    for _, id in ipairs(ids) do
        if not done[id] then
            done[id] = true
            local ok, line = pcall(ES.QuestLine, id)
            out[#out + 1] = "  " .. (ok and line or ("quest " .. id .. ": " .. tostring(line)))
        end
    end
    if #ids == 0 then out[#out + 1] = "  no escort or giver who walks a path among your quests and pickups" end
    local now = time()
    for npcId, t in pairs(ns.db.quests and ns.db.quests.giverTalk or {}) do
        if type(t) == "table" and t.t and now - t.t < 7200 then
            -- (0.35.867) Where you stood, how far that is from where the quest data starts them, and
            -- their greeting's words: what tells "out on their path" from "right there, and nothing".
            local where = ""
            if t.map and t.x and t.y then
                local away
                local okN, npc = pcall(ns.quests.QuestieGet, ns.quests, "GetNPC", npcId)
                if okN and type(npc) == "table" and npc.spawns and ns.quests.SpawnPoints and WG then
                    local okP, starts = pcall(ns.quests.SpawnPoints, npc.spawns)
                    if okP then away = WG.AwayYards(t, starts) end
                end
                where = string.format(" at %.1f, %.1f%s", t.x * 100, t.y * 100,
                    away and string.format(" (%d yd from where the quest data starts them)", math.floor(away + 0.5)) or "")
            end
            out[#out + 1] = string.format("  talked to %s (npc %s) at %s: %s, %d quest(s) on offer%s%s", tostring(t.name), tostring(npcId),
                date("%H:%M", t.t), WG and WG.WINDOW[t.w] or tostring(t.w), t.n or 0, where, t.say and (": \"" .. t.say .. "\"") or "")
        end
    end
    -- (0.35.867) Where givers who walk a path offered their quests, and where they had none (Facts.lua givers).
    for quest, g in pairs(ns.db.facts and ns.db.facts.givers or {}) do
        if type(g) == "table" then
            local function spots(list)
                local s = {}
                for _, p in ipairs(list or {}) do s[#s + 1] = string.format("%.1f, %.1f", (p.x or 0) * 100, (p.y or 0) * 100) end
                return #s > 0 and table.concat(s, "; ") or "none"
            end
            out[#out + 1] = string.format("  quest %s (giver npc %s): offered at %s; nothing on offer at %s", tostring(quest), tostring(g.n),
                spots(g.yes), spots(g.no))
        end
    end
    for id, kind in pairs(WG and WG.offerAt or {}) do
        out[#out + 1] = string.format("  quest %s's step: %s", tostring(id), kind == "seen" and "where its giver was seen to offer it"
            or "where its giver's path starts (an escort's, or nothing on offer out on it)")
    end
    -- (0.35.872) Givers waited for where their path starts, and the route moved on.
    for quest, rec in pairs(ns.db.quests and ns.db.quests.giverAway or {}) do
        if type(rec) == "table" then
            out[#out + 1] = string.format("  quest %s: waited for its giver (npc %s) at %s, not seen: held until %s", tostring(quest), tostring(rec.npc),
                date("%H:%M", rec.t or 0), date("%H:%M", (rec.t or 0) + (WG and WG.AWAY_SECS or 0)))
        end
    end
    -- (26.51.7) The ends of walking groups' paths: when they were at each end, a new spawn, the time round (GiverEnds.lua).
    if ns.giverEnds then
        local okG, lines = pcall(ns.giverEnds.Lines)
        for _, l in ipairs(okG and lines or { "  walking groups' ends: " .. tostring(lines) }) do out[#out + 1] = l end
    end
    -- (26.51.26) Each walking giver's contacts, where they offer their quest, their time back, an escort's failure (WalkerLog.lua).
    if ns.walkerLog then
        local okW, lines = pcall(ns.walkerLog.Lines)
        for _, l in ipairs(okW and lines or { "  walking givers' contacts: " .. tostring(lines) }) do out[#out + 1] = l end
    end
    -- (0.35.869) What attacked each escort, and the level it's planned from (EscortFoes.lua).
    if ns.escortFoes then
        local okF, lines = pcall(ns.escortFoes.Lines)
        for _, l in ipairs(okF and lines or {}) do out[#out + 1] = l end
    end
    for npcId, s in pairs(ns.db.quests and ns.db.quests.giverSeen or {}) do
        if type(s) == "table" and s.t and now - s.t < 7200 then
            out[#out + 1] = string.format("  saw npc %s at %s near %s (%.1f, %.1f)", tostring(npcId), date("%H:%M", s.t), tostring(s.sub or "?"),
                (s.x or 0) * 100, (s.y or 0) * 100)
        end
    end
    return out
end
ns.commands.escorts = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.nav.escortFirst = (arg == "on")
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("escorts " .. arg) end
    end
    for i, l in ipairs(ES.Lines()) do if i == 1 then ns:Print((l:gsub("^Flow: ", ""))) else print(l) end end
end

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.timed = saved.quests.timed or {}
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "quests", topic = "travel.route",
        label = "Start an escort before the steps along its path",
        note = "(do them on the way)",
        tip = "An escort, or a caravan you travel with: the steps of your quests along its path wait until you've taken it, "
            .. "so you do them while you walk with it. A timed escort is done on its own.",
        get = function() return ES.On() end,
        set = function(on)
            ns.db.nav.escortFirst = on and true or false
            if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("escorts first") end
        end,
    })
end
