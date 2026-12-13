-- Self-tests for the farming log (0.35.932, Modules/Items/FarmLog.lua): what you loot and the time you're
-- out, by zone and by where it came from, priced when it's shown.
-- "What other information can we start to gather ... to make some gold on the auction house?"
-- Same harness as Modules/Tests.lua. Pure parts only: nothing saved is touched.

local _, ns = ...

ns:Register("test", "farming log: the game's loot line, and where the loot came from", function(t)
    local F = ns.farmLog
    local one, many = "You receive loot: %s.", "You receive loot: %sx%d."
    local link = "|cffffffff|Hitem:4232::::::::20:::::|h[Medium Hide]|h|r"
    local id, n = F.ParseLoot("You receive loot: " .. link .. "x3.", one, many)
    t:eq(id, 4232, "the item of a loot line")
    t:eq(n, 3, "and how many")
    id, n = F.ParseLoot("You receive loot: " .. link .. ".", one, many)
    t:eq(id, 4232, "one of it")
    t:eq(n, 1, "counts as 1")
    t:eq(F.ParseLoot("Thrall receives loot: " .. link .. ".", one, many), nil, "someone else's loot isn't yours")
    t:eq(F.ParseLoot("You create: " .. link .. ".", one, many), nil, "nor is something you made")
    t:eq(F.ParseLoot(nil, one, many), nil, "a line the game hides: nothing")
    t:eq(F.Kind("Creature-0-1-2-3-4-5", false), "corpse", "a creature: a corpse")
    t:eq(F.Kind("GameObject-0-1-2-3-4-5", false), "object", "a node or a chest")
    t:eq(F.Kind("Item-1-2", false), "item", "a box from your bags")
    t:eq(F.Kind(nil, true), "fish", "fishing")
    t:eq(F.Kind(nil, false), "?", "not said")
    t:eq(F.Source("corpse", nil, false, false), "kills", "a corpse's first loot: the kill")
    t:eq(F.Source("corpse", nil, true, false), "skinning", "the same corpse again: skinning it")
    t:eq(F.Source("corpse", nil, false, true), "skinning", "a gathering profession just cast on it: skinning (someone else's kill)")
    t:eq(F.Source("corpse", "Herbalism", true, false), "herbs", "a herb off a corpse is still a herb")
    t:eq(F.Source("object", "Mining", false, false), "mining", "ore from a vein")
    t:eq(F.Source("object", nil, false, false), "chests", "anything else from an object: a chest")
    t:eq(F.Source("fish", nil, false, false), "fishing", "fishing")
    t:eq(F.Source("item", nil, false, false), nil, "out of a box from your bags: left out (the box was counted)")
    t:eq(F.Source("?", nil, false, false), "other", "no window before it: other")
end)

ns:Register("test", "farming log: time counts only out in the world and while you do something", function(t)
    local F = ns.farmLog
    t:eq(F.Counts(1000, 900, false, false, false), true, "moved 100 s ago, out of town: counts")
    t:eq(F.Counts(1000, 600, false, false, false), false, "nothing for 400 s: away from the keys")
    t:eq(F.Counts(1000, 990, true, false, false), false, "resting in a town: not farming")
    t:eq(F.Counts(1000, 990, false, true, false), false, "on a flight: no")
    t:eq(F.Counts(1000, 990, false, false, true), false, "dead: no")
    t:eq(F.Counts(1000, nil, false, false, false), false, "nothing done yet: no")
end)

ns:Register("test", "farming log: gold an hour by zone, priced when it's shown", function(t)
    local F = ns.farmLog
    local d = {}
    F.AddItem(d, 20261210, "Thousand Needles", "skinning", 4232, 20)
    F.AddItem(d, 20261211, "Thousand Needles", "skinning", 4232, 20)
    F.AddItem(d, 20261211, "Thousand Needles", "kills", 111, 5)
    F.AddItem(d, 20261211, "Thousand Needles", "kills", 222, 2)
    F.AddTime(d, 20261210, "Thousand Needles", 1800); F.AddTime(d, 20261211, "Thousand Needles", 1800)
    F.AddCoin(d, 20261211, "Thousand Needles", 500)
    F.AddItem(d, 20261211, "Desolace", "herbs", 333, 10)
    F.AddTime(d, 20261211, "Desolace", 300)
    F.AddItem(d, 20261101, "Mulgore", "kills", 111, 99)
    local function value(id) return ({ [4232] = 400, [111] = 100, [333] = 50 })[id] end
    local rows = F.Rows(d, 20261205, value)
    t:eq(#rows, 2, "two zones this week (the one from November is too old)")
    local r = rows[1]
    t:eq(r.zone, "Thousand Needles", "the zone with an hourly rate first")
    t:eq(r.secs, 3600, "an hour there over two days")
    t:eq(r.by.skinning, 16000, "40 hides at 4s")
    t:eq(r.by.kills, 500, "5 drops at 1s")
    t:eq(r.unpriced, 2, "2 things Flow has no price for, said and not counted")
    t:eq(r.total, 17000, "with the 5s of coin")
    t:near(r.perHour, 17000, 0.01, "1g 70s an hour")
    t:eq(r.items[1].id, 4232, "what brought most first")
    t:eq(rows[2].perHour, nil, "5 minutes in Desolace: too short for an hourly rate")
    t:eq(rows[2].total, 500, "its herbs still counted")
    local line = F.Line(r, function(c) return math.floor(c) .. "c" end, function(id) return "item" .. id end)
    t:ok(line:find("Thousand Needles: 1.0 h, 17000c (17000c an hour)", 1, true) and line:find("skinning 16000c", 1, true)
        and line:find("coin 500c", 1, true) and line:find("item4232 x40", 1, true) and line:find("2 thing(s) with no price", 1, true), "a zone in one line: " .. line)
    F.Trim(d, 20261205)
    t:eq(d[20261101], nil, "old days go")
    t:ok(d[20261210] ~= nil, "this week's stay")
    local ok, lines = pcall(F.Lines, 7)
    t:ok(ok and tostring(lines[1]):find("Flow: farming", 1, true) ~= nil, "the diagnostics' lines build" .. (ok and "" or (": " .. tostring(lines))))
    t:ok(type(ns.commands.farming) == "function", "/flow farming")
    t:ok(F.Value(999999903) == nil or type(F.Value(999999903)) == "number", "an item nobody knows has no price, and that's no error")
end)
