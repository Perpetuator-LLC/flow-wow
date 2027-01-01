-- Self-tests for what a step's tooltip says, and that its quest's other steps are on the route (26.53.258). Same harness as
-- Modules/Tests.lua.
--
-- "Grim Message": put a skull on the pike the quest gives you, and place it. The pike was in the bank. The bank step waited for
-- the skull, the placing for both, so the tooltip of the skull's step said of the rest "next, not on your route".

local _, ns = ...
local with = ns.tests.With

local QID, GIVER, TROLL = 900041, 900042, 900043
local PIKE, LADEN, SKULL = 900044, 900045, 900046
local HILLS, VALE, CITY = 900047, 900048, 900049
local TITLE = "Test Message"
local K = function(s) return QID .. ":" .. s end
local NAMES = { [HILLS] = "Test Hills", [VALE] = "Test Vale", [CITY] = "Test City" }
local ITEMS = { [PIKE] = { Id = PIKE, name = "Oro's Pike" }, [LADEN] = { Id = LADEN, name = "Oro's Laden Pike" }, [SKULL] = { Id = SKULL, name = "Test Skull", npcDrops = { TROLL } } }
local NPCS = { [GIVER] = { name = "Oro", spawns = { [VALE] = { { 10, 10 } } } }, [TROLL] = { name = "Test Troll", minLevel = 41, maxLevel = 42, spawns = { [HILLS] = { { 20, 20 }, { 22, 20 } } } } }
local QUEST = { Id = QID, name = TITLE, level = 42, Starts = { NPC = { GIVER } }, Finisher = { NPC = { GIVER } }, sourceItemId = PIKE, requiredSourceItems = { LADEN, SKULL },
    ObjectiveData = { { Type = "event", Text = "Place the test message.", Coordinates = { [HILLS] = { { 60, 20 } } } } }, Description = { "Put the skull on the pike and place it." } }
local DATA = { GetQuest = { [QID] = QUEST }, GetNPC = NPCS, GetItem = ITEMS, GetObject = {} }
local LOG = { id = QID, title = TITLE, level = 42, complete = false, objectives = { { text = "Place the test message.", have = 0, need = 1, finished = false } } }

-- fn with the quest in your log, these things in your bags and bank, and you at the edge of the hills.
local function world(held, bank, fn)
    local Q, N, A, BP = ns.quests, ns.nav, ns.api, ns.skillPlan
    with(Q, "UiMapForArea", function(_, area) return NAMES[area] and area or nil end, function()
    with(N, "ToWorld", function(_, map, x, y) return 0, (map == VALE and 9000 or map == CITY and -9000 or 0) + x * 4000, y * 4000 end, function()
    with(N, "PlayerPos", function() return { cont = 0, map = HILLS, x = 0, y = 0, wx = 0, wy = 0 } end, function()
    with(A, "Count", function(id) return held[id] or 0 end, function()
    with(ns.howTo, "OnKeyring", function() return false end, function()
    with(ns.howTo, "UseText", function() return nil end, function()
    with(ns.questHeld, "InMail", function() return 0 end, function()
    with(ns.db, "bank", { items = bank }, function()
    with(ns.db.banker, "parked", {}, function()
    with(BP, "BankerPoints", function() return { { map = CITY, x = 0, y = 0, cont = 0, wx = -9000, wy = 0 } }, { "Test Banker" } end, function()
    with(ns.questBags, "MapName", function(map) return NAMES[map] end, function()
    with(ns.learnedSpots, "Points", function() return nil end, fn)
    end) end) end) end) end) end) end) end) end) end) end)
end
local function steps()
    local goals, by = {}, {}
    ns.quests.QuestGoals({ GetQuest = function(id) return DATA.GetQuest[id] end, GetNPC = function(id) return NPCS[id] end, GetItem = function(id) return ITEMS[id] end,
        GetObject = function() return nil end }, LOG, goals, { level = 42, grouped = true, waypoint = function() return nil end })
    for _, g in ipairs(goals) do by[g.key] = g end
    return by, goals
