-------------------------------------------------------------------------------
-- Flow - Nav/PlanStops.lua
-- Flow Plan's thinking (26.52.49): from what there is to do and what you ticked to a short list of stops.
--
-- "How can we get flow to do this kind of thing and allow the user to state their intent clearly and easily": a
-- guide written by hand, six stops in order with what to do at each and why, for 28 quests on two continents.
-- docs/proposals/FLOW-PLAN.md says how it all fits.
--
-- Everything here is pure: tables in, tables out, no question to the game. FlowPlan.lua reads the game and calls it;
-- the tests hand in made-up quests.
--
--   a job    { key (the route step's), quest (id), title, level, what = "hand" | "do" | "take" | "run" | "look" (quest there),
--              place (a place's key), spot = { cont, wx, wy, map }, needs = { [job key] = true },
--              loose (the hand-in of a quest you haven't finished yet), to (who takes it) }
--   a place  { key ("z:<zone map>" | "d:<dungeon>"), name, city, dungeon, spot }
--   a stop   { key, places = { place key }, name, jobs = { job }, leg (yards of travel from the stop before), cont,
--              why, dungeon, city }
--
-- PS.Choose says which quests are in the plan; PS.Make puts their jobs in order and cuts them into stops:
--   1. what's needed first comes first (a hand-in that opens a dungeon's quest, a quest to take for a run);
--   2. nothing is left on this side of the sea that you could do before you cross;
--   3. then the shortest trip, a little in favour of where most quests are.
-- A trip for one or two quests that costs more than PS.FAR a quest is left out, saying so (never one you ticked).
-------------------------------------------------------------------------------

local _, ns = ...
local PS = {}
ns.planStops = PS

PS.STARTS = 3       -- orders made shorter, of those begun with each place
PS.TRIES = 8        -- times round it at most
PS.MOST = 60        -- places visited at most, coming back included (a stop to a loop, never reached in play)
PS.BACK = 30000     -- yards it counts as to cross the sea with something left to do on this side
PS.NO_WAY = 60000   -- and a place no way is known to: last of all
PS.MORE = 100000    -- an order that gets more done always wins
PS.SOON = 0.6       -- how much a yard costs more while every quest is still to do (0: only the length counts)
PS.RUN = 20         -- a run you ticked counts as this many quests in that (two orders as long as each other: the runs sooner)
PS.FAR = 2600       -- yards of travel a quest is worth: about six minutes on foot
PS.FEW = 2          -- a stop with this many quests, or fewer, has to be worth its trip
PS.NEAR = 1600      -- places this close, one after the other, are one stop
PS.NEAR_JOBS = 8    -- and no more than this many quests in it
PS.GREY = 6         -- "as fast as I can" leaves out an unfinished quest this many levels under you

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
PS.Count = count

-------------------------------------------------------------------------------
-- What's in the plan
-------------------------------------------------------------------------------

-- Pure: is a quest in the plan, and for what? q: { id, complete, doable (some of it can be done now), dungeon (its
-- dungeon's key), places = { [place key] = true }, level, word (Flow Quest Log's: "drop", "later", ...), battleground,
-- opens (a ticked run waits for its hand-in) }
-- want: { dungeons = { [dungeon key] = true }, zones = { [place key] = true }, quests = { [id] = true }, clean, fast,
-- level (yours), out = { [id] = true } (left out by you: its stop skipped) }
-- -> "quest" | "run" | "opens" | "zone" | "clean" | "fast", or nil and why not: "skipped", "held", "low" or "none"
function PS.Chosen(q, want)
    if want.out and want.out[q.id] then return nil, want.out[q.id] == "stuck" and "stuck" or "skipped" end
    if q.complete and want.late and want.late[tostring(q.id)] then return nil, "skipped" end   -- (its hand-in's stop, skipped)
    local ready = q.complete or q.doable
    if want.quests and want.quests[q.id] then
        if ready or (q.dungeon and want.dungeons and want.dungeons[q.dungeon]) then return "quest" end
        return nil, "held"
    end
    if q.dungeon and want.dungeons and want.dungeons[q.dungeon] then return "run" end
    if q.opens then return "opens" end
    if not ready then return nil, "held" end
    if want.zones then
        for key in pairs(q.places or {}) do if want.zones[key] then return "zone" end end
    end
    if q.battleground or (q.dungeon and not q.complete) then return nil, "none" end
    if want.clean and (q.complete or q.word ~= "drop") then return "clean" end
    if want.took and want.took[q.id] then return "took" end   -- (taken on the way, while the plan runs)
    if want.fast then
        -- (26.52.85: a quest far below you stays when something needs it: Quests/Purpose.lua, as in Focus.)
        if q.complete or (q.word ~= "drop" and (q.purpose or (q.level or 0) > (want.level or 0) - PS.GREY)) then return "fast" end
        return nil, "low"
    end
    return nil, "none"
end
-- Is this one you asked for by name (its trip is never too far)?
PS.ASKED = { quest = true, run = true, opens = true, zone = true }

-------------------------------------------------------------------------------
-- What there is to do
-------------------------------------------------------------------------------

local function questOf(key)
    return tonumber(tostring(key):match("^pickup:(%d+)$") or tostring(key):match("^(%d+):") or "")
end
PS.QuestOf = questOf
PS.INSIDE = "^[Ii]nside "   -- (a dungeon quest's steps are held with that reason: for a plan they're the dungeon's)

-- Pure: the route's steps as jobs, and what's known of each quest.
--   goals: every step Flow gathered, before anything was cut (Nav.lua N.allSteps); rows: Flow Quest Log's (QR.Rows)
--   o: { spot(pt) -> { cont, wx, wy, map } or nil, zoneOf(map), nameOf(zone), isCity(zone),
--        dungeonOf(id) -> its dungeon's key and name, or nil, entrance(dungeon key) -> a spot or nil }
-- -> { jobs = { job } (quests in your log), takes = { [id] = job } (quests you could pick up), quests = { [id] = fact },
--      places = { [key] = place } }
function PS.Read(goals, rows, o)
    local r = { jobs = {}, takes = {}, quests = {}, places = {}, order = {} }
    for _, row in ipairs(rows or {}) do
        local key, name = o.dungeonOf(row.id)
        r.quests[row.id] = { id = row.id, title = row.title, level = row.level, complete = (row.complete or row.parked) and true or nil,
            word = row.word, why = row.why, more = row.more, battleground = row.battleground, over = row.eventOver,
            dungeon = key, dungeonName = name, places = {}, row = row, purpose = row.purpose }
        r.order[#r.order + 1] = row.id
    end
    local function place(key, make)
        local p = r.places[key]
        if not p then
            p = make()
            p.key, p.spots = key, {}
            r.places[key] = p
        end
        return p
    end
    local function zonePlace(spot)
        local zone = spot.map and o.zoneOf(spot.map)
        if not zone then return nil end
        return place("z:" .. tostring(zone), function() return { name = o.nameOf(zone), zone = zone, city = o.isCity(zone) or nil } end)
    end
    function r.DungeonPlace(key, name)
        local spot = o.entrance(key)
        if not spot then return nil end
        local zone = spot.map and o.zoneOf(spot.map)
        local p = place("d:" .. tostring(name), function() return { name = name, dungeon = key, where = zone and o.nameOf(zone) or nil } end)
        p.spots[#p.spots + 1] = spot
        return p
    end
    r.ZonePlace = zonePlace
    for _, g in ipairs(goals or {}) do
        local id = questOf(g.key)
        local f = id and r.quests[id]
        if id and not g.along and not g.optional and not r.takes[g.key] then
            local pickup = tostring(g.key):find("^pickup:") ~= nil
            local hand = not pickup and (g.finished or tostring(g.key):find(":done$")) and true or false
            local pt
            for _, p in ipairs(g.points or {}) do pt = pt or o.spot(p) end
            local inside = f and f.dungeon and not hand and not pickup
            local p = inside and r.DungeonPlace(f.dungeon, f.dungeonName) or (not inside and pt and zonePlace(pt)) or nil
            local held = g.heldAt or (g.blockedBy and not g.leanHeld and not (inside and tostring(g.blockedBy):find(PS.INSIDE)))   -- (leanHeld: a plan chooses its own quests, LeanLog.lua)
            local job = { key = g.key, quest = id, title = f and f.title or g.title or g.text, level = f and f.level or g.level,
                purpose = f and f.purpose, what = pickup and "take" or hand and "hand" or "do", place = p and p.key, spot = pt, needs = {},
                to = type(g.npcs) == "table" and type(g.npcs[1]) == "string" and g.npcs[1] or nil, held = held and true or nil,
                provider = g.provider }
            for _, dep in ipairs(g.deps or {}) do job.needs[dep] = true end
            if pickup then
                if p and not held and not f then r.takes[id] = r.takes[id] or job end
            elseif f then
                if p and pt and not inside then p.spots[#p.spots + 1] = pt end
                f.jobs = f.jobs or {}
                f.jobs[#f.jobs + 1] = job
            end
        end
    end
    -- Each quest: its hand-in waits for all of its work; what's held or has no place can't be planned.
    for _, id in ipairs(r.order) do
        local f = r.quests[id]
        local work, all = false, true
        for _, j in ipairs(f.jobs or {}) do
            if j.what == "do" then
                if j.held or not j.place then all = false; f.unplaced = f.unplaced or (not j.held and not j.place) or nil
                else work = true end
            end
        end
        for _, j in ipairs(f.jobs or {}) do
            local ok = j.place and not (f.over and f.complete)
            if j.what == "do" then ok = ok and not j.held and not f.complete
            else
                ok = ok and (f.complete or (work and all)) and not (f.complete and j.held)
                if ok and not f.complete then
                    j.loose = true
                    for _, w in ipairs(f.jobs) do if w.what == "do" then j.needs[w.key] = true end end
                end
                if not j.place then f.unplaced = true end
            end
            if ok then
                j.ready = true
                r.jobs[#r.jobs + 1] = j
                f.places[j.place] = true
                if f.complete then f.canHand = true elseif j.what == "do" then f.doable = true end
            end
        end
        -- (A quest with nothing to do but bring it to someone is its hand-in.)
        if not f.complete and not work and #(f.jobs or {}) > 0 then
            for _, j in ipairs(f.jobs) do
                if j.what == "hand" and j.place and not j.held and not f.dungeon and f.row and f.row.deliver then
                    j.ready, f.doable = true, true
                    r.jobs[#r.jobs + 1] = j
                    f.places[j.place] = true
                end
            end
        end
    end
    PS.Middles(r.places)
    return r
end

-- Pure: each place's spot: of the ones known there, the one nearest all the others.
function PS.Middles(places)
    for _, p in pairs(places) do
        local best, at
        for _, a in ipairs(p.spots or {}) do
            local sum = 0
            for _, b in ipairs(p.spots) do
                if a.cont == b.cont then sum = sum + math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) else sum = sum + PS.NO_WAY end
            end
            if not best or sum < best then best, at = sum, a end
        end
        p.spot = at or p.spot
    end
end

-- Pure: the jobs that are in the plan. r: PS.Read's; want: as PS.Chosen's, and
--   runs = { { key, dungeon, name (the dungeon's), title (the run's), takes = { job }, opens = { [quest id] = true } } }
--   looks = { { zone, name, spot, n = quests to pick up there, asked } }: zones to quest in with those not gathered yet
-- -> jobs, places, by = { [quest] = what for }, out = { [quest] = why not }, notes = { line }
function PS.Pick(r, want)
    local jobs, places, by, out, notes = {}, {}, {}, {}, {}
    want.dungeons = {}
    local runKey, been = {}, {}
    for _, run in ipairs(want.runs or {}) do
        want.dungeons[run.dungeon] = true
        been[run.dungeon] = run.been
        runKey[run.dungeon] = "dungeon:" .. tostring(run.dungeon)
        for id in pairs(run.opens or {}) do if r.quests[id] then r.quests[id].opens = true end end
    end
    local function copy(j, asked)
        local c = {}
        for k, v in pairs(j) do c[k] = v end
        c.needs, c.asked = {}, asked or nil
        for k in pairs(j.needs or {}) do c.needs[k] = true end
        return c
    end
    for _, id in ipairs(r.order) do
        local f = r.quests[id]
        f.ready = (f.complete and f.canHand) or f.doable
        local ask = { id = id, complete = f.complete and f.canHand, doable = f.doable, dungeon = f.dungeon, places = f.places, level = f.level,
            word = f.word, battleground = f.battleground, opens = f.opens, purpose = f.purpose }
        by[id], out[id] = PS.Chosen(ask, want)
        if by[id] and not f.ready and not (f.dungeon and want.dungeons[f.dungeon]) then by[id], out[id] = nil, "held" end
        if by[id] and f.dungeon and been[f.dungeon] and not f.complete then by[id], out[id] = nil, "been" end
    end
    for _, j in ipairs(r.jobs) do
        if by[j.quest] and not (j.what == "hand" and want.late and want.late[tostring(j.quest)]) then
            local c = copy(j, PS.ASKED[by[j.quest]])
            local f = r.quests[j.quest]
            if f.dungeon and j.what == "do" and runKey[f.dungeon] then c.needs[runKey[f.dungeon]] = true end
            jobs[#jobs + 1] = c
        end
    end
    local taken = {}
    local function take(j)
        if not taken[j.key] and not (want.out and want.out[j.quest]) then
            taken[j.key] = true
            local c = copy(j, true)
            local p = c.spot and r.ZonePlace(c.spot)
            if not p then return end
            c.place = p.key
            p.spots[#p.spots + 1] = c.spot
            jobs[#jobs + 1] = c
        end
    end
    local runs = {}
    for _, run in ipairs(want.runs or {}) do
        local key = runKey[run.dungeon]
        local job = runs[key]
        if not job then
            local p = not run.been and r.DungeonPlace(run.dungeon, run.name)
            if p then
                job = { key = key, what = "run", place = p.key, spot = p.spots[1], needs = {}, asked = true, title = run.name, runs = {} }
                runs[key] = job
                jobs[#jobs + 1] = job
            elseif not run.been then
                notes[#notes + 1] = "Flow doesn't know where " .. tostring(run.name) .. "'s entrance is, so it isn't in the plan."
            end
        end
        if job then
            job.runs[#job.runs + 1] = run.key
            for _, j in ipairs(run.takes or {}) do
                take(r.takes[j.quest] or j)
                job.needs["pickup:" .. j.quest] = true
            end
            for id in pairs(run.opens or {}) do job.needs[id .. ":done"] = true end
        end
    end
    for id, j in pairs(r.takes) do
        if (want.quests and want.quests[id]) or (want.zones and want.zones[j.place]) then take(j) end
    end
    for _, j in ipairs(want.asks or {}) do take(j) end   -- (quests you added by name that you don't have yet)
    for _, l in ipairs(want.looks or {}) do
        local p = r.ZonePlace(l.spot)
        if p then
            if #p.spots == 0 then p.spots[1] = l.spot end
            jobs[#jobs + 1] = { key = "look:" .. tostring(l.zone), what = "look", place = p.key, spot = l.spot, needs = {}, asked = true, title = l.name, n = l.n }
        end
    end
    table.sort(jobs, function(a, b) return a.key < b.key end)
    PS.Middles(r.places)
    for _, j in ipairs(jobs) do places[j.place] = r.places[j.place] end
    return jobs, places, by, out, notes
end

-- Pure: a trip's length in words. yards: of running.
function PS.Minutes(yards) return math.max(1, math.floor((yards or 0) / 7 / 60 + 0.5)) end

-- Pure: every quest of your log that isn't in the plan, with Flow Quest Log's own word and reason or the plan's:
--   { { id, title, level, kind = "later" | "drop", why, row (Flow Quest Log's), skipped } }, the ones to drop last
function PS.Rest(r, by, out, far)
    local rest = {}
    for _, id in ipairs(r.order) do
        local f = r.quests[id]
        local e = { id = id, title = f.title, level = f.level, kind = "later", row = f.row }
        if far[id] then
            e.why = string.format("%s is a long way round for %s: about %d minutes", (r.places[far[id].place] or {}).name or "it",
                far[id].n == 1 and "this quest alone" or "so few quests", PS.Minutes(far[id].yards))
            rest[#rest + 1] = e
        elseif not by[id] then
            local why = out[id]
            if why == "skipped" then e.why, e.skipped = "you went on from its stop without it", true
            elseif why == "been" then e.why = "its run is behind you: tick " .. tostring(f.dungeonName) .. " again for another"
            elseif why == "stuck" then e.why, e.skipped = "nothing more could be done for it at its stop", true
            elseif f.word == "drop" then e.kind, e.why = "drop", tostring(f.why)
            elseif f.dungeon and not f.complete then e.why = "for " .. tostring(f.dungeonName) .. ", which you haven't ticked"
            elseif why == "low" then e.why = "next to no XP at your level"
            elseif why == "held" then
                e.why = f.unplaced and "Flow doesn't know where: your quest log says how" or tostring(f.why or "it can't be done yet")
                if f.word == "now" then e.why = "part of it can't be done yet" end
            elseif f.battleground then e.why = tostring(f.why)
            else e.why = "not part of what you ticked" end
            rest[#rest + 1] = e
        end
    end
    table.sort(rest, function(a, b)
        if a.kind ~= b.kind then return a.kind == "later" end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.id < b.id
    end)
    return rest
end

-------------------------------------------------------------------------------
-- The order
-------------------------------------------------------------------------------

-- Pure: does all that can be done at a place now, and what that makes possible there too. byPlace: { [place] = { job } };
-- index: { [job key] = job }; done: { [job key] = true }, added to. -> { job }, in the order they're done
function PS.Do(place, byPlace, index, done)
    local out, again = {}, true
    while again do
        again = false
        for _, j in ipairs(byPlace[place] or {}) do
            if not done[j.key] then
                local ok = true
                for need in pairs(j.needs or {}) do
                    if index[need] and not done[need] then ok = false break end
                end
                if ok then done[j.key] = true; out[#out + 1] = j; again = true end
            end
        end
    end
    return out
end
-- Pure: is there anything to do at a place now?
function PS.Any(place, byPlace, index, done)
    for _, j in ipairs(byPlace[place] or {}) do
        if not done[j.key] then
            local ok = true
            for need in pairs(j.needs or {}) do
                if index[need] and not done[need] then ok = false break end
            end
            if ok then return true end
        end
    end
    return false
end

-- Pure: the search's own walk of an order (PS.Order, `quick`): order, limit -> its cost, or nil. Must come to what
-- PS.Order's walk does ("plan order: the quick walk..." tests it). nil when two jobs go by one key.
function PS.Quick(jobs, places, spots, me, way, total)
    local at, num = {}, {}   -- the jobs at each place; a place's number
    for i, p in ipairs(places) do at[i], num[p] = {}, i end
    local byKey, place, worth, needs, opens = {}, {}, {}, {}, {}
    for i, j in ipairs(jobs) do
        if byKey[j.key] then return nil end
        byKey[j.key] = i
        place[i], worth[i], needs[i], opens[i] = num[j.place], j.what == "run" and PS.RUN or 1, 0, {}
        at[place[i]][#at[place[i]] + 1] = i
    end
    for i, j in ipairs(jobs) do
        for need in pairs(j.needs or {}) do
            local k = byKey[need]
            if k then needs[i] = needs[i] + 1; opens[k][#opens[k] + 1] = i end
        end
    end
    local cont, legs, count = {}, { [0] = {} }, #places
    for i, p in ipairs(places) do
        cont[i], legs[0][i], legs[i] = spots[p].cont, way[me][p], {}
        for k, q in ipairs(places) do legs[i][k] = way[p][q] end
    end
    local off, left, ready = total * PS.MORE, {}, {}   -- left: what a job still waits for (-1: done)
    return function(order, limit)
        for p = 1, count do ready[p] = 0 end
        for i = 1, #jobs do
            left[i] = needs[i]
            if left[i] == 0 then ready[place[i]] = ready[place[i]] + 1 end
        end
        local here, side, sum, n = 0, me.cont, 0, 0
        local function go(p)
            if cont[p] ~= side then
                for q = 1, count do if cont[q] == side and ready[q] > 0 then sum = sum + PS.BACK break end end
            end
            sum = sum + legs[here][p] * (1 + PS.SOON * (total - n) / total)
            while ready[p] > 0 do
                for _, i in ipairs(at[p]) do
                    if left[i] == 0 then
                        left[i], ready[p], n = -1, ready[p] - 1, n + worth[i]
                        for _, k in ipairs(opens[i]) do
                            left[k] = left[k] - 1
                            if left[k] == 0 then ready[place[k]] = ready[place[k]] + 1 end
                        end
                    end
                end
            end
            here, side = p, cont[p]
            return limit and sum - off >= limit
        end
        for _, name in ipairs(order) do
            local p = num[name]
            if p and p ~= here and ready[p] > 0 and go(p) then return nil end
        end
        for _ = 1, PS.MOST do
            local best, yd
            for p = 1, count do
                if p ~= here and ready[p] > 0 then
                    local d = legs[here][p] + (cont[p] ~= side and PS.BACK or 0)
                    if not best or d < yd then best, yd = p, d end
                end
            end
            if not best then break end
            if go(best) then return nil end
        end
        return sum - n * PS.MORE
    end
end

-- Pure but for `pause` (N.Sliced's, or nil): the places in the order to go to them. An order is walked (`walk`): places
-- with nothing to do are passed over, and what's left at the end is gone to nearest first; so any order can be tried.
-- The shortest is looked for by moving one place, or changing two round, until nothing helps.
--   jobs: every one; spots: { [place] = its spot }; me: { cont, wx, wy, place }
--   cost(a, b): yards of travel between two spots, or nil (no way known)
--   o: { first = { [place] = true } (the stop you're on: it stays first), order = PS.OrderOf's (your own: it's kept,
--        and a place that isn't in it is put where it makes the way least longer),
--        from = { place, ... } (an order to begin the look with) }
-- -> { { place, jobs, leg } }, the jobs left over (what they need can't be done), the order's cost
function PS.Order(jobs, spots, me, cost, o, pause)
    o = o or {}
    local index, byPlace, places = {}, {}, {}
    for _, j in ipairs(jobs) do
        index[j.key] = j
        if not byPlace[j.place] then byPlace[j.place] = {}; places[#places + 1] = j.place end
        byPlace[j.place][#byPlace[j.place] + 1] = j
    end
    table.sort(places)
    -- (What's still to come makes a yard cost more: a run you ticked counts as several quests, so you're at it sooner.)
    local total = 0
    for _, j in ipairs(jobs) do total = total + (j.what == "run" and PS.RUN or 1) end
    total = math.max(1, total)
    -- (Asked once a pair, a few a frame: the ways are worked out by Flow's own travel costs, and that takes a while.)
    local way = { [me] = {} }
    for _, p in ipairs(places) do
        way[me][p] = cost(me, spots[p]) or PS.NO_WAY
        way[p] = {}
        for _, q in ipairs(places) do
            way[p][q] = p == q and 0 or cost(spots[p], spots[q]) or PS.NO_WAY
            if pause then pause() end
        end
    end
    local function walk(order, keep)
        local done, at, cont, sum, n = {}, me, me.cont, 0, 0
        local visits = {}
        local function go(p)
            if spots[p].cont ~= cont then
                -- (Something left to do on this side: it would bring you back over the sea.)
                for _, q in ipairs(places) do
                    if spots[q].cont == cont and PS.Any(q, byPlace, index, done) then sum = sum + PS.BACK break end
                end
            end
            local leg = way[at][p]
            sum = sum + leg * (1 + PS.SOON * (total - n) / total)
            local here = PS.Do(p, byPlace, index, done)
            for _, j in ipairs(here) do n = n + (j.what == "run" and PS.RUN or 1) end
            at, cont = p, spots[p].cont
            visits[#visits + 1] = { place = p, jobs = here, leg = leg }
        end
        for _, p in ipairs(order) do
            if byPlace[p] and p ~= at and PS.Any(p, byPlace, index, done) then go(p) end
        end
        for _ = 1, PS.MOST do
            local best, yd
            for _, p in ipairs(places) do
                if p ~= at and PS.Any(p, byPlace, index, done) then
                    local d = way[at][p] + (spots[p].cont ~= cont and PS.BACK or 0)
                    if not best or d < yd then best, yd = p, d end
                end
            end
            if not best then break end
            go(best)
        end
        return visits, sum - n * PS.MORE, keep and done
    end
    -- (26.52.104) Only what an order comes to, for the search: a plan of 28 quests tries thousands. The same walk,
    -- with how much is ready at each place counted instead of looked up, and given up as soon as it can't come out
    -- under `limit`: a leg only ever adds, and at most everything there is to do comes off. -> the cost, or nil (given up)
    local quick = PS.Quick(jobs, places, spots, me, way, total) or function(order) return (select(2, walk(order))) end
    local function orderOf(visits)
        local out = {}
        for i, v in ipairs(visits) do out[i] = v.place end
        return out
    end
    -- What stays as it is: the stop you're on, then your own order.
    local fixed = {}
    if o.first then
        local left, at = {}, me
        for p in pairs(o.first) do if byPlace[p] then left[#left + 1] = p end end
        table.sort(left)
        while #left > 0 do
            local best
            for i, p in ipairs(left) do if not best or way[at][p] < way[at][left[best]] then best = i end end
            at = table.remove(left, best)
            fixed[#fixed + 1] = at
        end
        -- (Once more round it: what one of its places makes possible in another.)
        if #fixed > 1 then for i = 1, #fixed do fixed[#fixed + 1] = fixed[i] end end
    end
    local own = PS.Flat(o.order)
    local function with(rest)
        local out = {}
        for i, p in ipairs(fixed) do out[i] = p end
        for _, p in ipairs(rest) do out[#out + 1] = p end
        return out
    end
    local best, bestCost
    local function better(order)
        local sum = quick(with(order), bestCost and bestCost - 1)
        if pause then pause() end
        if sum and (not bestCost or sum < bestCost - 1) then best, bestCost = order, sum end
    end
    local function improve(order)
        local cur = order
        for _ = 1, PS.TRIES do
            local was = bestCost
            local n = #cur
            for i = 1, n do
                for k = 1, n do
                    -- (One place back is the same as the one before it moved one on: tried already. So is two
                    -- neighbours changed round.)
                    if i ~= k and k ~= i - 1 then
                        local moved = {}
                        for x, p in ipairs(cur) do if x ~= i then moved[#moved + 1] = p end end
                        table.insert(moved, k, cur[i])
                        better(moved)
                        if k > i + 1 then
                            local swapped = {}
                            for x, p in ipairs(cur) do swapped[x] = p end
                            swapped[i], swapped[k] = cur[k], cur[i]
                            better(swapped)
                        end
                    end
                end
            end
            if bestCost >= was then return end
            cur = best
        end
    end
    if #own > 0 then
        local known = {}
        for _, p in ipairs(own) do known[p] = true end
        for p in pairs(o.first or {}) do known[p] = true end
        for _, p in ipairs(places) do
            if not known[p] then
                local base = own
                best, bestCost = nil, nil
                for i = 1, #base + 1 do
                    local put = {}
                    for x, q in ipairs(base) do put[x] = q end
                    table.insert(put, i, p)
                    better(put)
                end
                own = best
            end
        end
        best = own
    else
        -- Begin with each place in turn, nearest first after it; then the best of those, made shorter.
        local tries = { { sum = 0, order = o.from or {} } }
        for _, p in ipairs(places) do tries[#tries + 1] = { order = { p } } end
        for _, t in ipairs(tries) do
            local visits, sum = walk(with(t.order))
            t.sum = sum
            t.order = {}
            for i, v in ipairs(visits) do t.order[i] = v.place end
            if pause then pause() end
        end
        table.sort(tries, function(a, b) return a.sum < b.sum end)
        for i = 1, math.min(#tries, o.from and 1 or PS.STARTS) do
            local keepBest, keepCost = best, bestCost
            best, bestCost = tries[i].order, tries[i].sum
            improve(tries[i].order)
            if keepCost and keepCost <= bestCost then best, bestCost = keepBest, keepCost end
        end
    end
    local visits, sum, done = walk(with(best or {}), true)
    local over = {}
    for _, j in ipairs(jobs) do if not done[j.key] then over[#over + 1] = j end end
    return visits, over, sum, orderOf(visits)
end

-------------------------------------------------------------------------------
-- Stops
-------------------------------------------------------------------------------

-- Pure: your own order of the stops, as it's kept: each stop's places, { { place, ... }, ... }.
function PS.OrderOf(stops)
    local out = {}
    for i, s in ipairs(stops) do
        out[i] = {}
        for k, p in ipairs(s.places) do out[i][k] = p end
    end
    return out
end
-- Pure: the same as one list of places. (A stop of several is gone round twice: one of its places can make something
-- possible in another.)
function PS.Flat(order)
    local out = {}
    for _, e in ipairs(order or {}) do
        if type(e) == "table" then
            for _ = 1, #e > 1 and 2 or 1 do for _, p in ipairs(e) do out[#out + 1] = p end end
        else out[#out + 1] = e end
    end
    return out
end
-- Pure: the first of a stop's jobs that has to be done before one of a later stop's, or nil.
function PS.Needs(later, earlier)
    for _, j in ipairs(earlier.jobs) do
        for _, l in ipairs(later.jobs) do if (l.needs or {})[j.key] then return j end end
    end
    return nil
end
-- Pure: a stop moved from one place in the list to another, as far as what's needed first lets it.
-- -> where it lands; and when that's short of where it was put: the later stop, the one it needs, and the job
function PS.MoveTo(stops, from, to)
    local at, step = from, to > from and 1 or -1
    while at ~= to do
        local by = stops[at + step]
        local later, earlier = stops[from], by
        if step > 0 then later, earlier = by, stops[from] end
        local job = PS.Needs(later, earlier)
        if job then return at, later, earlier, job end
        at = at + step
    end
    return at
end
function PS.CantWords(later, earlier, job)
    if job.what == "run" then return string.format("%s can't go before %s: the run comes first.", later.name, earlier.name) end
    return string.format("%s can't go before %s: %s is done there first.", later.name, earlier.name, tostring(job.title))
end
-- Pure: which of your own order's stops a place's last one is, when it stands there more often than the plan goes there
-- so far (visits), and the places before it: { [place] = true }. nil: it isn't yours to keep.
function PS.OwnPlace(order, place, visits)
    local n, last = 0, nil
    for i, e in ipairs(order or {}) do
        for _, p in ipairs(type(e) == "table" and e or { e }) do if p == place then n, last = n + 1, i break end end
    end
    for _, v in ipairs(visits) do if v.place == place then n = n - 1 end end
    if n <= 0 then return nil end
    local before = {}
    for i = 1, last - 1 do for _, p in ipairs(type(order[i]) == "table" and order[i] or { order[i] }) do before[p] = true end end
    return before
end

-- Pure: how many quests a list of jobs is about.
function PS.QuestCount(jobs)
    local seen, n = {}, 0
    for _, j in ipairs(jobs) do
        if j.quest and not seen[j.quest] then seen[j.quest] = true; n = n + 1 end
    end
    return n
end

-- Pure: visits made into stops: places next to each other, one after the other, are one ("Hillsbrad Foothills and
-- Alterac Mountains"). places: { [key] = place }; near(a, b): yards between two places.
function PS.Join(visits, places, near)
    local out = {}
    for _, v in ipairs(visits) do
        local p, last = places[v.place], out[#out]
        local joins = false
        if last and not p.dungeon and not p.city and not last.dungeon and not last.city then
            joins = last.has[v.place] == true
            if not joins and PS.QuestCount(last.jobs) + PS.QuestCount(v.jobs) <= PS.NEAR_JOBS and count(last.has) < 3 then
                joins = (near(last.places[#last.places], v.place) or PS.NEAR + 1) <= PS.NEAR
            end
        end
        if joins then
            if not last.has[v.place] then
                last.has[v.place] = true
                last.places[#last.places + 1] = v.place
            end
            for _, j in ipairs(v.jobs) do last.jobs[#last.jobs + 1] = j end

        else
            local jobs = {}
            for i, j in ipairs(v.jobs) do jobs[i] = j end
            out[#out + 1] = { places = { v.place }, has = { [v.place] = true }, jobs = jobs, leg = v.leg, cont = p.spot.cont,
                dungeon = p.dungeon, city = p.city }
        end
    end
    local seen = {}
    for _, s in ipairs(out) do
        local names = {}
        for i, key in ipairs(s.places) do names[i] = places[key].name end
        s.name = PS.List(names)
        -- (The same place twice in a plan: the second is another stop.)
        local key = table.concat(s.places, "+")
        seen[key] = (seen[key] or 0) + 1
        s.key = seen[key] == 1 and key or (key .. "#" .. seen[key])
    end
    return out
end
-- Pure: "A", "A and B", "A, B and C".
function PS.List(names)
    local n = #names
    if n < 2 then return tostring(names[1] or "?") end
    return table.concat(names, ", ", 1, n - 1) .. " and " .. names[n]
end

-- Pure: the stop whose trip is least worth it, or nil: few quests, none you asked for by name (the hand-in of one
-- you've yet to do can wait all the same), and a longer way round for them than PS.FAR each. visits: PS.Order's; keep: { [place] = true } (the stop you're on).
function PS.TooFar(visits, spots, me, cost, keep)
    local worst, at
    for i, v in ipairs(visits) do
        local n, asked = PS.QuestCount(v.jobs), keep and keep[v.place]
        for _, j in ipairs(v.jobs) do if (j.asked and not j.loose) or j.what == "run" then asked = true end end
        if not asked and n > 0 and n <= PS.FEW then
            local from = i == 1 and me or spots[visits[i - 1].place]
            local to = visits[i + 1] and spots[visits[i + 1].place]
            local round = v.leg + (to and ((cost(spots[v.place], to) or 60000) - (cost(from, to) or 60000)) or 0)
            local each = round / n
            if each > PS.FAR and (not worst or each > worst) then worst, at = each, i end
        end
    end
    return at and visits[at] or nil, worst
end

-- Pure but for pause: the plan's stops.
--   jobs, places, me, cost: as above. o: PS.Order's, and { far = false (leave nothing out for its trip) }
-- -> { stops, far = { [quest] = { place, yards } }, after = { { job (a hand-in left for when you're next there) } },
--      stuck = { job } }
function PS.Make(jobs, places, me, cost, o, pause)
    o = o or {}
    local spots = {}
    for key, p in pairs(places) do spots[key] = p.spot end
    local far, own = {}, {}
    -- (A stop you put somewhere yourself isn't left out for being a long way.)
    local keep = {}
    for p in pairs(o.first or {}) do keep[p] = true end
    for _, p in ipairs(PS.Flat(o.order)) do keep[p] = true end
    -- The hand-in of a quest you've yet to do doesn't shape the trip; at the place it's done it's part of the visit.
    local where = {}
    for _, j in ipairs(jobs) do
        if not j.loose and j.quest then where[j.quest .. "@" .. j.place] = true end
    end
    for _, j in ipairs(jobs) do own[j.key] = not j.loose or where[tostring(j.quest) .. "@" .. j.place] or false end
    local visits, stuck, from
    for _ = 1, 12 do
        local mine = {}
        for _, j in ipairs(jobs) do if own[j.key] and not far[j.quest or 0] then mine[#mine + 1] = j end end
        local v1, s1, _, f1 = PS.Order(mine, spots, me, cost, { first = o.first, order = o.order, from = from }, pause)
        visits, stuck, from = v1, s1, f1
        local v, yards = nil, nil
        if o.far ~= false then v, yards = PS.TooFar(visits, spots, me, cost, keep) end
        if not v then break end
        local n = PS.QuestCount(v.jobs)
        for _, j in ipairs(v.jobs) do far[j.quest] = { place = v.place, yards = yards * n, n = n } end
    end
    -- Those hand-ins: at a stop you make anyway after the quest is done; else a stop of their own when that's worth
    -- the way round for them; else when you're next there.
    local index, doneAt = {}, {}
    for _, j in ipairs(jobs) do index[j.key] = j end
    for i, v in ipairs(visits) do for _, j in ipairs(v.jobs) do doneAt[j.key] = i end end
    local function earliest(j)   -- the visit after which it can be handed in; nil: it can't in this plan
        local at = 0
        for need in pairs(j.needs or {}) do
            if index[need] then
                if not doneAt[need] then return nil end
                at = math.max(at, doneAt[need])
            end
        end
        return at
    end
    local after, groups, names = {}, {}, {}
    for _, j in ipairs(jobs) do
        if not own[j.key] and not far[j.quest] then
            local at, put = earliest(j), false
            for i = math.max(1, at or #visits + 1), #visits do
                if visits[i].place == j.place then
                    visits[i].jobs[#visits[i].jobs + 1] = j
                    put = true
                    break
                end
            end
            if not put and at then
                if not groups[j.place] then groups[j.place] = { at = 0 }; names[#names + 1] = j.place end
                local g = groups[j.place]
                g[#g + 1], g.at = j, math.max(g.at, at)
            elseif not put then after[#after + 1] = j end
        end
    end
    table.sort(names)
    for _, p in ipairs(names) do
        local g = groups[p]
        local best, at
        local before = PS.OwnPlace(o.order, p, visits)
        if before then
            best, at = 0, g.at
            for i, v in ipairs(visits) do if i > at and before[v.place] then at = i end end
        end
        for i = g.at, before and -1 or #visits do
            local a, b = i == 0 and me or spots[visits[i].place], visits[i + 1] and spots[visits[i + 1].place]
            local yd = (cost(a, spots[p]) or PS.NO_WAY) + (b and ((cost(spots[p], b) or PS.NO_WAY) - (cost(a, b) or PS.NO_WAY)) or 0)
            if not best or yd < best then best, at = yd, i end
        end
        if best and best / #g <= PS.FAR and o.far ~= false then
            local a, b = at == 0 and me or spots[visits[at].place], visits[at + 1]
            local v = { place = p, jobs = {}, leg = cost(a, spots[p]) or PS.NO_WAY }
            for i, j in ipairs(g) do v.jobs[i] = j end
            if b then b.leg = cost(spots[p], spots[b.place]) or PS.NO_WAY end
            table.insert(visits, at + 1, v)
            for _, h in ipairs(names) do if groups[h].at > at then groups[h].at = groups[h].at + 1 end end
        else
            for _, j in ipairs(g) do after[#after + 1] = j end
        end
    end
    local stops = PS.Join(visits, places, function(a, b) return cost(spots[a], spots[b]) end)
    PS.Reasons(stops, places, me)
    return { stops = stops, far = far, after = after, stuck = stuck }
end

-------------------------------------------------------------------------------
-- The words
-------------------------------------------------------------------------------

-- Pure: why each stop is where it is, in one line (stop.why). me.place: the place you're in.
function PS.Reasons(stops, places, me)
    local needed = {}   -- [job key] = the place of the job that needs it
    for _, s in ipairs(stops) do
        for _, j in ipairs(s.jobs) do
            for need in pairs(j.needs or {}) do
                if not needed[need] or j.what == "run" then needed[need] = { place = j.place, what = j.what } end
            end
        end
    end
    local cont = me.cont
    for i, s in ipairs(stops) do
        local opens, takes, asked
        for _, j in ipairs(s.jobs) do
            local n = needed[j.key]
            if n and n.what == "run" and not s.has[n.place] then
                if j.what == "hand" then opens = opens or { j.title, places[n.place].name }
                elseif j.what == "take" then takes = takes or places[n.place].name end
            end
            asked = asked or j.asked
        end
        local why
        if me.place and s.has[me.place] and i == 1 then
            why = "You're here: finished before you go anywhere else."
        elseif opens then
            why = string.format("Before %s: handing in %s opens a quest for it.", opens[2], opens[1])
        elseif takes then
            why = string.format("Before %s: you take a quest for it here.", takes)
        elseif s.dungeon then
            why = i > 1 and "The run you ticked, once what it needs is done." or "The run you ticked: nothing has to come before it."
        elseif s.cont ~= cont then
            why = "Across the sea: nothing in the plan is left to do on this side."
        elseif s.leg <= PS.NEAR and i > 1 then
            why = "Right beside " .. stops[i - 1].name .. "."
        elseif i == 1 then
            why = "The best place to begin from where you are."
        else
            why = "The shortest way on from " .. stops[i - 1].name .. "."
        end
        if s.cont ~= cont and (opens or takes) and i > 1 then why = why .. " Across the sea, with nothing left on this side." end
        s.why = why
        cont = s.cont
    end
end

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
-- Pure: what there is to do at a stop, short: "2 hand-ins, 1 quest to do". more: { hearth = true (set your
-- hearthstone there) }
function PS.Words(stop, more)
    more = more or {}
    local n, seen, run, looks = { hand = 0, ["do"] = 0, take = 0 }, {}, nil, nil
    local working = {}
    for _, j in ipairs(stop.jobs) do if j.what == "do" then working[j.quest] = true end end
    for _, j in ipairs(stop.jobs) do
        if j.what == "run" then run = true
        elseif j.what == "look" then looks = (looks or 0) + (j.n or 0)
        else
            local what = (j.what == "hand" and working[j.quest]) and "do" or j.what
            local key = what .. ":" .. tostring(j.quest)
            if not seen[key] then seen[key] = true; n[what] = n[what] + 1 end
        end
    end
    local parts = {}
    if n.hand > 0 then parts[#parts + 1] = plural(n.hand, "hand-in", "hand-ins") end
    if n["do"] > 0 then parts[#parts + 1] = plural(n["do"], stop.dungeon and "quest" or "quest to do", stop.dungeon and "quests" or "quests to do") end
    if math.max(n.take, looks or 0) > 0 then parts[#parts + 1] = math.max(n.take, looks or 0) .. " to pick up" end
    if #parts == 0 then parts[1] = run and "no quest for it in your log" or "nothing left to do" end
    if more.hearth then parts[#parts + 1] = "set your hearthstone" end
    return table.concat(parts, ", ")
end

PS.DO = { hand = "Hand in", ["do"] = "Do", take = "Pick up", run = "Run" }
-- Pure: a stop's quests, a row each, in the order they're done: { { quest, title, words, level } }.
function PS.Rows(stop)
    local out, at = {}, {}
    for _, j in ipairs(stop.jobs) do
        if j.quest then
            local r = at[j.quest]
            if not r then
                r = { quest = j.quest, title = j.title, level = j.level, what = j.what, words = PS.DO[j.what], purpose = j.purpose }
                at[j.quest] = r
                out[#out + 1] = r
            elseif j.what == "hand" and r.what ~= "hand" then
                r.words = r.words .. " and hand in"
                r.both = true
            end
            if j.what == "hand" and j.to then r.to = j.to end
        end
    end
    return out
end
