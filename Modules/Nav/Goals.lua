-- Navigation goals from your quest log.
--   finished quest      -> go to the NPC (or object) that takes it
--   kill objective      -> nearest spawn of that mob
--   collect objective   -> nearest mob/object that drops the item
--   use/click objective -> nearest spawn of that object
-- Locations come from Questie + QuestieDB (read at runtime, see QuestData.lua).
-- Without them, the game's own quest waypoint is used where the client has one.

local _, ns = ...

local MAX_POINTS = 80   -- spawns per goal

-- Daily quest? (Questie quest flags; 0x1000 is the daily flag.)
local function isDaily(quest)
    return quest and quest.questFlags and bit and bit.band(quest.questFlags, 0x1000) ~= 0 or false
end

-- Pure: has the game marked a quest failed? isFailed: what C_QuestLog.IsFailed
-- gave; isComplete: the older quest log's sixth value (-1 = failed).
-- (0.35.418: Flow read only "complete or not". With the escort of Free From
-- the Hold gone, the route went on pointing at the end of the escort.)
function ns.quests.Failed(isFailed, isComplete)
    return isFailed == true or isComplete == -1
end
-- The game's word on one quest log line, by either way of asking.
local function readFailed(index, questID)
    local ok, failed = pcall(function()
        local a = C_QuestLog and C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID)
        local b = GetQuestLogTitle and select(6, GetQuestLogTitle(index))
        return ns.quests.Failed(a, b)
    end)
    return ok and failed == true
