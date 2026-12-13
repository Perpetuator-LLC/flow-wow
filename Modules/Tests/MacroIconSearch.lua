-- Self-tests for the macro icon search (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "macro icon search: names, files and filters", function(t)
    local MI = ns.macroIcons
    t:eq(MI.Norm("  Fire BALL "), "fire ball", "typed words trimmed, lower case")
    t:eq(MI.FileName("Interface\\Icons\\Spell_Fire_FlameBolt.blp"), "spell_fire_flamebolt", "a path's file name")
    t:eq(MI.FileName(135808), nil, "a file number has no name")
    local idx = MI.NewIndex()
    t:ok(MI.AddRow(idx, "Fireball", "spell", 1), "a spell added")
    t:ok(not MI.AddRow(idx, "Fireball", "spell", 1), "the same one again: left out")
    MI.AddRow(idx, "Fire Oil", "item", 2)
    MI.AddFile(idx, "Interface\\Icons\\Spell_Fire_Fireball02")
    local job = MI.Matcher("fire", "all", idx)
    t:ok(MI.Step(job, 50, 200), "a small search ends in one slice")
    t:eq(#job.out, 3, "All: spells, items and file names")
    job = MI.Matcher("fire", "items", idx)
    MI.Step(job, 50, 200)
    t:eq(job.out[1], 2, "Items: the item only"); t:eq(#job.out, 1, "and nothing else")
    job = MI.Matcher("fire ball", "spells", idx)
    MI.Step(job, 50, 200)
    t:eq(#job.out, 1, "every word must match")
    job = MI.Matcher("fire", "all", idx)
    t:ok(not MI.Step(job, 1, 200), "capped: one new match a slice, more to come")
    t:eq(MI.Hint(0, true), "No icon matches.", "nothing found: said so")
    t:eq(MI.Hint(2, true), "2 matches", "the count")
end)
