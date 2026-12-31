-- Self-tests for Flow Plan (Nav/PlanStops.lua, FlowPlan.lua, PlanView.lua, 26.52.49). Same harness as Modules/Tests.lua.
--
-- The case: 24 Dec 2026, a level 36 Horde druid in Mulgore with 28 quests, 22 of them next done across the sea, and
-- two dungeons to run that day. The guide written for them by hand: finish Mulgore's plateau, the Undercity's
-- hand-ins (Test of Lore before the Library), the Monastery, Hillsbrad and Arathi, then Stranglethorn and Gnomeregan.

local _, ns = ...

local with = ns.tests.With
local PS, FP, V = ns.planStops, ns.flowPlan, ns.planView

-------------------------------------------------------------------------------
-- Made-up quests, places and travel
-------------------------------------------------------------------------------
-- Zones by map number: name, continent, is it a city?
local ZONES = { [1412] = { "Mulgore", 1 }, [1454] = { "Orgrimmar", 1, true }, [1443] = { "Desolace", 1 }, [1413] = { "The Barrens", 1 },
    [1458] = { "Undercity", 0, true }, [1420] = { "Tirisfal Glades", 0 }, [1424] = { "Hillsbrad Foothills", 0 }, [1416] = { "Alterac Mountains", 0 },
    [1417] = { "Arathi Highlands", 0 }, [1434] = { "Stranglethorn Vale", 0 }, [1418] = { "Badlands", 0 }, [1436] = { "Westfall", 0 },
    [1435] = { "Swamp of Sorrows", 0 }, [1426] = { "Dun Morogh", 0 }, [1455] = { "Ironforge", 0, true }, [1453] = { "Stormwind City", 0, true },
    [1431] = { "Duskwood", 0 }, [1433] = { "Redridge Mountains", 0 } }
local DUNGEONS = { sm = { "Scarlet Monastery", 0, 2819, -699, 1420 }, gno = { "Gnomeregan", 0, -5183, 605, 1426 }, dead = { "The Deadmines", 0, -11208, 1675, 1436 } }
local INSIDE = {}   -- [quest] = its dungeon's key
local LOOK = {
    spot = function(pt) return pt.wx and { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map } or nil end,
    zoneOf = function(map) return ZONES[map] and map or nil end,
    nameOf = function(zone) return ZONES[zone][1] end,
    isCity = function(zone) return ZONES[zone][3] == true end,
    dungeonOf = function(id) local k = INSIDE[id] if k then return k, DUNGEONS[k][1] end end,
    entrance = function(key) local d = DUNGEONS[key] return d and { cont = d[2], wx = d[3], wy = d[4], map = d[5] } or nil end,
}
-- Travel, roughly: on foot, by a flight between two of these, and the zeppelins and boats.
local AIR = { [0] = { { 1567, 267 }, { 2, -857 }, { -917, -3497 }, { -6632, -2178 }, { -12417, 144 }, { -14448, 506 } },
    [1] = { { -1197, 26 }, { 1677, -4315 }, { -1770, 3262 }, { -441, -2596 } } }
