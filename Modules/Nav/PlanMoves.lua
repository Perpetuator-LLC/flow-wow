-------------------------------------------------------------------------------
-- Flow - Nav/PlanMoves.lua
-- What you change in Flow Planner changes the route, at once (26.53.124): move, skip, bring back, undo.
--
-- "And then I can just adjust it, move things up, down, change the order, pick things, skip things, add things. But it
-- should be the same route I already have."
--
-- Moving something makes the order yours from the top down to what you moved: those steps are what you put first
-- (Picks.lua), the same list the ^ of the Flow Router writes, so there's no second one to keep in step. After them Flow's
-- order goes on, planned from where they leave you. What needs a step before it can't be put before that step, and it
-- says which. A flight's own step isn't yours to order: the route makes it again for whatever comes next.
--
--   PM.MoveTo(blocks, from, to)      pure: as far as it may go, and why no further
--   PM.Entries(before, after, picks) pure: what you put first, for that order
--   PM.Move(blocks, from, to), PM.Skip(goals, how), PM.Back(goal), PM.Usual(), PM.Undo()
-------------------------------------------------------------------------------

local _, ns = ...
local PM, PL = {}, ns.planList
ns.planMoves = PM

PM.MOST = 20        -- changes that can be undone, one after another
PM.AHEAD = 3        -- seconds the order you asked for is shown before the route's own plan has it
local NONE = {}
local function wordsOf(g) return tostring(g.text or g.title or g.key) end

-------------------------------------------------------------------------------
-- Pure parts. A block is what moves as one: { steps = { { goal, point }, ... }, travel }
-------------------------------------------------------------------------------
-- A flight or a ride to the next step: made again with every plan. (A crossing you can move: when to cross is up to you.)
function PM.Fixed(block)
    for _, s in ipairs(block.steps) do if not PL.Travels(s.goal) or s.goal.toCont ~= nil and not s.goal.whole then return false end end   -- (whole: one further on, WholeWay.lua)
    return true
end
-- What a step waits for, without what a crossing's rule put on it (Crossings.lua C.Order).
local function needs(g, key)
    local deps = g.deps
    if g.crossDeps ~= nil and deps == g.crossDeps then deps = g.crossBase or nil end
    for _, d in ipairs(deps or NONE) do if d == key and not (g.softDeps and g.softDeps[d]) then return true end end
    return false
end
local function contOf(s) local pt = s.point or s.goal.points and s.goal.points[1] return pt and pt.cont end
-- Must step a come before step b? -> why, in words, or nil
function PM.Must(a, b)
    local x, y = a.goal, b.goal
    if x.toCont ~= nil and not x.whole and contOf(b) == x.toCont and contOf(a) ~= x.toCont then return wordsOf(y) .. " is across the sea: " .. wordsOf(x) .. " comes first." end
    if needs(y, x.key) then return wordsOf(x) .. " has to be done before " .. wordsOf(y) .. "." end
    return nil
end
local function mustBlocks(a, b)
    for _, s in ipairs(a.steps) do for _, e in ipairs(b.steps) do
        local why = PM.Must(s, e)
        if why then return why end
    end end
