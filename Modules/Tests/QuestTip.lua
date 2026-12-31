-- Self-tests for a quest's steps wherever a quest is pointed at (Quests/QuestTip.lua, 26.53.140).
-- Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local T = ns.questTip
local plain = function(s) return ns.stepTip.Plain(s) end
local none = function() end

-- A world of our own: a writ's quest (91001: an item begins it, a made thing is asked for, handed in across the sea), one with
-- mobs (91002), and one nobody knows (91003). You stand at 0, 0 on Kalimdor; a map is a zone, and a spot's x is its yards.
local ZONES = { [1] = "The Barrens", [2] = "Ashenvale", [3] = "Westfall" }
local function world(o)
    o = o or {}
    local data = {
        GetQuest = {
            [91001] = { name = "Lesser Mana Potion", level = 60, Starts = { Item = { 501 } }, ObjectiveData = { { Type = "item", Id = 502 } }, Finisher = { NPC = { 11 } } },
            [91002] = { name = "Raptors", level = 14, Starts = { NPC = { 12 } }, Finisher = { NPC = { 12 } },
                ObjectiveData = { { Type = "monster", Id = 13 }, { Type = "item", Id = 503 }, { Type = "item", Id = 504 } } },
        },
        GetItem = { [501] = { name = "Craftsman's Writ" }, [502] = { name = "Lesser Mana Potion" }, [503] = { name = "Raptor Eye", npcDrops = { 13, 14, 15 } }, [504] = { name = "Odd Gem" } },
        GetNPC = { [11] = { name = "Ash'alari", spawns = { [o.over and 3 or 2] = { { 21, 0 } } } }, [12] = { name = "Gazlowe", spawns = { [1] = { { 3, 0 } } } },
            [13] = { name = "Sunscale Raptor", spawns = { [1] = { { 9, 0 }, { 5, 0 } }, [2] = { { 90, 0 } } } }, [14] = { name = "Bloodtalon", spawns = {} }, [15] = { name = "Third" } },
    }
    return { entry = function(id) return (o.log or {})[id] end, done = function(id) return id == o.done end, held = function() return o.held or {} end,
        objectives = function(id) return id == 91001 and { { text = "0/5 Lesser Mana Potion", numRequired = 5, numFulfilled = 0 } } or {} end,
        data = function(what, id) return data[what] and data[what][id] end, reading = function() return o.reading end, learned = none,
        step = function(id, which) return (o.steps or {})[id .. ":" .. which] or { words = "not on your route", tip = {} } end,
        price = function(id) return id == 502 and 200 or nil end, maker = function() return o.maker end,
        pos = function() return { map = 1, x = 0, y = 0, cont = 1, wx = 0, wy = 0 } end,
        world = function(map, x, y) return map == 3 and 0 or 1, x * 10000, y * 10000 end,
        zone = function(map) return ZONES[map] end, area = function(a) return "area " .. a end,
        points = function(tables)
            local out = {}
            for _, s in ipairs(tables) do for area, l in pairs(s) do for _, c in ipairs(l) do out[#out + 1] = { map = area, x = c[1] / 100, y = c[2] / 100 } end end end
            return out
        end,
        walk = function() return " ~5m 00s" end,
        why = function() return "46 levels above yours", "46 levels above yours (Flow menu, Quest levels)" end,
        pays = function() return 675, true, 1200 end, offered = function() return o.offered, o.offered and "Writ Master" or nil end }
end
local function say(id, o, env)
    local out = {}
    for i, l in ipairs(T.Say(T.Of(id, o, env), o, env)) do out[i] = plain(l) end
    return out
end
local function has(lines, s) for _, l in ipairs(lines) do if l:find(s, 1, true) then return l end end end

ns:Register("test", "quest tip: a writ before it's taken: who takes it and how far, what to buy, whatever its level", function(t)
    local l = say(91001, {}, world())
    t:eq(l[1], "Start: from Craftsman's Writ  next", "how it starts")
    t:eq(l[2], "0/5 Lesser Mana Potion: to buy, about " .. plain(ns.Money(1000)) .. " for 5", "what it asks, with the price Flow last saw")
    t:eq(l[3], "Hand in: Ash'alari, Ashenvale, 2100 yd", "who takes it, where and how far")
    t:eq(l[4], "Not on your route: 46 levels above yours.", "far above you: all of it shows, and why it's no step")
    t:eq(l[5], ns.tipRows.HINT, "the rest with Ctrl")
    t:eq(#l, 5, "a line a step")
    local more = say(91001, { more = true }, world())
    t:ok(has(more, "at 21.0, 0.0 in Ashenvale, 2100 yd ~5m 00s") and has(more, "675 XP") and has(more, "Flow menu, Quest levels") and not has(more, ns.tipRows.HINT),
        "with Ctrl: the spot, what it gives, the whole reason")
    t:ok(has(say(91001, {}, world({ over = true })), "Hand in: Ash'alari, Westfall, on Eastern Kingdoms"), "across the sea: which continent, no yards")
    t:ok(has(say(91001, {}, world({ maker = "Alchemy" })), "make it with Alchemy, or buy, about"), "yours to make: said first")
end)

ns:Register("test", "quest tip: a quest in your log: what's done, what's next, the route's numbers, and why not", function(t)
    local log = { [91002] = { id = 91002, title = "Raptors", level = 14, objectives = { { text = "3/8 Sunscale Raptor slain" }, { text = "1/1 Raptor Eye", finished = true }, { text = "0/2 Odd Gem" } } } }
    local steps = { ["91002:1"] = { words = "step 4", on = true, key = "a", tip = { "Kill" } }, ["91002:3"] = { words = "waits: no known spot", key = "b", tip = { "Gem", "Nobody knows where it is." } },
        ["91002:done"] = { words = "step 6", on = true, key = "c", tip = {} } }
    local env = world({ log = log, steps = steps })
    local l = say(91002, {}, env)
    t:eq(l[1], "Start: Gazlowe, The Barrens  done", "taken: done")
    t:eq(l[2], "3/8 Sunscale Raptor slain: Sunscale Raptor, The Barrens, 500 yd  next, step 4", "next: the nearest spot, and its number")
    t:eq(l[3], "1/1 Raptor Eye  done", "a finished one, short")
    t:eq(l[4], "0/2 Odd Gem: " .. T.UNKNOWN .. " to get it, and has seen none for sale  waits: no known spot", "one Flow can't place says so")
    t:eq(l[5], "Hand in: back to Gazlowe, The Barrens, 300 yd  step 6", "back to who gave it")
    t:ok(not has(l, "Not on your route"), "nothing more about the route")
    local more = say(91002, { more = true }, env)
    t:ok(has(more, "also in Ashenvale") and has(more, "Nobody knows where it is."), "with Ctrl: other zones, and the whole reason")
    t:eq(say(91002, { bare = true }, env)[2], "Sunscale Raptor slain: Sunscale Raptor, The Barrens, 500 yd  next, step 4", "under the game's own tooltip: no count twice")
    -- (What's in your bank is had: the next is what's left, then the hand-in.)
    l = say(91002, {}, world({ log = log, steps = steps, held = { [1] = "bank", [3] = "bank" } }))
    t:ok(l[2]:find("you have it, in your bank", 1, true) and l[5]:find("next, step 6", 1, true), "the rest in your bank: hand it in next")
    log[91002].complete = true
    l = say(91002, {}, env)
    t:ok(l[2]:find("done", 1, true) and l[5]:find("next", 1, true), "finished: the hand-in is next")
end)

ns:Register("test", "quest tip: one nobody knows, one done, and too many objectives", function(t)
    local l = say(91003, {}, world())
    t:ok(l[1] == "Start: " .. T.UNKNOWN .. "  next" and l[2] == "Hand in: " .. T.UNKNOWN, "no place known: it says so, and guesses none")
    t:eq(say(91003, {}, world({ reading = true }))[1], T.READING, "the quest data still being read: that, not \"doesn't know\"")
    t:eq(say(91002, {}, world({ done = 91002 }))[1], "You've done this quest.", "done: one line")
    local objs = {}
    for i = 1, 9 do objs[i] = { text = "0/1 Thing " .. i, finished = i < 3 } end
    l = say(91003, {}, world({ log = { [91003] = { id = 91003, title = "Many", objectives = objs } } }))
    t:ok(not has(l, "Thing 1") and has(l, "Thing 8") and not has(l, "Thing 9") and has(l, "3 more objectives"), "nine: those left first, and how many aren't named")
end)

-- Pointing at one of the game's lists. frame: stands in for its row; theirs: with a tooltip of the game's.
local function pointed(t, fn)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(100, 20)
    f:SetPoint("CENTER")
    f:Show()
    t:runs("ran", fn, f)
    T.Hide()
    GameTooltip:Hide()
    f:Hide()
end
local function tipLines()
    local _, on = T._Tip()
    local out = {}
    for i, l in ipairs(on and on.lines or {}) do out[i] = plain(l) end
    return out
end

ns:Register("test", "hover: a quest in the game's quest list: Flow's steps beside its tooltip, which is left as it is", function(t)
    with(T, "env", world(), function() pointed(t, function(row)
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText("Lesser Mana Potion")
        GameTooltip:Show()
        local was = GameTooltip:NumLines()
        T.OnList(row, 91001)
        local tip, on = T._Tip()
        t:ok(tip and tip:IsShown() and on and on.id == 91001 and on.theirs, "Flow's own tooltip comes up")
        t:eq(GameTooltip:NumLines(), was, "and writes nothing into the game's")
        local l = tipLines()
        t:ok(has(l, "Hand in: Ash'alari, Ashenvale") ~= nil, "who takes it and where")
        t:ok(l[2]:find("^Lesser Mana Potion: to buy") ~= nil, "no count: the game's says it")
        with(ns.hands, "stand", { ctrl = true }, function()
            ns.nav.CtrlChanged(true)
            t:ok(has(tipLines(), "at 21.0, 0.0 in Ashenvale") ~= nil, "Ctrl goes down while you point: the rest is there")
        end)
        T.Hide()
        t:ok(not tip:IsShown(), "and goes")
        t:eq(T.OnList(row, nil), false, "a row with no quest: nothing")
    end) end)
end)

ns:Register("test", "hover: a quest on the game's objective tracker, alone and in a group", function(t)
    local log = { [91002] = { id = 91002, title = "Raptors", level = 14, objectives = { { text = "3/8 Sunscale Raptor slain" } } } }
    with(T, "env", world({ log = log }), function() pointed(t, function(block)
        T.OnTracker(block, 91002, false)
        local tip, on = T._Tip()
        t:ok(tip:IsShown() and on.title == "Raptors" and not on.theirs, "alone: the game shows none, so Flow's has the quest's name")
        local l = tipLines()
        t:ok(has(l, "3/8 Sunscale Raptor slain") ~= nil, "with its counts")
        T.OnTracker(block, 91002, true)
        tip, on = T._Tip()
        t:ok(tip:IsShown() and on.theirs, "in a group: beside the game's")
    end) end)
end)

ns:Register("test", "hover: the line over a quest that's offered says who takes it, before you do", function(t)
    local B = ns.acceptBar
    t:eq(T.OfferLine(), nil, "no quest offered: no line")
    with(T, "env", world({ offered = 91001 }), function() with(ns.autoTurnIn, "left", nil, function()
        t:eq(T.OfferLine(), "Hand in: Ash'alari, Ashenvale, 2100 yd. " .. T.POINT, "who, where and how far")
        t:ok((B.Line() or ""):find("Hand in: Ash'alari", 1, true) ~= nil, "it's over the quest window")
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(300, 300)
        local bar = B.Build(host)
        t:ok(bar.line:IsShown() and bar.line:IsMouseEnabled() ~= false, "shown, and can be pointed at")
        t:runs("its tooltip", bar.line:GetScript("OnEnter"), bar.line)
        local tip = T.OfferTip()
        t:ok(plain(tip[1]) == T.HEAD and plain(tip[2]):find("Start: here, from Writ Master", 1, true) and has({ plain(tip[4]) }, "Hand in") ~= nil, "every step of it")
        GameTooltip:Hide()
        bar:Hide()
        host:Hide()
    end) end)
end)

ns:Register("test", "hover: the same steps in Flow Quest Log, Flow Quest Line and a step's own tooltip", function(t)
    local env = world()
    with(T, "env", env, function()
        local d = table.concat(ns.questReview.DetailLines({ id = 91001, title = "Lesser Mana Potion", word = "later", why = "far above you", level = 60 }), "\n")
        t:ok(plain(d):find("Hand in: Ash'alari, Ashenvale, 2100 yd", 1, true) ~= nil, "Flow Quest Log's panel")
        local tt = ns.nav._textTooltip()
        ns.nav:FillDetails(tt, { key = "pickup:91001", title = "Lesser Mana Potion", text = "Accept it", points = {} })
        t:ok(plain(table.concat(tt.lines, "\n")):find("Hand in: Ash'alari, Ashenvale, 2100 yd", 1, true) ~= nil, "a step's tooltip with Ctrl, and its card")
    end)
end)

ns:Register("test", "taint: Flow only listens to the game's quest lists", function(t)
    if not (EventRegistry and issecurevariable) then return end
    t:ok(T.listening, "it's told when one is pointed at")
    for _, name in ipairs({ "QuestMapLogTitleButton_OnEnter", "QuestMapLogTitleButton_OnLeave" }) do
        if _G[name] then t:ok(issecurevariable(name), name .. " is the game's own") end
    end
    t:ok(issecurevariable(EventRegistry, "TriggerEvent"), "and so is what tells Flow")
end)
