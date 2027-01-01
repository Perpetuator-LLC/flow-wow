-------------------------------------------------------------------------------
-- Flow - Crafting/CraftCap.lua (26.53.185)
-- A skill at its training cap: the crafting stops there, and Flow says what to train next and where.
--
-- "Flow Professions had me make a bunch of cooking stuff, but my level was capped so I think I just made a bunch of them and
-- wasted the mats, can we have it check if we need to train a new level (eg Artisan)". On 1 January 44 Roast Raptor were made in
-- one run while Cooking went from 188 to its cap of 225. The plan had counted right, on average: some of the last give a point
-- only now and then, and this time the cap came early. Flow compared the skill with what professions mode aims for (300), not
-- with the cap, so it said nothing.
--
-- What happens now, for every profession that crafts:
--   * A run Flow's own Make button or Flow Batch started, for skill, is stopped when the skill reaches its limit (CC.Limit): the
--     training cap, or what the plan is for when that's lower.
--   * One whose things are wanted for something else goes on (CC.Purpose, CC.Wanted: an upgrade, bars, a quest, a writ, food for
--     Well Fed, a number you typed), and so does any run you started with the game's own button. Flow only says it.
--   * The words name what's next: "Artisan Cooking, a quest from Dirge Quikcleave in Gadgetzan" (CC.Next, by SP.TierGoal).
--   * Before you craft: a tier you can learn below the cap already is said in the box (CC.SoonWords).
--   * At the cap (26.53.196) the same words stand with a "Take me there": in the box on that profession's window, whichever it is,
--     and under "On your way" in the Flow Router (CC.Way, CC.Take). It's your click that puts the training on the route: nothing
--     here adds it by itself.
--   * Each run is kept (ns.db.crafting.runs, this character's, the last CC.KEEP), in the diagnostics under "skills".
--
-- How a run is stopped. C_TradeSkillUI.StopRecipeRepeat stands among this client's own function names (looked up in the game's
-- program on 1 January 2027), but Blizzard's published documentation and windows never mention it, so whether an add-on may
-- call it, and what it does, isn't known outside the game. So Flow asks once and looks at what comes of it: nothing more made
-- is "works"; blocked, an error, or the run going on is remembered for this build of the game, and from then on a run is never
-- longer than the points that are left (CC.Fit), which can't waste anything. The thing under way when it's asked is still made.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local CC = {}
ns.craftCap = CC

CC.KEEP = 10      -- runs kept for the diagnostics
CC.IDLE = 4       -- seconds with nothing being made before a run is taken as over
CC.SAME = 0.3     -- the skill's news and the cast that gave it come this close together, in either order
CC.GAIN = 5       -- a skill that rose this lately, by this much at most, reached its cap by what you just made
CC.RECENT = 60    -- seconds: you're crafting
CC.NEXT = 20      -- seconds the words for the next tier are kept

CC.run = nil      -- the run under way: its record (kept) and what's only for now (live)
CC.seen = {}      -- [profession] = its skill when last looked at
CC.announced = {} -- [profession] = the limit already said
CC.nexts = {}     -- [profession] = { id, at, words }

local function store()
    local c = ns.db and ns.db.crafting
    if not c then return nil end
    c.runs = c.runs or {}
    return c
end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- How far crafting for skill goes. cap: the training cap (nil: not known); target: what the plan is for; aim: CraftAim.lua's.
-- "Use what I carry" wants points past your level's skill too, up to the cap.
function CC.Limit(cap, target, aim)
    cap = type(cap) == "number" and cap > 0 and cap or nil
    if not target or (aim == "carry" and cap) then return cap end
    return cap and math.min(cap, target) or target
end

-- As many as can be started at once. Flow can stop a run: all of them. It can't: no more than the points left, since one thing
-- gives one point at most.
function CC.Fit(n, rank, limit, canStop)
    if not (rank and limit) then return n end
    if rank >= limit then return 0 end
    return canStop and n or math.min(n, limit - rank)
