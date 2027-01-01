-------------------------------------------------------------------------------
-- Flow - Nav/BankFetch.lua
-- A quest's things in your bank: the step that takes them out (26.53.137).
--
-- "I should leave the encrusted tail fins? why does flow keep thinking I should take them out?" All ten were in the bank
-- and the quest only wanted handing in, three zones away. The step said "take 10 out of your bank" and nothing else, came
-- first in every town with a bank, and once it was skipped Flow Banker's Withdraw and the tidy list asked for it all the same.
--
--   * It says why (BF.Text): the quest is finished, who takes it and where.
--   * It comes up when your route is about to go there (BF.Place): the route is planned without it, and it goes in at the
--     last bank on the way before the first step that needs it. A bank nearer to that step wins while it costs no more than
--     BF.MORE yards over the cheapest. Until then Withdraw leaves the things where they are (BF.Due).
--   * What needs them never leads, and is never ridden to, before a step that takes them out (26.53.217). "Hand in A Quick
--     Grocery Run" led with its haunch in the bank. With no bank within BF.WAY yards of the way there, what needs them waits
--     and says so ("its item is in your bank: Undercity is the nearest", BF.Hold), and the bank step comes when the route
--     passes a bank (BF.Pass). Not when you picked it, were sent to the bank already, or nothing else is left to do here.
--     A cut that keeps one of the two keeps both (BF.Bring).
--   * The bank you were sent to stays the one you're sent to (26.53.291). First until now, it stays first by the rule every first
--     step has (P.StaysFirst), at that bank, over a /reload too (BF.sent, BF.on); and a flight to it has it right after.
--   * Skipped is skipped (BF.Stand): the step, Withdraw, the tidy list and Flow Quest Log all go by the one skip.
--     The quest reads as finished and waiting, and its right-click menu there brings the step back (BF.MenuItem).
--
-- Such a step carries goal.toHand (Goals.lua makes it). A bank step for a craft or a crate doesn't: nothing here changes those.
-------------------------------------------------------------------------------

local _, ns = ...
local BF = {}
ns.bankFetch = BF
local P = ns.planner

BF.MORE = 400        -- yards a later bank may cost over the cheapest, and the least the bank you're sent to now is kept for
BF.FIRST = 1000      -- a step asked to go first keeps its place unless the bank after it costs this many yards more
BF.WAY = 1300        -- yards out of the way a bank may be before what needs it waits (as Auto has it for a hand-in, FM.HAND_YARDS)
BF.STAY = 1.5        -- times that, for one that's on the route already: a step or two doesn't take it off
BF.TRIES = 4         -- places for a waiting one's bank step whose way is measured, the nearest in a straight line
BF.TOWN = 60         -- bankers this near each other are one bank
BF.PLACES = 6        -- banks weighed for one step, the nearest to where its things are needed
BF.GAPS = 12         -- places in the route looked at, counted back from the step that needs it
local NONE = {}
local huge, floor, min, max = math.huge, math.floor, math.min, math.max

-------------------------------------------------------------------------------
-- The words
-------------------------------------------------------------------------------
-- Pure: "Wizzle Brassbolts in Thousand Needles", either part alone, or nil.
function BF.To(who, place)
    if who and place then return who .. " in " .. place end
    return who or (place and ("someone in " .. place)) or nil
end
-- Pure: the step's words. i = { things ("10 Encrusted Tail Fin"), title, first (it needs them before the rest can be done),
-- finished (all it still asks for is in the bank), who, place }
function BF.Text(i)
    local s = "Take " .. tostring(i.things) .. " out of your bank: "
    local to, title = BF.To(i.who, i.place), tostring(i.title or "its quest")
    if i.first then return s .. title .. " needs it before the rest can be done" end
    if i.finished then return s .. "the quest is finished, hand it in" .. (to and (" to " .. to) or "") end
    return s .. "for " .. title .. (to and (", handed in to " .. to) or "") .. " once the rest is done"
