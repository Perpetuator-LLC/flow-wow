-- Self-test for 0.35.951 (the diagnostics of 13 Dec 2026, 09:43 on 0.35.945): the verdict queue keeps the
-- bank's things when the verdicts are forgotten midway. Same harness as Modules/Tests.lua; anything it
-- touches is put back.

local _, ns = ...

ns:Register("test", "hitches: verdicts forgotten midway are decided again with the bank's things still asked for (0.35.951)", function(t)
    local D = ns.disposition
    t:ok(D and D.WarmStep and D.Warmed and D.WhenWarm and D.WarmLeft, "the warm-up is there")
    if not (D and D.WarmStep and D.Warmed and D.WhenWarm and D.WarmLeft) then return end
    local ran, sawAll = 0, nil
    D:Invalidate()
    t:eq(D.WhenWarm(function() ran = ran + 1; sawAll = D.Warmed(true) end, true), false, "asked with the bank: it waits")
    D.WarmStep(0)                 -- one item, no more
    D:Invalidate()                -- a bag change on the way
    D.WarmStep(0)                 -- begun again
    D:Invalidate()                -- and once more, with the bank already in the queue
    local done = false
    for _ = 1, 20 do
        done = D.WarmStep(100000)
        if done then break end
    end
    t:ok(done, "worked through")
    t:eq(ran, 1, "the function ran, once")
    t:eq(sawAll, true, "and found the bank's things decided when it ran")
    t:eq(D.Warmed(true), true, "all decided, the bank's things too")
    t:eq(D.WarmLeft(), 0, "none left")
    t:ok(type(D.warmAgain) == "number", "how often it began again is counted: " .. tostring(D.warmAgain))
end)
