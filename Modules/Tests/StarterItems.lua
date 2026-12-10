-- Self-tests for items that start a quest (0.35.863: Quests/StarterItems.lua) and the broken-promise
-- record's new fields (Planner.lua P.KeepWhy, RouteWatch.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); what they stand in for is Flow's own, and every saved table they touch is
-- put back.
--
-- "A Shipping Label showed on the Flow buttons, to click and accept its quest. I clicked it and accepted
-- the quest, but the item keeps showing."

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "starter items: an item that starts a quest stops being offered once the quest is taken or done", function(t)
    local SI = ns.starterItems
    local inLog = function(q) return q == 98248 end
    local done = function(q) return q == 500 end
    t:eq((SI.Taken({ 98248 }, false, inLog, done)), true, "its quest is in your log: taken")
    t:eq(select(2, SI.Taken({ 98248 }, false, inLog, done)), 98248, "and which quest")
    t:eq((SI.Taken({ 500 }, false, inLog, done)), true, "its quest is done: taken")
    t:eq((SI.Taken({ 77 }, false, inLog, done)), false, "its quest neither: still offered")
    t:eq((SI.Taken({}, true, inLog, done)), true, "the game says its quest is in your log: taken, whatever else is known")
    t:eq((SI.Taken(nil, false, inLog, done)), false, "starts no quest Flow knows of: offered as before")
    t:eq(SI.IdOf("item:280180"), 280180, "a step's item string")
    t:eq(SI.IdOf(280180), 280180, "a number")
    t:eq(SI.IdOf("Hearthstone"), nil, "a name: no number")
    local q, active = SI.SlotInfo({ isQuestItem = true, questID = 98248, isActive = true })
    t:ok(q == 98248 and active == true, "the game's answer as a table (newer clients)")
    q, active = SI.SlotInfo(true, 98248, false)
    t:ok(q == 98248 and active == false, "as three values (older clients)")
end)

ns:Register("test", "starter items: the Flow key drops one whose quest is taken, keeps one used for your quest", function(t)
    local SI = ns.starterItems
    with(SI, "Gone", function(item) return SI.IdOf(item) == 280180 end, function()
        t:eq(SI.Offer({ type = "item", item = "item:280180" }), false, "the Shipping Label, its quest taken: not offered")
        t:eq(SI.Offer({ type = "item", item = "item:280180", questUse = true }), true, "used for a quest in your log (quest:item): offered")
        t:eq(SI.Offer({ type = "item", item = "item:6948" }), true, "another item: offered")
        t:eq(SI.Offer({ type = "spell", spell = "Prowl" }), true, "a spell: nothing to do with it")
        local CR = ns.crates
        t:eq(CR.LabelRead(280180), true, "Crates: a label whose quest you have is read, and skipped")
        t:eq(CR.LabelRead(280181), false, "Crates: another label still to read is offered")
    end)
end)

ns:Register("test", "starter items: Flow learns which quest an item starts as you read it, and finds one your log asks for", function(t)
    local SI = ns.starterItems
    local list = {}
    t:eq(SI.Learn(list, 280180, 98248), true, "read once: kept")
    t:eq(list[280180], 98248, "item -> quest")
    t:eq(SI.Learn(list, 280180, 98248), false, "the same again: nothing new")
    t:eq(SI.Learn(list, nil, 98248), false, "QUEST_DETAIL from an NPC (no item): nothing")
    t:eq(SI.Learn(list, 0, 98248), false, "item 0: nothing")
    t:eq(SI.AskedBy("Shipping Label", { [98248] = { "1/1 Shipping Label" }, [5741] = { "1/1 Sceptre of Light" } }), 98248,
        "the quest whose objective names the label")
    t:eq(SI.AskedBy("Shipping Label", { [5741] = { "1/1 Sceptre of Light" } }), nil, "no quest asks for it: nil")
    t:eq(SI.AskedBy(nil, { [1] = { "x" } }), nil, "no name: nil")
    -- Saved for every character, set up at load.
    t:ok(type(ns.db.quests.itemStarts) == "table", "the learned list is in Flow's saved data")
end)

ns:Register("test", "broken promises: the record says whether the old first step was weighed for keeping", function(t)
    local P, RW = ns.planner, ns.routeWatch
    local function stop(key, deps, soft) return { key = key, goal = { key = key, text = "Step " .. key, deps = deps, softDeps = soft } } end
    t:eq(P.KeepWhy(nil, nil, "a", {}), nil, "nothing to keep: nil")
    t:eq(P.KeepWhy("a", "b", "b", {}).code, "asked", "another step asked first")
    t:eq(P.KeepWhy("a", nil, "a", { stop("a") }).code, "first", "first anyway")
    t:eq(P.KeepWhy("a", nil, "b", { stop("b") }).code, "cut", "not among the steps planned")
    local w = P.KeepWhy("a", nil, "e", { stop("e"), stop("a", { "e" }, { e = true }) })
    t:eq(w.code, "waits", "it waits for a step planned")
    t:ok(w.text:find("Step e", 1, true) and w.text:find("escort", 1, true), "names it, and that it was put before it: " .. tostring(w.text))
    t:eq(P.KeepWhy("a", nil, "b", { stop("b"), stop("a", { "gone" }) }).code, "weighed", "a step it waited for that's done: weighed")
    t:eq(RW.Theme({ newKey = "e", keep = "waits" }), "waits", "theme: made to wait")
    t:eq(RW.Theme({ newKey = "e", keep = "cut" }), "cut", "theme: fell out of the plan")
    t:eq(RW.Theme({ newKey = "e", keep = "weighed", steadyWon = true }), "cost", "weighed and beaten: cost, as before")
    t:eq(RW.Theme({ newKey = "e", forcedBy = "urgent", keep = "waits" }), "urgent", "urgent still wins")
    t:ok(RW.THEMES.waits and RW.THEMES.cut, "both themes have words")
end)
