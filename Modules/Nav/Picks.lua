-------------------------------------------------------------------------------
-- Flow - Nav/Picks.lua
-- What you put at the top of your route (26.52.101): the ^ in the Flow Router and every "Do this first".
--
-- "I clicked the up arrow next to it, and it moved it up to the top of the queue, but it did not switch me to the
-- custom route. And it should, right? ... The up chevron was going to just move that item to the top and keep the
-- list of everything else there ... Holding control would clear the custom route and then make that item and its
-- chain the only things ... Clicking on the chevron, I think it's the same exact action."
--
-- One action, one rule (Nav.lua N.CustomAdd):
--   a click      what's on your route stays, and this goes to the top. From Auto or Shortest every other step
--                comes after it. On a custom route of picked lines it joins them.
--   Ctrl+click   it's all of your route, and what was waits until it's done: "Only this quest" (OnlyQuest.lua, 26.53.214).
-- Either way the order says Custom route from then on, until nothing of yours is left in it.
--
-- So a custom route is one of two kinds, and F.State (Focus.lua) is the one place that says which:
--   "first"   changed by you, the rest is there: this list isn't empty, and the route has no lines of its own
--   "lines"   only the lines you picked (Focus.lua): this list then only says which of their steps go first
--
-- The list: N.selection = { first = the step that leads now (nil: a whole quest line or dungeon run does), tour, queue },
-- queue = { entry, ... }, the last clicked first and the earlier ones after it in their order. An entry is
--   { key = a step's key, title }, { quest = a quest of the line, title } or { dungeon = a run's key, title, ran },
-- (ran: adding it turned the run on, so undoing it turns it off; own: part of an order you made in Flow Planner, PlanMoves.lua). The rest of the route is planned from where they
-- leave you (Planner.lua OPT.lead). An entry goes when its step is done or gone; one that waits (locked, across the
-- sea) stays, and the next one leads meanwhile. The last gone: your usual order again, said once.
-------------------------------------------------------------------------------

local _, ns = ...
local PK = {}
ns.picks = PK

PK.MOST = 8           -- put first at once; the oldest beyond that goes back to its place
PK.LOOKS = 2          -- gatherings in a row without a step before it counts as done
PK.LOAD_WAIT = 20     -- seconds after a load before a missing step counts (quests come in a few at a time)
PK.BACK_SECS = 600    -- undone within this long: the step that led before goes on leading, by the usual rules
local NONE = {}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
function PK.Same(a, b)
    return a.key == b.key and a.quest == b.quest and a.dungeon == b.dungeon
end
-- The list with `entry` on top (once), cut to `most`.
function PK.With(list, entry, most)
    local out = { entry }
    for _, e in ipairs(list or NONE) do
        if not PK.Same(e, entry) and #out < (most or PK.MOST) then out[#out + 1] = e end
    end
    return out
