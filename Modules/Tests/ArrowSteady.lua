-- Self-tests for 26.53.18: "the arrow's way for one step flipped back and forth" x133 (the diagnostics of 28 Dec): a trail
-- taken some 100 yd from a step and dropped at once for being close by, and a gate you fight beside. Points and distances
-- are the tests' own; nothing of the game's is stood in for.

local _, ns = ...

-- A straight trail along y = 0, a point each 15 yd from x = 0.
local function trail(points)
    local xs, ys, nodes = {}, {}, {}
    for i = 1, points do xs[i], ys[i], nodes[i] = (i - 1) * 15, 0, i end
    return nodes, xs, ys
end

ns:Register("test", "arrow: a trail you'd be off again in seconds isn't taken (26.53.18)", function(t)
    local N = ns.nav
    local nodes, xs, ys = trail(40)
    local function brief(tx, speed, n) return (N.TrailSoonOver(n or nodes, xs, ys, 0, 0, tx, 0, speed)) end
    t:ok(brief(110, 7), "110 yd from the step, on foot: close by in 30 yd, so straight")
    t:ok(not brief(300, 7), "300 yd: it leads for 220, taken")
    t:ok(brief(200, 14), "200 yd, mounted: close by in 9 s, straight")
    t:ok(not brief(200, 7), "the same on foot: 17 s, taken")
    t:ok(not brief(400, 14), "mounted, 400 yd: taken")
    t:ok(brief(200, 0) == brief(200, 7), "standing still counts as a run")
    t:ok(brief(500, nil, { 1, 2, 3 }), "a trail that ends after 30 yd, the step far off: not taken")
    -- One that goes a long way round close to the step (a cliff between) still leads.
    local wx, wy, way = { 0, 0, 0, 100 }, { 0, 60, 120, 120 }, { 1, 2, 3, 4 }
    t:ok(not (N.TrailSoonOver(way, wx, wy, 0, 0, 100, 0, 7)), "120 yd to the side first, the step 100 yd off: taken")
    t:ok((N.TrailSoonOver({}, xs, ys, 0, 0, 500, 0, 7)), "no points: nothing to take")
end)

ns:Register("test", "arrow: near a step its way changes at most once within a flip's window, at any speed (26.53.18)", function(t)
    local N, RW = ns.nav, ns.routeWatch
    t:eq(N.CloseEnough(79, false), true, "79 yd: straight, as before")
    t:eq(N.CloseEnough(79, false, true), false, "a trail taken seconds ago: goes on")
    t:eq(N.CloseEnough(39, false, true), true, "nearly there: straight, whatever was taken")
    t:eq(N.CloseEnough(119, true), true, "straight a moment ago: still, to 120")
    -- Walk to a step along a trail that only comes within reach `from` yards out, by the arrow's own rules.
    local nodes, xs, ys = trail(60)
    local target = 59 * 15
    local worst, taken = 0, 0
    for _, speed in ipairs({ 7, 9.8, 14 }) do
        for from = 60, 400, 10 do
            local way, last, near, flips = nil, nil, false, 0
            for tick = 0, 600 do
                local now, d = tick * 0.1, 420 - speed * tick * 0.1
                if d < 5 then break end
                local on = way ~= nil and way.how == "path"
                local held = on and now - way.at < N.WAY_HOLD
                local how = on and "path" or "direct"
                if N.CloseEnough(d, near, held) then how, near = "direct", true
                else
                    near = false
                    if not on and d <= from then
                        local first = math.floor((target - d) / 15) + 1
                        local rest = {}
                        for i = first, #nodes do rest[#rest + 1] = i end
                        if not N.TrailSoonOver(rest, xs, ys, target - d, 0, target, 0, speed) then how = "path"; taken = taken + 1 end
                    end
                end
                way = N.NextWay(way, "s", how, now)
                local c = RW.HowChange(last, "s", how, now)
                if c == "flip" then flips = flips + 1 end
                if c ~= "same" then last = { key = "s", how = how, prev = last and last.how or nil, at = now } end
            end
            worst = math.max(worst, flips)
        end
    end
    t:eq(worst, 0, "a trail in reach from 60 to 400 yd out, on foot, faster and mounted: no flip")
    t:ok(taken > 0, "(and the far ones were taken: " .. taken .. ")")
end)

ns:Register("test", "arrow: beside a gate it doesn't swap between the gate and the step (26.53.18)", function(t)
    local N = ns.nav
    local gate, other = { wx = 100, wy = 200 }, { wx = 400, wy = 200 }
    local past, kept = N.ThroughGate(nil, "s", gate, 30)
    t:ok(not past and kept == nil, "30 yd from it: lead to the gate")
    past, kept = N.ThroughGate(kept, "s", gate, 11)
    t:ok(past and kept ~= nil, "at it: on to the step")
    local swaps, was = 0, true
    for _, d in ipairs({ 13, 11, 25, 12, 40, 9, 55 }) do
        past, kept = N.ThroughGate(kept, "s", gate, d)
        if past ~= was then swaps = swaps + 1 end
        was = past
    end
    t:eq(swaps, 0, "fighting within 55 yd of it: always the step")
    t:ok(not (N.ThroughGate(kept, "s", other, 40)), "another gate further on: led to")
    t:ok(not (N.ThroughGate(kept, "another step", gate, 40)), "another step: a new start")
    t:ok(not (N.ThroughGate(kept, "s", gate, 61)), "well away from it again: the gate once more")
end)
