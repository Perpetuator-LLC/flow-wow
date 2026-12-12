-- Self-tests: the crafting plan says where a recipe you don't know comes from,
-- from what a profession trainer showed (Modules/Crafting/RecipeSources.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)).

local _, ns = ...

local function money(c) return c .. "c" end

ns:Register("test", "recipe sources: a trainer's window becomes one list per profession, headers and unknowns left out", function(t)
    local RS = ns.recipeSources
    local lists = RS.Lists({
        { name = "Mining", category = "header", profession = "Mining" },
        { name = "Smelt Copper", category = "used", profession = "Mining", skill = 1, cost = 0 },
        { name = "Smelt Tin", category = "available", profession = "Mining", skill = 65, cost = 100 },
        { name = "Smelt Iron", category = "unavailable", profession = "Mining", skill = 125, cost = 2000 },
        { name = "Nameless line", category = "available", profession = nil },
        { name = "", category = "available", profession = "Mining" },
        { name = "Bad cost", category = "available", profession = "Mining", skill = -3, cost = 2.5 },
    })
    t:ok(lists.Mining ~= nil and #lists.Mining.rows == 4, "four usable rows under Mining")
    t:eq(lists.Mining.rows[1].state, "known", "a lesson you've used reads as known")
    t:eq(lists.Mining.rows[3].skill, 125, "the skill it asks for is kept")
    t:ok(lists.Mining.rows[4].skill == nil and lists.Mining.rows[4].cost == nil, "a skill or cost that isn't a whole number is dropped")
    t:ok(next(RS.Lists(nil)) == nil and next(RS.Lists({ 5, "x" })) == nil, "nothing in, nothing out")
end)

ns:Register("test", "recipe sources: the hint names the trainer, the price and what skill it needs", function(t)
    local RS = ns.recipeSources
    local lists = { Mining = { npc = "Brock", rows = {
        { name = "Smelt Tin", state = "available", skill = 65, cost = 100 },
        { name = "Smelt Iron", state = "unavailable", skill = 125, cost = 2000 },
        { name = "Smelt Copper", state = "known", skill = 1, cost = 0 },
    } } }
    t:eq(RS.Hint("Mining", "Smelt Tin", lists, money), "Brock teaches it, 100c", "learn it now: trainer and price")
    t:eq(RS.Hint("Mining", "Smelt Iron", lists, money), "Brock teaches it, 2000c; your Mining must be 125", "not yet: says the skill it needs")
    t:eq(RS.Hint("Mining", "Smelt Tin", lists), "Brock teaches it", "no price formatter: no price")
    t:eq(RS.Hint("Mining", "Smelt Copper", lists, money), nil, "a recipe you know gets no hint")
    t:eq(RS.Hint("Mining", "Smelt Mithril", lists, money), nil, "a recipe no trainer seen teaches: nothing guessed")
    t:eq(RS.Hint("Herbalism", "Smelt Tin", lists, money), nil, "another profession's list isn't read")
    t:eq(RS.Hint("Mining", "Smelt Tin", nil, money), nil, "no trainer seen yet")
    lists.Mining.npc = nil
    t:eq(RS.Hint("Mining", "Smelt Tin", lists, money), "your Mining trainer teaches it, 100c", "no trainer name: your trainer")
    -- A copy that says both: the one you can learn now wins.
    table.insert(lists.Mining.rows, { name = "Smelt Tin", state = "unavailable", skill = 200, cost = 5 })
    t:eq(RS.Hint("Mining", "Smelt Tin", lists, money), "your Mining trainer teaches it, 100c", "available beats unavailable")
end)

ns:Register("test", "recipe sources: the plan line carries the hint only for a recipe you don't know", function(t)
    local CP = ns.craftPlan
    local st = { recipe = "Smelt Tin", from = 65, to = 75, crafts = 5, can = 0, known = false, learn = 65, mats = {} }
    t:ok(CP.StageLine(st, nil, "Brock teaches it, 100c"):find("Learn first:|r 65 to 75: 5 x Smelt Tin (from skill 65): Brock teaches it, 100c", 1, true) ~= nil,
        "learn line: the hint follows the skill")
    t:ok(CP.StageLine(st, nil):find("teaches", 1, true) == nil, "no hint, same line as before")
    st.known = true
    st.can = 5
    t:ok(CP.StageLine(st, nil, "Brock teaches it"):find("teaches", 1, true) == nil, "a known recipe's line has no hint")
end)

-- (0.35.898, review of pull request 59) A lesson's state is one character's: the lists are kept per character.
ns:Register("test", "recipe sources: what a trainer showed is kept per character", function(t)
    t:ok(ns:Get("charData", "recipeSources") ~= nil, "recipeSources is per character")
    t:ok(type(ns.db.recipeSources) == "table", "and made at load")
end)
