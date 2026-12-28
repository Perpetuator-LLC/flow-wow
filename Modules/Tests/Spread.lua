-- Self-tests for steps spread all over an area, done on the way to the ones with one place (Modules/Nav/Spread.lua, 26.52.95).
-- "it still has me pointing to kill plains creeper ... But there's really only one zone I need to go to, and that is the little farm"
-- Same harness as Modules/Tests.lua. Made-up zones, on tables of the tests' own.

local _, ns = ...
local With = ns.tests.With

local function at(x, y) return { cont = 0, wx = x, wy = y } end
-- Spots all over a field: a grid `step` yards apart.
local function field(x1, y1, x2, y2, step)
    local out = {}
    for x = x1, x2, step do for y = y1, y2, step do out[#out + 1] = at(x, y) end end
    return out
end
local function step(key, points, extra)
    local g = { key = key, text = key, kind = "kill", points = points, details = {} }
    for k, v in pairs(extra or {}) do g[k] = v end
    return g
end
local function wide(key, points, left, extra)
    local g = step(key, points, { area = true, left = left, text = string.format("Kill Creeper %d/12", 12 - left) })
    for k, v in pairs(extra or {}) do g[k] = v end
    return g
end
local function leads(p, prefix) return p ~= nil and p[1].goal.key:find("^" .. prefix) ~= nil and not p[1].along end
local function keys(plan)
    local out = {}
    for i, s in ipairs(plan or {}) do out[i] = s.goal.key .. (s.along and "~" or "") end
    return table.concat(out, " ")
end
-- On the shortest route: what's measured is this rule, not your own choice of order.
local function plan(you, goals, opts)
    local out
    With(ns.xpValue, "Objective", function() return "distance" end, function()
        With(ns.db.nav, "leadSpread", nil, function()
            opts = opts or {}
            if opts.areaFirst == nil then opts.areaFirst = false end
            out = ns.planner:Plan(you, goals, opts)
        end)
    end)
    return out
end

-- The zone of the report: creepers everywhere, a farm with three named mobs, a far hand-in, the camp with the turn-ins.
local function zone(left)
    return {
        wide("1:1", field(0, 0, 2000, 1600, 200), left or 7),
        step("2:1", { at(700, 60) }), step("2:2", { at(700, 90), at(740, 120) }), step("2:3", { at(760, 60) }),
        step("3:done", { at(1900, 1500) }, { kind = "turnin" }),
        step("1:done", { at(-300, 1200) }, { kind = "turnin", deps = { "1:1" } }),
        step("4:done", { at(-320, 1240) }, { kind = "turnin" }),
    }
end

ns:Register("test", "spread: how its spots lie says which kind a step is, not how many there are", function(t)
    local SP = ns.spread
    local camp = {}
    for i = 1, 40 do camp[i] = at((i % 7) * 15, math.floor(i / 7) * 15) end
    t:ok(not SP.Shape(camp).spread, "forty ogres in one place: a camp, fixed")
    local corners = { at(0, 0), at(1500, 0), at(0, 1500), at(1500, 1500), at(800, 0), at(0, 800) }
    t:ok(SP.Shape(corners).spread, "six spots in the corners: spread")
    t:ok(SP.Shape(field(0, 0, 1200, 800, 100)).spread, "a field full of them: spread")
    t:ok(not SP.Shape({ at(0, 0) }).spread and not SP.Shape({ at(0, 0), at(2000, 0) }).spread, "one place, or two: fixed")
    t:ok(not SP.Shape(field(0, 0, 300, 300, 50)).spread, "a field 420 yards across: one place")
    local most = {}
    for i = 1, 30 do most[i] = at((i % 6) * 15, math.floor(i / 6) * 15) end
    for i = 1, 10 do most[30 + i] = at(200 * i, 900) end
    t:ok(not SP.Shape(most).spread, "a camp and a few strays: you go to the camp")
    -- What a step is, too.
    local f = field(0, 0, 1200, 800, 100)
    t:ok(SP.IsSpread(wide("t:a", f, 7), 0), "a kill step over it: spread")
    t:ok(not SP.IsSpread(wide("t:a", f, 7), 1), "nothing on another continent")
    t:ok(not SP.IsSpread(wide("t:b", f, 1, { text = "Kill Marcel 0/1" }), 0), "one named mob, wherever it was seen: a place to go")
    t:ok(not SP.IsSpread(wide("t:c", f, 7, { roams = true }), 0), "one that walks about: found by going there")
    t:ok(not SP.IsSpread(step("t:d", f, { kind = "turnin", area = true }), 0), "a hand-in never is")
    t:ok(SP.IsSpread(step("t:e", f, { kind = "gather", prof = "Mining" }), 0), "ore all over the zone is")
    t:ok(SP.IsSpread(step("t:f", f, { kind = "kill", farm = { 1 } }), 0), "a crafting material's mobs are")
    -- The same key with other spots is looked at again.
    t:ok(not SP.IsSpread(wide("t:a", camp, 7), 0), "its spots changed: worked out again")
end)

ns:Register("test", "spread: the route goes by the fixed places, the spread-out step comes after them and before its hand-in", function(t)
    local you = at(640, 80)   -- (a creeper stands 45 yards off, the farm 60)
    local p = plan(you, zone())
    t:eq((keys(p):gsub("2:%d", "farm")), "farm farm farm 3:done 1:1~ 1:done 4:done", "the farm, the far hand-in, what's left of the creepers, the camp")
    local r = p and p.along and p.along["1:1"]
    t:ok(r and r.waits == 4 and r.last.key == "3:done" and r.next.key == "1:done", "it waits for the four fixed ones, not for the camp it's handed in at")
    t:ok(r and r.got > 0 and r.got + r.rest == 7, "some are met on the way: " .. tostring(r and r.got) .. " of 7")
    local g = zone()
    plan(you, g)
    t:eq(#g[6].deps, 1, "the hand-in's own list of what it waits for is back as it was")
    -- As its hand-in is where the trip ends, what's left costs next to nothing extra.
    t:ok(r and r.detour < 150, "on the way back: " .. tostring(r and math.floor(r.detour)) .. " yd out of the way")
end)

ns:Register("test", "spread: the step the arrow leads to, once its fixed places are done, alone in its area, or picked", function(t)
    local you = at(640, 80)
    local only = plan(you, { wide("1:1", field(0, 0, 2000, 1600, 200), 7), step("1:done", { at(-300, 1200) }, { deps = { "1:1" } }) })
    t:ok(only and only[1].goal.key == "1:1" and not only[1].along and only.along == nil, "only its hand-in left: led to")
    t:ok(only and only.spreads and only.spreads["1:1"] ~= nil, "and the plan says it's a spread one, for its card")
    local two = plan(you, { wide("1:1", field(0, 0, 2000, 1600, 200), 7), wide("5:1", field(60, 60, 1900, 1500, 230), 5), step("1:done", { at(-300, 1200) }, { deps = { "1:1" } }) })
    t:ok(two and two.along == nil and #two == 3, "a zone with nothing but spread-out quests: ordinary steps, every one on the route")
    local far = zone()
    far[2], far[3], far[4], far[5] = step("9:1", { at(9000, 9000) }), step("9:2", { at(9000, 9100) }), step("9:3", { at(9100, 9000) }), step("9:4", { at(9100, 9100) })
    local f = plan(you, far)
    t:ok(f and f.along == nil and f[1].goal.key == "1:1", "fixed steps far outside its field don't hold it")
    -- Your pick always wins; a hold of Flow's own doesn't put it back.
    local pick = plan(you, zone(), { first = "1:1", by = "you picked it" })
    t:ok(pick and pick[1].goal.key == "1:1" and not pick[1].along, "you picked it: the arrow leads there")
    t:ok(plan(you, zone(), { first = "1:1" })[1].goal.key == "1:1", "a preview of it too")
    t:ok(plan(you, zone(), { first = "1:1", by = "hearthstone" })[1].goal.key == "1:1", "and a trip you spent your hearthstone on")
    for _, by in ipairs({ "arrived", "settling", "frozen" }) do
        local h = plan(you, zone(), { first = "1:1", by = by })
        t:ok(leads(h, "2:"), by .. ": you're always \"at\" a creeper, that doesn't hold the route")
        t:eq(ns.planner.firstRefused and ns.planner.firstRefused.key, "1:1", by .. ": and the planner says it set the ask aside")
    end
    local k = plan(you, zone(), { keep = "1:1" })
    t:ok(leads(k, "2:") and ns.planner.keepWhy and ns.planner.keepWhy.code == "along", "first in the last plan: not kept, and said why")
    t:eq(plan(you, zone(), { first = "3:done", by = "arrived" })[1].goal.key, "3:done", "a fixed step you're at is held as before")
    With(ns.db.nav, "leadSpread", true, function()
        local s = ns.planner:Plan(you, zone(), { areaFirst = false })
        t:ok(s and s.along == nil, "the setting: led to like any step")
    end)
end)

ns:Register("test", "spread: optional steps, other zones and steps that need it don't hold it", function(t)
    local you = at(640, 80)
    local g = zone()
    g[5].optional = true
    g[#g + 1] = step("6:1", { at(1000, 1000) }, { deps = { "1:done" } })
    local p = plan(you, g)
    local r = p and p.along and p.along["1:1"]
    t:eq(r and r.waits, 3, "not the optional one, not the one that comes after its hand-in")
    -- One on the other side of the zone's line, planned after this zone.
    g = zone()
    local here, away = {}, { ["3:done"] = true }
    for _, s in ipairs(g) do if s.key ~= "3:done" then here[s.key] = true end end
    p = plan(you, g, { here = here, away = away })
    r = p and p.along and p.along["1:1"]
    t:eq(r and r.waits, 3, "a step that's for after this zone")
    local seen
    for _, s in ipairs(p or {}) do
        if s.goal.key == "3:done" then seen = true end
        if s.along then t:ok(not seen, "and it's done before you leave") end
    end
end)

ns:Register("test", "spread: what's left of it is counted by the mobs you pass and how often they drop", function(t)
    local SP = ns.spread
    local left, got = SP.Left(7, 6, 0.35)
    t:ok(left == 5 and got == 2, "six spiders at 35%: two silks")
    left, got = SP.Left(7, 100, 0.35)
    t:ok(left == 0 and got == 7, "never more than you need")
    t:eq(SP.Walk(0, 0.35, 5), 0, "none left: no walk")
    t:ok(SP.Walk(7, 0.3, 4) > SP.Walk(7, 0.3, 16), "thicker ones are a shorter walk")
    t:near(SP.Walk(7, 0.3, 9) / SP.Walk(7, 0.6, 9), 2, 0.01, "half the chance, twice the walk")
    local _, chance, known = SP.Need({ key = "t:k", kind = "kill", text = "Kill Creeper 5/12", left = 7 })
    t:ok(chance == 1 and known, "a kill counts every time")
    -- Where it leads: the thick part near the way on, not the nearest stray.
    local pts = { at(100, 0) }
    for i = 0, 11 do pts[#pts + 1] = at(500 + (i % 4) * 60, math.floor(i / 4) * 60) end
    pts[#pts + 1] = at(-900, 0)
    local goal = wide("t:g", pts, 7)
    local shape = SP.Shape(pts)
    shape.points = pts
    local groups = SP.Groups(goal, shape, { { x = 100, y = 0, points = { pts[1] } }, { x = 590, y = 60, points = {} }, { x = -900, y = 0, points = {} } }, at(0, 0), at(1000, 0))
    t:eq(groups[1].x, 590, "the arrow goes to where they stand thick, on the way to the hand-in")
end)

ns:Register("test", "spread: a hold lets go of it, and turning from it to a fixed step isn't a broken promise", function(t)
    local SP, RW = ns.spread, ns.routeWatch
    local g = wide("1:1", field(0, 0, 2000, 1600, 200), 7)
    local now = { ["1:1"] = { key = "1:1", goal = g, waits = 4, left = 7, rest = 5, got = 2 } }
    With(SP, "now", now, function()
        t:ok(SP.IsAlong("1:1") and not SP.IsAlong("2:1"), "the route's own word on it")
        With(ns.db.nav, "arrivedHold", nil, function()
            With(RW, "heldText", "x", function()
                With(RW, "held", "1:1", function()
                    With(ns.nav, "current", nil, function() RW.Arrived({ ["1:1"] = true }, at(0, 0)) end)
                    t:eq(RW.held, nil, "standing among them doesn't hold the route")
                end)
            end)
        end)
        With(RW, "trip0", { key = "1:1", yards = 900, t = 0 }, function()
            local before = #RW.promisesNow
            local p = RW.CheckPromise({ key = "1:1", text = "creepers", yards = 300, onRoute = true, newToOld = 2000 }, { key = "2:1", text = "farm", yards = 700 }, { t = 60 })
            t:ok(p == nil and #RW.promisesNow == before, "it goes on as you walk to the farm")
        end)
    end)
end)

ns:Register("test", "spread: the tracker, the arrow's panel and the card say it's done on the way", function(t)
    local SP, N, RT = ns.spread, ns.nav, ns.routeTracker
    local g = wide("1:1", field(0, 0, 2000, 1600, 100), 7, { npcs = { "Plains Creeper" }, target = "Surgical Spidersilk", text = "Kill Plains Creeper for Surgical Spidersilk 5/12" })
    local text, around = SP.Words(g, at(500, 500))
    t:eq(text, "On the way: Surgical Spidersilk 5/12", "what and how many")
    t:eq(around, "all around here", "and that they're here; who drops it is in its tooltip (26.53.5)")
    local pages = SP.Words({ item = 5, target = "Kodo Horn", left = 3, points = {}, text = "Kill Bookie Herod, Murkgill Oracle or others for Kodo Horn" })
    t:ok(pages:find("On the way: Kodo Horn", 1, true) == 1 and not pages:find("Bookie", 1, true), "never whom you kill: " .. pages)
    local _, none = SP.Words(g, at(9000, 0))
    t:eq(none, nil, "none around: nothing said of it")
    local r = { key = "1:1", goal = g, waits = 4, left = 7, rest = 5, got = 2, known = true, chance = 0.3, detour = 0, last = { text = "Skonk: turn in" } }
    local why = SP.WhyLine(r)
    t:ok(why:find("the 4 steps here", 1, true) and why:find("After \"Skonk: turn in\"", 1, true) and why:find("about 5 more", 1, true), "its card: why not yet, when, and how many: " .. why)
    With(SP, "now", { ["1:1"] = r }, function()
        t:ok(N:FormatStop(5, g, "5"):find("On the way: Surgical Spidersilk 5/12", 1, true) ~= nil, "its row in the Flow Tracker and the Flow Router")
        local fold = ns.areas.Fold({ { goal = step("a", {}) }, { goal = g, along = r } }, true)
        t:eq(#fold.rows, 2, "it keeps a row of its own")
    end)
    do
        local p = { { goal = step("a", {}) }, { goal = step("b", {}) }, { goal = step("c", {}) }, { goal = g, along = r } }
        local function idx(rows) local o = {}; for i, r in ipairs(rows) do o[i] = r.i end return table.concat(o, " ") end
        local rows, n = RT.Rows(p, { 1, 2 }, 2)
        t:eq(idx(rows) .. " / " .. n, "1 2 4 / 3", "under the steps you walk to, with a row more for it")
        rows, n = RT.Rows(p, { 1, 2, 3, 4 }, 4)
        t:eq(idx(rows) .. " / " .. n, "1 2 3 4 / 4", "listed once")
    end
    t:ok(ns.whyOff.Words({ code = "along" }) ~= nil, "one left off the route says why")
    t:runs("the diagnostics' lines", SP.Lines)
end)

ns:Register("test", "planner: steps that stand together move together", function(t)
    -- Three to kill 80 yd away, a lookout 1,270 off, the camp beyond: one at a time each move of the three made the
    -- trip longer, so it began at the lookout and came back for them (26.52.95).
    local P, you = ns.planner, at(0, 0)
    local function visit(key, x, y) local pts = { at(x, y) } return { key = key, near = 0, points = pts, goal = { key = key, points = pts } } end
    local order = { visit("lolo", -1000, 780), visit("skonk", -810, -150), visit("a", 70, -20), visit("b", 70, -50), visit("c", 110, -100), visit("camp", 100, -720) }
    local before = P._cost(you, order, {})
    P._improve(you, order, {})
    local out = {}
    for i, s in ipairs(order) do out[i] = s.key end
    t:ok(P._cost(you, order, {}) < before, "a shorter trip than the one it began with: " .. table.concat(out, " "))
    t:ok(out[1] == "a" or out[1] == "b" or out[1] == "c", "the three beside you first")
end)
