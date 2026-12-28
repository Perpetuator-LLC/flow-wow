-------------------------------------------------------------------------------
-- Flow - Quests/LearnQuest.lua
-- A quest that asks you to learn something from a trainer (26.53.17).
--
-- "Learning to Ride" was on the route at the riding trainer, as a mob to kill, while "Learn riding" beside it waited
-- for 90g the player didn't have: the quest data files such an objective as a creature to do something with, and that
-- creature is the trainer. So the arrow led to a lesson they couldn't pay, then to the hand-in.
--
-- Now that objective is a trainer's step like Flow's own: it carries what the lesson costs and waits until you can pay,
-- and the hand-in waits with it. Riding is one lesson; class spells, professions and recipes are others.
--   1. Is it one? LQ.Lesson: by the game's own kind of objective, the trainer in the quest data and the lesson's name.
--   2. What does it cost? LQ.Judge: from what Flow has read (Mounts.lua, Trainer.lua, RecipeSources.lua, SkillPlan.lua)
--      and, for a lesson one of your quests asks for, from any trainer's window (ns.db.lessons). Never made up: with no
--      price known the step says so, and it's optional, so the arrow goes there only when you're close by.
--   3. One step, not two: LQ.Apply. Where Flow has a step for the same lesson ("Learn riding"), the quest's own goes and
--      its hand-in waits for that one.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local LQ = {}
ns.learnQuest = LQ

-- What a trainer asked for a lesson, by its name in lower case: { cost, level, category, npc, at }. This character's:
-- its standing is in the price, and "used" means it knows it.
ns:OnLoad(function(saved) saved.lessons = saved.lessons or {} end)
ns:PerCharacter("lessons")

-------------------------------------------------------------------------------
-- 1. Is this objective a lesson?
-------------------------------------------------------------------------------
-- The game's number for "learn a spell" (Enum.QuestObjectiveType.LearnSpell), where it doesn't name it. Learning to Ride
-- isn't filed so: the game calls it an "object" of kind 14, a list of criteria (read 28 December). Its trainer and name tell.
LQ.LEARN_TYPE = 5
local function learnType()
    local e = type(Enum) == "table" and Enum.QuestObjectiveType
    return type(e) == "table" and tonumber(e.LearnSpell) or LQ.LEARN_TYPE
end

local function lower(s) return type(s) == "string" and s:lower() or "" end

-- Pure: an objective's words without its count, and what stands after the first colon: "Learn: Apprentice Riding" ->
-- "Learn: Apprentice Riding", "Apprentice Riding". (Chinese and Korean clients may write the wide colon.)
function LQ.Tail(text)
    if type(text) ~= "string" then return "", "" end
    local s = text:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local tail = s:match("^[^:]-:%s*(.+)$") or s:match("^.-\239\188\154%s*(.+)$")
    return s, tail or s
end