local SHIPS = { { { 1, 1338, -4646 }, { 0, 2066, 290 } }, { { 1, 1338, -4646 }, { 0, -12454, 218 } }, { { 1, -1000, -3825 }, { 0, -14281, 556 } } }
local function apart(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
local function ground(a, b)
    local best = apart(a.wx, a.wy, b.wx, b.wy) * 1.15
    for _, p in ipairs(AIR[a.cont]) do
        for _, q in ipairs(AIR[a.cont]) do
            if p ~= q then
                local yd = (apart(a.wx, a.wy, p[1], p[2]) + apart(b.wx, b.wy, q[1], q[2])) * 1.15 + apart(p[1], p[2], q[1], q[2]) * 0.26 + 100
                if yd < best then best = yd end
            end
        end
    end
    return best
end
local function travel(a, b)
    if a.cont == b.cont then return ground(a, b) end
    local best
    for _, s in ipairs(SHIPS) do
        for i = 1, 2 do
            local x, y = s[i], s[3 - i]
            if x[1] == a.cont and y[1] == b.cont then
                local yd = ground(a, { cont = x[1], wx = x[2], wy = x[3] }) + 1680 + ground({ cont = y[1], wx = y[2], wy = y[3] }, b)
                if not best or yd < best then best = yd end
            end
        end
    end
    return best
end

-- A quest log in the making: rows as Flow Quest Log's, goals as the route's.
local function newLog()
    local l = { rows = {}, goals = {} }
    local function row(id, title, level, word, o)
        local r = { id = id, title = title, level = level, word = word, why = o.why or "a reason", complete = o.complete, deliver = o.deliver }
        l.rows[#l.rows + 1] = r
        INSIDE[id] = o.dungeon
        return r
    end
    local function pt(p) return p and { { map = p[1], cont = ZONES[p[1]][2], wx = p[2], wy = p[3] } } or nil end
    -- Finished: only its hand-in is left.
    function l.Hand(id, title, level, at, o)
        o = o or {}; o.complete = true
        row(id, title, level, "later", o)
        l.goals[#l.goals + 1] = { key = id .. ":done", title = title, finished = true, points = pt(at) }
    end
    -- To do at one place, handed in at another.
    function l.Work(id, title, level, at, back, o)
        o = o or {}
        row(id, title, level, o.word or (o.dungeon and "run") or "later", o)
        l.goals[#l.goals + 1] = { key = id .. ":1", title = title, points = pt(at), heldAt = o.heldAt, blockedBy = o.dungeon and "Inside the dungeon" or nil }
        l.goals[#l.goals + 1] = { key = id .. ":done", title = title, points = pt(back), deps = { id .. ":1" } }
    end
    return l
end

-- The player's own log that day.
local ME = { cont = 1, wx = -580, wy = 478, map = 1412, place = "z:1412" }
local function theirs()
    local l = newLog()
    l.Work(96259, "Plateau one", 30, { 1412, -339, 442 }, { 1412, -659, 423 }, { word = "now" })
    l.Work(96260, "Plateau two", 30, { 1412, -205, 460 }, { 1412, -552, 480 }, { word = "now" })
    l.Work(96241, "Plateau three", 30, { 1412, -320, 440 }, { 1412, -580, 479 }, { word = "now" })
    l.Hand(1159, "Test of Lore", 30, { 1458, 1459, 318 }, { dungeon = "sm" })
    l.Hand(96988, "City hand-in", 33, { 1458, 1403, 426 })
    l.Hand(96986, "Tarren Mill hand-in", 33, { 1424, -40, -937 })
    l.Hand(5763, "Hunting in Stranglethorn", 31, { 1434, -11628, -54 })
    l.Hand(5762, "Hemet Nesingwary", 31, { 1434, -11628, -54 })
    l.Hand(2842, "Chief Engineer Scooty", 35, { 1434, -14464, 459 }, { dungeon = "gno" })
    l.Hand(1115, "The Rumormonger", 36, { 1434, -14453, 501 })
    l.Hand(1106, "Martek the Exiled", 35, { 1418, -6763, -3129 })
    l.Hand(79007, "Westfall hand-in", 22, { 1436, -10583, 1707 })
    l.Work(676, "The Hammer May Fall", 32, { 1417, -1340, -2050 }, { 1417, -947, -3539 })
    l.Work(1164, "To Steal From Thieves", 36, { 1417, -999, -2896 }, { 1458, 1561, 260 })
    l.Work(556, "Stone Tokens", 33, { 1416, -150, 385 }, { 1424, -46, -901 })
    l.Work(93680, "Alterac work", 33, { 1416, -167, 326 }, { 1424, -44, -904 })
    l.Work(1182, "Goblin Sponsorship", 37, { 1434, -11949, -500 }, { 1434, -14438, 483 })
    l.Work(1373, "Ongeku", 37, { 1435, -10400, -3300 }, { 1443, -1600, 1900 })
    l.Work(1488, "The Corrupter", 40, { 1443, -1600, 1900 }, { 1443, -1600, 1900 }, { heldAt = 38, why = "level 40, 4 levels above you" })
    l.Work(1107, "Encrusted Tail Fins", 35, { 1434, -14000, 200 }, { 1434, -14000, 200 }, { heldAt = 40, word = "drop", why = "an elite's quest" })
    l.Work(2841, "Rig Wars", 35, nil, { 1454, 1600, -4400 }, { dungeon = "gno" })
    l.Work(1049, "Compendium of the Fallen", 38, nil, { 1454, 1600, -4400 }, { dungeon = "sm" })
    l.Work(1048, "Into The Scarlet Monastery", 42, nil, { 1458, 1300, 320 }, { dungeon = "sm" })
    l.rows[#l.rows + 1] = { id = 6571, title = "Warsong Supplies", level = 27, word = "later", why = "needs an item" }
    return l
end
local function wants()
    return { clean = true, level = 36, runs = {
        { key = "sm:Graveyard", dungeon = "sm", name = "Scarlet Monastery", title = "Scarlet Monastery Graveyard" },
        { key = "sm:Library", dungeon = "sm", name = "Scarlet Monastery", title = "Scarlet Monastery Library", opens = { [1159] = true } },
        { key = "gno:", dungeon = "gno", name = "Gnomeregan", title = "Gnomeregan", opens = { [2842] = true } } } }
end
local function plan(l, want, me, o)
    return FP.Build({ me = me or ME, rows = l.rows, goals = l.goals, looks = LOOK }, want, travel, o or {})
end
local function names(res)
    local out = {}
    for i, s in ipairs(res.stops) do out[i] = s.name end
    return table.concat(out, " > ")
end
local function at(res, name)
    for i, s in ipairs(res.stops) do if s.name:find(name, 1, true) then return i, s end end
end
local function restOf(res, id)
    for _, e in ipairs(res.rest) do if e.id == id then return e end end
end
FP._case = { log = newLog, theirs = theirs, wants = wants, plan = plan, names = names, at = at, look = LOOK, travel = travel, me = ME }   -- (its other tests)

local kept   -- the case's plan, worked out once for the tests below
local function theCase() kept = kept or plan(theirs(), wants()); return kept end
FP._case.kept = theCase   -- (26.52.104: PlanOrder.lua and PlanRoute.lua worked the same one out again)

-------------------------------------------------------------------------------
-- The stops
-------------------------------------------------------------------------------
ns:Register("test", "flow plan: the player's 28 quests come out as the guide written by hand", function(t)
    local res = theCase()
    local said = names(res)
    local uc, sm, hil, ara, stv, gno = at(res, "Undercity"), at(res, "Scarlet Monastery"), at(res, "Hillsbrad"), at(res, "Arathi"), at(res, "Stranglethorn"), at(res, "Gnomeregan")
    t:eq(res.stops[1].name, "Mulgore", "Mulgore first, where they stand: " .. said)
    t:eq(uc, 2, "then the Undercity: " .. said)
    t:eq(sm, 3, "then the Monastery")
    t:ok(hil and ara and stv and gno and sm < hil and hil < stv and ara < stv and stv < gno, "Hillsbrad and Arathi, then Stranglethorn, then Gnomeregan")
    local rows = PS.Rows(res.stops[2])
    local lore = false
    for _, r in ipairs(rows) do lore = lore or r.quest == 1159 end
    t:ok(lore and res.stops[2].why:find("Before Scarlet Monastery", 1, true), "Test of Lore is handed in there, and that's why: " .. res.stops[2].why)
    t:ok(select(2, at(res, "Stranglethorn")).why:find("Gnomeregan", 1, true) ~= nil, "Stranglethorn comes before Gnomeregan for Chief Engineer Scooty")
    for i, s in ipairs(res.stops) do t:ok(type(s.why) == "string" and s.why ~= "", i .. " says why") end
    t:ok(#res.stops <= 10, "a short list: " .. #res.stops)
end)

ns:Register("test", "flow plan: every quest gets an answer: a stop, later or could drop, with the reason", function(t)
    local res, l = theCase(), theirs()
    local answered = {}
    for _, s in ipairs(res.stops) do for _, j in ipairs(s.jobs) do if j.quest then answered[j.quest] = true end end end
    for _, e in ipairs(res.rest) do
        t:ok(not answered[e.id], tostring(e.title) .. " has one answer, not two")
        answered[e.id] = true
        t:ok(type(e.why) == "string" and e.why ~= "", tostring(e.title) .. ": " .. tostring(e.why))
    end
    for _, r in ipairs(l.rows) do t:ok(answered[r.id], r.title .. " has an answer") end
    t:ok(restOf(res, 1373) and restOf(res, 1373).why:find("long way", 1, true), "a trip for one quest alone waits, and says so")
    t:ok(restOf(res, 1107) and restOf(res, 1107).kind == "drop", "one Flow Quest Log would drop is under Could drop")
    t:ok(restOf(res, 1488) and restOf(res, 1488).why:find("above you", 1, true), "one that's too hard keeps Flow Quest Log's reason")
end)

ns:Register("test", "flow plan: what's needed first comes first, and nothing is left behind the sea", function(t)
    local res = theCase()
    local doneAt, cont, back = {}, 1, 0
    for i, s in ipairs(res.stops) do for _, j in ipairs(s.jobs) do doneAt[j.key] = i end end
    for i, s in ipairs(res.stops) do
        for _, j in ipairs(s.jobs) do
            for need in pairs(j.needs) do t:ok(doneAt[need] == nil or doneAt[need] <= i, j.key .. " after " .. need) end
        end
        if s.cont ~= cont then back, cont = back + 1, s.cont end
    end
    t:eq(back, 1, "one crossing in all")
end)

ns:Register("test", "flow plan: an Alliance character on one continent, a dungeon's quest taken first", function(t)
    local l = newLog()
    l.Hand(1, "Report to Stormwind", 18, { 1453, -8900, 600 })
    l.Work(2, "Duskwood work", 20, { 1431, -10500, -1100 }, { 1431, -10560, -1200 })
    l.Work(3, "Redridge work", 20, { 1433, -9200, -2200 }, { 1433, -9250, -2150 })
    l.goals[#l.goals + 1] = { key = "pickup:4", title = "Red Silk Bandanas", points = { { map = 1436, cont = 0, wx = -10500, wy = 1050 } } }
    local want = { clean = true, level = 20, runs = { { key = "dead:", dungeon = "dead", name = "The Deadmines", title = "The Deadmines",
        takes = { { key = "pickup:4", quest = 4, what = "take", needs = {}, title = "Red Silk Bandanas" } } } } }
    local res = plan(l, want, { cont = 0, wx = -4900, wy = -1000, map = 1455, place = "z:1455" })
    local west, dead = at(res, "Westfall"), at(res, "The Deadmines")
    t:ok(west and dead and west < dead, "Westfall, where its quest is taken, before the Deadmines: " .. names(res))
    t:ok(select(2, at(res, "Westfall")).why:find("Before The Deadmines", 1, true), "and says so")
    t:ok(at(res, "Stormwind") and at(res, "Duskwood") and at(res, "Redridge"), "the rest is in it too")
end)

ns:Register("test", "flow plan: ticks: a dungeon you didn't tick brings nothing, a zone brings its quests, nothing ticked is no plan", function(t)
    local l = theirs()
    local res = plan(l, { zones = { ["z:1417"] = true }, level = 36, runs = {} })
    t:ok(res.stops[1].name == "Arathi Highlands" and #res.stops <= 2, "only the zone ticked, however far, and where its quests are handed in: " .. names(res))
    t:ok(restOf(res, 2841).why:find("Gnomeregan", 1, true), "a dungeon's quest says which dungeon isn't ticked: " .. restOf(res, 2841).why)
    t:eq(restOf(res, 5763).why, "not part of what you ticked", "and the others that they aren't part of it")
    res = plan(l, { quests = { [1373] = true }, level = 36, runs = {} })
    t:eq(names(res), "Swamp of Sorrows", "one quest by name, a long way or not")
    res = plan(l, { fast = true, level = 40, runs = {} })
    t:ok(restOf(res, 676) and restOf(res, 676).why:find("XP", 1, true), "as fast as I can leaves out the work far under you")
    t:ok(at(res, "Undercity") ~= nil, "and hands in what's finished")
    res = plan(l, { level = 36, runs = {} })
    t:eq(#res.stops, 0, "nothing ticked: no stops")
    t:ok(not FP.Anything({ runs = {}, zones = {}, quests = {} }) and FP.Anything({ zones = { [1] = "x" } }), "told apart from something ticked")
end)

ns:Register("test", "flow plan: an empty quest log, a dungeon with no entrance known, a quest with no place", function(t)
    local l = newLog()
    local res = plan(l, { clean = true, level = 36, runs = {} })
    t:eq(#res.stops + #res.rest, 0, "nothing to say of no quests")
    t:ok(V.Lines(res, { open = {}, openKind = {} })[1].say:find("empty", 1, true), "and the window says it's empty")
    res = plan(l, { clean = true, level = 36, runs = { { key = "x:", dungeon = "nowhere", name = "Somewhere", title = "Somewhere" } } })
    t:ok(#res.stops == 0 and res.notes[1] and res.notes[1]:find("entrance", 1, true), "a dungeon Flow can't place isn't invented: " .. tostring(res.notes[1]))
    l.Work(7, "Lost", 36, nil, { 1412, -500, 400 })
    res = plan(l, { clean = true, level = 36, runs = {} })
    t:ok(restOf(res, 7).why:find("doesn't know where", 1, true), "a quest with no known place says so")
end)

ns:Register("test", "flow plan: a quest dropped or handed in leaves the plan; a stop you're on stays first; your own order holds", function(t)
    local l = theirs()
    for i = #l.rows, 1, -1 do if l.rows[i].id == 1159 or l.rows[i].id == 96988 then table.remove(l.rows, i) end end
    for i = #l.goals, 1, -1 do if l.goals[i].key == "1159:done" or l.goals[i].key == "96988:done" then table.remove(l.goals, i) end end
    local w = wants(); w.runs[2].opens = nil
    local res = plan(l, w)
    t:ok(res.stops[2].name ~= "Undercity", "nothing to hand in there first any more: " .. names(res))
    t:ok(restOf(res, 1159) == nil, "and the quest isn't anywhere")
    res = plan(l, w, nil, { first = { ["z:1417"] = true } })
    t:eq(res.stops[1].name, "Arathi Highlands", "the stop you're on is first whatever else is nearer")
    res = plan(l, w, nil, { order = { "z:1412", "z:1434", "d:Gnomeregan" } })
    local mul, stv, gno = at(res, "Mulgore"), at(res, "Stranglethorn"), at(res, "Gnomeregan")
    t:ok(mul and stv and gno and mul < stv and stv < gno, "your own order, the rest put where it fits: " .. names(res))
end)

ns:Register("test", "flow plan: worked out a piece a frame gives the same stops as in one go", function(t)
    local l = newLog()
    l.Work(96259, "Plateau one", 30, { 1412, -339, 442 }, { 1412, -659, 423 }, { word = "now" })
    l.Hand(1159, "Test of Lore", 30, { 1458, 1459, 318 }, { dungeon = "sm" })
    l.Hand(5762, "Hemet Nesingwary", 31, { 1434, -11628, -54 })
    l.Hand(1115, "The Rumormonger", 36, { 1434, -14453, 501 })
    l.Hand(1106, "Martek the Exiled", 35, { 1418, -6763, -3129 })
    local whole = names(plan(l, wants()))
    local asked, slices, done, res = 0, 0, false, nil
    local step = ns.nav.Sliced(function(pause)
        return FP.Build({ me = ME, rows = l.rows, goals = l.goals, looks = LOOK }, wants(), function(a, b) asked = asked + 1 return travel(a, b) end, {}, pause)
    end, 0, function() return 0 end)   -- (a clock that stands still and no time to spend: it stops wherever it may)
    while not done and slices < 100000 do done, res = step(); slices = slices + 1 end
    t:ok(done and slices > 50, "in " .. slices .. " pieces, " .. asked .. " ways asked for")
    t:eq(res and names(res), whole, "the same plan")
end)

ns:Register("test", "flow plan: words: what there is to do, a joined stop's name, the rows of a quest done and handed in at one stop", function(t)
    local res = theCase()
    local _, hil = at(res, "Hillsbrad")
    t:ok(hil.name:find(" and ", 1, true) ~= nil, "two places beside each other are one stop: " .. hil.name)
    t:eq(PS.Words({ jobs = { { what = "hand", quest = 1 }, { what = "hand", quest = 2 }, { what = "do", quest = 3 } } }, { hearth = true }),
        "2 hand-ins, 1 quest to do, set your hearthstone", "a stop in few words")
    t:eq(PS.Words({ dungeon = "x", jobs = { { what = "run" } } }), "no quest for it in your log", "a run you go to for the fights")
    local rows = PS.Rows({ jobs = { { what = "do", quest = 3, title = "A" }, { what = "do", quest = 3, title = "A" }, { what = "hand", quest = 3, title = "A", to = "Somebody" } } })
    t:ok(#rows == 1 and rows[1].words == "Do and hand in" and rows[1].to == "Somebody", "one row a quest")
    t:eq(PS.List({ "A", "B", "C" }), "A, B and C", "a list in words")
end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
-- fn(state) with a plan of the test's own; yours is put back.
local function withPlan(res, fn)
    local as = V.asPlan
    V.asPlan = true   -- (the stops of the ticks, not the route: PlanList.lua's tests)
    local db, result, open, kinds, offL, offR = ns.db.plan, FP.result, V.open, V.openKind, V.offset.left, V.offset.right
    ns.db.plan = { want = { clean = true, new = "plan", runs = {}, zones = {}, quests = {} } }
    FP.result, V.open, V.openKind, V.offset.left, V.offset.right = res, {}, {}, 0, 0
    local ok, err = pcall(with, FP, "Soon", function() end, function() fn(ns.db.plan) end)
    ns.db.plan, FP.result, V.open, V.openKind, V.offset.left, V.offset.right = db, result, open, kinds, offL, offR
    V.asPlan = as
    return ok, err
end
FP._withPlan = withPlan

local function rowWith(side, has)
    for _, b in ipairs(V._Frame().lists[side].rows) do
        if b:IsShown() and b.line and has(b.line) then return b end
    end
end
FP._rowWith = rowWith

ns:Register("test", "click: Flow Plan: ticks, a stop opened, Later and Could drop, Drop asks first", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local ok, err = withPlan(theCase(), function(st)
        with(FP, "Dungeons", function() return { { key = "a:", name = "Test Keep", words = "2 quests", n = 2, on = st.want.runs["a:"] ~= nil }, { key = "b:", name = "Other Keep", words = "no quests for you", n = 0 } } end, function()
        with(FP, "Zones", function() return { { zone = 1417, name = "Arathi Highlands", words = "2 in your log", inLog = 2, on = st.want.zones[1417] ~= nil } } end, function()
            local f = V.Show()
            t:ok(f:IsShown() and f.head.text:GetText() == "Flow Plan", "it opens, titled Flow Plan")
            local function click(side, has, what)
                local b = rowWith(side, has)
                t:ok(b ~= nil, what .. ": its line is there")
                if b then
                    local okC, errC = pcall(b:GetScript("OnClick"), b, "LeftButton")
                    t:ok(okC, what .. (okC and " answers" or (": " .. tostring(errC))))
                    pcall(b:GetScript("OnEnter"), b)
                    t:ok((f.details:GetText() or "") ~= "", what .. ": pointing at it says more")
                    pcall(b:GetScript("OnLeave"), b)
                end
            end
            click("left", function(l) return l.text == "Clean up my quest log" end, "Clean up")
            t:eq(st.want.clean, false, "unticked")
            click("left", function(l) return l.text == "Level as fast as I can" end, "As fast as I can")
            t:eq(st.want.fast, true, "ticked")
            click("left", function(l) return l.text == "Anything on the way" end, "New quests")
            t:eq(st.want.new, "any", "chosen")
            click("left", function(l) return l.run == "a:" end, "A dungeon")
            t:ok(st.want.runs["a:"] ~= nil, "the run is ticked")
            click("left", function(l) return l.link end, "More dungeons")
            t:ok(rowWith("left", function(l) return l.run == "b:" end) ~= nil, "the others show")
            V.allDungeons = nil
            click("left", function(l) return l.zone == 1417 end, "A zone")
            t:ok(st.want.zones[1417] ~= nil, "the zone is ticked")
            click("right", function(l) return l.i == 1 end, "A stop")
            t:ok(rowWith("right", function(l) return l.row ~= nil end) ~= nil, "its quests show")
            click("right", function(l) return l.i == 1 end, "The stop again")
            t:ok(rowWith("right", function(l) return l.row ~= nil end) == nil, "and fold")
            V.offset.right = 99
            V.Paint()
            click("right", function(l) return l.kind == "later" end, "Later")
            V.offset.right = 99
            V.Paint()
            click("right", function(l) return l.kind == "drop" end, "Could drop")
            V.offset.right = 99
            V.Paint()
            local b = rowWith("right", function(l) return l.rest and l.rest.kind == "drop" end)
            t:ok(b and b.drop:IsShown(), "a quest that could be dropped has its button")
            local asked
            if b then with(ns.menu, "Open", function(_, items) asked = items end, function() b.drop:GetScript("OnClick")(b.drop) end) end
            t:ok(asked and tostring(asked[1].text):find("Drop", 1, true) and #asked >= 5, "Flow Quest Log's own question comes first")
            f.lists.right:GetScript("OnMouseWheel")(f.lists.right, 1)
            f.close:GetScript("OnClick")(f.close)
            t:ok(not f:IsShown(), "the X closes it")
        end) end)
    end)
    V.allDungeons = nil
    t:ok(ok, "the window works" .. (ok and "" or (": " .. tostring(err))))
    if shown then V.Show() end
end)

ns:Register("test", "click: Flow Plan opens from the Flow menu, the Flow Router, Flow Quest Log and /flow plan", function(t)
    local n = 0
    with(V, "Show", function() n = n + 1 end, function()
        local item
        for _, it in ipairs(ns.menu:RouteItemsRaw()) do if it.plan then item = it end end
        t:ok(item ~= nil, "a line in the Flow menu")
        if item then item.func() end
        local QR = ns.questReview
        local was = QR._Frame() and QR._Frame():IsShown()
        local f = QR:Show()
        f.plan:GetScript("OnClick")(f.plan)
        if not was then f:Hide() end
        t:eq(n, 2, "both open it")
    end)
    n = 0
    with(V, "Toggle", function() n = n + 1 end, function()
        ns.commands.plan("")
        ns:Get("menuWindow", "plan").open()
    end)
    t:eq(n, 2, "/flow plan and the menu's Windows open and close it")
    local ok = pcall(function() for _, l in ipairs(FP.Lines()) do t:ok(type(l) == "string", "a line of /flow plan why") end end)
    t:ok(ok, "/flow plan why has its lines")
end)

ns:Register("test", "flow plan: long names fit: two joined zones and their words stay on one line, whole at the window's foot", function(t)
    local ok, err = withPlan(theCase(), function()
        local f = V.Show()
        for _, side in ipairs({ "left", "right" }) do
            for _, b in ipairs(f.lists[side].rows) do
                local right, edge = b.text:GetRight(), b:GetRight()
                if b:IsShown() and right and edge then t:ok(right <= edge + 1, "a line stays in its row: " .. tostring(b.text:GetText())) end
            end
        end
        f:Hide()
    end)
    t:ok(ok, tostring(err))
end)
