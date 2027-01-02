-------------------------------------------------------------------------------
-- Flow - Nav/LogRoom.lua
-- The route plans your quest log's room, and goes to hand in when it's needed.
--
-- "My quest log is full now, so this is a problem, we need to consider quest log total quests through our plans ... or
-- perhaps we just take care of that for the user so that they are just told to do turn ins when it is needed."
-- 40 of 40, and the route's first step was a quest to accept: it couldn't be taken, and the arrow stood on it (the quests
-- to pick up stop with a full log; those of a dungeon run didn't, and a step you've arrived at stays first). Six quests
-- could be handed in at one camp 750 yards on: they were steps 8 to 13.
--
-- Two parts:
--   * LR.Fit (N:Collect): the quests to pick up, by worth (LR.Before), against the free slots. One there's no slot for
--     waits for as many hand-ins as it takes (goal.deps, so every rule that puts a step first, arrived at, frozen, your
--     own pick, goes to the hand-in instead); one no hand-in makes room for is held, with the reason. Whatever source it
--     comes from. However the plan orders them, an accept never comes with the log full.
--   * LR.Order (Planner.lua): while room is short, groups of finished quests handed in at one place come earlier, by the
--     slots they free against the extra walking. The score: yards of walking, and LR.EARLY for each slot and yard it's
--     freed later. So one on the way anyway stays where it is, and one across the world is no detour.
--     The route keeps its promises: a step you picked, one held first, a costly one, or one you're on your way to stays first; and
--     a group that went forward keeps its place more easily than it got it (LR.on).
-- With your custom route, Flow Planner, a party's route and the like (LL.Own) only the first part holds.
-------------------------------------------------------------------------------

local _, ns = ...
local LR = {}
ns.logRoom = LR

LR.SPARE = 2          -- slots of 40 left for what a hand-in opens: an ordinary quest doesn't take them
LR.NEAR = 200         -- yards: hand-ins this near each other are one stop
LR.EARLY = 0.25       -- yards of walking a slot is worth for each yard it's freed sooner, ...
LR.EARLY_FULL = 0.5   -- ...and while the log is full, or as good as
LR.WORK = 300         -- what a step's own work counts for, in yards
LR.GAIN = 200         -- a group goes forward for this much, no less
LR.STAY = 1.5         -- one that did: each slot is worth this much more, and no least gain
LR.PER_SLOT = 300     -- extra yards a freed slot may cost at most, ...
LR.PER_SLOT_FULL = 500
LR.STOPS = 3          -- groups moved in one plan at most

LR.FULL = "waits: your quest log is full"
LR.LAST_SLOTS = "waits: the last free slots of your quest log are for other quests"

local dist = ns.api.Dist
local NONE = {}

-- Pure: the spare slots of a log of `max`.
function LR.Spare(max)
    local LOG = ns.leanLog.LOG
    return math.max(1, math.floor((max or LOG) * LR.SPARE / LOG + 0.5))
end
-- Pure: a step's quest, and whether it takes a slot or frees one: id, "take" | "hand"; nil for any other step.
function LR.IdOf(goal)
    local key = tostring(goal.key)
    local id = ns.takeStep.Of(goal)
    if id then return id, "take" end
    id = not goal.helping and tonumber(key:match("^(%d+):done$")) or nil
    if id then return id, "hand" end
    return nil
end
-- Pure: the log along a plan. steps: { goal, ... } in order; have, max; opens(id): is the quest's next part taken where it's
-- handed in? -> { at = { quests after each step }, most, over (the first accept with no slot, its place), last }
function LR.Count(steps, have, max, opens)
    local r = { at = {}, most = have, last = have }
    for i, g in ipairs(steps) do
        local id, what = LR.IdOf(g)
        if what == "take" then
            if r.last >= max then r.over = r.over or i end
            r.last = r.last + 1
        elseif what == "hand" and not (opens and opens(id)) then
            r.last = r.last - 1
        end
        r.at[i], r.most = r.last, math.max(r.most, r.last)
    end
    return r
end

