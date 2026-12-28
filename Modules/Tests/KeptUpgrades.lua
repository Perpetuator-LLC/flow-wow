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
    local ROLES = { "dps", "heal", "tank" }
    local druid = { dps = {}, heal = {}, tank = {} }
    local function count(main, specs, saved, offspec, sets)
        return table.concat(K.Counting(main, ROLES, specs, saved, offspec, function(r) return sets ~= nil and sets[r] == true end), " ")
    end
    t:eq(count("dps", druid, { dps = true, tank = true, heal = false }, true, { dps = true, heal = true, tank = true }), "dps tank",
        "Cat and Bear kept, Restoration unticked: not that one, set or no set")
    t:eq(count("tank", druid, { tank = true, dps = true }, true, {}), "tank dps", "the one you level as comes first; a tick counts without a set too")
    t:eq(count("dps", druid, nil, true, {}), "dps", "never ticked anything, no sets: your levelling spec, as before")
    t:eq(count("dps", druid, nil, true, { tank = true }), "dps tank", "never ticked, but there's a set: kept, so it counts")
    t:eq(count("dps", druid, nil, false, { tank = true }), "dps", "other specs' gear isn't kept: it doesn't")
    t:eq(count("dps", { dps = {} }, { tank = true }, true, { tank = true }), "dps", "a class with one spec to play: that one")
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
end)

-- "I noticed that I had a bear upgrade, but it didn't take that item. It's just suggested to ... pick the item that would sell ... for the most."
ns:Register("test", "quest rewards: better for any set you keep gets the arrow, and says for which", function(t)
    local bear = { usable(-2, 0, 6, 100), usable(-1, 9, -3, 900) }
    local kept, unkept = { "dps", "tank" }, { "dps" }
    named(function()
        local p = R.Decide(bear, kept, 2)
        t:ok(p.pick == 1 and p.role == "tank" and p.sell == nil, "Bear kept: the arrow on its upgrade, no coin")
        t:eq(R.TipLines(p, 1, name)[1], "Flow's pick: better for Bear, +6", "and why, on its tooltip")
        t:eq(#R.TipLines(p, 2, name), 0, "nothing on the other: Resto isn't kept")
        t:eq(R.ChatLine("Q", p, name), "pick your reward for Q: Flow's pick is [1], better for Bear, +6 (the green arrow)", "and in chat")
        t:ok(R.LogText(p, name):find("dps -2.0, tank +6.0", 1, true) and R.LogText(p, name):find("arrow on 1 for tank +6.0 (none for dps)", 1, true),
            "the diagnostics: each change, the pick and why: " .. R.LogText(p, name))
        p = R.Decide(bear, unkept, 2)
        t:ok(p.pick == nil and p.sell == 2, "Bear not kept: the coin on the one that sells for most, as before")
        t:eq(R.TipLines(p, 2, name)[1], "Flow's pick to sell: none is an upgrade for Cat", "and why")
        -- One for each: your levelling spec has the arrow, the other is said.
        p = R.Decide({ usable(2, 0, -1), usable(-1, 0, 7), usable(0, 0, 0) }, kept, 3)
        t:ok(p.pick == 1 and p.role == "dps" and #p.others == 1 and p.others[1].index == 2 and p.sell == nil, "one arrow, your spec's; the other's is known")
        t:eq(table.concat(R.TipLines(p, 1, name), " | "), "Flow's pick: better for Cat, +2 | Better for Bear: [2], +7", "said on the pick")
        t:eq(R.TipLines(p, 2, name)[1], "Not Flow's pick, but better for Bear, +7", "and on the other")
        t:ok(R.ChatLine("Q", p, name):find("Better for Bear: [2], +7", 1, true) ~= nil, "and in chat")
        -- One that's better for both.
        p = R.Decide({ usable(3, 0, 5), usable(0, 0, 0) }, kept, 2)
        t:eq(R.TipLines(p, 1, name)[1], "Flow's pick: better for Cat, +3, and for Bear, +5", "one for both says both")
        t:eq(#p.others, 0, "and nothing else to say")
        -- None at all, one you can't use, only one reward.
        p = R.Decide({ usable(0, 9, 0.4, 5), { canUse = false, item = { sellPrice = 90 } } }, kept, 2)
        t:ok(p.pick == nil and p.sell == 2, "no upgrade for either: the coin, wearable or not")
        t:eq(R.ChatLine("Q", p, name), "pick your reward for Q: none is an upgrade for Cat or Bear; [2] sells for the most (the coin)", "said")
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
        t:ok(v.roll == "need" and v.text == "upgrade +4.0 for Bear: Need", "a roll: Need, and for which: " .. v.text)
        t:eq(ns.rollHint.Verdict(bear, { "dps" }).roll, "greed", "a set you don't keep: Greed")
        t:eq(ns.rollHint.Verdict({ canUse = true, diffs = { dps = 1, tank = 4 } }, kept).text, "upgrade +1.0: Need", "your own spec's isn't named")
        local gain, role = ns.merchantMarks.UpgradeFor(bear, kept)
        t:ok(gain == 4 and role == "tank", "for sale: the same")
        t:eq(ns.merchantMarks.Line({ { link = "[Belt]", gain = 4, who = "Bear" } }, "DPS", tostring),
            "for sale here, better for a set you keep: [Belt] (+4 for Bear)", "said for which")
        t:eq(K.ForText("tank", kept) .. K.ForText("dps", kept) .. K.ForText("dps", "dps"), " for Bear", "only another spec is named")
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
