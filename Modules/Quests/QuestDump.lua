-------------------------------------------------------------------------------
-- Flow - Quests/QuestDump.lua
-- What the quest data says about the quests Flow can't place (0.35.382).
--
-- "Can we do something with these quests? Something must be known ... figure
-- out how we add objectives or waypoints to complete them, not have 13
-- blocking quest objectives." Before a fix: the facts. For every quest with
-- a step Flow lists as "doesn't know where", this prints the quest's record
-- as the quest data has it (its objectives and what each is, the items it
-- needs first, the spots it marks for the quest as a whole), what each item
-- named there is said to come from, and what you carry for the quest. It's
-- in the diagnostics ("quest data") and on /flow questdata [quest number].
-- Reading only: nothing here changes the route.
-------------------------------------------------------------------------------

local _, ns = ...
local QD = {}
ns.questDump = QD

QD.MAX = 8   -- quests per dump

-- Pure: how many entries a table has (nil: 0).
function QD.Count(t)
    local n = 0
    for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
    return n
end

-- Pure: the quest numbers of the steps Flow couldn't place, in order, once each.
--   goals: { { key, blockedBy } }; questOf(key) -> number or nil
function QD.Unknown(goals, questOf, max)
    local out, seen = {}, {}
    for _, g in ipairs(goals or {}) do
        local id = type(g.blockedBy) == "string" and g.blockedBy:find("Flow doesn't know where", 1, true) and questOf(g.key) or nil
        if id and not seen[id] and #out < (max or QD.MAX) then seen[id] = true; out[#out + 1] = id end
    end
    return out
end

local function call(db, fname, id)
    local fn = db and db[fname]
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, id)
    if ok and type(r) == "table" then return r end
    ok, r = pcall(fn, db, id)
    if ok and type(r) == "table" then return r end
    return nil
end

