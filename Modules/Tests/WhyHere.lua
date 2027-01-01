-- Self-tests for "Why it's here" (Modules/Nav/WhyHere.lua, 26.52.63): each kind of reason, several at once, a step
-- outside your zones, an area's row, a step with none, and where it shows. Same harness as Modules/Tests.lua.
--
-- "I'm in Hillsbrad Foothills, which is not one of my zones, but Flow had me come here and get 2 quests. I think
-- they're part of dungeons, but I don't know that ... it should tell me why that's in my route."
-- The route, the runs, the zones and the custom route are stood in for (Flow's own functions), so nothing here
-- depends on the character that runs it.

local _, ns = ...
local with = ns.tests.With
local W = ns.whyHere

-- Stands in for several of Flow's functions at once: { { table, key, value }, ... }.
local function withAll(list, fn, i)
    i = i or 1
    if not list[i] then return fn() end
    return with(list[i][1], list[i][2], list[i][3], function() return withAll(list, fn, i + 1) end)
end

local PRISON, KNIGHT, OWN, MINE = 987655441, 987655442, 987655443, 987655444
local function run()
    local r = ns.dungeons.NewRun(987651, "City of Tests")
    r.quests = { OWN }
    r.leadIns = { { id = PRISON, unlocks = "Heart of Disruption" } }
    r.opens = { { id = OWN, name = "Patrols", steps = { { id = KNIGHT, inLog = true, handIn = true } } } }
    return r
end
-- No route mode, no custom route; City of Tests the one run on the route; The Barrens the one zone picked; each step
-- in the zone it names (g.testZone). more: stand-ins on top.
local function scene(fn, more)
    local N, D, F, RM = ns.nav, ns.dungeons, ns.focus, ns.routeMode
    local r = run()
    local list = {
        { N, "selection", {} }, { N, "plan", {} }, { N, "allSteps", {} }, { N, "Goals", function() return {} end },
        { RM, "On", function() return nil end }, { F, "Active", function() return false end },
        { D, "PreparedKeys", function() return { r.key } end }, { D, "Run", function(_, key) return key == r.key and r or nil end },
        { N, "GoalZone", function(g) return g.testZone end }, { N, "ZoneNameOf", function(z) return z end },
        { N, "ZoneOn", function(z) return z == "The Barrens" end }, { N, "IsCity", function(z) return z == "Undercity" end },
        { N, "ZonesSel", function() return { ["The Barrens"] = true } end }, { N, "ZonesFirstOn", function() return true end },
        { ns.crossings, "last", {} },
    }
    for _, x in ipairs(more or {}) do list[#list + 1] = x end
    return withAll(list, fn)
end
local function pickup(id, more)
    local g = { key = "pickup:" .. id, provider = "dungeon", testZone = "Hillsbrad Foothills", title = "Prison Break In", text = "Accept: Prison Break In", points = {} }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function codes(g)
    local out = {}
    for _, r in ipairs((W.Of(g))) do out[#out + 1] = r.code end
    return table.concat(out, ",")
end
local function text(g) return (W.Plain(g)):gsub("^%[.-%] ", "") end
local function has(t, s, part, msg) t:ok(tostring(s):find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(s)) end

ns:Register("test", "why it's here: a dungeon run's steps name the run and what the quest is to it", function(t)
    scene(function()
        t:eq(text(pickup(PRISON)), "Hillsbrad Foothills isn't one of your zones. It's for City of Tests, a dungeon run you picked: it comes before "
            .. "Heart of Disruption, one of its quests.", "a quest to take first, outside your zones")
        has(t, text(pickup(OWN)), "a dungeon run you picked: one of its quests.", "its own quest")
        local g = { key = KNIGHT .. ":done", provider = "questie", finished = true, testZone = "Hillsbrad Foothills" }
        t:eq(codes(g), "run,log", "a hand-in that opens one: the run first, then your log")
        has(t, text(g), "handing it in opens Patrols, one of its quests. The quest is done: a finished one is handed in whatever zones you picked.")
        has(t, text({ key = "dungeon:" .. run().key, provider = "dungeon", testZone = "Hillsbrad Foothills" }),
            "It's for City of Tests, a dungeon run you picked.", "its entrance")
        local lines = W.For(pickup(PRISON), false)
        t:eq(#lines, 2, "outside your zones: how to change it is said without Ctrl")
        has(t, lines[2], "To change it: untick City of Tests in Flow Router, Dungeons.")
    end)
end)

ns:Register("test", "why it's here: a quest that comes before one of a run's is named from the run's own lists", function(t)
    local D = ns.dungeons
    local run1 = D.CutRuns({ { dungeon = 987651, dungeonName = "City of Tests", id = OWN, name = "Heart of Disruption", level = 35, state = "unlock",
                               info = { { id = PRISON, name = "Prison Break In" }, { id = KNIGHT, inLog = true } } },
                             { dungeon = 987651, dungeonName = "City of Tests", id = MINE, name = "The Knight", level = 33, state = "ready" } }, 37, 20)[1]
    local role, _, name = D.RoleIn(run1, PRISON)
    t:ok(role == "before" and name == "Heart of Disruption", "to pick up: before Heart of Disruption: " .. tostring(name))
    role, _, name = D.RoleIn(run1, KNIGHT)
    t:ok(role == "before" and name == "Heart of Disruption", "in your log already: the same")
    t:eq((D.RoleIn(run1, MINE)), "own", "one you have for it: its own")
    t:eq(D.RoleIn(run1, 1), nil, "any other quest: nothing to it")
end)

ns:Register("test", "why it's here: several runs, wings and the run a step was made for", function(t)
    local function words(runs) return W.Reasons({ runs = runs })[1].words end
    t:eq(words({ { name = "Scarlet Monastery Armory", wing = "Armory", role = "own" }, { name = "Scarlet Monastery Library", wing = "Library", role = "own" } }),
        "It's for Scarlet Monastery Armory and Library, dungeon runs you picked: one of their quests.", "wings under one name")
    t:eq(#W.Reasons({ runs = { { name = "A", role = "own" }, { name = "B", role = "before", other = "C" } } }), 2, "a different part in each: a reason each")
    t:eq(words({ { name = "A", role = "crumb", other = "C" } }), "It's for A, a dungeon run you picked: it leads to C.", "a breadcrumb")
    scene(function()
        local made = { name = "Elsewhere", dungeon = 1, role = "own" }
        has(t, text(pickup(MINE, { forRun = made })), "It's for Elsewhere", "the lists moved on: what it was made for stands")
        t:eq(#ns.dungeons.WhyRuns(pickup(MINE)), 0, "a quest that's nothing to a run")
    end)
end)

ns:Register("test", "why it's here: every choice a step matches is named, strongest first", function(t)
    local f = { picked = true, runs = { { name = "A", role = "own" } }, class = "Bear Form", because = "Your bags are full.", quest = true, pickup = true,
                chain = true, zone = { name = "The Barrens", on = true } }
    local out = {}
    for _, r in ipairs(W.Reasons(f)) do out[#out + 1] = r.code end
    t:eq(table.concat(out, ","), "picked,run,class,errand,zone,chain", "all of them")
    t:eq(W.Outside(f), nil, "one of your zones: nothing about outside")
    local full = W.How(W.Reasons(f), true)
    has(t, full, "untick A in Flow Router, Dungeons; untick The Barrens in Flow Router, Zones.", "Ctrl: how to change each")
    scene(function()
        t:eq(codes(pickup(OWN, { testZone = "The Barrens" })), "run,zone", "a run's quest in one of your zones: both")
        local lines, more = W.For(pickup(OWN, { testZone = "The Barrens" }), false)
        t:ok(#lines == 1 and more, "in your zones: how to change it waits for Ctrl")
        t:eq(#(W.For(pickup(OWN, { testZone = "The Barrens" }), true)), 2, "and shows with it")
    end)
end)

ns:Register("test", "why it's here: quests in your log, in your zones and out of them", function(t)
    scene(function()
        local g = { key = MINE .. ":1", provider = "questie", testZone = "The Barrens" }
        t:eq(text(g), "It's in The Barrens, one of your zones. It's a quest in your log.", "in your zones")
        g.testZone = "Hillsbrad Foothills"
        has(t, text(g), "Hillsbrad Foothills isn't one of your zones. It's a quest in your log: with \"Finish each zone before leaving it\" on", "the setting that keeps it")
        with(ns.crossings, "last", { { key = "cross:1", toCont = 1, hold = { keys = { g.key } } } }, function()
            has(t, text(g), "Flow finishes those on this side before you go to Kalimdor.", "a crossing comes after it")
        end)
        g.testZone = "Undercity"
        t:eq(text(g), "It's a quest in your log.", "a city: no zones to be outside of")
        t:eq(text(pickup(MINE, { provider = "pickups", testZone = "Undercity", cityRule = "leads to The Barrens", cityInto = "The Barrens" })),
            "It leads into The Barrens, one of your zones.", "a city's quest: what it leads into")
        t:eq(text(pickup(MINE, { provider = "pickups", testZone = "Undercity", cityAlong = true })), "You're in the city for other steps anyway.", "or along the way")
        has(t, text(pickup(MINE, { provider = "newQuests" })), "isn't one of your zones. Its giver offers it to you, and Flow's quest data doesn't have it", "one offered that Flow has no data for")
        has(t, text(pickup(MINE, { provider = "pickups", testZone = "Undercity", questKind = "class" })), "It's a quest for your class.", "a class quest in a city")
        has(t, text(pickup(MINE, { provider = "pickups", testZone = "The Barrens", routeKind = "lowQuests" })), "\"Low-level quests\" is ticked.", "there for a tick")
    end)
    t:eq(W.Reasons({ quest = true, pickup = true, zone = { name = "The Barrens", on = true, any = true } })[1].words,
        "It's a quest you can take now in The Barrens, and you haven't picked your zones yet.", "no zones picked yet")
end)

ns:Register("test", "why it's here: your own pick, your custom route and a route mode", function(t)
    local N, F, RM = ns.nav, ns.focus, ns.routeMode
    local g = { key = MINE .. ":1", provider = "questie", testZone = "The Barrens" }
    scene(function()
        t:eq(codes(g), "picked,custom,zone,log", "put first, on a line of your custom route")
        has(t, text(g), "You put it first. It's on your custom route (The Long Line).")
    end, { { N, "selection", { first = g.key } }, { F, "Active", function() return true end }, { F, "idle", nil }, { F, "AnyDungeon", function() return false end },
        { F, "LineOf", function() return 1 end }, { F, "Sets", function() return {}, {}, { "The Long Line" } end } })
    scene(function()
        t:eq(codes(g), "plan,zone,log", "a route mode")
        has(t, text(g), "It's part of the test. It's in The Barrens, one of your test's zones.", "and its zones are the mode's")
    end, { { RM, "On", function() return { word = "your test", why = function(goal) return goal.key == g.key and "It's part of the test." or nil end }, "test" end } })
end)

ns:Register("test", "why it's here: errands say what set them off; a way there names what it leads to", function(t)
    scene(function()
        local sell = { key = "merchant", provider = "merchant", because = "Your bags are full.", text = "Sell" }
        t:eq(text(sell), "Your bags are full.", "the source's own words")
        t:eq(W.Of({ key = "x", because = { words = "A.", how = "do B" } })[1].how, "do B", "with its own way to change it")
        local to = pickup(PRISON)
        with(ns.nav, "allSteps", { to }, function()
            local flight = { key = "flight:Tarren Mill", provider = "flight", before = to.key, forStep = to.key }
            t:eq(text(flight), "It's on the way to this step: Accept: Prison Break In. That one: it's for City of Tests, a dungeon run you picked: "
                .. "it comes before Heart of Disruption, one of its quests.", "a flight: the step and its reason")
        end)
        t:eq(#W.Of({ key = "flight:Nowhere", before = "gone" }), 0, "the step it was for is gone: no reason made up")
    end)
    t:eq(ns.crossings.Because(nil, 1), "Your route goes on in Kalimdor.", "a crossing: no zone known")
    t:eq(ns.crossings.Because("Arathi Highlands", 0), "Your route goes on in Arathi Highlands, the Eastern Kingdoms.", "and the zone it's for")
    local SP = ns.skillPlan
    t:eq(SP.Because({ target = 75 }, "Cooking", 40), "It's for your Cooking: 75 is right for your level (you have 40).", "a profession for your level")
    t:eq(SP.Because({ target = 125, quest = "Test Dish" }, "Cooking", 40), "Your quest Test Dish asks for Cooking 125.", "for a quest")
    has(t, SP.Because({ target = 100, zone = "Mithril Deposit", ahead = "Desolace" }, "Mining", 40), "Your Mining is short of the 100 that Mithril Deposit in Desolace takes", "for a zone ahead")
    local B = ns.banker
    t:eq(B.Because(2, 0), "Your bags hold 2 stacks Flow keeps for later.", "the bank: to put away")
    t:eq(B.Because(1, 1), "Your bags hold 1 stack Flow keeps for later, and your bank holds 1 thing to sell.", "both ways")
end)

ns:Register("test", "why it's here: a planned step with no reason is noted once, after a second look", function(t)
    scene(function()
        local plan = { { goal = { key = "odd:1", provider = "odd" } }, { goal = { key = "merchant", because = "Your bags are full." } } }
        local seen, notes = {}, {}
        local function note(kind, where, words) notes[#notes + 1] = kind .. "|" .. where .. "|" .. words end
        t:eq(W.Check(plan, seen, note), 0, "the first look: not yet (a choice may just have changed)")
        t:eq(W.Check(plan, seen, note), 1, "still none at the second: noted")
        has(t, notes[1], "a step from \"odd\" (odd) is on the route with no reason", "which source, no names")
        t:eq(W.Check(plan, seen, note), 0, "not again")
        t:eq(#W.ToJudge(plan, seen, 4), 0, "nothing left to look at")
        t:eq(#W.ToJudge(plan, {}, 1), 1, "a few at a time")
        t:eq(W.For(plan[1].goal), nil, "not on the route: no line about it")
        with(ns.nav, "plan", plan, function() has(t, (W.For(plan[1].goal) or {})[1], W.NONE, "on the route: said plainly") end)
    end)
end)

ns:Register("test", "why it's here: an area's row says it under each quest", function(t)
    local a = { key = MINE .. ":1", title = "One Quest", text = "One Quest: Kill Wolves", provider = "questie", kind = "kill", testZone = "The Barrens" }
    local b = { key = OWN .. ":1", title = "Two Quest", text = "Two Quest: Kill Bears", provider = "questie", kind = "kill", testZone = "Hillsbrad Foothills" }
    scene(function()
        local lines = {}
        local tt = { AddLine = function(_, s) lines[#lines + 1] = tostring(s) end, AddDoubleLine = function() end }
        ns.areas.FillFold(tt, { a, b })
        local at = {}
        for i, l in ipairs(lines) do
            if l == "One Quest" or l == "Two Quest" then at[l] = i end
        end
        has(t, lines[(at["One Quest"] or 0) + 1], "It's in The Barrens, one of your zones.", "the first quest's")
        has(t, lines[(at["Two Quest"] or 0) + 1], "It's for City of Tests", "the second's")
    end)
end)

ns:Register("test", "click: a Flow Router row's card says why the step is there, and so does its tooltip with Ctrl", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local N, M = ns.nav, ns.mapOverlay
    if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    local g = pickup(PRISON)
    scene(function()
        local lines = {}
        local tt = { AddLine = function(_, s) lines[#lines + 1] = tostring(s) end, AddDoubleLine = function() end }
        with(N, "MoreHeld", function() return true end, function() N:FillTooltip(tt, g) end)
        has(t, table.concat(lines, "\n"), "It's for City of Tests, a dungeon run you picked", "the tooltip")
        local ok, err
        if row and row:GetScript("OnClick") then
            local keep = { row.key, row.goal, row.blocked, row.isHidden, row.fold }
            row.key, row.goal, row.blocked, row.isHidden, row.fold = g.key, g, nil, false, nil
            ok, err = pcall(row:GetScript("OnClick"), row, "LeftButton")
            row.key, row.goal, row.blocked, row.isHidden, row.fold = keep[1], keep[2], keep[3], keep[4], keep[5]
        else ok, err = pcall(N.OpenStop, N, g, UIParent) end   -- (no Router to click: the same call it makes)
        t:ok(ok, "the click runs: " .. tostring(err or ""))
        local card = _G.FlowStopCard
        t:ok(card and card:IsShown(), "the card opens")
        has(t, card and card.text:GetText(), "Hillsbrad Foothills isn't one of your zones. It's for City of Tests", "and says why")
    end)
    if _G.FlowStopCard then _G.FlowStopCard:Hide() end
end)

ns:Register("test", "click: Flow Quest Line and Flow Quest Text say why the quest's step is there", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local QL, QT = ns.questLine, ns.questText
    local was = QL._Frame() and QL._Frame():IsShown() and QL._Frame().view and QL._Frame().view.quest
    local g = pickup(PRISON)
    local rows = { { n = 1, id = PRISON, name = "Prison Break In", state = "todo" } }
    scene(function()
        with(ns.nav, "plan", { { goal = g } }, function()
        with(QL, "ChainOf", function(id) return { id }, 1 end, function()
        with(QL, "Rows", function() return rows end, function()
            local ok, err = pcall(QL.Open, { kind = "line", quest = PRISON }, g)
            t:ok(ok, "opened from the step: " .. tostring(err or ""))
            local f = QL._Frame()
            if not (f and f:IsShown()) then f = QL:Show(PRISON, g.key) end
            has(t, f.why:GetText(), "It's for City of Tests, a dungeon run you picked", "Flow Quest Line")
            local tall = f:GetHeight()
            QL:Show(MINE)
            t:eq(f.why:GetText() or "", "", "a quest that's no step: no line")
            t:ok(tall >= f:GetHeight(), "and the window is no taller than its list needs")
        end) end)
        has(t, QT.env.why(PRISON), "It's for City of Tests", "Flow Quest Text's words")
        t:eq(QT.env.why(MINE), nil, "none for a quest that's no step")
        end)
    end)
    local blocks = QT.Blocks({ title = "Q", inLog = false, route = "It's for City of Tests." })
    t:ok(blocks[2].kind == "head" and blocks[2].text == "Why it's on your route" and blocks[3].text == "It's for City of Tests.", "under the quest's name")
    if was then QL:Show(was) elseif QL._Frame() then QL:Hide() end
end)

ns:Register("test", "why it's here: one dungeon line, not two", function(t)
    local D = ns.dungeons
    t:eq(#D.StepNoteLines("City of Tests", {}, nil, true), 0, "named by the reasons: not again")
    has(t, D.StepNoteLines("City of Tests", {})[1], "City of Tests", "else it is")
end)

ns:Register("test", "why it's here: a city's quest keeps which rule let it on, and drops an old one", function(t)
    local N = ns.nav
    local crumb = { key = "pickup:1", questKind = "breadcrumb", text = "Accept: A" }
    local rides = { key = "pickup:2", questKind = "profession", text = "Accept: B", cityInto = "Old" }
    local list = { crumb, rides, { key = "3:done", text = "Hand in" } }
    local kept = N.CityRiders(list, function(z) return z == 1 end, function() return 1 end, function(z) return z == 2 end,
        function(g) return g == crumb and { [2] = true } or {} end, function() return "The Barrens" end)
    t:eq(#kept, 3, "all kept")
    t:ok(crumb.cityInto == "The Barrens" and not crumb.cityAlong, "a breadcrumb: the zone it leads into")
    t:ok(rides.cityInto == nil and rides.cityAlong == true, "a rider: you're there anyway")
end)
