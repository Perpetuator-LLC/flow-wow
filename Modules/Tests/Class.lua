-- Lane W3 self-tests: role and talents, class behaviour, consumables.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); they never
-- change your settings (anything they touch is put back).

local _, ns = ...

ns:Register("test", "spec: every druid and shaman tree gives a role", function(t)
    -- F-059: #33 matched the tree name to a spec name, and only Restoration has one.
    local druid = ns:Get("class", "DRUID")
    local specs, roles, least = druid and druid.specs, ns.TREE_ROLES.DRUID, ns.TREE_LEAST.DRUID
    t:ok(specs ~= nil, "druid class data is registered")
    local function tr(b, f, r)
        local names = ns.TALENT_TREES.DRUID
        return { { name = names[1], points = b }, { name = names[2], points = f }, { name = names[3], points = r } }
    end
    t:eq(ns.RoleFromTrees(specs, tr(11, 2, 0), roles, least), "caster", "most points in Balance: its own spec, the second kind of damage")
    t:eq(ns.RoleFromTrees(specs, tr(5, 0, 0), roles, least), nil, "five in Balance, as Flow's own build begins: nothing yet (the class's role, Cat)")
    t:eq(ns.RoleFromTrees(specs, tr(6, 5, 0), roles, least), "caster", "a sixth, and it's Balance")
    local shaman = ns:Get("class", "SHAMAN").specs
    for i, role in ipairs({ "caster", "dps", "heal" }) do
        local trees = {}
        for j, name in ipairs(ns.TALENT_TREES.SHAMAN) do trees[j] = { name = name, points = i == j and 7 or 1 } end
        t:eq(ns.RoleFromTrees(shaman, trees), role, "a shaman's " .. ns.TALENT_TREES.SHAMAN[i])
    end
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

ns:Register("test", "talents: every class Flow has a build for gives a role, three trees and points that fit 51", function(t)
    local T = ns.talents
    if not T then t:ok(false, "Talents.lua not loaded") return end
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local b = ns:Get("talentBuild", class)
        t:ok(b ~= nil, class .. " has a levelling build")
        if b then
            t:ok(b.role == "dps" or b.role == "tank" or b.role == "heal", class .. " build names a role")
            t:eq(#(b.trees or {}), 3, class .. " build names its three trees")
            local picks = T.Picks(b)
            t:ok(#picks > 0 and #picks <= 51, class .. " build: " .. #picks .. " points, none past level 60")
            local bad
            for _, e in ipairs(b.order) do
                if type(e[1]) ~= "string" or e[1] == "" or type(e[2]) ~= "number" or e[2] < 1 or not e.why then bad = tostring(e[1]) end
            end
            t:ok(bad == nil, class .. " build: every talent has a name, points and a reason" .. (bad and (" (" .. bad .. ")") or ""))
        end
    end
end)

-- (0.35.890, review of pull request 55) The builds written from general knowledge say so where the build shows
-- and before spending; one read from the game (the druid's) doesn't; nothing is spent without the confirmation.
ns:Register("test", "talents: a build not checked in game says so, in Flow Talents and before spending", function(t)
    local T = ns.talents
    if not T then t:ok(false, "Talents.lua not loaded") return end
    for _, class in ipairs({ "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local b = ns:Get("talentBuild", class)
        t:ok(b ~= nil and b.untested == true, class .. ": marked not checked in game")
    end
    local druid = ns:Get("talentBuild", "DRUID")
    t:ok(druid ~= nil and not druid.untested, "the druid's build, read from the game, isn't")
    local nodes = { { name = "Claws", x = 100, y = 10, rank = 0, max = 5 } }
    local v = T.View(nodes, 0, { name = "Test", untested = true, order = { { "Claws", 5, why = "x" } } }, 11)
    t:ok(v.what:find(T.UNTESTED, 1, true) ~= nil, "the window says it isn't checked in game")
    v = T.View(nodes, 0, { name = "Test", order = { { "Claws", 5, why = "x" } } }, 11)
    t:ok(v.what:find(T.UNTESTED, 1, true) == nil, "a checked build says nothing")
    local list = { { name = "Claws" } }
    t:ok(T.AskText(list, { untested = true }):find("hasn't been checked in game", 1, true) ~= nil, "the confirmation says it too")
    t:ok(T.AskText(list, {}):find("hasn't been checked", 1, true) == nil, "...only for an unchecked build")
    t:ok(T.AskText(list, nil):find("Spend 1 talent point on", 1, true) ~= nil, "the confirmation asks before spending")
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
            t:ok(ns.ROLE_COLOR[rec or ""], class .. ": the levelling role is one Flow knows")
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

-- (0.35.897, review of pull request 58) /flow spec says when a class's data isn't checked in game.
ns:Register("test", "spec: class data written from general knowledge says so; the druid's and paladin's don't", function(t)
    for _, class in ipairs({ "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local d = ns:Get("class", class)
        t:ok(ns.SpecUntestedNote(d):find("not checked in game", 1, true) ~= nil, class .. ": says it isn't checked")
    end
    t:eq(ns.SpecUntestedNote(ns:Get("class", "DRUID")), "", "druid: nothing new")
    t:eq(ns.SpecUntestedNote(ns:Get("class", "PALADIN")), "", "paladin: nothing new")
    t:eq(ns.SpecUntestedNote(nil), "", "no class data: nothing")
end)
