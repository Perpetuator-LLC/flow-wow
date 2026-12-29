-- Self-tests: an escort starts and the whole group has it (Quests/EscortParty.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); the questions kept are put aside by the testAside "escort in a party".
local _, ns = ...

local with = ns.tests.With

local function stand(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() stand(list, fn, i + 1) end)
end

ns:Register("test", "join: a name in the question is matched however the game writes it", function(t)
    local EP = ns.escortParty
    t:eq(EP.Same("Anna", "Anna", "Tester"), "first", "only the first name in the question")
    t:eq(EP.Same("Anna Tester", "Anna", "Tester"), "whole", "both")
    t:eq(EP.Same("Anna-Tester-Normal-US", "Anna", "Tester"), "whole", "both, with a realm")
    t:eq(EP.Same("anna-otherrealm", "Anna", "OtherRealm"), "whole", "another realm's, where the second is the realm")
    t:eq(EP.Same("Anna-OtherRealm", "Anna", nil), "first", "a realm the member's name doesn't carry")
    t:eq(EP.Same("Anna Else", "Anna", "Tester"), nil, "someone else with that first name")
    t:ok(EP.Same("Bert", "Anna", "Tester") == nil and EP.Same(nil, "Anna") == nil and EP.Same("Anna", nil) == nil, "another name, or one that's hidden")
    local group = { { "party1", "Anna", "Tester" }, { "party2", "Anna", "Else" }, { "party3", "Bert", "Tester" } }
    t:eq(EP.UnitOf("Anna Else", group), "party2", "two with one first name, told apart")
    t:eq(EP.UnitOf("Anna", group), nil, "or not: neither")
    t:eq(EP.UnitOf("Bert", group), "party3", "the only one")
    local lists = { ["Anna Tester"] = { [1] = true }, ["Bert"] = { [2] = true } }
    t:ok(EP.ListOf("Anna", "Tester", lists) == lists["Anna Tester"] and EP.ListOf("Bert", "Tester", lists) == lists.Bert and not EP.ListOf("Carl", nil, lists), "a Flow player's quest list, the same way")
end)

