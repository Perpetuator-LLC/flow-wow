-- An item's name, for the whole of Flow (Items/ItemName.lua), 26.53.128.
--
-- "Flow is suggesting that I buy the Mageweave bandage. Manual? It shows item 16113 instead of the actual text."
local _, ns = ...
local function with(...) return ns.tests.With(...) end

local MANUAL, NEW = 16113, 99991301   -- (NEW: no such item, so the game never has its name)

ns:Register("test", "item names: the game hasn't answered: Flow's own guide has the manual's name", function(t)
    local IN = ns.itemName
    with(ns.api, "ItemInfo", function() return nil end, function()
        with(IN, "Game", function() return nil end, function()
            t:eq(IN.Of(MANUAL), "Manual: Mageweave Bandage", "from the guide")
            t:eq(IN.InStep(MANUAL, true), "Manual: Mageweave Bandage", "in a step")
            t:eq(IN.waiting[MANUAL], nil, "nothing to wait for")
            local lines = ns.craftPlan.ShopLines({ { id = MANUAL, need = 1, cost = 4690, buy = true, profs = { "First Aid" } } },
                ns.skillPlan.ItemName, function(c) return c .. "c" end)
            t:ok(lines[2]:find("1 Manual: Mageweave Bandage", 1, true), "Flow Crafting Plan's list: " .. lines[2])
            t:eq(ns.buySteps.NameOf(MANUAL), "Manual: Mageweave Bandage", "Flow Auctions' buying list")
        end)
    end)
end)

ns:Register("test", "item names: recipes tell what they make, but not what isn't an item", function(t)
    local got = ns.itemName.FromRecipes({
        { ["First Aid"] = { ["Silk Bandage"] = { item = 6450 } } },
        { Mining = { recipes = { ["Smelt Iron"] = { item = 3575 } } }, Alchemy = { ["Transmute: Arcanite"] = { item = 12360 } } },
    })
    t:eq(got[6450], "Silk Bandage", "a recipe is called what it makes")
    t:eq(got[3575], nil, "Smelt Iron makes Iron Bars: not its name")
    t:eq(got[12360], nil, "nor a transmute")
end)

ns:Register("test", "item names: a name that comes late is said at once in a step, a window and the chat, and never a number before", function(t)
    local IN = ns.itemName
    local name, asked, drawn, told
    with(IN, "Game", function() return name end, function()
        with(ns.nav, "RequestCollect", function(why) asked = why end, function()
            with(ns.perf, "Later", function() end, function()
                t:eq(IN.InStep(NEW, true), "item", "behind a number")
                t:eq(IN.Say(NEW), "an item", "on its own")
                t:ok(not (IN.Say(NEW) .. IN.InStep(NEW)):find("%d"), "no number")
                IN.When(NEW, function(n) told = n end)
                t:eq(told, nil, "a chat line waits for it")
                name = "Raptor Egg"
                with(ns, "Each", function(_, kind)
                    t:eq(kind, "nameDraw", "the windows that say names")
                    return pairs({ a = function(ids) drawn = ids[NEW] end, b = function() error("one that fails") end })
                end, function()
                    t:ok(IN.Arrived(NEW, true), "the game answered")
                    t:eq(told, "Raptor Egg", "the chat line, once")
                    t:eq(asked, nil, "the steps after the windows' kept lists")
                    IN.Draw()
                end)
                t:eq(drawn, true, "each window is drawn, whatever another did")
                t:ok(asked, "and the steps are gathered again")
                t:eq(IN.InStep(NEW, true), "Raptor Egg", "with the name")
                t:ok(not IN.Arrived(NEW, true), "nobody waits any more")
            end)
        end)
    end)
end)

ns:Register("test", "item names: one the game doesn't have is asked for once, and only what a step says gathers the steps", function(t)
    local IN = ns.itemName
    local asked = 0
    with(IN, "Game", function() return nil end, function()
        with(ns.nav, "RequestCollect", function() asked = asked + 1 end, function()
            with(ns.perf, "Later", function() end, function()
                IN.InStep(NEW)
                IN.Arrived(NEW, false)
                IN.Draw()
                t:eq(asked, 0, "no such item: nothing is gathered for it")
                IN.InStep(NEW)
                t:ok(IN.waiting[NEW].none, "nor asked for again")
                IN.Say(NEW + 1)
                IN.Arrived(NEW + 1, true)
                IN.Draw()
                t:eq(asked, 0, "a window's name: the steps stay as they are")
            end)
        end)
    end)
end)

ns:Register("test", "item names: a kept number or plain word is made anew, a kept name stays", function(t)
    local IN = ns.itemName
    with(IN, "Game", function(id) return id == NEW and "Raptor Egg" or nil end, function()
        t:eq(IN.Late("item " .. NEW, NEW), "Raptor Egg", "saved by an older version")
        t:eq(IN.Late("a recipe", NEW), "Raptor Egg", "a plain word")
        t:eq(IN.Late(nil, NEW), "Raptor Egg", "nothing")
        t:eq(IN.Late("Your own words", NEW), "Your own words", "a name")
        t:eq(IN.Diag(NEW), "Raptor Egg [" .. NEW .. "]", "the diagnostics say both")
        t:eq(IN.Diag(NEW + 1), "item " .. (NEW + 1), "or the number alone")
    end)
end)
