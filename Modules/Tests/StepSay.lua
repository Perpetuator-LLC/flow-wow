-- Self-tests for what the arrow's second line says at the step you're standing at (26.53.91, Nav/StepSay.lua). Same harness
-- as Modules/Tests.lua. "It just says you're here ... What do I do?"

local _, ns = ...
local with = ns.tests.With
local SELLERS = { "Nerrist", "Old Pete", "Far Away" }
local RECIPE = "Buy Recipe: Curiously Tasty Omelet"
local function omelet() return { key = "buy:3682", kind = "merchant", npcs = SELLERS, buys = { item = 3682, name = "Recipe: Curiously Tasty Omelet", need = 1, from = "vendor" }, text = RECIPE } end

ns:Register("test", "at the step: who to talk to, by name, by what they are, or \"them\"", function(t)
    local SY = ns.stepSay
    local function say(g, who, talking) return SY.Say(g, ns.nav:StopKind(g), g.text, who, talking) end
    t:eq(say(omelet(), "Nerrist"), "Talk to Nerrist", "a vendor, and the first line says what to buy")
    t:eq(say(omelet(), nil), "Talk to the vendor here", "nobody known")
    t:eq(say(omelet(), "Nerrist", "Nerrist"), "Buy it now", "their window is open")
    t:eq(say(omelet(), "Nerrist", "Old Pete"), "Talk to Nerrist", "somebody else's is")
    local g = omelet()
    g.text, g.buys = "Something for your cooking", { name = "Hot Spices", need = 7, from = "vendor" }
    t:eq(say(g, "Nerrist"), "Talk to Nerrist: buy 7 Hot Spices", "the first line doesn't say what: this one does")
    for _, c in ipairs({
        { { key = "train:class", text = "Train (Harruk)" }, "Harruk", "Talk to them", "a trainer the first line names" },
        { { key = "train:Cooking", text = "Train Cooking" }, "Zamja", "Talk to Zamja", "one it doesn't" },
        { { key = "train:Cooking", text = "Train Cooking" }, nil, "Talk to the trainer here", "no name" },
        { { key = "weaponskill:7", kind = "classtrainer", text = "Learn Swords" }, nil, "Talk to the weapon master here", "a weapon master" },
        { { key = "flightpath:Doras", kind = "flight", text = "Learn the flight path: Doras" }, "Doras", "Talk to them", "a flight master" },
        { { key = "hearth:x", text = "Set hearthstone: Innkeeper Test (Town)" }, "Innkeeper Test", "Talk to them", "an innkeeper" },
        { { key = "bank", kind = "merchant", text = "Put 5 stacks away" }, "Karus", "Talk to Karus", "a banker" },
        { { key = "bank:Cooking", kind = "merchant", fetch = { [1] = 2 }, text = "Get 2 x" }, nil, "Talk to the banker here", "something out of the bank" },
        { { key = "auctionhouse", kind = "merchant", text = "Sell 5 stacks" }, "Auctioneer Test", "Talk to Auctioneer Test", "an auctioneer" },
        { { key = "need:5", kind = "buy", buys = { name = "Wool Cloth", need = 5, from = "ah" }, text = "Buy 5 Wool Cloth" }, nil, "Talk to the auctioneer here", "something from the auction house" },
        { { key = "merchant", text = "Sell 9 items" }, "Nerrist", "Talk to Nerrist", "any vendor" },
        { { key = "repair", text = "Repair: Test (worn gear at 9%)" }, "Test", "Talk to them", "a repair" },
        { { key = "pickup:1", text = 'Sovik: accept "X"' }, "Sovik", "Talk to them", "a quest's giver" },
        { { key = "1:done", kind = "daily", text = "Turn in" }, "Sovik", "Talk to Sovik", "a daily's" },
        { { key = "1:done", thing = true, text = 'Wanted Poster: turn in "X"' }, "Wanted Poster", "Click it", "a poster isn't talked to" },
        { { key = "1:done", thing = true, text = "Turn in" }, "Wanted Poster", "Click the Wanted Poster", "nor when only this line names it" },
        { { key = "1:1", kind = "talk", text = "Speak with Rexxar" }, "Rexxar", "Talk to them", "an objective to talk to somebody" },
        { { key = "mail:5", kind = "merchant", mailbox = true, text = "Get 5 Wool Cloth" }, nil, "Open the mailbox", "a mailbox" },
        { { key = "craft:Cooking:X", kind = "craft", station = "fire", text = "Make 5 x X" }, nil, "At the fire: cook it here", "a fire" },
        { { key = "craft:Mining:X", kind = "craft", station = "forge", text = "Smelt" }, nil, "At the forge: make it here", "a forge" },
        { { key = "craft:Tailoring:X", kind = "craft", anywhere = true, text = "Make 5 x X" }, nil, "Make it where you stand", "no place of its own" },
    }) do t:eq(say(c[1], c[2]), c[3], c[4]) end
end)

