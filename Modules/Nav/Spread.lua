-------------------------------------------------------------------------------
-- Flow - Nav/Spread.lua
-- Travel by the fixed places, do the spread-out ones on the way (26.52.95).
--
-- "We have these quests that are spread out all over a zone. And those are normally best to do while you're
-- doing other quests ... they should not be where the arrows point ... pick the point items that we can focus
-- on traveling to and make a loop through those back to where we do the turn-in. And then as we do those, we'll
-- pick up these other ones ... And if we get through with the other ones and we're still not done, then we can
-- point to these."
--
-- Seven spider silks to go, 80 known spots all over Arathi Highlands: a spider is always near, so the step always
-- looked cheap, went first, and then held the route because you were always "there". A weight for 20 spots or more
-- (0.35.233) and a named mob within 250 yards going first (0.35.437) only softened that. Both are gone; this is
-- the one rule:
--
--   * A step is SPREAD by how its spots lie (SP.Shape): across SP.WIDE yards or more, and no one place holds
--     SP.CAMP_SHARE of them. Everything else is FIXED: a giver, a hand-in, a named mob, a camp of forty ogres.
--   * While fixed work is left in a spread step's field (within SP.FIELD yards of one of its spots), it goes
--     ALONG: it's taken out of the order, the route is planned through the fixed steps, and what needs it (its
--     hand-in, a crossing) comes after them.
--   * What will be left of it by then (SP.Left: the mobs the way passes, the chance of a drop) gets a place
--     behind that fixed work, where it costs least on the way on, counting how thick its mobs stand there.
--     That's the first time the arrow leads to it.
--   * With no fixed work in its field, or as your own pick, it's an ordinary step.
--
-- The planner calls SP.Take before it orders and SP.Place after; the rest of Flow asks SP.IsAlong(key).
-------------------------------------------------------------------------------

local _, ns = ...
local SP = {}
ns.spread = SP

SP.WIDE = 500          -- yards across, or it's one place
SP.CAMP = 120          -- yards round a spot that are one place
SP.CAMP_SHARE = 0.5    -- one place with this share of the spots is where you go: fixed
SP.FIELD = 300         -- a fixed step this near one of its spots is in its field
SP.HUB = 250           -- fixed steps this near its hand-in are done with the hand-in, not before it
SP.PASS = 50           -- a mob this near your way is one you meet
SP.THICK = 200         -- yards round a spot in which its mobs are counted
SP.CHANCE = 0.35       -- a drop's chance when nothing is known of it

local sqrt, max, min, floor, huge = math.sqrt, math.max, math.min, math.floor, math.huge
local NONE = {}
local function dist(ax, ay, bx, by) local x, y = ax - bx, ay - by return sqrt(x * x + y * y) end

function SP.On() return not (ns.db and ns.db.nav and ns.db.nav.leadSpread == true) end

