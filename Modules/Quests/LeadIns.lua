-------------------------------------------------------------------------------
-- Flow - Quests/LeadIns.lua
-- When a quest waits for the one that leads to it, and when it doesn't (26.52.87).
--
-- "Why is Sigil of Strom not being suggested for pickup?" Zengu in Hammerfall offered it, and Flow said "it comes
-- after Trollbane, which you can do first". Trollbane is given at Grom'gol, on the other side of the sea, and only
-- sends you to Zengu. The rule held every quest whose earlier part (the quest data's "next quest in the chain") you
-- could take, wherever that part was, so a zone could never be finished before leaving it.
--
-- Two things look alike in the quest data and aren't:
--   * a quest the next one asks for (preQuestSingle, preQuestGroup): Q:WhyNot's "needs". Not decided here;
--   * a lead-in: it only names the next quest. The next one can be taken without it.
-- A lead-in holds its next quest only while doing it first costs little (L.Judge): both ends of it stand beside the
-- next quest's giver ("A Humble Task" part 1 and 2), it's little out of your way by Flow's own travel costs, the
-- route picks it up before it gets there, or it's in your log and handed in there. Else both are steps in their own
-- right, and the next one's step says what you'd miss ("Trollbane ... leads here").
--
-- When an NPC really offers a quest whose earlier part you haven't done, the game has answered: that part isn't
-- needed (L.Offered). The hold ends at once, so auto accept takes it like any step, and it's kept for every
-- character (ns.db.facts.notNeeded, quest numbers only; shared by /flow places share, Facts.lua).
--
-- One answer, L.Hold(id): the route (Q:Missed), "offered, not a step" (OffRoute.lua), Flow Quest Log's Zones view
-- (ZoneQuests.lua), "where next" (WhereNext.lua) and the ticked zones' counts (ZonesLeft.lua) all ask it.
-------------------------------------------------------------------------------

local _, ns = ...
local L = {}
ns.leadIns = L

L.BESIDE = 400      -- yards: a giver this near is beside ("A Humble Task": 340 between its two ends)
L.DETOUR = 500      -- yards of running a lead-in may add to the way to the next quest and still go first
L.KEEP = 3          -- seconds an answer stands
L.FIRST_PLAN = 20   -- seconds the route may take to make its first plan before it's judged without
L.CONFIRM = 1.2     -- seconds after an offer until it's written down
L.QUIET = 5         -- and not this soon after a hand-in: the quest before may be the one just handed in

-------------------------------------------------------------------------------
-- Pure: the rule
-------------------------------------------------------------------------------
-- f = { waived (an NPC offered you the next quest without it), met (the next quest asks for one of several, and you did
--       another), loop (each leads to the other), inLog, crumb (the game keeps the next quest back while you have the
--       lead-in), step (the lead-in would be a step of yours), notStep (why not), startYards, endYards (from the
--       lead-in's giver, and from where it's handed in, to the next quest's giver; nil: not known), placed (both
--       givers' places are known), freed (let go before: it stays so), planned (the route has a plan), here (where you
--       are is known), leadAt,
--       thereAt (where the plan picks the lead-in up, and where it first comes to the next quest's giver), extra
--       (yards of running doing it first adds; nil: no way there known) }
-- -> does it hold the next quest, and a code for why
function L.Judge(f)
    if f.waived then return false, "offered" end
    if f.met then return false, "met" end
    if f.loop then return false, "loop" end
    local ends = f.endYards and f.endYards <= L.BESIDE
    if f.inLog then
        if f.crumb or ends then return true, "log" end
        return false, "logElsewhere"
    end
    if not f.step then return false, "notStep" end
    if f.startYards and f.startYards <= L.BESIDE and (ends or f.endYards == nil) then return true, "beside" end
    if f.freed then return false, "freed" end
    if not f.placed then return false, "place" end
    if not (f.planned and f.here) then return true, "looking" end
    if ends and f.leadAt and f.thereAt and f.leadAt < f.thereAt then return true, "onWay" end
    if f.extra and f.extra <= L.DETOUR then return true, "near" end
    return false, "far"
end

L.WORDS = {
    offered = "its giver offers it without it", met = "you've done another quest that opens it", loop = "each leads to the other",
    log = "it's in your log and leads here", logElsewhere = "it's in your log, and handed in somewhere else",
    notStep = "it isn't a step of yours", beside = "it's given and handed in beside it", freed = "let go before: it stays a step",
    place = "Flow doesn't know where one of them is given", looking = "the route isn't worked out yet",
    onWay = "the route picks it up on the way there", near = "little out of your way", far = "too far out of your way to go first",
}

-- Pure: do the lead-ins go round (this one waits, further back, for the quest it leads to)? prevOf: { [quest] =
-- { [quest before] = true } }.
function L.Loops(prevOf, id, before)
    local seen, list, i = { [before] = true }, { before }, 1
    while list[i] and i <= 30 do
        for b in pairs(prevOf[list[i]] or {}) do
            if b == id then return true end
            if not seen[b] then seen[b] = true; list[#list + 1] = b end
        end
        i = i + 1
    end
    return false
end

-- Pure: is `before` one of several quests either of which opens the next one, with another of them done?
function L.Met(raw, before, done)
    local mine, other = false, false
    for _, pre in ipairs(type(raw) == "table" and type(raw.preQuestSingle) == "table" and raw.preQuestSingle or {}) do
        if pre == before then mine = true elseif done(pre) then other = true end
    end
    return mine and other
end

-- Pure: the parts before a quest that aren't done, which an NPC that offers it shows aren't needed. raw: the quest as
-- the quest data has it; before: { [id] = true } those that lead to it. -> { ids }, in order
function L.Undone(raw, before, done)
    local out, seen = {}, {}
    local function add(id)
        if type(id) == "number" and id > 0 and not seen[id] and not done(id) then seen[id] = true; out[#out + 1] = id end
    end
    raw = type(raw) == "table" and raw or {}
    for _, id in ipairs(type(raw.preQuestGroup) == "table" and raw.preQuestGroup or {}) do add(id) end
    local any = false
    local single = type(raw.preQuestSingle) == "table" and raw.preQuestSingle or {}
    for _, id in ipairs(single) do any = any or done(id) end
    if not any then for _, id in ipairs(single) do add(id) end end
    for _, id in ipairs(type(raw.breadcrumbs) == "table" and raw.breadcrumbs or {}) do add(id) end
    for id in pairs(before or {}) do if not L.Met(raw, id, done) then add(id) end end
    table.sort(out)
    return out
end

-- Pure: what the next quest's step says of a lead-in you haven't done. o = { name, giver, zone, xp (nil: not known for sure) }
function L.MissWords(o)
    local from = o.giver and (", from " .. tostring(o.giver) .. (o.zone and (" in " .. tostring(o.zone)) or "") .. ",") or ""
    if o.xp then return string.format("%s%s leads here: %d XP if you do it first. Take this one first and it's gone.", tostring(o.name), from, o.xp) end
    return string.format("%s%s leads here. Take this one first and it's gone.", tostring(o.name), from)
end

-------------------------------------------------------------------------------
-- What NPCs offered: a part before it isn't needed
-------------------------------------------------------------------------------
-- What this character needn't wait for any more: { [quest] = { [before] = "offered" | "far" } }, until the quest is taken.
-- (Per character: that an NPC offers part 2 without part 1 doesn't make part 1, beside it, worth less to the next one.)
function L.freedWhy(quest, before)
    local t = ns.db and ns.db.quests and ns.db.quests.leadFreed
    return t and t[quest] and t[quest][before] or nil
end
function L.Free(quest, before, why)
    local t = ns.db.quests.leadFreed
    if not t or (t[quest] and (t[quest][before] == why or t[quest][before] == "offered")) then return false end
    t[quest] = t[quest] or {}
    t[quest][before] = why
    return true
end
function L.Note(store, quest, before)
    store[quest] = store[quest] or {}
    if store[quest][before] then return false end
    store[quest][before] = true
    return true
end
-- Is `before` known not to be needed for quest, though the quest data says so (Q:WhyNot)? What this character was
-- offered, what your others saw, what came with Flow.
function L.NotNeeded(quest, before)
    if not quest then return false end
    if L.freedWhy(quest, before) == "offered" then return true end
    local own = ns.db and ns.db.facts and ns.db.facts.notNeeded
    if own and own[quest] and own[quest][before] then return true end
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared().notNeeded
    return sh and sh[quest] and sh[quest][before] and true or false
end
-- Does anything say so of this quest? (Then Questie's own "can't do it yet" doesn't count.)
function L.AnyWaived(quest)
    local own = ns.db and ns.db.facts and ns.db.facts.notNeeded
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared().notNeeded
    for _, why in pairs((ns.db.quests.leadFreed or {})[quest] or {}) do if why == "offered" then return true end end
    return ((own and own[quest]) or (sh and sh[quest])) and true or false
end

-------------------------------------------------------------------------------
-- The game's facts
-------------------------------------------------------------------------------
local cache = {}
local places = {}   -- { [quest] = { starts = spots, ends = spots } } (nothing in them changes while you play)
local costs, costsAt
function L.Forget(all) cache = {} if all == true then places, costs = {}, nil end end
function L.Drop(id) cache[id] = nil end   -- (one quest's: LookAhead.lua asks as if another were done)

local function rawOf(id) return ns.quests:QuestieGet("GetQuest", id) end
local function nameOf(id) local raw = rawOf(id) return raw and raw.name or ("quest " .. tostring(id)) end
local function isDone(id) return ns.quests:IsCompleted(id) and true or false end

-- Where a spawn table's places are, as spots of the world (a few of them).
local function spotsOf(spawns)
    local out = {}
    for i, pt in ipairs(type(spawns) == "table" and ns.quests.SpawnPoints and ns.quests.SpawnPoints(spawns) or {}) do
        if i > 8 then break end
        out[#out + 1] = ns.flowPlan.SpotOf(pt)
    end
    return out
end
local function yards(a, b)
    if not (a and b and a.cont == b.cont) then return nil end
    return ns.api.Dist(a.wx, a.wy, b.wx, b.wy)
end
-- The one of `spots` nearest to `to` (the first, with none on its continent).
local function nearest(spots, to)
    local best, bestD
    for _, s in ipairs(spots) do
        local d = yards(s, to)
        if d and (not bestD or d < bestD) then best, bestD = s, d end
    end
    return best or spots[1]
end
local function placesOf(id)
    local p = places[id]
    if p then return p end
    local Q = ns.quests
    local src = Q:Source()
    local ok, q = pcall(function() return src and src.get(id) end)
    if not (ok and type(q) == "table") then return { starts = {}, ends = {} } end
    p = { starts = spotsOf(q.starter and q.starter.spawns), ends = {}, q = q }
    local fin = Q.FinisherOf(q.raw)
    for _, kind in ipairs({ { fin.NPC, "GetNPC" }, { fin.GameObject, "GetObject" } }) do
        for _, who in ipairs(kind[1] or {}) do
            local e = Q:QuestieGet(kind[2], who)
            for _, s in ipairs(spotsOf(e and e.spawns)) do p.ends[#p.ends + 1] = s end
        end
    end
    if #p.starts > 0 and #p.ends > 0 then places[id] = p end   -- (just after a login the maps may not answer yet: asked again)
    return p
end

-- Would the lead-in be a step of yours? -> true, or false and why not. By the same ticks and limits as the route's
-- pickups (Goals.lua); not by the steps themselves: they're made from this answer.
function L.IsStep(id)
    local Q, N = ns.quests, ns.nav
    local q = Q:MissedRaw(id)
    if not q then return false, "Flow has it nowhere among the quests to pick up" end
    if Q:WhyNot(q.raw or {}) then return false, "you can't take it now" end
    if not (q.starter and q.starter.spawns) then return false, "no giver to walk to" end
    if (ns.db.nav.hidden or {})["pickup:" .. id] then return false, "you skipped it" end
    if ns.routeMode and ns.routeMode.Ask("refuses", id) then return false, "your plan leaves it out" end
    if ns.repeatables and ns.repeatables.Is(q.raw) then return false, "a repeatable hand-in" end
    if ns.dungeons and ns.dungeons.Unpicked and ns.dungeons:Unpicked(id) then return false, "for a dungeon that isn't one of your runs" end
    local level = UnitLevel("player")
    if not Q.LevelFits(id, q.level, level) then return false, "above your level" end
    if (q.level or 0) < level - N.LOW_QUEST_BELOW and not N:Includes("lowQuests") then return false, "low level for you" end
    local zone = ns.zoneQuests and ns.zoneQuests.UiOf(q.starter.zoneId)
    if zone and not N.ZoneOn(zone) then return false, tostring(N.ZoneNameOf(zone)) .. " isn't one of your zones" end
    return true
end

-- Where the plan first comes beside one of `spots`, and where it picks quest `id` up: their places in it, or nil.
local function planPlaces(id, spots)
    local leadAt, thereAt
    for i, s in ipairs(ns.nav.plan or {}) do
        if s.goal and s.goal.key == "pickup:" .. id then leadAt = leadAt or i end
        local at = not thereAt and s.point and ns.flowPlan.SpotOf(s.point)
        for _, spot in ipairs(at and spots or {}) do
            local d = yards(at, spot)
            if d and d <= L.BESIDE then thereAt = i break end
        end
    end
    return leadAt, thereAt
end

-- Flow's travel costs, the same ones for a while: making them reads every flight and crossing.
local function costNow()
    if not costs or GetTime() - costsAt > 10 then costs, costsAt = ns.flowPlan.KeptCost(), GetTime() end
    return costs
end

local askedAt
-- L.Judge's facts for quest `id` and the quest `before` that leads to it.
function L.Facts(id, before)
    local Q, N, FP = ns.quests, ns.nav, ns.flowPlan
    local raw, lead = rawOf(id) or {}, rawOf(before) or {}
    local f = { waived = L.freedWhy(id, before) == "offered", met = L.Met(raw, before, isDone), loop = L.Loops(Q.prevOf or {}, id, before),
        inLog = Q:InLog(before), crumb = tonumber(lead.breadcrumbForQuestId) == id }
    if f.waived or f.met or f.loop then return f end
    for _, b in ipairs(type(raw.breadcrumbs) == "table" and raw.breadcrumbs or {}) do f.crumb = f.crumb or b == before end
    if not f.inLog then
        f.step, f.notStep = L.IsStep(before)
        if not f.step then return f end
    end
    local me = FP.Me()
    local mine, its = placesOf(id), placesOf(before)
    local there = nearest(mine.starts, me)
    local start = nearest(its.starts, me)
    local stop = nearest(its.ends, there)
    f.startYards, f.endYards = yards(start, there), yards(stop, there)
    f.placed = there ~= nil and start ~= nil
    f.freed = L.freedWhy(id, before) ~= nil
    askedAt = askedAt or GetTime()
    f.planned = (N.planReadAt or 0) > 0 or GetTime() - askedAt > L.FIRST_PLAN   -- (0: made before the first look at the quests was over)
    f.here = me ~= nil
    if f.inLog or f.freed or not (f.placed and f.planned and me) then return f end
    if f.startYards and f.startYards <= L.BESIDE and (f.endYards or 0) <= L.BESIDE then return f end   -- (beside: settled)
    f.leadAt, f.thereAt = planPlaces(before, mine.starts)
    local cost = costNow()
    local last = stop or start
    local a, b = cost(me, start), stop and cost(start, stop) or 0
    local c, direct = cost(last, there), cost(me, there)
    if a and b and c and direct then f.extra = math.max(0, a + b + c - direct) end
    return f
end

local function askOne(id, before)
    local ok, f = pcall(L.Facts, id, before)
    if not ok then
        ns:Log("quests", "lead-ins: " .. tostring(f))
        if ns.problems then ns.problems.Note("route", "lead-ins", tostring(f)) end
        return { by = before, holds = false, code = "error", words = tostring(f), f = {} }
    end
    local holds, code = L.Judge(f)
    return { by = before, holds = holds, code = code, f = f,
        words = code == "notStep" and f.notStep or L.WORDS[code] or code }
end

-- Every quest that leads to `id` and isn't done, judged: { { by, holds, code, words, f } } ({}: none).
function L.Look(id)
    local at = GetTime()
    local c = cache[id]
    if c and at - c.at < L.KEEP then return c.list end
    local list = {}
    local before = ns.quests.prevOf and ns.quests.prevOf[id]
    for b in pairs(before or {}) do
        if b ~= id and not isDone(b) then list[#list + 1] = askOne(id, b) end
    end
    table.sort(list, function(a, b) return a.by < b.by end)
    cache[id] = { at = at, list = list }
    for _, e in ipairs(list) do
        -- (Let go once, it stays a step: the way there changes as you walk, and a step that comes and goes is worse
        -- than one early.)
        if e.code == "far" and L.Free(id, e.by, "far") then
            ns:Log("quests", string.format("lead-in: %s doesn't wait for %s (%s%s)", nameOf(id), nameOf(e.by), e.words,
                e.f.extra and string.format(": %d yd more", e.f.extra) or ""))
        end
    end
    return list
end

-- The one answer: the quest that leads to `id` and goes first, or nil. -> { by, name, code, words, f }
function L.Hold(id)
    if not (ns.quests and ns.quests.prevOf and ns.quests.prevOf[id] and ns.flowPlan and ns.nav) then return nil end
    for _, e in ipairs(L.Look(id)) do
        if e.holds then e.name = nameOf(e.by) return e end
    end
    return nil
end

-- The step's lines about the lead-ins that go once you take this quest: { words }.
function L.StepLines(id)
    local out = {}
    local Q = ns.quests
    if not (Q.prevOf and Q.prevOf[id]) then return out end
    for _, e in ipairs(L.Look(id)) do
        local raw = rawOf(e.by)
        if raw and not Q:InLog(e.by) and not Q:WhyNot(raw) then
            local p = placesOf(e.by)
            local q = p.q or {}
            local zone = q.starter and q.starter.zoneId and Q.ZoneName and Q:ZoneName(q.starter.zoneId) or nil
            local xp, exact
            if ns.xpValue and ns.xpValue.Worth then xp, exact = ns.xpValue.Worth(e.by, q.level, UnitLevel("player")) end
            out[#out + 1] = L.MissWords({ name = raw.name, giver = q.starter and q.starter.name, zone = zone, xp = exact and xp or nil })
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- At an NPC
-------------------------------------------------------------------------------
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.leadFreed = saved.quests.leadFreed or {}
    saved.facts = saved.facts or {}
    saved.facts.notNeeded = saved.facts.notNeeded or {}
end)
ns:PerCharacter("quests.leadFreed")

local turnedAt = -100
-- Writes down what an offer showed, once the hand-ins before it have been counted.
function L.Confirm(id)
    if GetTime() - turnedAt < L.QUIET then return 0 end
    local raw, n = rawOf(id), 0
    if not raw or isDone(id) then return 0 end
    for _, b in ipairs(L.Undone(raw, ns.quests.prevOf and ns.quests.prevOf[id], isDone)) do
        -- (You did the other of two: the game may count either, so that says nothing for the next character.)
        local other = false
        for _, ex in ipairs((rawOf(b) or {}).exclusiveTo or {}) do other = other or isDone(ex) end
        if not other and L.Note(ns.db.facts.notNeeded, id, b) then
            n = n + 1
            ns:Log("facts", string.format("%s (%d) is offered without %s (%d): that one isn't needed first", tostring(raw.name), id, nameOf(b), b))
        end
    end
    return n
end
-- An NPC (or an object) offers quest `id` now, by its number: whatever part before it you haven't done isn't needed.
-- Called for every offer before it's decided (AutoTurnIn.lua AT.Facts) and at every quest window. -> was it held back?
function L.Offered(id)
    local Q = ns.quests
    if not (type(id) == "number" and id > 0 and Q and ns.db and ns.db.facts) or isDone(id) or Q:InLog(id) then return false end
    local raw = rawOf(id)
    if not raw then return false end
    local new = false
    local changed = ns.autoTurnIn and ns.autoTurnIn.changedAt
    local justNow = changed and GetTime() - changed < 2
    for _, b in ipairs(L.Undone(raw, Q.prevOf and Q.prevOf[id], isDone)) do
        -- (The quest being handed in this moment opens the next one: the game says it is done a little later.)
        if not (justNow and Q:InLog(b)) and L.Free(id, b, "offered") then new = true end
    end
    if not new then return false end
    L.Forget()
    Q:AddMissed(id)   -- (a quest left out for it is among those to pick up now, not after the next look through them all)
    ns:Log("quests", string.format("lead-in: %s is offered to you, so it waits for nothing", tostring(raw.name)))
    -- The route is behind the game: auto accept waits for it, then takes the quest if it's a step.
    if ns.autoTurnIn then ns.autoTurnIn.NoteChange() end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a quest offered before its lead-in") end
    ns.perf.Later(L.CONFIRM, function() pcall(L.Confirm, id) end)
    return true
end
-- Is it an NPC or an object that has the window up (not an item of yours, not another player)?
function L.FromWorld(guid) return type(guid) == "string" and (guid:find("^Creature%-") or guid:find("^GameObject%-") or guid:find("^Vehicle%-")) ~= nil end
function L.OfferedHere(id)
    if not L.FromWorld(ns.api.Safe(UnitGUID("npc"))) then return false end
    return L.Offered(id)
end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_DETAIL" }) do
    ns:On(ev, function()
        for _, o in ipairs(ns.newQuests and ns.newQuests.OnOffer(ev) or {}) do pcall(L.OfferedHere, o.id) end
    end)
end
ns:On("QUEST_TURNED_IN", function() turnedAt = GetTime(); L.Forget() end)
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do ns:On(ev, L.Forget) end
-- What's done needs no note any more.
ns:On("PLAYER_LOGIN", function()
    ns.perf.After(5, function()
        for id in pairs(ns.db.quests.leadFreed) do if isDone(id) then ns.db.quests.leadFreed[id] = nil end end
    end)
end)

-------------------------------------------------------------------------------
-- The diagnostics ("--- lead-ins")
-------------------------------------------------------------------------------
-- Pure: one lead-in's line. e = { id, name, by, byName, holds, words, giver, zone, map, x, y, f }
function L.Line(e)
    local f = e.f or {}
    local d = {}
    if f.startYards then d[#d + 1] = string.format("%d yd from it", f.startYards) elseif f.placed then d[#d + 1] = "on another continent" end
    if f.endYards then d[#d + 1] = string.format("handed in %d yd from it", f.endYards) end
    if f.extra then d[#d + 1] = string.format("%d yd more to do it first", f.extra) end
    if f.leadAt then d[#d + 1] = "step " .. f.leadAt .. " of the route" .. (f.thereAt and (", there at step " .. f.thereAt) or "") end
    return string.format("%s %s [%s] %s %s [%s]: %s; given by %s%s%s", e.holds and "held:" or "free:", tostring(e.name), tostring(e.id),
        e.holds and "waits for" or "doesn't wait for", tostring(e.byName), tostring(e.by), tostring(e.words), tostring(e.giver or "?"),
        e.zone and (" in " .. tostring(e.zone) .. (e.x and string.format(" at %.1f, %.1f", e.x * 100, e.y * 100) or "")) or "",
        #d > 0 and (" (" .. table.concat(d, ", ") .. ")") or "")
end
-- Every quest you could take that another leads to: { { id, name, by, byName, holds, ... } }, the held ones first.
function L.All()
    local out, Q = {}, ns.quests
    for _, q in ipairs(Q:MissedAll()) do
        if Q.prevOf and Q.prevOf[q.id] and not Q:InLog(q.id) and not isDone(q.id) then
            for _, e in ipairs(L.Look(q.id)) do
                local p = placesOf(e.by)
                local st = p.q and p.q.starter
                local pt = st and Q.SpawnPoints(st.spawns)[1]
                out[#out + 1] = { id = q.id, name = q.name, by = e.by, byName = nameOf(e.by), holds = e.holds, words = e.words, f = e.f,
                    giver = st and st.name, zone = st and st.zoneId and Q:ZoneName(st.zoneId), x = pt and pt.x, y = pt and pt.y }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.holds ~= b.holds then return a.holds end
        if a.id ~= b.id then return a.id < b.id end
        return a.by < b.by
    end)
    return out
end
function L.Lines()
    local ok, all = pcall(L.All)
    if not ok then return { "Flow: lead-ins: " .. tostring(all) } end
    local held = 0
    for _, e in ipairs(all) do if e.holds then held = held + 1 end end
    local own = 0
    for _ in pairs(ns.db.facts and ns.db.facts.notNeeded or {}) do own = own + 1 end
    local out = { string.format("Flow: quests another one leads to: %d wait for it, %d don't; NPCs offered %d quest(s) without the part before",
        held, #all - held, own) }
    for i, e in ipairs(all) do
        if i > 40 then out[#out + 1] = string.format("  and %d more", #all - 40) break end
        out[#out + 1] = "  " .. L.Line(e)
    end
    return out
end
