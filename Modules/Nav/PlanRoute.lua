-------------------------------------------------------------------------------
-- Flow - Nav/PlanRoute.lua
-- The route follows Flow Plan (26.52.51): one stop at a time, until it's done, skipped or can't be done.
--
-- A route mode (RouteMode.lua). While a plan runs, the route is the stop you're on: its quests' steps there, the way to
-- it, the errands a custom route lets through, and a step you picked. Its zones and dungeon runs count as the ones
-- picked. Yours (nav.zonesOn, nav.dungeonRun, nav.focus, the order, your step ticks) are never written, so they're back
-- the moment it ends, is paused or stopped. A zone or run you tick by hand meanwhile is ticked in both.
--
-- ns.db.plan, while it runs (FlowPlan.lua has the ticks):
--   on, paused, n (goes up with each choice of yours), startedAt
--   cur = a stop: { key, has = { [place] = true }, name, words, why, dungeon, cont, quests = { [id] = true },
--           jobs = { { key, what, quest, place } }, at (time()), been, out (in and out of its dungeon) }
--   stops = the later ones, done = { { name, how } }, prev = the stop before, for a moment
--   plan = { [quest] = true }: every quest in it; ran = { [dungeon] = true }, looked = { [zone] = true }: not again;
--   late = { [quest] = true }: its hand-in's stop was skipped; took = { [quest] = true }: taken on the way
--   pick = your custom route's first step, put away meanwhile
-------------------------------------------------------------------------------

local _, ns = ...
local PS, FP = ns.planStops, ns.flowPlan
local PR = {}
ns.planRoute = PR

PR.LOOKS = 3          -- gatherings with nothing left at a stop before it's done
PR.DONE_SECS = 10     -- and seconds
PR.STUCK_SECS = 45    -- and seconds when quests are left there that nothing can be done for
PR.LOGIN_SECS = 25    -- never in the first seconds: the quest log and the quest data come in bit by bit
PR.BACK_SECS = 120    -- a stop just left is gone back to when it has something to do again this soon
PR.AGAIN_SECS = 180   -- the later stops are worked out again this often, whatever happened
PR.WORD = "your plan"
PR.gen = 0            -- gatherings the plan has cut

