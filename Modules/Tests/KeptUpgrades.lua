-- Self-tests for 26.52.123: an upgrade for any spec whose set you keep is an upgrade (K.CountRoles, Gear/KeepSets.lua):
-- quest rewards first, then loot rolls, vendors, what you can make and a dungeon's drops.
local _, ns = ...
local with = ns.tests.With
local K, R = ns.keepSets, ns.questRewards

local function usable(dps, heal, tank, price)
    return { canUse = true, diffs = { dps = dps, heal = heal, tank = tank }, item = { sellPrice = price or 0 } }
end
local NAMES = { dps = "Cat", heal = "Resto", tank = "Bear" }
local function named(fn) with(ns, "RoleName", function(_, role) return NAMES[role] end, fn) end
local function name(i) return "[" .. i .. "]" end

ns:Register("test", "upgrades: the specs that count are yours and those whose sets you keep", function(t)
    local druid = { "dps", "heal", "tank" }
    local function count(main, row, saved, offspec, placed)
        return table.concat(K.Counting(main, row, function(r) return K.Kept(r, saved, offspec, main) end, placed), " ")
    end
    t:eq(count("dps", druid, { dps = true, tank = true, heal = false }, true), "dps tank", "Cat and Bear ticked, Restoration not: not that one")
    t:eq(count("tank", druid, { heal = false }, true), "tank dps", "the one you play comes first")
    t:eq(count("dps", druid, nil, true), "dps heal tank", "never ticked or unticked: shown as ticked and kept, so they count (26.53.181)")
    t:eq(count("dps", druid, nil, false), "dps", "other specs' gear isn't kept: they don't")
    t:eq(count("dps", { "dps" }, nil, true), "dps", "a class with one spec to play: that one")
    t:eq(count("dps", { "tank", "heal", "dps" }, { heal = false }, true, true), "tank dps", "in your own order the first tick is first, whichever you play")
    local now = K.CountRoles()
    t:eq(now[1], ns:LevelingRole(), "yours now, first")
    for i = 2, #now do t:ok(K.Keeps(now[i]), now[i] .. " is one you keep") end
    -- Which one a piece is for.
    local both = { "dps", "tank" }
    t:eq((K.BestGain({ dps = 1, tank = 9 }, both)), "dps", "your own spec's first, however small")
    local role, gain = K.BestGain({ dps = 0.4, tank = 6, heal = 20 }, both)
    t:ok(role == "tank" and gain == 6, "else another's you keep, never one you don't")
    t:eq((K.BestGain({ dps = -1, heal = 2, tank = 3 }, { "dps", "heal", "tank" })), "tank", "of two others, the bigger")
    t:eq((K.BestGain({ dps = 0.4, tank = 0.4 }, both)), nil, "under half a point: none")
    t:eq((K.BestGain(nil, both)), nil, "nothing known: none")
    local mine = { "tank", "heal", "dps", placed = true, main = "dps" }
    t:eq((K.BestGain({ dps = 9, heal = 2, tank = 1 }, mine)), "tank", "in your own order: the first it's an upgrade for, however small")
    t:eq((K.BestGain({ dps = 9, heal = 2, tank = 0 }, mine)), "heal", "then the next, not the biggest")
end)

