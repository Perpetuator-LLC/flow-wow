-------------------------------------------------------------------------------
-- Flow - Nav/RoundTrip.lua
-- A step across the sea that's worth going there and back for (26.53.9).
--
-- A druid of 40 in the Undercity had 20 spells to train. Flow's own verdict (TrainTrip.lua) was "a trip, 1 min out of
-- your way": Teleport: Moonglade there, the hearthstone back. The route never said so. The trainer stands on the other
-- continent, so the planner left the step off as "across the sea", and the only step that could lead there was the
-- crossing to Kalimdor: a move to the other continent, which waits for everything on this side (Crossings.lua C.Holds).
--
-- A step whose source says it's worth a round trip carries goal.roundTrip:
--     { by, backBy = "hearth" | a travel spell's name | nil (a zeppelin or boat),   -- what the verdict counted on
--       what = "to train", name = who it's at, sig, count }                        -- what it's for: the same again isn't offered twice
-- and while its places are all across the sea, the route has the trip as three steps in a row:
--     tour:go     the cast where you stand, or the zeppelin or boat to board;
--     the step    (Rows puts it in the plan: it has no spot on this continent, so the planner itself can't);
--     tour:back   the way home.
-- To the planner the trip is one step where you stand that puts you down where the way home lands (point.lands).
--
--   * The verdict has weighed the trip against everything here, so it goes first (RT.First), but never in front of a
--     step you picked, one you've set off for, an urgent one or a trip you spent something on: then right after it.
--   * It isn't the move to the other continent. The steps over there don't come along, and the crossing waits for the
--     trip as for any step near you. With nothing left to do here, or the crossing picked or set off for, there's no
--     round trip: the crossing takes you to the step and there's nothing to come back for.
--   * Once you're across (RT.Phase "out", kept over a reload) the route is the step, what costs next to nothing beside
--     it (RT.Joins) and the way home, until you're back. Picking a step over there, or hiding the way back, ends it.
--   * Nothing here is saved but the trip under way (ns.db.nav.roundTrip) and the last one made (ns.db.nav.roundDone).
-------------------------------------------------------------------------------

local _, ns = ...
local RT = {}
ns.roundTrip = RT

RT.GO, RT.BACK = "tour:go", "tour:back"
RT.BY = "a round trip"     -- why it's first (N:Options)
RT.STAGE = "round"         -- the cut of N:Collect that sets the other steps over there aside (WhyOff.lua, HandIns.lua)
RT.BESIDE = 100            -- yards a step over there may add to the way to the trainer to come along
RT.WAIT = 600              -- seconds left on the hearthstone that are still worth waiting for over there
RT.SET = 1800              -- seconds after it was last on the route in which arriving there means you set off for it
RT.MAX = 3600              -- seconds over there: longer, and you've stayed for something else
RT.AGAIN = 600             -- seconds after coming home in which what's left to do there is noted as left by you

local dist = ns.api.Dist

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: where the trip stands. rec: { home, to (continents), till, led, cast, out }; cont: yours; now: time()
-- -> "go" (not left yet) | "out" (over there) | "home" (back from it) | "over" (it isn't one any more) | nil (none)
function RT.Phase(rec, cont, now)
    if type(rec) ~= "table" or cont == nil then return nil end
    if rec.out then
        if cont == rec.home then return "home" end
        return now > (rec.till or 0) and "over" or "out"
    end
    if cont == rec.home then return "go" end
    -- (A cast is only ever for the trip while that's on the route; a zeppelin can be taken for anything.)
    if cont == rec.to and (rec.led or rec.cast) and now <= (rec.till or 0) then return "out" end
    return "over"
end

-- Pure: does a step over there come along? Only one done by standing there (a quest to accept, a finished one to hand
-- in, a flight master), at most RT.BESIDE yards off the way from where you land to the step.
--   at, land: { cont, wx, wy }; me: you (for an urgent step: full bags with a vendor right there)
function RT.Joins(g, at, land, me)
    if type(g) ~= "table" or g.optional or g.blockedBy then return false end
    local key = tostring(g.key)
    local talk = key:find("^pickup:") or key:find("^flightpath:") or (g.finished and key:find(":done$"))
    for _, pt in ipairs(g.points or {}) do
        if pt.wx and pt.cont == at.cont then
            local d = dist(pt.wx, pt.wy, at.wx, at.wy)
            if talk and d <= RT.BESIDE then return true end
            if talk and land and land.cont == at.cont
                and dist(land.wx, land.wy, pt.wx, pt.wy) + d - dist(land.wx, land.wy, at.wx, at.wy) <= RT.BESIDE then return true end
            if g.urgentYards and me and dist(me.wx, me.wy, pt.wx, pt.wy) <= g.urgentYards then return true end
        end
    end
    return false
end

-- Pure: why there's no round trip on the route, or nil: there is.
--   trip: the step's goal.roundTrip; i = { crossings (the tick), hidden, set (the crossing there is picked or set off
--   for), here (a step here to come back for), go, back (RT.Leg's answers), done (the last trip made) }
function RT.WhyNot(trip, i)
    if i.party then return "your party's shared route leads" end
    if i.hidden then return "you hid it (unhide it in the Flow Router)" end
    if not i.crossings then return "crossings are unticked (Flow menu, Route)" end
    if i.set then return "you're moving to that continent anyway: it's done once you're there" end
    if not i.here then return "nothing is left to come back to here: the crossing takes you there" end
    if i.done and i.done.sig ~= nil and i.done.sig == trip.sig and (trip.count or 0) <= (i.done.count or 0) then
        return "you've just made this trip: what's left there waits until there's more"
    end
    if not i.go then return "no cast, zeppelin or boat takes you there right now" end
    if not i.back then return "no way back is known right now" end
    return nil
end

-- Pure: a leg in words: "Cast Teleport: Moonglade", "Hearthstone to Undercity", "Zeppelin to Orgrimmar".
function RT.LegWords(leg)
    if leg.cast then return leg.cast.kind == "hearth" and ("Hearthstone to " .. tostring(leg.cast.name or "your inn")) or ("Cast " .. tostring(leg.cast.spell)) end
    return (leg.ride.cr.how == "boat" and "Boat to " or "Zeppelin to ") .. tostring(leg.ride.to.name)
end

-- Pure: the trip's rows put into a plan, straight after its first step (in place). rows: { { goal, point, leg } }
-- -> where the trip starts in the plan, or nil: it isn't in it
function RT.Insert(plan, rows)
    local at
    for i, s in ipairs(plan or {}) do if s.goal and s.goal.key == RT.GO then at = i break end end
    if not at then return nil end
    local cum = plan[at].cum or 0
    for n, r in ipairs(rows or {}) do
        cum = cum + (r.leg or 0)
        table.insert(plan, at + n, { goal = r.goal, point = r.point, leg = r.leg or 0, cum = cum, round = true })
    end
    local more = cum - (plan[at].cum or 0)
    for i = at + #(rows or {}) + 1, #plan do if plan[i].cum then plan[i].cum = plan[i].cum + more end end
    return at
end

-------------------------------------------------------------------------------
-- The ways there and back
-------------------------------------------------------------------------------
local function known(spot) return type(spot) == "table" and spot.wx and spot.cont ~= nil end
local function spotOf(pt)
    if not pt then return nil end
    if known(pt) then return pt end
    local ok, cont, wx, wy = pcall(ns.nav.ToWorld, ns.nav, pt.map, pt.x, pt.y)
    return ok and cont ~= nil and wx and { cont = cont, wx = wx, wy = wy, map = pt.map, x = pt.x, y = pt.y } or nil
end

-- The way from one continent to a spot on another: what the verdict counted on (by) when it can be had now, else the
-- shortest, as a crossing is chosen (Crossings.lua). -> { cast, land, wait } | { ride, land }, or nil
function RT.Leg(from, to, by)
    local C, H = ns.crossings, ns.hearth
    local casts = C.Casts(from)
    if by == "hearth" then
        for _, c in ipairs(casts) do if c.kind == "hearth" and c.land.cont == to.cont then return { cast = c, land = c.land } end end
        -- (Not ready yet, but soon: the verdict counted the wait.)
        local left = H:CooldownLeft()
        local pt, bind = H:BindPoint()
        local land = left and left <= RT.WAIT and spotOf(pt) or nil
        if land and land.cont == to.cont then return { cast = { kind = "hearth", name = bind, land = land }, land = land, wait = left } end
    elseif by then
        for _, c in ipairs(casts) do if c.spell == by and c.land.cont == to.cont then return { cast = c, land = c.land } end end
    end
    local okO, onward = pcall(C.OnwardFn)
    onward = okO and onward or nil
    local ride = C.Best(C.List(), from, { to }, onward)
    if ride and not by then return { ride = ride, land = ride.land } end
    local cast = C.BestCast(casts, to.cont, { to }, onward)
    if cast and C.CastWins(cast.yards, ride and ride.yards) then return { cast = cast.cast, land = cast.cast.land } end
    return ride and { ride = ride, land = ride.land } or nil
end

-- The step for a leg. at: where a cast is made.
local function stepFor(key, leg, at, more)
    local C = ns.crossings
    local g = { key = key, provider = "roundTrip", kind = "merchant", weight = 0.5, milestone = true, title = "Round trip" }
    if leg.cast then
        local words = RT.LegWords(leg)
        g.cast = { kind = leg.cast.kind, spell = leg.cast.spell, text = leg.cast.kind == "hearth" and ("Use your hearthstone (" .. tostring(leg.cast.name) .. ")") or words }
        g.points = { { cont = at.cont, wx = at.wx, wy = at.wy, map = at.map, x = at.x, y = at.y } }
    else
        local b = leg.ride
        g.crossing = b.key
        g.points = { { cont = b.board.cont, wx = b.board.wx, wy = b.board.wy, map = b.from.map, x = (C.Share(b.from.x, b.from.y)), y = select(2, C.Share(b.from.x, b.from.y)) } }
    end
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function legLine(leg)
    if leg.ride then return string.format("Board at %s. It comes by every few minutes.", tostring(leg.ride.from.place or leg.ride.from.name)) end
    if leg.wait and leg.wait > 60 then return string.format("Your hearthstone is ready in about %d min.", math.ceil(leg.wait / 60)) end
    return nil
end

-------------------------------------------------------------------------------
-- The trip as it stands
-------------------------------------------------------------------------------
local function nav() return ns.db and ns.db.nav end
-- (The self-tests stand in places, and may gather the route: your own trip isn't moved on or written by them.)
local function testing() return ns.tests and ns.tests.running and not RT.inTest end
function RT.Rec() return nav() and nav().roundTrip or nil end

-- Where the trip stands now, moved on by where you are. -> its phase ("go", "out"), its record; nil: none
function RT.Now(me)
    local rec = RT.Rec()
    if not rec then return nil end
    me = me or ns.nav:PlayerPos()
    local ph = RT.Phase(rec, me and me.cont, time())
    if ph == nil then return rec.out and "out" or "go", rec end   -- (a loading screen: as it was)
    if testing() then
        if ph == "home" or ph == "over" or (ph == "out" and not rec.out) then return nil end
        return ph, rec
    end
    if ph == "out" and not rec.out then
        rec.out, rec.till = time(), time() + RT.MAX
        ns:Log("nav", string.format("round trip: you set off for %s; the route is that and the way back", tostring(rec.name or rec.key)))
        ns.nav.RequestCollect("a round trip began")
    elseif ph == "home" or ph == "over" then
        RT.End(ph == "home" and "you're back" or "you went on without it", ph == "home")
        return nil
    end
    return ph, rec
end
-- made: you came back from it: what's left there is left on purpose (RT.WhyNot, done).
function RT.End(why, made)
    local rec = RT.Rec()
    if not rec or testing() then return end
    if rec.out then
        ns:Log("nav", string.format("round trip: %s: %s", tostring(rec.name or rec.key), why))
        ns.nav.RequestCollect("a round trip ended")
    end
    if made then nav().roundDone = { key = rec.key, open = time() + RT.AGAIN } end
    nav().roundTrip = nil
    RT.rows, RT.on = nil, nil
end
-- The step of a trip you're on, over there: its record (TrainTrip.lua keeps to the trainer it's for); nil: none.
function RT.Held(key)
    local ph, rec = RT.Now()
    return ph == "out" and rec.key == key and rec or nil
end
-- Is a step the trip's own, so nothing counts it as waiting across the sea (Crossings.lua C.Gather)?
function RT.Owns(key) return RT.on ~= nil and RT.on.key == key end

-------------------------------------------------------------------------------
-- From N:Collect
-------------------------------------------------------------------------------
-- Over there, before the cuts are closed: the route is the trip's step, what's beside it, and the way home.
-- -> the steps (the same list when no trip is under way)
function RT.Cut(list)
    local me = ns.nav:PlayerPos()
    if not (me and me.wx and me.cont ~= nil) then return list end
    local ph, rec = RT.Now(me)
    if ph ~= "out" or me.cont ~= rec.to then return list end
    local mine, picked
    for _, g in ipairs(list) do
        if g.key == rec.key then mine = g
        elseif ns.picks.Is(g.key) and ns.nav.AwayCont(g, me.cont) == nil and #(g.points or {}) > 0 then picked = g end
    end
    if picked then RT.End("you picked " .. tostring(picked.text or picked.key)) return list end
    if (nav().hidden or {})[RT.BACK] then nav().hidden[RT.BACK] = nil; RT.End("you hid the way back") return list end
    local back = RT.Leg(me, rec.from, rec.backBy)
    if not back then RT.End("no way back is known") return list end
    local out, deps, kept = {}, {}, {}
    for _, g in ipairs(list) do if g ~= mine and RT.Joins(g, rec.at, rec.land, me) then kept[g.key] = true end end
    for _, g in ipairs(list) do
        local ok = g == mine or kept[g.key]
        for _, d in ipairs(g ~= mine and g.deps or {}) do if d ~= rec.key and not kept[d] then ok = false end end
        if ok then out[#out + 1] = g; deps[#deps + 1] = g.key end
    end
    out[#out + 1] = stepFor(RT.BACK, back, me, {
        text = RT.LegWords(back) .. " (back to your steps)", deps = deps, home = rec.home,
        because = "You came here " .. tostring(rec.what or "for one step") .. ": your other steps are back there.",
        details = { "The other steps on this continent are set aside until you're back. Put one of them first to stay.", legLine(back) } })
    RT.on, RT.rows, RT.why = { key = rec.key, out = true, aside = #list - #out + 1 }, nil, nil
    return out
end

-- At home, once the route's steps are known and what the crossing waits for is judged: the trip, when a step of the
-- route is worth one (in place).
function RT.Join(goals)
    local N, C = ns.nav, ns.crossings
    local me = N:PlayerPos()
    if not (me and me.wx and me.cont ~= nil) then return goals end
    if RT.Now(me) == "out" then return goals end
    RT.on, RT.rows, RT.why = nil, nil, nil
    local g
    for _, x in ipairs(goals) do if x.roundTrip and N.AwayCont(x, me.cont) ~= nil then g = x break end end
    local function keep(rec) if not testing() then nav().roundTrip = rec end end
    if not g then keep(nil) return goals end
    local trip, at = g.roundTrip, nil
    for _, pt in ipairs(g.points) do if known(pt) then at = pt break end end
    local cross = C.StepFor(at.cont, goals)
    local held = cross and cross.hold and cross.hold.keys or nil
    local done = nav().roundDone
    if done and done.open then
        -- (Just back: what's still to do there is what you left. Later than that, it's new.)
        done = done.key == g.key and time() <= done.open and { key = g.key, sig = trip.sig, count = trip.count } or nil
        if not testing() then nav().roundDone = done end
    end
    local go = RT.Leg(me, at, trip.by)
    local back = go and RT.Leg(at, me, trip.backBy)
    local why = RT.WhyNot(trip, { crossings = C.On() and N:Includes("crossings"), hidden = (nav().hidden or {})[RT.GO] and true or false,
        party = ns.party and ns.party:Following(), go = go, back = back, done = done,
        set = cross ~= nil and (ns.picks.Is(cross.key) or (C.offNow and C.offNow[cross.key])) and true or false,
        here = held and #held > 0 or not cross and #C.HereKeys(goals, function(x) return N.AwayCont(x, me.cont) end) > 0 })
    if why then
        RT.why = why
        keep(nil)
        return goals
    end
    local thing = tostring(g.text or g.title or g.key)
    local place = trip.name and (trip.name .. (trip.place and trip.place ~= trip.name and (" in " .. trip.place) or "")) or nil
    local what = trip.what or "for one step"
    local step = stepFor(RT.GO, go, me, {
        text = string.format("%s (%s, and back)", RT.LegWords(go), what),
        because = string.format("%s: worth a trip there and back.", thing),
        whyFor = g.key,
        details = { string.format("A round trip: %s, then %s.", place and (thing .. ", " .. place) or thing, RT.LegWords(back)),
                    trip.sec and string.format("About %d min out of your way.", math.max(1, math.floor(trip.sec / 60 + 0.5))) or "It's worth the way.",
                    "Your other steps over there wait: this isn't the move to that continent.", legLine(go) } })
    -- (What the step itself waits for here, a class quest first, the trip waits for too.)
    local base = {}
    for _, d in ipairs(g.deps or {}) do for _, x in ipairs(goals) do if x.key == d and N.AwayCont(x, me.cont) == nil then base[#base + 1] = d end end end
    local pt = step.points[1]
    pt.lands = { cont = back.land.cont, wx = back.land.wx, wy = back.land.wy, map = back.land.map }
    pt.flown = math.min(RT.MAX, trip.sec or 600) * 7
    goals[#goals + 1] = step
    if held then held[#held + 1] = RT.GO end
    RT.rows = {
        { goal = g, point = at, leg = go.land.cont == at.cont and dist(go.land.wx, go.land.wy, at.wx, at.wy) or 0 },
    }
    local home = stepFor(RT.BACK, back, at, { text = RT.LegWords(back) .. " (back to your steps)",
        because = "It brings you back to your steps here.", details = { legLine(back) } })
    RT.rows[2] = { goal = home, point = home.points[1], leg = back.ride and dist(at.wx, at.wy, home.points[1].wx, home.points[1].wy) or 0 }
    RT.on = { key = g.key, step = step, base = base }
    local was = RT.Rec()
    keep({ key = g.key, what = what, name = trip.name, home = me.cont, to = at.cont, at = { cont = at.cont, wx = at.wx, wy = at.wy, map = at.map },
        land = go.land and { cont = go.land.cont, wx = go.land.wx, wy = go.land.wy } or nil, from = { cont = me.cont, wx = me.wx, wy = me.wy, map = me.map },
        by = trip.by, backBy = back.cast and (back.cast.kind == "hearth" and "hearth" or back.cast.spell) or nil,
        cast = go.cast and true or nil, led = was and was.key == g.key and was.led or nil, till = time() + RT.SET })
    return goals
end

-------------------------------------------------------------------------------
-- From N:Options and choose()
-------------------------------------------------------------------------------
-- Which step goes first, once every other rule has said its word. goals: the route's; first, by: theirs; o = { me,
-- lead = the step shown now, going = you're on your way to it, at = where a step is (its key) }
-- -> first, by. The trip goes first unless something else does; then it comes right after that.
function RT.First(goals, first, by, o)
    local ph = RT.Now(o.me)
    if not RT.on then return first, by end
    if ph == "out" then
        if by == "you picked it" or by == "frozen" or by == "urgent" then return first, by end
        local back
        for _, g in ipairs(goals) do
            if g.key == RT.on.key and ns.nav.AwayCont(g, o.me and o.me.cont) == nil then return g.key, RT.BY end
            if g.key == RT.BACK then back = g.key end
        end
        if back then return back, RT.BY end
        return first, by
    end
    local step = RT.on.step
    if not step then return first, by end
    if first == RT.on.key then first = RT.GO end   -- (the step put first: its trip is)
    local wait = first ~= RT.GO and (first or (o.going and o.lead ~= RT.GO and o.lead)) or nil
    local deps, spot = {}, nil
    for _, d in ipairs(RT.on.base or {}) do deps[#deps + 1] = d end
    if wait then
        for _, g in ipairs(goals) do if g.key == wait then
            wait = g.before or wait
            for _, x in ipairs(goals) do if x.key == wait and x ~= step then deps[#deps + 1] = wait; spot = o.at and o.at(wait) end end
            break
        end end
    end
    step.deps = #deps > 0 and deps or nil
    if step.cast then   -- (cast where you'll be by then)
        local pt, at = step.points[1], spot or o.me
        if at and at.wx then pt.cont, pt.wx, pt.wy, pt.map, pt.x, pt.y = at.cont, at.wx, at.wy, at.map, at.x, at.y end
    end
    if first == nil and not wait then return RT.GO, RT.BY end
    return first, by
end

-- The route's own plan, just made: the trip's other steps in it, and whether it leads.
function RT.Rows(plan)
    if not (plan and RT.on and RT.on.step and RT.rows) then return end
    local at = RT.Insert(plan, RT.rows)
    local rec = RT.Rec()
    if rec and not rec.out and not testing() then rec.led = at == 1 or nil end
end

-- Is this step reached by the trip on the route (its ^ puts the trip first, not the crossing: C.Lead)?
function RT.Leads(key) return RT.on ~= nil and RT.on.step ~= nil and RT.on.key == key end

-- The cast one of its steps stands for (Crossings.lua C.CastOf), or nil.
function RT.CastOf(key)
    if key ~= RT.GO and key ~= RT.BACK then return nil end
    for _, g in ipairs(ns.nav:Goals() or {}) do if g.key == key then return g.cast end end
    return nil
end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
-- Is a step that's worth a trip on the route, and if not, why? -> words, on (true | false)
function RT.Line(key)
    local N = ns.nav
    local rec = RT.Rec()
    local plan = N.plan or {}
    for i, s in ipairs(plan) do
        if s.goal and s.goal.key == key then
            if rec and rec.out then return string.format("under way: step %d of %d, then the way back; %d other step(s) here set aside", i, #plan, RT.on and RT.on.aside or 0), true end
            local trip = s.round and plan[i - 1] and plan[i - 1].goal
            if trip then
                return string.format("step %d of %d: %s; then %s%s", i - 1, #plan, tostring(trip.text), tostring(plan[i + 1] and plan[i + 1].goal.text),
                    trip.deps and ("; after " .. table.concat(trip.deps, ", ")) or ""), true
            end
            return string.format("step %d of %d", i, #plan), true
        end
    end
    if rec and rec.out then return "under way, and done there: the way back is next", true end
    if RT.why then return "NOT on the route: " .. RT.why, false end
    for _, l in ipairs({ N:Goals() or {}, N.blockedGoals or {}, N.hiddenGoals or {} }) do
        for _, g in ipairs(l) do
            if g.key == key then return "NOT on the route: " .. tostring((ns.whyOff.Of(g)) or ns.whyOff.NONE), false end
        end
    end
    for k, e in pairs(ns.whyOff.cut or {}) do
        if k == key then return "NOT on the route: " .. tostring(ns.whyOff.Words({ code = "stage", stage = e.stage }) or ns.whyOff.NONE), false end
    end
    return "NOT on the route: no step was made for it", false
end

ns:PerCharacter("nav.roundTrip")   -- (the trip you're on, or may set off for)
ns:PerCharacter("nav.roundDone")   -- (the last one made)
