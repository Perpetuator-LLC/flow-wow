-- Self-tests for the hitches of 31 Dec 2026 (the diagnostics of 26.53.125 and 26.53.131), mended in 26.53.143:
--   gather: questie              87 to 108 ms, one quest in one piece  -> it rests within a quest too, and names the quest
--   world map (full redraw)      79 ms, "route"                        -> a redraw never searches for a leg's way: they come
--                                                                         a moment later, searched a few ms a frame
--   walked ways                  64 ms, where the same work took 5     -> not told by the record: what it was at, and whether
--                                                                         a clean-up of memory began with it, are on it now
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...
local with = ns.tests.With

ns:Register("test", "gathering quests: a thing hundreds of mobs drop is looked up a little a frame, and comes out the same", function(t)
    local Q, N = ns.quests, ns.nav
    local MOBS = 60
    local npcs = {}
    for i = 1, MOBS do npcs[i] = { name = "Made-up Mob " .. i, minLevel = 20, maxLevel = 22, rank = 0, spawns = { [14] = { { i, i }, { i, 50 } } } } end
    local drops = {}
    for i = 1, MOBS do drops[i] = i end
    local db = {
        GetQuest = function(id) return id == 990143 and { name = "Made-up Writ", level = 20, ObjectiveData = { { Type = "item", Id = 990144 } } } or nil end,
        GetItem = function(id) return id == 990144 and { name = "Made-up Potion", npcDrops = drops } or nil end,
        GetNPC = function(id) return npcs[id] end,
    }
    local log = { { id = 990143, title = "Made-up Writ", complete = false, objectives = { { text = "Made-up Potion: 0/1", finished = false } } } }
    local parts = {}
    local function gathered(fn)
        local out
        with(Q, "QuestieDB", function() return db end, function() with(Q, "Log", function() return log end, function()
            with(Q, "ClassQuestSteps", function() return {} end, function() with(Q, "UiMapForArea", function() return 1411 end, function()
                with(Q, "unplaced", nil, function() with(ns.perf, "AddPart", function(_, part) parts[part] = true end, function() out = fn() end) end)
            end) end)
        end) end)
        return out
    end
    local function said(goals)
        local out = {}
        for i, g in ipairs(goals or {}) do
            out[i] = table.concat({ g.key, g.text or "", #(g.points or {}), #(g.npcs or {}), #(g.droppers or {}), table.concat(g.details or {}, "|") }, ";")
        end
        return table.concat(out, "\n")
    end
    local whole = said(gathered(function() return Q._LogSteps() end))
    t:ok(whole:find("990143:1", 1, true) ~= nil and whole:find(";" .. MOBS .. ";", 1, true) ~= nil, "its step, with every mob that drops it")
    local frames, now = 0, 0
    local goals = gathered(function()
        -- (A clock that says each piece used the frame up.)
        local step = N.Sliced(Q._LogSteps, 1, function() now = now + 100 return now end)
        local done, res
        repeat done, res = step(); frames = frames + 1 until done or frames > 2000
        return res
    end)
    t:ok(frames > MOBS, "it can stop at each mob, not only between two quests: " .. frames .. " frames")
    t:eq(said(goals), whole, "the same steps as in one go")
    t:ok(parts["quest 990143: what drops it"] and parts["quest 990143"], "the record names the quest and what it was at")
end)

-- A walked line of n points, 15 yards apart, on a made-up continent.
local C = 987143
local function line(n)
    local g = { x = {}, y = {}, adj = {}, w = {} }
    for i = 1, n do
        g.x[i], g.y[i], g.w[i], g.adj[i] = (i - 1) * 15, 0, 4, {}
        if i > 1 then table.insert(g.adj[i - 1], i); table.insert(g.adj[i], i - 1) end
    end
    return g
end

ns:Register("test", "map legs: a search along your trails can stand still between frames, and one whose trails changed is asked again", function(t)
    local N = ns.nav
    with(ns.db.nav, "graphs", { [C] = line(160) }, function() with(N, "noPath", nil, function()
        N._ForgetGrid(C)
        local path, yards = N._astar(C, 1, 160)
        local rests = 0
        local path2, yards2 = N._astar(C, 1, 160, function() rests = rests + 1 end)
        t:ok(rests >= 3, "it rests on the way: " .. rests)
        t:ok(path and path2 and #path == #path2 and yards == yards2, "the same way")
        local _, _, looked = N._astar(C, 1, 160, function() N.NetworkChanged(C, "a test") end)
        t:eq(looked, false, "its trails renumbered meanwhile: not an answer")
        -- No way there: what it could reach is kept, but not when two stretches were joined while it stood still.
        local g = ns.db.nav.graphs[C]
        g.x[161], g.y[161], g.w[161], g.adj[161] = 9000, 0, 1, {}
        N._astar(C, 1, 161, function() N.joins = N.joins + 1 end)
        t:eq(N.noPath, nil, "joined meanwhile: what it saw isn't kept")
        N._astar(C, 1, 161, function() end)
        t:ok(N.noPath ~= nil, "else it is")
    end) end)
    N._ForgetGrid(C)
end)

ns:Register("test", "map legs: a redraw never searches; the ways come a moment later, all at once, and stay while new ones are looked for", function(t)
    local N, M = ns.nav, ns.mapOverlay
    local a, b = { cont = C, wx = 0, wy = 5 }, { cont = C, wx = 1500, wy = 5 }
    local work, over, redraws, searches = nil, nil, 0, 0
    local find = N.TrailLeg
    local function go()
        t:eq(M.WayOf(a, b, false), nil, "not known yet: straight")
        t:eq(#M.waysOwed, 1, "and left for later")
        M.WaysSoon(M.waysOwed)
        M.WaysSoon({ { a, b } })
        t:ok(M.waysJob ~= nil and searches == 1, "one job, whatever is redrawn meanwhile")
        work(function() end); over(true)
        t:ok(redraws == 1 and M.waysJob == nil, "then one redraw")
        M.waysOwed = {}
        local way = M.WayOf(a, b, false)
        t:ok(way and #way >= 3 and #M.waysOwed == 0, "along the trail, with nothing to search")
        N.NetworkChanged(C, "a test")
        t:ok(M.WayOf(a, b, false) == way and #M.waysOwed == 1, "you walked on and it's to be searched again: drawn as it was till then")
        M.waysOwed = nil
        t:ok(#(M.WayOf(a, b, false) or {}) >= 3, "in one go where nothing is spread (a self-test)")
        -- The map closed: the search ends, and nothing is drawn.
        with(M, "MapOpen", function() return false end, function()
            M.WaysSoon({ { a, b } })
            work(function() end); over(true)
        end)
        t:ok(redraws == 1 and M.waysJob == nil, "the map closed: no redraw")
    end
    with(ns.db.nav, "graphs", { [C] = line(101) }, function() with(ns.db.nav, "arrowPaths", true, function()
        with(ns.perf, "Spread", function(_, fn, done) searches = searches + 1; work, over = fn, done return {} end, function()
            with(M, "MapOpen", function() return true end, function() with(M, "Redraw", function() redraws = redraws + 1 end, function()
                with(M, "ways", {}, function() with(M, "waysN", 0, function() with(M, "waysJob", nil, function() with(M, "waysList", {}, function()
                    with(M, "waysOwed", {}, function()
                        N._ForgetGrid(C)
                        t:runs("the legs", go)
                    end)
                end) end) end) end)
            end) end)
        end)
    end) end)
    t:eq(N.TrailLeg, find, "(the real search was used)")
    N._ForgetGrid(C)
end)

-- (26.53.222) "arrow + minimap (2/s): one run took 50 ms or more", 54 of 60 ms the trail (1 Jan).
ns:Register("test", "route: the arrow's own search along your trails is spread over frames, and the arrow goes on meanwhile", function(t)
    local N, turns, PJ = ns.nav, ns.turns, ns.planJob
    local kept, key = N._Route(), "test:spread"
    local queued
    -- (As many frames as it takes. -> how many)
    local function frames()
        local n = 0
        while queued and n < 500 do local go = queued; queued = nil; go(); n = n + 1 end
        return n
    end
    local function go()
        local p, pt = { cont = C, wx = 0, wy = 5 }, { cont = C, wx = 599 * 15, wy = 5 }
        local function steer(k, from, to) from = from or p; to = to or pt; N._LookNow(); return N._steerTo(from, to, math.abs(to.wx - from.wx), k or key, false) end
        N._Route(true, nil)
        local x, y, how = steer()
        t:ok(how == "direct" and x == pt.wx and y == pt.wy and N.looking and N.wayLooking, "a long search: straight at the step meanwhile, and that's no way chosen")
        local L = N.looking
        steer()
        t:ok(N.looking == L, "the next look waits for the same search")
        t:ok(frames() >= 10 and L.over, "it took many frames, a little in each")
        x, y, how = steer()
        t:ok(how == "path" and y == 0 and x < 300 and not N.looking and not N.wayLooking, "then along the trail: " .. tostring(how))
        -- Off the trail: looked for again, and the one you were on stands till then.
        local off = { cont = C, wx = 3000, wy = 62 }
        how = select(3, steer(nil, off))
        t:ok(how == "path" and N.looking, "off it: still along it while it looks again: " .. tostring(how))
        L = N.looking
        steer("test:another")
        t:ok(L.job.over and N.looking ~= L, "another step: the old search is dropped")
        N.NetworkChanged(C, "a test")
        L = N.looking
        steer("test:another")
        t:ok(L.job.over and N.looking ~= L, "your trails renumbered: begun again")
        frames()
        -- No way there: everything within reach is looked at first, and that's where the 54 ms went.
        local g, far = ns.db.nav.graphs[C], { cont = C, wx = 20000, wy = 5 }
        g.x[601], g.y[601], g.w[601], g.adj[601] = 20000, 0, 1, {}
        N._ForgetGrid(C)
        N._Route(true, nil)
        steer("test:far", p, far)
        t:ok(N.looking and frames() >= 10, "spread too")
        how = select(3, steer("test:far", p, far))
        t:ok(how == "direct" and N.howWhy == "no trail to it" and not N.wayLooking, "then straight, and it says why: " .. tostring(N.howWhy))
        t:ok(N.looked and N.looked.key == "test:far" and N.looked.points >= 600, "and isn't looked for again at once")
    end
    with(ns.db.nav, "graphs", { [C] = line(600) }, function() with(ns.db.nav, "arrowPaths", true, function() with(N, "noPath", nil, function()
        with(N, "looked", nil, function() with(N, "looking", nil, function() with(N, "howWhy", nil, function() with(N, "mustTrail", nil, function()
            with(PJ, "stand", true, function() with(turns, "Share", function() return 0 end, function() with(turns, "Next", function(fn) queued = fn end, function()
                N._ForgetGrid(C)
                t:runs("the arrow", go)
            end) end) end)
        end) end) end) end)
    end) end) end)
    N.wayLooking = nil
    N._Route(true, kept)
    N._ForgetGrid(C)
end)

-- (26.53.291) "arrow + minimap (2/s): one run took 50 ms or more", "travel icon, 64 ms of 68", four times (1 Jan): a hearthstone had
-- landed with the next step 10,857 yards away, and the walk it's weighed against was looked for in one go.
ns:Register("test", "travel icon: the walk your hearthstone is weighed against is looked for over frames, once, and never for nothing", function(t)
    local N, PJ, turns = ns.nav, ns.planJob, ns.turns
    local now, me, queued, searches, weighed = 1000, { cont = C, wx = 0, wy = 5, map = 1411 }, nil, 0, {}
    local pt = { cont = C, wx = 599 * 15, wy = 5, map = 1411, x = 0.5, y = 0.5 }
    local function frames()
        local n = 0
        while queued and n < 500 do local go = queued; queued = nil; go(); n = n + 1 end
        return n
    end
    local look, path = N._HearthSaving, N.PathYards
    local function go()
        t:eq(look("test:far", pt, 8985), nil, "a far step: nothing to offer yet")
        t:ok(queued and searches == 1 and #weighed == 0, "its walk is being looked for")
        now = now + 4
        look("test:far", pt, 8985)
        t:eq(searches, 1, "asked again: the same search")
        t:ok(frames() >= 10 and #weighed == 1, "many frames, a little in each")
        t:near(weighed[1], 8995, 20, "along the trail")
        t:eq(look("test:far", pt, 8985), 300, "then what it saves")
        now = now + 4
        t:ok(look("test:far", pt, 8985) == 300 and searches == 1 and #weighed == 2, "standing there: the walk is known, only the weighing is new")
        now, me = now + 4, { cont = C, wx = 100, wy = 5, map = 1411 }
        t:ok(look("test:far", pt, 8885) == 300 and searches == 2 and queued, "you walked on: looked for again, and the answer stands meanwhile")
        frames()
        now, me = now + 4, { cont = C, wx = 4000, wy = 5, map = 1411 }
        t:ok(look("test:far", pt, 4985) == nil and queued, "carried far off: the old answer says nothing here")
        -- Another step: the old search is dropped.
        look("test:other", { cont = C, wx = 7500, wy = 5, map = 1411, x = 0.4, y = 0.4 }, 3500)
        local n = #weighed
        frames()
        t:ok(#weighed == n + 1 and weighed[#weighed] < 3600, "only the new step's is weighed")
        -- Your trails change under it: no answer from old ones, and it's asked again at once.
        now = now + 40
        look("test:other", { cont = C, wx = 7500, wy = 5, map = 1411, x = 0.4, y = 0.4 }, 3500)
        n = #weighed
        N.NetworkChanged(C, "a test")
        frames()
        t:eq(#weighed, n, "the trails changed: nothing weighed")
        n = searches
        look("test:other", { cont = C, wx = 7500, wy = 5, map = 1411, x = 0.4, y = 0.4 }, 3500)
        t:eq(searches, n + 1, "looked for anew")
        -- Nothing is worked out whose answer wouldn't be shown.
        local arrow = { SetAlpha = function() end, ClearAllPoints = function() end, SetPoint = function() end, SetSize = function() end, SetScale = function() end }
        n, now = searches, now + 40
        with(N, "travelAct", nil, function() with(N, "travelKey", nil, function() with(N, "travelSkip", { ["test:other"] = true }, function()
            with(N, "port", nil, function() N.ShowTravel({ arrow = arrow }, "test:other", pt, 3500) end)
        end) end) end)
        t:ok(searches == n and N.HearthWalk() ~= nil, "a step you walk to by your own choice: no search")
        local was = #weighed
        frames()
        t:eq(#weighed, was, "and the one under way is dropped")
    end
    local hearth = ns.hearth
    with(ns.db.nav, "graphs", { [C] = line(600) }, function() with(ns.db.nav, "arrowPaths", true, function() with(N, "noPath", nil, function()
        with(N, "PlayerPos", function() return me end, function() with(hearth, "Saves", function(_, _, _, _, walk) weighed[#weighed + 1] = walk; return 300, "Test Inn" end, function()
            with(N, "PathYards", function(...) searches = searches + 1; return path(...) end, function()
                with(ns.gates, "Walk", function() return nil end, function() with(PJ, "stand", true, function()
                    with(turns, "Share", function() return 0 end, function() with(turns, "Next", function(fn) queued = fn end, function()
                        N._ForgetGrid(C)
                        N._HearthClock(function() return now end)
                        t:runs("the travel icon", go)
                        N._HearthClock(nil)
                    end) end)
                end) end)
            end)
        end) end)
    end) end) end)
    N._ForgetGrid(C)
end)

ns:Register("test", "perf: a hitch says whether a clean-up of memory began with it", function(t)
    local P = ns.perf
    local m = { made = 0, cleaned = 0, peak = 0, n = 0 }
    local early, hit = { at = 90, ms = 60 }, { at = 100.2, ms = 64 }
    with(P, "hitches", { hit, early }, function()
        for i, kb in ipairs({ 100, 150, 200 }) do P.MemStep(m, kb, 97 + i) end
        t:eq(P.CleanWords(hit, m, 101, 30), nil, "too soon to tell")
        P.MemStep(m, 180, 101); P.MemStep(m, 120, 102); P.MemStep(m, 130, 103); P.MemStep(m, 125, 104)
        t:ok(m.cleaned == 3 and m.turns == 2, "two clean-ups began, one over two readings")
        t:ok(hit.turned and not early.turned, "the first began with the later hitch only")
        t:ok(P.CleanWords(hit, m, 110, 30):find("2 did in 30 s", 1, true) ~= nil, "said, with how often they begin")
        t:ok(P.CleanWords(early, m, 110, 30):find("its own", 1, true) ~= nil, "the other's time is its own")
        t:eq(P.CleanWords(nil, m, 110, 30), nil, "no hitch: nothing")
        -- On the problems list, once it's known.
        local e = {}
        with(ns.problems, "Note", function() return e end, function()
            P.Watch({ ["a made-up row for a clean-up"] = { max = 64, hits = 1, hitch = { at = -1000, ms = 64, turned = true } } })
        end)
        t:ok(tostring(e.clean):find("likely that", 1, true) ~= nil, "on its entry: " .. tostring(e.clean))
    end)
end)

ns:Register("test", "walked ways: a slice says what it was at", function(t)
    local TW = ns.trailWalk
    with(TW, "stage", nil, function() with(ns.db.nav, "walks", {}, function() with(ns.db.nav, "graphs", { [C] = line(12) }, function()
        with(TW, "stats", { runs = 0, slices = 0, slowest = 0 }, function()
            t:runs("worked out", TW.BuildNow, C)
            t:eq(TW.stage, "the ways between the zones", "its last stage")
        end)
    end) end) end)
end)
