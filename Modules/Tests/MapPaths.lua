-- Self-tests for the walked paths on the world map (Modules/Nav/MapPaths.lua, 0.35.553).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

-- "I'm really struggling to see the pathing working ... show the paths on the map.
-- Make it a toggle ... I want to see it all converging."
ns:Register("test", "map paths: walked joins drawn bold where walked often, the most walked first", function(t)
    local P = ns.mapPaths
    local thin, faint = P.Look(1)
    local bold, strong = P.Look(40)
    t:ok(thin < bold and faint < strong, "walked once: thin and faint; walked often: bold and strong")
    t:near(thin, P.THIN, 0.01, "once: the thinnest")
    t:near(bold, P.BOLD, 0.01, "16 times or more: the boldest")
    local g = { x = { 0, 10, 20, 30 }, y = { 0, 0, 0, 0 }, adj = { { 2 }, { 1, 3 }, { 2, 4 }, { 3 } }, w = { 1, 5, 5, 2 } }
    local joins = P.Joins(g)
    t:eq(#joins, 3, "each join once")
    t:ok(joins[1][1] == 2 and joins[1][2] == 3 and joins[1][3] == 5, "the most walked first (a join counts as its less walked end)")
    t:eq(#P.Joins(g, 2), 2, "at most so many")
    t:ok(type(P.Lines()[1]) == "string", "/flow paths lists them")
end)

-- (0.35.810: a tick in the Flow button's right-click menu on the map, MapButton.lua; it was a switch of its own.)
ns:Register("test", "click: the walked paths tick in the Flow button's menu", function(t)
    if InCombatLockdown() then return end
    local P, MB = ns.mapPaths, ns.mapButton
    t:ok(P.Button == nil and _G.FlowMapPathsToggle == nil, "no switch of its own on the map any more")
    local def = ns:Get("mapLayer", "paths")
    t:ok(def ~= nil and def.get == P.On, "a tick in the Flow button's menu, read from the same setting")
    if not (def and MB) then return end
    with(ns.db.nav, "mapPaths", false, function()
        local it = MB.LayerItem("paths", def)
        local ok = pcall(it.func)
        t:ok(ok and P.On(), "ticking it shows the paths")
        ok = pcall(it.func)
        t:ok(ok and not P.On(), "again hides them")
    end)
    local clean = ns:Get("mapLayer", "pathsClean")
    t:ok(clean ~= nil and clean.under == "paths", "made clean (roads): a choice under it")
    local said = {}
    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() ns.commands.paths("") end)
    t:ok(said[1] and said[1]:find("Flow paths", 1, true) ~= nil, "/flow paths says it")
    -- Drawing with the map shut: nothing, and no error.
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then
        local okD, n = pcall(P.Draw)
        t:ok(okD and n == nil, "the map shut: nothing drawn")
    end
end)

-- 0.35.570: "more of a yellow ... faded if it was just like one pass ... like 10 times ... more
-- apparent"; and the old map's paths gone at once on another map.
ns:Register("test", "map paths: faint after one walk, strongest from ten, and gone at once on another map", function(t)
    local P = ns.mapPaths
    local _, once = P.Look(1)
    local _, ten = P.Look(P.SURE)
    local _, five = P.Look(5)
    t:near(once, P.FAINT, 0.01, "walked once: faint")
    t:near(ten, P.STRONG, 0.01, "walked ten times: at its strongest")
    t:ok(five > once and five < ten, "in between: in between")
    t:ok(P.MAX_LINES >= 6000, "enough lines for a whole continent (Kalimdor had 4500 joins)")
    local c = ns.theme.walked
    t:ok(c and c[1] > 0.9 and c[2] > 0.7 and c[3] < 0.4, "yellow")
    t:eq(P.MapChanged(1440, 1413), true, "another map: the old paths go")
    t:eq(P.MapChanged(1440, 1440), false, "the same map: they stay")
    t:eq(P.MapChanged(nil, 1440), false, "nothing drawn yet: nothing to take away")
end)

-- 0.35.571: "I would really love to see our routes start suggesting that we walk those paths ...
-- the walking ants and the arrow kind of pointing along those paths."
ns:Register("test", "paths: sure paths are followed further, and every leg on the map goes along your paths", function(t)
    local N = ns.nav
    t:ok(N.SurePath({ 1, 2, 3, 4 }, { 5, 3, 1, 4 }), "most of its points walked 3 times or more: a sure path")
    t:ok(not N.SurePath({ 1, 2, 3, 4 }, { 1, 1, 2, 5 }), "mostly walked once or twice: not yet")
    t:ok(not N.SurePath({}, {}), "no points: no")
    t:ok(not N.TrailWorthIt(400, 200, false, false), "twice the straight line: not an ordinary trail")
    t:ok(N.TrailWorthIt(400, 200, false, true), "but a sure path: yes (round to a gate you always use)")
    t:ok(not N.TrailWorthIt(600, 200, false, true), "three times as long: not even a sure one")
    -- A leg on the map along a path: a straight walked line from (0, 0) to (300, 0) on a test continent.
    local g = { x = {}, y = {}, adj = {}, w = {} }
    for i = 0, 20 do
        local n = i + 1
        g.x[n], g.y[n], g.w[n] = i * 15, 0, 4
        if n > 1 then
            g.adj[n - 1] = g.adj[n - 1] or {}; table.insert(g.adj[n - 1], n)
            g.adj[n] = g.adj[n] or {}; table.insert(g.adj[n], n - 1)
        end
    end
    with(ns.db.nav, "graphs", { [987654] = g }, function()
        with(ns.db.nav, "arrowPaths", true, function()
            local leg = N.TrailLeg({ cont = 987654, wx = 0, wy = 5 }, { cont = 987654, wx = 300, wy = 5 })
            t:ok(leg and #leg >= 3 and leg[1].wx < 1 and leg[#leg].wx > 299, "a leg follows the walked path from end to end (" .. tostring(leg and #leg) .. " points)")
            t:eq(N.TrailLeg({ cont = 987654, wx = 0, wy = 5 }, { cont = 987654, wx = 50, wy = 5 }), nil, "a short leg: straight")
            t:eq(N.TrailLeg({ cont = 987654, wx = 0, wy = 5 }, { cont = 123, wx = 300, wy = 5 }), nil, "another continent: none")
            local via = N.LegVia({ cont = 987654, wx = 0, wy = 5 }, { cont = 987654, wx = 300, wy = 5 }, false)
            t:ok(via and #via >= 3, "the world map's dotted path for that leg goes along it")
        end)
    end)
end)

-- 0.35.634: "expose and erode ... to create the walkways ... We want the optimal paths between things."
ns:Register("test", "clean paths: tracks side by side become one road, a short wander goes, the way between places is kept", function(t)
    local PC, P = ns.pathClean, ns.mapPaths
    local idx = PC.Simplify({ 0, 50, 100 }, { 0, 0.5, 0 }, 3)
    t:eq(#idx, 2, "a nearly straight line: its ends")
    idx = PC.Simplify({ 0, 50, 100 }, { 0, 40, 0 }, 3)
    t:eq(#idx, 3, "a bend: kept")
    local segs = {}
    for x = 0, 190, 10 do
        segs[#segs + 1] = { x, 0, x + 10, 0, 1 }      -- one track
        segs[#segs + 1] = { x, 8, x + 10, 8, 1 }      -- and one beside it
        segs[#segs + 1] = { x, 160, x + 10, 160, 1 }  -- far off, nowhere near a place
    end
    segs[#segs + 1] = { 100, 8, 100, 18, 1 }          -- a short wander off it (0.35.641: dead ends under 20 yd go)
    local out = PC.Build(segs, { { 0, 4 }, { 200, 4 } })
    local main, far, wander = 0, 0, false
    for _, e in ipairs(out.edges) do
        local y = e.pts[2]
        if y < 100 then
            main = main + e.len
            t:ok(e.keep == true, "a join of the road between the two places is kept")
            for i = 2, #e.pts, 2 do if e.pts[i] > 16 then wander = true end end
        else
            far = far + e.len
            t:ok(not e.keep, "the far one isn't on a way between places")
        end
    end
    t:ok(main > 140 and main < 240, "one road, about 200 yd long (not two): " .. main)
    t:ok(far > 80, "the far track is still a path")
    t:ok(not wander, "the wander off it is gone")
    t:ok(out.stats.pruned >= 0 and out.stats.onRoad == 2, "both places on the road")
    t:eq(select(2, P.CleanLook({ keep = true, w = 1 })), P.KEPT_ALPHA, "kept: bright")
    t:eq(select(2, P.CleanLook({ w = 20 })), P.OTHER_ALPHA, "not kept: faint, however walked")
end)

-- 0.35.641: "a bit too much clean up and too blocky - can we have smooth continuous paths?"
ns:Register("test", "clean paths: joins are smoothed, their ends kept", function(t)
    local PC = ns.pathClean
    local xs, ys = PC.Smooth({ 0, 10, 20 }, { 0, 10, 0 }, 1)
    t:eq(#xs, 4, "a corner cut: two points where it was")
    t:ok(xs[1] == 0 and ys[1] == 0 and xs[#xs] == 20 and ys[#ys] == 0, "the ends stay where they were (joins still meet)")
    t:ok(ys[2] < 10 and ys[3] < 10, "the sharp corner rounded")
    local sx = PC.Smooth({ 0, 5 }, { 0, 0 }, 2)
    t:eq(#sx, 2, "a straight join: as it was")
end)

-- 26.53.312: "when I click made clean, it still just makes them all disappear. So I don't think that's working still."
-- What was drawn was a month old and had nothing of the zone on the screen.
local CONT = 987655
-- A continent of two places walked, far apart: one join after another along y = 0 and along y = 5000, and a cave at y = 9000.
local function walked()
    local g = { x = {}, y = {}, w = {}, adj = {}, indoor = {} }
    for row, y in ipairs({ 0, 5000, 9000 }) do
        for i = 0, 20 do
            local n = #g.x + 1
            g.x[n], g.y[n], g.w[n], g.adj[n] = i * 15, y, row, {}
            if row == 3 then g.indoor[n] = true end
            if i > 0 then table.insert(g.adj[n], n - 1); table.insert(g.adj[n - 1], n) end
        end
    end
    return g
end
local function road(y, x1) return { pts = { 0, y, x1 or 300, y }, w = 2, len = 300 } end
-- A walk of n points that began at `when`.
local function track(when, n) return { t = when, s = ns.walks.Start(0, 0, false) .. ns.walks.Step(6, 0):rep(n - 1) } end
-- Runs fn with that continent's saved things, and nothing of yours.
local function onCont(clean, tracks, fn)
    local P, PC, nav = ns.mapPaths, ns.pathClean, ns.db.nav
    local g = walked()
    with(nav, "graphs", { [CONT] = g }, function() with(nav, "walks", { [CONT] = { tracks = tracks, n = 0 } }, function()
    with(nav, "clean", { [CONT] = clean }, function() with(nav, "mapPaths", true, function() with(nav, "mapPathsClean", true, function()
    with(P, "roadSaid", nil, function() with(PC, "job", nil, function() with(PC, "failed", {}, function()
        fn(g, P.Joins(g))
    end) end) end) end) end) end) end) end)
end
local SIX = { 0, 1 / 10000, 0, 0, 0, 1 / 10000 }   -- (a map 10,000 yards across, its corner at 0, 0)

ns:Register("test", "made clean: an old network, none, one that fits, and a zone it lacks: never an empty map", function(t)
    local P, PC = ns.mapPaths, ns.pathClean
    local V = PC.RECIPE
    local function draw(g, joins, rest) return P.RoadsOf(g, CONT, 1, { k = SIX }, joins, rest) end
    onCont(nil, {}, function(g, joins)
        t:eq(draw(g, joins), nil, "none made: the trails as walked")
        t:eq(PC.Due(CONT), "not made yet", "and it's to be made")
    end)
    onCont({ sig = "r3:28:4", at = 5, e = { road(0) } }, {}, function(g, joins)
        t:eq(draw(g, joins), nil, "made in an older way: as walked")
        t:ok(PC.Due(CONT), "and made again")
    end)
    onCont({ v = V, from = 100, e = {} }, {}, function(g, joins) t:eq(draw(g, joins), nil, "one with no road at all: as walked") end)
    onCont({ v = V, from = 100, e = { road(0), road(5000) } }, { track(50, 40) }, function(g, joins)
        local lines, gaps = draw(g, joins)
        t:eq(PC.Due(CONT), nil, "up to date: not made again")
        t:ok(lines and #lines == 2, "up to date: the roads are drawn: " .. tostring(lines and #lines))
        t:near(lines and lines[1][10] or 0, 0.03, 1e-6, "at their place on the map")
        t:eq(gaps and #gaps, 20, "with the cave as walked: no roads are made indoors")
        t:eq(P.roadSaid.lack, 0, "nothing lacking outdoors")
        local again = draw(g, joins)
        t:ok(again == lines, "kept for the next draw")
    end)
    -- Up to date, but one zone of it has no road: that zone keeps its trails.
    onCont({ v = V, from = 100, e = { road(0) } }, {}, function(g, joins)
        local lines, gaps = draw(g, joins)
        t:ok(lines and #lines == 1, "the road there is")
        local there = 0
        for _, j in ipairs(gaps or {}) do if g.y[j[1]] == 5000 then there = there + 1 end end
        t:eq(there, 20, "and every trail of the zone without")
        t:near(P.roadSaid.lack, 300, 0.01, "300 yards of it")
    end)
    -- Walked on a lot since: it stands in while it lacks little, and not when it lacks a zone.
    local long = { track(50, 40), track(200, PC.REDO) }
    onCont({ v = V, from = 100, e = { road(0), road(5000, 270) } }, long, function(g, joins)
        t:eq(PC.Due(CONT), "you've walked on since", "to be made again")
        local lines, gaps = draw(g, joins)
        t:ok(lines and #gaps >= 20, "the old roads stay until then, with what they lack as walked")
    end)
    onCont({ v = V, from = 100, e = { road(0) } }, long, function(g, joins)
        t:eq(draw(g, joins), nil, "half of the trails lacking: as walked until the new one is made")
        t:eq(P.roadSaid.fits, false, "and the diagnostics say so")
    end)
    onCont({ v = V, from = 100, e = { road(0) } }, { track(200, PC.REDO - 100) }, function() t:eq(PC.Due(CONT), nil, "walked a little: not made again") end)
end)

ns:Register("test", "click: 'Made clean (roads)' starts at once, says how far it is, and the map shows it when it's done", function(t)
    local P, PC, MB, TU = ns.mapPaths, ns.pathClean, ns.mapButton, ns.turns
    local def = ns:Get("mapLayer", "pathsClean")
    local fn, done, began, drawn, told = nil, nil, 0, 0, 0
    local function row() local it = MB.LayerItem("pathsClean", def) return it, it.text end
    local function run()
        onCont(nil, { track(50, 40) }, function()
            ns.db.nav.mapPathsClean = nil
            PC.Check(CONT)
            began, PC.job = 0, nil
            local it, words = row()
            t:eq(words, def.label, "off: its name alone")
            t:runs("a click", it.func)
            t:ok(P.CleanOn() and began == 1 and PC.job and PC.job.cont == CONT, "made at once, where you are")
            t:ok(drawn == 1, "the map is drawn again")
            it.refresh(it)
            t:eq(it.text, def.label .. ": working, 0%", "the row says it's working")
            PC.job.share = 0.404
            for _, r in ipairs(ns.onMap.Items()) do if r.layer == "pathsClean" then t:eq(r.text, def.label .. ": working, 40%", "the Flow menu's too") end end
            t:ok(not PC.Check(CONT) and began == 1, "one at a time")
            local parts = {}
            local got = fn(function() end, nil, nil, function(p) parts[#parts + 1] = p end)
            t:eq(table.concat(parts, ", "), "your walks, places, thicken, fill, thin, graph, between places", "/flow perf gets each part by name")
            t:ok(told > 0, "the menu on the screen is told as it goes")
            t:ok(PC.job.share >= PC.PARTS.graph and got and #got.edges >= 2, "two roads")
            local gen = PC.gen or 0
            done(true, got)
            t:ok(PC.job == nil and PC.gen == gen + 1, "done: the map draws it with its next look")
            it.refresh(it)
            t:eq(it.text, def.label, "its name alone again")
            t:ok(PC.Of(CONT).v == PC.RECIPE and PC.Of(CONT).trails == 1 and not PC.Due(CONT), "saved, with how many trails it's from")
            t:ok(table.concat(PC.Lines(), " "):find("of 1 trails; walked since and not in it: 0 trail(s)", 1, true), "the diagnostics say so")
            t:runs("off again", it.func)
            t:ok(not P.CleanOn() and began == 1, "off: nothing made")
            -- One that fails: as walked, and tried again only when you ask.
            ns.db.nav.clean[CONT] = nil
            it.func()
            t:eq(began, 2, "ticked again")
            done(false, "broken on purpose")
            t:ok(not PC.Check(CONT) and began == 2, "failed: not again at each look")
            it.refresh(it)
            t:ok(it.text:find("as walked", 1, true), "the row says so")
            P.SetClean(true)
            t:eq(began, 3, "asked again: tried again")
        end)
    end
    for _, s in ipairs({ { ns.perf, "Spread", function(_, f, d) began, fn, done = began + 1, f, d return {} end }, { P, "Again", function() drawn = drawn + 1 end },
        { P, "MapNow", function() return nil end }, { ns.nav, "PlayerPos", function() return { cont = CONT, wx = 0, wy = 0 } end }, { ns.nav, "Goals", function() return {} end },
        { ns.nav, "profGoals", {} }, { ns.db, "places", {} }, { ns.db, "flights", {} }, { TU, "Once", function(_, f) told = told + 1; f() end }, { MB, "AllOn", function() return true end } }) do
        local inner = run
        run = function() with(s[1], s[2], s[3], inner) end
    end
    run()
end)

-- 26.53.316: "one run took 1000 ms or more ... its slowest part, the last time: lines, 6 ms of 1612".
ns:Register("test", "made clean: drawn over frames with its parts named, and one that fails isn't all done again in one (26.53.316)", function(t)
    local P, PC, PJ = ns.mapPaths, ns.pathClean, ns.planJob
    local job, done, drawn, whole = nil, nil, 0, 0
    local function run()
        local e = { road(0), road(5000) }
        onCont({ v = PC.RECIPE, from = 100, e = e }, {}, function()
            P.DrawSoon()
            t:ok(job ~= nil and drawn == 0, "nothing of it in the map's own frame")
            local parts, rests = {}, 0
            local got = job(function() rests = rests + 1 end, nil, nil, function(p) parts[#parts + 1] = p end)
            t:eq(table.concat(parts, ", "), "placing points, joins, where the roads are, trails with no road, the roads' lines", "each part by name")
            t:ok(rests >= 4, "with rests: " .. rests)
            done(true, got)
            t:ok(drawn == 1 and got.clean, "then the roads are drawn")
            P.last = "drawn"
            P.DrawSoon()
            done(false, "broken on purpose")
            t:ok(drawn == 1 and whole == 0, "failed: not tried whole in that frame")
            t:eq(P.last, nil, "but made ready anew")
            P.last = "drawn"
            P.DrawSoon()
            got = job(function() end)
            t:ok(got and not got.clean and #got.joins > 0, "as walked this time")
            done(false, "broken too")
            t:ok(drawn == 1 and P.last == "drawn", "and that failing isn't tried over and over")
        end)
    end
    for _, s in ipairs({ { ns.perf, "Spread", function(_, f, d) job, done = f, d return { Stop = function() end } end }, { PJ, "stand", true }, { P, "last", nil }, { P, "roadsBroke", nil },
        { P, "MapNow", function() return 1 end }, { P, "ContOf", function() return CONT end }, { PC, "Check", function() return false end },
        { P, "Draw", function(got) drawn = drawn + 1; if not got then whole = whole + 1 end end } }) do
        local inner = run
        run = function() with(s[1], s[2], s[3], inner) end
    end
    run()
    -- A map whose places are asked of the game one by one: a rest at each.
    local pts, rests, asks = {}, 0, 0
    for i = 0, 99 do pts[#pts + 1] = i * 10; pts[#pts + 1] = (i % 2) * 40 end
    P.Roads({ { pts = pts, w = 1, len = 990 } }, nil, function(x, y) asks = asks + 1 return x / 1000, y / 1000 end, function() rests = rests + 1 end)
    t:ok(asks >= 100 and rests >= asks, string.format("%d asked, %d rests", asks, rests))
end)

ns:Register("test", "made clean: with rests it's the same network; a road's bends are as fine as the map shows them", function(t)
    local P, PC = ns.mapPaths, ns.pathClean
    local segs, rests, shares = {}, 0, {}
    for x = 0, 190, 10 do segs[#segs + 1] = { x, 30 * math.sin(x / 40), x + 10, 30 * math.sin((x + 10) / 40), 1 } end
    segs[#segs + 1] = { 100, 0, 100, 120, 3 }
    local function said(out) local n, yd = #out.edges, 0 for _, e in ipairs(out.edges) do yd = yd + e.len end return n .. " " .. yd .. " " .. out.stats.middle end
    with(PC, "LOOK", 50, function()
        local one = PC.Build(segs, {})
        local other = PC.Build(segs, {}, { rest = function() rests = rests + 1 end, share = function(k) shares[#shares + 1] = k end })
        t:eq(said(other), said(one), "the same")
        t:ok(rests > 100, "with a rest now and then: " .. rests)
        for i = 2, #shares do t:ok(shares[i] >= shares[i - 1] and shares[i] <= 1, "never backwards: " .. shares[i]) end
        local near = P.Roads(one.edges, { 0, 1 / 1000, 0, 0.5, 0, 1 / 1000 })
        local far = P.Roads(one.edges, { 0, 1 / 40000, 0, 0.5, 0, 1 / 40000 })
        t:ok(#far >= 1 and #far < #near, string.format("a continent's map: fewer lines (%d, and %d up close)", #far, #near))
        t:eq(#P.Roads(one.edges, { 5, 1 / 1000, 0, 0.5, 0, 1 / 1000 }), 0, "off the map shown: none")
    end)
    -- Drawn by the walked paths' own hand, after the joins that have no road.
    local lines = P.Roads({ { pts = { 0, 0, 100, 0 }, w = 1, len = 100 }, { pts = { 0, 10, 100, 10 }, w = 9, keep = true, len = 100 } }, { 0, 1 / 1000, 0, 0.5, 0, 1 / 1000 })
    t:ok(lines[1][6] == P.OTHER_ALPHA and lines[2][6] >= P.KEPT_ALPHA, "a way between places on top")
    local pool = {}
    local function make() return { SetThickness = function(l, v) l.thick = v end, SetColorTexture = function(l, _, _, _, a) l.a = a end, SetDrawLayer = function() end,
        SetStartPoint = function() end, SetEndPoint = function() end, Show = function(l) l.up = true end } end
    local ok, n = P.DrawSlice({ joins = { { 1, 2, 1 } }, i = 1, n = 0, pr = { x = { 0.1, 0.2 }, y = { 0.1, 0.1 } }, c = {}, w = 100, h = 100, scale = 1, col = { 1, 1, 1 },
        paint = { lines = lines }, look = P.RoadLook }, pool, make, 100, function() return 0 end)
    t:ok(ok and n == 3 and pool[3].up, "the trail and both roads")
    t:ok(pool[1].a == P.FAINT and pool[2].a == P.OTHER_ALPHA and pool[2].thick == P.OTHER_THICK, "each in its own look")
end)

-- 0.35.649: "go back to the original pathing data and how you were drawing it" and "paths going all over the place,
-- marching ants ... I need it going from me to my next stop"
ns:Register("test", "walked paths drawn as before; a dotted way that wanders off isn't drawn", function(t)
    local P, N = ns.mapPaths, ns.nav
    local was = ns.db.nav.mapPathsClean
    ns.db.nav.mapPathsClean = nil
    t:eq(P.CleanOn(), false, "the roads are off as it comes: your trails as walked, join by join")
    ns.db.nav.mapPathsClean = was
    local a, b = { wx = 0, wy = 0 }, { wx = 500, wy = 0 }
    t:ok(N.LegSane(a, b, { { wx = 100, wy = 20 }, { wx = 300, wy = -20 }, { wx = 480, wy = 5 } }), "a trail that bends a little and ends at the step: drawn")
    t:ok(not N.LegSane(a, b, { { wx = 0, wy = 2000 }, { wx = 3000, wy = 2000 }, { wx = 490, wy = 0 } }), "one that runs thousands of yards round: straight instead")
    t:ok(not N.LegSane(a, b, { { wx = 100, wy = 0 }, { wx = 200, wy = 0 } }), "one that stops far short of the step: straight instead")
    t:ok(N.LegSane(a, b, nil), "no trail: nothing to judge")
    t:ok((ns.mapOverlay.PROF_PAD or 0) >= 4 and (ns.routeTracker.NEARBY_PAD or 0) >= 4, "room above the professions' line in the Flow Router and the Flow Tracker")
end)

-- 0.35.704: "as soon as I land, it's telling me to take off and go to the Kolkar of Desolace quest ... we
-- can't change it on them ... Can you monitor this ... so you can debug what's going on in the future?"
ns:Register("test", "route: the step you've arrived at stays first; every change of first step is kept", function(t)
    local RW = ns.routeWatch
    t:ok(RW ~= nil, "the module loaded")
    if not RW then return end
    local present = { train = true, kolkar = true }
    local cur = { key = "train", cont = 1, wx = 0, wy = 0 }
    t:eq(RW.Hold(cur, nil, present, { cont = 1, wx = 300, wy = 0 }), "train", "300 yd from the trainer you flew in to: it stays first")
    t:eq(RW.Hold(cur, nil, present, { cont = 1, wx = 600, wy = 0 }), nil, "600 yd off and not held yet: the route may change")
    t:eq(RW.Hold(cur, "train", present, { cont = 1, wx = 600, wy = 0 }), "train", "already held: still held at 600 yd")
    t:eq(RW.Hold(cur, "train", present, { cont = 1, wx = 1000, wy = 0 }), nil, "walked well away: let go")
    t:eq(RW.Hold(cur, "train", { kolkar = true }, { cont = 1, wx = 10, wy = 0 }), nil, "done (off the route): let go")
    t:eq(RW.Hold(cur, nil, present, { cont = 0, wx = 0, wy = 0 }), nil, "another continent: nothing held")
    -- Flips: back to the step before, soon after.
    local h = { { t = 100, from = "train", to = "kolkar" } }
    t:ok(RW.IsFlip(h, { t = 150, from = "kolkar", to = "train" }), "train -> kolkar -> train within a minute: a flip")
    t:ok(not RW.IsFlip(h, { t = 1000, from = "kolkar", to = "train" }), "a quarter of an hour later: not a flip")
    t:ok(not RW.IsFlip(h, { t = 150, from = "kolkar", to = "hearth" }), "on to a third step: not a flip")
    local line = RW.Line({ t = 0, from = "a", fromText = "Accept: The Kolkar of Desolace", to = "b", toText = "Train 10 spell(s)",
        level = 30, steps = 18, zone = "Thunder Bluff", yards = 381, why = "arrived" }, function() return "12:00:00" end)
    t:ok(line:find("Train 10 spell(s)  <-  Accept: The Kolkar", 1, true) ~= nil, "the line: the new first step, then the one before")
    t:ok(line:find("level 30", 1, true) and line:find("18 step(s)", 1, true) and line:find("held: arrived", 1, true), "with the level, the route's length and what held it: " .. line)
    -- The record itself, put back as it was.
    local was, flips, forced, ld = RW.history, RW.flips, RW.forced, RW.lastDiff
    RW.history, RW.flips, RW.forced = {}, 0, nil   -- (0.35.825: not the step the route holds for you now)
    RW.Changed({ key = "x", text = "X" }, { key = "y", text = "Y", yards = 10 }, 5, nil, 100)
    RW.Changed({ key = "y", text = "Y" }, { key = "x", text = "X", yards = 10 }, 5, nil, 120)
    t:eq(#RW.history, 2, "both changes kept")
    t:ok(RW.history[2].flip == true and RW.flips == 1, "the second is a flip")
    t:ok(RW.Lines()[1]:find("changed 2 time(s)", 1, true) ~= nil, "the diagnostics say how many")
    RW.history, RW.flips, RW.forced, RW.lastDiff = was, flips, forced, ld
    -- The minimap's herb rings: moved every frame, hidden past the edge.
    local P = ns.minimapPin
    local x, y = P.NodeFollow(10, 20, 70)
    t:ok(x == 10 and y == 20, "a ring inside the minimap: where its spot is")
    t:eq(P.NodeFollow(80, 0, 70), nil, "past the edge: not drawn")
    t:eq(type(P.OnFlight()), "boolean", "on a flight path: asked of the game")
end)

-- 0.35.705: "The arrows kept popping between two next steps ... it should stay that way for a while. Kind
-- of like a buffer or a debounce." Also: three self-tests read your own Custom route's ticks.
ns:Register("test", "route: a step that just became first stays first a minute", function(t)
    local RW = ns.routeWatch
    local present = { a = true, b = true }
    t:eq(RW.Settle("a", 1000, present, 1030), "a", "first for 30 s: it stays first")
    t:eq(RW.Settle("a", 1000, present, 1000 + RW.SETTLE + 1), nil, "after a minute: the route may change")
    t:eq(RW.Settle("a", 1000, { b = true }, 1010), nil, "done (off the route): the next one at once")
    t:eq(RW.Settle(nil, 1000, present, 1010), nil, "nothing first yet: nothing kept")
    t:ok(RW.SETTLE >= 30 and RW.SETTLE <= 120, "a while, not for good")
    -- RW.Changed marks when it became first; the record is put back as it was.
    local was, flips, sk, s, forced, ld = RW.history, RW.flips, RW.sinceKey, RW.since, RW.forced, RW.lastDiff
    RW.history, RW.flips, RW.forced = {}, 0, nil   -- (0.35.825: not the step the route holds for you now)
    RW.Changed({ key = "a" }, { key = "b", text = "B" }, 3, nil, 5000)
    t:ok(RW.sinceKey == "b" and RW.since == 5000, "the new first step and when")
    RW.history, RW.flips, RW.sinceKey, RW.since, RW.forced, RW.lastDiff = was, flips, sk, s, forced, ld
    -- The tests that read the usual ticks don't read a Custom route's.
    t:ok(ns.focus and ns.focus.KindsOn ~= nil, "the custom route's ticks can be paused for a test")
end)

-- 0.35.706: the record said the route went 18 steps, 17, 18, 17 with the first step flipping, but not which
-- step came and went, nor what Flow had asked to put first.
ns:Register("test", "route: a change of first step says what came and went and what was asked first", function(t)
    local RW = ns.routeWatch
    local added, removed = RW.Diff({ a = "A", b = "B" }, { a = "A", c = "C" })
    t:ok(#added == 1 and added[1] == "C" and #removed == 1 and removed[1] == "B", "C came in, B went")
    added, removed = RW.Diff(nil, { a = "A" })
    t:ok(#added == 0 and #removed == 0, "the first plan: nothing to compare with")
    local more = RW.MoreLine({ added = { "Turn in: X" }, removed = {}, forced = "hearth:tb", forcedBy = "arrived", ignored = true })
    t:ok(more:find("came in: Turn in: X", 1, true) and more:find("ASKED FOR ANOTHER FIRST: hearth:tb (arrived)", 1, true), "said on its second line: " .. tostring(more))
    t:eq(RW.MoreLine({}), nil, "nothing to say: no second line")
    -- Changed takes them in, and flags a plan that didn't start with the step asked for (put back after).
    local was, flips, sk, s, pk, f, ld = RW.history, RW.flips, RW.sinceKey, RW.since, RW.planKeys, RW.forced, RW.lastDiff
    RW.history, RW.flips, RW.planKeys = {}, 0, { a = "A" }
    RW.NotePlan({ { goal = { key = "a", text = "A" } }, { goal = { key = "k", text = "Kolkar" } } })
    RW.Forced("a", "arrived")
    local note = ns.problems and ns.problems.Note   -- (a test's flag is no problem of yours)
    if note then ns.problems.Note = function() end end
    local wasIgn = ns.db.nav.firstIgnored
    ns.db.nav.firstIgnored = nil
    RW.recordInTests = true   -- (0.35.825: this test reads the record itself)
    local e = RW.Changed({ key = "a", text = "A" }, { key = "k", text = "Kolkar" }, 2, nil, 9000)
    RW.recordInTests = nil
    if note then ns.problems.Note = note end
    t:ok(e.added and e.added[1] == "Kolkar", "the step that came in is on the change")
    t:ok(e.forced == "a" and e.ignored == true, "asked for A first, started with Kolkar: flagged")
    -- (0.35.803) Kept across sessions, named, so the next diagnostics can read the case.
    local ign = ns.db.nav.firstIgnored
    t:ok(ign and #ign == 1 and ign[1].forced == "A" and ign[1].to == "Kolkar" and ign[1].by == "arrived", "the case is kept for the next session")
    t:ok(table.concat(RW.Lines(), "\n"):find("asked first (arrived): A; started with Kolkar", 1, true) ~= nil, "and the route changes say it")
    ns.db.nav.firstIgnored = wasIgn
    t:eq(RW.AfterTests(100, 95), true, "five seconds after the self-tests: theirs, maybe")
    t:eq(RW.AfterTests(100, 50), false, "a minute after: the player's")
    local list = {}
    for i = 1, RW.IGNORED_KEEP + 2 do RW.KeepIgnored(list, { t = i }) end
    t:ok(#list == RW.IGNORED_KEEP and list[1].t == 3, "only the last few kept")
    t:ok(RW.IgnoredLine({ by = "arrived", forced = "X", to = "Y", at = false, tests = true }):find("wasn't on the plan, right after the self-tests", 1, true) ~= nil,
        "the line says where it went and that the tests had just run")
    RW.history, RW.flips, RW.sinceKey, RW.since, RW.planKeys, RW.forced, RW.lastDiff = was, flips, sk, s, pk, f, ld
end)

-- 0.35.825: "the route was asked to start with one step (arrived) and started with another" grew by three
-- at every test run: tests called RW.Changed with steps of their own while the player's arrived step was
-- held, and the made-up cases (dated 1970 by the tests' clocks) were kept as the player's.
ns:Register("test", "route: a first-step change made by a self-test isn't recorded as yours", function(t)
    local RW = ns.routeWatch
    t:ok(RW.Mine and RW.DropTestIgnored, "RouteWatch.lua has RW.Mine and RW.DropTestIgnored")
    if not (RW.Mine and RW.DropTestIgnored) then return end
    t:eq(RW.Mine(false, nil), true, "no test running: the change is yours")
    t:eq(RW.Mine(true, nil), false, "a test running: it's the test's")
    t:eq(RW.Mine(true, true), true, "unless the test reads the record itself")
    t:eq(RW.Mine(), false, "and Flow knows the tests are running now")
    -- With the step the route holds for you still asked first, a test's change notes nothing.
    local was, flips, sk, s, pk, f, ld = RW.history, RW.flips, RW.sinceKey, RW.since, RW.planKeys, RW.forced, RW.lastDiff
    local wasIgn = ns.db.nav.firstIgnored
    local noted = 0
    local note = ns.problems and ns.problems.Note
    if note then ns.problems.Note = function() noted = noted + 1 end end
    RW.history, RW.flips, ns.db.nav.firstIgnored = {}, 0, nil
    RW.forced = { key = "yours", by = "arrived" }
    local ok = pcall(RW.Changed, { key = "a" }, { key = "b", text = "B" }, 3, nil, 5000)
    if note then ns.problems.Note = note end
    t:ok(ok, "the change is taken in")
    t:eq(noted, 0, "no problem noted")
    t:eq(ns.db.nav.firstIgnored, nil, "no case kept")
    ns.db.nav.firstIgnored = wasIgn
    RW.history, RW.flips, RW.sinceKey, RW.since, RW.planKeys, RW.forced, RW.lastDiff = was, flips, sk, s, pk, f, ld
    -- The cases the tests already left are dropped at load; the player's stay.
    local list = { { t = 100 }, { t = 1765000000, by = "arrived" }, { t = 5000 }, "junk" }
    t:eq(RW.DropTestIgnored(list), 3, "1970 and junk dropped")
    t:ok(#list == 1 and list[1].t == 1765000000, "a real one kept")
    t:eq(RW.DropTestIgnored(nil), 0, "nothing saved yet: nothing to do")
end)

-- 0.35.707: "it told me to take out the logging rope and the Warsong oil because I needed them for
-- turn-ins. And now it just told me ... go to the bank and put them back in."
ns:Register("test", "banker: what a quest's step had you take out stays out while the quest is in your log", function(t)
    local B = ns.banker
    t:ok(B and B.NoteTaken and B.KeptOut, "the banker remembers what it had you take out")
    if not (B and B.NoteTaken) then return end
    local rope, oil = 987650001, 987650002
    local taken = B.NoteTaken({}, { { key = "6571:bank", fetch = { [rope] = 1, [oil] = 1 } }, { key = "6571:done" }, { key = "bank:Mining", fetch = { [5] = 1 } } })
    t:ok(taken[rope] == 6571 and taken[oil] == 6571, "the rope and the oil, for Warsong Supplies")
    t:eq(taken[5], nil, "a profession's bank step isn't a quest's")
    local kept = B.KeptOut(taken, function() return true end)
    t:ok(kept[rope] and kept[oil], "the quest is in your log: they stay out")
    local row = { id = rope, action = "keep", kind = "Trade Goods", rule = "professionMaterial" }
    t:ok(B.Banks(row, {}) == true, "without that, trade goods go to the bank (what happened)")
    t:ok(B.Banks(row, kept) == false, "with it, the Banker leaves them with you")
    kept = B.KeptOut(taken, function() return nil end)
    t:ok(kept[rope] ~= nil, "the log can't be read: kept, not forgotten")
    kept = B.KeptOut(taken, function() return false end)
    t:ok(next(kept) == nil and next(taken) == nil, "handed in or dropped: forgotten, and back to the usual rules")
end)

-- 0.35.708: "Is there anything we can do about these gray quests at the bottom?" and "THE ARROW IS thrashing
-- again": its second line went "(it's inside: entrance first)" / "(to the flight master: fly ...)".
ns:Register("test", "router: held steps fold by kind; the arrow keeps a flight it chose a moment", function(t)
    local M, N, RW = ns.mapOverlay, ns.nav, ns.routeWatch
    local dun1 = { key = "1:1", text = "Rig Wars", blockedBy = "Inside Gnomeregan: a dungeon, so it isn't on your route." }
    local dun2 = { key = "2:1", text = "Book of Ur", blockedBy = "Inside Shadowfang Keep: a dungeon, so it isn't on your route." }
    local lvl = { key = "3:1", text = "Thieves", blockedBy = "level 36 quest: back on the route at level 34 (or in a group)" }
    local eli = { key = "4:1", text = "Gizmo", blockedBy = "elite, hard to solo: back on the route at level 33 (or in a group)" }
    local tin = { key = "4:done", text = "Turn in: Gizmo", blockedBy = "Its quest isn't finished yet, and what's left is waiting: elite" }
    local item = { key = "pickup:6581", text = "Bring Deadly Blunderbuss", blockedBy = "needs Deadly Blunderbuss first (you carry none)." }
    t:eq(M.FoldOf(dun1), "dungeon", "inside a dungeon: the dungeons' fold")
    t:eq(M.FoldOf(lvl), "level", "above your level: the level fold")
    t:eq(M.FoldOf(eli), "level", "an elite: the same")
    t:eq(M.FoldOf(tin), "turnin", "a turn-in waiting for its quest: the turn-ins' fold")
    t:eq(M.FoldOf(item), nil, "an item to get: a row of its own")
    -- (0.35.814) The rest of a quest held with its level objective: in the level fold, not rows of their own.
    local rest = { key = "1147:1", text = "The Swarm Grows", heldAt = 33,
        blockedBy = "the quest waits for Silithid Invader (level 35 quest), so this waits too: back on the route at level 33 (or in a group)" }
    t:eq(M.FoldOf(rest), "level", "the rest of a quest held with it: the level fold")
    t:eq(M.FoldOf({ key = "1147:done", heldAt = 33, blockedBy = "Its quest isn't finished yet, and what's left is waiting: level 35" }),
        "turnin", "its turn-in still in the turn-ins' fold")
    local list = M.FoldBlocked({ dun1, item, lvl, dun2, eli, tin }, {})
    t:eq(#list, 4, "six held steps: one row and three folds")
    t:ok(list[1].blocked == item, "the one you can act on first")
    t:ok(list[2].fold == "dungeon" and #list[2].steps == 2, "then the dungeons")
    local text, right = M.FoldWords("dungeon", list[2].steps, false)
    t:ok(text:find("2 steps in 2 dungeons", 1, true) and right:find("Flow menu, Dungeons", 1, true), "the dungeons' line: " .. text)
    local _, rightL = M.FoldWords("level", { lvl, eli }, false)
    t:ok(rightL:find("at level 33-34", 1, true) ~= nil, "the level fold says when they come back: " .. rightL)
    list = M.FoldBlocked({ dun1, dun2, item }, { dungeon = true })
    t:ok(#list == 4 and list[3].folded and list[4].folded, "opened: its steps under its line")
    -- A click on a fold's line opens it (the rows as they're built in the Flow Router).
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[1]
    if row and row:GetScript("OnClick") then
        local was = M.openFolds.dungeon
        local keep = { row.fold, row.foldSteps }
        row.fold, row.foldSteps = "dungeon", { dun1 }
        local ok = pcall(row:GetScript("OnClick"), row, "LeftButton")
        t:ok(ok and M.openFolds.dungeon == (not was or nil), "click: the fold opens (or closes)")
        M.openFolds.dungeon = was
        row.fold, row.foldSteps = keep[1], keep[2]
        if M._updateList then pcall(M._updateList) end
    end
    -- The flight held a moment.
    local way = { kind = "fly", from = "Thunder Bluff", to = "Crossroads" }
    t:eq(N.HoldAir(nil, "k", way, 100), way, "a flight now: that one")
    t:eq(N.HoldAir({ key = "k", way = way, at = 100 }, "k", nil, 105), way, "no flight 5 s later: the one before is kept")
    t:eq(N.HoldAir({ key = "k", way = way, at = 100 }, "k", nil, 100 + N.AIR_HOLD + 1), nil, "after the hold: weighed again")
    t:eq(N.HoldAir({ key = "k", way = way, at = 100 }, "other", nil, 105), nil, "another place: not that flight")
    -- The arrow's way: a change back soon is a flip.
    t:eq(RW.HowChange(nil, "s", "gate", 0), "new", "first look: new")
    t:eq(RW.HowChange({ key = "s", how = "gate" }, "s", "gate", 1), "same", "the same way: nothing")
    t:eq(RW.HowChange({ key = "s", how = "entrance", prev = "gate", at = 10 }, "s", "gate", 12), "flip", "back to the way before within seconds: a flip")
    t:eq(RW.HowChange({ key = "s", how = "path", prev = "direct", at = 10 }, "s", "direct", 60), "change", "much later: just a change")
end)

-- 0.35.709: "it doesn't tell me where to fly!?" (at Tal, Thunder Bluff's wind rider master: "2188 yd ~3m 29s by air").
ns:Register("test", "arrow: a step quicker by air names the flight, and at the flight master says to talk to them", function(t)
    local N = ns.nav
    local air = { sec = 209, from = "Thunder Bluff, Mulgore", to = "Crossroads, The Barrens" }
    local at = N.AirWords(air, true)
    t:ok(at:find("by air: talk to the flight master, fly to Crossroads, The Barrens", 1, true) ~= nil, "at the flight master: " .. at)
    local away = N.AirWords(air, false)
    t:ok(away:find("(fly Thunder Bluff, Mulgore to Crossroads, The Barrens)", 1, true) ~= nil, "on the way: from where to where: " .. away)
    t:ok(N.AirWords({ sec = 60 }, true):find("by air", 1, true) ~= nil, "no destination known: as before")
    t:ok(N.AT_MASTER >= 20 and N.AT_MASTER <= 60, "at the flight master: within talking distance")
end)

-- 0.35.717: "a background that looks just like the level number ... behind our threat numbers ... change colour to
-- represent if, like, you're a tank, you're going to lose aggro, or if you're DPS, you're going to pull aggro."
ns:Register("test", "threat on nameplates: a badge behind the number, coloured by where you stand", function(t)
    local P = ns.plateThreat
    -- Tanking.
    t:eq(P.BadgeKey(P.Look(P.State(3, true), 100, true)), "none", "tank, it's on you: no colour")
    t:eq(P.BadgeKey(P.Look(P.State(2, true), 100, true)), "red", "tank, someone has passed you: red")
    t:eq(P.BadgeKey(P.Look(P.State(3, true), 100, true, 80)), "yellow", "tank, the one behind at 80%: yellow")
    t:eq(P.BadgeKey(P.Look(P.State(3, true), 100, true, 95)), "red", "tank, the one behind at 95%: red")
    t:eq(P.BadgeKey(P.Look(P.State(1, true), 80, true)), "red", "tank, it's off you: red")
    t:eq(P.BadgeKey(P.Look(P.State(0, true), 40, true)), "red", "tank, on someone else: red")
    -- Anyone else, by the share.
    t:eq(P.BadgeKey(P.Look(P.State(0, false), 30, false)), "none", "dps well under: no colour")
    t:eq(P.BadgeKey(P.Look(P.State(0, false), 60, false)), "none", "dps at 60%: no colour yet")
    t:eq(P.BadgeKey(P.Look(P.State(1, false), 60, false)), "yellow", "dps above the tank: yellow")
    t:eq(P.BadgeKey(P.Look(P.State(1, false), 95, false)), "red", "dps at 95%: about to pull, red")
    local key, flash = P.Look(P.State(3, false), 100, false)
    t:ok(P.BadgeKey(key) == "red" and flash, "dps, it's on you: red, flashing")
    t:eq(P.BadgeKey(P.Look(P.State(nil, false), nil, false)), "none", "hidden by the game: no colour")
    -- The level number's own picture, found on a stand-in plate (Flow's own tables, nothing of the game's).
    local function region(kind, extra) local r = extra or {}; r.GetObjectType = function() return kind end; return r end
    local tex = region("Texture", { GetTexture = function() return "Interface\\Tooltips\\Nameplate-Border" end,
        GetTexCoord = function() return 0, 0, 0, 1, 1, 0, 1, 1 end })
    local lvl = region("FontString", { GetText = function() return "24" end })
    local levelFrame = { GetName = function() return "LevelFrame" end, regions = { lvl, tex }, children = {} }
    local root = { regions = {}, children = { levelFrame } }
    local regionsOf = function(f) return unpack(f.regions) end
    local childrenOf = function(f) return unpack(f.children) end
    local look = P.FindLevelLook(root, "24", regionsOf, childrenOf)
    t:ok(look and look.texture == "Interface\\Tooltips\\Nameplate-Border" and look.from == "LevelFrame", "the picture behind the level number is found")
    t:eq(P.FindLevelLook(root, "30", regionsOf, childrenOf), nil, "another level's number: not this one")
    -- Painted: the badge takes the colour, the number stays white and the badge fits it.
    local f = CreateFrame("Frame", nil, UIParent)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.text:SetText("95%")
    P.PaintBadge(f, "yellow")
    local r, g = f.bg:GetVertexColor()
    t:ok(math.abs(r - P.BADGE.yellow[1]) < 0.02 and math.abs(g - P.BADGE.yellow[2]) < 0.02, "a yellow badge")
    local tr, tg, tb = f.text:GetTextColor()
    t:ok(tr > 0.95 and tg > 0.95 and tb > 0.95, "white words on it")
    t:ok(f:GetWidth() >= 14, "as wide as its words")
    f:Hide()
    -- (0.35.729: any line: a "last error" line comes before it when there was one.)
    -- (26.52.92: said while the badge is what you see. The bar is the default since 26.52.88: this asks for the badge itself.)
    local cfg = ns.db.plateThreat
    local was, lines = cfg.badge, nil
    cfg.badge = true
    local okL, err = pcall(function() lines = P.Lines() end)
    cfg.badge = was
    t:ok(okL, "the diagnostics' lines: " .. tostring(err))
    t:ok(okL and table.concat(lines, "\n"):find("the badge:", 1, true) ~= nil, "the diagnostics say what the badge copies")
    -- (0.35.729) A width the game hides: no arithmetic on it, room for three digits.
    t:ok(type(P.HIDDEN_WIDTH) == "number" and P.HIDDEN_WIDTH >= 14, "a hidden number gets a set width")
end)

-- 0.35.718: "How do I open the dungeon maps? Can we just add a tab ... styled like all the other ones on top of the map?"
-- (0.35.810) Now two entries in the Flow button's right-click menu on the map (MapButton.lua), no button of its own.
ns:Register("test", "click: the Flow button's menu opens Flow Dungeon Map, or lists the dungeons", function(t)
    local DM, MB = ns.dungeonMap, ns.mapButton
    if not (DM and MB) then t:ok(false, "DungeonMap.lua or MapButton.lua not loaded") return end
    t:ok(DM.MapButton == nil and _G.FlowMapDungeonsButton == nil, "no button of its own on the map any more")
    local map, list = ns:Get("mapView", "dungeonMap"), ns:Get("mapView", "dungeonList")
    t:ok(map ~= nil and list ~= nil, "both are in the menu")
    if not (map and list) then return end
    local shown, picked = 0, 0
    with(DM, "Show", function() shown = shown + 1 end, function()
        with(DM, "OpenPicker", function() picked = picked + 1 end, function()
            local a = MB.ViewItem("dungeonMap", map)
            t:eq(a.text, "Open Flow Dungeon Map", "named as the view is")
            t:ok(pcall(a.func) and shown == 1 and picked == 0, "it opens Flow Dungeon Map")
            local b = MB.ViewItem("dungeonList", list)
            t:ok(pcall(b.func) and picked == 1 and shown == 1, "the other: the list of dungeons")
        end)
    end)
end)

-- 0.35.719: "the route was asked to start with one step (arrived) and started with another" x6; mailbox
-- errors counted from fights; the air test got a flight held from a flight master no longer known.
ns:Register("test", "route: a step that waits for another isn't forced first; the mailbox's errors are its own", function(t)
    local P, L = ns.planner, ns.ledger
    local a = { key = "a", goal = { key = "a" } }
    local b = { key = "b", goal = { key = "b", deps = { "a" } } }
    t:ok(P.FirstReady("a", { a, b }), "nothing in its way: it may go first")
    t:ok(not P.FirstReady("b", { a, b }), "it waits for a step still on the route: not first")
    t:ok(P.FirstReady("b", { b }), "what it waited for is done: first")
    t:ok(not P.FirstReady("c", { a, b }), "not on the route at all: not forced")
    -- The whole plan: asked to put the waiting one first, it plans as without the ask (a first, then b).
    local goals = { { key = "a", points = { { cont = 0, wx = 100, wy = 0 } } },
                    { key = "b", deps = { "a" }, points = { { cont = 0, wx = 50, wy = 0 } } } }
    local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, goals, { first = "b" })
    t:ok(plan and plan[1] and plan[1].goal.key == "a", "planned with what it waits for first")
    t:ok(P.firstRefused and P.firstRefused.key == "b", "and the planner says it set the ask aside")
    P:Plan({ cont = 0, wx = 0, wy = 0 }, goals, {})
    t:eq(P.firstRefused, nil, "a plan with no ask: nothing set aside")
    if L and L.MailErrorCounts then
        t:ok(L.MailErrorCounts(true, true, false), "the mailbox open on screen: its error")
        t:ok(not L.MailErrorCounts(true, false, false), "its window gone (closed without a word): not its error")
        t:ok(not L.MailErrorCounts(true, true, true), "in a fight: the fight's, not the mailbox's")
        t:ok(not L.MailErrorCounts(false, true, false), "never opened: not its error")
    end
end)

-- 0.35.720: "once we hit the goal it disappears but I keep making stuff ... can it explain if it makes sense to
-- continue after the goal ... or let the user choose in some way? Today we are maximizing what?"
ns:Register("test", "crafting past the goal: what more gives, and the aim you pick", function(t)
    local CA = ns.craftAim
    t:ok(CA ~= nil, "the module loaded")
    if not CA then return end
    local best = { recipe = "Curiously Tasty Omelet", count = 6, chance = 0.6, diff = "medium", reagents = { [3685] = 1 } }
    -- Use what I carry (the default).
    local v = CA.Past({ prof = "Cooking", rank = 177, cap = 225, pace = 175, aim = "carry", best = best, perPoint = 300,
        elsewhere = { [3685] = "Fillet of Frenzy" }, nameOf = function() return "Raptor Egg" end })
    t:ok(v.title:find("Cooking 177: 2 ahead of your level (175)", 1, true) ~= nil, "where you stand: " .. v.title)
    t:ok(v.recipe == "Curiously Tasty Omelet" and v.count == 6, "make 6 from your bags")
    t:ok(v.sub:find("about 3 points (yellow)", 1, true) and v.sub:find("aren't needed later", 1, true), "what it gives: " .. v.sub)
    local all = table.concat(v.lines, " | ")
    t:ok(all:find("a point", 1, true) and all:find("Raptor Egg also goes into Fillet of Frenzy", 1, true), "its cost a point, and what else wants the eggs")
    -- Keep pace: optional, said so.
    v = CA.Past({ prof = "Cooking", rank = 175, cap = 225, pace = 175, aim = "pace", best = best })
    t:ok(v.title:find("right for your level", 1, true) and v.sub:find("Optional", 1, true), "keep pace: more is optional")
    -- The training cap stops it.
    t:eq(CA.ToCap(6, 0.6, 148, 150), 4, "2 points to the cap at 60%: 4 crafts")
    t:eq(CA.ToCap(6, 1, 150, 150), 0, "at the cap: none")
    v = CA.Past({ prof = "Cooking", rank = 150, cap = 150, pace = 140, aim = "carry", best = best })
    t:ok(v.recipe == nil and v.sub:find("training cap (150)", 1, true), "at the cap: train first, nothing to make")
    v = CA.Past({ prof = "Cooking", rank = 180, cap = 225, pace = 175, aim = "carry" })
    t:ok(v.recipe == nil and v.sub:find("Nothing in your bags", 1, true), "nothing in the bags gives a point: said so")
    -- What else wants the materials.
    local else1 = CA.WantedElsewhere({ [1] = 2 }, { { recipe = "A", reagents = { [1] = 1 } }, { recipe = "B", reagents = { [2] = 1 } } }, "Mine")
    t:ok(else1[1] == "A" and else1[2] == nil, "the plan's other recipe that takes the same material")
    -- The words when the goal is reached, by aim.
    t:ok(CA.ReachedWords("Cooking", 175, "carry", 6):find("carry on", 1, true) ~= nil, "use what I carry, with more in the bags: carry on")
    t:ok(CA.ReachedWords("Cooking", 175, "carry", 0):find("stop crafting", 1, true) ~= nil, "nothing left to make: stop")
    t:ok(CA.ReachedWords("Cooking", 175, "pace", 6):find("stop crafting", 1, true) ~= nil, "keep pace: stop")
    -- The aim: per profession, the default until you pick, and the menu's rows set it (put back after).
    local saved = ns.db.crafting and ns.db.crafting.aim
    ns.db.crafting = ns.db.crafting or {}
    ns.db.crafting.aim = {}
    local choice = ns.db.prof.choice
    ns.db.prof.choice = { Cooking = "asgo", Tailoring = "asgo" }   -- (26.53.98: the aim goes with the choice, ProfChoice.lua)
    t:eq(CA.Get("Cooking"), "carry", "nothing picked: use what I carry")
    local items = CA.MenuItems("Cooking")
    local cap
    for _, it in ipairs(items) do if it.text == "Push to the cap" then cap = it end end
    t:ok(cap and pcall(cap.func) and CA.Get("Cooking") == "cap", "click: Push to the cap is now the aim")
    t:eq(CA.Get("Tailoring"), "carry", "another profession keeps its own")
    ns.db.crafting.aim, ns.db.prof.choice = saved, choice
    -- The goal box's aim button opens that menu.
    local H = ns.craftHint
    local p = H and H.Panel and H.Panel()
    if p and p.aimBtn then
        local opened
        with(ns.menu, "Open", function(_, list) opened = list end, function()
            local was = p.prof
            p.prof = "Cooking"
            pcall(p.aimBtn:GetScript("OnClick"), p.aimBtn)
            p.prof = was
        end)
        t:ok(type(opened) == "table" and #opened == 4, "click: the aim button opens the three choices")
    end
end)

-- 0.35.721: "Flow was telling me to put on the two vests I have right now ... a loop" and "hover over the dots ...
-- see the in and out just kind of change to the red, just like that dot is the red."
ns:Register("test", "gear: a swap Flow suggested isn't suggested back; map: a hovered step's trail turns red", function(t)
    local X, M, MT = ns.actions, ns.mapOverlay, ns.mapTrail
    local replaced = { [101] = { by = 202, at = 1000, slot = 5 } }
    t:ok(X.SwapLoop(replaced, 101, 1060), "the vest Flow had you take off a minute ago: not suggested back")
    t:ok(not X.SwapLoop(replaced, 101, 1000 + X.SWAP_HOLD + 1), "after the hold: judged again")
    t:ok(not X.SwapLoop(replaced, 303, 1060), "another item: as before")
    -- The hover red, on a leg into or out of the step pointed at.
    local hover = ns.theme.hover
    t:ok(M.LegColor({ hot = true, color = { 0, 0, 1 } }) == hover, "the dots: a hovered step's legs in the hover red")
    t:ok(M.LegColor({ color = { 0, 0, 1 } })[3] == 1, "the rest: their own colour")
    t:ok(MT and MT.LegColor({ hot = true, color = { 0, 0, 1 } }) == hover, "the dashes (clean trail): the same red")
    -- Brighten marks them; a redraw that makes the legs again gets it back (ApplyHot); leaving clears it.
    local legs = M._Legs()
    local kept = {}
    for i, l in ipairs(legs) do kept[i] = l end
    for i = #legs, 1, -1 do legs[i] = nil end
    legs[1] = { 0, 0, 1, 1, from = 1, to = 2, alpha = 0.5, color = { 1, 1, 1 } }
    legs[2] = { 0, 0, 1, 1, from = 2, to = 3, alpha = 0.5, color = { 1, 1, 1 } }
    legs[3] = { 0, 0, 1, 1, from = 3, to = 4, alpha = 0.5, color = { 1, 1, 1 } }
    local wasOpen, wasRedraw = M.MapOpen, M.Redraw
    local redraws = 0
    M.Redraw = function() redraws = redraws + 1 end   -- (Flow's own: a real redraw would make the legs again from your route)
    M.MapOpen = function() return false end
    pcall(M.Brighten, 2)
    t:ok(redraws == 0, "pointing at a step redraws the path only, never the pins (the pin under the mouse would leave and enter again: two tooltips flashing)")
    t:ok(legs[1].hot and legs[2].hot and not legs[3].hot, "pointing at step 2: the leg in and the leg out")
    legs[1].hot, legs[1].alpha = nil, 0.5   -- (as a redraw would make it again)
    M.ApplyHot()
    t:ok(legs[1].hot == true, "after a redraw: still red")
    pcall(M.Brighten, nil)
    t:ok(not legs[1].hot and not legs[2].hot and M.hotId == nil, "the mouse leaves: back to their colour")
    M.MapOpen, M.Redraw = wasOpen, wasRedraw
    for i = #legs, 1, -1 do legs[i] = nil end
    for i, l in ipairs(kept) do legs[i] = l end
end)

-- 0.35.905: the swap loop's problem said "see the log"; the next read of the diagnostics had only the log's
-- last 60 lines, long past it. The problem line itself names the two items, the role and the form.
ns:Register("test", "gear: a swap loop's problem line names the items, the role and the form", function(t)
    local X, P = ns.actions, ns.problems
    local s = X.LoopText(101, 202, "dps", 3)
    t:ok(s:find("item 101", 1, true) and s:find("item 202", 1, true), "both items: " .. s)
    t:ok(s:find("role dps", 1, true) and s:find("form 3", 1, true), "the role and the form")
    t:eq(P.Safe(s), s, "nothing a shared record would scrub (item numbers and a role only)")
end)

-- 0.35.722: "start showing the repeatable quest symbol ... in the Flow Router ... the Flow Tracker ... and on the
-- icons in my inventory ... if it's in both ... show both the yellow and the blue."
ns:Register("test", "quests: the repeatable mark on steps and bag items, both marks for an item both use", function(t)
    local QI, B = ns.questIcons, ns.bagIcons
    t:ok(QI ~= nil, "the module loaded")
    if not QI then return end
    -- The game's own picture when it has one, else the quest mark in blue.
    t:eq(QI.PickAtlas({ "a", "b", "c" }, function(n) return n == "b" end), "b", "the first picture the game knows")
    t:eq(QI.PickAtlas({ "a" }, function() return false end), nil, "none: nil")
    t:ok(QI.InlineOf({ atlas = "quest-recurring-available" }, 13):find("|A:quest-recurring-available:13:13|a", 1, true) ~= nil, "in a line: the game's picture")
    t:ok(QI.InlineOf({ file = QI.QUEST, color = QI.BLUE }, 13):find(":89:166:255|t", 1, true) ~= nil, "or the quest mark, tinted blue")
    local m = QI.Repeat()
    t:ok(type(m) == "table" and (m.atlas or m.file), "a mark either way")
    -- Steps.
    local rep = function(q) return q == 7 end
    t:ok(QI.StepRepeats({ key = "repeat:Mangletooth", repeatable = true }, rep), "the repeatables' own step")
    t:ok(QI.StepRepeats({ key = "7:1" }, rep), "a step of a repeatable quest")
    t:ok(QI.StepRepeats({ key = "pickup:7" }, rep), "picking a repeatable up")
    t:ok(not QI.StepRepeats({ key = "8:1" }, rep), "a plain quest's step: not")
    -- Bag items: yellow, blue, or both.
    local both = QI.BagMarks(true, true, { atlas = "x" })
    t:ok(#both == 2 and both[1] == QI.QUEST and both[2].atlas == "x", "a real quest and a repeatable: yellow, then blue")
    t:eq(#QI.BagMarks(false, true, { atlas = "x" }), 1, "only the repeatable: blue alone")
    t:eq(#QI.BagMarks(true, false), 1, "only the quest: yellow alone")
    -- Painted on a bag slot's texture.
    if B and B.PaintMark then
        local f = CreateFrame("Frame")
        local tex = f:CreateTexture()
        t:eq(B.PaintMark(tex, QI.QUEST), "file", "a path: as before")
        B.PaintMark(tex, { file = QI.QUEST, color = QI.BLUE })
        local r, _, b = tex:GetVertexColor()
        t:ok(b > 0.9 and r < 0.5, "a tinted mark: blue")
        t:ok(pcall(B.PaintMark, tex, m), "the repeatable mark paints")
    end
    t:ok(QI.Lines()[1]:find("repeatable quest mark", 1, true) ~= nil, "/flow questicons says which it uses")
end)

-- 0.35.723: an arrow flip's log line scrolled out of the 60 kept; the record keeps it by step and pair.
ns:Register("test", "route: the arrow's flips are kept in the record by step and its two ways", function(t)
    local RW = ns.routeWatch
    local hist = {}
    RW.CountHowFlip(hist, "Accept: The Kolkar of Desolace", "gate", "entrance", 100)
    local e = RW.CountHowFlip(hist, "Accept: The Kolkar of Desolace", "entrance", "gate", 130)
    t:ok(#hist == 1 and e.count == 2 and e.first == 100 and e.last == 130, "the same two ways, either order: one line, counted twice")
    RW.CountHowFlip(hist, "Another step", "path", "direct", 140)
    t:eq(#hist, 2, "another step: a line of its own")
    for i = 1, RW.HOW_KEEP + 3 do RW.CountHowFlip(hist, "step " .. i, "a", "b", 200 + i) end
    t:eq(#hist, RW.HOW_KEEP, "at most the last " .. RW.HOW_KEEP)
    local was = RW.howHist
    RW.howHist = { { text = "Test step", a = "entrance", b = "gate", count = 3, first = 0, last = 60 } }
    local found
    for _, l in ipairs(RW.Lines()) do if l:find("ARROW Test step: its way flipped between entrance and gate, 3 time(s)", 1, true) then found = true end end
    t:ok(found, "the diagnostics' route changes say it")
    RW.howHist = was
end)

-- 0.35.812: 64 flips on 0.35.807 and nothing to read: the record was this session's only.
ns:Register("test", "route: the arrow's flips are kept across sessions, with the version", function(t)
    local RW = ns.routeWatch
    t:ok(ns.db.nav.howFlips ~= nil and RW.howHist == ns.db.nav.howFlips, "the record is in the saved data")
    local was = RW.howHist
    RW.howHist = {}
    local e = RW.NoteHowFlip("Test step 987654811", "path", "direct", 1000, "direct: close by")
    t:ok(e and e.v == ns.Version(), "each line says the version it was seen on")
    local found
    for _, l in ipairs(RW.Lines()) do if l:find("ARROW Test step 987654811", 1, true) and l:find("(v" .. ns.Version() .. ")", 1, true) then found = true end end
    t:ok(found, "and the diagnostics say it")
    RW.howHist = was
end)

-- 0.35.724: "put post next next to sell, and a buy next next to buy on the far right ... and on the bottom one
-- for as part of my route."
ns:Register("test", "click: Flow Auctions: Post next and Buy next on the bar in every view, Buy for my route at the bottom", function(t)
    local H, T = ns.auctionHub, ns.trader
    local a, b = { id = 1, name = "A" }, { id = 2, name = "B" }
    t:eq(H.BuyRow(nil, { a, b }), a, "nothing being bought: the first")
    t:eq(H.BuyRow({ id = 2 }, { a, b }), b, "half bought: that one, until it's done")
    t:eq(H.BuyRow({ id = 9 }, { a, b }), a, "buying something of the other list: this list's first")
    t:eq(H.BuyRow(nil, {}), nil, "an empty list: none")
    local w, ok = H.BuyWords(a, "Buy", true, "Buy next")
    t:ok(w == "Buy next" and ok, "idle: its own words")
    w = H.BuyWords(a, "Pay 1g", true, "Buy next")
    t:eq(w, "Pay 1g", "mid-purchase: the step's words")
    w, ok = H.BuyWords(nil, "Buy", true, "Buy for my route")
    t:ok(w:find("(none)", 1, true) and not ok, "nothing to buy: greyed")
    -- The window: the bar's buttons stay in every view; the clicks go to Flow Trader and Posting.
    local hubWas, view = H.IsOpen(), H.view
    local okS = pcall(H.Show, H, "buy")
    local f = H._Frame()
    t:ok(okS and f and f.postBar:IsShown() and f.buyBar:IsShown(), "on the Buy view: Post next and Buy next both there")
    if f then
        local posted, clicked = 0, {}
        local postWas, clickWas, dealsWas, needsWas = H.PostNext, T.Click, T.deals, T.Needs
        H.PostNext = function() posted = posted + 1 return true end
        T.Click = function(_, row) clicked[#clicked + 1] = row.name return true end
        T.deals = { { id = 10, name = "Deal" } }
        T.Needs = function() return { { id = 20, name = "Deadly Blunderbuss", kind = "route" } } end
        pcall(f.postBar:GetScript("OnClick"), f.postBar)
        pcall(f.buyBar:GetScript("OnClick"), f.buyBar)
        pcall(f.next:GetScript("OnClick"), f.next)
        H.PostNext, T.Click, T.deals, T.Needs = postWas, clickWas, dealsWas, needsWas
        t:eq(posted, 1, "click: Post next posts")
        t:ok(clicked[1] == "Deal" and clicked[2] == "Deadly Blunderbuss", "click: Buy next takes the deal, Buy for my route the route's need")
    end
    if hubWas then pcall(H.Show, H, view) else pcall(H.Hide, H) end
    H.view = view
end)

-- 0.35.725: "I sold a couple things without doing our plan ... disable the auto sell on those items ... so it knows not
-- to delete it because it's now part of a line that we're working."
ns:Register("test", "experiments: an experiment's items are held for the plan, at its price if it has one", function(t)
    local X, P, D = ns.experiments, ns.posting, ns.disposition
    local list = {
        leatherball = { items = { ["Pattern: Heavy Leather Ball"] = { role = "test", id = 18731, price = 4999 } } },
        old = { ended = 1, items = { ["Linen Cloth"] = { role = "test", id = 2589 } } },
        held = { items = { ["Bruiseweed"] = { role = "control", id = 2453 } } },
    }
    local h = X.HeldIn(list, 18731)
    t:ok(h and h.exp == "leatherball" and h.price == 4999, "by its ID: held, with the plan's price")
    t:ok(X.HeldIn(list, nil, "Bruiseweed") and X.HeldIn(list, nil, "Bruiseweed").price == nil, "by its name; no price: held all the same")
    t:eq(X.HeldIn(list, 2589), nil, "an experiment that ended holds nothing")
    local item, price = X.SplitPrice("[Pattern: Heavy Leather Ball] at 49.99s", P.ParseMoney)
    t:ok(item == "[Pattern: Heavy Leather Ball]" and price == 4999, "'<item> at 49.99s': the item and its price")
    item, price = X.SplitPrice("Bruiseweed", P.ParseMoney)
    t:ok(item == "Bruiseweed" and price == nil, "no price given: just the item")
    -- The bags' answer, through the rule itself (the experiments put back after).
    local s = ns.db.exps
    local was = s and s.list
    ns.db.exps = ns.db.exps or {}
    ns.db.exps.list = list
    local rule = ns:Get("disposition", "experiment")
    local v1 = rule and rule.check({ id = 18731, name = "Pattern: Heavy Leather Ball" })
    local v2 = rule and rule.check({ id = 2453, name = "Bruiseweed" })
    local v3 = rule and rule.check({ id = 2589, name = "Linen Cloth" })
    ns.db.exps.list = was
    t:ok(v1 and v1.action == "ah" and v1.reason:find("plan's price", 1, true) ~= nil, "with a price: for the auction house, at the plan's price")
    t:ok(v2 and v2.action == "keep" and v2.reason:find("won't sell or post", 1, true), "without one: kept, never sold or posted")
    t:eq(v3, nil, "not in a running experiment: the usual rules")
    t:ok(rule and rule.order < 1, "it comes before every other rule but your own choice")
    if D and D.Invalidate then pcall(D.Invalidate, D) end
end)

-------------------------------------------------------------------------------
-- 0.35.728: drops, ground you can go down but not back up (Nav/Drops.lua).
-- "I just went off of the cliff of the mountain, and that is like a one-way direction."
-------------------------------------------------------------------------------

ns:Register("test", "drops: a join up a cliff you fell down isn't taken; down is, unless it hurts", function(t)
    local D = ns.drops
    -- A drop from (0, 0) at the top to (10, 0) at the bottom, a short fall.
    local drop = { 0, 0, 10, 0, 1.2, 1, 0 }
    t:eq(D.Blocks(12, 0, -2, 0, drop), "up", "back up the cliff: not taken")
    t:eq(D.Blocks(-2, 0, 12, 0, drop), nil, "down it: allowed (a short drop is often the quicker way)")
    t:eq(D.Blocks(14, 3, -3, -2, drop), "up", "up it at a slant: still not taken")
    t:eq(D.Blocks(5, -10, 5, 10, drop), nil, "across it, along the cliff's foot: untouched")
    t:eq(D.Blocks(12, 30, -2, 30, drop), nil, "a join 30 yards away: untouched")
    local long = { 0, 0, 10, 0, 2.4, 1, 0 }
    t:eq(D.Blocks(-2, 0, 12, 0, long), "hurts", "down a fall that hurts: not taken")
    t:eq(D.Blocks(12, 0, -2, 0, long), "up", "and not up it either")
    local water = { 0, 0, 10, 0, 2.4, 1, 0, true }
    t:eq(D.Blocks(-2, 0, 12, 0, water), nil, "a long fall into water doesn't hurt: down is fine")
    t:eq(D.Blocks(12, 0, -2, 0, { 0, 0, 1, 0, 1.5, 1, 0 }), nil, "straight down (no ground between): no way to tell up from down, nothing blocked")
    -- The lookup the search uses gives the same answers.
    local cells = D.Grid({ drop })
    t:ok(not D.Allowed(cells, 12, 0, -2, 0), "the search's lookup: up is refused")
    t:ok(D.Allowed(cells, -2, 0, 12, 0), "down is allowed")
    t:ok(D.Allowed(cells, 500, 500, 520, 500), "far from any drop: allowed")
    t:ok(not D.Allowed(cells, 150, 0, -100, 0), "a long join over the cliff is caught too")
end)

ns:Register("test", "drops: a fall of a second or more is kept; jumps, flights and swims aren't", function(t)
    local D = ns.drops
    local at = function(x, y) return { cont = 1, wx = x, wy = y } end
    local st = {}
    t:eq(D.Look(st, true, 100, at(0, 0), false, false), nil, "falling starts: nothing yet")
    t:eq(D.Look(st, true, 100.5, at(4, 0), false, false), nil, "still falling: the start is kept")
    local f = D.Look(st, false, 101.4, at(9, 0), false, false)
    t:ok(f and f.tx == 0 and f.bx == 9 and math.abs(f.secs - 1.4) < 0.01, "landed after 1.4 s: a drop from where it started to where you landed")
    t:eq(st.at, nil, "and the watcher is ready for the next")
    D.Look(st, true, 200, at(0, 0), false, false)
    t:eq(D.Look(st, false, 200.6, at(3, 0), false, false), nil, "a jump (0.6 s): not a drop")
    D.Look(st, true, 300, at(0, 0), false, false)
    t:eq(D.Look(st, false, 302, at(9, 0), true, false), nil, "on a flight or flying: nothing")
    t:eq(D.Look(st, true, 400, at(0, 0), false, true), nil, "falling while swimming: never starts")
    t:eq(st.at, nil, "(nothing started)")
    D.Look(st, true, 500, at(0, 0), false, false)
    t:eq(D.Look(st, false, 502, { cont = 0, wx = 9, wy = 0 }, false, false), nil, "landed on another continent: nothing")
    D.Look(st, true, 600, at(0, 0), false, false)
    local w = D.Look(st, false, 603, at(9, 0), false, true)
    t:ok(w and w.water, "landed in water: kept, as into water")
end)

ns:Register("test", "drops: the same cliff again is one drop, seen twice; the oldest go past the cap", function(t)
    local D = ns.drops
    local list = {}
    local d1, new1 = D.Merge(list, { 0, 0, 10, 0, 1.2 }, 1000, 3)
    t:ok(new1 and #list == 1 and d1[6] == 1, "a first fall: a new drop")
    local d2, new2 = D.Merge(list, { 3, 2, 12, -3, 1.6 }, 2000, 3)
    t:ok(not new2 and d2 == d1 and d1[6] == 2 and d1[5] == 1.6 and d1[7] == 2000, "the same cliff a few yards over: the same drop, seen twice, the longer fall")
    D.Merge(list, { 100, 0, 110, 0, 1.1 }, 3000, 3)
    D.Merge(list, { 200, 0, 210, 0, 1.1 }, 4000, 3)
    t:eq(#list, 3, "elsewhere: new drops")
    D.Merge(list, { 300, 0, 310, 0, 1.1 }, 5000, 3)
    t:ok(#list == 3 and list[1][1] == 100, "past the cap: the oldest goes")
    local wet = {}
    local d = D.Merge(wet, { 0, 0, 10, 0, 2.5, true }, 1, 3)
    t:ok(d[8] == true, "into water: noted")
    D.Merge(wet, { 0, 0, 10, 0, 2.5 }, 2, 3)
    t:eq(d[8], nil, "landed on dry ground there later: it can hurt after all")
end)

ns:Register("test", "drops: the arrow's trail search goes round a cliff instead of up it", function(t)
    local N, D = ns.nav, ns.drops
    local cont = "flowtest-drops"
    local graphs, all = ns.db.nav.graphs, ns.db.nav.drops
    -- Below the cliff (1) to above it (2) straight up, or the long way round by 3 and 4.
    graphs[cont] = { x = { 20, 0, 20, 0 }, y = { 0, 0, 60, 60 }, adj = { { 2, 3 }, { 1, 4 }, { 1, 4 }, { 2, 3 } } }
    local okA, path = pcall(N._astar, cont, 1, 2)
    t:ok(okA and path and #path == 2, "no drop known: straight up (" .. tostring(okA and path and #path or path) .. " points)")
    all[cont] = { { 0, 0, 20, 0, 1.3, 1, 0 } }   -- you once fell from 2 down to 1
    D.gen = D.gen + 1
    local okB, path2 = pcall(N._astar, cont, 1, 2)
    t:ok(okB and path2 and #path2 == 4 and path2[2] == 3, "a drop there: round by the long way (" .. tostring(okB and path2 and table.concat(path2, ",") or path2) .. ")")
    local okC, path3 = pcall(N._astar, cont, 2, 1)
    t:ok(okC and path3 and #path3 == 2, "and down it is still the short way")
    graphs[cont], all[cont] = nil, nil
    D.gen = D.gen + 1
end)

ns:Register("test", "drops: not drawn on the map (kept for the route), and the one-way count from walks", function(t)
    local D = ns.drops
    -- (0.35.729) "I don't think we need the arrows or anything like that, but we do need to have that
    -- directional information in our pathing internally."
    t:eq(D.Draw, nil, "no arrowheads on the world map")
    t:ok(type(D.Blocks) == "function", "the route still knows the way down")
    local pts = function(x0, x1) local out = {} for x = x0, x1, (x1 > x0) and 6 or -6 do out[#out + 1] = { x, 6 } end return out end
    local tracks = { pts(0, 60), pts(0, 60), pts(0, 60), pts(0, 60), pts(100, 160), pts(160, 100), pts(100, 160), pts(160, 100) }
    local one, busy, top = D.OneWay(tracks, 12, 4)
    t:ok(busy >= 8 and one >= 4, "four times out and never back: one way (" .. one .. " of " .. busy .. ")")
    t:ok(top[1] and top[1][2] == 4, "the most walked first")
    local both = D.OneWay({ pts(100, 160), pts(160, 100), pts(100, 160), pts(160, 100) }, 12, 4)
    t:eq(both, 0, "walked both ways: not one way")
    local okL, lines = pcall(D.Lines)
    t:ok(okL and lines[1]:find("falling", 1, true), "the diagnostics say whether the game tells Flow you fall")
end)

-- 0.35.730: "right across on the right side from 2 sell should be post next ... buy next ... buy from my
-- route"; the Buy tab beside the others; "highlighted what we were about to sell".
ns:Register("test", "click: Flow Auctions' buttons on the Summary's rows, the tabs side by side, the next item named and lit", function(t)
    local H = ns.auctionHub
    local money = function(c) return c .. "c" end
    t:eq(H.NextWords("post", { count = 5, name = "Medium Leather", each = 120 }, money), "Next: 5 x Medium Leather at 120c each", "Post next names what it lists")
    t:eq(H.NextWords("route", { name = "Deadly Blunderbuss", cost = 900 }, money), "Next: Deadly Blunderbuss, 900c", "a buy button names what it buys")
    t:eq(H.NextWords("deal", nil, money), "Next: nothing", "nothing next: it says so")
    t:eq(ns.bagIcons.IdOf("|cffffffff|Hitem:2318::::::::30:::::::|h[Light Leather]|h|r"), 2318, "a bag slot's item from its link")
    t:eq(ns.bagIcons.IdOf(nil), nil, "an empty slot: nothing")
    local okL, n = pcall(ns.bagIcons.Highlight, nil)
    t:ok(okL and n == 0, "clearing the light works with nothing lit")
    local hubWas, view = H.IsOpen(), H.view
    local okS = pcall(H.Show, H, "sum")
    local f = H._Frame()
    if okS and f then
        local _, rel1, _, _, y1 = f.postBar:GetPoint(1)
        local _, _, _, _, y2 = f.buyBar:GetPoint(1)
        local _, _, _, _, y3 = f.next:GetPoint(1)
        t:ok(rel1 == f and y1 > y2 and y2 > y3, "Summary: Post next, Buy next and Buy for my route one under the other, at the rows' right ends")
        t:ok(f.next:IsShown(), "Buy for my route shows on the Summary")
        local _, relB = f.tabs.buy:GetPoint(1)
        t:ok(relB == f.tabs.sell, "the Buy tab sits right after Sell")
        -- Pointing at a button: its tooltip names the next thing, and moving off clears the light.
        local okE = pcall(f.postBar:GetScript("OnEnter"), f.postBar)
        local said = false
        for i = 1, GameTooltip:NumLines() do
            local fs = _G["GameTooltipTextLeft" .. i]
            if fs and (fs:GetText() or ""):find("^Next:") then said = true end
        end
        t:ok(okE and said, "pointing at Post next says what's next")
        pcall(f.postBar:GetScript("OnLeave"), f.postBar)
        pcall(H.Show, H, "sell")
        t:ok(not f.next:IsShown() and f.postBar:IsShown() and f.buyBar:IsShown(), "on Sell: Post next and Buy next on the bar, the route's button stays on the Summary")
    end
    if hubWas then pcall(H.Show, H, view) else pcall(H.Hide, H) end
    H.view = view
end)

-- 0.35.731: the route's steadiness: optional steps keep their place, the arrow's way has give, and why
-- it flipped is kept.
ns:Register("test", "route: optional steps keep their place, the arrow's straight/trail choice has give, flips say why", function(t)
    local P, N, RW = ns.planner, ns.nav, ns.routeWatch
    t:ok(P.OptionalLimit(250, true) > 250 and P.OptionalLimit(250, false) < 250, "on the route: more room to stay; off it: less to come back")
    t:ok(P.OptionalLimit(250, true) / P.OptionalLimit(250, false) >= 1.5, "a wide enough gap that walking on doesn't flip it")
    t:ok(N.CloseEnough(79, false) and not N.CloseEnough(100, false), "straight at the step under 80 yd")
    t:ok(N.CloseEnough(100, true) and not N.CloseEnough(130, true), "and once straight, until 120 yd")
    t:ok(N.TRAIL_OFF_SECS >= 60 and N.TRAIL_KEEP > 1, "a trail turned down stays down; one followed keeps a little give")
    local hist = {}
    RW.CountHowFlip(hist, "Wind Rider", "path", "direct", 1, "direct: close by")
    RW.CountHowFlip(hist, "Wind Rider", "direct", "path", 2, "path: a trail you've walked")
    RW.CountHowFlip(hist, "Wind Rider", "path", "direct", 3, "direct: close by")
    t:eq(#hist, 1, "one pair, either way round")
    t:eq(RW.WhyWords(hist[1].whys), "direct: close by x2, path: a trail you've walked x1", "the reasons, most first")
    t:eq(RW.WhyWords(nil), nil, "no reasons: nothing")
    local line = RW.MoreLine({ forced = "1089:1", forcedBy = "arrived", ignored = true, forcedAt = 3 })
    t:ok(line:find("ASKED FOR ANOTHER FIRST", 1, true) and line:find("step 3 of the plan", 1, true), "an overruled first step says where it went: " .. line)
    line = RW.MoreLine({ forced = "1089:1", forcedBy = "arrived", ignored = true, forcedAt = false })
    t:ok(line:find("wasn't on the plan at all", 1, true) ~= nil, "or that it wasn't on the plan")
    -- A real plan: an optional step a little over the limit stays when it was on the last plan.
    local goals = {
        { key = "a", text = "a", points = { { cont = 1, wx = 0, wy = 1000 } } },
        { key = "opt", text = "opt", optional = true, points = { { cont = 1, wx = 383, wy = 500 } } },   -- (about 260 yd off the way)
    }
    local here = { cont = 1, wx = 0, wy = 0 }
    local okA, plainPlan = pcall(P.Plan, P, here, goals, {})
    local okB, keptPlan = pcall(P.Plan, P, here, goals, { kept = { opt = true } })
    local function has(plan, key) for _, e in ipairs(plan or {}) do if e.goal.key == key then return true end end return false end
    t:ok(okA and okB, "both plans made")
    if okA and okB then
        t:ok(not has(plainPlan, "opt") and has(keptPlan, "opt"), "a step ~260 yd off the way: dropped as new, kept when it was already on the route")
        t:ok(keptPlan.optionalKept and keptPlan.optionalKept.opt, "and the plan says which optional steps it kept")
    end
end)

-- 0.35.732: "make the border yellow ... on the buttons ... the name, a proper wow item link with color ...
-- that can be CTRL clicked into chat, and the price with the gold silver copper icons"; "Buy for my
-- route (none)" ran off its button.
ns:Register("test", "click: Flow Auctions' buttons name the item as a link with its price in coins; Shift or Ctrl puts the link in chat", function(t)
    local H = ns.auctionHub
    local c = H.Coins(12345)
    t:ok(c:find("^1|T[^|]*GoldIcon") and c:find(" 23|T[^|]*SilverIcon") and c:find(" 45|T[^|]*CopperIcon"), "1g 23s 45c with the coin icons: " .. c)
    t:ok(not H.Coins(1200):find("Gold", 1, true) and not H.Coins(1200):find("Copper", 1, true), "12s: only the silver (no 0g, no 0c)")
    t:ok(H.Coins(0):find("^0|T[^|]*CopperIcon"), "nothing: 0 copper")
    local link = "|cff1eff00|Hitem:4234::::::::30:::::::|h[Heavy Leather]|h|r"
    local w = H.ItemLabel("post", "Post", { name = "Heavy Leather", count = 5, each = 1250 }, link)
    t:ok(w:find("Post " .. link, 1, true) and w:find(" x5", 1, true) and w:find("12|T", 1, true) and w:find("50|T", 1, true), "Post names the item as its link, how many, and the price: " .. w)
    w = H.ItemLabel("buy", "Buy", { name = "Deadly Blunderbuss", cost = 9000 }, nil)
    t:ok(w:find("Buy |cffffffff[Deadly Blunderbuss]|r", 1, true) and w:find("90|T", 1, true), "no link yet: the name in brackets, and the price")
    t:eq(H.ClickKind(true, false), "link", "Shift + click: the link into chat")
    t:eq(H.ClickKind(false, true), "link", "Ctrl + click: the same")
    t:eq(H.ClickKind(false, false), nil, "a plain click: the button's own job")
    t:ok(H.BUTTON_W >= 200, "wide enough for \"Buy for my route (none)\" and an item")
    -- The click: a modified one only puts the link in chat (never posts); a plain one acts.
    local acted, inserted = 0, {}
    local nextWas, insWas, linkWas = H.NextRow, H.InsertLink, H.LinkOf
    H.NextRow = function() return { id = 4234, name = "Heavy Leather" } end
    H.LinkOf = function() return link end
    H.InsertLink = function(l) inserted[#inserted + 1] = l return true end
    local btn = { flowKind = "post", flowAct = function() acted = acted + 1 end }
    local ok1, r1 = pcall(H.Click, btn, true, false)
    local ok2, r2 = pcall(H.Click, btn, false, true)
    local ok3, r3 = pcall(H.Click, btn, false, false)
    H.NextRow, H.InsertLink, H.LinkOf = nextWas, insWas, linkWas
    t:ok(ok1 and r1 == "link" and ok2 and r2 == "link" and inserted[1] == link and #inserted == 2, "Shift and Ctrl + click: the link goes into chat")
    t:ok(ok3 and r3 == "act" and acted == 1, "only the plain click posts")
    -- The window's buttons cut long words at their edge.
    local hubWas, view = H.IsOpen(), H.view
    local okS = pcall(H.Show, H, "sum")
    local f = H._Frame()
    if okS and f then
        local fs = f.next:GetFontString()
        t:ok(fs and fs:GetNumPoints() >= 2 and not fs:CanWordWrap(), "Buy for my route's words stay inside the button")
        t:near(f.next:GetWidth(), H.BUTTON_W, 1, "and the button is the wider size")
    end
    if hubWas then pcall(H.Show, H, view) else pcall(H.Hide, H) end
    H.view = view
    -- The bag slot's light: a yellow border, four edges.
    local B = ns.bagIcons
    t:ok(B.LIGHT[1] == 1 and B.LIGHT[2] >= 0.8 and B.LIGHT[3] < 0.3, "the light is yellow")
    local host = CreateFrame("Button", nil, UIParent)
    host:SetSize(37, 37)
    local okB, bd = pcall(B._Border, host)
    t:ok(okB and bd and #bd.edges == 4, "a border of four edges round the slot")
    if okB and bd then
        bd:SetVertexColor(1, 0.9, 0.1, 1)
        bd:Hide()
        t:ok(not bd:IsShown(), "hidden")
        bd:Show()
        t:ok(bd:IsShown(), "and shown")
        bd:Hide()
    end
    host:Hide()
end)

ns:Register("test", "map: a step's point answers the mouse from as far as the game's waypoint pin does", function(t)
    local M = ns.mapOverlay
    t:eq(M.HitInset(22, 30), -4, "a 22 point answering across 30 reaches 4 further each side")
    t:eq(M.HitInset(30, 22), 0, "never smaller than it's drawn")
    t:eq(M.HitInset(nil, 30), 0, "no size: left alone")
    t:ok(M.HIT_SIZE > 22, "it answers wider than the biggest drawn point")
    local c = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    if not c then t:ok(true, "(no map canvas)") return end
    local stop = { goal = { key = "test:reach", text = "test" } }
    local p = M._pin(c, 0.5, 0.5, "1", ns.theme.route, stop, nil, false)
    local l, r, top, b = p:GetHitRectInsets()
    t:ok(l < 0 and r < 0 and top < 0 and b < 0, "its hit area reaches past the drawn point")
    t:ok(p.reach and p.reach >= M.HIT_SIZE - 0.01, "answers across at least HIT_SIZE")
    t:near(p:GetWidth() - 2 * l, p.reach, 0.01, "and the reach is what the insets give")
    p:Hide()
    if WorldMapFrame:IsShown() then M:Redraw() end
end)

ns:Register("test", "quests: a quest that moves you as you take it has its unplaced objective where it put you", function(t)
    local LS = ns.learnedSpots
    local a = { cont = 1, wx = 0, wy = 0 }
    t:ok(LS.Teleported(a, { cont = 1, wx = 600, wy = 0 }, 0.5, false), "600 yd in half a second: moved by the quest")
    t:ok(not LS.Teleported(a, { cont = 1, wx = 7, wy = 0 }, 0.5, false), "a few steps: walking")
    t:ok(not LS.Teleported(a, { cont = 1, wx = 600, wy = 0 }, 0.5, true), "on a flight or casting (a hearthstone): not the quest")
    t:ok(not LS.Teleported(a, { cont = 1, wx = 160, wy = 0 }, 14, false), "far but slowly (riding): not the quest")
    t:ok(LS.Teleported(a, { cont = 0, wx = 5, wy = 5 }, 1, false), "another continent within seconds: moved")
    t:ok(not LS.Teleported(a, { cont = 0, wx = 5, wy = 5 }, 20, false), "too long after taking it: not counted")
    -- The step goes where it put you, ahead of anything else.
    local g = { details = {} }
    t:eq(ns.quests.Unplaced(g, 1149, 1, { text = "", why = "Questie has no data for it" }, false, false, { { map = 1441, x = 0.54, y = 0.41 } }), "brought", "placed where the quest put you")
    t:ok(g.points and g.points[1].map == 1441 and not g.blockedBy, "on the route, not blocked")
    g = { details = {} }
    t:eq(ns.quests.Unplaced(g, 1149, 1, { text = "", why = "x" }, false, false, false), "unknown", "not brought: as before")
    local saved = LS.brought[-7]
    LS.brought[-7] = { map = 1441, x = 0.5, y = 0.5 }
    t:eq(#(LS.BroughtPoints(-7) or {}), 1, "the session's spot is what Points-style lookups get")
    LS.brought[-7] = saved
    t:eq(LS.BroughtPoints(-8), nil, "a quest that didn't move you: none")
    -- A blank objective line still says something.
    t:eq(ns.quests.Words("", "do what your quest log says"), "do what your quest log says", "blank: the fallback")
    t:eq(ns.quests.Words(nil, "x"), "x", "missing: the fallback")
    t:eq(ns.quests.Words("Alien Egg: 0/1", "x"), "Alien Egg: 0 -> 1", "words: as they were")
end)

ns:Register("test", "click: a map step: Shift-click shares it in chat; Ctrl shows every mob; the hovered step keeps its red trail", function(t)
    local M, N = ns.mapOverlay, ns.nav
    t:eq(M.PinClickKind("LeftButton", true), "share", "Shift-click: share")
    t:eq(M.PinClickKind("RightButton", true), "share", "Shift + right-click: share too")
    t:eq(M.PinClickKind("LeftButton", false), "open", "a click: open it")
    t:eq(M.PinClickKind("RightButton", false), "menu", "right-click: the menu")
    local s = M.ShareText(1441, 0.539, 0.415, "|T:12|tTest of Faith: |cffffffffleap|r")
    t:ok(s and s:find("|Hworldmap:1441:5390:4150|h", 1, true) ~= nil, "the game's map pin link for that spot")
    t:ok(s and s:find("Test of Faith: leap$") ~= nil, "then the step's words, without codes chat refuses")
    t:eq(M.ShareText(nil, 0.5, 0.5, "x"), nil, "no map: nothing")
    -- Shift-click on a real point puts the text in chat (stand in for Flow's own InsertChat).
    local c = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    if c then
        local p = M._pin(c, 0.4, 0.4, "1", ns.theme.route, { goal = { key = "test:share", text = "A step" } }, nil, false)
        local sent
        local saved = M.InsertChat
        M.InsertChat = function(text) sent = text; return true end
        local shiftWas = M.PinClickKind
        M.PinClickKind = function() return "share" end
        local ok, err = pcall(p:GetScript("OnClick"), p, "LeftButton")
        M.InsertChat, M.PinClickKind = saved, shiftWas
        t:ok(ok, "the click ran" .. (ok and "" or (": " .. tostring(err))))
        t:ok(sent and sent:find("A step$") ~= nil, "the step went to chat")
        p:Hide()
    end
    -- Ctrl: the mobs past the first six, in place of "- and N more".
    local mobs = {}
    for i = 1, 9 do mobs[i] = { name = "Mob" .. i, min = 20, max = 21, rate = 50 - i } end
    local more = ns.quests.MoreMobs(mobs, true)
    t:eq(more and #more, 3, "three more past the six")
    t:eq(ns.quests.MoreMobs({ mobs[1], mobs[2] }, true), nil, "all fit: nothing more")
    local goal = { key = "test:more", title = "Q", text = "Q: Collect 0/5", details = ns.quests.MobLines(mobs, true), moreMobs = more }
    local function lines(ctrl)
        local savedMore = N.MoreHeld
        N.MoreHeld = function() return ctrl end
        local tt = CreateFrame("GameTooltip", "FlowTestMoreTip", UIParent, "GameTooltipTemplate")
        tt:SetOwner(UIParent, "ANCHOR_NONE")
        pcall(N.FillTooltip, N, tt, goal)
        N.MoreHeld = savedMore
        local out = {}
        for i = 1, tt:NumLines() do
            local fs = _G["FlowTestMoreTipTextLeft" .. i]
            out[#out + 1] = fs and fs:GetText() or ""
        end
        tt:Hide()
        return table.concat(out, "\n")
    end
    local short, long = lines(false), lines(true)
    t:ok(not short:find("Mob1", 1, true) and short:find(N.MORE_HINT, 1, true), "without Ctrl: no mobs, and the hint")
    t:ok(long:find("Mob9", 1, true) and not long:find("- and 3 more", 1, true), "with Ctrl: every mob")
    t:ok(not long:find(N.MORE_HINT, 1, true), "and no hint")
    -- The hovered step drawn on top keeps its own number, so its trail stays red.
    if c then
        local p = M._pin(c, 0.5, 0.5, "2", ns.theme.hover, { goal = { key = "test:top" } }, true)
        t:ok(p.top, "drawn on top")
        p:Hide()
    end
    t:ok(M.LegHot({ from = 1, to = 2 }, 2) and not M.LegHot({ from = 1, to = 2 }, 0), "a leg is hot for its step's number, never for 0")
    if WorldMapFrame:IsShown() then M:Redraw() end
end)

ns:Register("test", "click: Flow buttons: a held modifier shows its press everywhere, the tag never flashes, every small icon has a tooltip, empty presses fill", function(t)
    local Q, X, BB, BP, BT = ns.queue, ns.extraButtons, ns.buffButton, ns.buttonPlan, ns.buttonTip
    -- Button 1: Ctrl held with nothing to press shows the Ctrl press, as buttons 2-4 do.
    local slots = { ctrl = { spell = "Entangling Roots" } }
    local v, m = Q.ModView(nil, slots, "ctrl", false)
    t:ok(v and v.spell == "Entangling Roots" and m == "ctrl", "button 1, nothing targeted: the Ctrl press shows")
    t:ok(Q.ModView(nil, slots, "shift", false) == nil, "a press with nothing on it: nothing swaps in")
    -- Buttons 3 and 4: "CTRL +" only for a press that casts something (both redraws agree).
    t:eq(X.HeldTagMod("ctrl", nil), nil, "Ctrl on an empty press: no tag")
    t:eq(X.HeldTagMod("ctrl", { spell = "Rebirth" }), "ctrl", "Ctrl on a press with a spell: the tag")
    t:eq(X.HeldTagMod(nil, { spell = "Rebirth" }), nil, "nothing held: no tag")
    -- Button 2: holding a modifier doesn't light it up out of a fight.
    t:eq(BB.HeldBright(false, false), false, "faded key: the held press stays faded (no sparks from Ctrl)")
    t:eq(BB.HeldBright(true, false), true, "bright key: bright")
    t:eq(BB.HeldBright(nil, true), true, "in a fight: shown full, as before")
    -- Buttons 3 and 4's small icons: a tooltip on hover.
    local btns = X._Buttons and X._Buttons() or {}
    local btn = btns[3] or btns[4]
    if btn and btn.presses and btn.presses[2] then
        local p = btn.presses[2]
        local saved = btn.flowSteps
        btn.flowSteps = { { spell = "Rejuvenation" }, { spell = "Regrowth" }, { spell = "Healing Touch", reason = "test" } }
        BT.lastPress = nil
        local ok, err = pcall(p:GetScript("OnEnter"), p)
        t:ok(ok, "the hover ran" .. (ok and "" or (": " .. tostring(err))))
        -- (0.35.784) What Flow wrote is read before the game's Show (BT.lastPress): in the reload's
        -- snapshot the game once kept nothing while buttons 3 and 4 were up. What the game did is said,
        -- and counted only on a live /flow test.
        local found = false
        local b = btn == btns[3] and 3 or 4
        for _, line in ipairs(BT.lastPress or {}) do
            if line:find(BT.PressHead("ctrl", ns.buttons.KeyWord(b), b), 1, true) == 1 then found = true end
        end
        t:ok(found, "it names the press by its key: " .. tostring(BT.lastPress and #BT.lastPress or "no") .. " lines written")
        local game = string.format("game: shown %s, owned %s, %d lines, icon visible %s", tostring(GameTooltip:IsShown()),
            tostring(GameTooltip:IsOwned(p)), GameTooltip:NumLines() or 0, tostring(p:IsVisible()))
        if not ns.loggingOut then t:ok(GameTooltip:IsShown() and GameTooltip:IsOwned(p), "its tooltip shows (" .. game .. ")") end
        GameTooltip:Hide()
        btn.flowSteps = saved
    else
        t:ok(true, "(buttons 3 and 4 not built)")
    end
    t:eq(BT.OverPress(UIParent, 3, "shift", nil), false, "a press with nothing on it: its empty place")
    GameTooltip:Hide()
    -- The tooltip follows the held press, and names the key's own spell after it.
    local info = { step = { spell = "Regrowth" }, presses = { ctrl = { spell = "Rejuvenation" } }, key = "E" }
    info.held = BT.Held(info, "ctrl")
    local text = {}
    for _, r in ipairs(BT.Rows(2, info, false)) do if r[1] then text[#text + 1] = r[1] end end
    text = table.concat(text, "\n")
    t:ok(text:find("Ctrl + E: Rejuvenation", 1, true) and text:find("Let go: Regrowth", 1, true), "Ctrl held: the Ctrl press heads it, then the key's own")
    t:eq(BT.Held(info, "alt"), nil, "a press with nothing on it: the key's own tooltip")
    -- Every spell you can cast fills presses nothing else wants, in a fixed order.
    local known = { ["Barkskin"] = true, ["Attack"] = true, ["Find Herbs"] = true, ["Fishing"] = true, ["Thorns"] = true, ["Hurricane"] = true }
    local list = BP.OtherSpells(known, { buffs = { "Thorns" } }, {})
    t:eq(table.concat(list, ","), "Thorns,Barkskin,Hurricane", "the class's buffs first, then the rest by name; no swing, tracking or professions")
    t:eq(BP.OtherUnit("Thorns", { buffs = { "Thorns" } }), "auto", "a buff: a friendly target, else you")
    t:eq(BP.OtherUnit("Dash", { buffs = { "Thorns" } }), nil, "the rest: as on your bar")
    local cands = { { step = { spell = "Revive", kind = "rez" }, kind = "rez", score = 40, rare = true },
                    { step = { spell = "Rebirth", kind = "rez" }, kind = "rez", score = 70, rare = true } }
    for i, spell in ipairs({ "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8" }) do
        cands[#cands + 1] = { step = { spell = spell, kind = "other", standby = true }, kind = "other", score = 20 - i * 0.01 }
    end
    local plan = BP.Allocate(cands, { { b = 3, kinds = BP.KindsOf({ "buffs", "rest", "cures" }) }, { b = 4, kinds = BP.KindsOf({ "buffs", "heal" }) } }, {})
    local n, seen, dup = 0, {}, false
    for _, b in ipairs({ 3, 4 }) do
        for _, slot in ipairs(BP.SLOTS) do
            local s = plan[b] and plan[b][slot]
            if s then n = n + 1; if seen[s.spell] then dup = true end; seen[s.spell] = true end
        end
    end
    t:eq(n, 10, "buttons 3 and 4: all ten presses filled")
    t:ok(not dup, "nothing twice")
    t:ok(not X.Due({ { spell = "S1", kind = "other", standby = true } }, false, false), "a filled press alone never makes a button show")
end)

ns:Register("test", "button plan: empty presses never get a form or a second cure; a cure for what's on you shows its button", function(t)
    local BP, X = ns.buttonPlan, ns.extraButtons
    local known = { ["Bear Form"] = true, ["Cat Form"] = true, ["Aquatic Form"] = true, ["Dire Bear Form"] = true,
                    ["Cure Poison"] = true, ["Abolish Poison"] = true, ["Barkskin"] = true, ["Prowl"] = true }
    local def = { dispels = { { spell = "Abolish Poison", types = { Poison = true } }, { spell = "Cure Poison", types = { Poison = true } } } }
    t:eq(table.concat(BP.OtherSpells(known, def, {}), ","), "Barkskin", "no forms (Shift + F turned you into a bear), no cures (Cure Poison twice)")
    t:ok(BP.IsForm("Bear Form") and BP.IsForm("Travel Form") and BP.IsForm("Prowl") and not BP.IsForm("Barkskin"), "what counts as a form")
    -- A cure for a poison on you makes its button show out of a fight; one held for later doesn't.
    t:ok(X.Due({ { spell = "Abolish Poison", kind = "dispel", onYou = true } }, false, false), "poisoned: the button with the cure shows")
    t:ok(not X.Due({ { spell = "Abolish Poison", kind = "dispel" } }, false, false), "nothing on you: it doesn't show for the cure")
    -- (0.35.995 put the utility keys' line after it: look through every line, not only the last.)
    local saysPoison = false
    for _, l in ipairs(BP.Lines()) do if type(l) == "string" and l:find("poisons and curses", 1, true) then saysPoison = true end end
    t:ok(saysPoison, "the diagnostics say whether Flow can see a poison on you")
end)

ns:Register("test", "buttons: no form abilities in filled presses; no click card over Flow's buttons; the hearthstone weighs the real walk", function(t)
    local BP, CH, N = ns.buttonPlan, ns.clickHint, ns.nav
    -- A form's own abilities (Challenging Roar, Demoralizing Roar) stay off the filled presses.
    local def = { formKeys = function()
        local caster = { key = "Wrath", ctrl = { "Moonfire" } }
        return { none = caster, ["Moonkin Form"] = caster, ["Bear Form"] = { key = "Maul", ctrl = { "Demoralizing Roar", "Moonfire" }, more = { "Challenging Roar" } } }
    end }
    local only = BP.FormOnly(def, {})
    t:ok(only["Maul"] and only["Demoralizing Roar"] and only["Challenging Roar"], "Bear Form's own: form only")
    t:ok(not only["Moonfire"] and not only["Wrath"], "what you cast as yourself too: not")
    local known = { ["Challenging Roar"] = true, ["Demoralizing Roar"] = true, ["Cultivation"] = true, ["Barkskin"] = true }
    t:eq(table.concat(BP.OtherSpells(known, def, {}), ","), "Barkskin", "only what works as yourself fills a press (0.35.753: and never Cultivation, the Flow key casts it)")
    -- The click-casting card: party and player frames, never Flow's own buttons.
    t:eq(CH.UnitOf("FlowButton4", "player"), nil, "button 4: no card")
    t:eq(CH.UnitOf("PartyMemberFrame1", "party1"), "party1", "a party frame: the card")
    t:eq(CH.UnitOf(nil, "target"), "target", "a frame with no name: by its unit")
    t:eq(CH.UnitOf("PlayerFrame", nil), nil, "no unit: none")
    -- The hearthstone is weighed against the walk along your paths when it's longer.
    t:eq(N.LongerWalk(562, 840), 840, "the way up the mesa: the path's length")
    t:eq(N.LongerWalk(562, 400), 562, "never less than the straight line")
    t:eq(N.LongerWalk(562, nil), 562, "no path known: the straight line")
    local c = ns.hearth.Compare(840, 40, 0, 5.5)
    t:ok(c and c.better, "840 yd at 5.5 yd a second against 20 s of stone and 40 yd: the stone is offered")
    c = ns.hearth.Compare(562, 40, 0, 7)
    t:ok(c and not c.better, "the straight 562 yd at a run: not enough (as before)")
end)

ns:Register("test", "hearth: the stone is weighed at your own speed", function(t)
    local H = ns.hearth
    t:eq(H.Speed({ TripSpeed = function() return 9.5 end, TravelSpeed = function() return 5.5 end, RUN_SPEED = 7 }), 9.5, "the speed of your long walks, not the last step's")
    t:eq(H.Speed({ TripSpeed = function() return nil end, RUN_SPEED = 7 }), 7, "not known: a run")
    t:eq(H.Speed(nil), 7, "no nav: 7 yd a second")
end)

ns:Register("test", "cultivation: what the game says about it is in the diagnostics, and each use is kept", function(t)
    local CU = ns.cultivation
    t:ok(CU ~= nil, "Cultivation.lua loaded (listed in Flow.toc)")
    if not CU then return end
    local list = {}
    for i = 1, 8 do CU.Note(list, { n = i }, 6) end
    t:eq(#list, 6, "the last six uses kept")
    t:eq(list[1].n, 3, "the oldest dropped first")
    t:eq(CU.Span(nil), "not known", "nothing said: not known")
    t:eq(CU.Span(0), "none", "no cooldown")
    t:eq(CU.Span(45), "45 s", "seconds")
    t:eq(CU.Span(300), "5 min", "minutes")
    t:eq(CU.Span(5400), "1 h 30 min", "hours")
    local ok, lines = pcall(CU.Lines)
    t:ok(ok and type(lines) == "table" and lines[1]:find("Cultivation", 1, true) ~= nil, "the diagnostics line" .. (ok and "" or (": " .. tostring(lines))))
    t:ok(type(ns.commands.cultivation) == "function", "/flow cultivation")
end)

ns:Register("test", "bags: library books, your reagents, profession gear and consumables say what they're for; each button count keeps its setup", function(t)
    local BP, J = ns.bagPurpose, ns.buttons
    t:ok(BP ~= nil, "BagPurpose.lua loaded (listed in Flow.toc)")
    if not BP then return end
    -- Library books: by the game's own words; never destroyed.
    t:ok(BP.IsLibraryBook({ { left = "Closely guarded shamanistic secrets of the Grimtotem clan. A fine addition to any library's collection." } }), "a library book")
    t:ok(not BP.IsLibraryBook({ { left = "Use: Melt the key at a forge for 3 Bronze Bars." } }), "not a library book")
    t:ok(BP.BookText("Horde"):find("Owen Thadd", 1, true) and BP.BookText("Horde"):find("never destroy", 1, true), "Horde: Owen Thadd, kept")
    t:ok(BP.BookText(nil):find("your faction's librarian", 1, true) ~= nil, "faction not known: your librarian")
    -- Reagents of your class: the spell they're for.
    t:eq(BP.REAGENT_SPELL["Maple Seed"], "Rebirth", "Maple Seed: Rebirth")
    t:eq(BP.ReagentText("Rebirth", true), "a reagent for Rebirth", "a spell you know")
    t:eq(BP.ReagentText("Rebirth", false), "a reagent for Rebirth (once you learn it)", "one you'll learn")
    -- Gear for a profession.
    local prof, n = BP.ProfessionBoost({ { left = "Equip: Increased Herbalism +2." } })
    t:ok(prof == "Herbalism" and n == 2, "Apothecary Gloves: +2 Herbalism")
    t:eq(BP.ProfessionBoost({ { left = "Equip: Increases your spell damage by 4." } }), nil, "an ordinary stat: none")
    t:ok(BP.PROF_ICON.Herbalism ~= nil, "with Herbalism's mark")
    -- Consumables: what each is.
    t:eq(BP.ConsumableKind(5, "drink"), "drink", "a drink")
    t:eq(BP.ConsumableKind(5, nil), "food", "food")
    t:eq(BP.ConsumableKind(7), "bandage", "a bandage")
    t:eq(BP.ConsumableKind(1), "potion", "a potion")
    t:eq(BP.ConsumableKind(8), nil, "something else: none")
    t:eq(BP.UseText({ { left = "Clearcutter Key" }, { left = "Use: Melt the key at a forge for 3 Bronze Bars." } }), "Melt the key at a forge for 3 Bronze Bars.", "what using it does")
    -- Each button count keeps its own setup.
    -- (0.35.843: the jobs ticked on each button.)
    local four = J.DefaultMap(4, "dps")
    four.btn[4].only = true
    local two = J.WithCountKept(four, 2, "dps")
    t:eq(two.count, 2, "two buttons")
    t:ok(two.byCount and two.byCount[4] and two.byCount[4].btn[4].jobs.buffs and two.byCount[4].btn[4].only, "the four-button setup kept")
    two.btn[2].jobs.world = true   -- (a change made with two)
    local back = J.WithCountKept(two, 4, "dps")
    t:ok(back.count == 4 and back.btn[4].jobs.buffs and back.btn[4].only and back.btn[3].jobs.heal, "back to four: as you left it")
    t:ok(back.byCount[2] and back.byCount[2].btn[2].jobs.world, "and the two-button setup kept too")
    local fresh = J.WithCountKept(J.DefaultMap(1, "dps"), 3, "dps")
    t:ok(fresh.count == 3 and fresh.btn[3].jobs.buffs and fresh.btn[1].jobs.fight, "a count you never had: Flow's own set-up for it")
    -- Bash (Bear Form's own) isn't one of the plan's utility spells.
    local only = ns.buttonPlan.FormOnly({ formKeys = function() return { none = { key = "Wrath" }, ["Bear Form"] = { key = "Maul", shift = { "Bash" } } } end }, {})
    t:ok(only.Bash, "Bash: Bear Form's only")
end)

ns:Register("test", "click: Flow Look: names parsed and matched, one alert in 30 s, the button targets then pulls", function(t)
    local L = ns.look
    t:ok(L ~= nil, "Look.lua loaded (listed in Flow.toc)")
    if not L then return end
    t:eq(table.concat(L.Parse(" Rak'shiri ,  Echeyakee;Lorgus Jett "), "|"), "Rak'shiri|Echeyakee|Lorgus Jett", "names split and trimmed")
    t:eq(#L.Parse(" , "), 0, "nothing typed: none")
    t:eq(L.Match("Echeyakee", { "echey" }), "echey", "a part of the name, any case")
    t:eq(L.Match("Savannah Patriarch", { "Echeyakee" }), nil, "another mob: no")
    t:eq(L.Match(nil, { "x" }), nil, "a hidden name: no")
    t:ok(L.ShouldAlert(nil, 100) and not L.ShouldAlert(90, 100) and L.ShouldAlert(60, 100), "once, then again after 30 s")
    t:eq(L.Mode("Echeyakee", { "Echeyakee" }, true, false), "pull", "it's your target: the pull")
    t:eq(L.Mode("Echeyakee", { "Echeyakee" }, true, true), "target", "in a fight: the button can't change")
    t:eq(L.Mode("Savannah Patriarch", { "Echeyakee" }, true, false), "target", "another target: target the name")
    local what = L.Command("off"); t:eq(what, "off", "/flow look off")
    local v
    what, v = L.Command("key ctrl-f"); t:ok(what == "key" and v == "CTRL-F", "/flow look key")
    what, v = L.Command("Echeyakee, Rak'shiri"); t:ok(what == "watch" and #v == 2, "/flow look names")
    t:eq((L.Command("")), "list", "/flow look alone: what it watches")
    t:ok(type(L.Lines()[1]) == "string", "in the diagnostics")
    t:ok(type(ns.commands.look) == "function", "/flow look")
end)

ns:Register("test", "clicks: each click binding names its rank, and a lower one says how to fix it", function(t)
    local CC = ns.clickCheck
    t:eq(CC.RankNote(2, 5), " (Rank 2: you know Rank 5)", "a lower rank")
    t:eq(CC.RankNote(5, 5), " (Rank 5, your best)", "the best")
    t:eq(CC.RankNote(3, nil), " (Rank 3)", "best not known")
    t:eq(CC.RankNote(nil, 5), "", "rank not known: nothing")
    local binds = { { type = 3, actionID = 1, button = "BUTTON1", modifiers = 0 }, { type = 3, actionID = 2, button = "BUTTON2", modifiers = 0 },
                    { type = 1, actionID = 5188, button = "BUTTON1", modifiers = 2 } }
    local report = table.concat(CC.Report(binds, function() return "Healing Touch" end, function(m) return m == 0 and "" or "Ctrl + " end,
        function() return 2 end, function() return 5 end), "\n")
    t:ok(report:find("Ctrl + Left button: casts Healing Touch (Rank 2: you know Rank 5)", 1, true) ~= nil, "the binding names its rank")
    t:ok(report:find("!! Ctrl + Left button casts Healing Touch Rank 2; you know Rank 5.", 1, true) ~= nil, "and it's flagged")
    t:ok(report:find("/flow ranks fix", 1, true) ~= nil, "with where to fix it")
    local plain = table.concat(CC.Report(binds, function() return "Healing Touch" end), "\n")
    t:ok(not plain:find("Rank", 1, true), "no rank reader: as before")
end)

ns:Register("test", "taint: Flow Look's button isn't anchored to the arrow; it shows its key; a short tooltip, more with Ctrl", function(t)
    local L, CC = ns.look, ns.clickCheck
    local b = _G.FlowLookButton
    if b then
        for i = 1, b:GetNumPoints() do
            local _, rel = b:GetPoint(i)
            t:ok(rel ~= _G.FlowNavArrow, "point " .. i .. ": not on the arrow (a secure button anchored to it made the arrow's Show() blocked in a fight)")
        end
        t:ok(b.keyText ~= nil, "a place for its key")
    else
        t:ok(true, "(Flow Look's button not built)")
    end
    -- Placed under the arrow's middle, in the parent's own units.
    local parent = { GetWidth = function() return 2000 end, GetHeight = function() return 1200 end, GetEffectiveScale = function() return 1 end }
    local arrow = { GetCenter = function() return 1000, 1100 end, GetBottom = function() return 1050 end, GetEffectiveScale = function() return 1 end }
    local x, y = L.Below(arrow, parent)
    t:ok(x == 1000 and y == 1026, "under the arrow")
    x, y = L.Below(nil, parent)
    t:ok(x == 1000 and y == 1060, "no arrow: near the top middle")
    t:eq(L.KeyText(nil), "", "no key: nothing")
    t:ok(L.KeyText("F12"):find("F12", 1, true) ~= nil, "F12 shown")
    local short = table.concat(L.TipRows({ "Echeyakee" }, "F12", "target", false), "\n")
    t:ok(short:find("Flow Look · F12", 1, true) and short:find("Its key: target Echeyakee", 1, true) and short:find("Hold Ctrl", 1, true), "short: the key and what a press does")
    local full = table.concat(L.TipRows({ "Echeyakee" }, "F12", "pull", true), "\n")
    t:ok(full:find("casts your tag spell on it, never on anyone else", 1, true) and full:find("/tm 8", 1, true) and not full:find("Hold Ctrl", 1, true), "Ctrl: everything, and how to mark it yourself")
    -- Click bindings whose rank the game doesn't name: the spell's number against your best rank's.
    t:eq(CC.IdNote(774, 5, 774), " (spell 774: your best rank, Rank 5)", "the best rank's own number")
    t:eq(CC.IdNote(774, 5, 25299), " (spell 774; your best, Rank 5, is spell 25299)", "another number")
    t:eq(CC.IdNote(774, nil, nil), " (spell 774)", "best not known: its number")
    local binds = { { type = 1, actionID = 774, button = "BUTTON1", modifiers = 1 } }
    local report = table.concat(CC.Report(binds, function() return "Rejuvenation" end, function() return "Shift + " end,
        function() return nil end, function() return 5, 25299 end), "\n")
    t:ok(report:find("spell 774; your best, Rank 5, is spell 25299", 1, true) and report:find("may be a lower rank", 1, true), "flagged by its number")
end)

ns:Register("test", "zones list: the zone's own levels, 'left' for quests not at your level, and another continent named", function(t)
    local N = ns.nav
    local ash = { name = "Ashenvale", here = false, range = { 18, 30 }, every = { quests = 12, min = 19, max = 60 }, cont = "Kalimdor", myCont = "Kalimdor" }
    t:eq(N.ZoneChoiceText(ash), "Ashenvale 18-30: 12 left, none at your level now", "Ashenvale: the map's 18-30, not 19-60")
    local tip = table.concat(N.ZoneChoiceTip(ash), "|")
    t:ok(tip:find("levels 18-30", 1, true) and tip:find("12 quests you haven't done here (levels 19-60)", 1, true), "its tooltip: the zone's levels, and what 'left' means")
    local hills = { name = "Hillsbrad Foothills", range = { 20, 30 }, where = { quests = 18, min = 28, max = 34, suggested = true }, cont = "Eastern Kingdoms", myCont = "Kalimdor" }
    local row = N.ZoneChoiceText(hills)
    t:ok(row:find("Hillsbrad Foothills 20-30: 18 to pick up", 1, true) and row:find("Eastern Kingdoms", 1, true), "another continent: named at the end")
    local tn = { name = "Thousand Needles", here = true, range = { 25, 35 }, route = { steps = 12 }, where = { quests = 13 }, cont = "Kalimdor", myCont = "Kalimdor" }
    row = N.ZoneChoiceText(tn)
    t:ok(row:find("Thousand Needles 25-35: 12 steps, 13 to pick up · here", 1, true) and not row:find("Kalimdor", 1, true), "your continent: not named; 'here' short")
end)

ns:Register("test", "click: Flow Look opens with /flow look, moves with Ctrl, its right-click menu and window set the name, exact match and key", function(t)
    local L = ns.look
    -- Exact match or a part of the name.
    t:eq(L.Match("Sandstone Gargoyle", { "sandstone" }), "sandstone", "a part of the name (the default)")
    t:eq(L.Match("Sandstone Gargoyle", { "sandstone" }, true), nil, "exact: a part isn't enough")
    t:eq(L.Match("Echeyakee", { "echeyakee" }, true), "echeyakee", "exact: the whole name, any case")
    -- Keys as bindings.
    t:eq(L.KeyFrom("F12", false, false, false), "F12", "a key")
    t:eq(L.KeyFrom("F", true, true, false), "CTRL-SHIFT-F", "with its modifiers")
    t:eq(L.KeyFrom("LSHIFT", false, true, false), nil, "a modifier alone: wait for the key")
    t:eq(L.KeyFrom("ESCAPE"), "", "Escape: no key")
    -- /flow look stop keeps it out; off puts it away.
    t:eq((L.Command("stop")), "stop", "/flow look stop")
    t:eq((L.Command("off")), "off", "/flow look off")
    -- The menu.
    local items = L.MenuItems({ names = { "Echeyakee" }, exact = true, key = "F12" })
    local text = {}
    for _, it in ipairs(items) do text[#text + 1] = tostring(it.text) end
    text = table.concat(text, "|")
    t:ok(text:find("Change what to look for (now: Echeyakee)", 1, true) and text:find("Exact name only", 1, true) and text:find("F12", 1, true) and text:find("Stop looking", 1, true), "the menu: the name, exact, the key, stop: " .. text)
    local exactItem
    for _, it in ipairs(items) do if it.text == "Exact name only" then exactItem = it end end
    t:ok(exactItem and exactItem.checked == true, "the exact tick shows")
    -- The tick toggles the saved choice (restored after).
    local d = ns.db.look
    local was = d.exact
    local ok, err = pcall(exactItem.func)
    t:ok(ok, "the tick ran" .. (ok and "" or (": " .. tostring(err))))
    t:eq(d.exact, (not was) or nil, "and changed the choice")
    d.exact = was
    -- The window: opens filled with what it looks for, then closes.
    local savedNames = d.names
    d.names = { "Echeyakee" }
    local okA, f = pcall(L.OpenAsk)
    t:ok(okA and f and f:IsShown() and f.box:GetText() == "Echeyakee", "the Flow Look window opens with the name")
    if okA and f then f:Hide() end
    d.names = savedNames
    local b = _G.FlowLookButton
    t:ok(not b or b.handle ~= nil, "it has a move handle (Ctrl + drag)")
    t:ok(not b or b:GetAttribute("*type2") == "macro", "right-click never targets")
end)

ns:Register("test", "cultivation: the Flow key offers it at a herb in front of you when it's ready, once per herb", function(t)
    local CU = ns.cultivation
    t:ok(CU.IsHerb("Briarthorn") and CU.IsHerb("Khadgar's Whisker"), "the game's herbs")
    t:ok(not CU.IsHerb("Copper Vein") and not CU.IsHerb("Battered Chest"), "not a vein or a chest")
    t:ok(CU.IsHerb("Some New Herb", { ["Some New Herb"] = {} }), "a herb you've gathered: by its name")
    t:ok(not CU.IsHerb("Rich Thorium Vein", { ["Rich Thorium Vein"] = {} }), "a vein you've mined: not a herb")
    local herb = { guid = "GameObject-1", name = "Kingsblood", object = true }
    t:ok(CU.Offer(true, 0, herb, {}, nil), "known, ready, a herb in front: offered")
    t:ok(not CU.Offer(true, 300, herb, {}, nil), "cooling down: not")
    t:ok(not CU.Offer(true, nil, herb, {}, nil), "cooldown not known: not")
    t:ok(not CU.Offer(false, 0, herb, {}, nil), "not known: not")
    t:ok(not CU.Offer(true, 0, herb, { ["GameObject-1"] = true }, nil), "that herb cultivated already: not (once each)")
    t:ok(not CU.Offer(true, 0, nil, {}, nil), "nothing in front: not")
    t:ok(not CU.Offer(true, 0, { name = "Kingsblood" }, {}, nil), "something that isn't an object (a unit): not")
    t:ok(ns:Get("action", "gather:cultivate") ~= nil, "it's one of the Flow key's actions")
end)

ns:Register("test", "Flow Look targets the nameplate in sight, says quietly how pressing goes, takes a typed or pressed key, remembers names; click macros cast your best rank", function(t)
    local L, CC = ns.look, ns.clickCheck
    t:eq(L.FirstPlate({ nameplate12 = "A", nameplate3 = "B" }), "nameplate3", "the first nameplate by number")
    t:eq(L.FirstPlate({}), nil, "none in sight")
    -- Pressing: the first try and every 10th said on screen, the rest only on the button.
    local line, say = L.PressWords(1, nil, "Saltstone")
    t:ok(line:find("Looking for Saltstone... (1)", 1, true) and say and say:find("no Saltstone in reach yet (1 try)", 1, true), "the first try: said")
    line, say = L.PressWords(7, nil, "Saltstone")
    t:ok(line:find("(7)", 1, true) and say == nil, "the 7th: only on the button")
    _, say = L.PressWords(20, nil, "Saltstone")
    t:ok(say and say:find("20 tries", 1, true), "every 10th: said")
    line, say = L.PressWords(0, "Saltstone Basilisk", "Saltstone", "pull")
    t:ok(line:find("press again to pull it", 1, true) and say:find("is your target", 1, true), "found: press again to pull")
    -- The key pressed for it.
    t:eq(L.KeyFrom("F12", false, false, false), "F12", "a function key")
    t:eq(L.KeyFrom("F", true, true, false), "CTRL-SHIFT-F", "Ctrl and Shift + a letter")
    t:eq(L.KeyFrom("LSHIFT", false, true, false), nil, "Shift alone: waits for the key")
    t:eq(L.KeyFrom("ESCAPE"), "", "Escape: none")
    -- Names you looked for: Up brings back the latest that holds what you typed.
    local h = L.AddHistory(nil, "Echeyakee")
    h = L.AddHistory(h, "Saltstone Basilisk")
    h = L.AddHistory(h, "Rak'shiri")
    h = L.AddHistory(h, "Echeyakee")
    t:eq(table.concat(h, "|"), "Saltstone Basilisk|Rak'shiri|Echeyakee", "used again: moved to the newest")
    local text, at = L.History(h, "", nil, -1)
    t:eq(text, "Echeyakee", "Up: the newest")
    text = L.History(h, "", at, -1)
    t:eq(text, "Rak'shiri", "Up again: the one before")
    text = L.History(h, "salt", nil, -1)
    t:eq(text, "Saltstone Basilisk", "typed \"salt\", Up: the one that holds it")
    t:eq(L.History(h, "zzz", nil, -1), nil, "none holds it: nothing")
    t:eq((L.History(h, "", 3, 1)), nil, "Down past the newest: nothing")
    -- Click macros: by name, so the best rank.
    t:eq(CC.MacroName("Healing Touch"), "F Healing Touch", "its name")
    t:eq(#CC.MacroName("A Very Long Spell Name Indeed"), 16, "at most 16 letters")
    t:ok(CC.MacroBody("Regrowth"):find("/cast [@mouseover,help,nodead][help,nodead][@player] Regrowth", 1, true) ~= nil, "on whoever your mouse is over, by name")
    local spells = CC.MacroSpells({ heals = { "Regrowth", "Healing Touch", "Rejuvenation" }, hots = { "Rejuvenation" },
        dispels = { { spell = "Remove Curse" }, { spell = "Cure Poison" } } }, function(s) return s ~= "Cure Poison" end)
    t:eq(table.concat(spells, ","), "Regrowth,Healing Touch,Rejuvenation,Remove Curse", "your heals and cures, once each, only those you know")
end)

ns:Register("test", "Flow Look: each press counted once (down, up or both), and each press recorded for the diagnostics", function(t)
    local L = ns.look
    local saved = L.lastDown
    L.lastDown = nil
    t:ok(L.OnePress("LeftButton", true, 100), "a key's down half: counted")
    t:ok(not L.OnePress("LeftButton", false, 100.1), "its up half: not again")
    t:ok(L.OnePress("LeftButton", false, 105), "a click only on the way up (no down before it): counted")
    t:ok(L.OnePress("LeftButton", nil, 106), "a mouse click: counted")
    t:ok(not L.OnePress("RightButton", true, 107), "a right-click: the menu, not a press")
    L.lastDown = saved
    local line = L.PressLine({ at = "16:05:02", type = "target", unit = "nameplate3", combat = false, before = nil, after = "Saltstone Crystalhide" })
    t:ok(line:find("set to target nameplate3 (out of a fight)", 1, true) and line:find("-> Saltstone Crystalhide", 1, true) and line:find("the game said nothing", 1, true), "a press in words: " .. line)
    line = L.PressLine({ at = "16:05:03", type = "spell", spell = "Wrath", unit = "target", combat = false, cast = "Wrath", err = "Out of range." })
    t:ok(line:find("set to spell Wrath on target", 1, true) and line:find("cast Wrath", 1, true) and line:find("\"Out of range.\"", 1, true), "with its cast and the game's error")
    t:ok(type(L.SafeApply) == "function" and L.SafeApply() ~= nil, "setting the button: through SafeApply, errors kept")
    t:ok(type(L.Lines()[1]) == "string", "in the diagnostics")
end)

ns:Register("test", "buttons: holding Shift, Alt, Ctrl or Ctrl + Shift shows every Flow button (not while typing); moving stays Ctrl's", function(t)
    local PV = ns.buttonPreview
    t:ok(PV.AnyHeld(false, true, false, false), "Shift: the buttons show (a Shift heal: you see it)")
    t:ok(PV.AnyHeld(false, false, true, false), "Alt: they show")
    t:ok(PV.AnyHeld(true, false, false, false), "Ctrl: as before")
    t:ok(PV.AnyHeld(true, true, false, false), "Ctrl + Shift: they show")
    t:ok(not PV.AnyHeld(false, false, false, false), "nothing held: they don't")
    t:ok(not PV.AnyHeld(false, true, false, true), "Shift while typing in chat: they don't")
    t:ok(ns.MoveKeyDown ~= nil, "moving still asks for Ctrl alone (ns.MoveKeyDown)")
end)

ns:Register("test", "bags nearly full: each banked quest item says why it can wait (next step across the sea, or no quest uses it)", function(t)
    local QG = ns.questBags
    local list = {
        { title = "Warsong Supplies", quest = 6571, slots = 2, items = { "1 x Logging Rope", "1 x Warsong Oil" } },
        { title = "Sapphire of Aku'Mai", slots = 1, items = { "2 x Sapphire of Aku'Mai" } },
    }
    local text = QG.BankNames(list, 3)
    t:ok(text:find("Logging Rope, Warsong Oil (Warsong Supplies: its next step is across the sea)", 1, true) ~= nil, "a quest's: its next step across the sea: " .. text)
    t:ok(text:find("2 x Sapphire of Aku'Mai (no quest in your log uses it)", 1, true) ~= nil, "a leftover: no quest uses it")
    local adv = QG.Advice({ slots = 3, turnin = {}, bank = list, sell = {}, finish = {}, stuck = {} }, 2)
    local bank
    for _, a in ipairs(adv) do if a.what == "bank" then bank = a.text end end
    t:ok(bank and not bank:find("on this continent", 1, true) and bank:find("can't use around here yet", 1, true), "no more 'nothing to do on this continent'")
end)

ns:Register("test", "click: Flow Seller: small button text stays small; crafting items to make room are offered with their prices, never sold by themselves", function(t)
    local V = ns.vendor
    -- Small text that stays small on hover.
    local b = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
    V.SmallText(b)
    t:ok(b:GetNormalFontObject() == GameFontHighlightSmall, "normal: small white")
    t:ok(b:GetHighlightFontObject() == GameFontNormalSmall, "pointed at: small yellow (not the large font)")
    b:Hide()
    -- The make-room offer's words.
    local line = V.RoomLine("Kingsblood", 2, 60, 458)
    t:ok(line:find("Kingsblood x2: a vendor", 1, true) and line:find("the auction house about", 1, true) and line:find("give up about", 1, true), "each: vendor, auction house, what you'd give up: " .. line)
    t:ok(V.RoomLine("Sharp Claw", 1, 40, nil):find("no auction house price seen", 1, true) ~= nil, "no price seen: says so")
    local room = { { name = "Kingsblood", count = 2, price = 60, ah = 458 }, { name = "Heavy Leather", count = 5, price = 750, ah = 1180 } }
    local vendor, ah, lose = V.RoomTotals(room)
    t:eq(vendor, 810, "a vendor pays in all")
    t:eq(ah, 1638, "the auction house about")
    t:ok(lose > 0, "what you'd give up")
    t:ok(V.RoomButtonText(2, vendor, ah):find("Also sell 2 crafting items to make room", 1, true) ~= nil, "the button's words")
    -- Its tooltip, as a hover shows it.
    local okP, f = pcall(V.Panel, V)
    if okP and f and f.room then
        f.room.room = room
        local ok, err = pcall(f.room:GetScript("OnEnter"), f.room)
        t:ok(ok and GameTooltip:IsShown(), "the hover shows the list" .. (ok and "" or (": " .. tostring(err))))
        GameTooltip:Hide()
        t:ok(f.room:GetNormalFontObject() == GameFontHighlightSmall, "and its text is small")
    else
        t:ok(true, "(Flow Seller not built)")
    end
end)

ns:Register("test", "fights: cures on buttons 3 and 4, no travel or Cultivation filler; Flow Look tags from range and sees what's on screen", function(t)
    local BP, L = ns.buttonPlan, ns.look
    -- Fillers: nothing for travel, tracking or Cultivation, nor Feral Charge (Bear Form's).
    t:ok(BP.NotFiller("Teleport: Moonglade") and BP.NotFiller("Cultivation") and BP.NotFiller("Feral Charge") and BP.NotFiller("Track Humanoids"), "never a filler")
    t:ok(not BP.NotFiller("Barkskin") and not BP.NotFiller("Tranquility"), "a spell for a fight: a filler")
    local list = BP.OtherSpells({ ["Teleport: Moonglade"] = true, ["Cultivation"] = true, ["Barkskin"] = true }, {}, {})
    t:eq(table.concat(list, ","), "Barkskin", "only what helps")
    -- Cures are candidates at the pull too.
    local okC, cands = pcall(BP.Candidates, true)
    t:ok(okC, "the pull's candidates" .. (okC and "" or (": " .. tostring(cands))))
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    if okC and def and def.dispels and E:Knows(def.dispels[1] and def.dispels[1].spell or "") then
        local cure = false
        for _, c in ipairs(cands) do if c.kind == "cure" then cure = true end end
        t:ok(cure, "a cure is among them in a fight")
    end
    -- Flow Look's tag: a ranged instant, the first known and usable.
    t:eq(L.PickTag(function(s) return s == "Moonfire" or s == "Faerie Fire" end, function() return true end), "Faerie Fire", "Faerie Fire before Moonfire")
    t:eq(L.PickTag(function(s) return s == "Faerie Fire" or s == "Moonfire" end, function(s) return s == "Moonfire" end), "Moonfire", "one that can't be cast now (a form): the next")
    t:eq(L.PickTag(function(s) return s == "Faerie Fire (Feral)" end, function() return true end), "Faerie Fire (Feral)", "in a form: the feral one")
    t:eq(L.PickTag(function() return false end, function() return true end), nil, "none: the pull spell")
    t:ok(type(L.ScanPlates) == "function" and L.ScanPlates() ~= nil, "the nameplates already on screen are looked at")
    local items = L.MenuItems({ names = { "Sparkle" } })
    t:ok(items[2].text:find("Change what to look for (now: Sparkle)", 1, true) ~= nil, "the menu says it changes it: " .. tostring(items[2].text))
end)

ns:Register("test", "drop tip: a mob's tooltip says what it drops for your quests and how often; Ctrl adds your looting", function(t)
    local DT = ns.dropTip
    t:ok(DT ~= nil, "DropTip.lua loaded (listed in Flow.toc)")
    if not DT then return end
    t:eq(DT.NpcId("Creature-0-4372-1-30-4143-0000123456"), 4143, "the mob's number from its GUID")
    t:eq(DT.NpcId("Player-4372-0ABCDEF"), nil, "a player: none")
    t:eq(DT.NpcId(nil), nil, "a hidden GUID: none")
    local goals = {
        { item = 5795, npcs = { "Sparkleshell Tortoise", "Sparkleshell Snapper", "Sparkleshell Borer" }, title = "Hardened Shells", text = "Hardened Shells: 0 -> 9 Hardened Tortoise Shell", target = "Hardened Tortoise Shell" },
        { item = 1, npcs = { "Saltstone Basilisk" }, title = "Other" },
    }
    local steps = DT.StepsFor(goals, "Sparkleshell Snapper")
    t:eq(#steps, 1, "the Snapper drops for one of your steps")
    t:eq(#DT.StepsFor(goals, "Salt Flats Vulture"), 0, "a vulture: nothing")
    local rows = DT.Rows(steps, function(item, npc) return (item == 5795 and npc == 4143) and 18 or nil end, 4143, false, nil, function() return "Hardened Tortoise Shell" end)
    t:ok(rows[1]:find("Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it", 1, true) ~= nil, "its line: " .. tostring(rows[1]))
    t:eq(rows[#rows], "Hold Ctrl for details", "and the hint")
    rows = DT.Rows(steps, function() return nil end, 4143, true, function() return { looted = 5, got = 0 } end, nil)
    local text = table.concat(rows, "|")
    t:ok(text:find("chance not known", 1, true) and text:find("Your looting: 5 of them, none dropped it yet", 1, true) and text:find("Also from: Sparkleshell Tortoise", 1, true), "Ctrl: your looting and the other mobs: " .. text)
    t:eq(DT.Pct(2.5), "2.5%", "a small chance")
    t:eq(DT.Pct(18.4), "18%", "a bigger one")
end)

ns:Register("test", "click: Flow Look tags the one in sight from its nameplate, skips someone else's, its count rests; Windows lists Look and says what each is", function(t)
    local L = ns.look
    -- Someone else's: skipped.
    t:eq(L.FreePlate({ nameplate2 = "A", nameplate5 = "B" }, function(u) return u == "nameplate2" end), "nameplate5", "the first that isn't someone else's")
    t:eq(L.FreePlate({ nameplate2 = "A" }, function() return true end), nil, "all someone else's: none")
    t:eq(L.FreePlate({ nameplate9 = "A", nameplate3 = "B" }, nil), "nameplate3", "none tapped: the first by number")
    t:ok(L.Tapped(nil) == false, "no unit: not tapped")
    -- The count starts again after a pause.
    t:eq(L.NextTries(7, false, 100, 102), 8, "pressing on: it counts up")
    t:eq(L.NextTries(7, false, 100, 110), 1, "after a pause: back to 1")
    t:eq(L.NextTries(7, true, 100, 101), 0, "found: back to 0")
    t:eq(L.NextTries(nil, false, nil, 5), 1, "the first press: 1")
    -- Windows in the menu: Look, Professions (not Profession plans), each with what it is.
    local ok, items = pcall(ns.menu.RouteItems, ns.menu)
    t:ok(ok, "the menu builds" .. (ok and "" or (": " .. tostring(items))))
    local look, prof, old, tips = nil, nil, nil, 0
    for _, it in ipairs(ok and items or {}) do
        if it.text == "Look" then look = it end
        if it.text == "Professions" then prof = it end
        if it.text == "Profession plans" then old = it end
        if it.tip and (it.text == "Banker" or it.text == "Buttons" or it.text == "Settings") then tips = tips + 1 end
    end
    t:ok(look and look.tip and look.tip:find("Flow Look", 1, true), "Windows: Look, with what it is")
    t:ok(prof and not old, "Professions, not Profession plans")
    t:ok(tips >= 2, "Banker, Buttons and Settings say what they are")
end)

ns:Register("test", "speed: time per kill by mob and by how many levels it was above you, from one-mob kills near your level", function(t)
    local S = ns.fightSpeed
    t:ok(S ~= nil, "Speed.lua loaded (listed in Flow.toc)")
    if not S then return end
    local fights = {
        { killed = true, targetLevel = 30, targetName = "Sparkleshell Tortoise", level = 31, duration = 12, maxAttackers = 1 },
        { killed = true, targetLevel = 30, targetName = "Sparkleshell Tortoise", level = 31, duration = 16, maxAttackers = 1 },
        { killed = true, targetLevel = 33, targetName = "Sparkleshell Snapper", level = 31, duration = 30, maxAttackers = 1 },
        { killed = true, targetLevel = 33, targetName = "Sparkleshell Snapper", level = 31, duration = 40, maxAttackers = 3 },   -- (three on you: not counted)
        { killed = false, targetLevel = 30, targetName = "Sparkleshell Tortoise", level = 31, duration = 50 },                   -- (not killed)
        { killed = true, targetLevel = 20, targetName = "Old Mob", level = 22, duration = 9 },                                     -- (levels ago)
        { killed = true, targetName = "No Level", level = 31, duration = 9 },                                                      -- (before levels were kept)
    }
    local mobs = S.ByMob(fights, 31)
    t:eq(#mobs, 2, "two mobs count")
    t:ok(mobs[1].name == "Sparkleshell Tortoise" and mobs[1].n == 2 and mobs[1].secs == 14 and mobs[1].gap == -1, "the Tortoise: 14 s, 2 fights, a level below")
    t:ok(mobs[2].name == "Sparkleshell Snapper" and mobs[2].secs == 30 and mobs[2].gap == 2, "the Snapper: 30 s, two above")
    local gaps = S.ByGap(fights, 31)
    t:ok(#gaps == 2 and gaps[1].gap == -1 and gaps[2].gap == 2, "by gap: -1 and +2")
    t:eq(S.GapText(0), "your level", "your level")
    t:eq(S.GapText(2), "+2", "two above")
    t:ok(not S.Counts({ killed = true, targetLevel = 30, level = 31, duration = 1 }, 31), "a one-shot doesn't count")
    t:ok(type(S.Lines()[1]) == "string" and type(ns.commands.speed) == "function", "/flow speed and the diagnostics")
end)

ns:Register("test", "Flow Look's key runs a macro of yours: target the name (old target back if none), then the tag spell on it", function(t)
    local L = ns.look
    local two = { { name = "Sparkle" }, { name = "Scorpid Reaver" } }
    local body = L.KeyBody({ how = "look" }, two, { spell = "Faerie Fire" })
    t:eq(body, "/click FlowLookButton\n/stopmacro [combat,harm,nodead]\n/cleartarget\n/target [@target,noexists] Sparkle\n/target [@target,noexists] Scorpid Reaver\n/cast [@target,harm,nodead] Faerie Fire\n/targetlasttarget [@target,noexists]",
        "looking: target it, the next name only if none, the tag only on a live enemy, your old target back if nothing")
    t:ok(L.KeyBody({ how = "look" }, { { name = "Echeyakee", whole = true } }, nil, { exact = true }):find("/targetexact [@target,noexists] Echeyakee", 1, true) ~= nil, "exact: /targetexact")
    t:eq(L.MACRO, "Flow Look", "its name")
    t:ok(type(L.EnsureMacro) == "function", "made and kept up to date out of a fight")
end)

ns:Register("test", "drop tip with Ctrl: each mob that drops it, its levels and chance, best first, the lowest level marked, your looting of each", function(t)
    local DT = ns.dropTip
    local droppers = { { name = "Scorpid Terror", min = 33, max = 34, rate = 25 }, { name = "Scorpid Reaver", min = 31, max = 32, rate = 12 },
                       { name = "Vile Stinger", min = 32, max = 32, rate = nil } }
    local lines = DT.DropperLines(droppers, function(name) return name == "Scorpid Reaver" and { looted = 16, got = 2 } or nil end)
    local text = table.concat(lines, "|")
    t:ok(lines[2]:find("Scorpid Terror (33-34): 25%", 1, true) and lines[2]:find("best chance", 1, true), "the best chance first, marked: " .. tostring(lines[2]))
    t:ok(text:find("Scorpid Reaver (31-32): 12%, your 2 of 16 (lowest level)", 1, true) ~= nil, "the lowest level marked, with your looting")
    t:ok(text:find("Vile Stinger (32): chance not known", 1, true) ~= nil, "a chance not known: last")
    t:eq(#DT.DropperLines(nil), 0, "none known: no lines")
end)

local sellerProbe   -- (made once)
ns:Register("test", "click: Flow Seller stands by the vendor window where its setting says (0.35.863), Close folds it; Seller overrides in Windows opens Flow Banker's overrides", function(t)
    local V = ns.vendor
    sellerProbe = sellerProbe or CreateFrame("Frame", nil, UIParent)
    local f = sellerProbe
    f:SetSize(10, 10)
    local spot = V.Place(f)
    local point, rel = f:GetPoint(1)
    if MerchantFrame then
        t:ok(rel == MerchantFrame and (spot == V.PlaceSetting() or spot == "beside"),
            "by the vendor window, where the setting says (" .. tostring(spot) .. ", " .. tostring(point) .. ")")
    else
        t:ok(point == "CENTER", "no vendor window: the middle of the screen")
    end
    f:Hide()
    local ok, items = pcall(ns.menu.RouteItems, ns.menu)
    local entry
    for _, it in ipairs(ok and items or {}) do if it.text == "Seller overrides" then entry = it end end
    t:ok(entry and entry.tip and entry.func, "Windows: Seller overrides, with what it is")
    if entry and ns.banker and ns.banker._Frame then
        local okC, err = pcall(entry.func)
        t:ok(okC, "its click runs" .. (okC and "" or (": " .. tostring(err))))
        local bf = ns.banker._Frame()
        t:ok(bf and bf:IsShown(), "Flow Banker opens on the overrides")
        if bf then bf:Hide() end
    end
end)

ns:Register("test", "press audit: an item that casts its own spell agrees; a press the game refused doesn't take the next key's cast", function(t)
    local Au = ns.audit
    local useOf = function(item) return item == "item:6450" and "First Aid" or nil end
    t:eq(Au.Judge({ icon = "item:6450", set = "item:6450" }, "First Aid", useOf), "ok", "Silk Bandage casts First Aid: it agrees")
    t:eq(Au.Judge({ icon = "Healing Touch", set = "Healing Touch", refused = "Not enough mana" }, "Wrath", useOf), "nothing", "refused, then Wrath from another key: nothing, not something else")
    t:eq(Au.Judge({ icon = "Healing Touch", set = "Healing Touch" }, "Wrath", useOf), "other", "not refused: still something else")
    t:eq(Au.Judge({ icon = "Healing Touch", set = "Healing Touch" }, "Healing Touch"), "ok", "as before without useOf")
    t:ok(Au.ItemUse(nil) == nil and Au.ItemUse("Regrowth") == nil, "not an item: no use spell")
end)

ns:Register("test", "Flow Look: one press targets and tags, unless a matching mob in sight is someone else's", function(t)
    local L = ns.look
    local one = { { name = "Saltstone" } }
    local ff = { spell = "Faerie Fire" }
    t:ok(L.KeyBody({ how = "look" }, one, ff):find("\n/cast [@target,harm,nodead] Faerie Fire", 1, true) ~= nil, "none of them someone else's: one press does both")
    t:ok(L.KeyBody({ how = "look", careful = true }, one, ff):find("\n/cast [@target,combat,harm,nodead] Faerie Fire", 1, true) ~= nil, "one in sight is someone else's: target first, then Flow checks (in a fight it can't: tagged)")
    t:ok(L.KeyBody({ how = "look" }, one, nil):find("/cast", 1, true) == nil, "no tag spell: target")
end)

ns:Register("test", "click card: a macro shows the spell it casts; drink: what the game says of each heal is in the diagnostics", function(t)
    local CH, E = ns.clickHint, ns.rotation
    t:eq(CH.MacroSpell("#showtooltip Healing Touch\n/cast [@mouseover,help,nodead][help,nodead][@player] Healing Touch"), "Healing Touch", "Flow's click macro: Healing Touch")
    t:eq(CH.MacroSpell("/cast Rejuvenation(Rank 5)"), "Rejuvenation", "a rank left out")
    t:eq(CH.MacroSpell("/use [@mouseover] Silk Bandage"), "Silk Bandage", "/use too")
    t:eq(CH.MacroSpell("/say hi"), nil, "a macro that casts nothing: none")
    local rows = CH.Rows({ { type = 2, actionID = 5, button = "BUTTON1", modifiers = 1 } }, { SHIFT = true },
        function() return { SHIFT = true } end, nil, nil, function() return { name = "F Healing Touch", spell = "Healing Touch", spellIcon = 136041 } end)
    t:ok(rows[1] and rows[1].text == "Healing Touch" and rows[1].icon == 136041, "the card: the macro's spell and its icon, not \"a macro\"")
    local state = E.UsableState("Healing Touch")
    t:ok(state == "can cast" or state == "not enough mana" or state == "can't cast" or state == "hidden" or state == "unknown", "what the game says of a heal: " .. tostring(state))
    t:ok(E:DrinkWhy({}):find("this session, looked", 1, true) ~= nil, "the drink line says what it saw this session")
end)

ns:Register("test", "planner: the step first now stays first unless another order is clearly quicker", function(t)
    local P = ns.planner
    local function goal(key, x) return { key = key, text = key, points = { { cont = 0, wx = x, wy = 0 } } } end
    local p = { cont = 0, wx = 0, wy = 0 }
    t:ok(P.KeepFirst(1000, 1100) and P.KeepFirst(1000, 1350), "a few yards (or 15% and 200 yd) shorter: the old first step stays")
    t:ok(not P.KeepFirst(1000, 1400), "clearly shorter: the new one goes first")
    t:ok(not P.KeepFirst(nil, 100), "nothing to compare: not kept")
    -- Behind you 100 yd, or ahead 120 yd: the one behind is a little shorter overall.
    local plan = P:Plan(p, { goal("behind", -100), goal("ahead", 120) }, { areaFirst = false })
    t:eq(plan and plan[1].goal.key, "behind", "with nothing first before: the shorter order")
    plan = P:Plan(p, { goal("behind", -100), goal("ahead", 120) }, { areaFirst = false, keep = "ahead" })
    t:eq(plan and plan[1].goal.key, "ahead", "the step first in the last plan stays first: 20 yd isn't worth turning the arrow")
    t:ok(P.steady and P.steady.kept and P.SteadyWords(P.steady):find("would save only 20 yd", 1, true) ~= nil,
        "the log says why: " .. tostring(P.SteadyWords(P.steady)))
    plan = P:Plan(p, { goal("behind", -100), goal("ahead", 3000) }, { areaFirst = false, keep = "ahead" })
    t:eq(plan and plan[1].goal.key, "behind", "a far step first is let go when the near one saves a lot")
    t:eq(P.firstAt, nil, "a kept step isn't recorded as one asked for")
    plan = P:Plan(p, { goal("behind", -100), goal("ahead", 120) }, { areaFirst = false, keep = "done already" })
    t:eq(plan and plan[1].goal.key, "behind", "the old step gone from the route: nothing to keep")
    P.steady = nil
end)

ns:Register("test", "flight paths: a flight master across the continent is never a step (Booty Bay to Searing Gorge)", function(t)
    local FP = ns.flightPaths
    local here = { map = 210, cont = 0, wx = -14300, wy = 450 }
    local bay = { name = "Flow Test Bay Rider", map = 210, x = 0.27, y = 0.77, cont = 0, wx = -14450, wy = 500 }
    local gorge = { name = "Flow Test Gorge Rider", map = 32, x = 0.35, y = 0.3, cont = 0, wx = -6500, wy = -1100 }
    local isle = { name = "Flow Test Isle Rider", map = 1, x = 0.5, y = 0.5, cont = 1, wx = -14400, wy = 500 }
    t:eq(FP.TooFar(bay, here), nil, "158 yd off: in reach")
    t:ok((FP.TooFar(gorge, here) or 0) > 7000, "Searing Gorge from Booty Bay: too far, with the yards")
    t:ok(FP.TooFar(isle, here) ~= nil, "another continent: too far")
    t:eq(FP.TooFar(gorge, nil), nil, "where you are isn't known: not judged")
    local goals = FP.Goals({ bay, gorge, isle }, {}, {}, here)
    t:eq(#goals, 1, "only the one in reach is a step")
    t:eq(goals[1] and goals[1].key, "flightpath:Flow Test Bay Rider", "the Booty Bay one")
    t:ok(FP.tooFar and #FP.tooFar == 2 and FP.tooFar[1]:find("Gorge Rider", 1, true) ~= nil, "the far ones are listed for the diagnostics")
    t:eq(#FP.Goals({ gorge }, { ["Flow Test Gorge Rider"] = true }, {}, here), 0, "a learned one isn't listed as too far either")
    t:eq(#FP.tooFar, 0, "(nothing listed)")
    t:ok(type(FP.Lines()[1]) == "string", "the diagnostics line builds")
end)

ns:Register("test", "travel: a flight the game says you can't take is never planned; the Grom'gol zeppelin to Undercity is a way", function(t)
    local N, T, C = ns.nav, ns.transit, ns.crossings
    -- What a flight map said: from Booty Bay, Undercity isn't reachable; Grom'gol is.
    local all = {}
    local no = N.LearnReach(all, "Flow Test Bay", { ["Flow Test Bay"] = true, ["Flow Test City"] = false, ["Flow Test Camp"] = true },
        { ["Flow Test City"] = { cont = 0 } })
    t:eq(no, 1, "one flight path you have that the game says you can't reach from here")
    t:eq(N.CanFly(all, "Flow Test Bay", "Flow Test City"), false, "Booty Bay to Undercity: the game said no")
    t:eq(N.CanFly(all, "Flow Test City", "Flow Test Bay"), false, "and the other way (read at Booty Bay)")
    t:eq(N.CanFly(all, "Flow Test Bay", "Flow Test Camp"), true, "Booty Bay to Grom'gol: yes")
    t:eq(N.CanFly(all, "Flow Test Camp", "Flow Test Far"), nil, "never told: not known (taken as before)")
    t:eq(table.concat(N.CantReach(all, "Flow Test Bay", { ["Flow Test City"] = {} }), ","), "Flow Test City", "for the log")
    -- N.FlightSeconds (saved data restored). (0.35.943: it goes by the routes the flight maps showed,
    -- FlightNet.lua FN.Shown, not by this mark: "reachable" turned out to mean "the flight path is yours".)
    local savedReach, savedFlights, savedRoutes = ns.db.flightReach, ns.db.flights, ns.db.flightRoutes
    local okRun, err = pcall(function()
        ns.db.flights = { ["Flow Test Bay"] = { cont = 0, wx = -14450, wy = 500 }, ["Flow Test City"] = { cont = 0, wx = 1570, wy = 270 } }
        ns.db.flightReach = {}
        -- (0.35.767) Nothing said yet, and no flight path of yours in between: no flight guessed.
        t:eq(N.FlightSeconds("Flow Test Bay", "Flow Test City"), nil, "15,000 yd and nothing between: no flight guessed (Booty Bay to The Sepulcher)")
        ns.db.flightReach = { ["Flow Test Bay"] = { ["Flow Test City"] = true } }
        t:eq(N.FlightSeconds("Flow Test Bay", "Flow Test City"), nil, "marked reachable on the flight map: still no flight (the mark says the path is yours)")
        ns.db.flightRoutes = { ["Flow Test Bay"] = { ["Flow Test City"] = { "Flow Test Bay", "Flow Test City" } } }
        t:ok(N.FlightSeconds("Flow Test Bay", "Flow Test City") ~= nil, "the flight map showed a route: a flight, however far")
        ns.db.flightRoutes = { ["Flow Test Bay"] = { ["Flow Test Camp"] = { "Flow Test Bay", "Flow Test Camp" } } }
        t:eq(N.FlightSeconds("Flow Test Bay", "Flow Test City"), nil, "its flight map showed routes, none to there: no flight")
    end)
    ns.db.flightReach, ns.db.flights, ns.db.flightRoutes = savedReach, savedFlights, savedRoutes
    -- Groups of joined flight paths: a chain of short hops joins; a gap doesn't; a flight you took does.
    local known = { A = { cont = 0, wx = 0, wy = 0 }, B = { cont = 0, wx = 4000, wy = 0 }, C = { cont = 0, wx = 8000, wy = 0 },
                    D = { cont = 0, wx = 20000, wy = 0 }, E = { cont = 1, wx = 100, wy = 0 } }
    local g = N.FlightGroups(known, 6000)
    t:ok(g.A == g.C, "A to C by B: joined")
    t:ok(g.A ~= g.D, "D, 12,000 yd past C: not joined")
    t:ok(g.A ~= g.E, "another continent: never")
    g = N.FlightGroups(known, 6000, function(a, b) return (a == "C" and b == "D") or (a == "D" and b == "C") end)
    t:ok(g.A == g.D, "a flight you've taken (C to D) joins them")
    t:ok(okRun, "ran: " .. tostring(err))
    -- The zeppelin as a way: from Stranglethorn to a step by Undercity, no flight paths.
    local docks, rides = T.ShuttleWays({ { key = "test", how = "zeppelin", sec = 240,
        a = { name = "Grom'gol", cont = 0, wx = -12400, wy = 150 }, b = { name = "Undercity", cont = 0, wx = 1800, wy = 250 } } })
    t:eq(#docks, 2, "its two towers are places")
    t:eq(#rides, 2, "a ride each way")
    local p, pt = { cont = 0, wx = -12000, wy = 0 }, { cont = 0, wx = 1700, wy = 300 }
    local way = T.Plan(p, pt, docks, 7, function() return nil end, nil, nil, rides)
    t:ok(way and way.kind == "ride", "the zeppelin beats walking the continent: " .. tostring(way and way.kind))
    t:ok(way and way.from == "Grom'gol" and way.to == "Undercity" and way.dock == "@ride:test:a", "from Grom'gol to Undercity, the arrow to its tower")
    t:eq(T.Text(way, 400), "400 yd to the zeppelin at Grom'gol: ride to Undercity", "the arrow's line")
    t:eq(T.Text(way, 5), "Take the zeppelin to Undercity", "at the tower")
    t:ok(T.Say(way):find("zeppelin from Grom'gol to Undercity", 1, true) ~= nil, "in words: " .. tostring(T.Say(way)))
    t:eq(T.Plan(p, { cont = 0, wx = -11900, wy = 0 }, docks, 7, function() return nil end, nil, nil, rides), nil, "a step close by: walk")
    -- The planner's trip costs know it too.
    local D = T.Hubs(docks, 7, function() return nil end, {}, rides)
    t:eq(D[1][2], 240, "tower to tower: the ride")
    -- Crossings: a zeppelin that stays on one continent is never a step to another.
    local list = { { key = "gromgol-uc", cr = { a = { name = "Grom'gol" }, b = { name = "Undercity" } },
        a = { cont = 0, wx = -12400, wy = 150 }, b = { cont = 0, wx = 1800, wy = 250 } } }
    t:eq(C.Best(list, { cont = 0, wx = -12000, wy = 0 }, { { cont = 1, wx = 0, wy = 0 } }), nil, "not a crossing to Kalimdor")
    t:ok(ns:Get("crossing", "gromgol-uc") ~= nil, "Grom'gol to Undercity is registered with the other crossings")
    if UnitFactionGroup and UnitFactionGroup("player") == "Horde" then
        local d2 = T.Shuttles()
        t:ok(#d2 >= 2, "a Horde character has its towers in the travel planner")
    end
end)

ns:Register("test", "Flow Improvements: a spell red at the trainer for its talent says so; a crate's list on one tooltip line is read", function(t)
    local T, CR = ns.trainerAdvice, ns.crates
    local nodes = { { name = "Insect Swarm", rank = 0 }, { name = "Nature's Grasp", rank = 1 } }
    t:eq(T.TalentState("Insect Swarm", nodes), "untaken", "a talent you haven't taken")
    t:eq(T.TalentState("Nature's Grasp", nodes), "taken", "one you have")
    t:eq(T.TalentState("Wrath", nodes), nil, "not a talent")
    local w = T.WaitsFor(nil, {}, "unavailable", 30, 32, "untaken")
    t:ok(w and w:find("its talent", 1, true) ~= nil, "Insect Swarm: after you take its talent: " .. tostring(w))
    w = T.WaitsFor(nil, {}, "unavailable", 30, 32, nil)
    t:ok(w and w:find("something first", 1, true) == nil and w:find("a talent or a quest", 1, true) ~= nil, "otherwise it says what it may be: " .. tostring(w))
    -- The crate's words, as the game gives them: one line with breaks in it.
    local b = CR.Bundles({ { left = "Use: Fill the crate with any bundle from the following \r\n- 10 Stranglekelp\r\n- 10 Bruiseweed\r\n- 10 Kingsblood" } })
    t:eq(#b, 3, "three bundles from one line")
    t:ok(b[1] and b[1].n == 10 and b[1].name == "Stranglekelp", "10 Stranglekelp")
    t:ok(b[3] and b[3].name == "Kingsblood", "the last one too, without the line break")
    b = CR.Bundles({ { left = "Fill the crate with any bundle from the following" }, { left = "- 20 Peacebloom" } })
    t:ok(#b == 1 and b[1].name == "Peacebloom", "one bundle a line, as before")
end)

ns:Register("test", "route: the Grom'gol zeppelin is a step at its tower while it's the way to your next step", function(t)
    local C = ns.crossings
    local key, side = C.RideOf("@ride:gromgol-uc:a")
    t:ok(key == "gromgol-uc" and side == "a", "the travel planner's tower name: the crossing and the end you board at")
    t:eq(C.RideOf("Booty Bay, Stranglethorn"), nil, "a flight master isn't a tower")
    local cr = ns:Get("crossing", "gromgol-uc")
    t:ok(cr ~= nil, "registered")
    local g = C.RideGoal("gromgol-uc", cr, cr.a, cr.b, { cont = 0, wx = -12400, wy = 150 }, { key = "1:done", text = "Turn in: Mura Runetotem" })
    t:eq(g.text, "Zeppelin to Undercity", "the step's words")
    t:eq(g.key, "ride:gromgol-uc", "its key")
    t:ok(g.points[1].wx == -12400 and g.points[1].map == 1434 and math.abs(g.points[1].x - 0.316) < 0.001, "at the tower, on Stranglethorn's map")
    t:ok(g.details[2]:find("Mura Runetotem", 1, true) ~= nil, "it says which step it's for")
    t:eq(g.forStep, "1:done", "and keeps its key")
    g = C.RideGoal("gromgol-uc", cr, cr.b, cr.a, { cont = 0, wx = 1800, wy = 250 }, nil)
    t:eq(g.text, "Zeppelin to Grom'gol", "the other way: to Grom'gol")
    t:eq(C.RideStep(nil), nil, "nowhere known: no step")
end)

ns:Register("test", "route: the zeppelin's step comes before the step it's the way to", function(t)
    local N, C, P = ns.nav, ns.crossings, ns.planner
    local cr = ns:Get("crossing", "gromgol-uc")
    local ride = C.RideGoal("gromgol-uc", cr, cr.a, cr.b, { cont = 0, wx = 600, wy = 0 }, { key = "far:done", text = "Turn in: Mura Runetotem" })
    t:eq(ride.before, "far:done", "it says which step waits for it")
    ride.points = { { cont = 0, wx = 600, wy = 0 } }
    local shared = { "other" }
    local far = { key = "far:done", text = "far", deps = shared, points = { { cont = 0, wx = 100, wy = 0 } } }
    local near = { key = "near", text = "near", points = { { cont = 0, wx = 50, wy = 0 } } }
    t:eq(N.ApplyBefore({ far, ride, near }), 1, "one step now waits")
    t:ok(far.deps[1] == "other" and far.deps[2] == "ride:gromgol-uc", "its own deps kept, the ride's added")
    t:eq(#shared, 1, "in a new table: the source's own isn't changed")
    N.ApplyBefore({ far, ride })
    t:eq(#far.deps, 2, "not added twice")
    -- The planner: the far step (here placed close, as the ride makes it) only after the tower.
    far.deps = nil
    N.ApplyBefore({ far, ride, near })
    local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { far, ride, near }, { areaFirst = false })
    local at = {}
    for i, e in ipairs(plan or {}) do at[e.goal.key] = i end
    t:ok(at["ride:gromgol-uc"] and at["far:done"] and at["ride:gromgol-uc"] < at["far:done"], "the tower before the step it's for")
    t:ok(at["near"] and at["near"] < at["ride:gromgol-uc"], "what's on the way first")
end)

ns:Register("test", "tests: a developer install runs them at a reload once a version, again after a failure or when asked", function(t)
    local Due = ns.tests.Due
    t:ok(Due(nil, "0.35.770"), "never run: run")
    t:ok(Due({ version = "0.35.769", failed = 0 }, "0.35.770"), "a new version: run")
    t:ok(not Due({ version = "0.35.770", failed = 0 }, "0.35.770"), "this version passed: not again")
    t:ok(Due({ version = "0.35.770", failed = 2 }, "0.35.770"), "it had failures: again")
    t:ok(Due({ version = "0.35.770", failed = 0 }, "0.35.770", true), "/flow test reload: again")
    t:ok(type(ns.tests.Version()) == "string", "the version is read: " .. tostring(ns.tests.Version()))
end)

ns:Register("test", "diagnostics: how long loading took, part by part", function(t)
    local D = ns.diag
    local line = D.LoadLine({ start = 1000, files = 1400, saved = 3600, setup = 3700, world = 5000 }, 7595)
    t:ok(line:find("files 400 ms", 1, true) and line:find("saved data 2200 ms", 1, true) and line:find("setting up 100 ms", 1, true), "each part: " .. line)
    t:ok(line:find("7595 items", 1, true) ~= nil, "with how many prices are kept")
    t:ok(D.LoadLine(nil):find("not measured", 1, true) ~= nil, "nothing measured: says so")
    t:ok(ns.loadClock and ns.loadClock.start and ns.loadClock.files and ns.loadClock.files >= ns.loadClock.start, "this session's files were timed")
end)

ns:Register("test", "prices: the history is slimmed, old copies merged, and it moves out of Flow's saved data", function(t)
    local AH = ns.auction
    -- Slim: the old `looks` start the history, then go.
    local e = AH.Slim({ price = 300, at = 9000, looks = { { price = 300, at = 9000 }, { price = 200, at = 2000 } } })
    t:ok(e.looks == nil and e.h and #e.h == 4 and e.h[1] == 2000, "looks into h, oldest first, then gone")
    -- Trim: a long history thinned to the cap, still reaching back.
    local long = {}
    for i = 1, 100 do long[#long + 1] = i * 1000; long[#long + 1] = i end
    local trimmed = AH.Trim(long, 32)
    t:ok(#trimmed / 2 <= 32 and trimmed[1] == 1000 and trimmed[#trimmed] == 100, "at most 32 points, first and last kept")
    -- Merge: two copies of one item (the realm's old name and "-Horde").
    local old = { price = 100, at = 5000, h = { 1000, 90, 5000, 100 } }
    local new = { price = 150, at = 90000, h = { 60000, 140, 90000, 150 }, f = { 90000, 150 }, qty = 4, auctions = 2, qtyAt = 90000 }
    local m = AH.MergeEntry(old, new)
    t:ok(m.price == 150 and m.at == 90000, "the newer price stands")
    t:ok(#m.h == 8 and m.h[1] == 1000 and m.h[7] == 90000, "both histories, by time")
    t:ok(m.f and m.qty == 4, "what only one had is kept")
    -- Fold: every store of your faction under the realm the game names now; others' left as they were.
    local dest = { ["-Horde"] = { [2589] = { price = 120, at = 80000, h = { 80000, 120 } } } }
    local from = { ["Old Realm-Horde"] = { [2589] = { price = 99, at = 1000, looks = { { price = 99, at = 1000 } } }, [2447] = { price = 5, at = 1000 } },
                   ["Old Realm-Alliance"] = { [2447] = { price = 7, at = 1000 } } }
    local n = AH.Fold(dest, from, "-Horde", "Horde")
    t:eq(n, 3, "three entries moved")
    t:ok(dest["-Horde"][2589].price == 120 and #dest["-Horde"][2589].h == 4, "Linen Cloth: one entry, both histories")
    t:ok(dest["-Horde"][2447] and dest["Old Realm-Alliance"] and dest["Old Realm-Alliance"][2447].price == 7, "the other faction's kept apart")
    t:eq(next(from), nil, "what it came from is emptied")
    -- The latest price is read without the history.
    t:ok(type(AH.RealmKey()) == "string" and AH.RealmKey():find("-", 1, true) ~= nil, "a realm key: " .. tostring(AH.RealmKey()))
    t:ok(type(AH:Known()) == "number", "how many prices: " .. tostring(AH:Known()))
    t:eq(AH.Entry(nil), nil, "no item: nothing")
end)

ns:Register("test", "prices: the diagnostics say where the history is", function(t)
    local line = ns.auction.HistoryLine()
    t:ok(line:find("the latest for", 1, true) ~= nil and line:find("history", 1, true) ~= nil, line)
end)

ns:Register("test", "zones: in a zone you didn't tick, your own quests' steps and errands are done while you're there; new quests aren't", function(t)
    local N = ns.nav
    local zoneOf = function(map) return map end
    local function g(key, map, extra)
        local s = { key = key, points = { { map = map } } }
        for k, v in pairs(extra or {}) do s[k] = v end
        return s
    end
    -- Ticked: zone 1 (Kalimdor). You stand in zone 9 (Tirisfal, not ticked).
    local list = { g("10:1", 1), g("20:done", 9), g("pickup:30", 9), g("sell:vendor", 9), g("40:1", 7), g("50:1", 9, { levelsAbove = 5 }) }
    local here, away = N.AreaSplit(list, { [1] = true }, nil, zoneOf, 9)
    t:ok(here and here["10:1"], "a ticked zone's step holds you, as before")
    t:ok(here["20:done"] and not away["20:done"], "a hand-in in the zone you're in: done while you're there (the Undercity)")
    t:ok(away["pickup:30"], "a quest to pick up there still waits: an unticked zone means no new quests")
    t:ok(not away["sell:vendor"] and not here["sell:vendor"], "an errand there doesn't wait")
    t:ok(away["40:1"], "a step in another unticked zone still waits")
    t:ok(not here["50:1"], "a quest far above you doesn't hold you, even here")
    -- Without the zone you're in (as it was).
    local _, away2 = N.AreaSplit(list, { [1] = true }, nil, zoneOf)
    t:ok(away2["20:done"], "without it: after your zones, as before")
end)

ns:Register("test", "route: a broken promise is caught, given a theme and counted; a zeppelin's step is held once you land", function(t)
    local RW, C = ns.routeWatch, ns.crossings
    -- On the way: a turn-in by the road to the Undercity isn't a broken promise.
    t:ok(RW.OnTheWay(200, 900, 1000), "200 yd off, 900 on to the old step, 1000 to it: on the way")
    t:ok(not RW.OnTheWay(300, 15000, 400), "the zeppelin to Orgrimmar, 15,000 yd past a step 400 yd off: not on the way")
    -- Broken: you went for it (yards or time), it's still to do, not on the way, not your pick.
    t:ok(RW.Broken({ progress = 14700, elapsed = 400, onRoute = true }), "a zeppelin's worth nearer, still to do: broken")
    t:ok(not RW.Broken({ progress = 14700, elapsed = 400, onRoute = false }), "done (off the route): kept")
    t:ok(not RW.Broken({ progress = 14700, elapsed = 400, onRoute = true, picked = true }), "you picked another: kept")
    t:ok(not RW.Broken({ progress = 40, elapsed = 20, onRoute = true }), "barely set off: nothing promised yet")
    t:ok(RW.Broken({ progress = 120, elapsed = 200, onRoute = true }), "a long way round, slowly nearer: broken")
    -- Themes: the kind of rule that took over.
    t:eq(RW.Theme({ newKey = "cross:1" }), "crossing", "the zeppelin to Orgrimmar: a crossing")
    t:eq(RW.Theme({ newKey = "1:done", forcedBy = "urgent" }), "urgent", "full bags")
    t:eq(RW.Theme({ newKey = "1:done", forcedBy = "zeppelin" }), "hold", "held for another step")
    t:eq(RW.Theme({ newKey = "1:done", oldAway = "after your zones" }), "zone", "the zone rule")
    t:eq(RW.Theme({ newKey = "1:done", newText = "Turn in: X", added = { "Turn in: X" } }), "came", "a step that just came in")
    t:eq(RW.Theme({ newKey = "1:done", steadyWon = true }), "cost", "a clearly shorter order")
    t:eq(RW.Theme({ newKey = "1:done" }), "other", "otherwise: not known")
    -- Counted for good, the latest kept.
    local rec = {}
    RW.KeepPromise(rec, { t = 1, theme = "crossing" }, 2)
    RW.KeepPromise(rec, { t = 2, theme = "crossing" }, 2)
    RW.KeepPromise(rec, { t = 3, theme = "zone" }, 2)
    t:ok(rec.themes.crossing.n == 2 and rec.themes.zone.n == 1 and #rec.recent == 2 and rec.recent[1].t == 2, "themes counted, the last few kept")
    local line = RW.PromiseLine({ t = 0, theme = "crossing", fromText = "Accept: Going, Going, Guano!", toText = "Zeppelin to Orgrimmar", progress = 14700, elapsed = 400, left = 380 })
    t:ok(line:find("[crossing] turned from Accept: Going, Going, Guano! (14700 yd nearer in 400s, 380 yd left) to Zeppelin to Orgrimmar", 1, true) ~= nil, line)
    t:ok(type(RW.PromiseLines()[1]) == "string", "the diagnostics section builds")
    -- The zeppelin: board at one tower, land at the other: the step it was for is held.
    local ride = { key = "gromgol-uc", forStep = "x", board = { cont = 0, wx = -12400, wy = 150 }, land = { cont = 0, wx = 1800, wy = 250 } }
    t:eq(C.RideState(ride, { cont = 0, wx = -12380, wy = 150 }, 100), "boarded", "at the Grom'gol tower: boarded")
    ride.boardedAt = 100
    t:eq(C.RideState(ride, { cont = 0, wx = 1850, wy = 260 }, 400), "landed", "at the Undercity tower within the ride's time: landed")
    t:eq(C.RideState(ride, { cont = 0, wx = 1850, wy = 260 }, 100 + C.RIDE_MAX + 1), nil, "long after: not this ride")
    t:eq(C.NearestTo({ { key = "a", points = { { cont = 1, wx = 0, wy = 0 } } }, { key = "b", points = { { cont = 1, wx = 50, wy = 0 } } } }, { cont = 1, wx = 40, wy = 0 }), "b", "the step nearest the landing")
end)

ns:Register("test", "hearthstone: passing through a city (a hand-in, a dungeon's quest) isn't questing from it", function(t)
    local H = ns.hearth
    local inn = "the Undercity's inn"
    local dist = function(i, pt) return i == inn and pt.d or nil end
    local goals = {
        { key = "1102:1", points = { { d = 400 } } },                         -- a quest with an objective round the inn
        { key = "2962:1", points = { { d = 300 } }, blockedBy = "inside a dungeon" },   -- Going, Going, Guano!: inside Razorfen Downs
        { key = "5000:done", points = { { d = 50 } } },                       -- a hand-in by the inn
        { key = "6000:1", points = { { d = 6000 } } },                        -- Alterac, far off
    }
    t:ok(H.QuestingNear(goals, 1102, inn, dist), "an objective round the inn: questing from here")
    t:ok(not H.QuestingNear(goals, 2962, inn, dist), "a dungeon's quest: passing through")
    t:ok(not H.QuestingNear(goals, 5000, inn, dist), "a hand-in: passing through")
    t:ok(not H.QuestingNear(goals, 6000, inn, dist), "objectives far off: passing through")
    -- Accepted by an inn: only such a quest counts.
    local was = ns.db.hearth.accepted
    ns.db.hearth.accepted = { uc = { [2962] = true, [5000] = true } }
    t:ok(not H.AcceptedAt("uc", function(id) return H.QuestingNear(goals, id, inn, dist) end), "took only a dungeon's quest and a hand-in here: no hearthstone step")
    ns.db.hearth.accepted.uc[1102] = true
    t:ok(H.AcceptedAt("uc", function(id) return H.QuestingNear(goals, id, inn, dist) end), "and one to quest round it: there is")
    ns.db.hearth.accepted = was
    -- Steps far from the inn don't count for it.
    local n = H.Nearer({ { key = "6000:1", points = { { d = 6000 } } }, { key = "1102:1", points = { { d = 400 } } } }, inn, "home", dist)
    t:ok(n.here == 1 and n.home == 0, "Alterac from the Undercity: not round it")
    t:eq(H.AcceptedId(nil, 2962), 2962, "the quest's number from the event")
    t:eq(H.AcceptedId(2962), 2962, "or as its only word")
end)

-- (What a city's inn takes, weighed against your home: Tests/HearthWhere.lua, the case of 0.35.777.)
ns:Register("test", "hearthstone: any inn once a visit", function(t)
    local H = ns.hearth
    -- Once a visit.
    t:eq(H.ZonesSig({ [1413] = true, [1411] = true, [9] = false }), "1411,1413", "the ticked zones as one word")
    t:ok(H.PassedUp({ uc = "1411,1413" }, "uc", "1411,1413"), "passed up, zones the same: not again")
    t:ok(not H.PassedUp({ uc = "1411,1413" }, "uc", "1411"), "zones changed: offered again")
    t:ok(not H.PassedUp(nil, "uc", "x"), "never passed up: offered")
end)

ns:Register("test", "cities: class quests on the route, a chain's or profession's only while you're there anyway, the rest off", function(t)
    local N = ns.nav
    t:eq(N.QuestKind({ requiredClasses = 1024 }), "class", "for one class: a class quest")
    t:eq(N.QuestKind({ preQuestSingle = { 10 } }), "chain", "after another: a chain's next part")
    t:eq(N.QuestKind({ breadcrumbForQuestId = 99 }), "breadcrumb", "points at another: a breadcrumb")
    t:eq(N.QuestKind({ requiredSkill = { 182, 100 } }), "profession", "needs a skill: a profession's")
    t:eq(N.QuestKind({}), "plain", "the rest: plain")
    local isCity = function(z) return z == 1458 end
    local zoneOf = function(g) return g.zone end
    -- (0.35.789) The chain's next part leads into Hillsbrad (1424), one of your zones.
    local mine = function(z) return z == 1424 end
    local leads = function(g) return g.key == "pickup:2" and { [1424] = true } or {} end
    local function pick(id, kind, extra)
        local g = { key = "pickup:" .. id, zone = 1458, questKind = kind, text = "Accept: " .. id }
        for k, v in pairs(extra or {}) do g[k] = v end
        return g
    end
    -- No reason to be in the Undercity: none of its quests to pick up.
    local list = { pick(2, "chain"), pick(3, "plain"), pick(4, "profession"), { key = "5:1", zone = 1411 } }
    local kept, out = N.CityRiders(list, isCity, zoneOf)
    local has = {}
    for _, g in ipairs(kept) do has[g.key] = g end
    t:ok(not has["pickup:2"] and not has["pickup:3"] and not has["pickup:4"] and has["5:1"], "no reason to be there: none of them")
    t:eq(out, 3, "three left out")
    -- A class quest there: on the route, and it's a reason to be there, so the chain's and the
    -- profession's ride along (0.35.783: the test had them left out, against the rule it checks).
    list = { pick(1, "class"), pick(2, "chain"), pick(3, "plain"), pick(4, "profession"), { key = "5:1", zone = 1411 } }
    kept, out = N.CityRiders(list, isCity, zoneOf, mine, leads)
    has = {}
    for _, g in ipairs(kept) do has[g.key] = g end
    t:ok(has["pickup:1"] and has["pickup:2"] and has["pickup:4"] and not has["pickup:3"], "a class quest there: riders join it, the plain one doesn't")
    t:eq(out, 1, "one left out")
    t:ok(has["pickup:1"].text:find("(class quest)", 1, true) ~= nil, "it says why")
    -- A hand-in there: the chain's and the profession's ride along; the plain one still doesn't.
    list = { pick(2, "chain"), pick(3, "plain"), pick(4, "profession"), { key = "6:done", zone = 1458, text = "Turn in: 6" } }
    kept = N.CityRiders(list, isCity, zoneOf, mine, leads)
    has = {}
    for _, g in ipairs(kept) do has[g.key] = g end
    t:ok(has["pickup:2"] and has["pickup:4"] and not has["pickup:3"], "a hand-in takes you there: riders join")
    t:ok(has["pickup:2"].text:find("(while you're here)", 1, true) ~= nil, "and say so")
    kept = N.CityRiders(list, isCity, zoneOf, mine, leads)
    t:eq(select(2, kept[1].text:gsub("while you're here", "")), 1, "said once, however often it's looked at")
    -- A dungeon run's pickup is the run's, not a city rider.
    kept, out = N.CityRiders({ pick(7, "plain", { provider = "dungeon" }) }, isCity, zoneOf)
    t:ok(#kept == 1 and out == 0, "a dungeon run's pickup stays")
end)

ns:Register("test", "map: a zone's mark on a continent's map lets the click through to the zone, and keeps its tooltip", function(t)
    local M = ns.mapOverlay or ns.mapOver
    t:ok(M and type(M.ClickThrough) == "function", "the helper is there")
    if not (M and M.ClickThrough) then return end
    local f = CreateFrame("Button", nil, UIParent)
    local how = M.ClickThrough(f)
    t:ok(how == "clicks off, hover kept" or how == "clicks passed on" or how == "no mouse at all", "a way this client has: " .. tostring(how))
    if how == "clicks off, hover kept" and f.IsMouseClickEnabled then t:ok(not f:IsMouseClickEnabled() and f:IsMouseMotionEnabled(), "no clicks, hover kept") end
    f:Hide()
end)

ns:Register("test", "quests: what the quest gave you, lying in your bank, comes out first and its steps wait for that (Arikara's Incendia Powder)", function(t)
    local Q = ns.quests
    t:ok(type(Q.BankSourceItems) == "function" and type(Q.WaitForBank) == "function", "the helpers are there")
    if not (Q.BankSourceItems and Q.WaitForBank) then return end
    -- The thing the quest gives you counts while an objective is still to do (Questie's sourceItemId).
    local raw = { sourceItemId = 12785 }
    t:eq(#Q.BankSourceItems(raw, 2), 1, "Arikara: the powder it gave you, with two objectives left")
    t:eq(Q.BankSourceItems(raw, 2)[1], 12785, "the powder")
    t:eq(#Q.BankSourceItems(raw, 0), 0, "every objective done: not asked for again (it's often used up)")
    -- Listed once, with the quest's own needed-first things.
    local both = Q.BankSourceItems({ sourceItemId = 5, requiredSourceItems = { 5, 6 } }, 1)
    t:eq(#both, 2, "a thing in both lists counts once")
    t:eq(#Q.BankSourceItems({ requiredSourceItems = { 6 } }, 0), 1, "a needed-first thing as before, objectives or not")
    t:eq(#Q.BankSourceItems(nil, 1), 0, "no quest data: nothing")
    -- The quest's objective steps wait for the bank step; the bank step, the hand-in, another quest's step don't.
    local goals = {
        { key = "1:1" }, { key = "1:2", deps = { "x" } }, { key = "1:wp" }, { key = "1:giver:Ana" },
        { key = "1:bank" }, { key = "1:done" }, { key = "1:item:7" }, { key = "12:1" }, { key = "pickup:1" },
    }
    t:eq(Q.WaitForBank(goals, 1, "1:", "1:bank"), 4, "four steps now wait")
    local function waits(g) for _, d in ipairs(g.deps or {}) do if d == "1:bank" then return true end end return false end
    t:ok(waits(goals[1]) and waits(goals[2]) and waits(goals[3]) and waits(goals[4]), "objectives, the marker step and its people wait")
    t:eq(goals[2].deps[1], "x", "what it waited for still stands")
    t:ok(not waits(goals[5]) and not waits(goals[6]) and not waits(goals[7]), "not the bank step, the hand-in or a need from elsewhere")
    t:ok(not waits(goals[8]) and not waits(goals[9]), "not another quest's step (12:1 isn't 1:), nor a pickup")
    t:eq(Q.WaitForBank(goals, 1, "1:", "1:bank"), 0, "asked twice: no second copy")
    t:eq(Q.WaitForBank(goals, 6, "1:", "1:bank"), 0, "only this quest's steps (from where they start)")
end)

ns:Register("test", "travel: a flight is weighed against the walk by the gates, not the straight line over the mountains (Zoram'gar to The Den)", function(t)
    local N, T = ns.nav, ns.transit
    t:ok(type(N.GateWalk) == "function", "the helper is there")
    if not (N.GateWalk and T and T.Plan) then return end
    t:eq(N.GateWalk(1299, { yards = 9940, points = { {} } }), 9940, "by the gates: the long way round counts")
    t:eq(N.GateWalk(1299, nil), 1299, "no gate between: the straight line")
    -- (0.35.814) Out of a walled place Flow knows no way out of: the long way round, as the planner counts it.
    -- From the top of Thunder Bluff (only ever flown in and out of) to Desolace, 1,840 yd straight: the
    -- flight to Shadowprey (~6 min) lost to a 4-minute "walk" over the mesa and the mountains.
    local G = ns.gates
    t:eq(N.GateWalk(1840, { unknown = true, points = {} }), G.UnknownWalk(1840), "no way known: the long way round, as the planner counts it")
    t:ok(G.UnknownWalk(1840) / 7 > 371 * 1.25, "and the flight (371 s) is well under 80% of that walk")
    t:eq(N.GateWalk(G.UnknownWalk(1840), nil), G.UnknownWalk(1840), "a walk already counted stays as it is")
    t:eq(N.GateWalk(1299, { yards = 900, points = { {} } }), 1299, "never shorter than the straight line")
    -- At Zoram'gar Outpost, The Den in northern Stonetalon: Ashenvale and Stonetalon meet by no gate you've
    -- walked, so on foot it's by the Barrens (about 9,900 yd). Flying to Sun Rock Retreat (by the Crossroads,
    -- about 6.5 minutes) and walking on 1,850 yd is much quicker.
    local you = { cont = 1, wx = 3370, wy = 990 }
    local den = { cont = 1, wx = 2546.8, wy = 1998.1 }
    local places = { { name = "Zoram'gar", cont = 1, wx = 3374.7, wy = 997.0 }, { name = "Sun Rock", cont = 1, wx = 966.6, wy = 1040.3 } }
    local function sec(a, b) if (a == "Zoram'gar" and b == "Sun Rock") or (a == "Sun Rock" and b == "Zoram'gar") then return 391 end end
    local speed = 9.8
    local way = T.Plan(you, den, places, speed, sec, N.GateWalk(1299, { yards = 9940, points = { {} } }))
    t:ok(way and way.kind == "fly" and way.from == "Zoram'gar" and way.to == "Sun Rock", "by the gates: fly Zoram'gar to Sun Rock (" .. tostring(way and way.kind) .. ")")
    t:eq(T.Plan(you, den, places, speed, sec, 1299), nil, "priced as the straight line, walking won: the bug")
end)

ns:Register("test", "arrow: the gate walk and the hearthstone's walk are two functions; an error the arrow's ticker catches goes on the problems list", function(t)
    local N, PR = ns.nav, ns.problems
    -- 0.35.785 named the gate walk N.WalkYards, which TravelIcon.lua already had (the hearthstone's walk, from a
    -- step): the later file won, and the arrow's call errored at every update, so the arrow stopped.
    t:ok(type(N.GateWalk) == "function" and type(N.WalkYards) == "function" and N.GateWalk ~= N.WalkYards, "two functions")
    local ok, yd = pcall(N.GateWalk, 1299, { yards = 9940, points = { {} } })
    t:ok(ok and yd == 9940, "the arrow's call works: " .. tostring(yd))
    t:eq(N.LongerWalk(500, 800), 800, "the hearthstone's walk still takes the longer path")
    -- An error caught by Flow's own pcall is a problem like any other.
    t:ok(type(PR.Caught) == "function", "the helper is there")
    if not (PR.Caught and ns.db.diag) then return end
    local saved = ns.db.diag.problems
    ns.db.diag.problems = {}
    local e = PR.Caught("Interface/AddOns/Flow/Modules/Nav/TravelIcon.lua:94: attempt to index local 'pt' (a number value)")
    t:ok(e and e.kind == "lua error" and e.where == "Modules/Nav/TravelIcon.lua:94", "noted with its file and line: " .. tostring(e and e.where))
    t:eq(e and e.text, "attempt to index local 'pt' (a number value)", "and what happened")
    PR.Caught("Interface/AddOns/Flow/Modules/Nav/TravelIcon.lua:94: attempt to index local 'pt' (a number value)")
    t:eq(#ns.db.diag.problems, 1, "the same error again: counted, not listed twice")
    t:eq(PR.Caught("some other add-on's error"), nil, "not in a Flow file: not Flow's problem")
    ns.db.diag.problems = saved
end)

ns:Register("test", "travel: walking to a flight master and on from it isn't a way of its own: the flight is weighed against the real walk", function(t)
    local T = ns.transit
    t:ok(type(T.ShortestNotOnFoot) == "function", "the helper is there")
    if not T.ShortestNotOnFoot then return end
    -- At the Zoram'gar flight master: on from it straight over the mountains 1,300 yd (130 s), a flight to Sun Rock
    -- 110 s and on 190 s. All walking, the straight legs came out quickest, so the flight was never weighed.
    local ways = {
        { a = T.YOU, b = T.STEP, kind = "walk", sec = 1014 },
        { a = T.YOU, b = "Zoram'gar", kind = "walk", sec = 1 },
        { a = "Zoram'gar", b = T.STEP, kind = "walk", sec = 130 },
        { a = "Zoram'gar", b = "Sun Rock", kind = "fly", sec = 110 },
        { a = "Sun Rock", b = T.STEP, kind = "walk", sec = 190 },
    }
    local plain = T.Shortest(ways, T.YOU, T.STEP)
    t:eq(plain, 131, "the old way: all walking, 131 s (the bug)")
    local total, path = T.ShortestNotOnFoot(ways)
    t:eq(total, 301, "the quickest way with a flight in it")
    t:ok(path and #path == 3 and path[2].kind == "fly" and path[2].b == "Sun Rock", "walk to Zoram'gar, fly to Sun Rock, walk on")
    t:eq(T.ShortestNotOnFoot({ { a = T.YOU, b = T.STEP, kind = "walk", sec = 5 } }), nil, "nothing but walking: none")
    -- And in T.Plan, with the walk by the gates (9,940 yd at 9.8 yd/s, 1014 s): fly, at 30% of it.
    local you = { cont = 1, wx = 3374, wy = 996 }
    local den = { cont = 1, wx = 2546.8, wy = 1998.1 }
    local places = { { name = "Zoram'gar", cont = 1, wx = 3374.7, wy = 997.0 }, { name = "Sun Rock", cont = 1, wx = 966.6, wy = 1040.3 } }
    local function sec(a, b) if (a == "Zoram'gar" and b == "Sun Rock") or (a == "Sun Rock" and b == "Zoram'gar") then return 110 end end
    local way = T.Plan(you, den, places, 9.8, sec, 9940)
    t:ok(way and way.kind == "fly" and way.from == "Zoram'gar" and way.to == "Sun Rock", "standing at the flight master: fly (" .. tostring(way and way.kind) .. ")")
    t:ok(T.lastBest and T.lastBest.kind == "fly", "and the log names the flight, not 'nothing else comes close'")
end)

ns:Register("test", "cities: a city isn't picked; what it gives you is read from where its quests lead (0.35.789)", function(t)
    local N = ns.nav
    t:ok(type(N.IsCity) == "function" and type(N.LeadsInto) == "function" and type(N.QuestLeadsTo) == "function"
        and type(N.NotCities) == "function", "the helpers are there")
    if not (N.IsCity and N.LeadsInto and N.QuestLeadsTo and N.NotCities) then return end
    t:ok(N.IsCity(1458) and not N.IsCity(1424) and not N.IsCity(nil), "the Undercity is a city, Hillsbrad isn't")
    -- Always in, whatever's ticked; a zone still goes by its tick.
    local saved = ns.db.nav.zonesOn
    ns.db.nav.zonesOn = { [1424] = true }
    local ucOn, hbOn, arOn = N.ZoneOn(1458), N.ZoneOn(1424), N.ZoneOn(1417)
    ns.db.nav.zonesOn = saved
    t:ok(ucOn and hbOn and not arOn, "the Undercity counts as yours unticked; Arathi, unticked, doesn't")
    -- Not in the zone lists.
    local rows = N.NotCities({ { zone = 1424 }, { zone = 1458 }, { zone = 1417 } }, N.IsCity)
    t:ok(#rows == 2 and rows[1].zone == 1424 and rows[2].zone == 1417, "the lists leave the cities out")
    -- The first of your zones a quest leads into, never a city.
    local mine = function(z) return z == 1424 or z == 1417 or z == 1458 end
    t:eq(N.LeadsInto({ [1458] = true, [1424] = true, [1417] = true }, mine, N.IsCity), 1417, "the lowest of yours, the same every time")
    t:eq(N.LeadsInto({ [1458] = true, [1421] = true }, mine, N.IsCity), nil, "the city itself and someone else's zone: none of yours")
    -- Where a quest takes you: its mobs, the droppers of what it asks for, who takes it in, and for a
    -- breadcrumb who gives the quest it leads to.
    local data = {
        GetNPC = { [1] = { spawns = { [267] = { { 50, 50 } } } }, [3] = { spawns = { [1497] = { { 60, 40 } } } },
                   [4] = { spawns = { [130] = { { 30, 30 } } } }, [5] = { spawns = { [11] = { { 20, 70 } } } } },
        GetItem = { [2] = { npcDrops = { 4 } } },
        GetQuest = { [50] = { startedBy = { { 5 } } } },
    }
    local get = function(what, id) return data[what] and data[what][id] or nil end
    local area = { [267] = 1424, [130] = 1421, [1497] = 1458, [11] = 1437 }
    local zones, target = N.QuestLeadsTo({ ObjectiveData = { { Type = "monster", Id = 1 }, { Type = "item", Id = 2 } },
        finishedBy = { { 3 } }, breadcrumbForQuestId = 50 }, get, function(a) return area[a] end)
    t:ok(zones[1424] and zones[1421] and zones[1458] and zones[1437], "mobs, droppers, the hand-in and the next quest's giver")
    t:eq(target, 50, "the quest the breadcrumb leads to")
    t:eq(select(2, N.QuestLeadsTo({}, get, function(a) return area[a] end)), nil, "not a breadcrumb: no quest it leads to")
    -- Sorting a city's quests: a breadcrumb into your zones is a step of its own, with no other reason to be
    -- there; a breadcrumb or a chain leading elsewhere stays off, even when you're there anyway.
    local isCity = function(z) return z == 1458 end
    local function pick(id, kind)
        return { key = "pickup:" .. id, zone = 1458, questKind = kind, text = "Accept: " .. id }
    end
    local to = { ["pickup:1"] = { [1424] = true }, ["pickup:2"] = { [1421] = true }, ["pickup:3"] = { [1421] = true } }
    local leads = function(g) return to[g.key] or {} end
    local yours = function(z) return z == 1424 end
    local names = function(z) return z == 1424 and "Hillsbrad Foothills" or tostring(z) end
    local list = { pick(1, "breadcrumb"), pick(2, "breadcrumb"), pick(3, "chain"), { key = "6:done", zone = 1458, text = "Turn in: 6" } }
    local kept, out = N.CityRiders(list, isCity, function(g) return g.zone end, yours, leads, names)
    local has = {}
    for _, g in ipairs(kept) do has[g.key] = g end
    t:ok(has["pickup:1"] and not has["pickup:2"] and not has["pickup:3"] and has["6:done"], "into Hillsbrad: in; into Silverpine: out, hand-in or not")
    t:eq(out, 2, "two left out")
    t:ok(has["pickup:1"] and has["pickup:1"].text:find("(leads to Hillsbrad Foothills)", 1, true) ~= nil, "it says where it leads")
    kept = N.CityRiders({ pick(1, "breadcrumb") }, isCity, function(g) return g.zone end, yours, leads, names)
    t:eq(#kept, 1, "a breadcrumb into your zones needs no other reason to be there")
    -- The Flow menu's line about cities, in place of ticking them.
    t:ok(type(N.CITY_TIP) == "table" and #N.CITY_TIP >= 3, "the line's tooltip says what a city gives you")
    local ok, items = pcall(N.ZoneMenuItems)
    t:ok(ok, "the zones menu builds: " .. tostring(not ok and items or ""))
    if ok then
        local line
        for _, it in ipairs(items) do if it.cityLine then line = it end end
        t:ok(line and line.disabled and line.tipLines == N.CITY_TIP, "it has the cities line, greyed, with its tooltip")
    end
end)

ns:Register("test", "quests: in a city Flow accepts only your route's quests (0.35.789, by the route tick since 0.35.791)", function(t)
    local AT = ns.autoTurnIn
    t:ok(AT and type(AT.Allows) == "function", "the helpers are there")
    if not (AT and AT.Allows) then return end
    t:ok(not AT.Allows(false, true, false, false), "a quest that isn't on your route is yours to take, city or not")
    t:ok(AT.Allows(false, true, true, false), "your route's quest is taken")
    local plan = { { goal = { key = "pickup:7", title = "Going Guano" } }, { goal = { key = "8:1", title = "Kill Things" } } }
    t:ok(AT.PickupOnRoute(plan, 7) and not AT.PickupOnRoute(plan, 8), "by the quest's number")
    t:ok(AT.PickupOnRoute(plan, nil, "Going Guano"), "a list with no numbers: by its title")
    t:ok(not AT.PickupOnRoute(plan, nil, "Kill Things") and not AT.PickupOnRoute(plan, nil, nil), "only a pickup step's title, and only with one")
    t:ok(type(AT.LEFT_WORDS) == "string" and AT.LEFT_WORDS:find("Accept everything", 1, true) ~= nil, "what it says names the tick that takes them all")
end)

ns:Register("test", "click: the quest window's two ticks, Accept Flow's route and Accept everything (0.35.791)", function(t)
    local B, AT = ns.acceptBar, ns.autoTurnIn
    t:ok(B and type(B.Build) == "function" and type(B.Looks) == "function", "the bar is there")
    if not (B and B.Build) then return end
    local r, a, dim = B.Looks(true, false)
    t:ok(r and not a and not dim, "route only: ticked, not dimmed")
    r, a, dim = B.Looks(true, true)
    t:ok(r and a and dim, "everything: the route tick dims under it")
    local q = ns.db.quests
    local route, all = q.autoAccept, q.acceptAll
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 300)
    local ok, bar = pcall(B.Build, host)
    t:ok(ok and bar and bar.route and bar.all, "it builds: " .. tostring(not ok and bar or ""))
    if ok and bar then
        local said = ns.Print
        ns.Print = function() end   -- (the click says what's ticked: not in the test's chat)
        local okC, err = pcall(function()
            bar.all:SetChecked(true); bar.all:GetScript("OnClick")(bar.all)
            t:ok(q.acceptAll == true and AT.AllOn(), "ticking Accept everything turns it on")
            t:ok(bar.route:GetAlpha() < 1, "and dims Flow's route")
            bar.all:SetChecked(false); bar.all:GetScript("OnClick")(bar.all)
            bar.route:SetChecked(false); bar.route:GetScript("OnClick")(bar.route)
            t:ok(q.autoAccept == false and not AT.RouteOn() and not AT.AcceptEnabled(), "both off: nothing accepted")
            bar.route:SetChecked(true); bar.route:GetScript("OnClick")(bar.route)
            t:ok(AT.RouteOn() and not AT.AllOn(), "Flow's route back on")
        end)
        ns.Print = said
        t:ok(okC, "the clicks ran: " .. tostring(err or ""))
        t:ok(pcall(bar.route:GetScript("OnEnter"), bar.route), "its tooltip shows")
        GameTooltip:Hide()
        bar:Hide()
    end
    host:Hide()
    q.autoAccept, q.acceptAll = route, all
    B.Refresh()
end)

ns:Register("test", "step card: a long distance line wraps inside the card's band instead of running off it (0.35.792)", function(t)
    local N = ns.nav
    t:eq(N.HeroDistWidth(340), 270, "the band's width less the icon")
    t:eq(N.HeroDistWidth(nil), 270, "an unmeasured panel: the card's own width")
    t:eq(N.HeroHeight(12, 20, 0), 64, "label and task, no distance line: the band as it was")
    t:eq(N.HeroHeight(12, 40, 42), 123, "a two-line task and a three-line distance line: stacked, never over each other")
    t:ok(type(N._fillHero) == "function", "the band's filler is there")
    local goal = { key = "flowtest:dist-987654391", title = "The Den", text = "0 -> 1 Sleepers' Key", points = {} }
    local ok, err = pcall(N.ShowStop, N, goal, UIParent)
    t:ok(ok, "the card opens: " .. tostring(err or ""))
    local card = _G.FlowStopCard
    if not (ok and card and card.hero and N._fillHero) then return end
    N._fillHero(card, goal, "1872 yd")
    local short = card.hero:GetHeight()
    local long = "1872 yd ~5m 02s by air (fly Sun Rock Retreat, Stonetalon Mountains to Zoram'gar Outpost, Ashenvale)"
    N._fillHero(card, goal, long)
    local d = card.hero.dist
    t:near(d:GetWidth(), N.HeroDistWidth(card:GetWidth()), 1, "the line is as wide as the band allows")
    -- (0.35.803) The game's GetStringWidth is the text's width on one line, wrapped or not: this check
    -- failed with the band growing for the wrapped lines (the check under it passed). The lines it
    -- wraps onto, and the widest of them where the client says, are what tell.
    local lines = d.GetNumLines and ns.api.Safe(d:GetNumLines())
    t:ok(type(lines) ~= "number" or lines > 1, "it wraps onto more lines: " .. tostring(lines))
    local wrapped = d.GetWrappedWidth and ns.api.Safe(d:GetWrappedWidth())
    if type(wrapped) == "number" then t:ok(wrapped <= d:GetWidth() + 1, string.format("and no wider: %.1f in %.1f", wrapped, d:GetWidth())) end
    t:ok(card.hero:GetHeight() > short, "the band grows for the line it wraps onto")
    t:ok((d:GetLeft() or 0) >= (card:GetLeft() or 0) - 1, "it starts inside the card")
    -- (0.35.795) Under the task, never over it ("Turn in: Parts for Kravel" under the wrapped line).
    local dTop, tBottom = d:GetTop(), card.hero.task:GetBottom()
    if dTop and tBottom then t:ok(dTop <= tBottom + 0.5, string.format("the distance line starts under the task (%.1f, %.1f)", dTop, tBottom)) end
    local hBottom = card.hero:GetBottom()
    if hBottom and d:GetBottom() then t:ok(d:GetBottom() >= hBottom - 0.5, "and ends inside the band") end
    card:Hide()
end)

ns:Register("test", "click: the step card's quest link opens Flow Quest Log on that quest (0.35.792)", ns.tests.QuestLogAside(function(t)
    local N, QR = ns.nav, ns.questReview
    t:ok(QR and type(QR.Select) == "function" and type(QR.ScrollFor) == "function", "Flow Quest Log opens on a quest")
    if not (QR and QR.Select) then return end
    t:eq(QR.ScrollFor(10, 30, 16), 7, "two rows above it in view")
    t:eq(QR.ScrollFor(1, 30, 16), 0, "the first: at the top")
    t:eq(QR.ScrollFor(29, 30, 16), 14, "near the end: no further than the last page")
    t:eq(QR.ScrollFor(nil, 30, 16), 0, "not in the log: from the top")
    t:eq(N.QuestLink({ key = "pickup:5" }), nil, "a step that isn't a quest in your log: nothing")
    local asked
    local ok, err = pcall(function()
        with(QR, "Select", function(id) asked = id end, function()
            t:eq(N.QuestLink({ key = "6464:1" }), "flow", "a quest's step: Flow Quest Log")
            t:eq(asked, 6464, "on that quest")
            asked = nil
            local goal = { key = "6464:1", title = "The Den", text = "The Den: 0 -> 1 Sleepers' Key", points = {} }
            N:ShowStop(goal, UIParent)
            local card = _G.FlowStopCard
            local link = card and card.links and card.links.quest
            t:ok(link and link.text:GetText() == N.QUEST_LINK, "the link says where it goes: " .. tostring(link and link.text:GetText()))
            if link then link:GetScript("OnClick")(link) end
            t:eq(asked, 6464, "clicked: Flow Quest Log on the quest")
            t:ok(card and not card:IsShown(), "and the card steps aside")
        end)
    end)
    t:ok(ok, "the click ran: " .. tostring(err or ""))
    -- The real window: opened on a quest, it's picked; opened another way, it isn't.
    local okS, f = pcall(QR.Select, 6464)
    t:ok(okS and f and f:IsShown() and QR.picked == 6464, "Flow Quest Log opens with the quest picked")
    pcall(QR.Show, QR)
    t:eq(QR.picked, nil, "opened another way: nothing picked")
end))

ns:Register("test", "click: the Flow Quest Log tab stands on the map window, not on its quest list (0.35.794)", function(t)
    local GB = ns.gameButtons
    local def = ns:Get("gameButton", "questlog")
    t:ok(def and def.frames and def.frames[1] == "WorldMapFrame", "it looks for the map window first")
    if not (GB and def) then return end
    local map, list = CreateFrame("Frame"), CreateFrame("Frame")
    local f, path = GB.Find(def, { WorldMapFrame = map, QuestMapFrame = list })
    t:ok(f == map and path == "WorldMapFrame", "so it's there with the quest list closed (the Flow Router beside the map)")
    local b = GB._Buttons and GB._Buttons().questlog
    if b and _G.WorldMapFrame then
        t:ok(b:GetParent() == _G.WorldMapFrame, "the tab built this session is the map window's")
        t:eq(type(b:GetScript("OnClick")), "function", "and opens Flow Quest Log when clicked")
    end
end)

ns:Register("test", "perf: the arrow's walk-or-fly plan and the gates are timed on rows of their own (0.35.794)", function(t)
    local P = ns.perf
    if not (P and P.stats) then t:ok(true, "no timing on this client") return end
    pcall(ns.gates.Via, nil, nil)
    t:ok(P.stats["gates: the way through (arrow, planner)"] ~= nil, "the gates have a row")
    pcall(ns.transit.Way, { cont = 1, wx = 0, wy = 0, map = 1442 }, { cont = 1, wx = 100, wy = 100, map = 1442 }, 140)
    t:ok(P.stats["arrow: walk or fly (1/s)"] ~= nil, "walk or fly has a row")
end)

-- 0.35.796: "we want Flow to be so computationally and memory efficient and use hardly anything ...
-- What we can't have is when the user is running around the world playing and we're doing a bunch of
-- computation ... if they get into combat or a large combat or a raid situation".
ns:Register("test", "perf: background jobs wait out fights, and a timed function's parts say what they cost (0.35.796)", function(t)
    local P = ns.perf
    t:eq(P.RunsNow(true, true, false, false), false, "a calm job waits out a fight")
    t:eq(P.RunsNow(true, false, false, false), true, "and runs out of one")
    t:eq(P.RunsNow(false, true, false, false), true, "a job that must run runs in a fight")
    t:eq(P.RunsNow(true, false, true, true), false, "a lite job waits out lite mode")
    t:eq(type(ns.InFight()), "boolean", "a fight is known")
    -- Parts, with the memory each made.
    local name = "test: parts"
    -- (0.35.987) A heap of the test's own: the real one is read off the game's heap, and the collector
    -- frees garbage while code runs, so even ten runs could all read "nothing made" (failed on 986).
    local heap = 1000
    local f = P.Wrap(name, function()
        local mark = P.Marker(name, function() return heap end)
        mark()
        local junk = {}
        for i = 1, 200 do junk[i] = { i } end
        heap = heap + 12   -- what those 200 tables cost
        mark("makes garbage")
        mark("does nothing")
        return #junk
    end)
    t:eq(f(), 200, "the function still runs")
    local parts = P.stats[name].parts
    t:ok(parts and parts["makes garbage"] and parts["does nothing"], "each part has its line")
    t:ok(parts and (parts["makes garbage"].kb or 0) > 0, "the part that made garbage says how much")
    local line = P.PartsLine(P.stats[name], 1)
    t:ok(line and line:find("KB/s", 1, true), "and the report says it: " .. tostring(line))
    P.stats[name] = nil
end)

ns:Register("test", "arrow: a full look twice a second, turning ten times a second, sooner when the route changes (0.35.796)", function(t)
    local N = ns.nav
    t:ok(N.ArrowEvery(true, false, false) >= 0.5, "moving: at most twice a second")
    t:ok(N.ArrowEvery(false, false, false) > N.ArrowEvery(true, false, false), "standing: less often still")
    t:ok(N.ArrowEvery(true, true, false) >= 1, "in a fight: once a second")
    t:ok(N.ArrowEvery(true, false, true) >= 1, "in lite mode: once a second")
    t:eq(N.LookNow(false, false, false, 0.2, 0.5), false, "nothing new: it waits")
    t:eq(N.LookNow(false, false, false, 0.5, 0.5), true, "its time came: it looks")
    t:eq(N.LookNow(true, false, false, 0, 0.5), true, "your waypoint changed: at once")
    t:eq(N.LookNow(false, true, false, 0, 0.5), true, "the route's steps changed: at once")
    t:eq(N.LookNow(false, true, true, 0.1, 0.5), false, "still changed after a look (nothing to plan here): not every frame")
    t:ok(N.ARROW_ROW and ns.perf.stats[N.ARROW_ROW], "the full look has its row")
    t:ok(ns.perf.stats["arrow: turning (10/s)"] ~= nil, "and the turning between looks its own")
    -- N.Aim with nothing to aim at does nothing (and never errors).
    local aim, saved = N.aim, {}
    for k, v in pairs(N.aim) do saved[k] = v end
    aim.on, aim.pin, aim.profX, aim.profPin = false, nil, nil, nil
    local ok, err = pcall(N.Aim)
    t:ok(ok, "nothing to aim at: fine " .. tostring(err or ""))
    for k in pairs(aim) do aim[k] = nil end
    for k, v in pairs(saved) do aim[k] = v end
    -- The waypoint pokes it.
    local was = N.poked
    N.poked = nil
    if ns.waypoint and ns.waypoint.Changed then pcall(ns.waypoint.Changed) end
    t:eq(N.poked, true, "a waypoint change asks the arrow to look at once")
    N.poked = was
end)

ns:Register("test", "route: a fight holds the gathering until it ends or has waited 20 s (0.35.796)", function(t)
    local N = ns.nav
    local busy, since = N.GatherWait(true, false, 100, 0, 95)
    t:eq(busy, true, "in a fight it's busy")
    t:eq(N.LiteGather(busy, since), "later", "5 s into the hold: later, however long ago the last gathering")
    busy, since = N.GatherWait(true, false, 100, 99, 70)
    t:eq(N.LiteGather(busy, since), "now", "held 30 s: now, mid-fight or not")
    busy, since = N.GatherWait(false, false, 100, 99, nil)
    t:eq(N.LiteGather(busy, since), "now", "out of a fight and lite mode: now")
    busy, since = N.GatherWait(false, true, 100, 90, nil)
    t:eq(N.LiteGather(busy, since), "later", "lite mode: counted from the last gathering")
    t:ok(N.QUIET_GATHER >= 60, "the gathering with no event: once a minute at most")
end)

ns:Register("test", "rotation: the key's spell is chosen 4 times a second out of a fight, 10 in one, at once on a new target (0.35.796)", function(t)
    local E = ns.rotation
    t:eq(E.TickGap(true), 0.1, "in a fight: ten a second")
    t:eq(E.TickGap(false), 0.25, "out of one: four a second")
    t:ok(pcall(E.Poke), "a new target or modifier asks at once")
    local C = ns.cast
    t:eq(C.ShownSig(nil), false, "nothing shown")
    t:eq(C.ShownSig({ kind = "spell", spell = "Wrath" }), C.ShownSig({ kind = "spell", spell = "Wrath" }), "the same spell in a new table is the same")
    t:ok(C.ShownSig({ kind = "spell", spell = "Wrath" }) ~= C.ShownSig({ kind = "spell", spell = "Moonfire" }), "another spell isn't")
    t:eq(C.QueueDue(true, 0), true, "the key changed: the queue at once")
    t:eq(C.QueueDue(false, 0.2), false, "the same key: it waits")
    t:eq(C.QueueDue(false, 0.5), true, "but not longer than half a second")
end)

ns:Register("test", "banker: the bags are looked at again after a change, when you stand out of a fight (0.35.796)", function(t)
    local B = ns.banker
    t:ok(B and B.BagLookDue, "Flow Banker has the rule")
    if not (B and B.BagLookDue) then return end
    t:eq(B.BagLookDue(false, true, 10), false, "nothing changed: the last look stands")
    t:eq(B.BagLookDue(true, false, 10), false, "changed, but you're moving or fighting: later")
    t:eq(B.BagLookDue(true, true, 10), true, "changed, and you stand out of a fight: now")
    t:eq(B.BagLookDue(true, false, 10, nil, true), true, "changed on the move with a bank step on your route: now (26.52.72)")
    t:eq(B.BagLookDue(false, false, 10, nil, true), false, "a bank step, and nothing changed: the last look stands")
    t:eq(B.BagLookDue(false, false, B.BAG_LOOK_MAX), true, "and at least every few minutes")
    t:eq(type(B._bagLook), "table", "kept between gatherings")
end)

-- 0.35.797: "It's just a little too small. It only fits the number, not the percent sign ... And it also isn't
-- changing color." In a fight the game hides the numbers; the colour comes from bars the game fills.
ns:Register("test", "threat on nameplates: the badge fits 100% and turns yellow then red, hidden numbers too (0.35.797)", function(t)
    local P = ns.plateThreat
    -- Room for "100%".
    local probe = UIParent:CreateFontString(nil, "OVERLAY")
    probe:SetFont(STANDARD_TEXT_FONT, P.FONT_SIZE, "OUTLINE")
    probe:SetText("100%")
    local w = ns.api.Safe(probe:GetStringWidth())
    t:ok(type(w) ~= "number" or w <= P.HIDDEN_WIDTH, "a hidden number's badge fits 100%: " .. tostring(w) .. " in " .. P.HIDDEN_WIDTH)
    probe:Hide()
    -- The bars, bottom first.
    local list, base = P.HiddenBars(false)
    t:ok(base == "none" and #list == 2 and list[1].key == "yellow" and list[2].key == "red" and list[2].at == P.HIGH,
        "dps: yellow from 75%, red over it from 90%, on your own share")
    list, base = P.HiddenBars(true, 2)
    t:ok(base == "red" and list[1].key == "cover" and list[1].at == P.OVER, "tank: red underneath, covered while it's on you")
    t:eq(#list, 5, "and yellow and red for each of the others")
    t:ok(list[2].who == 1 and list[3].who == 1 and list[5].who == 2, "by whose share")
    -- Painted with plain numbers (a stand-in badge; the game's hidden ones take the same path).
    local wasBars, wasWhy = P.secretBars, P.secretBarsWhy
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(30, 16)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(f)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    P.secretBars = nil
    local function full(b) local lo, hi = b:GetMinMaxValues(); return b:IsShown() and b:GetValue() >= hi, lo end
    t:ok(P.PaintHidden(f, 80, false), "dps at 80%: painted")
    t:ok(full(f.bars[1]) and not full(f.bars[2]), "yellow full, red empty")
    P.PaintHidden(f, 95, false)
    t:ok(full(f.bars[1]) and full(f.bars[2]), "at 95%: red over it")
    P.PaintHidden(f, 40, false)
    t:ok(not full(f.bars[1]) and not full(f.bars[2]), "at 40%: neither, the badge dark")
    P.PaintHidden(f, 100, true, { 85 })
    local r = f.bg:GetVertexColor()
    t:ok(r > 0.8 and full(f.bars[1]), "tank holding it: the red underneath is covered")
    t:ok(full(f.bars[2]) and not full(f.bars[3]), "the other at 85%: yellow")
    P.PaintHidden(f, 60, true, { 100 })
    t:ok(not full(f.bars[1]) and full(f.bars[3]), "tank lost it: uncovered red, the other's red full")
    t:eq(P.secretBars, true, "the bars filled")
    -- Refused: dark, as before.
    P.secretBars = false
    t:eq(P.PaintHidden(f, 95, false), false, "the game refuses: no bars")
    t:ok(not f.bars[1]:IsShown() and not f.bars[2]:IsShown(), "and none shown")
    P.secretBars, P.secretBarsWhy = wasBars, wasWhy
    f:Hide()
    t:ok(table.concat(P.Lines(), "\n"):find("colour while the game hides the numbers", 1, true) ~= nil, "the diagnostics say whether it works")
end)

-- 0.35.799: "it doesn't show the threat thing unless we're in a party ... a way to toggle it on permanently in options".
ns:Register("test", "click: the threat badge can show on your own too, by its settings row and /flow threat solo (0.35.799)", function(t)
    local P = ns.plateThreat
    local was, wasOff = ns.db.plateThreat.always, ns.db.plateThreat.off
    ns.db.plateThreat.off = nil
    t:ok(pcall(P.SetAlways, true), "ticked: runs")
    t:eq(P.Always(), true, "on your own too")
    if UnitDetailedThreatSituation then t:eq(P.Wanted(), true, "so it's wanted, group or not") end
    t:ok(pcall(ns.commands.threat, "solo off"), "/flow threat solo off runs")
    t:eq(P.Always(), false, "and turns it off")
    t:ok(pcall(ns.commands.threat, "solo on"), "/flow threat solo on")
    t:eq(P.Always(), true, "on again")
    t:ok(table.concat(P.Lines(), "\n"):find("on your own too", 1, true) ~= nil, "the diagnostics say so")
    ns.db.plateThreat.always, ns.db.plateThreat.off = was, wasOff
    if not P.Always() then pcall(P.SetAlways, false) end
end)

-- 0.35.800: "There's just a big blob in the background ... sometimes it shows a little line around it ... the line
-- around it made it good ... have a frame element, and then the background of that is colored with the number in it."
ns:Register("test", "threat on nameplates: the colour stays inside the badge's line, the line over the colour (0.35.800)", function(t)
    local P = ns.plateThreat
    local wasBars, wasWhy = P.secretBars, P.secretBarsWhy
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(100, 20)
    local ok, f = pcall(P._LabelFor, plate, "player")
    t:ok(ok and f, "a badge is built: " .. tostring(not ok and f or ""))
    if ok and f and f.edge then
        -- (the client may hand back offsets snapped to the pixel grid, and points in any order: find TOPLEFT, near enough)
        local x, y
        for i = 1, (f.bg:GetNumPoints() or 0) do
            local pt, _, _, px, py = f.bg:GetPoint(i)
            if pt == "TOPLEFT" then x, y = px, py end
        end
        t:near(x, P.INSET, 0.5, "the colour starts inside the line, from the left")
        t:near(y, -P.INSET, 0.5, "and from the top")
        f.text:SetText("95%")
        P.secretBars = nil
        P.PaintHidden(f, 95, false)
        local top = 0
        for _, b in ipairs(f.bars or {}) do top = math.max(top, b:GetFrameLevel()) end
        t:ok(f.edge:GetFrameLevel() > top, "the line is drawn over the colour bars")
        t:ok(f.top:GetFrameLevel() > f.edge:GetFrameLevel(), "and the number over the line")
        t:ok(P.EDGE_LEVEL > 11, "room under the line for a tank's bars (four others and a pet)")
    elseif ok and f then
        t:ok(true, "the plates' own level picture is copied here: no line of Flow's")
    end
    t:ok(P.HIDDEN_WIDTH + P.PAD >= 40 and P.BADGE_HEIGHT >= 18, "a frame round the number, room to spare")
    P.secretBars, P.secretBarsWhy = wasBars, wasWhy
    plate.FlowThreat = nil
    plate:Hide()
end)