end
BF.WHEN = "It comes up when your route is about to go there, at the last bank on the way."
BF.SKIPPED = "you skipped taking it out of your bank"
BF.SKIPPED_SHORT = "you skipped the bank step"   -- (on a held step's row)
BF.LATER = "it comes out when your route goes to where it's needed"

-------------------------------------------------------------------------------
-- Its place in the route
-------------------------------------------------------------------------------
local function yards(a, b) return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
local function from(pt) return pt.lands or pt end   -- (a flight or a zeppelin: where it puts you down)

-- Pure: its banks, one a town, the nearest to `at` first.
function BF.Banks(goal, at)
    local list, out = {}, {}
    for _, pt in ipairs(goal.points or NONE) do
        if pt.wx and pt.cont == at.cont then list[#list + 1] = pt end
    end
    table.sort(list, function(a, b)
        local da, db = yards(a, at), yards(b, at)
        if da ~= db then return da < db end
        return tostring(a.npc or a.x) < tostring(b.npc or b.x)
    end)
    for _, pt in ipairs(list) do
        local new = #out < BF.PLACES
        for _, o in ipairs(out) do new = new and yards(o, pt) > BF.TOWN end
        if new then out[#out + 1] = pt end
    end
    return out
end

-- Pure: the first step of the plan that waits for it, or nil.
function BF.NeededAt(plan, key)
    for i, e in ipairs(plan or NONE) do
        for _, dep in ipairs(e.goal.deps or NONE) do if dep == key then return i end end
    end
    return nil
end

-- Pure: where it goes. plan: { { goal, point } } without it; me: where you stand; o = { far(a, b) -> yards, first (the step
-- asked to go first), picks ({ [key] = true }: your own), kept (it was the first step until now: true, or
-- the bank it was at), stays(best, cost) -> bool: does it stay first for these yards (P.StaysFirst), rest, lands(point) -> where a step there
-- puts you down }
-- -> the place in the plan it goes before, the bank, the yards it costs there; or nil
function BF.Place(plan, goal, me, o)
    local need = BF.NeededAt(plan, goal.key)
    if not need then return nil end
    local from = o.lands or from
    local low = 1
    for i = 1, need - 1 do
        local g = plan[i].goal
        -- (26.53.291) What takes you to the bank: the bank right after it, the one nearest to where you land. (The flight to Booty Bay
        -- was first, and the bank there 23 steps later.)
        if P.LeadsTo(g) == goal.key then
            local a, b, near = from(plan[i].point), plan[i + 1].point, nil
            for _, pt in ipairs(goal.points or NONE) do
                if pt.wx and pt.cont == a.cont and (not near or yards(a, pt) < yards(a, near)) then near = pt end
            end
            if near then
                local cost = o.far(a, near) + (b.cont == a.cont and o.far(near, b) - o.far(a, b) or 0)
                return i + 1, near, max(0, cost)
            end
        end
        -- Never before a crossing that comes first, nor before a step of your own choice.
        if g.provider == "crossing" or (o.picks and o.picks[g.key]) then low = i + 1 end
    end
    local banks = BF.Banks(goal, plan[need].point)
    if #banks == 0 then return nil end
    local sent = o.kept and low == 1 and type(o.kept) == "table" and o.kept or nil
    local function isSent(pt) return sent ~= nil and pt.cont == sent.cont and yards(pt, sent) <= BF.TOWN end
    if sent then   -- (the bank you were sent to stays in the running, however many are nearer to where its things are needed)
        local there, mine = false, nil
        for _, pt in ipairs(banks) do there = there or isSent(pt) end
        for _, pt in ipairs(goal.points or NONE) do if pt.wx and isSent(pt) then mine = mine or pt end end
        if mine and not there then banks[#banks + 1] = mine end
    end
    local best, list = huge, {}
    local start = max(low, need - BF.GAPS)
    for i = (o.kept and low == 1 and start > 1) and start - 1 or start, need do
        local at = i < start and 1 or i   -- (26.53.217: the one you were sent to stays in the running, however late it's needed)
        local a, b = at > 1 and plan[at - 1].point or me, plan[at].point
        if from(a).cont == b.cont then
            local straight = o.far(a, b)
            for k, bank in ipairs(banks) do
                if bank.cont == b.cont then
                    local cost = max(0, o.far(a, bank) + o.far(bank, b) - straight)
                    if at == 1 and o.first and need > 1 then cost = cost + BF.FIRST end
                    list[#list + 1] = { at = at, k = k, bank = bank, cost = cost }
                    best = min(best, cost)
                end
            end
        end
        if o.rest then o.rest() end
    end
    -- First until now: it stays, at the bank you were sent to, while that costs little or by the rule every first step has.
    if o.kept and low == 1 then
        local one, same
        for _, c in ipairs(list) do
            if c.at == 1 then
                if not one or c.cost < one.cost then one = c end
                if isSent(c.bank) and (not same or c.cost < same.cost) then same = c end
            end
        end
        one = same or one   -- (another bank is another step to be sent to: by the same margin)
        if one and (one.cost <= best + BF.MORE or o.stays and o.stays(best, one.cost)) then return 1, one.bank, one.cost end
    end
    -- Else the last place that's near enough the best, and there the bank nearest to the step.
    local won
    for _, c in ipairs(list) do
        if c.cost <= best + BF.MORE and (not won or c.at > won.at or (c.at == won.at and c.k < won.k)) then won = c end
    end
    if not won then return nil end
    return won.at, won.bank, won.cost
end

-- Pure: the plan with it put in; the yards of the steps round it are counted again.
function BF.Put(plan, at, goal, bank, me)
    table.insert(plan, at, { goal = goal, point = bank, leg = 0, cum = 0 })
    local cum = at > 1 and plan[at - 1].cum or 0
    for i = at, #plan do
        local e = plan[i]
        if i <= at + 1 then
            local a = i > 1 and from(plan[i - 1].point) or me
            e.leg = yards(a, e.point)
        end
        cum = cum + (e.leg or 0)
        e.cum = cum
    end
    return plan
end

-- Pure: the plan without these steps ({ [key] = ... }), its yards counted again.
function BF.Drop(plan, keys, me)
    local cum, i, gap = 0, 1, false
    while plan[i] do
        local e = plan[i]
        if keys[e.goal.key] then table.remove(plan, i); gap = true
        else
            local a = i > 1 and from(plan[i - 1].point) or me
            if gap and a.wx and e.point.wx then e.leg = yards(a, e.point) end
            cum, gap, i = cum + (e.leg or 0), false, i + 1
            e.cum = cum
        end
    end
    return plan
end

-- Which of these the plan is made without. One you picked, or were asked to do first, is a step like any other. -> { goal }, the rest
function BF.Take(goals, opts)
    local mine, rest
    for i, g in ipairs(goals) do
        local out = g.toHand and not (opts and (opts.first == g.key or (opts.picks and opts.picks[g.key]) or (opts.tour and opts.tour[g.key])))
        if out and not mine then
            mine, rest = {}, {}
            for k = 1, i - 1 do rest[k] = goals[k] end
        end
        if out then mine[#mine + 1] = g elseif mine then rest[#rest + 1] = g end
    end
    return mine, rest or goals
end

-------------------------------------------------------------------------------
-- What needs them waits for them
-------------------------------------------------------------------------------
local function needs(g, key)
    for _, dep in ipairs(g.deps or NONE) do if dep == key and not (g.softDeps and g.softDeps[dep]) then return true end end
    return false
end
-- Pure: this step and everything that can't be done before it: what waits for it, what waits for that, and the legs of a
-- trip there. Never a crossing: it's for more than one step. -> { [key] = the step it waits for }
function BF.Chain(goals, key)
    local out, again = {}, true
    while again do
        again = false
        for _, g in ipairs(goals) do
            if not out[g.key] and g.key ~= key and g.toCont == nil then
                local by = needs(g, key) and key or nil
                for _, dep in ipairs(by and NONE or g.deps or NONE) do
                    if out[dep] and not (g.softDeps and g.softDeps[dep]) then by = dep break end
                end
                by = by or (out[g.before or ""] and g.before) or (out[g.forStep or ""] and g.forStep) or nil
                if by then out[g.key] = by; again = true end
            end
        end
    end
    return out
end

-- (26.53.258) Pure: what's got only for those: a thing a quest needs first ("<quest>:item:<item>"), when all that needs it
-- waits. Got now it means the same long way twice: to a far zone for a skull, and there again once the pike is out of the bank.
-- free(key): is this one let go (yours, or the one you're on your way to)? -> { [key] = the step it's for }, or nil
function BF.Feed(goals, chain, free)
    local out
    for _, g in ipairs(goals) do
        if type(g.key) == "string" and g.key:find(":item:%d+$") and not chain[g.key] and not free(g.key) then
            local by, other
            for _, d in ipairs(goals) do
                if needs(d, g.key) then if chain[d.key] then by = by or d.key else other = true end end
            end
            if by and not other then out = out or {}; out[g.key] = by end
        end
    end
    return out
end

-- Pure: how far out of the way its nearest bank is, for a step at `to`: on the way there, or there and back.
-- far(a, b) -> yards -> yards (huge: no bank on that continent is known), the bank nearest to it
function BF.Detour(goal, me, to, far)
    local best, banks = huge, BF.Banks(goal, to)
    for _, pt in ipairs(goal.points or NONE) do   -- (the one you stand by, when it isn't among those)
        if pt.wx and pt.cont == me.cont and yards(me, pt) <= BF.WAY then banks[#banks + 1] = pt end
    end
    local straight = far(me, to)
    for _, pt in ipairs(banks) do
        -- (A way is never shorter than the straight line, so most banks are out without measuring it.)
        if yards(me, pt) + yards(pt, to) - straight < best or 2 * yards(pt, to) < best then
            local d = far(pt, to)
            best = min(best, 2 * d, max(0, far(me, pt) + d - straight))
        end
    end
    return best, banks[1]
end

-- Pure: is this one worth a trip by itself: a step with a place on this side that the route would go to?
local function real(g, cont)
    if g.optional or g.toCont ~= nil or g.before or g.forStep or g.anywhere or g.along or g.toHand or g.blockedBy then return false end
    for _, pt in ipairs(g.points or NONE) do if pt.wx and pt.cont == cont then return true end end
    return false
end

-- Pure: which of these bank steps are too far out of the way now, so that what needs their things waits.
-- mine: the bank steps; rest: the other steps; o = { far, picks ({ [key] = true }: your own), keep (the step first until now),
-- was = { [bank step] = true }: on the route until now, sent = { [bank step] = true }: you were sent there }
-- -> { [bank step's key] = { goal, chain, feed (BF.Feed), at = the nearest bank } }, or nil
function BF.Hold(mine, rest, me, o)
    local out, held
    for _, g in ipairs(mine) do
        local free = o.keep == g.key or (o.sent and o.sent[g.key]) or false
        local chain = not free and BF.Chain(rest, g.key) or NONE
        if o.picks then for key in pairs(chain) do free = free or o.picks[key] == true end end
        local best, near = huge, nil
        for _, d in ipairs(free and NONE or rest) do
            if chain[d.key] == g.key then
                local to, over
                for _, pt in ipairs(d.points or NONE) do
                    if pt.wx and pt.cont == me.cont then
                        if not to or yards(me, pt) < yards(me, to) then to = pt end
                    elseif pt.wx then over = true end
                end
                if to then
                    local cost, bank = BF.Detour(g, me, to, o.far)
                    if cost < best or not near then best, near = min(best, cost), bank or near end
                elseif over then free = true end   -- (across the sea: it's taken out over there)
            end
        end
        if not free and next(chain) and best > BF.WAY * (o.was and o.was[g.key] and BF.STAY or 1) then
            out, held = out or {}, held or {}
            local feed = BF.Feed(rest, chain, function(key) return o.keep == key or o.picks ~= nil and o.picks[key] == true end)
            out[g.key] = { goal = g, chain = chain, feed = feed, at = near }
            for key in pairs(chain) do held[key] = true end
            for key in pairs(feed or NONE) do held[key] = true end
        end
    end
    if not out then return nil end
    for _, g in ipairs(rest) do if not held[g.key] and real(g, me.cont) then return out end end
    return nil   -- (nothing else to do on this side: then it's worth the way)
end

-- Pure: where the route passes a bank, for a step whose things nothing on it needs yet. As BF.Place's -> place, bank, yards
function BF.Pass(plan, goal, me, o)
    local list = {}
    for at = 1, #plan + 1 do
        local a, b = at > 1 and from(plan[at - 1].point or NONE) or me, plan[at] and plan[at].point
        local mine = b and ((o.picks and o.picks[plan[at].goal.key]) or (at == 1 and o.first))   -- (never before what was asked first)
        if not mine and a.wx and (not b or b.wx and b.cont == a.cont) then
            for _, bank in ipairs(goal.points or NONE) do
                if bank.wx and bank.cont == a.cont then
                    local cost = yards(a, bank) + (b and yards(bank, b) - yards(a, b) or 0)
                    if cost <= BF.WAY then list[#list + 1] = { at = at, bank = bank, cost = cost } end
                end
            end
        end
    end
    table.sort(list, function(x, y)
        if x.cost ~= y.cost then return x.cost < y.cost end
        if x.at ~= y.at then return x.at > y.at end
        return tostring(x.bank.npc or x.bank.x) < tostring(y.bank.npc or y.bank.x)
    end)
    local won
    for i = 1, min(#list, BF.TRIES) do
        local c = list[i]
        local a, b = c.at > 1 and plan[c.at - 1].point or me, plan[c.at] and plan[c.at].point
        c.cost = max(0, o.far(a, c.bank) + (b and o.far(c.bank, b) - o.far(a, b) or 0))
        if c.cost <= BF.WAY and (not won or c.cost < won.cost) then won = c end
        if o.rest then o.rest() end
    end
    if won then return won.at, won.bank, won.cost end
    return nil
end

-- Pure: why it waits, in words. off: the reason as the plan keeps it: { wait = true, n = how many kinds of thing, at = the
-- nearest bank's town, on = the bank step is on the route }
function BF.WaitWords(off)
    local s = ((off.n or 1) > 1 and "its items are" or "its item is") .. " in your bank"
    if off.on then return s .. ": it comes once you've taken " .. ((off.n or 1) > 1 and "them" or "it") .. " out" end
    return s .. (off.at and (": " .. off.at .. " is the nearest") or "")
end
-- Is this step waiting for its things, by the route as it is? -> the words, or nil
function BF.WaitWhy(key)
    local left = ns.nav and ns.nav.plan and ns.nav.plan.left
    local off = left and left[key]
    return off and off.code == "bank" and off.wait and BF.WaitWords(off) or nil
end

-- Pure: a cut of the steps that kept one and not the step at the bank before it: that one is kept too. (Auto judged a bank
-- step by the zone the bank is in, a zone's tick does, and the hand-in went on without it as if it were ready.)
function BF.Bring(list, all)
    local on, missing
    for _, g in ipairs(all or NONE) do
        if g.toHand then
            if not on then
                on = {}
                for _, k in ipairs(list) do on[k.key] = true end
            end
            if not on[g.key] then missing = missing or {}; missing[#missing + 1] = g end
        end
    end
    local out = list
    for _, b in ipairs(missing or NONE) do
        for _, g in ipairs(list) do
            if needs(g, b.key) then
                if out == list then out = {} for i, k in ipairs(list) do out[i] = k end end
                out[#out + 1] = b
                break
            end
        end
    end
    return out
end
-- Pure: is the bank all that's left before this step? (To whoever weighs it, it's as good as ready.)
function BF.Ready(g, byKey)
    for _, dep in ipairs(g.deps or NONE) do if not (byKey[dep] and byKey[dep].toHand) then return false end end
    return #(g.deps or NONE) > 0
end

-- Pure: what became of the step that was first until now, when the keep-first rule had nothing to weigh. last: the rows of BF.last
-- -> as P.keepWhy
function BF.KeptWhy(key, out, last)
    if out[1] and out[1].goal.key == key then return { key = key, code = "first" } end
    local row
    for _, r in ipairs(last) do if r.key == key then row = r end end
    local text = "no bank is near enough on the way"
    if row and row.at then text = string.format("it can't go before the steps in front of it: it comes as step %d", row.at)
    elseif not (row and row.waits) and not BF.NeededAt(out, key) then text = "nothing on the route needs its things now" end
    return { key = key, code = "bank", text = text }
end

-- Of these ({ [bank step] = ... }), the ones there's still a step for. Just after a load, all: the game says what's in your bank, and
-- your quests, a little late, so what isn't there yet isn't done.
function BF.Still(list, goals)
    if BF.loadedAt and GetTime() - BF.loadedAt <= ns.loginPromise.WAIT then return list end
    local out = {}
    for _, g in ipairs(goals) do if g.toHand then out[g.key] = list[g.key] end end
    return out
end

BF.last = {}      -- what the last plan did with each (the diagnostics)
BF.on = {}        -- { [bank step] = true }: on the route, or what needs it is
BF.sent = {}      -- { [bank step] = the bank's spot }: it has led the route: you were sent there, and that holds until it's done
BF.waiting = {}   -- { [step] = true }: waits for its things (FinishZone.lua: it's nothing you can do in its zone)
local plan = P.Plan
function P.Plan(self, me, goals, opts)
    local mine, rest = nil, nil
    if me and me.wx and goals then mine, rest = BF.Take(goals, opts) end
    if not mine then
        if opts and opts.main and me and me.wx and goals then BF.sent, BF.on = BF.Still(BF.sent, goals), BF.Still(BF.on, goals) end
        return plan(self, me, goals, opts)
    end
    local o, kept = {}, nil
    for k, v in pairs(opts or NONE) do o[k] = v end
    local function way(a, b) return P._Far(a, b, o) end
    local hold = BF.Hold(mine, rest, me, { far = way, picks = o.picks, keep = o.keep or o.keepElse, was = BF.on, sent = BF.sent })
    local off, lost = {}, nil   -- what waits, by key; of those, the one that was first
    for _, h in pairs(hold or NONE) do
        for key, by in pairs(h.chain) do off[key] = { by = by, h = h } end
        for key, by in pairs(h.feed or NONE) do off[key] = { by = by, h = h, feed = true } end
    end
    if hold then
        local go = {}
        for _, g in ipairs(rest) do if not off[g.key] then go[#go + 1] = g end end
        rest = go
        -- (Asked first by a rule of Flow's, never by you: urgent, beside you, arrived at. It waits like any other.)
        lost = o.first and off[o.first] and o.first or nil
        if lost then o.first, o.after = nil, nil end
        if o.after and off[o.after] then o.after = nil end
        if o.keep and off[o.keep] then lost, o.keep, o.keepCostly = lost or o.keep, nil, nil end
        if o.keepElse and off[o.keepElse] then o.keepElse = nil end
    end
    for _, g in ipairs(mine) do
        if o.keep == g.key then
            -- (Its margin and the settling of what would take its place are asked here, P.StaysFirst, not in the plan made without it.)
            kept, o.keep, o.keepCostly, o.challenger = g.key, nil, nil, nil
        end
        if o.keepElse == g.key then o.keepElse = nil end
    end
    -- (No pcall round it: a plan made over frames stands still in there, PlanJob.lua.)
    local out = plan(self, me, rest, o)
    if not out then
        -- (Nothing else to plan: no step waits for them, or it can't be reached.)
        return nil
    end
    out.left = out.left or {}
    local last = {}
    local ask = { far = way, first = o.first, picks = o.picks, rest = o.due and function() P.Rest(o) end or nil }
    for _, g in ipairs(mine) do
        ask.kept, ask.stays = false, nil
        if kept == g.key then
            ask.kept = type(BF.sent[g.key]) == "table" and BF.sent[g.key] or true
            ask.stays = function(best, cost) return P.StaysFirst(opts, out, g, best, cost) end
        end
        local h = hold and hold[g.key]
        local at, bank, cost = (h and BF.Pass or BF.Place)(out, g, me, ask)
        -- No bank for it after all, and what needs it is on this side: off, like the rest.
        local need = not at and not h and BF.NeededAt(out, g.key)
        if need and out[need].point.cont == me.cont then
            h = { goal = g, chain = BF.Chain(rest, g.key) }
            for key, by in pairs(h.chain) do off[key] = { by = by, h = h } end
            BF.Drop(out, h.chain, me)
        end
        if at then BF.Put(out, at, g, bank, me) end
        local near = h and h.at and ns.questBags.MapName(h.at.map) or nil
        if h then h.on, h.near = at ~= nil, near end
        if not at then out.left[g.key] = { code = "bank", step = h ~= nil, at = near } end
        last[#last + 1] = { key = g.key, at = at, bank = bank, cost = cost, kept = kept == g.key, waits = h ~= nil, near = near }
    end
    for key, e in pairs(off) do
        if e.feed then out.left[key] = { code = "feeds", key = e.by }
        elseif e.h.chain[e.by] then out.left[key] = { code = "after", key = e.by }
        else
            local n = 0
            for _ in pairs(e.h.goal.fetch or NONE) do n = n + 1 end
            out.left[key] = { code = "bank", wait = true, n = n, at = e.h.near, on = e.h.on or nil }
        end
    end
    if lost then
        local why = out.left[lost]
        local text = why.code == "bank" and BF.WaitWords(why) or why.code == "feeds" and "what it's for needs something from your bank"
            or "what it waits for needs something from your bank"
        if opts.first == lost then P.firstRefused = { key = lost, at = GetTime and GetTime() or 0 } end
        if opts.keep == lost then P.keepWhy = { key = lost, code = "waits", text = text } end
    end
    if kept and P.keepWhy == nil then
        P.keepWhy = BF.KeptWhy(kept, out, last)
        if opts.challenger then pcall(opts.challenger, nil) end   -- (nothing was weighed: the settling starts again)
    end
    if opts and opts.main then
        BF.last, BF.on, BF.waiting = last, {}, {}
        for key in pairs(off) do BF.waiting[key] = true end
        local lead, sent = out[1] and out[1].goal, {}
        local to = lead and (P.LeadsTo(lead) or lead.key)
        for _, r in ipairs(last) do
            BF.on[r.key] = (r.at or not r.waits) and true or nil
            sent[r.key] = to == r.key and r.bank and { cont = r.bank.cont, wx = r.bank.wx, wy = r.bank.wy } or BF.sent[r.key]
        end
        for key, spot in pairs(BF.Still(BF.sent, goals)) do sent[key] = sent[key] or spot end
        BF.sent = sent
    end
    return out
end

-------------------------------------------------------------------------------
-- Now, or not yet, or never
-------------------------------------------------------------------------------
-- Pure: is it time to take them out? route: the plan; key: the step's; here: the bank you're at (nil: at none);
-- same(a, b) -> are two spots in one town
function BF.DueIn(route, key, here, same)
    for i, e in ipairs(route or NONE) do
        if e.goal.key == key then
            if here and not same(here, e.point) then return false end
            for k = 1, i - 1 do if not same(route[k].point, e.point) then return false end end
            return true
        end
    end
    return false
end
function BF.Due(key)
    local N = ns.nav
    if not (N and N.plan) then return true end   -- (no route yet: as if it were)
    return BF.DueIn(N.plan, key, ns.banker.AtBank() and N:PlayerPos() or nil, ns.trainStop.Same)
end

local function keyOf(quest) return tostring(quest) .. ":bank" end
-- Did you skip taking this quest's things out?
function BF.Skipped(quest)
    local hidden = ns.db and ns.db.nav and ns.db.nav.hidden
    return quest ~= nil and hidden ~= nil and hidden[keyOf(quest)] ~= nil
end
-- What Flow asks of a quest's things in your bank now: "skip" | "later" | "due", or nil (it has no such step).
function BF.Stand(quest)
    if BF.Skipped(quest) then return "skip" end
    local key = keyOf(quest)
    for _, g in ipairs(ns.nav and ns.nav:Goals() or NONE) do
        if g.key == key then return BF.Due(key) and "due" or "later" end
    end
    -- (All that's left is in the bank, and a route of your own choice has no step for it.)
    local at = ns.questHeld.At(quest)
    return (at == "bank" or at == "both") and "later" or nil
end
-- Why a thing of this quest stays in the bank now, in words; nil: nothing holds it there.
function BF.StayWhy(quest)
    local how = BF.Stand(quest)
    return (how == "skip" and BF.SKIPPED) or (how == "later" and BF.LATER) or nil
end
-- The route's steps whose things come out at this bank (Banker.lua RouteFetch).
function BF.Now(goals)
    local out = {}
    for _, g in ipairs(goals or NONE) do
        if not g.toHand or BF.Due(g.key) then out[#out + 1] = g end
    end
    return out
end

-------------------------------------------------------------------------------
-- Flow Quest Log: finished and waiting, and the way to bring the step back
-------------------------------------------------------------------------------
BF.BACK = "Take its things out of the bank again"
function BF.MenuItem(quest, after)
    if not BF.Skipped(quest) then return nil end
    return { text = BF.BACK, tip = "You skipped that step. This clears the skip: it comes up when your route is about to go there.", bank = true,
        func = function()
            ns.nav:Unhide(keyOf(quest))
            if after then after() end
        end }
end

-- The diagnostics (with "--- zones").
function BF.Lines()
    local out = {}
    for _, r in ipairs(BF.last) do
        out[#out + 1] = string.format("    %s: %s", r.key, r.at and string.format("step %d, at %s, %d yd out of the way%s", r.at,
            tostring(r.bank.npc or ns.questBags.MapName(r.bank.map) or "a bank"), floor(r.cost + 0.5), r.kept and " (it was first)" or "")
            or r.waits and string.format("waits: no bank within %d yd of the way (the nearest: %s)", BF.WAY, tostring(r.near))
            or "not on the route: nothing on it needs its things yet")
    end
    for key in pairs(BF.waiting) do out[#out + 1] = "    " .. tostring(key) .. ": " .. (BF.WaitWhy(key) or "waits for a step that does") end
    for key in pairs(ns.db.nav.hidden or NONE) do
        if tostring(key):find("^%d+:bank$") then out[#out + 1] = "    " .. key .. ": skipped by you" end
    end
    if #out > 0 then table.insert(out, 1, "  quest things to take out of the bank:") end
    return out
end
-- (26.53.291) Where you were sent, over a logout and a /reload. Lost, the bank step you were on your way to was weighed as a new one.
function BF.Save(nav) nav.bankSent, nav.bankOn = BF.sent, BF.on end
function BF.Load(nav)
    BF.sent, BF.on, BF.loadedAt = nav.bankSent or {}, nav.bankOn or {}, GetTime()
end
ns:On("PLAYER_LOGOUT", function() if ns.db and ns.db.nav then BF.Save(ns.db.nav) end end)
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    BF.Load(saved.nav)
end)
ns:PerCharacter("nav.bankSent")
ns:PerCharacter("nav.bankOn")
ns:Register("testAside", "quest things in the bank", { of = function() return BF end, empty = { "last", "on", "sent", "waiting" }, none = { "loadedAt" } })