end
local function waits(g, key) for _, d in ipairs(g and g.deps or {}) do if d == key then return true end end return false end
local function plain(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = type(l) == "table" and ns.stepTip.Plain(l[1]) .. " | " .. ns.stepTip.Plain(l[2]) or ns.stepTip.Plain(l) end
    return out
end
local function count(lines, s) local n = 0 for _, l in ipairs(lines) do if l:find(s, 1, true) then n = n + 1 end end return n end
local function show(lines) return table.concat(lines, " / ") end

ns:Register("test", "step words: what the quest gave you comes out of the bank without waiting for the rest, and what's made of it is no errand", function(t)
    world({}, { [PIKE] = 1 }, function()
        local by = steps()
        t:ok(by[K("bank")] and by[K("item:" .. SKULL)] and by[K("1")] and by[K("done")], "the bank, the skull, the placing and the hand-in are steps")
        t:ok(not waits(by[K("bank")], K("item:" .. SKULL)), "the bank step waits for no skull")
        t:ok(waits(by[K("1")], K("bank")) and waits(by[K("1")], K("item:" .. SKULL)), "the placing waits for both")
        t:eq(by[K("item:" .. LADEN)], nil, "the pike with the skull on it: nowhere to go for it")
        t:ok(table.concat(by[K("1")].details, "\n"):find("made of Oro's Pike", 1, true) ~= nil, "its step says what it's made of")
    end)
    world({ [LADEN] = 1 }, {}, function()
        local by = steps()
        t:ok(by[K("item:" .. SKULL)] == nil and by[K("1")] ~= nil, "made already: no second skull, only the placing")
    end)
    local NF = ns.needsFirst
    local get = function(_, id) return ITEMS[id] end
    t:eq(NF.MadeFrom(ITEMS[LADEN], PIKE, get), "Oro's Pike", "the same kind of thing")
    t:eq(NF.MadeFrom({ Id = 1, name = "Page 6 of the Pike", npcDrops = {} }, PIKE, get), "Oro's Pike", "an empty list is no source")
    t:eq(NF.MadeFrom({ Id = 1, name = "Long Pike", npcDrops = { 5 } }, PIKE, get), nil, "one that drops is to be got")
    t:eq(NF.MadeFrom({ Id = 1, name = "Lost Page" }, PIKE, get), nil, "nor another kind of thing")
    t:eq(NF.MadeFrom(ITEMS[LADEN], nil, get), nil, "nor where the quest gives nothing")
end)

ns:Register("test", "step words: what's only for a step that waits for the bank waits with it: one trip, not two", function(t)
    local BF = ns.bankFetch
    local function at(x) return { { map = HILLS, cont = 0, wx = x, wy = 0 } } end
    local function goals()
        return { { key = K("bank"), toHand = true, points = at(-9000), fetch = { [PIKE] = 1 } }, { key = K("item:" .. SKULL), points = at(800) },
            { key = K("1"), points = at(900), deps = { K("item:" .. SKULL), K("bank") } }, { key = K("done"), points = at(5000), deps = { K("1") } }, { key = "other", points = at(2500) } }
    end
    local function planOf(list, o) o = o or {}; o.areaFirst = false return ns.planner:Plan({ cont = 0, wx = 0, wy = 0 }, list, o) end
    local function keys(plan) local out = {} for i, e in ipairs(plan) do out[i] = e.goal.key end return table.concat(out, " ") end
    with(ns.questBags, "MapName", function() return "Test City" end, function()
        local plan = planOf(goals())
        t:eq(keys(plan), "other", "the bank is far: nothing of the quest now")
        t:eq(plan.left[K("item:" .. SKULL)].code, "feeds", "the skull too")
        t:ok(ns.whyOff.Words(plan.left[K("item:" .. SKULL)], { after = "Place it" }):find("it's for \"Place it\", which needs something from your bank first", 1, true) ~= nil, "and it says why")
        t:ok(keys(planOf(goals(), { picks = { [K("item:" .. SKULL)] = true } })):find("item", 1, true) ~= nil, "your own pick stays")
        t:ok(keys(planOf(goals(), { keep = K("item:" .. SKULL) })):find("item", 1, true) ~= nil, "and the one you're on your way to")
        local near = goals()
        near[1].points = at(400)
        plan = keys(planOf(near))
        t:ok(plan:find(K("bank"), 1, true) and plan:find(K("bank") .. ".*" .. K("1")) and plan:find(K("1") .. ".*" .. K("done")), "a bank on the way: all of it in order: " .. plan)
        local two = goals()
        two[#two + 1] = { key = "alone", points = at(820), deps = { K("item:" .. SKULL) } }
        t:eq(BF.Feed(two, { [K("1")] = K("bank") }, function() return false end), nil, "needed by something else too: got now")
    end)
end)

-- The step's tooltip. held, bank: as in world(); on: the steps on the route, by what follows the quest's number.
local function tooltip(t, held, bank, on, ctrl, pairs_, fn)
    local N = ns.nav
    world(held, bank, function()
        local by, goals = steps()
        local plan = {}
        for i, k in ipairs(on) do plan[i] = { goal = by[K(k)], point = by[K(k)].points[1] } end
        plan.left = { [K("1")] = { code = bank[PIKE] and "bank" or "after", wait = bank[PIKE] and true or nil, key = K("item:" .. SKULL) }, [K("done")] = { code = "after", key = K("1") } }
        for _, k in ipairs(on) do plan.left[K(k)] = nil end
        local env = setmetatable({ entry = function(id) return id == QID and LOG or nil end, held = function() return {} end, data = function(what, id) return DATA[what] and DATA[what][id] end,
            reading = function() return false end, area = function(a) return NAMES[a] end, zone = function(m) return NAMES[m] end,
            points = function(tables)
                local out = {}
                for _, s in ipairs(tables) do for area, l in pairs(s) do for _, c in ipairs(l) do out[#out + 1] = { map = area, x = c[1] / 100, y = c[2] / 100 } end end end
                return out
            end }, { __index = ns.questTip.env })
        with(N, "Goals", function() return goals end, function() with(N, "plan", plan, function() with(N, "blockedGoals", {}, function() with(ns.questTip, "env", env, function()
        with(N, "PlanLabels", function(_, p) local out = {} for i in ipairs(p) do out[i] = tostring(i) end return out end, function()
        with(N, "MoreHeld", function() return ctrl end, function()
            local tt = N._textTooltip()
            if pairs_ then
                tt = { lines = {} }
                function tt:AddLine(s) self.lines[#self.lines + 1] = s or "" end
                function tt:AddDoubleLine(a, b) self.lines[#self.lines + 1] = { a, b } end
            end
            local goal = by[K(on[1])]
            goal.areaWith = { { key = K("1"), text = TITLE .. ": Place the test message." } }
            N:FillTooltip(tt, goal, "Click: open it. ^: do it first. Right-click: only this, and more.")
            t:runs("the words", fn, plain(tt.lines))
        end) end) end) end) end) end)
    end)
end
local SKULLS = "item:" .. SKULL

ns:Register("test", "step words: the overview has what to get, one why, the quest's other steps and the clicks", function(t)
    tooltip(t, {}, {}, { SKULLS, "1", "done" }, false, false, function(l)
        t:ok(l[1]:find(TITLE, 1, true) ~= nil and l[1]:find("Step 1", 1, true) ~= nil, "the head: " .. show(l))
        t:ok(l[2]:find("Test Skull", 1, true) ~= nil, "what to get")
        t:ok(l[3]:find("^Why it's here: ") ~= nil and count(l, "Why it's here") == 1, "one line of why")
        t:eq(l[4], "Place the test message: Test Hills, 2529 yd  step 2", "what comes after, its full stop gone")
        t:ok(l[5]:find("^Hand in: back to Oro, Test Vale, %d+ yd  step 3$") ~= nil, "and the hand-in: " .. l[5])
        t:ok(l[6]:find("^Click: open it") ~= nil and l[7] == ns.tipRows.HINT and #l == 7, "the clicks, and where the rest is")
    end)
end)

ns:Register("test", "step words: with Ctrl each thing is said once, and the step you point at is in its quest's list", function(t)
    tooltip(t, {}, {}, { SKULLS, "1", "done" }, true, true, function(l)
        local s = show(l)
        t:eq(count(l, "this step"), 1, "the one you point at: " .. s)
        t:ok(s:find("Test Skull from Test Troll: Test Hills | 1131 yd  this step", 1, true) ~= nil, "with the route's word at the right edge")
        t:ok(s:find("Start: Oro, Test Vale | done", 1, true) ~= nil and s:find("Place the test message: Test Hills | 2529 yd  step 2", 1, true) ~= nil, "what's done, and what follows with how far")
        t:eq(count(l, "before the rest of the quest"), 1, "that the quest needs it: once")
        t:eq(count(l, "In this area") + count(l, ns.areas.WITH) + count(l, "message.:") + count(l, "not on your route"), 0, "no second list of the same steps, no full stop before a colon")
    end)
    -- Off the route, the rest: why, and never "next".
    tooltip(t, {}, {}, { SKULLS }, true, false, function(l)
        t:ok(show(l):find("Place the test message: Test Hills, 2529 yd  after this one", 1, true) ~= nil, "it waits for this one: " .. show(l))
        t:eq(count(l, "yd  after this one"), 2, "and so does the hand-in")
        t:eq(count(l, "next"), 0, "nothing off the route is next")
    end)
    tooltip(t, {}, { [PIKE] = 1 }, { SKULLS, "bank" }, true, false, function(l)
        t:ok(show(l):find("Take 1 Oro's Pike out of your bank: Test City", 1, true) ~= nil, "the bank is a step of it: " .. show(l))
        t:ok(show(l):find("2529 yd  waits for your bank", 1, true) ~= nil, "and the placing waits for that")
    end)
end)