-- "I noticed that I had a bear upgrade, but it didn't take that item. It's just suggested to ... pick the item that would sell ... for the most."
ns:Register("test", "quest rewards: better for any set you keep gets the arrow, and says for which", function(t)
    local bear = { usable(-2, 0, 6, 100), usable(-1, 9, -3, 900) }
    local kept, unkept = { "dps", "tank" }, { "dps" }
    named(function()
        local p = R.Decide(bear, kept, 2)
        t:ok(p.pick == 1 and p.role == "tank" and p.sell == nil, "Bear kept: the arrow on its upgrade, no coin")
        t:eq(R.TipLines(p, 1, name)[1], "Best for Bear: +6 (nothing for Cat)", "and why, on its tooltip")
        t:eq(#R.TipLines(p, 2, name), 0, "nothing on the other: Resto isn't kept")
        t:eq(R.ChatLine("Q", p, name), "pick your reward for Q: [1] (the green arrow), best for Bear: +6 (nothing for Cat)", "and in chat")
        t:ok(R.LogText(p, name):find("dps -2.0, tank +6.0", 1, true) and R.LogText(p, name):find("arrow on 1 for tank +6.0 (none for dps)", 1, true),
            "the diagnostics: each change, the pick and why: " .. R.LogText(p, name))
        p = R.Decide(bear, unkept, 2)
        t:ok(p.pick == nil and p.sell == 2, "Bear not kept: the coin on the one that sells for most, as before")
        t:eq(R.TipLines(p, 2, name)[1], "No upgrade for Cat: this one sells for the most, 9s", "and why")
        -- One for each: your levelling spec has the arrow, the other is said.
        p = R.Decide({ usable(2, 0, -1), usable(-1, 0, 7), usable(0, 0, 0) }, kept, 3)
        t:ok(p.pick == 1 and p.role == "dps" and #p.others == 1 and p.others[1].index == 2 and p.sell == nil, "one arrow, your spec's; the other's is known")
        t:eq(table.concat(R.TipLines(p, 1, name), " | "), "Best for Cat: +2, the spec you play | Better for Bear: +7, [2]", "said on the pick")
        t:eq(R.TipLines(p, 2, name)[1], "Better for Bear: +7 (Flow's pick is the one for Cat)", "and on the other")
        t:ok(R.ChatLine("Q", p, name):find("Better for Bear: +7, [2]", 1, true) ~= nil, "and in chat")
        -- One that's better for both.
        p = R.Decide({ usable(3, 0, 5), usable(0, 0, 0) }, kept, 2)
        t:eq(R.TipLines(p, 1, name)[1], "Best for Cat: +3, the spec you play", "one for both: the one it was picked for")
        t:eq(#p.others, 0, "and nothing else to say")
        -- None at all, one you can't use, only one reward.
        p = R.Decide({ usable(0, 9, 0.4, 5), { canUse = false, item = { sellPrice = 90 } } }, kept, 2)
        t:ok(p.pick == nil and p.sell == 2, "no upgrade for either: the coin, wearable or not")
        t:eq(R.ChatLine("Q", p, name), "pick your reward for Q: no upgrade for your sets: [2] (the coin) sells for the most, 90c", "said")
        -- Bear put first, while you play Cat.
        local mine = { "tank", "dps", placed = true, main = "dps" }
        p = R.Decide({ usable(2, 0, -1), usable(-1, 0, 6), usable(0, 0, 0) }, mine, 3)
        t:eq(p.pick .. " " .. p.role, "2 tank", "your own order: Bear's upgrade has the arrow")
        t:eq(table.concat(R.TipLines(p, 2, name), " | "), "Best for Bear: +6 (you put Bear first) | Better for Cat: +2, [1]", "and why")
        p = R.Decide({ usable(2, 0, -1), usable(0, 0, 0) }, mine, 2)
        t:eq(R.TipLines(p, 1, name)[1], "Best for Cat: +2 (nothing for Bear)", "nothing for Bear: the next in your order")
        p = R.Decide({ usable(3, 0, 5) }, kept, 1)
        t:ok(p.pick == nil and p.sell == nil, "one reward: no choice, no marks")
        t:runs("and it can be logged", R.LogText, p, name)
        t:eq(R.ChatLine("Q", nil, name), "pick your reward for Q", "gear scores off: only that")
    end)
end)

ns:Register("test", "upgrades: loot rolls, vendors, crafts and boss drops count the sets you keep too", function(t)
    local bear, kept = { canUse = true, diffs = { dps = -1, tank = 4 } }, { "dps", "tank" }
    named(function()
        local v = ns.rollHint.Verdict(bear, kept)
        t:ok(v.roll == "need" and v.text == "Need, best for Bear: +4 (nothing for Cat)", "a roll: Need, and for which: " .. v.text)
        t:eq(ns.rollHint.Verdict(bear, { "dps" }).roll, "greed", "a set you don't keep: Greed")
        t:eq(ns.rollHint.Verdict({ canUse = true, diffs = { dps = 1, tank = 4 } }, kept).text, "Need, best for Cat: +1, the spec you play", "your own, and why")
        t:eq(ns.rollHint.Verdict({ canUse = true, diffs = { dps = 1, tank = 4 } }, { "tank", "dps", placed = true, main = "dps" }).text,
            "Need, best for Bear: +4 (you put Bear first)", "in your own order")
        t:eq(ns.rollHint.Verdict({ canUse = true, diffs = { dps = 0, tank = -4 } }, kept).text, "no upgrade for your sets: Greed", "none")
        local gain, role = ns.merchantMarks.UpgradeFor(bear, kept)
        t:ok(gain == 4 and role == "tank", "for sale: the same")
        t:eq(ns.merchantMarks.Line({ { link = "[Belt]", gain = 4, who = "Bear" } }, "DPS", tostring),
            "for sale here, better for a set you keep: [Belt] (+4 for Bear)", "said for which")
        t:eq(K.ForText("tank", kept) .. K.ForText("dps", kept) .. K.ForText("dps", "dps"), " for Bear", "only another spec is named")
        t:eq(K.ForText("dps", { "tank", "dps", main = "dps" }), "", "yours is the one you play, wherever you put it")
    end)
    local ups = ns.skillPlan.PickUpgrades({ { recipe = "Cat Belt", item = 1 }, { recipe = "Bear Belt", item = 2 } },
        function(id) return id == 1 and 2 or 5, id == 1 and "dps" or "tank", "belt", "INVTYPE_WAIST" end)
    t:eq(#ups, 2, "what you can make: a bear's belt doesn't hide your own")
    local DB = ns.dungeonBosses
    local set = DB.RolesFrom({}, nil, kept)
    t:ok(set.dps and set.tank and not set.heal, "a dungeon's drops, nothing ticked there: the specs that count")
    set = DB.RolesFrom({ roles = { heal = true } }, nil, kept)
    t:ok(set.heal and not set.dps, "your own ticks there still win")
end)

ns:Register("test", "quest rewards: the turn-in says the pick, once the rewards are known", function(t)
    local said, was = {}, ns.db.gear.enabled
    ns.db.gear.enabled = false
    with(ns, "Print", function(_, s) said[#said + 1] = s end, function()
        t:runs("the line is said", R.SayPick, "Flow Test")
    end)
    ns.db.gear.enabled = was
    t:eq(said[1], "pick your reward for Flow Test", "gear scores off: no arrow is promised")
end)