end

-- Rows for skill (SP.MakeNowSkillUps) cut to the training cap; none at it.
function CC.ForSkill(rows, rank, cap)
    if not (rank and cap and cap > 0) then return rows end
    local out = {}
    for _, r in ipairs(rank < cap and rows or {}) do
        local n = r.count and ns.craftAim.ToCap(r.count, r.chance, rank, cap)
        if not n or n >= r.count then out[#out + 1] = r
        else
            local cut = {}
            for k, v in pairs(r) do cut[k] = v end
            cut.count, cut.points = n, math.min(n * r.chance, cap - rank)
            out[#out + 1] = cut
        end
    end
    if out[1] and out[1].points then table.sort(out, ns.skillPlan.PointsFirst) end   -- (cut, two can tie: the surer first)
    return out
end

-- What a run is made for: true for skill, else false and why. info: { goal = the plan's step, asked = the number you typed }
function CC.Purpose(info)
    local g = info.goal
    if info.asked then return false, string.format("you asked for %d", info.asked) end
    if not g then return false, nil end
    if g.extra == "upgrade" then return false, "it's an upgrade" end
    if g.extra == "smelt" then return false, string.format("the bars are for your %s plan", tostring(g.serves or "profession")) end
    if g.past or tostring(g.key):find("^craft:") then return true end
    return false, "a step of your route wants them"
end

-- How many of it something else wants, and what. goals: the route's steps; quests: your log ({ title, objectives }); item: its name
function CC.Wanted(recipe, item, goals, quests)
    local n, whom = 0, nil
    for _, g in ipairs(goals or {}) do
        if g.recipe == recipe and g.kind == "craft" and g.extra ~= "smelt" then
            if g.extra == "upgrade" or g.upgrade then n, whom = n + 1, whom or "one is an upgrade"
            elseif not tostring(g.key):find("^craft:") then n, whom = n + (g.makeCount or 1), whom or string.format("%s wants %d", tostring(g.title or "your route"), g.makeCount or 1) end
        end
    end
    for _, q in ipairs(quests or {}) do
        for _, o in ipairs(q.objectives or {}) do
            if not o.finished and type(o.text) == "string" and item and o.text:find(item, 1, true) then
                local have, need = ns.quests.Counts(o)
                local left = math.max(0, (need or 1) - (have or 0))
                if left > 0 then n, whom = n + left, whom or string.format("your quest %s wants %d", tostring(q.title), left) end
            end
        end
    end
    return n, whom
end

-- What happens at the limit: "stop" (Flow stops it), "ask" (Flow can't: you're asked to), "more" (wanted: it goes on),
-- "say" (yours, or Flow can't tell what it's for), "done" (that was the last one).
function CC.Act(run, canStop)
    if not run then return "say" end
    if run.done >= run.n then return "done" end
    if not run.skill then return run.why and "more" or "say" end
    if run.done < (run.least or 0) then return "more" end
    return canStop and "stop" or "ask"
end
function CC.ActWords(act, run)
    if act == "stop" then return "Flow stops the crafting." end
    if act == "ask" then return "Stop crafting: take a step." end
    if act == "more" then return string.format("The rest gives no points, but %s, so it goes on.", run.why or run.whom or "it's wanted") end
    if act == "say" then return "More gives no points." end
    return nil
end

-- What's said as the skill gets there. -> for the chat, for the screen
function CC.Words(prof, rank, act, nextWords, run)
    local words = CC.ActWords(act, run)
    local short = string.format("Flow: %s is %d, its training cap.%s", prof, rank, words and (" " .. words) or "")
    return short .. (nextWords and string.format(" Next: %s.", nextWords) or ""), short
end

-- The next tier in words, without the full stop; nil: there's none, or nothing is known.
--   v: { prof, cap, tier = SP.Tier's, goal = SP.TierGoal's, who, where, book, quest = its title in your log, cost = "5s" }
function CC.NextWords(v)
    local tier, goal = v.tier, v.goal
    if not tier then return v.cap and v.cap >= 300 and "nothing, that's as high as it goes" or nil end
    local name = tier.name .. " " .. v.prof
    if not tier.ready then
        if tier.wait then return name .. ", but " .. tier.wait end
        if (v.level or 0) < (tier.level or 0) then return string.format("%s, at level %d", name, tier.level) end
        return string.format("%s, at %s %d", name, v.prof, tier.skill)
    end
    local by = (v.who and ((" from " .. v.who) .. (v.where and (" in " .. v.where) or ""))) or ""
    if tier.how == "quest" then
        if not goal then return string.format("%s, from your quest%s", name, v.quest and (" " .. v.quest) or "") end
        return name .. ", a quest" .. by
    end
    local book = v.book or "its book"
    if tier.how == "book" then
        if goal and goal.useItem then return string.format("%s: read %s, it's in your bags", name, book) end
        return string.format("%s, a book (%s)%s", name, book, by)
    end
    return string.format("%s%s%s", name, by ~= "" and by or ", at a trainer", v.cost and (" for " .. v.cost) or "")
end

-- Before you craft: the tier after this cap can be learned already, so the points needn't stop there.
function CC.SoonLine(prof, cap, nextWords)
    return string.format("You can learn %s already. Until then %s stops at %d.", nextWords, prof, cap)
end

-- One run for the diagnostics.
function CC.Line(r)
    local s = string.format("%s %d x %s (%s, %s): %s %s -> %s, cap %s, limit %s; %d made", date("%m-%d %H:%M", r.at), r.n, tostring(r.recipe), tostring(r.by),
        r.skill and "for skill" or "not for skill" .. (r.why and ": " .. r.why or ""), tostring(r.prof), tostring(r.from), tostring(r.to), tostring(r.cap), tostring(r.limit), r.done)
    if r.least and r.least > 0 then s = s .. string.format("; %s", tostring(r.whom)) end
    if r.hit then s = s .. string.format("; the limit came at craft %d, %d made after it", r.hit, r.done - r.hit) end
    if r.stop then s = s .. "; Flow's stop: " .. r.stop .. (r.left and string.format(" (the game had %s to go, %s after)", tostring(r.left), tostring(r.leftAfter)) or "") end
    return s .. "; ended: " .. tostring(r.ended or "still going, or a reload came first") .. "; Flow " .. tostring(r.v)
end

-------------------------------------------------------------------------------
-- What's next, in the game
-------------------------------------------------------------------------------
-- The spot the step leads to: its nearest on your continent, else its first. me: where you are. -> the spot, its yards (nil: not on your continent)
function CC.SpotOf(points, me)
    local p = me or ns.nav:PlayerPos()
    local best, bestD
    for _, pt in ipairs(points or {}) do
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx and pt.map then cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y) end
        if p and p.wx and wx and cont == p.cont then
            local d = A.Dist(p.wx, p.wy, wx, wy)
            if not bestD or d < bestD then best, bestD = pt, d end
        end
    end
    return best or (points or {})[1], bestD
end
local function questTitle(tier)
    for _, q in ipairs(ns.quests.LogEntries() or {}) do
        for _, id in ipairs(tier.quests or {}) do if q.id == id then return q.title, id end end
    end
end
-- -> the words (nil: nothing to say), the tier
function CC.Next(prof)
    local SP = ns.skillPlan
    local rank, cap, unsure = A.Skill(prof)
    if not rank or unsure or not cap or cap == 0 then return nil, nil end
    local level = A.Safe(UnitLevel("player")) or 0
    local tier = SP.Tier(prof, rank, cap, level, SP.TierSeen(prof, cap))
    local id = table.concat({ cap, level, tostring(tier and tier.ready) }, ":")
    local kept = CC.nexts[prof]
    if kept and kept.id == id and GetTime() - kept.at < CC.NEXT then return kept.words, tier end
    local v = { prof = prof, cap = cap, level = level, tier = tier }
    if tier and tier.ready then
        v.goal = SP.TierGoal(prof, level)
        if tier.how == "quest" then v.quest, v.questId = questTitle(tier) end
        v.book = tier.book and SP.ItemName(tier.book) or nil
        if v.goal then
            local pt = not v.goal.useItem and CC.SpotOf(v.goal.points) or nil
            v.spot = pt
            v.who = pt and pt.npc or (v.goal.npcs or {})[1]
            v.where = pt and v.who and ns.craftFirst.TownAt(pt) or nil
            v.cost = tier.how == "trainer" and (v.goal.cost or 0) > 0 and ns.Money(v.goal.cost) or nil
        end
    end
    local words = CC.NextWords(v)
    CC.nexts[prof] = { id = id, at = GetTime(), words = words, v = v }
    return words, tier
end

-------------------------------------------------------------------------------
-- At the cap: how to go on, and the way there (26.53.196)
--
-- "First Aid is at 225 of 225": the Top Bar showed it orange, its window said nothing of how to go on, and the Flow Router's
-- "On your way" had Herbalism, Skinning and Fishing but not First Aid, since it lists what the zone has to gather.
-------------------------------------------------------------------------------
CC.GO = "Take me there"
CC.ON = "On your route"
CC.READY = 5      -- seconds the list of professions at their cap is kept
-- Something changed that the words go by: they're put together again.
function CC.Forget() wipe(CC.nexts) CC.ready = nil end
-- Pure: why a click can't take you there, or nil. w: { tier, goal, questId }; money: copper you have (nil: not known)
function CC.CantGo(w, money)
    local goal = w.goal
    if not w.tier.ready then return "It can't be learned yet." end
    if w.questId then return nil end
    if not goal then return "You've done its quest already." end
    if goal.blockedBy then return goal.blockedBy .. "." end
    if money and (goal.cost or 0) > money then return string.format("It costs %s, and you have %s.", ns.Money(goal.cost), ns.Money(money)) end
    return nil
end
-- A profession at its training cap with a rank after it, or nil: none, or the game doesn't say its level.
-- -> { prof, words ("Artisan First Aid, a quest from ... in ..."), ready = it can be learned now, goal = its step, spot = where,
--      questId, quest = it's in your log already, no = why a click can't take you there }
-- early: below its cap too, where the next rank can be learned from 25 points under it (ProfNear.lua).
function CC.Way(prof, early)
    local rank, cap, unsure = A.Skill(prof)
    if not rank or unsure or not cap or cap == 0 or rank < cap and not early then return nil end
    local words, tier = CC.Next(prof)
    if not (words and tier) then return nil end
    local v = CC.nexts[prof] and CC.nexts[prof].v or {}
    local w = { prof = prof, words = words, ready = tier.ready and true or false, tier = tier, goal = v.goal, spot = v.spot, questId = v.questId, quest = v.quest }
    w.no = CC.CantGo(w, GetMoney and A.Safe(GetMoney()) or nil)
    return w
end
-- Did you put it first already?
function CC.Leads(w)
    local top = ns.picks.Led()
    if not top then return false end
    if w.questId then return top.quest == w.questId end
    return w.goal ~= nil and top.key == w.goal.key
end
-- Its step goes to the top of your route, the way every "Do this first" does (Ctrl: only this); a quest for it that's
-- in your log goes there with its own steps. Professions mode goes on behind it. early: as in CC.Way. -> did it
function CC.Take(prof, early)
    local w = CC.Way(prof, early)
    if not w then return false end
    if w.no then ns:Print(string.format("%s. %s", w.words, w.no)) return false end
    local N = ns.nav
    if w.questId then
        N.CustomAdd(N.CtrlHeld(), function(only)
            if only then return ns.focus.AddQuest(w.questId, w.quest) end
            ns.focus.AddQuest(w.questId, w.quest)
            -- (On a custom route of lines it joined them at the end: first, as the click says.)
            if not N.addFirst then ns.picks.Lead({ quest = w.questId, alone = true, title = w.quest }) end
            ns:Print(N.AddedWords(w.quest))
        end, w.quest, true)
    else
        local step = w.goal
        for _, g in ipairs(N:Goals() or {}) do if g.key == step.key then step = g break end end
        if ns.db.nav.hidden and ns.db.nav.hidden[step.key] then N:Unhide(step.key) end   -- (skipped before: you want it now)
        N.CustomAdd(N.CtrlHeld(), N.StepAdder(step), step.text or step.title, true)
    end
    CC.ready = nil
    return true
end
-- The button's and the line's tooltip.
function CC.WayTip(w)
    local out = { "Next: " .. w.words .. "." }
    if w.no then out[2] = w.no
    elseif CC.Leads(w) then out[2] = "It's first on your route."
    else out[2] = ns.nav.CustomAddTip(nil, nil, ns.nav.CtrlHeld(), true) end
    return out
end
-- Was this profession's training asked for by a click? Then it's a step whatever your plan, ticks and professions mode say
-- (Nav/Goals.lua, SkillPlan.lua).
function CC.Asked(prof)
    local key = "train:" .. prof
    if ns.picks.Has({ key = key }) then return true end
    for _, line in ipairs(ns.focus.Custom() and ns.focus.Lines() or {}) do if line.key == key then return true end end
    return false
end
-- Pure but for asked: the professions whose training is a step: your plan's, and those asked for. plan isn't changed.
function CC.WithAsked(plan, mine, asked)
    local out, has
    for _, p in ipairs(mine) do
        if not p.other and (asked or CC.Asked)(p.name) then
            if not out then
                out, has = {}, {}
                for i, x in ipairs(plan) do out[i] = x; has[x.name] = true end
            end
            if not has[p.name] then out[#out + 1] = { name = p.name } end
        end
    end
    return out or plan
end
-- The professions at their cap whose next rank can be learned now and that have no tab of their own in the Flow Router (those that
-- gather do: ZoneGather.lua), but for the ones you said "Not now" to. -> { { prof, rank, max, kinds = {}, train, note } }
function CC.Ready()
    if ns.tests and ns.tests.running and not CC.testing then return {} end
    local r = CC.ready
    if r and GetTime() - r.at < CC.READY then return r.list end
    local list = {}
    for _, p in ipairs(A.Professions()) do
        if not p.other and not p.unsure and (p.max or 0) > 0 and p.rank >= p.max and not ns:Get("zoneGather", p.name)
            and ns.profChoice.Mine(p.name) ~= ns.profChoice.NOTNOW then
            local w = CC.Way(p.name)
            if w and w.ready then list[#list + 1] = { prof = p.name, rank = p.rank, max = p.max, kinds = {}, train = true, note = w.words } end
        end
    end
    CC.ready = { at = GetTime(), list = list }
    return list
end
-- The box on a profession's window with nothing in it to make: at its cap, that and no more. (One that crafts: CraftAim.lua CA.Past.)
function CC.Box(w, rank, cap)
    return { title = string.format("%s %d of %d", w.prof, rank, cap), sub = string.format("At your training cap (%d): more gives no points.", cap),
        lines = { "Next: " .. w.words .. "." } }
end
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "TRAINER_CLOSED" }) do ns:On(ev, CC.Forget) end

-- The line in the box before you craft for skill (nil: nothing to learn yet, or what's made ends below the cap).
function CC.SoonWords(prof, target)
    local rank, cap, unsure = A.Skill(prof)
    if not rank or unsure or not cap or cap == 0 or rank >= cap or (target and target < cap) then return nil end
    local words, tier = CC.Next(prof)
    return tier and tier.ready and words and CC.SoonLine(prof, cap, words) or nil
end

-------------------------------------------------------------------------------
-- Stopping a run
-------------------------------------------------------------------------------
local function build()
    local ok, _, b = pcall(GetBuildInfo)
    return ok and tostring(b) or "?"
end
local function call(name)
    local T = C_TradeSkillUI
    return T and type(T[name]) == "function" and T[name] or nil
end
-- May Flow's stop be counted on? Not with no such call here, or once it didn't do it in this build of the game.
function CC.CanStop()
    if not call("StopRecipeRepeat") then return false end
    local s = (store() or {}).stop
    return not (s and s.build == build() and s.state ~= "works")
end
function CC.Learn(state)
    local c = store()
    if not c or (c.stop and c.stop.state == state and c.stop.build == build()) then return end
    c.stop = { state = state, build = build(), at = time() }
    ns:Log("craft", "Flow's stop for a run of crafts: " .. state)
end
function CC.Left()
    local fn = call("GetRemainingRecasts")
    if not fn then return nil end
    local ok, n = ns.fallBack.Try("craft stop", fn)
    return ok and A.Safe(n) or nil
end
-- -> was it asked without an error?
function CC.Send()
    local fn = call("StopRecipeRepeat")
    if not fn then return false end
    return (ns.fallBack.Try("craft stop", fn))
end

local function onScreen(words)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(words, 0.25, 1, 0.25) end
    if SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01) end
end
function CC.Say(chat, screen)
    ns:Print((chat:gsub("^Flow: ", "")))
    onScreen(screen or chat)
end

local function stopRun(run)
    run.left = CC.Left()
    run.stop, CC.live.stopAt, CC.live.askedAt = "asked", run.done, GetTime()
    if not CC.Send() then
        run.stop = "error"
        CC.Learn("error")
        return false
    end
    run.leftAfter = CC.Left()
    return run.stop == "asked"   -- (not when the game blocked it there and then: CC.Blocked)
end
-- It didn't stop: you're asked to, once.
function CC.Failed(run, state)
    run.stop = state
    CC.Learn(state)
    if run.done < run.n and not CC.live.told then
        CC.live.told = true
        CC.Say(string.format("Flow couldn't stop the crafting. Take a step to stop it: more %s gives no points.", run.recipe))
    end
end
function CC.Blocked(what)
    if not tostring(what):find("StopRecipeRepeat", 1, true) then return false end
    CC.Learn("blocked")
    local run = CC.run
    if run and run.stop == "asked" then CC.Failed(run, "blocked") end
    return true
end
for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    ns:On(ev, function(_, what) CC.Blocked(what) end)
end

-------------------------------------------------------------------------------
-- A run Flow started
-------------------------------------------------------------------------------
local function redraw()
    ns.craftHint.PlanChanged()
    pcall(ns.craftBatch.Refresh, ns.craftBatch)
end

-- Your log's quests, and the route's steps, that want what it makes.
function CC.WantedNow(recipe, prof)
    local known = ns.recipes:Known(prof)
    local item = known and known[recipe] and known[recipe].item
    return CC.Wanted(recipe, item and A.ItemInfo(item) or recipe, ns.nav:Goals(), ns.quests.LogEntries())
end

-- Just before the craft is sent (CraftHint.lua H.Craft). info: { by = "Make" or "Flow Batch", prof, goal, asked, limit }
function CC.Begin(recipe, n, info)
    CC.Finish("another was started")
    CC.sending = true
    local rank, cap, unsure = A.Skill(info.prof)
    if not rank or unsure then return end
    local skill, why = CC.Purpose(info)
    local least, whom = 0, nil
    if skill then least, whom = CC.WantedNow(recipe, info.prof) end
    local aim = ns.craftAim.Has(info.prof) and ns.craftAim.Get(info.prof) or nil
    local limit = CC.Limit(cap, info.goal and info.by ~= "Flow Batch" and info.goal.target or nil, aim)
    CC.run = { at = time(), v = ns.Version and ns.Version() or nil, by = info.by, prof = info.prof, recipe = recipe, n = n, skill = skill, why = why,
        least = least, whom = whom, aim = aim, from = rank, to = rank, cap = cap, limit = limit, done = 0 }
    CC.live = { lastAt = GetTime() }
    CC.seen[info.prof] = rank
    if limit and rank >= limit then CC.run.hit = 0 end
    local c = store()
    if c then
        c.runs[#c.runs + 1] = CC.run
        while #c.runs > CC.KEEP do table.remove(c.runs, 1) end
    end
    CC.Wait(CC.run)
end
-- After it was sent. found: the window had the recipe.
function CC.Sent(found)
    CC.sending = nil
    if not found then CC.Finish("the window didn't have it") end
end
-- The game was told to craft (CraftBar.lua's hooks). Not by Flow's button: the run Flow started is over, and yours is yours.
function CC.Started()
    if not CC.sending then CC.Finish("you started another") end
end

-- Over, with why. Nothing made: it isn't kept.
function CC.Finish(why)
    local run = CC.run
    if not run then return end
    CC.run = nil
    run.ended = why
    -- (Ended by the stop: quietly, or as an interruption the moment it was asked.)
    local byStop = why == CC.QUIET or why == "interrupted" and GetTime() - (CC.live.askedAt or -100) < 1
    if run.stop == "asked" and byStop and run.done < run.n then
        run.stop = "worked"
        CC.Learn("works")
    end
    local c = store()
    if run.done == 0 and c then
        for i = #c.runs, 1, -1 do if c.runs[i] == run then table.remove(c.runs, i) end end
    else
        ns:Log("craft", CC.Line(run))
    end
    redraw()
end
CC.QUIET = "nothing more was made"
-- Nothing tells an add-on that a run is over: nothing made for a while is.
function CC.Wait(run)
    ns.perf.Later(CC.IDLE, function()
        if CC.run ~= run then return end
        if A.Casting() or GetTime() - CC.live.lastAt < CC.IDLE then CC.Wait(run) else CC.Finish(CC.QUIET) end
    end)
end

-- One was begun / made. (A craft's spell can have another name than its recipe: the first one begun says which.)
function CC.Casting(name)
    local run = CC.run
    if not (run and name) then return end
    CC.live.cast = CC.live.cast or name
    if name == run.recipe or name == CC.live.cast then CC.live.lastAt = GetTime() end
end
function CC.Made(name)
    local run, live = CC.run, CC.live
    if not (run and name and (name == run.recipe or name == live.cast)) then return end
    local now = GetTime()
    run.done, live.lastAt = run.done + 1, now
    if live.hitAt and now - live.hitAt < CC.SAME then   -- (the skill's news came before the cast that gave it)
        run.hit = run.done
        if live.stopAt then live.stopAt = run.done end
    elseif run.stop == "asked" and run.done - live.stopAt >= 2 then
        CC.Failed(run, "no")
    end
    if run.done >= run.n then ns.perf.Later(1, function() if CC.run == run then CC.Finish("all made") end end) end
end

-------------------------------------------------------------------------------
-- The skill rose
-------------------------------------------------------------------------------
-- The run's own limit. -> what Flow does about it (CC.Act), once
function CC.RunLimit()
    local run = CC.run
    local rank = run and A.Skill(run.prof)
    if not rank then return nil end
    run.to = rank
    if run.hit or not run.limit or rank < run.limit then return nil end
    run.hit, CC.live.hitAt = run.done, GetTime()
    local act = CC.Act(run, CC.CanStop())
    if act == "stop" and not stopRun(run) then act = "ask" end
    CC.live.told = act == "ask" or CC.live.told
    return act
end

-- A planned recipe was made just now (CraftHint.lua counts them).
function CC.Crafting() CC.craftAt = GetTime() end
function CC.Gained() CC.gainAt = GetTime() end

-- At the cap: once for each, whoever started the crafting. Below it, the skill the plan is for: as before (CraftAim.lua's words).
function CC.Look()
    local run = CC.run
    local act = CC.RunLimit()
    local now = GetTime()
    local targets = ns.skillPlan.lastTargets or {}
    for _, p in ipairs(A.Professions()) do
        local prof, rank, cap = p.name, p.rank, p.max
        local guide = ns:Get("profGuide", prof)
        local mine = run and run.prof == prof and run or nil
        if not p.unsure and not p.other and rank and (cap or 0) > 0 and (mine or guide and guide.kind == "craft") then
            local was, t = CC.seen[prof], targets[prof]
            local rose = was and rank > was and rank - was <= CC.GAIN and (mine or now - (CC.gainAt or -100) < CC.GAIN)
            local target = t and t.target and math.min(t.target, cap) or nil
            if rank >= cap and CC.announced[prof] ~= cap and (rose or mine and act) then
                CC.announced[prof] = cap
                CC.Say(CC.Words(prof, rank, mine and act or "say", CC.Next(prof), mine))
                redraw()
            elseif rank < cap and CC.announced[prof] ~= (target or mine and act and mine.limit) and
                (target and rank >= target and (mine or now - (CC.craftAt or -100) < CC.RECENT) or mine and act) then
                CC.announced[prof] = target or mine.limit
                local okV, v = pcall(ns.craftAim.View, prof, ns.recipes:Known(prof), ns.craftHint._itemName)
                local more = okV and type(v) == "table" and v.count or 0
                local msg = ns.craftAim.ReachedWords(prof, rank, ns.craftAim.Get(prof), more, mine and act)
                local onward = ns.craftHint.NextStop()
                CC.Say(msg .. (onward and ("  Next: " .. onward) or ""), msg)
            end
            -- (A cap just reached, before the game's word that the skill rose: looked at again with it.)
            if not (rank >= cap and was and was < cap and not rose and rank - was <= CC.GAIN) then CC.seen[prof] = rank end
        end
    end
end

local function spellName(id) return (A.SpellInfo(A.Safe(id) or 0)) end
ns:On("UNIT_SPELLCAST_START", function(unit, _, id) if unit == "player" and CC.run then CC.Casting(spellName(id)) end end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id) if unit == "player" and CC.run then CC.Made(spellName(id)) end end)
ns:On("UNIT_SPELLCAST_INTERRUPTED", function(unit) if unit == "player" and CC.run then CC.Finish("interrupted") end end)
ns:On("PLAYER_REGEN_DISABLED", function() CC.Finish("a fight started") end)
ns:On("SKILL_LINES_CHANGED", CC.Look)
ns:On("CHAT_MSG_SKILL", function() CC.Gained() CC.Look() ns.perf.Later(0.2, CC.Look) end)

-- The diagnostics (under "skills").
function CC.Lines()
    local c = store() or {}
    local s = c.stop
    local out = { string.format("crafting for skill: the game has a call to stop a run: %s; %s", call("StopRecipeRepeat") and "yes" or "no",
        s and string.format("it %s (build %s, %s)", s.state == "works" and "works" or "didn't: " .. tostring(s.state), tostring(s.build), date("%m-%d %H:%M", s.at))
        or "not tried yet") }
    for _, r in ipairs(c.runs or {}) do out[#out + 1] = "  " .. CC.Line(r) end
    if #out == 1 then out[2] = "  no run from Flow's Make buttons yet" end
    return out
end

ns:Register("testAside", "craft run", { of = function() return CC end, none = { "run", "live", "sending", "craftAt", "gainAt" }, empty = { "seen", "announced", "nexts" } })
ns:Register("testAside", "professions at their cap", { of = function() return CC end, none = { "ready", "testing" } })
ns:Register("testAside", "craft runs kept", { of = function() return ns.db and ns.db.crafting end, none = { "stop" }, empty = { "runs" } })
