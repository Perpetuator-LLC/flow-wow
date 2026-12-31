-- Self-tests for crates a quest wants filled (0.35.908, Items/CrateSteps.lua, Items/Crates.lua). Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)); everything they stand in for is Flow's own, and put back.
--
-- "I had the quest 'You're Hired,' which says to turn in 3 waylaid crates. And I have the crates, but I don't
-- have the materials to fill them. So it should tell me to get the materials to fill them, and it should not
-- tell me to turn them in until I have all those materials in and they're filled."

local _, ns = ...

local with = ns.tests.With

local HERBS, FLOWER, LABEL = 987654901, 987654902, 987654903
local KINGS, PEACE = 987654911, 987654912

local function herbs()
    return { id = HERBS, name = "Waylaid Crate: Journeyman Herbs", kind = "fill", count = 1, family = "Waylaid Crate",
        bundles = { { n = 10, name = "Kingsblood" }, { n = 20, name = "Peacebloom" }, { n = 10, name = "Liferoot" } } }
end
local function flower()
    return { id = FLOWER, name = "Waylaid Crate: Flowering Expert Herbs", kind = "fill", count = 1, family = "Waylaid Crate", bundles = {} }
end
-- The objective as the player's snapshot had it.
local function objective()
    return { key = "100361:1", title = "You're Hired!", text = "You're Hired!: 1 -> 3 Waylaid Crates delivered", left = 2,
        kind = "kill", deps = {}, details = {} }
end
local function stockOf(t)
    return function(name)
        local s = t[name] or {}
        return s.bags or 0, s.bank or 0, s.id
    end
end
local function byKey(steps)
    local out = {}
    for _, s in ipairs(steps or {}) do out[s.key] = s end
    return out
end

