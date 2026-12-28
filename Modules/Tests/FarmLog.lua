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

ns:Register("test", "farming log: gear and cloth off a corpse are never skinning, and a herb Flow has no source for is a herb (26.53.16)", function(t)
    local F = ns.farmLog
    t:eq(F.Is(4, 1), "loot", "armor is loot"); t:eq(F.Is(2, 7), "loot", "a weapon too"); t:eq(F.Is(7, 5), "loot", "cloth too")
    t:eq(F.Is(7, 6), "leather", "leather and hides"); t:eq(F.Is(7, 9), "herb", "herbs"); t:eq(F.Is(7, 7), "ore", "metal and stone")
    t:eq(F.Is(7, 11), "thing", "the rest of the trade goods could be either"); t:eq(F.Is(nil), nil, "not known is not known")
    t:eq(F.Source("corpse", nil, true, false, "loot"), "kills", "a second look at a corpse for the pants you left: the kill's")
    t:eq(F.Source("corpse", nil, true, "Skinning", "loot"), "kills", "also when you skinned something a moment before")
    t:eq(F.Source("corpse", nil, true, "Skinning", "thing"), "skinning", "a scale after a Skinning cast: skinned")
    t:eq(F.Source("corpse", nil, true, false, "thing"), "kills", "the same with no cast: what you left")
    t:eq(F.Source("corpse", nil, true, false, "leather"), "skinning", "leather from a second look is skinned even with no cast seen")
    t:eq(F.Source("corpse", nil, false, false, "leather"), "kills", "a hide that dropped with the first loot is the kill's")
    t:eq(F.Source("corpse", nil, true, "Engineering", "ore"), "salvage", "any gathering profession on a corpse has its own source")
    t:eq(F.Source("object", nil, false, false, "herb"), "herbs", "Fadeleaf from its plant: herbs, not a chest")
    t:eq(F.Source("object", nil, false, "Mining", "thing"), "mining", "a gem out of a vein: mining")
    t:eq(F.Source("object", nil, false, "Mining", "loot"), "chests", "cloth from an object: a chest")
    t:eq(F.Reread("skinning", "loot"), "kills", "what was kept wrong before is read right")
    t:eq(F.Reread("chests", "herb"), "herbs", "herbs too"); t:eq(F.Reread("chests", "ore"), "mining", "and ore")
    t:eq(F.Reread("skinning", "leather"), "skinning", "leather stays"); t:eq(F.Reread("skinning", nil), "skinning", "and what isn't known")
end)

ns:Register("test", "farming log: an item that came two ways in a zone keeps both (26.53.16)", function(t)
    local F = ns.farmLog
    local d = {}
    F.AddItem(d, 20261220, "Arathi", "skinning", 1, 6); F.AddItem(d, 20261220, "Arathi", "kills", 1, 2)
    F.AddItem(d, 20261220, "Arathi", "skinning", 2, 1)   -- (a shield, kept as skinned)
    F.AddTime(d, 20261220, "Arathi", 3600)
    local r = F.Rows(d, 20261201, function(id) return id == 1 and 100 or 500 end, function(id) return id == 2 and "loot" or "leather" end)[1]
    t:eq(#r.items, 2, "each item once")
    local one = r.items[1].id == 1 and r.items[1] or r.items[2]
    t:eq(one.n, 8, "all 8 of it"); t:eq(one.v, 800, "at 1s each")
    t:ok(one.from.skinning == 6 and one.from.kills == 2, "6 skinned and 2 dropped")
    t:eq(r.by.skinning, 600, "skinning brought only what was skinned")
    t:eq(r.by.kills, 700, "the shield is the kill's")
    t:eq(r.total, 1300, "and nothing is counted twice")
end)

ns:Register("test", "farming log: time by what you did, from the end of one thing to the end of the next (26.53.16)", function(t)
    local F = ns.farmLog
    t:eq(F.Took(100, 140), 40, "40 s since the last thing"); t:eq(F.Took(nil, 140), 0, "the first of a session: not known, nothing")
    t:eq(F.Took(100, 9999), F.IDLE, "never more than you'd be away for"); t:eq(F.Took(200, 100), 0, "a clock set back: nothing")
    local d = { [20261220] = { Old = { s = 3600, c = 0, i = {} } } }
    F.AddDoing(d, 20261220, "Old", "herbs", 60)
    t:eq(d[20261220].Old.a, nil, "a day begun before this was kept has no times: its loot would have none")
    F.AddTime(d, 20261221, "New", 3600)
    F.AddItem(d, 20261221, "New", "herbs", 7, 10); F.AddItem(d, 20261221, "New", "kills", 8, 5)
    F.AddDoing(d, 20261221, "New", "herbs", 1200); F.AddDoing(d, 20261221, "New", "kills", 1500); F.AddDoing(d, 20261221, "New", "skinning", 90)
    F.AddItem(d, 20261220, "New", "herbs", 7, 99); d[20261220].New.a = nil   -- (99 herbs from a day with no times)
    local rows = F.Rows(d, 20261201, function() return 100 end)
    local r = rows[1].zone == "New" and rows[1] or rows[2]
    t:eq(r.acts.herbs.secs, 1200, "20 minutes of herbs"); t:eq(r.acts.herbs.v, 1000, "and only the herbs of the days that were timed")
    t:eq(r.acts.kills.v, 500, "the kills' beside them")
    local words = F.ActWords(r, function(c) return math.floor(c + 0.5) .. "c" end)
    t:eq(words, "kills 25 min (1200c an hour), herbs 20 min (3000c an hour), skinning 2 min", "in words, the longest first")
    t:eq(F.ActWords({ acts = { kills = { secs = 30, v = 1 } } }, tostring), nil, "under a minute isn't said")
end)

ns:Register("test", "farming log: one rule for luck, the same however long you stay (26.53.16)", function(t)
    local F = ns.farmLog
    local items = {
        { id = 1, n = 1, v = 14300, from = { kills = 1 } },     -- a necklace
        { id = 2, n = 40, v = 20000, from = { kills = 40 } },   -- cloth
        { id = 3, n = 1, v = 9000, from = { herbs = 1 } },      -- one dear herb
        { id = 4, n = 2, v = 300, from = { kills = 2 } },
    }
    local left, lucky = F.Luck(items, 43600, 3 * 3600)
    t:eq(#lucky, 1, "one thing is luck"); t:eq(lucky[1] and lucky[1].id, 1, "the necklace that came once")
    t:eq(left, 29300, "what's left without it: the herb you picked and the small things stay")
    local _, longer = F.Luck(items, 43600 * 4, 12 * 3600)
    t:eq(longer[1] and longer[1].id, 1, "four times as long at the same pace: still luck")
    t:eq(#select(2, F.Luck({ { id = 1, n = F.OFTEN, v = 90000, from = { kills = F.OFTEN } } }, 90000, 3600)), 0, "what came often isn't luck, however dear")
    local z = F.Zones({ { zone = "A", secs = 3 * 3600, total = 43600, coin = 0, items = items, by = {} }, { zone = "B", secs = 600, total = 99999, coin = 0, items = {}, by = {} } })
    t:eq(#z, 1, "ten minutes in a zone says nothing"); t:near(z[1] and z[1].perHour or 0, 29300 / 3, 0.01, "a zone's gold an hour is without its luck")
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
