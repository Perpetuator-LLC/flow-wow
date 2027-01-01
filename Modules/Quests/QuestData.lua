-- Quest data layer. Flow ships no quest database of its own (licensing:
-- see docs/ARCHITECTURE.md). It asks registered quest sources, best first:
--   questie : Questie + QuestieDB, if you have them installed (read at runtime,
--             nothing copied), full quest/NPC data for Forever's classic content
--   native  : the game's own API; always there, but only knows completed quests
--             and your quest log
--
-- Add a source:
--   ns:Register("questSource", key, { order = n, available = fn() -> bool,
--       get = fn(id) -> quest, allIds = fn() -> list, doable = fn(id) -> bool|nil,
--       rep = fn(id) -> { { faction, amount } } or nil })   -- (optional: what its reward does to reputations)
-- quest = { id, name, level, minLevel, zoneId, starter = { name, zoneId } }

local _, ns = ...
local Q = {}
ns.quests = Q

-- A quest this many levels above you is hard (orange, then red in the
-- quest log): not offered to pick up, and, solo, held off the route if it's
-- in your log (Goals.lua) until you're within 2 levels.
Q.HARD_ABOVE = 3
-- (0.35.379) How far above you a quest may be is yours to set (the Flow menu,
-- "Quest levels"): ns.db.nav.questsAbove levels, +2 as it comes. That's where
-- the game's quest log turns from yellow to orange (yellow to 2 above you,
-- orange 3 and 4, red 5 or more), and where levelling guides and Questie's
-- "available quests" range draw the line too.
Q.ANY_ABOVE = 99
Q.ABOVE = {
    -- (short: what the Flow menu shows beside "Quest levels" while it's closed.)
    { n = 0, short = "+0", label = "Your level and below" },
    { n = 1, short = "+1", label = "Up to 1 level above you" },
    { n = 2, short = "+2", label = "Up to 2 above (yellow in your quest log; as Flow comes)" },
    { n = 3, short = "+3", label = "Up to 3 above (orange)" },
    { n = 4, short = "+4", label = "Up to 4 above (orange)" },
    { n = Q.ANY_ABOVE, short = "any", label = "Any level (red ones too)" },
}
-- Pure: the saved choice -> levels above you (anything else: the default).
function Q.AboveOf(saved)
    if type(saved) == "number" and saved >= 0 then return math.floor(saved) end
    return Q.HARD_ABOVE - 1
end
function Q.Above() return Q.AboveOf(ns.db and ns.db.nav and ns.db.nav.questsAbove) end
-- A quest this many levels above you, or more, is past your limit.
function Q.HardAbove() return Q.Above() + 1 end
-- (26.52.43) Is a quest within your level? The one question everything asks: a dungeon's quest goes by its dungeon
-- (Dungeons.lua, D.Fit: "for level 35 to 42"), any other by the limit above. level: yours, or a party member's.
-- -> yes or no, and D.Fit's answer when a dungeon decided
function Q.LevelFits(id, questLevel, level)
    local D = ns.dungeons
    local ok, fit = pcall(function() return D and D.Fit and D.Fit(id, level) end)
    if ok and fit then return fit.ok, fit end
    return (questLevel or 0) <= level + Q.Above(), nil
end
function Q.SetAbove(n)
    if not (ns.db and ns.db.nav) then return end
    ns.db.nav.questsAbove = (n ~= Q.HARD_ABOVE - 1) and n or nil
    if ns.nav then
        ns.nav.planDirty = true
        if ns.nav.Ticked then ns.nav.Ticked("quest levels") end
    end
end
-- The Flow menu's "Quest levels" entries: one choice.
function Q.AboveItems()
    local items = {}
    for _, ch in ipairs(Q.ABOVE) do
        items[#items + 1] = { text = ch.label, state = ch.short, radio = true, stay = true, above = ch.n,
            checked = Q.Above() == ch.n,
            refresh = function(it) it.checked = Q.Above() == ch.n end,
            tip = "Quests above this aren't offered to pick up (a dungeon's quest goes by the dungeon's levels instead). Solo, one already in your log waits off the route (listed, locked) until you're within this many levels of it, unless every mob it needs is. Elite quests wait until you're 3 above their mobs, whatever you pick here.",
            func = function() Q.SetAbove(ch.n) end }
    end
    return items
end
-- Elite objectives, solo: held until you're this many levels above their mobs.
Q.ELITE_SOLO_ABOVE = 3

-- Holding hard and elite quests off the route while solo: on unless turned
-- off in settings.
function Q.HoldHard() return not (ns.db and ns.db.nav and ns.db.nav.holdHard == false) end
function Q.SetHoldHard(on)
    if ns.db and ns.db.nav then if on then ns.db.nav.holdHard = nil else ns.db.nav.holdHard = false end end
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("hard quests held") end
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.route", label = "Hold hard and elite quests while solo",
        tip = "Solo, these quests in your log stay off the route (listed, locked) until you can do them: "
            .. "one above your limit (Flow menu, Quest levels: 2 levels above you as it comes) until you're within it (unless every mob it needs is near your level), "
            .. "and an elite one until you're 3 levels above its mobs. So does a step that has you pick something up or talk to somebody in the middle of elites. In a group they're routed as usual.",
        get = Q.HoldHard, set = Q.SetHoldHard }
end
-- Joining or leaving a group changes what's held: re-plan then.
local wasGrouped
local function groupChanged()
    local now = IsInGroup ~= nil and IsInGroup() or false
    if wasGrouped ~= nil and now ~= wasGrouped and Q.HoldHard() and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("your group changed") end
    wasGrouped = now
end
ns:On("GROUP_ROSTER_UPDATE", groupChanged)
ns:On("PLAYER_ENTERING_WORLD", groupChanged)

-------------------------------------------------------------------------------
-- Native game API: completed quests and quest log (always works)
-------------------------------------------------------------------------------

local completed = {}
local inLog = {}
local hidden = {}           -- { [id] = true }: in the game's list, but never shown in its quest log
local lifted = 0            -- quests AsIfHandedIn has out of your log just now

local function loadCompleted()
    wipe(completed)
    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do completed[id] = true end
    elseif GetQuestsCompleted then
        local t = GetQuestsCompleted()
        for id in pairs(t or {}) do completed[id] = true end
    end
end

-- The game's list leaves quests out: those under a heading you folded in the quest log, and one taken a moment ago.
-- "Took Sigil of Strom" at 14:29:34, and the diagnostics of 14:29:58 hadn't it among your quests. So each quest Flow
-- knows you had or took is asked for by its number too.
-- Pure: the ones to add. listed: { [id] = true } the game's list; known: { set, ... } the ones to ask about;
-- isOn(id) -> are you on it? -> { [id] = true }
function Q.Unlisted(listed, known, isOn)
    local out = {}
    for _, set in ipairs(known) do
        for id in pairs(set) do
            if not listed[id] and not out[id] and isOn(id) then out[id] = true end
        end
    end
    return out
end
function Q.IsOnQuest(id)
    if not (C_QuestLog and C_QuestLog.IsOnQuest) then return false end
    local ok, on = pcall(C_QuestLog.IsOnQuest, id)
    return ok and ns.api.Safe(on) == true
end
local accepted = {}          -- { [id] = true }: taken since the reload
local journalAt, journalHas = nil, {}
-- The quests the journal last saw taken: asked when the game counts more quests than it lists (a heading folded since
-- before the reload). The journal is long: not more than twice a minute.
local function fromJournal()
    if journalAt and GetTime() - journalAt < 30 then return journalHas end
    journalAt = GetTime()
    local J = ns.journal
    journalHas = J and ns.db and ns.db.journal and J.Dropped(ns.db.journal, function(id) return inLog[id] end, function(id) return completed[id] end) or {}
    return journalHas
end
Q.unlisted = {}

local function loadLog()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local had, listed, n = {}, {}, 0
        for id in pairs(inLog) do had[id] = true end
        local rows, total = C_QuestLog.GetNumQuestLogEntries()
        wipe(hidden)
        for i = 1, rows do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then
                listed[info.questID] = true; n = n + 1
                if ns.api.Safe(info.isHidden) == true then hidden[info.questID] = true end
            end
        end
        wipe(inLog)
        for id in pairs(listed) do inLog[id] = true end
        local more = type(total) == "number" and total > n and fromJournal() or {}
        Q.unlisted = Q.Unlisted(listed, { had, accepted, more }, Q.IsOnQuest)
        for id in pairs(Q.unlisted) do inLog[id] = true end
        return
    end
    wipe(inLog)
    if GetNumQuestLogEntries then
        for i = 1, GetNumQuestLogEntries() do
            local _, _, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
            if not isHeader and id then inLog[id] = true end
        end
    end
end

function Q:IsCompleted(id)
    if completed[id] then return true end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(id) == true
    end
    return false
end

function Q:InLog(id) return inLog[id] == true end
function Q:LogIds() return inLog end  -- { [questID] = true }
function Q:CompletedIds() return completed end
-- (26.52.114) Asks something as it would be once quest `id` is handed in (LookAhead.lua): done, out of your log, for as
-- long as fn runs, which mustn't wait for another frame. -> ok, fn's answer
function Q:AsIfHandedIn(id, fn, ...)
    local wasDone, wasOn = completed[id], inLog[id]
    completed[id], inLog[id] = true, nil
    if wasOn then lifted = lifted + 1 end
    local ok, res = pcall(fn, ...)
    completed[id], inLog[id] = wasDone, wasOn
    if wasOn then lifted = lifted - 1 end
    return ok, res
end

