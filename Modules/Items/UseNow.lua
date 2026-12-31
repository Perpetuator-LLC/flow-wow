-------------------------------------------------------------------------------
-- Flow - Items/UseNow.lua
-- What in your bags you should read or use now: Flow's (o) on a bag slot (26.53.109).
--
-- "Read expert fishing worked well, the book should have the flow target on it in my bags, many items do, for some
-- reason the fishing book did not." The (o) went by one thing: the item named by the step that is first. The book's step
-- named none, and a book or a recipe whose step was second, or kept beside the route, had no mark either.
--
-- One answer now, UN.For(id, verdict), for the mark, the tooltip's line and Flow Banker (none of these is put away):
--   "step"    the step you're on uses it (goal.useItem)
--   "route"   a step further on, or beside the route, uses it, and it can be done where you stand
--   "learn"   it teaches you something you can learn right now (Actions.lua X.Learnables: not what you know already,
--             nor what your skill is too low for), unless you chose to sell it or put it in the bank
-- Not what is only kept, nor food and potions, nor what is used at a place: a quest's item (its own button and the Flow
-- key's quest:item have that) and your hearthstone (the travel icon).
--
-- A step that has you use, read or open something out of your bags says which: useItem = itemID. One that is locked only
-- because it has no place on the map, being done in your bags, says inBags = true as well.
-------------------------------------------------------------------------------

local _, ns = ...
local UN = {}
ns.useNow = UN

-- Pure: may this step be done now, where you stand? pending(key): is that step still to do?; near(goal): are you at it?
function UN.Doable(g, pending, near)
    if g.blockedBy and not g.inBags then return false end
    for _, k in ipairs(g.deps or {}) do if pending(k) then return false end end
    return (g.anywhere or g.inBags or near(g)) and true or false
end

-- Pure: { [itemID] = { why = "step" | "route" | "learn", goal, name } }.
--   o.current: the step you're on; o.lists: lists of steps; o.learn: X.Learnables' list; o.count(id): how many in your bags;
--   o.near(goal): are you at that step?
function UN.Of(o)
    local out = {}
    local function put(id, e) if id and not out[id] and (o.count(id) or 0) > 0 then out[id] = e end end
    local c = o.current
    if c and c.useItem then put(c.useItem, { why = "step", goal = c }) end
    local keys
    local function pending(k)
        if not keys then
            keys = {}
            for _, l in ipairs(o.lists) do for _, g in ipairs(l) do if g.key then keys[g.key] = true end end end
        end
        return keys[k] == true
    end
    for _, l in ipairs(o.lists) do
        for _, g in ipairs(l) do
            if g.useItem and UN.Doable(g, pending, o.near) then put(g.useItem, { why = "route", goal = g }) end
        end
    end
    for _, e in ipairs(o.learn or {}) do put(e.id, { why = "learn", name = e.name }) end
    return out
end

-- Pure: the answer for one item, or nil. set: UN.Of's; v: Flow's verdict on it (nil: not asked); banked: Flow Banker lists
-- it all the same, which is your own choice for it. What teaches something and is yours to sell or bank keeps that mark.
function UN.Pick(set, id, v, banked)
    local e = id and set[id] or nil
    if e and e.why == "learn" and (banked or v and (v.action ~= "keep" or v.destroy)) then return nil end
    return e
end

-- The set as it is now, worked out once a frame. (In a fight no tooltip is read: what was known before it stands.)
function UN.Now()
    local now = GetTime()
    if UN.set and UN.at == now then return UN.set end
    local N, X = ns.nav, ns.actions
    local p
    UN.set = UN.Of({
        current = N.current and N.current.goal,
        -- (A skipped step isn't in these: you put it away.)
        lists = { N:Goals() or {}, N.profGoals or {}, N.blockedGoals or {} },
        learn = X.Learnables(InCombatLockdown() and true or false),
        count = ns.api.Count,
        near = function(g)
            p = p or N:PlayerPos()
            return X.AtStep(g, p)
        end,
    })
    UN.at = now
    return UN.set
end
function UN.Forget() UN.set, UN.at = nil, nil end
ns:Register("testAside", "to use now", { of = function() return UN end, none = { "set", "at" } })

-- For the mark, the tooltip and Flow Banker.
function UN.For(id, v)
    local B = ns.bagIcons
    return UN.Pick(UN.Now(), id, v, B.bankSet[id])
end

-- Which items have it, as one string: another one means the slots are painted again (BagIcons.lua's tick).
function UN.Sig()
    local ids = {}
    for id in pairs(UN.Now()) do ids[#ids + 1] = id end
    table.sort(ids)
    return table.concat(ids, ",")
end

-- Pure: the tooltip's line, or nil when Flow's own line says it already. reason: the verdict's
function UN.TipWords(e, reason)
    if not e or (type(reason) == "string" and reason:find("right-click it", 1, true)) then return nil end
    if e.why == "learn" then return "Use it now: right-click it to learn what it teaches." end
    return "Use it now, for your step: " .. tostring(e.goal.text or e.goal.title or "a step on your route")
end

-- The diagnostics ("--- use now"): what has the (o) and why, and what teaches something and hasn't.
local WHY = { step = "the step you're on", route = "a step you can do where you stand", learn = "you can learn it now" }
function UN.Lines()
    local function name(id) return tostring(ns.api.ItemInfo(id) or "item") .. " [" .. id .. "]" end
    local has, hasnt, seen = {}, {}, {}
    local set = UN.Now()
    for id, e in pairs(set) do
        seen[id] = true
        local on = UN.For(id, select(2, pcall(ns.disposition.DecideId, ns.disposition, id)))
        local l = on and has or hasnt
        l[#l + 1] = name(id) .. " (" .. (on and WHY[e.why] .. (e.goal and ": " .. tostring(e.goal.key) or "") or "yours to sell or bank") .. ")"
    end
    for id, why in pairs(ns.actions.notNow) do
        if not seen[id] and (ns.api.Count(id) or 0) > 0 then hasnt[#hasnt + 1] = name(id) .. " (" .. why .. ")" end
    end
    table.sort(has)
    table.sort(hasnt)
    return { string.format("  the (o) in your bags now: %s; teaches something, no (o): %s", #has > 0 and table.concat(has, ", ") or "nothing",
        #hasnt > 0 and table.concat(hasnt, ", ") or "nothing") }
end
