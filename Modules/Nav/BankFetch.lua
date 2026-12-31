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
--   * Skipped is skipped (BF.Stand): the step, Withdraw, the tidy list and Flow Quest Log all go by the one skip.
--     The quest reads as finished and waiting, and its right-click menu there brings the step back (BF.MenuItem).
--
-- Such a step carries goal.toHand (Goals.lua makes it). A bank step for a craft or a crate doesn't: nothing here changes those.
-------------------------------------------------------------------------------

local _, ns = ...
local BF = {}
ns.bankFetch = BF
local P = ns.planner

BF.MORE = 400        -- yards a later bank may cost over the cheapest, and what the bank you're sent to now is kept for
BF.FIRST = 1000      -- a step asked to go first keeps its place unless the bank after it costs this many yards more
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
-- asked to go first), picks ({ [key] = true }: your own), kept (it was the first step until now), rest }
-- -> the place in the plan it goes before, the bank, the yards it costs there; or nil
function BF.Place(plan, goal, me, o)
    local need = BF.NeededAt(plan, goal.key)
    if not need then return nil end
    local low = 1
    for i = 1, need - 1 do
        local g = plan[i].goal
        -- Never before a crossing that comes first, nor before a step of your own choice.
        if g.provider == "crossing" or (o.picks and o.picks[g.key]) then low = i + 1 end
    end
    local banks = BF.Banks(goal, plan[need].point)
    if #banks == 0 then return nil end
    local best, list = huge, {}
    for at = max(low, need - BF.GAPS), need do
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
    -- The bank you were sent to until now, while it's near enough the best; else the last place that is, and there the
    -- bank nearest to the step.
    local won
    for _, c in ipairs(list) do
        if c.cost <= best + BF.MORE then
            if o.kept and c.at == 1 then
                if not (won and won.at == 1) or c.cost < won.cost then won = c end
            elseif not (won and o.kept and won.at == 1) and (not won or c.at > won.at or (c.at == won.at and c.k < won.k)) then won = c end
        end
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

BF.last = {}   -- what the last plan did with each (the diagnostics)
local plan = P.Plan
function P.Plan(self, me, goals, opts)
    local mine, rest = nil, nil
    if me and me.wx and goals then mine, rest = BF.Take(goals, opts) end
    if not mine then return plan(self, me, goals, opts) end
    local o, kept = {}, nil
    for k, v in pairs(opts or NONE) do o[k] = v end
    for _, g in ipairs(mine) do
        if o.keep == g.key then kept, o.keep, o.keepCostly = g.key, nil, nil end
        if o.keepElse == g.key then o.keepElse = nil end
    end
    -- (No pcall round it: a plan made over frames stands still in there, PlanJob.lua.)
    local out = plan(self, me, rest, o)
    if not out then
        -- (Nothing else to plan: no step waits for them, or it can't be reached.)
        return nil
    end
    local last = {}
    for _, g in ipairs(mine) do
        local at, bank, cost = BF.Place(out, g, me, { far = function(a, b) return P._Far(a, b, o) end, first = o.first, picks = o.picks, kept = kept == g.key,
            rest = o.due and function() P.Rest(o) end or nil })
        if at then BF.Put(out, at, g, bank, me)
        elseif out.left then out.left[g.key] = { code = "bank" } end
        last[#last + 1] = { key = g.key, at = at, bank = bank, cost = cost, kept = kept == g.key }
    end
    if kept and P.keepWhy == nil then
        local first = out[1] and out[1].goal.key == kept
        P.keepWhy = { key = kept, code = first and "first" or "bank", text = not first and "another bank on the way is nearer to where its things are needed" or nil }
    end
    if opts and opts.main then BF.last = last end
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

ns:OnLoad(function()
    local QR = ns.questReview
    local items = QR.RowItems
    function QR.RowItems(row)
        local out = items(row)
        local back = row and row.inLog and BF.MenuItem(row.id)
        if back then table.insert(out, 2, back) end
        return out
    end
    local verdict = QR.FinishedVerdict
    function QR.FinishedVerdict(i)
        local word, why = verdict(i)
        if i.had and BF.Skipped(i.id) then why = why .. "; " .. BF.SKIPPED .. " (right-click: bring that back)" end
        return word, why
    end
end)

-- The diagnostics (with "--- zones").
function BF.Lines()
    local out = {}
    for _, r in ipairs(BF.last) do
        out[#out + 1] = string.format("    %s: %s", r.key, r.at and string.format("step %d, at %s, %d yd out of the way%s", r.at,
            tostring(r.bank.npc or ns.questBags.MapName(r.bank.map) or "a bank"), floor(r.cost + 0.5), r.kept and " (it was first)" or "")
            or "not on the route: nothing on it needs its things yet")
    end
    for key in pairs(ns.db.nav.hidden or NONE) do
        if tostring(key):find("^%d+:bank$") then out[#out + 1] = "    " .. key .. ": skipped by you" end
    end
    if #out > 0 then table.insert(out, 1, "  quest things to take out of the bank:") end
    return out
end
ns:Register("testAside", "quest things in the bank", { of = function() return BF end, empty = { "last" } })
