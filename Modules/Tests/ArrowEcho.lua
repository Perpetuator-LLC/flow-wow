-- Self-tests: the profession echo's place under the main arrow (unreleased). Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); pure, nothing to put back.
--
-- "The same arrow underneath that would point in different directions, but when it got close to
-- pointing the same way, it offset." Within ECHO_SPREAD it's tucked under the main arrow; past it it
-- slides out below; ECHO_BAND keeps it from flapping at the edge.

local _, ns = ...

ns:Register("test", "profession echo: the spread between two headings, the short way round", function(t)
    local N = ns.nav
    t:near(N.EchoSpread(0, math.rad(20)), math.rad(20), 0.0001, "20 degrees apart")
    t:near(N.EchoSpread(math.rad(20), 0), math.rad(20), 0.0001, "either way round")
    t:near(N.EchoSpread(math.rad(350), math.rad(10)), math.rad(20), 0.0001, "across north: 20, not 340")
    t:near(N.EchoSpread(0, math.pi), math.pi, 0.0001, "opposite: half a turn")
    t:near(N.EchoSpread(0, 4 * math.pi + 0.1), 0.1, 0.0001, "whole turns don't count")
    t:eq(N.EchoSpread(nil, 1), nil, "no main heading: not known")
    t:eq(N.EchoSpread(1, nil), nil, "no profession heading: not known")
end)

ns:Register("test", "profession echo: tucked within 30 degrees, slid past it, a 5-degree band, slid when not known", function(t)
    local N = ns.nav
    local d = math.rad
    t:ok(not N.EchoSlid(d(10), nil), "10 degrees, first look: tucked under")
    t:ok(not N.EchoSlid(d(29), nil), "29: tucked")
    t:ok(N.EchoSlid(d(31), nil), "31: slid out")
    -- The band: the last place holds between 25 and 35.
    t:ok(not N.EchoSlid(d(33), false), "tucked, now 33: stays tucked (inside 35)")
    t:ok(N.EchoSlid(d(36), false), "tucked, now 36: slides out")
    t:ok(N.EchoSlid(d(27), true), "slid, now 27: stays slid (outside 25)")
    t:ok(not N.EchoSlid(d(24), true), "slid, now 24: tucks back under")
    t:ok(N.EchoSlid(nil, false), "no spread (no main heading): slid, nothing to tuck under")
    t:ok(N.EchoSlid(0 / 0, false), "a spread that isn't a number: slid")
    t:ok(N.EchoSlid(math.huge, nil), "an endless spread: slid")
    t:ok(not N.EchoSlid(-d(10), nil), "a negative spread counts by its size")
end)

ns:Register("test", "profession echo: how far under the main arrow it sits", function(t)
    local N = ns.nav
    t:eq(N.EchoDrop(56, false), N.ECHO_NEST, "tucked: a little under its middle")
    t:eq(N.EchoDrop(56, nil), N.ECHO_NEST, "not decided yet: tucked")
    t:eq(N.EchoDrop(56, true), 56 + N.ARROW_GAP, "slid: below the main arrow, a gap between")
    t:eq(N.EchoDrop(nil, true), 56 + N.ARROW_GAP, "no size: the main arrow's usual 56")
    t:ok(N.ECHO_NEST < 56 / 2, "tucked, it overlaps the main arrow")
    t:ok(N.ECHO_ALPHA > 0 and N.ECHO_ALPHA < 1, "see-through")
end)
