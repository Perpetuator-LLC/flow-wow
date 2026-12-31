-- Self-tests for the healthstone and potion before other advice, hidden cooldowns, and what a death says you still had
-- (PotionNow.lua, 26.53.104). The times are the tests' own, never the game's.

local _, ns = ...
local with = ns.tests.With
local A = ns.api

local POTION = { id = 3928, kind = "potion", name = "Superior Healing Potion", rank = 45 }
local STONE = { id = 5510, kind = "healthstone", name = "Greater Healthstone", rank = 40 }

ns:Register("test", "potion now: at the low-health warning, and before it only alone with several on you and a heal not cast", function(t)
    local PN = ns.potionNow
    local function why(o)
        local s = { inCombat = true, several = true, alone = true, badly = true, shown = 4 }
        for k, v in pairs(o) do s[k] = v end
        return PN.Why(s)
    end
    t:eq(why({}), "several", "3 on you, badly hurt, a heal shown 4 s")
    t:eq(why({ low = true, several = false, alone = false, shown = 0 }), "low", "the warning is enough, in a group too")
    t:eq(why({ several = false }), nil, "one or two on you: not before the warning")
    t:eq(why({ alone = false }), nil, "in a group: not before the warning")
    t:eq(why({ badly = false }), nil, "not badly hurt")
    t:eq(why({ shown = 2 }), nil, "the heal has its 3 seconds first")
    t:eq(why({ healing = true }), nil, "you're casting a heal")
    t:eq(why({ inCombat = false, low = true }), nil, "out of a fight there's food and time")
end)

ns:Register("test", "potion now: the time a heal is shown counts from your last heal, and a gap isn't counted", function(t)
    local PN = ns.potionNow
    local fight, heal = { inCombat = true }, { spell = "Regrowth", kind = "heal" }
    PN.shown = 0
    for i = 0, 20 do PN.NoteShown(heal, fight, 100 + i / 10) end
    t:near(PN.shown, 2, 0.01, "2 seconds on the icon")
    PN.NoteShown({ spell = "Claw", kind = "damage" }, fight, 102.1)
    PN.NoteShown(heal, fight, 110)
    t:near(PN.shown, 2, 0.01, "other advice in between isn't counted")
    PN.Healed()
    t:eq(PN.shown, 0, "you cast one: from the start")
    PN.shown = 5
    PN.NoteShown(heal, { inCombat = false }, 111)
    t:eq(PN.shown, 0, "the fight is over")
end)

-- The end of the fight of 30 Dec, by Flow's own choice of advice: three on a druid in Cat Form, badly hurt, nothing cast.
-- o: { low = second the warning comes, drinks = second they drink, group }. Returns what was on the icon, a second each.
local function lastSeconds(o, secs)
    local E, BI, PN = ns.rotation, ns.buffItems, ns.potionNow
    local now, icon = 9000, {}
    local def = { heals = { "Healing Touch" }, hots = { "Regrowth" }, overwhelmed = {
        { spell = "Regrowth", kind = "heal", shift = true, reason = "heal" }, { spell = "Healing Touch", kind = "heal", shift = true, reason = "heal" },
        { spell = "Nature's Grasp", kind = "buff", shift = true, reason = "root" } } }
    local ctx = { inCombat = true, hostile = true, attackers = 3, onYou = 3, inGroup = o.group or false, hp = 0, maxHp = 0, hpPct = 1, fightType = "aoe", engine = E }
    with(PN, "drank", {}, function()
    with(E, "Definition", function() return def end, function()
    with(E, "Context", function() return ctx end, function()
    with(E, "Knows", function() return true end, function()
    with(E, "Critical", function() return true end, function()
    with(E, "HealStep", function() return nil end, function()
    with(E, "BreakFree", function() return nil end, function()
    with(BI, "EmergencyStep", function() return not PN.Cooling("potion", now) and { type = "item", item = "item:3928", label = "potion", kind = "emergency" } or nil end, function()
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)
        PN.shown, PN.at = 0, nil
        for i = 0, secs * 5 do
            local at = i / 5
            now = 9000 + at
            ctx.lowHealth = o.low ~= nil and at >= o.low
            if o.drinks and math.abs(at - o.drinks) < 0.01 then PN.Drank("potion", now) end
            local s = E:Emergency(ctx, now) or E:Overwhelmed(ctx, def, now)
            PN.NoteShown(s, ctx, now)
            if i % 5 == 0 then icon[#icon + 1] = s and (s.spell or s.label) or "none" end
        end
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)
    end) end) end) end) end) end) end) end)
    return icon
end

