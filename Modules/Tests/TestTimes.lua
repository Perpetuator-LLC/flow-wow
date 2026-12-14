-- Self-tests for 0.35.947 (the diagnostics of 13 Dec 2026: the self-tests took 8.5 s of a 9.4 s reload).
--   * the verdicts on your bags are put back after a test that forgot them, so the next one doesn't
--     decide every bag and bank item again;
--   * a run says where its time went by area, and what the forgetting tests cost.
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...

ns:Register("test", "tests: the verdicts on your bags are put back after a test that forgot them (0.35.947)", function(t)
    local D = ns.disposition
    t:ok(D and D.TestKeep and D.TestBack, "the keeper is there")
    if not (D and D.TestKeep and D.TestBack) then return end
    -- (The harness keeps them around every test; this one uses the pair itself, and leaves them all
    -- decided again at its end.)
    for _ = 1, 20 do if D.WarmStep(100000) then break end end
    t:eq(D.Warmed(), true, "all decided to begin with")
    local gen = D.gen
    D.TestKeep()
    t:eq(D.TestBack(), false, "nothing forgotten: nothing to put back")
    D.TestKeep()
    D:Invalidate()
    t:eq(D.Warmed(), false, "forgotten: not decided")
    t:eq(D.TestBack(), true, "forgotten in between: put back")
    t:eq(D.Warmed(), true, "and all decided again, with nothing decided twice")
    t:eq(D.WarmLeft(), 0, "none left to decide")
    t:eq(D.gen, gen + 1, "the forgetting is still counted (whoever goes by the count looks again)")
    t:eq(D.TestBack(), false, "a second put-back without a keep does nothing")
    -- Still deciding when kept: from the start afterwards, as after any change.
    D:Invalidate()
    D.TestKeep()
    D:Invalidate()
    t:eq(D.TestBack(), true, "put back")
    t:eq(D.Warmed(), false, "it wasn't all decided before, so it isn't now")
    for _ = 1, 20 do if D.WarmStep(100000) then break end end
    t:eq(D.Warmed(), true, "and is worked through as ever")
end)

ns:Register("test", "tests: a run says where its time went by area, and what forgetting the verdicts cost (0.35.947)", function(t)
    local T = ns.tests
    t:ok(T.Areas and T.AreasText and T.ForgotText, "the record is there")
    if not (T.Areas and T.AreasText and T.ForgotText) then return end
    local times = { ["click: a"] = 30, ["click: b"] = 20, ["banker: c"] = 45, ["route: d: with a colon"] = 5, ["no colon here"] = 1 }
    local list = T.Areas(times, 3)
    t:eq(#list, 3, "the most, at most three")
    t:eq(list[1][1], "click", "the area is the name up to its first colon")
    t:eq(list[1][2], 50, "its tests' time together")
    t:eq(list[1][3], 2, "and how many they are")
    t:eq(list[2][1], "banker", "then the next")
    t:eq(T.AreasText(list), "by area (tests in it): click 50 ms (2); banker 45 ms (1); route 5 ms (1)", "said in one line")
    t:eq(T.Areas(times, 10)[4][1], "(no area)", "a name with no colon has an area too (the fourth of four areas)")
    t:eq(T.AreasText({}), nil, "none: nothing")
    t:eq(T.ForgotText(0, 0), nil, "no test forgot them: nothing said")
    t:eq(T.ForgotText(3, 412.4), "3 test(s) forgot the verdicts on your bags (put back after each), 412 ms together", "said with its cost")
    -- The slowest line carries both.
    local slow = T.Slowest({ a = 10, b = 50 }, 5)
    slow.areas, slow.forgot, slow.forgotMs = list, 2, 80
    local text = T.SlowestText(slow)
    t:ok(text:find("slowest tests: b 50 ms; a 10 ms", 1, true) == 1, "the slowest first: " .. text)
    t:ok(text:find("\n  by area (tests in it): click 50 ms (2)", 1, true) ~= nil, "then by area")
    t:ok(text:find("\n  2 test(s) forgot the verdicts", 1, true) ~= nil, "then the forgetting")
    t:ok(T.SLOWEST >= 20, "enough of the slowest are kept to see past the first dozen: " .. tostring(T.SLOWEST))
end)
