-- Self-tests: the recipes you're close to, what's missing, and a material's
-- "Used in" tooltip lines (Modules/Crafting/Shortfall.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)).

local _, ns = ...

local MILD, WOLF, HOT, MEAT, ODD = 2678, 2672, 2692, 769, 999
local vendor = { [MILD] = true, [HOT] = true }
local function isVendor(id) return vendor[id] or false end
local function name(id) return ({ [MILD] = "Mild Spices", [HOT] = "Hot Spices", [WOLF] = "Stringy Wolf Meat", [MEAT] = "Chunk of Boar Meat" })[id] or ("item " .. id) end

local known = {
    ["Spiced Wolf Meat"] = { reagents = { [WOLF] = 1, [MILD] = 1 } },
    ["Hot Lion Chops"] = { reagents = { [MEAT] = 1, [HOT] = 1 } },
    ["Roasted Boar Meat"] = { reagents = { [MEAT] = 1 } },
    ["Far Off"] = { reagents = { [ODD] = 1, [WOLF] = 5, [MEAT] = 5 } },
    ["Half Read"] = { reagents = { [MILD] = 1 }, partial = true },
}

ns:Register("test", "shortfall: recipes you're close to list what's missing, vendor-bought first", function(t)
    local S = ns.craftShort
    local bags = { [WOLF] = 2, [MEAT] = 0 }
    local list = S.Short(known, function(id) return bags[id] or 0 end, isVendor)
    t:eq(#list, 3, "three close recipes; the one short of three kinds and the half-read one are left out")
    t:eq(list[1].recipe, "Spiced Wolf Meat", "only a vendor material missing: first")
    t:eq(list[1].missing[1].id, MILD, "the missing material")
    t:eq(list[1].missing[1].need, 1, "and how many")
    t:eq(list[2].recipe, "Roasted Boar Meat", "one kind missing before two")
    t:ok(not list[2].vendorOnly, "boar meat isn't sold by a vendor")
    t:eq(#list[3].missing, 2, "Hot Lion Chops is short of two")
    local makeable = S.Short(known, function() return 10 end, isVendor)
    t:eq(#makeable, 0, "everything in your bags: nothing is short")
    t:eq(#S.Short(nil, function() return 0 end, isVendor), 0, "no recipes seen yet: nothing")
end)

ns:Register("test", "shortfall: one line per recipe, naming the vendor when one sells it", function(t)
    local S = ns.craftShort
    local list = { { recipe = "Spiced Wolf Meat", missing = { { id = MILD, need = 1 } } },
                   { recipe = "Roasted Boar Meat", missing = { { id = MEAT, need = 2 } } } }
    local where = function(id) return id == MILD and "sold by Tharynn Bouden, Elwynn Forest" or nil end
    local lines = S.Lines(list, name, where)
    t:ok(lines[1]:find("Spiced Wolf Meat", 1, true) and lines[1]:find("1 Mild Spices", 1, true)
        and lines[1]:find("sold by Tharynn Bouden", 1, true), "recipe, count, material and seller")
    t:ok(lines[2]:find("2 Chunk of Boar Meat", 1, true) and not lines[2]:find("sold by", 1, true), "no seller known: none named")
    local cut = S.Lines(list, name, where, 1)
    t:eq(#cut, 2, "past the limit: one line, then a count")
    t:ok(cut[2]:find("+1 more", 1, true), "the count of the rest")
    t:eq(S.Where({ vendors = { { name = "Kaga", zone = "Thunder Bluff" } } }), "sold by Kaga, Thunder Bluff", "Questie's vendor")
    t:eq(S.Where({ vendors = {} }, { vendor = true }), "sold by vendors", "Flow's vendor list, no name")
    t:eq(S.Where(nil, nil), nil, "not known to be sold")
end)

ns:Register("test", "shortfall: a material's tooltip says the recipes that use it and how many more you need", function(t)
    local S = ns.craftShort
    local crafting = { Cooking = { recipes = known }, active = { Cooking = true }, drops = {} }
    local lines = S.TipLines(MILD, crafting, function(id) return ({ [WOLF] = 3 })[id] or 0 end)
    t:eq(#lines, 1, "one recipe uses Mild Spices (the half-read one isn't counted)")
    t:eq(lines[1], "Used in Spiced Wolf Meat (Cooking): you need 1 more", "how many more")
    local have = S.TipLines(MILD, crafting, function(id) return ({ [WOLF] = 3, [MILD] = 5 })[id] or 0 end)
    t:eq(have[1], "Used in Spiced Wolf Meat (Cooking): you can make 3", "enough: how many you can make")
    local meat = S.TipLines(MEAT, crafting, function() return 0 end)
    t:eq(#meat, 3, "three recipes use boar meat")
    t:eq(#S.TipLines(12345, crafting, function() return 0 end), 0, "a material no recipe uses: nothing")
end)