ns:On("PLAYER_LOGIN", function() loadCompleted(); loadLog() end)
ns:On("QUEST_LOG_UPDATE", function()
    if not next(completed) then loadCompleted() end   -- (asked too early at a login, it has none)
    loadLog()
end)
ns:On("QUEST_TURNED_IN", function(id) if id then completed[id] = true end end)
-- (The quest's number is the last one the game gives: old and new clients differ.)
function Q.IdOf(...)
    local id
    for i = 1, select("#", ...) do
        local v = ns.api.Safe((select(i, ...)))
        if type(v) == "number" and v > 0 then id = v end
    end
    return id
end
ns:On("QUEST_ACCEPTED", function(...)
    local id = Q.IdOf(...)
    if not id then return end
    accepted[id] = true
    if Q.IsOnQuest(id) then inLog[id] = true end   -- (the game's list comes a moment later)
end)
ns:On("QUEST_REMOVED", function(id)
    id = ns.api.Safe(id)
    if type(id) == "number" and not Q.IsOnQuest(id) then accepted[id], inLog[id] = nil, nil end
end)

-------------------------------------------------------------------------------
-- Questie + QuestieDB (optional). Questie's internals aren't a stable API,
-- so every call is guarded; if anything is missing the source reports
-- itself unavailable instead of erroring.
-------------------------------------------------------------------------------

local function questieDB()
    if not QuestieLoader or not QuestieLoader.ImportModule then return nil end
    local ok, db = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
    -- ImportModule makes an empty module if Questie hasn't loaded it yet.
    if ok and db and type(db.GetQuest) == "function" then return db end
end

local function questieReady()
    if Questie and Questie.API and Questie.API.isReady ~= nil then
        return Questie.API.isReady == true
    end
    return questieDB() ~= nil
end

-- Shared with navigation: the raw QuestieDB module (or nil), and Questie's
-- zone (areaId) to map (uiMapID) conversion.
Q.QuestieDB = questieDB

-- Find NPCs by name in Questie's data (e.g. profession trainers). The scan
-- runs once in the background; until it's done, returns nil.
-- Returns { [name] = { id, spawns, friendlyToFaction } } for the names found.
local npcByName, npcScanState = {}, nil

-- An NPC another pass found (Services.lua goes over every NPC once), so
-- looking it up by name needs no pass of its own.
function Q:RememberNPC(name, id, spawns, faction)
    if name and not npcByName[name] then
        npcByName[name] = { id = id, spawns = spawns, friendlyToFaction = faction }
    end
end
-- (26.53.53) A few milliseconds a frame (it was 300 NPCs, however long they took). while_: goes on only while that says yes,
-- and from there when somebody asks again (Flow Auctions' Gold view, closed); nil: to the end. done(): once it's over.
Q.NPC_MS = 4
local npcScanWhile, npcScanStep, npcScanDone
function Q:NPCsByName(wanted, while_, done)
    local db = questieDB()
    if not db or not db.NPCPointers then return nil end
    local missing = false
    for _, name in ipairs(wanted) do if npcByName[name] == nil then missing = true end end
    if not missing then return npcByName end
    if while_ and not while_() then return nil end
    if npcScanState ~= "running" and npcScanState ~= "paused" then npcScanWhile, npcScanDone = while_, {} end
    if not while_ then npcScanWhile = nil end
    if done then npcScanDone[done] = true end
    if npcScanState == "running" then return nil end
    if npcScanState == "paused" then npcScanState = "running"; npcScanStep() return nil end
    npcScanState = "running"
    local want, clock, t0 = {}, debugprofilestop, 0
    for _, name in ipairs(wanted) do want[name] = true end
    local co = coroutine.create(function()
        local n = 0
        for id in pairs(db.NPCPointers) do
            local npc = Q:QuestieGet("GetNPC", id)
            if npc and npc.name and want[npc.name] and not npcByName[npc.name] then
                npcByName[npc.name] = { id = id, spawns = npc.spawns, friendlyToFaction = npc.friendlyToFaction }
            end
            n = n + 1
            if n % 300 == 0 or (n % 10 == 0 and clock() - t0 >= Q.NPC_MS) then coroutine.yield() end
        end
        for name in pairs(want) do if npcByName[name] == nil then npcByName[name] = false end end
    end)
    local function step()
        if npcScanWhile and not npcScanWhile() then npcScanState = "paused" return end
        if InCombatLockdown and InCombatLockdown() then ns.perf.Later(1, step) return end
        -- (26.53.81) Trainers and the like, for your route outside: not while you're in a dungeon, unless a window of yours waits for it.
        if not npcScanWhile and ns.Paused() then ns.perf.Later(10, step) return end
        t0 = clock()
        local ok, err = coroutine.resume(co)
        if ok and coroutine.status(co) ~= "dead" then ns.perf.Later(0, step)
        else
            npcScanState = "done"
            if not ok then ns:Log("quests", "NPC name search failed: " .. tostring(err)); ns.problems.Job("NPCs by name", err, co) end
            local told = npcScanDone
            npcScanDone = {}
            for fn in pairs(told) do pcall(fn) end
        end
    end
    npcScanStep = step
    step()
    return nil
end

-- Q:QuestieGet("GetQuest" | "GetNPC" | "GetItem" | "GetObject", id) -> table or nil.
-- Questie mixes "." and ":" methods, so both call forms are tried.
-- (0.35.648) Does Questie say an item has too many sources to show (its item blacklist: "This item is
-- blacklisted because it has too many sources")? Then its few spots in Questie's data aren't where it
-- drops: Shredder Operating Manual - Page 6 sent you to Saltspittle Warriors, which never drop it; it's
-- about 1 in 100 from most of Ashenvale (Wowhead). Read only. -> true / false (nil: can't tell)
function Q.TooManySources(itemId)
    if not (itemId and QuestieLoader and QuestieLoader.ImportModule) then return nil end
    local ok, corr = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieCorrections")
    local list = ok and type(corr) == "table" and corr.questItemBlacklist or nil
    if type(list) ~= "table" then return nil end
    return list[itemId] == true
end

function Q:QuestieGet(fname, id)
    local db = questieDB()
    local fn = db and db[fname]
    if type(fn) ~= "function" or not id then return nil end
    local ok, r = pcall(fn, id)
    if ok and type(r) == "table" then return r end
    ok, r = pcall(fn, db, id)
    if ok and type(r) == "table" then return r end
end

-- Fallback: find the map with the same name as the zone, among the zones of
-- the continent you're on. (For clients where Questie's zone table differs.)
-- (26.53.68) The continent's maps by name, read once: they were read whole again for every area Questie has no map for.
local byName, namesOf = {}, {}
-- read(continent) -> { { name, mapID } }; kept: what's been read. The first map of a name counts; none read: asked again.
function Q.MapNames(continent, read, kept)
    if kept[continent] then return kept[continent] end
    local names, list = {}, read(continent) or {}
    for _, child in ipairs(list) do
        if child.name and not names[child.name] then names[child.name] = child.mapID end
    end
    if #list > 0 then kept[continent] = names end
    return names
end
local function childMaps(continent) return C_Map.GetMapChildrenInfo(continent, nil, true) end
local function mapByZoneName(areaId)
    if not (C_Map and C_Map.GetAreaInfo and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return nil end
    local name = C_Map.GetAreaInfo(areaId)
    if not name then return nil end
    if byName[name] ~= nil then return byName[name] or nil end
    local map = C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo(map)
    -- Walk up to the continent.
    while info and info.mapType and Enum.UIMapType and info.mapType > Enum.UIMapType.Continent and info.parentMapID do
        info = C_Map.GetMapInfo(info.parentMapID)
    end
    local found = info and C_Map.GetMapChildrenInfo and Q.MapNames(info.mapID, childMaps, namesOf)[name] or false
    byName[name] = found
    return found or nil
end

function Q:UiMapForArea(areaId)
    if QuestieLoader then
        local ok, zdb = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
        if ok and zdb and type(zdb.GetUiMapIdByAreaId) == "function" then
            local ok2, map = pcall(zdb.GetUiMapIdByAreaId, zdb, areaId)
            if ok2 and map then return map end
        end
    end
    return mapByZoneName(areaId)
end

-- Who takes a quest in: { NPC = { ids }, GameObject = { ids } }. Questie calls
-- it `Finisher` (older versions `Finishes`; the raw row is `finishedBy`).
-- Flow read only `Finishes`, so with today's Questie no turn-in ever had a
-- place and finished quests never made the route.
function Q.FinisherOf(quest)
    if type(quest) ~= "table" then return {} end
    local f = quest.Finisher or quest.Finishes
    if type(f) == "table" and (f.NPC or f.GameObject) then
        return { NPC = type(f.NPC) == "table" and f.NPC or nil, GameObject = type(f.GameObject) == "table" and f.GameObject or nil }
    end
    local raw = quest.finishedBy
    if type(raw) == "table" then
        return { NPC = type(raw[1]) == "table" and raw[1] or nil, GameObject = type(raw[2]) == "table" and raw[2] or nil }
    end
    return {}
end

-- Questie spawn tables ({ [areaId] = { {x, y}, ... } }, 0-100 coords) -> at
-- most `cap` map points { map, x, y }, spread over ALL the spawns (every
-- n-th one). Taking the first `cap` instead let one mob with lots of spawns
-- (Defias Bandits) fill the list from one corner of the zone, so the camp
-- you're standing in could be missing and the route skipped the quest.
--   opts.map      your map: its spawns fill the cap first
--   opts.onlyMap  if any spawns are on your map, keep only those
--   opts.mapFor   areaId -> uiMap (tests); default Questie's zone table
--   opts.rest     called after each spawn table: work spread over frames may stop there (26.53.143)
-- Returns points, anyOnYourMap, how many spawns were known.
-- Two passes (count, then pick) so only the kept spots become tables: a quest
-- can have hundreds of spawns and this runs on every route refresh.
local function validSpawn(c) return c[1] and c[1] >= 0 and c[2] and c[2] >= 0 end
function Q.SpreadPoints(spawnTables, cap, opts)
    opts = opts or {}
    local mapFor = opts.mapFor or function(areaId) return Q:UiMapForArea(areaId) end
    local maps = {}
    local function mapOf(areaId)
        local m = maps[areaId]
        if m == nil then m = mapFor(areaId) or false; maps[areaId] = m end
        return m
    end
    local rest = opts.rest or function() end
    local nMine, nAway = 0, 0
    for _, spawns in ipairs(spawnTables or {}) do
        for areaId, list in pairs(spawns or {}) do
            local m = mapOf(areaId)
            if m and type(list) == "table" then
                for _, c in ipairs(list) do
                    if validSpawn(c) then
                        if m == opts.map then nMine = nMine + 1 else nAway = nAway + 1 end
                    end
                end
            end
        end
        rest()
    end
    local takeMine = math.min(cap, nMine)
    local takeAway = (opts.onlyMap and nMine > 0) and 0 or math.max(0, math.min(cap - takeMine, nAway))
    -- The k-th pick of `take` from `count` is spawn number floor((k-1)*count/take)+1.
    local function due(i, k, take, count) return k <= take and i == math.floor((k - 1) * count / take) + 1 end
    local out = {}
    local iMine, kMine, iAway, kAway = 0, 1, 0, 1
    for _, spawns in ipairs(spawnTables or {}) do
        for areaId, list in pairs(spawns or {}) do
            local m = mapOf(areaId)
            if m and type(list) == "table" then
                for _, c in ipairs(list) do
                    if validSpawn(c) then
                        local take
                        if m == opts.map then
                            iMine = iMine + 1
                            take = due(iMine, kMine, takeMine, nMine)
                            if take then kMine = kMine + 1 end
                        else
                            iAway = iAway + 1
                            take = due(iAway, kAway, takeAway, nAway)
                            if take then kAway = kAway + 1 end
                        end
                        if take then out[#out + 1] = { map = m, x = c[1] / 100, y = c[2] / 100 } end
                    end
                end
            end
        end
        rest()
    end
    return out, nMine > 0, nMine + nAway
end

local function zoneIdOf(spawns)
    return (next(spawns or {}))   -- the first zone listed
end

ns:Register("questSource", "questie", {
    order = 10,
    label = "Questie",
    available = function() return questieDB() ~= nil and questieReady() end,
    get = function(id)
        local db = questieDB()
        local ok, q = pcall(db.GetQuest, id)
        if not ok or not q then return nil end
        local starter
        local npcs = q.Starts and q.Starts.NPC
        if npcs and npcs[1] and db.GetNPC then
            -- Questie mixes "." and ":" methods; try both forms.
            local okN, npc = pcall(db.GetNPC, npcs[1])
            if not (okN and type(npc) == "table") then okN, npc = pcall(db.GetNPC, db, npcs[1]) end
            if okN and type(npc) == "table" then
                -- (0.35.860: and its path, when it walks one: WhoGives.lua.)
                starter = { id = npcs[1], name = npc.name, zoneId = zoneIdOf(npc.spawns), spawns = npc.spawns, waypoints = npc.waypoints }
            end
        end
        -- (0.35.1030) Started by an object (the Cozy Sleeping Bag's chain): where it stands, for the steps
        -- that ask for it (Nav/XpBonuses.lua). Kept apart from `starter`: other quests aren't changed.
        local objectStarter
        local objs = (not starter) and q.Starts and q.Starts.GameObject
        if objs and objs[1] and db.GetObject then
            local okO, obj = pcall(db.GetObject, objs[1])
            if not (okO and type(obj) == "table") then okO, obj = pcall(db.GetObject, db, objs[1]) end
            if okO and type(obj) == "table" and obj.spawns then
                objectStarter = { id = objs[1], name = obj.name, zoneId = zoneIdOf(obj.spawns), spawns = obj.spawns, object = true }
            end
        end
        return {
            objectStarter = objectStarter,
            id = id, name = q.name, level = q.level, minLevel = q.requiredLevel or 0,
            zoneId = (q.zoneOrSort and q.zoneOrSort > 0) and q.zoneOrSort or (starter and starter.zoneId),
            starter = starter, raw = q,
            -- Started by an item a mob drops (no NPC to walk to): Q:DropInfo.
            dropItem = (not starter) and q.Starts and q.Starts.Item and q.Starts.Item[1] or nil,
        }
    end,
    -- (26.52.52) The name alone, for a search: far lighter than the whole quest.
    name = function(id)
        local db = questieDB()
        if type(db.QueryQuestSingle) ~= "function" then
            local ok, q = pcall(db.GetQuest, id)
            return ok and q and q.name or nil
        end
        local ok, name = pcall(db.QueryQuestSingle, id, "name")
        return ok and name or nil
    end,
    -- The reputations alone, for a look through every quest (RepGood.lua).
    rep = function(id)
        local db = questieDB()
        if type(db.QueryQuestSingle) ~= "function" then
            local ok, q = pcall(db.GetQuest, id)
            return ok and q and q.reputationReward or nil
        end
        local ok, list = pcall(db.QueryQuestSingle, id, "reputationReward")
        return ok and list or nil
    end,
    allIds = function()
        local db = questieDB()
        local ids = {}
        if db.QuestPointers then
            for id in pairs(db.QuestPointers) do ids[#ids + 1] = id end
        elseif db.GetAllQuestIds then
            local ok, list = pcall(db.GetAllQuestIds)
            if ok and list then for id in pairs(list) do ids[#ids + 1] = id end end
        end
        return ids
    end,
    -- Flow's own availability check (Questie's IsDoable doesn't work on every
    -- client), then Questie's if it answers.
    doable = function(id, q, levelSlack)
        q = q or Q:QuestieGet("GetQuest", id)
        if q and not Q:Available(q, levelSlack) then return false end
        local db = questieDB()
        if type(db.IsDoable) ~= "function" then return nil end
        if ns.leadIns and ns.leadIns.AnyWaived(id) then return true end   -- (an NPC offers it without the part Questie waits for)
        local ok, r = pcall(db.IsDoable, id)
        if ok and r == false then return false end
        return true
    end,
})

-- Can you pick this quest up now? Level, race, class, and the quests that
-- must come first (all of preQuestGroup, any of preQuestSingle), and not
-- blocked by a mutually exclusive quest you've done or are on.
local band = bit and bit.band
-- Is a quest really on offer right now? No game API answers this, so Flow uses:
--   * Questie's event calendar: event / holiday quests (Hallow's End...)
--     only while Questie says the event is on. Quests sorted under a holiday
--     with no calendar entry are treated as off.
--   * what NPCs actually offer: when a quest giver shows you their quests
--     and one Flow expected isn't among them, it's skipped for ten minutes;
--     missing again on a later visit, for a day (ns.db.quests.notOffered).
--     Covers events Questie doesn't know about, and quests in Questie's data
--     with no prerequisites listed (Forever's own quests: "Arugal's Folly"
--     98298 was an Accept step at an NPC who never offered it). (It used to judge from any one conversation, even
--     one with no quest list or while you were accepting, and hid quests the
--     NPC did offer, for a week: 7 at once from one talk.)
local HOLIDAY_SORTS = { [-22] = true, [-284] = true, [-364] = true, [-366] = true, [-369] = true,
    [-370] = true, [-374] = true, [-375] = true, [-376] = true, [-1001] = true, [-1002] = true,
    [-1003] = true, [-1004] = true, [-1005] = true, [-1006] = true, [-1007] = true, [-1008] = true }
local NOT_OFFERED_HIDE = 86400   -- seconds a quest stays skipped once confirmed
local NOT_OFFERED_GAP = 60       -- the two visits must be at least this far apart
local NOT_OFFERED_PAUSE = 600    -- seconds a quest stays skipped after one visit without it
local DIRECT_AFTER_LIST = 30     -- a quest window this soon after the NPC's list came from that list
local QUIET_AFTER = 5            -- seconds after you accept / turn in: the list is changing

Q.HOLIDAY_SORTS = HOLIDAY_SORTS   -- (Events.lua)

-- (0.35.793) Event quests by Events.lua, which reads the dates at every look: the list read once
-- at the first look (Questie empties its own after loading, so it was often empty) and Questie's
-- answer from when the game loaded kept an event that ended while you played going until a reload.
function Q:Offered(id, q)
    if not id then return true end
    local EV = ns.events
    local okE, isEvent, on = false, nil, nil
    if EV and EV.State then okE, isEvent, on = pcall(EV.State, id, q) end
    if okE and isEvent and not on then return false end
    local no = ns.db.quests and ns.db.quests.notOffered and ns.db.quests.notOffered[id]
    if type(no) == "table" then
        local now = time()
        if no.hiddenAt and now - no.hiddenAt < NOT_OFFERED_HIDE then return false end
        if no.firstAt and now - no.firstAt < NOT_OFFERED_PAUSE then return false end
    end
    return true
end

-- At a quest giver: note which quests Flow expected but the NPC didn't offer.
-- Only judged from the NPC's quests on screen, never in the seconds after you
-- accept or turn one in. One visit skips a quest briefly, a second for a day.
local lastQuestChange = 0
ns:On("QUEST_ACCEPTED", function() lastQuestChange = GetTime() end)
ns:On("QUEST_TURNED_IN", function() lastQuestChange = GetTime() end)

-- What this NPC is offering right now: { [id or name] = true }, or nil when
-- the window shows none of their quests (then nothing can be concluded).
-- A list with only quests to hand in counts (nothing new on offer), and so
-- does a quest window the NPC opened straight away (`direct`: they have that
-- one quest and no list): the NPC who gives nothing new never showed a list
-- of quests on offer, so Flow kept sending you back to them.
-- (26.53.166) A repeatable hand-in stands among the quests to hand in, though it isn't in your log: it's on offer.
-- active: the window's, { { questID } }
function Q.HandInsOffered(offered, active)
    for _, info in ipairs(active or {}) do
        if type(info.questID) == "number" and info.questID > 0 and not Q:InLog(info.questID) then offered[info.questID] = true end
    end
    return active ~= nil and #active > 0
end
-- page: the quest whose hand-in page is open (nil: the game says; tests)
function Q.OfferedNow(event, direct, page)
    local offered, any = {}, false
    if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        for _, info in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if info.questID then offered[info.questID] = true end
            if info.title then offered[info.title] = true end
            any = true
        end
        if C_GossipInfo.GetActiveQuests and Q.HandInsOffered(offered, C_GossipInfo.GetActiveQuests()) then any = true end
    elseif event == "QUEST_GREETING" and GetNumAvailableQuests and GetAvailableTitle then
        for i = 1, GetNumAvailableQuests() do
            local title = GetAvailableTitle(i)
            if title then offered[title] = true; any = true end
        end
        if GetNumActiveQuests and (GetNumActiveQuests() or 0) > 0 then any = true end
    elseif direct and event == "QUEST_DETAIL" then
        local id = GetQuestID and GetQuestID()
        local title = GetTitleText and GetTitleText()
        if id and id ~= 0 then offered[id] = true; any = true end
        if title and title ~= "" then offered[title] = true; any = true end
    elseif direct and (event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE") then
        any = true   -- handing one in, nothing new
        -- (26.53.166) One that isn't in your log is a repeatable, open at its own page: that one is on offer. "Not offered by
        -- Witch Doctor Unbagwa: Stranglethorn Fever, skipped for ten minutes", with its page on the screen.
        Q.HandInsOffered(offered, { { questID = page or GetQuestID and ns.api.Safe(GetQuestID()) or nil } })
    end
    return any and offered or nil
end

-- One visit's verdict for quest `id` (seen on offer or not) at time `now`.
-- Returns "pause" (first miss: skipped for ten minutes), "day" (missed again
-- on a later visit: skipped for a day), or nil (nothing new). Pure enough to
-- test. (A day's skip that had run out was never renewed: the quest came back
-- for good.)
-- (0.35.860) info: { npc = their name, escort = true }, kept with it so the held
-- step says who didn't offer it. An escort's giver missing it again is out
-- walking someone else, back in minutes: ten minutes more, never a day.
function Q.NoteOffer(id, onOffer, now, info)
    ns.db.quests.notOffered = ns.db.quests.notOffered or {}
    local list = ns.db.quests.notOffered
    if onOffer then list[id] = nil return nil end
    local e = type(list[id]) == "table" and list[id] or nil
    local npc = type(info) == "table" and info.npc or nil
    local escort = type(info) == "table" and info.escort or nil
    -- (0.35.867) busy: evidence the giver is out on another player's escort (WhoGives.lua WG.Busy),
    -- as of this visit; the held step says so only then.
    local busy = type(info) == "table" and info.busy or nil
    if not e then list[id] = { firstAt = now, npc = npc, escort = escort, busy = busy } return "pause" end
    e.npc, e.escort, e.busy = npc or e.npc, escort or e.escort, busy
    if e.hiddenAt and now - e.hiddenAt < NOT_OFFERED_HIDE then return nil end
    if e.escort then
        if now - (e.firstAt or 0) >= NOT_OFFERED_PAUSE then e.firstAt = now return "pause" end
        return nil
    end
    if now - (e.firstAt or 0) >= NOT_OFFERED_GAP then e.hiddenAt = now return "day" end
    return nil
end

-- (0.35.860) When a quest its giver didn't offer is looked at again (a time), or nil.
function Q.NotOfferedUntil(e)
    if type(e) ~= "table" then return nil end
    if e.hiddenAt then return e.hiddenAt + NOT_OFFERED_HIDE end
    if e.firstAt then return e.firstAt + NOT_OFFERED_PAUSE end
    return nil
end

-- A quest window with no list before it: the NPC has that one quest. Not when
-- their list was just up (you picked from it), and not after a hand-in window
-- (the next part of a chain opens by itself, whatever else they have).
local listAt, handInAt = {}, -DIRECT_AFTER_LIST
function Q.IsDirect(event, guid, now)
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then return false end
    if listAt[guid] and now - listAt[guid] < DIRECT_AFTER_LIST then return false end
    if event == "QUEST_DETAIL" and now - handInAt < DIRECT_AFTER_LIST then return false end
    return true
end

-- Is quest qd one this NPC should be offering you now? Only those are judged:
-- the next part of a chain, a higher-level quest, another class's are never
-- on offer yet, and one talk would have hidden them for ten minutes (two, a
-- day) right when they became yours. One already skipped stays judged, so a
-- second miss still counts.
function Q.Expected(qd, id)
    local no = ns.db.quests.notOffered and ns.db.quests.notOffered[id]
    if type(no) == "table" then return true end
    local ok, yes = pcall(Q.Available, Q, qd)
    return ok and yes == true
end

local function checkOffers(event)
    local guid = ns.api.Safe(UnitGUID("npc"))
    local npcId = guid and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    if not npcId then return end
    local clock = GetTime()
    local direct = Q.IsDirect(event, guid, clock)
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then listAt[guid] = clock end
    if event == "QUEST_COMPLETE" then handInAt = clock end
    if clock - lastQuestChange < QUIET_AFTER then return end
    local npc = Q:QuestieGet("GetNPC", npcId)
    if not npc or not npc.questStarts then return end
    local offered = Q.OfferedNow(event, direct)
    -- (0.35.860) Every talk with a quest giver is kept: which window, how many
    -- quests. "Showed no quests" is said on their quest's step (WhoGives.lua).
    -- (0.35.867) And where you stood and the greeting's words; where a giver who walks a
    -- path did or didn't offer each quest is kept as a fact (shared: Facts.lua).
    local WG = ns.whoGives
    local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos() or nil
    if WG then
        local say
        if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetText then say = ns.api.Safe(C_GossipInfo.GetText())
        elseif event == "QUEST_GREETING" and GetGreetingText then say = ns.api.Safe(GetGreetingText()) end
        pcall(WG.NoteTalk, npcId, npc.name, event, offered, time(), pos, type(say) == "string" and say or nil)
        -- (26.51.7) A talk is a sighting too: which end of their path a walking group is at, and whether it offered quests there.
        if ns.giverEnds and pos then
            pcall(ns.giverEnds.Sighted, npcId, pos, GetSubZoneText and ns.api.Safe(GetSubZoneText()) or nil, guid, time(),
                type(offered) == "table" and next(offered) ~= nil)
        end
        local detail = event == "QUEST_DETAIL" and GetQuestID and ns.api.Safe(GetQuestID()) or nil
        pcall(WG.NoteOffers, npcId, npc, event, offered, detail, pos, function(qid)
            local qd = Q:QuestieGet("GetQuest", qid)
            if not qd or completed[qid] or inLog[qid] then return false, qd and qd.name end
            return Q.Expected(qd, qid), qd.name
        end)
    end
    local starts
    if WG and pos and ns.quests.SpawnPoints and npc.spawns then
        local okS, pts = pcall(ns.quests.SpawnPoints, npc.spawns)
        if okS then starts = pts end
    end
    local walks = WG and WG.PathSpawns(npc.waypoints) ~= nil
    -- (26.51.26) A talk with a giver who walks a road is a contact: where, when, how many quests it showed; and the
    -- quest taken next is noted as theirs, where they offer it (WalkerLog.lua).
    if ns.walkerLog and pos and (event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL") then
        local n, named = 0, 0   -- (as WG.NoteTalk: quests by number, else by name)
        for k in pairs(type(offered) == "table" and offered or {}) do
            if type(k) == "number" then n = n + 1 elseif type(k) == "string" then named = named + 1 end
        end
        if n == 0 then n = named end
        pcall(ns.walkerLog.Talked, npcId, npc.name, n, pos, time(), walks)
    end
    if not offered then return end   -- none of their quests on screen: nothing to conclude
    local now, changed = time(), false
    for _, id in ipairs(npc.questStarts) do
        local qd = Q:QuestieGet("GetQuest", id)
        -- (26.53.166: nor a hand-in a quest of yours needs, which isn't shown while you're short of what it takes.)
        if qd and not completed[id] and not inLog[id] and Q.Expected(qd, id) and not ns.handFirst.Uses(id) then
            local name = qd.name
            local on = offered[id] or (name and offered[name]) or false
            local escort = Q.IsEscortQuest and Q.IsEscortQuest(qd) or nil
            local busy = WG and escort and WG.Busy(true, walks, pos, starts) or nil
            local verdict = Q.NoteOffer(id, on, now, { npc = npc.name, escort = escort or nil, busy = busy or nil })
            if verdict then
                changed = true
                ns:Log("quests", "not offered by " .. tostring(npc.name) .. ": " .. tostring(name) .. " (" .. id .. "), skipped for "
                    .. (verdict == "day" and "a day" or "ten minutes"))
            end
        end
    end
    if changed and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a quest not offered") end
end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
    ns:On(ev, function() ns.perf.Later(0.2, function() pcall(checkOffers, ev) end) end)
end

-- Old-style entries (a time per quest) came from the over-eager check:
-- drop them so the quests it hid come back.
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    local list = saved.quests.notOffered
    if list then
        for id, v in pairs(list) do if type(v) ~= "table" then list[id] = nil end end
    end
end)
-- Quests an NPC didn't offer *you* (race, class, day): per character, and
-- short-lived, so nothing is kept from before.
ns:PerCharacter("quests.notOffered")

-- Quests Questie knows are never offered (removed, broken, other clients).
local function hiddenByQuestie(id)
    if not (id and QuestieLoader and QuestieLoader.ImportModule) then return false end
    local ok, corr = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieCorrections")
    local hidden = ok and type(corr) == "table" and corr.hiddenQuests
    if not (type(hidden) == "table" and hidden[id] ~= nil) then return false end
    -- (0.35.793) Questie hides an event's quests while it's off, as of when the game loaded: one
    -- that began since is on (Events.lua).
    local EV = ns.events
    if EV and EV.State then
        local okE, isEvent, on = pcall(EV.State, id)
        if okE and isEvent and on then return false end
    end
    return true
end

-- Done before: the list read at login, or the game's own flag (the list can
-- be empty a while after login, and a fresh turn-in isn't in it yet).
local function done(id)
    if completed[id] then return true end
    return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) == true or false
end

-- (0.35.806) Why a quest can't be picked up now: a code (and the level or quest it's about), or nil when
-- it can. The same checks as Q:Available, in the same order (Available is this, answered yes or no), so
-- Flow Quest Log's Zones view can say what holds each quest back. No words are made here (the route's
-- scan asks this of thousands of quests): Q.WhyText says it.
--   high (level), outgrown (level), gone, race, class, needs (quest), parent (quest), crumb (quest),
--   crumbOn (quest), offered, exclusive (quest), eligible
-- (0.35.867) ignoreOffered: leave out "its giver didn't offer it" (the held step names what else you lack).
-- A part before it that an NPC has shown isn't needed (LeadIns.lua) holds nothing back.
-- (26.53.69) offered: an NPC has the quest on their window for you now. The game offers only what you can take, so your
-- level, race, class, reputation and the quests before it are the quest data's mistake then. What's left are the reasons
-- a quest you can take isn't one to take: Questie hides it, it's a part of a bigger one, it leads where you've been,
-- or it closes another.
local function waived(id, before)
    local L = ns.leadIns
    return L ~= nil and L.NotNeeded(id, before)
end
function Q:WhyNot(q, levelSlack, ignoreOffered, offered)
    local level = UnitLevel("player")
    if not offered and (q.requiredLevel or 0) > level + (levelSlack or 0) then return "high", q.requiredLevel end
    local maxLevel = not offered and tonumber(q.requiredMaxLevel)
    if maxLevel and maxLevel > 0 and level > maxLevel then return "outgrown", maxLevel end
    local id = q.Id or q.id
    if hiddenByQuestie(id) then return "gone" end
    if band and not offered then
        local _, _, raceID = UnitRace("player")
        local _, _, classID = UnitClass("player")
        if q.requiredRaces and q.requiredRaces ~= 0 and raceID
            and band(q.requiredRaces, 2 ^ (raceID - 1)) == 0 then return "race" end
        if q.requiredClasses and q.requiredClasses ~= 0 and classID
            and band(q.requiredClasses, 2 ^ (classID - 1)) == 0 then return "class" end
    end
    for _, pre in ipairs(not offered and q.preQuestGroup or {}) do
        if not done(pre) and not waived(id, pre) then return "needs", pre end
    end
    local single = not offered and q.preQuestSingle or {}
    if #single > 0 then
        local any = false
        for _, pre in ipairs(single) do if done(pre) or waived(id, pre) then any = true break end end
        if not any then return "needs", single[1] end
    end
    -- A part of a bigger quest: only while that quest is in your log.
    local parent = tonumber(q.parentQuest)
    if parent and parent > 0 and not inLog[parent] then return "parent", parent end
    -- A breadcrumb (it only points you at another quest): not once you're on
    -- or past that quest.
    local crumbFor = tonumber(q.breadcrumbForQuestId)
    if crumbFor and crumbFor > 0 and (done(crumbFor) or inLog[crumbFor]) then return "crumb", crumbFor end
    -- Nor any quest whose next part you're on or past: it's gone then ("makes this quest unavailable once active or
    -- completed", as the quest data has it, and as Questie reads it).
    local nextId = tonumber(q.nextQuestInChain)
    if nextId and nextId > 0 and nextId ~= id and (done(nextId) or inLog[nextId]) then return "crumb", nextId end
    -- The quest a breadcrumb points at: not while the breadcrumb is in your log.
    for _, crumb in ipairs(type(q.breadcrumbs) == "table" and q.breadcrumbs or {}) do
        if inLog[crumb] and not waived(id, crumb) then return "crumbOn", crumb end
    end
    if not (ignoreOffered or offered) and not Q:Offered(id, q) then return "offered" end  -- events, NPCs that don't offer it
    for _, ex in ipairs(q.exclusiveTo or {}) do
        if done(ex) or inLog[ex] then return "exclusive", ex end
    end
    local D = ns.dungeons
    if D and D.Eligible and not offered then
        local ok, fits, what = pcall(D.Eligible, q)
        if ok and fits == false then return "eligible", what end   -- (0.35.867: and what, in words)
    end
    return nil
end

-- Pure: Q:WhyNot's answer in a few words. nameOf(questID) -> its name; level: yours.
function Q.WhyText(code, arg, level, nameOf)
    local function name(id) return tostring(nameOf and id and nameOf(id) or ("quest " .. tostring(id))) end
    if code == "high" then return string.format("from level %s (you're %s)", tostring(arg), tostring(level)) end
    if code == "outgrown" then return string.format("only up to level %s", tostring(arg)) end
    if code == "gone" then return "not offered in this game" end
    if code == "race" then return "for another race or faction" end
    if code == "class" then return "for another class" end
    if code == "needs" then return "after " .. name(arg) end
    if code == "parent" then return "only while " .. name(arg) .. " is in your log" end
    if code == "crumb" then return "it leads to " .. name(arg) .. ", which you're on or past" end
    if code == "crumbOn" then return "hand in " .. name(arg) .. " first: it leads here" end
    if code == "offered" then return "not offered now: an event that's over, or its giver didn't offer it" end
    if code == "exclusive" then return "you took " .. name(arg) .. " instead" end
    if code == "eligible" then return type(arg) == "string" and arg ~= "" and arg or "needs a reputation, skill or spell you don't have" end
    return nil
end

-- Flow's own check, so it holds even where Questie's IsDoable errors:
-- level (and the highest level that still gets it), race, class, the quests
-- that must come first, a part that needs its parent quest on, breadcrumbs,
-- an NPC that didn't offer it, exclusive quests, and reputation, skill,
-- spell and faction (Dungeons.lua's D.Eligible). Q:WhyNot says which.
function Q:Available(q, levelSlack)
    return Q:WhyNot(q, levelSlack) == nil
end

-- Pure: how many quests you have. total: the game's own count (nil: it doesn't say), which has the last word; held: how many
-- Flow has, without the hidden ones; hid: how many of those there are. They take no slot, and whether the game counts them is
-- seen from the count: with them in it, it's that much more than what Flow has.
function Q.CountOf(total, held, hid)
    if type(total) ~= "number" then return held end
    if hid > 0 and total >= held + hid then return total - hid end
    return total
end
-- (26.53.254) The quests in your log, and the most it holds: the one count, for the route's room, Flow Top Bar and the
-- diagnostics. -> n, max
function Q:LogCount()
    local A = ns.api
    local max = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and A.Safe(C_QuestLog.GetMaxNumQuestsCanAccept())
    if type(max) ~= "number" or max <= 0 then max = MAX_QUESTLOG_QUESTS or 20 end
    local held, hid = 0, 0
    for id in pairs(inLog) do if hidden[id] then hid = hid + 1 else held = held + 1 end end
    local total = ns.routeReady.Total()
    return Q.CountOf(total and total - lifted, held, hid), max
end
-- Free quest log slots (the log has a limit; don't plan more pickups than fit).
function Q:FreeSlots()
    local n, max = Q:LogCount()
    return math.max(0, max - n), max
end
-- For the diagnostics: the count, and what it's made of.
function Q.CountLine()
    local n, max = Q:LogCount()
    local held, hid = 0, 0
    for id in pairs(inLog) do held = held + 1; if hidden[id] then hid = hid + 1 end end
    return string.format("quests: %d of %d; the game counts %s, Flow has %d, %d of them hidden", n, max, tostring(ns.routeReady.Total()), held, hid)
end

-------------------------------------------------------------------------------
-- Class quests that teach a spell (Bear Form at 10; classSpells `quest`).
-- "Flow Improvements shows I need Bear Form, the level 10 druid quest, but
-- the Flow Tracker isn't having me go there": the quests to pick up are
-- chosen by zone and level, and a class quest can fall outside both. So the
-- part of its chain you can pick up now is worked out on its own, and the
-- route always carries it (Goals.lua, the pickups).
-------------------------------------------------------------------------------

-- Is a quest for your race and class? (raw: the quest as Questie has it.)
local function forMe(raw)
    if not (band and raw) then return true end
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    if raw.requiredRaces and raw.requiredRaces ~= 0 and raceID
        and band(raw.requiredRaces, 2 ^ (raceID - 1)) == 0 then return false end
    if raw.requiredClasses and raw.requiredClasses ~= 0 and classID
        and band(raw.requiredClasses, 2 ^ (classID - 1)) == 0 then return false end
    return true
end

Q.ForMe = forMe   -- (ClassQuests.lua)

-- Pure: the part of a quest chain to do now, walking back from the quest
-- that teaches the spell over the quests that must come first.
--   get(id) -> { id, name, raw = { preQuestGroup, preQuestSingle } } or nil
--   isDone(id), isInLog(id) -> bool;  mine(q) -> bool (for your race / class)
--   -> "accept", q    pick this one up: everything before it is done
--      "inlog", q     it's in your log already (its objectives are the steps)
--      "done", q      the teaching quest is done
--      "unknown"      the quest data doesn't have the chain
function Q.ChainStep(teach, get, isDone, isInLog, mine)
    local cur = get(teach)
    if not cur then return "unknown" end
    if isDone(teach) then return "done", cur end
    for _ = 1, 12 do
        if isInLog(cur.id) then return "inlog", cur end
        local raw = cur.raw or {}
        local before
        for _, id in ipairs(raw.preQuestGroup or {}) do      -- all of these first
            if not before and not isDone(id) then before = id end
        end
        local single = raw.preQuestSingle or {}              -- and one of these
        if not before and #single > 0 then
            local any = false
            for _, id in ipairs(single) do if isDone(id) then any = true end end
            if not any then
                for _, id in ipairs(single) do
                    local q = get(id)
                    if not before and q and (not mine or mine(q)) then before = id end
                end
                before = before or single[1]
            end
        end
        if not before then return "accept", cur end
        local prev = get(before)
        if not prev then return "unknown" end
        cur = prev
    end
    return "accept", cur
end

-- Pure: the items a quest needs you to bring that aren't objectives (the
-- quest data's "required source items"): a list of item ids. (26.53.166) And what a hand-in takes that calls up one of its
-- mobs (HandFirst.lua), while that's still to do.
function Q.SourceItems(raw)
    local out, seen = {}, {}
    local list = type(raw) == "table" and raw.requiredSourceItems or nil
    local paid = ns.handFirst.Paid(raw)   -- (handed in, and the mob is up: none to get)
    for _, id in ipairs(type(list) == "table" and list or {}) do
        if paid[id] then seen[id] = true end
        if type(id) == "number" and id > 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    for _, id in ipairs(ns.handFirst.Items(raw)) do
        if not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    return out
end
-- (26.53.56) Pure: the quest data's special objectives (what it marks apart from the objectives: who to talk to, where to
-- use a thing) without Questie's own rows for the items it needs first. Such a row has only the item, until Questie draws
-- the quest and lists on it everyone who drops or sells the item: no instruction, and no place to go once you carry it.
-- "I got Cozzle's key and it keeps telling me to go back to Cozzle." SourceItems has those. -> { [as before] = special }
function Q.Marked(raw)
    local out, needed = {}, {}
    for _, id in ipairs(Q.SourceItems(raw)) do needed[id] = true end
    local special = type(raw) == "table" and raw.SpecialObjectives or nil
    for k, so in pairs(type(special) == "table" and special or {}) do
        if type(so) == "table" and not (so.Type == "item" and needed[tonumber(so.Id) or 0] and not so.Icon and not so.RealObjectiveIndex) then out[k] = so end
    end
    return out
end
-- Pure: still to fetch? (You carry none.)
function Q.StillToGet(itemId, have)
    return itemId ~= nil and (tonumber(have) or 0) <= 0
end

-- (0.35.637) Pure: the objective a thing goes into, by what using it does: "Bind Chapter 3" goes into
-- "1/1 Shredder Operating Manual - Chapter 3". The last two words of the use, found in exactly one
-- objective's words (and not as the start of a longer number: "Chapter 1" isn't "Chapter 10").
-- -> its index, or nil (no use, or no single match)
function Q.ObjectiveOfUse(useName, objectives)
    if type(useName) ~= "string" or type(objectives) ~= "table" then return nil end
    local words = {}
    for w in useName:gmatch("%S+") do words[#words + 1] = w end
    if #words < 2 then return nil end
    local tail = (words[#words - 1] .. " " .. words[#words]):lower()
    local found
    for i, o in ipairs(objectives) do
        local t = tostring(o.text or ""):lower()
        local s, e = t:find(tail, 1, true)
        local hit = false
        while s do
            local before, after = t:sub(s - 1, s - 1), t:sub(e + 1, e + 1)
            if not before:match("%w") and not after:match("%w") then hit = true break end
            s, e = t:find(tail, e + 1, true)
        end
        if hit then
            if found then return nil end   -- (two objectives match: can't tell)
            found = i
        end
    end
    return found
end
-- Pure: does a thing only go into an objective that's done already? (The Lost Pages: chapter 3 is
-- bound, so pages 9 to 12 aren't wanted.) useName: what using it does (nil: unknown -> false).
function Q.ForDoneObjective(useName, objectives)
    local i = Q.ObjectiveOfUse(useName, objectives)
    return i ~= nil and objectives[i].finished == true
end

-- Where a quest's chain stands for you: "accept" / "inlog" / "done" /
-- "unknown" (as Q.ChainStep) and the quest to do now. For "what comes before
-- this quest?" (a leftover item's quest that isn't on offer yet).
function Q:ChainNow(id)
    local src = self:Source()
    if not (src and src.get and id) then return "unknown" end
    local ok, state, quest = pcall(Q.ChainStep, id, src.get, done, function(x) return inLog[x] == true end,
        function(x) return forMe(x.raw) end)
    if not ok then return "unknown" end
    return state, quest
end

-- Each spell a class quest teaches that you don't know yet (and are old
-- enough for): { spell, state, quest }. state as Q.ChainStep, or
-- "notOffered" (its giver didn't offer it when you last talked), "level"
-- (the quest needs a higher level).
function Q:ClassQuestSteps()
    local out = {}
    local src = self:Source()
    if not (src and src.get) then return out end
    local _, token = UnitClass("player")
    local level = UnitLevel("player")
    local known = ns.replaced.Have()
    local function isInLog(id) return inLog[id] == true end
    local function mine(q) return forMe(q.raw) end
    for _, s in ipairs(ns:Get("classSpells", token) or {}) do
        if s.quest and not known[s.spell] and (s.level or 0) <= level then
            local entry = { spell = s.spell, state = "unknown" }
            for _, id in ipairs(s.quest) do
                local q = src.get(id)
                if q and mine(q) then
                    entry.state, entry.quest = Q.ChainStep(id, src.get, done, isInLog, mine)
                    local step = entry.quest
                    if entry.state == "accept" and step then
                        if (step.minLevel or 0) > level then entry.state = "level"
                        elseif not Q:Offered(step.id, step.raw) then entry.state = "notOffered" end
                    end
                    break
                end
            end
            out[#out + 1] = entry
        end
    end
    return out
end

-- One line a spell, for /flow nav why.
function Q.ClassQuestLine(e)
    local q = e.quest
    local name = q and q.name or "its quest"
    if e.state == "accept" then
        return string.format("%s: pick up \"%s\"%s", e.spell, name, q.starter and q.starter.name and (" from " .. q.starter.name) or "")
    elseif e.state == "inlog" then return string.format("%s: \"%s\" is in your log", e.spell, name)
    elseif e.state == "done" then return string.format("%s: its quest is done", e.spell)
    elseif e.state == "level" then return string.format("%s: \"%s\" needs level %d", e.spell, name, q and q.minLevel or 0)
    elseif e.state == "notOffered" then return string.format("%s: \"%s\" wasn't offered when you last talked to its giver", e.spell, name) end
    return string.format("%s: Flow's quest data doesn't have its class quest here", e.spell)
end

-- The route step for a spell's class quest ("pickup:5928") and a few words
-- about it ("Heeding the Call from Turak Runetotem"), from the last look
-- (Goals.lua keeps it in Q.classSteps); nil when there's nothing to pick up.
function Q.ClassQuestKey(spell, steps)
    for _, e in ipairs(steps or Q.classSteps or {}) do
        -- In your log already (a part of the chain): its turn-in's step.
        if e.spell == spell and e.state == "inlog" and e.quest and e.quest.id then
            return tostring(e.quest.id) .. ":done", "\"" .. (e.quest.name or "its quest") .. "\" is in your log"
        end
        if e.spell == spell and e.state == "accept" and e.quest and e.quest.id then
            local who = e.quest.starter and e.quest.starter.name
            return "pickup:" .. e.quest.id, (e.quest.name or "its quest") .. (who and (" from " .. who) or "")
        end
    end
end

-- The game's own marker for a quest in your log (its "next waypoint"), where
-- this client has one: { map, x, y }, or nil. For quests and objectives
-- Flow's quest data has no place for (WoW: Forever's own quests).
function Q.GameWaypoint(id)
    if not (id and C_QuestLog and C_QuestLog.GetNextWaypoint) then return nil end
    local ok, map, x, y = pcall(C_QuestLog.GetNextWaypoint, id)
    if not ok then return nil end
    local S = ns.api.Safe
    map, x, y = S(map), S(x), S(y)
    if type(map) == "number" and type(x) == "number" and type(y) == "number" and (x > 0 or y > 0) then
        return { map = map, x = x, y = y }
    end
    return nil
end

-- LibQuestDB-1.0 (MIT, also covers Forever-only quests by name/level).
-- PLACEHOLDER: wire up once we confirm its API in game.

-------------------------------------------------------------------------------
-- Picking a source
-------------------------------------------------------------------------------

function Q:Source()
    local best, bestOrder
    for _, src in ns:Each("questSource") do
        local ok, avail = pcall(src.available)
        if ok and avail and (not bestOrder or (src.order or 100) < bestOrder) then
            best, bestOrder = src, src.order or 100
        end
    end
    return best
end

function Q:ZoneName(zoneId)
    if not zoneId then return "?" end
    if C_Map and C_Map.GetAreaInfo then
        local name = C_Map.GetAreaInfo(zoneId)
        if name then return name end
    end
    return "zone " .. zoneId
end

-------------------------------------------------------------------------------
-- Missed quests: doable quests in the zone you're in and zones you've already
-- quested in (Q.PickupZones), that you haven't done and aren't on. Expensive (thousands of quests), so it's
-- computed out of combat and cached until a quest is turned in or you level.
-------------------------------------------------------------------------------

local missedCache      -- last finished result (kept while a new one is computed)
local dirty = true
local running = false

-- A map as Questie's area id (nil if unknown). A sub-zone map (a town,
-- a cave) falls back to the zone it's in.
local function areaOf(map)
    if not (map and QuestieLoader) then return nil end
    local ok, zdb = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
    if not (ok and zdb and type(zdb.GetAreaIdByUiMapId) == "function") then return nil end
    for _ = 1, 3 do
        local ok2, area = pcall(zdb.GetAreaIdByUiMapId, zdb, map)   -- (it errors when it can't tell)
        if ok2 and area then return area end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
        if not (info and info.parentMapID and info.parentMapID > 0 and (info.mapType or 0) > zoneType) then
            return nil
        end
        map = info.parentMapID
    end
end
-- Your zone.
function Q:HereArea()
    return areaOf(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
end
-- (26.52.17) The zones you picked, as Questie's area ids: { [area] = true }. A zone you picked but haven't
-- quested in, and don't stand in, was never looked through: ticking it put no quests on the route until you got there.
function Q:PickedAreas()
    local out = {}
    for zone in pairs(ns.db and ns.db.nav and ns.nav and ns.nav.ZonesSel() or {}) do
        local area = areaOf(zone)
        if area then out[area] = true end
    end
    return out
end

-- Zones whose quests count for "Accept:" steps: where you've finished
-- quests, where the quests in your log are, the zone you're standing in, and the zones you picked.
-- (Only the first used to count, so a brand-new character, who has finished
-- nothing, got no pickups at all: no arrow to the first quest giver.)
--   done, log : { [questId] = true };  get(id) -> { zoneId } or nil
--   here      : your zone's area id;   yield : called after each quest (P.Spread's breathe: it rests when its time is up)
--   picked    : { [area id] = true } the zones you picked (26.52.17)
function Q.PickupZones(done, log, get, here, yield, picked)
    -- (The numbers first: a quest handed in while this rests changes the lists it goes through.)
    local zones, all = {}, {}
    for _, ids in ipairs({ done or {}, log or {} }) do
        for id in pairs(ids) do all[#all + 1] = id end
    end
    for _, id in ipairs(all) do
        local q = get(id)
        if q and q.zoneId then zones[q.zoneId] = true end
        if yield then yield() end
    end
    if here then zones[here] = true end
    for area in pairs(picked or {}) do zones[area] = true end
    return zones
end

-- A quest counts when its zone, or its quest giver's zone, is one of those.
function Q.InPickupZone(q, zones)
    if not q then return false end
    if q.zoneId and zones[q.zoneId] then return true end
    return (q.starter and q.starter.zoneId and zones[q.starter.zoneId]) and true or false
end

-- The quest a quest leads to, for you: Questie's answer (a chain split by class or race has a part for each), else the
-- quest data's. nil: none.
function Q.NextOf(id, raw)
    local db = questieDB()
    if db and type(db.GetNextQuestInChain) == "function" then
        local ok, n = pcall(db.GetNextQuestInChain, id)
        if ok and type(n) == "number" and n > 0 then return n end
    end
    local n = raw and tonumber(raw.nextQuestInChain)
    return n and n > 0 and n or nil
end

-- (0.35.939) The next part of a chain you're in the middle of isn't a "low-level quest". The sleeping bag
-- chain (level 22, 24, 24, 32, 32, 32) was begun at level 34: its first hand-in was on the route, and the
-- level 24 parts after it would never have been offered ("Low-level quests" is off as it comes), so the
-- chain stopped there without a word. A quest under the low-level limit is still offered when a part
-- before it is in your log now, or you handed one in within Q.CHAIN_KEEP seconds: you chose this chain.
-- Not "any part before is done": that would bring back every grey follow-up you ever walked past.
--   raw: { preQuestSingle, preQuestGroup }; inLogNow: { [id] = true }; handedAt: { [id] = time() }
-- Returns the part before that keeps it (a quest ID), or nil.
Q.CHAIN_KEEP = 3 * 86400
function Q.ContinuesChain(raw, inLogNow, handedAt, now, keep)
    if type(raw) ~= "table" then return nil end
    keep = keep or Q.CHAIN_KEEP
    for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        local list = raw[field]
        if type(list) == "number" then list = { list } end
        for _, id in ipairs(type(list) == "table" and list or {}) do
            if inLogNow and inLogNow[id] then return id end
            local at = handedAt and handedAt[id]
            if at and now and now - at >= 0 and now - at <= keep then return id end
        end
    end
    return nil
end

-- (26.53.69) Is quest `q` one to pick up? The one rule: the look below asks it of every quest there is, and the quest on
-- your screen is asked by itself, at once (OffRoute.lua, OR.Judge).
--   zones: Q.PickupZones' (nil: any); level: yours; src: the quest data;
--   offered: an NPC has it on their window for you now: you stand in its zone, and can take it (Q:WhyNot)
-- -> "take", or why not: "zone", "level", "notDoable"
-- (0.35.1030) A boon's chain goes to zones you haven't quested in (Westfall, Loch Modan): with "Get my XP bonuses"
-- ticked its quests count wherever they are (Nav/XpBonuses.lua). So does one you added by name in Flow Planner, and one you
-- dropped for now that it's time for (ForNow.lua).
function Q.AskedAnywhere(id)
    return ((ns.xpBonus and ns.xpBonus.Allows(id)) or ns.flowPlan.Wants(id) or ns.forNow.Due(id)) and true or false
end
function Q.PickUp(q, zones, level, src, offered)
    if not q then return "zone" end
    if offered then return Q:WhyNot(q.raw or {}, 0, true, true) and "notDoable" or "take" end
    if zones and not (Q.InPickupZone(q, zones) or Q.AskedAnywhere(q.id)) then return "zone" end
    if (q.minLevel or 0) > level then return "level" end
    if src.doable and src.doable(q.id, q.raw) == false then return "notDoable" end
    return "take"
end

-- Runs the scan a few ms a frame (pausing in combat). (26.53.68: by time. It took 150 quests a frame whatever they cost: 20 ms
-- where many of them are for you.)
Q.SCAN_PERF, Q.ITEMS_PERF = "quests: what there is to pick up", "quests: what the quests ahead need"
local function scan(src)
    running = true
    local level, began = UnitLevel("player"), GetTime()
    ns.perf.Spread(Q.SCAN_PERF, function(breathe)
        local zones = Q.PickupZones(completed, inLog, src.get, Q:HereArea(), breathe, Q:PickedAreas())
        -- What leads to each quest. Whether one waits for it is asked as things are then, not here: where you are
        -- and what your route does first decide it (LeadIns.lua, L.Hold).
        local prevOf = {}   -- next part -> the parts before it
        local function link(nextId, id)
            if not nextId or nextId == id then return end
            prevOf[nextId] = prevOf[nextId] or {}
            prevOf[nextId][id] = true
        end
        for id in pairs(inLog) do
            local raw = Q:QuestieGet("GetQuest", id)
            link(raw and Q.NextOf(id, raw), id)
        end
        local out, stats = {}, { scanned = 0, here = 0, level = 0, notDoable = 0 }
        for _, id in ipairs(src.allIds()) do
            if not completed[id] and not inLog[id] then
                local q = src.get(id)
                if q and q.raw and (tonumber(q.raw.nextQuestInChain) or 0) > 0 then link(Q.NextOf(id, q.raw), id) end
                stats.scanned = stats.scanned + 1
                local what = Q.PickUp(q, zones, level, src)
                if what ~= "zone" then stats.here = stats.here + 1 end
                if what == "take" then out[#out + 1] = q
                elseif stats[what] then stats[what] = stats[what] + 1 end
            end
            breathe()
        end
        -- (26.52.17: the zones looked through: OffRoute.lua says why a quest isn't a step.)
        Q.prevOf, Q.scanZones = prevOf, zones
        if ns.leadIns then ns.leadIns.Forget() end
        stats.kept = #out
        Q.scanStats = stats
        table.sort(out, function(a, b) return (a.level or 0) > (b.level or 0) end)
        return out
    end, function(ok, result)
        if not ok then
            running = false
            -- (Always logged: a failed scan means no quests to pick up at all.)
            ns:Log("quests", "quest scan failed: " .. tostring(result))
            Q.scanStats = { failed = tostring(result) }
            if ns.db.rotation.debug then ns:Print("missed quests: " .. tostring(result)) end
            -- Try again in a while (it used to stay empty until a turn-in).
            C_Timer.After(30, function() dirty = true end)
            return
        end
        missedCache, running, Q.missedFrom = result, false, began
        if ns.advisor then ns.advisor.Schedule() end
        -- The route's "Accept:" steps come from this list: re-plan now
        -- (it used to wait for the 30 s refresh).
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("quests to pick up worked out") end
    end, ns.perf.OutOfFights(1))
end

-- Returns the last finished list (may be nil while the first scan runs) and
-- starts a fresh scan in the background if anything changed. The list is
-- checked against your quest log right now: a quest you just accepted (or
-- turned in) is gone at once, not after the scan.
function Q:Missed()
    local src = self:Source()
    if not src then return nil end
    -- (26.53.81) Nothing in a dungeon goes by it: it's looked through again once you're out.
    if dirty and not running and not (missedCache and ns.Paused()) then
        dirty = false
        scan(src)
    end
    if not missedCache then return nil end
    local out, L = {}, ns.leadIns
    for _, q in ipairs(missedCache) do
        -- (Also: a quest its giver just didn't offer goes at once, and one whose next part you took.)
        if not inLog[q.id] and not completed[q.id] and Q:Offered(q.id, q.raw) and not Q.Past(q.raw)
            and not (L and L.Hold(q.id)) and not ns.forNow.Waiting(q.id) then out[#out + 1] = q end   -- (dropped for now: ForNow.lua)
    end
    return out
end
-- Is a quest gone because you're on or past the one it leads to?
function Q.Past(raw)
    local n = type(raw) == "table" and tonumber(raw.nextQuestInChain) or 0
    return n > 0 and n ~= (raw.Id or raw.id) and (inLog[n] or completed[n]) and true or false
end
-- The whole of the last look, the ones that wait for a lead-in too (LeadIns.lua asks of them).
function Q:MissedAll() return missedCache or {} end
function Q:MissedRaw(id)
    for _, q in ipairs(missedCache or {}) do
        if q.id == id then return not inLog[id] and not completed[id] and Q:Offered(id, q.raw) and not ns.forNow.Waiting(id) and q or nil end
    end
    return nil
end
-- A quest an NPC offers though the look left it out (a part before it wasn't done): among them now. -> added?
function Q:AddMissed(id)
    if not missedCache then return false end
    for _, q in ipairs(missedCache) do if q.id == id then return false end end
    local src = self:Source()
    local ok, q = pcall(function() return src and src.get(id) end)
    if not (ok and type(q) == "table") or not Q:Available(q.raw or {}) then return false end
    missedCache[#missedCache + 1] = q
    return true
end

function Q:MissedScanning() return running end
-- (26.53.69) When the look that Q:Missed answers from began: it knows the quests that changed hands before then, and none
-- after. math.huge: there's no quest data to look through, so nothing to wait for. nil: the first look isn't over.
function Q:MissedFrom()
    if not self:Source() then return math.huge end
    return Q.missedFrom
end

-- (0.35.860) The quests Q:Missed leaves out only because their giver didn't
-- offer them when you talked: { { quest, entry } }. The pickups source lists
-- them as held, with the reason, instead of dropping them without a word.
function Q:NotOfferedNow()
    local out = {}
    local list = ns.db.quests and ns.db.quests.notOffered
    if not (missedCache and type(list) == "table") then return out end
    for _, q in ipairs(missedCache) do
        local e = list[q.id]
        if type(e) == "table" and not inLog[q.id] and not completed[q.id] and not Q:Offered(q.id, q.raw) then
            out[#out + 1] = { quest = q, entry = e }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Quests that start from an item a mob drops ("This item begins a quest").
-- Questie marks every spawn of every mob that drops it with a "!" on the map
-- and minimap, which buries the map. Flow says it once instead: a line in
-- the Flow Tracker when those mobs are near you, and a "!" on their
-- nameplates (QuestMarks.lua); Flow's setup suggestions offer to turn
-- Questie's drop markers off. (26.52.77) Only for a drop likely enough to be
-- worth killing for: DropChance.lua.
-------------------------------------------------------------------------------

-- quest id -> { item, itemId, mobs = { names }, spawns = { tables }, list = { { id, name, rate, spawns } }, objects = { spawns },
--   kinds, zones = how many kinds of mob drop it and over how many zones, many = Questie: too many sources } or false
local dropCache = {}
-- breathe: called between the mobs (ns.perf.Spread's), for a caller that works over frames (DropLines.lua).
function Q:DropInfo(q, breathe)
    if not (q and q.dropItem) then return nil end
    local c = dropCache[q.id]
    if c ~= nil then return c or nil end
    local item = self:QuestieGet("GetItem", q.dropItem)
    if not item then dropCache[q.id] = false return nil end
    local info = { item = item.name or "an item", itemId = q.dropItem, mobs = {}, spawns = {}, list = {}, objects = {}, kinds = 0, zones = 0,
        many = Q.TooManySources(q.dropItem) or nil }
    local names, zones = {}, {}
    for _, npcId in ipairs(item.npcDrops or {}) do
        local npc = self:QuestieGet("GetNPC", npcId)
        if npc and npc.name then
            info.mobs[#info.mobs + 1] = npc.name
            if npc.spawns then info.spawns[#info.spawns + 1] = npc.spawns end
            info.list[#info.list + 1] = { id = npcId, name = npc.name, spawns = npc.spawns, rate = Q.DropRate(questieDB(), q.dropItem, npcId) }
            if not names[npc.name] then names[npc.name] = true; info.kinds = info.kinds + 1 end
            for zone in pairs(type(npc.spawns) == "table" and npc.spawns or {}) do
                if not zones[zone] then zones[zone] = true; info.zones = info.zones + 1 end
            end
        end
        if breathe then breathe() end
    end
    for _, objId in ipairs(item.objectDrops or {}) do
        local o = self:QuestieGet("GetObject", objId)
        if o and o.spawns then info.spawns[#info.spawns + 1] = o.spawns; info.objects[#info.objects + 1] = o.spawns end
    end
    dropCache[q.id] = info
    return info
end

-- Drop-started quests you could do now (from the missed-quests list, not
-- more than 3 levels above you): { { quest, info } }.
function Q.DropsFrom(list, level, infoOf)
    local out = {}
    for _, q in ipairs(list or {}) do
        if q.dropItem and (q.level or 0) <= level + 3 then
            local d = infoOf(q)
            if d and #d.mobs > 0 then out[#out + 1] = { quest = q, info = d } end
        end
    end
    return out
end
function Q:Drops()
    return Q.DropsFrom(self:Missed(), UnitLevel("player"), function(q) return self:DropInfo(q) end)
end

-- The nearest drop-started quest whose mobs are within `radius` of any centre
-- ({ cont, wx, wy }), or nil: { item, mob, quest, words = how likely }. Only mobs worth killing for it (26.52.77).
local dropPoints = {}   -- "questId:map" -> world points
function Q:DropNear(map, centres, radius)
    local best, bestD
    for _, d in ipairs(self:Drops()) do
        local near = ns.dropChance.Near(d.info)
        local key = d.quest.id .. ":" .. tostring(map) .. ":" .. #near.mobs
        local pts = dropPoints[key]
        if not pts then
            pts = {}
            for _, pt in ipairs(#near.mobs > 0 and Q.SpreadPoints(near.spawns, 60, { map = map, onlyMap = true }) or {}) do
                local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
                if wx then pts[#pts + 1] = { cont = cont, wx = wx, wy = wy } end
            end
            dropPoints[key] = pts
        end
        for _, pt in ipairs(pts) do
            for _, c in ipairs(centres) do
                if c.cont == pt.cont then
                    local dd = (pt.wx - c.wx) ^ 2 + (pt.wy - c.wy) ^ 2
                    if dd <= radius * radius and (not bestD or dd < bestD) then
                        best, bestD = { item = d.info.item, mob = near.mobs[1].name, words = near.mobs[1].words, quest = d.quest.name }, dd
                    end
                end
            end
        end
    end
    return best
end

local function invalidate() dirty = true end
local itemsAnew   -- (what the quests ahead need is looked through again: below)
function Q:MarkDirty() dirty = true; itemsAnew() end   -- (Events.lua: an event began or ended)
-- (26.52.17) Pure: is a picked zone among those the last look didn't go through?
function Q.NotLooked(picked, zones)
    for area in pairs(picked or {}) do if not (zones and zones[area]) then return true end end
    return false
end
-- The zones picked changed: a new one is looked through now, not at the next turn-in. -> a look is wanted
function Q:ZonesPicked()
    local new = Q.NotLooked(self:PickedAreas(), Q.scanZones)
    if new then dirty = true; itemsAnew() end
    return new
end
ns:On("QUEST_TURNED_IN", invalidate)
ns:On("QUEST_ACCEPTED", invalidate)
ns:On("QUEST_REMOVED", invalidate)   -- (one dropped, or its lead-in, can be taken again)
ns:On("PLAYER_LEVEL_UP", invalidate)
ns:On("ZONE_CHANGED_NEW_AREA", invalidate)   -- a new zone's quest givers count while you're there

ns.commands.missed = function()
    local src = Q:Source()
    if not src then
        ns:Print("no quest database found. Install Questie and QuestieDB to spot missed quests.")
        return
    end
    local list = Q:Missed()
    if not list then
        ns:Print("checking your quest history in the background... try again in a few seconds.")
        return
    end
    ns:Print(string.format("%d quest(s) you haven't done, in this zone and zones you've quested in (source: %s):", #list, src.label))
    for i = 1, math.min(15, #list) do
        local q = list[i]
        print(string.format("  [%d] %s - %s%s", q.level or 0, q.name or ("quest " .. q.id),
            q.starter and q.starter.name or "?",
            q.starter and q.starter.zoneId and (", " .. Q:ZoneName(q.starter.zoneId)) or ""))
    end
end

-------------------------------------------------------------------------------
-- Items your quests need: for keep decisions in your bags.
--   now      : item objectives of quests in your log
--   upcoming : item objectives of quests you haven't done, can do within a
--              few levels, in zones you've quested in (or class quests)
-- Returns { [itemID] = { quest = name, level = n, inLog = bool, refused = why } } (may be
-- incomplete while the background scan runs). Needs Questie for full data.
--
-- (26.53.70) refused: every quest coming up that asks for it is one your route won't send you to as you've set it
-- (Q.ComingRefused), so it keeps only what can't easily be had again (Disposition.lua's questNeeds). "Why are there so
-- many stacks of silk staying in my bag?": 169 Silk Cloth stood by for A Donation of Silk, which asks for level 26 and
-- is a level 60 quest: the bags went by the first number, the route by the second.
-------------------------------------------------------------------------------

local questItems, qiDirty, qiRunning = {}, true, false
-- (26.52.53) Looked through before the quest data was in (the bags ask right after login, Questie takes some seconds):
-- only your log's items are in it, so it's done again once the data is there. It stayed that way until your next
-- quest or level, and an upcoming quest's things read "no quest Flow knows of".
Q.itemsEarly = false
function Q.ItemsDue(dirty, early, ready) return (dirty or (early and ready)) and true or false end
local UPCOMING_LEVELS = 3

-- refused: why the route won't send you to this one (a quest coming up; nil: it counts)
local function addItems(map, quest, id, inLog, refused)
    for _, od in ipairs(quest.ObjectiveData or {}) do
        if od.Type == "item" and od.Id then
            local cur = map[od.Id]
            if not cur or (inLog and not cur.inLog) then
                -- (26.51.44) later: a quest coming up asks for it too, so a quest you're on doesn't
                -- keep only the number it asks for (Disposition.lua's questNeeds). (laterOut: one that's refused does.)
                local before = cur and not cur.inLog
                map[od.Id] = { quest = quest.name, level = quest.level, inLog = inLog, questID = id, refused = refused,
                    later = before and not cur.refused or nil, laterOut = before and cur.refused and true or nil }
            elseif cur.inLog and not inLog then
                if refused then cur.laterOut = true else cur.later = true end
            elseif not inLog and ((cur.refused and not refused)
                    or (not cur.refused) == (not refused) and (quest.level or 0) < (cur.level or 0)) then
                -- (26.53.11) Two quests coming up ask for it: the one you'll do first is named, and its level is
                -- what the "easy to buy back" rule goes by (Disposition.lua D.ComingLetGo). One that counts goes before
                -- one that doesn't.
                cur.quest, cur.level, cur.questID, cur.refused = quest.name, quest.level, id, refused
            end
        end
    end
end

Q.AddQuestItems = addItems   -- (tests)

-- (26.53.70) Is a quest coming up one the route will never send you to, as you've set it? The one judgement for what your
-- bags keep things for, by the route's own rules: the level it takes (Q.LevelFits, a dungeon's by its dungeon), your
-- Low-level quests tick, and what you skipped until you clear it.
-- Only a refusal that lasts lets things go. Not one that passes: a level or two more (it's judged UPCOMING_LEVELS on, as
-- far as "coming up" looks), a full log, a part before it, professions mode, a custom route, a zone not ticked now, a
-- dungeon you haven't picked. Nor one you take by hand: an object's quest, a city's.
--   q: { id, level }; o: Q.ComingRules'
-- -> nil (it counts), or "hidden", "high", "low"
function Q.ComingRefused(q, o)
    if o.reading then return nil end
    local level, code = tonumber(q.level) or 0, nil
    if o.hidden(q.id) then code = "hidden"
    elseif level > 0 then   -- (0: the data doesn't say)
        local fits, dungeon = Q.LevelFits(q.id, level, o.level + UPCOMING_LEVELS)
        if not fits then code = "high"
        elseif not (o.low or dungeon) and level < o.level - ns.nav.LOW_QUEST_BELOW and not o.continues(q) then code = "low" end
    end
    return code and not o.asked(q) and code or nil
end
-- What it goes by, now: { level, low (your Low-level tick), reading (the dungeons' quests aren't read yet),
--   asked(q) (yours: your class's, one you picked or added, a run's, a boon's, one a quest of yours makes a step),
--   hidden(id), continues(q) (the next part of a chain you're doing) }
function Q.ComingRules()
    local N, D = ns.nav, ns.dungeons
    local picked, hidden = ns.focus.Sets(), ns.db.nav.hidden or {}
    local handedAt, now = ns.journal and ns.journal.HandedAt and ns.journal.HandedAt() or {}, time()
    return {
        level = ns.api.Safe(UnitLevel("player")) or 0, low = N:YourTick("lowQuests"), reading = D.Indexing(),
        asked = function(q)
            local class = q.raw and tonumber(q.raw.requiredClasses) or 0
            return class ~= 0 or picked[q.id] or Q.AskedAnywhere(q.id) or (Q.handOver and Q.handOver[q.id]) or D:Claims(q.id) or false
        end,
        hidden = function(id) return hidden["pickup:" .. id] == true end,   -- (a time or a level there: it comes back)
        continues = function(q) return Q.ContinuesChain(q.raw, inLog, handedAt, now) and true or false end,
    }
end
-- All of that which can change without a new look through the quests, in a word.
function Q.ComingStamp()
    local N, D = ns.nav, ns.dungeons
    local list = {}
    for id in pairs((ns.focus.Sets())) do list[#list + 1] = "c" .. id end
    for key, v in pairs(ns.db.nav.hidden or {}) do if v == true and tostring(key):find("^pickup:") then list[#list + 1] = key end end
    for _, key in ipairs(D:PreparedKeys()) do list[#list + 1] = "d" .. tostring(key) end
    table.sort(list)
    return table.concat({ tostring(ns.api.Safe(UnitLevel("player"))), Q.Above(), tostring(N:YourTick("lowQuests")), tostring(D.Indexing()),
        table.concat(list, ",") }, "|")
end
-- Pure: why, for the reason your things show.
function Q.ComingWords(code, name, questLevel)
    name = tostring(name or "a quest coming up")
    if code == "hidden" then return "you skipped " .. name end
    name = string.format("%s (level %s)", name, tostring(questLevel or "?"))
    if code == "low" then return name .. " is low-level for you, and those are off your route" end
    return name .. " is too high for you to be sent to"
end

local function asksItems(raw)
    for _, od in ipairs(raw.ObjectiveData) do if od.Type == "item" and od.Id then return true end end
    return false
end
local coming = {}   -- the quests coming up that ask for items, of the last look: { { id, level, raw }, ... }
local judgedBy      -- Q.ComingStamp as they were judged (nil: not yet)
Q.comingOut = {}    -- [quest id] = why it's refused
local function judge(map, breathe)
    judgedBy = Q.ComingStamp()
    local rules, out = Q.ComingRules(), {}
    for _, q in ipairs(coming) do
        out[q.id] = Q.ComingRefused(q, rules)
        addItems(map, q.raw, q.id, false, out[q.id])
        breathe()
    end
    Q.comingOut = out
end
local function addLog(map)
    for id in pairs(inLog) do
        local q = Q:QuestieGet("GetQuest", id)
        if q then
            addItems(map, q, id, true)
            -- (26.53.166) What a hand-in takes that calls up one of its mobs (HandFirst.lua).
            local asks = {}
            for i, item in ipairs(ns.handFirst.Kept(q)) do asks[i] = { Type = "item", Id = item } end
            if #asks > 0 then addItems(map, { name = q.name, level = q.level, ObjectiveData = asks }, id, true) end
        end
    end
end

local function scanQuestItems()
    qiRunning = true
    local level = UnitLevel("player")
    local map = {}
    ns.perf.Spread(Q.ITEMS_PERF, function(breathe)
        addLog(map)
        local src = Q:Source()
        Q.itemsEarly = not src
        if not (src and src.label == "Questie") then return end
        local zones, found = Q.PickupZones(completed, inLog, src.get, Q:HereArea(), breathe, Q:PickedAreas()), {}
        for _, id in ipairs(src.allIds()) do
            if not completed[id] and not inLog[id] then
                local q = Q:QuestieGet("GetQuest", id)
                if q and (q.requiredLevel or 0) <= level + UPCOMING_LEVELS and q.ObjectiveData and asksItems(q) then
                    local zone = q.zoneOrSort and q.zoneOrSort > 0 and q.zoneOrSort
                    local classQuest = q.requiredClasses and q.requiredClasses ~= 0
                    if classQuest or (zone and zones[zone]) or Q.AskedAnywhere(id) then
                        local doable = src.doable and src.doable(id, q, UPCOMING_LEVELS)
                        if doable ~= false then found[#found + 1] = { id = id, level = q.level, raw = q } end
                    end
                end
            end
            breathe()
        end
        coming = found
        judge(map, breathe)
    end, function(ok, err)
        if not ok then ns:Log("quests", "what the quests ahead need: " .. tostring(err)) end
        questItems, qiRunning = map, false
        if ns.disposition then ns.disposition:Invalidate() end
    end, ns.perf.OutOfFights(1))
end

-- Pure: do two lists say the same of everything? (What a verdict reads of them.)
function Q.SameItems(a, b)
    for id, x in pairs(a) do
        local y = b[id]
        if not y then return false end
        for _, k in ipairs({ "questID", "level", "inLog", "later", "laterOut", "refused" }) do if x[k] ~= y[k] then return false end end
    end
    for id in pairs(b) do if not a[id] then return false end end
    return true
end
-- (26.53.70) Your steps were gathered again, which every change of what you've picked does (N:Collect): was what the quests
-- coming up are judged by among it? Then those of the last look are judged again, and your things are decided again only
-- when that changed something. -> judged again?
function Q:ComingAgain()
    if qiRunning or not judgedBy then return false end
    if qiDirty then self:QuestItems() return true end   -- (a level, a quest or a zone more: all of it is looked through)
    if Q.ComingStamp() == judgedBy then return false end
    qiRunning = true
    local map = {}
    ns.perf.Spread(Q.ITEMS_PERF, function(breathe)
        addLog(map)
        judge(map, breathe)
    end, function(ok, err)
        qiRunning = false
        if not ok then ns:Log("quests", "the quests ahead, judged again: " .. tostring(err)) return end
        local same = Q.SameItems(questItems, map)
        questItems = map
        if not same and ns.disposition then ns.disposition:Invalidate() end
    end, ns.perf.OutOfFights(1))
    return true
end
itemsAnew = function() qiDirty = true end
-- The diagnostics' "quests coming up": how many count for your bags, how many don't, and what you hold for those.
function Q.ComingLines()
    local n, by = 0, { high = 0, low = 0, hidden = 0 }
    for _, code in pairs(Q.comingOut) do n, by[code] = n + 1, by[code] + 1 end
    local out = { string.format("Flow: quests coming up that ask for items: %d; %d of them your route won't send you to, and they keep only what can't be had again (%d too high, %d low-level, %d you skipped)%s",
        #coming, n, by.high, by.low, by.hidden, qiRunning and "; being looked at now" or "") }
    local list = {}
    for id, need in pairs(questItems) do
        local held = (need.refused or need.laterOut) and (tonumber(ns.api.Safe(ns.api.Count(id))) or 0) + (tonumber(ns.skillPlan.BankCount(id)) or 0) or 0
        if held > 0 then
            list[#list + 1] = string.format("  %s x%d: %s", tostring(ns.api.ItemInfo(id) or ns.itemName.Diag(id)), held,
                need.inLog and "a quest in your log keeps the number it asks for; one coming up is refused" or Q.ComingWords(need.refused, need.quest, need.level))
        end
    end
    table.sort(list)
    for i = 1, math.min(12, #list) do out[#out + 1] = list[i] end
    if #list > 12 then out[#out + 1] = string.format("  and %d more", #list - 12) end
    return out
end

function Q:QuestItems()
    if not qiRunning and Q.ItemsDue(qiDirty, Q.itemsEarly, Q.itemsEarly and Q:Source() ~= nil) then
        qiDirty = false
        -- What your log asks for counts at once (0.35.340): the scan below
        -- takes a moment (longer in a fight), and until it ended a quest you
        -- had just accepted, or any quest right after login, kept nothing.
        addLog(questItems)
        scanQuestItems()
    end
    return questItems
end

for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do
    ns:On(ev, function() qiDirty = true end)
end

-- (26.51.44) Pure: how many of an item the quests in your log ask for, all of them together (you hold them
-- until you hand the quest in, so the number asked, not the number left). quests: { { data = Questie's
-- ObjectiveData, objs = the game's objectives, in the same order } }. -> the number; nil when none asks for
-- it, or one doesn't say how many (then all of it is kept, as before). "All 8 Bloodbelly Fish are kept,
-- where the quest needs 2."
function Q.CountAsked(itemId, quests)
    local total, found = 0, false
    for _, q in ipairs(quests or {}) do
        for i, od in ipairs(type(q.data) == "table" and q.data or {}) do
            if od.Type == "item" and od.Id == itemId then
                local o = type(q.objs) == "table" and q.objs[i]
                local need = type(o) == "table" and tonumber(ns.api.Safe(o.numRequired))
                if not need then return nil end
                total, found = total + need, true
            end
        end
    end
    return found and total or nil
end
-- The same, read from your log now.
function Q:CountInLog(itemId)
    if not (itemId and C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local quests = {}
    for id in pairs(inLog) do
        local raw = Q:QuestieGet("GetQuest", id)
        if raw and raw.ObjectiveData then
            local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
            quests[#quests + 1] = { data = raw.ObjectiveData, objs = ok and objs or nil }
        end
        -- (26.53.166: for a hand-in that calls up its mob. Not sure how many it takes: all of it is kept.)
        for _, item in ipairs(ns.handFirst.Kept(raw)) do
            if item == itemId then
                local n, sure = ns.handFirst.Want(raw, item)
                quests[#quests + 1] = { data = { { Type = "item", Id = item } }, objs = { { numRequired = sure and n or nil } } }
            end
        end
    end
    return Q.CountAsked(itemId, quests)
end