ns:Register("test", "potion now: the death of 30 Dec: the potion after 3 s of a heal not cast, and it stays at the warning", function(t)
    local E = ns.rotation
    with(E, "hurt", 45, function() with(E, "turns", {}, function()
        local icon = lastSeconds({ low = 8 }, 14)
        t:eq(icon[2], "Regrowth", "first the heal")
        t:eq(icon[5], "potion", "4 s in: the potion, where Healing Touch had its turn")
        t:eq(icon[9], "potion", "the warning comes (8 s)")
        t:eq(icon[15], "potion", "and it stays, nothing takes the icon back")
    end) end)
    with(E, "hurt", 45, function() with(E, "turns", {}, function()
        local icon = lastSeconds({ low = 5, drinks = 7 }, 12)
        t:eq(icon[7], "potion", "up at 6 s")
        for i = 8, 13 do t:ok(icon[i] ~= "potion", "drunk: not asked for again (" .. (i - 1) .. " s)") end
        t:near(E.hurt, 45 - ns.potionNow.WORTH, 0.01, "and Flow counts you as healed by it")
    end) end)
    with(E, "hurt", 45, function() with(E, "turns", {}, function()
        for i, what in ipairs(lastSeconds({ group = true }, 9)) do t:ok(what ~= "potion", "in a group, no warning: none (" .. (i - 1) .. " s)") end
    end) end)
    with(E, "hurt", 45, function() with(E, "turns", {}, function()
        local icon = lastSeconds({}, 12)
        t:eq(icon[6], "potion", "no warning: shown")
        t:ok(icon[9] ~= "potion", "not drunk in 3 s: it steps aside")
    end) end)
end)

ns:Register("test", "potion now: what you drink is remembered 2 minutes, a mana potion too, and a healthstone apart from it", function(t)
    local PN, BI = ns.potionNow, ns.buffItems
    local spells = { [3928] = 501, [5510] = 502, [3827] = 503 }
    with(PN, "SpellOf", function(id) return spells[id] end, function()
    with(BI, "HealItems", function() return { POTION, STONE } end, function()
    with(BI, "BagByName", function() return { ["Mana Potion"] = 3827, ["Linen Cloth"] = 2589 } end, function()
    with(ns.rotation, "hurt", 40, function()
        PN.OnSent("player", nil, nil, 501)
        t:ok(not PN.Cooling("potion"), "sent, not gone off yet")
        PN.OnWent("player", nil, 501)
        t:ok(PN.Cooling("potion"), "drunk")
        t:ok(not PN.Cooling("healthstone"), "the healthstone is still there")
        t:ok(not PN.Cooling("potion", GetTime() + PN.COOLDOWN + 1), "back after 2 minutes")
        PN.drank = {}
        local hurt = ns.rotation.hurt
        PN.OnSent("player", nil, nil, 503)
        PN.OnWent("player", nil, 503)
        t:ok(PN.Cooling("potion"), "a mana potion: all potions share the wait")
        t:eq(ns.rotation.hurt, hurt, "but it heals nothing")
        PN.drank = {}
        PN.OnSent("player", nil, nil, 777)
        PN.OnWent("player", nil, 777)
        t:ok(not PN.Cooling("potion"), "a spell is no potion")
    end) end) end) end)
end)

ns:Register("test", "own cooldowns: a spell you just cast isn't ready while the game hides its cooldown", function(t)
    local spell = "War Stomp 987654"
    with(A, "CooldownRaw", function() return 0, 0, true end, function()
        t:eq(A.Cooldown(spell), 0, "never cast: ready, as before")
        A.NoteOwnCast(spell, 90)
        t:near(A.Cooldown(spell), 90, 0.5, "cast: 90 s to go")
        t:near(A.OwnCooldown(spell, GetTime() + 88), 2, 0.5, "2 s to go")
        t:eq(A.OwnCooldown(spell, GetTime() + 91), 0, "and back")
        A.NoteOwnCast("Preparation", 600)
        t:eq(A.Cooldown(spell), 0, "a spell that brings the others back")
    end)
    A.NoteOwnCast(spell, 10, 1000)
    A.NoteOwnCast(spell, 10, 1008)
    t:near(A.OwnCooldown(spell, 1008), 8, 0.01, "cast again after 8 s: a talent makes it 8")
    A.NoteOwnCast(spell, 1.5, 2000)
    t:eq(A.OwnCooldown(spell, 2000), 0, "the global cooldown isn't one")
    with(A, "CooldownRaw", function() return 0, 0 end, function()
        A.NoteOwnCast(spell, 90)
        t:eq(A.Cooldown(spell), 0, "the game says it's ready: that counts")
    end)
end)

