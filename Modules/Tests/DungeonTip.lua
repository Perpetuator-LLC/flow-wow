-- Self-tests for a dungeon run's tooltip and its clicks, on the gold key and on the minimap's Dungeons button
-- (Nav/DungeonTip.lua, 26.53.308). A made-up dungeon with made-up quests and people; what a click does is stood in for.

local _, ns = ...
local with = ns.tests.With

local function withAll(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    return with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local function texts(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.rule and "--" or ns.stepTip.Plain(r[1]) end
    return out
end
local function joined(rows) return table.concat(texts(rows), "\n") end
local function at(list, text)
    for i, l in ipairs(list) do if l:find(text, 1, true) then return i end end
end

-- Four to get first, seven to pick up (three in one place), two that open after, one on the way; one done, three not for you.
local Q = {
    [900201] = { name = "Spirits", level = 44, giver = "Yeha", zone = "Sands" }, [900202] = { name = "Bottles", level = 43, giver = "A Bottle", zone = "Highlands" },
    [900203] = { name = "Venom", level = 45, giver = "Lyd", zone = "Foothills" }, [900204] = { name = "Consult", level = 45, giver = "Lyd", zone = "Foothills" },
    [900211] = { name = "Tiara", level = 46, giver = "Tab", zone = "Marsh" }, [900212] = { name = "Rod", level = 47, giver = "Bil", zone = "Sands" },
    [900213] = { name = "Shells", level = 45, giver = "Tran", zone = "Sands" }, [900214] = { name = "Head", level = 46, giver = "Maz", zone = "Plains" },
    [900215] = { name = "Hydra", level = 50, giver = "Wiz", zone = "Needles" }, [900216] = { name = "Temper", level = 45, giver = "Tren", zone = "Sands" },
    [900217] = { name = "Task", level = 46, giver = "Ana", zone = "Crypts" }, [900221] = { name = "Prophecy", level = 47, giver = "Yeha", zone = "Sands" },
    [900222] = { name = "Second Prophecy", level = 47, giver = "Gad", zone = "Village" }, [900231] = { name = "Errand", level = 44, giver = "Kay", zone = "Sands" },
    [900241] = { name = "Discs", level = 47, item = true },
}
local function info(id) return Q[id] or { name = "quest " .. id } end
local function tag(level) return "[" .. level .. "]" end
local function newRun(o)
    local r = ns.dungeons.NewRun("flowtip", "Test Ruin")
    r.leadIns = { { id = 900201 }, { id = 900202 }, { id = 900203 }, { id = 900204 } }
    r.pickups = { 900211, 900212, 900213, 900214, 900215, 900216, 900217 }
    r.unlocks = { { id = 900221, name = "Prophecy", steps = {} }, { id = 900222, name = "Second Prophecy", steps = {} } }
    r.breadcrumbs = { { id = 900231, leadsTo = "Shells" } }
    r.skipped = { ["for another class"] = 1, ["for another race or faction"] = 2 }
    r.done, r.count, r.lo, r.hi, r.where = 1, 9, 44, 54, "Sands, west of the town"
    r.worth, r.gatherMinutes, r.estimatedRate = { ratio = 1.72, minutes = 104 }, 59, true
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end

ns:Register("test", "dungeon key: its tooltip has a title, what the clicks do, and its quests by what you do and where", function(t)
    local DT = ns.dungeonTip
    local rows = DT.Rows({ run = newRun() }, { info = info, tag = tag, alone = true, foot = "To take it away" })
    local l = texts(rows)
    t:eq(table.concat(l, "\n"), table.concat({
        "Test Ruin 44-54", "Worth doing now: about 1.7x your questing XP", "--",
        "Click: put this run on my route", "Ctrl + click: its map (Flow Dungeon Map)", "Right-click: the map of another dungeon", "--",
        "About 1 h 45 min: 1 h for its quests and the way there, 45 min inside.", "It takes a group, and you're alone now.", "--",
        "Its quests: 1 of 10 done", "Get these first (4): Foothills (2), Highlands, Sands; they open 2 more",
        "Pick up (7): Sands (3), Crypts, Marsh, Needles, Plains", "Hold Ctrl for details" }, "\n"), "the whole of it, short")
    t:ok(rows[1][1] == "Test Ruin 44-54" and rows[1][3] == 0.82, "the title in gold, on the line the game writes big")
    for _, word in ipairs({ "lead-in", "readcrumb", "nlock", "Not for you" }) do t:ok(not joined(rows):find(word, 1, true), "no \"" .. word .. "\"") end
end)

ns:Register("test", "dungeon key: Ctrl shows every quest with its level and who gives it, and what isn't for you", function(t)
    local DT = ns.dungeonTip
    local o = { info = info, tag = tag, ctrl = true, foot = "To take it away" }
    local l = texts(DT.Rows({ run = newRun() }, o))
    for _, want in ipairs({ "  [44] Spirits - Yeha, Sands", "  [50] Hydra - Wiz, Needles", "  [47] Second Prophecy - Gad, Village",
        "  [44] Errand - Kay, Sands; leads to Shells", "Not for you: 1 for another class, 2 for another race or faction", "Its entrance: Sands, west of the town.", "To take it away" }) do
        local found
        for _, line in ipairs(l) do found = found or line == want end
        t:ok(found, want)
    end
    t:ok(at(l, "Get these first (4):") < at(l, "Pick up (7):") and at(l, "Pick up (7):") < at(l, "Then pick up (2):"), "in the order you do them")
    t:ok(not at(l, "Hold Ctrl"), "nothing more to hold Ctrl for")
    t:eq(DT.Quest({ name = "Plain" }, tag), "  Plain", "no level and nobody known: its name")
    t:eq(ns.stepTip.Plain(DT.Quest({ name = "Discs", level = 47, item = true, inside = true, note = "from The Discs, inside" }, tag)), "  [47] Discs - from The Discs, inside", "one that starts inside")
    local many = {}
    for i = 1, DT.MOST + 5 do many[i] = 900211 end
    l = texts(DT.Rows({ run = newRun({ pickups = many, leadIns = {}, unlocks = {}, breadcrumbs = {} }) }, o))
    t:ok(at(l, "and 5 more in Flow Dungeon Map"), "a very long list is cut, and says so")
end)

ns:Register("test", "dungeon key: few quests are named; in your log, inside and unknown ones have a line each", function(t)
    local DT = ns.dungeonTip
    local run = newRun({ leadIns = { { id = 900201 } }, pickups = { 900211, 900241 }, ready = { 900212 }, inside = { 900241 }, unknown = { 900217 }, breadcrumbs = {},
        unlocks = { { id = 900221 }, { id = 900222 } }, opens = { { id = 900222 } } })
    local l = texts(DT.Rows({ run = run }, { info = info, tag = tag, clicks = false }))
    local from = at(l, "Its quests:")
    local got = {}
    for i = from + 1, #l - 1 do got[#got + 1] = l[i] end
    t:eq(table.concat(got, "\n"), table.concat({ "Get this first: Spirits (Sands); it opens 1 more", "Pick up (2): Tiara (Marsh), Discs (from an item)",
        "Opens after one you're on: Second Prophecy", "In your log: Rod", "Starts inside: Discs", "Flow doesn't know who gives it: Task" }, "\n"), "six lines at most")
    t:ok(not at(l, "Click"), "a menu's has no clicks")
    t:eq(DT.Places({ { zone = "B" }, { zone = "A" }, { item = true }, { zone = "C" }, {}, { zone = "C" } }, 3), "C (2), A, B and 2 more places", "the places with most first, the rest counted")
end)

ns:Register("test", "dungeon key: why it's shown: worth it, on the route, waiting, or not now; and the time it takes", function(t)
    local DT = ns.dungeonTip
    local function why(o, r) return (DT.Why(newRun(r), o or {})) end
    t:eq(why(), "Worth doing now: about 1.7x your questing XP", "worth it")
    t:eq(why({ onRoute = true }), "On the route: about 1.7x your questing XP", "on your route")
    t:eq(why({ onRoute = true, waits = true }), "Ticked, but it waits: your custom route is on", "a custom route without it")
    t:eq(why(nil, { worth = { ratio = 0.8 } }), "About 0.8x your questing XP", "not better than questing: no \"worth\"")
    t:eq(why(nil, { grey = 8 }), "About 1.7x your questing XP", "nearly all far below you: neither")
    t:eq(why(nil, { finished = true }), "Your quests there are all done", "done")
    t:eq(why(nil, { empty = true }), "No quests for you there", "none")
    t:eq(DT.Rows({ run = newRun() }, { info = info, tag = tag, onRoute = true })[4][1], DT.TAKE, "on your route: a click takes it off, and it says so")
    t:eq(DT.Time(45), "45 min", "minutes")
    t:eq(DT.Time(59), "1 h", "an hour")
    t:eq(DT.TimeLine(newRun({ pickups = {}, leadIns = {}, gatherMinutes = 12, worth = { minutes = 57 } })), "About 55 min: 10 min for the way there, 45 min inside.", "nothing to get: the way")
    t:eq(DT.TimeLine(newRun({ gatherMinutes = 1, worth = { minutes = 46 } })), "About 45 min inside.", "at its door")
end)

ns:Register("test", "dungeon key: with no run worth doing the minimap's button says why", function(t)
    local D, DT = ns.dungeons, ns.dungeonTip
    local function why(o) return table.concat(DT.WhyNone(o), " ") end
    t:ok(why({}):find("Questie isn't loaded", 1, true), "no Questie")
    t:ok(why({ questie = true, reading = true }):find("still reading", 1, true), "still reading")
    t:ok(why({ questie = true, runs = {} }):find("No dungeon at your level", 1, true), "none at your level")
    t:ok(why({ questie = true, runs = { newRun({ count = 2 }) } }):find("Too few quests: Test Ruin has the most for you, 2", 1, true), "too few quests")
    t:ok(why({ questie = true, runs = { newRun({ count = 9, grey = 9 }) } }):find("far below your level", 1, true), "only gray ones")
    t:ok(why({ questie = true, runs = { newRun({ worth = { ratio = 1.1 } }) } }):find("The best is Test Ruin: about 1.1x", 1, true), "not better than questing")
    local l = texts(DT.Rows({ why = { "Because." } }, { foot = "x" }))
    t:eq(table.concat(l, "|"), "Dungeons|No run worth doing now|--|Click: open Flow Dungeon Map|Right-click: pick a dungeon, for its map|--|Because.|Hold Ctrl for details", "its tooltip")
    l = texts(DT.Rows({ inside = "Test Ruin" }, { }))
    t:eq(table.concat(l, "|"), "Test Ruin|You're in it now|--|Click: its map (Flow Dungeon Map)|" .. DT.OTHER, "in a dungeon: that one")
    -- Which of them it is.
    local run, mine = newRun(), newRun({ name = "Ticked Ruin", key = "flowmine:" })
    local key, best = nil, run
    withAll({ { D, "Available", function() return true end }, { D, "Runs", function() return { run, mine } end }, { D, "Best", function() return best end },
        { D, "Prepared", function() return key end }, { D, "Run", function(_, k) return k == mine.key and mine or nil end } }, function()
        t:eq(DT.State().run, run, "the one worth doing")
        key = mine.key
        t:eq(DT.State().run, mine, "the one on your route before it")
        key, best = nil, nil
        t:ok(DT.State().run == nil and #DT.State().why == 1, "none: why")
        with(ns.inside, "stand", { inside = true, kind = "party", name = "Test Ruin" }, function()
            t:ok(DT.State().run == nil and DT.State().inside ~= nil, "in a dungeon: that one, whatever is on your route")
        end)
    end)
end)

-- What the game's tooltip says now.
local function onScreen()
    local out = {}
    for i = 1, ns.api.Safe(GameTooltip:NumLines()) or 0 do
        local fs = _G["GameTooltipTextLeft" .. i]
        out[i] = fs and ns.stepTip.Plain(ns.api.Safe(fs:GetText()) or "") or ""
    end
    return out
end

ns:Register("test", "click: the dungeon key and the minimap's Dungeons button say the same and do the same", function(t)
    local D, DT, DM = ns.dungeons, ns.dungeonTip, ns.dungeonMap
    local run, on, did = newRun(), false, {}
    local best = run
    local key, mini = D._badge(true), ns.mapButton.DungeonMinimap()
    withAll({ { D, "Available", function() return true end }, { D, "Runs", function() return { run } end }, { D, "Best", function() return best end },
        { D, "Prepared", function() return on and run.key or nil end }, { D, "IsPrepared", function(_, k) return on and k == run.key end }, { D, "Run", function() return run end },
        { D, "QuestInfo", info }, { D, "SetRunMode", function(_, r, mode) did[#did + 1] = r.name .. " " .. mode; on = mode == "with" end },
        { ns.focus, "Active", function() return false end }, { ns.leanLog, "RunTip", function() return nil end },
        { DM, "Show", function(_, name) did[#did + 1] = "map " .. tostring(name) end }, { DM, "OpenPicker", function() did[#did + 1] = "list" end } }, function()
        local said = {}
        for n, b in ipairs({ key, mini }) do
            local word = n == 1 and "the key: " or "the minimap's button: "
            local status, shown = b.status, b:IsShown()
            if n == 1 then b.status = { run = run } end
            if b:GetNumPoints() == 0 then b:SetPoint("CENTER") end
            b:Show()
            on, did, best = false, {}, run
            local function click(mouse) t:runs(word .. "a click", b:GetScript("OnClick"), b, mouse or "LeftButton") end
            t:runs(word .. "the mouse over it", b:GetScript("OnEnter"), b)
            local l = onScreen()
            said[n] = table.concat(l, "\n")
            t:ok(l[1] == "Test Ruin 44-54" and at(l, DT.PUT) and at(l, "Hold Ctrl") and not at(l, "Yeha"), word .. "its title, the click, short")
            ns.hands.stand = { ctrl = true }
            ns.stepTip.CtrlChanged()
            l = onScreen()
            t:ok(at(l, "Yeha, Sands") and at(l, "Not for you"), word .. "Ctrl goes down over it: every quest")
            click()
            t:eq(table.concat(did, ";"), "map Test Ruin", word .. "Ctrl + click: its map, and nothing on your route")
            ns.hands.stand = ns.hands.NOTHING
            ns.stepTip.CtrlChanged()
            t:ok(not at(onScreen(), "Yeha, Sands"), word .. "Ctrl up: short again")
            click()
            l = onScreen()
            t:ok(on and did[2] == "Test Ruin with" and at(l, "On the route") and at(l, DT.TAKE), word .. "a click: on your route, and the tooltip says so")
            click()
            t:ok(not on and did[3] == "Test Ruin off" and at(onScreen(), DT.PUT), word .. "once more: off it")
            click("RightButton")
            t:eq(did[4], "list", word .. "right-click: the other dungeons")
            b:GetScript("OnLeave")(b)
            t:ok(not GameTooltip:IsShown(), word .. "the mouse leaves: gone")
            if n == 2 then
                best = nil
                b:GetScript("OnEnter")(b)
                t:ok(onScreen()[1] == "Dungeons" and at(onScreen(), "No run worth doing now"), word .. "no run worth doing: said")
                click()
                t:ok(did[5] == "map nil" and not on, word .. "and a click opens Flow Dungeon Map")
                b:GetScript("OnLeave")(b)
            end
            b.status = status
            if not shown then b:Hide() end
        end
        t:eq(said[1], said[2], "the same words on both")
    end)
end)

ns:Register("test", "click: the dungeon key's tick has one name in both menus, and says when the key shows", function(t)
    local D = ns.dungeons
    local was = ns.db.nav.dungeonSuggest
    local a = D:KeyItem()
    t:ok(a.text == "Dungeon key above the tracker" and a.tip:find("at least 3 quests", 1, true) and a.tip:find("1.25 times", 1, true)
        and a.tip:find("until you click", 1, true), "what you see, when, and that nothing happens by itself")
    with(ns.db.nav, "dungeonSuggest", was, function()
        local before = D:Suggest()
        a.func(); a.refresh(a)
        t:ok(D:Suggest() ~= before and a.checked == D:Suggest(), "a click switches it, and the box shows it")
    end)
    withAll({ { D, "Available", function() return true end }, { D, "Runs", function() return {} end } }, function()
        local n = 0
        for _, it in ipairs(D:MenuItems()) do if it.text == D.KEY_TEXT then n = n + 1 end end
        t:eq(n, 1, "in the Flow menu's Dungeons")
    end)
end)

ns:Register("test", "click: a dungeon's own menu has the same tooltip on its title, without the clicks", function(t)
    local D = ns.dungeons
    local run = newRun({ list = {} })
    with(D, "QuestInfo", info, function()
        local title = D.RunItems(run)[1]
        local l = table.concat(title.tipLines, "\n")
        t:ok(title.title and title.tipLines[1] == "Test Ruin 44-54" and l:find("Get these first", 1, true) and not l:find("Click", 1, true), "the same words")
        t:ok(table.concat(title.ctrlTip(true), "\n"):find("Yeha, Sands", 1, true), "and every quest with Ctrl")
    end)
end)
