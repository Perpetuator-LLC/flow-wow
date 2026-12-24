-------------------------------------------------------------------------------
-- Flow - Nav/FlowPlan.lua
-- Flow Plan (26.52.49): you tick what you want to do, Flow shows it as a short list of stops.
--
-- This file keeps the ticks (ns.db.plan, one character's own) and reads the game for PlanStops.lua, which does the
-- thinking. PlanView.lua is the window. docs/proposals/FLOW-PLAN.md: how it all fits.
--
-- ns.db.plan = {
--   want = { clean, fast, new = "plan" | "any", runs = { [run key] = { dungeon, name } }, zones = { [zone map] = name },
--            quests = { [id] = title } },
--   out = { [quest id] = true } (left out: you skipped its stop), point (the window's place),
--   order = { { place, ... }, ... } (your own order of the stops: PS.OrderOf; nil: Flow's) }
--
-- The plan is worked out a piece a frame (Nav.lua N.Sliced), when the window is open and something changed.
-------------------------------------------------------------------------------

local _, ns = ...
local PS = ns.planStops
local FP = {}
ns.flowPlan = FP

FP.SLICE_MS = 3      -- milliseconds a frame it may take
FP.SETTLE = 0.4      -- seconds after a change before it's worked out again (quests come in bunches)
FP.result = nil      -- { stops, rest, notes, by, sig, at }
FP.watchers = {}     -- { fn }: called when a plan is ready, or what's ticked changed

ns:OnLoad(function(saved)
    saved.plan = saved.plan or {}
end)
ns:PerCharacter("plan")

function FP.State()
    local st = ns.db and ns.db.plan
    if type(st) ~= "table" then return { want = {} } end
    return st
end
-- What's ticked. The first time: tidying up, and the dungeon runs you have on your route that still hold something.
function FP.Want()
    local st = FP.State()
    if type(st.want) ~= "table" then
        st.want = { clean = true, new = "plan", runs = {}, zones = {}, quests = {} }
        local D = ns.dungeons
        for _, key in ipairs(D and D.PreparedKeys and D:PreparedKeys() or {}) do
            local run = D:Run(key)
            if run and not run.empty and not run.finished then st.want.runs[key] = { dungeon = run.dungeon, name = run.name } end
        end
    end
    local w = st.want
    w.runs, w.zones, w.quests, w.new = w.runs or {}, w.zones or {}, w.quests or {}, w.new or "plan"
    return w
end
function FP.Out()
    local st = FP.State()
    st.out = st.out or {}
    return st.out
end

local function tell()
    for _, fn in ipairs(FP.watchers) do
        local ok, err = pcall(fn)
        if not ok then ns:Log("plan", "drawing it: " .. tostring(err)) end
    end
end
-- Something ticked changed. why: for the log.
FP.turn = 0   -- goes up with every change of yours: a plan begun before it is thrown away
function FP.Changed(why)
    ns:Log("plan", tostring(why))
    FP.turn = FP.turn + 1
    FP.ticked = true   -- (PlanRoute.lua: a plan that runs goes by it at once)
    ns.planRoute.Touch()
    FP.Soon(0)
    tell()
end

-------------------------------------------------------------------------------
-- The ticks
-------------------------------------------------------------------------------
function FP.SetClean(on) FP.Want().clean = on and true or false; FP.Changed("clean up my quest log " .. (on and "on" or "off")) end
function FP.SetFast(on) FP.Want().fast = on and true or false; FP.Changed("as fast as I can " .. (on and "on" or "off")) end
function FP.SetNew(which) FP.Want().new = which == "any" and "any" or "plan"; FP.Changed("new quests: " .. FP.Want().new) end
-- (Ticked or unticked again: a stop you went on from counts as not visited.)
local function anew(field, key) local t = FP.State()[field] if t and key ~= nil then t[tostring(key)] = nil end end
function FP.SetRun(key, on, name, dungeon)
    local D = ns.dungeons
    local run = D and D.Run and D:Run(key)
    FP.Want().runs[key] = on and { dungeon = run and run.dungeon or dungeon or tostring(key):match("^(.-):"), name = run and run.name or name or "?" } or nil
    anew("ran", run and run.dungeon or dungeon)
    FP.Changed("run " .. tostring(name or run and run.name or key) .. (on and " ticked" or " unticked"))
end
function FP.SetZone(zone, on, name)
    FP.Want().zones[zone] = on and (name or ns.nav.ZoneNameOf(zone)) or nil
    anew("looked", zone)
    FP.Changed("zone " .. tostring(name or zone) .. (on and " ticked" or " unticked"))
end
function FP.SetQuest(id, on, title)
    FP.Want().quests[id] = on and (title or tostring(id)) or nil
    if on then FP.Out()[id] = nil; ns.quests:MarkDirty() end   -- (one you don't have yet: the quest data is looked through for it)
    FP.Changed("quest " .. tostring(title or id) .. (on and " ticked" or " unticked"))
end
-- A quest added by name that you don't have: the route asks its giver's zone for it (QuestData.lua, Goals.lua).
function FP.Wants(id)
    local s = FP.State()
    return s.on == true and not s.paused and s.want ~= nil and (s.want.quests or {})[id] ~= nil
end
-- A stop put somewhere else by you. from, to: places in FP.result.stops. -> where it landed, and why no further
function FP.Move(from, to)
    local res, st = FP.result, FP.State()
    local stops = res and res.stops or {}
    if not stops[from] then return nil end
    to = math.max(1, math.min(#stops, to))
    local at, later, earlier, job = PS.MoveTo(stops, from, to)
    local why = later and PS.CantWords(later, earlier, job) or nil
    if at == from then return at, why end
    local list = {}
    for i, s in ipairs(stops) do list[i] = s end
    table.insert(list, at, table.remove(list, from))
    local was = stops[1]
    res.stops, st.order = list, PS.OrderOf(list)   -- (seen at once; the reasons follow when it's worked out)
    ns.planRoute.Moved(was, list[1])
    FP.Changed(string.format("%s moved from %d to %d", tostring(stops[from].name), from, at))
    return at, why
end
function FP.FlowsOrder()
    FP.State().order = nil
    FP.Changed("the order is Flow's again")
end
-- A quest you left out (its stop skipped) is back in.
function FP.BringBack(id)
    FP.Out()[id] = nil
    anew("late", id)
    anew("ran", (FP.DungeonOf(id)))
    FP.Changed("quest " .. tostring(id) .. " back in the plan")
end
-- Pure: is anything ticked at all?
function FP.Anything(w)
    return (w.clean or w.fast or next(w.runs or {}) or next(w.zones or {}) or next(w.quests or {})) and true or false
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function spotOf(pt)
    local N = ns.nav
    if not pt then return nil end
    if pt.wx and pt.cont ~= nil then return { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map } end
    if not (pt.map and pt.x and N and N.ToWorld) then return nil end
    local ok, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont ~= nil and wx and { cont = cont, wx = wx, wy = wy, map = pt.map } or nil
end
FP.SpotOf = spotOf

local function dungeonOf(id)
    local D = ns.dungeons
    local name = D and D.Of and D.Of(id) or nil
    if not name then return nil end
    local _, key = D.AreasOf(name)
    return key or name, name
end
FP.DungeonOf = dungeonOf
-- PS.Read's lookups. me: where you are (the nearest of a dungeon's entrances is the one meant).
function FP.Lookups(me)
    local N, D = ns.nav, ns.dungeons
    return {
        spot = spotOf, dungeonOf = dungeonOf,
        zoneOf = function(map) return N.ZoneOf(map) end,
        nameOf = function(zone) return N.ZoneNameOf(zone) end,
        isCity = function(zone) return N.IsCity(zone) end,
        entrance = function(key) return spotOf(D and D.EntranceFor and D:EntranceFor(key, me) or nil) end,
    }
end

-- Where you are, as a spot with its place's key; inside a dungeon, its entrance. nil: the game doesn't say.
function FP.Me()
    local N, D = ns.nav, ns.dungeons
    local ok, here = pcall(ns.questGroups.Here)
    local place = ok and here and here.zone or nil
    local p = N and N.PlayerPos and N:PlayerPos() or nil
    local inside = place and tostring(place):match("^d:(.+)$")
    if inside and D then
        local _, key = D.AreasOf(inside)
        local spot = key and spotOf(D:EntranceFor(key))
        if spot then spot.place = place return spot end
    end
    if p and p.wx and p.cont ~= nil then return { cont = p.cont, wx = p.wx, wy = p.wy, map = p.map, place = place } end
    return nil
end

-- A quest to take for a run that isn't on your route yet: its job, from the dungeon's own quest data.
local function takeJob(id, title)
    local D = ns.dungeons
    local ok, pt = pcall(D.GiverPoint, id)
    local spot = ok and spotOf(pt)
    if not spot then return nil end
    return { key = "pickup:" .. id, quest = id, what = "take", spot = spot, needs = {}, title = title or ns.questReview.QuestName(id) or ("quest " .. id) }
end
-- The ticked runs as PS.Pick wants them. reading: the dungeons' quests aren't read yet.
function FP.Runs(w)
    local D, out, missing = ns.dungeons, {}, {}
    local keys = {}
    for key in pairs(w.runs) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local run = D and D.Run and D:Run(key)
        local kept = w.runs[key]
        if run then
            local _, name = nil, nil
            for _, id in ipairs(run.quests or {}) do name = name or D.Of(id) end
            local e = D:EntranceFor(run.dungeon)
            local r = { key = key, dungeon = run.dungeon, name = name or e and e.name or run.name, title = run.name, takes = {}, opens = {}, quests = run.quests or {},
                finished = run.finished or nil, empty = run.empty or nil }
            local seen = {}
            local function take(id, title)
                if seen[id] or ns.quests:InLog(id) then return end
                seen[id] = true
                local j = takeJob(id, title)
                if j then r.takes[#r.takes + 1] = j end
            end
            for _, id in ipairs(run.pickups or {}) do take(id) end
            for _, st in ipairs(run.leadIns or {}) do
                -- (Only what you can take now: a later part's giver doesn't offer it yet.)
                local ok, raw = pcall(ns.quests.QuestieGet, ns.quests, "GetQuest", st.id)
                if not ok or raw == nil or D.TakeNow(raw) then take(st.id, st.name) end
            end
            for _, u in ipairs(run.opens or {}) do for _, st in ipairs(u.steps or {}) do r.opens[st.id] = true end end
            out[#out + 1] = r
        else
            missing[#missing + 1] = kept.name or key
        end
    end
    return out, missing
end

-- Quests to pick up in a zone you can take now, by the last look at the quest data (WhereNext.lua). nil: not known.
function FP.ToTake(zone)
    local W = ns.whereNext
    if not W or not W.forLevel or not W.byUi then return nil end
    local z = W.byUi[zone]
    return z and W.Take(z) or 0
end
-- The zones to quest in: those you ticked, and with "as fast as I can" the one worth most at your level.
function FP.Looks(w, me)
    local N, W, out, seen = ns.nav, ns.whereNext, {}, {}
    local function add(zone, name, n, asked)
        if seen[zone] then return end
        local spot = spotOf({ map = zone, x = 0.5, y = 0.5 })
        if spot and n > 0 then
            seen[zone] = true
            out[#out + 1] = { zone = zone, name = name, spot = spot, n = n, asked = asked }
        end
    end
    for zone, name in pairs(w.zones) do add(zone, name, FP.ToTake(zone) or 0, true) end
    if w.fast and W then
        if W.ByZone then pcall(W.ByZone) end
        local best
        for ui, z in pairs(W.byUi or {}) do
            local near = me and z.away ~= true
            local worth = (z.suggested and z.xp or 0) * (near and 1.5 or 1)   -- (this side of the sea before the other)
            if W.Take(z) > 0 and worth > 0 and (not best or worth > best.worth) then best = { zone = ui, worth = worth, n = W.Take(z) } end
        end
        if best then add(best.zone, N.ZoneNameOf(best.zone), best.n, false) end
    end
    return out
end

-- Flow's own travel costs, in yards of running (HearthWhere.lua): on foot, flights, boats and zeppelins, travel spells.
function FP.Cost()
    local W, C, T, N = ns.hearthWhere, ns.crossings, ns.transit, ns.nav
    local speed = N.RUN_SPEED or 7
    local lands = {}
    local ok, mine = pcall(function() return ns.travelSpells.Mine() end)
    for _, s in ipairs(ok and mine or {}) do lands[#lands + 1] = spotOf({ map = s.map, x = 0.5, y = 0.5 }) end
    return W.CostFn(C.OnwardFn(), C.List(), lands, W.RIDE * speed, (T.CAST + T.LOAD) * speed)
end
-- The answers are kept while nothing about travel changed: a tick more asks only for the new places.
local kept, keptFor = {}, nil
local function spotKey(s) return string.format("%s:%d:%d", tostring(s.cont), math.floor(s.wx / 50), math.floor(s.wy / 50)) end
function FP.KeptCost()
    local FN = ns.flightNet
    local sig = tostring(FN and FN.gen) .. "|" .. tostring(UnitLevel("player"))
    if sig ~= keptFor then kept, keptFor = {}, sig end
    local n = 0
    for _ in pairs(kept) do n = n + 1 end
    if n > 3000 then kept = {} end
    local cost
    return function(a, b)
        local key = spotKey(a) .. ">" .. spotKey(b)
        local v = kept[key]
        if v == nil then
            cost = cost or FP.Cost()
            v = cost(a, b) or false
            kept[key] = v
        end
        return v or nil
    end
end

-- The best inn of the plan (HearthWhere.lua's last answer): the place where the hearthstone is worth setting, or nil.
function FP.HearthPlace()
    local W, H, N = ns.hearthWhere, ns.hearth, ns.nav
    if not (W and W.now and H and H.On and H.On()) then return nil end
    local best
    for cont in pairs(W.now.over or {}) do
        local e = W.ForCrossing(cont)
        if e and (not best or e.score > best.score) then best = e end
    end
    if not best then
        local e = W.now.ranked and W.now.ranked[1]
        if e and e.key ~= W.now.home then
            local _, _, ok = W.Judge(e.key)
            if ok then best = e end
        end
    end
    local zone = best and N.ZoneOf(best.inn.spot.map)
    return zone and ("z:" .. tostring(zone)) or nil, best and best.inn.town or nil
end

-------------------------------------------------------------------------------
-- Working it out
-------------------------------------------------------------------------------
local rowsTimed
-- Everything there is to know for a plan, read in one go (its own frame). -> snapshot, or nil and why not
function FP.Read()
    local N, QR = ns.nav, ns.questReview
    rowsTimed = rowsTimed or (ns.perf and ns.perf.Wrap and ns.perf.Wrap("Flow Plan: your quest log", QR.Rows)) or QR.Rows
    local me = FP.Me()
    if not me then return nil, "Flow can't tell where you are yet." end
    return { me = me, rows = rowsTimed(), goals = N.allSteps or N:Goals() or {}, looks = FP.Lookups(me) }
end

-- Pure but for `pause` and the cost: a snapshot and the ticks to a plan.
--   want: PS.Pick's; o: PS.Order's { first, order }
function FP.Build(snap, want, cost, o, pause)
    local r = PS.Read(snap.goals, snap.rows, snap.looks)
    if pause then pause() end
    local jobs, places, by, out, notes = PS.Pick(r, want)
    if pause then pause() end
    local made = PS.Make(jobs, places, snap.me, cost, o, pause)
    for _, j in ipairs(made.stuck or {}) do
        notes[#notes + 1] = tostring(j.title) .. " can't be done in this plan: something it needs isn't in it."
    end
    local rest = PS.Rest(r, by, out, made.far)
    return { stops = made.stops, rest = rest, after = made.after, notes = notes, by = by, out = out, places = places, read = r, quests = #r.order }
end

local running, again, timer, turn = nil, false, nil, 0
FP.failed = nil
function FP.Busy() return running ~= nil or timer ~= nil end
-- Once something changed: works the plan out in `secs`, unless nobody wants it. fn: called when it's ready
function FP.Soon(secs)
    if not FP.Wanted() then return end
    if running then again = true return end
    if timer then return end
    timer = true
    C_Timer.After(secs or FP.SETTLE, function() timer = nil; FP.Start() end)
end
-- Does anybody look? (PlanView.lua: the window is open.)
FP.wants = {}
function FP.Wanted()
    for _, fn in ipairs(FP.wants) do local ok, yes = pcall(fn) if ok and yes then return true end end
    return false
end
-- What PS.Order holds on to: FP.Fixed (PlanRoute.lua).

-- Pure: the runs and zones whose stop you've been to, or went on from, aren't planned a second time. (A run's finished
-- quests still are: handing them in is part of it.)
function FP.LeaveOut(runs, looks, st)
    for _, r in ipairs(runs) do r.been = st.ran and st.ran[tostring(r.dungeon)] or nil end
    for i = #looks, 1, -1 do if st.looked and st.looked[tostring(looks[i].zone)] then table.remove(looks, i) end end
end

-- One plan, start to end. pause: N.Sliced's (nil: in one go, as the tests do).
function FP.Work(pause)
    local w = FP.Want()
    if not FP.Anything(w) then
        return { stops = {}, rest = {}, after = {}, notes = {}, by = {}, out = {}, empty = true, quests = 0 }
    end
    local snap, why = FP.Read()
    if not snap then return nil, why end
    if pause then pause() end
    local runs, missing = FP.Runs(w)
    local looks = FP.Looks(w, snap.me)
    FP.LeaveOut(runs, looks, FP.State())
    if pause then pause() end
    local zones, asks, nowhere = {}, {}, {}
    for zone in pairs(w.zones) do zones["z:" .. tostring(zone)] = true end
    for id, title in pairs(w.quests) do
        if not ns.quests:InLog(id) and not ns.quests:IsCompleted(id) then
            local j = takeJob(id, title)
            if j then asks[#asks + 1] = j else nowhere[#nowhere + 1] = tostring(title) end
        end
    end
    local want = { clean = w.clean, fast = w.fast, new = w.new, zones = zones, quests = w.quests, asks = asks, runs = runs, looks = looks, out = FP.Out(), took = FP.State().took, late = FP.State().late,
        level = UnitLevel("player") }
    local res = FP.Build(snap, want, FP.KeptCost(), FP.Fixed(), pause)
    local D = ns.dungeons
    for _, name in ipairs(missing) do
        table.insert(res.notes, 1, (D and D.Available and D:Available()) and ("Flow is still reading what " .. tostring(name) .. " has for you.")
            or ("Flow reads the dungeons' quests from Questie's quest data: with it, " .. tostring(name) .. " joins the plan."))
    end
    table.sort(nowhere)
    for _, title in ipairs(nowhere) do res.notes[#res.notes + 1] = "Flow doesn't know who gives " .. title .. ", so it isn't in the plan." end
    local place, town = FP.HearthPlace()
    if place then
        for _, s in ipairs(res.stops) do if s.has[place] then s.hearth = town or s.name break end end
    end
    res.reading = #missing > 0 or nil
    return res
end

local function done(ok, res, why)
    running = nil
    -- (You ticked or moved something meanwhile: this one is of before that, and would undo it on the screen.)
    if turn ~= FP.turn then again = false; FP.Start() return end
    if ok and res then
        FP.failed = nil
        res.at = GetTime()
        FP.result = res
        local names = {}
        for i, s in ipairs(res.stops) do names[i] = s.name end
        local line = string.format("%d stops: %s", #names, #names > 0 and table.concat(names, " > ") or "none")
        if line ~= FP.said then FP.said = line; ns:Log("plan", line) end
        -- (The dungeons' quests or the zones weren't read yet: again when they are.)
        if res.reading then FP.Soon(3) end
    else
        FP.failed = why or tostring(res)
        ns:Log("plan", "not worked out: " .. tostring(FP.failed))
    end
    tell()
    if again then again = false; FP.Soon() end
end
function FP.Start()
    if running then again = true return end
    local N = ns.nav
    local why
    local step = N.Sliced(function(pause) local res, w = FP.Work(pause); why = w; return res end, FP.SLICE_MS)
    local timed = ns.perf and ns.perf.Wrap and ns.perf.Wrap("Flow Plan: the stops", function() return step() end) or step
    running, turn = true, FP.turn
    local function go()
        local ok, fin, res = pcall(timed)
        if not ok then done(false, fin) return end
        if fin then done(true, res, why) return end
        C_Timer.After(0, go)
    end
    go()
end

-------------------------------------------------------------------------------
-- What can be ticked
-------------------------------------------------------------------------------
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
-- Pure: a run's row: "3 quests", "no quests for you", "all done".
function FP.RunWords(run)
    if run.finished then return "quests all done" end
    if run.empty or (run.count or 0) == 0 then return "no quests for you" end
    return plural(run.count, "quest", "quests")
end
-- Pure: a zone's: "3 in your log, 5 to pick up".
function FP.ZoneWords(inLog, take)
    local parts = {}
    if (inLog or 0) > 0 then parts[1] = inLog .. " in your log" end
    if (take or 0) > 0 then parts[#parts + 1] = take .. " to pick up" end
    return #parts > 0 and table.concat(parts, ", ") or "nothing for you now"
end
-- A run as a row of the lists.
function FP.RunRow(run)
    local on = FP.Want().runs[run.key] ~= nil
    return { key = run.key, name = run.name, words = FP.RunWords(run), n = run.count or 0, on = on,
        stale = on and (run.finished or nil), dungeon = run.dungeon, lo = run.lo, hi = run.hi }
end
-- Pure: one quiet line for what you ticked that has nothing left for you, or nil. dungeons, zones: the lists' rows;
-- quests: { { title, done } }, those you added by name
function FP.StaleLine(dungeons, zones, quests)
    local parts = {}
    for _, d in ipairs(dungeons or {}) do if d.stale then parts[#parts + 1] = string.format("%s (your quests there are all done)", d.name) end end
    for _, z in ipairs(zones or {}) do if z.stale then parts[#parts + 1] = string.format("%s (nothing for you there now)", z.name) end end
    for _, q in ipairs(quests or {}) do if q.done then parts[#parts + 1] = string.format("%s (handed in)", q.title) end end
    return #parts > 0 and "Ticked, but no longer of use: " .. table.concat(parts, ", ") .. "." or nil
end
-- The quests you added by name: { { id, title, done, words } }, A to Z.
function FP.Quests()
    local out, Q = {}, ns.quests
    for id, title in pairs(FP.Want().quests) do
        local over = not Q:InLog(id) and Q:IsCompleted(id) or false
        out[#out + 1] = { id = id, title = tostring(title), done = over, words = over and "handed in" or Q:InLog(id) and "in your log" or "to pick up" }
    end
    table.sort(out, function(a, b) return a.title < b.title end)
    return out
end
-- The dungeons at your level (and any you've ticked): { { key, name, words, n, on } }, those with quests first.
-- nil: not read yet, or no quest data; and which.
function FP.Dungeons()
    local D, w = ns.dungeons, FP.Want()
    if not (D and D.Available and D:Available()) then return nil, "none" end
    if not D:Runs() then return nil, "reading" end
    local out, seen = {}, {}
    local function add(run)
        if not run or seen[run.key] then return end
        seen[run.key] = true
        out[#out + 1] = FP.RunRow(run)
    end
    for _, run in ipairs(D:AtLevel()) do add(run) end
    for key, e in pairs(w.runs) do
        if not seen[key] then
            local run = D:Run(key)
            if run then add(run) else out[#out + 1] = { key = key, name = e.name, words = "not known at your level", n = 0, on = true, dungeon = e.dungeon } end
        end
    end
    table.sort(out, function(a, b)
        if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end
        if (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- The zones with something of yours in your log, those you ticked and those Flow suggests:
-- { { zone, name, inLog, take, words, on, stale } }, those with most in your log first.
function FP.Zones()
    local N, W, w = ns.nav, ns.whereNext, FP.Want()
    local by, out = {}, {}
    local function row(zone)
        if zone == nil or N.IsCity(zone) then return nil end
        local r = by[zone]
        if not r then
            r = { zone = zone, name = N.ZoneNameOf(zone), inLog = 0, take = FP.ToTake(zone), on = w.zones[zone] ~= nil }
            by[zone] = r
            out[#out + 1] = r
        end
        return r
    end
    local read = FP.result and FP.result.read
    for _, id in ipairs(read and read.order or {}) do
        local f = read.quests[id]
        if f.ready or f.canHand or f.doable then
            for key in pairs(f.places) do
                local p = read.places[key]
                local r = p and p.zone and row(p.zone)
                if r then r.inLog = r.inLog + 1 end
            end
        end
    end
    for zone in pairs(w.zones) do row(zone) end
    for zone, z in pairs(W and W.byUi or {}) do if z.suggested then local r = row(zone) if r then r.suggested = true end end end
    for _, r in ipairs(out) do
        r.words = FP.ZoneWords(r.inLog, r.take)
        r.stale = r.on and r.inLog == 0 and r.take == 0 and FP.result ~= nil or nil
    end
    table.sort(out, function(a, b)
        if a.inLog ~= b.inLog then return a.inLog > b.inLog end
        if (a.take or 0) ~= (b.take or 0) then return (a.take or 0) > (b.take or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- What "Clean up my quest log" covers: "24 quests: 11 to hand in, 9 to do now".
function FP.CleanWords()
    local read = FP.result and FP.result.read
    if not read then return "every finished quest, and every one you can do now" end
    local hand, now = 0, 0
    for _, id in ipairs(read.order) do
        local f = read.quests[id]
        if f.complete and f.canHand then hand = hand + 1
        elseif f.doable and not f.dungeon and f.word ~= "drop" then now = now + 1 end
    end
    return string.format("%d of your %d quests: %d to hand in, %d to do", hand + now, #read.order, hand, now)
end

-------------------------------------------------------------------------------
-- Staying current
-------------------------------------------------------------------------------
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
    ns:On(ev, function() FP.Soon(1.5) end)   -- (the route gathers its steps again first)
end

-- For the diagnostics and /flow plan why.
function FP.Lines()
    local w, out = FP.Want(), {}
    local runs, zones, quests = {}, {}, {}
    for _, e in pairs(w.runs) do runs[#runs + 1] = tostring(e.name) end
    for _, n in pairs(w.zones) do zones[#zones + 1] = tostring(n) end
    for id, n in pairs(w.quests) do quests[#quests + 1] = tostring(n) .. " (" .. id .. ")" end
    table.sort(runs); table.sort(zones); table.sort(quests)
    out[1] = string.format("ticked: %s%s; new quests: %s; runs: %s; zones: %s; quests: %s", w.clean and "clean up" or "no clean up",
        w.fast and ", as fast as I can" or "", w.new == "any" and "anything on the way" or "only for the plan",
        #runs > 0 and table.concat(runs, ", ") or "none", #zones > 0 and table.concat(zones, ", ") or "none", #quests > 0 and table.concat(quests, ", ") or "none")
    local res = FP.result
    if FP.failed then out[#out + 1] = "  not worked out: " .. tostring(FP.failed) end
    if not res then out[#out + 1] = "  no plan worked out since the last reload" return out end
    for i, s in ipairs(res.stops) do
        out[#out + 1] = string.format("  %d. %s: %s (%d yd) %s", i, s.name, PS.Words(s, { hearth = s.hearth }), s.leg, s.why)
        for _, row in ipairs(PS.Rows(s)) do out[#out + 1] = string.format("       %s: %s (%s)", row.words, tostring(row.title), tostring(row.quest)) end
    end
    for _, j in ipairs(res.after) do out[#out + 1] = string.format("  after it: hand in %s in %s", tostring(j.title), (res.read.places[j.place] or {}).name or "?") end
    for _, e in ipairs(res.rest) do out[#out + 1] = string.format("  %s: %s (%d): %s", e.kind == "drop" and "could drop" or "later", tostring(e.title), e.id, e.why) end
    for _, n in ipairs(res.notes) do out[#out + 1] = "  " .. n end
    return out
end