ns:Register("test", "crates: the crate's list is read through colour codes, |n breaks, bullets and 10x", function(t)
    local CR = ns.crates
    local b = CR.Bundles({ { left = "|cff00ff00Use: Fill the crate with any bundle from the following:|r|n|cffffffff- 10 Kingsblood|r|n- 20 Peacebloom" } })
    t:eq(#b, 2, "two bundles through colour codes and |n")
    t:ok(b[1] and b[1].n == 10 and b[1].name == "Kingsblood", "10 Kingsblood, without its colour code")
    b = CR.Bundles({ { left = "Use: fill this crate with one of:" }, { left = "\226\128\162 5 Swiftthistle" }, { left = "10x Bruiseweed" } })
    t:ok(#b == 2 and b[1].name == "Swiftthistle" and b[2].n == 10 and b[2].name == "Bruiseweed", "a bullet, and 10x, after \"fill\" in any case")
    t:eq(#CR.Bundles({ { left = "- 10 Kingsblood" } }), 0, "no list without the crate's fill words")
    t:eq(CR.Family("Waylaid Crate: Journeyman Herbs"), "Waylaid Crate", "the family the quest's words use")
    t:eq(CR.Family("Waylaid Crate"), "Waylaid Crate", "an unread crate is of the same family")
    local w = CR.Words({ { left = "Waylaid Crate: X" }, { left = "Use: Fill|nit\nnow", right = "R" } })
    t:ok(w:find("Waylaid Crate: X | Use: Fill!nit / now [R]", 1, true) ~= nil, "its words on one line for the diagnostics: " .. w)
end)

ns:Register("test", "crates: an objective that counts crates is told from its words, not its quest's title", function(t)
    local CS = ns.crateSteps
    local g = objective()
    t:eq(CS.Words(g), "1 -> 3 Waylaid Crates delivered", "the objective's own words")
    t:eq(#CS.FamiliesIn(CS.Words(g), { "Waylaid Crate" }), 1, "\"Waylaid Crates delivered\" names the Waylaid Crate")
    t:eq(#CS.FamiliesIn("0 -> 10 Thistlefur Totems", { "Waylaid Crate" }), 0, "another objective: none")
    local titled = { title = "A Waylaid Crate Story", text = "A Waylaid Crate Story: 0 -> 5 Bristleback Quills" }
    t:eq(#CS.FamiliesIn(CS.Words(titled), { "Waylaid Crate" }), 0, "the quest's title doesn't count")
    t:eq(CS.Left(g), 2, "2 still to deliver (goal.left)")
    t:eq(CS.Left({ title = "You're Hired!", text = "You're Hired!: 1 -> 3 Waylaid Crates delivered" }), 2, "or read from 1 -> 3")
end)

ns:Register("test", "crates: no materials: get them first, then fill, and the delivery waits (the player's case)", function(t)
    local CS = ns.crateSteps
    local plan = CS.Plan(objective(), { herbs(), flower() }, 0, stockOf({ Kingsblood = { bags = 3, id = KINGS } }))
    local s = byKey(plan.steps)
    local mats, fill = s["crate:mats:" .. HERBS], s["crate:fill:" .. HERBS]
    t:ok(mats ~= nil, "a step to get the materials")
    t:eq(mats and mats.text, "Get 10 Kingsblood for Waylaid Crate: Journeyman Herbs", "the bundle you're nearest to (3 of 10)")
    t:ok(mats and mats.blockedBy and mats.blockedBy:find("you have 3 of 10 Kingsblood", 1, true) ~= nil, "off the route with what you have: " .. tostring(mats and mats.blockedBy))
    t:ok(mats and mats.blockedBy:find("20 Peacebloom", 1, true) ~= nil, "and the other bundles it takes")
    -- (0.35.915: route-check had it as "CHECK: other reason": it says where they come from, last.)
    t:ok(mats and mats.blockedBy:sub(-#CS.GET) == CS.GET, "and where they come from: gather or buy them")
    t:ok(mats and mats.blockedBy:find("^you have %d+ of %d+ .*: gather them, or buy them at the auction house$") ~= nil,
        "in the words route-check sorts as expected")
    t:eq(fill and fill.text, "Fill Waylaid Crate: Journeyman Herbs: 10 Kingsblood", "then fill it: short and specific")
    t:eq(fill and fill.deps and fill.deps[1], "crate:mats:" .. HERBS, "filling waits for the materials")
    local fl = s["crate:fill:" .. FLOWER]
    t:ok(fl and fl.blockedBy and fl.blockedBy:find("can't read", 1, true) ~= nil, "a crate whose list Flow can't read says so")
    t:eq(#plan.deps, 2, "the objective waits for both crates (2 to deliver)")
    t:eq(plan.short, 0, "two crates for two deliveries")
end)

ns:Register("test", "crates: the delivery and the turn-in leave the route until the crates are filled", function(t)
    local CS, N = ns.crateSteps, ns.nav
    local plan = CS.Plan(objective(), { herbs() }, 0, stockOf({}))
    local obj = objective()
    obj.left = 1
    obj.deps = plan.deps
    local turnIn = { key = "100361:done", text = "Dokimi: turn in \"You're Hired!\"", deps = { "100361:1" } }
    local known, shown = { [obj.key] = obj, [turnIn.key] = turnIn }, { obj, turnIn }
    for _, st in ipairs(plan.steps) do
        known[st.key] = st
        if not st.blockedBy then shown[#shown + 1] = st end
    end
    local kept, held = N.HoldForDropped(shown, known)
    local h = byKey(held)
    t:eq(#kept, 0, "nothing of it on the route: " .. #kept)
    t:ok(h["100361:1"] and h["100361:1"].blockedBy:find("first: Fill Waylaid Crate", 1, true) ~= nil,
        "the delivery waits for the filling: " .. tostring(h["100361:1"] and h["100361:1"].blockedBy))
    t:ok(h["100361:done"] ~= nil, "the turn-in waits too")
    t:ok(h["crate:fill:" .. HERBS] and h["crate:fill:" .. HERBS].blockedBy:find("Get 10 Kingsblood", 1, true) ~= nil, "filling waits for the materials")
end)

ns:Register("test", "crates: materials in your bags, in your bank, a label to read, or crates ready to deliver", function(t)
    local CS = ns.crateSteps
    local p = CS.Plan(objective(), { herbs() }, 0, stockOf({ Peacebloom = { bags = 25 } }))
    local s = byKey(p.steps)
    t:eq(#p.steps, 1, "in your bags: only the fill step")
    t:eq(s["crate:fill:" .. HERBS] and s["crate:fill:" .. HERBS].text, "Fill Waylaid Crate: Journeyman Herbs: 20 Peacebloom", "the bundle you have")
    t:ok(s["crate:fill:" .. HERBS] and s["crate:fill:" .. HERBS].anywhere, "done where you stand (the Flow key)")
    p = CS.Plan(objective(), { herbs() }, 0, stockOf({ Peacebloom = { bags = 5, bank = 130, id = PEACE } }))
    s = byKey(p.steps)
    local bank = s["crate:bank:" .. HERBS]
    t:eq(bank and bank.text, "Bank: take out 15 Peacebloom (for Waylaid Crate: Journeyman Herbs)", "in your bank: take out what's missing")
    t:eq(bank and bank.fetch and bank.fetch[PEACE], 15, "the bank step fetches 15")
    t:eq(s["crate:fill:" .. HERBS].deps[1], "crate:bank:" .. HERBS, "then fill")
    p = CS.Plan(objective(), { { id = LABEL, name = "Waylaid Crate", kind = "unread", count = 1, family = "Waylaid Crate" } }, 0, stockOf({}))
    t:eq(p.steps[1] and p.steps[1].text, "Read the Waylaid Crate's label", "an unread crate: read its label first")
    p = CS.Plan(objective(), { herbs() }, 2, stockOf({}))
    t:eq(#p.steps + #p.deps, 0, "two filled crates in your bags: nothing to fill, go deliver")
    p = CS.Plan(objective(), { herbs() }, 1, stockOf({}))
    t:eq(#p.deps, 1, "one ready, one to fill: fill it first")
    p = CS.Plan(objective(), {}, 0, stockOf({}))
    t:eq(#p.deps, 0, "no crates at all: the step stands as it is")
    t:eq(p.short, 2, "and the diagnostics say two are missing")
    -- One crate you can fill now goes before one you can't.
    local h2 = herbs()
    h2.id, h2.name = HERBS + 100, "Waylaid Crate: Apprentice Herbs"
    h2.bundles = { { n = 20, name = "Silverleaf" } }
    local one = objective()
    one.left = 1
    p = CS.Plan(one, { herbs(), h2 }, 0, stockOf({ Silverleaf = { bags = 20 } }))
    t:eq(p.deps[1], "crate:fill:" .. h2.id, "one to deliver: the crate you can fill now")
end)

ns:Register("test", "crates: a hand-in is learned as a filled crate only once the game counts it", function(t)
    local CS = ns.crateSteps
    local took = { { id = 1, name = "Sealed Crate" }, { id = 2, name = "Snufflenose Command Stick" } }
    local b = CS.Belongs(took, "A Sealed Crate", { "Waylaid Crate" })
    t:eq(#b, 2, "a crate quest's hand-in: every item it took is a candidate")
    b = CS.Belongs({ { id = 3, name = "Blueleaf Tuber" } }, "Blueleaf Tubers", { "Waylaid Crate" })
    t:eq(#b, 0, "a hand-in with nothing of the family: nothing")
    local two = CS.Pend(CS.Pend(nil, { { id = 1, name = "a" } }, { left = { ["waylaid crate"] = 2 }, title = "A Sealed Crate" }, 91900, 5), { { id = 2, name = "b" } }, {}, 91901, 9)
    t:ok(two.n == 2 and #two.items == 2 and two.left["waylaid crate"] == 2 and two.items[2].q == 91901, "two handed in before the next plan: both wait, each with its own quest")
    t:ok(CS.Counted(two, "Waylaid Crate", 0) and not CS.Counted(two, "Waylaid Crate", 1), "2 -> 0: both counted; 2 -> 1: which one can't be told")
    local pend = { left = { ["waylaid crate"] = 2 } }
    t:ok(CS.Counted(pend, "Waylaid Crate", 1), "2 -> 1 to deliver: the hand-in counted")
    t:ok(not CS.Counted(pend, "Waylaid Crate", 2), "still 2: it didn't")
    t:ok(not CS.Counted(pend, "Other Box", 1), "another family: no")
end)

ns:Register("test", "crates: the plan pass adds the steps and the objective waits for them", function(t)
    local CS, CR = ns.crateSteps, ns.crates
    local savedCrates, savedValue = ns.db.crates, ns.db.crateValue   -- (26.51.10: the plan pass keeps what quests want there)
    local oldWanted, oldLast, oldWatch, oldConfirm = CR.wanted, CS.last, CS.watch, CS.toConfirm
    ns.db.crates = { handIn = {}, families = {} }
    ns.db.crateValue = { need = {} }
    local list = { objective(), { key = "100361:done", text = "Dokimi: turn in \"You're Hired!\"", deps = { "100361:1" } } }
    local ok, err = pcall(function()
        with(CR, "Cached", function() return { herbs(), flower() } end, function()
            with(CS, "Stock", stockOf({}), function()
            with(ns.filledCrates, "InBags", function() return {} end, function()
                CS.Apply(list)
            end)
            end)
        end)
    end)
    local fams = ns.db.crates.families
    local need = ns.db.crateValue.need
    ns.db.crates, ns.db.crateValue = savedCrates, savedValue
    local wanted = CR.wanted
    CR.wanted, CS.last, CS.watch, CS.toConfirm = oldWanted, oldLast, oldWatch, oldConfirm
    t:ok(ok, "the pass runs: " .. tostring(err))
    local q = need["waylaid crate"]
    t:ok(q and q.n == 2 and q.title == "You're Hired!", "the quest's 2 crates still to deliver are kept for it (crate values)")
    local s = byKey(list)
    t:ok(s["crate:mats:" .. HERBS] and s["crate:fill:" .. HERBS] and s["crate:fill:" .. FLOWER], "its steps are added to the route's list")
    t:eq(s["crate:fill:" .. HERBS] and s["crate:fill:" .. HERBS].provider, "crates", "as Flow's crate steps")
    local deps = s["100361:1"].deps or {}
    t:eq(#deps, 2, "the objective waits for the two fill steps")
    t:ok(s["100361:1"].details[1]:find("Fill your Waylaid Crates first", 1, true) ~= nil, "and says why")
    t:ok(wanted and wanted["waylaid crate"] ~= nil, "the Flow key may fill these crates from what you carry (a quest wants them)")
    t:ok(fams and fams["Waylaid Crate"], "the family is remembered for the hand-in")
end)

ns:Register("test", "crates: the Flow key fills a crate a quest wants, with the step's words", function(t)
    local CR = ns.crates
    local def = ns:Get("action", "crate:use")
    local c = herbs()
    c.pick, c.forQuest = c.bundles[1], true
    local ok, a
    local reads, paused, waited, inside, kept = 0, false, nil, nil, nil
    with(CR, "Now", function() reads = reads + 1 return { c } end, function()
    with(ns.api, "Count", function() return 1 end, function()
    with(ns, "InFight", function() return false end, function()
    with(ns, "Paused", function() return paused end, function()
        CR.Forget()
        if CR._Job() then CR._Job().Rush() end   -- (one of your own under way)
        CR.Forget()
        pcall(def.get, {})
        waited = reads
        if CR._Job() then CR._Job().Rush() end
        ok, a = pcall(def.get, {})
        for _ = 1, 20 do pcall(def.get, {}) end
        kept = reads
        CR.Forget()
        paused = true
        inside = select(2, pcall(def.get, {}))
    end) end) end) end)
    CR.Forget()
    t:eq(waited, 0, "asked for: the key doesn't wait while your bags are read")
    t:eq(kept, 1, "read once, however often the key asks, until your bags change")
    t:ok(inside == nil and reads == 1, "in a dungeon: nothing to fill, nothing read")
    t:ok(ok, "the key's action runs: " .. tostring(a))
    if UnitIsDeadOrGhost("player") then return end
    t:eq(a and a.label, "Fill Waylaid Crate: Journeyman Herbs: 10 Kingsblood", "the same words as the route's step")
    t:ok(a and a.questUse == true, "used for a quest of your log")
end)

ns:Register("test", "crates: a re-plan only when the crates or their materials change in your bags", function(t)
    local CS, CR = ns.crateSteps, ns.crates
    local watch = { Kingsblood = true }
    local a = CS.Signature({ { name = "Waylaid Crate: Journeyman Herbs", count = 1 }, { name = "Kingsblood", count = 3 }, { name = "Linen Cloth", count = 5 } }, watch, CR.Kind)
    local b = CS.Signature({ { name = "Waylaid Crate: Journeyman Herbs", count = 1 }, { name = "Kingsblood", count = 3 }, { name = "Linen Cloth", count = 9 } }, watch, CR.Kind)
    t:eq(a, b, "loot that isn't the crate's: no re-plan")
    local c = CS.Signature({ { name = "Waylaid Crate: Journeyman Herbs", count = 1 }, { name = "Kingsblood", count = 4 } }, watch, CR.Kind)
    t:ok(a ~= c, "a Kingsblood more: re-plan")
    local d = CS.Signature({ { name = "Kingsblood", count = 3 } }, watch, CR.Kind)
    t:ok(a ~= d, "the crate filled (gone from your bags): re-plan")
end)
