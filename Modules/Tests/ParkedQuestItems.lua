-- Self-tests for quest things Flow Banker parks in the bank for a hand-in across the sea (0.35.813):
-- they say why where the player sees it, and come back out over there before the hand-in.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- "Flow Banker told me to put Stormheart's Still-beating Heart in the bank ... Why didn't the Flow
-- Router tell me to do that? And now if I take off, am I going to be guided to turn in the
-- Thundering Hearts quest that needs that item, now that it's in my bank? I'm really confused."

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local QID, IID, NPC = 987654310, 987654311, 987654312   -- (made up: the player's own saved data is never touched)
local NAME, TITLE = "Stormheart's Still-beating Heart", "Thundering Hearts"

ns:Register("test", "bank: why a quest thing waits in the bank, in plain words (where its quest goes on)", function(t)
    local QG = ns.questBags
    local at = QG.AwayStep({ { key = QID .. ":done", conts = { [0] = true }, map = 1458 } }, 1)
    t:ok(at and at.done and at.map == 1458, "the step across the sea is the hand-in, at Undercity's map")
    at = QG.AwayStep({ { key = "5:1", conts = { [0] = true }, map = 1 }, { key = "5:done", deps = { "5:1" }, conts = { [0] = true }, map = 2 } }, 1)
    t:ok(at and not at.done and at.map == 1, "an objective first: the quest goes on there (the hand-in waits for it)")
    t:eq(QG.AwayStep({ { key = "5:done", conts = { [1] = true } } }, 1), nil, "a quest on your continent: nothing across the sea")
    t:eq(QG.WaitWhy(TITLE, "Undercity", true),
        "Thundering Hearts is handed in at Undercity, across the sea. Flow will take you to a bank there first", "the reason, in plain words")
    t:ok(QG.WaitWhy("Q", nil, false):find("^Q goes on, across the sea") ~= nil, "no place known: still says across the sea")
    t:eq(QG.WaitShort(TITLE, "Undercity", true), "Thundering Hearts: handed in at Undercity, across the sea", "and the short form for the list")
    t:eq(QG.MapName(nil), nil, "no map: no name")
    local uc = QG.MapName(1458)
    t:ok(uc == nil or uc:find("Undercity", 1, true) ~= nil, "map 1458 is Undercity (" .. tostring(uc) .. ")")
end)

ns:Register("test", "bank: Flow Banker's line, tooltip and chat say why a quest thing goes in", function(t)
    local QG, B = ns.questBags, ns.banker
    local why = QG.WaitWhy(TITLE, "Undercity", true)
    local row = { id = IID, name = NAME, action = "keep", rule = "unsellable", kind = "Quest", reason = "quest item", count = 1, stacks = 1 }
    local waits, whys, shorts = { [IID] = TITLE }, { [IID] = why }, { [IID] = QG.WaitShort(TITLE, "Undercity", true) }
    local banks, bwhy, forQuest = B.Banks(row, {}, {}, waits, whys)
    t:ok(banks and forQuest and bwhy == why, "it goes to the bank for the quest across the sea, with the reason")
    local list = B.Pick({ row }, {}, {}, waits, whys, shorts)
    t:ok(list[1] and list[1].waitWhy == why and list[1] ~= row, "the list's row carries the reason (a copy: the inventory row is untouched)")
    local lines = B.SumLines(list, {})
    t:ok(lines[2] and lines[2]:find("Thundering Hearts: handed in at Undercity, across the sea", 1, true) ~= nil,
        "its line in Flow Banker says which quest and where: " .. tostring(lines[2]))
    local tip = B.RowTip("sum", { dir = "in", row = list[1] })
    t:ok(tip[2] and tip[2]:find("handed in at Undercity", 1, true) ~= nil, "pointing at it says the whole reason")
    t:eq(B.WaitLines(list)[1], "Flow Banker: Stormheart's Still-beating Heart goes in: " .. why .. ".", "and chat says it as it goes in")
    t:eq(#B.WaitLines({ { name = "Light Leather" } }), 0, "a thing that isn't for a quest: no chat line")
    local cells = B.PutCells({ row }, {}, {}, waits, whys)
    t:ok(cells[1] and cells[1].bank and B.CellTip(cells[1])[1].text:find("handed in at Undercity", 1, true) ~= nil, "the grid's tooltip too")
    t:ok(select(2, B.Banks(row, {}, {}, waits)):find("another continent", 1, true) ~= nil, "without the reasons: the old words, still a reason")
end)

-- The whole case, walked through the route's own step builder: parked in Kalimdor, then landed in
-- the Eastern Kingdoms, where a step takes it out at a bank first and the hand-in waits for it.
ns:Register("test", "route: a quest thing parked for a hand-in across the sea comes out of a bank over there, before the hand-in", function(t)
    local B, Q, QG = ns.banker, ns.quests, ns.questBags
    if not (ns.nav and ns.skillPlan and ns.db and Q and Q.QuestGoals) then t:ok(true, "(no route here)") return end
    local db = {
        GetQuest = function(id)
            if id == QID then return { name = TITLE, level = 33, ObjectiveData = { { Type = "item", Id = IID } }, Finisher = { NPC = { NPC } } } end
        end,
        GetNPC = function(id) if id == NPC then return { name = "Bethor Iceshard", spawns = { [1497] = { { 49.1, 70.1 } } } } end end,
        GetItem = function(id) if id == IID then return { name = NAME } end end,
    }
    local q = { id = QID, title = TITLE, complete = false,
                objectives = { { text = "0/1 " .. NAME, have = 0, need = 1, finished = false } } }
    -- (Saved data changed here is put back below, whatever happens.)
    local hadBank = ns.db.bank ~= nil
    ns.db.bank = ns.db.bank or {}
    local hadItems = ns.db.bank.items ~= nil
    ns.db.bank.items = ns.db.bank.items or {}
    local hadBanker = ns.db.banker ~= nil
    ns.db.banker = ns.db.banker or {}
    local hadParked = ns.db.banker.parked ~= nil
    ns.db.banker.parked = ns.db.banker.parked or {}
    local wasItem, wasParked = ns.db.bank.items[IID], ns.db.banker.parked[IID]
    ns.db.bank.items[IID] = 1
    ns.db.banker.parked[IID] = { quest = QID, title = TITLE, cont = 0, map = 1458, handIn = true }
    local banker = { map = 1458, x = 66.2, y = 44.0, cont = 0 }
    local function build(cont)
        local goals, by = {}, {}
        with(ns.nav, "PlayerPos", function() return { cont = cont } end, function()
            with(ns.skillPlan, "BankerPoints", function() return { banker }, { "Michael Garrett" } end, function()
                Q.QuestGoals(db, q, goals, { level = 32, grouped = false })
            end)
        end)
        for _, g in ipairs(goals) do by[g.key] = g end
        return by, goals
    end
    local ok, err = pcall(function()
        local bankKey, doneKey = QID .. ":bank", QID .. ":done"
        -- In Kalimdor: nothing to take out here, and the hand-in says where its thing is.
        local by, goals = build(1)
        local turnIn = by[doneKey]
        t:eq(by[bankKey], nil, "in Kalimdor: no step takes it out of the bank here")
        t:ok(turnIn ~= nil, "the hand-in is a step")
        if turnIn then
            t:eq(turnIn.parkedFor, 1, "its one objective counts as done: the heart is parked")
            t:ok(turnIn.text:find("(its item is in your bank)", 1, true) ~= nil, "Flow Router's words say its item is in your bank: " .. tostring(turnIn.text))
            local said = false
            for _, d in ipairs(turnIn.details or {}) do said = said or d:find(NAME .. " is in your bank", 1, true) ~= nil end
            t:ok(said, "its details name the thing and say a step takes it out over there")
            t:eq(#turnIn.deps, 0, "and nothing here holds it back: it stays planned, so the crossing comes for it")
        end
        t:eq(#B.Conflicts(goals, ns.db.banker.parked, 1), 0, "no step asks for the parked heart back in Kalimdor")
        -- Landed in the Eastern Kingdoms: a step at a bank first, then the hand-in.
        by, goals = build(0)
        local bank = by[bankKey]
        turnIn = by[doneKey]
        t:ok(bank ~= nil, "in the Eastern Kingdoms: a step takes it out of the bank")
        if bank then
            t:eq(bank.fetch and bank.fetch[IID], 1, "one heart, as the objective needs")
            t:ok(bank.text:find("take 1 " .. NAME .. " out of your bank", 1, true) ~= nil, "its words: " .. tostring(bank.text))
            t:ok(bank.points[1] == banker and bank.npcs and bank.npcs[1] == "Michael Garrett", "at a banker Flow knows")
        end
        if turnIn then
            local waitsForBank = false
            for _, d in ipairs(turnIn.deps or {}) do waitsForBank = waitsForBank or d == bankKey end
            t:ok(waitsForBank, "the hand-in waits for the bank step")
            t:eq(turnIn.parkedFor, nil, "and isn't marked as parked any more")
            t:ok(not turnIn.text:find("in your bank", 1, true), "its words are the plain hand-in again")
        end
        t:eq(#B.Conflicts(goals, ns.db.banker.parked, 0), 0, "taking it out over there isn't a conflict")
        -- Over there it's unparked, and Flow Banker doesn't put it straight back.
        local parked = { [IID] = { quest = QID, title = TITLE, cont = 0 } }
        QG.Park(parked, { { id = QID, title = TITLE, items = { [IID] = true } } }, { [QID] = "here" }, {}, 0)
        t:eq(parked[IID], nil, "on the hand-in's continent it isn't parked any more")
        local row = { id = IID, name = NAME, action = "keep", rule = "unsellable", kind = "Quest", reason = "quest item" }
        t:ok(not B.Banks(row, {}, {}, {}), "a quest thing nothing waits for: it stays with you")
    end)
    ns.db.bank.items[IID], ns.db.banker.parked[IID] = wasItem, wasParked
    if not hadParked then ns.db.banker.parked = nil end
    if not hadBanker then ns.db.banker = nil end
    if not hadItems then ns.db.bank.items = nil end
    if not hadBank then ns.db.bank = nil end
    t:ok(ok, "the walk ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "quest log: a quest whose thing is parked reads ready to hand in, its item in your bank; the objective line counts the bank", function(t)
    local QR = ns.questReview
    local word, because = QR.Verdict({ parked = true, cont = 0, myCont = 1, level = 33, myLevel = 32 })
    t:eq(word, "later", "in Kalimdor: later")
    t:ok(because:find("ready to hand in", 1, true) and because:find("its item is in your bank", 1, true),
        "Flow Quest Log: ready to hand in, its item in your bank: " .. tostring(because))
    word, because = QR.Verdict({ parked = true, onRoute = true })
    t:ok(word == "now" and because:find("its item is in your bank", 1, true) ~= nil, "on your route: says so too")
    t:eq(select(2, QR.Verdict({ onRoute = true })), "on your route", "a quest without parked things reads as before")
    t:eq(ns.quests.ParkedSuffix(0), "", "nothing parked: the hand-in's words as before")
    t:eq(ns.quests.ParkedSuffix(2), " (its items are in your bank)", "two things: items")
    t:eq(ns.quests.ParkedLine({}), ns.quests.PARKED_LINE, "no names: the general line")
    t:ok(ns.quests.ParkedLine({ "A", "B" }):find("^A and B are in your bank") ~= nil, "two names: both, and are")
    local line = ns.questMarks.BankLine("stormheart's still-beating heart", "0/1", 1)
    t:ok(line:find("1 in the bank, 0 in your bags, 1 needed", 1, true) ~= nil and not line:find("enough", 1, true),
        "the objective line counts the bank and doesn't contradict itself: " .. line)
    t:ok(ns.questMarks.BankLine("x", nil, nil):find("some in the bank", 1, true) ~= nil, "no counts known: still a line")
end)
