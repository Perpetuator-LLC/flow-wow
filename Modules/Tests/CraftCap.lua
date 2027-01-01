-- Self-tests for crafting that stops at the training cap (26.53.185, Crafting/CraftCap.lua). Same harness as Modules/Tests.lua.
--
-- "Flow Professions had me make a bunch of cooking stuff, but my level was capped so I think I just made a bunch of them and
-- wasted the mats." No game function is stood in for: the skill is ns.api's, the stop is Flow's own CC.Send.

local _, ns = ...

-- Stands in for Flow's own functions while fn runs. list: { table, key, value, ... }
local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end

local DISH = "Flow Test Roast"
local STEP = { key = "craft:Cooking:" .. DISH, prof = "Cooking", recipe = DISH, kind = "craft", makeCount = 44, target = 225 }

-- A run of Flow's in Cooking with nothing of yours in it: no quests, no route, no store but this one.
-- o: { rank, cap, can, send } ; fn(s): s.rank is the skill, s.said what was said, s.later the waits
local function kitchen(o, fn)
    local CC, A = ns.craftCap, ns.api
    local s = { rank = o.rank or 220, cap = o.cap or 225, said = {}, later = {}, sent = 0, kept = ns.db.crafting or {} }
    CC.Finish("a test")
    stand({
        CC, "announced", {}, CC, "seen", {}, CC, "nexts", {},
        ns.db, "crafting", setmetatable({ runs = {} }, { __index = function(_, k) if k ~= "stop" then return rawget(s.kept, k) end end }),
        A, "Skill", function(p) if p == "Cooking" then return s.rank, s.cap end end,
        A, "Professions", function() return { { name = "Cooking", rank = s.rank, max = s.cap } } end,
        ns.skillPlan, "lastTargets", { Cooking = { target = o.target or 300 } },
        ns.nav, "Goals", function() return o.goals or {} end,
        ns.quests, "LogEntries", function() return o.quests or {} end,
        ns.craftHint, "NextStop", function() end,
        ns.craftHint, "PlanChanged", function() s.drawn = true end,
        ns.craftBatch, "Refresh", function() end,
        ns.perf, "Later", function(_, f) s.later[#s.later + 1] = f end,
        CC, "CanStop", function() return o.can ~= false end,
        CC, "Left", function() return 7 end,
        CC, "Send", function() s.sent = s.sent + 1 if o.send then return o.send(s) end return true end,
        CC, "Next", function() return "Artisan Cooking, a quest from Somebody in Sometown", { ready = true } end,
        CC, "Say", function(chat, screen) s.said[#s.said + 1] = { chat = chat, screen = screen or chat } end,
    }, function() fn(s, CC) end)
end
local function make(CC, n) for _ = 1, n do CC.Made(DISH) end end

ns:Register("test", "craft cap: how far crafting for skill goes, and how many at a time", function(t)
    local CC = ns.craftCap
    t:eq(CC.Limit(225, 300, "pace"), 225, "aiming higher than the cap: the cap")
    t:eq(CC.Limit(225, 200, "pace"), 200, "the plan asks for less: that")
    t:eq(CC.Limit(225, 200, "carry"), 225, "use what I carry: up to the cap")
    t:eq(CC.Limit(nil, 200, "carry"), 200, "the cap isn't known: what the plan asks for")
    t:eq(CC.Fit(44, 188, 225, true), 44, "Flow can stop it: all of them at once")
    t:eq(CC.Fit(44, 188, 225, false), 37, "it can't: no more than the points left")
    t:eq(CC.Fit(5, 188, 225, false), 5, "fewer than that: all")
    t:eq(CC.Fit(44, 225, 225, true), 0, "at the limit: none")
    t:eq(CC.Fit(44, nil, 225, false), 44, "the skill isn't known: as planned")
    local rows = { { recipe = "A", count = 40, chance = 0.6, points = 24 }, { recipe = "B", count = 3, chance = 1, points = 3 } }
    local cut = CC.ForSkill(rows, 220, 225)
    t:eq(#cut, 2, "both still give points")
    t:eq(cut[1].recipe .. cut[1].count, "A9", "yellow: 9 for the 5 points left")
    t:eq(cut[1].points, 5, "5 points, not 24")
    t:eq(rows[1].count, 40, "the list itself is left as it was")
    t:eq(#CC.ForSkill(rows, 225, 225), 0, "at the cap nothing is made for skill")
    t:eq(CC.ForSkill(rows, nil, 225), rows, "the skill isn't known: the list as it is")
end)

ns:Register("test", "craft cap: what a run is for decides whether it's stopped", function(t)
    local CC = ns.craftCap
    t:eq(CC.Purpose({ goal = STEP }), true, "the plan's step for skill")
    t:eq(CC.Purpose({ goal = { past = true, recipe = DISH } }), true, "using up what you carry, for skill")
    for what, info in pairs({ upgrade = { goal = { key = "craft:x", extra = "upgrade" } }, smelt = { goal = { key = "craft:x", extra = "smelt", serves = "Blacksmithing" } },
        food = { goal = { key = "wellfed:x" } }, ["a number you typed"] = { goal = STEP, asked = 20 } }) do
        local skill, why = CC.Purpose(info)
        t:ok(skill == false and type(why) == "string", what .. ": not for skill, and it says why")
    end
    local skill, why = CC.Purpose({})
    t:ok(skill == false and why == nil, "something you ticked yourself: Flow can't tell")
    local n, whom = CC.Wanted(DISH, DISH, { STEP, { kind = "craft", key = "writ:1", recipe = DISH, makeCount = 5, title = "A writ" } },
        { { title = "Hungry Folk", objectives = { { text = DISH .. ": 2/10" }, { text = DISH .. ": 3/3", finished = true }, { text = "Wolf slain: 0/8" } } } })
    t:eq(n, 13, "5 for the writ, 8 more for the quest; the plan's own step and a finished line count for nothing")
    t:eq(whom, "A writ wants 5", "the first of them is named")
    t:eq(CC.Act({ n = 44, done = 37, skill = true, least = 0 }, true), "stop", "for skill: stopped")
    t:eq(CC.Act({ n = 44, done = 37, skill = true, least = 0 }, false), "ask", "Flow can't: you're asked")
    t:eq(CC.Act({ n = 44, done = 3, skill = true, least = 13 }, true), "more", "a quest wants 13 and 3 are made: it goes on")
    t:eq(CC.Act({ n = 44, done = 37, skill = false, why = "it's an upgrade" }, true), "more", "an upgrade: it goes on")
    t:eq(CC.Act({ n = 44, done = 37, skill = false }, true), "say", "not known what for: only said")
    t:eq(CC.Act(nil, true), "say", "your own run: only said")
    t:eq(CC.Act({ n = 44, done = 44, skill = true }, true), "done", "the last one: nothing to stop")
end)

ns:Register("test", "craft cap: what to train next is said by trainer, quest and book", function(t)
    local W = ns.craftCap.NextWords
    t:eq(W({ prof = "Cooking", cap = 225, level = 43, tier = { name = "Artisan", how = "quest", ready = true }, goal = {}, who = "Somebody", where = "Sometown" }),
        "Artisan Cooking, a quest from Somebody in Sometown", "a quest")
    t:eq(W({ prof = "Cooking", cap = 225, level = 43, tier = { name = "Artisan", how = "quest", ready = true }, quest = "A Long Recipe" }),
        "Artisan Cooking, from your quest A Long Recipe", "already in your log")
    t:eq(W({ prof = "First Aid", cap = 150, level = 43, tier = { name = "Expert", how = "book", ready = true }, goal = {}, book = "Some Book", who = "Somebody" }),
        "Expert First Aid, a book (Some Book) from Somebody", "a book")
    t:eq(W({ prof = "First Aid", cap = 150, level = 43, tier = { name = "Expert", how = "book", ready = true }, goal = { useItem = 1 }, book = "Some Book" }),
        "Expert First Aid: read Some Book, it's in your bags", "the book in your bags")
    t:eq(W({ prof = "Tailoring", cap = 75, level = 12, tier = { name = "Journeyman", how = "trainer", ready = true }, goal = {}, who = "Somebody", where = "Sometown", cost = "5s" }),
        "Journeyman Tailoring from Somebody in Sometown for 5s", "a trainer, with its price")
    t:eq(W({ prof = "Tailoring", cap = 75, level = 12, tier = { name = "Journeyman", how = "trainer", ready = true } }), "Journeyman Tailoring, at a trainer", "nobody known for it")
    t:eq(W({ prof = "Cooking", cap = 225, level = 30, tier = { name = "Artisan", how = "quest", level = 35, skill = 225 } }), "Artisan Cooking, at level 35", "too low yet")
    t:ok(W({ prof = "Cooking", cap = 300 }):find("as high as it goes", 1, true), "nothing after the last")
    local chat, screen = ns.craftCap.Words("Cooking", 225, "stop", "Artisan Cooking", nil)
    t:eq(chat, "Flow: Cooking is 225, its training cap. Flow stops the crafting. Next: Artisan Cooking.", "one message: that it stops, and what's next")
    t:eq(screen, "Flow: Cooking is 225, its training cap. Flow stops the crafting.", "the short of it on the screen")
end)

ns:Register("test", "craft cap: a run for skill is stopped at the cap, once, and kept", function(t)
    kitchen({}, function(s, CC)
        CC.Begin(DISH, 44, { by = "Make", prof = "Cooking", goal = STEP })
        CC.Sent(true)
        make(CC, 5)
        CC.Look()
        t:eq(s.sent, 0, "below the cap: nothing stopped")
        s.rank = 225
        CC.Look()           -- (the skill's news first, the cast that gave it after)
        make(CC, 1)
        CC.Look() CC.Look()
        t:eq(s.sent, 1, "asked to stop once")
        t:eq(#s.said, 1, "said once")
        t:ok(s.said[1] and s.said[1].chat:find("Flow stops the crafting", 1, true) and s.said[1].chat:find("Artisan Cooking", 1, true), "that it stops, and what to train")
        t:eq(CC.run.hit, 6, "the cap came at the 6th")
        CC.Finish(CC.QUIET)
        local r = ns.db.crafting.runs[1]
        t:ok(r and r.stop == "worked" and r.done == 6 and r.from == 220 and r.to == 225, "kept: what was made, from where to where, and that the stop worked")
        t:eq(ns.db.crafting.stop and ns.db.crafting.stop.state, "works", "Flow's stop can be counted on")
        t:ok(table.concat(CC.Lines(), "\n"):find("the limit came at craft 6, 0 made after it", 1, true), "the diagnostics have it")
    end)
end)

ns:Register("test", "craft cap: a stop that does nothing, or is blocked, asks you once and is remembered", function(t)
    kitchen({}, function(s, CC)   -- it does nothing: the run goes on
        CC.Begin(DISH, 44, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(true)
        make(CC, 5)
        s.rank = 225
        CC.Look()
        CC.live.hitAt = -1
        make(CC, 1)
        t:eq(#s.said, 1, "the one under way is still made: no alarm")
        make(CC, 3)
        t:eq(#s.said, 2, "more after it: you're asked to stop it, once")
        t:ok(s.said[2] and s.said[2].chat:find("Take a step", 1, true), "how")
        t:eq(ns.db.crafting.stop.state, "no", "remembered")
        CC.Finish(CC.QUIET)
        t:eq(CC.run, nil, "over")
        t:eq(ns.db.crafting.runs[1].stop, "no", "and kept as not stopped")
    end)
    kitchen({ send = function() ns.craftCap.Blocked("C_TradeSkillUI.StopRecipeRepeat()") return true end }, function(s, CC)   -- blocked there and then
        CC.Begin(DISH, 44, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(true)
        make(CC, 5)
        s.rank = 225
        CC.Look()
        t:eq(ns.db.crafting.stop.state, "blocked", "blocked: remembered")
        t:ok(s.said[1] and s.said[1].chat:find("Take a step", 1, true), "you're asked to stop it")
        CC.Finish(CC.QUIET)
    end)
    t:eq(ns.craftCap.Blocked("UseAction()"), false, "another blocked action isn't this one's")
end)

ns:Register("test", "craft cap: with no stop to count on, you're asked, and a press never passes the points left", function(t)
    kitchen({ can = false, rank = 188 }, function(s, CC)
        local H = ns.craftHint
        local n, few = H.Most(STEP, 44, "Cooking")
        t:eq(n, 37, "37 points to the cap: 37 at a time")
        t:ok(few and few:find("none is made past 225", 1, true), "and why: " .. tostring(few))
        t:eq(H.Most({ key = "craft:x", extra = "upgrade" }, 44, "Cooking"), 44, "an upgrade: as many as asked")
        CC.Begin(DISH, 37, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(true)
        make(CC, 20)
        s.rank = 225
        CC.Look()
        t:eq(s.sent, 0, "not asked of the game")
        t:ok(s.said[1] and s.said[1].chat:find("Stop crafting: take a step", 1, true), "you're asked")
        CC.Finish(CC.QUIET)
    end)
end)

ns:Register("test", "craft cap: what something else wants goes on, and so does a run of your own", function(t)
    kitchen({ quests = { { title = "Hungry Folk", objectives = { { text = DISH .. ": 0/20" } } } } }, function(s, CC)
        CC.Begin(DISH, 44, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(true)
        make(CC, 5)
        s.rank = 225
        CC.Look()
        t:eq(s.sent, 0, "a quest wants 20: not stopped")
        t:ok(s.said[1] and s.said[1].chat:find("Hungry Folk wants 20, so it goes on", 1, true), "said, with what wants it")
        CC.Started()
        t:eq(CC.run, nil, "you start one yourself: Flow's run is over")
        t:eq(ns.db.crafting.runs[#ns.db.crafting.runs].ended, "you started another", "and it says so")
    end)
    kitchen({ rank = 224 }, function(s, CC)   -- the game's own button
        CC.Look()
        s.rank = 225
        CC.Look()
        t:eq(#s.said, 0, "a rise that isn't known to be yours: nothing yet")
        CC.Gained() CC.Look() CC.Look()
        t:eq(#s.said, 1, "the game says the skill rose: said once")
        t:eq(s.sent, 0, "never stopped")
        t:ok(s.said[1] and s.said[1].chat:find("More gives no points", 1, true), "only what it's worth")
    end)
    kitchen({ rank = 225 }, function(s, CC)
        CC.Look() CC.Gained() CC.Look()
        t:eq(#s.said, 0, "at the cap since before: no news")
    end)
end)

ns:Register("test", "craft cap: the plan's own target below the cap stops the run too", function(t)
    kitchen({ target = 210, rank = 205 }, function(s, CC)
        local step = setmetatable({ target = 210 }, { __index = STEP })
        stand({ ns.craftAim, "Get", function() return "pace" end, ns.craftAim, "View", function() return { count = 0 } end }, function()
            CC.Begin(DISH, 20, { by = "Make", prof = "Cooking", goal = step }) CC.Sent(true)
            make(CC, 5)
            s.rank = 210
            CC.Look() CC.Look()
            t:eq(s.sent, 1, "stopped at 210")
            t:eq(#s.said, 1, "said once")
            t:ok(s.said[1] and s.said[1].chat:find("enough for now: Flow stops", 1, true), "in the words for it")
            CC.Finish(CC.QUIET)
        end)
    end)
end)

ns:Register("test", "craft cap: a run that made nothing isn't kept, and only the last ten are", function(t)
    kitchen({}, function(_, CC)
        for i = 1, 13 do
            CC.Begin(DISH, i, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(true)
            if i ~= 13 then make(CC, 1) end
        end
        CC.Finish("interrupted")
        t:ok(#ns.db.crafting.runs <= CC.KEEP, "ten at most")
        t:eq(ns.db.crafting.runs[#ns.db.crafting.runs].n, 12, "the one that made nothing is gone")
        CC.Begin(DISH, 4, { by = "Make", prof = "Cooking", goal = STEP }) CC.Sent(false)
        t:eq(CC.run, nil, "the window didn't have the recipe: no run")
    end)
end)

ns:Register("test", "craft cap: a craft said to the game goes with what it's for", function(t)
    if InCombatLockdown() then return end
    local H, CC = ns.craftHint, ns.craftCap
    local begun, sent
    stand({ H, "Send", function() t:ok(begun ~= nil, "told before it's sent") return true end,
        CC, "Begin", function(r, n, info) begun = { r, n, info } end, CC, "Sent", function(f) sent = f end }, function()
        t:eq(H.Craft(DISH, 3, { by = "Make", prof = "Cooking" }), true, "sent")
        t:ok(begun and begun[1] == DISH and begun[2] == 3 and sent == true, "what, how many, and that it went")
        ns.craftCap.Begin = function() error("on purpose", 0) end
        local noted
        stand({ ns.problems, "Note", function() noted = true end }, function()
            ns.fallBack.OnPurpose(function()
                t:eq(H.Craft(DISH, 3, { by = "Make", prof = "Cooking" }), true, "an error of Flow's there: the craft is sent all the same")
            end)
        end)
        t:ok(noted, "and the error is noted")
        begun = {}
        sent = nil
        H.Craft(DISH, 3)
        t:eq(sent, nil, "with nothing said about it, nothing is followed")
    end)
end)

ns:Register("test", "click: craft cap: Make hands over the plan's step", function(t)
    if InCombatLockdown() then return end
    local H = ns.craftHint
    local p = H.Panel()
    local goal, now, prof = p.goal, p.makeNow, p.prof
    local got
    stand({ H, "Craft", function(r, n, info) got = { r, n, info } return true end, ns.craftForm, "Stops", function() return false end }, function()
        p.goal, p.makeNow, p.prof = STEP, 12, "Cooking"
        t:runs("the click", p.btn:GetScript("OnClick"), p.btn)
    end)
    p.goal, p.makeNow, p.prof = goal, now, prof
    t:ok(got and got[1] == DISH and got[2] == 12, "12 of it")
    t:ok(got and got[3] and got[3].goal == STEP and got[3].prof == "Cooking" and got[3].by == "Make", "and what for")
end)

ns:Register("test", "craft cap: Flow Batch: all you can is to the cap for the plan's recipe, a number is yours", function(t)
    local B = ns.craftBatch
    local function rows() return { { recipe = DISH, count = 44, diff = "medium" }, { recipe = "Other", count = 30, diff = "medium" } } end
    local r = B.ForSkill(rows(), { STEP }, 220, 225, true)
    t:eq(r[1].most, 9, "5 points at yellow: 9")
    t:eq(r[2].most, nil, "one that isn't the plan's: all you can")
    t:eq(B.ForSkill(rows(), { STEP }, 220, 225, false)[1].most, 5, "no stop to count on: the 5 points left")
    t:eq(B.ForSkill(rows(), { STEP }, 220, 225, true, function() return 20 end)[1].most, 20, "a quest wants 20: 20")
    t:eq(B.ForSkill(rows(), { STEP }, nil, 225, true)[1].most, nil, "the skill isn't known: all you can")
    local q = B.Queue(r, { [DISH] = "all", Other = "all" })
    t:eq(q[1].n .. "/" .. q[2].n, "9/30", "empty: 9, and all of the other")
    q = B.Queue(r, { [DISH] = 20 })
    t:ok(q[1].n == 20 and q[1].asked == 20, "a number you typed is made")
    t:ok(B.CapWords("Cooking", 225, 225, q):find("no points from these", 1, true), "at the cap: said over the list")
    t:eq(B.CapWords("Cooking", 224, 225, q), nil, "below it: nothing")
    t:eq(B.CapWords("Cooking", 225, 225, {}), nil, "nothing ticked: nothing")
    -- And the press says what it's for.
    local picks, started = B.picks, B.started
    local info
    stand({ B, "Busy", function() return false end, ns.craftForm, "Stops", function() return false end }, function()
        B.picks = { [DISH] = 20 }
        t:eq(B.MakeNext(r, function(_, _, i) info = i return true end, "Cooking"), true, "started")
    end)
    B.picks, B.started = picks, started
    t:ok(info and info.by == "Flow Batch" and info.goal == STEP and info.asked == 20, "the step, and the number you typed")
end)

ns:Register("test", "craft cap: at the cap the goal box says so and what's next", function(t)
    local v = ns.craftAim.Past({ prof = "Cooking", rank = 225, cap = 225, pace = 215, aim = "pace", next = "Artisan Cooking, a quest from Somebody",
        best = { recipe = DISH, count = 9, chance = 1, diff = "optimal" } })
    t:eq(v.recipe, nil, "nothing to make")
    t:eq(v.sub, "At your training cap (225): more gives no points.", "why")
    t:eq(v.lines[1], "Next: Artisan Cooking, a quest from Somebody.", "and what to do")
    stand({ ns.api, "Skill", function() return 210, 225 end, ns.craftCap, "Next", function() return "Artisan Cooking", { ready = true } end }, function()
        t:eq(ns.craftCap.SoonWords("Cooking", 225), "You can learn Artisan Cooking already. Until then Cooking stops at 225.", "before you craft")
        t:eq(ns.craftCap.SoonWords("Cooking", 212), nil, "what's made ends below the cap: not said")
    end)
    stand({ ns.api, "Skill", function() return 190, 225 end, ns.craftCap, "Next", function() return "Artisan Cooking, at Cooking 200", { ready = false } end }, function()
        t:eq(ns.craftCap.SoonWords("Cooking", 225), nil, "it can't be learned yet: not said")
    end)
end)