local function S() return FP.State() end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-- Is the route following it? (Not while a self-test runs, unless it's about this. Professions mode goes in front.)
function PR.On()
    local s = S()
    if s.on ~= true or s.paused or not s.cur then return false end
    if ns.tests and ns.tests.running and not PR.testing then return false end
    return not (ns.profFocus and ns.profFocus.On())
end

-------------------------------------------------------------------------------
-- What's on the route
-------------------------------------------------------------------------------
-- Pure: a stop as it's kept: what following it needs, and no more.
function PR.Light(s, hearth)
    local out = { key = s.key, name = s.name, words = PS.Words(s, { hearth = hearth or s.hearth }), why = s.why, dungeon = s.dungeon, cont = s.cont,
        hearth = s.hearth, has = {}, quests = {}, jobs = {} }
    for k in pairs(s.has) do out.has[k] = true end
    for _, j in ipairs(s.jobs) do
        out.jobs[#out.jobs + 1] = { key = j.key, what = j.what, quest = j.quest, place = j.place, title = j.title, loose = j.loose }
        if j.quest then out.quests[j.quest] = true end
    end
    return out
end

-- Pure: does a step belong to the stop you're on? -> true, and "quest" when it's what the stop is for
--   c: { has, quests, plan, dungeon, cont, me (your continent), any (new quests on the way), zones = { [place] = true }
--        (ticked zones), pick (a step you put first), dungeonOf(id), placeOf(map) -> place key, questKind(kind) -> bool,
--        fits(step) (is an errand one for now?) }
function PR.Keeps(g, c)
    local key = g.key
    if type(key) ~= "string" then return false end
    if c.pick ~= nil and key == c.pick then return true end
    if key:find("^cross:") then return g.toCont == c.cont and c.me ~= c.cont end
    local run = key:match("^dungeon:([^:]+)")
    if run then
        local mine = c.dungeon ~= nil and run == tostring(c.dungeon)
        return mine, mine and "quest" or nil
    end
    local id = PS.QuestOf(key)
    if not id then return not (g.routeKind and c.questKind(g.routeKind)) and c.fits(g) end
    local pickup = key:find("^pickup:") ~= nil
    local hand = not pickup and (g.finished or key:find(":done$")) and true or false
    local inside = not pickup and not hand and c.dungeonOf(id) or nil
    local here = false
    if inside then here = c.dungeon ~= nil and tostring(inside) == tostring(c.dungeon)
    else
        for _, pt in ipairs(g.points or {}) do
            local p = pt.map and c.placeOf(pt.map)
            if p and c.has[p] then here = p break end
        end
    end
    if not here then return false end
    if c.quests[id] or c.plan[id] then return true, "quest" end
    if pickup and (c.any or (here ~= true and c.zones[here])) then return true, "quest" end
    return false
end

local ctx
function PR.Touch() ctx, PR.zones, PR.runs = nil, nil, nil end
local function context()
    local s, w, N = S(), FP.Want(), ns.nav
    if not ctx then
        ctx = { has = s.cur.has, quests = s.cur.quests, plan = s.plan or {}, dungeon = s.cur.dungeon, cont = s.cur.cont, any = w.new == "any", zones = {},
            dungeonOf = function(id) return (FP.DungeonOf(id)) end,
            placeOf = function(map) local z = N.ZoneOf(map) return z and ("z:" .. tostring(z)) or nil end,
            questKind = function(kind) return ns.focus.Replaces(kind) end,
            fits = function(g) return g.routeKind ~= "flightpaths" or ns.focus.FlightFits(g, ns.focus.YardsTo(g)) end }
        for zone in pairs(w.zones) do ctx.zones["z:" .. tostring(zone)] = true end
        for _, j in ipairs(s.cur.jobs) do if j.what == "look" and j.place then ctx.zones[j.place] = true end end
    end
    local me = N:PlayerPos()
    ctx.me = me and me.cont or ctx.me
    ctx.pick = N.selection and N.selection.first or nil
    return ctx
end

-- Pure: drops from `kept` every step that waits for one the plan has cut, and what waits for those: a hand-in at this
-- stop of work at a later one looked ready once its work was off the route. (A run's entrance and your pick stay.)
function PR.DropWaiting(kept, list, pick)
    local cut, again = {}, true
    for _, g in ipairs(list) do cut[g.key] = true end
    for _, g in ipairs(kept) do cut[g.key] = nil end
    while again do
        again = false
        local out = {}
        for _, g in ipairs(kept) do
            local waits = false
            if g.key ~= pick and not g.finished and not g.key:find("^dungeon:") then
                for _, dep in ipairs(g.deps or {}) do
                    if cut[dep] and not (g.softDeps and g.softDeps[dep]) then waits = true break end
                end
            end
            if waits then cut[g.key] = true; again = true else out[#out + 1] = g end
        end
        kept = out
    end
    return kept
end

-- N:Collect's cut.
function PR.Filter(list)
    local c, out, mine = context(), {}, {}
    PR.all = list
    local pickZone
    for _, g in ipairs(list) do
        local keep, quest = PR.Keeps(g, c)
        if keep then out[#out + 1] = g end
        if c.pick and g.key == c.pick then pickZone = ns.nav.GoalZone(g) end
        if quest and not g.optional then mine[g.key] = true end
    end
    out = PR.DropWaiting(out, list, c.pick)
    local kept = {}
    for _, g in ipairs(out) do kept[g.key] = mine[g.key] end
    mine = kept
    if pickZone ~= PR.pickZone then PR.pickZone, PR.zones = pickZone, nil end   -- (a step you picked elsewhere: its zone counts too)
    PR.mine, PR.gen = mine, PR.gen + 1
    PR.kept, PR.of = #out, #list
    return out
end

-- (26.52.63) Why a step is on the route, for its card (WhyHere.lua); nil: not for the plan (an errand on the way).
function PR.Why(g)
    local id = PS.QuestOf(g.key)
    if id and ns.flowPlan.Wants(id) then return "You added its quest to your plan." end
    if PR.mine and PR.mine[g.key] then
        local c = id and context()
        if c and not (c.quests[id] or c.plan[id]) then return "Your plan takes quests you can pick up on the way." end
        return string.format("It's part of your plan (%s).", PR.Title())
    end
    return id and "It's one of your plan's quests." or nil
end

-- The zones and runs that count as picked: every stop's still ahead.
function PR.Zones()
    if not PR.zones then
        local out, s = {}, S()
        for zone in pairs(FP.Want().zones) do out[zone] = true end
        local function add(stop)
            for key in pairs(stop and stop.has or {}) do
                local zone = tonumber(tostring(key):match("^z:(%d+)$"))
                if zone and not ns.nav.IsCity(zone) then out[zone] = true end
            end
        end
        if PR.pickZone then out[PR.pickZone] = true end
        add(s.cur)
        for _, stop in ipairs(s.stops or {}) do add(stop) end
        PR.zones = out
    end
    return PR.zones
end
function PR.Runs()
    if not PR.runs then
        local rec, s, D = {}, S(), ns.dungeons
        local keys = {}
        for key, e in pairs(FP.Want().runs) do
            if not (s.ran and s.ran[tostring(e.dungeon)]) then keys[#keys + 1] = key end
        end
        table.sort(keys)
        local mine
        for _, key in ipairs(keys) do
            local e = FP.Want().runs[key]
            if s.cur and tostring(e.dungeon) == tostring(s.cur.dungeon) then mine = key end
            rec = D.WithRun(rec, key, e.dungeon, e.name)
        end
        -- (The run you're on is the first of them: the map and the key's badge go by it.)
        if mine then local e = FP.Want().runs[mine]; rec = D.WithRun(rec, mine, e.dungeon, e.name) end
        PR.runs = rec
    end
    return PR.runs
end

-------------------------------------------------------------------------------
-- Starting, going on, stopping
-------------------------------------------------------------------------------
-- The route changed hands or stops: everything that kept an answer looks again.
function PR.Changed(why)
    ns:Log("plan", why)
    PR.Touch()
    PR.none = nil
    local N = ns.nav
    N.planDirty = true
    if ns.quests and ns.quests.ZonesPicked then pcall(ns.quests.ZonesPicked, ns.quests) end
    for id in pairs(FP.Want().quests) do if not ns.quests:InLog(id) then ns.quests:MarkDirty() break end end
    if ns.dungeons then ns.dungeons.dirty = true end
    N.RequestCollect("Flow Plan: " .. why)
    -- (A crossing is made from the steps the last gathering left: the new stop's are only known then.)
    C_Timer.After(3, function() N.RequestCollect("Flow Plan: the way there") end)
    if ns.theme then ns.theme:UpdateRoute() end
    ns.routeMode.Update()
    if ns.planView then ns.planView.Paint() end
end
local function yours(s) s.n = (s.n or 0) + 1 end   -- (a choice of yours: LoginPromise.lua, RouteWatch.lua)

-- Your custom route's first step isn't this route's: put away, and back when it ends.
function PR.PutAwayPick()
    local s, N = S(), ns.nav
    s.pick = ns.db.nav.selectedKey or false
    N.selection, ns.db.nav.selectedKey = nil, nil
end
function PR.PutBackPick()
    local s, N = S(), ns.nav
    local key = s.pick or nil
    N.selection, ns.db.nav.selectedKey = key and { first = key } or nil, key
    s.pick = nil
end

-- Pure: a stop's name for a narrow place: of several zones, the first and how many more.
PR.SHORT = 28
function PR.Short(name)
    local first, rest = name:match("^(.-), (.+)$")
    if first then return string.format("%s + %d more", first, select(2, rest:gsub(", ", "")) + 2) end
    first = #name > PR.SHORT and name:match("^(.-) and ")
    return first and (first .. " + 1 more") or name
end
local function stopWords(s)
    if s.wait then return "Your plan: looking for what's next" end
    return string.format("Stop %d of %d: %s", PR.At(), PR.Total(), tostring(s.cur and s.cur.name))
end
function PR.At() return #(S().done or {}) + 1 end
function PR.Total() local s = S() return #(s.done or {}) + (s.cur and 1 or 0) + #(s.stops or {}) end
function PR.Title() return stopWords(S()) end

local function sayStop(s)
    ns:Print(string.format("Flow Plan, stop %d of %d: %s (%s).", PR.At(), PR.Total(), s.cur.name, s.cur.words))
end
local function goTo(s, stop)
    s.cur = stop
    stop.at = time()
end

-- "Start this plan". -> true, or nil and why not
function PR.Start()
    local res, s = FP.result, S()
    if not (res and #res.stops > 0) then return nil, "there's no stop to start with yet" end
    local PF = ns.profFocus
    if PF and PF.On() then PF.Stop() end   -- (the plan is what you asked for last)
    if not s.on or s.paused then PR.PutAwayPick() end
    s.on, s.paused, s.finished, s.prev, s.wait = true, nil, nil, nil, nil
    s.done, s.stops, s.plan, s.startedAt = {}, {}, {}, time()
    s.ran, s.looked = s.ran or {}, s.looked or {}   -- (a stop you skipped before you started stays skipped)
    for id in pairs(res.by) do s.plan[id] = true end
    for i = 2, #res.stops do s.stops[i - 1] = PR.Light(res.stops[i]) end
    goTo(s, PR.Light(res.stops[1]))
    PR.took, PR.sig = res, PR.Sig(s)
    yours(s)
    sayStop(s)
    ns:Print("Your own zones, dungeon runs and custom route wait as they are: they're back when the plan ends, or when you stop it.")
    PR.Changed("started: " .. PR.Total() .. " stops")
    return true
end
function PR.Pause()
    local s = S()
    if not s.on or s.paused then return end
    s.paused = true
    PR.PutBackPick()
    yours(s)
    ns:Print("Flow Plan is paused at " .. tostring(s.cur and s.cur.name) .. ": your usual route is back. Go on from the bar under the Flow Tracker, or /flow plan go.")
    PR.Changed("paused")
end
function PR.GoOn()
    local s = S()
    if not (s.on and s.paused) then return end
    local PF = ns.profFocus
    if PF and PF.On() then PF.Stop() end
    s.paused = nil
    PR.PutAwayPick()
    yours(s)
    if s.cur then sayStop(s) end
    PR.Changed("going on")
    FP.Soon(0)
end
-- The plan is over: your own route is back. The ticks stay.
local function over(s)
    if not s.paused then PR.PutBackPick() end
    s.on, s.paused, s.cur, s.prev, s.wait = nil, nil, nil, nil, nil
    s.stops, s.plan, s.ran, s.looked, s.out, s.took, s.late = nil, nil, nil, nil, nil, nil, nil
end
-- Pure: a stop behind you leaves your own order. (It may stand there again further on: only the first goes.)
function PR.Trim(order, stop)
    for i, e in ipairs(order or {}) do
        for _, p in ipairs(e) do if stop.has[p] then table.remove(order, i) return order end end
    end
    return order
end
-- You put another stop before the one you're on: to that one now, and this one after it. (was, now: the first stop of
-- the list, before and after)
function PR.Moved(was, now)
    local s = S()
    if not (s.on and s.cur) or s.wait or was == now or not PR.Same({ was }, s.cur) then return end
    for i, x in ipairs(s.stops or {}) do if x.key == now.key then table.remove(s.stops, i) break end end
    table.insert(s.stops, 1, s.cur)
    s.prev = nil
    goTo(s, PR.Light(now))
    yours(s)
    sayStop(s)
    PR.Changed("you put " .. s.cur.name .. " first")
end
function PR.Stop()
    local s = S()
    if not s.on then return end
    over(s)
    s.done = nil
    yours(s)
    ns:Print("Flow Plan is stopped: your own zones, dungeon runs and route are back. What you ticked is kept.")
    PR.Changed("stopped")
    FP.Soon(0)
end
local function finish(s)
    local n = #(s.done or {})
    over(s)
    s.finished, s.done, s.order = { n = n, at = time() }, nil, nil
    ns:Print(string.format("Your plan is done: %s. Your own zones, dungeon runs and route are back.", plural(n, "stop", "stops")))
    PR.Changed("done: " .. n .. " stops")
    FP.Soon(0)
end
PR._finish = finish   -- (tests)

-- What a stop has left goes under Later, to be put back there; its run or zone isn't planned again until it's ticked anew.
local function leaveOut(stop, word)
    local s = S()
    s.ran, s.looked = s.ran or {}, s.looked or {}
    PR.Trim(s.order, stop)
    for _, j in ipairs(stop.jobs) do
        if j.what == "run" then s.ran[tostring(stop.dungeon)] = true
        elseif j.what == "look" then s.looked[tostring(j.key):match("^look:(.+)$") or "?"] = true
        elseif word and j.quest and not PR.JobDone(j) then
            -- (A hand-in of work done at another stop: only the hand-in is left out, not the work.)
            if j.loose and s.cur ~= stop then s.late = s.late or {}; s.late[tostring(j.quest)] = true
            else FP.Out()[j.quest] = word end
        end
    end
end
-- A stop you skip in Flow Plan: the one you're on, or a later one (also before the plan is started).
function PR.Skip(stop)
    local s = S()
    if s.on and not s.wait and s.cur and s.cur.key == stop.key then return PR.Next("skip") end
    leaveOut(stop, "skipped")
    if s.on then yours(s) end
    FP.Changed("skipped " .. tostring(stop.name))
end

-- On to the next stop. how: "done", "skip" (you skipped it), "mark" (you called it done) or "stuck" (nothing left
-- there that can be done now)
function PR.Next(how)
    local s = S()
    local cur = s.cur
    if not (s.on and cur) then return end
    if s.wait then return end   -- (between two stops already)
    s.done = s.done or {}
    leaveOut(cur, how ~= "done" and (how == "stuck" and "stuck" or "skipped") or nil)
    s.done[#s.done + 1] = { name = cur.name, how = how == "mark" and "done" or how }
    s.prev = how == "done" and { stop = cur, at = time() } or nil
    if how == "skip" or how == "mark" then yours(s) end
    ns:Print(how == "skip" and ("Skipped " .. cur.name .. ". What was left there is under Later in Flow Plan.")
        or how == "stuck" and ("Nothing more can be done at " .. cur.name .. " now: going on. What was left is under Later in Flow Plan.")
        or ("Done at " .. cur.name .. "."))
    local nextStop = table.remove(s.stops or {}, 1)
    if nextStop then
        goTo(s, nextStop)
        sayStop(s)
    else
        s.wait = true   -- (one more look at what there is, before the plan is called done: PR.Took)
        PR.waitGen = PR.gen
    end
    PR.Changed(string.format("%s: %s", how, cur.name))
    FP.Start()
end

-- Pure: is the first of the new stops the one you're on? (What can be done there now is planned first: FP.Fixed. The
-- same place further down is a second visit, for later.)
function PR.Same(stops, cur)
    local s = stops and stops[1]
    for place in pairs(s and cur.has or {}) do if s.has[place] then return true end end
    return false
end
-- Pure: what a stop you've just left has to do now after all: a stop of that alone, or nil. (A hand-in planned there
-- for later, of work still to do elsewhere, isn't a reason to go back.)
function PR.More(stops, prev, cur)
    for _, s in ipairs(stops) do
        local jobs = {}
        for _, j in ipairs(s.jobs) do
            if j.quest and prev.has[j.place] and not cur.has[j.place] and not j.loose and not next(j.needs or {}) then jobs[#jobs + 1] = j end
        end
        if #jobs > 0 then
            local out = {}
            for k, v in pairs(s) do out[k] = v end
            out.jobs = jobs
            return out
        end
    end
    return nil
end
-- A plan was worked out again: the later stops are its own; the one you're on stays, with what's new there.
function PR.Took(res, ticked)
    local s = S()
    if not s.on or not res or res == PR.took then return end
    PR.took = res
    if s.wait and #res.stops == 0 then
        -- (Not over before the dungeons' quests are read and the route has gathered once more.)
        if res.reading or PR.gen <= (PR.waitGen or 0) then return end
        return finish(s)
    end
    s.plan = {}
    for id in pairs(res.by) do s.plan[id] = true end
    local stops, at = res.stops, nil
    if s.wait then
        s.wait = nil
        goTo(s, PR.Light(stops[1]))
        at = 1
        sayStop(s)
    elseif s.cur then
        if PR.Same(stops, s.cur) then
            at = 1
            local new = PR.Light(stops[at])
            new.at, new.been, new.out, new.here = s.cur.at, s.cur.been, s.cur.out, s.cur.here
            -- (A quest of it that isn't planned again, handed in or in your log still, isn't forgotten: is it done?)
            for id in pairs(s.cur.quests) do if s.plan[id] then new.quests[id] = true end end
            s.cur = new
        elseif ticked and #stops > 0 then
            -- (You unticked what it was for.)
            goTo(s, PR.Light(stops[1]))
            at = 1
            sayStop(s)
        end
    end
    s.stops = {}
    for i, stop in ipairs(stops) do if i ~= at then s.stops[#s.stops + 1] = PR.Light(stop) end end
    PR.Touch()
    local sig = PR.Sig(s)
    if sig ~= PR.sig then PR.sig = sig; PR.Changed("worked out again") end
end
-- What the route goes by, as one word.
function PR.Sig(s)
    local parts = {}
    local function add(t, tag)
        local ks = {}
        for k in pairs(t or {}) do ks[#ks + 1] = tostring(k) end
        table.sort(ks)
        parts[#parts + 1] = tag .. table.concat(ks, ",")
    end
    if s.cur then add(s.cur.has, "h"); add(s.cur.quests, "q") end
    add(s.plan, "p")
    add(FP.Want().zones, "z")
    parts[#parts + 1] = tostring(FP.Want().new)
    for _, stop in ipairs(s.stops or {}) do add(stop.has, "s") end
    return table.concat(parts, "|")
end

-------------------------------------------------------------------------------
-- Is the stop done?
-------------------------------------------------------------------------------
local function ready(id)
    for _, q in ipairs(ns.quests and ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        if q.id == id then return q.complete and true or false end
    end
    return false
end
-- Pure: is one job done? o: { inLog, ready (finished, to hand in), completed (turned in), there (its step is still gathered),
-- runDone }
function PR.Settled(what, o)
    if what == "hand" then return not o.inLog end
    if what == "take" then return o.inLog or o.completed or false end
    if what == "do" then return not o.inLog or o.ready or not o.there end
    if what == "run" then return o.runDone and true or false end
    return o.been and true or false   -- (quests to pick up: once you've been there, whatever the route has of them is what's left)
end
function PR.JobDone(j)
    local Q, id = ns.quests, j.quest
    local there = false
    for _, g in ipairs(PR.all or {}) do if g.key == j.key then there = true break end end
    return PR.Settled(j.what, { inLog = id and Q:InLog(id), ready = id and ready(id), completed = id and Q:IsCompleted(id), there = there or PR.all == nil,
        runDone = j.what == "run" and PR.RunDone(S().cur), been = S().cur and S().cur.here })
end
-- Pure: a run is done when its quests are: you've been in and come out, or had quests for it and none is left to do.
function PR.RunOver(been, out, had, left)
    if left > 0 then return false end
    return (been and out or had) and true or false
end
function PR.RunDone(cur)
    local had, left = false, 0
    for id in pairs(cur and cur.quests or {}) do
        if tostring(FP.DungeonOf(id)) == tostring(cur.dungeon) then
            had = true
            if ns.quests:InLog(id) and not ready(id) then left = left + 1 end
        end
    end
    return PR.RunOver(cur and cur.been, cur and cur.out, had, left)
end
-- How many of the stop's steps can be done now; and why the first that can't be, can't.
function PR.Left()
    local N, n, why = ns.nav, 0, nil
    for _, l in ipairs({ N:Goals() or {}, N.alongGoals or {} }) do
        for _, g in ipairs(l) do if PR.mine and PR.mine[g.key] then n = n + 1 end end
    end
    local me = N:PlayerPos()
    for _, g in ipairs(N.blockedGoals or {}) do
        if PR.mine and PR.mine[g.key] then
            -- (Waiting only for the way there: it's still to be done.)
            local ok, away = pcall(N.AwayCont, type(g.awayRoot) == "table" and g.awayRoot or g, me and me.cont)
            if me and ok and away ~= nil and away == S().cur.cont then n = n + 1
            else why = why or (tostring(g.title or g.text) .. ": " .. tostring(g.blockedBy or "it waits")) end
        end
    end
    return n, why
end
-- Pure: nothing was left for so long: "done", "stuck" or nil (wait). all: every job is done; dungeon: it's a run
function PR.Verdict(secs, looks, all, dungeon)
    if looks < PR.LOOKS then return nil end
    if all then return secs >= PR.DONE_SECS and "done" or nil end
    -- (A run with quests left is yours to call done: you may be on the way back in.)
    if dungeon then return nil end
    return secs >= PR.STUCK_SECS and "stuck" or nil
end

-- Where nothing is judged: in a dungeon, and on a flight. (26.52.67: functions of their own, so the self-tests can say
-- where you are. One failed for being run while you flew.)
function PR.Inside() return IsInInstance ~= nil and (IsInInstance()) and true or false end
function PR.OnTaxi() return UnitOnTaxi ~= nil and ns.rotation ~= nil and ns.rotation.Yes(UnitOnTaxi("player"), false) and true or false end

function PR.Tick()
    local s, N = S(), ns.nav
    if not PR.On() or not N then return end
    local now = GetTime()
    if now - (PR.loadedAt or now) < PR.LOGIN_SECS then return end
    if s.wait then
        if PR.gen > (PR.waitGen or 0) then FP.Soon(0) end
        return
    end
    -- (Quests to pick up in a zone come in without an event: looked at again now and then.)
    if not FP.Busy() and now - math.max(FP.result and FP.result.at or 0, PR.again or 0) > PR.AGAIN_SECS then PR.again = now; FP.Soon(0) end
    local cur = s.cur
    local inn = ns.db.nav.dungeonIn
    if cur.dungeon and inn and inn.key == cur.dungeon and (not inn.left or inn.left >= (cur.at or 0)) then
        cur.been, cur.out = true, inn.left and true or nil
    end
    if PR.Inside() then return end
    local okH, at = pcall(ns.questGroups.Here)
    if okH and at and at.zone and cur.has[at.zone] then cur.here = true end
    if PR.OnTaxi() then return end
    -- The stop just left has something to do after all (a quest that follows, taken where it was handed in).
    local prev = s.prev
    if prev then
        if time() - prev.at > PR.BACK_SECS then s.prev = nil
        else
            local ok, here = pcall(ns.questGroups.Here)
            local more = ok and here and here.zone and prev.stop.has[here.zone] and FP.result and PR.More(FP.result.stops, prev.stop, cur)
            if more then
                table.insert(s.stops, 1, cur)
                table.remove(s.done)
                goTo(s, PR.Light(more))
                s.prev = nil
                ns:Print("There's more to do at " .. s.cur.name .. ": back to it first.")
                PR.Changed("back to " .. s.cur.name)
                FP.Soon(0)
                return
            end
        end
    end
    local n = PR.Left()
    local me = N:PlayerPos()
    -- (On the other side of the sea still: whatever is there can't be judged from here.)
    if n > 0 or PR.mine == nil or not me then PR.none = nil return end
    PR.none = PR.none or { at = now, gen = PR.gen, asked = now }
    local all = true
    for _, j in ipairs(cur.jobs) do if not PR.JobDone(j) then all = false break end end
    local verdict = PR.Verdict(now - PR.none.at, PR.gen - PR.none.gen, all, cur.dungeon ~= nil or me.cont ~= cur.cont)
    if verdict then return PR.Next(verdict) end
    if now - PR.none.asked >= 3 then
        PR.none.asked = now
        N.RequestCollect("Flow Plan: is this stop done?")
    end
end

-------------------------------------------------------------------------------
-- The route mode
-------------------------------------------------------------------------------
-- A step you pick goes first, then the plan goes on; "Add to my custom route" adds to it, and it waits.
function PR.TakePick(nav, key, toCustom)
    if key and toCustom then
        if key:find("^cross:") then return true end   -- (the line that needs the crossing is added by Crossings.lua)
        local text
        for _, g in ipairs(PR.all or {}) do if g.key == key then text = g.text or g.title end end
        local lines = #ns.db.nav.focus
        local title = ns.focus.AddKey(key, text)
        if #ns.db.nav.focus > lines then ns:Print("Custom route: " .. tostring(title or text or "a step") .. " added.") end
        return true   -- (N.CustomAdd says that it waits)
    end
    if key == nil then
        nav.selection, ns.db.nav.selectedKey, nav.planDirty = nil, nil, true
        nav.RequestCollect("a pick cleared")
    else nav:PutFirst(key) end
    return true
end

function PR.MenuItems()
    local s = S()
    if not s.on then return nil end
    local out = {}
    local function add(text, func, tip) out[#out + 1] = { text = text, func = func, tip = tip } end
    if s.paused then
        add("Go on with your plan" .. (s.cur and (" (" .. s.cur.name .. ")") or ""), PR.GoOn, "The route follows your plan again, from the stop you were on.")
    else
        local nextStop = s.stops and s.stops[1]
        add("Skip this stop" .. (nextStop and (": on to " .. nextStop.name) or ""), function() PR.Next("skip") end,
            "What's left at this stop goes under Later in Flow Plan, where you can put it back.")
        add("Done here", function() PR.Next("mark") end, "You're done at this stop: on to the next. What's left goes under Later, as when you skip it.")
        add("Pause your plan", PR.Pause, "Your usual route is back until you go on. The plan keeps its place.")
    end
    add("Stop your plan", PR.Stop, "Your own zones, dungeon runs and route are back. What you ticked in Flow Plan is kept.")
    add("Open Flow Plan", function() ns.planView.Show() end, ns.planView.TIP)
    return out
end
function PR.Tip()
    local s = S()
    if not s.cur then return { "Flow Plan" } end
    local out = { s.paused and "Flow Plan, paused" or stopWords(s), s.cur.words .. ".", tostring(s.cur.why) }
    local nextStop = s.stops and s.stops[1]
    if nextStop then out[#out + 1] = "Next: " .. nextStop.name .. " (" .. nextStop.words .. ")." end
    out[#out + 1] = "Click: skip it, pause or stop the plan."
    return out
end
function PR.Empty()
    local s = S()
    if s.wait then return "Looking for what's next in your plan..." end
    local _, why = PR.Left()
    if why then return "Nothing at " .. s.cur.name .. " can be done now. " .. why end
    if s.cur.dungeon and not PR.RunDone(s.cur) then
        return s.cur.name .. " still has quests of yours. Going back in? If not: Done here, on the bar under the Flow Tracker."
    end
    return "Nothing left at " .. s.cur.name .. ": your plan goes on in a moment."
end

ns:Register("routeMode", "plan", {
    order = 10, word = PR.WORD, on = PR.On, zones = PR.Zones, runs = PR.Runs, filter = PR.Filter, pick = PR.TakePick,
    setZone = function(zone, on) FP.SetZone(zone, on) end,
    setRun = function(key, on) FP.SetRun(key, on) end,
    aside = function() if type(PR.all) == "table" then return PR.all, PR.WORD end end,
    asideBy = function(words) if words == PR.WORD then return PR.WORD, "pause or stop it" end end,
    title = PR.Title, empty = PR.Empty, why = PR.Why,
    short = function() local s = S() return s.wait and PR.Title() or string.format("Stop %d of %d: %s", PR.At(), PR.Total(), PR.Short(tostring(s.cur.name))) end, menu = function() local out = PR.MenuItems() table.insert(out, 1, { title = true, text = "Your plan" }) return out end, tip = PR.Tip,
    idle = function()
        local s = S()
        if not s.on or not s.cur then return nil end
        if ns.profFocus and ns.profFocus.On() and not s.paused then return "Your plan waits for professions mode" end
        return s.paused and ("Plan paused at " .. tostring(s.cur.name)) or nil
    end,
    refuses = function() return FP.Want().new ~= "any" and "your plan takes no new quests but its own (Flow Plan, New quests)" or "your plan picks up new quests only at the stop you're on" end,
    choice = function() return "plan" .. tostring(S().n or 0) end,
})

-- What the plan holds on to when it's worked out again.
function FP.Fixed()
    local s = S()
    return { first = s.on and s.cur and not s.wait and s.cur.has or nil, order = s.order }
end
FP.wants[#FP.wants + 1] = function() local s = S() return s.on == true and not s.paused end
FP.watchers[#FP.watchers + 1] = function()
    local ticked = FP.ticked
    if FP.result ~= PR.took and not FP.failed then FP.ticked = nil; PR.Took(FP.result, ticked) end
end

-- "Anything on the way": a quest taken while the plan runs is in it, when it can be done.
ns:On("QUEST_ACCEPTED", function(a, b)
    if not PR.On() or FP.Want().new ~= "any" then return end
    local id = ns.hearth.AcceptedId(a, b)
    local s = S()
    s.took = s.took or {}
    if id then s.took[id] = true end
end)

ns:OnLoad(function()
    PR.loadedAt = GetTime()
    ns.perf.Every(2, "Flow Plan: is the stop done? (every 2 s)", function() PR.Tick() end, { calm = true })
    -- (After a reload: the later stops are worked out again once the quest log is in.)
    C_Timer.After(PR.LOGIN_SECS, function() if S().on then PR.Touch(); FP.Soon(0) end end)
end)