ns:Register("test", "death reports: what you carried and didn't use, with its press", function(t)
    local E, PN = ns.rotation, ns.potionNow
    local could = { potion = { secs = 7, name = "Superior Healing Potion", count = 4, press = "Ctrl + Shift + R" } }
    local r = { fight = 81, level = 42, lowAt = 74, healAt = 5, healSeen = 60, heals = 4, healKnown = "Rejuvenation", could = could, used = {},
                healForm = "Cat Form", most = 3, enemy = { name = "Kurzen Jungle Fighter", level = 37, class = "normal" } }
    local f = E.DeathFindings(r)
    t:eq(f[1], "You had 4 Superior Healing Potions and drank none: Ctrl + Shift + R.", "first: the potions")
    t:eq(f[2], "Flow showed a heal for 30 s and you cast 4. No wonder: each one costs you Cat Form and a cast.", "second: the heals, kindly")
    t:ok(f[3] and f[3]:find("3 enemies were on you at once", 1, true) ~= nil, "third: how many")
    r.used = { potion = true }
    t:ok(not table.concat(E.DeathFindings(r), " "):find("Potion", 1, true), "you drank one: not said")
    r.used, could.potion.secs = {}, 1
    t:ok(not table.concat(E.DeathFindings(r), " "):find("Potion", 1, true), "there for a second only: not said")
    t:eq(PN.Unused({ healthstone = { secs = 5, name = "Major Healthstone", count = 1 } }, {}, { "healthstone" }),
        "You had a Major Healthstone and didn't use it, and it was on none of your presses.", "one, on no press")
    local spell = { ["Lay on Hands"] = { secs = 5, name = "Lay on Hands", press = "Alt + R" } }
    t:eq(PN.Unused(spell, {}, PN.Order(spell)), "Lay on Hands was ready and you didn't cast it: Alt + R.", "a class's own")
    t:eq(PN.Unused(spell, { ["Lay on Hands"] = true }, PN.Order(spell)), nil, "cast: not said")
end)

ns:Register("test", "death reports: a potion on cooldown, a bandage while you're hit, and items switched off aren't counted", function(t)
    local PN, BI, EH, E = ns.potionNow, ns.buffItems, ns.emergencyHeals, ns.rotation
    local band = { id = 6450, kind = "bandage", name = "Silk Bandage", rank = 20 }
    local ready = {}
    local function kinds(hit)
        local out = {}
        for _, r in ipairs(PN.Ready(hit)) do out[#out + 1] = r.kind end
        return table.concat(out, " ")
    end
    with(BI, "HealItems", function() return { POTION, STONE, band } end, function()
    with(BI, "ItemReady", function(id) return ready[id] ~= false end, function()
    with(BI, "Bandaged", function() return false end, function()
    with(EH, "InForm", function() return nil end, function()
    with(EH, "ClassSpells", function() return { "Lay on Hands" } end, function()
    with(E, "Ready", function() return false end, function()
    with(ns.db.rotation, "emergencyItems", nil, function()
        t:eq(kinds(false), "healthstone potion bandage", "nothing on you: all three")
        t:eq(kinds(true), "healthstone potion", "a bandage would be cut off")
        PN.drank = { potion = GetTime() }
        t:eq(kinds(true), "healthstone", "you drank one")
        PN.drank, ready[5510] = {}, false
        t:eq(kinds(true), "potion", "the game says the healthstone isn't ready")
        ns.db.rotation.emergencyItems = false
        t:eq(kinds(true), "", "switched off")
        local could = {}
        ns.db.rotation.emergencyItems = nil
        for _ = 1, 4 do PN.Look(could, 0.5, true) end
        t:near(could.potion.secs, 2, 0.01, "each look counts its half second")
    end) end) end) end) end) end) end)
end)

ns:Register("test", "potion now: an enemy's own effects are looked at in a fight out in the world, and a hidden one is counted as hidden", function(t)
    local PN = ns.potionNow
    t:runs("the look", PN.LookAtEnemy)
    local lines
    t:runs("its lines", function() lines = table.concat(PN.Lines(), "\n") end)
    t:ok(lines and lines:find("an enemy's own effects", 1, true) ~= nil, "in the diagnostics")
end)

ns:Register("test", "potion now: chosen before the plan for several, before a heal, and after breaking free", function(t)
    local E, BI = ns.rotation, ns.buffItems
    local grasp = { spell = "Nature's Grasp", kind = "buff", shift = true, reason = "root" }
    local ctx = { inCombat = true, hostile = true, attackers = 3, lowHealth = true, hp = 0, maxHp = 0, hpPct = 1, fightType = "aoe", engine = E }
    local free, carry = nil, true
    with(E, "Definition", function() return { heals = {}, overwhelmed = { grasp } } end, function()
    with(E, "Context", function() return ctx end, function()
    with(E, "lastCtx", E.lastCtx, function()
    with(E, "lastEarlyLog", E.lastEarlyLog, function()
    with(E, "Knows", function() return true end, function()
    with(E, "BreakFree", function() return free end, function()
    with(BI, "EmergencyStep", function(why) return carry and { item = "item:3928", label = "potion", kind = "emergency", reason = why } or nil end, function()
        t:eq((E:Choose() or {}).label, "potion", "the warning is on: the potion")
        free = { spell = "Will of the Forsaken" }
        t:eq((E:Choose() or {}).spell, "Will of the Forsaken", "stunned: free first")
        free, carry = nil, false
        t:eq((E:Choose() or {}).spell, "Nature's Grasp", "none to drink: the plan for several")
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, {})
    end) end) end) end) end) end) end)
end)
