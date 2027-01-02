-------------------------------------------------------------------------------
-- Flow - Nav/OnlyQuest.lua
-- "Only this quest" (26.53.125), and since 26.53.214 everything that says "only": a custom route that gives your own back.
--
-- "I don't have a way to say, look, all I want to do is this one. ... How do I clear everything and just go to this one?"
-- And once there was one: "If I say only this quest, it should toggle to custom route, and it's not happening. ... I don't
-- think we need only this quest [beside Ctrl + Set as my custom route] ... those can be combined into one."
--
-- So there's one thing, and it is your custom route: what you picked are its lines (Focus.lua, nav.focus), so every part of
-- Flow that asks what leads gets that answer. What this file adds is what waits behind it: your route as it was (an
-- earlier custom route, what you had put first, a skip, your waypoint, the party's route, a dungeon you hadn't ticked) is
-- put aside whole, and back the moment it ends. Your zones, ticks, Auto and professions mode are never written by it.
--   * "Only this quest": that quest's steps, the quests that must be done before it (not those that follow: "its quest
--     line" is for them), what those steps wait for, and the zeppelin or boat there. No errands, no other quests.
--     "Only its quest line", "Only this dungeon" and "Only go here" (a step with no quest) are the same of something else.
--   * Your pick counts as yours everywhere: a zone you haven't ticked, a level or an elite hold, a skipped step of it
--     don't take it off (ns.flowPlan.Wants, the "keys" of the mode).
--   * With nothing of it to do, it says what it waits for; your usual route never comes in its place by itself.
--   * It ends when it's done or dropped, when you press "x back" on the bar under the Flow Tracker, or when you ask for
--     another whole route (an order, Auto, professions mode).
--   * Another quest added while it's on joins it: a custom route of both, with the errands ticked for one. Still "x back".
--
-- Inside, it's a route mode (RouteMode.lua, `custom`: it is your custom route, not something in its place).
--
-- One entry, one wording, everywhere a quest is shown: OQ.Item. Other files: the steps' menus (StepMenu.lua), Flow Quest
-- Log's rows (QuestReview.lua), Flow Quest Line's button, Flow Planner's found quests (PlanView.lua V.Found), and the
-- game's own quest list (GameFocus.lua). Ctrl on anything that adds: Nav.lua N.CustomAdd -> OQ.Only.
--
-- ns.db.nav.only = { at, lines, sorter (your custom route and order as they were), first (the step that led before), pick
--   (what you had put first), way (your waypoint), hidden = { [step] = its skip }, party (you followed the party's route) }
-- A line of it also keeps: had (it was in your log, or on the route), miss, turned, ran (its dungeon wasn't ticked before),
--   long (that dungeon, set to its longer lead-in chains by this)
-------------------------------------------------------------------------------

local _, ns = ...
local OQ = {}
ns.onlyQuest = OQ

OQ.WORDS, OQ.HERE = "Only this quest", "Only go here"
OQ.BACK = "Back to my usual route"
OQ.WORD = "your custom route"
OQ.TIP = "Your custom route is this quest and nothing else: what must be done first for it, then it. Everything else waits, and is back when it's done or you press x back under the Flow Tracker."
OQ.HERE_TIP = "Your custom route is this and nothing else. Everything else waits, and is back when it's done or you press x back under the Flow Tracker."
OQ.BACK_TIP = "Your route as it was before: your ticks, your own custom route, what you put first."
OQ.BACK_SAID = " x back, under the Flow Tracker, brings your usual route back."
OQ.LOOKS = 2        -- gatherings in a row without it before it counts as done or dropped
OQ.gen = 0          -- gatherings it has cut, and changes of it

local function S() return ns.db and ns.db.nav and ns.db.nav.only or nil end
OQ.State = S
local function lines() return ns.focus.Lines() end

-- Is it on? (Not while a self-test runs, unless it's about this.)
function OQ.On()
    if not S() then return false end
    return not (ns.tests and ns.tests.running and not OQ.testing)
end
-- The one thing it's about, a line (Focus.lua); nil: it's off, or there's more than one.
function OQ.One()
    if not OQ.On() then return nil end
    local mine = lines()
    return #mine == 1 and mine[1] or nil
end
-- Is this quest alone the route? / is this step? / is it a quest the route is for now (it, or one that comes before it)?
function OQ.Is(id)
    local l = id ~= nil and OQ.One()
    return l and l.quest == id and l.alone == true or false
end
function OQ.IsStep(key)
    local l = key ~= nil and OQ.One()
    return l and not l.quest and l.key == key or false
end
function OQ.Wants(id) return OQ.On() and OQ.Sets().wanted[id] == true end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Is it over? s: the state (its misses are counted); inLog, done: what the game says; settled: the log is in (not right
-- after a load); looks: OQ.LOOKS -> "done" | "dropped", or nil; and whether to look again soon
function OQ.Over(s, inLog, done, settled, looks)
    if inLog then s.had, s.miss, s.turned = true, nil, nil return nil, false end
    local how = (done or s.turned) and "done" or s.had and "dropped" or nil
    if not how or not settled then return nil, false end
    s.miss = (s.miss or 0) + 1
    if s.miss < looks then return nil, true end
    return how, false
end

-- The one line said when it starts. o: { title, what (what to do first, in words), way, waits }
function OQ.Line(o)
    local out = "Custom route: only " .. tostring(o.title) .. "."
    if o.waits then out = out .. " It can't go on right now. " .. tostring(o.waits):gsub("%.%s*$", "") .. "."
    elseif o.what then out = out .. " First: " .. tostring(o.what):gsub("%.%s*$", "") .. "." .. (o.way and (" " .. tostring(o.way):gsub("%.%s*$", "") .. ".") or "") end
    return out
end

-- A step held only because it's hard for you: your pick, so it isn't. The rest of what holds a step stays. -> a step
OQ.HARD = "Hard for you at this level, alone. You picked it, so Flow doesn't hold it back."
function OQ.Released(g)
    if not (g.heldAt and g.blockedBy) then return g end
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    c.heldAt, c.heldWhy, c.heldWith, c.heldTo, c.blockedBy, c.blockedShort = nil, nil, nil, nil, nil, nil
    c.details = { OQ.HARD }
    for _, l in ipairs(g.details or {}) do if not tostring(l):find("Held off the route", 1, true) then c.details[#c.details + 1] = l end end
    return c
end

-------------------------------------------------------------------------------
-- Its quests and steps
-------------------------------------------------------------------------------
-- The quests of some lines: { quests = { [id] = true }, wanted (without the dungeon runs': those quests are the run's own
-- to pick up), ids (in order: what must be done first, then it), keys = { [step] = 1 } (steps picked on their own, a run's entrance) }
function OQ.SetsOf(mine)
    local o = { quests = {}, wanted = {}, ids = {}, keys = {} }
    for _, l in ipairs(mine) do
        local ok, ids = pcall(ns.focus.IdsOf, l)
        ids = ok and ids or l.quest and { l.quest } or {}
        for _, id in ipairs(ids) do
            if not o.quests[id] then o.quests[id] = true; o.ids[#o.ids + 1] = id end
            if l.quest then o.wanted[id] = true end
        end
        if l.dungeon then o.keys["dungeon:" .. tostring(l.dungeon)] = 1
        elseif l.key and not l.quest then o.keys[l.key] = 1 end
    end
    return o
end
local sets   -- read once a gathering
function OQ.Sets()
    if not (sets and sets.gen == OQ.gen) then
        sets = OQ.SetsOf(lines())
        sets.gen = OQ.gen
    end
    return sets
end
-- The keys of its steps among these, with what they wait for: { [key] = 1 }
function OQ.Keys(steps)
    local o, keys = OQ.Sets(), {}
    for _, g in ipairs(steps) do if ns.focus.Keeps(g, o.quests, o.keys) then keys[g.key] = 1 end end
    return next(keys) and ns.picks.WithDeps(keys, steps) or nil
end
function OQ.Has(key)
    if not OQ.On() then return false end
    local id, o = ns.focus.QuestOf(key), OQ.Sets()
    return o.keys[key] ~= nil or id ~= nil and o.quests[id] == true
end

-------------------------------------------------------------------------------
-- When none of it can be done (26.53.130)
-------------------------------------------------------------------------------
-- "and that should be the only thing it's telling me to go do. And I did that. And my plan of things to do looks almost
-- identical." The quest waited for cloth, and the usual route stood there without a word. So nothing else comes in its
-- place: a mix of the two is what wasn't noticed. One step stays on top (OQ.WAIT), on the arrow, the Flow Router and the
-- Flow Tracker alike, with what it waits for and what to do about it, at a place where there's one. Your usual route is one
-- press away (x back), and only your press brings it.
OQ.WAIT = "only:wait"
OQ.SETTLE = 8        -- seconds before "Flow has no step for it": a crossing is made from the first gathering's steps
OQ.BUY = "gather them, or buy them at the auction house"

-- Pure: the step all of it waits at: from a step of the first quest that has one (none: of the steps in `keys`), down what
-- each waits for. ids: the quests in order; held, skipped, along: the steps that aren't on the route, by why.
-- -> it, "held" | "skipped" | "along"
function OQ.Stuck(ids, held, skipped, along, keys)
    local by, how = {}, {}
    local all = { held or {}, skipped or {}, along or {} }
    for _, e in ipairs({ { along, "along" }, { held, "held" }, { skipped, "skipped" } }) do
        for _, g in ipairs(e[1] or {}) do by[g.key], how[g.key] = g, e[2] end
    end
    local root
    for _, id in ipairs(ids) do
        for _, e in ipairs(all) do
            for _, g in ipairs(e) do
                local of = ns.focus.QuestOf(g.key) == id
                for _, part in ipairs(g.parts or {}) do of = of or ns.focus.QuestOf(part.key) == id end
                -- (An objective before the hand-in, which only waits for it.)
                if of and (not root or (root.key:find(":done$") and not g.key:find(":done$"))) then root = g end
            end
        end
        if root then break end
    end
    for _, e in ipairs(keys and all or {}) do
        for _, g in ipairs(e) do if not root and keys[g.key] then root = g end end
    end
    local seen = {}
    while root and not seen[root.key] do
        seen[root.key] = true
        for _, dep in ipairs(root.deps or {}) do if by[dep] and not seen[dep] then root = by[dep] break end end
    end
    return root, root and how[root.key]
end

-- Pure: what it waits for, in one line; and "auction" when the auction house has it
function OQ.WaitWords(g, how)
    local text, why = tostring(g.text or g.title), tostring(g.blockedBy or "")
    if how == "skipped" then return "You skipped the step: " .. text .. " (" .. ns.nav.CLEAR_SKIP .. ")" end
    if how == "along" then return text .. ": from many mobs, so it comes while you fight where they are" end
    -- (Materials, CrateSteps.lua: "you have 9 of 40 Mageweave Cloth to spare, 25 more are for First Aid: gather them, ...")
    local have, need, rest = why:match("^you have (%d+) of (%d+) (.+)$")
    if have then
        local spare = rest:find(" to spare", 1, true)
        local item = rest:gsub(" to spare.*$", ""):gsub(" %(or one of.*$", ""):gsub(":.*$", "")
        return string.format("Needs %s %s, you have %s%s: %s", need, item, have, spare and " to spare" or "", OQ.BUY), "auction"
    end
    return "Waits: " .. text .. ": " .. why:gsub("%.%s*$", "")
end

-- Why there is no step at all, for the first of its quests still to do; with none, for its dungeon or the step itself.
-- (Asked again after a while, not at every gathering.)
local function noStep(ids)
    local row
    for _, r in ipairs(ns.questLine.Rows(ids)) do if r.state ~= "done" then row = r break end end
    if not row then
        for _, l in ipairs(lines()) do
            if l.dungeon then return "Waits: " .. ns.focus.DungeonWhy(l), nil end
            if l.key and not l.quest then return "Waits: Flow has no place to go for \"" .. tostring(l.title) .. "\" now", nil end
        end
        return "Waits: the game hasn't said yet that it's done", nil
    end
    if row.state ~= "todo" then return "Flow doesn't know where to go for " .. row.name .. ": your quest log says what it asks", nil end
    local OR = ns.offRoute
    local ok, r = pcall(function() return OR.Reason(OR.Facts(row.id, { fresh = true })) end)
    local pt = ns.dungeons.GiverPoint(row.id)
    return "Waits: " .. row.name .. " can't be picked up yet" .. (ok and r and r.words and (": " .. tostring(r.words):gsub("%.%s*$", "")) or ""), pt
end
local function near(kind)
    local ok, at = pcall(ns.services.NearestWay, ns.services, kind)
    return ok and at or nil
end

-- The step that says so, or nil: something of it can be done. shown: what's on the route, held: what isn't.
function OQ.WaitStep(shown, held)
    local N, s, o = ns.nav, S(), OQ.Sets()
    -- (Neither what you put first yourself nor an errand that rides along is something of it.)
    local mine, along = ns.picks.Keys(shown) or {}, OQ.errands or {}
    for _, g in ipairs(shown) do if not along[g.key] and (not mine[g.key] or OQ.Has(g.key)) then return nil end end
    local g, how = OQ.Stuck(o.ids, held, N.hiddenGoals, N.alongGoals, o.keys)
    local words, where, at
    if g then
        words, where = OQ.WaitWords(g, how)
        if where == "auction" then
            at = near("auction")
        elseif g.dungeon or tostring(g.blockedBy):find("^Inside ") then
            local ok, door = pcall(function() return ns.dungeons:EntranceFor(ns.dungeons.TopOfGoal(g), N:PlayerPos()) end)
            at = ok and door or nil
        end
    elseif time() - (s.at or 0) >= OQ.SETTLE then words, at = noStep(o.ids)
    else
        ns.perf.Later(OQ.SETTLE, function() if S() == s then N.RequestCollect("custom route: nothing to do for it") end end)
        return nil
    end
    -- Its place, when it's on this side of the sea; else it's said where you stand.
    local me, points = N:PlayerPos(), nil
    if at then
        local cont, wx, wy = N:ToWorld(at.map, at.x, at.y)
        if me and wx and cont == me.cont then points = { { map = at.map, x = at.x, y = at.y, cont = cont, wx = wx, wy = wy } } end
    elseif g and me and g.points and #g.points > 0 then
        for _, p in ipairs(g.points) do if p.cont == me.cont then points = points or {}; points[#points + 1] = p end end
    end
    local title = OQ.Names()
    local details = { "You chose only " .. title .. ", and nothing of it can be done right now. Your usual route waits: press x back under the Flow Tracker for it." }
    if g and g.blockedBy then details[#details + 1] = tostring(g.text or g.title) .. ": " .. tostring(g.blockedBy) end
    for _, l in ipairs(g and g.details or {}) do details[#details + 1] = l end
    if where == "auction" and at and points then details[#details + 1] = "The arrow goes to the nearest auctioneer: " .. tostring(at.name) .. "." end
    return { key = OQ.WAIT, kind = "collect", provider = "only", routeKind = "quests", title = title, text = words, weight = 1,
        points = points or {}, anywhere = points == nil or nil, details = details, waitsFor = g and g.key or nil, keeps = g and g.keeps or nil }
end
-- N:Collect's last word on the route (RouteMode.lua `last`).
function OQ.Last(shown, held)
    local s = S()
    local step = OQ.WaitStep(shown, held)
    OQ.wait = step
    if step then table.insert(shown, 1, step) end
    -- What was said at the click came from what was known then: said again when it turns out to wait, in the same window.
    local words = step and step.text or ""
    if OQ.told ~= words then
        local first = OQ.told == nil
        OQ.told = words
        if step then ns:Print(OQ.Names() .. " can't go on right now. " .. words .. "." .. OQ.BACK_SAID)
        elseif not first then ns:Print(OQ.Names() .. " can go on now.") end
        if OQ.after then ns.perf.Later(1, function() if S() == s and OQ.after then pcall(OQ.after, true) end end) end
    end
    return shown
end

-- What to do first for a line, from what Flow knows now, before anything is gathered again.
-- -> { id (the quest it's for), what, way, point, waits }
function OQ.First(line)
    local QL, N = ns.questLine, ns.nav
    local o, on = OQ.SetsOf({ line }), OQ.One() == line and OQ.told ~= nil
    if on and OQ.wait then return { what = OQ.wait.text, waits = OQ.wait.text } end
    local now
    for _, r in ipairs(QL.Rows(o.ids)) do if r.state ~= "done" then now = r break end end
    if not now then return {} end
    local out = { id = now.id }
    -- Its step: the one that can be done; none: the one that's held, with why.
    local step, held, there = nil, nil, {}
    local plan = {}
    for i, s in ipairs(N.plan or {}) do plan[i] = s.goal end
    if on and N.plan and N.plan[1] and not N.planDirty then step = plan[1] end   -- (the route has it already)
    local lists = { plan, N:Goals() or {}, N.blockedGoals or {}, N.allSteps or {} }
    for _, list in ipairs(lists) do for _, g in ipairs(list) do there[g.key] = true end end
    for _, list in ipairs(lists) do
        if step then break end
        for _, g in ipairs(list) do
            if ns.focus.QuestOf(g.key) == now.id then
                g = OQ.Released(g)
                local after = false
                for _, dep in ipairs(g.deps or {}) do after = after or there[dep] == true end
                if g.blockedBy then held = held or g elseif not after then step = step or g end
            end
        end
    end
    if not step and held then
        local g, how = OQ.Stuck({ now.id }, N.blockedGoals, N.hiddenGoals, N.alongGoals)
        out.what = held.text or held.title
        out.waits = OQ.WaitWords(g or held, how or "held")
        return out
    end
    local pt = step and N:Spot(step) or nil
    if not step and now.state == "todo" then pt = ns.dungeons.GiverPoint(now.id) end
    if step then out.what = step.text or step.title
    elseif now.state == "todo" then out.what = "pick up " .. now.name .. (now.giver and (" from " .. now.giver .. (now.zone and (", " .. now.zone) or "")) or "")
    else out.what = (now.state == "complete" and "hand in " or "finish ") .. now.name end
    local ok, way = pcall(QL.Way, pt, out.what)
    out.point, out.way = pt, ok and way or nil
    return out
end
-- The names of what's on it: "Triage", "Triage + Cooking trainer".
function OQ.Names()
    local names = {}
    for i, l in ipairs(lines()) do names[i] = tostring(l.title or "a step") end
    return table.concat(names, " + ")
end
-- What's first on it, or what it waits for, while it's one thing (nil: it's more, or off).
function OQ.Now()
    local l = OQ.One()
    if not l then return nil end
    local ok, f = pcall(OQ.First, l)
    f = ok and f or {}
    return OQ.Line({ title = l.title, what = f.what, way = f.way, waits = f.waits })
end
-- The same for the window it was clicked in (nil: it isn't this quest's).
function OQ.Said(id)
    if not OQ.Is(id) then return nil end
    return OQ.Now()
end

-------------------------------------------------------------------------------
-- On and off
-------------------------------------------------------------------------------
function OQ.Changed(why)
    ns:Log("nav", "custom route, your own waits: " .. why)
    OQ.gen = OQ.gen + 1
    local N = ns.nav
    N.ByHand()
    N.Unpin()
    ns.startUp.Need("route")
    pcall(ns.quests.ZonesPicked, ns.quests)
    pcall(ns.quests.MarkDirty, ns.quests)
    if ns.dungeons then ns.dungeons.dirty = true end
    N.RequestCollect("custom route: " .. why)
    -- (A crossing is made from the steps the last gathering left: this quest's are only known then.)
    ns.perf.Later(3, function() N.RequestCollect("custom route: the way there") end)
    ns.theme:UpdateRoute()
    if ns.profFocus then ns.profFocus.UpdateBar(); ns.profFocus.UpdateArrowLine() end
    ns.focus.UpdateBar()
    ns.routeMode.Update()
end

-- The step that leads now leads no longer: nothing holds it first. -> its key
local function letGo()
    local N, keys, first = ns.nav, {}, nil
    for _, s in ipairs(N.plan or {}) do
        if s.goal then first = first or s.goal.key; keys[s.goal.key] = true end
    end
    ns.picks.LetGo(keys)
    return first
end
-- The dungeons these lines ticked, or set to longer chains, as they were; not those `but` still has.
local function runsBack(mine, but)
    local D, has = ns.dungeons, {}
    for _, l in ipairs(but or {}) do if l.dungeon then has[l.dungeon] = true end end
    for _, l in ipairs(mine) do
        if l.dungeon and not has[l.dungeon] then
            if l.long then D:SetLong(l.long, false) end
            if l.ran and D:IsPrepared(l.dungeon) then D:Unprepare(l.dungeon, true) end
        end
    end
end
OQ.RunsBack = runsBack
local function forget()
    local F = ns.focus
    F.idle, F.stuck, F.empty = nil, nil, 0
    OQ.gen = OQ.gen + 1
end

-- Your custom route is what fill() puts on it and nothing else, and what was your route waits behind it. The one way in, for
-- "Only ..." and for Ctrl on anything that adds (Nav.lua N.CustomAdd). after: OQ.Item's.
-- -> its words, the line that says where to go first (said in chat too); nil: nothing was put on it, and all is as it was
function OQ.Only(fill, after)
    local nav, N, PK, F = ns.db.nav, ns.nav, ns.picks, ns.focus
    local P, W = ns.party, ns.waypoint
    local s, was, sorter = S(), lines(), nav.sorter
    local fresh, put = s == nil, PK.Away()   -- (from one to another: what comes back is what was there before the first)
    if fresh then s = { lines = was, sorter = sorter, pick = put } end
    nav.only, nav.focus, nav.sorter = s, {}, "custom"
    forget()
    local first, adding = N.addFirst, N.addingCustom
    N.addFirst, N.addingCustom, OQ.filling = nil, true, true
    local ok, err = pcall(fill)
    N.addFirst, N.addingCustom, OQ.filling = first, adding, nil
    if not ok or not lines()[1] then
        nav.focus, nav.sorter = was, sorter
        if fresh then nav.only = nil end
        PK.Back(put)
        forget()
        F.UpdateBar()
        if not ok then error(err, 0) end
        return nil
    end
    s.at = time()
    if not fresh then
        -- (The same dungeon again: what it changed is still to be put back.)
        for _, l in ipairs(lines()) do for _, w in ipairs(was) do
            if l.dungeon and l.dungeon == w.dungeon then l.ran, l.long = l.ran or w.ran, l.long or w.long end
        end end
        runsBack(was, lines())
    end
    if fresh and P and P:Following() then s.party = true; P:SetFollowing(false) end
    local led = letGo()
    s.first = s.first or led
    local way = W:Get()
    if way then s.way = way; W:Clear() end   -- (the arrow goes to the quest, not to a spot from before)
    OQ.wait, OQ.told, OQ.after = nil, nil, after
    forget()
    F.Sets()   -- (names each line)
    local hidden = nav.hidden or {}
    for key, skip in pairs(hidden) do if OQ.Has(key) then s.hidden = s.hidden or {}; s.hidden[key] = skip end end
    for key in pairs(s.hidden or {}) do hidden[key] = nil end
    local title = OQ.Names()
    F.Note("only " .. title)
    OQ.Changed("only " .. title)
    local line = OQ.Now() or OQ.Line({ title = title })
    ns:Print(line .. OQ.BACK_SAID)
    return title, line
end
-- Only this quest. -> its title, the line
function OQ.Start(id, title, after)
    if type(id) ~= "number" then return nil end
    if OQ.Is(id) then
        local line = OQ.Now()
        ns:Print(line .. OQ.BACK_SAID)
        return OQ.Names(), line
    end
    return OQ.Only(function() return ns.focus.AddQuest(id, title) end, after)
end

-- Its end. how: "back" (you pressed it, or took its last line out), "done", "dropped", "other" (another whole route was asked for: nothing is said)
OQ.ENDS = { back = "Your usual route is back.", done = "%s is done. Your usual route is back.", dropped = "%s left your quest log. Your usual route is back." }
function OQ.Stop(how)
    local s, nav, mine = S(), ns.db.nav, lines()
    if not s then return false end
    how = how or "back"
    local title = OQ.Names()
    letGo()
    ns.picks.Away()        -- (what was put before this quest goes with it)
    nav.only, nav.hidden = nil, nav.hidden or {}
    nav.focus, nav.sorter = s.lines or {}, s.sorter
    if not nav.focus[1] and ns.focus.Custom() then nav.sorter = ns.xpValue:Base() end
    forget()
    OQ.wait, OQ.told, OQ.after, OQ.errands = nil, nil, nil, nil
    runsBack(mine, nav.focus)
    ns.picks.Back(s.pick)
    for key, skip in pairs(s.hidden or {}) do if nav.hidden[key] == nil then nav.hidden[key] = skip end end
    if s.first and how ~= "other" then ns.nav.keepBack = { key = s.first } end   -- (the step that led before is weighed first again)
    if s.party and ns.party and how ~= "other" then ns.party:SetFollowing(true) end
    if s.way and how == "back" then ns.waypoint:Set(s.way.map, s.way.x, s.way.y, s.way.note) end
    ns.focus.Note("only " .. title .. ": over (" .. how .. ")")
    if OQ.ENDS[how] then ns:Print(string.format(OQ.ENDS[how], title)) end
    OQ.Changed("off: " .. how)
    return true
end
function OQ.Toggle(id, title, after)
    if OQ.Is(id) then return OQ.Stop("back") end
    return OQ.Start(id, title, after)
end
-- Your custom route as it is now, to have it again after it was changed or ended by hand (Flow Planner's undo) -> fn(), or nil: it's off
function OQ.Keep()
    local s = S()
    if not s then return nil end
    local kept = {}
    for i, l in ipairs(lines()) do kept[i] = l end
    local function put() for i, l in ipairs(kept) do lines()[i] = l end end
    return function()
        if S() ~= s then return OQ.Only(put) end
        ns.db.nav.focus = {}
        put()
        OQ.Changed("put back")
    end
end

-- The entry, everywhere: its words, its tip, its click. after(again): what the window it's in does then, to say OQ.Said;
-- again: a moment later, when the route is worked out and what it waits for is known.
local function item(on, words, tip, start, after)
    return { text = on and OQ.BACK or words, tip = on and OQ.BACK_TIP or tip, only = true,
        func = function()
            if on and OQ.On() then OQ.Stop("back") else start() end
            if after then after() end
        end }
end
function OQ.Item(id, title, after)
    if type(id) ~= "number" then return nil end
    return item(OQ.Is(id), OQ.WORDS, OQ.TIP, function() OQ.Start(id, title, after) end, after)
end
-- The same for a step: its quest, or with none (a trainer, a repair) that step.
function OQ.StepItem(g, after)
    local id = ns.takeStep.About(g)
    if id then return OQ.Item(id, nil, after) end
    return item(OQ.IsStep(g.key), OQ.HERE, OQ.HERE_TIP, function() OQ.Only(function() return ns.focus.AddStep(g) end, after) end, after)
end

-------------------------------------------------------------------------------
-- The route mode
-------------------------------------------------------------------------------
-- Is a line over? o: { inLog, settled, here = { [key] = true } } -> how it ended (OQ.ENDS), or nil; whether to look again soon
local function over(l, o)
    local F, Q, D = ns.focus, ns.quests, ns.dungeons
    if l.quest and l.alone then return OQ.Over(l, o.inLog[l.quest] == true, Q:IsCompleted(l.quest) and true or false, o.settled, OQ.LOOKS) end
    if l.dungeon and not D:IsPrepared(l.dungeon) then return "back" end   -- (been in and out of it, or you unticked it)
    if l.quest or l.dungeon then
        local ids = F.IdsOf(l)
        if not ids or not (Q.Source and Q:Source()) or F.EmptyRunStays(l, #ids, D) then return nil end
        local left = false
        for _, id in ipairs(ids) do left = left or o.inLog[id] == true or not Q:IsCompleted(id) end
        return OQ.Over(l, left, not left, o.settled, OQ.LOOKS)
    end
    -- (A step: done once it was there and is gone.)
    return OQ.Over(l, o.here[l.key] == true, l.had == true, o.settled, OQ.LOOKS)
end

function OQ.Filter(list)
    OQ.all = list
    OQ.gen = OQ.gen + 1
    local s, F, N = S(), ns.focus, ns.nav
    local mine = lines()
    local o = { inLog = ns.quests:LogIds(), settled = GetTime() - (N.loadedAt or 0) > ns.picks.LOAD_WAIT, here = {} }
    for _, g in ipairs(list) do o.here[g.key] = true; if g.inGroup then o.here[g.inGroup] = true end end
    local ended, again = mine[1] == nil and "back" or nil, false
    for i = #mine, 1, -1 do
        local how, soon = over(mine[i], o)
        again = again or soon
        if how and #mine == 1 then ended = how
        elseif how then
            local l = table.remove(mine, i)
            OQ.gen = OQ.gen + 1
            runsBack({ l }, s.lines)
            ns:Print("Custom route: " .. tostring(l.title or "a step") .. " is done.")
            F.Note("a line left: " .. tostring(l.title))
        end
    end
    if ended then ns.perf.Later(0.1, function() if S() == s then OQ.Stop(ended) end end)
    elseif again then ns.perf.Later(1, function() N.RequestCollect("is your custom route done?") end) end
    F.Sets()
    local out, o2 = {}, OQ.Sets()
    for _, g in ipairs(F.FilterBy(list, o2.quests, OQ.Keys(list))) do out[#out + 1] = OQ.Released(g) end
    F.AddNext(out, mine, o2.quests)
    F.AddWays(out, list, mine, true)
    -- (One thing is the whole route, and nothing else. Of several, and for a dungeon, the errands ticked for a custom route ride along.)
    OQ.errands = (#mine > 1 or F.DungeonsOnly()) and F.AddErrands(out, list) or nil
    OQ.kept, OQ.of = #out, #list
    return out
end

-- A step you pick joins it, and goes first. (A zeppelin or boat is picked for what's across the sea: that's on it already.)
function OQ.TakePick(nav, key)
    if key == nil then
        if not ns.picks.Undo("a pick cleared") then nav.planDirty = true; nav.RequestCollect("a pick cleared") end
    else
        local text
        for _, g in ipairs(nav:Goals() or {}) do if g.key == key then text = g.text or g.title break end end
        if not (key:find("^cross:") or key:find("^tour:")) then ns.focus.AddKey(key, text) end
        ns.picks.Lead({ key = key, title = text })
    end
    return true
end

function OQ.Empty() return "Looking for the way to " .. OQ.Names() .. "..." end

ns:Register("routeMode", "only", {
    order = 5, custom = true, word = OQ.WORD, on = OQ.On, filter = OQ.Filter, pick = OQ.TakePick,
    -- (An errand that rides along isn't your pick.)
    whole = function(g) return g == nil or not (OQ.errands and OQ.errands[g.key]) end,
    keys = function(steps) return OQ.Keys(steps) end, keeps = function(g) return OQ.Has(g.key) end,
    aside = function() if type(OQ.all) == "table" then return OQ.all, "only " .. OQ.Names() end end,
    asideBy = function(words) if words == "only " .. OQ.Names() then return OQ.WORD .. " (" .. words .. ")", "press x back under the Flow Tracker" end end,
    title = function() return ns.focus.StateText() end, empty = OQ.Empty, last = OQ.Last,
    why = function(g) if g.key == OQ.WAIT or OQ.Has(g.key) then return "On your custom route: only " .. OQ.Names() .. "." end end,
    refuses = function() return "your custom route is only " .. OQ.Names() .. " now" end,
    stop = function() return OQ.Stop("other") end,
})

-- Anything else that takes the whole route ends it: what you asked for last leads.
local function endsIt(tbl, fn)
    local was = tbl and tbl[fn]
    if type(was) ~= "function" then return end
    tbl[fn] = function(...)
        if OQ.On() then OQ.Stop("other") end
        return was(...)
    end
end
for _, e in ipairs({ { ns.focusMode, "Start" }, { ns.profFocus, "Start" } }) do endsIt(e[1], e[2]) end
-- A quest you want by name is one to pick up and keep, wherever it is and however hard (Flow Planner's own question, asked
-- by the quest data, the log's room and the lean log).
local wanted = ns.flowPlan.Wants
function ns.flowPlan.Wants(id) return OQ.Wants(id) or wanted(id) end

ns:On("QUEST_TURNED_IN", function(id)
    id = ns.api.Safe(id)
    for _, l in ipairs(S() and lines() or {}) do if l.quest == id and l.alone then l.turned = true end end
end)
ns:PerCharacter("nav.only")
ns:Register("testAside", "only this quest", { of = function() return ns.db and ns.db.nav end, none = { "only" } })
ns:Register("testAside", "only this quest: its steps", { of = function() return OQ end, none = { "testing", "all", "wait", "told", "after", "errands", "filling" } })

-- Saved before 26.53.214 it was one quest beside a custom route that was never touched: { id, title, had }. Now that one waits behind it.
function OQ.Carry(nav)
    local s = nav.only
    if type(s) ~= "table" then nav.only = nil return end
    if s.id then
        s.lines, s.sorter = nav.focus or {}, nav.sorter
        nav.focus = { { quest = s.id, alone = true, title = s.title, had = s.had } }
        s.id, s.title, s.had, s.miss, s.turned = nil, nil, nil, nil, nil
    end
    -- (The order is the account's: another character may have been on since.)
    if nav.focus and nav.focus[1] then nav.sorter = "custom" end
end
ns:OnLoad(function(saved) if saved.nav.only ~= nil then OQ.Carry(saved.nav) end end)

function OQ.Lines()
    local s = S()
    if not s then return { "a custom route with your own waiting behind it: no" } end
    local o = OQ.Sets()
    local out = { string.format("custom route: only %s, since %s; its quests: %s; the last gathering kept %d of %d step(s)", OQ.Names(),
        date("%m-%d %H:%M", s.at or 0), table.concat(o.ids, ", "), OQ.kept or 0, OQ.of or 0) }
    out[#out + 1] = string.format("  behind it: %d line(s), the order %s, %d put first%s", #(s.lines or {}), tostring(s.sorter), s.pick and #s.pick or 0, s.party and ", the party's route" or "")
    out[#out + 1] = "  " .. tostring(OQ.Now() or "")
    return out
end
