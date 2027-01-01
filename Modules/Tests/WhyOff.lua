-- Self-tests for 26.52.84: why a step isn't on the route (Modules/Nav/WhyOff.lua, Planner.lua's `leftOff`), and the
-- places quests in your log keep in the plan (P.HeldPlaces). Same harness as Modules/Tests.lua; everything here is
-- passed in, and what a test touches is put back.
--
-- The case: 27 Dec 14:19. Six seconds after a login eighteen quests to pick up came onto the route, and Blood in the
-- Streets and Goblin Sponsorship, both in the log, went off it with nothing saying why.

local _, ns = ...

local with = ns.tests.With
local ME = { cont = 0, wx = 0, wy = 0, map = 1 }
local function step(key, wx, more)
    local g = { key = key, text = "step " .. key, points = wx and { { cont = 0, wx = wx, wy = 0, map = 1 } } or {} }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function plan(goals, opts)
    local ok, p = pcall(ns.planner.Plan, ns.planner, ME, goals, opts or {})
    local on, order = {}, {}
    for i, s in ipairs(ok and p or {}) do on[s.goal.key] = i; order[i] = s.goal.key end
    return ok and p or {}, on, (not ok) and tostring(p) or "", order
end
-- n quests to pick up, from `from` yards on, 10 yards apart.
local function pickups(n, from)
    local list = {}
    for i = 1, n do list[i] = step("pickup:" .. (987650000 + i), from + i * 10) end
    return list
end

