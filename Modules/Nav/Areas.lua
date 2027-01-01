-------------------------------------------------------------------------------
-- Flow - Nav/Areas.lua
-- Steps done in the same area are one group: planned together, shown together
-- (0.35.431).
--
-- "Maybe we need to start grouping objectives that are in the same area ...
-- there's four different quest items I need to do [here] ... if it starts to
-- group them into multiple objectives that are happening in this one area,
-- then maybe that becomes a single item that can be used in the graph as a
-- stopping point ... the most important thing is that you're doing this in a
-- generic way, so it works for all classes, all zones, all areas."
--
-- The planner ordered single steps by the trips between them. Four steps in
-- one field usually came out next to each other, because they're near each
-- other; nothing made sure of it, and nothing said they belong together.
--
-- So, before the route is planned, the objective steps of the quests in your
-- log are sorted into groups by where they're done:
--   * two steps are in the same area when two of one's spots lie within
--     AR.RADIUS yards of the other's (the test Overlap.lua uses);
--   * areas join up (A with B, B with C), but only while the whole group
--     stays within AR.SPAN yards across: a chain of mobs along a whole zone
--     isn't one area;
--   * two objectives of the same quest within AR.SAME_QUEST yards of each
--     other are one area too (three named mobs of one camp, a spot each);
--   * a quest to pick up that Overlap.lua put before one of those steps is
--     in its group too.
-- Nothing here names a zone, a quest or a class: it's only where things are.
-- A step that's in no group is planned exactly as it always was: grouping
-- only ever adds "these go together", it never takes a step off the route.
--
-- A group then counts as one stop of the route:
--   * the planner keeps its steps together (Planner: P.Together): once the
--     route reaches a group it does all of it before going on, in the order
--     the planner found, a pickup before the step it's for. A step that has
--     to wait for something outside the group stays where it was.
--   * the Flow Tracker and the map show the whole group while its first
--     step is your next step, whatever "Steps on the map" is set to;
--   * each of its lines ends "(this area: 4 steps)", and its card names the
--     others;
--   * (0.35.861) its kills and collects, from any quest, are one row: below.
-- Every mob of every quest in your log is marked anyway (QuestMarks.lua), so
-- while you're in the area everything that counts is marked.
--
-- Flow Settings, Finding your way; /flow areas (on | off) lists the groups.
-------------------------------------------------------------------------------

local _, ns = ...
local AR = {}
ns.areas = AR

AR.RADIUS = 150     -- yards: two spots this close are the same place
AR.SPAN = 900       -- yards: a group isn't wider than this
AR.SAME_QUEST = 600 -- yards: two objectives of one quest this near each other are one area (0.35.435)
AR.MAX_POINTS = 12  -- spots of a step looked at

function AR.On() return not (ns.db and ns.db.nav and ns.db.nav.areaGroups == false) end

local function bounds(points)
    local b
    for _, p in ipairs(points or {}) do
        if p.wx then
            if not b then b = { cont = p.cont, x1 = p.wx, x2 = p.wx, y1 = p.wy, y2 = p.wy }
            elseif p.cont == b.cont then
                if p.wx < b.x1 then b.x1 = p.wx end
                if p.wx > b.x2 then b.x2 = p.wx end
                if p.wy < b.y1 then b.y1 = p.wy end
                if p.wy > b.y2 then b.y2 = p.wy end
            end
        end
    end
    return b
end
local function span(a, b)
    local dx = math.max(a.x2, b.x2) - math.min(a.x1, b.x1)
    local dy = math.max(a.y2, b.y2) - math.min(a.y1, b.y1)
    return math.sqrt(dx * dx + dy * dy)
end

