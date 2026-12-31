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
    return ok and type(goals) == "table" and ns.rareDrops.With(goals) or {}
end

-- The steps' own registration: what route steps brought (on the route, or remembered).
ns:Register("routeKeep", "steps", { wants = function()
    local saved = ns.db and ns.db.routeKeep
    if not saved then return nil end
    saved.made = saved.made or {}
    RK.Remember(saved.made, RK.RouteGoals(), ns.Paused() and ns.insidePause.since or time(), bagsOf)
    return RK.MadeWants(saved.made)
end })

-------------------------------------------------------------------------------
-- (26.52.29) The list built a few sources a frame, never inside a verdict.
-- "bags: deciding an item: one run took 50 ms or more": at the auction house on 23 Dec 22:53 one verdict took
-- 65 ms, 59 of them this list being built again. Every price read forgot the verdicts, and the next verdict
-- asked every source again in the middle of deciding an item (x3 by 23:59, once 38 ms of a 43 ms verdict away
-- from the auction house). Now:
--   * the list is kept across a price (D.keyGen, which a price doesn't move: Disposition.lua D:Invalidate);
--   * a list over RK.CACHE seconds old, from before a bag change or from another route step list (a quest taken or
--     handed in, a step added: RK.Route), is built again by RK's own frame, RK.SLICE_MS
--     a frame (always at least one source), each source timed as a part of RK.PERF (/flow perf);
--   * while it's built, a verdict goes by the last whole list and what's gathered so far together (RK.Either): an
--     item on either is kept, so a half-built list never lets anything go that the last one kept;
--   * when it's done and keeps something else than the last one, the verdicts are worked out again;
--   * before anything leaves your bags (a vendor sale, a post) RK.Settle finishes a build under way there and
--     then, or builds one when the last is from before a bag change or another route: what goes is judged on a
--     whole list of now.
-------------------------------------------------------------------------------
RK.CACHE = 2
RK.SLICE_MS = 4
RK.PERF = "bags: the route's keep list"
RK.lastErr = nil
RK.builds, RK.settled = 0, 0   -- whole lists made; builds finished at once before something left your bags
local last, lastAt, lastKey, lastRoute = nil, -100, -1, nil   -- the last whole list, when it was begun, on which
-- D.keyGen and which of the route's step lists (N:Goals: a new table each time the route is gathered again)
local build = nil   -- the build under way: { srcs, i, lists, key, at, either }

local function keyNow() return D.keyGen or D.gen end
-- The route's step list as it stands (its table: a quest taken or handed in, a step added, makes a new one).
function RK.Route()
    local N = ns.nav
    local ok, g = pcall(function() return N and N.Goals and N:Goals() end)
    return ok and g or false
end
local function clockNow() return (debugprofilestop or function() return 0 end)() end

-- Pure: is the last whole list good to go by? has: there is one; at, key: when and on which key it was begun;
-- now, keyNow: the time and key now; cache: how long a list holds.
function RK.MemoFresh(has, at, key, now, keyNow2, cache)
    return (has and key == keyNow2 and now - at < cache) and true or false
end

-- Pure: the last whole list and the lists gathered so far, as one list (RK.Merge's form): an item on either is
-- kept, at the larger count.
function RK.Either(whole, lists)
    local out = {}
    for id, w in pairs(whole or {}) do out[id] = { n = w.n, reason = w.reason } end
    for id, w in pairs(RK.Merge(lists)) do
        local had = out[id]
        if not had or w.n > had.n then out[id] = w end
    end
    return out
end

-- Pure: do two lists keep the same things, as many of each?
function RK.Same(a, b)
    for id, w in pairs(a or {}) do
        local v = b and b[id]
        if not v or v.n ~= w.n then return false end
    end
    for id in pairs(b or {}) do
        if not (a and a[id]) then return false end
    end
    return true
end

-- A source's answer with its name on each line.
local function named(key, list)
    if type(list) ~= "table" then return nil end
    for _, w in ipairs(list) do
        if type(w) == "table" then w.from = w.from or key end
    end
    return list
end
-- One source asked. -> its list, or nil
local function ask(key, src)
    local ok, list = pcall(src.wants)
    if ok and type(list) == "table" then
        return named(key, list)
    elseif not ok then
        RK.lastErr = key .. ": " .. tostring(list)
    end
    return nil
end

local mark = ns.perf.Marker(RK.PERF)

-- A build begun (nothing when one is under way). srcs: { { key, src } } (the self-tests; nil: every registered
-- source). -> the build
function RK.Start(now, srcs)
    if build then return build end
    if not srcs then
        srcs = {}
        for key, src in ns:Each("routeKeep") do
            if type(src) == "table" and type(src.wants) == "function" then srcs[#srcs + 1] = { key = key, src = src } end
        end
    end
    build = { srcs = srcs, i = 1, lists = {}, key = keyNow(), route = RK.Route(), at = now or (GetTime and GetTime() or 0), either = last }
    return build
end

local function finish(b)
    local new = RK.Merge(b.lists)
    local changed = b.early or last ~= nil and not RK.Same(last, new)   -- (early: something was judged before there was a list)
    last, lastAt, lastKey, lastRoute = new, b.at, b.key, b.route
    build = nil
    RK.builds = RK.builds + 1
    -- What was decided from the last list, or from both while this one was built, is decided again by this one.
    -- (Not a change of the verdicts' key: this list isn't built again for it.)
    if changed then D:Invalidate("routeKeep") end
    return new
end

-- (26.52.36) A source too slow for one frame gives slices = fn() -> step (nil: ask its wants), step() -> done, its
-- list: a piece a call (Nav.lua N.Sliced), the next one once the budget lets it. "xpbonus" took 50 ms in one go on 24
-- Dec 08:42. A piece that fails: the source is asked whole.
local function pieceOf(src)
    if type(src.slices) ~= "function" then return false end
    local ok, step = pcall(src.slices)
    return ok and type(step) == "function" and step or false
end

-- The build under way, budget ms of it (math.huge: all that's left), always at least one source or a piece of one.
-- clock: for the tests. -> true when it's done
function RK.Step(budget, clock)
    local b = build
    if not b then return true end
    clock = clock or clockNow
    local t0 = clock()
    mark()
    while b.i <= #b.srcs do
        local s = b.srcs[b.i]
        if b.piece == nil then b.piece = pieceOf(s.src) end
        local done, list = true, nil
        if b.piece then
            local ok, d, found = pcall(b.piece)
            if not ok then list = ask(s.key, s.src); RK.lastErr = s.key .. ": " .. tostring(d)
            elseif d then list = named(s.key, found)
            else done = false end
        else
            list = ask(s.key, s.src)
        end
        mark(s.key)
        if done then
            b.i, b.piece = b.i + 1, nil
            if list then b.lists[#b.lists + 1] = list end
        end
        if clock() - t0 >= (budget or RK.SLICE_MS) then break end
    end
    if b.i > #b.srcs then
        finish(b)
        return true
    end
    b.either = RK.Either(last, b.lists)
    return false
end
local stepTimed = ns.perf.Wrap(RK.PERF, RK.Step)

-- Is there a whole list from after the last bag change, and no build under way? (/flow bags, tests)
function RK.Settled()
    return last ~= nil and build == nil and lastKey == keyNow() and lastRoute == RK.Route()
end

-- A whole list, now: a build under way is finished there and then, and one from before the last bag change (or
-- none) built. Before anything leaves your bags; force: built afresh whatever its age (the diagnostics).
-- -> the list
function RK.Settle(force)
    D.Whole()   -- (26.53.32: in a dungeon a bag change forgets only what it touched)
    local had, under, worked = last ~= nil, build ~= nil, false
    if under then stepTimed(math.huge); worked = true end
    -- (A build under way when the bags changed was begun on the old key: once more. Forced with none under way: one.)
    if not RK.Settled() or (force and not under) then
        RK.Start()
        stepTimed(math.huge)
        worked = true
    end
    if had and worked and not force then RK.settled = RK.settled + 1 end
    return last
end

-- Every source's wants, merged (RK.Merge's form). A verdict asks this; it never builds the list but the first
-- time (there's no list to go by): a build is begun for RK's frame, and the last whole list and what's
-- gathered so far are gone by meanwhile. fresh: a whole list now (RK.Settle).
function RK.Wants(fresh)
    if fresh then return RK.Settle(true) end
    if not last then
        if not RK.Spreads() then return RK.Settle() end
        -- (26.53.55) The first verdict after every /reload had it made there and then, 68 ms and more in one frame. It's
        -- built a share a frame from here too, and until it's there everything is kept (verdict, below).
        RK.Start().early = true
        return nil
    end
    local now = GetTime and GetTime() or 0
    if not build and lastRoute == RK.Route() and RK.MemoFresh(true, lastAt, lastKey, now, keyNow(), RK.CACHE) then return last end
    local b = RK.Start(now)
    return b.either or last
end

-- Is there a next frame to build the rest in? (Self-tests read the answer on their next line.)
function RK.Spreads() return ns.planJob.On() end
RK.EARLY = "Flow is still working out what your route needs"
-- (26.52.36) No whole list yet (after a login or a /reload)? The first verdict had it made there and then, in one
-- frame: there was nothing to go by. Now the bags' own round of verdicts (Disposition.lua) waits for it, a few
-- frames, while it's built a share a frame. One item asked for by itself (a tooltip, a sale) still has it made at
-- once, so nothing is ever judged without it. RK.FIRST_FRAMES: never longer than this. -> wait
RK.FIRST_FRAMES = 300
local firstWaited = 0
function RK.FirstWait()
    if last or firstWaited >= RK.FIRST_FRAMES then return false end
    firstWaited = firstWaited + 1
    RK.Start()
    return true
end

-- (For the self-tests: the lists as they stand, and back.)
function RK.TestState(s)
    if s then last, lastAt, lastKey, lastRoute, build = s.last, s.lastAt, s.lastKey, s.lastRoute, s.build return end
    return { last = last, lastAt = lastAt, lastKey = lastKey, lastRoute = lastRoute, build = build }
end

-- RK's own frame: the build under way, a share a frame; and one begun as soon as the verdicts' key has moved (a bag
-- change, gear, a level, a setting), RK.AGAIN after the last was begun, so that a sale seldom has to wait for one
-- (RK.Settle). A new route step list doesn't begin one here (the route is gathered again often, bags or not): the
-- next verdict or sale that asks does (RK.Wants, RK.Settled).
RK.AGAIN = 0.5
function RK.Due(now)
    if build or not last or lastKey == keyNow() then return false end
    return now - lastAt >= RK.AGAIN
end
-- (26.53.66) Its share comes from the one line (Turns.lua): with the verdicts, the marks and the route it made one long frame.
local turnOf = { slack = 1 }
do
    local driver = CreateFrame("Frame")
    local work = ns.turns.Worker(function() return build ~= nil end, function()
        pcall(stepTimed, ns.turns.Share(turnOf.hand and ns.planJob.HAND_MS or RK.SLICE_MS, turnOf.slack))
        if not build then turnOf.hand = nil end
    end, turnOf)
    ns.perf.SetOnUpdate(driver, function()
        if last and (build or lastKey ~= keyNow()) and D.WarmHolds(ns.Paused(), ns.InFight()) then return end
        if build then work()
        elseif last and RK.Due(GetTime()) then RK.Start() end
    end, function() return build and 0 or 0.2 end)   -- (26.53.88: every frame only while it's being made)
end
-- (26.53.66) A sale waits for this instead of having the list made whole in one frame (RK.Settle, still there for who can't
-- wait): is it whole, and of now? If not, one of now is on its way, before the rest of Flow's work.
function RK.Ready()
    D.Whole()
    if RK.Settled() then return true end
    if build and (build.key ~= keyNow() or build.route ~= RK.Route()) then
        local early = build.early
        build = nil
        RK.Start().early = early
    end
    RK.Start()
    turnOf.hand = true
    return false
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
    if not wants then return { action = "keep", reason = RK.EARLY, routeKeep = true } end   -- (a moment after a reload: never let go unasked)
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

-- (26.52.29) Before something leaves your bags: does the route keep it, judged on a whole list (RK.Settle)?
-- The stack at bag, slot (a vendor sale), the verdict's way. -> the reason, or nil
function RK.KeepsNow(id, bag, slot)
    if type(id) ~= "number" then return nil end
    RK.Settle()
    local v = verdict({ id = id, bag = bag, slot = slot, away = (bag == nil) or nil })
    return v and v.reason or nil
end
-- Pure: would `count` of them leaving your bags (held: how many you carry) leave fewer than the route keeps?
-- want: the list's entry ({ n, reason }). -> the reason, or nil
function RK.TooFew(want, held, count)
    if type(want) ~= "table" or not want.n then return nil end
    if (tonumber(held) or 0) - (tonumber(count) or 0) >= want.n then return nil end
    return RK.Text(want.reason, want.n)
end
-- `count` of them posted (a post takes from your bags, not a slot): on a whole list. -> the reason, or nil
function RK.PostKeeps(id, count)
    if type(id) ~= "number" then return nil end
    local wants = RK.Settle()
    return RK.TooFew(wants and wants[id], bagsOf(id), count)
end
ns:Register("disposition", "routeKeep", { order = 1.3, check = verdict })

-- A step's item is remembered as the route changes, not only when a verdict is asked for: a build begun at each
-- bag change (RK's frame does it, a share a frame; it was the whole list there and then until 26.52.29).
-- (26.53.32) Not in a dungeon or a raid: no route is gathered there, so the list has nothing new to say. The one you went in
-- with stands, a sale has it built whole first (RK.Settle), and coming out builds it (D.Whole).
ns:On("BAG_UPDATE_DELAYED", function() if last == nil or not ns.Paused() then pcall(RK.Start) end end)
-- The time in there doesn't count for what a step made (RK.HOLD): no step can say it still wants it.
ns:Register("insidePause", "route keeps", { went = function(_, secs)
    for _, e in pairs(ns.db and ns.db.routeKeep and ns.db.routeKeep.made or {}) do
        if type(e) == "table" and type(e.at) == "number" then e.at = e.at + secs end
    end
end })

-- The diagnostics ("--- route keeps").
function RK.Lines()
    local wants = RK.Wants(true)
    local ids = {}
    for id in pairs(wants) do ids[#ids + 1] = id end
    table.sort(ids)
    local out = { string.format("  kept for the route (made or bought by a step, or Flow's food pick): %d item(s)%s", #ids,
        RK.lastErr and ("; last error: " .. RK.lastErr) or ""),
        -- (26.52.29) How the list was built: a share a frame, and how often it had to be finished at once.
        string.format("  the list built %d time(s) a share a frame (%s); finished at once before something left your bags: %d",
            RK.builds, RK.PERF, RK.settled) }
    for _, id in ipairs(ids) do
        local w = wants[id]
        local name = ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id) or nil
        out[#out + 1] = string.format("    %s [%d]: %s; in your bags %s", tostring(name or "item"), id, RK.Text(w.reason, w.n),
            tostring(bagsOf(id) or "?"))
    end
    return out
end
