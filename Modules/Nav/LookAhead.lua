-------------------------------------------------------------------------------
-- Flow - Nav/LookAhead.lua
-- The quest a hand-in opens, seen before you hand it in (26.52.114).
--
-- "I was just down killing the raptors in Arathi. And now I just went and turned in some quests, and then I got this
-- one to kill Boulderfist. This is the kind of thing where I would expect the route optimizer to figure out that
-- there's going to be 2 quests in that area ... now I have to head back down there and kill Boulderfist, even though
-- we were just down here."
--
-- The planner orders the steps there are. A hand-in was one spot to visit; that it opens a quest done where another
-- step of yours is, nothing knew. So:
--
--   1. What a hand-in opens (LA.Open): the next in its line and every quest that asks for it first (Purpose.lua),
--      judged as if it were handed in, by the same rules as any quest: Q:WhyNot, the pickups' ticks and limits
--      (Goals.lua PickupRules), its steps as Flow would make them (QuestGoals), your zones, what you skipped, rivals.
--      One that would be on your route is "counted". One part ahead, no more. Worked out off the plan, a hand-in at
--      a time, and kept until your log, level or choices change (LA.Stamp).
--   2. Is a step of yours in the same place (LA.Shares)? Then two trips are set against each other (LA.Trips): that
--      step now, the hand-in, and back for the new quest; or the hand-in first, then both. Flow's own costs.
--   3. When the second is shorter, or longer by no more than LA.MORE yards and LA.FRAC of the trip, the step WAITS
--      for the hand-in: an order between two steps of yours (goal.deps, for the length of one plan), and the route is
--      planned again with it. Coming back to a place you've just left is what the player minds, not a few yards.
--
-- The expected quest itself is never a step: it's in LA.books and in the two trips here, and in nothing the planner,
-- the arrow, the map, the counts or the export read. If the guess was wrong, only an order is lost.
--
-- What keeps it steady: a wait stays until the hand-in is done, the quest no longer counts, you start on the step, or
-- its trip has grown clearly longer (twice the margin, LA.SETTLE plans running). A step you're heading for waits only
-- when that's clearly shorter (P.KeepFirst's margin) and has settled. One you picked, or stand in, never does.
-------------------------------------------------------------------------------

local _, ns = ...
local LA = {}
ns.lookAhead = LA
local P = ns.planner

LA.MORE = 250        -- yards more a trip may be, for one visit instead of two...
LA.FRAC = 0.10       -- ...and this share of the trip, whichever is less
LA.SAME = 200        -- a spot of one quest this near a spot of the other: the same place
LA.HALF = 0.5        -- and this share of either's spots like that
LA.STAND = 150       -- yards from a spot of the step: you're there, do it now
LA.REACH = 2000      -- yards from the step to the hand-in: further off nothing waits for it
LA.SETTLE = 3        -- plans running before a wait is let go, or put on a step you're heading for
LA.MOST = 4          -- expected quests weighed in one plan
LA.PER = 4           -- quests looked at behind one hand-in
LA.SPOTS = 20        -- spots of a step looked at
LA.WINDOW = 12       -- places after the hand-in a step may be put at
LA.GONE = 60         -- seconds a wait outlives its hand-in (the new quest's pickup, given elsewhere, takes its place)
LA.ELSEWHERE = 60    -- a giver this far from the hand-in is a stop of their own

local max, min, floor, huge = math.max, math.min, math.floor, math.huge
local NONE = {}

function LA.On() return not (ns.db and ns.db.nav and ns.db.nav.lookAhead == false) end
ns:PerCharacter("nav.lookWaits")
-- The steps that wait: { [step's key] = { h (the hand-in's key), q (the quest it opens), have (its count then), at } }
function LA.Waits()
    local nav = ns.db.nav
    nav.lookWaits = nav.lookWaits or {}
    return nav.lookWaits
end

