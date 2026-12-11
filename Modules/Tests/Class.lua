-- Lane W3 self-tests: role and talents, class behaviour, consumables.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); they never
-- change your settings (anything they touch is put back).

local _, ns = ...

ns:Register("test", "spec: every druid tree gives a role (Balance, Feral Combat, Restoration)", function(t)
    -- F-059: #33 matched the tree name to a spec name, and only Restoration has one.
    local druid = ns:Get("class", "DRUID")
    local specs, roles = druid and druid.specs, ns.TREE_ROLES.DRUID
    t:ok(specs ~= nil, "druid class data is registered")
    local function tr(b, f, r)
        local names = ns.TALENT_TREES.DRUID
        return { { name = names[1], points = b }, { name = names[2], points = f }, { name = names[3], points = r } }
    end
    t:eq(ns.RoleFromTrees(specs, tr(11, 2, 0), roles), "dps", "most points in Balance: caster dps")
    t:eq(ns.RoleFromTrees(specs, tr(0, 12, 3), roles), "dps", "most in Feral Combat: melee dps (cat), never tank by talents")
    t:eq(ns.RoleFromTrees(specs, tr(1, 0, 9), roles), "heal", "most in Restoration: heal")
    t:eq(ns.RoleFromTrees(specs, tr(5, 5, 0), roles), nil, "a tie: nothing (the class's role)")
    t:eq(ns.RoleFromTrees(specs, tr(0, 0, 0), roles), nil, "no points yet: nothing")
    t:eq(ns.TREE_ROLES.PALADIN, nil, "paladin trees are all named after a spec: no extra map")
end)

ns:Register("test", "spec: a druid's chosen role beats Feral talents, which beat the class role", function(t)
    local druid = ns:Get("class", "DRUID")
    local feral = { { name = "Balance", points = 0 }, { name = "Feral Combat", points = 14 },
                    { name = "Restoration", points = 0 } }
    local talent = ns.RoleFromTrees(druid and druid.specs, feral, ns.TREE_ROLES.DRUID)
    local function both(chosen, tal) local r, s = ns.ResolveRole(chosen, tal, "dps") return r .. "/" .. s end
    t:eq(both("tank", talent), "tank/chosen", "chose Tank, Feral talents: Tank (Bear Form)")
    t:eq(both("heal", talent), "heal/chosen", "chose Heal, Feral talents: Heal")
    t:eq(both(nil, talent), "dps/talents", "Auto, Feral talents: DPS from talents")
    t:eq(both(nil, nil), "dps/class", "Auto, no talents: the class's role")
    t:ok(not ns.DruidWantsBear(both(nil, talent):match("^(%a+)"), true, false), "Auto Feral: no Bear Form asked for")
end)

ns:Register("test", "class: trainer spells for the seven classes without a Spells.lua", function(t)
    -- Classes/ClassSpells.lua: from Z-Flow's class packs, not read from the game.
    local classes = { "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
    for _, class in ipairs(classes) do
        local list = ns:Get("classSpells", class)
        t:ok(list and #list >= 10, class .. " has a trainer spell list")
        local seen, prev, bad = {}, 0, nil
        for _, s in ipairs(list or {}) do
            if type(s.level) ~= "number" or s.level < 1 or s.level > 60 then bad = bad or (tostring(s.spell) .. ": level") end
            if type(s.spell) ~= "string" or s.spell == "" or seen[s.spell] then bad = bad or (tostring(s.spell) .. ": name") end
            if type(s.improves) ~= "table" or #s.improves == 0 then bad = bad or (tostring(s.spell) .. ": improves") end
            if s.note ~= nil and type(s.note) ~= "string" then bad = bad or (tostring(s.spell) .. ": note") end
            if type(s.level) == "number" and s.level < prev then bad = bad or (tostring(s.spell) .. ": order") end
            seen[tostring(s.spell)], prev = true, type(s.level) == "number" and s.level or prev
        end
        t:ok(not bad, class .. " rows are valid" .. (bad and (" (" .. bad .. ")") or ""))
    end
    local mage, warrior, hunter = ns:ClassSpellSet("MAGE"), ns:ClassSpellSet("WARRIOR"), ns:ClassSpellSet("HUNTER")
    t:ok(mage.Fireball and not warrior.Fireball, "Fireball is a mage's")
    t:ok(warrior.Rend and not mage.Rend, "Rend is a warrior's")
    t:ok(hunter["Raptor Strike"] and not hunter.Attack, "Attack is nobody's")
end)
