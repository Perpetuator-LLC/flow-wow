-- Self-tests for 26.53.170: trails that cross on the map but not in the world (TrailLevels.lua), the marks a walk keeps for it
-- (Walks.lua) and the second way's colour on the world map (MapPaths.lua).
-- Same harness as Modules/Tests.lua; made-up walks on a continent of the test's own, only Flow's own functions stood in for.

local _, ns = ...

local with = ns.tests.With
local C = 98772

-- A walk along these corners ({ x, y }), a point every 6 yards at most, moved by (dx, dy), as Walks.lua writes it.
local function walk(corners, dx, dy, marks)
    local W = ns.walks
    local px, py = corners[1][1] + (dx or 0), corners[1][2] + (dy or 0)
    local s = { W.Start(px, py, marks and marks.indoor), marks and marks.name and W.Mark(W.NAME, marks.name) or nil }
    for i = 2, #corners do
        local bx, by = corners[i][1] + (dx or 0), corners[i][2] + (dy or 0)
        local n = math.ceil(math.sqrt((bx - px) ^ 2 + (by - py) ^ 2) / 6)
        local ax, ay, lx, ly = px, py, px, py
        for k = 1, n do
            local x, y = math.floor(ax + (bx - ax) * k / n + 0.5), math.floor(ay + (by - ay) * k / n + 0.5)
            s[#s + 1] = W.Step(x - lx, y - ly)
            lx, ly = x, y
        end
        px, py = bx, by
    end
    return table.concat(s)
end
local NORTH, EAST = { { -90, 0 }, { 90, 0 } }, { { 0, -90 }, { 0, 90 } }
-- So many of a walk, each `wide` yards beside the last, every other one the other way.
local function many(out, corners, n, wide, marks)
    for i = 1, n do
        local c = corners
        if i % 2 == 0 then
            c = {}
            for k = #corners, 1, -1 do c[#c + 1] = corners[k] end
        end
        local off = (wide or 0) * (i - (n + 1) / 2)
        out[#out + 1] = walk(c, corners == EAST and off or 0, corners == EAST and 0 or off, marks)
    end
    return out
end
local function bridge() return many(many({}, NORTH, 5), EAST, 3, 3) end
-- What's found within so many yards of where they cross (16: the crossing itself; the rest of each walk is only time).
local function near(reach)
    local TL, only = ns.trailLevels, {}
    for x = -reach, reach - 1, TL.SPOT do for y = -reach, reach - 1, TL.SPOT do only[TL._SpotKey(x, y)] = true end end
    return only
end
local function find(tracks, reach) return ns.trailLevels.Find(ns.trailLevels.Index(tracks), near(reach or 16)) end
local function kept(tracks)
    local out, n = {}, 0
    for i, s in ipairs(tracks) do out[i] = { t = 100 + i, s = s }; n = n + ns.walks.Count(s) end
    return { tracks = out, n = n }
end

ns:Register("test", "trail levels: a crossing where somebody once turned is one place, as before", function(t)
    local TL = ns.trailLevels
    local tracks = bridge()
    tracks[#tracks + 1] = walk({ { -90, 0 }, { 0, 0 }, { 0, 90 } })
    t:eq(#TL.At(TL.Index(tracks), 4, 4, TL.CROSS), 1, "one turn joins every walk through it")
    t:eq(#find(tracks), 0, "so nothing crosses over anything")
end)

ns:Register("test", "trail levels: a bridge over a road: one line every time, and nobody ever turned", function(t)
    local list = find(bridge())
    t:eq(#list, 1, "one such crossing")
    local c = list[1]
    if not c then return end
    t:ok(math.abs(c.x) <= 12 and math.abs(c.y) <= 12, "where they cross")
    t:ok(c.na == 5 and c.nb == 3 and not c.over, "the more walked way first: " .. c.na .. ", " .. c.nb)
    t:ok(c.sure >= 75 and c.why:find("never from one to the other", 1, true), "how sure, and why")
    t:eq(#find(many(many({}, NORTH, 2), EAST, 1)), 0, "walked twice and once: too little to go by, so one place")
end)

ns:Register("test", "trail levels: a road over open ground that somebody crossed stays one place", function(t)
    t:eq(#find(many(many({}, NORTH, 6, 4), EAST, 1)), 0, "a wide road and one wander over it")
    local tracks = {}
    for i = 0, 5 do tracks[#tracks + 1] = walk({ { -80, -70 + i * 27 }, { 80, 65 - i * 27 } }) end
    t:eq(#find(tracks, 40), 0, "a meadow walked every way once")
end)

ns:Register("test", "trail levels: a spiral down a cave goes under itself", function(t)
    local ROUND = { { -80, 0 }, { 60, 0 }, { 60, 60 }, { 0, 60 }, { 0, -80 } }
    t:eq(#find(many({}, ROUND, 2, 0, { indoor = true })), 1, "in and out again, indoors: two levels")
    t:eq(#find(many({}, ROUND, 2)), 0, "the same out of doors: a loop round a field")
end)

ns:Register("test", "trail levels: a hall over a passage: on one line for a stretch, apart at both ends", function(t)
    local HALL = { { -100, 60 }, { -28, 0 }, { 28, 0 }, { 100, 60 } }
    local UNDER = { { -100, -60 }, { -28, 0 }, { 28, 0 }, { 100, -60 } }
    local list = find(many(many({}, HALL, 5), UNDER, 4))
    t:eq(#list, 1, "found once")
    t:ok(list[1] and list[1].over, "as one over the other")
    t:eq(#find(many(many({}, HALL, 4), UNDER, 3)), 0, "four times and three: too little to go by yet")
end)

ns:Register("test", "trail levels: two names of the game's for two ways that cross: one walk each will do", function(t)
    local function two(a, b) return many(many({}, NORTH, 1, 0, { name = a }), EAST, 1, 0, { name = b }) end
    t:eq(#find(two(1, 2)), 1, "the hall and the city under it")
    t:eq(#find(two(1, 1)), 0, "one name: as anywhere")
end)

ns:Register("test", "trail levels: a walk that joins two levels joins them for good, and only its own ground is looked at", function(t)
    local TL, nav = ns.trailLevels, ns.db.nav
    with(nav, "walks", { [C] = kept(bridge()) }, function() with(nav, "levels", {}, function()
        local first = TL.BuildNow(C)
        t:eq(#first.list, 1, "a bridge")
        local tracks = nav.walks[C].tracks
        -- Far from it: what was found stays, and nothing there is looked at.
        tracks[#tracks + 1] = { t = 200, s = walk({ { 900, 900 }, { 960, 900 } }) }
        local points = TL.New(tracks, first.seen)
        t:eq(points and points[1] and points[1][1] or 0, 900, "only the new walk's points")
        t:eq(TL.BuildNow(C).list[1], first.list[1], "the bridge as it was kept")
        tracks[#tracks + 1] = { t = 300, s = walk({ { -90, 0 }, { 0, 0 }, { 0, 90 } }) }
        local c = TL.BuildNow(C)
        t:eq(#c.list, 0, "somebody turned: one place now")
        t:eq(#c.joined, 1, "noted")
        local again = TL.Merge(c.list, first.list, nil, c.joined, TL.Index({}))
        t:eq(#again, 0, "never parted again, also when that walk is gone")
    end) end)
end)

ns:Register("test", "trail levels: the same with rests as without, and another look only after enough new walking", function(t)
    local TL, rests = ns.trailLevels, 0
    local function rest() rests = rests + 1 end
    local a, b = find(bridge()), TL.Find(TL.Index(bridge(), nil, rest), near(16), rest)
    t:eq(b[1] and b[1].why, a[1] and a[1].why, "the same crossing")
    t:ok(rests >= 20, "with rests between: " .. rests)
    t:ok(TL.Due(nil, 0, 0), "nothing known yet: look")
    t:ok(not TL.Due({}, TL.AGAIN - 1, 0) and TL.Due({}, TL.AGAIN, 0), "then every so many new points")
end)

-- The network the map draws for the bridge: one point where the two cross, four arms of three joins.
local function network()
    local g = { x = { 0 }, y = { 0 }, w = { 8 }, adj = { {} } }
    for arm, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local last = 1
        for k = 1, 3 do
            local n = #g.x + 1
            g.x[n], g.y[n], g.w[n], g.adj[n] = d[1] * k * 30, d[2] * k * 30, arm <= 2 and 5 or 3, { last }
            table.insert(g.adj[last], n)
            last = n
        end
    end
    return g
end
ns:Register("test", "trail levels: on the map the second way has its colour round the crossing, and goes back to the usual one", function(t)
    local TL = ns.trailLevels
    local g, list = network(), find(bridge())
    local paint = TL.Paint(g, list)
    t:ok(paint ~= nil, "something to draw")
    if not paint then return end
    t:ok(not paint.hide[1 * 8192 + 2] and not paint.hide[2 * 8192 + 3], "the bridge is drawn as it was")
    t:ok(paint.hide[1 * 8192 + 8] and paint.hide[1 * 8192 + 11], "the road's joins at the crossing are left out")
    local near, far, across = 0, 0, 0
    for _, l in ipairs(paint.lines) do
        if l[7] == TL.SHADES then near = math.max(near, math.abs(l[2]), math.abs(l[4])) end
        if l[7] > 0 then far = math.max(far, math.abs(l[2]), math.abs(l[4])) end
        if (l[2] < 0) ~= (l[4] < 0) and math.min(math.abs(l[2]), math.abs(l[4])) > 0.01 then across = across + 1 end
    end
    t:ok(near >= 15 and near < far, "full colour round the crossing, to " .. near .. " yd")
    t:ok(far <= TL.EXTRA + 10, "and gone after " .. far .. " yd")
    t:eq(across, 0, "a gap where it goes under the bridge")
    t:eq(TL.Paint(g, {}), nil, "no crossing: nothing changes")
    g.adj[1], g.adj[8], g.adj[11] = { 2, 5 }, {}, {}
    t:eq(#TL.Paint(g, list).lines, 0, "the road isn't on the map: no line of it in the air")
    local c = TL.Colours({ { x = 0, y = 0 }, { x = 50, y = 0 }, { x = 100, y = 0 }, { x = 2000, y = 0 } })
    t:ok(c[1] ~= c[2] and c[2] ~= c[3] and c[1] ~= c[3], "crossings close by: a colour each")
    t:eq(c[4], c[1], "far off: the first again")
end)

ns:Register("test", "trail levels: the second ways' colours are never the route's or the usual one", function(t)
    local th = ns.theme
    t:eq(#th.walkedOver, ns.trailLevels.COLOURS, "as many as the rule gives out")
    local function off(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
    for i, c in ipairs(th.walkedOver) do
        for _, mode in ipairs({ "auto", "distance", "custom" }) do t:ok(off(c, th:ModeColor(mode)) > 0.3, i .. " apart from the route's " .. mode) end
        t:ok(off(c, th.walked) > 0.3, i .. " apart from the usual yellow")
        for j = i + 1, #th.walkedOver do t:ok(off(c, th.walkedOver[j]) > 0.2, i .. " and " .. j .. " apart") end
    end
end)

ns:Register("test", "map paths: a second way is drawn over the others in its colour, and a line used again is as new (26.53.170)", function(t)
    local P, TL = ns.mapPaths, ns.trailLevels
    local pool = {}
    local function make()
        return { SetThickness = function(l, v) l.thick = v end, SetColorTexture = function(l, r, gr, b, a) l.ink = { r, gr, b, a } end,
            SetDrawLayer = function(l, _, n) l.sub = n end, Show = function() end, SetStartPoint = function() end, SetEndPoint = function() end }
    end
    local g, usual = network(), ns.theme.walked
    local pr = { x = {}, y = {} }
    for i = 1, #g.x do pr.x[i], pr.y[i] = 0.5 + g.x[i] / 1000, 0.5 + g.y[i] / 1000 end
    local function draw(paint)
        local _, n = P.DrawSlice({ joins = P.Joins(g), i = 1, n = 0, pr = pr, c = "canvas", w = 1000, h = 800, scale = 1, col = usual, paint = paint },
            pool, make, 100, function() return 0 end)
        return n
    end
    local hidden = { [1 * 8192 + 8] = true }
    local over = { { 0, 0, 0, 0, 1, 2, TL.SHADES, 0.5, 0.5, 0.5, 0.6 }, { 0, 0, 0, 0, 1, 2, 0, 0.5, 0.6, 0.5, 0.7 }, { 0, 0, 0, 0, 1, 2, 1, 7, 7, 8, 8 } }
    t:eq(draw({ hide = hidden, lines = over }), 13, "twelve joins less one, and the two lines on this map")
    local top, last, rose = pool[12], pool[13], ns.theme.walkedOver[2]
    t:ok(top.sub == 1 and top.ink[1] == rose[1] and top.ink[3] == rose[3], "its own colour, over the others")
    t:ok(top.thick >= P.OVER_THICK and top.ink[4] >= P.OVER_ALPHA, "never a hair")
    t:eq(last.ink[3], usual[3], "the usual colour where it ends")
    t:eq(draw(nil), 12, "no second way: every join")
    t:ok(top.sub == 0 and top.ink[3] == usual[3], "the line used again is an ordinary one")
    with(P, "MAX_LINES", 4, function() t:eq(draw({ hide = hidden, lines = over }), 6, "at most so many joins, and the second ways all the same") end)
end)

ns:Register("test", "map paths: the second ways are worked out once, again when more is known, and placed on each map shown (26.53.170)", function(t)
    local P, TL, g = ns.mapPaths, ns.trailLevels, network()
    local function paint() return P.PaintOf(g, C, 0) end
    with(ns.db.nav, "levels", { [C] = { v = TL.RECIPE, list = find(bridge()), joined = {} } }, function() with(TL, "gen", TL.gen + 1000, function()
        local a = paint()
        t:ok(a and #a.lines > 0, "the bridge's road")
        t:eq(paint(), a, "kept")
        if not a then return end
        local l = a.lines[1]
        P._place(a, { base = "one", k = { 0.5, 0.001, 0, 0.5, 0, 0.002 } }, C, 1)
        t:near(l[8], 0.5 + l[1] * 0.001, 1e-9, "across")
        t:near(l[11], 0.5 + l[4] * 0.002, 1e-9, "and down")
        P._place(a, { base = "two", k = { 0, 0.001, 0, 0, 0, 0.002 } }, C, 1)
        t:near(l[8], l[1] * 0.001, 1e-9, "another map: placed again")
        ns.db.nav.levels[C].list = {}
        TL.gen = TL.gen + 1
        t:eq(paint(), nil, "joined by a walk since: nothing of its own to draw")
    end) end)
end)

ns:Register("test", "map paths: made ready with rests it's the same drawing, and a step walked meanwhile doesn't make it all again in one frame (26.53.192)", function(t)
    local P, TL = ns.mapPaths, ns.trailLevels
    local function flat(list, n)
        local out = {}
        for i, l in ipairs(list) do out[i] = table.concat(l, ",", 1, n) end
        return table.concat(out, " ")
    end
    local function said(got)
        local hid = {}
        for k in pairs(got.paint and got.paint.hide or {}) do hid[#hid + 1] = k end
        table.sort(hid)
        return flat(got.joins, 3) .. " | " .. table.concat(hid, " ") .. " | " .. flat(got.paint and got.paint.lines or {}, 7)
    end
    local PJ, g, rests, whole, step = ns.planJob, network(), 0, 0, nil
    local function rest()
        rests = rests + 1
        if step and rests == 2 then step() end
    end
    local joins, paint = P.Joins, TL.Paint
    local map, drawn, job, done = 1, 0, nil, nil
    local function draw(got) drawn = drawn + 1; t:ok(got and got.joins and got.pr, "with what was made ready") end
    local function soon()
        rests, job = 0, nil
        P.DrawSoon()
        return job and job(rest)
    end
    local function run()
        local one = said(P.Ready(network(), C, map))
        t:ok(one:find("| %d+ .*| .") ~= nil, "a second way is among it")
        whole = 0
        local got = soon()
        t:ok(got and rests >= 5, "made ready over frames, with a rest now and then: " .. rests)
        if not got then return end
        t:eq(said(got), one, "the same drawing")
        done(true, got)
        t:eq(drawn, 1, "then drawn")
        -- A step on a path you know changes how often it was walked, and with it what everything is kept by.
        local key = P.JoinsKey(g, 0)
        step = function() g.w[1] = g.w[1] + 1 end
        g.w[2] = g.w[2] + 1
        got = soon()
        done(true, got)
        t:ok(drawn == 2 and P.JoinsKey(g, 0) ~= key, "walked on while it was made: drawn all the same")
        t:eq(whole, 0, "and none of it was worked out in one go")
        step = function() ns.nav.graphVersion[C] = 1 end
        g.w[2] = g.w[2] + 1
        got = soon()
        P.last = "kept"
        done(true, got)
        t:ok(drawn == 2 and P.last == nil, "tidied meanwhile, its points numbered anew: not drawn, made again with the next look")
        step = function() map = 2 end
        g.w[2] = g.w[2] + 1
        got = soon()
        done(true, got)
        t:eq(drawn, 2, "another map by then: not drawn on that one")
    end
    local stood = { { ns.db.nav, "graphs", { [C] = g } }, { ns.db.nav, "levels", { [C] = { v = TL.RECIPE, list = find(bridge()), joined = {} } } },
        { ns.db.nav, "mapPathsClean", nil }, { ns.nav, "graphVersion", {} }, { TL, "gen", TL.gen + 2000 }, { PJ, "stand", true }, { P, "last", nil }, { P, "MapNow", function() return map end },
        { P, "ContOf", function() return C end }, { P, "Draw", draw }, { P, "Joins", function(a, b, r) if not r then whole = whole + 1 end return joins(a, b, r) end },
        { TL, "Paint", function(a, b, r) if not r then whole = whole + 1 end return paint(a, b, r) end },
        { ns.perf, "Spread", function(_, fn, after) job, done = fn, after return { Stop = function() end } end } }
    for _, s in ipairs(stood) do
        local inner = run
        run = function() with(s[1], s[2], s[3], inner) end
    end
    run()
end)

ns:Register("test", "walks: a place's name and the time are kept in the track, and older tracks read as before (26.53.170)", function(t)
    local W = ns.walks
    for _, v in ipairs({ 0, 1, 88, 89, 4000, W.BIG }) do t:eq(W.MarkOf(W.Mark(W.NAME, v), 1), v, "number " .. v .. " back") end
    t:eq(W.MarkOf(W.Mark(W.TIME, 1e6), 1), W.BIG, "never more than two characters hold")
    local s = W.Start(10, 20, true) .. W.Mark(W.NAME, 3) .. W.Step(1, 0) .. W.Mark(W.TIME, 75) .. W.INDOOR .. W.Step(1, 0) .. W.Step(1, 0)
    local p = W.Decode(s)
    t:eq(#p, 4, "every point")
    t:eq(W.Count(s), 4, "the marks aren't counted")
    t:ok(p[1][3] and p[1][4] == 3, "the first point: indoors, its name")
    t:ok(p[3][5] == 75 and not p[3][3] and p[4][5] == nil, "the time at its point only")
    t:eq(p[4][1], 13, "and where you went")
    local c = {}
    t:ok(W.NameOf(c, "1:Here") == 1 and W.NameOf(c, "1:There") == 2 and W.NameOf(c, "1:Here") == 1 and W.NameOf(c, nil) == nil, "a name once in the list")
    local k = { marked = 100, last = 100 }
    t:eq(W.Marks(k, 1, 101), W.Mark(W.NAME, 1), "a new name")
    t:eq(W.Marks(k, 1, 103), "", "the same place, a moment later: nothing")
    t:eq(W.Marks(k, 1, 103 + W.STOOD), W.Mark(W.TIME, 3 + W.STOOD), "after a stand: how long since the last mark")
    t:eq(W.Marks(k, 2, 105 + W.STOOD), W.Mark(W.NAME, 2), "another name")
end)

ns:Register("test", "trail levels: the diagnostics say what's believed apart near you, and why", function(t)
    local TL = ns.trailLevels
    local c = { x = 10, y = 20, r = 32, na = 5, nb = 3, sure = 93, why = "walked 5 and 3 times", a = {}, b = {} }
    with(ns.db.nav, "levels", { [C] = { v = TL.RECIPE, list = { c }, joined = {} } }, function()
        with(ns.nav, "PlayerPos", function() return { cont = C, wx = 10, wy = 60 } end, function()
            local said = table.concat(TL.Lines(), "\n")
            t:ok(said:find("1 believed apart", 1, true), "how many")
            t:ok(said:find("10,20 (40 yd from you), crossing, 93% sure: walked 5 and 3 times", 1, true), "where, how sure, why")
        end)
        with(TL, "RECIPE", TL.RECIPE + 1, function() t:eq(TL.List(C), nil, "another rule than it was made by: not used") end)
    end)
end)
