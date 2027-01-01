-- Self-tests for a quest that starts the moment it's accepted (26.53.200, Quests/StartedQuest.lua): it leads the route until it's
-- done or failed, its step says what to use on whom, taking it again comes first beside its giver, and the diagnostics have
-- what an NPC offered. Same harness as Modules/Tests.lua. The quests are made up: nothing here is about one certain quest.
local _, ns = ...
local with = ns.tests.With

local HURT, ESC, PLAIN = 900611, 900612, 900613           -- the wounded to tend, an escort, an ordinary quest
local TONIC, MEDIC, ONE, TWO, THREE = 900621, 900631, 900632, 900633, 900634

local RECORDS = {
    [HURT] = { name = "Field Test", level = 30, sourceItemId = TONIC, questFlags = 2,
        Starts = { NPC = { MEDIC } }, Finisher = { NPC = { MEDIC } },
        objectivesText = { "Save 9 before 3 of them are lost.", "Fading Scouts are lost the fastest, followed by Shaken Scouts. Weary Scouts can wait." },
        ObjectiveData = { { Type = "killcredit", IdList = { ONE, TWO, THREE }, RootId = ONE, Icon = 17 } } },
    [ESC] = { name = "Out of the Test", objectivesText = { "Escort Testa to the gate." } },
    [PLAIN] = { name = "A Plain Test", objectivesText = { "Bring 5 Test Hides to the medic." } },
}
-- (Arathi Highlands' area number: where the made-up ones stand.)
local function npc(name, spots) return { name = name, minLevel = 30, maxLevel = 30, spawns = { [45] = spots } } end
local NPCS = { [MEDIC] = npc("Medic Testa", { { 73, 36 } }), [ONE] = npc("Weary Scout", { { 72, 36 } }),
    [TWO] = npc("Shaken Scout", { { 72, 37 } }), [THREE] = npc("Fading Scout", { { 73, 37 } }) }
local DB = { GetQuest = function(id) return RECORDS[id] end, GetNPC = function(id) return NPCS[id] end,
    GetItem = function(id) return id == TONIC and { name = "Test Tonic" } or nil end }

-- The steps Flow makes of the wounded's quest, in a place no open map has. -> { [key] = step }, what went wrong
local function made(level, words)
    local goals, wrong = {}, {}
    with(ns.quests, "SpreadPoints", function(tables) return #tables > 0 and { { map = 987803, x = 0.5, y = 0.5 } } or {} end, function()
        ns.quests.QuestGoals(DB, { id = HURT, title = "Field Test", complete = false, objectives = { { text = words, finished = false } } }, goals,
            { level = level, grouped = false, unplaced = wrong, waypoint = function() end })
    end)
    local out = {}
    for _, g in ipairs(goals) do out[g.key] = g end
    return out, wrong[1] and wrong[1].why
end

-- The route, as Tests/UpArrow.lua makes it: you at 0, steps on a line.
local function choices(fn)
    local nav = ns.db.nav
    local was = nav.started
    nav.started = nil
    local ok, err = pcall(ns.picks._case.choices, "distance", nil, false, fn)
    nav.started = was
    if not ok then error(err, 0) end
end
local function step(key, x, more)
    local g = { key = key, text = key, points = { { cont = 0, wx = x, wy = 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local NEAR, FAR = "900690:1", "900691:1"
local function route() return ns.picks._case.route() end
local function take(id, now)   -- as the game's event does it, with the made-up data
    with(ns.quests, "QuestieGet", function(_, what, q) return what == "GetQuest" and RECORDS[q] or nil end, function()
        ns.startedQuest.Took(id, (ns.startsNow.Kind(id, RECORDS[id].name)), now)
    end)
end

ns:Register("test", "started quest: accepted, its own step leads before nearer ones, until it's done or failed", function(t)
    for _, id in ipairs({ HURT, ESC }) do
        choices(function()
            local N, key = ns.nav, id .. ":1"
            local function steps(...) N._Goals({ step(NEAR, 40), step(FAR, 300), ... }) end
            local work, hand = step(key, 120), step(id .. ":done", 20, { deps = { key }, kind = "turnin" })
            steps(work, hand)
            t:ok(not route():find("^" .. key), id .. ": not taken a moment ago: the usual order")
            take(id)
            t:eq(route():match("^%S+"), key, id .. ": taken: it leads")
            local o = N:Options()
            t:ok(o.first == key and o.by == "started", "for that reason: " .. tostring(o.by))
            steps(step(id .. ":done", 20, { kind = "turnin" }))
            t:eq(N:Options().by ~= "started", true, id .. ": done: nothing is held for it")
            steps(step(id .. ":failed", 20, { failed = true }))
            t:eq(N:Options().by ~= "started", true, id .. ": failed: the same")
        end)
    end
end)

ns:Register("test", "started quest: an ordinary quest, one taken long ago, a skipped step and a waiting one don't lead", function(t)
    choices(function()
        local SQ = ns.startedQuest
        take(PLAIN)
        t:ok(not SQ.Running(PLAIN), "an ordinary quest hasn't started anything")
        local now = time()
        take(ESC, now - SQ.LEAD_SECS - 5)
        ns.nav._Goals({ step(NEAR, 40), step(ESC .. ":1", 120) })
        t:ok(ns.nav:Options().by ~= "started", "taken long ago: an escort that got lost doesn't lead for ever")
        local taken = { [HURT] = { t = now, over = {} } }
        local work = step(HURT .. ":1", 120)
        t:eq(SQ.Pick({ work }, taken, { now = now }), work.key, "it leads")
        t:eq(SQ.Pick({ work }, taken, { now = now, hidden = { [work.key] = true } }), nil, "you skipped it")
        local first = step("900690:item:1", 10)
        t:eq(SQ.Pick({ first, step(HURT .. ":1", 120, { deps = { first.key } }) }, taken, { now = now }), nil, "it waits for another step")
        t:eq(SQ.Pick({ step("fly:x", 10, { flightFor = work.key }), step(work.key, 120, { deps = { "fly:x" } }) }, taken, { now = now }), work.key, "the flight to it is the way there")
        t:eq(SQ.Pick({ work, step(HURT .. ":2", 50) }, taken, { now = now, me = { cont = 0, wx = 0, wy = 0 } }), HURT .. ":2", "of two, the nearer")
        t:eq(SQ.Pick({ work, step(HURT .. ":2", 50) }, taken, { now = now, me = { cont = 0, wx = 0, wy = 0 }, lead = work.key }), work.key, "unless the other leads already")
    end)
end)

ns:Register("test", "started quest: before what you put first earlier, not before what you put first since", function(t)
    choices(function()
        local N, PK = ns.nav, ns.picks
        local key = HURT .. ":1"
        N._Goals({ step(NEAR, 40), step(FAR, 300), step(key, 120) })
        PK.Set({ { key = FAR, title = "Far" } })
        t:eq(route():match("^%S+"), FAR, "your pick leads")
        take(HURT)
        t:eq(route(), key .. " " .. FAR .. " " .. NEAR, "it began: first, then your pick, then the rest")
        t:ok(PK.Is(FAR), "your pick is kept")
        PK.Set({ { key = NEAR, title = "Near" }, { key = FAR, title = "Far" } })
        t:eq(route():match("^%S+"), NEAR, "put first since: your word")
    end)
end)

ns:Register("test", "started quest: no cut takes its step off, nor is it held for your level", function(t)
    choices(function()
        local SQ = ns.startedQuest
        local work, other = step(HURT .. ":1", 120), step(NEAR, 40)
        t:eq(SQ.Asked({ work, other }), nil, "not begun: nothing kept")
        local function held()   -- (too high for you, whatever levels you chose)
            local at
            with(ns.quests, "HoldHard", function() return true end, function()
                with(ns.quests, "LevelFits", function() return false end, function() at = made(12, "9 Saved!")[work.key].heldAt end)
            end)
            return at
        end
        t:ok(held() ~= nil, "held for your level before")
        take(HURT)
        local keys = SQ.Asked({ work, other })
        t:ok(keys and keys[work.key] and not keys[other.key], "begun: its step, and only that")
        t:ok((ns.nav.PickedIn({ work, other }) or {})[work.key], "among the steps no cut takes")
        t:eq(held(), nil, "not once it has begun")
    end)
end)

ns:Register("test", "started quest: failed, its giver near: taking it again comes first; far off or later it doesn't", function(t)
    choices(function()
        local N, SQ = ns.nav, ns.startedQuest
        local now = time()
        local function steps(x, when)
            SQ.State().failed = when and { [HURT] = when } or {}
            local list = { step(NEAR, 40), step(HURT .. ":failed", x, { failed = true, npcs = { "Medic Testa" } }) }
            SQ.Mark(list, now)
            N._Goals(list)
            return list[2]
        end
        local g = steps(94)
        t:eq(SQ.State().failed[HURT], now, "when it failed is noted")
        t:eq(route():match("^%S+"), HURT .. ":failed", "94 yards off: first")
        with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0 } end, function()
            t:eq(SQ.Now(g), "First, since you're still near Medic Testa.", "and its tooltip says why")
        end)
        steps(SQ.AGAIN_YARDS + 50)
        t:eq(route():match("^%S+"), NEAR, "far from its giver: its usual place")
        g = steps(94, now - SQ.AGAIN_SECS - 5)
        t:eq(route():match("^%S+"), NEAR, "long ago, 94 yards off: its usual place")
        steps(18, now - 9 * 3600)
        t:eq(route():match("^%S+"), HURT .. ":failed", "the next morning, right beside its giver: first again")
        SQ.Gone(HURT, true, now)
        t:eq(SQ.State().failed[HURT], now, "abandoned then: taking it again counts from now")
        -- Abandoned by you: taking it again has the same place; taken, it's over.
        SQ.State().failed = { [HURT] = now }
        local again, other = step("pickup:" .. HURT, 94), step("pickup:900699", 20)
        SQ.Mark({ again, other }, now)
        t:ok(again.urgentYards == SQ.AGAIN_YARDS and other.urgentYards == nil, "abandoned: the one to pick it up again, no other")
        take(HURT)
        t:eq(SQ.State().failed[HURT], nil, "taken again: begun afresh")
    end)
end)

ns:Register("test", "started quest: in professions mode a failed quest stays only when it teaches what you level, and the reason names the mode", function(t)
    choices(function()
        local N, SQ, PF, WO = ns.nav, ns.startedQuest, ns.profFocus, ns.whyOff
        local failed = step(HURT .. ":failed", 18, { failed = true })
        SQ.Mark({ failed })
        t:ok((SQ.Asked({ failed }) or {})[failed.key], "no mode: no cut takes it")
        local kind
        for key, def in ns:Each("routeKind") do if PF.KindOf(def) == false and not (def.get or def.group and not N:GroupOn(def.group)) then kind = key end end
        failed.routeKind = kind
        t:eq(WO.ProfMode("kinds", failed), nil, "no mode: the tick is the reason")
        with(PF, "On", function() return true end, function() with(PF, "Title", function() return "Professions mode: Cooking" end, function()
            with(PF, "Teaches", function() return false end, function() t:eq(SQ.Asked({ failed }), nil, "another profession's mode: off the route") end)
            with(PF, "Teaches", function(id) return id == HURT end, function() t:ok((SQ.Asked({ failed }) or {})[failed.key], "the one it teaches: it stays") end)
            t:eq(WO.ProfMode("kinds", failed), "professions mode (Cooking) leaves it out", "the mode is named")
            t:eq(WO.ProfMode("zones", failed), nil, "not for another cut")
            with(WO, "cut", { [failed.key] = { goal = failed, stage = "kinds" } }, function() with(N, "plan", {}, function()
                t:eq((WO.Of(failed)), "professions mode (Cooking) leaves it out", "and that's what's said")
            end) end)
        end) end)
        local _, why = ns.handIns.Stand({ off = { stage = "kinds", goal = failed }, mode = "professions mode (Cooking) leaves it out" })
        t:eq(why, "professions mode (Cooking) leaves it out", "a hand-in the same")
    end)
end)

ns:Register("test", "started quest: what to use on whom, in order only where the quest's text gives one", function(t)
    local SQ = ns.startedQuest
    local who = { "Weary Scout", "Shaken Scout", "Fading Scout" }
    local ordered = table.concat(RECORDS[HURT].objectivesText, "\n")
    local line, order = SQ.UseWords("Test Tonic", who, "9 Saved!", ordered)
    t:eq(line, "Use Test Tonic on the scouts, fading first", "the line")
    t:eq(order and table.concat(order, ">"), "Fading Scout>Shaken Scout>Weary Scout", "the order")
    t:eq(SQ.UseWords("Test Tonic", who, "9 Saved!", "Save the scouts."), "Use Test Tonic on the scouts", "no order given: just who")
    t:eq(SQ.Order("Weary Scouts, Shaken Scouts and Fading Scouts lie here.", who), nil, "named, but not in an order")
    t:eq(SQ.UseWords("Test Tonic", { "Sick Deer", "Ill Gazelle" }, "4 Cured", ""), "Use Test Tonic on Sick Deer or Ill Gazelle", "no name in common")
    t:eq(SQ.UseWords("Test Tonic", { "Sick Deer" }, "4 Cured", ""), "Use Test Tonic on Sick Deer", "only one kind")
    t:eq((SQ.UseWords("Test Tonic", who, "Scouts healed: 0/9", ordered)), nil, "the log's words name them: left as they are")
    t:eq((SQ.UseWords("Test Tonic", who, "Test Tonic used", ordered)), nil, "or the item")
    t:eq((SQ.UseWords(("Long "):rep(14) .. "Tonic", who, "9 Saved!", ordered)), nil, "too long for a row")
    -- One name inside another: the longer is found first.
    local inside = { "Hurt Guard", "Badly Hurt Guard" }
    t:eq(SQ.UseWords("Salve", inside, "Saved", "Badly Hurt Guards go the fastest. Hurt Guards can wait."), "Use Salve on the guards, badly hurt first", "a name within a name")
    t:eq((SQ.Kind({ "Sick Wolf", "Old Wolf" })), "wolves", "more than one wolf")
    t:eq((SQ.Kind({ "Hurt Watchman", "Lost Watchman" })), "watchmen", "and watchman")
end)

ns:Register("test", "started quest: its step says it, with the order and the quest's rule in the tooltip", function(t)
    local steps, wrong = made(40, "9 Saved!")
    local g = steps[HURT .. ":1"]
    t:eq(wrong, nil, "nothing went wrong")
    t:eq(g.text, "Field Test: Use Test Tonic on the scouts, fading first", "the step")
    local tip = table.concat(g.details, "\n")
    t:ok(tip:find("In this order: Fading Scout, then Shaken Scout, then Weary Scout.", 1, true), "the order: " .. tip)
    t:ok(tip:find("The quest: Save 9 before 3 of them are lost.", 1, true), "what it asks in all")
    t:ok(tip:find("9 Saved!", 1, true), "and the quest log's words")
    -- Your target is one of them: the Flow key uses it.
    for _, n in ipairs({ "Weary Scout", "Shaken Scout", "Fading Scout" }) do t:ok(ns.actions.UsedOn(g, n), n) end
end)

ns:Register("test", "click: started quest: its item is on its step's row, used on your target; not once it failed", function(t)
    local QI = ns.questItems
    local item = QI.ItemOf(nil, RECORDS[HURT], function(id) return id == TONIC and 1 or 0 end, function() return true end)
    t:eq(item, TONIC, "what the quest gave you")
    local function get(id) return id == HURT and item or nil end
    local plan = QI.Plan({ { key = HURT .. ":1", shown = true }, { key = NEAR, shown = true } }, get)
    t:ok(#plan == 1 and plan[1].row == 1, "on its row")
    local kind, what = QI.ButtonFor(plan[1], nil, function() return "icon" end)
    t:ok(kind == "item" and what == "item:" .. TONIC, "a click uses it: " .. tostring(kind) .. " " .. tostring(what))
    t:eq(#QI.Plan({ { key = HURT .. ":failed", shown = true } }, get), 0, "failed: nothing to use")
end)

ns:Register("test", "started quest: the diagnostics have what an NPC offered, and the route's quest that wasn't", function(t)
    local AT = ns.autoTurnIn
    local lines = AT.OfferLines({ { id = PLAIN, title = "A Plain Test" } }, {}, { { id = HURT, title = "Field Test" } }, "Not now, I have my hands full.")
    t:eq(#lines, 2, "two lines")
    t:ok(lines[1]:find("A Plain Test [" .. PLAIN .. "]", 1, true) and lines[1]:find("yours here: none", 1, true), lines[1])
    t:ok(lines[2]:find("NOT OFFERED", 1, true) and lines[2]:find("Field Test", 1, true) and lines[2]:find("hands full", 1, true), lines[2])
    t:eq(#AT.OfferLines({ { title = "Field Test" } }, {}, { { id = HURT, title = "Field Test" } }), 1, "offered (a list without numbers): only what there is")
    t:eq(#AT.OfferLines({}, { { id = HURT, title = "Field Test" } }, { { id = HURT, title = "Field Test" } }), 1, "yours already")
    local want = AT.WantedFrom("Medic Testa", { { key = "pickup:" .. HURT, title = "Field Test", npcs = { "Medic Testa" } }, { key = "pickup:" .. ESC, npcs = { "Another" } }, { key = NEAR, npcs = { "Medic Testa" } } })
    t:ok(#want == 1 and want[1].id == HURT, "what the route takes from this one")
    with(AT, "trail", {}, function()
        AT.NoteGossip({ GetAvailableQuests = function() return { { questID = PLAIN, title = "A Plain Test" } } end, GetActiveQuests = function() return {} end })
        t:ok(AT.trail[1] and AT.trail[1]:find("A Plain Test", 1, true), "from the window: " .. tostring(AT.trail[1]))
    end)
end)
