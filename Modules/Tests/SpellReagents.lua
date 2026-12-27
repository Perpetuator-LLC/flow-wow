-- Self-tests for what each spell takes at the rank you have (Modules/Items/SpellReagents.lua, 26.52.79), and for
-- which spells you use (Modules/Rotation/SpellUse.lua).
-- "My rebirth says that I need [Stranglethorn Seed] ... I had bought these a while ago. But it looks like that was
-- maple seed. And so it looks like I can get rid of those."
-- Same harness as Modules/Tests.lua. What the spells take is made up; only Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local SR, SU = ns.spellReagents, ns.spellUse

ns:Register("test", "spell reagents: read from the spell's own tooltip, in the game's own word", function(t)
    local items, raw = SR.Parse({ "Rebirth", "Reagents: |cffff2020Stranglethorn Seed|r", "Returns the spirit" }, "Reagents: ")
    t:ok(items and #items == 1 and items[1].name == "Stranglethorn Seed" and items[1].count == 1, tostring(raw))
    items = SR.Parse({ "Reagenzien: Wilder Dornwurz, Wildes Quintessenz (2)" }, "Reagenzien: %s")
    t:ok(items and #items == 2 and items[2].name == "Wildes Quintessenz" and items[2].count == 2, "two of them, another language, a count")
    items = SR.Parse({ "Rebirth", "Reagents:", "Maple Seed" }, "Reagents: ")
    t:ok(items and items[1].name == "Maple Seed", "the name on a line of its own")
    t:eq(SR.Parse({ "Claw", "40 Energy", "Claw the enemy" }, "Reagents: "), nil, "a spell that takes nothing")
end)

ns:Register("test", "spell reagents: the rank you have decides: needed, outgrown, or for later", function(t)
    local reads = { ["Rebirth"] = { { name = "Stranglethorn Seed", count = 1 } }, ["Gift of the Wild"] = { { name = "Wild Berries", count = 1 } } }
    local level = function(name) return ({ ["Maple Seed"] = 20, ["Stranglethorn Seed"] = 30, ["Ashwood Seed"] = 40 })[name] end
    local function of(name, family, asked, lv) local kind, spell, now = SR.Judge(name, reads, family, asked, lv or level); return kind, SR.Words(kind, spell, now) end
    local kind, words = of("Stranglethorn Seed", "Rebirth")
    t:ok(kind == "now" and words == "a reagent for Rebirth", "the one it takes now: " .. tostring(words))
    kind, words = of("Maple Seed", "Rebirth")
    t:ok(kind == "past" and words == "Rebirth now takes Stranglethorn Seed", "the outgrown one: " .. tostring(words))
    t:eq(of("Ashwood Seed", "Rebirth"), "later", "one for a rank to come is kept")
    t:eq(of("Maple Seed", nil, { ["Rebirth"] = { ["Maple Seed"] = true } }, function() return nil end), "past", "Flow saw it asked for before: no name list, no item level needed")
    t:eq(of("Maple Seed", "Rebirth", nil, function() return nil end), nil, "the game says nothing of its level: as before")
    t:eq(of("Ankh", "Reincarnation"), nil, "a spell of another kind: nothing said")
    t:eq(of("Wild Berries", "Rebirth"), "now", "another spell of yours takes it: needed, whatever Rebirth takes")
end)

ns:Register("test", "spell reagents: to buy: none carried, a spell you use, somebody sells it", function(t)
    local reads = { ["Rebirth"] = { { name = "Seed", count = 1 } }, ["Gift"] = { { name = "Berries", count = 1 } } }
    local function lack(used, held, sold) return SR.Lacking(reads, function(s) return used[s] end, function(n) return held[n] or 0, held["bank " .. n] or 0 end, function(n) return sold[n] end) end
    local list = lack({ Rebirth = true }, {}, { Seed = true, Berries = true })
    t:ok(#list == 1 and list[1].name == "Seed" and list[1].need == SR.BUY, "Rebirth's, not the Gift you never cast")
    t:eq(#lack({ Rebirth = true }, { Seed = 1 }, { Seed = true }), 0, "one carried: enough")
    t:eq(#lack({ Rebirth = true }, {}, {}), 0, "nobody known to sell it: nothing said")
    t:eq(lack({ Rebirth = true }, { ["bank Seed"] = 3 }, {})[1].bank, 3, "in the bank: from there")
    local b = { name = "Seed", spell = "Rebirth", need = 5 }
    local g = SR.Step(b, 7, { { 1, 2, 3 } }, { "Vendor" }, 200, true)
    t:ok(g.optional and g.detour <= 250 and g.cost == 1000, "a step only on your way, with its price: " .. tostring(g.cost))
    t:eq(SR.Step(b, 7, {}, {}, 200), nil, "no vendor on this continent: no step")
    local row = SR.RowText(b, 200, true, "Vendor", function(c) return c .. "c" end)
    t:ok(row:find("Buy 5 Seed for Rebirth", 1, true) and row:find("about 200c each", 1, true), row)
end)

ns:Register("test", "spell reagents: the bags: the outgrown seed is sold with why, the new one kept", function(t)
    local rule = ns:Get("disposition", "ownClassReagent")
    local item = function(name) return { name = name, link = "item:17034", id = 17034, sellPrice = 50, quality = 1 } end
    with(SR, "Of", function(name)
        if name == "Maple Seed" then return "past", "Rebirth now takes Stranglethorn Seed", "Rebirth" end
        if name == "Test Dust" then return "now", "a reagent for Rebirth", "Rebirth" end
    end, function()
        local v = rule.check(item("Maple Seed"))
        t:ok(v and v.action ~= "keep" and v.reason:find("Rebirth now takes Stranglethorn Seed", 1, true) ~= nil, "goes, and says why: " .. tostring(v and v.reason))
        v = rule.check(item("Test Dust"))
        t:ok(v and v.action == "keep" and v.reason == "a reagent for Rebirth", "one in no list of Flow's, that a spell takes: kept")
        t:eq(rule.check(item("Runecloth")), nil, "anything else: not this rule's")
    end)
    t:ok(pcall(SR.Lines), "the diagnostics' lines")
    t:ok(pcall(ns:Get("advisor", "spellReagents").check), "the Improvements line")
    t:ok(pcall(ns:Get("navGoal", "spellReagents").collect), "the step")
end)

ns:Register("test", "spell use: your fights first, then the rotation, then the bars", function(t)
    local cast = SU.CastIn({ { casts = { Wrath = 9 } }, { casts = { Claw = 3, Rake = 1 } }, { casts = { Claw = 2 } } }, 2)
    t:ok(cast.Claw == 2 and cast.Rake == 1 and cast.Wrath == nil, "the last two fights only")
    local keys = SU.InRotation({ heals = { "Healing Touch" }, dispels = { { spell = "Cure Poison", types = { Poison = true } } },
        formKeys = function() return { { key = "Maul", ctrl = { "Swipe", "Bash" } } } end })
    t:ok(keys["Healing Touch"] and keys["Cure Poison"] and keys.Maul and keys.Bash and not keys.Poison, "heals, cures and each form's presses")
    local read = { fights = { Claw = 1 }, keys = { Claw = true, Bash = true }, bars = { ["Soothe Animal"] = true } }
    t:ok(SU.Judge("Claw", read) == "fights" and SU.Judge("Bash", read) == "keys" and SU.Judge("Soothe Animal", read) == "bars" and SU.Judge("Hibernate", read) == nil, "how each is used")
    t:ok(pcall(SU.Of, "Rebirth"), "yours are read")
end)
