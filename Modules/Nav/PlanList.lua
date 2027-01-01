-------------------------------------------------------------------------------
-- Flow - Nav/PlanList.lua
-- Your route as Flow Planner lists it (26.53.121): the Flow Router's steps, in its order, gathered by place.
--
-- "What I would expect it to do is to show me all of the stuff that I already have in my route ... it should be the same
-- route I already have ... why do I have a different route? Like, which one's optimal?" There is one route: the plan
-- (ns.nav.plan). This file only reads it. docs/proposals/FLOW-PLAN.md.
--
--   PL.Stops(steps, placeOf)  steps after each other in one place are one stop; nothing left out, nothing moved
--   PL.Words(stop)            what there is to do there: "2 hand-ins, 3 to pick up"
--   PL.Why(stops, i, o)       why it comes here, in one line
--   PL.Lines(route, o)        the window's lines: the stops, then what isn't on the route and why
--   PL.Now()                  all of it from the game; PL.Look() works out the rest over frames, only for an open window
-------------------------------------------------------------------------------

local _, ns = ...
local PL = {}
ns.planList = PL

PL.SLICE_MS = 3
PL.GREY, PL.GOLD = "|cff999999", "|cffffd200"
local NONE = {}
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function questOf(key) return ns.focus.QuestOf(key) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- A step that only takes you somewhere: a flight, a crossing, a ride.
function PL.Travels(goal)
    local key = tostring(goal.key or "")
    return (goal.toCont ~= nil or key:find("^cross:") or key:find("^fly:") or key:find("^ride:")) and true or false
end

