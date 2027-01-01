-------------------------------------------------------------------------------
-- Flow - Nav/StepTip.lua (26.53.52)
-- A step's tooltip is an overview; Ctrl has the rest.
--
-- "I was hovering over the current step and it was showing me that I had like 6 things to do in the area ... there's so
-- much now under that ... We should just show like a high-level overview of what is there. And then if the user holds
-- control, we show the detailed explanations of why everything is there and what all is there."
--
-- Each part of Flow that knows something about a step added a line or a paragraph to its tooltip, and nobody looked at
-- the whole. So the rule is turned round, in this one file: a line is in the overview only when it says so.
--
--   ST.Overview   without Ctrl, ST.ROWS rows at most: the step with its number and how far, what to do there (a line
--                 a thing, with its count), the strongest reason it's there, what's left of its quest besides, at most one
--                 line that changes what you do now, what the clicks do, and the "Hold Ctrl" line.
--   ST.Now        that one line. A "stepNote" gives it with now = fn(goal) -> a line or nil, and rank (the lowest one
--                 that has something to say is shown). One without `now` waits for Ctrl, whatever it adds.
--   N:FillDetails with Ctrl: everything, in the order it always had (Nav.lua).
--   ST.Keep       who shows a step's tooltip: it's filled again the moment Ctrl goes down or up over it.
--
-- N:FillTooltip and MK.Fill (MarkTip.lua) come here, so the Flow Tracker, the Flow Router, the arrow, the world map and
-- the minimap all say the same. The step's card has the whole text always.
-------------------------------------------------------------------------------

local _, ns = ...
local ST = {}
ns.stepTip = ST

ST.ROWS = 10       -- rows of the overview, the "Hold Ctrl" one among them (a line that wraps counts as two)
ST.THINGS = 6      -- things to do named at most
ST.WRAP = 60       -- letters that fit on one row (as N.WRAP_FROM)
ST.LINE_MAX = 110  -- a line is cut at this: two rows

local function hex(c) return c and c.hex or "BBBBBB" end
local function muted(s) return "|cff" .. hex(ns.theme and ns.theme.muted) .. s .. "|r" end

-- Pure: a line's letters as they're seen, without colour and picture codes.
function ST.Plain(s)
    return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t ?", ""))
