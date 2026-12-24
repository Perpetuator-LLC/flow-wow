-------------------------------------------------------------------------------
-- Flow - Items/RouteKeep.lua
-- What the route had you make or buy is kept while it's still of use (26.52.4).
--
-- "flow seller just sold my brilliant smallfish it told me to build for the XP bonus!?" Get my XP bonuses
-- had the player cook a Brilliant Smallfish for Well Fed, the Eat button offered it, and then the rule for
-- food too weak for your level (Disposition.lua weakConsumable: food for level 5 at level 36) sold it: no
-- rule knew the route wanted it. The same gap was open for anything a step brings into your bags: the
-- food a quest or crafting plan had you buy, a dish a step had you cook.
--
-- One registry kind, `routeKeep`: a part of Flow that has you make or buy something says what it wants kept,
--   ns:Register("routeKeep", key, { wants = function() return { { id = itemID, count = n, reason = "..." }, ... } end })
-- and one disposition rule ("routeKeep", order 1.3: after your own choice and /flow goal, before every
-- rule that sells) keeps that many, counted in bag order; a stack that crosses the count stays whole (a
-- verdict never splits a stack) and what's over it follows the usual rules. Your own "sell" choice (order
-- 0.5) still wins.
--
-- A route step says what it brings with `goal.keeps = { id, count, reason }` (XpBonuses' cook and buy steps,
-- QuestBuy's and CraftPlan's buy steps). While it's on the route its item is kept, and Flow remembers it
-- (per character, ns.db.routeKeep.made) for RK.HOLD after it leaves the route, so what a step has just made
-- isn't sold the moment the step is done; once none is left in your bags, or the time is up, it's forgotten.
-------------------------------------------------------------------------------

local _, ns = ...
local D = ns.disposition
if not D then return end
local RK = {}
ns.routeKeep = RK

RK.HOLD = 3 * 3600   -- seconds a step's item is kept after the step leaves the route
RK.FOOD = 20         -- the Well Fed food Flow picks (BuffItems, XpBonuses): kept up to a stack of 20

ns:OnLoad(function(saved)
    saved.routeKeep = saved.routeKeep or {}
    saved.routeKeep.made = saved.routeKeep.made or {}
end)
ns:PerCharacter("routeKeep")

local function isCount(n) return type(n) == "number" and n == n and n >= 1 and n < math.huge end

-- Pure: lists of wants ({ { id, count, reason } }) -> { [id] = { n, reason } }: the largest count asked for
-- an item (two parts of Flow wanting the same dish want the one stack, not two).
function RK.Merge(lists)
    local out = {}
    for _, list in ipairs(lists or {}) do
        for _, w in ipairs(type(list) == "table" and list or {}) do
            if type(w) == "table" and type(w.id) == "number" and isCount(w.count) then
                local n = math.floor(w.count)
                local have = out[w.id]
                if not have or n > have.n then out[w.id] = { n = n, reason = w.reason or "Flow's route wants it" } end
            end
        end
    end
    return out
end

-- Pure: is the stack at `index` of `stacks` (counts, in bag order) one of the kept ones? The kept count
-- covers the first stacks; the stack that crosses it stays whole.
function RK.Covers(stacks, index, want)
    if not (type(stacks) == "table" and type(index) == "number" and stacks[index]) then return nil end
    local seen = 0
    for k = 1, index - 1 do seen = seen + (tonumber(stacks[k]) or 1) end
    return seen < (want or 0)
end