ns:Register("test", "route: quests in your log keep a place before the farthest quests to pick up", function(t)
    local P = ns.planner
    -- The 14:19 case: 40 pickups nearer than two quests you hold, one of them outside your zones.
    local goals = pickups(40, 5000)
    goals[#goals + 1] = step("987654321:1", 9000)
    goals[#goals + 1] = step("987654321:done", 9000, { deps = { "987654321:1" } })
    goals[#goals + 1] = step("987654322:item:5", 9100)
    goals[#goals + 1] = step("987654322:1", 9200, { deps = { "987654322:item:5" } })
    goals[#goals + 1] = step("987654322:done", 9300, { deps = { "987654322:1", "987654322:item:5" } })
    local here, away = {}, { ["987654321:1"] = true, ["987654321:done"] = true }
    for i = 1, 40 do here[goals[i].key] = true end
    for _, k in ipairs({ "item:5", "1", "done" }) do here["987654322:" .. k] = true end
    local _, on, err, order = plan(goals, { here = here, away = away })
    t:ok(on["987654322:1"] and on["987654322:item:5"] and on["987654322:done"], "the one in your zones, with what it needs first and its hand-in " .. err)
    t:ok(on["987654321:1"] and on["987654321:done"], "the one outside them too")
    t:eq(order[#order], "987654321:done", "after everything in your zones")
    t:ok(on["987654321:1"] and on["987654321:1"] == #order - 1, "both its steps last")
    local n = 0
    for k in pairs(on) do if k:find("^pickup:") then n = n + 1 end end
    t:eq(n, 27, "three of the thirty places went to them, the plan is no longer for it")
    t:ok(on[goals[1].key] and not on[goals[40].key] and not on[goals[28].key], "the farthest pickups gave theirs up")
    t:eq(P.ZoneFault({ "987654321:1" }, here, away, { ["987654321:1"] = P.Held("987654321:1") }), 0, "no fault against your zones")
    -- Never one you're standing at.
    goals = pickups(40, 0)
    goals[#goals + 1] = step("987654321:1", 9000)
    local p
    p, on = plan(goals)
    t:ok(not on["987654321:1"], "thirty quests to take right here: those first")
    t:eq(p.left and p.left["987654321:1"] and p.left["987654321:1"].code, "far", "and it says it's one of the far ones")
    -- At most P.HELD_PLACES of them.
    goals = pickups(30, 5000)
    for i = 1, 20 do goals[#goals + 1] = step((987654000 + i) .. ":1", 9000 + i) end
    _, on = plan(goals)
    n = 0
    for k in pairs(on) do if P.Held(k) then n = n + 1 end end
    t:eq(n, P.HELD_PLACES, "at most " .. P.HELD_PLACES)
    t:ok(P.Held("12:done") and P.Held("12:item:3") and not P.Held("pickup:12") and not P.Held("party:12:1") and not P.Held(nil), "a step of a quest in your log")
end)

ns:Register("test", "off the route: the planner says why for every step it leaves out", function(t)
    local goals = pickups(35, 700)
    local function add(g) goals[#goals + 1] = g end
    add(step("987654331:1", nil))
    add(step("sea", nil, { points = { { cont = 1, wx = 5, wy = 5, map = 2 } } }))
    add(step("optional", 1000, { optional = true, points = { { cont = 0, wx = 0, wy = 9000, map = 1 } }, milestone = true }))
    add(step("later", 3000))
    add(step("waits", 3100, { deps = { "later" } }))
    local p, on, err = plan(goals, { here = { [goals[1].key] = true }, away = { later = true } })
    local left = p.left or {}
    local function code(k) return left[k] and left[k].code end
    t:eq(code("987654331:1"), "place", "no place known " .. err)
    t:eq(code("sea"), "sea", "across the sea")
    t:eq(code("optional"), "detour", "an optional one far off your way")
    t:eq(code("later"), "zones", "one that waits for your zones")
    t:eq(code("waits"), "after", "one that waits for that one")
    t:eq(left.waits and left.waits.key, "later", "naming it")
    local silent = {}
    for _, g in ipairs(goals) do if not on[g.key] and not left[g.key] then silent[#silent + 1] = g.key end end
    t:eq(#silent, 0, "none left out without a reason: " .. table.concat(silent, ", "))
end)

ns:Register("test", "off the route: each reason in words", function(t)
    local WO = ns.whyOff
    local function has(off, i, part, msg)
        local w = WO.Words(off, i)
        t:ok(type(w) == "string" and w:find(part, 1, true) ~= nil, msg .. ": " .. tostring(w))
    end
    has({ code = "zones", most = 30 }, { zone = "Silverpine Forest", words = "after your zones" }, "it's in Silverpine Forest and comes after your zones", "outside your zones")
    has({ code = "far", most = 30 }, nil, "30 nearest", "too far for now")
    has({ code = "sea" }, { sea = "Kalimdor", crossing = "Zeppelin to Orgrimmar" }, "it's in Kalimdor: Zeppelin to Orgrimmar takes you there", "across the sea")
    has({ code = "sea" }, { sea = "Kalimdor" }, "no crossing to it", "with no crossing")
    has({ code = "place" }, nil, "no place", "no place")
    has({ code = "place" }, { place = "its quest isn't finished" }, "its quest isn't finished", "no place, and why")
    has({ code = "after", key = "k" }, { after = "Get Cozzle's Key", afterWhy = "the route plans the 30 nearest steps" }, "waits for \"Get Cozzle's Key\", which isn't on the route: the route plans", "after another")
    has({ code = "over", key = "cross:1" }, { after = "Boat to Ratchet" }, "it comes after \"Boat to Ratchet\"", "behind a crossing")
    has({ code = "over", key = "cross:1" }, { after = "Boat to Ratchet", passing = true }, "the next town you pass with a trainer, after \"Boat to Ratchet\"", "a trainer behind one")
    has({ code = "detour", yards = 250 }, nil, "250 yd", "an optional one")
    for _, c in ipairs({ "party", "unplanned", "new" }) do t:ok(type(WO.Words({ code = c })) == "string", c .. " has words") end
    for _, stage in ipairs({ "kinds", "run", "custom", "party", "inside", "hidden", "order", "held", "zones" }) do
        t:ok(type(WO.STAGES[stage]) == "string", "the cut " .. stage .. " has words")
    end
    has({ code = "stage", stage = "a new cut" }, nil, "a new cut", "a cut without words is named")
    t:eq(WO.Words({ code = "stage", stage = "custom" }, { mode = "Focus leaves it out" }), "Focus leaves it out", "a route mode's cut is told in its own words")
    t:eq(WO.Words({ code = "stage", stage = "zones" }, { mode = "Focus leaves it out" }), WO.STAGES.zones, "not another cut's")
    t:eq(WO.Words(nil), nil, "nothing noted: nil")
end)

ns:Register("test", "off the route: a step a cut took says which cut, and one held back or hidden isn't listed twice", function(t)
    local WO = ns.whyOff
    local a, b, c, pick = step("987654341:1", 1), step("987654342:1", 2), step("vendor", 3), step("pickup:987654343", 4)
    local w = WO.Watch({ a, b, c, pick })
    WO.Left(w, "kinds", { a, b })
    WO.Left(w, "zones", { b })
    t:eq(w.off.vendor and w.off.vendor.stage, "kinds", "the first cut took the vendor")
    t:eq(w.off["987654341:1"] and w.off["987654341:1"].stage, "zones", "the zones took a quest")
    t:ok(w.on["987654342:1"] ~= nil and w.off["pickup:987654343"] == nil, "one left on, and pickups aren't followed")
    local list = WO.CutList(w.off, { { key = "vendor", blockedBy = "needs 5s" } }, {})
    t:ok(#list == 1 and list[1].goal == a, "the held one has its own words")
    -- As the diagnostics and the export read them.
    local N = ns.nav
    local was, plan0, blocked, hid = WO.cut, N.plan, N.blockedGoals, N.hiddenGoals
    WO.cut, N.plan, N.blockedGoals, N.hiddenGoals = { [a.key] = { goal = a, stage = "zones" } }, { { goal = b }, left = { vendor = { code = "far", most = 30 } } }, {}, {}
    local ok, err = pcall(function()
        with(N, "Goals", function() return { b, c } end, function()
            local words, code = WO.Of(a)
            t:ok(code == "stage" and words == WO.STAGES.zones, "a cut one: " .. tostring(words))
            t:eq(WO.Of(b), nil, "one on the route has none")
            t:eq(select(2, WO.Of(c)), "far", "one the planner left out")
            t:eq(WO.Of({ key = "x", blockedBy = "needs 5s" }), "needs 5s", "one held back: its own words")
            local all = WO.List()
            t:eq(#all, 2, "both off it are listed, the one on it isn't")
            -- (26.53.45: your own profession steps beside the route have lines here too, as many as you have.)
            local beside = {}
            with(N, "ProfPlaceLines", function() return beside end, function()
                t:eq(#WO.Lines(), 3, "a line each, and how many of each")
                beside = { "  Buy a manual [buy:1]: beside the route: x", "  Get cloth [bank:x]: beside the route: x" }
                local lines = WO.Lines()
                t:ok(#lines == 5 and lines[5] == beside[2] and lines[1]:find("2 step(s)", 1, true), "what's beside the route comes after them, not counted among them")
            end)
        end)
    end)
    WO.cut, N.plan, N.blockedGoals, N.hiddenGoals = was, plan0, blocked, hid
    t:ok(ok, tostring(err))
end)

ns:Register("test", "off the route: a hand-in names the objective it waits for", function(t)
    local W = ns.quests.TurnInOffWhy
    local objs = { { text = "0/1 Yeti", finished = false }, { text = "1/1 Writ", finished = true }, { text = "0/3 Tomes", finished = false } }
    local w = W(objs, { "7:1" }, { { key = "7:3", blockedBy = "Inside Scarlet Monastery" } }, "7:")
    t:ok(w:find("0/3 Tomes", 1, true) ~= nil and w:find("Inside Scarlet Monastery", 1, true) ~= nil, "the one with no step on the route, and why: " .. w)
    t:ok(W(objs, {}, {}, "7:"):find("0/1 Yeti", 1, true) ~= nil, "the first of several")
    t:ok(type(W({}, {}, {}, "7:")) == "string", "none told: still words")
end)
