-- Marks the nameplates of units your quests need. Two things at most:
--   what to do  a small sign with your count (3/10): kill it, loot it, talk to it, use something on it
--   (o)         beside that: it's for the step you're on now (the mob to kill or loot, the turn-in, quest giver or trainer), or for
--               one right by it (your waypoint's area), in the route colour (purple in Auto); green on the party member you
--               follow. No (o): take it if it's in your way. No mark: Flow doesn't need it.
-- ON FLOW'S OWN NAMEPLATES (26.53.153) they stand with the level at the left (PlateSquare.lua), in Flow's own plain signs, and one
-- thing to do at most: what the current step wants first, the rest is in the mob's tooltip (QM.One).
-- ON THE GAME'S they stand above the plate: a skull to kill, a diamond to loot, a star to talk, each with its count. One with the
-- (o) has the sign for the step beside it (until 26.53.153 the (o) stood alone: "on exactly the mob that matters most you
-- couldn't see whether to kill it or loot it"). One without can show several, side by side: e.g. skull 3/10 and diamond 0/1.
--
-- Markers sit on nameplates, so nameplates must be on: V toggles enemy
-- nameplates, Shift+V friendly ones (needed for NPC markers).
--
-- Which mob drops which item comes from Questie + QuestieDB when installed;
-- without them it's learned the first time you loot the item from a mob.

local _, ns = ...

local ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d"
local KIND_ICON = { kill = 8, item = 3, talk = 1, use = 2 }   -- (use, 0.35.832: no item icon known) (the route step's NPC gets Flow's (o): targetMark)
-- A yellow "!": this mob drops an item that starts a quest you can take
-- (instead of Questie's "!" at every spawn on the map: QuestData.lua), often
-- enough to be worth killing it for (26.52.77: DropChance.lua).
local KIND_TEXTURE = { drop = "Interface\\GossipFrame\\AvailableQuestIcon" }
local dropStarts = {}  -- [lower mob name] = { { item, quest, worth, words } }, the ones worth it first (DropChance.lua)

local kills = {}       -- [lower mob name] = { "3/10", ... } (one per quest)
local uses = {}        -- (0.35.832) [lower mob name] = { { label = "0/5", icon = the item's } }: used on, not killed
local items = {}       -- [lower item name] = "2/6"
local dropsBy = {}     -- [lower mob name] = { [lower item name] = true } from Questie
local texts = {}       -- { lower objective text, ... } for name mentions
local plates = {}      -- [unit token] = true
local routeNames = {}  -- [lower name] = "current" | "here" | "next": who your route's steps are about
local routeKeys = {}   -- (26.52.102) [lower name] = { the keys of the steps it's for } (Nav/RouteMarks.lua)
local stepDone = {}    -- (26.52.102) ["677:1"] = true: that objective is done, by the quest log
local keyNow            -- "677:1": the objective being read (readQuests), kept with what it asks for
local itemKey = {}      -- [lower item name] = that, for an item
local killOf = {}      -- (26.52.102) [lower mob name] = { quest, n, done }: the objective that counts it

local function db() return ns.db.quests end
ns.questMarks = ns.questMarks or {}

-------------------------------------------------------------------------------
-- Mobs a profession wants (0.35.319). "It is telling me that along my path I
-- should be collecting Kodo meat and Strider meat. And I was just by some and
-- I didn't realize I should have been killing them. Can we put a different
-- kind of icon above them that shows the profession ... and add to the
-- tooltip that we need to kill this for cooking." The route's "Loot Kodo
-- Meat" steps (SkillPlan.lua: key farm:<item>, with prof, loot, have, need
-- and the mobs that drop it) are along the way, never a step of their own,
-- so nothing marked their mobs. Now each of them gets the profession's icon
-- over its nameplate, with your count, and a Flow line in its tooltip.
-------------------------------------------------------------------------------

ns.questMarks.PROF_FALLBACK = "Interface\\GossipFrame\\TrainerGossipIcon"
-- Pure: { [lower mob name] = { prof, loot, have, need, icon } } from route
-- steps. iconOf(prof) -> the profession's icon.
function ns.questMarks.ProfMobs(goals, iconOf)
    local out = {}
    for _, g in ipairs(goals or {}) do
        if type(g) == "table" and type(g.key) == "string" and g.key:find("^farm:") and g.prof then
            for _, mob in ipairs(g.npcs or {}) do
                local k = tostring(mob):lower()
                if not out[k] then
                    out[k] = { prof = g.prof, loot = g.loot, have = g.have, need = g.need, key = g.key,
                               icon = (iconOf and iconOf(g.prof)) or ns.questMarks.PROF_FALLBACK }
                end
            end
        end
    end
    return out
end
-- Pure: the tooltip's line: "Flow: loot Kodo Meat for Cooking, 0 -> 8".
function ns.questMarks.TipLine(pm)
    local count = (pm.have and pm.need) and (", " .. ns.Progress(pm.have, pm.need)) or ""
    return string.format("Flow: loot %s for %s%s", tostring(pm.loot or "what it drops"), tostring(pm.prof), count)
end
-- The route's steps that ask for a profession's drops, looked at every 2 s.
local profMobs, profAt = {}, -10
local function profMobsNow()
    local now = GetTime()
    if now - profAt < 2 then return profMobs end
    profAt = now
    local N, D = ns.nav, ns.disposition
    local goals = {}
    for _, g in ipairs(N and N.alongGoals or {}) do goals[#goals + 1] = g end
    for _, s in ipairs(N and N.plan or {}) do goals[#goals + 1] = s.goal end
    profMobs = ns.questMarks.ProfMobs(goals, function(p) return D and D.PROF_ICON and D.PROF_ICON[p] end)
    return profMobs
end

-- "Kobold Vermin slain: 3/10" or "3/10 Kobold Vermin slain" -> "Kobold Vermin", "3/10"
local function parseObjective(text)
    local count = text:match("(%d+%s*/%s*%d+)")
    local s = text:gsub("%d+%s*/%s*%d+", "")
    s = s:gsub("%s*:%s*$", ""):gsub("^%s*:?%s*", "")
    s = s:gsub("%s+[Ss]lain$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return s, count and count:gsub("%s", "") or nil
end

-- odItem: Questie's objective data for this objective (if available), so
-- item objectives know which mobs drop the item without having to learn it.
-- Pure: "3/5" -> have, need (nil, nil when it isn't a count).
function ns.questMarks.Count(count)
    local have, need = tostring(count or ""):match("^(%d+)/(%d+)$")
    return tonumber(have), tonumber(need)
end
-- (0.35.832) Pure: the marks for a kill-credit objective's creatures, whatever they are to you
-- (hostile, neutral like Kodo Roundup's kodos, or friendly).
--   od: the quest data's objective; quest: the quest (its thing to use: ns.quests.ToolOf);
--   count: "0/5"; nameOf(npcId) -> name; iconOf(itemId) -> icon
-- -> { { name = lower name, kind = "use" | "kill", label, icon } }
function ns.questMarks.CreditMarks(od, quest, count, nameOf, iconOf)
    local out = {}
    local tool = ns.quests.ToolOf and ns.quests.ToolOf(quest) or nil
    local icon = tool and iconOf and iconOf(tool) or nil
    for _, id in ipairs(ns.quests.ActedOn and ns.quests.ActedOn(od) or {}) do
        local name = nameOf(id)
        if type(name) == "string" and name ~= "" then
            out[#out + 1] = { name = name:lower(), kind = tool and "use" or "kill", label = count or "", icon = icon }
        end
    end
    return out
end
-- (0.35.835) Pure: the creatures to kill that the quest data marks for a quest's objectives that
-- give no kill count of their own (Gelkis Alliance's reputation: the Magram centaur), lower case,
-- each once. groups: QuestGivers.lua QG.Groups; open(index) -> that objective (0: the quest) is
-- still to do; have: the names already marked for a count (left as they are).
function ns.questMarks.MarkedKills(groups, open, have)
    local out, seen = {}, {}
    local QG = ns.questGivers
    for _, g in ipairs(groups or {}) do
        if QG.GroupKind(g) == "kill" and open(g.index or 0) then
            for _, e in ipairs(g.entries or {}) do
                local l = type(e.name) == "string" and e.name:lower() or nil
                if l and l ~= "" and not seen[l] and not (have and have[l]) then seen[l] = true; out[#out + 1] = l end
            end
        end
    end
    return out
end
-- (0.35.832) Pure: why a nameplate has no (o), for the diagnostics. rank: the route's word for its
-- name (routeNames: "current", "here", "next" or nil); attackable: the game's UnitCanAttack (nil: hidden).
function ns.questMarks.NoDotWhy(rank, attackable, done)
    if not rank then return "its name isn't one of your route's current or next steps' creatures or NPCs" end
    if done and attackable then return "every step it was for is done" end
    if rank == "next" and attackable then return "a later step's creature you can attack: it keeps its own mark (skull, diamond or item)" end
    if rank == "next" and attackable == nil then return "a later step's creature: the game hid whether you can attack it" end
    return "dead, or the game hid its name"
end
-- Is enough of an objective's item in your bank (with what's in your bags)?
function ns.questMarks.InBank(itemId, count)
    local QB = ns.questBags
    if not (QB and QB.InBank and itemId) then return false end
    local have, need = ns.questMarks.Count(count)
    if QB.InBank(itemId, need, have) then return true end
    return ns.questHeld.Where(ns.questHeld.InBank(itemId), ns.questHeld.InMail(itemId), need, have) ~= nil   -- (26.52.122: or your mail)
end
local banked = {}   -- [item name, lower case] = its count: asked for, and in your bank
ns.questMarks._banked = banked   -- (tests, the diagnostics)
local bankedId = {}   -- [item name, lower case] = its item ID (0.35.813: the line says how many the bank holds)
-- Pure (0.35.813): the diagnostics' line for a thing the quest asks for that lies in your bank. It read
-- "in your bank: stormheart's still-beating heart 0/1 (enough with what you carry: ...)", which says
-- both "none" and "enough". The quest log counts only your bags; this says what the bank holds too.
--   count: the quest log's "0/1"; inBank: how many the bank holds (nil: not known).
function ns.questMarks.BankLine(name, count, inBank)
    local have, need = ns.questMarks.Count(count)
    local bank = tonumber(inBank)
    local parts = {}
    parts[#parts + 1] = bank and string.format("%d in the bank", bank) or "some in the bank"
    if have then parts[#parts + 1] = string.format("%d in your bags", have) end
    if need then parts[#parts + 1] = string.format("%d needed", need) end
    return string.format("  in your bank: %s: %s (your quest log counts only your bags: %s). Not marked on the mobs that drop it.",
        tostring(name), table.concat(parts, ", "), tostring(count ~= nil and count ~= "" and count or "no count"))
end
-- Which objective the last label of a mob's list is from (beside the labels: list.keys[#list]).
function ns.questMarks.KeyOf(list, key)
    list.keys = list.keys or {}
    list.keys[#list] = key
end
local function addObjective(text, kind, finished, od, quest)
    if finished or not text or text == "" then return end
    -- (0.35.832) Counted for one creature, done to the ones it lists ("Kodos tamed 0/5": the Aged, Dying
    -- and Ancient Kodos). Its words name none of them, so they got no mark: now each gets its count,
    -- under the thing you use on them when the quest gives one (the Kodo Kombobulator), else a skull.
    if od and od.Type == "killcredit" then
        local _, count = parseObjective(text)
        for _, mark in ipairs(ns.questMarks.CreditMarks(od, quest, count, function(id)
            local npc = ns.quests:QuestieGet("GetNPC", id)
            return npc and npc.name
        end, function(id) return ns.api.ItemIcon and ns.api.ItemIcon(id) or nil end)) do
            local list = mark.kind == "use" and uses or kills
            list[mark.name] = list[mark.name] or {}
            table.insert(list[mark.name], mark.kind == "use" and { label = mark.label, icon = mark.icon, key = keyNow } or mark.label)
            if mark.kind ~= "use" then ns.questMarks.KeyOf(list[mark.name], keyNow) end
        end
        texts[#texts + 1] = text:lower()
        return
    end
    local name, count = parseObjective(text)
    local lname = name:lower()
    if kind == "monster" then
        kills[lname] = kills[lname] or {}
        table.insert(kills[lname], count or "")
        ns.questMarks.KeyOf(kills[lname], keyNow)
    elseif kind == "item" then
        -- (0.35.398: enough of it lies in your bank: you have it. No mark on the
        -- mobs that drop it, no "0/1" in their tooltips: you wouldn't even get
        -- the drop. The route has a step to take it out instead, Goals.lua.)
        if od and od.Type == "item" and ns.questMarks.InBank(od.Id, count) then
            banked[lname] = count or ""
            bankedId[lname] = od.Id
            return
        end
        items[lname], itemKey[lname] = count or "", keyNow
        local item = od and od.Type == "item" and ns.quests:QuestieGet("GetItem", od.Id)
        for _, npcId in ipairs(item and item.npcDrops or {}) do
            local npc = ns.quests:QuestieGet("GetNPC", npcId)
            if npc and npc.name then
                local key = npc.name:lower()
                dropsBy[key] = dropsBy[key] or {}
                dropsBy[key][lname] = true
            end
        end
    end
    texts[#texts + 1] = text:lower()
end

local function questieObjectives(questID)
    local q = questID and ns.quests.QuestieGet and ns.quests:QuestieGet("GetQuest", questID)
    return q and q.ObjectiveData or {}, q
end

-- (0.35.835) The creatures the quest data marks for objectives that name none (a reputation: Gelkis
-- Alliance's Magram centaur) get a skull. finished[j]: objective j is done.
local function addMarked(quest, finished)
    local QG = ns.questGivers
    if not (QG and QG.GroupsFor and type(quest) == "table" and quest.SpecialObjectives) then return end
    local okG, groups = pcall(QG.GroupsFor, quest)
    if not okG then return end
    local n, left = #finished, 0
    for j = 1, n do if not finished[j] then left = left + 1 end end
    local open = function(index)
        if index and index > 0 and index <= n then return not finished[index] end
        return left > 0
    end
    for _, l in ipairs(ns.questMarks.MarkedKills(groups, open, kills)) do kills[l] = { "" } end
end

-- (26.52.102) What the quest log says of each objective, done or not. An open one for a mob counts before a done one.
local function noteObjective(quest, n, text, kind, finished)
    if finished then stepDone[quest .. ":" .. n] = true end
    if kind ~= "monster" or not text then return end
    local l = parseObjective(text):lower()
    if l ~= "" and not (killOf[l] and not killOf[l].done) then killOf[l] = { quest = quest, n = n, done = finished and true or false } end
end
-- (26.53.168) What a quest needs first and is still to be found (NeedsFirst.lua's NF.ToFind: a key, what a hand-in takes that
-- calls up its mob): your count on the mobs that drop it, and a step for their tooltip (DropTip.lua), from the one list.
local needBy = {}     -- [mob, lower case] = { a step as DropTip.lua reads it }
local needHave = {}   -- [item] = how many you had when it was read
-- Pure: quest: { Id, name }; found: NF.ToFind's; into: { items, keys, drops, steps }, as items, itemKey, dropsBy and needBy
function ns.questMarks.AddNeeds(quest, found, into)
    for _, e in ipairs(found) do
        local lname, key = e.name:lower(), quest.Id .. ":item:" .. e.id
        local more = e.want and (e.want > 1 or e.sure)
        if not into.items[lname] then   -- (an objective wants it too: that count stands)
            into.items[lname] = more and string.format(e.sure and "%d/%d" or "%d/~%d", e.have, e.want) or tostring(e.have)
            into.keys[lname] = key
        end
        local step = { key = key, item = e.id, target = e.name, title = quest.name, npcs = e.from, kind = "collect",
            text = "Get " .. e.name .. (more and string.format(e.sure and " %d/%d" or " (%d of about %d)", e.have, e.want) or "") }
        for _, mob in ipairs(e.from) do
            local l = mob:lower()
            into.drops[l] = into.drops[l] or {}
            into.drops[l][lname] = true
            into.steps[l] = into.steps[l] or {}
            table.insert(into.steps[l], step)
        end
    end
end
function ns.questMarks.NeedsFrom(name) return needBy[name:lower()] end
local function addNeeds(quest, objectives)
    if type(quest) ~= "table" then return end
    for _, id in ipairs(ns.quests.SourceItems(quest)) do needHave[id] = ns.needsFirst.Have(id) end
    local ok, found = pcall(ns.needsFirst.ToFind, quest, objectives, function(kind, id) return ns.quests:QuestieGet(kind, id) end)
    if ok then ns.questMarks.AddNeeds(quest, found, { items = items, keys = itemKey, drops = dropsBy, steps = needBy })
    elseif not ns.tests.running then pcall(ns.problems.Caught, found) end
end
local function readQuests()
    wipe(needHave); wipe(needBy)
    wipe(stepDone); wipe(killOf)
    wipe(kills); wipe(uses); wipe(items); wipe(itemKey); wipe(texts); wipe(dropsBy); wipe(banked); wipe(bankedId)
    if C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetNumQuestLogEntries then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then
                local ods, quest = questieObjectives(info.questID)
                local finished = {}
                local objectives = C_QuestLog.GetQuestObjectives(info.questID) or {}
                for j, o in ipairs(objectives) do
                    keyNow = info.questID .. ":" .. j
                    addObjective(o.text, o.type, o.finished, ods[j], quest)
                    noteObjective(info.questID, j, o.text, o.type, o.finished)
                    finished[j] = o.finished and true or false
                end
                addMarked(quest, finished)
                addNeeds(quest, objectives)
            end
        end
    elseif GetNumQuestLogEntries then
        for i = 1, GetNumQuestLogEntries() do
            local _, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(i)
            if not isHeader then
                local ods, quest = questieObjectives(questID)
                local done, objectives = {}, {}
                for j = 1, GetNumQuestLeaderBoards(i) do
                    local text, kind, finished = GetQuestLogLeaderBoard(j, i)
                    keyNow = tostring(questID) .. ":" .. j
                    addObjective(text, kind, finished, ods[j], quest)
                    noteObjective(questID, j, text, kind, finished)
                    done[j] = finished and true or false
                    objectives[j] = { text = text, finished = done[j] }
                end
                addMarked(quest, done)
                addNeeds(quest, objectives)
            end
        end
    end
end

-- Returns a list of { kind, label, icon, key (the objective it's from: "677:1", or nil) } marks for a unit. One mob can need
-- several: e.g. a kill count for one quest and a book drop for another.
local function classify(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return {} end
    local name = ns.api.Safe(UnitName(unit))
    if not name then return {} end
    local lname = name:lower()
    local marks = {}

    local of = kills[lname]
    for i, label in ipairs(of or {}) do
        marks[#marks + 1] = { kind = "kill", label = label, key = of.keys and of.keys[i] }
    end
    for _, u in ipairs(uses[lname] or {}) do
        marks[#marks + 1] = { kind = "use", label = u.label, icon = u.icon, key = u.key }
    end

    -- Items this mob drops: from Questie, or learned when you looted one.
    local seen = {}
    for _, source in ipairs({ dropsBy[lname] or {}, db().drops[lname] or {} }) do
        for item in pairs(source) do
            if items[item] and not seen[item] then
                seen[item] = true
                marks[#marks + 1] = { kind = "item", label = items[item], key = itemKey[item] }
            end
        end
    end

    -- A profession wants what it drops (Kodo Meat for Cooking): its icon, your count.
    local pm = profMobsNow()[lname]
    if pm and UnitCanAttack("player", unit) then
        marks[#marks + 1] = { kind = "prof", icon = pm.icon, key = pm.key, trim = true,
                              label = (pm.have and pm.need) and (pm.have .. "/" .. pm.need) or "" }
    end

    -- Objective text mentions this NPC, e.g. "Speak with Marshal McBride".
    if #marks == 0 and not UnitCanAttack("player", unit) then
        for _, t in ipairs(texts) do
            if t:find(lname, 1, true) then
                marks[#marks + 1] = { kind = "talk" }
                break
            end
        end
    end

    -- (The NPC your current route step is about gets Flow's (o) on top: targetOf.)

    -- It drops an item that starts a quest you can take: a yellow "!".
    if ns.questMarks.DropMark(lname) then marks[#marks + 1] = { kind = "drop" } end

    -- Modern clients can tell us directly (no count available).
    if #marks == 0 and C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
        and C_QuestLog.UnitIsRelatedToActiveQuest(unit) then
        marks[#marks + 1] = { kind = UnitCanAttack("player", unit) and "kill" or "talk" }
    end
    return marks
end

local MAX_MARKS = 3

-- Pure (26.52.102): does any of these steps still want it? keys: the steps a name is for (nil: not known); done: the
-- objectives the quest log says are done. A step that isn't an objective of your own counts as wanting it.
function ns.questMarks.Needed(keys, done)
    if not keys or #keys == 0 then return true end
    for _, k in ipairs(keys) do if not done[k] then return true end end
    return false
end
-- Is this step's objective done, by the quest log? (Before the route has caught up.)
function ns.questMarks.StepDone(key) return key ~= nil and stepDone[key] == true end
-- The objective that counts a mob, by its whole name: { quest, n, done }, or nil.
function ns.questMarks.KillOf(name) return killOf[tostring(name):lower()] end

-- Who wears Flow's (o): the NPC your current route step is about (a turn-in,
-- a quest giver, a trainer), in the route colour (purple in Auto); the
-- NPCs of your next few steps, a smaller and fainter (o) (walking into a
-- camp, everyone you need there is marked: Pyall Silentstride, the cooking
-- trainer, was step 2 and got no mark); or the party member you follow
-- (Nav/Follow.lua), in your waypoint's green.
-- Returns "route", "next", "follow" or nil.
local function targetOf(unit)
    local name = ns.api.Safe(UnitName(unit))
    if type(name) ~= "string" then return nil end
    local lname = name:lower()
    if UnitIsPlayer(unit) then
        local f = ns.follow and ns.follow:Target()
        if f and (f:match("^([^%-]+)") or f):lower() == lname then return "follow" end
        return nil
    end
    local rank = routeNames[lname]
    if not rank or UnitIsDead(unit) then return nil end
    -- (26.52.102) A mob whose steps are all done: none, whatever the route still says ("the count went away, but the
    -- target is still there"). An NPC keeps it until the route moves on.
    if not ns.questMarks.Needed(routeKeys[lname], stepDone) and UnitCanAttack("player", unit) then return nil end
    -- Units of the steps at your waypoint (mobs, and NPCs to heal or talk to:
    -- Yang's Injured Deathguards were step 2): the (o) too.
    if rank == "here" then return "route" end
    if rank ~= "next" then return "route" end
    -- Later steps: friendly NPCs only (mobs to kill keep their skull/diamond).
    if UnitCanAttack("player", unit) then return nil end
    return "next"
end

-- Flow's target marker: a ring in the colour, a dark gap, the dot (as on the
-- map and minimap), with a thin black outline so it reads on any background.
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function targetMark(m)
    if m.target then return m.target end
    local t = CreateFrame("Frame", nil, m)
    t:SetSize(24, 24)
    t.edge = t:CreateTexture(nil, "BACKGROUND")
    t.edge:SetPoint("TOPLEFT", -2, 2); t.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    t.edge:SetTexture(CIRCLE); t.edge:SetVertexColor(0, 0, 0, 0.9)
    t.ring = t:CreateTexture(nil, "BORDER")
    t.ring:SetAllPoints(); t.ring:SetTexture(CIRCLE)
    t.hole = t:CreateTexture(nil, "ARTWORK", nil, 1)
    t.hole:SetPoint("TOPLEFT", 3, -3); t.hole:SetPoint("BOTTOMRIGHT", -3, 3)
    t.hole:SetTexture(CIRCLE); t.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
    t.dot = t:CreateTexture(nil, "ARTWORK", nil, 2)
    t.dot:SetPoint("TOPLEFT", 7, -7); t.dot:SetPoint("BOTTOMRIGHT", -7, 7)
    t.dot:SetTexture(CIRCLE)
    t:Hide()
    m.target = t
    return t
end

-- Pure (26.53.153): the one thing to do with a mob that's for several: what its steps want, the first of them first (keys: the
-- route's, strongest first; done: the objectives the log says are done), else the first there is. -> a mark, or nil
function ns.questMarks.One(marks, keys, done)
    for _, key in ipairs(keys or {}) do
        for _, m in ipairs(marks) do if m.key == key and not (done and done[key]) then return m end end
    end
    return marks[1]
end
-- Above the game's own nameplate: the unit you're heading to gets the (o) with the one sign of its step beside it; every
-- other keeps all of its own. -> the marks to draw beside or without the (o)
function ns.QuestMarksLayout(marks, tgt, keys, done)
    if not tgt then return marks end
    return { ns.questMarks.One(marks, keys, done) }
end

-- Pure: the picture for a mark: its own (a profession's icon), its kind's,
-- or the raid icon of its kind; and whether it's an icon to trim the edge of.
function ns.questMarks.MarkTexture(mark)
    if mark.icon then return mark.icon, true end
    if KIND_TEXTURE[mark.kind] then return KIND_TEXTURE[mark.kind], false end
    return ICON:format(KIND_ICON[mark.kind] or 1), false
end

-- A row of up to 3 icons above the nameplate, each with its own count.
local function markerFor(plate)
    if plate.FlowQuestMark then return plate.FlowQuestMark end
    local m = CreateFrame("Frame", nil, plate)
    m:SetSize(1, 22)
    m:SetPoint("BOTTOM", plate, "TOP", 0, 4)
    m:SetFrameLevel(plate:GetFrameLevel() + 10)
    m.slots = {}
    for i = 1, MAX_MARKS do
        local s = CreateFrame("Frame", nil, m)
        s:SetSize(20, 20)
        s.icon = s:CreateTexture(nil, "OVERLAY")
        s.icon:SetAllPoints()
        s.count = s:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        s.count:SetPoint("LEFT", s, "RIGHT", 1, 0)
        s:Hide()
        m.slots[i] = s
    end
    plate.FlowQuestMark = m
    return m
end

-- What to do with somebody, and whether it's for your step: for whoever draws them in Flow's own way, a nameplate or a unit frame (26.53.253).
-- -> the one mark or nil, who wears the (o) (targetOf) or nil, then all of its marks and the keys of its steps
function ns.questMarks.For(unit)
    if not ns.db.quests.enabled then return nil, nil, {}, nil end
    local marks, tgt = classify(unit), targetOf(unit)
    local name = tgt and ns.api.Safe(UnitName(unit)) or nil
    local keys = type(name) == "string" and routeKeys[name:lower()] or nil
    return ns.questMarks.One(marks, keys, stepDone), tgt, marks, keys
end
-- Does a quest of yours count killing it? By its name; unit: anybody's.
function ns.questMarks.Kills(unit)
    local name = ns.api.Safe(UnitName(unit))
    local of = type(name) == "string" and killOf[name:lower()]
    return of and not of.done or false
end
ns.questMarks.heard = {}           -- (called when any of it may have changed: your quests, the route)
function ns.questMarks.PlateOf(unit) return C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit) or nil end
local function updateUnit(unit)
    local plate = ns.questMarks.PlateOf(unit)
    if not plate then return end
    local one, tgt, marks, keys = ns.questMarks.For(unit)
    local own = ns.plateOwn and ns.plateOwn.Of(plate) or nil
    if own then ns.plateSlim.Marks(own, one, tgt) end
    if own or (#marks == 0 and not tgt) then
        if plate.FlowQuestMark then plate.FlowQuestMark:Hide() end
        return
    end
    local m = markerFor(plate)
    marks = ns.QuestMarksLayout(marks, tgt, keys, stepDone)
    local t = targetMark(m)
    local dot = 0                -- (how much room the (o) takes, before the signs)
    if tgt then
        local c = tgt == "follow" and ns.theme.waypoint or ns.theme.route
        local soon = tgt == "next"   -- a later step: smaller, fainter
        t.ring:SetVertexColor(c[1], c[2], c[3], soon and 0.6 or 1)
        t.dot:SetVertexColor(c[1], c[2], c[3], soon and 0.6 or 1)
        t:SetSize(soon and 17 or 24, soon and 17 or 24)
        dot = (soon and 17 or 24) + (marks[1] and 4 or 0)
        t:Show()
    else
        t:Hide()
    end
    -- Lay them out left to right, centred over the nameplate.
    local widths, total = {}, dot
    for i = 1, MAX_MARKS do
        local s, mark = m.slots[i], marks[i]
        if mark then
            local tex, trim = ns.questMarks.MarkTexture(mark)
            s.icon:SetTexture(tex)
            if trim then s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else s.icon:SetTexCoord(0, 1, 0, 1) end
            s.count:SetText(mark.label or "")
            -- (Measured off the nameplate: what hangs on one may not be.)
            widths[i] = 20 + (mark.label and mark.label ~= "" and (ns.plateSquare.Wide(mark.label, 10) + 4) or 0)
            total = total + widths[i]
            s:Show()
        else
            s:Hide()
        end
    end
    local x = -total / 2
    if tgt then
        t:ClearAllPoints()
        t:SetPoint("LEFT", m, "CENTER", x, 0)
        x = x + dot
    end
    for i = 1, MAX_MARKS do
        if marks[i] then
            m.slots[i]:ClearAllPoints()
            m.slots[i]:SetPoint("LEFT", m, "CENTER", x, 0)
            x = x + widths[i]
        end
    end
    m:Show()
end

local safeUpdate
local function updateAll()
    for unit in pairs(plates) do safeUpdate(unit) end
    for _, fn in ipairs(ns.questMarks.heard) do fn() end
end

-- Learn which mobs drop which quest items.
local function onLoot()
    if not (UnitExists("target") and UnitIsDead("target")) then return end
    -- (The game may hide a name: indexing a hidden one was blocked and
    -- logged as taint from Flow, 0.35.315. Unwrapped first; nil = hidden.)
    local mob = ns.api.Safe(UnitName("target"))
    if type(mob) ~= "string" then return end
    for slot = 1, (ns.api.Safe(GetNumLootItems()) or 0) do
        local _, itemName = GetLootSlotInfo(slot)
        itemName = ns.api.Safe(itemName)
        if type(itemName) == "string" and items[itemName:lower()] then
            local key = mob:lower()
            db().drops[key] = db().drops[key] or {}
            if not db().drops[key][itemName:lower()] then
                db().drops[key][itemName:lower()] = true
                ns:Debug(string.format("learned: %s drops %s", mob, itemName))
            end
        end
    end
end

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.drops = saved.quests.drops or {}
    if saved.quests.enabled == nil then saved.quests.enabled = true end
end)

-- (A marker that fails says so in the log, once per reason: "the Greater
-- Plainstriders have no icon but they drop the items", 0.35.204.)
local failed = {}
function safeUpdate(unit)
    local ok, err = pcall(updateUnit, unit)
    if not ok and not failed[tostring(err)] then
        failed[tostring(err)] = true
        ns:Log("marks", "a nameplate marker failed: " .. tostring(err))
    end
end
function ns.questMarks.Unit(unit) if plates[unit] then safeUpdate(unit) end end      -- (one plate again: PlateOwn.lua took it, or gave it back)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) plates[unit] = true; safeUpdate(unit) end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
    plates[unit] = nil
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
    if plate and plate.FlowQuestMark then plate.FlowQuestMark:Hide() end
end)
-- Mobs that drop a quest-starting item you could use (QuestData.lua).
-- (Looked at again when the quests change, else once a minute: a world drop has hundreds of mobs, and the quest log
-- changes with every kill.)
local dropsKey, dropsAt = nil, 0
local function readDrops()
    local ok, list = pcall(ns.quests.Drops, ns.quests)
    local ids = {}
    for i, d in ipairs(ok and list or {}) do ids[i] = d.quest.id end
    local key = table.concat(ids, ",")
    if key == dropsKey and GetTime() - dropsAt < 60 then return end
    dropsKey, dropsAt = key, GetTime()
    wipe(dropStarts)
    if not ok then return end
    for mob, e in pairs(ns.dropChance.Marks(list)) do dropStarts[mob] = e end
    ns.dropChance.Note(list)
    ns.dropLines.Again()
end
ns.questMarks._readDrops = function() dropsKey = nil; readDrops() end   -- (tests)
-- Does this mob get the "!"? lname: its name in lower case.
function ns.questMarks.DropMark(lname)
    local list = dropStarts[lname]
    return list and list[1].worth and true or false
end
-- (26.52.77) Its tooltip: what the "!" means, what drops, which quest and how likely; a rare one only says it can, and
-- only with Ctrl (26.53.2). And what a profession wants of it. As blocks for the one part that says what a mob drops
-- (Quests/DropTip.lua). nextKeys: DT.NextKeys'; farm: the professions' lists under Ctrl, blocks too (DT.FarmBlocks).
function ns.questMarks.TipBlocks(name, full, nextKeys, farm)
    local out, DC, pm = {}, ns.dropChance, nil
    if db().enabled then
        for _, e in ipairs(dropStarts[name:lower()] or {}) do
            local lines = DC.TipLines(e, full)
            if lines[1] and (e.worth or not DC.Have(e.itemId)) then
                local head = e.worth and { string.format("|T%s:14:14|t %s", DC.ICON, lines[1].text), 1, 0.82, 0.25 } or { lines[1].text, 0.6, 0.6, 0.6 }
                out[#out + 1] = { head = head, lines = lines[2] and { { "  " .. lines[2].text, 0.6, 0.6, 0.6 } } or {}, rate = e.rate, quiet = not e.worth }
            end
        end
        pm = profMobsNow()[name:lower()]
        if pm and pm.have and pm.need and pm.have >= pm.need then pm = nil end   -- (enough of it)
    end
    local list = pm and { head = { string.format("|T%s:14:14|t %s", pm.icon, ns.questMarks.TipLine(pm)), 1, 0.82, 0.25 }, lines = {},
        next = nextKeys and pm.key and nextKeys[pm.key] or false }
    if list then out[#out + 1] = list end
    for _, b in ipairs(farm or {}) do
        -- (The same thing said twice: its list goes under the one line.)
        if list and pm.loot and b.head:find("Flow: " .. pm.loot .. " (", 1, true) == 1 then list.lines = b.lines else out[#out + 1] = b end
    end
    return out
end
ns.questMarks = ns.questMarks or {}
ns.questMarks._dropStarts = dropStarts   -- (tests)
-- The icons sit on nameplates. With enemy nameplates off there is nothing to
-- put them on ("still not seeing the icons, no mark on quest mobs": the
-- diagnostics said "0 nameplates in view; enemy nameplates off", 0.35.205).
-- Flow says so once a session, when a quest of yours wants mobs.
-- Pure: say it? wants: you have a kill or collect objective.
function ns.questMarks.PlatesNote(enabled, wants, cvar, told)
    return (enabled and wants and not told and tostring(cvar) == "0") and true or false
end
local toldPlates = false
local function platesNote()
    if not next(kills) and not next(items) and not next(uses) then return end
    local cvar = GetCVar and GetCVar("nameplateShowEnemies")
    if not ns.questMarks.PlatesNote(db().enabled, true, cvar, toldPlates) then return end
    toldPlates = true
    ns:Print("your enemy nameplates are off, so Flow can't mark quest mobs (what to do with them and your count sit on nameplates). Press V to turn them on, or type /flow quest plates.")
end
local function logMarks() readQuests(); pcall(readDrops); updateAll(); pcall(platesNote) end
function ns.questMarks.Again() ns.perf.Soon("quest marks: your log changed", logMarks) end
ns:On("QUEST_LOG_UPDATE", function() ns.questMarks.Again() end)
ns:On("PLAYER_LEVEL_UP", function() ns.perf.Later(5, function() pcall(readDrops); updateAll() end) end)
ns:On("PLAYER_ENTERING_WORLD", function() readQuests(); updateAll() end)
ns:On("LOOT_OPENED", onLoot)
-- (Looted some Kodo Meat: the profession mobs' counts follow.)
ns:On("BAG_UPDATE_DELAYED", function()
    for id, had in pairs(needHave) do if ns.needsFirst.Have(id) ~= had then ns.questMarks.Again() break end end
    if next(profMobs) then profAt = -10; updateAll() end
end)

-- What /flow quest prints (and the diagnostics keep): your open objectives,
-- who drops what, and each nameplate in view with the marks it got.
ns.questMarks = ns.questMarks or {}
function ns.questMarks.Lines()
    local out = {}
    local function add(l) out[#out + 1] = l end
    local n = 0
    for name, c in pairs(kills) do add("  kill: " .. name .. " " .. table.concat(c, ", ")); n = n + 1 end
    for name, list in pairs(uses) do
        local c = {}
        for _, u in ipairs(list) do c[#c + 1] = u.label or "" end
        add("  use on: " .. name .. " " .. table.concat(c, ", ")); n = n + 1
    end
    for name, c in pairs(items) do
        local from = {}
        for mob, list in pairs(dropsBy) do if list[name] then from[#from + 1] = mob end end
        add("  collect: " .. name .. " " .. c .. (#from > 0 and (" (drops from " .. table.concat(from, ", ") .. ")") or ""))
        n = n + 1
    end
    local bankItems = ns.db and ns.db.bank and ns.db.bank.items or {}
    for name, c in pairs(banked) do add(ns.questMarks.BankLine(name, c, bankedId[name] and bankItems[bankedId[name]])) end
    if n == 0 then add("  no open kill/collect objectives") end
    for mob, pm in pairs(profMobsNow()) do
        add(string.format("  for %s: %s drops %s (%s)", tostring(pm.prof), mob, tostring(pm.loot),
            (pm.have and pm.need) and (pm.have .. "/" .. pm.need) or "?"))
    end
    -- (26.52.77) What starts from a drop: is it marked, how likely, since when and why ("that wasn't there before").
    local okD, drops = pcall(ns.quests.Drops, ns.quests)
    for _, l in ipairs(okD and ns.dropChance.Lines(drops, db().dropSince) or {}) do add(l) end
    for _, l in ipairs(ns.dropLines.Lines()) do add(l) end
    -- What Flow learned from your own looting, for the items you need now.
    for mob, list in pairs(db().drops or {}) do
        for item in pairs(list) do
            if items[item] then add("  learned: " .. mob .. " drops " .. item) end
        end
    end
    -- The nameplates in view and what each got (for "this mob has no icon").
    local shown = 0
    for unit in pairs(plates) do
        local okN, name = pcall(function() return ns.api.Safe(UnitName(unit)) end)
        local okM, marks = pcall(classify, unit)
        local okT, tgt = pcall(targetOf, unit)
        local kinds = {}
        for _, m in ipairs(okM and marks or {}) do kinds[#kinds + 1] = m.kind .. (m.label and m.label ~= "" and (" " .. m.label) or "") end
        -- (0.35.832) No (o): why ("a neutral kodo got the game's quest mark but no Flow dot").
        local why = ""
        if okT and not tgt and okN and type(name) == "string" then
            local okA, attack = pcall(function() return ns.api.Safe(UnitCanAttack("player", unit)) end)
            why = ", no (o): " .. ns.questMarks.NoDotWhy(routeNames[name:lower()], okA and attack or nil,
                not ns.questMarks.Needed(routeKeys[name:lower()], stepDone))
        end
        add(string.format("  plate %s: %s -> %s%s%s%s", unit, okN and tostring(name) or "name hidden",
            #kinds > 0 and table.concat(kinds, ", ") or "no mark",
            okT and tgt and (", (o) " .. tgt) or "", why, okM and "" or (" [failed: " .. tostring(marks) .. "]")))
        shown = shown + 1
    end
    for _, l in ipairs(ns.questMarks.RouteLines()) do add(l) end
    local cvar = GetCVar and GetCVar("nameplateShowEnemies")
    add(string.format("  %d nameplate(s) in view; markers %s; enemy nameplates %s", shown, db().enabled and "on" or "off", tostring(cvar) == "1" and "on" or "off (V)"))
    return out
end

function ns.questMarks.EnemyPlatesOn() SetCVar("nameplateShowEnemies", 1) end
ns.commands.quest = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.quests.enabled = (arg == "on")
        updateAll()
        ns:Print("quest markers " .. arg)
    elseif arg == "plates" then
        -- (26.51.47) The game locks nameplate settings in a fight: in one they turn on as it ends.
        local later = ns.AfterCombat("quest:plates", function()
            ns.questMarks.EnemyPlatesOn()
            ns.friendPlates.Set("people", true)
            ns.friendPlates.Set("players", true)
        end)
        ns:Print(later and "enemy and friendly nameplates turn on after this fight" or "enemy and friendly nameplates turned on")
    else
        ns:Print("/flow quest on|off|plates")
        for _, l in ipairs(ns.questMarks.Lines()) do print(l) end
    end
end

-- Who your route's steps are about, from the route (Nav/RouteMarks.lua). names: { [lower name] = { rank, keys } }.
-- routeSets counts the calls: the route sees by it that someone else (a test) set other names.
ns.questMarks.routeSets, ns.questMarks.routeAt = 0, nil
function ns.questMarks.SetRouteNames(names)
    wipe(routeNames); wipe(routeKeys)
    for l, e in pairs(names) do routeNames[l], routeKeys[l] = e.rank, e.keys end
    ns.questMarks.routeSets = ns.questMarks.routeSets + 1
    ns.questMarks.routeAt = date and date("%H:%M:%S") or nil
    updateAll()
end
-- The same from plain lists: the arrow's step's, the next few steps', those of the steps by your waypoint.
function ns.questMarks.SetRouteTarget(names, nextNames, hereNames)
    local out = {}
    local function put(list, rank) for _, n in ipairs(list or {}) do out[n:lower()] = { rank = rank } end end
    put(nextNames, "next"); put(hereNames, "here"); put(names, "current")
    ns.questMarks.SetRouteNames(out)
end
-- The diagnostics: every name with the (o), the steps it's for, and which of those are done.
function ns.questMarks.RouteLines()
    local out, names = {}, {}
    for l in pairs(routeNames) do names[#names + 1] = l end
    table.sort(names)
    out[1] = string.format("  the (o): %d name(s), set %s, %d time(s) this session", #names, ns.questMarks.routeAt or "never", ns.questMarks.routeSets)
    for _, l in ipairs(names) do
        local keys = {}
        for i, k in ipairs(routeKeys[l] or {}) do keys[i] = k .. (stepDone[k] and " (done)" or "") end
        out[#out + 1] = string.format("    %s: %s, for %s%s", l, routeNames[l], #keys > 0 and table.concat(keys, ", ") or "?",
            ns.questMarks.Needed(routeKeys[l], stepDone) and "" or ": all done, so none on a mob you can attack")
    end
    return out
end
function ns.questMarks.RouteRank(name) return routeNames[(name or ""):lower()] end   -- (tests)
-- Redraw every marker (following someone started or stopped, colours changed).
function ns.questMarks.Refresh() updateAll() end
ns.questMarks._targetOf = targetOf   -- (tests)

-- (Their tooltip, "the tooltip normally doesn't show for these kinds of things, it only shows the quest mobs": TipBlocks above.)
ns.questMarks._routeNames = routeNames
ns.questMarks._stepDone = stepDone
ns.questMarks._killOf = killOf