-- Pure: one value on a line, short.
function QD.Short(v, depth)
    depth = depth or 0
    if type(v) ~= "table" then return tostring(v) end
    if depth >= 2 then return "{...}" end
    local parts, n = {}, 0
    for k, x in pairs(v) do
        n = n + 1
        if n <= 8 then parts[#parts + 1] = (type(k) == "number" and "" or (tostring(k) .. "=")) .. QD.Short(x, depth + 1) end
    end
    return "{" .. table.concat(parts, ", ") .. (n > 8 and string.format(", +%d more", n - 8) or "") .. "}"
end

-- What the data says an item comes from.
local function itemLine(db, id)
    local item = call(db, "GetItem", id)
    if not item then return string.format("item %s: not in the quest data; you carry %d", tostring(id), ns.api.Count(id)) end
    return string.format("item %d %s: from %d kind(s) of mob, %d kind(s) of object, %d item(s) that hold it, %d vendor(s); class %s; you carry %d",
        id, tostring(item.name), QD.Count(item.npcDrops), QD.Count(item.objectDrops), QD.Count(item.itemDrops), QD.Count(item.vendors),
        tostring(item.class), ns.api.Count(id))
        .. (QD.Count(item.itemDrops) > 0 and ("; held by item(s) " .. QD.Short(item.itemDrops)) or "")
end

-- One quest's record, as lines.
function QD.Quest(id)
    local out = {}
    local db = ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB()
    local quest = db and call(db, "GetQuest", id)
    if not quest then return { string.format("quest %s: the quest data has no record of it", tostring(id)) } end
    out[#out + 1] = string.format("quest %d %s (level %s): %d objective(s) in the data", id, tostring(quest.name), tostring(quest.level), QD.Count(quest.ObjectiveData))
    for i, od in pairs(type(quest.ObjectiveData) == "table" and quest.ObjectiveData or {}) do
        out[#out + 1] = string.format("  objective %s: type %s, id %s, text %s", tostring(i), tostring(od.Type), tostring(od.Id), tostring(od.Text))
        if od.Type == "item" and type(od.Id) == "number" then out[#out + 1] = "    " .. itemLine(db, od.Id) end
        -- (0.35.830) And a kill-credit objective's creatures: where it's done ("Kodos tamed").
        if od.Type == "killcredit" then out[#out + 1] = string.format("    counted for npc %s", tostring(od.RootId)) end
        for _, n in ipairs((od.Type == "monster" or od.Type == "killcredit") and ns.quests.ActedOn(od) or {}) do
            local npc = call(db, "GetNPC", n)
            out[#out + 1] = string.format("    npc %d %s: spawns in %d zone(s), waypoints in %d", n, tostring(npc and npc.name), QD.Count(npc and npc.spawns), QD.Count(npc and npc.waypoints))
        end
    end
    for _, field in ipairs({ "requiredSourceItems", "sourceItemId", "triggerEnd", "extraObjectives", "objectives", "preQuestSingle", "preQuestGroup", "questFlags", "specialFlags", "parentQuest", "childQuests" }) do
        local v = quest[field]
        if v ~= nil and not (type(v) == "table" and next(v) == nil) and v ~= 0 then out[#out + 1] = string.format("  %s: %s", field, QD.Short(v)) end
    end
    for _, itemId in ipairs(ns.quests.SourceItems and ns.quests.SourceItems(quest) or {}) do out[#out + 1] = "  needs first: " .. itemLine(db, itemId) end
    if type(quest.sourceItemId) == "number" and quest.sourceItemId > 0 then out[#out + 1] = "  given with it: " .. itemLine(db, quest.sourceItemId) end
    local nSpecial, nSpots = 0, 0
    for _, so in pairs(type(quest.SpecialObjectives) == "table" and quest.SpecialObjectives or {}) do
        nSpecial = nSpecial + 1
        for _, entry in pairs(type(so) == "table" and type(so.spawnList) == "table" and so.spawnList or {}) do
            if type(entry) == "table" and type(entry.Spawns) == "table" and next(entry.Spawns) then nSpots = nSpots + 1 end
        end
        out[#out + 1] = string.format("  special objective: type %s, id %s, icon %s, objective %s, %s", tostring(type(so) == "table" and so.Type), tostring(type(so) == "table" and so.Id),
            tostring(type(so) == "table" and so.Icon), tostring(type(so) == "table" and so.RealObjectiveIndex),
            tostring(type(so) == "table" and (so.Description or so.Text)))
    end
    out[#out + 1] = string.format("  spots marked for the quest as a whole: %d special objective(s), %d with places", nSpecial, nSpots)
    -- (26.53.38) What Flow made of them, as its steps say it now (HowTo.lua).
    for _, l in ipairs(ns.howTo.Lines(id)) do out[#out + 1] = "  " .. l end
    -- (The people among them, and what Flow makes of each: QuestGivers.lua.)
    local QG = ns.questGivers
    if QG then
        local text = QG.Text(quest)
        out[#out + 1] = "  the quest's own words: " .. (text ~= "" and text:sub(1, 300) or "none in the data")
        for _, e in ipairs(QG.Entries(quest)) do
            out[#out + 1] = string.format("  marked: %s (id %s): %s", tostring(e.name), tostring(e.id), tostring(e.desc))
        end
        local okS, steps = pcall(QG.StepsFor, quest, id)
        for _, s in ipairs(okS and steps or {}) do out[#out + 1] = "  a step of its own: " .. tostring(s.text) end
        -- (0.35.835) The marks that aren't people: one step for each mark's creatures or things.
        local okC, groups = pcall(QG.GroupsFor, quest)
        for _, g in ipairs(okC and groups or {}) do
            local names = {}
            for _, e in ipairs(g.entries) do names[#names + 1] = tostring(e.name) end
            out[#out + 1] = string.format("  one step (%s) for %d kind(s): %s: %s", QG.GroupKind(g), #names, tostring(g.desc), table.concat(names, ", "))
        end
    end
    -- The game's own marker and what you carry.
    local okW, wx, wy = pcall(function()
        if C_QuestLog and C_QuestLog.GetNextWaypoint then return select(2, C_QuestLog.GetNextWaypoint(id)) end
    end)
    out[#out + 1] = string.format("  the game's own marker: %s", okW and wx and string.format("%.1f, %.1f", (ns.api.Safe(wx) or 0) * 100, (ns.api.Safe(wy) or 0) * 100) or "none")
    local learned = 0
    for i = 1, 6 do
        local pts = ns.learnedSpots and ns.learnedSpots.Points and ns.learnedSpots.Points(id, i)
        if pts and #pts > 0 then learned = learned + 1 end
    end
    out[#out + 1] = string.format("  objectives Flow has learned a place for from you: %d", learned)
    return out
end

-- What a friendly NPC hands over for your quests (0.35.559). "It's directing me to Pixel
-- inside of Splinter Tree Post. But in order for me to get the Saw Blade, I need the
-- Deadly Blunderbuss, and I do not currently have that." The quest data files Pixel as
-- the one who "drops" the Warsong Saw Blades; a hand-in of his (Satyr Horns) was taken as
-- the way to them (0.35.526), and that's done now, blades not given. Before another fix,
-- the facts: for each item your quests collect that a friendly NPC "drops", the NPC's
-- quests (the ones he starts and takes in), whether you've done them or have them, and
-- what each asks for and needs first. Questie's own reading of the item comes too.
QD.HANDED_MAX = 6   -- items
function QD.HandedOver()
    local out = {}
    local db = ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB()
    local Q = ns.quests
    if not (db and Q and Q.LogIds) then return out end
    local function state(qid)
        if Q.IsCompleted and Q:IsCompleted(qid) then return "done" end
        if Q.InLog and Q:InLog(qid) then return "in your log" end
        return "not taken"
    end
    local function items(list)
        local names = {}
        for _, v in pairs(type(list) == "table" and list or {}) do
            local itemId = type(v) == "table" and (v[1] or v.Id) or v
            if type(itemId) == "number" then
                local it = call(db, "GetItem", itemId)
                names[#names + 1] = string.format("%s (%d, you carry %d)", tostring(it and it.name or "?"), itemId, ns.api.Count(itemId))
            end
        end
        return #names > 0 and table.concat(names, ", ") or "nothing"
    end
    local seenItem, n = {}, 0
    for qid in pairs(Q:LogIds()) do
        local quest = call(db, "GetQuest", qid)
        for _, od in pairs(type(quest and quest.ObjectiveData) == "table" and quest.ObjectiveData or {}) do
            if od.Type == "item" and type(od.Id) == "number" and not seenItem[od.Id] and n < QD.HANDED_MAX then
                seenItem[od.Id] = true
                local item = call(db, "GetItem", od.Id)
                for _, npcId in ipairs(type(item and item.npcDrops) == "table" and item.npcDrops or {}) do
                    local npc = call(db, "GetNPC", npcId)
                    if npc and npc.friendlyToFaction and npc.friendlyToFaction ~= "" then
                        n = n + 1
                        out[#out + 1] = string.format("%s (item %d, for %s) \"drops\" from %s (npc %d, friendly to %s): you carry %d",
                            tostring(item.name), od.Id, tostring(quest.name), tostring(npc.name), npcId, tostring(npc.friendlyToFaction), ns.api.Count(od.Id))
                        local fields = {}
                        for k, v in pairs(item) do
                            if k ~= "name" and v ~= nil and not (type(v) == "table" and next(v) == nil) then fields[#fields + 1] = tostring(k) .. "=" .. QD.Short(v) end
                        end
                        table.sort(fields)
                        out[#out + 1] = "  the item in the data: " .. table.concat(fields, "; ")
                        local quests, seenQ = {}, {}
                        for _, list in ipairs({ npc.questStarts or {}, npc.questEnds or {} }) do
                            for _, x in ipairs(list) do if not seenQ[x] then seenQ[x] = true; quests[#quests + 1] = x end end
                        end
                        table.sort(quests)
                        for _, x in ipairs(quests) do
                            local qx = call(db, "GetQuest", x)
                            local wants = {}
                            for _, o in pairs(type(qx and qx.ObjectiveData) == "table" and qx.ObjectiveData or {}) do
                                if o.Type == "item" and type(o.Id) == "number" then wants[#wants + 1] = o.Id end
                            end
                            out[#out + 1] = string.format("  %s quest %d %s (level %s, %s): asks for %s; needs first %s; then %s",
                                (npc.questStarts and tContains and tContains(npc.questStarts, x)) and "starts" or "takes in",
                                x, tostring(qx and qx.name), tostring(qx and qx.level), state(x), items(wants),
                                items(qx and Q.SourceItems and Q.SourceItems(qx) or (qx and qx.requiredSourceItems)),
                                QD.Short(qx and qx.nextQuestInChain or "-"))
                        end
                    end
                end
            end
        end
    end
    if #out > 0 then table.insert(out, 1, "items a friendly NPC hands over for your quests (what the data says he wants):") end
    return out
end

function QD.Lines(arg)
    local id = tonumber(arg)
    if id then return QD.Quest(id) end
    local N = ns.nav
    local list = QD.Unknown(N and N.blockedGoals or {}, function(key) return ns.focus and ns.focus.QuestOf(key) end)
    -- (And the quests placed at spots marked for the quest as a whole, or at its people.)
    local seen = {}
    for _, x in ipairs(list) do seen[x] = true end
    for _, g in ipairs(N and N.Goals and N:Goals() or {}) do
        local key = type(g.key) == "string" and g.key or ""
        local qid = (key:find(":wp$") or key:find(":giver:", 1, true)) and tonumber(key:match("(%d+):")) or nil
        if qid and not seen[qid] and #list < QD.MAX then seen[qid] = true; list[#list + 1] = qid end
    end
    local out = { string.format("quests with a step Flow can't place: %d (the quest data's record of each)", #list) }
    for _, q in ipairs(list) do
        local ok, lines = pcall(QD.Quest, q)
        if ok then for _, l in ipairs(lines) do out[#out + 1] = "  " .. l end
        else out[#out + 1] = string.format("  quest %d: reading it failed: %s", q, tostring(lines)) end
    end
    -- (0.35.559) And what friendly NPCs hand over for your quests, and what they want for it.
    local okH, handed = pcall(QD.HandedOver)
    if okH then for _, l in ipairs(handed) do out[#out + 1] = l end
    else out[#out + 1] = "items a friendly NPC hands over: reading them failed: " .. tostring(handed) end
    -- (26.53.38) Every step with something to do first, as it's shown: the words, done or not, what it needs (HowTo.lua).
    local okT, told = pcall(ns.howTo.Lines)
    out[#out + 1] = okT and string.format("steps with something to do first: %d", #told) or ("steps with something to do first: reading them failed: " .. tostring(told))
    for _, l in ipairs(okT and told or {}) do out[#out + 1] = "  " .. l end
    return out
end

ns.commands.questdata = function(arg)
    for i, l in ipairs(QD.Lines(arg)) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow questdata <quest number>")
end