-- Pure: the lesson an objective asks for, or nil when it isn't one.
--   obj: the log's { text, type, objectiveType }; od: the quest data's objective ({ Type, ... }) or nil
--   o: { trainer = its creature is a trainer, knows(name) -> a lesson Flow knows of, said = the lesson the quest's own
--        text names (for a quest not in your log, whose objective has no words yet), learn = the game's number }
-- A trainer alone isn't enough: "Report to Shari Stilwell" and "Bring the potion to Doctor Felben" are trainers too.
function LQ.Lesson(obj, od, o)
    local kind = od and od.Type
    if kind == "item" or kind == "object" or kind == "event" or kind == "reputation" then return nil end
    local text, tail = LQ.Tail(obj.text)
    if text == "" then return o.trainer and o.said or nil end
    local named = lower(text):find("^learn:%s*%S") ~= nil
    if named then return tail end
    -- (The quest data's own "spell" kind is a spell to cast, not to learn: The Goddess Provides.)
    if kind == "spell" then return nil end
    if obj.objectiveType ~= nil and obj.objectiveType == (o.learn or LQ.LEARN_TYPE) then return tail end
    if o.trainer and (obj.type == "spell" or o.knows(tail)) then return tail end
    return nil
end

-- The riding lessons' names as this client writes them, the first one first; the English ones too.
local RIDING = { { 33388, "Apprentice Riding" }, { 33391, "Journeyman Riding" } }
local ridingNames
function LQ.RidingNames()
    if ridingNames then return ridingNames end
    local out, whole = {}, true
    for rank, r in ipairs(RIDING) do
        out[#out + 1] = { name = r[2], rank = rank }
        local ok, name = pcall(A.SpellInfo, r[1])
        name = ok and A.Safe(name) or nil
        if type(name) == "string" and name ~= "" then
            if name ~= r[2] then out[#out + 1] = { name = name, rank = rank } end
        else whole = false end
    end
    if whole then ridingNames = out end   -- (else the game hasn't sent them yet: asked again)
    return out
end
-- Pure: which riding lesson a name is (1: the first), or nil. names: LQ.RidingNames'
function LQ.RidingRank(name, names)
    local l = lower(name)
    for _, r in ipairs(names) do if l == r.name:lower() then return r.rank end end
    if ns.mounts.RidingLine({ { name = name } }) then return 1 end
    return nil
end
-- Pure: the riding lesson a quest's own words name ("Learn the Apprentice Riding skill from ..."), or nil.
function LQ.Said(words, names)
    if type(words) == "table" then words = table.concat(words, " ") end
    local l = lower(words)
    for _, r in ipairs(names) do if l:find(r.name:lower(), 1, true) then return r.name end end
    return nil
end

-- Is this creature of the quest data a trainer? flag: the data's number for one
function LQ.IsTrainer(npc, flag)
    if type(npc) ~= "table" then return false end
    for _, m in ns:Each("mount") do if m.trainer == npc.name then return true end end
    return math.floor((tonumber(npc.npcFlags) or 0) / (flag or 16)) % 2 == 1
end

-------------------------------------------------------------------------------
-- 2. What does it cost?
-------------------------------------------------------------------------------
-- What Flow has read, for LQ.Judge (tests pass their own).
function LQ.Sources()
    local db = ns.db or {}
    local _, class = UnitClass("player")
    return {
        riding = db.mount and db.mount.riding, ridingNames = LQ.RidingNames(), canRide = function() return ns.mounts:HasRiding() end,
        lessons = db.lessons or {}, class = db.trainer and db.trainer.services or {}, classSet = ns:ClassSpellSet(class),
        recipes = db.recipeSources or {},
        -- The next tier of a profession you have: its name and what a trainer asks for it.
        tier = function(prof)
            local SP = ns.skillPlan
            local rank, max = A.Skill(prof)
            local t = rank and SP.Tier(prof, rank, max, UnitLevel("player"), SP.TierSeen(prof, max))
            if not t then return nil end
            return { name = t.name .. " " .. prof, level = t.level,
                cost = t.how == "trainer" and SP.TierCost(prof, max, db.prof and db.prof.tierSeen) or nil }
        end,
    }
end

-- Pure: the line to go by among a trainer's lines of one name (a spell has a line a rank): the first you don't have.
-- -> the line, or nil; true when you have them all
local function pick(rows, name)
    local best, had = nil, false
    for _, s in ipairs(rows or {}) do
        if type(s) == "table" and lower(s.name) == name and s.category ~= "header" then
            if s.category == "used" or s.state == "known" then had = true
            elseif not best or (tonumber(s.level) or 0) < (tonumber(best.level) or 0) then best = s end
        end
    end
    return best, had and not best
end

-- Pure: a lesson by its name. s: LQ.Sources'
-- -> { name, sort = "riding" | "class" | "prof" | nil, first = the first riding lesson, prof, known = you have it,
--      cost = copper (0: free; nil: Flow has seen no price), read = a trainer's own price, level, keys = Flow's own steps for it }
function LQ.Judge(name, s)
    local l = lower(name)
    local out = { name = name, keys = {} }
    local function price(row)
        if not row then return end
        out.cost, out.read = tonumber(row.cost), row.cost ~= nil
        local level = tonumber(row.level) or 0
        out.level = level > 0 and level or nil
    end
    local rank = LQ.RidingRank(name, s.ridingNames)
    if rank then
        out.sort, out.first = "riding", rank == 1 or nil
        if rank == 1 then
            out.known = s.canRide() or nil
            out.cost, out.level, out.read = ns.mounts.Price(s.riding)
            out.keys[1] = "mount:riding"
            return out
        end
    end
    local seen = s.lessons[l]
    if seen then
        out.known = seen.category == "used" or nil
        price(seen)
    end
    if out.sort then return out end
    local row, had = pick(s.class, l)
    if row or had or s.classSet[name] then
        out.sort, out.keys[1] = "class", "train:class"
        if had then out.known = true end
        if not seen then price(row) end
        return out
    end
    for prof, list in pairs(s.recipes) do
        row, had = pick(type(list) == "table" and list.rows, l)
        if row or had then
            out.sort, out.prof, out.keys[1] = "prof", prof, "learn:" .. prof .. ":" .. tostring(row and row.name or name)
            if had then out.known = true end
            if not seen then price(row) end
            return out
        end
    end
    for prof in ns:Each("profGuide") do
        local p = prof:lower()
        if l == p or l:sub(-#p - 1) == " " .. p then
            out.sort, out.prof, out.keys[1] = "prof", prof, "train:" .. prof
            local t = s.tier(prof)
            if not seen and t and t.name:lower() == l then price(t) end
            return out
        end
    end
    return out
end

-- Pure but for `store` (ns.db.lessons): what the open trainer's window says of the lessons your quests ask for, and of
-- every riding lesson (looked at before its quest is taken). -> true when something is new
function LQ.Take(store, npc, services, asked, names, at)
    local wanted, new = {}, false
    for _, s in ipairs(services or {}) do
        local l = lower(s.name)
        if l ~= "" and (asked[l] or LQ.RidingRank(s.name, names)) then wanted[l] = true end
    end
    for l in pairs(wanted) do
        local row, had = pick(services, l)
        local was = store[l]
        local e = had and { category = "used", npc = npc, at = at }
            or row and { cost = tonumber(row.cost), level = tonumber(row.level), category = row.category, npc = npc, at = at }
        if e then
            new = new or not was or was.cost ~= e.cost or was.level ~= e.level or was.category ~= e.category
            store[l] = e
        end
    end
    return new
end

LQ.asked = {}   -- [lesson, lower case] = true: what your quests ask for, this session
function LQ.ReadTrainer()
    local services = ns.trainer.Services()
    if not services then return end
    if LQ.Take(ns.db.lessons, A.Safe(UnitName("npc")), services, LQ.asked, LQ.RidingNames(), time()) then
        ns.nav.RequestCollect("a lesson a quest asks for was read at a trainer")
    end
end
-- (The list fills in a moment after the window opens, as in Trainer.lua.)
ns:On("TRAINER_SHOW", function() C_Timer.After(0.25, function() pcall(LQ.ReadTrainer) end) end)
ns:On("TRAINER_UPDATE", function() pcall(LQ.ReadTrainer) end)

-------------------------------------------------------------------------------
-- The step (Goals.lua makes it in place of a kill)
-------------------------------------------------------------------------------
-- An objective of the quest data's `quest`: its lesson (LQ.Judge) and its trainer's entry, or nil when it's no lesson.
-- get(what, id) -> the quest data's entry
function LQ.Of(obj, od, quest, get)
    if type(obj) ~= "table" or obj.finished then return nil end
    -- (Most objectives go here: a lesson is one thing, and never "0/8".)
    local _, need = ns.quests.Counts(obj)
    if need and need > 1 then return nil end
    local npc = od and od.Type == "monster" and type(od.Id) == "number" and get("GetNPC", od.Id) or nil
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    local names = LQ.RidingNames()
    local s
    local name = LQ.Lesson(obj, od, {
        trainer = LQ.IsTrainer(npc, ns.services.FlagsFrom(type(db) == "table" and db.npcFlags or nil).trainer), learn = learnType(),
        said = type(quest) == "table" and LQ.Said(quest.Description, names) or nil,
        knows = function(n)
            s = s or LQ.Sources()
            local j = LQ.Judge(n, s)
            return j.sort ~= nil and (j.prof == nil or lower(n) ~= j.prof:lower())   -- (a profession's bare name isn't a lesson)
        end })
    if not name then return nil end
    return LQ.Judge(name, s or LQ.Sources()), npc
end
-- Is it a lesson? For what looks for a mob by the quest data itself (the look key, the marks on nameplates).
function LQ.Is(obj, od, npc)
    local ok, lesson = pcall(LQ.Of, obj, od, nil, function() return npc end)
    return ok and lesson ~= nil
end

-- Who teaches it, when the quest data names nobody.
function LQ.Teachers(lesson)
    if lesson.sort == "riding" then
        local _, race = UnitRace("player")
        local m = ns:Get("mount", race)
        return m and { m.trainer } or {}
    end
    local _, class = UnitClass("player")
    local key = lesson.sort == "class" and ("class:" .. tostring(class)) or lesson.prof
    return key and ns.places:TrainersFor(key) or {}
end

-- Pure: the step's fields for a lesson. i: { title, text = the objective's words, who = the trainer, placed, level = yours,
-- seen = the riding price read (MT.Price), have = your copper }
function LQ.Fields(lesson, i)
    local who = i.who or "the trainer"
    local out = { kind = lesson.sort == "prof" and "proftrainer" or (lesson.sort and "classtrainer") or "proftrainer",
        text = (i.title and (i.title .. ": ") or "") .. "learn " .. lesson.name, learns = lesson,
        because = "A quest in your log asks you to learn it.",
        details = { "Quest: " .. (i.title or "?"), "Objective: " .. (i.text or "?") } }
    local function add(line) out.details[#out.details + 1] = line end
    if lesson.known then
        add("You know it already: talk to " .. who .. " if the quest doesn't count it.")
        return out
    end
    if lesson.cost and lesson.cost > 0 then
        out.cost = lesson.cost
        if lesson.read then add(string.format("%s, the price a trainer showed you.", ns.Money(lesson.cost)))
        else add(string.format("About %s, by players' guides: Flow hasn't seen a riding trainer's price yet.", ns.Money(lesson.cost))) end
        if lesson.first then add(ns.mounts.GuessLine({ cost = lesson.cost }, i.seen, i.placed, i.have or 0)) end
    elseif lesson.cost then
        add("It costs nothing.")
    else
        out.optional, out.priceUnseen = true, true
        add(string.format("Flow hasn't seen what it costs. Looking at %s's window is free, and Flow reads the price there. Until then the arrow goes there only when you're close by.", who))
    end
    if lesson.level and i.level and lesson.level > i.level then
        out.blockedBy = string.format("%s teaches it at level %d", who == "the trainer" and "The trainer" or who, lesson.level)
        out.blockedShort = "at level " .. lesson.level
    end
    if i.who then add("From " .. i.who .. ".") end
    return out
end

-------------------------------------------------------------------------------
-- 3. One step, not two
-------------------------------------------------------------------------------
-- Pure but for the steps it changes. list: the route's steps, after your ticks and a custom route (one of Flow's own
-- steps they leave out isn't there to stand for the quest's). o: { have = copper, hidden = { [key] = true },
-- own(key) = you put that step first, gone(goal) = it left the list for the other } -> the list
function LQ.Fold(list, o)
    local by, any = {}, false
    for _, g in ipairs(list) do
        if g.key ~= nil then by[g.key] = g end
        any = any or g.learns ~= nil
    end
    if not any then return list end
    local to, drop = {}, {}
    for _, g in ipairs(list) do
        for _, key in ipairs(g.learns and not g.learns.known and g.learns.keys or {}) do
            local flow = by[key]
            -- The class trainer's step is for all your spells, and never one you can't pay: a dear lesson keeps its own.
            local fits = flow and not drop[flow] and not o.hidden[key] and not o.hidden[g.key]
                and (key ~= "train:class" or (g.cost or 0) <= o.have) and (g.optional or not flow.optional)
            if fits and o.own(g.key) then
                drop[flow], to[key] = true, g.key   -- (you put the quest's own first: that one stays)
            elseif fits then
                drop[g], to[g.key] = true, key
                if #(flow.points or {}) == 0 and #(g.points or {}) > 0 then
                    flow.points, flow.npcs, flow.blockedBy, flow.blockedShort = g.points, flow.npcs or g.npcs, nil, nil
                end
                if key ~= "train:class" then flow.cost = flow.cost or g.cost end
                flow.learnsFor = g.questId
                local line = string.format("Your quest \"%s\" asks for it too: its hand-in comes after.", tostring(g.title))
                flow.details = flow.details or {}
                if flow.details[#flow.details] ~= line then flow.details[#flow.details + 1] = line end   -- (a kept step has it already)
            end
        end
    end
    if not next(to) then return list end
    local out = {}
    for _, g in ipairs(list) do
        if drop[g] then o.gone(g)
        else
            for i, d in ipairs(g.deps or {}) do g.deps[i] = to[d] or d end
            out[#out + 1] = g
        end
    end
    return out
end
-- From Nav.lua's N:Collect. watch: WhyOff.lua's steps followed through the cuts (one folded isn't cut).
function LQ.Apply(list, watch)
    return LQ.Fold(list, { have = ns.mounts.Have(), hidden = ns.db.nav.hidden or {},
        own = function(key)
            for _, e in ipairs(ns.picks.List()) do if e.key == key then return true end end
            return false
        end,
        gone = function(g) if watch then watch.on[g.key] = nil end end })
end

-------------------------------------------------------------------------------
-- For the diagnostics: what the game and the quest data call each objective at a trainer, and what Flow made of it.
-------------------------------------------------------------------------------
function LQ.Lines()
    local out = {}
    for _, q in ipairs(ns.quests.Log()) do
        local raw = ns.quests:QuestieGet("GetQuest", q.id)
        for i, o in ipairs(q.objectives or {}) do
            local od = raw and raw.ObjectiveData and raw.ObjectiveData[i]
            local lesson, npc = LQ.Of(o, od, raw, function(what, id) return ns.quests:QuestieGet(what, id) end)
            if lesson then
                out[#out + 1] = string.format("  [%d:%d] \"%s\": the game's kind %s (%s), the quest data's %s%s; %s, %s%s", q.id, i, tostring(o.text),
                    tostring(o.type), tostring(o.objectiveType), tostring(od and od.Type), npc and (" (" .. tostring(npc.name) .. ")") or "",
                    lesson.sort or "a lesson Flow doesn't know",
                    lesson.cost and (ns.Money(lesson.cost) .. (lesson.read and ", read" or ", a guess")) or "no price seen", lesson.known and ", known" or "")
            end
        end
    end
    table.insert(out, 1, string.format("Flow: %d objective(s) of your quests ask you to learn something from a trainer", #out))
    return out
end