-------------------------------------------------------------------------------
-- Which kind a step is
-------------------------------------------------------------------------------
-- Pure: how spots lie. points: { { wx, wy } } on one continent.
-- -> { n, wide (yards across), share (the fullest place's), spread, thick = { [spot] = spots round it } }
function SP.Shape(points)
    local n = #points
    local out = { n = n, wide = 0, share = 1, spread = false, thick = {} }
    if n < 3 then return out end
    local x1, x2, y1, y2 = huge, -huge, huge, -huge
    for i = 1, n do
        local pt = points[i]
        if pt.wx < x1 then x1 = pt.wx end
        if pt.wx > x2 then x2 = pt.wx end
        if pt.wy < y1 then y1 = pt.wy end
        if pt.wy > y2 then y2 = pt.wy end
    end
    out.wide = dist(x1, y1, x2, y2)
    if out.wide < SP.WIDE then return out end
    local camp, round = {}, {}
    for i = 1, n do camp[i], round[i] = 1, 1 end
    local c2, r2 = SP.CAMP * SP.CAMP, SP.THICK * SP.THICK
    for i = 1, n - 1 do
        local ax, ay = points[i].wx, points[i].wy
        for j = i + 1, n do
            local dx, dy = ax - points[j].wx, ay - points[j].wy
            local d2 = dx * dx + dy * dy
            if d2 <= r2 then
                round[i], round[j] = round[i] + 1, round[j] + 1
                if d2 <= c2 then camp[i], camp[j] = camp[i] + 1, camp[j] + 1 end
            end
        end
    end
    local most = 1
    for i = 1, n do
        if camp[i] > most then most = camp[i] end
        out.thick[i] = round[i]
    end
    out.share = most / n
    out.spread = out.share < SP.CAMP_SHARE
    return out
end

SP.KINDS = { kill = true, collect = true, use = true, daily = true, gather = true }
-- Pure: could this step be one done as you go? One mob to find is one place to go, wherever it was seen.
function SP.Could(goal)
    if type(goal) ~= "table" or (goal.kind and not SP.KINDS[goal.kind]) or goal.roams or goal.anywhere or goal.patrol then return false end
    if goal.kind == "gather" or goal.farm then return true end
    if goal.kind == "kill" and select(2, ns.areas.Count(goal)) == 1 then return false end
    return goal.area == true
end

-- A step's shape, worked out again only when its spots change. cont: the continent to look at.
local kept = {}
function SP.Of(goal, cont)
    if not SP.Could(goal) then return nil end
    local pts, sum = {}, 0
    for _, pt in ipairs(goal.points or NONE) do
        if pt.wx and pt.cont == cont then
            pts[#pts + 1] = pt
            sum = sum + pt.wx * #pts + pt.wy
        end
    end
    local k = kept[goal.key]
    if not (k and k.sum == sum and k.shape.n == #pts) then
        k = { sum = sum, shape = SP.Shape(pts) }
        kept[goal.key] = k
    end
    k.shape.points = pts   -- (this gathering's own: the same spots, new tables)
    return k.shape
end
function SP.IsSpread(goal, cont)
    local s = SP.Of(goal, cont)
    return s ~= nil and s.spread
end

-------------------------------------------------------------------------------
-- What's left of it by the time the fixed work is done
-------------------------------------------------------------------------------
-- How many are still to get (nil: not known), and the chance one mob gives one. -> left, chance, known (false: a guess)
function SP.Need(goal)
    local K = ns.killCost
    local left = K and K.Left(goal) or goal.left or nil
    if goal.kind ~= "collect" and not goal.farm then return left, 1, true end
    local total, seen = 0, 0
    if K and (goal.item or goal.farm) then
        local ok, list = pcall(K.ListFor, goal)
        for _, r in ipairs(ok and list or NONE) do
            if r.chance then total, seen = total + r.chance, seen + 1 end
        end
    end
    if seen == 0 then return left, (goal.item or goal.farm) and SP.CHANCE or 1, false end
    return left, total / seen, true
end

-- Pure: how far (yards, squared) a spot lies from the straight way a-b.
local function offWay2(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len = dx * dx + dy * dy
    local t = len > 0 and ((px - ax) * dx + (py - ay) * dy) / len or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local x, y = px - ax - t * dx, py - ay - t * dy
    return x * x + y * y
end
SP.SOME = 4            -- left to get, when the step doesn't say
-- Pure: how many are left after meeting this many of its mobs. -> left, got
function SP.Left(left, met, chance)
    local got = min(left, floor(met * chance + 0.5))
    return left - got, got
end
-- Pure: the walk from one mob to the next while you get what's left, where they stand this thick:
-- the usual distance to the nearest neighbour among that many in the circle.
function SP.Walk(rest, chance, mobs)
    if rest <= 0 then return 0 end
    return rest / max(chance, 0.05) * 0.5 * sqrt(math.pi) * SP.THICK / sqrt(max(mobs, 1))
end

-------------------------------------------------------------------------------
-- Before the order is made
-------------------------------------------------------------------------------
-- Pure: which steps can a spread one wait for? A dungeon's entrance, a flight or a crossing takes you out of
-- the area; an optional step may be dropped; one you can do anywhere is no place.
function SP.Holds(goal)
    if goal.optional or goal.anywhere or goal.before or goal.toCont ~= nil or goal.blockedBy then return false end
    if goal.kind == "flight" or goal.kind == "waypoint" then return false end
    return true
end
SP.SOFT = { arrived = true, settling = true, frozen = true, ["flight step"] = true }

-- Takes the steps that go along out of a plan's steps.
--   stops: { { goal, key, points (nearest first), near } }; cont: your continent
--   o: first, by (the step asked first, and why: only your own pick, or a trip you spent something on, leads to a
--      spread one), picks (everything you put first, Picks.lua), tour, away (as the planner has them)
-- -> the steps to order, { along } (nil: none). What needs an along step waits for its fixed work until SP.Undo.
local undo = {}
function SP.Undo()
    for goal, deps in pairs(undo) do
        goal.deps = deps or nil
        undo[goal] = nil
    end
end
-- (26.53.55) A plan that stands still for a frame takes its own along (Planner.lua P.Aside).
if ns.planner and ns.planner.Aside then
    ns.planner.Aside(function() local was = undo; undo = {}; return was end, function(was) undo = was end)
end
function SP.Take(stops, cont, o)
    SP.Undo()
    if not SP.On() then return stops, nil end
    local found, isSpread
    for _, s in ipairs(stops) do
        if o.rest then o.rest() end   -- (26.53.55: a plan made a little a frame may stop here, Planner.lua)
        local shape = SP.Of(s.goal, cont)
        if shape and shape.spread and not (o.first == s.key and not SP.SOFT[o.by or ""]) and not (o.picks and o.picks[s.key]) then
            found, isSpread = found or {}, isSpread or {}
            found[#found + 1] = { stop = s, key = s.key, goal = s.goal, shape = shape }
            isSpread[s.key] = true
        end
    end
    if not found then return stops, nil end
    local byKey = {}
    for _, s in ipairs(stops) do byKey[s.key] = s end
    -- What needs one of them, through whatever lies between.
    local needs = {}
    local function needsOne(key, seen)
        if needs[key] ~= nil then return needs[key] end
        if seen[key] then return false end
        seen[key] = true
        for _, dep in ipairs(byKey[key].goal.deps or NONE) do
            if byKey[dep] and dep ~= key and (isSpread[dep] or needsOne(dep, seen)) then needs[key] = true return true end
        end
        needs[key] = false
        return false
    end
    local out
    for _, a in ipairs(found) do
        if o.rest then o.rest() end
        local ends = {}   -- (where it's handed in)
        for _, s in ipairs(stops) do
            if s.goal.toCont == nil then
                for _, dep in ipairs(s.goal.deps or NONE) do if dep == a.key then ends[#ends + 1] = s.points[1] break end end
            end
        end
        a.to = ends[1]
        local waits, n = {}, 0
        for _, s in ipairs(stops) do
            local pt = s.points[1]
            if not isSpread[s.key] and not waits[s.key] and SP.Holds(s.goal) and not needsOne(s.key, {})
                and not (o.tour and o.tour[a.key] and not o.tour[s.key])
                and not (o.away and o.away[s.key] and not o.away[a.key]) then
                local hub = false
                for _, e in ipairs(ends) do if dist(pt.wx, pt.wy, e.wx, e.wy) <= SP.HUB then hub = true break end end
                if not hub then
                    local f2 = SP.FIELD * SP.FIELD
                    for _, q in ipairs(a.shape.points) do
                        local dx, dy = q.wx - pt.wx, q.wy - pt.wy
                        if dx * dx + dy * dy <= f2 then waits[s.key] = s; n = n + 1 break end
                    end
                end
            end
        end
        -- One that waits for a step elsewhere can't hold it: that trip leaves the area.
        local changed = true
        while changed and n > 0 do
            changed = false
            for key, s in pairs(waits) do
                for _, dep in ipairs(s.goal.deps or NONE) do
                    if byKey[dep] and dep ~= key and not waits[dep] then waits[key] = nil; n = n - 1; changed = true break end
                end
            end
        end
        if n > 0 then
            -- (26.52.114) A hand-in it waits for (goal.behind, LookAhead.lua): what's left of it comes after that too.
            for key in pairs(a.goal.behind or NONE) do if byKey[key] and not needsOne(key, {}) then waits[key] = byKey[key] end end
            a.waits, a.n = waits, n
            out = out or {}
            out[#out + 1] = a
            out[a.key] = a
        end
    end
    if not out then return stops, nil, found end
    local rest = {}
    for _, s in ipairs(stops) do
        if not out[s.key] then
            rest[#rest + 1] = s
            local more
            for _, dep in ipairs(s.goal.deps or NONE) do
                if out[dep] then
                    more = more or {}
                    for key in pairs(out[dep].waits) do more[key] = true end
                end
            end
            if more then
                local deps = {}
                for _, dep in ipairs(s.goal.deps) do deps[#deps + 1] = dep; more[dep] = nil end
                for key in pairs(more) do deps[#deps + 1] = key end
                undo[s.goal] = s.goal.deps
                s.goal.deps = deps
            end
        end
    end
    return rest, out, found
end

-- Pure: a spread step the arrow leads to: its groups, the one that costs least on the way on first (from you to
-- it, on to `to`, and the walk between its mobs), then those nearest that one. groups: { { x, y, points } }
function SP.Groups(goal, shape, groups, from, to)
    if #groups < 2 then return groups end
    local left, chance = SP.Need(goal)
    local scale = max(1, (goal.known or shape.n) / shape.n)
    local best, bestC
    for i, g in ipairs(groups) do
        local round = 0
        for _, pt in ipairs(shape.points) do if dist(pt.wx, pt.wy, g.x, g.y) <= SP.THICK then round = round + 1 end end
        local c = dist(from.wx, from.wy, g.x, g.y) + (to and dist(g.x, g.y, to.wx, to.wy) or 0) + SP.Walk(left or SP.SOME, chance, round * scale)
        if not bestC or c < bestC - 1 then best, bestC = i, c end
    end
    local lead, out = groups[best], {}
    for i, g in ipairs(groups) do out[i] = g end
    table.sort(out, function(a, b) return dist(a.x, a.y, lead.x, lead.y) < dist(b.x, b.y, lead.x, lead.y) end)
    return out
end

-------------------------------------------------------------------------------
-- After the order is made
-------------------------------------------------------------------------------
-- Puts each along step where what's left of it is done. order: the visits; pts: each one's spot; you;
-- o: here (this zone's steps), detour (yards an optional one may add)
-- -> the new order, { [key] = { key, left, got, rest, chance, known, detour, waits, last, next } }
function SP.Place(order, pts, you, along, o)
    local said = {}
    for _, a in ipairs(along) do
        local shape, goal = a.shape, a.goal
        local spots = shape.points
        local own = {}
        for _, dep in ipairs(goal.deps or NONE) do if not (goal.behind and goal.behind[dep]) then own[dep] = true end end
        local lo, hi, ready = 0, #order + 1, true
        for i, s in ipairs(order) do
            if a.waits[s.key] or own[s.key] then lo = i end
            if own[s.key] then ready = false end
            if hi > i then
                for _, dep in ipairs(s.goal.deps or NONE) do if dep == a.key then hi = i break end end
            end
        end
        if lo >= hi then lo = hi - 1 end
        local left, chance, known = SP.Need(goal)
        local scale = max(1, (goal.known or shape.n) / shape.n)
        local met, seen, p2 = 0, {}, SP.PASS * SP.PASS
        local function pass(i)
            local from, to = i == 1 and you or pts[i - 1], pts[i]
            for k, q in ipairs(spots) do
                if not seen[k] and offWay2(q.wx, q.wy, from.wx, from.wy, to.wx, to.wy) <= p2 then seen[k] = true; met = met + 1 end
            end
        end
        for i = 1, min(lo + 1, #order) do pass(i) end   -- (the leg it's put on counts: its mobs are met on it too)
        local best
        for gap = lo, hi - 1 do
            if o.rest then o.rest() end
            if gap > lo then
                -- (Never behind a step that's for after this zone: leaving comes after it.)
                if o.here and o.here[a.key] and not o.here[order[gap].key] then break end
                if gap < #order then pass(gap + 1) end
            end
            local rest, got = SP.Left(left or SP.SOME, met * scale, chance)
            local from, to = gap == 0 and you or pts[gap], pts[gap + 1]
            local straight = to and dist(from.wx, from.wy, to.wx, to.wy) or 0
            for k, q in ipairs(spots) do
                local off = dist(from.wx, from.wy, q.wx, q.wy) + (to and dist(q.wx, q.wy, to.wx, to.wy) or 0) - straight
                if not best or off < best.cost then
                    local c = off + SP.Walk(rest, chance, shape.thick[k] * scale)
                    if not best or c < best.cost - 1 then best = { cost = c, off = off, gap = gap, k = k, rest = rest, got = got } end
                end
            end
        end
        local rec = { key = a.key, goal = goal, left = left, got = best.got, rest = best.rest, chance = chance, known = known,
                      detour = best.off, waits = a.n, ready = ready, last = order[lo] and order[lo].goal, next = order[hi] and order[hi].goal }
        rec.after = {}
        for key in pairs(a.waits) do rec.after[#rec.after + 1] = key end
        table.sort(rec.after)
        said[a.key] = rec
        if goal.optional and best.off > (o.detour or huge) then
            rec.off = true
        else
            local mid, group = spots[best.k], {}
            for _, q in ipairs(spots) do if #group < 25 and dist(q.wx, q.wy, mid.wx, mid.wy) <= 60 then group[#group + 1] = q end end
            local s = { goal = goal, key = a.key, points = group, near = a.stop.near, visit = 1, gx = mid.wx, gy = mid.wy, along = rec }
            table.insert(order, best.gap + 1, s)
            table.insert(pts, best.gap + 1, mid)
        end
    end
    return order, said
end

-------------------------------------------------------------------------------
-- What the route has you do on the way now, and its words
-------------------------------------------------------------------------------
SP.now, SP.leads = nil, nil   -- the route's own plan: { [key] = SP.Place's record }, { [key] = true } for a spread one led to
function SP.IsAlong(key) return SP.now ~= nil and SP.now[key] ~= nil end
-- From Nav.lua choose(), after the route's own plan (never a preview's).
function SP.Note(plan)
    SP.now, SP.leads = plan and plan.along or nil, plan and plan.spreads or nil
end
-- The route's steps done along the way, nearest first in its order: { goal }
function SP.List(plan)
    local out = {}
    for _, s in ipairs(plan or NONE) do if s.along then out[#out + 1] = s.goal end end
    return out
end

SP.LOTS = 3   -- this many of its spots within SP.THICK yards of you: "all around here"
-- Pure: where its mobs are from you: "all around here", "near here" or nil.
function SP.Around(points, p)
    if not (p and p.wx) then return nil end
    local n = 0
    for _, q in ipairs(points or NONE) do
        if q.wx and q.cont == p.cont and dist(q.wx, q.wy, p.wx, p.wy) <= SP.THICK then n = n + 1 end
    end
    return n >= SP.LOTS and "all around here" or n > 0 and "near here" or nil
end
-- "On the way: Surgical Spidersilk 5/12", "all around here". What you get and how many first, never whom you kill
-- (26.53.5: "Kill Bookie Herod, Murkgill Oracle or oth..." was all a row had room for): the mobs are in its tooltip.
-- (26.53.37) SP.What: the same without "On the way:", under a heading that says so (OnYourWay.lua).
function SP.What(goal, p)
    local have, need, name = ns.areas.Count(goal)
    local what
    if need and name then what = string.format("%s %d/%d", name, have or 0, need)
    elseif goal.item and goal.target then
        local left = tonumber(goal.left)
        what = goal.target .. ((left or 0) > 1 and string.format(", %d to get", left) or "")
    else what = goal.text or goal.title or "?" end
    return what, SP.Around(goal.points, p)
end
function SP.Words(goal, p)
    local what, around = SP.What(goal, p)
    return "On the way: " .. what, around
end

-- Pure: why the arrow doesn't lead to it, and when it will. r: SP.Place's record
function SP.WhyLine(r)
    local n = r.waits or 0
    local s = string.format("Found all over the area, so the arrow doesn't lead to it yet: get it on the way to %s.",
        n == 1 and "the step here that has its own place" or string.format("the %d steps here that have their own places", n))
    local after = r.last and (r.last.text or r.last.title)
    if r.off then return s .. " It's optional, and too far out of the way for what's left after that." end
    if not r.left then return s end
    if r.rest <= 0 then return s .. " You should have it all by then." end
    return s .. string.format(" After \"%s\" the arrow leads to what's left, about %d more%s.", tostring(after or "those"), r.rest,
        r.known and "" or " (a guess: Flow hasn't seen how often it drops)")
end
SP.LEADS = "Found all over the area, and no step with its own place is left around it: the arrow leads to where most of them stand on the way on."
ns:Register("stepNote", "spread", { order = 7, lines = function(goal)
    local r = SP.now and SP.now[goal.key]
    if r then return { SP.WhyLine(r) } end
    if SP.leads and SP.leads[goal.key] then return { SP.LEADS } end
    return nil
end })

-- The diagnostics' lines (Diag.lua, "--- route settling" beside the step by you).
function SP.Lines()
    local out = {}
    for key, r in pairs(SP.now or NONE) do
        out[#out + 1] = string.format("  on the way: %s [%s]: %s left, about %d by then, %d after \"%s\" (chance %.0f%%%s); waits for %d; %d yd out of the way%s",
            tostring(r.goal.text), key, tostring(r.left or "?"), r.got, r.rest, tostring(r.last and r.last.text or "?"), r.chance * 100,
            r.known and "" or ", a guess", r.waits, floor(r.detour + 0.5), r.off and "; left out" or "")
    end
    for key in pairs(SP.leads or NONE) do out[#out + 1] = "  spread out, led to: " .. key end
    if #out == 0 then out[1] = "  spread-out steps: none" .. (SP.On() and "" or " (the setting leads to them like any step)") end
    table.sort(out)
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.route", window = "arrow", label = "Lead me to spread-out quests too",
        tip = "Off: a quest whose mobs or items are all over the area is done on the way to the steps that have one place, and the arrow leads to it when those are done. On: the arrow leads to it like any other step.",
        synonyms = { "spread", "all over the zone", "along the way", "on the way", "spiders" },
        get = function() return ns.db.nav.leadSpread == true end,
        set = function(on) ns.db.nav.leadSpread = on and true or nil; if ns.nav then ns.nav.planDirty = true end end }
end
