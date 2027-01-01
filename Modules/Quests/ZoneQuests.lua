-------------------------------------------------------------------------------
-- Flow - Quests/ZoneQuests.lua
-- Flow Quest Log's Zones view: every quest Flow knows of in a zone, and why
-- each is or isn't on your route (0.35.806).
--
-- "I have 24 quests in my log and Flow has 6 steps. I'm in Thousand Needles at
-- level 32. Before I leave for Desolace, I want to know: am I done here? If
-- not, what's left? ... Hover a quest and it tells me why Flow isn't doing it:
-- too low level, a required item, you haven't chosen those quests, whatever
-- the reason is."
--
-- For the zones picked (the zone you're in, unless you pick others in the
-- Zone header), every quest the quest data has there gets a word and a reason:
--   in your log  Flow Quest Log's own word (Do now, Could drop, Later, Run)
--   Pick up      a step on your route
--   Can take     you could take it, but it isn't on your route: the reason
--                says why (not one of your zones, quest log full, grey, ...)
--   Held         a step held off the route (its reason, as the Flow Router's)
--   Too high     from a level above yours, or too hard for you yet
--   Low level    grey for you, and Low-level quests is off
--   Needs quest  another quest first (it names it), a reputation or a skill
--   Run          a dungeon's quest
--   Done         you've done it
--   Not for you, Passed, Not offered: another race or class; one you're past
--                (a breadcrumb, the other of two); an event that's over.
--                Not listed unless you tick them in the What header.
-- Each zone gets a line: "Thousand Needles: 3 left for you, 2 above your
-- level, 14 done". "Done for now" answers "am I done here?" at a glance.
--
-- Cost: the quest data is gone through once a session, a few hundred quests a
-- frame and never in a fight, only when the Zones view is first opened (which
-- zone each quest is in). After that a zone's quests (a few hundred at most)
-- are sorted in batches each time the view is refreshed. Nothing runs while
-- the view is closed. The quest data is Questie's, read in the game: nothing of
-- it is copied here.
-------------------------------------------------------------------------------

local _, ns = ...
local ZQ = {}
ns.zoneQuests = ZQ

ZQ.INDEX_PERF = "quest log: filing every quest by zone"   -- (a few ms a frame each, out of a fight: 26.53.145; they were
ZQ.ROWS_PERF = "quest log: a zone's quests"                -- 100 and 40 quests a frame, whatever those took)
ZQ.MIN_QUESTS = 3    -- a zone the Zone header lists needs this many quests
ZQ.WORDS = { pick = "Pick up", open = "Can take", held = "Held", high = "Too high", low = "Low level",
    needs = "Needs quest", done = "Done", notyou = "Not for you", past = "Passed", over = "Not offered" }
ZQ.COLORS = { pick = "ff66dd66", open = "ff99ccff", held = "ffcc9966", high = "ffff6060", low = "ff999999",
    needs = "ffbbbbbb", done = "ff777777", notyou = "ff666666", past = "ff666666", over = "ff666666" }
-- The order the What header lists them in, and the rows are sorted by.
ZQ.ORDER = { "now", "drop", "later", "run", "pick", "open", "held", "high", "low", "needs", "done", "notyou", "past", "over" }
-- Not listed unless you tick them: they'll never be yours.
ZQ.HIDDEN = { notyou = true, past = true, over = true }
-- Q:WhyNot's code -> the word.
ZQ.FROM_WHY = { high = "high", outgrown = "past", gone = "over", race = "notyou", class = "notyou", needs = "needs",
    parent = "needs", crumb = "past", crumbOn = "needs", offered = "over", exclusive = "past", eligible = "needs" }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a quest's word, its reason in a few words, and the whole reason (the tooltip). i = {
--   inLog, logWord, logWhy (Flow Quest Log's), done, why, whyText (Q:WhyNot, Q.WhyText), dungeon,
--   onRoute, held, heldLong, heldAt, lean (words: it waits, LeanLog.lua), hidden, zoneOn (false: not one of your zones), zoneName,
--   logFull, level, myLevel, ceiling, floor, newOn, lowOn, noGiver, dropItem, chainAfter (the name of the lead-in it waits for, and chainWhy: LeadIns.lua),
--   unpicked (D:Unpicked's words: a dungeon that isn't one of your runs: 26.52.44), notLooked (not among the quests Flow looks at), isGoal, fit (D.Fit's answer when a dungeon decides: 26.52.43) }
function ZQ.Word(i)
    if type(i) ~= "table" then return "open", "Flow knows nothing of it", "Flow knows nothing of it." end
    if i.inLog then
        return i.logWord or "later", i.logWhy or "in your log", "In your log: " .. tostring(i.logWhy or "Flow Quest Log's Your quests says more") .. "."
    end
    if i.done then return "done", "you've done it", "You've done it." end
    if i.why then
        local word = ZQ.FROM_WHY[i.why] or "needs"
        local text = i.whyText or i.why
        local long = "You can't take it now: " .. text .. "."
        if word == "high" then long = long .. " It comes onto your route when you reach that level, if " .. tostring(i.zoneName or "its zone") .. " is one of your zones." end
        return word, text, long
    end
    if i.lean then   -- (LeanLog.lua: finish what you have first, one dungeon at a time)
        return "held", i.lean, "You could take it, but it " .. i.lean .. ". It comes onto your route by itself then. Taking it yourself is fine."
    end
    if i.dungeon then
        if i.onRoute then return "pick", "on your route, for " .. tostring(i.dungeon), "A step on your route: Flow sends you to pick it up, for " .. tostring(i.dungeon) .. "." end
        if i.fit and not i.fit.ok then
            return "high", i.fit.words, string.format("You could take it, but %s, and you're %s: Flow plans it from level %d.", i.fit.words, tostring(i.myLevel or "?"), i.fit.from)
        end
        if i.unpicked then
            return "run", "for " .. tostring(i.dungeon) .. ", not one of your runs", "You could take it, but " .. i.unpicked
                .. ". Pick that dungeon (Flow Router, Dungeons) and its quests come onto your route."
        end
        return "run", "for a dungeon run: " .. tostring(i.dungeon), "A quest for " .. tostring(i.dungeon) .. ": Flow plans it with that dungeon's run (Flow Router, Dungeons)."
    end
    if i.onRoute then return "pick", "on your route", "A step on your route: Flow sends you to pick it up." end
    if i.held then
        local long = "Flow has it as a step, held off your route: " .. tostring(i.heldLong or i.held) .. "."
        if i.heldAt then long = long .. string.format(" It comes back at level %d (or in a group).", i.heldAt) end
        return "held", tostring(i.held), long
    end
    if i.hidden then return "held", "you skipped it", "You skipped it. To clear the skip, click it at the end of the Flow Router's list." end
    local zone = tostring(i.zoneName or "this zone")
    if i.zoneOn == false then
        return "open", zone .. " isn't one of your zones",
            "You could take it, but " .. zone .. " isn't one of your questing zones, so Flow doesn't plan its quests. Tick it in the Flow Router's Zones, or type /flow zones on " .. zone .. "."
    end
    if i.logFull then return "open", "your quest log is full", "You could take it, but your quest log is full: Flow plans no new quests until there's room." end
    if i.level and i.ceiling and i.level > i.ceiling then
        local back = i.level - (i.ceiling - (i.myLevel or i.level))
        return "high", string.format("level %d: hard for you yet", i.level),
            string.format("You could take it, but at level %d it's hard for you (you're %s): Flow plans it from level %d. How far above you: right-click the arrow, Quests.", i.level, tostring(i.myLevel or "?"), back)
    end
    if i.level and i.floor and i.level < i.floor and not i.lowOn then
        return "low", "grey for you", "Low level for you: worth little XP. Low-level quests is off in the Flow Router's Route includes."
    end
    if i.newOn == false and not i.lowOn then
        return "open", "New quests is off", "You could take it, but New quests is off in the Flow Router's Route includes."
    end
    -- (0.35.811) A quest started from an item: whether you carry it says what to do.
    if i.carry then
        return "open", "started from an item you carry", "It starts from " .. tostring(i.itemName or "an item") .. ", which you carry: use it (right-click it in your bags) to take the quest."
    end
    if i.noGiver then
        if i.dropItem then
            local from = i.dropName and (" from " .. tostring(i.dropName)) or " from a mob"
            return "open", "starts from an item that drops" .. from,
                "It starts from " .. tostring(i.itemName or "an item") .. ", which drops" .. from .. ": no quest giver to walk to. Flow names it on the mob when you're near."
        end
        return "open", "Flow doesn't know where its giver stands", "Flow doesn't know where its quest giver stands, so it can't send you."
    end
    if i.chainAfter then
        return "needs", "after " .. tostring(i.chainAfter), "It comes after " .. tostring(i.chainAfter) .. " in its quest line: Flow plans that one first"
            .. (i.chainWhy and (" (" .. i.chainWhy .. ")") or "") .. "."
    end
    if i.notLooked then
        return "open", "Flow hasn't looked at " .. zone .. " yet",
            "Flow only looks for quests to pick up in the zone you're in and the zones of your quests (done or in your log). Go there, or take a quest there, and it counts."
    end
    if i.isGoal then return "open", "a step, not in your route's order now", "Flow has it as a step, but it isn't in your route's order right now (another step first, or a crossing)." end
    return "open", "not on your route now", "You could take it, but Flow doesn't have it on your route now. Flow Router, Why, may say more."
end

-- Pure: the zone's line. c: counts by word; ticked: one of your zones.
function ZQ.Summary(name, c, ticked)
    c = c or {}
    local function n(...)
        local s = 0
        for _, w in ipairs({ ... }) do s = s + (c[w] or 0) end
        return s
    end
    local log, take = c.log or 0, n("pick", "open", "held")
    local left = log + take
    local parts = {}
    if log > 0 then parts[#parts + 1] = string.format("%d in your log", log) end
    if take > 0 then
        parts[#parts + 1] = string.format("%d to pick up%s", take, (c.pick or 0) > 0 and string.format(" (%d on your route)", c.pick) or "")
    end
    local after = {}
    if (c.high or 0) > 0 then after[#after + 1] = string.format("%d above your level", c.high) end
    if (c.needs or 0) > 0 then after[#after + 1] = string.format("%d after other quests", c.needs) end
    if (c.run or 0) > 0 then after[#after + 1] = string.format("%d for a dungeon", c.run) end
    if (c.low or 0) > 0 then after[#after + 1] = string.format("%d grey", c.low) end
    if (c.done or 0) > 0 then after[#after + 1] = string.format("%d done", c.done) end
    local line
    if left == 0 then
        line = tostring(name) .. ": done for now" .. (#after > 0 and (" (" .. table.concat(after, ", ") .. ")") or "")
    else
        line = string.format("%s: %d left for you (%s)", tostring(name), left, table.concat(parts, ", "))
            .. (#after > 0 and (", " .. table.concat(after, ", ")) or "")
    end
    if ticked == false then line = line .. ". Not one of your zones" end
    return line .. "."
end

-- Pure: counts by word for each zone. rows: { word, inLog, listZone }.
function ZQ.Counts(rows)
    local by = {}
    for _, r in ipairs(rows or {}) do
        local z = r.listZone
        if z ~= nil then
            local c = by[z] or {}
            by[z] = c
            if r.inLog then c.log = (c.log or 0) + 1 else c[r.word] = (c[r.word] or 0) + 1 end
        end
    end
    return by
end

-- Pure: the rows sorted: by ZQ.ORDER, then level, then title.
function ZQ.Sort(rows)
    local rank = {}
    for i, w in ipairs(ZQ.ORDER) do rank[w] = i end
    table.sort(rows, function(a, b)
        if (a.inLog and 1 or 0) ~= (b.inLog and 1 or 0) then return a.inLog == true end
        local ra, rb = rank[a.word] or 99, rank[b.word] or 99
        if ra ~= rb then return ra < rb end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return tostring(a.title) < tostring(b.title)
    end)
    return rows
end

-- Pure: the ids to sort for the zones picked: each once, with the picked zone it's listed under (its
-- own zone first, else its giver's). index: { [zone] = { { id, zone, giverZone } } }.
function ZQ.Pick(index, zones)
    local out, seen = {}, {}
    for zone in pairs(zones or {}) do
        for _, e in ipairs(index and index[zone] or {}) do
            local prev = seen[e.id]
            if not prev then
                local ent = { id = e.id, zone = e.zone, listZone = zone }
                seen[e.id] = ent
                out[#out + 1] = ent
            elseif e.zone == zone then
                prev.listZone = zone   -- (its own zone wins over its giver's)
            end
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-------------------------------------------------------------------------------
-- Zones: Questie's zone (an area) -> the zone map the route uses
-------------------------------------------------------------------------------
local uiOfArea = {}
function ZQ.UiOf(area)
    if not area then return nil end
    local v = uiOfArea[area]
    if v == nil then
        local Q, N = ns.quests, ns.nav
        local map
        if Q and Q.UiMapForArea then
            local ok, m = pcall(Q.UiMapForArea, Q, area)
            if ok then map = m end
        end
        local zone = map
        if map and N and N.ZoneOf then
            local ok, z = pcall(N.ZoneOf, map)
            if ok and z then zone = z end
        end
        v = zone or false
        uiOfArea[area] = v
    end
    return v or nil
end
function ZQ.NameOf(zone)
    local N = ns.nav
    return zone and N and N.ZoneNameOf and N.ZoneNameOf(zone) or "?"
end
local contOfZone = {}
function ZQ.ContOf(zone)
    if not zone then return nil end
    local v = contOfZone[zone]
    if v == nil then
        local N = ns.nav
        local ok, c = false, nil
        if N and N.ToWorld then ok, c = pcall(N.ToWorld, N, zone, 0.5, 0.5) end
        v = ok and c or false
        contOfZone[zone] = v
    end
    return v or nil
end
-- The zone you're standing in.
function ZQ.Here()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    return p and N.ZoneOf and N.ZoneOf(p.map) or nil
end

-------------------------------------------------------------------------------
-- (0.35.811) Where a quest is: where you take it and where you do it.
-- "Hypercapacitor Gizmo shows under Thousand Needles ... it came from an item I
-- was selling." A quest was listed under the zone the quest data files it under
-- and its giver's zone. The filing isn't always where you'd go, and a quest that
-- starts from an item has no giver at all. Now a quest is listed under:
--   * where you take it: its giver's zone, the zone of the object that starts
--     it, or, for an item, where that item drops;
--   * where you do it: the zone of its first objective with a place;
--   * and only when neither is known, the zone it's filed under.
-- Flow Quest Log's details say each, so a filing that's wrong shows.
-------------------------------------------------------------------------------
-- Pure: the area with the most spawns of a Questie spawn table ({ [area] = { {x, y}, ... } }).
function ZQ.MostArea(spawns)
    local best, n = nil, 0
    for area, list in pairs(type(spawns) == "table" and spawns or {}) do
        if type(list) == "table" and #list > n then best, n = area, #list end
    end
    return best
end
local function getOf(kind, id)
    if not id then return nil end
    return ns.quests:QuestieGet(kind, id)
end
-- Where an item comes from: { area, name (the mob or object it drops from) }, or nil.
local function itemFrom(itemId)
    local it = getOf("GetItem", itemId)
    if not it then return nil end
    for _, npcId in ipairs(type(it.npcDrops) == "table" and it.npcDrops or {}) do
        local npc = getOf("GetNPC", npcId)
        local area = npc and ZQ.MostArea(npc.spawns)
        if area then return { area = area, name = npc.name, item = it.name } end
    end
    for _, objId in ipairs(type(it.objectDrops) == "table" and it.objectDrops or {}) do
        local o = getOf("GetObject", objId)
        local area = o and ZQ.MostArea(o.spawns)
        if area then return { area = area, name = o.name, item = it.name } end
    end
    return { item = it.name }
end
-- q: the quest source's entry ({ starter, zoneId, raw }) -> { start = { kind, name, area, itemId, itemName,
-- dropName }, work (area), filed (area) }
function ZQ.Places(q)
    local raw = type(q.raw) == "table" and q.raw or {}
    local p = { filed = q.zoneId }
    local st = type(raw.Starts) == "table" and raw.Starts or {}
    if q.starter then
        p.start = { kind = "npc", name = q.starter.name, area = ZQ.MostArea(q.starter.spawns) or q.starter.zoneId }
    elseif type(st.GameObject) == "table" and st.GameObject[1] then
        local o = getOf("GetObject", st.GameObject[1])
        p.start = { kind = "object", name = o and o.name, area = o and ZQ.MostArea(o.spawns) }
    elseif type(st.Item) == "table" and st.Item[1] then
        local from = itemFrom(st.Item[1]) or {}
        p.start = { kind = "item", itemId = st.Item[1], itemName = from.item, dropName = from.name, area = from.area }
    end
    for _, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or {}) do
        local area
        if od.Type == "monster" or od.Type == "killcredit" then   -- (0.35.830: the creatures it's done to)
            for _, n in ipairs(ns.quests.ActedOn(od)) do
                local npc = getOf("GetNPC", n)
                area = area or (npc and ZQ.MostArea(npc.spawns))
            end
        elseif od.Type == "object" then
            local o = getOf("GetObject", od.Id)
            area = o and ZQ.MostArea(o.spawns)
        elseif od.Type == "item" then
            local from = itemFrom(od.Id)
            area = from and from.area
        end
        if area then p.work = area break end
    end
    return p
end
-- Pure: the zones a quest is listed under, its own (where you'd do it) first. uiOf(area) -> zone.
function ZQ.ZonesFor(p, uiOf)
    local out, seen = {}, {}
    local function add(area)
        local z = area and uiOf(area)
        if z and not seen[z] then seen[z] = true; out[#out + 1] = z end
    end
    add(p.work)
    add(p.start and p.start.area)
    if #out == 0 then add(p.filed) end
    return out
end

-------------------------------------------------------------------------------
-- The index: which quests are in each zone (once a session)
-------------------------------------------------------------------------------
ZQ.index, ZQ.indexing = nil, false
local waitingIndex = {}
function ZQ.BuildIndex(done)
    if ZQ.index then if done then pcall(done) end return true end
    if done then waitingIndex[#waitingIndex + 1] = done end
    if ZQ.indexing then return false end
    local Q = ns.quests
    local src = Q and Q.Source and Q:Source()
    local okI, ids = false, nil
    if src and src.allIds and src.get then okI, ids = pcall(src.allIds) end
    if not (okI and type(ids) == "table") then
        waitingIndex = {}   -- (no quest data: nothing to wait for)
        ZQ.noData = true
        return false
    end
    ZQ.noData = nil
    ZQ.indexing = true
    local by = {}
    local function add(zone, ent)
        if not zone then return end
        local list = by[zone] or {}
        by[zone] = list
        list[#list + 1] = ent
    end
    local function file(breathe)
        for _, id in ipairs(ids) do
            local okQ, q = pcall(src.get, id)
            if okQ and type(q) == "table" and type(q.level) == "number" and q.level > 0 then
                -- (0.35.811) Where you do it and where you take it (ZQ.Places), not the filing alone.
                local okP, p = pcall(ZQ.Places, q)
                local zones = okP and ZQ.ZonesFor(p, ZQ.UiOf) or {}
                if #zones == 0 and q.zoneId then zones = { ZQ.UiOf(q.zoneId) } end
                local ent = { id = id, zone = zones[1] }
                for _, z in ipairs(zones) do add(z, ent) end
            end
            breathe()
        end
    end
    ZQ.indexJob = ns.perf.Spread(ZQ.INDEX_PERF, file, function(ok, err)
        if not ok then ns:Log("error", ZQ.INDEX_PERF .. ": " .. tostring(err)) end   -- (what was filed till then is what there is)
        ZQ.index, ZQ.indexing = by, false
        local calls = waitingIndex
        waitingIndex = {}
        for _, fn in ipairs(calls) do pcall(fn) end
    end, ns.perf.OutOfFights(1))
    ZQ.indexJob.hand = true   -- (you opened the view that waits for it)
    return false
end
-- The zones the Zone header lists: { zone } with enough quests, by name.
function ZQ.Zones()
    local out = {}
    for zone, list in pairs(ZQ.index or {}) do
        if #list >= ZQ.MIN_QUESTS then out[#out + 1] = zone end
    end
    table.sort(out, function(a, b) return tostring(ZQ.NameOf(a)) < tostring(ZQ.NameOf(b)) end)
    return out
end

-------------------------------------------------------------------------------
-- Sorting a zone's quests (in batches, out of a fight)
-------------------------------------------------------------------------------
ZQ.result = nil      -- { rows, counts, zones (the set), at }
ZQ.dirty = true
local job = 0

local function keyIndex(list, out)
    for _, g in ipairs(list or {}) do
        if type(g.key) == "string" then out[g.key] = g end
    end
    return out
end

-- What's the same for every quest in the batch: your level, the route's rules, its steps.
-- facts: QR.Facts' when the caller has them ({}: none of the quests asked about is in your log).
function ZQ.Context(facts)
    local N, Q, QR = ns.nav, ns.quests, ns.questReview
    local level = UnitLevel("player")
    local c = { level = level, planned = {}, blocked = {}, hidden = {}, goals = {} }
    for _, s in ipairs(N and N.plan or {}) do if s.goal and s.goal.key then c.planned[s.goal.key] = true end end
    if N then
        keyIndex(N.blockedGoals, c.blocked)
        keyIndex(N.hiddenGoals, c.hidden)
        local okG, goals = pcall(N.Goals, N)
        keyIndex(okG and goals or {}, c.goals)
    end
    c.floor = level - ((N and N.LOW_QUEST_BELOW) or 4)
    c.ceiling = level + ((Q and Q.HardAbove) and Q.HardAbove() or 3) - 1
    if N and N.Includes then
        c.newOn, c.lowOn = N:Includes("newQuests") and true or false, N:Includes("lowQuests") and true or false
    end
    c.logFull = Q and Q.FreeSlots and Q:FreeSlots() == 0 or false
    local missed = Q and Q.Missed and Q:Missed()
    if missed then
        c.missed = {}
        for _, q in ipairs(missed) do c.missed[q.id] = true end
    end
    local okF, read = true, facts
    if not read then okF, read = pcall(QR and QR.Facts or function() return {} end) end
    c.facts = okF and read or {}
    return c
end

local function nameOf(id)
    local raw = id and ns.quests:QuestieGet("GetQuest", id)
    return raw and raw.name or nil
end

-- One quest's row. ent: { id, zone, listZone }; c: ZQ.Context().
function ZQ.Row(ent, c, src)
    local Q, N, QR = ns.quests, ns.nav, ns.questReview
    local id = ent.id
    local okQ, q = pcall(src.get, id)
    if not (okQ and type(q) == "table") then return nil end
    local raw = q.raw or {}
    local okP, places = pcall(ZQ.Places, q)
    if not okP then places = { filed = q.zoneId } end
    local zone = ent.zone or ent.listZone or ZQ.ZonesFor(places, ZQ.UiOf)[1] or ZQ.UiOf(q.zoneId)   -- (the last two: found by the search)
    local i = { id = id, level = q.level, myLevel = c.level, zoneName = ZQ.NameOf(zone),
        floor = c.floor, ceiling = c.ceiling, newOn = c.newOn, lowOn = c.lowOn, logFull = c.logFull }
    local f = c.facts[id]
    i.inLog = Q:InLog(id) or f ~= nil
    i.dungeon = ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(id) or nil
    local off = i.dungeon and ns.dungeons.Unpicked and ns.dungeons:Unpicked(id)
    i.unpicked = off and off.words or nil
    i.fit = i.dungeon and ns.dungeons.Fit and ns.dungeons.Fit(id) or nil
    local more
    if i.inLog and f and QR and QR.Verdict then
        i.logWord, i.logWhy, more = QR.Verdict(f)
    elseif Q:IsCompleted(id) then
        i.done = true
    else
        local okW, why, arg = pcall(Q.WhyNot, Q, raw)
        if okW and why then
            i.why = why
            i.whyText = Q.WhyText(why, arg, c.level, nameOf)
        end
        local key = "pickup:" .. id
        i.onRoute = c.planned[key] or nil
        local held = c.blocked[key]
        if held then
            i.held = (N.ShortBlocked and N.ShortBlocked(held, 60)) or held.blockedShort or "held"
            i.heldLong, i.heldAt = held.blockedBy, held.heldAt
            i.lean = held.leanHeld and held.blockedBy or nil
        end
        local away = ns.forNow.WaitWords(id)   -- (dropped for now: ForNow.lua)
        if away then i.held, i.heldLong, i.heldAt = away, away, nil end
        i.hidden = c.hidden[key] and true or nil
        i.isGoal = c.goals[key] and true or nil
        i.zoneOn = not (N and N.ZoneOn and zone and not N.ZoneOn(zone))
        i.noGiver = not (q.starter and q.starter.spawns) or nil
        local st = places.start
        if st and st.kind == "item" then
            i.dropItem, i.itemName, i.dropName = st.itemId, st.itemName, st.dropName
            local count = ns.api and ns.api.Count and ns.api.Count(st.itemId) or 0
            i.carry = (tonumber(count) or 0) > 0 or nil
        else
            i.dropItem = q.dropItem
        end
        local lead = not i.why and ns.leadIns and ns.leadIns.Hold(id)   -- (the one answer about a lead-in: LeadIns.lua)
        if lead then i.chainAfter, i.chainWhy = lead.name, lead.words end
        if c.missed and not c.missed[id] then i.notLooked = true end
    end
    local word, why, long = ZQ.Word(i)
    local badge, line, lineFirst
    local QL = ns.questLine
    if i.dungeon then badge = "D"
    elseif QL and QL.ChainOf then
        local okC, ids, at = pcall(QL.ChainOf, id)
        if okC and ids and #ids > 1 then
            badge = string.format("%d/%d", at, #ids)
            line = QR.LineState(ids, at, QR.IsDone, QR.InLog)
            lineFirst = nameOf(ids[1])
        end
    end
    return { id = id, title = q.name or ("quest " .. id), word = word, why = why, long = long, more = more, level = q.level,
        minLevel = q.minLevel, inLog = i.inLog or nil, zone = i.dungeon and ("d:" .. i.dungeon) or zone,
        zoneName = i.dungeon or i.zoneName, listZone = ent.listZone, badge = badge, line = line, lineFirst = lineFirst,
        complete = f and f.complete, places = places, map = zone }
end

-- Starts sorting the quests of `zones` ({ [zone] = true }); done() when the rows are in ZQ.result.
function ZQ.Start(zones, done)
    job = job + 1
    local mine = job
    if ZQ.rowsJob then ZQ.rowsJob.Stop() end   -- (the one before, if it isn't through)
    ZQ.working = true
    local function go()
        if mine ~= job then return end
        local src = ns.quests and ns.quests.Source and ns.quests:Source()
        if not src then ZQ.working = false return end
        local rows = {}
        ZQ.rowsJob = ns.perf.Spread(ZQ.ROWS_PERF, function(breathe)
            local list, c = ZQ.Pick(ZQ.index, zones), ZQ.Context()
            breathe()
            for _, ent in ipairs(list) do
                local okR, r = pcall(ZQ.Row, ent, c, src)
                if okR and r then rows[#rows + 1] = r
                elseif not okR then ns:Log("quests", "zone quests: " .. tostring(r)) end
                breathe()
            end
            ZQ.Sort(rows)
        end, function(ok, err)
            if mine ~= job then return end
            ZQ.working = false
            if not ok then ns:Log("quests", "zone quests failed: " .. tostring(err)) return end
            ZQ.result = { rows = rows, counts = ZQ.Counts(rows), zones = zones, at = GetTime() }
            ZQ.dirty = false
            if done then pcall(done) end
        end, ns.perf.OutOfFights(1))
        ZQ.rowsJob.hand = true
    end
    ZQ.BuildIndex(go)
    if not (ZQ.index or ZQ.indexing) then ZQ.working = false end   -- (no quest data)
end

-- A quest taken, handed in or dropped, or a level: the rows are sorted again when the view next looks.
local function stale() ZQ.dirty = true end
ns:On("QUEST_ACCEPTED", stale)
ns:On("QUEST_TURNED_IN", stale)
ns:On("QUEST_REMOVED", stale)
ns:On("PLAYER_LEVEL_UP", stale)