-- Pure: the groups.
--   steps: { { key, points = { { cont, wx, wy } } } }
--   shares(a, b) -> true when the spots of a lie among the spots of b (Overlap's O.Shares)
--   also(stepA, stepB) -> true when the two belong together for another reason (optional)
-- -> groupOf = { [key] = group id }, groups = { { id, keys = { ... } } } (only groups of two or more)
function AR.Groups(steps, shares, maxSpan, also)
    maxSpan = maxSpan or AR.SPAN
    local parent, box = {}, {}
    for i, s in ipairs(steps or {}) do
        parent[i] = i
        box[i] = bounds(s.points)
    end
    local function find(i)
        while parent[i] ~= i do
            parent[i] = parent[parent[i]]
            i = parent[i]
        end
        return i
    end
    for i = 1, #(steps or {}) do
        for j = i + 1, #steps do
            local a, b = find(i), find(j)
            if a ~= b and box[a] and box[b] and box[a].cont == box[b].cont and span(box[a], box[b]) <= maxSpan
                and (shares(steps[i].points, steps[j].points) or shares(steps[j].points, steps[i].points)
                    or (also and also(steps[i], steps[j]))) then
                parent[b] = a
                box[a] = { cont = box[a].cont, x1 = math.min(box[a].x1, box[b].x1), x2 = math.max(box[a].x2, box[b].x2),
                           y1 = math.min(box[a].y1, box[b].y1), y2 = math.max(box[a].y2, box[b].y2) }
            end
        end
    end
    local byRoot, groups, groupOf = {}, {}, {}
    for i, s in ipairs(steps or {}) do
        local r = find(i)
        local g = byRoot[r]
        if not g then g = { keys = {} }; byRoot[r] = g end
        g.keys[#g.keys + 1] = s.key
    end
    for _, g in pairs(byRoot) do
        if #g.keys >= 2 then
            table.sort(g.keys)
            g.id = "area:" .. g.keys[1]
            groups[#groups + 1] = g
            for _, k in ipairs(g.keys) do groupOf[k] = g.id end
        end
    end
    table.sort(groups, function(a, b) return a.id < b.id end)
    return groupOf, groups
end

-- Pure: are two steps objectives of the same quest, near each other? (0.35.435:
-- "it had me kill Lok and Nak, and now it's having me take off to do Field to
-- Clear again ... I still haven't killed Kuz, and so it should be guiding me
-- to finish that while I'm here." The three skulls of Betrayal from Within
-- are one spot each, 500 yards apart: no two of them shared a place, so they
-- were no group, and the route left for the Stormhides between two of them.)
--   least: the least distance between the two steps' spots, or nil
function AR.SameQuest(keyA, keyB, least, reach)
    local qa, qb = tostring(keyA):match("^(%d+):"), tostring(keyB):match("^(%d+):")
    if not (qa and qa == qb) then return false end
    return least ~= nil and least <= (reach or AR.SAME_QUEST)
end

-- Pure: how many of the plan's first steps are one group with its very first
-- step (1: the first step is in no group, or alone at the front).
--   plan: { { goal = { areaGroup } } }
function AR.Lead(plan)
    local first = plan and plan[1] and plan[1].goal
    local g = first and first.areaGroup
    if not g then return 1 end
    local n = 1
    for i = 2, #plan do
        if plan[i].goal and plan[i].goal.areaGroup == g then n = n + 1 else break end
    end
    return n
end

-- Pure: a group's words on one of its steps' card: a heading and a line a step. others: { { key, text } }. (26.53.258: it was one
-- sentence, "In this area with A: b.; A: c: Flow has you ...", and named the quest's own steps, which stand above it with their
-- places: those are left out.) quest: the step's own, or nil -> { lines }, none when there's nobody else
AR.WITH = "Done together with, in this area:"
AR.WITH_MOST = 4
function AR.CardLines(others, quest)
    local out = {}
    for _, o in ipairs(others or {}) do
        if not quest or tostring(o.key):match("^(%d+):") ~= tostring(quest) then out[#out + 1] = "- " .. ns.stepTip.Cut(o.text, 70):gsub("([^%.])%.$", "%1") end
    end
    out = ns.tipRows.Cut(out, AR.WITH_MOST, "- and %d more")
    if #out > 0 then table.insert(out, 1, AR.WITH) end
    return out
end

local function worldPoints(g)
    local N, out = ns.nav, {}
    for i, pt in ipairs(g.points or {}) do
        if i > AR.MAX_POINTS then break end
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx and pt.map and N then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
        if wx then out[#out + 1] = { cont = cont, wx = wx, wy = wy } end
    end
    return out
end

-- Sorts the route's steps into groups (see the top). Changes the goals:
-- areaGroup (the id), areaSize, and areaWith (the others: { { key, text } }, for the card).
function AR.Apply(goals)
    AR.last = {}
    local O = ns.overlap
    if not (AR.On() and O and O.IsStep) then return 0 end
    local steps, byKey = {}, {}
    for _, g in ipairs(goals or {}) do
        byKey[g.key] = g
        g.areaGroup, g.areaSize, g.areaWith = nil, nil, nil
        if O.IsStep(g) then steps[#steps + 1] = { key = g.key, points = worldPoints(g) } end
    end
    if #steps < 2 then return 0 end
    local groupOf, groups = AR.Groups(steps, function(a, b) return O.Shares(a, b, AR.RADIUS, AR.MAX_POINTS) end, nil,
        function(a, b) return AR.SameQuest(a.key, b.key, O.Least(a.points, b.points, AR.MAX_POINTS)) end)
    -- A quest to pick up that goes before one of the steps (Overlap.lua) is of its group.
    for _, g in ipairs(goals or {}) do
        local id = g.overlapKey and groupOf[g.overlapKey]
        if id then
            groupOf[g.key] = id
            for _, grp in ipairs(groups) do
                if grp.id == id then grp.keys[#grp.keys + 1] = g.key end
            end
        end
    end
    for _, grp in ipairs(groups) do
        local names = {}
        for _, k in ipairs(grp.keys) do
            local g = byKey[k]
            g.areaGroup, g.areaSize = grp.id, #grp.keys
            names[#names + 1] = { key = k, text = tostring(g.text or g.title or k) }
        end
        for i, k in ipairs(grp.keys) do
            local g, others = byKey[k], {}
            for j, name in ipairs(names) do if j ~= i then others[#others + 1] = name end end
            g.areaWith = #others > 0 and others or nil
        end
        for i, o in ipairs(names) do names[i] = o.text end
        AR.last[#AR.last + 1] = string.format("%d steps: %s", #grp.keys, table.concat(names, "; "))
    end
    return #groups
end

-------------------------------------------------------------------------------
-- An area's kills on one row (0.35.861).
--
-- "Hatefury and Befouled by Satyrs are both in my log ... the Flow Tracker
-- lists about ten steps, one per objective, though they all amount to 'kill
-- the satyrs here'." The nine objectives were one area group (above), planned
-- together, and the Flow Tracker showed the whole group: one line each, as
-- 0.35.431 and 0.35.438 had it. Nothing ever folded them.
--
-- Now the steps of one area group that are interchangeable work there (kill
-- or collect, from any of your quests) show as one row, at the place of the
-- first of them on the route:
--   "Kill Hatefury: Rogue 0/7 + 0/2, Felsworn 0/7 + 0/2, Betrayer 0/7 ..."
-- in the Flow Tracker, the Flow Router and the map (one number for all of
-- them). Its tooltip names every objective and its quest; Ctrl adds each one's
-- details. A finished objective drops out of the text; the row is there until
-- the last of them is done. The arrow goes to the nearest spot of any of them.
-- What isn't interchangeable keeps its own row: a hand-in, a pick-up, someone
-- to talk to, an item to use, an elite, a single named mob (one spot, or one
-- to kill), one done on the way to the others (26.52.95: the arrow goes to the
-- nearest of the row's spots, and that's never where it leads: Spread.lua).
-- Only what's shown changes: the route is planned exactly as before (the
-- planner already keeps the group together, P.Together).
-------------------------------------------------------------------------------

-- Pure: is this step interchangeable work in its area?
function AR.Foldable(goal)
    if type(goal) ~= "table" or not goal.areaGroup then return false end
    if goal.kind ~= "kill" and goal.kind ~= "collect" then return false end
    if goal.elite or goal.blockedBy or goal.anywhere or not goal.title then return false end
    if goal.how and not goal.how.done then return false end     -- (26.53.38: something to do at one place first)
    local _, need = AR.Count(goal)
    if need == 1 then return false end                          -- one to kill: a named mob
    if #(goal.points or {}) <= 1 then return false end          -- one spot: a named mob
    return true
end

-- Pure: a step's count and what it's of: have, need (nil: none), name.
function AR.Count(goal)
    local text = tostring(goal and goal.text or "")
    local have, need, rest = text:match("(%d+) %-> (%d+)%s*(.-)%s*$")
    if not have then have, need, rest = text:match("(%d+)%s*/%s*(%d+)%s*(.-)%s*$") end
    if not have then have, need = text:match("(%d+) of about (%d+)") end   -- (26.53.168: how many isn't known for sure)
    local name = goal and goal.target
    if not name and rest and rest ~= "" then name = (rest:gsub("%s+slain$", "")) end
    return tonumber(have), tonumber(need), tostring(name or (goal and (goal.title or goal.key)) or "?")
end

-- Pure: the plan's rows. plan: { { goal } }
-- -> { rows = { { i = plan index, members = { goal, ... } (a folded row only) } },
--      leadOf = { [plan index] = the plan index of its row }, rowOf = { [plan index] = row number },
--      members = { [plan index of a folded row] = { goal, ... } } }
function AR.Fold(plan, on)
    local out = { rows = {}, leadOf = {}, rowOf = {}, members = {} }
    if on == nil then on = AR.On() end
    local count = {}
    if on then
        for _, s in ipairs(plan or {}) do
            local g = s.goal
            if not s.along and AR.Foldable(g) then count[g.areaGroup] = (count[g.areaGroup] or 0) + 1 end
        end
    end
    local byGroup = {}
    for i, s in ipairs(plan or {}) do
        local g = s.goal
        local grp = on and not s.along and AR.Foldable(g) and (count[g.areaGroup] or 0) >= 2 and g.areaGroup or nil
        local row = grp and byGroup[grp]
        if row then
            row.members[#row.members + 1] = g
        else
            row = { i = i }
            if grp then
                row.members = { g }
                byGroup[grp] = row
                out.members[i] = row.members
            end
            out.rows[#out.rows + 1] = row
            row.n = #out.rows
        end
        out.leadOf[i], out.rowOf[i] = row.i, row.n
    end
    return out
end

-- Pure: how many rows the plan's first n steps take up (the last row any of them is on).
function AR.RowsUpTo(fold, n)
    local most = 0
    for k = 1, n or 0 do
        local r = fold and fold.rowOf[k]
        if not r then break end
        if r > most then most = r end
    end
    return most
end

-- The rows of a plan, worked out once for each plan (Nav.lua replaces the
-- plan, never changes it).
local foldCache = setmetatable({}, { __mode = "k" })
function AR.FoldOf(plan)
    if type(plan) ~= "table" then return AR.Fold(nil, false) end
    local on = AR.On()
    local c = foldCache[plan]
    if c and c.n == #plan and c.on == on then return c.fold end
    local fold = AR.Fold(plan, on)
    foldCache[plan] = { n = #plan, on = on, fold = fold }
    return fold
end

-- (Its rows were changed after it was made: WholeWay.lua.)
function AR.Unfold(plan) foldCache[plan] = nil end

-- The steps on the row this step is on in the plan (nil: a row of its own).
function AR.MembersOf(plan, goal)
    if not (plan and goal) then return nil end
    local fold = AR.FoldOf(plan)
    for i, s in ipairs(plan) do
        if s.goal == goal or (s.goal and goal.key and s.goal.key == goal.key) then
            return fold.members[fold.leadOf[i]]
        end
    end
    return nil
end

-- Pure: the kinds of a row still to do, in route order.
-- -> names, counts = { [name] = { "0/7", ... } }, quests (titles), kinds = { kill = true, ... }
function AR.FoldParts(members)
    local names, counts, quests, seenQ, kinds = {}, {}, {}, {}, {}
    for _, g in ipairs(members or {}) do
        local have, need, name = AR.Count(g)
        if not (have and need and have >= need) then
            if not counts[name] then counts[name] = {}; names[#names + 1] = name end
            if have and need then table.insert(counts[name], string.format("%d/%d", have, need)) end
            kinds[g.kind or "kill"] = true
            if g.title and not seenQ[g.title] then seenQ[g.title] = true; quests[#quests + 1] = g.title end
        end
    end
    return names, counts, quests, kinds
end

-- Pure: the first word every name shares ("Hatefury"), when each has more after it.
function AR.CommonWord(names)
    if #(names or {}) < 2 then return nil end
    local word = tostring(names[1]):match("^(%S+)%s+%S")
    if not word then return nil end
    for _, n in ipairs(names) do
        if tostring(n):sub(1, #word + 1) ~= word .. " " or #tostring(n) <= #word + 1 then return nil end
    end
    return word
end

local function verbOf(kinds)
    if kinds.kill and kinds.collect then return "Kill and collect" end
    return kinds.collect and "Collect" or "Kill"
end

-- Pure: the row's words: "Kill Hatefury: Rogue 0/7 + 0/2, Felsworn 0/7", and its quests.
function AR.FoldText(members)
    local names, counts, quests, kinds = AR.FoldParts(members)
    if #names == 0 then return nil, quests end
    local word = AR.CommonWord(names)
    local parts = {}
    for _, name in ipairs(names) do
        local short = word and name:sub(#word + 2) or name
        local c = counts[name]
        parts[#parts + 1] = #c > 0 and (short .. " " .. table.concat(c, " + ")) or short
    end
    return string.format("%s %s: %s", verbOf(kinds), word or "here", table.concat(parts, ", ")), quests
end

-- Pure: the arrow's shorter words: "Kill Hatefury: 6 kinds (2 quests)".
function AR.FoldShort(members)
    local names, _, quests, kinds = AR.FoldParts(members)
    if #names == 0 then return nil end
    return string.format("%s %s: %d kinds%s", verbOf(kinds), AR.CommonWord(names) or "here", #names,
        #quests > 1 and string.format(" (%d quests)", #quests) or "")
end

-- Pure: the tooltip's lines, { text, r, g, b } each. more: Ctrl held (each one's details).
-- why(step, more) -> { lines } (26.52.63): why each quest is on the route, under its name (WhyHere.lua).
function AR.FoldLines(members, more, why)
    local out, TR = {}, ns.tipRows
    local function add(text, r, g, b) out[#out + 1] = { text, r or 0.85, g or 0.85, b or 0.85 } end
    local text = AR.FoldText(members)
    add(text or "Done here", 1, 1, 1)
    add("One row for this area: the arrow takes you to the nearest of them, and the row stays until the last is done.", 0.6, 0.6, 0.6)
    local byQuest, order = {}, {}
    for _, g in ipairs(members or {}) do
        local q = g.title or "?"
        if not byQuest[q] then byQuest[q] = {}; order[#order + 1] = q end
        table.insert(byQuest[q], g)
    end
    -- Ctrl: every quest, why it's here and its things come first, and their mobs share the room that's left (the first
    -- quests' long lists pushed the last ones' own lines out).
    local whys, room, kinds = {}, TR.TALL + 1, #(members or {})
    for _, q in ipairs(order) do
        whys[q] = why and why(byQuest[q][1], more) or {}
        room = room - 2 - #whys[q] - #byQuest[q]
    end
    local gap = { " ", 0.85, 0.85, 0.85 }
    if more and room < 0 then gap, room = nil, room + #order - 1 end   -- (many quests: closer together before any is left out)
    -- (26.53.2: every quest is named, and what's under them as far as a tooltip has room: TipRows.lua.)
    local top, blocks = out, {}
    for _, q in ipairs(order) do
        out = {}
        for _, l in ipairs(whys[q]) do add(l) end
        for _, g in ipairs(byQuest[q]) do
            local have, need, name = AR.Count(g)
            if not need then have, need = ns.stepTip.CountOf(g) end
            local done = have and need and have >= need
            local line = "  " .. name .. (need and string.format(" %d/%d", have, need) or "")
            if done then add(line, 0.4, 0.9, 0.4) else add(line) end
            if more then
                local list = {}
                for _, d in ipairs(g.details or {}) do
                    if not d:find("^Quest: ") and not d:find("^Objective: ") and not (g.moreMobs and d:find("^%- and %d+ more$")) then list[#list + 1] = d end
                end
                for _, l in ipairs(g.moreMobs or {}) do list[#list + 1] = l end
                local share = math.floor(room / kinds)
                if share >= 2 or share >= #list then
                    list = TR.Cut(list, share, "- and %d more")
                    for _, l in ipairs(list) do add("    " .. l, 0.7, 0.7, 0.7) end
                    room = room - #list
                end
                kinds = kinds - 1
            end
        end
        blocks[#blocks + 1] = { head = { q, 1, 0.82, 0.25 }, lines = out }
    end
    out = top
    if #blocks > 0 then add(" ") end
    for _, l in ipairs(TR.Blocks(blocks, TR.TALL, gap, function(s) return { s, 0.6, 0.6, 0.6 } end)) do out[#out + 1] = l end
    if not more then add("Hold Ctrl: each one's mobs, spots and drop rates.", 0.5, 0.5, 0.5) end
    return out
end

-- The tooltip of a row (the Flow Tracker's, the Flow Router's, a point on the map).
function AR.FillFold(tt, members, footer, head)
    local N = ns.nav
    if head then tt:AddLine(head) end
    local kind = ns.theme and ns.theme.kinds and ns.theme.kinds[(members[1] and members[1].kind) or "kill"]
    tt:AddLine((kind and string.format("|T%s:16:16|t ", kind.icon) or "") .. "In this area", 1, 0.82, 0.25)
    local more = N and N.MoreHeld and N.MoreHeld()
    for i, l in ipairs(AR.FoldLines(members, more, ns.whyHere.For)) do tt:AddLine(l[1], l[2], l[3], l[4], i > 1) end
    if footer and N and N.FooterLines then
        tt:AddLine(" ")
        for _, hint in ipairs(N.FooterLines(footer)) do tt:AddLine(hint, 0.55, 0.55, 0.55, true) end
    end
end

-- Pure: the names over whose heads Flow's mark goes, each once.
function AR.FoldNpcs(members)
    local out, seen = {}, {}
    for _, g in ipairs(members or {}) do
        for _, n in ipairs(g.npcs or {}) do
            if not seen[n] then seen[n] = true; out[#out + 1] = n end
        end
    end
    return out
end

-- The nearest spot of any kind still to do on the row. spotOf(goal) -> point, yards.
-- -> goal, point, yards (nil: none).
function AR.Nearest(members, spotOf)
    local bestG, bestP, bestD
    for _, g in ipairs(members or {}) do
        local have, need = AR.Count(g)
        if not (have and need and have >= need) then
            local pt, d = spotOf(g)
            if pt and d and (not bestD or d < bestD) then bestG, bestP, bestD = g, pt, d end
        end
    end
    return bestG, bestP, bestD
end

-- Pure: is a spot `nearest` yards away clearly nearer than the planned one `planned` yards away?
AR.NEARER_SHARE, AR.NEARER_YARDS = 0.75, 30
function AR.Nearer(planned, nearest)
    if not (planned and nearest) then return false end
    return nearest <= planned * AR.NEARER_SHARE and planned - nearest >= AR.NEARER_YARDS
end

-- /flow areas: the groups of the last plan (on | off).
function AR.Lines()
    local out = { string.format("Flow: steps grouped by area: %s; %d group(s) in the last plan", AR.On() and "on" or "off", #(AR.last or {})) }
    for _, l in ipairs(AR.last or {}) do out[#out + 1] = "  " .. l end
    local plan = ns.nav and ns.nav.plan
    if plan and #plan > 0 then
        out[#out + 1] = string.format("  your next step leads a group of %d", AR.Lead(plan))
        -- (0.35.861) The rows that fold an area's kills, as the Flow Tracker shows them.
        local fold = AR.FoldOf(plan)
        for _, row in ipairs(fold.rows) do
            if row.members then
                out[#out + 1] = string.format("  one row for %d steps at %d: %s", #row.members, row.i, tostring(AR.FoldText(row.members) or "done"))
            end
        end
    end
    return out
end
ns.commands.areas = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.nav.areaGroups = (arg == "on")
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("area groups " .. arg) end
    end
    for i, l in ipairs(AR.Lines()) do if i == 1 then ns:Print((l:gsub("^Flow: ", ""))) else print(l) end end
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "travel.route",
        label = "Do everything in an area together",
        note = "(steps done in the same place are one stop)",
        tip = "Steps of your quests that are done in the same place (the same field, the same camp) are one group: the route does all of it before going on, "
            .. "and the Flow Tracker and the map show the whole group while it's next, its kills and collects on one row.",
        get = function() return AR.On() end,
        set = function(on)
            ns.db.nav.areaGroups = on and true or false
            if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("do everything in an area together") end
        end,
    })
end