end
-- Pure: how many rows a line takes.
function ST.RowsOf(s) return math.max(1, math.ceil(#ST.Plain(s) / ST.WRAP)) end

-- Pure: a line cut to `max` letters: at the end of a sentence if one ends in the second half, else at a word.
-- One with colour codes in it loses them first (never cut through a code).
function ST.Cut(s, max)
    s, max = tostring(s or ""), max or ST.LINE_MAX
    if #ST.Plain(s) <= max then return s, false end
    s = ST.Plain(s)
    local cut = s:sub(1, max)
    local whole = cut:match("^(.*%.)%s")
    if whole and #whole >= max / 2 then return whole, true end
    cut = s:sub(1, max - 3)
    return (cut:match("^(.*%S)%s+%S*$") or cut) .. "...", true
end

-- Pure: "4 -> 10" and "4/10" as you'd say it: "4 of 10".
function ST.Count(s) return (tostring(s):gsub("(%d+)%s*%->%s*(%d+)", "%1 of %2"):gsub("(%d+)%s*/%s*(%d+)", "%1 of %2")) end

-- The quest log's lines of a quest (its own function: the tests stand in for it).
function ST.Objectives(id) return C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id) end

-- A step's count: its own words', else its line in your quest log ("Kill X or others for Y" has none). -> have, need
function ST.CountOf(goal)
    local have, need = ns.areas.Count(goal)
    if need then return have, need end
    local id, i = tostring(goal.key or ""):match("^(%d+):(%d+)$")
    if not (id and goal.target) then return nil end
    local ok, objs = pcall(ST.Objectives, tonumber(id))
    local o = ok and type(objs) == "table" and objs[tonumber(i)]
    local text = o and ns.api.Safe(o.text)
    if type(text) ~= "string" or not text:lower():find(tostring(goal.target):lower(), 1, true) then return nil end
    have, need = text:match("(%d+)%s*/%s*(%d+)")
    return tonumber(have), tonumber(need)
end

-- What a step has you do, in one line: "Panther 4 of 10", "Turn in: ...", "Kill X or others for Y: 0 of 9".
function ST.Do(goal)
    local title, task = goal.title, tostring(goal.text or goal.title or "?")
    if title and task:sub(1, #title + 2) == title .. ": " then task = task:sub(#title + 3) end
    -- (The log's words begin with the count: what it's of comes first here.)
    local have, need, what = task:match("^(%d+) %-> (%d+)%s+(.-)%s*$")
    if not have then have, need, what = task:match("^(%d+)%s*/%s*(%d+)%s+(.-)%s*$") end
    if have and what ~= "" then return string.format("%s %s of %s", (what:gsub("%s+slain$", "")), have, need) end
    if not ST.Plain(task):find("%d+ %-> %d+") and not ST.Plain(task):find("%d+%s*/%s*%d+") then
        have, need = ST.CountOf(goal)
        if have and need then return string.format("%s: %d of %d", task, have, need) end
    end
    return ST.Count(task)
end

-- What there is to do on an area's row, a line a thing: "Panther 4 of 10", "Bloodscalp Tusk 0 of 9 from Bloodscalp
-- Warrior or others"; the same thing for two quests is one line. What's done isn't there any more.
function ST.Things(members)
    local out, at = {}, {}
    for _, g in ipairs(members or {}) do
        local _, _, name = ns.areas.Count(g)
        local have, need = ST.CountOf(g)
        if not (have and need and have >= need) then
            local e = at[name]
            if not e then
                e = { name = name, counts = {} }
                at[name], out[#out + 1] = e, e
                local list = g.kind == "collect" and ns.killFirst.Of(g) or {}
                if list[1] and list[1].name ~= name then e.from = list[1].name .. (#list > 1 and " or others" or "") end
            end
            if have and need then e.counts[#e.counts + 1] = string.format("%d of %d", have, need) end
        end
    end
    for i, e in ipairs(out) do
        out[i] = e.name .. (#e.counts > 0 and (" " .. table.concat(e.counts, " and ")) or "") .. (e.from and ("  " .. muted("from " .. e.from)) or "")
    end
    if #out == 0 then out[1] = "Done here" end
    return out
end

-- The one line that changes what you do now, of the notes that have one for this step, or nil.
function ST.Now(goals)
    local best, rank
    for key, def in ns:Each("stepNote") do
        if type(def.now) == "function" and (not rank or (def.rank or 50) < rank) then
            for _, g in ipairs(goals) do
                local ok, line = pcall(def.now, g)
                if ok and type(line) == "string" and line ~= "" then best, rank = line, def.rank or 50 break end
                if not ok and ST.said ~= key then ST.said = key; ns:Log("nav", "step tooltip, " .. tostring(key) .. ": " .. tostring(line)) end
            end
        end
    end
    return best
end

-- A place locked for now: what's in the way. The first, since nothing else matters while you can't.
ns:Register("stepNote", "blocked", { rank = 10, now = function(goal) return goal.blockedBy and ("Blocked: " .. goal.blockedBy) or nil end })
-- Someone else's quest (PartyHelp.lua): theirs, not yours.
ns:Register("stepNote", "helping", { rank = 50, now = function(goal)
    if not goal.helping then return nil end
    if goal.doneForYou then return "You've done this part yourself: it's for " .. tostring(goal.helping) .. "." end
    return tostring(goal.helping) .. (goal.kind == "talk" and "'s quest: they have to do the talking." or "'s quest: you're helping them.")
end })

-- Pure: the overview's lines. o: { title, where ("Step 1, 515 yd"), label (a mark's own, a line of its own first),
-- icon, level, things = { what to do }, also = { the other steps at the spot }, why, steps = { the quest's others: a line, or
-- { left, right } }, now, clicks }. more: Ctrl has more than this.
-- What there's no room for goes in this order: the quest's steps (the last first), what else is here, why, the clicks.
-- -> { { text, kind, right } }: kind "label", "title", "thing", "also", "why", "step", "now", "clicks" or "hint"
function ST.Layout(o, more)
    local out, left = {}, ST.ROWS
    local cutAny, hidden = more or false, 0
    local function add(text, kind, max)
        local s, cut = ST.Cut(text, max)
        if cut then cutAny = true end
        out[#out + 1] = { s, kind }
        left = left - ST.RowsOf(s)
        return s
    end
    local where = o.where
    if o.label then add(o.label .. (where and ("  " .. muted(where)) or ""), "label", ST.WRAP); where = nil end
    -- (The title keeps to one row: its words give way, never the distance.)
    local tail = (o.level or "") .. (where and ("  " .. muted(where)) or "")
    local title, cutTitle = ST.Cut(o.title, math.max(20, ST.WRAP - #ST.Plain(tail)))
    cutAny = cutAny or cutTitle
    add((o.icon or "") .. title .. tail, "title")
    local now = o.now and ST.Cut(o.now)
    if now ~= o.now then cutAny = true end
    -- (Kept back: the line that matters now, and the "Hold Ctrl" one, which there may turn out to be no need for.)
    local room = left - (now and ST.RowsOf(now) or 0) - 1
    local first = o.things and o.things[1] and ST.RowsOf(ST.Cut(o.things[1])) or 0
    local function keep(s)   -- (a line there's room for beside the first thing to do)
        if not s then return nil end
        local line = ST.Cut(s)
        local rows = ST.RowsOf(line)
        if room - rows < first then cutAny = true return nil end
        room = room - rows
        return s
    end
    local clicks = keep(o.clicks)
    local why = keep(o.why)
    for i, s in ipairs(o.things or {}) do
        local line = ST.Cut(s)
        local rows = ST.RowsOf(line)
        if i > 1 and (i > ST.THINGS or rows > room) then hidden = #o.things - i + 1 break end
        room = room - rows
        add(s, "thing")
    end
    -- What else is at the spot: a heading and one at least, or only counted.
    local also = o.also or {}
    if #also > 0 then
        if hidden > 0 or room < 1 + ST.RowsOf(ST.Cut(also[1])) then hidden = hidden + #also
        else
            add("Also here:", "alsoHead")
            room = room - 1
            for i, s in ipairs(also) do
                local rows = ST.RowsOf(ST.Cut(s))
                if rows > room then hidden = #also - i + 1 break end
                room = room - rows
                add(s, "also")
            end
        end
    end
    if why then add(why, "why") end
    for _, s in ipairs(o.steps or {}) do
        local pair = type(s) == "table"
        local rows = pair and 1 or ST.RowsOf(ST.Cut(s))
        if rows > room then cutAny = true break end
        room = room - rows
        add(pair and s[1] or s, "step")
        if pair then out[#out][3] = s[2] end
    end
    if now then add(now, "now") end
    if clicks then add(clicks, "clicks") end
    if hidden > 0 then out[#out + 1] = { ns.tipRows.More(hidden) .. ". " .. ns.tipRows.HINT, "hint" }
    elseif cutAny then out[#out + 1] = { ns.tipRows.HINT, "hint" } end
    return out
end

ST.COLORS = { label = { 1, 1, 1 }, title = { 1, 0.82, 0.25 }, thing = { 1, 1, 1 }, alsoHead = { 1, 0.82, 0.25 },
    also = { 0.85, 0.85, 0.85 }, why = { 0.85, 0.85, 0.85 }, step = { 0.85, 0.85, 0.85 }, now = { 1, 0.6, 0.4 }, clicks = { 0.55, 0.55, 0.55 }, hint = { 0.5, 0.5, 0.5 } }

-- Is there anything with Ctrl that the overview doesn't say? (No hint where holding it would change nothing.)
function ST.HasMore(goal, members, said)
    local all = {}
    for i, s in ipairs(said) do all[i] = ST.Plain(s) end
    local text = table.concat(all, "\n")
    local tt = ns.nav._textTooltip()
    if not pcall(ns.nav.FillDetails, ns.nav, tt, goal) then return true end
    for i, l in ipairs(tt.lines) do
        local s = ST.Plain(l):gsub("^%s+", ""):gsub("%s+$", "")
        -- (The first line is the title; a count there reads "4 -> 10", here "4 of 10".)
        if i > 1 and s ~= "" and not text:find(ST.Count(s), 1, true) and not text:find(s, 1, true) then return true end
    end
    return members ~= nil
end

-- The overview of a step (or of the area's row it's on) into a tooltip.
-- o: { footer (what clicks do; true: Ctrl has it), label, spot, yards, also = { lines } or nil }
function ST.Overview(tt, goal, o)
    o = o or {}
    local N, MK = ns.nav, ns.markTip
    local members = ns.areas.MembersOf(N.plan, goal)
    if members and #members < 2 then members = nil end
    local kind = ns.theme.kinds[members and (goal.kind or "kill") or N:StopKind(goal)]
    local icon = kind and string.format("|T%s:16:16|t ", kind.icon) or ""
    local spec = { icon = icon, where = MK.Place(goal, o), label = o.label, also = o.also, now = ST.Now(members or { goal }) }
    if members then
        spec.title, spec.things = "In this area", ST.Things(members)
    else
        local title, doing = tostring(goal.title or goal.text or "?"), ST.Do(goal)
        spec.title = title
        spec.level = goal.level and (ns.questLevels and ns.questLevels.For(goal.level, "  ") or string.format("  |cff999999[%d]|r", goal.level)) or nil
        spec.things = doing ~= title and { doing } or {}   -- (a step with no title of its own is all title)
        -- (26.53.258) One line of why, and the quest's other steps: "to where after this?" is asked without a key held.
        spec.why = ns.whyHere.Short(goal)
        local id = ns.takeStep.About(goal)
        spec.steps = id and ns.questTip.Lines(id, { hint = false, here = goal, brief = true, pairs = tt.AddDoubleLine and ns.questTip.NARROW or nil }) or nil
    end
    spec.clicks = type(o.footer) == "string" and o.footer or nil
    local lines = ST.Layout(spec, o.footer == true)
    if lines[#lines][2] ~= "hint" then
        local said = {}
        for i, l in ipairs(lines) do said[i] = l[1] end
        if ST.HasMore(goal, members, said) then lines = ST.Layout(spec, true) end
    end
    for _, l in ipairs(lines) do
        local c = ST.COLORS[l[2]]
        if l[3] then tt:AddDoubleLine(l[1], l[3], c[1], c[2], c[3], c[1], c[2], c[3])
        else tt:AddLine(l[1], c[1], c[2], c[3], l[2] ~= "title" and l[2] ~= "hint") end
    end
end

-- The Flow Tracker's, the Flow Router's and the arrow's tooltip of a step. head: a line above the rest.
function ns.nav:FillTooltip(tt, goal, footer, head)
    if not self.MoreHeld() then return ST.Overview(tt, goal, { footer = footer, label = head }) end
    -- (Its number and how far stand above it here too: nothing goes away as Ctrl goes down.)
    if not head then
        local place = ns.markTip.Place(goal)
        head = place and muted(place) or nil
    end
    self:FillDetails(tt, goal, footer, head)
end

-------------------------------------------------------------------------------
-- Ctrl goes down or up while the mouse stays
-------------------------------------------------------------------------------
local kept, again
-- Whatever shows a step's tooltip says so as it does. fn(owner): shows it again (nil: what the mouse coming over it runs).
function ST.Keep(owner, fn) kept, again = owner, fn end
function ST.CtrlChanged()
    local owner = kept
    if not (owner and GameTooltip:IsShown() and GameTooltip:IsOwned(owner)) then return false end
    local fn = again or owner:GetScript("OnEnter")
    if fn then fn(owner) end
    return fn ~= nil
end
ns.nav.OnCtrl(ST.CtrlChanged)