ns:Register("test", "at the step: where there's nobody to talk to it's \"You're here\" as before", function(t)
    local SY = ns.stepSay
    for _, g in ipairs({
        { key = "1:1", kind = "kill", npcs = { "Hatefury Satyr" } }, { key = "1:2", kind = "collect", npcs = { "Boar" } }, { key = "1:3", kind = "daily", npcs = { "Boar" } },
        { key = "1:4", kind = "use" }, { key = "skill:Herbalism" }, { key = "user:wp" }, { key = "party:1" },
        { key = "cross:1", kind = "merchant", toCont = 1, npcs = { "Zeppelin" } }, { key = "ride:x", kind = "merchant", crossing = "x" },
        { key = "fly:a>b", kind = "flight", fly = { to = "b" } }, { key = "1:done", helping = "Someone", npcs = { "Sovik" } },
        { key = "pickup:2", text = "Accept" }, { key = "skillplan:Cooking", kind = "proftrainer" },
    }) do
        local who = g.npcs and g.npcs[1]
        t:eq(SY.Say(g, ns.nav:StopKind(g), g.text or "x", who), nil, g.key)
    end
end)

ns:Register("test", "at the step: of several sellers, the one who stands at this spot", function(t)
    local SY = ns.stepSay
    local at = { cont = 1, wx = 100, wy = 100 }
    local spots = { Nerrist = { { cont = 1, wx = 104, wy = 100 } }, ["Old Pete"] = { { cont = 1, wx = 100, wy = 112 }, { cont = 1, wx = 900, wy = 0 } },
        ["Far Away"] = { { cont = 0, wx = 100, wy = 100 }, { cont = 1, wx = 5000, wy = 100 } } }
    local function of(n) return spots[n] or {} end
    t:eq(SY.WhoAt(omelet(), at, of), "Nerrist", "the nearest of the two here")
    spots.Nerrist = { { cont = 1, wx = 2000, wy = 0 } }
    t:eq(SY.WhoAt(omelet(), at, of), "Old Pete", "the other one")
    spots["Old Pete"] = nil
    t:eq(SY.WhoAt(omelet(), at, of), nil, "never one in another town or over the sea")
    t:eq(SY.WhoAt({ npcs = { "Only" } }, at, of), "Only", "one there is: that one")
    t:eq(SY.WhoAt(omelet(), { npc = "Tagged" }, of), "Tagged", "a spot that says who stands there")
    -- As the arrow asks: once for a step, not at every look.
    local g, asked = omelet(), 0
    with(ns.nav, "ToWorld", function(_, _, x, y) return 1, x, y end, function()
    with(ns.places, "Points", function(_, n) asked = asked + 1; return n == "Nerrist" and { { map = 1, x = 101, y = 100 } } or {} end, function()
    with(ns.routeSettle.ui, "talking", false, function()
        t:eq(SY.At(g, at, RECIPE), "Talk to Nerrist", "the arrow's line")
        SY.At(g, at, RECIPE)
        t:eq(asked, #SELLERS, "each is looked up once")
    end) end) end)
end)