-- Pure: the remembered steps' items brought up to date.
--   made: { [id] = { n, reason, at } } (changed in place); goals: the route's steps (those with `keeps`);
--   now: time(); bags(id) -> how many you carry (nil: can't tell).
-- A step on the route sets its item (the larger count, the time now). One no longer on the route is kept
-- until RK.HOLD has passed, or your bags hold none of it (eaten, used, banked, handed in).
function RK.Remember(made, goals, now, bags)
    local onRoute = {}
    for _, g in ipairs(goals or {}) do
        local k = type(g) == "table" and g.keeps or nil
        if type(k) == "table" and type(k.id) == "number" and isCount(k.count) then
            onRoute[k.id] = true
            local e = made[k.id]
            local n = math.floor(k.count)
            if e and e.at and now - e.at < RK.HOLD and (e.n or 0) > n then n = e.n end
            made[k.id] = { n = n, reason = k.reason or (e and e.reason) or "a step of your route made or bought it", at = now }
        end
    end
    for id, e in pairs(made) do
        if not onRoute[id] then
            local held = bags and bags(id)
            if type(e) ~= "table" or not e.at or now - e.at >= RK.HOLD or held == 0 then made[id] = nil end
        end
    end
    return made
end

-- Pure: the remembered items as wants.
function RK.MadeWants(made)
    local out = {}
    for id, e in pairs(made or {}) do
        if type(e) == "table" and isCount(e.n) then out[#out + 1] = { id = id, count = e.n, reason = e.reason } end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- Pure: the words of a kept verdict.
function RK.Text(reason, n)
    return string.format("%s (Flow keeps %d)", tostring(reason or "Flow's route wants it"), n or 0)
end

-- Pure: the verdict for one item.
--   i: the disposition item ({ id, away }); wants: RK.Merge's table; covered: RK.Covers' answer for its slot
--   (nil: can't tell, kept); bags: how many you carry (for an item in your bank).
function RK.Verdict(i, wants, covered, bags)
    local w = type(i) == "table" and i.id and wants and wants[i.id]
    if not w then return nil end
    local v = { action = "keep", reason = RK.Text(w.reason, w.n), routeKeep = true, keepCount = w.n }
    if i.away then
        -- In your bank: kept while your bags hold fewer than it wants (the food is wanted on you).
        if bags == nil or bags < w.n then return v end
        return nil
    end
    if covered == false then return nil end
    return v
end

-------------------------------------------------------------------------------
-- The live side
-------------------------------------------------------------------------------

local function bagsOf(id)
    local A = ns.api
    if not (A and A.Count) then return nil end
    local ok, n = pcall(A.Count, id)
    return ok and type(n) == "number" and n or nil
end
RK.Bags = bagsOf

-- The route's steps that carry `keeps` right now.
function RK.RouteGoals()
    local N = ns.nav
    local ok, goals = pcall(function() return N and N.Goals and N:Goals() end)
    return ok and type(goals) == "table" and goals or {}
end

-- The steps' own registration: what route steps brought (on the route, or remembered).
ns:Register("routeKeep", "steps", { wants = function()
    local saved = ns.db and ns.db.routeKeep
    if not saved then return nil end
    saved.made = saved.made or {}
    RK.Remember(saved.made, RK.RouteGoals(), time(), bagsOf)
    return RK.MadeWants(saved.made)
end })

-- Every source's wants, merged; asked again at most every RK.CACHE seconds (the verdicts ask per slot).
RK.CACHE = 2
local memo, memoAt, memoGen = nil, -100, -1
RK.lastErr = nil
function RK.Wants(fresh)
    local now = GetTime and GetTime() or 0
    if not fresh and memo and now - memoAt < RK.CACHE and memoGen == D.gen then return memo end
    local lists = {}
    for key, src in ns:Each("routeKeep") do
        if type(src) == "table" and type(src.wants) == "function" then
            local ok, list = pcall(src.wants)
            if ok and type(list) == "table" then
                for _, w in ipairs(list) do w.from = w.from or key end
                lists[#lists + 1] = list
            elseif not ok then
                RK.lastErr = key .. ": " .. tostring(list)
            end
        end
    end
    memo, memoAt, memoGen = RK.Merge(lists), now, D.gen
    return memo
end

local CC = C_Container
local function stackOf(bag, slot)
    if CC and CC.GetContainerItemInfo then
        local info = CC.GetContainerItemInfo(bag, slot)
        return info and tonumber(ns.api.Safe(info.stackCount)) or 1
    end
    return 1
end

-- The stacks of `id` in bag order, and which one is at bag, slot.
local function stacksOf(id, bag, slot)
    local stacks, index = {}, nil
    D:EachBagItem(function(b, s, link)
        if tonumber(link:match("item:(%d+)")) == id then
            stacks[#stacks + 1] = stackOf(b, s)
            if b == bag and s == slot then index = #stacks end
        end
    end)
    return stacks, index
end

local function verdict(i)
    if not i.id then return nil end
    local wants = RK.Wants()
    local w = wants[i.id]
    if not w then return nil end
    if i.away then return RK.Verdict(i, wants, nil, bagsOf(i.id)) end
    local covered
    if i.bag and i.slot then
        local stacks, index = stacksOf(i.id, i.bag, i.slot)
        covered = RK.Covers(stacks, index, w.n)
    end
    return RK.Verdict(i, wants, covered)
end
RK.Check = verdict
ns:Register("disposition", "routeKeep", { order = 1.3, check = verdict })

-- A step's item is remembered as the route changes, not only when a verdict is asked for.
ns:On("BAG_UPDATE_DELAYED", function() pcall(RK.Wants, true) end)

-- The diagnostics ("--- route keeps").
function RK.Lines()
    local wants = RK.Wants(true)
    local ids = {}
    for id in pairs(wants) do ids[#ids + 1] = id end
    table.sort(ids)
    local out = { string.format("  kept for the route (made or bought by a step, or Flow's food pick): %d item(s)%s", #ids,
        RK.lastErr and ("; last error: " .. RK.lastErr) or "") }
    for _, id in ipairs(ids) do
        local w = wants[id]
        local name = ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id) or nil
        out[#out + 1] = string.format("    %s [%d]: %s; in your bags %s", tostring(name or "item"), id, RK.Text(w.reason, w.n),
            tostring(bagsOf(id) or "?"))
    end
    return out
end