end
-- The bar's words. names: the entries' titles, the first to go first; after: what goes on after them ("the rest").
function PK.Words(names, after)
    if #names == 0 then return "Custom route" end
    local shown = {}
    for i = 1, math.min(3, #names) do shown[i] = tostring(names[i]) end
    if #names > 3 then shown[#shown + 1] = string.format("%d more", #names - 3) end
    if #shown == 1 then return "Custom route: " .. shown[1] .. " first, then " .. (after or "the rest") end
    return "Custom route: " .. table.concat(shown, ", then ") .. ", then " .. (after or "the rest")
end
-- The saved list, as it can be used: a list, a step's key alone (saves from before 26.52.101), or nothing.
function PK.Read(saved)
    if type(saved) == "string" then return { { key = saved } } end
    local out = {}
    for _, e in ipairs(type(saved) == "table" and saved or NONE) do
        if type(e) == "table" and (type(e.key) == "string" or type(e.quest) == "number" or type(e.dungeon) == "string") then
            out[#out + 1] = { key = e.key, quest = e.quest, dungeon = e.dungeon, title = e.title, ran = e.ran, own = e.own, alone = e.alone }
        end
    end
    return out
end
-- What leads on these steps. list: the entries; keysOf(entry) -> { [key] = true }, its steps among them.
-- -> { first (nil: a group leads), keys = { [key] = rank }, n (entries with a step here), top (the entry that leads) }, or nil
function PK.Order(list, keysOf)
    local keys, n, first, top = {}, 0, nil, nil
    for _, e in ipairs(list or NONE) do
        local mine = keysOf(e)
        if next(mine) then
            n = n + 1
            if n == 1 then first, top = mine[e.key or 0] and e.key or nil, e end   -- (one that waits, with steps of its own in its place: they lead as a group)
            for key in pairs(mine) do keys[key] = keys[key] or n end
        end
    end
    if n == 0 then return nil end
    return { first = first, keys = keys, n = n, top = top }
end
-- The entries still to do. there(entry) -> "on", "waits" or "gone"; each entry's misses are counted (PK.LOOKS).
-- -> the list, those that went, whether one was missing for the first time
function PK.Left(list, there, looks)
    local out, went, missed = {}, {}, false
    for _, e in ipairs(list or NONE) do
        local how = there(e)
        if how ~= "gone" then
            e.miss, e.waits = nil, how == "waits" or nil
            out[#out + 1] = e
        else
            e.miss = (e.miss or 0) + 1
            if e.miss >= (looks or PK.LOOKS) then went[#went + 1] = e else out[#out + 1] = e; missed = true end
        end
    end
    return out, went, missed
end

-------------------------------------------------------------------------------
-- The list
-------------------------------------------------------------------------------
function PK.List()
    local sel = ns.nav and ns.nav.selection
    if not sel then return NONE end
    if not sel.queue then
        if not sel.first then return NONE end
        sel.queue = { { key = sel.first } }
    end
    return sel.queue
end
function PK.Any() return PK.List()[1] ~= nil end
-- Sets the whole list. tour: steps that go with the first (this hub's other quests to pick up).
function PK.Set(list, tour)
    local N, nav = ns.nav, ns.db.nav
    local top = list and list[1]
    N.selection = top and { first = top.key, tour = tour, queue = list, keys = PK.Keys(N:Goals(), list) } or nil
    nav.selectedKey = top and top.key or nil   -- (kept across a reload; the whole list is written at logout, below)
end
-- The step that led before you changed anything, remembered once.
local function before()
    local N = ns.nav
    if not PK.before then
        -- The step that led until now: undone soon, it leads again (PK.LetGo).
        local s = N.plan and N.plan[1]
        local back = N.keepBack
        PK.before = { key = back and back.key or (not back and s and s.goal and s.goal.key) or nil, at = time() }
    end
end
function PK.Put(entry)
    local N, now = ns.nav, #PK.List()
    before()
    local tour = entry.key and entry.key:find("^pickup:") and N:PickupKeys() or nil
    PK.Set(PK.With(PK.List(), entry, now > PK.MOST and now + 1 or PK.MOST), tour)   -- (an order made in Flow Planner can be longer: it stays whole)
end
function PK.Titles()
    local out = {}
    for _, e in ipairs(PK.List()) do
        if e.key and not e.quest and not e.dungeon then e.title = ns.focus.SaysNow(e.key) or e.title end
        out[#out + 1] = tostring(e.title or "a step") .. (e.waits and " (waiting)" or "")
    end
    return out
end

-- The steps of an entry among these: { [key] = true }.
function PK.StepsOf(e, steps)
    local out, F = {}, ns.focus
    if e.key then
        for _, g in ipairs(steps or NONE) do
            if g.key == e.key then out[e.key] = true break end
            if g.inGroup == e.key then out[g.key] = true end   -- (one of several in one step, before they are: RareDrops.lua)
        end
        return out
    end
    local ids = {}
    for _, id in ipairs(F.IdsOf(e) or NONE) do ids[id] = true end
    local door = e.dungeon and ("dungeon:" .. tostring(e.dungeon))
    for _, g in ipairs(steps or NONE) do
        local id = F.QuestOf(g.key)
        if (id and ids[id]) or (door and g.key == door) then out[g.key] = true end
    end
    return out
end
-- Every step you put first, among these: { [key] = rank }, or nil. Read once a gathering.
function PK.Keys(steps, list)
    list = list or PK.List()
    if not list[1] then return nil end
    local o = PK.Order(list, function(e) return PK.StepsOf(e, steps) end)
    return o and o.keys or nil
end
-- Did you put this step first? (On its own, or as part of a quest line or a dungeon run.)
function PK.Is(key)
    local sel = ns.nav and ns.nav.selection
    if not (sel and key) then return false end
    return sel.first == key or (sel.keys ~= nil and sel.keys[key] ~= nil)
end
function PK.Has(entry)
    for i, e in ipairs(PK.List()) do if PK.Same(e, entry) then return i end end
    return nil
end
-- The entry a step is in -> its place in the list, or nil.
function PK.At(key)
    local qid = ns.focus.QuestOf(key)
    for i, e in ipairs(PK.List()) do
        if e.key and e.key == key then return i end
        if qid and not e.key then
            for _, id in ipairs(ns.focus.IdsOf(e) or NONE) do if id == qid then return i end end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- What a click does
-------------------------------------------------------------------------------
local function changed(why)
    local N = ns.nav
    ns:Log("nav", "put first: " .. why)
    ns.theme:UpdateRoute()
    N.ByHand()
    N.Unpin()
    ns.startUp.Need("route")
    N.RequestCollect(why)
    ns.focus.UpdateBar()
end
-- (26.53.124) The whole list at once, in the order given and as long as it is: Flow Planner (PlanMoves.lua). None: Flow's order.
function PK.Arrange(list, why)
    if not list[1] then return PK.Undo(why) end
    before()
    PK.Set(list)
    changed(why)
    return true
end
-- Puts an entry on top of the route you're on; everything else stays. -> its title
function PK.Lead(entry)
    if entry.dungeon then
        local D = ns.dungeons
        if D and D.Prepare and not D:IsPrepared(entry.dungeon) then
            entry.ran = true
            pcall(D.Prepare, D, entry.dungeon)
        end
        if D and D.Asked then D:Asked(entry.dungeon) end
    end
    PK.Put(entry)
    changed("a step put first: " .. tostring(entry.title or entry.key))
    return entry.title or entry.key
end
local function turnOff(e)
    local D = ns.dungeons
    if e.ran and D and D:IsPrepared(e.dungeon) then D:Unprepare(e.dungeon, true) end
end
-- Takes one entry off the top: back to its place in your usual order.
function PK.Remove(i)
    local list = PK.List()
    local e = list[i]
    if not e then return false end
    if #list == 1 then PK.Undo("the last one taken off the top") return true end
    turnOff(e)
    local left = {}
    for k, x in ipairs(list) do if k ~= i then left[#left + 1] = x end end
    PK.Set(left)
    changed("taken off the top: " .. tostring(e.title or e.key))
    return true
end

-- These steps lead no longer: nothing holds one of them first (arrived, settling, a trip taken for one), and the step
-- that led before you changed the route is weighed first again. keys: { [key] = any }
function PK.LetGo(keys)
    local N = ns.nav
    local RW, RS, B = ns.routeWatch, ns.routeSettle, ns.beside
    if RW and RW.Forget then RW.Forget(keys) end
    if RS then RS.pending, RS.frozen = nil, nil end
    if B and B.owed and keys[B.owed.key] then B.owed = nil end
    if N.trip and keys[N.trip.key] then N.trip, ns.db.nav.trip = nil, nil end
    local b = PK.before
    N.keepBack = N.keepBack or { key = b and time() - (b.at or 0) <= PK.BACK_SECS and b.key or nil }
    PK.before = nil
end
-- Undoes all of it: the route is what it would have been without. -> true when there was something to undo
function PK.Undo(why)
    local N = ns.nav
    local list = PK.List()
    if not list[1] then return false end
    local keys = N.selection.keys or {}
    for _, e in ipairs(list) do
        if e.key then keys[e.key] = keys[e.key] or 1 end
        turnOff(e)
    end
    PK.Set(nil)
    PK.LetGo(keys)
    changed("undone: " .. tostring(why or "asked to"))
    return true
end

-------------------------------------------------------------------------------
-- As the steps are gathered (Nav.lua N:Collect)
-------------------------------------------------------------------------------
-- The next quest of a line you put first, where your route wasn't offering it (as on a custom route of it).
function PK.Fill(steps)
    local lines, quests = {}, {}
    for _, e in ipairs(PK.List()) do
        if e.quest then
            lines[#lines + 1] = e
            for _, id in ipairs(ns.focus.IdsOf(e) or NONE) do quests[id] = true end
        end
    end
    if lines[1] then ns.focus.AddNext(steps, lines, quests) end
    return steps
end
-- The steps you put first that a cut took out (a zone you haven't picked, an unticked kind), back on.
function PK.Keep(now, before, keys)
    if not keys then return now end
    local has = {}
    for _, g in ipairs(now) do has[g.key] = true end
    for _, g in ipairs(before) do
        if keys[g.key] and not has[g.key] then now[#now + 1] = g; has[g.key] = true end
    end
    return now
end
-- (26.53.91) What a step you picked waits for comes with it. "Make Goblin Deviled Clams" set as your custom route left the
-- step at the bank and the one that buys the spices beside the route or off it, and the arrow led to the fire with nothing to
-- cook. (Not a dep that only orders: goal.softDeps.)
-- Pure: the keys of what the steps picked(g) says yes to wait for, and what those wait for -> { [key] = true }, nil: nothing
PK.DEEP = 6
function PK.WaitedFor(steps, picked)
    local byKey, out = nil, nil
    local function need(g, depth)
        for _, dep in ipairs(g.deps or NONE) do
            local d = byKey[dep]
            if d and not (g.softDeps and g.softDeps[dep]) and not (out and out[dep]) then
                out = out or {}
                out[dep] = true
                if depth < PK.DEEP then need(d, depth + 1) end
            end
        end
    end
    for _, g in ipairs(steps or NONE) do
        if g.deps and g.deps[1] and picked(g) then
            if not byKey then
                byKey = {}
                for _, x in ipairs(steps) do byKey[x.key] = byKey[x.key] or x end
            end
            need(g, 1)
        end
    end
    return out
end
-- Pure: keys ({ [key] = any }, nil: none) with what those steps wait for. The same table when there's nothing to add.
function PK.WithDeps(keys, steps)
    if not keys then return keys end
    local more = PK.WaitedFor(steps, function(g) return keys[g.key] ~= nil end)
    if not more then return keys end
    for key, v in pairs(keys) do more[key] = v end
    return more
end
local function find(list, key)
    for _, g in ipairs(list or NONE) do if g.key == key then return true end end
    return false
end
local function questDone(e)
    local Q = ns.quests
    local get = Q and Q.Source and Q:Source()
    if not (get and get.get and Q.IsCompleted) then return false end
    local inLog = Q.LogIds and Q:LogIds() or NONE
    for _, id in ipairs(ns.focus.IdsOf(e) or NONE) do if inLog[id] or not Q:IsCompleted(id) then return false end end
    return true
end
-- Is an entry on the route, waiting, or gone? N's lists as the gathering left them.
function PK.There(e)
    local N = ns.nav
    if e.key then
        if find(N:Goals(), e.key) or find(N.profGoals, e.key) then return "on" end
        if find(N.hiddenGoals, e.key) then return "gone" end   -- (you skipped it)
        if find(N.blockedGoals, e.key) or find(N.allSteps, e.key) or find(N.alongGoals, e.key) then return "waits" end
        return "gone"
    end
    if next(PK.StepsOf(e, N:Goals())) then return "on" end
    if e.quest then return questDone(e) and "gone" or "waits" end
    local D = ns.dungeons
    return D and D:IsPrepared(e.dungeon) and "waits" or "gone"
end
-- After a gathering: what's done goes, and the last one gone is said once.
function PK.Look()
    local N = ns.nav
    local list = PK.List()
    if not list[1] then return end
    N.selection.keys = PK.Keys(N:Goals())
    if ns.focus.State() == "first" then pcall(ns.focus.NoteDungeons, list, N:Goals()) end
    if not N.PickDone(nil, nil, true, GetTime() - (N.loadedAt or 0)) then return end
    local left, went, missed = PK.Left(list, PK.There)
    if missed then ns.perf.Later(1, function() N.RequestCollect("is a step put first done?") end) end
    if not went[1] then return end
    local state = ns.focus.State()
    local head = left[1] == list[1]
    PK.Set(left[1] and left or nil, head and N.selection.tour or nil)
    if N.selection then N.selection.keys = PK.Keys(N:Goals()) end
    N.planDirty = true
    for _, e in ipairs(went) do ns:Log("nav", "put first: " .. tostring(e.title or e.key) .. " is done, or gone") end
    if state == "first" and not left[1] then
        PK.before = nil
        ns.theme:UpdateRoute()
        ns:Print("Back to " .. N.OrderName() .. ".")
    end
    ns.focus.UpdateBar()
end

-------------------------------------------------------------------------------
-- Put away while a route mode leads (Auto, "Only this quest"), and across a reload
-------------------------------------------------------------------------------
-- -> what to keep (false: nothing); PK.Back takes it.
function PK.Away()
    local list = PK.List()
    PK.Set(nil)
    PK.before = nil
    return list[1] and list or false
end
function PK.Back(kept)
    local list = PK.Read(kept or nil)
    PK.Set(list[1] and list or nil)
end
ns:PerCharacter("nav.picks")
-- The list as it was at the logout; the step alone from before 26.52.101.
function PK.Load(nav)
    local list = PK.Read(nav.picks)
    if not list[1] or list[1].key ~= nav.selectedKey then list = PK.Read(nav.selectedKey) end
    return list[1] and { first = list[1].key, queue = list } or nil
end
ns:On("PLAYER_LOGOUT", function()
    if ns.db and ns.db.nav then ns.db.nav.picks = PK.Any() and PK.Read(PK.List()) or nil end
end)

-- What you put first, as one string: LoginPromise.lua, RouteWatch.lua (your choice changed, not a broken promise).
function PK.Choice()
    local out = {}
    for _, e in ipairs(PK.List()) do out[#out + 1] = tostring(e.key or e.quest or e.dungeon) end
    return out[1] and table.concat(out, ">") or nil
end