-------------------------------------------------------------------------------
-- 1. What a hand-in opens
-------------------------------------------------------------------------------
LA.books = {}        -- { [quest handed in] = { LA.Open's records } }

local function worldSpots(points, out)
    out = out or {}
    for _, pt in ipairs(points or NONE) do
        if #out >= LA.SPOTS then break end
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx and pt.map then cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y) end
        if wx then out[#out + 1] = { cont = cont, wx = wx, wy = wy, map = pt.map, x = pt.x, y = pt.y } end
    end
    return out
end

-- What it's about, for a line: its mob, or its own words.
function LA.What(g)
    local mob = (g.kind == "kill" or g.kind == "collect") and g.npcs and g.npcs[1]
    return tostring(mob or g.text or g.title or g.key)
end

-- Is this step of an expected quest one the route would leave out? -> why, or nil
local function stepOff(g)
    if g.blockedBy then return tostring(g.blockedBy) end
    if g.cost and g.cost > ns.mounts.Have() then return "it needs " .. ns.Money(g.cost) end   -- (26.53.17: a lesson to pay for)
    if (ns.db.nav.hidden or NONE)[g.key] then return "you skipped it" end
    local zone = ns.nav.GoalZone(g)
    if zone and not ns.nav.ZoneOn(zone) then return tostring(ns.nav.ZoneNameOf(zone)) .. " isn't one of your zones" end
    return nil
end

-- One quest, judged as if `from` (its hand-in's step), quest `before`, were handed in. nil: not one to look at (done, or in your log).
-- -> { id, name, counted, why (not, when it isn't), giver = { spots }, ends = { spots }, steps = { { key, what, spots } } }
function LA.Judge(id, from, before)
    local Q, N = ns.quests, ns.nav
    if Q:IsCompleted(id) or Q:InLog(id) then return nil end
    local src = Q:Source()
    local okQ, q = pcall(function() return src and src.get(id) end)
    if not (okQ and type(q) == "table" and q.raw) then return { id = id, name = "quest " .. id, why = "Flow's quest data doesn't have it" } end
    local rec = { id = id, name = tostring(q.name or ("quest " .. id)), level = q.level }
    local function no(why) rec.why = why return rec end
    local code, arg = Q:WhyNot(q.raw)
    if code then
        return no(Q.WhyText(code, arg, UnitLevel("player"), function(n) local r = Q:QuestieGet("GetQuest", n) return r and r.name end) or code)
    end
    local lead = ns.leadIns and ns.leadIns.Hold(id)
    if lead then return no(tostring(lead.name) .. " leads to it and goes first") end
    local waits = ns.forNow.WaitWords(id)
    if waits then return no(waits) end
    -- The same ticks, limits and choices as a quest you could pick up now.
    if ns.repeatables and ns.repeatables.Is(q.raw) then return no("a repeatable hand-in") end
    local rules = Q.PickupRules(before)
    if not rules then return no("no quests to pick up, by your ticks") end
    local ok, why = rules.wants(q)
    if not ok then return no(why) end
    if (ns.db.nav.hidden or NONE)["pickup:" .. id] then return no("you skipped it") end
    local planned = ns.flowPlan.Wants(id)
    local refused = not planned and ns.routeMode.Ask("refuses", id)
    if refused then return no(refused) end
    if ns.profFocus and ns.profFocus.On() then return no("professions mode leaves quests out") end
    if not planned and ns.focus.Active() and not ns.focus.Sets()[id] then return no("it isn't on your custom route") end
    if ns.dungeons and ns.dungeons.RunOnly and ns.dungeons:RunOnly() then return no("your route is the dungeon run only") end
    local rival = ns.rivals and ns.rivals.OfferWords(id, q.name)
    if rival then return no("rivals with a quest you're on") end
    local pick = { key = "pickup:" .. id, provider = "pickups", level = q.level, points = Q.SpawnPoints(q.starter.spawns),
        questKind = N.QuestKind and N.QuestKind(q.raw) or nil }
    local zone = N.GoalZone(pick)
    if zone and not planned and not N.ZoneOn(zone) then return no(tostring(N.ZoneNameOf(zone)) .. " isn't one of your zones") end
    if zone and N.IsCity(zone) then
        -- (A city's quests by kind, as the route does: you're in the city for the hand-in.)
        local sel = N.ZonesSel()
        local okC, kept = pcall(N.CityRiders, { pick, from }, N.IsCity, N.GoalZone,
            function(z) return not N.IsCity(z) and (sel == nil or sel[z] == true) end, N.CityQuestLeadsTo, N.ZoneNameOf)
        if okC and kept[1] ~= pick then return no("a city's quest that stays off your route") end
    end
    rec.giver = worldSpots(pick.points)
    -- Its steps, as they'd be made were it in your log.
    local objectives = {}
    for i = 1, #(type(q.raw.ObjectiveData) == "table" and q.raw.ObjectiveData or NONE) do objectives[i] = { text = "", finished = false } end
    local goals = {}
    local db = Q.QuestieDB and Q.QuestieDB()
    if db and #objectives > 0 then
        local okG, err = pcall(Q.QuestGoals, db, { id = id, title = q.name, level = q.level, complete = false, objectives = objectives }, goals, {})
        if not okG then return no("Flow couldn't place it: " .. tostring(err)) end
    end
    rec.steps, rec.ends = {}, {}
    for _, g in ipairs(goals) do
        g.provider = g.provider or "quests"
        if tostring(g.key):find(":done$") then rec.ends = worldSpots(g.points)
        else
            local off = stepOff(g)
            if off then return no(LA.What(g) .. ": " .. off) end
            local shape = ns.spread and ns.spread.Could(g) and ns.spread.Shape(worldSpots(g.points))
            rec.steps[#rec.steps + 1] = { key = g.key, what = LA.What(g), spots = worldSpots(g.points), spread = shape and shape.spread or nil }
        end
    end
    if #rec.steps == 0 then return no("nothing in it to do at a place") end
    rec.counted = true
    return rec
end

-- Every quest the hand-in of quest `id` would open, the next in its line first. goal: the hand-in's step.
function LA.Open(id, goal)
    local Q = ns.quests
    local ids, seen, out = {}, { [id] = true }, {}
    local function add(n) if n and not seen[n] and #ids < LA.PER then seen[n] = true; ids[#ids + 1] = n end end
    add(Q.NextOf(id, Q:QuestieGet("GetQuest", id)))
    for _, n in ipairs(ns.questPurpose and ns.questPurpose.Follows(id) or NONE) do add(n) end
    for _, n in ipairs(ids) do
        local L = ns.leadIns
        if L and L.Drop then L.Drop(n) end   -- (what's kept of it was asked with this quest still to do)
        local ok, rec = Q:AsIfHandedIn(id, LA.Judge, n, goal, id)
        if L and L.Drop then L.Drop(n) end
        if not ok then rec = { id = n, name = "quest " .. n, why = "error: " .. tostring(rec) } end
        if rec then out[#out + 1] = rec end
    end
    return out
end

-- The hand-ins on the route: { { key, id, goal } }
function LA.HandIns(goals)
    local out = {}
    for _, g in ipairs(goals or NONE) do
        local id = type(g.key) == "string" and not g.blockedBy and not g.helping and tonumber(g.key:match("^(%d+):done$"))
        if id then out[#out + 1] = { key = g.key, id = id, goal = g } end
    end
    return out
end

-- What the answers hang on, in one text: when it's another, they're worked out again.
function LA.Stamp()
    local N, out = ns.nav, {}
    local function add(v) out[#out + 1] = tostring(v) end
    add(UnitLevel("player"))
    add(N:Includes("newQuests")) add(N:Includes("lowQuests")) add(ns.quests.HardAbove())
    add(ns.questPurpose and ns.questPurpose.ready) add(ns.routeMode.Ask("choice")) add(ns.focus.Active())
    add(ns.profFocus and ns.profFocus.On())
    local function set(t)
        local keys = {}
        for k in pairs(type(t) == "table" and t or NONE) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        add(table.concat(keys, ","))
    end
    set(N.ZonesSel()) set(ns.quests:LogIds()) set(ns.db.nav.hidden)
    if ns.focus.Active() then set((ns.focus.Sets())) end
    return table.concat(out, "|")
end

-- From Nav.lua's Collect, with the route's steps: has something changed? Then each hand-in is looked at, one a frame.
local queue, busy = {}, false
local work
function LA.Look(goals)
    if not LA.On() then return end
    local stamp = LA.Stamp()
    if stamp ~= LA.stamp then LA.stamp, LA.old, LA.books = stamp, LA.books, {} end
    queue = {}
    for _, h in ipairs(LA.HandIns(goals)) do if not LA.books[h.id] then queue[#queue + 1] = h end end
    if #queue > 0 and not busy then busy = true; ns.perf.After(0.2, work) end
end
local function one()
    if ns.Paused() then busy = false return end   -- (26.53.33: in a dungeon: looked at when you're out and the steps are gathered)
    if InCombatLockdown and InCombatLockdown() then ns.perf.After(2, work) return end
    local h = table.remove(queue, 1)
    if h then
        local ok, list = pcall(LA.Open, h.id, h.goal)
        if not ok then ns:Log("nav", "look ahead: " .. tostring(list)); list = {} end
        LA.books[h.id] = list
        for _, r in ipairs(list) do if r.counted then LA.fresh = true end end
    end
    if #queue > 0 then ns.perf.After(0, work) return end
    busy, LA.old = false, nil
    if LA.fresh then LA.fresh = nil; ns.nav.planDirty = true end
end
work = ns.perf.Wrap("look ahead: what a hand-in opens", one)

-- The counted quests a hand-in opens (those of a moment ago while they're worked out again). -> list, known
function LA.Counted(id)
    local list = LA.books[id] or (LA.old and LA.old[id])
    local out = {}
    for _, r in ipairs(list or NONE) do if r.counted then out[#out + 1] = r end end
    return out, list ~= nil
end

-------------------------------------------------------------------------------
-- 2. The two trips. Pure from here to "3."
-------------------------------------------------------------------------------
local function dist(a, b)
    if a.cont ~= b.cont then return 100000 end
    local x, y = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(x * x + y * y)
end

local function nearShare(a, b)
    if #a == 0 or #b == 0 then return 0 end
    local n = 0
    for _, p in ipairs(a) do
        for _, q in ipairs(b) do if dist(p, q) <= LA.SAME then n = n + 1 break end end
    end
    return n / #a
end
-- (26.53.55) A list's reach, kept with it: most pairs lie in different places, and were measured spot by spot every plan.
local boxes = setmetatable({}, { __mode = "k" })
local function boxOf(list)
    local b = boxes[list]
    if b and b.n == #list then return b end
    b = { n = #list }
    for _, p in ipairs(list) do
        if not b.x1 then b.cont, b.x1, b.x2, b.y1, b.y2 = p.cont, p.wx, p.wx, p.wy, p.wy end
        if p.cont ~= b.cont then b.mixed = true end
        b.x1, b.x2, b.y1, b.y2 = min(b.x1, p.wx), max(b.x2, p.wx), min(b.y1, p.wy), max(b.y2, p.wy)
    end
    boxes[list] = b
    return b
end
local function apart(a, b)
    local x, y = boxOf(a), boxOf(b)
    if x.n == 0 or y.n == 0 or x.mixed or y.mixed then return false end
    return x.cont ~= y.cont or x.x1 - y.x2 > LA.SAME or y.x1 - x.x2 > LA.SAME or x.y1 - y.y2 > LA.SAME or y.y1 - x.y2 > LA.SAME
end
-- Are two lists of spots one place? Half of either's lie by the other's.
function LA.Shares(a, b)
    if apart(a, b) then return false end
    return nearShare(a, b) >= LA.HALF or nearShare(b, a) >= LA.HALF
end

-- Puts a step where it adds the least, in straight lines, behind place lo and at most hi. node: { key, pts }
-- -> its place
local function put(seq, node, me, lo, hi)
    local best, bestAt, bestPt
    for i = lo, min(hi, #seq) do
        local from, to = i == 0 and me or seq[i].pt, seq[i + 1] and seq[i + 1].pt
        local straight = to and dist(from, to) or 0
        for _, pt in ipairs(node.pts) do
            local d = dist(from, pt) + (to and dist(pt, to) or 0) - straight
            if not best or d < best - 1 then best, bestAt, bestPt = d, i, pt end
        end
    end
    table.insert(seq, bestAt + 1, { key = node.key, pt = bestPt })
    return bestAt + 1
end
local function placeOf(seq, key) for i, s in ipairs(seq) do if s.key == key then return i end end return nil end
-- The last of the steps this one waits for.
local function behind(seq, deps)
    local at = 0
    for i, s in ipairs(seq) do if deps and deps[s.key] then at = i end end
    return at
end

-- The two trips, from the order as planned without the steps that may wait.
-- o = { me, seq = { { key, pt } } (without them and what needs them), h (the hand-in's key),
--       wait = { { key, pts, deps } } the steps that may wait, after = { { key, pts, deps } } what needs those, in order,
--       giver = pts or nil, new = { { key, pts } } the new quest's steps there, ends = pts or nil }
-- -> now = { { key, pt } }, first = { { key, pt } } (nil: the hand-in isn't in it)
function LA.Trips(o)
    local function build(waits)
        local seq = {}
        for i, s in ipairs(o.seq) do seq[i] = s end
        if not placeOf(seq, o.h) then return nil end
        if not waits then for _, r in ipairs(o.wait) do put(seq, r, o.me, behind(seq, r.deps), max(placeOf(seq, o.h) - 1, behind(seq, r.deps))) end end
        local at = placeOf(seq, o.h)
        if o.giver then at = put(seq, { key = "+giver", pts = o.giver }, o.me, at, at + LA.WINDOW) end
        local last = at
        for _, n in ipairs(o.new) do last = max(last, put(seq, n, o.me, at, at + LA.WINDOW)) end
        if waits then
            local h = placeOf(seq, o.h)
            for _, r in ipairs(o.wait) do put(seq, r, o.me, max(h, behind(seq, r.deps)), h + LA.WINDOW) end
        end
        for _, d in ipairs(o.after) do
            local lo = behind(seq, d.deps)
            put(seq, d, o.me, lo, lo + LA.WINDOW)
        end
        if o.ends and #o.ends > 0 then
            last = 0
            for i, s in ipairs(seq) do if s.key:sub(1, 1) == "+" then last = i end end
            put(seq, { key = "+ends", pts = o.ends }, o.me, last, last + LA.WINDOW)
        end
        return seq
    end
    return build(false), build(true)
end

-- What both cost: the legs only one of them has by yards(a, b) (Flow's own costs), the rest in straight lines (they're
-- in both). -> a's yards, b's, and the part of a that ends with the last step this is about
function LA.Costs(a, b, me, yards)
    local legs = {}
    local function each(seq, fn)
        local from = me
        for i, s in ipairs(seq) do fn(from, s.pt, i); from = s.pt end
    end
    each(a, function(x, y) legs[x] = legs[x] or {}; legs[x][y] = (legs[x][y] or 0) + 1 end)
    local shared = {}
    each(b, function(x, y)
        if legs[x] and legs[x][y] then shared[x] = shared[x] or {}; shared[x][y] = true end
    end)
    local lastA = 0
    for i, s in ipairs(a) do if s.key:sub(1, 1) == "+" then lastA = i end end
    local function sum(seq, upto)
        local total, part = 0, 0
        each(seq, function(x, y, i)
            local d = shared[x] and shared[x][y] and dist(x, y) or yards(x, y)
            total = total + d
            if upto and i <= upto then part = part + d end
        end)
        return total, part
    end
    local ya, part = sum(a, lastA)
    return ya, (sum(b)), part
end

-- How many yards more the hand-in first may be.
function LA.Margin(part) return min(LA.MORE, LA.FRAC * (part or 0)) end

-- The verdict. f = { now, first (yards), rest (of them, for steps after all this), margin, waiting (it does already),
-- heading (you're on your way to it) }
-- -> does it wait?, does it need to settle first?
function LA.Verdict(f)
    if f.waiting then
        if f.first <= f.now + 2 * f.margin then return true end
        return false, true
    end
    if f.heading then return not P.KeepFirst(f.first - (f.rest or 0), f.now - (f.rest or 0)), true end
    return f.first <= f.now + f.margin
end

-------------------------------------------------------------------------------
-- 3. On the route
-------------------------------------------------------------------------------
-- A step that may wait for a hand-in: a quest's own, at a place, nobody's hurry. -> true, or false and why not
function LA.May(g, opts, me)
    if not ns.overlap.IsStep(g) then return false, "not a quest's step" end
    if g.optional or g.anywhere or g.urgentYards or g.milestone or g.toCont ~= nil or g.before or g.escortQuest then return false, "a step that doesn't wait" end
    local k = g.key
    if opts.first == k or opts.after == k or (opts.picks and opts.picks[k]) or (opts.tour and opts.tour[k]) then return false, "it goes first" end
    for _, pt in ipairs(me and g.points or NONE) do
        if pt.wx and pt.cont == me.cont and dist(pt, me) <= LA.STAND then return false, "you're there" end
    end
    return true
end

-- What a step needs, through whatever lies between: { [key] = true }
local function needsOf(key, byKey, out)
    out = out or {}
    for _, dep in ipairs(byKey[key] and byKey[key].deps or NONE) do
        if not out[dep] then out[dep] = true; needsOf(dep, byKey, out) end
    end
    return out
end

-- The waits, as an order between steps for one plan. goal.behind: Spread.lua (one done on the way isn't held up by it).
local undo = {}
-- (26.53.55) A plan that stands still for a frame takes its own along (Planner.lua P.Aside).
P.Aside(function() local was = undo; undo = {}; return was end, function(was) undo = was end)
function LA.Undo()
    for goal, was in pairs(undo) do goal.deps, goal.softDeps, goal.behind = was.deps, was.soft, nil; undo[goal] = nil end
end
function LA.Put(goals, opts)
    LA.Undo()
    local waits = LA.On() and LA.Waits() or NONE
    if next(waits) == nil then return 0 end
    opts = opts or NONE
    local byKey, n = {}, 0
    for _, g in ipairs(goals) do byKey[g.key] = g end
    for key, w in pairs(waits) do
        local g = byKey[key]
        if g and byKey[w.h] and opts.first ~= key and opts.after ~= key and not (opts.picks and opts.picks[key]) and not (opts.tour and opts.tour[key])
            and not needsOf(w.h, byKey)[key] then
            undo[g] = { deps = g.deps, soft = g.softDeps }
            local deps, soft = {}, {}
            for _, d in ipairs(g.deps or NONE) do deps[#deps + 1] = d end
            for d, v in pairs(g.softDeps or NONE) do soft[d] = v end
            deps[#deps + 1], soft[w.h] = w.h, true
            g.deps, g.softDeps, g.behind = deps, soft, { [w.h] = true }
            n = n + 1
        end
    end
    return n
end

local function let(key, why)
    local w = LA.Waits()[key]
    if not w then return end
    LA.Waits()[key] = nil
    LA.refused[key .. "|" .. tostring(w.h)] = why
    ns:Log("nav", string.format("look ahead: %s no longer waits for %s: %s", key, tostring(w.h), why))
end
LA.refused = {}      -- { ["step|hand-in"] = why }: a wait let go isn't put on again this session
LA.settling = {}

-- Before the route's own plan: the waits that are over.
function LA.Check(goals, opts, now)
    now = now or time()
    local byKey = {}
    for _, g in ipairs(goals) do byKey[g.key] = g end
    local waits = LA.Waits()
    local keys = {}
    for key in pairs(waits) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        local w, g = waits[key], byKey[key]
        if not g then
            -- (Its steps may still be coming in, just after a login.)
            w.lost = w.lost or now
            if now - w.lost > LA.GONE then waits[key] = nil end
        else
            w.lost = nil
            if not byKey[w.h] then
                -- Handed in: the new quest's pickup, when somebody else gives it, is what the step waits for now.
                w.gone = w.gone or now
                if byKey["pickup:" .. w.q] then w.h, w.gone = "pickup:" .. w.q, nil
                elseif byKey[w.q .. ":done"] or now - w.gone > LA.GONE then waits[key] = nil end
            else
                w.gone = nil
                local id = tonumber(w.h:match("^(%d+):done$"))
                local list, known = LA.Counted(id)
                local still = id == nil or not known
                for _, r in ipairs(list) do if r.id == w.q then still = true end end
                if not still then let(key, "the quest it opens doesn't count any more")
                elseif opts.first == key or (opts.picks and opts.picks[key]) then let(key, "you put it first, or it was asked first")
                elseif (ns.areas.Count(g) or 0) > (w.have or 0) then let(key, "you started on it") end
            end
        end
    end
end

-- One hand-in and one quest it opens, set against the plan. x = { plan, byKey, me, opts, yards, h, rec }
-- -> { verdict... } for LA.last, or nil (nothing of yours is in the same place)
function LA.Pair(x)
    local h, rec, opts, me = x.h, x.rec, x.opts, x.me
    local waits = LA.Waits()
    local hAt
    for i, e in ipairs(x.plan) do if e.goal.key == h.key then hAt = i end end
    if not hAt then return nil end
    local hPt = x.plan[hAt].point
    local hNeeds = needsOf(h.key, x.byKey)
    local out = { h = h.key, q = rec.id, name = rec.name, rec = rec, steps = {}, whyNot = {} }
    local wait, new, isNew, heading = {}, {}, {}, false
    for i, e in ipairs(x.plan) do
        local g = e.goal
        if x.rest then x.rest() end
        if ns.overlap.IsStep(g) and not g.key:find("^" .. h.id .. ":") then
            local spots = x.spots and x.spots[g] or worldSpots(g.points)
            if x.spots then x.spots[g] = spots end
            for _, n in ipairs(rec.steps) do
                if not n.spread and #n.spots > 0 and #spots > 0 and LA.Shares(n.spots, spots) then
                    local mine = waits[g.key] and waits[g.key].h == h.key
                    local ok, why = true, nil
                    if not mine then
                        ok, why = LA.May(g, opts, me)
                        if ok and i > hAt then ok, why = false, "it comes after the hand-in anyway" end
                        if ok and hNeeds[g.key] then ok, why = false, "the hand-in needs it" end
                        if ok and opts.away and opts.away[h.key] and not opts.away[g.key] then ok, why = false, "your zones go first" end
                        if ok and LA.refused[g.key .. "|" .. h.key] then ok, why = false, LA.refused[g.key .. "|" .. h.key] end
                        local least = huge
                        for _, pt in ipairs(spots) do least = min(least, dist(pt, hPt)) end
                        if ok and least > LA.REACH then ok, why = false, string.format("the hand-in is %d yd away", floor(least)) end
                    end
                    if ok and not out.steps[g.key] then
                        out.steps[g.key], out.steps[#out.steps + 1] = true, g
                        local pts = { e.point }   -- (its own list: the spots are kept for the next pair)
                        for _, pt in ipairs(spots) do pts[#pts + 1] = pt end
                        wait[#wait + 1] = { key = g.key, pts = pts, goal = g, mine = mine }
                        if opts.keep == g.key and not mine then heading = true end
                    elseif why then out.whyNot[#out.whyNot + 1] = LA.What(g) .. ": " .. why end
                    if not isNew[n] then isNew[n] = true; new[#new + 1] = { key = "+" .. n.key, pts = n.spots } end
                    out.beside = out.beside or g
                    break
                end
            end
        end
    end
    if not out.beside then return nil end
    if #wait == 0 then out.verdict = "nothing to change: " .. table.concat(out.whyNot, "; ") return out end
    -- The order without the steps that may wait and what needs them.
    local moved, after, seq = {}, {}, {}
    for _, r in ipairs(wait) do moved[r.key] = true end
    local function deps(g)
        local set = {}
        for _, d in ipairs(g.deps or NONE) do if d ~= h.key or not (waits[g.key] and waits[g.key].h == h.key) then set[d] = true end end
        return set
    end
    for _, r in ipairs(wait) do r.deps = deps(r.goal) end
    for _, e in ipairs(x.plan) do
        local key, needs = e.goal.key, false
        if not moved[key] then
            for d in pairs(needsOf(key, x.byKey)) do if moved[d] then needs = true end end
            if needs then after[#after + 1] = { key = key, pts = { e.point }, deps = deps(e.goal) }
            else seq[#seq + 1] = { key = key, pt = e.point } end
        end
    end
    local giver = rec.giver
    if giver and #giver > 0 then
        for _, pt in ipairs(giver) do if dist(pt, hPt) <= LA.ELSEWHERE then giver = nil break end end
    else giver = nil end
    local now, first = LA.Trips({ me = me, seq = seq, h = h.key, wait = wait, after = after, giver = giver, new = new, ends = rec.ends })
    if not (now and first) then out.verdict = "the hand-in waits for the step itself" return out end
    local part
    out.now, out.first, part = LA.Costs(now, first, me, x.yards)
    out.margin = LA.Margin(part)
    local mine = false
    for _, r in ipairs(wait) do if r.mine then mine = true end end
    local yes, settle = LA.Verdict({ now = out.now, first = out.first, rest = out.now - part, margin = out.margin, waiting = mine, heading = heading })
    local id = h.key .. "|" .. rec.id
    if settle and yes ~= mine then
        local n = (LA.settling[id] or 0) + 1
        LA.settling[id] = n
        if n < LA.SETTLE then yes, out.settling = mine, n else LA.settling[id] = nil end
    else LA.settling[id] = nil end
    out.yes, out.wait = yes, wait
    out.verdict = yes and "waits for the hand-in" or "goes first"
    if out.settling then out.verdict = out.verdict .. string.format(" (the other way has won %d plan(s) of the %d it needs)", out.settling, LA.SETTLE) end
    return out
end

-- The route's own plan, looked over. Changes the waits. -> { [step's key] = hand-in's key } when they're others now (nil: the same)
LA.last = {}
local function weigh(me, plan, goals, opts)
    local last = {}   -- (26.53.55: shown once it's whole; the weighing may take a few frames)
    if not (opts and opts.due) then LA.last = last end
    local byKey, n, changed = {}, 0, nil
    local memo, spots = {}, {}
    local pause = opts and opts.due and function() P.Rest(opts) end or nil
    local function yards(a, b)
        local m = memo[a]
        if not m then m = {}; memo[a] = m end
        if not m[b] then m[b] = P._Far(a, b, opts) end
        return m[b]
    end
    for _, g in ipairs(goals) do byKey[g.key] = g end
    for _, h in ipairs(LA.HandIns(goals)) do
        for _, rec in ipairs((LA.Counted(h.id))) do
            if n >= LA.MOST then break end
            local r = LA.Pair({ plan = plan, byKey = byKey, me = me, opts = opts, yards = yards, h = h, rec = rec, rest = pause, spots = spots })
            if r then
                n = n + 1
                last[#last + 1] = r
                -- (One change a plan: the next is weighed against the order this one gives.)
                if r.wait and not changed then
                    local waits = LA.Waits()
                    for _, w in ipairs(r.wait) do
                        if r.yes and not waits[w.key] then
                            waits[w.key] = { h = h.key, q = rec.id, have = ns.areas.Count(w.goal) or 0, at = time() }
                            changed = changed or {}
                            changed[w.key] = h.key
                            ns:Log("nav", string.format("look ahead: %s waits for %s, which opens %s in the same place: %d yd so, %d yd the other way (up to %d more is fine)",
                                w.key, h.key, rec.name, floor(r.first + 0.5), floor(r.now + 0.5), floor(r.margin + 0.5)))
                        elseif not r.yes and w.mine then
                            let(w.key, string.format("it's %d yd longer now", floor(r.first - r.now + 0.5)))
                            changed = changed or {}
                        end
                    end
                end
            end
        end
    end
    LA.last = last
    return changed
end
LA.Weigh = ns.perf.Wrap("look ahead: weighing the hand-ins", weigh)

-- Does the plan keep them? changed: LA.Weigh's.
function LA.Holds(plan, changed)
    local at = {}
    for i, e in ipairs(plan or NONE) do at[e.goal.key] = i end
    for key, h in pairs(changed) do if not (at[key] and at[h] and at[key] > at[h]) then return false end end
    return true
end

local base = P.Plan
function P.Plan(self, p, goals, opts)
    if not (LA.On() and p and p.wx and goals) then return base(self, p, goals, opts) end
    local main = opts and opts.main
    -- (26.53.55) A plan made over frames: no pcall round what may stand still (Planner.lua), so an error ends it here and
    -- PlanJob.lua makes it again in one go; the frames are timed there.
    local bare = opts and opts.due
    local function try(fn, ...)
        if bare then return true, fn(...) end
        return pcall(fn, ...)
    end
    if main then pcall(LA.Check, goals, opts) end
    LA.Put(goals, opts)
    local ok, out = try(base, self, p, goals, opts)
    if main and ok and out then
        local okW, changed = try(bare and weigh or LA.Weigh, p, out, goals, opts)
        if not okW then ns:Log("nav", "look ahead: " .. tostring(changed))
        elseif changed and not (out[1] and changed[out[1].goal.key]) then
            -- (A second plan in this frame is a stutter: the next one has it. Not when the step first now is the one
            -- that waits: shown first for a moment, it would be held there.)
            ns.perf.After(0, function() if ns.nav then ns.nav.planDirty = true end end)
        elseif changed then
            LA.Put(goals, opts)
            ok, out = try(base, self, p, goals, opts)
            if ok and out and not LA.Holds(out, changed) then
                for key in pairs(changed) do let(key, "the route couldn't be planned that way") end
                LA.Put(goals, opts)
                ok, out = try(base, self, p, goals, opts)
            end
        end
    end
    LA.Undo()
    if not ok then error(out, 0) end
    return out
end

-------------------------------------------------------------------------------
-- Why, on the two steps' cards
-------------------------------------------------------------------------------
local function whatOf(rec)
    local names = {}
    for _, s in ipairs(rec.steps or NONE) do if #names < 2 then names[#names + 1] = s.what end end
    return table.concat(names, " and ")
end
-- Pure: the hand-in's line. rec: the quest it opens; what: the step it's beside.
function LA.OpensLine(rec, what)
    return string.format("Opens %s: %s, in the same place as %s.", rec.name, whatOf(rec), what)
end
-- Pure: the waiting step's line. who: who takes the hand-in; name: the quest it opens
function LA.WaitsLine(who, name)
    return string.format("Waits for %s: the next quest there (%s) is done in the same place, so one visit does both.", who, name)
end
function LA.Notes(goal)
    if not (LA.On() and goal and goal.key) then return nil end
    for _, r in ipairs(LA.last) do
        if r.h == goal.key then return { LA.OpensLine(r.rec, LA.What(r.beside)) } end
    end
    local w = LA.Waits()[goal.key]
    if not w then return nil end
    local who, name
    for _, g in ipairs(ns.nav:Goals() or NONE) do if g.key == w.h then who = g.npcs and g.npcs[1] or g.title or g.text end end
    if not who then return nil end   -- (handed in: it waits no more)
    for _, r in ipairs(LA.last) do if r.q == w.q then name = r.name end end
    return { LA.WaitsLine(who, name or "a quest it opens") }
end
ns:Register("stepNote", "lookAhead", { order = 6, lines = LA.Notes })

-------------------------------------------------------------------------------
-- Was the guess right?
-------------------------------------------------------------------------------
LA.asked = {}        -- { [quest expected] = { from, name, at } } handed in, not seen yet
LA.guesses = {}      -- the last ones, for the diagnostics: { name, from, right (true, false, nil: not taken yet), why }
LA.WAIT = 8          -- seconds after a hand-in for its giver to show what they have
local function done(id, right, why)
    local a = LA.asked[id]
    if not a then return end
    LA.asked[id] = nil
    table.insert(LA.guesses, 1, { id = id, name = a.name, from = a.from, right = right, why = why })
    LA.guesses[11] = nil
    if right == false then
        ns:Log("nav", string.format("look ahead: a wrong guess: %s didn't open %s (%s)", a.from, a.name, why))
        for key, w in pairs(LA.Waits()) do if w.q == id then let(key, "a wrong guess") end end
    end
end
function LA.HandedIn(id)
    local raw = ns.quests:QuestieGet("GetQuest", id)
    for _, r in ipairs((LA.Counted(id))) do LA.asked[r.id] = { from = raw and raw.name or ("quest " .. id), name = r.name, at = time() } end
end
function LA.Accepted(id) done(id, true) end
-- Handed in a moment ago: is the quest there? Only the giver's own list says it isn't (Q:Offered).
function LA.Judged()
    for id in pairs(LA.asked) do
        if ns.quests:InLog(id) then done(id, true)
        elseif not ns.quests:Offered(id, ns.quests:QuestieGet("GetQuest", id)) then done(id, false, "its giver doesn't have it") end
    end
end
ns:On("QUEST_TURNED_IN", function(id)
    if type(id) ~= "number" or not LA.On() then return end
    LA.HandedIn(id)
    if next(LA.asked) then ns.perf.After(LA.WAIT, LA.Judged); ns.perf.After(LA.WAIT * 8, LA.Judged) end
end)
ns:On("QUEST_ACCEPTED", function(...)
    local id = ns.quests.IdOf(...)
    if id then LA.Accepted(id) end
end)

-------------------------------------------------------------------------------
-- The diagnostics and the setting
-------------------------------------------------------------------------------
function LA.Lines()
    local out = { "quests your hand-ins open: " .. (LA.On() and "looked at" or "off") }
    local function add(...) out[#out + 1] = "  " .. string.format(...) end
    if not LA.On() then return out end
    for _, h in ipairs(LA.HandIns(ns.nav:Goals())) do
        local list = LA.books[h.id]
        if not list then add("%s: not worked out yet", h.key)
        elseif #list == 0 then add("%s: opens nothing Flow knows of", h.key) end
        for _, r in ipairs(list or NONE) do
            local pt = r.steps and r.steps[1] and r.steps[1].spots[1]
            add("%s opens %s [%d]: %s%s", h.key, r.name, r.id, r.counted and "counted" or ("not counted, " .. tostring(r.why)),
                r.counted and string.format("; %s%s", whatOf(r), pt and pt.map and pt.x and string.format(" at map %d %.1f, %.1f", pt.map, pt.x * 100, pt.y * 100) or "") or "")
        end
    end
    for _, r in ipairs(LA.last) do
        local names = {}
        for _, g in ipairs(r.steps) do names[#names + 1] = LA.What(g) end
        add("%s and %s [%d] beside %s: %s%s", r.h, r.name, r.q, #names > 0 and table.concat(names, ", ") or LA.What(r.beside), r.verdict,
            r.now and string.format("; %d yd with the hand-in first, %d yd with the step first (up to %d more is fine)",
                floor(r.first + 0.5), floor(r.now + 0.5), floor(r.margin + 0.5)) or "")
    end
    for key, w in pairs(LA.Waits()) do add("waits now: %s for %s (it opens %d)", key, tostring(w.h), w.q) end
    for _, g in ipairs(LA.guesses) do
        add("guess: %s opens %s: %s", g.from, g.name, g.right and "right" or ("wrong, " .. tostring(g.why)))
    end
    for id, a in pairs(LA.asked) do add("guess: %s opens %s [%d]: not taken yet", a.from, a.name, id) end
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.route", window = "route", label = "Look ahead to the quests a hand-in opens",
        note = "(so one visit does both)",
        tip = "On: when a hand-in opens a quest that's done where another step of yours is, Flow has you hand it in first, then do both in one visit. "
            .. "Only when that's shorter or about as long. Off: the route goes by the quests you have.",
        synonyms = { "next quest", "chain", "follow-up", "look ahead", "same area", "come back" },
        get = LA.On,
        set = function(on)
            if on then ns.db.nav.lookAhead = nil else ns.db.nav.lookAhead = false end
            if not on then LA.Undo(); LA.last = {}; ns.db.nav.lookWaits = nil end
            if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("look ahead") end
        end }
end
