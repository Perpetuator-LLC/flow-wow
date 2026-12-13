-- Self-tests for 0.35.936: what the diagnostics of 12 Dec (0.35.933) still showed.
--   bags: marks on the slots   Flow Banker's list 45 ms, the take-out list 56 ms   -> verdicts decided again a few
--   flow actions               gear:upgrade 63 ms, money:sell 58 ms                   each frame (D.Warmed); the
--                                                                                     lists and the key wait for it
--   route: gather steps        "every 30 s" 63 ms: a whole refresh, not a frame    -> said so; fewer refreshes
--   mailbox                    "Internal mail database error."                     -> Flow's only near a read of its own
--   arrow                      its way "flipped" passing a gate                    -> another target isn't a flip
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...

ns:Register("test", "hitches: verdicts are decided again a few each frame, and the lists wait for them (0.35.936)", function(t)
    local D = ns.disposition
    t:ok(D and D.Drain and D.Warmed and D.WhenWarm and D.WarmStep, "the warm-up is there")
    if not (D and D.Drain and D.Warmed and D.WhenWarm and D.WarmStep) then return end
    -- Pure: three to an entry, until the budget is gone, always at least one.
    local list, seen, now = { "a", 1, 2, "b", false, false, "c", 3, 4 }, {}, 0
    local function clock() return now end
    local function one(a, bag, slot) seen[#seen + 1] = a .. ":" .. tostring(bag) .. ":" .. tostring(slot); now = now + 2 end
    local i = D.Drain(list, 1, #list, 3, clock, one)
    t:eq(#seen, 2, "two fit in 3 ms at 2 ms each")
    t:eq(seen[2], "b:false:false", "an entry's three values, in order")
    i = D.Drain(list, i, #list, 0, clock, one)
    t:eq(#seen, 3, "no budget left: still one")
    t:eq(D.Drain(list, i, #list, 5, clock, one), i, "nothing left: nothing done")
    t:ok(D.WARM_MS > 0 and D.WARM_MS <= 8, "a frame's share is a few ms: " .. tostring(D.WARM_MS))
    -- The real queue: forgotten, then decided again; a function left with WhenWarm runs once, after.
    local gen, ran = D.gen, 0
    D:Invalidate()
    t:eq(D.gen, gen + 1, "forgetting is counted")
    t:eq(D.Warmed(true), false, "just forgotten: not decided yet")
    t:eq(D.WhenWarm(function() ran = ran + 1 end, true), false, "so a function waits")
    t:eq(ran, 0, "and hasn't run")
    local done = false
    for _ = 1, 20 do
        done = D.WarmStep(100000)
        if done then break end
    end
    t:ok(done, "worked through (one frame here, with a budget no frame has)")
    t:eq(ran, 1, "the function ran, once")
    t:eq(D.Warmed(true), true, "all decided, the bank's things too")
    t:eq(D.WarmLeft(), 0, "none left")
    ran = 0
    t:eq(D.WhenWarm(function() ran = ran + 1 end, true), true, "already decided: at once")
    t:eq(ran, 1, "run there and then")
    -- The bag marks wait; so does the bank's own pass.
    local B = ns.bagIcons
    t:eq(B.TickWork(true, true, true, false, 0.5, false), "wait", "changed, still deciding: wait (asked again next frame)")
    t:eq(B.TickWork(true, true, true, false, 0.5, true), "all", "changed, all decided: the lists and the slots")
    t:eq(B.TickWork(true, false, false, false, 0.5, false), "later", "nothing showing: later, as before")
    t:eq(B.TickWork(false, false, true, true, 0.5, false), nil, "the bank open, still deciding: its pass waits")
    t:eq(B.TickWork(false, false, true, true, 0.5, true), "bank", "decided: its slots gone over")
    t:eq(B.TickWork(false, true, true, false, 0.05, false), "slots", "the now-and-then pass of your bags' slots goes on (a few a frame itself)")
end)

ns:Register("test", "hitches: the Flow key's upgrade check and selling errand go by their last answer while Flow decides (0.35.936)", function(t)
    local X, MM = ns.actions, ns.moneyMode
    t:ok(X and X.WhileDeciding, "the upgrade check has the rule")
    if X and X.WhileDeciding then
        local last = { { id = 1 } }
        t:eq(X.WhileDeciding(last, false), last, "the answer before stands")
        t:eq(#X.WhileDeciding(last, true), 0, "what you wear changed: nothing, never what you just put on")
        t:eq(#X.WhileDeciding(nil, false), 0, "no answer yet: nothing")
    end
    t:ok(MM and MM.CountNow, "the selling errand has the rule")
    if MM and MM.CountNow then
        t:eq(MM.CountNow(false, true, false), "keep", "counted within the second: keep")
        t:eq(MM.CountNow(true, true, false), "count", "due, all decided: count")
        t:eq(MM.CountNow(true, false, false), "keep", "due, still deciding: the last count stands")
        t:eq(MM.CountNow(true, false, true), "nothing yet", "just arrived, still deciding: nothing yet")
        t:eq(MM.CountNow(true, true, true), "count", "just arrived, all decided: count")
    end
end)

ns:Register("test", "route: a refresh with no event waits a minute from any refresh; Flow Banker asks for one only with news (0.35.936)", function(t)
    local N, K = ns.nav, ns.banker
    t:ok(N.QuietDue, "the rule is there")
    if N.QuietDue then
        t:eq(N.QuietDue(61, 500, 60), true, "a minute with nothing gathered: due")
        t:eq(N.QuietDue(61, 5, 60), false, "an event had it gathered 5 s ago: not again")
        t:eq(N.QuietDue(30, 500, 60), false, "half a minute: not yet")
        t:eq(N.QuietDue(61, nil, 60), true, "never gathered: due")
    end
    t:ok(K and K.LookSays, "Flow Banker says what a look found")
    if K and K.LookSays then
        local take = { { id = 1, action = "sell" }, { id = 2, action = "ah" } }
        t:eq(K.LookSays(nil, 3, take), "no look yet", "before the first look")
        t:eq(K.LookSays(4, 12, take), K.LookSays(4, 12, { { id = 9, action = "sell" }, { id = 8, action = "ah" } }), "the same counts: nothing new")
        t:ok(K.LookSays(4, 12, take) ~= K.LookSays(5, 12, take), "another stack to put away: news")
        t:ok(K.LookSays(4, 12, take) ~= K.LookSays(4, 11, take), "a slot fewer: news")
        t:ok(K.LookSays(4, 12, take) ~= K.LookSays(4, 12, { take[1] }), "less to take out: news")
        t:ok(K.LookSays(4, nil, {}):find("nil free", 1, true) ~= nil, "free slots unknown: said, no error")
    end
end)

ns:Register("test", "arrow: passing a gate isn't a flip, a trail you follow has some give, a flip says both reasons (0.35.936)", function(t)
    local RW, N = ns.routeWatch, ns.nav
    -- 12 Dec 17:49, Turn in: Going, Going, Guano!: the trail to the gate, the gate, the trail to the step.
    t:eq(RW.HowChange({ key = "s", how = "gate", prev = "path", at = 10, target = "gate 100,200" }, "s", "path", 12, nil, "step"), "new",
        "through the gate, on to the step: a new start")
    t:eq(RW.HowChange({ key = "s", how = "gate", prev = "path", at = 10, target = "gate 100,200" }, "s", "path", 12, nil, "gate 300,400"), "new",
        "the next gate: a new start")
    t:eq(RW.HowChange({ key = "s", how = "direct", prev = "path", at = 10, target = "step" }, "s", "path", 12, nil, "step"), "flip",
        "the same target, back within seconds: a flip")
    t:eq(RW.HowChange({ key = "s", how = "direct", prev = "path", at = 10 }, "s", "path", 12), "flip", "no target told (older callers): as before")
    t:eq(N.ArrowTarget(nil, nil, nil), "step", "nothing on the way: the step")
    t:eq(N.ArrowTarget(nil, nil, { points = { { wx = 100.4, wy = 200.2 } } }), "gate 100,200", "a gate, by its place")
    t:eq(N.ArrowTarget(nil, nil, { points = {}, unknown = true }), "step", "no gate known: the step")
    t:eq(N.ArrowTarget(nil, { kind = "fly" }, { points = { { wx = 1, wy = 2 } } }), "fly", "a flight master first")
    t:eq(N.ArrowTarget({ point = {} }, nil, nil), "ride", "someone who carries you")
    t:eq(N.TrailStart(false), N.TRAIL_START, "a new trail: picked up close to you")
    t:ok(N.TrailStart(true) > 60, "the one you follow: kept past the 60 yd at which it's planned again (" .. tostring(N.TrailStart(true)) .. ")")
    t:eq(RW.FlipWhy("direct", "no trail near you", "path", "a trail you've walked", 212),
        "direct: no trail near you (after path: a trail you've walked; about 200 yd away)", "both ways, their reasons, how far")
    t:eq(RW.FlipWhy("direct", "close by"), "direct: close by", "nothing more known: as it was")
    t:eq(RW.FlipWhy("gate", nil, "path", "x", 5), nil, "no reason: none kept")
end)
