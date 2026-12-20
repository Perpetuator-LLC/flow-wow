-- Self-tests for Flow's version numbers (26.51.1, Help.lua). From 2026-12-20 a version is the year, the ISO
-- week and a count within the week (26.51.1), after 0.35.1053. Versions are compared number by number,
-- never as text, and the "once a version" checks (the self-tests, the dungeon pictures) ask only for a change.

local _, ns = ...

ns:Register("test", "version: year.week.patch orders after 0.35.x, number by number", function(t)
    local after = ns.VersionAfter
    t:ok(after("26.51.1", "0.35.1052"), "26.51.1 after 0.35.1052")
    t:ok(after("26.51.1", "0.35.1053"), "26.51.1 after 0.35.1053, the last of the old numbers")
    t:ok(after("26.51.1", "0.35.745"), "and after the last release, 0.35.745")
    t:ok(after("26.52.1", "26.51.9"), "a new week after the last week's highest")
    t:ok(after("26.51.10", "26.51.9"), "the tenth change of a week after the ninth (as text it would be before)")
    t:ok(after("27.1.1", "26.52.3"), "a new year after the old year's last week")
    t:ok(not after("0.35.1052", "26.51.1"), "and never the other way round")
    t:ok(not after("26.51.1", "26.51.1"), "the same version isn't later")
    t:ok(after("26.51.1", "26.51"), "a missing part counts as 0")
    t:ok(not after("?", "26.51.1") and not after("26.51.1", "?"), "an unknown version is never later or earlier")
    t:eq(table.concat(ns.VersionParts("v26.51.12"), ","), "26,51,12", "a tag's v is read past")
end)

ns:Register("test", "version: a jump to the new numbers still runs the once-a-version checks", function(t)
    t:ok(ns.tests.Due({ version = "0.35.1053", failed = 0 }, "26.51.1"), "self-tests: 0.35.1053 to 26.51.1 is a new version")
    t:ok(not ns.tests.Due({ version = "26.51.1", failed = 0 }, "26.51.1"), "self-tests: 26.51.1 passed, not again")
    local DA = ns.dungeonArt
    if DA and DA.Due then
        t:ok(DA.Due("0.35.1053", "26.51.1"), "dungeon pictures: looked for again with the new version")
        t:ok(not DA.Due("26.51.1", "26.51.1"), "dungeon pictures: not twice in one version")
    end
    local v = ns.Version and ns.Version()
    t:ok(type(v) == "string" and #ns.VersionParts(v) == 3, "Flow's own version has three numbers: " .. tostring(v))
end)