end
-- -> where it lands (from: it stays), why no further (nil: it's where you put it), the blocks in the new order
function PM.MoveTo(blocks, from, to)
    local list = {}
    for i, b in ipairs(blocks) do list[i] = b end
    local mine = list[from]
    if not mine or PM.Fixed(mine) then return from, nil, list end
    to = math.max(1, math.min(#list, to))
    local way, at, real, why = to > from and 1 or -1, from, false, nil
    while at ~= to do
        local other = list[at + way]
        if way < 0 then why = mustBlocks(other, mine) else why = mustBlocks(mine, other) end
        if why then break end
        list[at], list[at + way] = other, mine
        at = at + way
        if not PM.Fixed(other) then real = true end
    end
    if not real then return from, why, blocks end
    return at, why, list
end
-- The next block it can change places with, that way (-1 up, 1 down), or nil.
function PM.Next(blocks, i, way)
    if PM.Fixed(blocks[i]) then return nil end
    local k = i + way
    while blocks[k] do if not PM.Fixed(blocks[k]) then return k end k = k + way end
    return nil
end
function PM.Flat(blocks)
    local out = {}
    for _, b in ipairs(blocks) do for _, s in ipairs(b.steps) do out[#out + 1] = s end end
    return out
end
-- before, after: the steps in both orders; picks: what's first now. -> Picks.lua's entries: every step from the top to the last
-- one that changed places (or was yours already), then the quest lines and dungeon runs you had put first, for what they bring next,
-- and what you only added or took off.
-- skip(step): not one to order (a flight, a step done on the way).
function PM.Entries(before, after, picks, skip)
    local last = 0
    for i, s in ipairs(after) do if before[i] ~= s then last = i end end
    local yours = {}
    for _, e in ipairs(picks or NONE) do if e.key and not e.free then yours[e.key] = true end end
    for i, s in ipairs(after) do if yours[s.goal.key] and i > last then last = i end end
    local out, has = {}, {}
    for i = 1, last do
        local g = after[i].goal
        if not skip(after[i]) then out[#out + 1] = { key = g.key, title = wordsOf(g), own = true }; has[g.key] = true end
    end
    for _, e in ipairs(picks or NONE) do if not (e.key and (has[e.key] or not e.free)) then out[#out + 1] = e end end
    return out
end

-------------------------------------------------------------------------------
-- Undo: what was changed here, the last first, until the window closes
-------------------------------------------------------------------------------
PM.done = {}
local function note(what, back)
    PM.done[#PM.done + 1] = { what = what, back = back, picks = ns.picks.Read(ns.picks.List()) }
    if #PM.done > PM.MOST then table.remove(PM.done, 1) end
end
PM.Note = note
function PM.CanUndo() return PM.done[#PM.done] and PM.done[#PM.done].what or nil end
function PM.Forget() PM.done, PM.ahead = {}, nil end
local function choice(list)
    local out = {}
    for i, e in ipairs(list) do
        local how = e.how
        out[i] = ns.picks.Id(e) .. (e.skip and ("=" .. tostring(type(how) == "table" and "level " .. tostring(how.level) or how)) or "")
    end
    return table.concat(out, ">")
end
-- -> what was undone, or nil
function PM.Undo()
    local e = table.remove(PM.done)
    if not e then return nil end
    PM.ahead = nil
    if e.back then e.back() end
    local list = {}
    for _, p in ipairs(e.picks) do if not (p.quest and p.alone and ns.flowPlan.Over(p.quest)) then list[#list + 1] = p end end   -- (handed in since)
    if choice(list) ~= choice(ns.picks.List()) then ns.picks.Arrange(list, "undone in Flow Planner: " .. e.what) end
    return e.what
end

-------------------------------------------------------------------------------
-- What you do there
-------------------------------------------------------------------------------
-- Why the order isn't yours to change now, or nil.
function PM.Refuses()
    if ns.nav.planShared and ns.party:Following() then return "Your party's route is shared: its order is the same for all of you." end
    return nil
end
local function skipped(s) return PL.Travels(s.goal) and (s.goal.toCont == nil or s.goal.whole) or s.along or ns.spread.IsAlong(s.goal.key) or false end
-- blocks: the route's stops, or its steps one by one. -> where it landed (nil: nothing moved), why no further
function PM.Move(blocks, from, to)
    local no = PM.Refuses()
    if no then return nil, no end
    local at, why, list = PM.MoveTo(blocks, from, to)
    if at == from then return nil, why end
    local before, after = PM.Flat(blocks), PM.Flat(list)
    local what = wordsOf(blocks[from].name and { text = blocks[from].name } or blocks[from].steps[1].goal)
    note("moving " .. what)
    ns.picks.Arrange(PM.Entries(before, after, ns.picks.List(), skipped), "Flow Planner: " .. what .. " moved")
    PM.ahead = { steps = after, version = ns.nav.planVersion, at = GetTime() }
    return at, why
end
-- The order you just asked for, until the route's plan has it.
function PM.Ahead()
    local a = PM.ahead
    if a and (a.version ~= ns.nav.planVersion or GetTime() - a.at > PM.AHEAD) then PM.ahead, a = nil, nil end
    return a and a.steps or nil
end
-- "Back to Auto", "Back to Shortest": what you had before you changed anything. Undo takes that back.
function PM.Usual()
    local state = ns.focus.State()
    if state == "lines" then return ns.flowPlan.ClearLines() end
    if not state then return end
    note("your custom route")
    local was = ns.nav.OrderName()
    ns.picks.Undo("back to " .. was .. ", in Flow Planner")
end

-- how: "clear" (until you bring it back), "time", "level". goals: a stop's steps, or one.
PM.WAYS = { clear = function() return true end, time = function() return time() + ns.nav.LATER_SECS end,
    level = function() return { level = ns.nav.LevelNow() + ns.nav.LATER_LEVELS } end }
local function put(was, why)
    local hidden = ns.db.nav.hidden
    for key, v in pairs(was) do hidden[key] = v or nil end
    ns.nav.Ticked(why)
end
function PM.Skip(goals, how, what)
    local N = ns.nav
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    local hidden, was, now = ns.db.nav.hidden, {}, {}
    for _, g in ipairs(goals) do
        if hidden[g.key] ~= true then was[g.key], now[g.key] = hidden[g.key] or false, PM.WAYS[how]() end   -- (skipped for good stays so)
    end
    if not next(now) then return end
    -- (26.53.265) A change to the route you're on, so it's an entry of it and undone with it (Picks.lua). On a custom route of lines
    -- and on your party's route it's a skip as anywhere else.
    if ns.focus.State() == "lines" or PM.Refuses() then
        note("skipping " .. what, function() put(was, "a skip undone") end)
        put(now, "skipped in Flow Planner")
    else
        note("skipping " .. what)
        local list = {}
        for _, e in ipairs(ns.picks.List()) do
            if not (now[e.key or 0] or now[e.skip or 0]) then list[#list + 1] = e
            elseif e.skip then was[e.skip] = e.was or false end   -- (taken off already, now another way: what it was before both)
        end
        for _, g in ipairs(goals) do
            if now[g.key] then list[#list + 1] = { skip = g.key, title = wordsOf(g), how = now[g.key], was = was[g.key] or nil } end
        end
        ns.picks.Arrange(list, "skipped in Flow Planner: " .. what)
    end
    if how == "time" then C_Timer.After(N.LATER_SECS + 1, function() N.planDirty = true; N.RequestCollect("a step skipped for a while is back") end) end
end
function PM.Back(goal)
    local hidden = ns.db.nav.hidden or NONE
    local was = hidden[goal.key]
    if was then note("bringing back " .. wordsOf(goal), function() put({ [goal.key] = was }, "a step skipped again") end) end
    ns.nav:Unhide(goal.key)
end
-- The three ways of "Skip this step" (Nav.lua N.SkipItem), for one step or a whole stop.
function PM.SkipItems(goals, what)
    local items = { { title = true, text = "Skip " .. what } }
    for i, it in ipairs(ns.nav.SkipItem(goals[1]).sub) do
        items[i + 1] = { text = it.text, tip = it.tip, func = function() PM.Skip(goals, ({ "clear", "time", "level" })[i], what) end }
    end
    return items
end
