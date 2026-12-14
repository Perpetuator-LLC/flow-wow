-- Self-tests for 0.35.951: "arrow: the arrow's way for one step flipped back and forth" x90 (the diagnostics of
-- 13 Dec 2026). Every flip kept since 0.35.936 was "direct: close by" against "path: a trail you've walked"
-- with the step under 50 yd away: the two rules for a step indoors and one that isn't, swapped as the
-- game's "are you indoors" changed in a doorway. The answer is held now, and the record says what it was.
-- Same harness as Modules/Tests.lua; nothing saved is touched.

local _, ns = ...

ns:Register("test", "arrow: indoors or not is held for a step, so a doorway doesn't flip the arrow's way (0.35.951)", function(t)
    local N, RW = ns.nav, ns.routeWatch
    t:ok(N.InsideHeld and N.HowWhyFull and N.INSIDE_SECS, "the rule is there")
    if not (N.InsideHeld and N.HowWhyFull) then return end
    t:ok(N.INSIDE_SECS > RW.HOW_SECS, "held longer than the time within which a change back counts as a flip: "
        .. tostring(N.INSIDE_SECS) .. " s against " .. tostring(RW.HOW_SECS))
    local h = {}
    t:eq(N.InsideHeld(h, "s", 100, true, 12), true, "a new step: the reading as it is (the step is indoors, you're outside)")
    t:eq(N.InsideHeld(h, "s", 101, false, 12), true, "a second later the game says you're indoors: not yet")
    t:eq(N.InsideHeld(h, "s", 102, true, 12), true, "and outside again (the doorway): nothing changed")
    t:eq(N.InsideHeld(h, "s", 103, false, 12), true, "indoors again: the wait starts over")
    t:eq(N.InsideHeld(h, "s", 114, false, 12), true, "11 s of it: still the trail in")
    t:eq(N.InsideHeld(h, "s", 115, false, 12), false, "12 s of it: you're in, straight at the step")
    t:eq(N.InsideHeld(h, "s", 116, true, 12), false, "a step back out: not at once")
    t:eq(N.InsideHeld(h, "s", 129, true, 12), true, "out for good: the trail in again")
    t:eq(N.InsideHeld(h, "other", 130, false, 12), false, "another step: its own reading at once")
    t:eq(N.InsideHeld(h, "s", 131, true, 12), true, "and back to the first: at once too (it's a new start)")
    -- Whatever the readings do, the answer for one step never changes twice within the flip window.
    local g, last, lastAt, tooSoon = {}, nil, nil, 0
    for i = 0, 400 do
        local now = 1000 + i * 0.5
        -- (On and off every second or so, never standing; but for 40 s in the middle it stands at "no".)
        local reading = (i % 3 == 0) and not (i > 100 and i < 180)
        local v = N.InsideHeld(g, "k", now, reading)
        if last ~= nil and v ~= last then
            if lastAt and now - lastAt <= RW.HOW_SECS then tooSoon = tooSoon + 1 end
            lastAt = now
        end
        last = v
    end
    t:eq(tooSoon, 0, "400 readings going back and forth: no two changes within the flip window")
    t:ok(lastAt ~= nil, "(and it did change when a reading stood)")
    -- The record says what chose the rule.
    t:eq(N.HowWhyFull("a trail you've walked", "the step is indoors, you're outside", false),
        "a trail you've walked [the step is indoors, you're outside]", "indoors or not, beside the reason")
    t:eq(N.HowWhyFull("a trail you've walked", nil, true), "a trail you've walked [along the giver's path]", "a giver's path")
    t:eq(N.HowWhyFull("close by", nil, false), "close by", "neither: the reason as it was")
    t:eq(N.HowWhyFull(nil, "x", true), nil, "no reason: none")
    t:eq(RW.FlipWhy("path", N.HowWhyFull("a trail you've walked", "the step is indoors, you're outside", false), "direct", "close by", 12),
        "path: a trail you've walked [the step is indoors, you're outside] (after direct: close by; about 0 yd away)", "as a flip would be kept")
end)
