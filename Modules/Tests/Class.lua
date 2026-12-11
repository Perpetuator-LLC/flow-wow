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

ns:Register("test", "class data: the classes without a folder have specs, a levelling spec and weights", function(t)
    -- Classes/ClassData.lua (ported from the Z-Flow class packs). Everything Flow reads
    -- from the class entry must be there, or /flow spec and the gear scoring break.
    local classes = { "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
    local seen = {}
    for _, class in ipairs(classes) do
        local d = ns:Get("class", class)
        t:ok(d ~= nil, class .. " is registered")
        if d then
            local rec = d.leveling and d.leveling.role
            t:ok(rec and d.specs[rec] and d.specs[rec].name, class .. ": the levelling role has a spec to name")
            t:ok(ns.ROLE_COLOR[rec or ""], class .. ": the levelling role is dps, heal or tank")
            t:ok(type(d.leveling.why) == "table" and #d.leveling.why > 0, class .. ": says why")
            for role in pairs(d.specs) do
                local w = d.weights and d.weights[role]
                t:ok(type(w) == "table" and next(w) ~= nil, class .. ": stat weights for " .. role)
                for stat, v in pairs(w or {}) do
                    if type(v) ~= "number" then seen[#seen + 1] = class .. "." .. role .. "." .. stat end
                end
            end
            for role, s in pairs(d.weaponSpeed or {}) do
                -- Gear/Analyzers.lua knows slow and fast; anything else is scored as "near 2.6 s".
                t:ok(d.specs[role] and (s.prefer == "slow" or s.prefer == "fast"), class .. ": weapon speed for " .. role)
            end
        end
    end
    t:eq(#seen, 0, "every weight is a number: " .. table.concat(seen, ", "))
    t:ok(ns:Get("class", "PALADIN").specs.dps.name == "Retribution", "paladin keeps its own")
    t:ok(ns:Get("class", "DRUID").specs.heal.name == "Restoration", "druid keeps its own")
end)