end
-- The quests you're on that the game's list leaves out (a folded heading, one just taken: QuestData.lua Q.Unlisted),
-- asked for by their numbers. out: the list so far; o (tests) = { ids, isOn(id), title(id), complete(id), objectives(id) }
function ns.quests.AddUnlisted(out, o)
    local C = C_QuestLog
    o = o or { ids = ns.quests:LogIds(), isOn = ns.quests.IsOnQuest,
        title = function(id) return C.GetTitleForQuestID and ns.api.Safe(C.GetTitleForQuestID(id)) end,
        complete = function(id) return C.IsComplete and C.IsComplete(id) or false end,
        objectives = function(id) return C.GetQuestObjectives(id) end }
    local has, more = {}, {}
    for _, q in ipairs(out) do has[q.id] = true end
    for id in pairs(o.ids or {}) do if not has[id] and o.isOn(id) then more[#more + 1] = id end end
    table.sort(more)
    for _, id in ipairs(more) do
        local raw = ns.quests:QuestieGet("GetQuest", id)
        local q = { id = id, title = o.title(id) or (raw and raw.name) or ("quest " .. id), level = raw and raw.level, complete = o.complete(id), failed = false,
            objectives = {}, unlisted = true }
        for _, ob in ipairs(o.objectives(id) or {}) do q.objectives[#q.objectives + 1] = { text = ob.text, finished = ob.finished, type = ob.type, objectiveType = ob.objectiveType } end
        out[#out + 1] = q
    end
    return out
end
-- Your quest log: { { id, title, complete, failed, header, objectives = { {text, finished} } } }
-- header: the log's heading the quest stands under (its zone or dungeon, as the game files it; 0.35.916).
local function questLog()
    local out = {}
    local header
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and info.isHeader then header = info.title end
            if info and not info.isHeader and info.questID then
                local q = { id = info.questID, title = info.title, level = info.level, header = header, objectives = {} }   -- (level: the game's own, 0.35.848)
                q.complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) or false
                q.failed = readFailed(i, info.questID)
                for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                    q.objectives[#q.objectives + 1] = { text = o.text, finished = o.finished, type = o.type, objectiveType = o.objectiveType }   -- (type: "reputation": RepKill.lua; both: LearnQuest.lua)
                end
                out[#out + 1] = q
            end
        end
        ns.quests.AddUnlisted(out)
    elseif GetNumQuestLogEntries then
        for i = 1, GetNumQuestLogEntries() do
            local title, qLevel, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
            if isHeader then header = title end
            if not isHeader and id then
                local q = { id = id, title = title, level = qLevel, header = header, complete = isComplete == 1, failed = ns.quests.Failed(nil, isComplete), objectives = {} }
                for j = 1, GetNumQuestLeaderBoards(i) do
                    local text, otype, finished = GetQuestLogLeaderBoard(j, i)
                    q.objectives[#q.objectives + 1] = { text = text, finished = finished, type = otype }
                end
                out[#out + 1] = q
            end
        end
    end
    return out
end
-- (0.35.916) The same for other files: the Flow Tracker's dungeon group reads it (DungeonTracker.lua), and its
-- tests stand in for it.
ns.quests.Log = questLog
-- (26.53.81) The lines of one quest as the game has them now ({ text, finished }), without reading the rest of the log.
function ns.quests.Objectives(id) return C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id) or nil end

-- (0.35.637) What using an item does, as the game names it ("Bind Chapter 1"), or nil while the game
-- hasn't sent the item yet (asked for, so the next look has it).
local function itemUse(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not (get and id) then return nil end
    local ok, name = pcall(get, id)
    if ok and type(name) == "string" then return name end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
end

-- Questie modules use a mix of "." and ":" calls; try both.
local function call(db, fname, id)
    local fn = db[fname]
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, id)
    if ok and type(r) == "table" then return r end
    ok, r = pcall(fn, db, id)
    if ok and type(r) == "table" then return r end
end

-- Questie spawn tables are { [areaId] = { {x, y}, ... } } in 0-100 coords.
local function addSpawns(points, spawns, cap, onlyMap)
    for areaId, list in pairs(spawns or {}) do
        local map = ns.quests:UiMapForArea(areaId)
        if map and (not onlyMap or map == onlyMap) then
            for _, c in ipairs(list) do
                if #points >= (cap or MAX_POINTS) then return end
                if c[1] and c[1] >= 0 and c[2] and c[2] >= 0 then
                    points[#points + 1] = { map = map, x = c[1] / 100, y = c[2] / 100 }
                end
            end
        end
    end
end

-- Spawn tables -> at most MAX_POINTS spots, spread over all of them with the
-- ones on your map first (ns.quests.SpreadPoints): every mob that drops the
-- item gets its share, not just the first one listed.
-- rest: questGoals' (nil: in one go).
local function pointsFrom(tables, rest)
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
    local pts, _, known = ns.quests.SpreadPoints(tables, MAX_POINTS, { map = map, rest = rest })
    return pts, known
end

-- Adds the NPC's / object's spawn table to `tables`; returns its name (and the NPC).
local function npcSpawns(db, tables, id)
    local npc = call(db, "GetNPC", id)
    if npc and npc.spawns then tables[#tables + 1] = npc.spawns end
    return npc and npc.name, npc
end

local function objectSpawns(db, tables, id)
    local obj = call(db, "GetObject", id)
    if obj and obj.spawns then tables[#tables + 1] = obj.spawns end
    return obj and obj.name
end
ns.quests.LogEntries = questLog  -- shared with SkillPlan.lua

-- (26.53.17) The step for an objective that asks you to learn something (LearnQuest.lua): at the trainer the quest data
-- names, else at whoever Flow knows teaches it, else at the game's own marker for the quest.
function ns.quests.LessonStep(q, index, obj, key, title, level, lesson, teacher, waypoint, myLevel)
    local LQ = ns.learnQuest
    local who, points = teacher and teacher.name, {}
    if teacher and teacher.spawns then points = pointsFrom({ teacher.spawns }) end
    local names = who and { who } or LQ.Teachers(lesson)
    if #points == 0 then
        if #names > 0 and ns.quests.NPCsByName then ns.quests:NPCsByName(names) end
        for _, npc in ipairs(names) do for _, pt in ipairs(ns.places:Points(npc)) do points[#points + 1] = pt end end
    end
    if #points == 0 then points = { waypoint(q.id) } end
    if lesson.name == "" then lesson.name = ns.quests.Words(obj.text, "what your quest log says") end
    local g = LQ.Fields(lesson, { title = title, text = ns.ProgressText(obj.text), who = who or names[1], placed = #points > 0,
        level = myLevel or UnitLevel("player"), seen = ns.db.mount.riding, have = ns.mounts.Have() })
    LQ.asked[lesson.name:lower()] = true
    g.key, g.points, g.title, g.level, g.questId, g.objective = key, points, title, level, q.id, index
    g.npcs = #names > 0 and names or nil
    if #points == 0 and not g.blockedBy then
        g.blockedBy = "Flow doesn't know where " .. (who or names[1] or "a trainer for it") .. " is. Your quest log says how."
        g.blockedShort = ns.nav.NO_SPOT
    end
    return g
end

-- The goals for one quest: its turn-in, and (while unfinished) a goal per
-- objective you still need. Used for your own log and for a party member's
-- quests (Party.lua: "help Bob").
--   q    = { id, title, complete, objectives = { { text, finished, have, need } } }
--   opts = { prefix = "help:" (key prefix), who = "Bob" (shown in the text),
--            skip = function(key) -> true to leave a goal out,
--            unplaced = {} (gets { id, title, why } for what can't be placed),
--            rest = function(what) called between its pieces, never inside a pcall: a gathering spread over frames may
--                   stop there (logSteps). One quest is no small piece: a thing that drops all over the world has
--                   hundreds of mobs to look up (26.53.143) }
-- Appends to `goals`. A quest Flow can't place used to drop off the route
-- without a word ("Dirt-stained Map"); `unplaced` says which and why, for
-- /flow nav why and the diagnostics.
local function questGoals(db, q, goals, opts)
    opts = opts or {}
    local prefix, skip = opts.prefix or "", opts.skip or function() return false end
    local rest = opts.rest or function() end
    local whose = opts.who and (opts.who .. ": ") or ""
    local function cant(why)
        if opts.unplaced then opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = why } end
    end
    -- The game's own marker for one of your quests ({ map, x, y } or nil):
    -- where Flow goes when its quest data has no place (opts.waypoint: tests).
    local waypoint = opts.waypoint or ns.quests.GameWaypoint or function() return nil end
    local missing = {}   -- unfinished objectives with no place: { key, text, why, kind }
    local quest = call(db, "GetQuest", q.id)
    if not quest then
        cant("Questie doesn't know this quest (a WoW: Forever one?), so Flow has no place for it")
        -- Still on your route: at the game's marker, else listed with the reason.
        local key = prefix .. q.id .. ":wp"
        if not opts.who and not skip(key) then
            local wp = waypoint(q.id)
            goals[#goals + 1] = {
                key = key, points = wp and { wp } or {}, title = q.title, kind = q.complete and "turnin" or "use",
                area = (wp and not q.complete) or nil,
                text = (q.complete and "Turn in: " or "") .. (q.title or "a quest"),
                details = { "Quest: " .. (q.title or "?"),
                            wp and "Flow's quest data doesn't have this quest: the arrow goes to the game's own marker for it."
                                or "Flow's quest data doesn't have this quest." },
                finished = q.complete and true or nil,   -- (26.52.13: below)
                blockedBy = (not wp) and "Flow doesn't know where: its quest data doesn't have this quest (a WoW: Forever one?). Your quest log says how." or nil,
                blockedShort = (not wp) and ns.nav.NO_SPOT or nil,
            }
        end
        return
    end
    local title = q.title or quest.name
    -- Who gives the quest, and where: for a failed quest, and for an escort.
    local startSpawns, starter = {}, nil
    local starts = type(quest.Starts) == "table" and quest.Starts or {}
    for _, id in ipairs(starts.NPC or {}) do starter = npcSpawns(db, startSpawns, id) or starter end
    for _, id in ipairs(starts.GameObject or {}) do starter = objectSpawns(db, startSpawns, id) or starter end
    -- Failed (the escort died or vanished, the time ran out): nothing in it
    -- can be done or handed in any more. One step instead of its objectives
    -- and its hand-in: abandon it, and take it again where it's given.
    if q.failed and not opts.who then
        local key = prefix .. q.id .. ":failed"
        if not skip(key) then
            local pts = pointsFrom(startSpawns)
            local g = {
                key = key, points = pts, npcs = starter and { starter } or nil, title = title, level = quest.level,
                kind = "use", failed = true,
                text = ns.quests.FailedText(title),
                details = ns.quests.FailedLines(title, starter),
                blockedBy = #pts == 0 and ("Flow doesn't know where " .. (starter or "its giver") .. " stands. Abandon it in your quest log and take it again.") or nil,
                blockedShort = #pts == 0 and ns.nav.NO_SPOT or nil,
            }
            -- (26.51.26) An escort's: why it failed, when Flow could tell, and where its giver who walks a road offers
            -- it again when they next come by (Quests/WalkerLog.lua).
            if ns.walkerLog then
                pcall(ns.walkerLog.DecorateFailed, g, q.id, type(starts.NPC) == "table" and starts.NPC[1] or nil, starter,
                    ns.quests.IsEscortQuest and ns.quests.IsEscortQuest(quest) or false)
                if g.blockedBy and #(g.points or {}) > 0 then g.blockedBy, g.blockedShort = nil, nil end
            end
            pcall(ns.startedLog.DecorateFailed, g, q.id)   -- (26.53.232: why, for any quest that starts at once)
            goals[#goals + 1] = g
        end
        return
    end
    opts.starter = starter   -- (the escort note below)
    -- Where the quest is handed in. For unfinished quests this is a later
    -- step that the planner puts after the objectives (deps), so it can
    -- decide "finish, then turn in on the way".
    local turnSpawns, who = {}, nil
    local fin = ns.quests.FinisherOf(quest)
    for _, id in ipairs(fin.NPC or {}) do
        who = npcSpawns(db, turnSpawns, id) or who
    end
    local thing
    for _, id in ipairs(fin.GameObject or {}) do
        local name = objectSpawns(db, turnSpawns, id)
        if name then who, thing = name, true end
    end
    local turnIn = {
        key = prefix .. q.id .. ":done", weight = 0.8, points = pointsFrom(turnSpawns), level = quest.level,
        npcs = who and { who } or nil, thing = thing,   -- (a poster or a book is clicked, not talked to: StepSay.lua)
        kind = isDaily(quest) and "daily" or "turnin",
        title = title, helping = opts.who,
        text = whose .. "Turn in: " .. (title or "quest"),
        details = { (q.complete and "Quest complete. " or "After the objectives. ")
            .. "Hand it in to " .. (who or "the quest giver") .. "." },
        deps = {},
        -- (26.52.13) Nothing left to do but hand it in: only a crossing or your own choice may delay it (HandIns.lua).
        finished = (q.complete and not opts.who) and true or nil,
    }
    -- Finished, and its items sit in your bags: the hand-in frees those slots
    -- (QuestBags.lua). With nearly full bags it stays on the route and comes early.
    if q.complete and not opts.who and ns.questBags then pcall(ns.questBags.MarkTurnIn, turnIn, q.id) end
    if not skip(turnIn.key) then goals[#goals + 1] = turnIn end
    -- Nowhere in the quest data: where it was handed in before (LearnedSpots).
    if #turnIn.points == 0 and ns.learnedSpots then
        local pts = ns.learnedSpots.Points(q.id, "done")
        if pts then
            turnIn.points = pts
            table.insert(turnIn.details, "Flow's quest data has no place for it: this is where it was handed in before.")
        end
    end
    if #turnIn.points == 0 then
        cant("Flow doesn't know where it's handed in (" .. (who or "no NPC or object in Questie") .. ")")
        -- A finished quest with nowhere known to hand it in: the game's own
        -- marker, else listed with the reason ("Searching for the Lost Satchel").
        if q.complete and not opts.who then
            local wp = waypoint(q.id)
            if wp then
                turnIn.points = { wp }
                table.insert(turnIn.details, "Flow's quest data has no place for it: the arrow goes to the game's own marker.")
            else
                turnIn.blockedBy = "Flow doesn't know where it's handed in" .. (who and (" (" .. who .. ")") or "") .. ". Your quest log says who to."
                turnIn.blockedShort = ns.nav.NO_SPOT
                local inside = ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(q.id)
                if inside then
                    turnIn.blockedBy = "Handed in inside " .. inside .. (who and (" (" .. who .. ")") or "") .. ": a dungeon, so it isn't on your route. The dungeon run brings you there."
                    turnIn.blockedShort = "in " .. inside
                end
            end
        end
    end
    if q.complete then return end
    local inBank = {}   -- objectives whose things lie in your bank: { id, name, n }
    local heldAway = 0  -- of those, the ones Flow Banker parked for a hand-in across the sea
    local firstGoal = #goals + 1   -- (this quest's objective steps start here: HoldTogether)
    for i, obj in ipairs(q.objectives) do
        local od = quest.ObjectiveData and quest.ObjectiveData[i]
        -- "Raise your X skill to N": planned by SkillPlan.lua (gather,
        -- smelt, craft), not by walking to the trainer.
        local skillObj = obj.text and ns.skillPlan and ns.skillPlan.ParseObjective(obj.text)
        local key = prefix .. q.id .. ":" .. i
        -- (26.53.17) It asks you to learn something from a trainer ("Learn: Apprentice Riding", which the quest data
        -- files as a creature, the trainer: it was a mob to kill). A trainer's step, with the lesson's price: LearnQuest.lua.
        local lesson, teacher
        if not obj.finished and not skillObj then
            lesson, teacher = ns.learnQuest.Of(obj, od, quest, function(what, id) return call(db, what, id) end)
        end
        if lesson and opts.who then
            cant(string.format("objective %d (%s): only they can learn it", i, tostring(obj.text or "?")))
        elseif lesson then
            table.insert(turnIn.deps, key)
            if not skip(key) then goals[#goals + 1] = ns.quests.LessonStep(q, i, obj, key, title, quest.level, lesson, teacher, waypoint, opts.level) end
        end
        if not obj.finished and not od and not skillObj and not lesson then
            cant(string.format("objective %d (%s): Questie has no data for it", i, tostring(obj.text or "?")))
            missing[#missing + 1] = { key = key, text = obj.text, why = "Questie has no data for it", kind = "use" }
        end
        -- (What it collects lies in your bank: you have it. No step to go and
        -- collect it again, 0.35.351; Flow Banker brings it out when the
        -- quest can go on.)
        -- (0.35.400: the counts from the objective's own words where the game gives
        -- no numbers: without them one in the bank counted as enough of five, and
        -- the step said "take 1" of each.)
        local haveN, needN = ns.quests.Counts(obj)
        local banked = od and od.Type == "item" and not opts.who and ns.questBags and ns.questBags.InBank(od.Id, needN, haveN)
        -- (0.35.398: and a step to go and take it out, so the hand-in can be planned.)
        if banked and not obj.finished then
            local it = call(db, "GetItem", od.Id)
            inBank[#inBank + 1] = { id = od.Id, name = it and it.name or "what it asks for",
                n = ns.quests.FromBank(needN, haveN) }
        end
        -- (26.52.122) In your mail, or some there and some in the bank: you have it too. Nowhere to go and collect it:
        -- a locked step says so, and the step to a mailbox is BuySteps.lua's (BS.QuestMail).
        local mailed = od and od.Type == "item" and not opts.who and not obj.finished and not banked
            and ns.questHeld.Where(ns.questHeld.InBank(od.Id), ns.questHeld.InMail(od.Id), needN, haveN) or nil
        if mailed and not skillObj then
            table.insert(turnIn.deps, key)
            if not skip(key) then
                goals[#goals + 1] = { key = key, points = {}, title = title, level = quest.level, kind = "collect", item = od.Id, mailed = true,
                    text = (title and (title .. ": ") or "") .. tostring(ns.ProgressText(obj.text or "?")), details = { "Quest: " .. (title or "?"), ns.questHeld.Line(mailed) },
                    blockedBy = ns.questHeld.Line(mailed), blockedShort = ns.questHeld.WORDS[mailed] }
            end
        end
        if not obj.finished and od and not skillObj and not banked and not mailed and not lesson then
            local spawns, verb, what, elite = {}, nil, nil, false
            local waitsFor   -- (0.35.525) another quest in your log hands it over: { id, name }
            local targets = {}  -- mob / NPC names (the arrow finds their nameplates in the area)
            local givers = {}   -- who hands the thing over, when nothing drops it
            local holders = {}  -- the things in the world it's picked up from (0.35.508)
            local mobs = {}     -- { name, min, max, rate }: their levels, and how often they drop it (0.35.232)
            local mobIds = {}   -- (0.35.802) their NPC numbers: a held step's mob says so in its tooltip (HeldTip.lua)
            local toolName      -- (0.35.830) what you use on them, for a kill-credit objective
            if od.Type == "monster" then
                local npcRaw
                what, npcRaw = npcSpawns(db, spawns, od.Id); verb = "Kill"
                if what then targets[#targets + 1] = what end
                if what then mobs[#mobs + 1] = { id = od.Id, name = what, min = npcRaw and npcRaw.minLevel, max = npcRaw and npcRaw.maxLevel } end
                if what then mobIds[#mobIds + 1] = od.Id end
                -- Elite mobs (Questie rank 1+): flagged and planned later; bring a friend.
                if npcRaw and (npcRaw.rank or 0) >= 1 then elite = true end
                -- (26.53.20) Not everyone an objective is about is there to be killed: QuestGivers.lua, QG.Deed.
                local deed = ns.questGivers.DeedOf(od, obj.text, quest, targets)
                verb = deed == "talk" and "Speak with" or deed == "use" and "Use" or "Kill"
                -- (Healed, tamed, looked at, waited for: no fight to be too hard. Someone to wait for is no mob at all.)
                if deed == "use" then
                    elite = false
                    if od.Icon == ns.questGivers.ICON.event then mobs, mobIds = {}, {} end
                end
            elseif od.Type == "object" then
                what = objectSpawns(db, spawns, od.Id); verb = "Use"
            elseif od.Type == "killcredit" then
                -- (0.35.830) Counted for one creature but done to the ones it lists: "Kodos tamed 0/5"
                -- is done with the Kodo Kombobulator on the Aged, Dying and Ancient Kodos out in the
                -- Kodo Graveyard, and counted back at Smeed. Flow had no place for this kind, so the
                -- step went to the quest's other spot ("Lure the Kodos to Smeed"), the camp, where
                -- there are no kodos. Its place is where those creatures are; with none known it
                -- falls back to that spot as before (the objectives Flow can't place, below).
                local anyNormal, anyElite = false, false
                for _, npcId in ipairs(ns.quests.ActedOn(od)) do
                    local name, npcRaw = npcSpawns(db, spawns, npcId)
                    if name then
                        targets[#targets + 1] = name
                        mobs[#mobs + 1] = { id = npcId, name = name, min = npcRaw and npcRaw.minLevel, max = npcRaw and npcRaw.maxLevel }
                        mobIds[#mobIds + 1] = npcId
                        if npcRaw and (npcRaw.rank or 0) >= 1 then anyElite = true else anyNormal = true end
                    end
                end
                elite = anyElite and not anyNormal
                -- Done with a thing the quest gives you (the Kombobulator): you use it on them, not kill them.
                local toolId = ns.quests.ToolOf(quest)
                local tool = toolId and call(db, "GetItem", toolId)
                toolName = tool and tool.name or (toolId and (ns.itemName.Of(toolId) or "what the quest gave you")) or nil
                local deed = ns.questGivers.DeedOf(od, obj.text, quest, targets)   -- (26.53.20)
                verb = deed == "talk" and "Speak with" or (toolId or deed == "use") and "Use" or "Kill"
                what = #targets > 0 and ns.quests.OrList(targets) or od.Text
            elseif od.Type == "event" and type(od.Coordinates) == "table" then
                -- "Cleanse the Thunderhorn Water Well": something to do at a
                -- place. Questie has the place (the quest's trigger spot).
                spawns[#spawns + 1] = od.Coordinates
                verb, what = "Go to", od.Text or obj.text
            elseif od.Type == "item" then
                local item = call(db, "GetItem", od.Id)
                verb = "Collect"; what = item and item.name
                -- A quest in your log hands it over: wait for that one's hand-in.
                if not opts.who then
                    local fromId, fromLog = ns.quests.RewardFrom(ns.quests.RewardsOf(item, od.Id), q.id,
                        function(id) return ns.quests:InLog(id) end,
                        function(id) return ns.quests.IsCompleted ~= nil and ns.quests:IsCompleted(id) or false end)
                    if not (fromId and fromLog) then
                        -- (0.35.526) No reward list: the one it "drops" from takes another quest of yours in.
                        local hand = ns.quests.HandInFor(item and item.npcDrops, q.id, ns.quests:LogIds(),
                            function(id) return ns.quests.FinisherNPCs(db, id) end)
                        if hand then fromId, fromLog = hand, true end
                    end
                    -- (0.35.561) None of yours: a quest the friendly NPC offers, not taken yet.
                    local offered, offeredBy
                    if not (fromId and fromLog) then
                        local mine = UnitFactionGroup and UnitFactionGroup("player")
                        local friendlyTo = ns.places and ns.places.FriendlyTo
                        offered, offeredBy = ns.quests.OfferFor(item and item.npcDrops, q.id, ns.quests:LogIds(),
                            function(id) return ns.quests.IsCompleted ~= nil and ns.quests:IsCompleted(id) or false end,
                            function(npcId) local n = call(db, "GetNPC", npcId); return n and n.questStarts end,
                            function(npcId)
                                local n = call(db, "GetNPC", npcId)
                                local f = n and n.friendlyToFaction
                                if not (f and f ~= "") then return false end
                                if ns.mobSides and ns.mobSides.Of(npcId) == "fight" then return false end   -- (26.52.41: "friendly" in the data only)
                                return not friendlyTo or friendlyTo(f, mine) and true or false
                            end)
                    end
                    if fromId and fromLog then
                        local from = call(db, "GetQuest", fromId)
                        waitsFor = { id = fromId, name = from and from.name or ("quest " .. fromId) }
                    elseif offered then
                        local from = call(db, "GetQuest", offered)
                        -- (0.35.596) What that quest asks you to bring: Pixel's Warsong Saw Blades is taken
                        -- and handed in at once, for a Deadly Blunderbuss ("Required items" on its first page).
                        local asks = {}
                        for _, o in pairs(type(from and from.ObjectiveData) == "table" and from.ObjectiveData or {}) do
                            if o.Type == "item" and type(o.Id) == "number" then
                                local it = call(db, "GetItem", o.Id)
                                asks[#asks + 1] = { id = o.Id, name = it and it.name or ns.itemName.InStep(o.Id) }
                            end
                        end
                        waitsFor = { id = offered, name = from and from.name or ("quest " .. offered), pickup = true, npc = offeredBy,
                            level = from and from.level, asks = asks }
                    end
                end
                -- Elite only if EVERY mob that drops it is elite (one elite
                -- among normal kobolds doesn't make the objective elite).
                local anyNormal, anyElite = false, false
                for _, npcId in ipairs(item and item.npcDrops or {}) do
                    local dropper, npcRaw = npcSpawns(db, spawns, npcId)
                    if dropper then targets[#targets + 1] = dropper end
                    if dropper then
                        mobs[#mobs + 1] = { id = npcId, name = dropper, min = npcRaw and npcRaw.minLevel, max = npcRaw and npcRaw.maxLevel,
                                            rate = ns.quests.DropRate(db, od.Id, npcId),
                                            -- (0.35.984: its rank and how many places it's seen, for the step's words: DropperText.lua)
                                            rank = npcRaw and npcRaw.rank, spots = ns.quests.SpawnCount(npcRaw and npcRaw.spawns) }
                        mobIds[#mobIds + 1] = npcId
                    end
                    if npcRaw and (npcRaw.rank or 0) >= 1 then anyElite = true else anyNormal = true end
                    rest("what drops it")
                end
                elite = anyElite and not anyNormal
                for _, objId in ipairs(item and item.objectDrops or {}) do
                    local holder = objectSpawns(db, spawns, objId)
                    if holder then holders[#holders + 1] = holder end
                    rest("what holds it")
                end
                -- Nothing drops it and nothing holds it, but the quest data lists who
                -- has it (0.35.387: The Warsong Reports' three "updates" are handed
                -- over by the scout, the runner and the outrider, whom the data files
                -- as the items' vendors): that's where to go.
                if #spawns == 0 then
                    for _, npcId in ipairs(ns.quests.Givers(item)) do
                        local giver = npcSpawns(db, spawns, npcId)
                        if giver then targets[#targets + 1] = giver; givers[#givers + 1] = giver end
                    end
                end
            end
            -- (26.53.20) Someone to speak to is no fight: not elite, no mobs to look for or time, and no level to wait for.
            local talk = verb == "Speak with"
            if talk then elite, mobs, mobIds = false, {}, {} end
            local points, known = pointsFrom(spawns, function() rest("its spots") end)
            -- A quest 3+ levels above you (orange or red): its mobs hit hard.
            -- Planned later, like elites, so the easier ones come first.
            local myLevel = opts.level or UnitLevel("player")
            -- (26.52.43: a dungeon's quest goes by its dungeon's levels: Q.LevelFits.)
            local within, fit = ns.quests.LevelFits(q.id, quest.level, myLevel)
            local hard = not within and not talk
            local hardWords = fit and (fit.words .. ", so its mobs hit hard.")
                or string.format("Level %d: above your limit for quest levels (Flow menu, Quest levels), so its mobs hit hard.", quest.level or 0)
            -- Solo, these stay off the route (listed, locked) until you can do
            -- them; in a group, or with holding turned off, they're routed.
            --   hard: until you're within 2 levels (at 18, a level-21 quest's
            --         mobs kill you over and over); not held when every mob it
            --         needs is known and within 2 levels of you.
            --   elite: until you're ELITE_SOLO_ABOVE levels above its mobs (or
            --         the quest, when their levels aren't known).
            local held
            if (hard or elite) and #points > 0 and ns.quests.HoldHard() then
                local mobMax
                for _, m in ipairs(mobs) do
                    if not m.max then mobMax = nil; break end
                    mobMax = math.max(mobMax or 0, m.max)
                end
                local grouped = opts.grouped
                if grouped == nil then grouped = opts.who ~= nil or (IsInGroup ~= nil and IsInGroup()) end
                -- (26.53.200: nor one that has begun: StartedQuest.lua.)
                if not grouped and not (not opts.who and ns.startedQuest.Running(q.id)) then
                    if hard and not (mobMax and mobMax - myLevel < ns.quests.HardAbove()) then
                        held = fit and fit.from or (quest.level or 0) - ns.quests.HardAbove() + 1
                    end
                    if elite then
                        local soloAt = (mobMax or quest.level or 0) + ns.quests.ELITE_SOLO_ABOVE
                        if myLevel < soloAt then held = math.max(held or 0, soloAt) end
                    end
                end
            end
            if waitsFor and waitsFor.pickup then
                -- (0.35.561) Not taken yet: its pickup first; then (in your log) its own steps.
                table.insert(turnIn.deps, "pickup:" .. waitsFor.id)
                turnIn.details = turnIn.details or {}
                table.insert(turnIn.details, string.format("%s: given for %s, which you haven't taken yet: pick it up first, then do what it asks.",
                    tostring(what or obj.text or "?"), waitsFor.name))
                cant(string.format("objective %d (%s): handed over for %s [%d], not taken yet, so its pickup comes first",
                    i, tostring(obj.text or "?"), waitsFor.name, waitsFor.id))
                -- (0.35.566) The pickup itself, wherever you are: the quests to pick up
                -- are only the ones near you, and from Dustwallow Marsh Pixel's wasn't one,
                -- so the hand-in waited on a step nothing made. (The pickups list leaves
                -- this quest to this step: ns.quests.handOver.)
                local pk = "pickup:" .. waitsFor.id
                local have
                for _, gg in ipairs(goals) do if gg.key == pk then have = true end end
                if not have and waitsFor.npc then
                    local ps = {}
                    local giver = npcSpawns(db, ps, waitsFor.npc)
                    local pts = pointsFrom(ps)
                    if #pts > 0 then
                        ns.quests.handOver = ns.quests.handOver or {}
                        ns.quests.handOver[waitsFor.id] = true
                        local g = {
                            key = pk, weight = 0.9, level = waitsFor.level, kind = "accept",
                            npcs = giver and { giver } or nil, points = pts, title = waitsFor.name,
                            text = "Accept: " .. waitsFor.name,
                            details = { string.format("%s gives you %s for this quest, and %s needs it.", tostring(giver or "They"),
                                tostring(what or obj.text or "it"), tostring(quest.name or q.title or "your quest")) },
                        }
                        local okB, bring = pcall(ns.quests.BringStep, waitsFor.asks, giver, waitsFor.name,
                            function(id) return ns.api.Count and ns.api.Count(id) or 0 end,
                            function(id, name)
                                local QB = ns.questBuy
                                local okL, line = pcall(function() return QB and QB.LineFor(id, name, 1) end)
                                return okL and line or nil
                            end)
                        if okB and bring then
                            g.text, g.blockedBy, g.blockedShort = bring.text, bring.blockedBy, bring.blockedShort
                            for _, l in ipairs(bring.details) do g.details[#g.details + 1] = l end
                        end
                        goals[#goals + 1] = g
                    end
                end
            elseif waitsFor then
                -- (0.35.525) No step at whoever hands it over: the hand-in waits for
                -- the quest that gives it, whose own steps are on the route.
                table.insert(turnIn.deps, prefix .. waitsFor.id .. ":done")
                turnIn.details = turnIn.details or {}
                table.insert(turnIn.details, string.format("%s: you get it by handing in %s, so that comes first.", tostring(what or obj.text or "?"), waitsFor.name))
                cant(string.format("objective %d (%s): handed over for %s [%d], so no step of its own; the turn-in waits for that one",
                    i, tostring(obj.text or "?"), waitsFor.name, waitsFor.id))
            elseif verb and #points > 0 then
                table.insert(turnIn.deps, key)
                -- A party member's objective has no text of its own: "Kill X 3/10".
                local objText = obj.text or string.format("%s %s%s", (verb == "Use" and od.Type == "monster") and "Go to" or verb, what or "",
                    obj.need and string.format(" %d/%d", obj.have or 0, obj.need) or "")
                -- (0.35.984) A collect step whose item drops from mobs names them first: "Kill Rok'Alim the
                -- Pounder (elite) for Fragments of Rok'Alim 0/1" (DropperText.lua); the log's words go to the tooltip.
                local dropText = verb == "Collect" and ns.quests.DropperText(what, obj.have, obj.need, mobs,
                    ns.killFirst.Order(od.Type == "item" and od.Id or nil, mobs)) or nil
                local roam = verb == "Collect" and ns.quests.Roams(mobs) or nil
                if not skip(key) then
                    goals[#goals + 1] = {
                        key = key, points = points, known = known, title = title, level = quest.level,
                        weight = (elite or hard) and 1.6 or nil,
                        elite = elite or nil, hard = hard or nil, helping = opts.who,
                        npcs = #targets > 0 and targets or nil, target = what,
                        area = (not talk or (needN or 1) > 1) or nil,   -- (one person: a place to go to, no area to search)
                        -- (How many are still to get: the planner sizes its visits by it.)
                        left = obj.need and math.max(0, obj.need - (obj.have or 0)) or nil,
                        -- (The item it collects: a step to get a thing that lies in your bank isn't one, QuestBags.lua.)
                        item = (od.Type == "item") and od.Id or nil,
                        moreMobs = ns.quests.MoreMobs(mobs, verb == "Collect"),   -- (hold Ctrl over the step: every mob)
                        holders = #holders > 0 and holders or nil,   -- (26.53.56: what it's in, NeedsFirst.lua)
                        inWorld = #holders > 0 or nil,   -- (26.53.5: picked up in the world too: RareDrops.lua)
                        droppers = mobs,   -- (0.35.758: each mob's levels and chance, for its tooltip: DropTip.lua)
                        mobIds = #mobIds > 0 and mobIds or nil,   -- (0.35.802: HeldTip.lua)
                        -- (26.53.200: what's used on whom, for a step whose words don't say: StartedQuest.lua)
                        useOn = toolName and verb == "Use" and not opts.who and { item = toolName, who = targets, words = obj.text, have = obj.have, need = obj.need } or nil,
                        kind = isDaily(quest) and "daily" or (verb == "Kill" and "kill") or (verb == "Collect" and "collect") or (talk and "talk") or "use",
                        text = whose .. (dropText or ((elite and "[Elite] " or "") .. (title and (title .. ": ") or "") .. ns.ProgressText(objText))),
                        -- (A single named mob seen at a few places: the arrow says "not here" as it moves on, AreaHop.lua.)
                        roams = roam,
                        details = (function()
                            -- (Named in the step: the quest log's own words shown in the tooltip, not hidden as a repeat.)
                            local d = { "Quest: " .. (title or "?"), (dropText and "Quest log: " or "Objective: ") .. (ns.ProgressText(objText) or "?") }
                            -- (Its words may not say who: "Find Mankrik's wife".)
                            if talk and what and not tostring(objText):lower():find(what:lower(), 1, true) then d[#d + 1] = "Talk to " .. what .. "." end
                            if roam then d[#d + 1] = ns.quests.RoamLine(mobs[1].name, roam) end
                            if opts.who then d[#d + 1] = opts.who .. (talk and "'s quest: they have to do the talking." or "'s quest: you're helping them (kill credit is shared in a party).") end
                            if #givers > 0 then d[#d + 1] = "You get it from " .. ns.quests.AndList(givers) .. ": talk to them." end
                            if od.Type == "killcredit" and not talk then d[#d + 1] = ns.quests.WorkLine(toolName, what) end
                            -- (26.52.41) Mobs the data calls friendly: can they be fought at all? (MobSides.lua)
                            if ns.mobSides and #mobs > 0 and (verb == "Collect" or (verb == "Kill" and tostring(obj.text or ""):find("slain", 1, true))) then
                                local okM, line = pcall(ns.mobSides.StepLine, mobs)
                                if okM and line then d[#d + 1] = line end
                            end
                            if held and not elite and ns.projection and ns.projection.Taken(q.id) then
                                d[#d + 1] = string.format("Picked up ahead (Pick up quests I'll grow into): its steps open at level %d.", held)
                            elseif held then d[#d + 1] = string.format("%s Held off the route until level %d, or until you're in a group (setting: Hold hard and elite quests while solo). Some are fine solo: your call, and it counts if you do it.",
                                    elite and "Elite: hard to solo at this level." or hardWords, held)
                            elseif elite then d[#d + 1] = "Elite: hard to solo at this level. Group up or come back stronger." end
                            if hard and not held then d[#d + 1] = hardWords .. " Flow plans it after the easier ones; bring a friend or come back a level or two later." end
                            for _, l in ipairs(ns.quests.DropLines(verb == "Collect" and what or nil, ns.quests.MobLines(mobs, verb == "Collect"))) do d[#d + 1] = l end
                            local holderLine = verb == "Collect" and ns.quests.HolderLine(what, holders, #mobs) or nil
                            if holderLine then d[#d + 1] = holderLine end
                            -- (Seen for sale at the auction house: it can be bought, QuestBuy.lua.)
                            if od.Type == "item" and ns.questBuy and not opts.who then
                                local okB, line = pcall(ns.questBuy.LineFor, od.Id, what, ns.questBuy.LeftOf(q.id, i))
                                if okB and line then d[#d + 1] = line end
                            end
                            return d
                        end)(),
                        blockedBy = held and string.format("%s: back on the route at level %d (or in a group)",
                            elite and "elite, hard to solo" or string.format("level %d quest", quest.level), held) or nil,
                        blockedShort = held and ("at level " .. held) or nil,
                        heldAt = held,
                        heldWhy = held and (elite and "elite" or "level") or nil,   -- (26.52.13: Flow Quest Log's reason)
                    }
                end
            elseif verb then
                local why = string.format("Questie has no spot for %s", tostring(what or "it"))
                cant(string.format("objective %d (%s): %s", i, tostring(obj.text or "?"), why))
                -- (0.35.595: seen for sale at the auction house: the buy step does it, QuestBuy.lua.)
                local buy
                if od and od.Type == "item" and ns.questBuy and not opts.who then
                    local okB, line = pcall(ns.questBuy.LineFor, od.Id, what, ns.questBuy.LeftOf(q.id, i))
                    if okB and line then buy = line end
                end
                missing[#missing + 1] = { key = key, text = obj.text, why = why, kind = verb == "Collect" and "collect" or talk and "talk" or "use", buy = buy }
            elseif od then
                local why = string.format("it's a kind Flow can't place (%s)", tostring(od.Type))
                cant(string.format("objective %d (%s): a kind Flow can't place (%s)", i, tostring(obj.text or "?"), tostring(od.Type)))
                missing[#missing + 1] = { key = key, text = obj.text, why = why, kind = "use" }
            end
        end
        rest("its objectives")
    end
    -- What the quest asks for is in your bank (0.35.398). "I have a bunch of
    -- quest items in my bank ... it keeps telling me to come out here to do
    -- these quests, and I don't need to. Those should have been taken out of
    -- the bank and turned in." The steps to collect them were already left out
    -- (0.35.351), but nothing took their place, so the hand-in counted as
    -- waiting on an objective Flow couldn't place and was never planned. Now
    -- there's a step at a banker to take them out, and the hand-in follows it.
    -- And what the quest needs FIRST, when that lies in your bank (0.35.401:
    -- Stalk With The Earthmother wants a Raw Brilliant Smallfish to fillet, and
    -- 32 of them were in the bank): fetched at the same step.
    local bankKey
    local handFromBank = false
    local sourceFromBank = false   -- (0.35.783) a thing it needs first comes out of the bank: its steps wait for that
    if not opts.who then
        for _, itemId in ipairs(ns.quests.BankSourceItems(quest, ns.quests.Unfinished(q.objectives))) do
            -- (0.35.416: one for each objective still to do, less what you carry. The
            -- Angry Scytheclaws uses a Sunscale Feather at each of three nests: with
            -- one in your bags and nine in the bank, Flow asked for none, or for one.)
            local carried = ns.api.Count and ns.api.Count(itemId) or 0
            local banked = (ns.skillPlan and ns.skillPlan.BankCount and ns.skillPlan.BankCount(itemId)) or 0   -- (26.51.45: the one reader)
            local take = ns.quests.SourceFromBank(ns.quests.Unfinished(q.objectives), carried, banked)
            local n, _, hand = ns.handFirst.Want(quest, itemId)   -- (26.53.166: what a hand-in takes, by its own number)
            if n then take = ns.quests.SourceFromBank(n, carried, banked) end
            local listed = false   -- (already there as what an objective asks for)
            for _, b in ipairs(inBank) do listed = listed or b.id == itemId end
            if take > 0 and not listed then
                local it = call(db, "GetItem", itemId)
                inBank[#inBank + 1] = { id = itemId, name = it and it.name or "what it needs first", n = take, source = true, hand = hand ~= nil }
            end
        end
    end
    -- Not what Flow Banker parked there because the quest goes on across the
    -- sea (0.35.460). "The arrow is telling me to go here ... take 1 Spells of
    -- Shadow and 1 Incantations from the Nether out of your bank. And when I go
    -- to the bank, the Flow Banker is telling me to deposit them." The hand-in
    -- was in Undercity; Flow Banker held the books for that, and this step
    -- asked for them back. They come out when you're on that continent.
    if #inBank > 0 and ns.questBags and ns.questBags.ParkedAway then
        local parked = ns.db.banker and ns.db.banker.parked
        local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
        local cont = (pos and pos.cont) or ns.questBags.lastCont
        -- (26.53.217: only while what needs it is over there, by the steps just made. A hand-in on this side led the route
        -- with its item in the bank and no step to take it out.)
        if not opts.who then
            local hand, steps = { ns.questBags.Step(turnIn) }, {}
            for k = firstGoal, #goals do steps[#steps + 1] = ns.questBags.Step(goals[k]) end
            ns.questBags.Unpark(inBank, title, function(b) return ns.questBags.StillAway(b.source and steps or hand, pos and pos.cont) end)
        end
        local kept, away
        kept, heldAway, away = ns.quests.SplitParked(inBank, function(id) return ns.questBags.ParkedAway(parked, id, cont) end)
        inBank = kept
        -- (0.35.479) "It should have me get those items out of my bank and go
        -- to the Undercity." The books wait in the bank, so the game calls the
        -- quest unfinished, and with no step for them the hand-in "waited for
        -- an objective Flow can't place" and left the route: nothing of the
        -- quest waited across the sea, so no zeppelin step either. A parked
        -- thing is a thing you have: the hand-in stays planned over there
        -- (which brings the crossing), and the step to take the things out
        -- comes when you land.
        -- (0.35.813) And it says so where you see it: "(its item is in your bank)" on the hand-in, in
        -- Flow Router and Flow Quest Log, and its details name the thing. "Now if I take off, am I going
        -- to be guided to turn in the Thundering Hearts quest that needs that item, now that it's in my
        -- bank? I'm really confused."
        if heldAway > 0 then
            turnIn.parkedFor = heldAway
            local names = {}
            for _, b in ipairs(away or {}) do names[#names + 1] = b.name end
            turnIn.text = turnIn.text .. ns.quests.ParkedSuffix(#names)
            table.insert(turnIn.details, ns.quests.ParkedLine(names))
        end
    end
    if #inBank > 0 and not opts.who then
        local key = prefix .. q.id .. ":bank"
        bankKey = key
        local pts, names = {}, {}
        if ns.skillPlan and ns.skillPlan.BankerPoints then
            local okB, p, nm = pcall(ns.skillPlan.BankerPoints)
            if okB then pts, names = p or {}, nm or {} end
        end
        local fetch, words = {}, {}
        local asked = 0   -- (things the quest asks for, not what it needs first)
        for _, b in ipairs(inBank) do
            if not b.source then asked = asked + 1 end
            fetch[b.id] = b.n
            words[#words + 1] = string.format("%d %s", b.n, b.name)
            -- (A thing needed first isn't an objective: the hand-in doesn't count it.)
            if not b.source then table.insert(turnIn.deps, key)
            elseif b.hand then handFromBank = true   -- (only that step waits for it)
            else sourceFromBank = true end
        end
        if not skip(key) then
            -- (26.53.137) Why, and for whom: "I should leave the encrusted tail fins? why does flow keep thinking I should
            -- take them out?" Where it stands in the route: BankFetch.lua (toHand).
            local at = turnIn.points[1]
            goals[#goals + 1] = {
                key = key, points = pts, npcs = #names > 0 and names or nil, title = title, level = quest.level, kind = "merchant",
                fetch = fetch, toHand = true, serves = { [turnIn.key] = true },   -- (26.53.217: the way to the hand-in, RouteWatch.lua)
                text = ns.bankFetch.Text({ things = ns.quests.AndList(words), title = title, first = sourceFromBank or handFromBank,
                    finished = asked == ns.quests.Unfinished(q.objectives), who = who, place = at and ns.questBags.MapName(at.map) or nil }),
                details = { "Quest: " .. (title or "?"), ns.bankFetch.WHEN,
                    asked == 0 and "What this quest needs before the rest can be done is in your bank. Take it out first: the quest's other steps wait for this one."
                        or "You already have what this quest asks for: it's in your bank, where the quest log doesn't count it. Take it out and the quest is ready to hand in.",
                    "At the bank, Flow Banker's Withdraw takes it out." },
                blockedBy = #pts == 0 and "What it asks for is in your bank, and Flow knows no banker to send you to yet (talk to one once)." or nil,
                blockedShort = #pts == 0 and "in your bank" or nil,
            }
        end
    end
    -- Something the quest needs you to have before the rest can be done
    -- (0.35.281). "Trial of the Lake asks me to find a Shrine Bauble in the
    -- lake and take it to the shrine, and the arrow just takes me to the
    -- shrine: it should take me to the lake first." The quest data lists such
    -- an item apart from the objectives (its "required source items"), and
    -- Flow planned only the objectives. Now, while you don't carry it, getting
    -- it is a step of its own where it's found, and the quest's other steps
    -- wait for it.
    local openFirst          -- something in your bags that holds one of them (its item number)
    local noSpotNeeds = {}   -- what it needs first that Questie can't place either (names)
    local needKeys, needPoints = {}, {}   -- the steps getting what it needs first, and where they are (0.35.595)
    local handKeys = {}   -- (26.53.166) of those, the ones for a hand-in that calls up its mob: only that waits for them (HandFirst.lua)
    if not opts.who then
        local unplacedNeeds = {}   -- { itemId, name, key, holder } Questie has no spot for
        local made = {}            -- (26.53.258) what you make of the thing the quest gave you: nothing to go and get
        for _, itemId in ipairs(ns.quests.SourceItems(quest)) do
            -- (0.35.637) Not a thing that only goes into an objective you've done: "We have chapter 3
            -- done, so we should not be doing any of those later pages." Each page's use says its
            -- chapter ("Bind Chapter 3"); a page whose use the game hasn't sent yet stays a step.
            -- (26.53.56: as many as the quest's words say, on the keyring too, and not one just used up: NeedsFirst.lua)
            local item = call(db, "GetItem", itemId)
            local want, _, hand = ns.handFirst.Want(quest, itemId)
            want = want or 1
            if hand then handKeys[prefix .. q.id .. ":item:" .. itemId] = true end
            if ns.needsFirst.ToGet(quest, q, itemId, item and item.name, function(kind, id) return call(db, kind, id) end)
                and (ns.questHeld.InBank(itemId) == 0 or hand and ns.needsFirst.Have(itemId) + ns.questHeld.InBank(itemId) < want)
                and not ns.quests.ForDoneObjective(itemUse(itemId), q.objectives) then
                -- (0.35.648) Questie says it has too many sources to show: its few spots aren't where it
                -- drops. "I have been out here farming for probably 20 minutes ... Are we sure?" Page 6 drops
                -- about 1 in 100 from most mobs of the zone, never from the Saltspittle Warriors Flow named.
                -- No spot to farm: the step says so, it comes while you do the quests around it, and the
                -- auction house step offers it (QuestBuy.lua).
                local key0 = prefix .. q.id .. ":item:" .. itemId
                local tooMany = ns.quests.TooManySources and ns.quests.TooManySources(itemId) or false
                if tooMany then
                    local name0 = item and item.name or "what it needs"
                    if not skip(key0) then
                        local details = { "Quest: " .. (title or "?"),
                            string.format("You need %s before the rest of this quest can be done.", name0),
                            "Questie lists too many sources to place it: it drops rarely from many of the mobs around the quest. It comes while you do your other quests nearby, or buy it at the auction house." }
                        local okB, buyLine = pcall(function() return ns.questBuy and ns.questBuy.LineFor(itemId, name0, 1) end)
                        if okB and buyLine then details[#details + 1] = buyLine end
                        goals[#goals + 1] = {
                            key = key0, points = {}, title = title, level = quest.level, kind = "collect", item = itemId, target = name0,
                            text = (title and (title .. ": ") or "") .. "Get " .. name0 .. " (drops from many mobs here)",
                            blockedBy = "drops rarely from many mobs around here (too many to place): it comes while you quest nearby, or buy it at the auction house",
                            blockedShort = "drops all over", allOver = true,   -- (26.53.5: RareDrops.lua, one step for all of them)
                            details = details,
                        }
                    end
                    needKeys[#needKeys + 1] = key0
                    item = nil   -- (no spots of Questie's to farm)
                end
                local spawns, targets = {}, {}
                for _, npcId in ipairs(item and item.npcDrops or {}) do
                    local dropper = npcSpawns(db, spawns, npcId)
                    if dropper then targets[#targets + 1] = dropper end
                    rest("what drops what it needs first")
                end
                for _, objId in ipairs(item and item.objectDrops or {}) do objectSpawns(db, spawns, objId) end
                -- (26.53.56) Nothing has it but whoever sells it or hands it over: there, if they're on your side.
                local sold = nil
                if #spawns == 0 then
                    for _, npcId in ipairs(ns.quests.Givers(item)) do
                        local npc = call(db, "GetNPC", npcId)
                        if npc and ns.places.FriendlyTo(npc.friendlyToFaction, UnitFactionGroup("player")) then
                            targets[#targets + 1] = npcSpawns(db, spawns, npcId)
                            sold = true
                        end
                    end
                end
                local points, known = pointsFrom(spawns, function() rest("the spots of what it needs first") end)
                local key = prefix .. q.id .. ":item:" .. itemId
                local name = item and item.name or "what it needs"
                if #points > 0 and not skip(key) then
                    goals[#goals + 1] = {
                        key = key, points = points, known = known, title = title, level = quest.level, kind = sold and "merchant" or "collect",
                        area = not sold or nil,
                        npcs = #targets > 0 and targets or nil, target = item and item.name, item = itemId,
                        text = (title and (title .. ": ") or "") .. "Get " .. name,
                        details = { "Quest: " .. (title or "?"),
                            "You need " .. name .. " before the rest of the quest can be done." },
                    }
                    -- (0.35.646) And what your own looting says of it, and the auction house's price.
                    local d = goals[#goals].details
                    local okL, seenLine = pcall(function() return ns.dropLog and ns.dropLog.Line(itemId, targets) end)
                    if okL and seenLine then d[#d + 1] = seenLine end
                    local okB, buyLine = pcall(function() return ns.questBuy and ns.questBuy.LineFor(itemId, name, 1) end)
                    if okB and buyLine then d[#d + 1] = buyLine end
                    needKeys[#needKeys + 1] = key
                    for _, p in ipairs(points) do needPoints[#needPoints + 1] = p end
                elseif #points == 0 and not tooMany then
                    -- (It comes out of something you carry: say so. 0.35.387: Warsong
                    -- Report is in the Bundle of Reports the quest gave you.)
                    local holder, holderId = ns.quests.HeldIn(item, function(id) return ns.api.Count and ns.api.Count(id) or 0 end,
                        function(id) local it = call(db, "GetItem", id) return it and it.name end)
                    local from = not holder and ns.needsFirst.MadeFrom(item, quest.sourceItemId, function(kind, id) return call(db, kind, id) end)
                    if from then made[#made + 1] = { name = name, from = from }
                    else unplacedNeeds[#unplacedNeeds + 1] = { itemId = itemId, name = name, key = key, holder = holder, holderId = holderId } end
                end
            end
        end
        -- (0.35.595) Some of what it needs has no spot, the rest has: The Lost Pages wants twelve pages
        -- of a manual, and Questie places two of them (Windshear Crag) and none of the other six still to
        -- get, so its chapters said "Flow doesn't know where". The quest's other pages are found there:
        -- Flow looks for these there too, and says that's why. (Only with no holder in your bags.)
        local placedNeeds = #needPoints > 0
        for _, u in ipairs(unplacedNeeds) do
            if placedNeeds and not u.holder then
                if not skip(u.key) then
                    goals[#goals + 1] = {
                        key = u.key, points = needPoints, title = title, level = quest.level, kind = "collect", area = true,
                        target = u.name, item = u.itemId,
                        text = (title and (title .. ": ") or "") .. "Get " .. u.name,
                        details = { "Quest: " .. (title or "?"),
                            "You need " .. u.name .. " before the rest of this quest can be done.",
                            "Questie has no spot for it, but it does for the other things this quest needs: Flow looks for it where those are found. Flow learns the spot when you find it." },
                    }
                end
                needKeys[#needKeys + 1] = u.key
            else
                local name = u.holder and string.format("%s (open %s in your bags)", u.name, u.holder) or u.name
                cant(string.format("it needs %s first, and Questie has no spot for where that's found", name))
                noSpotNeeds[#noSpotNeeds + 1] = name
                openFirst = openFirst or u.holderId
            end
        end
        ns.needsFirst.SayMade(goals, firstGoal, prefix .. q.id .. ":", made)
        if #needKeys > 0 then
            local mine = prefix .. q.id .. ":"
            for _, other in ipairs(goals) do
                -- (26.53.258) Nor the step at your bank: what's in there doesn't wait for what's out here. Grim Message: the pike
                -- stayed in the bank until you had the skull, and placing it was off the route all the while.
                if type(other.key) == "string" and other.key:sub(1, #mine) == mine and not other.key:find(":item:", 1, true) and other.key ~= bankKey then
                    other.deps = other.deps or {}
                    for _, k in ipairs(needKeys) do if not handKeys[k] then table.insert(other.deps, k) end end
                end
            end
        end
    end
    -- (0.35.780: one held objective holds the rest, and the things it needs first.)
    ns.quests.HoldTogether(goals, firstGoal, prefix .. q.id .. ":")
    -- Objectives Flow couldn't place still belong on your route ("I don't see
    -- Thunderhorn Cleansing in my route but I have it", 0.35.174): at the
    -- game's own marker for the quest where it has one, else listed with the
    -- lock and the reason, so the quest never just isn't there. (Your own
    -- quests only: a party member's has no marker of yours.)
    if #missing > 0 and not opts.who then
        local wp = waypoint(q.id)
        -- No marker of the game's: the spots the quest data marks for the quest
        -- as a whole, apart from its objectives (0.35.358: The Warsong Reports'
        -- three "updates" are handed over by people the quest data lists that
        -- way, and Flow said "doesn't know where").
        local extra = {}
        if not wp then
            local okE, tables = pcall(ns.quests.ExtraSpawns, quest)
            if okE and #tables > 0 then extra = (pointsFrom(tables)) end
        end
        -- Several people marked for the quest: a step at each, named for who
        -- they are and what they hand over (0.35.389, QuestGivers.lua:
        -- Traditions of the Bluff was one step, "go to this area").
        local giverKeys = {}
        local dbGet = function(kind, id) return call(db, kind, id) end
        -- (0.35.835) The creatures and things the quest data marks for these objectives that aren't
        -- people: one objective done on any of them (Gelkis Alliance's reputation, on eleven kinds of
        -- Magram centaur), so one step at all their spots, not a step a kind.
        local crowd
        if ns.questGivers and ns.questGivers.GroupsFor then
            local okC, groups = pcall(ns.questGivers.GroupsFor, quest, dbGet)
            if not okC then cant("its marked creatures couldn't be read: " .. tostring(groups)) end
            local open = {}
            for _, m in ipairs(missing) do open[tonumber(m.key:match(":(%d+)$")) or -1] = true end
            local mine = {}
            for _, g in ipairs(okC and groups or {}) do
                if not g.index or g.index == 0 or open[g.index] then mine[#mine + 1] = g end
            end
            local okW, c = pcall(ns.quests.Crowd, mine, dbGet)
            if okW and c and #c.spawns > 0 then
                crowd = c
                crowd.points, crowd.known = pointsFrom(c.spawns)
                if #crowd.points == 0 then crowd = nil end
            end
        end
        if not wp and ns.questGivers then
            local okG, steps = pcall(ns.questGivers.StepsFor, quest, q.id, dbGet)
            if not okG then cant("its people couldn't be read: " .. tostring(steps)) end
            for _, s in ipairs(okG and steps or {}) do
                local pts = pointsFrom({ s.entry.spawns })
                local gkey = prefix .. q.id .. ":giver:" .. tostring(s.entry.id or s.entry.name)
                if #pts > 0 then
                    giverKeys[#giverKeys + 1] = gkey
                    if not skip(gkey) then
                        goals[#goals + 1] = {
                            key = gkey, points = pts, title = title, level = quest.level, kind = "use",
                            npcs = s.entry.name and { s.entry.name } or nil, item = s.item and s.item.id or nil,
                            text = (title and (title .. ": ") or "") .. s.text,
                            details = { "Quest: " .. (title or "?"), s.why },
                        }
                    end
                end
            end
            for _, k in ipairs(giverKeys) do table.insert(turnIn.deps, k) end
        end
        -- The quest's own words name whoever takes it ("fillet it in front of
        -- Boarton Shadetotem"): the objective is done there (0.35.401).
        local atFinisher = false
        -- (0.35.409: only where the words say it's done "in front of" them, and
        -- never for a dungeon's quest. Nearly every quest's words name who takes
        -- it, "bring the gems to Nara Wildmane", so naming alone sent Leaders of
        -- the Fang's four gems to Nara in Thunder Bluff instead of Wailing Caverns.)
        if not wp and #extra == 0 and who and #turnIn.points > 0 and ns.questGivers
            and not (ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(q.id))
            and ns.quests.DoneAt(ns.questGivers.Text(quest), who) then
            extra, atFinisher = turnIn.points, true
        end
        if wp or #extra > 0 or crowd then
            local key = prefix .. q.id .. ":wp"
            for _ = 1, #missing do table.insert(turnIn.deps, key) end
            if not skip(key) then
                local d = { "Quest: " .. (title or "?") }
                for _, m in ipairs(missing) do d[#d + 1] = "Objective: " .. ns.quests.Words(m.text, "see your quest log") end
                if crowd then
                    -- (0.35.835) Where its creatures are, whatever the game's marker says: they're what counts.
                    for _, l in ipairs(ns.quests.CrowdLines(crowd)) do d[#d + 1] = l end
                else
                    d[#d + 1] = wp and "Flow's quest data has no place for this: the arrow goes to the game's own marker for the quest."
                        or (atFinisher and ("The quest says it's done by " .. tostring(who) .. ": the arrow goes there.")
                            or "The quest data doesn't say where each objective is done, but it marks these spots for the quest: the arrow goes to the nearest.")
                end
                if #giverKeys > 0 then d[#d + 1] = "It comes after the people this quest sends you to." end
                local first = {}
                for _, k in ipairs(giverKeys) do first[#first + 1] = k end
                if bankKey then first[#first + 1] = bankKey; d[#d + 1] = "First take what it needs out of your bank." end
                local words = ns.quests.Words(missing[1].text, "see your quest log")
                if crowd and #missing == 1 and crowd.desc then words = crowd.desc end   -- (what to do: "Slay Magram centaur ...")
                local points = crowd and crowd.points or (wp and { wp }) or extra
                local objectives = {}
                for i, m in ipairs(missing) do objectives[i] = tonumber(m.key:match(":(%d+)$")) end
                goals[#goals + 1] = {
                    forObjectives = objectives,   -- (26.53.38: HowTo.lua says what to do for it)
                    key = key, points = points, known = crowd and crowd.known or nil, title = title, level = quest.level,
                    kind = crowd and crowd.kind or "use", area = true,
                    deps = #first > 0 and first or nil,
                    npcs = crowd and #crowd.names > 0 and crowd.names or nil,
                    droppers = crowd and crowd.mobs or nil,
                    mobIds = crowd and #crowd.mobIds > 0 and crowd.mobIds or nil,
                    rep = ns.quests.RepObjective(q.objectives, crowd and crowd.desc) or nil,   -- (0.35.841: rep a kill, RepKill.lua)
                    moreMobs = crowd and ns.quests.CrowdMore(crowd) or nil,   -- (hold Ctrl over the step: every kind)
                    text = (title and (title .. ": ") or "") .. words,
                    details = d,
                }
            end
        else
            for _, m in ipairs(missing) do
                if not skip(m.key) then
                    local g = {
                        key = m.key, points = {}, title = title, level = quest.level, kind = m.kind,
                        text = (title and (title .. ": ") or "") .. ns.quests.Words(m.text, "do what your quest log says"),
                        details = { "Quest: " .. (title or "?"), "Objective: " .. ns.quests.Words(m.text, "see your quest log") },
                    }
                    goals[#goals + 1] = g
                    if openFirst then g.useItem, g.inBags = openFirst, true end   -- (26.53.109: the (o) on it, UseNow.lua)
                    m.needs = #noSpotNeeds > 0 and noSpotNeeds or nil
                    -- (0.35.595) Made from what its other steps get (The Lost Pages' chapters, from pages):
                    -- done where those are found, after them.
                    m.madeFrom = (#noSpotNeeds == 0 and #needKeys > 0) and { points = needPoints, keys = needKeys } or nil
                    ns.quests.Unplaced(g, q.id, tonumber(m.key:match(":(%d+)$")), m)
                end
            end
        end
    end
    -- What it needs first is in your bank: its steps wait for the bank (0.35.783). "It just told me to
    -- go turn in the Arikara: Light the Sacred Fire and it needs Incendia Powder, well that is in my
    -- bank." The step to take a needed-first thing out was made, but nothing waited for it, so the
    -- arrow went to the fire. Now every objective step of the quest comes after the bank step.
    if sourceFromBank and bankKey and not skip(bankKey) then
        ns.quests.WaitForBank(goals, firstGoal, prefix .. q.id .. ":", bankKey)
    end
    -- An unfinished objective Flow can't locate (e.g. an event): don't plan
    -- the turn-in yet, it could come too early.
    local unfinished = 0
    for _, obj in ipairs(q.objectives) do if not obj.finished then unfinished = unfinished + 1 end end
    if ns.quests.TurnInWaits(unfinished, #turnIn.deps, heldAway) then
        if #turnIn.points > 0 then cant("waits for an objective Flow can't place, so the turn-in isn't planned yet") end
        turnIn.points = {}
        turnIn.offWhy = ns.quests.TurnInOffWhy(q.objectives, turnIn.deps, goals, prefix .. q.id .. ":")   -- (26.52.84: WhyOff.lua says it)
    elseif turnIn.parkedFor and #turnIn.deps == 0 then
        turnIn.finished = true   -- (26.52.13: all it still asks for lies in your bank, for the hand-in across the sea)
    end
end
-- One quest's objective steps are held together (0.35.780). "It has these
-- quests for me over in Arathi Highlands ... level 36 ... 4 levels above me.
-- I don't want to go in there." To Steal From Thieves wants three heads: the
-- level rule held Kenata's (her level unknown, so the quest's 36 counted) and
-- let Marcel's and Fardel's onto the route (their own levels near yours), so
-- the route sent you across Arathi for two heads you couldn't hand in without
-- the third. While any objective of a quest is held, so are the rest: the
-- quest can't be handed in until then anyway. Pure: goals[from..] are one
-- quest's steps; only keys "<keyPrefix><objective>" and "<keyPrefix>item:<id>"
-- (a thing it needs first: Cozzle's Key for Goblin Sponsorship's blueprints)
-- count, not another quest's pickup made on the way; held ones carry heldAt.
function ns.quests.HoldTogether(goals, from, keyPrefix)
    local function mine(g)
        if keyPrefix == nil then return true end
        if type(g.key) ~= "string" or g.key:sub(1, #keyPrefix) ~= keyPrefix then return false end
        local rest = g.key:sub(#keyPrefix + 1)
        return rest:match("^%d+$") ~= nil or rest:match("^item:%d+$") ~= nil
    end
    local at, by
    for k = from or 1, #(goals or {}) do
        local g = goals[k]
        if mine(g) and g.heldAt and g.heldAt > (at or 0) then at, by = g.heldAt, g end
    end
    if not at then return 0 end
    local n = 0
    for k = from or 1, #goals do
        local g = goals[k]
        if mine(g) and not g.heldAt and not g.blockedBy then
            g.heldAt, g.heldWhy, g.heldTo = at, by.heldWhy, by.heldTo
            g.blockedBy = string.format("the quest waits for %s (%s), so this waits too: back on the route at level %d (or in a group)",
                tostring(by.target or "another objective"), tostring(by.blockedBy):match("^([^:]+)") or "held", at)
            g.blockedShort = "at level " .. at
            g.heldWith = by.target   -- (0.35.802: what it waits for, for its mob's tooltip: HeldTip.lua)
            n = n + 1
        end
    end
    return n
end

-- How often a mob drops an item, in percent, or nil (the quest data's own
-- figure: QuestieDB.GetItemDroprate -> { rate, source }).
function ns.quests.DropRate(db, itemId, npcId)
    local fn = db and db.GetItemDroprate
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, itemId, npcId)
    if ok and type(r) == "table" and tonumber(r[1]) then return tonumber(r[1]) end
    return nil
end
-- Pure: the lines for a step's mobs: each one's level, and for a drop how
-- often it gives the item, best first ("can we show the percent drops per
-- level ... what levels are in what areas for my objective", 0.35.232).
-- Pure: where a thing you collect is picked up, when it lies in the world
-- (0.35.508: "how do I get the Gaea Seeds, I feel like Flow isn't telling me
-- what to do for that quest". The step was there, with the lake's fifteen
-- spots, and said nothing of how: no mob drops them, they're picked up).
--   what: the item; holders: the names of the things that hold it; nMobs: how many mobs drop it
function ns.quests.HolderLine(what, holders, nMobs)
    local seen, names = {}, {}
    for _, h in ipairs(holders or {}) do
        if type(h) == "string" and h ~= "" and not seen[h] then seen[h] = true; names[#names + 1] = h end
    end
    if #names == 0 then return nil end
    local from = #names <= 3 and table.concat(names, ", ") or (names[1] .. ", " .. names[2] .. " and others")
    local same = #names == 1 and names[1] == what
    if (nMobs or 0) > 0 then
        return "Also picked up in the world: " .. (same and "it lies there to click" or ("click " .. from)) .. "."
    end
    return same and (tostring(what) .. " isn't dropped by anything: it lies in the world at these spots. Click one to pick it up.")
        or (tostring(what or "It") .. " isn't dropped by anything: you pick it up from " .. from .. " (a thing in the world you click) at these spots.")
end

--   mobs: { { name, min, max, rate } }; drops: it's an item they drop.
ns.quests.MOB_LINES = 6
-- Pure: the mobs past the first MOB_LINES (the step's tooltip says "- and 4
-- more"), for holding Ctrl over it (0.35.735: Ctrl is Flow's one key for
-- more). nil when they all fit.
function ns.quests.MoreMobs(mobs, drops)
    local seen, n = {}, 0
    for _, m in ipairs(mobs or {}) do
        if m.name and not seen[m.name] then seen[m.name] = true; n = n + 1 end
    end
    if n <= ns.quests.MOB_LINES then return nil end
    local rest = ns.quests.MobLines(mobs, drops, 9999, ns.quests.MOB_LINES)
    return #rest > 0 and rest or nil
end
-- Pure: the "drops from" heading and its lines, the heading only when there
-- are lines under it (0.35.412: Counterattack!'s banner comes from a warlord
-- the quest data doesn't list, and the step read "Piece of Krom'zar's Banner
-- drops from (level): chance" with nothing after it).
--   what: the item's name (nil: not something you collect); lines: ns.quests.MobLines
function ns.quests.DropLines(what, lines)
    local out = {}
    if what and #(lines or {}) > 0 then out[1] = what .. " drops from (level): chance" end
    for _, l in ipairs(lines or {}) do out[#out + 1] = l end
    return out
end
function ns.quests.MobLines(mobs, drops, max, from)
    local list, seen = {}, {}
    for _, m in ipairs(mobs or {}) do
        if m.name and not seen[m.name] then
            seen[m.name] = true
            list[#list + 1] = m
        end
    end
    table.sort(list, function(a, b)
        if (a.rate or -1) ~= (b.rate or -1) then return (a.rate or -1) > (b.rate or -1) end
        if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
        return a.name < b.name
    end)
    local out = {}
    max = max or ns.quests.MOB_LINES
    for i, m in ipairs(list) do
        if i > max then
            out[#out + 1] = string.format("- and %d more", #list - max)
            break
        end
        -- One short line a mob, as a bullet, so nothing wraps (0.35.295: "see how
        -- the tooltip wraps text and is hard to read?"): "- Name (16-17): 100%".
        local level = ""
        if m.min and m.min > 0 then
            level = (m.max and m.max > m.min) and string.format(" (%d-%d)", m.min, m.max) or string.format(" (%d)", m.min)
        end
        local rate = ""
        if drops and m.rate then
            rate = m.rate >= 10 and string.format(": %d%%", math.floor(m.rate + 0.5)) or string.format(": %.1f%%", m.rate)
        elseif drops then
            rate = ": chance not known"
        end
        if (level ~= "" or rate ~= "") and not (from and i <= from) then out[#out + 1] = "- " .. m.name .. level .. rate end
    end
    return out
end

-- Pure: an objective's words for a step, or the fallback when the game gives
-- none (0.35.734: Test of Faith's leap has a blank line, and its step read
-- "Test of Faith: " with nothing after it).
function ns.quests.Words(text, fallback)
    local s = ns.ProgressText(text)
    if type(s) ~= "string" or not s:find("%S") then return fallback end
    return s
end

-- A step the quest data doesn't place: where you did it before (LearnedSpots),
-- else off the route with the reason: inside a dungeon, a battleground's
-- reward, or simply not known. index: the objective's; m: { text, why }.
-- Pure but for the two lookups, which the tests can pass in.
function ns.quests.Unplaced(g, questID, index, m, learned, dungeon, brought)
    -- (0.35.734) The quest moved you as you took it (Test of Faith's mountain
    -- top): its objective is where it put you. LearnedSpots.lua.
    if brought == nil and ns.learnedSpots and ns.learnedSpots.BroughtPoints then brought = ns.learnedSpots.BroughtPoints(questID) end
    if brought and #brought > 0 then
        g.points, g.area = brought, nil
        table.insert(g.details, "Taking this quest brought you here: it's done here. Your quest log says how.")
        return "brought"
    end
    if learned == nil and ns.learnedSpots and index then learned = ns.learnedSpots.Points(questID, index) end
    if learned and #learned > 0 then
        g.points, g.area = learned, true
        table.insert(g.details, "Flow's quest data has no place for this: the arrow goes where it was done before.")
        return "learned"
    end
    if dungeon == nil then dungeon = ns.dungeons and ns.dungeons.DoneIn and ns.dungeons.DoneIn(questID) end   -- (26.52.74: false for one given in a dungeon and done outside)
    local text = (m and m.text or ""):lower()
    if dungeon then
        g.blockedBy = "Inside " .. dungeon .. ": a dungeon, so it isn't on your route. The dungeon run (Flow menu, Dungeons) brings you there."
        g.blockedShort = "in " .. dungeon
        return "dungeon"
    elseif text:find("mark of honor", 1, true) then
        g.blockedBy = "From winning or losing battlegrounds: not a place on your route."
        g.blockedShort = "from battlegrounds"
        return "battleground"
    end
    -- (0.35.595) Made from what the quest's other steps get: done there, after them.
    local made = m and m.madeFrom
    if made and made.points and #made.points > 0 then
        g.points, g.area = made.points, true
        g.deps = g.deps or {}
        for _, k in ipairs(made.keys or {}) do table.insert(g.deps, k) end
        table.insert(g.details, "Made from what this quest's other steps get: done where those are found, after them.")
        return "made"
    end
    -- Bought at the auction house instead (0.35.595: the Craftsman's Writ's Tranquil Mechanical Yeti
    -- said "Flow doesn't know where" while a step to buy it waited for the gold).
    if m and m.buy then
        g.blockedBy = "Buy it at the auction house: its own step does it (" .. m.buy .. ")"
        g.blockedShort = "buy it"
        table.insert(g.details, m.buy)
        return "buy"
    end
    -- It needs something first that nobody can place either (0.35.309: the
    -- row said "no known spot" for Stalk With The Earthmother, which waits on
    -- a Raw Brilliant Smallfish): the row names what to get.
    local needs = m and m.needs
    if needs and #needs > 0 then
        g.blockedBy = string.format("Flow doesn't know where: first you need %s, and Questie has no spot for %s. Your quest log says how. Flow learns the spot when you do it.",
            ns.quests.AndList(needs), #needs == 1 and "where that's found" or "where those are found")
        g.blockedShort = #needs == 1 and ("needs " .. needs[1]) or string.format("needs %d things first", #needs)
        table.insert(g.details, "First you need: " .. ns.quests.AndList(needs) .. ".")
        return "unknown"
    end
    g.blockedBy = "Flow doesn't know where: " .. tostring(m and m.why or "no spot") .. ". Your quest log says how. Flow learns the spot when you do it."
    g.blockedShort = ns.nav.NO_SPOT
    return "unknown"
end

-- Pure: how many of a quest's objectives are still to do.
function ns.quests.Unfinished(objectives)
    local n = 0
    for _, o in ipairs(objectives or {}) do if not o.finished then n = n + 1 end end
    return n
end
-- Pure: how many of a thing a quest needs first to take out of the bank: one
-- for each objective still to do (it may be used up at each), less what you
-- carry, and no more than the bank holds.
function ns.quests.SourceFromBank(unfinished, carried, banked)
    local want = math.max(1, tonumber(unfinished) or 1) - (tonumber(carried) or 0)
    return math.max(0, math.min(want, tonumber(banked) or 0))
end
-- Pure: what a quest needs first that may have to come out of your bank (0.35.783): its "required
-- source items", and the thing the quest itself gives you (Questie's sourceItemId: Arikara's Incendia
-- Powder, which Flow Banker already knew was for the quest) while an objective is still to do. That
-- thing is often used up doing it, so with every objective done it isn't asked for again.
function ns.quests.BankSourceItems(raw, unfinished)
    local out = ns.quests.SourceItems(raw)
    local given = type(raw) == "table" and tonumber(raw.sourceItemId) or nil
    if given and given > 0 and (tonumber(unfinished) or 0) > 0 then
        local seen = false
        for _, id in ipairs(out) do seen = seen or id == given end
        if not seen then out[#out + 1] = given end
    end
    return out
end
-- Pure: one quest's objective steps (goals[from..], keys "<keyPrefix><objective>", its marker step
-- "<keyPrefix>wp" and the people it sends you to "<keyPrefix>giver:...") wait for the bank step.
-- Not the bank step itself, the hand-in (it waits for the objectives) or what it needs first from
-- elsewhere ("<keyPrefix>item:<id>"). -> how many now wait.
function ns.quests.WaitForBank(goals, from, keyPrefix, bankKey)
    local n = 0
    for k = from or 1, #(goals or {}) do
        local g = goals[k]
        local rest = type(g.key) == "string" and g.key:sub(1, #keyPrefix) == keyPrefix and g.key:sub(#keyPrefix + 1) or nil
        if rest and g.key ~= bankKey and (rest:match("^%d+$") or rest == "wp" or rest:match("^giver:")) then
            g.deps = g.deps or {}
            local has = false
            for _, d in ipairs(g.deps) do has = has or d == bankKey end
            if not has then g.deps[#g.deps + 1] = bankKey; n = n + 1 end
        end
    end
    return n
end
-- Pure: do a quest's words (lower case) say the thing is done at this person
-- ("... fillet it in front of Boarton Shadetotem")? Being named isn't enough:
-- the one you hand a quest in to is named in almost every quest.
ns.quests.AT_WORDS = { "in front of ", "in the presence of ", "while standing before ", "while standing next to " }
function ns.quests.DoneAt(words, name)
    if type(words) ~= "string" or type(name) ~= "string" or name == "" then return false end
    local who = name:lower()
    for _, lead in ipairs(ns.quests.AT_WORDS) do
        if words:find(lead .. who, 1, true) then return true end
    end
    return false
end
-- Pure: do a quest's words (lower case) name this person?
function ns.quests.Names(words, name)
    if type(words) ~= "string" or type(name) ~= "string" or name == "" then return false end
    return words:find(name:lower(), 1, true) ~= nil
end
-- Pure: an objective's have and need: its numbers, else read from its words ("0/5 Savannah Lion Tusk").
function ns.quests.Counts(obj)
    if type(obj) ~= "table" then return nil, nil end
    local have, need = tonumber(obj.have), tonumber(obj.need)
    if not need and type(obj.text) == "string" then
        local h, n = obj.text:match("(%d+)%s*/%s*(%d+)")
        have, need = have or tonumber(h), tonumber(n)
    end
    return have, need
end
-- Pure: how many of a thing to take out of the bank for an objective (what's
-- still missing from your bags; at least one).
function ns.quests.FromBank(need, have)
    return math.max(1, (tonumber(need) or 1) - (tonumber(have) or 0))
end
-- Pure: a quest's things in your bank, without the ones Flow Banker parked for
-- a hand-in across the sea (0.35.479). -> the rest, and how many objectives
-- the parked ones stand for (a thing the quest only needs first isn't one).
--   inBank: { { id, n, source } }; parkedAway(itemID) -> bool
-- (0.35.813) Third answer: those parked ones the quest asks for ({ { id, name, n } }), to name them.
function ns.quests.SplitParked(inBank, parkedAway)
    local kept, held, parked = {}, 0, {}
    for _, b in ipairs(inBank or {}) do
        local ok, away = pcall(parkedAway, b.id)
        if ok and away then
            if not b.source then held = held + 1; parked[#parked + 1] = b end
        else
            kept[#kept + 1] = b
        end
    end
    return kept, held, parked
end
-- Pure: does the hand-in wait for an objective that has no step? (Then it
-- isn't planned: it could come too early.) An objective whose thing is
-- parked in your bank is one you have done.
function ns.quests.TurnInWaits(unfinished, deps, heldAway)
    return (unfinished or 0) > (deps or 0) + (heldAway or 0)
end
-- Pure (26.52.84): why a hand-in has no place yet: the first objective still to do that has no step on the route, with
-- that one's own words when it has any ("Inside Scarlet Monastery Library ...").
--   objectives: { { text, finished }... }; deps: the hand-in's; goals: every step so far; keyPrefix: "1160:"
function ns.quests.TurnInOffWhy(objectives, deps, goals, keyPrefix)
    local has, why = {}, {}
    for _, d in ipairs(deps or {}) do has[d] = true end
    for _, g in ipairs(goals or {}) do if g.key then why[g.key] = g.blockedBy or false end end
    for i, o in ipairs(objectives or {}) do
        local key = tostring(keyPrefix) .. i
        if not o.finished and not has[key] then
            local words = why[key]
            return string.format("its quest isn't finished: \"%s\" %s", tostring(o.text or ("objective " .. i)),
                words and ("(" .. words .. ")") or "has no step, Flow knows no place for it")
        end
    end
    return "its quest isn't finished, and Flow has no step for all of what's left"
end
ns.quests.PARKED_LINE = "What it asks for is in your bank: Flow Banker put it there until you cross the sea. A step to take it out comes when you land, at a bank over there."
-- Pure (0.35.813): what the hand-in's words get while its things are parked: " (its item is in your bank)".
function ns.quests.ParkedSuffix(n)
    n = tonumber(n) or 0
    if n <= 0 then return "" end
    return n == 1 and " (its item is in your bank)" or " (its items are in your bank)"
end
-- Pure (0.35.813): the hand-in's detail line, naming the things: "Stormheart's Still-beating Heart is in
-- your bank: ...". names: { name } (none: the general line).
function ns.quests.ParkedLine(names)
    local list = {}
    for _, nm in ipairs(names or {}) do if type(nm) == "string" and nm ~= "" then list[#list + 1] = nm end end
    if #list == 0 then return ns.quests.PARKED_LINE end
    return string.format("%s %s in your bank: Flow Banker put %s there until you cross the sea. When you land, a step at the nearest bank over there takes %s out, before the hand-in.",
        ns.quests.AndList(list), #list == 1 and "is" or "are", #list == 1 and "it" or "them", #list == 1 and "it" or "them")
end
-- Pure: who has an item that nothing drops: the NPCs the quest data lists as
-- selling it ({ ids }; none: {}).
function ns.quests.Givers(item)
    local out = {}
    for _, id in ipairs(type(item) == "table" and type(item.vendors) == "table" and item.vendors or {}) do
        if type(id) == "number" then out[#out + 1] = id end
    end
    return out
end
-- Pure: the quest that hands this item over (0.35.525). "It's telling me to
-- do the Warsong [Saw] Blades, but it just keeps pointing me at Pixel, who
-- gave me the quest." Pixel gives the Warsong Saw Blades for his own quest,
-- Satyr Horns; Questie files him as the one who "drops" them, so the step
-- for Warsong Supplies stood on Pixel, who has nothing to give until the
-- horns are in. Questie also lists the quests that reward an item
-- (questRewards): when one of those is in your log, the objective waits for
-- its hand-in instead of being a step of its own.
--   rewards: quest IDs; self: this quest's; inLog(id), done(id) -> bool
--   -> the quest's ID and whether it's in your log; nil when none is left to do
function ns.quests.RewardFrom(rewards, self, inLog, done)
    local other
    for _, id in ipairs(type(rewards) == "table" and rewards or {}) do
        if type(id) == "number" and id ~= self and not done(id) then
            if inLog(id) then return id, true end
            other = other or id
        end
    end
    if other then return other, false end
    return nil
end
-- Pure: the same answer without that list (0.35.526: the Questie of this game
-- has no questRewards, so 0.35.525 still sent you to Pixel). Every NPC the
-- data says "drops" the item takes in another quest in your log: then it's
-- that hand-in's reward, not a drop (Pixel takes Satyr Horns). A mob never
-- takes a quest in, so a real drop is never mistaken for one.
--   droppers: NPC IDs; self: this quest's; logIds: { [questID] = true };
--   finishers(id) -> { [npcID] = true } for a quest
--   -> the quest's ID, or nil
function ns.quests.HandInFor(droppers, self, logIds, finishers)
    if type(droppers) ~= "table" or #droppers == 0 then return nil end
    local found
    for _, npc in ipairs(droppers) do
        local hit
        for id in pairs(logIds or {}) do
            if id ~= self then
                local f = finishers(id)
                if f and f[npc] then hit = id break end
            end
        end
        if not hit then return nil end
        found = found or hit
    end
    return found
end
-- (0.35.596) Pure: the step for a quest you take and hand in at once, for things you bring: "Warsong
-- Saw Blades shows the blunderbuss almost as a quest that needs to be accepted and Flow tells me
-- Accept: Warsong Saw Blades". Pixel's quest has "Required items: Deadly Blunderbuss" and Continue
-- stays grey without one. asks: { { id, name } }; giver: who; quest: its name; count(id) -> carried;
-- buyLine(id, name) -> "Or buy them: ... at the auction house" or nil. -> { text, blockedBy,
-- blockedShort, details } or nil (it asks for nothing: a plain Accept).
function ns.quests.BringStep(asks, giver, quest, count, buyLine)
    if type(asks) ~= "table" or #asks == 0 then return nil end
    local names, lacking, details = {}, {}, {}
    for _, a in ipairs(asks) do
        names[#names + 1] = a.name
        if (count(a.id) or 0) < 1 then
            lacking[#lacking + 1] = a.name
            local line = buyLine and buyLine(a.id, a.name)
            if line then details[#details + 1] = line end
        end
    end
    local all = ns.quests.AndList(names)
    table.insert(details, 1, string.format("%s asks for %s: you take the quest and hand it in at once, so you need %s with you first.",
        quest or "This quest", all, #names == 1 and "it" or "them"))
    local out = { text = string.format("Bring %s to %s: %s", all, giver or "them", quest or "?"), details = details }
    if #lacking > 0 then
        local miss = ns.quests.AndList(lacking)
        out.blockedBy = string.format("needs %s first (you carry none). %s", miss,
            #details > 1 and "It's sold at the auction house (its details say the price)." or "Flow knows no place to get it: an auction house, or a player who makes it.")
        out.blockedShort = "needs " .. miss
    end
    return out
end
-- Pure: the quest to take first when a friendly NPC "drops" the item but takes in
-- none of your quests (0.35.561). "It's directing me to Pixel ... in order for me to
-- get the Saw Blade, I need the Deadly Blunderbuss ... that should be the first
-- objective" (it's in Pixel's quest text). Satyr Horns was done and gave no blades:
-- Pixel has another quest for them, not taken yet, that asks for the Blunderbuss. So:
-- every NPC said to drop it is friendly (a mob is never), and one of them offers a
-- quest you haven't done and don't have: that one's pickup comes first; once it's in
-- your log, HandInFor finds it (he takes it in) and its objectives are the steps.
--   droppers: NPC IDs; self: this quest's; logIds: { [id] = true }; done(id) -> bool;
--   starts(npc) -> { quest IDs } or nil; friendly(npc) -> bool
--   -> the quest's ID and the NPC who offers it, or nil
function ns.quests.OfferFor(droppers, self, logIds, done, starts, friendly)
    if type(droppers) ~= "table" or #droppers == 0 then return nil end
    local best, giver
    for _, npc in ipairs(droppers) do
        if not friendly(npc) then return nil end
        for _, id in ipairs(starts(npc) or {}) do
            if type(id) == "number" and id ~= self and not (logIds and logIds[id]) and not done(id) then
                if not best or id < best then best, giver = id, npc end
            end
        end
    end
    return best, giver
end
-- The NPCs who take a quest in: { [npcID] = true } (nil: not known). Kept
-- once looked up: who takes a quest in never changes, and the route asks for
-- every quest in your log for each thing a quest collects, at every refresh.
local finisherCache = {}
function ns.quests.FinisherNPCs(db, id)
    local c = finisherCache[id]
    if c ~= nil then return c or nil end
    local quest = call(db, "GetQuest", id)
    local fin = quest and ns.quests.FinisherOf(quest)
    if not (fin and fin.NPC) then
        if quest then finisherCache[id] = false end   -- (no quest data yet: asked again later)
        return nil
    end
    local out = {}
    for _, n in ipairs(fin.NPC) do out[n] = true end
    finisherCache[id] = out
    return out
end

-- The quests that reward an item: the item's own field, else asked of QuestieDB.
function ns.quests.RewardsOf(item, itemId)
    if type(item) == "table" and type(item.questRewards) == "table" then return item.questRewards end
    local qdb = ns.quests.QuestieDB and ns.quests.QuestieDB()
    if not (qdb and qdb.QueryItemSingle and itemId) then return nil end
    local ok, list = pcall(qdb.QueryItemSingle, itemId, "questRewards")
    return (ok and type(list) == "table") and list or nil
end

-- Pure: the name of something you carry that this item comes out of, and its item number; or nil.
--   count(id) -> how many you carry; nameOf(id) -> its name
function ns.quests.HeldIn(item, count, nameOf)
    for _, id in ipairs(type(item) == "table" and type(item.itemDrops) == "table" and item.itemDrops or {}) do
        if type(id) == "number" and (count(id) or 0) > 0 then return nameOf(id) or "what holds it", id end
    end
    return nil
end

-- Pure: { "A", "B", "C" } -> "A, B and C".
function ns.quests.AndList(list)
    local n = #(list or {})
    if n == 0 then return "" end
    if n == 1 then return tostring(list[1]) end
    return table.concat(list, ", ", 1, n - 1) .. " and " .. tostring(list[n])
end

-- Pure: { "A", "B", "C" } -> "A, B or C" (the same name twice once).
function ns.quests.OrList(list)
    local out, seen = {}, {}
    for _, s in ipairs(list or {}) do
        if not seen[s] then seen[s] = true; out[#out + 1] = tostring(s) end
    end
    local n = #out
    if n == 0 then return "" end
    if n == 1 then return out[1] end
    return table.concat(out, ", ", 1, n - 1) .. " or " .. out[n]
end

-- (0.35.830) Pure: the creatures an objective is done to, by NPC number. A kill-credit objective
-- ("Kodos tamed 0/5") is counted for one creature, often one you never see or the quest giver, but
-- done to the ones it lists: Kodo Roundup's Kombobulator works on the Aged, Dying and Ancient Kodos,
-- and the count goes up back at Smeed. A kill objective is done to its one creature.
--   od: one of the quest data's objectives -> { npcId, ... } (the counted one when it lists none)
function ns.quests.ActedOn(od)
    if type(od) ~= "table" then return {} end
    if od.Type == "monster" then return type(od.Id) == "number" and { od.Id } or {} end
    if od.Type ~= "killcredit" then return {} end
    local out, seen = {}, {}
    for _, id in ipairs(type(od.IdList) == "table" and od.IdList or {}) do
        if type(id) == "number" and not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    if #out == 0 and type(od.RootId) == "number" then out[1] = od.RootId end
    return out
end

-- (0.35.835) Pure: one objective done on any of the creatures or things the quest data marks for it
-- (QuestGivers.lua QG.Groups: Gelkis Alliance's reputation, on eleven kinds of Magram centaur), as
-- one step's makings: their spots, names, levels and NPC numbers, the step's kind, and the mark's own
-- words when there's one mark.
--   groups: QG.Groups' answer; get(kind, id) -> the quest data's record
--   -> { spawns = { spawns, ... }, names, mobs = { { name, min, max } }, mobIds, kind, desc }
function ns.quests.Crowd(groups, get)
    local c = { spawns = {}, names = {}, mobs = {}, mobIds = {} }
    local seen, kinds = {}, {}
    for _, g in ipairs(groups or {}) do
        kinds[ns.questGivers.GroupKind(g)] = true
        for _, e in ipairs(g.entries or {}) do
            if type(e.spawns) == "table" then c.spawns[#c.spawns + 1] = e.spawns end
            local name = e.name
            if type(name) == "string" and name ~= "" and not seen[name] then
                seen[name] = true
                c.names[#c.names + 1] = name
                local npc = e.kind == "monster" and e.ref and get and get("GetNPC", e.ref) or nil
                c.mobs[#c.mobs + 1] = { id = e.kind == "monster" and e.ref or nil, name = name, min = type(npc) == "table" and npc.minLevel or nil,
                    max = type(npc) == "table" and npc.maxLevel or nil }
                if e.kind == "monster" and e.ref then c.mobIds[#c.mobIds + 1] = e.ref end
            end
        end
    end
    local n = 0
    for k in pairs(kinds) do n = n + 1; c.kind = k end
    if n ~= 1 then c.kind = "use" end
    local only = #(groups or {}) == 1 and groups[1] or nil
    c.desc = only and type(only.desc) == "string" and only.desc ~= "" and only.desc or nil
    return c
end

-- (0.35.841) Pure: is one of a quest's unfinished objectives a reputation? The game's type for it
-- ("reputation"), or the quest data's words for the creatures ("... to increase your reputation with ...").
function ns.quests.RepObjective(objectives, desc)
    for _, o in ipairs(objectives or {}) do
        if o.type == "reputation" and not o.finished then return true end
    end
    return type(desc) == "string" and desc:lower():find("reputation", 1, true) ~= nil
end

-- (0.35.835) Pure: one line a kind, "- Magram Scout (31-32)", by level then name.
local function crowdList(crowd)
    local list = {}
    for _, m in ipairs(crowd and crowd.mobs or {}) do list[#list + 1] = m end
    table.sort(list, function(a, b)
        if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
        return a.name < b.name
    end)
    local out = {}
    for _, m in ipairs(list) do
        local level = ""
        if m.min and m.min > 0 then
            level = (m.max and m.max > m.min) and string.format(" (%d-%d)", m.min, m.max) or string.format(" (%d)", m.min)
        end
        out[#out + 1] = "- " .. m.name .. level
    end
    return out
end
-- (0.35.835) Pure: the tooltip lines for such a step: which kinds count (the first MOB_LINES, then
-- "- and N more", the rest with Ctrl: ns.quests.CrowdMore), and that any of them does.
function ns.quests.CrowdLines(crowd)
    local all = crowdList(crowd)
    local head = (crowd and crowd.kind == "kill") and "Any of these count, wherever you meet them:"
        or (crowd and crowd.kind == "collect") and "Looted from any of these:" or "Done on any of these:"
    local out = {}
    if #all > 0 then out[1] = head end
    for i, l in ipairs(all) do
        if i > ns.quests.MOB_LINES then
            out[#out + 1] = string.format("- and %d more", #all - ns.quests.MOB_LINES)
            break
        end
        out[#out + 1] = l
    end
    out[#out + 1] = "One step for all of them: the arrow goes to the nearest, and it's done when the objective is."
    return out
end
-- (0.35.835) Pure: the kinds past the first MOB_LINES, for holding Ctrl over the step. nil when all fit.
function ns.quests.CrowdMore(crowd)
    local all = crowdList(crowd)
    if #all <= ns.quests.MOB_LINES then return nil end
    local rest = {}
    for i = ns.quests.MOB_LINES + 1, #all do rest[#rest + 1] = all[i] end
    return rest
end

-- (0.35.830) Pure: the thing a quest gives you, or needs you to bring, to do it with (Kodo Roundup's
-- Kodo Kombobulator): its item number, or nil.
function ns.quests.ToolOf(quest)
    if type(quest) ~= "table" then return nil end
    local id = tonumber(quest.sourceItemId)
    if id and id > 0 then return id end
    return ns.quests.SourceItems(quest)[1]
end

-- (0.35.830) Pure: the tooltip line saying where a kill-credit objective is done.
function ns.quests.WorkLine(tool, who)
    who = (who and who ~= "") and who or "the creatures it names"
    if tool then return string.format("Use the %s on %s: Flow shows where they are, not where it's counted.", tool, who) end
    return string.format("Done at %s: Flow shows where they are.", who)
end

-- Pure: the step text for a quest the game has marked failed.
function ns.quests.FailedText(title)
    return "Failed: abandon " .. (title or "this quest") .. " and take it again"
end
-- Pure: its tooltip lines.
function ns.quests.FailedLines(title, giver)
    return {
        "Quest: " .. (title or "?"),
        "The game has marked it failed: nothing in it can be finished or handed in now.",
        "Abandon it in your quest log (Flow doesn't abandon quests for you), then take it again from "
            .. (giver or "whoever gave it") .. ": the arrow goes there.",
    }
end
-- Pure: is one of a quest's objectives still to do an escort ("Escort Gilthares
-- Firebough back to Ratchet")? Read from the objective's words, so English only.
-- (0.35.860: "Protect ..." and "Accompany ..." too. A word at the start, so a
-- "Caravan Raider slain" isn't one.)
local ESCORT_VERBS = { "escort", "protect", "accompany" }
function ns.quests.IsEscort(objectives)
    for _, o in ipairs(objectives or {}) do
        local first = not o.finished and type(o.text) == "string" and o.text:match("^%s*(%a+)%s") or nil
        if first then
            first = first:lower()
            for _, v in ipairs(ESCORT_VERBS) do if first == v then return true end end
        end
    end
    return false
end
-- Pure: what an escort's step says about losing them.
function ns.quests.EscortLine(giver)
    return "An escort: it starts with " .. (giver or "the quest giver")
        .. ". If they're gone (dead, or vanished), abandon the quest and take it again from them."
end
-- An escort's steps say what to do when the escort is lost: the game doesn't
-- always mark the quest failed, and the step itself points at the end.
do
    local build = questGoals
    questGoals = function(db, q, goals, opts)
        opts = opts or {}
        local from = #goals + 1
        build(db, q, goals, opts)   -- (sets opts.starter)
        if q.failed or q.complete or not ns.quests.IsEscort(q.objectives) then return end
        for i = from, #goals do
            local g = goals[i]
            if g.kind ~= "turnin" and g.kind ~= "daily" and type(g.details) == "table" then
                g.escort, g.escortQuest = true, q.id   -- (0.35.860: Escorts.lua plans the steps on its path after it)
                g.details[#g.details + 1] = ns.quests.EscortLine(opts.starter)
            end
        end
    end
end
-- (26.53.38) What has to be done first ("Use Fresh Carcass at the Flame of Uzel"), from the quest data's own words: in the
-- step's text, with the arrow at that place until it's done. Your own quests only (HowTo.lua).
do
    local build = questGoals
    questGoals = function(db, q, goals, opts)
        opts = opts or {}
        local from = #goals + 1
        build(db, q, goals, opts)
        if opts.who or q.failed or not ns.howTo then return end
        local rest = opts.rest or function() end
        rest("its steps")
        local quest = call(db, "GetQuest", q.id)
        if not quest then return end
        local ok, err = pcall(ns.howTo.Apply, goals, from, quest, q, { get = function(kind, id) return call(db, kind, id) end,
            points = function(tables) return (pointsFrom(tables)) end, now = time() })
        if not ok and opts.unplaced then
            opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = "what to do first couldn't be read: " .. tostring(err) }
        end
        rest("what to do first")
        -- (26.53.56) And what it needs first, in words: whom it's from and what it's for (NeedsFirst.lua).
        ok, err = pcall(ns.needsFirst.Apply, goals, from, quest, q, function(kind, id) return call(db, kind, id) end)
        if not ok and opts.unplaced then
            opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = "what it needs first couldn't be read: " .. tostring(err) }
        end
        -- (26.53.166) And a mob that only comes once you've handed something in: that step, before it (HandFirst.lua).
        ok, err = pcall(ns.handFirst.Apply, goals, from, quest, q, function(tables) return (pointsFrom(tables)) end)
        if not ok and opts.unplaced then
            opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = "who calls up its mob couldn't be read: " .. tostring(err) }
        end
        -- (26.53.200) And what to use on whom, where the quest log's words tell neither (StartedQuest.lua).
        ok, err = pcall(ns.startedQuest.Apply, goals, from, quest)
        if not ok and opts.unplaced then
            opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = "what to use on whom couldn't be read: " .. tostring(err) }
        end
        -- (26.53.232) And whom to keep alive, in a quest where attackers come for them (DefendQuest.lua).
        ok, err = pcall(ns.defendQuest.Apply, goals, from, quest, q, { get = function(kind, id) return call(db, kind, id) end,
            points = function(tables) return (pointsFrom(tables)) end })
        if not ok and opts.unplaced then
            opts.unplaced[#opts.unplaced + 1] = { id = q.id, title = q.title, why = "whom to protect couldn't be read: " .. tostring(err) }
        end
    end
end
ns.quests.QuestGoals = questGoals   -- (Party.lua, tests)

-- A class quest in your log that leads to a spell you don't have (Bear Form,
-- "Moonglade"): its steps are milestones, so the route doesn't leave them
-- for last because they're far or in another zone ("the Flow Tracker isn't
-- having me go there", 0.35.175). Pure: marks the goals of those quests.
--   steps: Q:ClassQuestSteps() ({ spell, state, quest = { id } })
local function markClassQuests(goals, steps)
    local spellOf = {}
    for _, e in ipairs(steps or {}) do
        if e.state == "inlog" and e.quest and e.quest.id then spellOf[e.quest.id] = e.spell end
    end
    if not next(spellOf) then return goals end
    for _, g in ipairs(goals) do
        local id = type(g.key) == "string" and tonumber(g.key:match("^(%d+):"))
        local spell = id and spellOf[id]
        if spell then
            g.milestone, g.classQuest = true, spell
            g.weight = math.min(g.weight or 1, 0.6)
            g.details = g.details or {}
            table.insert(g.details, 1, string.format("Your class quest: it leads to %s.", spell))
        end
    end
    return goals
end
ns.quests.MarkClassQuests = markClassQuests   -- (tests)

-- (26.53.55) A quest at a time, and the rest on the next frame once this one has had its share: 23 ms in one go, 43 at
-- worst. pause: N.Sliced's (nil: all in one go).
-- (26.53.143) And within a quest: it rested only between two, and one quest was 87 to 108 ms of a frame, each time the log was
-- gathered. Which quest wasn't on record: each is a part of this row now, with what it was at when a frame was full.
local markQuest = ns.perf.Marker("gather: questie")
local function logSteps(pause)
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    if not db then return nil end
    local goals, unplaced = {}, {}
    local id, at
    local function out() markQuest(at and string.format("quest %s: %s", tostring(id), at) or "quest " .. tostring(id)) end
    local function rest(what) at = what; if pause then pause(out, markQuest) end end
    markQuest()
    local log = ns.quests.Log()
    markQuest("reading your quest log")
    for _, q in ipairs(log) do
        local from = #goals + 1
        id, at = q.id, nil
        questGoals(db, q, goals, { unplaced = unplaced, rest = rest })
        -- (0.35.793) Its event is over: its people are gone, so none of it is on your route.
        local EV = ns.events
        local over = EV and EV.Over and EV.Over(q.id, call(db, "GetQuest", q.id))
        if over then EV.Hold(goals, from, over) end
        at = nil
        out()
        if pause then pause(nil, markQuest) end
    end
    ns.quests.unplaced = unplaced   -- (/flow nav why)
    if ns.quests.ClassQuestSteps then
        local ok, steps = pcall(ns.quests.ClassQuestSteps, ns.quests)
        if ok then markClassQuests(goals, steps) end
        markQuest("your class quests")
        if pause then pause() end
    end
    return goals
end
ns.quests._LogSteps = logSteps   -- (tests)
ns:Register("navGoal", "questie", {
    collect = function() return logSteps() end,
    slices = function() return ns.nav.Sliced(logSteps) end,
})

-- Spawn table -> map points (shared by pickups below).
local function spawnPoints(spawns)
    return (pointsFrom({ spawns }))
end
ns.quests.SpawnPoints = spawnPoints   -- (Focus.lua: the next quest of a custom route's line)

-- Pure: the spawn tables the quest data marks for a quest as a whole (its
-- "special objectives": who to talk to, where to use a thing), apart from
-- its numbered objectives. quest: the quest as the data gives it.
--   -> { spawns, ... }, each { [zone] = { { x, y }, ... } }
function ns.quests.ExtraSpawns(quest)
    local out = {}
    for _, so in pairs(ns.quests.Marked(quest)) do
        for _, entry in pairs(type(so) == "table" and type(so.spawnList) == "table" and so.spawnList or {}) do
            if type(entry) == "table" and type(entry.Spawns) == "table" and next(entry.Spawns) then out[#out + 1] = entry.Spawns end
        end
    end
    return out
end

-- Quests you haven't picked up yet that are still worth doing (from the
-- missed-quests scan: zones you've quested in, doable, not done).
-- Class quests that teach a spell (Bear Form): the part of the chain you can
-- pick up now is always a step, whatever the zone and level rules below say
-- about it (QuestData.lua Q:ClassQuestSteps). Pure: adds to `goals` (or marks
-- the step that's there). points(spawns) -> map points.
local function addClassQuests(goals, steps, points)
    for _, e in ipairs(steps or {}) do
        local q = e.quest
        if e.state == "accept" and q and q.id then
            local key, found = "pickup:" .. q.id, nil
            for _, g in ipairs(goals) do if g.key == key then found = g end end
            local why = string.format("Your class quest: it leads to %s.", e.spell)
            if found then
                found.weight, found.classQuest = 0.7, e.spell
                table.insert(found.details, 1, why)
            else
                local who = q.starter and q.starter.name
                local pts = q.starter and q.starter.spawns and points(q.starter.spawns) or {}
                goals[#goals + 1] = {
                    key = key, weight = 0.7, level = q.level, classQuest = e.spell,
                    npcs = who and { who } or nil, kind = "accept", points = pts, title = q.name,
                    text = "Accept: " .. (q.name or "your class quest") .. " (" .. e.spell .. ")",
                    details = { why, string.format("Level %d quest from %s.", q.level or 0, who or "its giver") },
                    blockedBy = #pts == 0 and ("Flow doesn't know where " .. (who or "its giver") .. " stands") or nil,
                    blockedShort = #pts == 0 and ns.nav.NO_SPOT or nil,
                }
            end
        end
    end
    return goals
end
ns.quests.AddClassQuests = addClassQuests   -- (tests)

-- The ticks and limits a quest to pick up goes by: for the pickups, and for the quest a hand-in is expected to open
-- (26.52.114, LookAhead.lua; just: that hand-in's quest, as if done now). nil: no quests to pick up at all, by your ticks.
-- -> { new, low, reps, boons, floor, ceiling, within(q), dungeonsOwn(q), continues(q), boonOf(q), wants(q, ahead) -> yes, else why not }
function ns.quests.PickupRules(just)
    local level = UnitLevel("player")
    -- "New quests" (the route menu): the ones still worth the XP, down to
    -- 4 levels below you. "Low-level quests": the ones under that too
    -- (grey ones included). Neither ticked: nothing to pick up.
    local new, low = ns.nav:Includes("newQuests"), ns.nav:Includes("lowQuests")
    -- (0.35.419: an NPC's repeatable hand-ins have a tick of their own, so
    -- they can be on your route with both of those off, or off with them on.)
    local reps = ns.nav:Includes("repeatables")
    -- (0.35.1030) "Get my XP bonuses": a boon's chain (the sleeping bag's) though it's low level (Nav/XpBonuses.lua).
    local XB = ns.xpBonus
    local boons = XB and XB.On() and XB.ChainSet() or nil
    if not (new or low or reps or boons or ns.flowPlan.WantsAny()) then return nil end
    local R = { new = new, low = low, reps = reps, boons = boons }
    R.floor = low and -math.huge or level - ns.nav.LOW_QUEST_BELOW
    -- And not ones above you that are hard (orange or red, 3+ levels up):
    -- they come back as you level. (A level-5 tauren was offered level-8
    -- quests and found them very hard; a level-1 one was sent 700 yd for one.)
    R.ceiling = level + ns.quests.HardAbove() - 1
    -- (26.52.43) A dungeon's quest by its dungeon's levels, any other by that ceiling (QuestData.lua).
    function R.within(q) return (ns.quests.LevelFits(q.id, q.level, level)) end
    -- (26.52.44) A dungeon's quest comes with its run: the run's own are the dungeon source's, and one for a dungeon
    -- you haven't picked isn't a step at all (Dungeons.lua, D:Unpicked).
    function R.dungeonsOwn(q)
        local D = ns.dungeons
        return D and (D:Claims(q.id) or ns.autoDungeons.Unpicked(q.id) ~= nil) or false
    end
    -- (0.35.939) The next part of a chain you're doing is offered though it's low level for you
    -- (QuestData.lua Q.ContinuesChain: a part before it is in your log, or handed in these last days).
    local inLogNow = ns.quests.LogIds and ns.quests:LogIds() or {}
    local handedAt = ns.journal and ns.journal.HandedAt and ns.journal.HandedAt() or {}
    if just then handedAt = setmetatable({ [just] = time() }, { __index = handedAt }) end
    local chainOf = {}
    function R.continues(q)
        if chainOf[q.id] == nil then
            chainOf[q.id] = ns.quests.ContinuesChain and ns.quests.ContinuesChain(q.raw, inLogNow, handedAt, time()) or false
        end
        return chainOf[q.id]
    end
    function R.boonOf(q) return XB and XB.AllowsIn(boons ~= nil, boons, q.id) or nil end
    function R.wants(q, ahead)
        if not (q.starter and q.starter.spawns) then return false, "Flow knows no giver to walk to" end
        if R.boonOf(q) and R.within(q) then return true end
        if ns.flowPlan.Wants(q.id) then return true end   -- (26.52.52: added by name in Flow Planner)
        if ns.forNow.Due(q.id) then return true end       -- (dropped for now, and it's time: ForNow.lua)
        if ns.autoDungeons.Takes(q.id) then return true end   -- (26.53.314: for the dungeon Auto has in mind, where you are: FocusPick.lua cuts the rest)
        if not (new or low) then return false, "\"New quests\" isn't ticked" end
        if not ((q.level or 0) >= R.floor or R.continues(q)) then return false, "low level for you" end
        if not (R.within(q) or ahead) then return false, "above your level" end
        if R.dungeonsOwn(q) then return false, "a dungeon's quest: it comes with its run" end
        -- (0.35.566: a quest of yours needs it: that step is made there)
        if ns.quests.handOver and ns.quests.handOver[q.id] then return false, "a step of its own already" end
        return true
    end
    return R
end

-- (26.52.17) "gather: pickups: one run took 50 ms or more": 181 quests looked at in one frame. Now it stops between
-- quests once a frame has had its share (N.Sliced), and its parts are timed (/flow perf), which they weren't.
-- pause: N.Sliced's (nil: all in one go).
local markPickups
local pickupSteps
do
    function pickupSteps(pause)
        local WG = ns.whoGives
        markPickups = markPickups or ns.perf.Marker("gather: pickups")
        markPickups()
        -- While it waits for the next frame, what the last whole gather found of the givers stands.
        local was, mine
        local function setGivers(t)
            if WG then WG.watch, WG.interest, WG.offerAt = t.watch, t.interest, t.offerAt end
            if ns.giverEnds then ns.giverEnds.groups, ns.giverEnds.last = t.groups, t.last end
        end
        local function out() if mine then setGivers(was) end end
        local function back() if mine then setGivers(mine) end end
        local function part(name)
            markPickups(name)
            if pause then pause(out, back) markPickups() end
        end
        ns.nav.pickupsFrom = ns.quests:MissedFrom()   -- (what this list knows: N.KnowsFrom)
        local list = ns.quests:Missed()
        -- (A full log: those that may come after a hand-in are gathered all the same, LogRoom.lua.)
        local rules = ns.quests.PickupRules()
        if not rules then ns.nav.pickupsFrom = math.huge return nil end   -- (none wanted: nothing to know)
        local waits = ns.leanLog.Judge()   -- (a nearly full log, one dungeon at a time: LeanLog.lua; nil: nothing waits)
        local new, low, reps, floor, ceiling = rules.new, rules.low, rules.reps, rules.floor, rules.ceiling
        local dungeonsOwn, continues, boonOf, XB = rules.dungeonsOwn, rules.continues, rules.boonOf, ns.xpBonus
        local goals = {}
        -- Repeatable hand-ins aren't quests to pick up: an NPC's are one optional
        -- step (0.35.411, Repeatables.lua: Mangletooth's six were six steps).
        local RP = ns.repeatables
        local ordinary, repeats = list or {}, {}
        if RP then
            local okS, o, r = pcall(RP.Split, list, RP.Is, RP.Takes)
            if okS then ordinary, repeats = o, ns.handFirst.Others(r) end   -- (26.53.166: not one a quest of yours has a step for)
        end
        -- (0.35.821) Quests you'll grow into: one level past the limit, when
        -- you'll reach the limit before you leave this zone (Projection.lua; off as it comes).
        local ahead = {}
        if (new or low) and ns.projection and ns.projection.Ahead then
            local okA, set = pcall(ns.projection.Ahead, ns.projection, ordinary, ceiling)
            if okA and type(set) == "table" then ahead = set end
        end
        local function wantedBase(q) return (rules.wants(q, ahead[q.id])) end
        part("the list, and which are worth it")
        was = { watch = WG and WG.watch, interest = WG and WG.interest, offerAt = WG and WG.offerAt,
                groups = ns.giverEnds and ns.giverEnds.groups, last = ns.giverEnds and ns.giverEnds.last }
        mine = { watch = {}, interest = {}, offerAt = {}, groups = {}, last = {} }
        back()
        -- (0.35.870) Who walks each path, every level included: a caravan's other givers are named on its step.
        local companions
        if WG and WG.Companions then
            local okC, c = pcall(WG.Companions, ordinary)
            companions = okC and c or nil
        end
        part("who walks each path")
        -- (26.51.7) An escort walked on the same path as one on your route, from its other end, comes onto the route
        -- one level past the limit: you're there with the group anyway (GiverEnds.lua GE.CycleMates).
        local mates = {}
        if (new or low) and ns.giverEnds and ns.quests.IsEscortQuest then
            local okM, m = pcall(ns.giverEnds.CycleMates, ordinary, wantedBase, ceiling, ns.quests.IsEscortQuest)
            if okM and type(m) == "table" then mates = m end
        end
        part("escorts on one path")
        local function wanted(q)
            if wantedBase(q) then return true end
            return mates[q.id] ~= nil and q.starter and q.starter.spawns
                and not dungeonsOwn(q)
                and not (ns.quests.handOver and ns.quests.handOver[q.id])
        end
        local herePos = ns.nav.PlayerPos and ns.nav:PlayerPos() or nil   -- (0.35.872: waiting where a giver's path starts)
        -- (0.35.867) What the quest data says you lack for a quest, in words (nil: nothing),
        -- leaving out "its giver didn't offer it": a giver's empty greeting names it.
        local function lacking(q)
            local QD = ns.quests
            if not (QD.WhyNot and QD.WhyText and type(q.raw) == "table") then return nil end
            local okW, code, arg = pcall(QD.WhyNot, QD, q.raw, 0, true)
            if not okW or not code then return nil end
            return QD.WhyText(code, arg, UnitLevel("player"), function(id) local r = QD:QuestieGet("GetQuest", id) return r and r.name end)
        end
        local function pickupGoal(q, lean)
            local g = {
                key = "pickup:" .. q.id, weight = 0.9, level = q.level, lean = lean,
                npcs = q.starter.name and { q.starter.name } or nil, thing = q.starter.object or nil,
                kind = isDaily(q.raw) and "daily" or "accept",
                points = spawnPoints(q.starter.spawns),
                title = q.name,
                text = "Accept: " .. (q.name or "quest"),
                details = { string.format("Level %d quest from %s.", q.level or 0, q.starter.name or "?"),
                            "You haven't done it yet and it's still worth the XP." },
            }
            -- (One that waits isn't walked to: only what says which it is and where, not who walks which path.)
            if lean then
                g.questKind = ns.nav.QuestKind(q.raw)
                return g
            end
            if ns.forNow.Due(q.id) then g.details[2] = "You dropped it for now, and it's time for it again." end
            local D = ns.dungeons
            local fit = D and D.Fit and D.Fit(q.id)
            if fit then
                g.dungeonFit = (fit.ok or ns.autoDungeons.Takes(q.id)) or nil   -- (not weighed as one above you: XpValue.lua)
                g.details[2] = nil
                for _, l in ipairs(D.PickupLines(q.id)) do g.details[#g.details + 1] = l end
            end
            if ahead[q.id] then
                g.ahead = true
                g.details[2] = ns.projection.Line(q.id) or g.details[2]
            end
            if mates[q.id] and not wantedBase(q) then
                g.cycleMate = mates[q.id]
                g.details[2] = ns.giverEnds.MateLine(q.level, ceiling, mates[q.id])
            end
            if boonOf(q) then XB.Decorate(g, boonOf(q), q.zoneId) end
            if (q.level or 0) < floor and continues(q) then
                g.chain = continues(q)   -- (not the "low-level" kind: low(), below)
                local before = ns.quests:QuestieGet("GetQuest", g.chain)
                g.details[2] = "The next part of a chain you're doing (after " .. tostring(before and before.name or "the part before")
                    .. "): on your route though it's low level for you."
            end
            -- Where the giver is, whether it's an escort, and what they want
            -- you to have first
            -- (Modules/Quests/QuestNeeds.lua).
            if ns.quests.PickupNeed then ns.quests:PickupNeed(g, q.id, q.raw, q.starter.name) end
            -- (0.35.860) Who gives it, whether they walk a path (the step is along
            -- it), what your last talk with them showed (WhoGives.lua).
            if WG then
                local id = q.starter.id
                local talk = WG.Talk(id)
                local why = talk and (talk.n or 0) == 0 and lacking(q) or nil
                pcall(WG.Decorate, g, q, function(tables) return (pointsFrom(tables)) end, WG.Seen(id), talk, time(),
                    { why = why, companions = companions, here = herePos })
                -- (0.35.872) Waited where their path starts and they didn't come: on to other steps for a while.
                if WG.Away then pcall(WG.Away, g, q, herePos, time()) end
            end
            -- (0.35.869) An escort waits until you're near what attacked it (EscortFoes.lua).
            if g.escortQuest and ns.escortFoes and not ns.startedQuest.Running(q.id) then pcall(ns.escortFoes.Hold, g, q.id) end
            -- A quest that only leads here, and what you'd miss by taking this one first (LeadIns.lua).
            if ns.leadIns then
                local okL, lines = pcall(ns.leadIns.StepLines, q.id)
                for _, l in ipairs(okL and lines or {}) do g.details[#g.details + 1] = l end
            end
            -- (0.35.778) What kind of quest it is, for a city's quests (Nav.lua N.CityRiders).
            if ns.nav and ns.nav.QuestKind then g.questKind = ns.nav.QuestKind(q.raw) end
            return g
        end
        for _, q in ipairs(ordinary) do
            -- (0.35.1030) A boon chain's quest started by an object (the bag's all are): placed at the object.
            if not q.starter and q.objectStarter and boonOf(q) then
                local c = {}
                for k, v in pairs(q) do c[k] = v end
                c.starter = q.objectStarter
                q = c
            end
            if wanted(q) then
                local words, code = nil, nil
                if waits then words, code = waits(q.id, q.raw, function() return continues(q) end) end
                goals[#goals + 1] = pickupGoal(q, words and { words, code } or false)
            end
            part("each quest's step")
        end
        -- (0.35.860) A quest its giver didn't offer when you talked is held, with
        -- who and when, not dropped without a word ("Flow sent me to accept
        -- Bodyguard for Hire, then switched").
        if WG and ns.quests.NotOfferedNow then
            for _, h in ipairs(ns.quests:NotOfferedNow()) do
                local q = h.quest
                if wanted(q) and not ns.forNow.Waiting(q.id) and not (ns.repeatables and ns.repeatables.Is and ns.repeatables.Is(q.raw)) then
                    local g = pickupGoal(q)
                    g.blockedBy = WG.NotOfferedText(q.starter.name, h.entry, ns.quests.NotOfferedUntil(h.entry), lacking(q))
                    g.blockedShort = "not offered"
                    goals[#goals + 1] = g
                end
                part("quests their giver didn't offer")
            end
        end
        -- (26.51.7) Two escorts on one path, one at each end, both on the route: take them in one trip.
        if ns.giverEnds then pcall(ns.giverEnds.OneTrip, goals) end
        local stepsMade, skipped = {}, {}
        if RP and reps then
            local role = ns:LevelingRole()
            for _, grp in ipairs(repeats) do
                local inLevel = false
                for _, q in ipairs(grp.quests) do
                    if (q.level or 0) >= floor and (q.level or 0) <= ceiling then inLevel = true end
                end
                if inLevel and grp.spawns then
                    grp.points = spawnPoints(grp.spawns)
                    local okG, step = pcall(RP.Step, grp,
                        function(id) return ns.api.Count and ns.api.Count(id) or 0 end,
                        function(id) local items = ns.db.bank and ns.db.bank.items return items and items[id] or 0 end,
                        role, function(id) return ns:Get("repeatBuff", id) end,
                        function(id) local it = ns.quests:QuestieGet("GetItem", id) return it and it.name end)
                    if okG and step and #step.points > 0 then
                        goals[#goals + 1] = step
                        stepsMade[#stepsMade + 1] = step
                    elseif okG then
                        skipped[#skipped + 1] = tostring(grp.who)
                    end
                end
                part("repeatable hand-ins")
            end
        end
        if RP then RP.last, RP.skipped = stepsMade, skipped end
        if ns.quests.ClassQuestSteps then
            local ok, steps = pcall(ns.quests.ClassQuestSteps, ns.quests)
            if ok then
                ns.quests.classSteps = steps   -- (/flow nav why)
                addClassQuests(goals, steps, spawnPoints)
            end
        end
        markPickups("your class's quests")
        -- (Nothing worked out yet and no class quest: no answer, as before.)
        if not list and #goals == 0 then return nil end
        return goals
    end
end
ns:Register("navGoal", "pickups", {
    collect = function() return pickupSteps() end,
    slices = function() return ns.nav.Sliced(pickupSteps) end,
})

-- Errands: trainers to visit. Professions you planned but haven't learned,
-- professions that hit their cap, and your class trainer when there are
-- spells waiting. Locations from Places (learned spots + Questie).
-- pause (26.53.55): N.Sliced's, called between its parts (nil: all in one go).
local function errandSteps(pause)
    local goals = {}
    local function rest() if pause then pause() end end
    local _ = ns:ClassData()
    local wanted = {}
    local A = ns.api
    -- "Professions" (the route menu, /flow nav professions on|off).
    local includeProfs = ns.nav:Includes("professions")
    -- (26.52.3) The next tier of a profession you have goes with the Trainers tick (on by default), not
    -- only with Profession steps (off by default): "it needs to tell me to go to Thunder Bluff to level
    -- up my professions". Learning a new one still waits for Profession steps.
    local includeTraining = ns.nav:Includes("training")

    local out = {}
    -- The next tier of a profession you have: on the route from 25 below
    -- the cap (when the trainer, book or quest can teach it), not only
    -- once you're stuck. SkillPlan builds the step; it skips the
    -- professions planned here so there's one "train:" step each.
    local SP = ns.skillPlan
    local level = UnitLevel("player")
    -- (26.53.196: and one you clicked "Take me there" for, whatever your plan and ticks say: CraftCap.lua.)
    for _, p in ipairs(ns.craftCap.WithAsked((includeProfs or includeTraining) and ns:ActiveProfessionPlan() or {}, A.Professions())) do
        local rank = A.Skill(p.name)
        if not rank and includeProfs then
            for _, npc in ipairs(ns.places:TrainersFor(p.name)) do wanted[#wanted + 1] = npc end
            goals[#goals + 1] = { profession = p.name, optional = p.optional, why = "Learn " .. p.name }
        elseif rank and SP and SP.TierGoal then
            local ok, tg = pcall(SP.TierGoal, p.name, level, p.optional)
            if ok and tg and tg.points and #tg.points > 0 then
                tg.details = tg.details or {}
                if p.optional then tg.details[#tg.details + 1] = "Optional, so the arrow only picks it when you're close by." end
                out[#out + 1] = tg
            end
        end
        rest()
    end
    if ns.quests.NPCsByName then ns.quests:NPCsByName(wanted) end  -- start lookup once

    for _, g in ipairs(goals) do
        local points = {}
        local names = ns.places:NearestFirst(ns.places:TrainersFor(g.profession))   -- (26.53.42: it names one of them)
        for _, npc in ipairs(names) do
            for _, pt in ipairs(ns.places:Points(npc)) do pt.npc = npc; points[#points + 1] = pt end
        end
        if #points > 0 then
            out[#out + 1] = {
                key = "train:" .. g.profession, weight = g.optional and 1.4 or 1.0, optional = g.optional, points = points,
                npcs = names,
                title = g.why, trainText = g.why,
                because = string.format("%s is in your profession plan, and you haven't learned it.", g.profession),
                details = { g.optional and "Optional, so the arrow only picks it when you're close by." or nil },
            }
            ns.trainStop.Name(out[#out], names[1])
        end
        rest()
    end

    -- Skill-ups: gathering/fishing for planned professions that are behind
    -- your level. Optional steps, so the planner only routes you there
    -- when it's on the way (or nothing else is left).
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    local toolAdded = {}
    for _, p in ipairs(includeProfs and ns:ActiveProfessionPlan() or {}) do
        local rank = A.Skill(p.name)
        local target = ns.skillPlan.Errand(p.name, level)
        if target then
            for _, spot in ipairs(ns.places:SpotsFor(p.name)) do
                local points = {}
                for _, npc in ipairs(spot.npcs or {}) do
                    for _, pt in ipairs(ns.places:Points(npc)) do points[#points + 1] = pt end
                end
                for _, o in ipairs(spot.objects or {}) do
                    if db and rank >= o.skill then
                        local obj = ns.quests:QuestieGet("GetObject", o.id)
                        if obj then addSpawns(points, obj.spawns, 400, here) end
                    end
                end
                if #points > 0 then
                    -- No pole (pick, ...) yet: buying one comes first.
                    local tool, missing
                    if ns.skillPlan and ns.skillPlan.ToolGoal then tool, missing = ns.skillPlan:ToolGoal(p.name) end
                    if tool and not toolAdded[tool.key] then
                        toolAdded[tool.key] = true
                        tool.optional, tool.weight = true, 1.2
                        out[#out + 1] = tool
                    end
                    -- A lure too, where fish would get away (FishPlan.lua).
                    local lure = ns.skillPlan and ns.skillPlan.LureGoal and ns.skillPlan:LureGoal(p.name)
                    if lure and not toolAdded[lure.key] then
                        toolAdded[lure.key] = true
                        out[#out + 1] = lure
                    end
                    local guide = ns:Get("profGuide", p.name)
                    local details = { string.format("%s is behind your level: %d now, about %d is right for level %d.",
                            p.name, rank, target, UnitLevel("player")),
                            "Optional: only planned when it's roughly on the way." }
                    if guide and guide.tip then details[#details + 1] = guide.tip end
                    out[#out + 1] = {
                        key = "skill:" .. p.name, prof = p.name, optional = true, weight = 1.5, points = points,
                        title = spot.text, text = string.format("%s (%s %d, aim for %d)", spot.text, p.name, rank, target),
                        because = string.format("Your %s is behind your level: %d now, about %d is right.", p.name, rank, target),
                        details = details,
                        blockedBy = missing and ("needs a " .. missing) or nil,
                    }
                end
                rest()
            end
        end
    end

    -- Class trainer, when spells are waiting (appears by itself when you
    -- level up into new spells). The trainer you last used, else the
    -- known class trainers for your class (Places.lua data + Questie).
    -- Cost: what you can pay for, cheapest first. If you can't afford any
    -- of it, the goal carries `cost` and the route skips it until you can
    -- (Nav.lua remembers skipped steps and brings them back by itself).
    local waiting, costs, unknownCost = 0, {}, false
    local ok, items = pcall(ns:Get("advisor", "trainer").check)
    rest()
    -- Only spells you can train now count (0.35.142): a spell waiting on
    -- another (Demoralizing Roar on Bear Form, from a class quest) and a
    -- class quest's own spell aren't a reason to go to the trainer.
    local later, laterFor = {}, {}
    if ok and items then
        for _, it in ipairs(items) do
            if it.waitsFor then
                later[it.waitsFor] = later[it.waitsFor] or {}
                local name = it.text:match("^(.-): after ") or it.text
                table.insert(later[it.waitsFor], name)
                laterFor[#laterFor + 1] = it.waitsFor
            elseif it.goalKey == "train:class" then
                waiting = waiting + 1
                if it.cost then costs[#costs + 1] = it.cost else unknownCost = true end
            end
        end
    end
    table.sort(costs)
    local money = GetMoney and GetMoney() or 0
    local canPay, spend = 0, 0
    for _, c in ipairs(costs) do
        if spend + c <= money then canPay, spend = canPay + 1, spend + c end
    end
    local total = 0
    for _, c in ipairs(costs) do total = total + c end
    local coin = ns.Money
    if waiting > 0 then
        -- (26.52.82) Every trainer of your class you can use, not only the last one: a druid whose last was Turak in
        -- Thunder Bluff was never sent to Loganaar, a Teleport: Moonglade away. TrainTrip.lua weighs the trips: worth
        -- one, the step is at that trainer; not worth one, it's optional, at whichever you pass.
        local okT, trip = pcall(ns.trainTrip.Step)
        trip = okT and trip or nil
        if trip then
            local names, points = trip.names, trip.points
            local text = string.format("Train %d spell(s) at your class trainer", waiting)
            if not unknownCost and canPay < waiting and canPay > 0 then
                text = string.format("Train %d of %d spell(s) at your class trainer (money for %d)", canPay, waiting, canPay)
            end
            out[#out + 1] = {
                -- A milestone when it's worth a trip: new ranks make every fight after it
                -- faster, so it always makes the route and costs half as much "distance"
                -- as a quest step. It still fits around the quests on the way there.
                key = "train:class", weight = 0.5, milestone = trip.trip, optional = not trip.trip or nil, detour = trip.detour, points = points,
                roundTrip = trip.round,   -- (26.53.9: across the sea it's a trip there and back, RoundTrip.lua)
                npcs = names,
                title = "Class training",
                because = string.format("%d spell%s wait%s at your class trainer.", waiting, waiting == 1 and "" or "s", waiting == 1 and "s" or ""),
                text = text,
                -- Nothing affordable (and every cost known): the cheapest is what it takes.
                cost = (not unknownCost and canPay == 0 and #costs > 0) and costs[1] or nil,
                details = { "New spells or ranks are waiting: " .. table.concat(names, " / ") .. ".",
                            #costs > 0 and ("Cost: " .. coin(total) .. (unknownCost and " plus spells Flow hasn't seen priced" or "")) or nil },
            }
            local g = out[#out]
            g.details[#g.details + 1] = trip.line
            -- The ones that wait: say so, and when a step on the route
            -- teaches what they wait for (the Bear Form quest), train after
            -- it so one trip does it all (soft: never blocks training).
            for need, list in pairs(later) do
                g.details[#g.details + 1] = string.format("After %s: %s.", need, table.concat(list, ", "))
            end
            local seen = {}
            for _, need in ipairs(laterFor) do
                if not seen[need] and not need:find("^something") then   -- (a spell, not "something first")
                    seen[need] = true
                    g.needs = g.needs or {}
                    g.needs[#g.needs + 1] = { "spell:" .. need, soft = true }
                end
            end
        end
    end
    return out
end
ns:Register("navGoal", "errands", {
    collect = function() return errandSteps() end,
    slices = function() return ns.nav.Sliced(errandSteps) end,
})

-- Game's own waypoints (clients that have them), used when Questie isn't installed.
ns:Register("navGoal", "native", {
    collect = function()
        if ns.quests:Source() and ns.quests:Source().label == "Questie" then return nil end
        if not (C_QuestLog and C_QuestLog.GetNextWaypoint) then return nil end
        local goals = {}
        for _, q in ipairs(questLog()) do
            local ok, map, x, y = pcall(C_QuestLog.GetNextWaypoint, q.id)
            if ok and map and x and y then
                goals[#goals + 1] = {
                    key = q.id .. ":wp", title = q.title,
                    text = (q.complete and "Turn in: " or "") .. (q.title or "quest"),
                    points = { { map = map, x = x, y = y } },
                    details = { "Quest: " .. (q.title or "?") },
                    finished = q.complete and true or nil,
                }
            end
        end
        return goals
    end,
})

-------------------------------------------------------------------------------
-- The kinds of step you can tick in the route menu ("Route includes";
-- Nav.lua: N.Kinds, N:Includes). A step takes the first kind that matches,
-- lowest order first. Add a kind for a new step source the same way.
-------------------------------------------------------------------------------

local function pickup(g) return type(g.key) == "string" and g.key:find("^pickup:") ~= nil end
-- (0.35.939: not the next part of a chain you're doing, g.chain: that one stays with "New quests".)
local function low(g, level) return not g.chain and not g.boon and (g.level or 0) < (level or 0) - ns.nav.LOW_QUEST_BELOW end

-- Battleground quests (0.35.357). "In the Route includes dropdown we should
-- add battlegrounds as one of the checkboxes. That should remove all the
-- battleground quests that are being planned into the routes if it's
-- disabled." They sat among the ordinary quests: the ones in your log as
-- steps Flow can't place ("from battlegrounds"), the ones to pick up as trips
-- to a battlemaster. Now they're a kind of their own, off until you tick it.
--   A quest is one when the quest data files it under a battleground or
--   under "Battlegrounds", or when it, or the step itself, asks for Marks of Honor.
-- (Conflict at Darkspear Islands was none of these: that battleground is WoW: Forever's own, so its zone wasn't in the
-- list, and the quest's words weren't read. Now they are, so the next new battleground's quests are known by theirs.)
ns.quests.BG_ZONES = { [2597] = "Alterac Valley", [3277] = "Warsong Gulch", [3358] = "Arathi Basin", [16606] = "Darkspear Islands" }
ns.quests.BG_SORT = -25   -- the quest data's "Battlegrounds" heading
local function asksMarks(text) return type(text) == "string" and text:lower():find("marks? of honor") ~= nil end
-- Pure: raw: the quest's data ({ zoneOrSort, objectivesText }); text: a step's words.
function ns.quests.IsBattleground(raw, text)
    local z = type(raw) == "table" and tonumber(raw.zoneOrSort) or nil
    if z and (ns.quests.BG_ZONES[z] or z == ns.quests.BG_SORT) then return true end
    local asks = type(raw) == "table" and raw.objectivesText or nil
    for _, line in ipairs(type(asks) == "table" and asks or { asks }) do if asksMarks(line) then return true end end
    return asksMarks(text)
end
local bgMemo = {}
local function battleground(g)
    if type(g) ~= "table" or type(g.key) ~= "string" then return false end
    if g.blockedShort == "from battlegrounds" then return true end
    local id = tonumber(g.key:match("^pickup:(%d+)$") or g.key:match("^(%d+):"))
    if not id then return false end
    local known = bgMemo[id]
    if known == nil then
        local raw = ns.quests.QuestieGet and ns.quests:QuestieGet("GetQuest", id) or nil
        known = ns.quests.IsBattleground(raw, nil)
        if raw then bgMemo[id] = known end   -- (quest data not in yet: asked again)
    end
    return known or ns.quests.IsBattleground(nil, g.text)
end
ns.quests.GoalIsBattleground = battleground

-- A quest to pick up far enough under your level is the low kind, else new.
ns:Register("routeKind", "lowQuests", { order = 30, default = false, custom = "lines",
    label = "Low-level quests (grey ones too; shortest order)", short = "low-level quests",
    tip = "Quests to pick up that are more than 4 levels under you, grey ones too: for doing every quest in a zone. "
        .. "While this is ticked the route goes by the shortest path, since XP would always leave them for last.",
    -- (26.53.306: Auto passed them over with the tick on, and nothing said so.)
    autoTip = "Quests far below you, grey ones too, in the zone Auto is working: done like the others before it moves on. "
        .. "It makes no trip to another zone for them, and doesn't choose a zone by them. With your quest log nearly full they wait first. "
        .. "While this is ticked the steps go by the shortest path, not by XP.",
    match = function(g, level) return pickup(g) and low(g, level) and not battleground(g) end })

-- (After the others in the menu; the quest kinds above leave its steps to it.)
ns:Register("routeKind", "battlegrounds", { order = 68, default = false, custom = "lines",
    label = "Battlegrounds (their quests)", short = "battlegrounds",
    tip = "Quests done in a battleground or handed in for its marks (Warsong Gulch, Arathi Basin, Alterac Valley): the ones in your log, and the ones to pick up. "
        .. "Off: they're left out of your route and its lists. On: hover one for the XP it gives at your level.",
    match = function(g) return battleground(g) and not g.finished end })   -- (26.52.13: a finished one is a hand-in like any other)

ns:Register("routeKind", "quests", { order = 10, default = true, custom = "lines",
    label = "Current quests", short = "current quests",
    tip = "The quests in your log: their objectives, then their turn-ins.",
    match = function(g)
        if battleground(g) and not g.finished then return false end
        return g.provider == "questie" or g.provider == "native"   -- (no source: a quest step made by hand, as tests do)
            or (g.provider == nil and type(g.key) == "string" and g.key:find("^%d+:") ~= nil)
    end })

ns:Register("routeKind", "newQuests", { order = 20, default = true, custom = "lines",
    label = "New quests", short = "new quests",
    tip = "Quests to pick up that are still worth the XP at your level (and not above your limit: Quest levels, below).",
    autoTip = "Quests to pick up in the zone Auto is working, still worth the XP at your level. "
        .. "From other zones only what your class, a dungeon you ticked, an XP bonus or a profession needs.",
    match = function(g, level) return pickup(g) and not low(g, level) and not battleground(g) end })

-- (0.35.419: "that recent fix for repeatable quests, perhaps we make that a
-- toggle in the Route includes?" The step of 0.35.411 belonged to no kind, so
-- nothing could turn it off.)
ns:Register("routeKind", "repeatables", { order = 61, default = true, withDungeon = false,
    label = "Repeatable hand-ins (when you carry what they take)", short = "repeatable hand-ins",
    -- (0.35.597: says what it never does: "What I don't want it telling me to do is accept repeatable quests".)
    tip = "On: one step at an NPC with repeatable hand-ins (Mangletooth's Blood Shard blessings), only while you carry or bank what they take and it's on your way. "
        .. "Skip it when you'd rather keep the items. Flow never asks you to accept a repeatable quest, ticked or not: "
        .. "quests you do once (for their XP) are quests to pick up, as usual. Off: no repeatable hand-ins either.",
    match = function(g) return g.repeatable == true or (type(g.key) == "string" and g.key:find("^repeat:") ~= nil) end })

-- (0.35.662) And a recipe your profession plan needs from a trainer (learn:<prof>:<recipe>): "Make 26 x
-- Silk Bandage: learn Silk Bandage first", and the step to learn it was among the profession steps, off
-- the route since 0.35.586. One trip to a trainer you'd pass anyway, which the rest of the plan waits for.
local function learnStep(g)
    return type(g) == "table" and g.provider == "skillplan" and type(g.key) == "string" and g.key:find("^learn:") ~= nil
end
ns.nav.LearnStep = learnStep
-- (26.52.3) And a profession's own training: its next tier (train:<prof>), recipes you hold the materials for
-- (learnheld:), a trainer whose list Flow hasn't read (trainerlist:).
local function profTraining(g)
    return type(g.key) == "string" and ((g.provider == "errands" and g.key:find("^train:") ~= nil)
        or (g.provider == "skillplan" and (g.key:find("^train:") or g.key:find("^learnheld:") or g.key:find("^trainerlist:")) ~= nil))
end
ns:Register("routeKind", "training", { order = 40, default = true, profMode = true,
    label = "Trainers: class, weapon skills, riding, professions", short = "training",
    tip = "Your class trainer when spells are waiting, a weapon master when a weapon in your bags would be an upgrade, riding, "
        .. "the next step of a profession you have (Journeyman Cooking, once you can learn and pay it), "
        .. "and a recipe your profession plan needs from a trainer (Silk Bandage for First Aid). "
        .. "They're steps of your route however your profession steps show, and in a town with a trainer they come before you leave it.",
    autoTip = "Trainers: your class, weapon skills, riding, and the professions you have. "
        .. "New spells after a level, and riding, are trips of their own; Auto visits the others when they're close to your way.",
    match = function(g) return g.key == "train:class" or g.provider == "weaponskill" or g.provider == "mount" or learnStep(g) or profTraining(g) end })

ns:Register("routeKind", "professions", { order = 50, default = false, custom = false, withDungeon = false, profMode = true,   -- (0.35.586: nodes only by default)
    label = "Profession steps", short = "professions",   -- (0.35.773: "Professions" is the window, Menu.lua)
    tip = "Learning a profession you planned, and gathering, fishing and crafting stops when a skill is behind your level. "
        .. "Off (the usual since 0.35.586): herbs and ore near you show on the minimap and in the Flow Tracker, and the route doesn't go for them. "
        .. "On: on the route with everything else, or on their own faint arrow (the line below), under the main one or beside it. "
        .. "Training stays on your route either way: its tick is Trainers.",
    autoTip = "Learning a profession you planned, gathering, fishing and crafting, when it's close to your way: Auto makes no trip for it. "
        .. "For a route that is your professions, turn on professions mode.",
    match = function(g) return g.provider == "skillplan" or g.provider == "craftbuy" or (g.provider == "errands" and g.key ~= "train:class") end })

ns:Register("routeKind", "town", { order = 60, default = true,
    label = "Repair, selling (when needed)", short = "town errands",   -- (the hearthstone has a tick of its own: Hearth.lua)
    tip = "A repairer when your gear is worn, a vendor when your bags fill, an auction house when they hold things to list, "
        .. "and a vendor you pass who sells what a spell of yours takes (Stranglethorn Seed for Rebirth).",
    autoTip = "Repair and selling: a trip of its own when it's urgent (gear about to break, full bags), otherwise when it's close to your way.",
    match = function(g) return g.provider == "repair" or g.provider == "merchant" or g.provider == "auctionhouse" or g.provider == "spellReagents" end })
