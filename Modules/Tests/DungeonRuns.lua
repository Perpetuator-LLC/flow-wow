-- Self-tests for the dungeon run tracker in Flow Dungeon Quests (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "dungeon runs: bosses killed this visit and your run times, in words", function(t)
    local DW = ns.dungeonWindow
    t:eq(DW.TimeText(1), "1 minute", "one minute")
    t:eq(DW.TimeText(40.2), "40 minutes", "minutes")
    t:eq(DW.TimeText(60), "1 hour", "an hour")
    t:eq(DW.TimeText(125), "2 hours 5 minutes", "hours and minutes")
    t:eq(DW.KillsText(nil), nil, "not inside: no bosses line")
    t:eq(DW.KillsText({}), "No boss killed yet this visit.", "none yet")
    t:eq(DW.KillsText({ "Mutanus", "Kresh" }), "Bosses killed (2): Mutanus, Kresh", "the kills, in order")
    t:eq(DW.TimesText(nil), "Last run here: time not known yet.", "no runs yet")
    t:eq(DW.TimesText({ avg = 42, n = 3, last = 38 }), "Last run here: 38 minutes. Your runs here: about 42 minutes (3 runs).", "last and average")
    t:eq(DW.TimesText({ avg = 30, n = 1 }), "Your runs here: about 30 minutes (1 run).", "an old record without its last run")
end)