ns:Register("test", "join: the answer is yes at once, by hand or not, whoever's name it gives; a full log waits for room", function(t)
    local EP, V, q = ns.escortParty, ns.visit, ns.db.quests
    local yes, said, full = 0, {}, false
    local share = q.share
    q.share = true
    local ok, err = pcall(stand, {
        { EP, "Yes", function() yes = yes + 1 end },
        { EP, "Full", function() return full end },
        { ns.party, "InGroup", function() return true end },
        { ns.visit, "Key", function() return "Ctrl" end },
        { ns, "Print", function(_, s) said[#said + 1] = tostring(s) end },
        { EP, "Decide", (function(decide) return function(o) o.api = true; return decide(o) end end)(EP.Decide) },
    }, function()
        V.Window(false, GetTime(), { there = true, name = "A" })
        t:ok(V.ByHand(), "in a visit by hand, Ctrl down")
        t:eq(EP.Asked("Anna-Tester-OtherRealm", "Testing the Bridge", 987654121), "join", "a name from another realm")
        t:eq(EP.Asked(nil, "Testing the Bridge"), "join", "a name the game hides")
        t:eq(EP.Asked("Anna", nil), "join", "the quest's name hidden")
        t:ok(yes == 3 and #said == 0, "said yes each time, and nothing in chat")
        t:ok(EP.asks[1].hand and EP.asks[1].did == "said yes", "kept with what was going on")
        -- Did it come?
        t:ok(EP.Came(987654121, "Testing the Bridge") and EP.asks[1].came, "the quest came, by its number")
        t:ok(not EP.Came(987654122, "Another"), "a quest nobody asked you to join")
        EP.Check(EP.asks[1])
        t:eq(#said, 0, "it came: nothing to say")
        local late = EP.asks[3]
        late.game = "You are too low level."
        EP.Check(late)
        t:ok(#said == 1 and said[1]:find("didn't come: You are too low level.", 1, true), "it didn't: one line, with the game's reason: " .. tostring(said[1]))
        -- A full log.
        full, said = true, {}
        t:eq(EP.Asked("Anna", "Testing the Gate", 987654123), "full", "a full log: not answered yet")
        t:ok(yes == 3 and #said == 1 and said[1]:find("log is full", 1, true), "one line says why")
        EP.Room()
        t:eq(yes, 3, "still full: it waits")
        full = false
        EP.Room()
        EP.Room()
        t:eq(yes, 4, "a slot free: yes, once")
        full = true
        EP.Asked("Anna", "Testing the Gate", 987654123)
        full = false
        EP.Room(GetTime() + EP.STAND + 1)
        t:ok(yes == 4 and not EP.waiting, "long after: the question is gone")
        -- Not Flow's to answer.
        q.share = false
        t:eq(EP.Asked("Anna", "Testing the Gate"), "left", "accepting your party's quests is off")
        t:ok(yes == 4 and #EP.asks <= EP.KEEP, "left to you")
        t:ok(table.concat(EP.Lines(), "\n"):find("Join? Testing the Gate", 1, true), "each is in the diagnostics")
        t:ok(not table.concat(EP.Lines(), "\n"):find("Anna", 1, true), "without anyone's name")
    end)
    q.share = share
    if not ok then error(err, 0) end
    t:eq((EP.Decide({ shared = true, grouped = true })), "left", "a client with no way to say yes")
    t:eq((EP.Decide({ shared = true, api = true })), "left", "in no group")
end)

ns:Register("test", "join: who isn't on the quest you started is named, only when the game says so", function(t)
    local EP = ns.escortParty
    local names, unknown = EP.NotOn({ { name = "Anna", on = false }, { name = "Bert", on = true }, { name = "Carl", on = nil }, { name = "Dora", on = false, has = true },
        { name = "Emil", on = false, online = false }, { name = "Fay", on = 1 }, { name = "Gus", on = false } })
    t:eq(table.concat(names, ","), "Anna,Gus", "not on it by the game; a Flow list that has it, or offline, isn't named")
    t:eq(unknown, 1, "one can't be told: not named either")
    t:eq(EP.NotOnWords("Extinguishing the Test", names), "Extinguishing the Test has started. Not on it: Anna, Gus.", "the line")
    t:eq(EP.NotOnWords("Extinguishing the Test", {}), nil, "everyone's on it: nothing")
    -- A way of asking is believed only when it knows you're on it.
    local works = { "b", function(u) return u == "player" end }
    local _, by = EP.Way(1, { { "a", function() return false end }, { "none" }, works })
    t:eq(by, "b", "the way that knows it")
    t:eq(EP.Way(1, { { "a", function() return nil end } }), nil, "none does: nobody is named")
    -- Only for one you started yourself, that starts at once, in a group.
    with(ns.party, "InGroup", function() return true end, function()
        t:ok(EP.Started(987654124, "x", "escort"), "an escort you started")
        t:ok(not EP.Started(987654124, "x", nil), "an ordinary quest")
        ns.visit.Window(false, GetTime(), { there = true, player = true })
        t:ok(not EP.Started(987654124, "x", "escort"), "one shared with you: someone else's to start")
    end)
end)

ns:Register("test", "join: before an escort starts, the line names who is known not to be able to join", function(t)
    local EP, SN = ns.escortParty, ns.startsNow
    local raw = { requiredLevel = 30, preQuestSingle = { 7 } }
    local function nameOf(id) return id == 7 and "Scourge of the Test" or nil end
    t:eq(EP.HoldWords({ { name = "Anna", visible = false, level = 40 }, { name = "Bert", visible = true, level = 40, list = { [7] = {} } }, { name = "Carl", visible = true, level = 28 } }, raw, nameOf),
        "Too far away to join: Anna. Still has Scourge of the Test to hand in: Bert. Below level 30: Carl.", "each, and why")
    t:eq(EP.HoldWords({ { name = "Anna", level = 0 }, { name = "Bert", list = {} } }, raw, nameOf), nil, "nothing known: nothing said")
    t:eq(EP.HoldWords({ { name = "Bert", list = { [7] = {} } } }, { preQuestSingle = { 7, 8 } }, nameOf), nil, "several quests that would each do: which can't be told")
    t:ok(EP.HoldWords({ { name = "Bert", list = { [7] = {} } } }, { preQuestGroup = { 7, 8 } }, nameOf), "several that are all needed: known")
    t:eq(EP.HoldWords({ { name = "Anna", visible = false } }, nil, nameOf), "Too far away to join: Anna.", "a quest the data doesn't have")
    with(EP, "HoldLine", function() return "Too far away to join: Anna." end, function()
        with(ns.party, "InGroup", function() return true end, function()
            SN.Page(987654125, "Extinguishing the Test", "escort")
            t:ok(SN.PageLine():find("Too far away to join: Anna.", 1, true) and SN.PageLine():find("everyone's ready", 1, true), "on the escort's own line")
        end)
        with(ns.party, "InGroup", function() return false end, function()
            t:ok(not SN.PageLine():find("Anna", 1, true), "alone: nobody to name")
        end)
    end)
end)