-------------------------------------------------------------------------------
-- The quests to pick up, against the free slots
-------------------------------------------------------------------------------
-- Pure: is quest a worth its slot before b? { tier (1 your pick or one you were walking to, 2 a chain's next part, a class quest or a profession's, 3 the next dungeon's, 4 any
-- other, 5 in Auto one there only for your Low-level quests tick), yards (to the nearest of the steps you have), key }
function LR.Before(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.yards ~= b.yards then return a.yards < b.yards end
    return a.key < b.key
end
-- Pure: which wait, and for how many hand-ins. takes: { { tier, yards, key } }; free, spare; hands: how many hand-ins there are
-- -> { [key] = 0 (it can be taken) | n (after n hand-ins) | false (no room for it) }
function LR.Share(takes, free, spare, hands)
    table.sort(takes, LR.Before)
    local out = {}
    for i, e in ipairs(takes) do
        local need = i - (e.tier >= 4 and math.max(0, free - spare) or free)
        out[e.key] = need <= 0 and 0 or need <= hands and need or false
    end
    return out
end

local undo = {}
function LR.Undo()
    for g, was in pairs(undo) do g.deps, g.softDeps, g.roomAfter = was.deps, was.soft, nil; undo[g] = nil end
end
-- A step's order, on lists of its own (they may be shared): without `drop`, and after the steps in `add`.
local function reorder(g, drop, add)
    if not undo[g] then undo[g] = { deps = g.deps, soft = g.softDeps } end
    local deps, soft = {}, {}
    for d, v in pairs(g.softDeps or NONE) do if not (drop and drop[d]) then soft[d] = v end end
    for _, d in ipairs(g.deps or NONE) do
        if not (drop and drop[d] and g.softDeps and g.softDeps[d]) then deps[#deps + 1] = d end
    end
    for _, d in ipairs(add or NONE) do deps[#deps + 1], soft[d] = d, true end
    g.deps, g.softDeps = deps, soft
end

-- Pure: the hand-ins that make room, the best first: finished ones, then those whose steps are all on the route; the nearest
-- first, and one waited for already before the others. goals; o as for LR.Fit.
function LR.Hands(goals, o)
    local byKey, out, me = {}, {}, o.me or NONE
    for _, g in ipairs(goals) do byKey[g.key] = g end
    local function near(g)
        local best, at
        for _, pt in ipairs(g.points or NONE) do
            if pt.wx and pt.cont == me.cont then
                local d = dist(me.wx, me.wy, pt.wx, pt.wy)
                if not best or d < best then best, at = d, pt end
            end
        end
        return best, at
    end
    -- (Not one that waits for a quest to pick up, itself or through its steps: neither would ever come.)
    local function sound(g, depth)
        if depth > 6 or ns.takeStep.Of(g) or not near(g) then return false end
        for _, d in ipairs(g.deps or NONE) do
            if byKey[d] and not (d:find("^pickup:") and g.softDeps and g.softDeps[d]) and not sound(byKey[d], depth + 1) then return false end
        end
        return true
    end
    for _, g in ipairs(goals) do
        local id, what = LR.IdOf(g)
        if what == "hand" and not (o.away and o.away[g.key]) and not o.opens(id) and sound(g, 0) then
            local waits = {}   -- (what's still to do before it)
            for _, d in ipairs(g.deps or NONE) do if byKey[d] then waits[#waits + 1] = d end end
            local yards, pt = near(g)
            out[#out + 1] = { key = g.key, waits = waits, pt = pt, open = waits[1] ~= nil, was = o.was and o.was[g.key] or false, yards = yards }
        end
    end
    table.sort(out, function(a, b)
        if a.open ~= b.open then return b.open end
        if a.was ~= b.was then return a.was end
        if a.yards ~= b.yards then return a.yards < b.yards end
        return a.key < b.key
    end)
    return out
end

-- Pure: the first n hand-ins, and any other that can be done at the same places: you're there anyway. -> { key, ... }
function LR.Camp(hands, n)
    local out, set = {}, {}
    for i = 1, n do out[i] = hands[i].key; set[hands[i].key] = true end
    local changed = true
    while changed do
        changed = false
        for _, h in ipairs(hands) do
            local ready = not set[h.key]
            for _, d in ipairs(ready and h.waits or NONE) do if not set[d] then ready = false end end
            if ready then
                for i = 1, n do
                    if dist(h.pt.wx, h.pt.wy, hands[i].pt.wx, hands[i].pt.wy) <= LR.NEAR then
                        out[#out + 1], set[h.key], changed = h.key, true, true
                        break
                    end
                end
            end
        end
    end
    return out
end

-- Pure but for the steps it changes. goals: the route's steps; o = { free, max, me (you), tier(goal, id), opens(id),
-- away ({ [key] = true }: steps that wait for your zones), was ({ [key] = true }: hand-ins waited for in the last gathering) }
-- -> the steps that stay, those held
function LR.Fit(goals, o)
    LR.Undo()
    if not (o.free and o.me) then return goals, {} end
    local takes, steps = {}, {}
    for _, g in ipairs(goals) do
        local id, what = LR.IdOf(g)
        local pt = g.points and g.points[1]
        if pt and pt.wx and pt.cont == o.me.cont then
            if what == "take" then takes[#takes + 1] = { key = g.key, g = g, id = id, pt = pt }
            elseif g.key:find("^%d+:") then steps[#steps + 1] = pt end
        end
    end
    local spare = LR.Spare(o.max)
    if #takes == 0 or #takes <= o.free - spare then return goals, {} end
    for _, e in ipairs(takes) do
        e.tier, e.yards = o.tier(e.g, e.id), e.g.overlap and 0 or math.huge
        if e.tier >= 4 and e.yards > 0 then
            for _, pt in ipairs(steps) do e.yards = math.min(e.yards, dist(e.pt.wx, e.pt.wy, pt.wx, pt.wy)) end
        end
    end
    local hands = LR.Hands(goals, o)
    local share = LR.Share(takes, o.free, spare, #hands)
    local wait, out = {}, {}
    for _, e in ipairs(takes) do
        local n = share[e.key]
        if n ~= 0 then wait[e.key] = true end
        if n == false then
            out[e.key] = true
            e.g.blockedBy = o.free == 0 and LR.FULL or LR.LAST_SLOTS
            e.g.blockedShort, e.g.leanHeld = e.g.blockedBy, "full"
        end
    end
    if not next(wait) then return goals, {} end
    local kept, held = {}, {}
    for _, g in ipairs(goals) do
        -- (A step only put after such a quest, since both are in one place, isn't held up by it.)
        for d in pairs(g.softDeps or NONE) do if wait[d] then reorder(g, wait) break end end
        local n = share[g.key]
        if type(n) == "number" and n > 0 then
            local after = LR.Camp(hands, n)
            reorder(g, nil, after)
            g.roomAfter = after
        end
        if out[g.key] then held[#held + 1] = g else kept[#kept + 1] = g end
    end
    return kept, held
end

-------------------------------------------------------------------------------
-- The order: hand-ins that make room come earlier
-------------------------------------------------------------------------------
local function without(order, set)
    local rest, taken = {}, {}
    for _, s in ipairs(order) do
        if set[s] then taken[#taken + 1] = s else rest[#rest + 1] = s end
    end
    return rest, taken
end
local function together(rest, k, group)
    local new = {}
    for i = 1, k - 1 do new[i] = rest[i] end
    for _, s in ipairs(group) do new[#new + 1] = s end
    for i = k, #rest do new[#new + 1] = rest[i] end
    return new
end
-- Pure: what a step's own work counts for.
function LR.WorkOf(goal)
    local key = tostring(goal.key)
    return key:find("^%d+:") and not key:find(":done$") and LR.WORK or 0
end

-- The groups of hand-ins ready to be done when you come by: { { set = { [visit] = true }, n (slots freed), keys } }
local function groups(order, pts, o)
    local inOrder, out, used = {}, {}, {}
    for _, s in ipairs(order) do inOrder[s.key] = true end
    local function can(s, keys)
        for _, d in ipairs(s.goal.deps or NONE) do if inOrder[d] and not (keys and keys[d]) then return false end end
        return true
    end
    for i, s in ipairs(order) do
        local _, what = LR.IdOf(s.goal)
        if what == "hand" and o.rest then o.rest() end
        if what == "hand" and not used[s] and can(s) then
            local c = { set = {}, keys = {}, n = 0 }
            local changed = true
            while changed do
                changed = false
                for j, x in ipairs(order) do
                    local id, w = LR.IdOf(x.goal)
                    if w == "hand" and not used[x] and pts[j].cont == pts[i].cont and dist(pts[i].wx, pts[i].wy, pts[j].wx, pts[j].wy) <= LR.NEAR
                        and can(x, c.keys) then
                        used[x], c.set[x], c.keys[x.key], changed = true, true, true, true
                        if not o.opens(id) then c.n = c.n + 1 end
                    end
                end
            end
            if c.n > 0 then out[#out + 1] = c end
        end
    end
    return out
end

-- One group's best place: -> the new order and what it is, or nil. most: the extra yards a slot may cost
-- An order's score is its walk, and `worth` for each slot and yard it's freed later. It's set against the order as it is, where
-- the group may be apart.
local function better(order, c, o, worth, most)
    local rest, group = without(order, c.set)
    local at, gone, walked, late = o.me, 0, 0, 0
    local last
    for i, s in ipairs(order) do
        local pt, d = o.leg(at, s)
        gone, walked, at = gone + d, walked + d, pt
        if c.set[s] then
            last = last or i
            if not o.opens((LR.IdOf(s.goal))) then late = late + gone end
        end
        gone = gone + LR.WorkOf(s.goal)
    end
    local score, was = walked + worth * late, late / c.n

    -- The way through the group itself: how far, and how far on each slot is freed.
    local tail, inside, inner = nil, 0, 0
    for i, s in ipairs(group) do
        local d = 0
        if i == 1 then tail = o.leg(o.me, s) else tail, d = o.leg(tail, s) end
        inside = inside + d
        if not o.opens((LR.IdOf(s.goal))) then inner = inner + inside end
    end
    local all, ways = 0, {}
    at = o.me
    for k, s in ipairs(rest) do
        local pt, d = o.leg(at, s)
        ways[k] = { at = at, pt = pt, d = d, gone = all }
        all, at = all + d, pt
    end
    local places, work = {}, 0
    for k = 1, last do
        local w = ways[k]
        local from, before = w and w.at or at, w and w.gone or all
        if k >= o.from or k == last then   -- (one that's held first may have the rest of its group after it)
            local into = select(2, o.leg(from, group[1]))
            local yards = all + into + inside + (w and select(2, o.leg(tail, rest[k])) - w.d or 0)
            local freed = c.n * (before + work + into) + inner
            places[#places + 1] = { k = k, yards = yards, score = yards + worth * freed, went = freed / c.n }
        end
        if not w then break end
        work = work + LR.WorkOf(rest[k].goal)
    end
    table.sort(places, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.k < b.k end)
    for i = 1, math.min(#places, 4) do
        local p = places[i]
        local gain, more = score - p.score, p.yards - walked
        if gain < (c.stays and 1 or LR.GAIN) then return nil end
        if more <= most * c.n and p.went < was then
            local new = together(rest, p.k, group)
            if o.valid(new) then
                return new, { keys = c.keys, n = c.n, from = last, to = p.k, gain = gain, yards = math.max(0, more), sooner = was - p.went,
                              text = group[1].goal.text or group[1].key }
            end
        end
    end
    return nil
end

-- Pure: the order with the hand-ins that make room earlier. order: visits ({ key, goal }); o = { have, max, short (rule 1 of
-- LeanLog.lua holds), own (another rule orders this route), on ({ [key] = true }: went forward in the last plan), opens(id),
-- me, leg(from, visit) -> its nearest spot, yards; valid(order); from: the first place that may change }
-- -> order, info: { have, max, count (LR.Count's, of the new order), full (would the log have been full), moved, dropped }
function LR.Order(order, o)
    local function count(list)
        local goals = {}
        for i, s in ipairs(list) do goals[i] = s.goal end
        return LR.Count(goals, o.have, o.max, o.opens)
    end
    local before = count(order)
    local info = { have = o.have, max = o.max, was = before, moved = {}, dropped = {} }
    local spare, stays = LR.Spare(o.max), false
    for _, s in ipairs(order) do if o.on and o.on[s.key] then stays = true end end
    if not o.own and (o.short or stays or before.most >= o.max - spare) then
        local tight = before.most >= o.max - spare
        local moved = {}
        for _ = 1, LR.STOPS do
            local pts, at = {}, o.me
            for i, s in ipairs(order) do at = o.leg(at, s); pts[i] = at end
            local best, about
            for _, c in ipairs(groups(order, pts, o)) do
                if o.rest then o.rest() end   -- (26.53.55: a plan made a little a frame may stop here, Planner.lua)
                local again = false
                for key in pairs(c.keys) do
                    if moved[key] then again = true end
                    if o.on and o.on[key] then c.stays = true end
                end
                if not again then
                    local new, i = better(order, c, o, (tight and LR.EARLY_FULL or LR.EARLY) * (c.stays and LR.STAY or 1),
                        (tight and LR.PER_SLOT_FULL or LR.PER_SLOT) * (c.stays and LR.STAY or 1))
                    if new and (not best or i.gain > about.gain) then best, about = new, i end
                end
            end
            if not best then break end
            order = best
            for key in pairs(about.keys) do moved[key] = true end
            info.moved[#info.moved + 1] = about
        end
        -- At a place where you do both: hand in, then accept.
        local pts, at = {}, o.me
        for i, s in ipairs(order) do at = o.leg(at, s); pts[i] = at end
        for i = math.max(1, o.from), #order do
            local _, what = LR.IdOf(order[i].goal)
            if what == "take" then
                for j = i + 1, #order do
                    local _, w = LR.IdOf(order[j].goal)
                    if w == "hand" and pts[j].cont == pts[i].cont and dist(pts[i].wx, pts[i].wy, pts[j].wx, pts[j].wy) <= LR.NEAR then
                        local rest, group = without(order, { [order[j]] = true })
                        local new = together(rest, i, group)
                        if o.valid(new) then
                            order = new
                            table.insert(pts, i, table.remove(pts, j))
                            break
                        end
                    end
                end
            end
        end
    end
    -- The last word: an accept the log has no slot for (a rule put it there after all) isn't on the plan.
    while true do
        local c = count(order)
        info.count = c
        if not c.over then break end
        info.dropped[#info.dropped + 1] = order[c.over].key
        order = without(order, { [order[c.over]] = true })
    end
    return order, info
end

-------------------------------------------------------------------------------
-- From the game and the route
-------------------------------------------------------------------------------
-- Is a quest's next part taken from who you hand it in to? (Then the hand-in frees no slot.)
local opened = {}
function LR.Opens(id)
    if opened[id] ~= nil then return opened[id] end
    local Q = ns.quests
    local raw = Q:QuestieGet("GetQuest", id)
    if type(raw) ~= "table" then return false end   -- (not read yet: asked again)
    local nextId = Q.NextOf(id, raw)
    local after = nextId and Q:QuestieGet("GetQuest", nextId)
    local ends, starts = Q.FinisherOf(raw).NPC or NONE, type(after) == "table" and after.Starts and after.Starts.NPC or NONE
    local yes = false
    for _, a in ipairs(ends) do for _, b in ipairs(starts) do if a == b then yes = true end end end
    -- (One you can't take yet, or have done, leaves the slot free.)
    if yes then
        local why, what = Q:WhyNot(after)
        yes = why == nil or why == "needs" and what == id
    end
    opened[id] = yes
    return yes
end
for _, ev in ipairs({ "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do ns:On(ev, function() opened = {} end) end

-- What a quest to pick up is worth a slot for (LR.Before's tier).
function LR.Tiers()
    local rules
    return function(g, id)
        if ns.picks.At(g.key) or ns.flowPlan.Wants(id) or ns.leanLog.Kept(g.key) then return 1 end
        local raw = ns.quests:QuestieGet("GetQuest", id)
        if g.classQuest or g.takesQuest or type(raw) == "table" and ns.nav.QuestKind(raw) == "class" then return 2 end
        rules = rules or ns.quests.PickupRules() or NONE
        if type(raw) == "table" and rules.continues and rules.continues({ id = id, raw = raw }) then return 2 end
        if ns.leanLog.ForNext(id) then return 3 end
        return type(raw) == "table" and ns.routeMode.Ask("lowLast", id, raw.level) and 5 or 4
    end
end

-- For N:Collect: the steps that stay, those held. (The hand-ins waited for are remembered, so they don't swap as you walk.)
LR.waited = nil
function LR.Gather(goals, me)
    local free, max = ns.leanLog.Slots()
    local kept, held = LR.Fit(goals, { free = free, max = max, me = me, tier = LR.Tiers(), opens = LR.Opens, away = ns.nav.planAway, was = LR.waited })
    local set, n = {}, 0
    for _, g in ipairs(kept) do for _, key in ipairs(g.roomAfter or NONE) do set[key] = true; n = n + 1 end end
    LR.waited = n > 0 and set or nil
    return kept, held
end

-- For the route's own plan (N:Options).
LR.on = nil    -- { set = { [key] = its place in the plan then }, n (how many are still to hand in) }: the hand-ins that went forward
function LR.Opts()
    local LL = ns.leanLog
    local free, max = LL.Slots()
    if not (free and max) then return nil end
    return { have = max - free, max = max, short = LL.Look(), own = LL.Own() ~= nil, on = LR.on and LR.on.set, opens = LR.Opens }
end
-- After each plan of the route's own. plan: it.
LR.last = nil
LR.FRONT = 3   -- a step this near the front hasn't gone back
function LR.After(info, plan)
    LR.last = info
    local was = LR.on
    LR.on = nil
    if not info or info.own then return end
    local place, set, n, names = {}, {}, 0, {}
    for i, s in ipairs(plan or NONE) do place[s.goal.key] = i end
    -- (One that went forward and stands there by itself in this plan keeps it until it's done.)
    for key, at in pairs(was and was.set or NONE) do
        if place[key] and place[key] <= math.max(at, LR.FRONT) then set[key] = place[key] end
    end
    for _, m in ipairs(info.moved) do
        for key in pairs(m.keys) do set[key] = place[key] end
        names[#names + 1] = string.format("%d at place %d instead of %d (%s), %d yd more, %d yd sooner", m.n, m.to, m.from, tostring(m.text), m.yards, m.sooner)
    end
    for _ in pairs(set) do n = n + 1 end
    if n == 0 then return end
    LR.on = { set = set, n = n }
    if not was and #names > 0 then ns:Log("nav", string.format("quest log %d of %d: handing in first: %s", info.have, info.max, table.concat(names, "; "))) end
end

-- Does quest `id`, on the route, wait for a hand-in to make room? -> why Flow leaves it to you meanwhile, or nil
function LR.Waits(id)
    local g = ns.takeStep.Find(ns.nav:Goals(), id)
    return g and g.roomAfter and LR.LAST_SLOTS or nil
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------
-- Pure: a hand-in's line. n: how many go first; have, max; quest: the quest it makes room for (one you picked)
function LR.RoomLine(n, have, max, quest)
    return string.format("Makes room%s: %s, your quest log is %d of %d.", quest and (" for " .. quest) or "",
        n == 1 and "1 quest to hand in" or n .. " quests to hand in", have, max)
end
LR.WAITS = "After a hand-in: your quest log has no room for it yet."
function LR.Notes(goal)
    local quest, waits, n
    for _, g in ipairs(ns.nav:Goals() or NONE) do
        for _, key in ipairs(g.roomAfter or NONE) do
            if key == goal.key and ns.picks.At(g.key) then quest, n = g.title or g.text, #g.roomAfter end
            if g.key == goal.key then waits = true end
        end
    end
    if waits then return { LR.WAITS } end
    local info = LR.last
    if not info then return nil end
    if LR.on and LR.on.set[goal.key] then return { LR.RoomLine(LR.on.n, info.have, info.max, quest) } end
    return quest and { LR.RoomLine(n, info.have, info.max, quest) } or nil
end
ns:Register("stepNote", "logRoom", { order = 4, lines = LR.Notes, rank = 20,
    now = function(goal) local l = LR.Notes(goal) return l and l[1] == LR.WAITS and l[1] or nil end })

-- How many go first to make room, for the Flow Router's line (LeanLog.lua), or nil.
function LR.First() return LR.on and LR.on.n or nil end

-- For the diagnostics ("quest log").
function LR.Lines()
    local out, i = {}, LR.last
    if not i then return { "  log along the route: not planned yet" } end
    local at, shown = {}, 0
    for k, s in ipairs(ns.nav.plan or NONE) do
        local id = LR.IdOf(s.goal)
        if id and i.count.at[k] and shown < 20 then shown = shown + 1; at[#at + 1] = string.format("%d:%s", i.count.at[k], s.goal.key) end
    end
    out[1] = string.format("  log along the route: %d of %d now, most %d, %d at the end%s", i.have, i.max, i.count.most, i.count.last,
        i.was.over and string.format("; full at accept %d before Flow changed it", i.was.over) or "")
    if #at > 0 then out[#out + 1] = "    after each step: " .. table.concat(at, " ") end
    for _, m in ipairs(i.moved) do
        out[#out + 1] = string.format("    handed in sooner: %s: frees %d, place %d instead of %d, %d yd more walking, %d yd sooner", tostring(m.text), m.n, m.to, m.from, m.yards, m.sooner)
    end
    if #i.moved == 0 then out[#out + 1] = "    handed in sooner: nothing" .. (i.own and " (this route has its own order)" or "") end
    if #i.dropped > 0 then out[#out + 1] = "    accepts left out, no slot: " .. table.concat(i.dropped, ", ") end
    for _, g in ipairs(ns.nav:Goals() or NONE) do
        if g.roomAfter then out[#out + 1] = string.format("    after a hand-in: %s waits for %s", g.key, table.concat(g.roomAfter, ", ")) end
    end
    for _, g in ipairs(ns.nav.blockedGoals or NONE) do
        if g.leanHeld == "full" then out[#out + 1] = string.format("    no room: %s (%s)", g.key, g.blockedBy) end
    end
    return out
end

ns:Register("testAside", "log room", { of = function() return LR end, none = { "on", "last", "waited" } })