-- steps: the plan ({ { goal, point }, ... }); placeOf(step) -> its place's key and name, or nil (it joins the stop before)
-- -> { { key (its own, also when a place comes twice), place, name, travel, steps = { step, ... }, from = the first one's number } }
function PL.Stops(steps, placeOf)
    local out, times = {}, {}
    for i, s in ipairs(steps or NONE) do
        local last = out[#out]
        local travel = PL.Travels(s.goal)
        local place, name
        if travel then place, name = "way:" .. tostring(s.goal.key), tostring(s.goal.text or s.goal.title or "On the way")
        else place, name = placeOf(s) end
        if not place and last and not last.travel then place = last.place end
        place = place or "?"
        if not last or last.place ~= place then
            times[place] = (times[place] or 0) + 1
            last = { key = times[place] > 1 and (place .. "#" .. times[place]) or place, place = place, name = tostring(name or "On the way"),
                travel = travel or nil, steps = {}, from = i }
            out[#out + 1] = last
        end
        last.steps[#last.steps + 1] = s
    end
    -- (The ways between aren't counted: "stop 2" is the second place with something to do.)
    local n = 0
    for _, st in ipairs(out) do if not st.travel then n = n + 1; st.n = n end end
    return out, n
end

function PL.Words(stop)
    if stop.travel then return "" end
    local hand, take, work, quests, other = 0, 0, 0, {}, {}
    for _, s in ipairs(stop.steps) do
        local id = questOf(s.goal.key)
        if id and s.goal.key:find("^%d+:%d+$") and not quests[id] then quests[id] = true; work = work + 1 end
    end
    for _, s in ipairs(stop.steps) do
        local key = tostring(s.goal.key)
        local id = questOf(key)
        if key:find(":done$") then if not (id and quests[id]) then hand = hand + 1 end
        elseif key:find("^pickup:") then take = take + 1
        elseif not (id and quests[id]) then other[#other + 1] = s.goal end
    end
    local parts = {}
    if hand > 0 then parts[#parts + 1] = plural(hand, "hand-in", "hand-ins") end
    if work > 0 then parts[#parts + 1] = plural(work, "quest to do", "quests to do") end
    if take > 0 then parts[#parts + 1] = take .. " to pick up" end
    if #other == 1 then parts[#parts + 1] = tostring(other[1].text or other[1].title or "one more thing")
    elseif #other > 1 then parts[#parts + 1] = plural(#other, "other step", "other steps") end
    return table.concat(parts, ", ")
end

-- The first step after stop i that has to wait for something in it: a dungeon for its quest, a crossing for the zones before it.
-- (A quest's own hand-in after its work says nothing new.)
function PL.NeededFor(stops, i)
    local here, ids = {}, {}
    for _, s in ipairs(stops[i].steps) do
        here[s.goal.key] = true
        local id = questOf(s.goal.key)
        if id then ids[id] = true end
    end
    for k = i + 1, #stops do
        for _, s in ipairs(stops[k].steps) do
            local g = s.goal
            local id = questOf(g.key)
            if not (id and ids[id]) then
                for _, dep in ipairs(g.deps or NONE) do if here[dep] then return g end end
            end
        end
    end
    return nil
end

-- o: { picked = fn(key) -> "own" (in an order made here), true (put first by a click), "added" (only added), led = something is put first, zoneOn = fn(place) -> true, false or nil (nil: the zones don't decide), sea = fn(goal) -> a
-- continent's name, secs = { [stop key] = the way there }, finish = { place, name, words }: the zone being finished (FinishZone.lua) }
function PL.Why(stops, i, o)
    local st = stops[i]
    if st.travel then
        local nxt = stops[i + 1]
        return nxt and ("The way to " .. nxt.name .. ".") or "The way on."
    end
    local words
    local yours = o.picked and o.picked(st.steps[1].goal.key)
    local added = yours == "added"
    for k = 2, #st.steps do added = added or o.picked and not yours and o.picked(st.steps[k].goal.key) == "added" end
    if yours and not added then words = yours == "own" and "In your own order." or "You put it first."
    else
        local g = PL.NeededFor(stops, i)
        -- (A crossing comes after the zones before it: which zone is being finished says more.)
        if g and PL.Travels(g) and o.finish and st.place == o.finish.place then words = o.finish.words
        elseif g and PL.Travels(g) then
            words = "Before you leave" .. (o.sea and o.sea(g) and (" for " .. o.sea(g)) or "") .. "."
        elseif g then words = "Needed first for: " .. tostring(g.text or g.title or g.key) .. "."
        elseif o.finish and st.place == o.finish.place then words = o.finish.words
        elseif o.finish and o.zoneOn and o.zoneOn(st.place) ~= nil then
            for k = 1, i - 1 do if stops[k].place == o.finish.place then words = "After " .. o.finish.name .. ", which is finished first." break end end
        elseif o.zoneOn then
            local mine = o.zoneOn(st.place)
            for k = 1, #stops do
                local other = not stops[k].travel and o.zoneOn(stops[k].place)
                if mine and k > i and other == false then words = "One of your zones: those go first." break end
                if mine == false and k < i and other then words = "After your own zones." break end
            end
        end
    end
    if added then words = "You added it. " .. (words or (o.led and "After the order you made, where it's the least way round." or "Where it's the least way round."))
    else words = words or (i == 1 and "First on the way." or "Next on the way.") end
    local secs = o.secs and o.secs[st.key]
    if secs and secs >= 45 then words = words .. string.format("  About %d min to get there.", math.floor(secs / 60 + 0.5)) end
    return words
end

-- Whose order it is, in a few words. w: { party, mode, profs, state ("lines", "first"), led (something is put first), idle, custom (its words), order }
function PL.Order(w)
    if w.party then return "your party's shared route" end
    local own = w.state == "first" and w.led and "your own order, then " or ""
    if w.mode then return own .. w.mode end

    if w.state == "lines" then
        return w.idle and (tostring(w.order) .. ", while your custom route waits") or tostring(w.custom)
    end
    return own .. tostring(w.order)
end

-- The window's lines. route: { stops, n, why = { [i] = words }, skipped = { { goal, back } }, waits = { goal }, rest = nil or
-- { { id, title, level, kind, why, row } }, secs = the whole way, none = why there's no step }
-- o: { open = { [stop key] = true }, openKind = { skipped, waits, later, drop }, text = fn(step) -> its words }
-- -> { { stop, at, first, text, tip } | { why, stop, at } | { step, stop, at, text } | { say } | { kind, text, tip } |
--      { skipped = goal, text } | { waits = goal, text } | { rest, text } }
function PL.Lines(route, o)
    local out = {}
    local function add(l) out[#out + 1] = l end
    local GOLD, GREY = PL.GOLD, PL.GREY
    local moves, singles, at = ns.planMoves, {}, {}   -- (the steps one by one: what a step's arrows move it among)
    for _, st in ipairs(route.stops) do for _, s in ipairs(st.steps) do singles[#singles + 1] = { steps = { s } }; at[s] = #singles end end
    for i, st in ipairs(route.stops) do
        local words, why = PL.Words(st), route.why[i]
        local first = i == 1 or nil
        local head = st.travel and (GOLD .. st.name .. "|r") or string.format("%d.  %s%s|r", st.n, GOLD, st.name)
        add({ stop = st, at = i, first = first, blocks = route.stops, block = i, up = moves.Next(route.stops, i, -1), down = moves.Next(route.stops, i, 1), text = head .. "  " .. (first and "|cff66dd66now|r  " or "") .. words,
            tip = { GOLD .. st.name .. "|r" .. (words ~= "" and (": " .. words) or ""), why, GREY .. "Click: " .. (o.open[st.key] and "fold it." or "its steps.") .. "|r" } })
        add({ why = why, stop = st, at = i, tip = { GOLD .. st.name .. "|r" .. (words ~= "" and (": " .. words) or ""), why } })
        if o.open[st.key] then
            for _, s in ipairs(st.steps) do
                add({ step = s, stop = st, at = i, blocks = singles, block = at[s], up = moves.Next(singles, at[s], -1), down = moves.Next(singles, at[s], 1), text = o.text(s) })
            end
        end
    end
    if #route.stops == 0 then add({ say = route.none or "Nothing is on your route now." }) end
    if route.secs and route.n > 1 then
        add({ say = string.format("About %d min of travel in all.", math.max(1, math.floor(route.secs / 60 + 0.5))),
            tip = { "The way in all", "From where you are past every stop: at a run, with the flights, boats and travel spells you'd use. The time the quests take isn't in it." } })
    end
    local function group(kind, list, text, tip, line)
        if not list or #list == 0 then return end
        add({ kind = kind, n = #list, text = text .. #list, tip = { text .. #list, tip } })
        if o.openKind[kind] then for _, e in ipairs(list) do add(line(e)) end end
    end
    group("skipped", route.skipped, "Skipped steps: ", "Steps you skipped, with when each comes back.", function(e)
        local t = tostring(e.goal.text or e.goal.title or e.goal.key)
        return { skipped = e.goal, text = "|cffffffff" .. t .. "|r  " .. GREY .. e.back .. "|r", tip = { "|cffffffff" .. t .. "|r", "You skipped it: " .. e.back .. "." } }
    end)
    group("waits", route.waits, "Steps that wait: ", "Steps that can't be done yet, each with what it waits for. They come onto the route by themselves.", function(g)
        local t = tostring(g.text or g.title or g.key)
        return { waits = g, text = "|cffffffff" .. t .. "|r  " .. GREY .. tostring(g.blockedBy or "not yet") .. "|r", tip = { "|cffffffff" .. t .. "|r", tostring(g.blockedBy or "not yet") } }
    end)
    if route.rest then
        local by = { later = {}, drop = {} }
        for _, e in ipairs(route.rest) do table.insert(by[e.kind], e) end
        local function line(e)
            return { rest = e, text = "|cffffffff" .. tostring(e.title) .. "|r  " .. GREY .. tostring(e.why) .. "|r", right = e.level and tostring(e.level) or nil,
                tip = { "|cffffffff" .. tostring(e.title) .. "|r" .. (e.level and (GREY .. "  level " .. e.level .. "|r") or ""), tostring(e.why) .. "." } }
        end
        group("later", by.later, "Quests for later: ", "Quests in your log that aren't on your route now, each with why.", line)
        group("drop", by.drop, "Quests you could drop: ", "Flow Quest Log would let these go, each with why. The Drop button asks you first.", line)
    end
    return out
end

-- Flow Quest Log's rows -> the quests that aren't on the route: later, or to drop, those last.
function PL.Rest(rows)
    local out = {}
    for _, r in ipairs(rows or NONE) do
        if not r.onRoute and r.word ~= "now" then
            out[#out + 1] = { id = r.id, title = r.title, level = r.level, kind = r.word == "drop" and "drop" or "later", why = r.why, row = r }
        end
    end
    return out
end

-- Pure: the quests you've started, by the zone each goes on in (a dungeon's: the zone of its entrance). rows: Flow Quest Log's.
-- "I have unfinished quests spread all over": how many wait where, which are only to hand in, which are too hard for now.
-- -> { [zone] = { n, hand, hard, cont, names = { { title, how = "hand in" | "too hard for now" | nil } } } }, n in all, zones, how many too hard
function PL.Started(rows)
    local out, n, zones, hard = {}, 0, 0, 0
    for _, r in ipairs(rows or NONE) do
        local p = r.place or NONE
        local zone = p.entrance or p.zone
        local tough = r.tough and not r.complete or false
        n, hard = n + 1, hard + (tough and 1 or 0)
        if type(zone) == "number" then
            local z = out[zone]
            if not z then z = { n = 0, hand = 0, hard = 0, cont = p.cont, names = {} }; out[zone] = z; zones = zones + 1 end
            z.n = z.n + 1
            local how = r.complete and "hand in" or tough and "too hard for now" or nil
            if r.complete then z.hand = z.hand + 1 elseif tough then z.hard = z.hard + 1 end
            z.names[#z.names + 1] = { title = tostring(r.title), how = how }
        end
    end
    return out, n, zones, hard
end
-- Pure: all of it in a line: "28 quests started, in 9 zones, 5 too hard for now."; nil: none.
function PL.StartedWords(n, zones, hard)
    if not n or n == 0 then return nil end
    return plural(n, "quest", "quests") .. " started" .. (zones > 0 and (", in " .. plural(zones, "zone", "zones")) or "")
        .. (hard > 0 and (", " .. hard .. " too hard for now") or "") .. "."
end

-- The way past every step, by a cost in yards of running (nil: a leg isn't known, so nothing is said).
--   spots: { { key = its stop's, spot } }; me: where you are; speed: yards a second
-- -> seconds in all, { [stop key] = seconds to get there }
function PL.Way(me, spots, cost, speed, pause)
    local total, by, at = 0, {}, me
    for _, e in ipairs(spots) do
        if not (at and e.spot) then return nil end
        local yards = cost(at, e.spot)
        if type(yards) ~= "number" then return nil end
        total = total + yards / speed
        if by[e.key] == nil then by[e.key] = yards / speed end
        at = e.spot
        if pause then pause() end
    end
    return total, by
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
function PL.PlaceOf(s)
    local N, g = ns.nav, s.goal
    if tostring(g.key):find("^dungeon:") then return g.key, tostring(g.title or g.text) end
    local pt = s.point or g.points and g.points[1]
    local zone = pt and N.ZoneOf(pt.map)
    if not zone then return nil end
    return "z:" .. tostring(zone), tostring(N.ZoneNameOf(zone))
end
function PL.OrderWords()
    local N, F = ns.nav, ns.focus
    local lead = ns.routeMode.Lead()
    local state = F.State()
    return PL.Order({ party = N.planShared and ns.party:Following(), mode = lead and lead.words,
        state = state, led = ns.picks.Led() ~= nil, idle = F.idle, custom = state == "lines" and F.StateText() or nil, order = N.OrderName() })
end
local function whyNone()
    if ns.nav.planNone == nil and not ns.nav.plan then return "Your route is being worked out..." end
    return "Nothing is on your route now. Tick more on the left, or look at what waits below."
end
-- The route's steps; for a moment the order you just asked for (PlanMoves.lua).
function PL.Plan() return ns.planMoves.Ahead() or ns.nav.plan or NONE end
PL.extra = {}   -- what PL.Look worked out: { rest, started, startedWords, secs, by, order }
-- The route now, as PL.Lines wants it.
function PL.Now()
    local N, F = ns.nav, ns.focus
    local stops, n = PL.Stops(PL.Plan(), PL.PlaceOf)
    local sel = N.ZonesFirstOn() and N.ZonesSel() ~= nil and F.State() ~= "lines"
    local x = PL.extra
    local ways = x.order == PL.Sig() and x or NONE
    local own, plan = {}, nil
    for _, e in ipairs(ns.picks.List()) do
        if e.key and e.own then own[e.key] = "own"
        elseif e.free then
            if not plan then plan = {}; for i, s in ipairs(PL.Plan()) do plan[i] = s.goal end end
            for key in pairs(ns.picks.StepsOf(e, plan)) do own[key] = own[key] or "added" end
        end
    end
    local o = { picked = function(key) local how = own[key]; return how ~= "added" and how or ns.picks.Is(key) or how end, led = ns.picks.Led() ~= nil, secs = ways.by, sea = function(g) return ns.crossings.NAMES[g.toCont] end,
        zoneOn = sel and function(place)
            local zone = tonumber(tostring(place):match("^z:(%d+)$"))
            if not zone or N.IsCity(zone) then return nil end
            return N.ZoneOn(zone)
        end or nil }
    local FZ = ns.finishZone
    local now = FZ.On() and FZ.now
    if now then
        o.finish = { place = "z:" .. tostring(now.zone), name = now.name, words = "Being finished first: " .. FZ.Go(now) .. "." }
    end
    local why, skipped = {}, {}
    for i in ipairs(stops) do why[i] = PL.Why(stops, i, o) end
    local hidden = ns.db.nav.hidden or NONE
    for _, g in ipairs(N.hiddenGoals or NONE) do
        skipped[#skipped + 1] = { goal = g, back = N.HiddenUntilText(hidden[g.key]) or "until you bring it back" }
    end
    return { stops = stops, n = n, why = why, skipped = skipped, waits = N.blockedGoals or NONE, rest = x.rest, secs = ways.secs, none = whyNone() }
end
local labels, labelsFor
function PL.StepText(s)   -- (numbered as in the Flow Router)
    local plan = PL.Plan()
    if labelsFor ~= plan then labels, labelsFor = ns.nav:PlanLabels(plan), plan end
    for i, e in ipairs(plan) do if e == s then return (ns.nav:FormatStop(i, s.goal, labels[i])) end end
    return tostring(s.goal.text or s.goal.title or s.goal.key)
end

-- The route's steps as one string: it changed, or not.
function PL.Sig()
    local out = {}
    for i, s in ipairs(PL.Plan()) do out[i] = tostring(s.goal.key) end
    return table.concat(out, ">")
end
-- Everything the window shows, as one string: nothing new, nothing drawn.
function PL.Seen()
    local N = ns.nav
    return PL.Sig() .. "|" .. #(N.hiddenGoals or NONE) .. "|" .. #(N.blockedGoals or NONE) .. "|" .. PL.OrderWords() .. "|" .. tostring(ns.picks.Choice()) .. "|" .. #ns.focus.Lines()
end

-- Your quest log's verdicts and the way in all, over frames. after: called when there's something new to draw.
local running, again = false, false
function PL.Busy() return running end
function PL.Look(after)
    if ns.inside.Where() then return end
    if running then again = true return end
    local N, FP = ns.nav, ns.flowPlan
    local step = N.Sliced(function(pause)
        local rows = ns.questReview.Rows(pause)
        local res = { order = PL.Sig(), rest = PL.Rest(rows) }
        local n, zones, hard
        res.started, n, zones, hard = PL.Started(rows)
        res.startedWords = PL.StartedWords(n, zones, hard)
        local me, spots = FP.Me(), {}
        for _, st in ipairs((PL.Stops(PL.Plan(), PL.PlaceOf))) do
            if not st.travel then
                for _, s in ipairs(st.steps) do spots[#spots + 1] = { key = st.key, spot = FP.SpotOf(s.point or s.goal.points and s.goal.points[1]) or false } end
            end
        end
        pause()
        if me then res.secs, res.by = PL.Way(me, spots, FP.KeptCost(), N.RUN_SPEED, pause) end
        return res
    end, PL.SLICE_MS)
    local timed = ns.perf.Wrap("Flow Planner: your route's list", function() return step() end)
    running = true
    local function go()
        local ok, fin, res = pcall(timed)
        if ok and not fin then ns.perf.Later(0, go) return end
        running = false
        if ok then PL.extra = res else ns:Log("plan", "the route's list: " .. tostring(fin)) end
        if after then after() end
        if again then again = false; PL.Look(after) end
    end
    ns.perf.Later(0, go)
end
