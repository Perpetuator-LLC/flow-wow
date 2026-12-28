-- Self-tests for a quest's things in your bank or mail (Quests/QuestHeld.lua, 26.52.122): you have them, in every list.

local _, ns = ...
local with = ns.tests.With
local ID, ITEM, OTHER = 990121, 990122, 990123

local function quest(a, b)
    return { id = ID, title = "Test Compendium", level = 38, objectives = { { text = "Old Book: " .. (a or "0/1"), type = "item" }, b and { text = "Rat slain: " .. b, type = "monster", finished = b == "3/3" } or nil } }
end
local function read(q, bank, mail)
    return ns.questHeld.Read(q, function(i) return i == 1 and ITEM or nil end, function() return bank or 0 end, function() return mail or 0 end)
end

ns:Register("test", "quest held: a thing in your bank or mail is one you have, objective by objective", function(t)
    local QH = ns.questHeld
    local by, at = read(quest(), 1)
    t:ok(by[1] == "bank" and at == "bank", "the book in the bank: all that's left is there")
    t:eq(select(2, read(quest(), 0, 1)), "mail", "or in your mail")
    t:eq(select(2, read(quest(), 0, 0)), nil, "nowhere: still to do")
    t:eq(select(2, read(quest("1/5"), 2)), nil, "one carried, two banked, five asked for: not enough")
    t:eq(select(2, read(quest("1/5"), 4)), "bank", "with four it is")
    t:eq(select(2, read(quest("1/5"), 2, 2)), "both", "two in each")
    by, at = read(quest("0/1", "0/3"), 1)
    t:ok(by[1] == "bank" and at == nil, "the rats still to kill: the book is had, the quest isn't finished")
    t:eq(select(2, read(quest("0/1", "3/3"), 1)), "bank", "the rats dead: it is")
    local q = quest() q.failed = true
    t:eq(select(2, read(q, 1)), nil, "a failed quest isn't finished by it")
    q = quest() q.complete = true
    t:eq(select(2, read(q, 1)), nil, "one the game calls finished needs no word")
    t:eq(select(2, read({ id = ID, objectives = {} }, 1)), nil, "nothing asked for: nothing had")
    t:ok(QH.Line("bank"):find("in your bank: take it out before you hand it in", 1, true), "the words")
end)

ns:Register("test", "quest held: Flow Quest Log, its text, Flow Dungeon Quests, the quest line and your group all go by it", function(t)
    local QH, QR, GR, T, DQ = ns.questHeld, ns.questReview, ns.questGroups, ns.tidy, ns.dungeonQuests
    -- The log, the bank and the mail stood in for by Flow's own readers.
    with(ns.quests, "Log", function() return { quest() } end, function()
        with(QH, "Items", function(id) return id == ID and { ITEM } or {} end, function()
            with(QH, "InMail", function() return 0 end, function()
                with(QH, "InBank", function(id) return id == ITEM and 1 or 0 end, function()
                    local fin, had = QH.Finished()
                    t:ok(fin[ID] and had[ID] == "bank", "finished, and where it is")
                    t:eq(QH.At(ID), "bank", "asked for one quest")
                    local v = ns.questText.View(ID, setmetatable({ entry = function() return quest() end, index = function() end, text = function() end, canSelect = function() return false end,
                        fetch = function() end, rewards = function() end, why = function() end }, { __index = ns.questText.env }))
                    local text = {}
                    for _, b in ipairs(ns.questText.Blocks(v)) do text[#text + 1] = b.text end
                    text = table.concat(text, "\n")
                    t:ok(text:find("take it out before you hand it in", 1, true) and text:find("(in your bank)", 1, true), "Flow Quest Text says so: " .. text)
                end)
                with(QH, "InBank", function() return 0 end, function() t:eq(next((QH.Finished())), nil, "not in the bank: not finished") end)
            end)
        end)
    end)
    local word, why = QR.Verdict({ id = ID, had = "mail", onRoute = false, level = 38, myLevel = 38, dungeon = "Scarlet Monastery" })
    t:ok(word == "later" and why:find("ready to hand in", 1, true) and why:find("its item is in your mail", 1, true), "Flow Quest Log: ready to hand in, not a dungeon run: " .. tostring(why))
    t:eq(GR.KindOf({ had = "bank", word = "run" }), "hand", "under those to hand in")
    t:ok(GR.Reason({ had = "bank", word = "later", place = {} }):find("its item is in your bank", 1, true), "with where it is")
    t:eq(T.Kind({ had = "bank" }), "handin", "the tidy list too")
    t:ok(DQ.Next({ had = "bank" }, "complete")[1]:find("in your bank", 1, true), "Flow Dungeon Quests: not \"Finished: hand it in.\" alone")
    t:eq(DQ.Next({}, "complete")[1], "Finished: hand it in.", "as before for one in your bags")
end)

ns:Register("test", "quest held: what Flow Banker means to keep doesn't finish a quest whose thing you haven't got", function(t)
    local QH = ns.questHeld
    local parked, had = ns.db.banker.parked, QH.InBank
    ns.db.banker.parked = { [ITEM] = { quest = ID, title = "Test Compendium", cont = 1 }, [OTHER] = { quest = ID } }
    local ok, err = pcall(with, ns.quests, "Log", function() return { quest() } end, function()
        with(QH, "Items", function() return { ITEM } end, function()
            t:eq(next((QH.Finished())), nil, "marked for the hand-in, but neither in the bank nor in the mail: still to do")
        end)
    end)
    ns.db.banker.parked = parked
    t:ok(ok, tostring(err))
    t:eq(QH.InBank, had, "nothing left stood in for")
end)

ns:Register("test", "quest held: a thing in your mail isn't collected again: its step is locked and says why", function(t)
    local QH, Q = ns.questHeld, ns.quests
    local db = {
        GetQuest = function() return { name = "Test Hides", level = 33, ObjectiveData = { { Type = "item", Id = ITEM } }, Finisher = {} } end,
        GetNPC = function(id) if id == OTHER then return { name = "Test Wolf", minLevel = 30, maxLevel = 31, rank = 0, spawns = { [1497] = { { 49.1, 70.1 } } } } end end,
        GetItem = function() return { name = "Test Hide", npcDrops = { OTHER } } end,
    }
    local function step(mail)
        local goals = {}
        with(QH, "InMail", function() return mail end, function()
            with(QH, "InBank", function() return 0 end, function()
                Q.QuestGoals(db, { id = ID, title = "Test Hides", complete = false, objectives = { { text = "0/2 Test Hide", have = 0, need = 2, finished = false } } }, goals, { level = 32, grouped = false })
            end)
        end)
        for _, g in ipairs(goals) do if g.key == ID .. ":1" then return g end end
    end
    local open, one, locked = step(0), step(1), step(2)
    -- (Whether the wolf's spot is placed depends on the map data; the words must be about the wolf, not the mail.)
    t:ok(open and open.blockedShort ~= "in your mail", "none in the mail: collect them")
    t:ok(one and one.blockedShort ~= "in your mail", "one of two: still one to get")
    t:ok(locked and locked.blockedBy and locked.blockedBy:find("in your mail", 1, true) and locked.blockedShort == "in your mail", "both there: locked, and it says why")
end)
