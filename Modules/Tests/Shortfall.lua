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
    t:eq(#meat, 4, "three recipes use boar meat: a line that sums them up, then each")
    t:eq(meat[1], "Used in 3 recipes you know: 3 need more of it", "the summary comes first (the line a short tooltip shows)")
    t:eq(#S.TipLines(12345, crafting, function() return 0 end), 0, "a material no recipe uses: nothing")
end)

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local BAR, ORE, FLUX = 987654711, 987654712, 987654713
local smith = {
    ["Test Bracers"] = { reagents = { [BAR] = 2 } },
    ["Test Chain"] = { reagents = { [BAR] = 4, [FLUX] = 1 } },
}
local function counts(tbl) return function(id) return tbl[id] or 0 end end
local function smeltBar(id) return id == BAR and { from = ORE, n = 1 } or nil end
local function matName(id) return ({ [BAR] = "Test Bar", [ORE] = "Test Ore", [FLUX] = "Test Flux" })[id] or ("item " .. id) end

ns:Register("test", "shortfall: what your bank holds or your ore smelts isn't called missing (the skill plan's one count)", function(t)
    local S = ns.craftShort
    local noVendor = function() return false end
    -- In the bank: not missing, and worded the plan's way.
    local list = S.Short({ ["Test Bracers"] = smith["Test Bracers"] }, counts({}), noVendor, counts({ [BAR] = 2 }), smeltBar)
    t:eq(#list, 1, "bars in the bank: the recipe is in reach, your bags can't make it yet")
    t:eq(#list[1].missing, 0, "nothing is missing")
    t:eq(list[1].mats[1].take.bank, 2, "both bars come from the bank")
    local line = S.Lines(list, matName)[1]
    t:ok(line:find("Test Bar x2: 2 from your bank", 1, true) ~= nil, "said as Flow Crafting Plan says it")
    -- Smelted from ore in the bags.
    list = S.Short({ ["Test Bracers"] = smith["Test Bracers"] }, counts({ [ORE] = 5 }), noVendor, counts({}), smeltBar)
    t:eq(#list[1].missing, 0, "ore in your bags smelts into the bars: not missing")
    t:ok(S.Lines(list, matName)[1]:find("smelt 2 from 2 Test Ore", 1, true) ~= nil, "and it says to smelt them")
    -- Part from the bank, part still short.
    list = S.Short({ ["Test Bracers"] = smith["Test Bracers"] }, counts({}), noVendor, counts({ [BAR] = 1 }), nil)
    t:eq(list[1].missing[1].need, 1, "one in the bank of two: one still short")
    line = S.Lines(list, matName, function(id) return id == BAR and "sold by nobody you know" or nil end)[1]
    t:ok(line:find("1 from your bank", 1, true) ~= nil and line:find("1 still to get", 1, true) ~= nil, "both said")
    -- Bags alone make it: not in this list (Flow Batch's own rows have it).
    t:eq(#S.Short(smith, counts({ [BAR] = 4, [FLUX] = 1 }), noVendor, counts({ [BAR] = 9 }), smeltBar), 0, "what your bags make isn't 'almost'")
    -- Each recipe is asked alone: one recipe's bars aren't taken from the other's.
    list = S.Short(smith, counts({ [FLUX] = 1 }), noVendor, counts({ [BAR] = 4 }), smeltBar)
    t:eq(#list, 2, "four bars in the bank reach either recipe")
    t:ok(#list[1].missing == 0 and #list[2].missing == 0, "neither is short")
    -- The tooltip's lines use the same count.
    local crafting = { Smithing = { recipes = { ["Test Bracers"] = smith["Test Bracers"] } } }
    t:eq(S.TipLines(BAR, crafting, counts({}), counts({ [BAR] = 2 }), smeltBar)[1],
        "Used in Test Bracers (Smithing): enough, with what's in your bank", "the bank counts on the tooltip too")
    t:eq(S.TipLines(BAR, crafting, counts({ [ORE] = 2 }), counts({}), smeltBar)[1],
        "Used in Test Bracers (Smithing): enough, once you smelt your ore", "and so does ore to smelt")
    t:eq(S.TipLines(BAR, crafting, counts({ [BAR] = 1 }), counts({}), smeltBar)[1],
        "Used in Test Bracers (Smithing): you need 1 more", "short by what bags, bank and ore don't cover")
end)

ns:Register("test", "shortfall: Flow Batch's 'almost' part hides when there is nothing, and takes room when there is", function(t)
    local S = ns.craftShort
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(300, 200); frame:SetPoint("CENTER"); frame:Hide()
    local where = function() return nil end
    with(S, "Now", function() return {}, where end, function()
        local ok, y = pcall(S.Draw, frame, "Smithing", 50, 300)
        t:ok(ok, "drawing nothing doesn't error" .. (ok and "" or (": " .. tostring(y))))
        t:eq(y, 50, "nothing to say: no room taken")
        t:ok(frame.shortHdr and not frame.shortHdr:IsShown() and not frame.shortText:IsShown(), "and both texts hidden")
    end)
    local list = S.Short(smith, counts({ [FLUX] = 1 }), function() return false end, counts({ [BAR] = 1 }), smeltBar)
    with(S, "Now", function() return list, where end, function()
        local ok, y = pcall(S.Draw, frame, "Smithing", 50, 300)
        t:ok(ok and type(y) == "number" and y > 50, "something to say: the window grows")
        t:ok(frame.shortHdr:IsShown() and frame.shortText:IsShown(), "and both texts show")
        t:ok((frame.shortText:GetText() or ""):find("Test Bracers", 1, true) ~= nil, "with the recipe in them")
    end)
    with(S, "Now", function() return {}, where end, function()
        t:eq(S.Draw(frame, "Smithing", 50, 300), 50, "nothing again: no room")
        t:ok(not frame.shortText:IsShown(), "and hidden again")
    end)
    with(S, "Now", function() return nil end, function()
        t:ok(pcall(S.Draw, frame, "Smithing", 50, 300), "no list at all: no error")
    end)
end)

ns:Register("test", "shortfall: 'nobody sells it' isn't kept (the vendor data may come later); a tooltip's lines are kept until your bags change", function(t)
    local S, IS = ns.craftShort, ns.itemSource
    local ID = 987654721
    if IS then
        with(IS, "Info", function() return nil end, function()
            t:eq(S.WhereNow(ID), nil, "no data yet: no vendor")
        end)
        with(IS, "Info", function() return { vendors = { { name = "Test Seller", zone = "Test Zone" } } } end, function()
            t:eq(S.WhereNow(ID), "sold by Test Seller, Test Zone", "asked again once the data is there")
        end)
    end
    local calls = 0
    S.Forget()
    with(S, "TipLines", function() calls = calls + 1 return { "x" } end, function()
        S.TipNow(ID); S.TipNow(ID)
        t:eq(calls, 1, "the same item twice: worked out once")
        S.Forget()
        S.TipNow(ID)
        t:eq(calls, 2, "after your bags changed: worked out again")
    end)
    S.Forget()
end)

ns:Register("test", "click: the tick for recipes on a material's tooltip; off unless you turn it on", function(t)
    local S = ns.craftShort
    local row
    for _, def in ipairs(ns.settings.extraChecks) do
        if type(def) == "table" and type(def.label) == "string" and def.label:find("Recipes that use it", 1, true) then row = def end
    end
    t:ok(row ~= nil, "the tick is on the settings page")
    if not row then return end
    t:ok(row.label:find("(not checked in game yet)", 1, true) ~= nil, "and says it isn't checked in game yet")
    t:eq(ns.settings.PlaceOf(row, "subject"), "professions", "filed under Professions and Crafting")
    ns.db.settings = ns.db.settings or {}
    local keep = ns.db.settings.usedInTip
    ns.db.settings.usedInTip = nil
    t:eq(row.get(), false, "never set: off")
    local lines = {}
    local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
    local part = ns:Get("itemTipPart", "usedIn")
    with(S, "TipNow", function() return { "Used in Test (Smithing): you need 1 more" } end, function()
        part.write(tip, nil, 987654731)
        t:eq(#lines, 0, "off: nothing on the tooltip")
        t:ok(pcall(row.set, true), "ticking it doesn't error")
        t:eq(S.TipOn(), true, "ticked: on")
        part.write(tip, nil, 987654731)
        t:eq(#lines, ns.db.crafting and 1 or 0, "on: the line is added")
        t:ok(pcall(row.set, false), "unticking it doesn't error")
        t:eq(S.TipOn(), false, "unticked: off")
    end)
    ns.db.settings.usedInTip = keep
    S.Forget()
end)
