-- Self-tests for spec icons (0.35.982: Modules/SpecIcons.lua). Pure: class data and the game's answer are passed
-- in, so they don't depend on the character playing; nothing of the game's is stood in for.
--
-- "The item upgrade marks show plain green, red and blue squares instead of a spec icon for each spec."

local _, ns = ...

ns:Register("test", "spec icons: every class has an icon for every role, with no game answer", function(t)
    local SI = ns.specIcons
    for _, class in ipairs({ "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR", "PALADIN", "DRUID" }) do
        local data = ns:Get("class", class)
        t:ok(data ~= nil, class .. " has class data")
        local r = SI.Resolve(class, data, {})
        for _, role in ipairs(SI.ROLES) do
            t:ok(r[role] and r[role].icon ~= nil, class .. " " .. role .. " has an icon")
            local s = data and data.specs and data.specs[role]
            if s then t:ok(r[role].from ~= "role", class .. " " .. role .. ": a spec it has gets its own icon, not the role's") end
        end
    end
end)

ns:Register("test", "spec icons: the game's first, then class data, built-in, role", function(t)
    local SI = ns.specIcons
    local data = { specs = { dps = { name = "Arms / Fury" }, tank = { name = "Protection", icon = "own" } } }
    local game = { { name = "Fury", icon = 2 }, { name = "Arms", icon = 1 }, { name = "Protection", icon = 3 } }
    local r = SI.Resolve("X", data, game, { X = { dps = "b-dps", tank = "b-tank" } }, { dps = "r", heal = "r-heal", tank = "r" })
    t:eq(r.dps.icon, 1, "the tree named first in Flow's name (Arms)")
    t:eq(r.dps.from, "game", "said to come from the game")
    t:eq(r.tank.icon, 3, "the game's beats the class data's")
    t:eq(r.heal.icon, "r-heal", "a role the class hasn't: the role's icon")
    r = SI.Resolve("X", data, {}, { X = { dps = "b-dps" } }, {})
    t:eq(r.dps.icon, "b-dps", "no game answer: the built-in")
    t:eq(r.tank.icon, "own", "no game answer: the class data's")
end)

ns:Register("test", "spec icons: two roles on one game tree keep their own icons", function(t)
    local SI = ns.specIcons
    local data = { specs = { dps = { name = "Feral (Cat)", icon = "cat" }, tank = { name = "Feral (Bear)", icon = "bear" },
        heal = { name = "Restoration" } } }
    local r = SI.Resolve("Y", data, { { name = "Feral Combat", icon = 9 }, { name = "Feral", icon = 9 }, { name = "Restoration", icon = 7 } }, {}, {})
    t:eq(r.dps.icon, "cat", "cat isn't the bear's picture")
    t:eq(r.tank.icon, "bear", "nor bear the cat's")
    t:eq(r.heal.icon, 7, "a tree only one role names is the game's")
    t:eq(SI.Match("Shadow", { { name = "Holy", icon = 1 } }), nil, "no tree named: no match")
    t:eq(SI.Match("Holy", { { name = "Holy", icon = 0 } }), nil, "an empty icon isn't one")
end)
