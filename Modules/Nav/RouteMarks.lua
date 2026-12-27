-------------------------------------------------------------------------------
-- Flow - Nav/RouteMarks.lua
-- Whose nameplate wears Flow's (o): kept the same as the route, always (26.52.102).
--
-- "I just got all of the axe throwers that I needed, and normally ... the purple dot or target above their
-- nameplate ... will disappear because you're done with them. The count went away, but the target is still there."
--
-- The names were handed to QuestMarks.lua only when the arrow's step or the NUMBER of steps changed. A step done as
-- another came on kept both the same, and a fight holds the route's refresh for up to 20 seconds. So now:
--   * RM.Check, asked by every arrow update, looks at what the names come from (the plan, the arrow's step and its
--     row): three comparisons, no tables. Only when one is another does it gather the names, and only when the names
--     or their steps differ are the nameplates drawn again.
--   * Each name goes with the steps it's for. A mob you can attack whose steps are all done by the quest log's own
--     word loses the (o) at once, whatever the route still says (ns.questMarks.Needed).
-------------------------------------------------------------------------------

local _, ns = ...
local RM = {}
ns.routeMarks = RM

RM.NEXT = 5   -- steps after the arrow's whose people get the small (o)

-- Pure: who gets it, and for which steps.
-- o: { plan, choice (the arrow's: goal, fold), fold (the plan's rows: Areas.lua), here(i) -> is step i by the first one }
-- -> { [lower name] = { rank = "current" | "here" | "next", keys = { step keys } } }, and the same as one string
function RM.Names(o)
    local out, order = {}, {}
    local function add(goal, rank)
        for _, name in ipairs(goal and goal.npcs or {}) do
            local l = tostring(name):lower()
            local e = out[l]
            if not e then e = { rank = rank, keys = {} }; out[l] = e; order[#order + 1] = l end
            local had = false
            for _, k in ipairs(e.keys) do had = had or k == goal.key end
            if not had then e.keys[#e.keys + 1] = goal.key end
        end
    end
    local plan, choice = o.plan or {}, o.choice
    local key = choice and choice.goal and choice.goal.key
    -- (The strongest first: a name keeps the rank it got first.)
    if choice then for _, g in ipairs(choice.fold or { choice.goal }) do add(g, "current") end end
    if key and plan[1] and plan[1].goal.key == key then
        for i, s in ipairs(plan) do
            if o.here(i) then
                for _, g in ipairs(o.fold and o.fold.members[o.fold.leadOf[i]] or { s.goal }) do add(g, "here") end
            end
        end
    end
    local taken = 0
    for _, s in ipairs(plan) do
        if s.goal and s.goal.key ~= key then
            -- (Every step that wants a name is kept with it, also those too far on to mark: one still open keeps its mark.)
            taken = taken + 1
            if taken <= RM.NEXT then add(s.goal, "next")
            else
                for _, name in ipairs(s.goal.npcs or {}) do
                    local e = out[tostring(name):lower()]
                    if e then e.keys[#e.keys + 1] = s.goal.key end
                end
            end
        end
    end
    local parts = {}
    for i, l in ipairs(order) do parts[i] = l .. "=" .. out[l].rank .. ":" .. table.concat(out[l].keys, "+") end
    return out, table.concat(parts, "|")
end

local seen = {}
-- Every arrow update. choice: the arrow's step (N.current; nil: none). -> true when the marks changed
function RM.Check(choice)
    local N, QM = ns.nav, ns.questMarks
    local plan, goal, row = N.plan, choice and choice.goal or nil, choice and choice.fold or nil
    if seen.plan == plan and seen.goal == goal and seen.row == row and seen.set == QM.routeSets then return false end
    local ours = seen.set == QM.routeSets
    local fold = plan and ns.areas and ns.areas.FoldOf and ns.areas.FoldOf(plan) or nil
    local names, sig = RM.Names({ plan = plan, choice = choice, fold = fold, here = function(i) return N.IsHere(plan, i, nil) end })
    seen.plan, seen.goal, seen.row = plan, goal, row
    if ours and sig == seen.sig then return false end
    seen.sig = sig
    QM.SetRouteNames(names)
    seen.set = QM.routeSets
    return true
end
-- No arrow at all (/flow nav off): nothing follows the route, so nothing is marked for it.
function RM.Clear()
    if seen.sig == "" and seen.set == ns.questMarks.routeSets then return end
    seen.plan, seen.goal, seen.row, seen.sig = nil, nil, nil, ""
    ns.questMarks.SetRouteNames({})
    seen.set = ns.questMarks.routeSets
end
