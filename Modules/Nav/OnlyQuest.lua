-------------------------------------------------------------------------------
-- Flow - Nav/OnlyQuest.lua
-- "Only this quest" (26.53.125): one quest is your whole route, until it's done or you press back.
--
-- "I don't have a way to say, look, all I want to do is this one. ... How do I clear everything and just go to this one?"
-- Ctrl + "Set what's left as my custom route" on Flow Quest Line did something like it, and nobody found it; it also
-- brought the quests that follow, and with an errand or two and the usual route showing whenever none of it could be
-- done, "my plan of things to do looks almost identical".
--
-- So it's a route mode (RouteMode.lua): your zones, dungeon runs, custom route, what you put first, Flow Plan, Focus and
-- professions mode are never written by it. They wait, and are back as they were the moment it ends.
--   * On the route: that quest's steps, the quests that must be done before it (not those that follow: "Add its quest
--     line" is for them), what those steps wait for, and the zeppelin or boat there. No errands, no other quests.
--   * Your pick counts as yours everywhere: a zone you haven't ticked, a level or an elite hold, a skipped step of it
--     don't take it off (ns.flowPlan.Wants, the "keys" of the mode).
--   * It ends when the quest is handed in or dropped, when you press "x back" on the bar under the Flow Tracker, or when
--     you ask for another whole route (Ctrl + Set as my custom route, Flow Plan, Focus, professions mode).
--
-- One entry, one wording, everywhere a quest is shown: OQ.Item. Other files: the steps' menus (StepMenu.lua), Flow Quest
-- Log's rows (QuestReview.lua), Flow Quest Line's button, Flow Plan's found quests (PlanView.lua V.Found), and the
-- game's own quest list (GameFocus.lua).
--
-- ns.db.nav.only = { id, title, at, first (the step that led before), pick (what you had put first), way (your waypoint),
--   hidden = { [step] = its skip }, party (you followed the party's route), had (it has been in your log), miss, turned }
-------------------------------------------------------------------------------

local _, ns = ...
local OQ = {}
ns.onlyQuest = OQ

OQ.WORDS = "Only this quest"
OQ.BACK = "Back to my usual route"
OQ.WORD = "the one quest you picked"
OQ.TIP = "This quest is your whole route: what must be done first for it, then it. Everything else waits as it is, and is back when it's done or you press x back under the Flow Tracker."
OQ.BACK_TIP = "Your route as it was before: your custom route, what you put first, Flow Plan."
OQ.LOOKS = 2        -- gatherings in a row without it before it counts as done or dropped
OQ.gen = 0          -- gatherings it has cut

local function S() return ns.db and ns.db.nav and ns.db.nav.only or nil end
OQ.State = S

-- Is it on? (Not while a self-test runs, unless it's about this.)
function OQ.On()
    if not S() then return false end
    return not (ns.tests and ns.tests.running and not OQ.testing)
end
-- Is this the quest? / Is it one the route is for now (it, or one that comes before it)?
function OQ.Is(id) local s = S() return id ~= nil and OQ.On() and s.id == id end
function OQ.Wants(id) return OQ.On() and OQ.Quests()[id] == true end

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
    local out = tostring(o.title) .. " is your whole route now."
    if o.waits then out = out .. " It waits: " .. tostring(o.waits):gsub("%.%s*$", "") .. "."
    elseif o.what then out = out .. " First: " .. tostring(o.what):gsub("%.%s*$", "") .. "." .. (o.way and (" " .. tostring(o.way):gsub("%.%s*$", "") .. ".") or "") end
    return out
end

-- A step held only because it's hard for you: your pick, so it isn't. The rest of what holds a step stays. -> a step
OQ.HARD = "Hard for you at this level, alone. You picked it, so Flow doesn't hold it back."
function OQ.Released(g)
    if not (g.heldAt and g.blockedBy) then return g end
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    c.heldAt, c.heldWhy, c.heldWith, c.blockedBy, c.blockedShort = nil, nil, nil, nil, nil
    c.details = { OQ.HARD }
    for _, l in ipairs(g.details or {}) do if not tostring(l):find("Held off the route", 1, true) then c.details[#c.details + 1] = l end end
    return c
end

-------------------------------------------------------------------------------
-- Its quests and steps
-------------------------------------------------------------------------------
local function lineOf(id, title) return { quest = id, alone = true, title = title } end
OQ.Entry = lineOf

local sets = {}   -- the quests of the one it's on: read once a gathering
-- -> { [quest] = true }, the same in order: what must be done first, then it
function OQ.Quests(id)
    id = id or (S() and S().id)
    if not id then return {}, {} end
    if sets.id == id and sets.gen == OQ.gen then return sets.set, sets.ids end
    local ok, ids = pcall(ns.focus.IdsOf, lineOf(id))
    ids = ok and ids or { id }
    local set = {}
    for _, x in ipairs(ids) do set[x] = true end
    sets = { id = id, gen = OQ.gen, set = set, ids = ids }
    return set, ids
end
-- The keys of its steps among these, with what they wait for: { [key] = 1 }
function OQ.Keys(steps, quests)
    quests = quests or OQ.Quests()
    local keys = {}
    for _, g in ipairs(steps) do if ns.focus.Keeps(g, quests, nil) then keys[g.key] = 1 end end
    return next(keys) and ns.picks.WithDeps(keys, steps) or nil
end
function OQ.Has(key) local id = ns.focus.QuestOf(key) return id ~= nil and OQ.Wants(id) end

local function name(id)
    local src = ns.quests.Source and ns.quests:Source()
    local ok, q = pcall(function() return src and src.get and src.get(id) end)
    if ok and q and q.name then return q.name end
    for _, e in ipairs(ns.quests.LogEntries() or {}) do if e.id == id and e.title then return e.title end end
    return "quest " .. tostring(id)
end
OQ.NameOf = name

-- What to do first for a quest, from what Flow knows now, before anything is gathered again.
-- -> { id (the quest it's for), what, way, point, waits }
function OQ.First(id)
    local QL = ns.questLine
    local _, ids = OQ.Quests(id)
    local now
    for _, r in ipairs(QL.Rows(ids)) do if r.state ~= "done" then now = r break end end
    if not now then return {} end
    local out = { id = now.id }
    -- Its step: the one that can be done; none: the one that's held, with why.
    local N, step, held, there = ns.nav, nil, nil, {}
    local plan = {}
    for i, s in ipairs(N.plan or {}) do plan[i] = s.goal end
    local lists = { plan, N:Goals() or {}, N.blockedGoals or {}, N.allSteps or {} }
    for _, list in ipairs(lists) do for _, g in ipairs(list) do there[g.key] = true end end
    for _, list in ipairs(lists) do
        for _, g in ipairs(list) do
            if ns.focus.QuestOf(g.key) == now.id then
                g = OQ.Released(g)
                local after = false
                for _, dep in ipairs(g.deps or {}) do after = after or there[dep] == true end
                if g.blockedBy then held = held or g elseif not after then step = step or g end
            end
        end
        if step then break end
    end
    if not step and held then out.what, out.waits = held.text or held.title, tostring(held.text or held.title) .. ": " .. tostring(held.blockedBy) return out end
    local pt = step and N:Spot(step) or nil
    if not step and now.state == "todo" then pt = ns.dungeons.GiverPoint(now.id) end
    if step then out.what = step.text or step.title
    elseif now.state == "todo" then out.what = "pick up " .. now.name .. (now.giver and (" from " .. now.giver .. (now.zone and (", " .. now.zone) or "")) or "")
    else out.what = (now.state == "complete" and "hand in " or "finish ") .. now.name end
    local ok, way = pcall(QL.Way, pt, out.what)
    out.point, out.way = pt, ok and way or nil
    return out
end
-- The line for the window it was clicked in, while it's on (nil: it isn't this quest's).
function OQ.Said(id)
    if not OQ.Is(id) then return nil end
    local s, ok, f = S(), pcall(OQ.First, id)
    f = ok and f or {}
    return OQ.Line({ title = s.title, what = f.what, way = f.way, waits = f.waits })
end

-------------------------------------------------------------------------------
-- On and off
-------------------------------------------------------------------------------
function OQ.Changed(why)
    ns:Log("nav", "only this quest: " .. why)
    OQ.gen = OQ.gen + 1
    local N = ns.nav
    N.ByHand()
    N.Unpin()
    ns.startUp.Need("route")
    pcall(ns.quests.ZonesPicked, ns.quests)
    pcall(ns.quests.MarkDirty, ns.quests)
    if ns.dungeons then ns.dungeons.dirty = true end
    N.RequestCollect("only this quest: " .. why)
    -- (A crossing is made from the steps the last gathering left: this quest's are only known then.)
    ns.perf.Later(3, function() N.RequestCollect("only this quest: the way there") end)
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

-- Only this quest. -> its title, the line that says where to go first (said in chat too)
function OQ.Start(id, title)
    if type(id) ~= "number" then return nil end
    title = title or name(id)
    local was, nav = S(), ns.db.nav
    if not (was and was.id == id) then
        local P, W = ns.party, ns.waypoint
        local s = { id = id, title = title, at = time() }
        if was then   -- (from one to another: what comes back is what was there before the first)
            s.first, s.pick, s.way, s.hidden, s.party = was.first, was.pick, was.way, was.hidden, was.party
        else
            if P and P:Following() then s.party = true; P:SetFollowing(false) end
            s.pick = ns.picks.Away()
        end
        local first = letGo()
        s.first = s.first or first
        local way = W:Get()
        if way then s.way = way; W:Clear() end   -- (the arrow goes to the quest, not to a spot from before)
        nav.only = s
        OQ.gen = OQ.gen + 1
        for key, skip in pairs(nav.hidden or {}) do
            if OQ.Quests()[ns.focus.QuestOf(key) or 0] then s.hidden = s.hidden or {}; s.hidden[key] = skip end
        end
        for key in pairs(s.hidden or {}) do nav.hidden[key] = nil end
        OQ.Changed("on: " .. tostring(title) .. " (" .. id .. ")")
    end
    local line = OQ.Said(id) or OQ.Line({ title = title })
    ns:Print(line .. " x back, under the Flow Tracker, brings your usual route back.")
    return title, line
end

-- Its end. how: "back" (you pressed it), "done", "dropped", "other" (another whole route was asked for: nothing is said, and
-- what you had put first stays away when that one clears it: noPicks)
OQ.ENDS = { back = "Your usual route is back.", done = "%s is done. Your usual route is back.", dropped = "%s left your quest log. Your usual route is back." }
function OQ.Stop(how, noPicks)
    local s, nav = S(), ns.db.nav
    if not s then return false end
    how = how or "back"
    letGo()
    ns.picks.Away()        -- (what was put before this quest goes with it)
    nav.only, nav.hidden = nil, nav.hidden or {}
    if not noPicks then ns.picks.Back(s.pick) end
    for key, skip in pairs(s.hidden or {}) do if nav.hidden[key] == nil then nav.hidden[key] = skip end end
    if s.first and how ~= "other" then ns.nav.keepBack = { key = s.first } end   -- (the step that led before is weighed first again)
    if s.party and ns.party and how ~= "other" then ns.party:SetFollowing(true) end
    if s.way and how == "back" then ns.waypoint:Set(s.way.map, s.way.x, s.way.y, s.way.note) end
    if OQ.ENDS[how] then ns:Print(string.format(OQ.ENDS[how], tostring(s.title))) end
    OQ.Changed("off: " .. how)
    return true
end
function OQ.Toggle(id, title)
    if OQ.Is(id) then return OQ.Stop("back") end
    return OQ.Start(id, title)
end

-- The entry, everywhere: its words, its tip, its click. after(on): what the window it's in does then.
function OQ.Item(id, title, after)
    if type(id) ~= "number" then return nil end
    local on = OQ.Is(id)
    return { text = on and OQ.BACK or OQ.WORDS, tip = on and OQ.BACK_TIP or OQ.TIP, only = true,
        func = function()
            OQ.Toggle(id, title)
            if after then after() end
        end }
end

-------------------------------------------------------------------------------
-- The route mode
-------------------------------------------------------------------------------
function OQ.Filter(list)
    OQ.all = list
    OQ.gen = OQ.gen + 1
    local s, F, N = S(), ns.focus, ns.nav
    local quests = OQ.Quests()
    local inLog = ns.quests:LogIds()[s.id] == true
    local over, again = OQ.Over(s, inLog, ns.quests:IsCompleted(s.id) and true or false,
        GetTime() - (N.loadedAt or 0) > ns.picks.LOAD_WAIT, OQ.LOOKS)
    if over then ns.perf.Later(0.1, function() if S() == s then OQ.Stop(over) end end)
    elseif again then ns.perf.Later(1, function() N.RequestCollect("is the one quest done?") end) end
    local out = {}
    for _, g in ipairs(F.FilterBy(list, quests, OQ.Keys(list, quests))) do out[#out + 1] = OQ.Released(g) end
    F.AddNext(out, { lineOf(s.id, s.title) }, quests)
    OQ.kept, OQ.of = #out, #list
    return out
end

-- A step you pick goes before it; Ctrl + "Set as my custom route" makes that the whole route instead.
function OQ.TakePick(nav, key, toCustom)
    if key and toCustom then OQ.Stop("other", true) return false end
    if key == nil then
        if not ns.picks.Undo("a pick cleared") then nav.planDirty = true; nav.RequestCollect("a pick cleared") end
    else ns.picks.Lead({ key = key }) end
    return true
end

function OQ.Title() return "Only: " .. tostring(S().title) end
function OQ.Empty()
    local ok, f = pcall(OQ.First, S().id)
    f = ok and f or {}
    if f.waits then return tostring(S().title) .. " waits: " .. f.waits end
    return "Looking for the way to " .. tostring(S().title) .. "..."
end
function OQ.Tip()
    local s = S()
    if not s then return { OQ.WORDS } end
    return { OQ.Title(), OQ.Said(s.id), "Click: your usual route is back as it was. Right-click: more." }
end
function OQ.MenuItems()
    local s = S()
    if not s then return {} end
    return { { title = true, text = OQ.Title() }, OQ.Item(s.id),
        { text = "Its quest line (Flow Quest Line)", func = function() ns.questLine:Show(s.id) end } }
end

ns:Register("routeMode", "only", {
    order = 5, word = OQ.WORD, on = OQ.On, whole = true, filter = OQ.Filter, pick = OQ.TakePick,
    keys = function(steps) return OQ.Keys(steps) end, keeps = function(g) return OQ.Has(g.key) end,
    aside = function() if type(OQ.all) == "table" then return OQ.all, OQ.WORD end end,
    asideBy = function(words) if words == OQ.WORD then return OQ.WORD, "press x back under the Flow Tracker" end end,
    title = OQ.Title, empty = OQ.Empty,
    why = function(g) if OQ.Has(g.key) then return "You chose it: only this quest." end end,
    refuses = function() return "your route is only " .. tostring(S().title) .. " now" end,
    choice = function() return "only" .. tostring(S().id) end,
    customAdded = function() OQ.Stop("other", true) end,
    menu = OQ.MenuItems, tip = OQ.Tip,
    back = { words = "|cffff8080x back|r", func = function() return OQ.Stop("back") end },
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
for _, e in ipairs({ { ns.planRoute, "Start" }, { ns.planRoute, "GoOn" }, { ns.focusMode, "Start" }, { ns.profFocus, "Start" }, { ns.focus, "OnlyStep" } }) do endsIt(e[1], e[2]) end
-- A quest you want by name is one to pick up and keep, wherever it is and however hard (Flow Plan's own question, asked
-- by the quest data, the log's room and the lean log).
local wanted = ns.flowPlan.Wants
function ns.flowPlan.Wants(id) return OQ.Wants(id) or wanted(id) end

ns:On("QUEST_TURNED_IN", function(id)
    local s = S()
    if s and ns.api.Safe(id) == s.id then s.turned = true end
end)
ns:PerCharacter("nav.only")
ns:Register("testAside", "only this quest", { of = function() return ns.db and ns.db.nav end, none = { "only" } })
ns:Register("testAside", "only this quest: its steps", { of = function() return OQ end, none = { "testing", "all" } })

function OQ.Lines()
    local s = S()
    if not s then return { "only this quest: off" } end
    local _, ids = OQ.Quests()
    local out = { string.format("only this quest: %s (%s), since %s; its quests: %s; the last gathering kept %d of %d step(s)", tostring(s.title), tostring(s.id),
        date("%m-%d %H:%M", s.at or 0), table.concat(ids, ", "), OQ.kept or 0, OQ.of or 0) }
    out[#out + 1] = "  " .. tostring(OQ.Said(s.id))
    return out
end
