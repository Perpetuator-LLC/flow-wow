-- Self-tests for what a /reload costs (Modules/ReloadTime.lua, Perf.lua's long frames, 26.52.104), and for what was made
-- cheaper with it: Flow Banker's prices and Flow Plan's search. All on made-up numbers.

local _, ns = ...
local with = ns.tests.With
local RT = ns.reloadTime

local function out(o)
    local e = { t = 100, time = 5000, ms = 1950, tests = 1420, testN = 312, diag = 450, sections = { { "walks", 60 } }, others = {} }
    for k, v in pairs(o or {}) do e[k] = v end
    return e
end
local LOAD = { at = "27 Dec 16:23", version = "1.2.3", t = 101.9, time = 5002, files = 478.4, saved = 92, setup = 19, world = 691 }

ns:Register("test", "reload: the two halves of one become a line that adds up", function(t)
    local e = RT.Join(out(), LOAD, true)
    t:eq(e.gap, 1900, "from Flow's last line to its first: the game's own")
    t:eq(RT.Whole(e), 1950 + 1900 + 478 + 92 + 19 + 691, "the whole is the sum of its parts")
    e.long, e.longN, e.events = { { ms = 545, at = 1.9 } }, 3, 140
    local line = RT.Line(e)
    t:eq(line, "27 Dec 16:23 reload, 1.2.3: 5.1 s: leaving 1950 ms (312 tests 1420, the diagnostics 450, the rest 80); "
        .. "the game writing and starting again 1900; Flow's files 478, its saved data 92, setting up 19, to the world 691; first events 140; "
        .. "3 long frame(s) after, the longest 545 at 1.9 s", "said part by part")
    e.long, e.longN = {}, 0
    t:ok(RT.Line(e):find("no long frame after", 1, true) ~= nil, "none after")
end)

ns:Register("test", "reload: a login, a half the game stopped and two clocks that disagree aren't given a time", function(t)
    t:eq(RT.Gap(out(), LOAD, false), nil, "a login: the time you were away isn't a reload's")
    t:eq(RT.Gap(out({ t = 5 }), LOAD, true), nil, "96 s by one clock, 2 by the other")
    t:eq(RT.Gap(out({ t = 200 }), LOAD, true), nil, "back in time")
    t:eq(RT.Gap(nil, LOAD, true), nil, "no first half (the first reload with this)")
    local e = RT.Join(nil, LOAD, true)
    t:eq(RT.Whole(e), nil, "not whole"); t:ok(RT.Line(e):find("Flow's files 478", 1, true) ~= nil, "what's known is said")
    local half = out(); half.t, half.time = nil, nil
    e = RT.Join(half, LOAD, true)
    t:ok(e.stopped and RT.Whole(e) == nil and RT.Line(e):find("the game stopped Flow before it was done", 1, true), "stopped on the way out: said")
    e = RT.Join(out(), LOAD, false)
    t:ok(RT.Line(e):find("login, 1.2.3: Flow's files", 1, true) ~= nil, "a login: only what it loaded: " .. RT.Line(e))
end)

ns:Register("test", "reload: the section: this one so far, those kept, and the average with tests beside without", function(t)
    local a, b = RT.Join(out(), LOAD, true), RT.Join(out({ tests = 0, testN = 0, ms = 500 }), LOAD, true)
    a.long, a.longN = { { ms = 545, at = 1.9, flow = 120, row = "event X", rowMs = 80, addons = { { "Questie", 300 } } } }, 1
    local text = table.concat(RT.LinesOf({ a, b }, { testN = 3, tests = 40, diag = 300, sections = { { "export", 37 }, { "small", 4 } } }), "\n")
    t:ok(text:find("this one so far: 3 tests 40, the diagnostics 300 (export 37)", 1, true) ~= nil, "now: " .. text)
    t:ok(text:find("the diagnostics' dearest: walks 60", 1, true) ~= nil, "the last one's dearest sections")
    t:ok(text:find("the frame of 545 ms at 1.9 s: Flow's timed work 120 ms (most: event X, 80); by the game's own count: Questie 300 ms", 1, true) ~= nil, "whose a long frame was")
    t:ok(text:find("with self-tests 5.1 s (1), without 3.7 s (1)", 1, true) ~= nil, "side by side")
    t:eq(RT.Averages({}), nil, "none kept: nothing")
    local list = RT.Dearest({ { "b", 30.4 }, { "a", 12 }, { "c", 99 } }, 20, 1)
    t:ok(#list == 1 and list[1][1] == "c" and list[1][2] == 99, "the dearest, no more than asked")
end)

ns:Register("test", "reload: leaving runs every handler, once, in order, and times each by where it was set up", function(t)
    local db, ran = {}, {}
    local function a() ran[#ran + 1] = "a" end
    local function b() ran[#ran + 1] = "b"; RT.Section("walks", 25); RT.Section("tests", 900); RT.Tests(4, 900) end
    with(ns, "db", db, function() with(RT, "out", nil, function() with(RT, "entry", nil, function()
        RT.Section("before", 50)
        t:eq(RT.out, nil, "diagnostics asked for while playing (/flow dump) aren't a reload's")
        RT.Leave({ a, b }, function(fn) fn() end, { [a] = "[Interface/AddOns/Flow/Modules/Share.lua]:381: in main chunk" })
        t:eq(table.concat(ran, " "), "a b", "each once, in order")
        t:eq(db.reloadOut, RT.out, "in the saved data from the start")
        t:ok(RT.out.t == nil, "not whole until the end")
        RT.Left()
        local o = RT.out
        t:ok(o.t ~= nil and o.diag == 25 and o.tests == 900 and o.testN == 4, "the tests apart from the diagnostics' own")
        t:ok(#o.sections == 1 and #o.others == 0, "what took next to nothing isn't listed")
    end) end) end)
end)

ns:Register("test", "reload: this session's own is kept, ten at most", function(t)
    local list = ns.db.reloads
    t:ok(type(list) == "table" and #list <= RT.KEEP, "ten at most")
    if not RT.entry then return end
    t:eq(list[1], RT.entry, "this one is the newest")
    t:ok(RT.entry.files and RT.entry.world, "its loading was timed")
    t:runs("the section is written", RT.Lines)
end)

ns:Register("test", "perf: timed work is told apart by frame, for whose a long one was", function(t)
    local P, LF = ns.perf, ns.loginFrames
    P.Tick()
    local ms, row = P.Tick()
    t:ok(ms == 0 and row == nil, "nothing since the last look")
    local had = P.stats["test: reload tick"]
    local timed = P.Wrap("test: reload tick", function() local x = 0 for i = 1, 20000 do x = x + i end return x end)
    timed()
    ms, row = P.Tick()
    P.stats["test: reload tick"] = had
    if debugprofilestop then t:ok(ms >= 0 and (row == "test: reload tick" or ms == 0), "the row that ran: " .. tostring(row)) end
    t:eq(LF.Why({ ms = 200, at = 1 }), nil, "nothing measured: nothing said")
    t:ok(LF.Why({ flow = 3 }):find("other add-ons not known", 1, true) ~= nil, "a client that can't say doesn't blame anyone")
    t:ok(LF.Why({ flow = 3, addons = {} }):find("no add-on over 10 ms", 1, true) ~= nil, "none of them: the game's own")
    t:runs("the game's add-on profiler, if it's here", LF.Addons)
end)

ns:Register("test", "banker: the prices keep their names and order between fills, and only the lines you see are written", function(t)
    local B = ns.banker
    local names, asked = { [10] = "Linen Cloth", [11] = "Copper Bar" }, 0
    local function name(id) asked = asked + 1; return names[id] end
    local prices = { [10] = { price = 45, at = 100 }, [11] = { price = 120, at = 90 }, [12] = { price = 7, at = 80 }, [13] = { looks = {} } }
    local kept = {}
    local function same(rows, msg)
        local pure = B.PriceRows(prices, function(id) return names[id] end)
        t:eq(#rows, #pure, msg .. ": as many")
        for i, r in ipairs(pure) do
            t:ok(rows[i] and rows[i].id == r.id and rows[i].name == r.name and rows[i].price == r.price and rows[i].at == r.at, msg .. ": line " .. i)
        end
    end
    local rows, fresh = B.KeptPriceRows(kept, prices, name, 0)
    t:ok(fresh and asked == 3, "each asked for once")
    same(rows, "the first time")
    prices[10].price = 44
    rows, fresh = B.KeptPriceRows(kept, prices, name, 1)
    t:ok(not fresh and asked == 3, "again: nothing asked for, nothing put in order")
    same(rows, "a price that changed is read")
    names[12] = "Ale"
    rows, fresh = B.KeptPriceRows(kept, prices, name, B.NAME_AGAIN + 1)
    t:ok(fresh and asked == 4, "the one without a name is asked for again after a while")
    same(rows, "its name arrived")
    prices[11], prices[14] = nil, { price = 3, at = 1 }
    same((B.KeptPriceRows(kept, prices, name, 100)), "one gone, one new")
    t:eq(#(B.KeptPriceRows(kept, nil, name, 100)), 0, "none left")
    t:eq(B.PriceLine({ name = "Ale", price = 7, at = 40 }, 100, function(c) return c .. "c" end), "Ale  |cffffd1007c|r each  |cff999999(just now)|r", "a line")
end)

ns:Register("test", "plan order: the quick walk of an order comes to what the whole one does, and gives up only on a longer one", function(t)
    local PS = ns.planStops
    -- Five places on two continents; what's done at one opens work at another.
    local spots, places, me, jobs = {}, {}, { cont = 1, wx = 0, wy = 0 }, {}
    for i = 1, 5 do places[i] = "z:" .. i; spots[places[i]] = { cont = i < 4 and 1 or 0, wx = i * 700 % 1900, wy = i * 1300 % 2300 } end
    for i = 1, 12 do
        jobs[i] = { key = "j" .. i, place = places[i * 3 % 5 + 1], what = i == 7 and "run" or "do", needs = i > 4 and { ["j" .. (i - 4)] = true } or nil }
    end
    local function cost(a, b) return a.cont ~= b.cont and 5000 or math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
    local way, total = { [me] = {} }, 11 + PS.RUN
    for _, p in ipairs(places) do
        way[me][p], way[p] = cost(me, spots[p]), {}
        for _, q in ipairs(places) do way[p][q] = p == q and 0 or cost(spots[p], spots[q]) end
    end
    local quick = PS.Quick(jobs, places, spots, me, way, total)
    local visits, over, sum, order = PS.Order(jobs, spots, me, cost)
    t:eq(#over, 0, "all of it can be done, in " .. #visits .. " visits")
    t:near(quick(order), sum, 1e-6, "the same cost as the whole walk's")
    t:eq(quick(order, sum), nil, "nothing under it: given up")
    t:near(quick(order, sum + 1) or 0, sum, 1e-6, "under the limit: told")
    local worse = 0
    for i = 1, 5 do
        local other = { places[i], places[i % 5 + 1], places[(i + 1) % 5 + 1] }
        if quick(other) >= sum - 1 then worse = worse + 1 end
    end
    t:eq(worse, 5, "no other beginning is shorter")
    jobs[2].key = "j1"
    t:eq(PS.Quick(jobs, places, spots, me, way, total), nil, "two jobs by one key: left to the whole walk")
end)

ns:Register("test", "reload: what a session has counted once isn't counted again as you leave", function(t)
    local D, n = ns.diag, 0
    local key = "test: once " .. tostring(GetTime())
    local function count() n = n + 1; return { n } end
    local got, at = D.Once(key, count, false)
    t:ok(got[1] == 1 and at == nil, "counted")
    got, at = D.Once(key, count, true)
    t:ok(got[1] == 1 and type(at) == "string" and n == 1, "leaving: the one from before, with its time")
    got = D.Once(key, count, false)
    t:eq(got[1], 2, "asked for while playing: counted now")
    got, at = D.Once(key .. " new", count, true)
    t:ok(got[1] == 3 and at == nil, "never counted: counted, late as it is")
    local lines = D.KeptLines({ lines = { "a", "b" }, at = "16:22:36", ms = 41 })
    t:ok(#lines == 3 and lines[1]:find("read at 16:22:36", 1, true) and lines[1]:find("41 ms", 1, true) and lines[3] == "b", "a release keeps a dear section, and says so")
end)

ns:Register("test", "walks: points are counted by zone the same through squares as one by one", function(t)
    local W, S = ns.walks, ns.walks.SQUARE
    local boxes = { { "A", -500, 900, -1200, 300 }, { "edge", S, 3 * S, -S, 0 }, { "far", 90000, 90100, 0, 10 }, { "thin", 10, 12, -5000, 5000 } }
    local pts, x, y = {}, 17, 4001
    for i = 1, 400 do
        x, y = (x * 131 + 7) % 3001, (y * 173 + 11) % 2503
        pts[i] = { x - 1500, y - 1250 }
    end
    for _, b in ipairs(boxes) do pts[#pts + 1] = { b[2], b[4] }; pts[#pts + 1] = { b[3], b[5] }; pts[#pts + 1] = { b[3] + 0.5, b[5] } end   -- (their very corners)
    local got = W.InBoxes(boxes, function(fn) for _, p in ipairs(pts) do fn(p[1], p[2]) end end)
    for _, b in ipairs(boxes) do
        local n = 0
        for _, p in ipairs(pts) do if p[1] >= b[2] and p[1] <= b[3] and p[2] >= b[4] and p[2] <= b[5] then n = n + 1 end end
        t:eq(got[b[1]], n, b[1])
    end
end)
