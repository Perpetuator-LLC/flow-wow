-------------------------------------------------------------------------------
-- Flow - Nav/WhyHere.lua
-- Why a step is on the route (26.52.63).
--
-- "When I click on a step, it doesn't show me why it's there. I'm in Hillsbrad Foothills, which is not one of
-- my zones, but Flow had me come here and get 2 quests. I think they're part of dungeons, but I don't know
-- that ... it should tell me why that's in my route. Which of the things I have selected does it currently
-- match? Or maybe there's multiple."
--
-- One answer, W.Of(goal): every reason a step is on the route, the strongest first. Whatever shows it (the
-- step's card and tooltip, an area's row, Flow Quest Line, Flow Quest Text, the diagnostics, the export) uses
-- the same words. The answer comes from what let the step on:
--   * goal.because: what set an errand off, written by the source that made the step ("Your bags are full.").
--     A new source of steps writes its own; a string, or { words, how }.
--   * the player's choices, asked of the same functions the route is cut with: the step they put first, the
--     custom route's lines (Focus.lua), the dungeon runs (D.WhyRuns), a route mode (its `why`), the zones.
--   * goal.forStep, whyFor, helps, before: a step that only gets you to another names it and that one's reason.
-- A planned step with no reason at all is noted as a problem (W.Check): its source has to say why.
--
-- Worked out when it's asked for, never while planning.
-------------------------------------------------------------------------------

local _, ns = ...
local W = {}
ns.whyHere = W

W.LABEL = "Why it's here:"
W.NONE = "Flow didn't note a reason."
W.EVERY = 5          -- seconds between looks for a planned step with no reason
W.PER_LOOK = 4       -- steps looked at each time

-------------------------------------------------------------------------------
-- Pure: the reasons
-------------------------------------------------------------------------------
-- "a", "a and b", "a, b and c"
function W.List(names)
    local n = #names
    if n <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, n - 1) .. " and " .. names[n]
end

-- The runs a quest is for, in one name each: a dungeon's wings together ("Scarlet Monastery Armory and Library").
local function runNames(runs)
    local out, at = {}, {}
    for _, r in ipairs(runs) do
        local name, wing = tostring(r.name), r.wing
        local head = wing and name:sub(-#wing) == wing and name:sub(1, #name - #wing) or nil
        if head and at[head] then
            table.insert(at[head].wings, wing)
        else
            local e = { head = head or name, wings = head and { wing } or nil }
            if head then at[head] = e end
            out[#out + 1] = e
        end
    end
    for i, e in ipairs(out) do out[i] = e.wings and (e.head .. W.List(e.wings)) or e.head end
    return out
end

-- What the quest is to the run. role: D.RoleIn's; other: the quest it leads to.
local function roleWords(role, other, many)
    if role == "own" then return many and ": one of their quests" or ": one of its quests" end
    if not other then return "" end
    if role == "before" then return string.format(": it comes before %s, one of its quests", other) end
    if role == "opens" then return string.format(": handing it in opens %s, one of its quests", other) end
    return string.format(": it leads to %s", other)   -- (a breadcrumb)
end

-- "It's for ..." after "That one: ".
local function lower(words)
    for _, start in ipairs({ "It's ", "It ", "You ", "Your ", "You're ", "The " }) do
        if words:sub(1, #start) == start then return words:sub(1, 1):lower() .. words:sub(2) end
    end
    return words
end

-- f = { picked, asked (its quest was added by name in Flow Planner), custom (its line's title), plan (the route mode's words), owner ("your plan", a route mode's), runs = { { name,
--       wing, dungeon, role, other } }, sea (a dungeon across the sea), class (the spell; true: a quest for your class), boon, because, kind (its tick's name),
--       ticked (the tick that lets such quests on), offered (its giver offers it; Flow's quest data doesn't have it),
--       lead = { text, reason (that step's strongest, or nil) }, quest, pickup, chain, into, along, zone = { name, on, city, any },
--       log, finished, zonesFirst, cross (the continent you cross to next),
--       planHow (what changes the mode's reason), yourRuns (a mode that keeps your runs), purpose (Purpose.lua's sentence) }
-- -> { { code, words, how (what changes it, or nil), dungeon } }, strongest first
function W.Reasons(f)
    local out = {}
    local function add(code, words, how) out[#out + 1] = { code = code, words = words, how = how } return out[#out] end
    if f.picked then add("picked", "You put it first.") end
    if f.asked and not f.picked then add("asked", "You added its quest to your route.", "untick it in Flow Planner") end
    if f.custom then
        add("custom", string.format("It's on your custom route (%s).", f.custom), "right-click it, \"Remove this step and what follows it\"")
    end
    if f.plan then add("plan", f.plan, f.planHow) end
    -- The dungeon runs, those the step means the same thing to together.
    local groups, by = {}, {}
    for _, r in ipairs(f.runs or {}) do
        local id = tostring(r.role) .. "|" .. tostring(r.other)
        if not by[id] then by[id] = { role = r.role, other = r.other, runs = {} }; groups[#groups + 1] = by[id] end
        table.insert(by[id].runs, r)
    end
    for _, g in ipairs(groups) do
        local names, many = W.List(runNames(g.runs)), #g.runs > 1
        local theirs = f.owner and not f.yourRuns
        local r = add("run", string.format("It's for %s, %s %s%s.", names, many and "dungeon runs" or "a dungeon run",
            theirs and ("in " .. f.owner) or "you picked", roleWords(g.role, g.other, many)),
            not theirs and string.format("untick %s in Flow Router, Dungeons", many and "them" or names) or nil)
        r.dungeon = g.runs[1].dungeon
    end
    if f.sea then add("sea", string.format("It's for %s, a dungeon at your level where you're about to cross to, and it's given on this side.", f.sea)) end
    if f.class then add("class", f.class == true and "It's a quest for your class." or string.format("It's your class quest: it leads to %s.", f.class)) end
    if f.boon then add("boon", string.format("It's for the %s: \"Get my XP bonuses\" is on.", f.boon), "untick \"Get my XP bonuses\" in Flow Router, Route includes") end
    -- (26.52.85) What it's needed for, when that isn't said yet: "It's needed for Razorfen Downs."
    if f.purpose and not (f.runs and f.runs[1]) and not f.class and not f.boon then add("need", f.purpose) end
    if f.because then
        local b = type(f.because) == "table" and f.because or { words = f.because }
        add("errand", tostring(b.words), b.how or (f.kind and string.format("untick \"%s\" in Flow Router, Route includes", f.kind)) or nil)
    end
    if f.lead then
        add("lead", string.format("It's on the way to this step: %s.%s", f.lead.text, f.lead.reason and (" That one: " .. lower(f.lead.reason)) or ""))
    end
    local zone = f.quest and f.zone or nil
    local function zoneHow(name) return not f.owner and string.format("untick %s in Flow Router, Zones", name) or nil end
    if f.pickup then
        if zone and zone.on and not zone.city then
            add("zone", zone.any and string.format("It's a quest you can take now in %s, and you haven't picked your zones yet.", zone.name)
                or string.format("It's a quest you can take now in %s, one of %s zones.", zone.name, f.owner and f.owner .. "'s" or "your"),
                zone.any and "pick your zones in Flow Router, Zones" or zoneHow(zone.name))
        elseif f.into then
            add("zone", string.format("It leads into %s, one of %s zones.", f.into, f.owner and f.owner .. "'s" or "your"), zoneHow(f.into))
        elseif f.offered and zone and not zone.city then
            add("offered", "Its giver offers it to you, and Flow's quest data doesn't have it, so your zones don't hold it back.")
        elseif #out == 0 and not f.along and (not zone or f.offered) then
            add("new", "It's a quest you can take now.")
        end
        if f.along then add("along", "You're in the city for other steps anyway.") end
        if f.ticked then
            add("tick", string.format("\"%s\" is ticked.", f.ticked), string.format("untick \"%s\" in Flow Router, Route includes", f.ticked))
        end
        if f.chain then add("chain", "It's the next part of a quest line you're doing.") end
    elseif zone and zone.on and not zone.city and not zone.any then
        add("zone", string.format("It's in %s, one of %s zones.", zone.name, f.owner and f.owner .. "'s" or "your"), zoneHow(zone.name))
    end
    if f.log then
        local outside = zone and not zone.on and not zone.city
        if f.finished then
            add("log", outside and "The quest is done: a finished one is handed in whatever zones you picked." or "The quest is done and ready to hand in.")
        elseif outside and f.cross then
            add("log", string.format("It's a quest in your log: Flow finishes those on this side before you go to %s.", f.cross))
        elseif outside and f.zonesFirst then
            add("log", "It's a quest in your log: with \"Finish each zone before leaving it\" on, those count in any zone.",
                "untick \"Finish each zone before leaving it\" in the Flow menu, Order")
        else
            add("log", "It's a quest in your log.")
        end
    end
    return out
end

-- Pure: "Hillsbrad Foothills isn't one of your zones.", or nil when it is, or zones don't decide this step.
function W.Outside(f)
    local z = f.quest and f.zone
    if not z or z.on or z.city then return nil end
    return string.format("%s isn't one of %s zones.", z.name, f.owner and f.owner .. "'s" or "your")
end

-- Pure: the reasons as one paragraph, without the label.
function W.Text(reasons, f)
    local parts = { W.Outside(f) }
    for _, r in ipairs(reasons) do parts[#parts + 1] = r.words end
    if #reasons == 0 then parts[#parts + 1] = W.NONE end
    return table.concat(parts, " ")
end

-- Pure: what changes it, or nil: the strongest reason's, with all: every reason's.
function W.How(reasons, all)
    local hows, seen = {}, {}
    for _, r in ipairs(reasons) do
        if r.how and not seen[r.how] then
            seen[r.how] = true
            hows[#hows + 1] = r.how
            if not all then break end
        end
    end
    return #hows > 0 and ("To change it: " .. table.concat(hows, "; ") .. ".") or nil
end

-- Pure: the lines for a card or a tooltip. How to change it is said for a step outside your zones, else with Ctrl.
-- -> { lines }, true when Ctrl shows more
function W.Lines(reasons, f, more)
    local muted = ns.theme.muted.hex
    local out = { "|cffffd200" .. W.LABEL .. "|r " .. W.Text(reasons, f) }
    local brief, full = W.How(reasons), W.How(reasons, true)
    local how = (more and full) or (W.Outside(f) and brief) or nil
    if how then out[#out + 1] = "|cff" .. muted .. how .. "|r" end
    return out, full ~= how
end

-------------------------------------------------------------------------------
-- The game's facts
-------------------------------------------------------------------------------
local function find(key)
    if not key then return nil end
    local N = ns.nav
    for _, list in ipairs({ N:Goals() or {}, N.allSteps or {} }) do
        for _, g in ipairs(list) do if g.key == key then return g end end
    end
    return nil
end

-- The step this one gets you to, or nil.
function W.Target(goal)
    local key = goal.forStep or goal.whyFor or goal.helps or goal.before
    return key ~= goal.key and find(key) or nil
end

-- The kinds of quests that are off until you tick them (Goals.lua): a quest there is there for the tick.
W.TICKS = { lowQuests = true, battlegrounds = true }
-- Pure: a tick's name without what it says in brackets.
function W.TickName(label) return (tostring(label):gsub("%s*%(.*$", "")) end

-- What W.Reasons asks, for a step. inner: it's asked for another step's reason (no further than this one).
function W.Facts(goal, inner)
    local N, F, D, RM = ns.nav, ns.focus, ns.dungeons, ns.routeMode
    local key = tostring(goal.key)
    local qid = F.QuestOf(key)
    local mode = RM.On()
    local f = { owner = mode and not mode.custom and tostring(mode.word) or nil, because = goal.because }
    f.picked = ns.picks.Is(key)
    f.asked = qid ~= nil and ns.flowPlan.Wants(qid) or nil
    if mode and not mode.custom then
        f.plan, f.planHow, f.yourRuns = RM.Ask("why", goal), RM.Ask("whyHow"), RM.Ask("yourRuns")
    elseif F.Active() and not F.idle then
        local at = F.LineOf(key)
        if at then f.custom = select(3, F.Sets())[at]
        elseif mode then f.plan = RM.Ask("why", goal) end   -- (what a step of it waits for, the way there)
    end
    f.runs = D.WhyRuns(goal)
    f.sea = goal.seaFor
    -- (A custom route's next quest is made as a class quest is, "leading to" the line's title: Focus.lua F.Filter.)
    f.class = goal.classQuest ~= f.custom and goal.classQuest or goal.questKind == "class" or nil
    if goal.boon then local b = ns:Get("boon", goal.boon); f.boon = b and b.name or tostring(goal.boon) end
    local kind = goal.routeKind and ns:Get("routeKind", goal.routeKind)
    f.kind = kind and W.TickName(kind.label) or nil
    f.pickup = key:find("^pickup:") ~= nil
    f.purpose = qid and ns.questPurpose.Say(qid, tonumber(goal.level)) and ns.questPurpose.Words(ns.questPurpose.For(qid)) or nil
    -- The zones decide about quests only (N.ZONE_PROVIDERS), and are worth a word on a dungeon run's steps.
    f.offered = goal.provider == "newQuests" or nil
    f.ticked = f.pickup and W.TICKS[goal.routeKind or ""] and f.kind or nil
    f.quest = N.ZONE_PROVIDERS[goal.provider or ""] or goal.provider == "dungeon" or f.offered or false
    if f.quest then
        local zone = N.GoalZone(goal)
        if zone then f.zone = { name = tostring(N.ZoneNameOf(zone)), on = N.ZoneOn(zone), city = N.IsCity(zone), any = N.ZonesSel() == nil } end
    end
    f.into, f.along, f.chain = goal.cityInto, goal.cityAlong, goal.chain ~= nil
    f.log = qid ~= nil and not f.pickup and not goal.helping
    f.finished, f.zonesFirst = goal.finished and true or false, N.ZonesFirstOn()
    for _, x in ipairs(ns.crossings.last or {}) do
        for _, k in ipairs(x.hold and x.hold.keys or {}) do if k == key then f.cross = ns.crossings.NAMES[x.toCont] end end
    end
    if not inner then
        local to = W.Target(goal)
        if to then
            local first = W.Reasons(W.Facts(to, true))[1]
            f.lead = { text = tostring(to.text or to.title or to.key), reason = first and first.words }
        end
    end
    return f
end

-- Every reason a step is on the route, strongest first, and the facts they came from.
function W.Of(goal)
    if type(goal) ~= "table" or not goal.key then return {}, {} end
    local ok, reasons, f = pcall(function()
        local facts = W.Facts(goal)
        return W.Reasons(facts), facts
    end)
    if ok then return reasons, f end
    if W.said ~= tostring(reasons) then W.said = tostring(reasons); ns:Log("nav", "why it's here: " .. W.said) end
    return {}, {}
end

-- The strongest reason alone, for the overview of a step's tooltip (26.53.258). -> one line, or nil
function W.Short(goal)
    local first = W.Of(goal)[1]
    return first and ("|cffffd200" .. W.LABEL .. "|r " .. first.words) or nil
end
-- The step's lines (W.Lines), and the same as plain words for the diagnostics: "[run, log] It's for ...".
-- (Nothing for one that isn't on the route and has no reason: a card can be of a step that's only looked at.)
function W.For(goal, more)
    local reasons, f = W.Of(goal)
    if #reasons == 0 then
        local planned = false
        for _, s in ipairs(ns.nav.plan or {}) do if s.goal.key == goal.key then planned = true end end
        if not planned then return nil end
    end
    return W.Lines(reasons, f, more)
end
function W.Plain(goal)
    local reasons, f = W.Of(goal)
    local codes = {}
    for _, r in ipairs(reasons) do codes[#codes + 1] = r.code end
    return string.format("[%s] %s", #codes > 0 and table.concat(codes, ", ") or "none", W.Text(reasons, f)), #reasons
end

-- The step of a quest that's on the route: the one it was opened from, else its first in the plan, else any of it.
function W.StepOf(qid, key)
    local plan = {}
    for _, s in ipairs(ns.nav.plan or {}) do plan[#plan + 1] = s.goal end
    local best
    for _, list in ipairs({ plan, ns.nav:Goals() or {} }) do
        for _, g in ipairs(list) do
            if key and g.key == key and ns.focus.QuestOf(key) == qid then return g end
            if not best and ns.focus.QuestOf(g.key) == qid then best = g end
        end
    end
    return best
end

ns:Register("stepNote", "whyHere", { order = 5, lines = W.For })

-------------------------------------------------------------------------------
-- A planned step with no reason: noted, so its source gets one
-------------------------------------------------------------------------------
-- Pure: which of the plan's steps are still to look at, at most n. judged: { [key] = true (fine or noted) }
function W.ToJudge(plan, judged, n)
    local out = {}
    for _, s in ipairs(plan or {}) do
        if #out >= n then break end
        if s.goal and s.goal.key and judged[s.goal.key] ~= true then out[#out + 1] = s.goal end
    end
    return out
end
local judged = {}
-- One look. A step with none is asked once more later: a choice changed a moment ago leaves its step there until the
-- route is planned again. -> how many were noted
function W.Check(plan, seen, note)
    local n = 0
    for _, g in ipairs(W.ToJudge(plan, seen, W.PER_LOOK)) do
        if #W.Of(g) > 0 then seen[g.key] = true
        elseif seen[g.key] == "none" then
            seen[g.key], n = true, n + 1
            note("route", "why it's here", string.format("a step from \"%s\" (%s) is on the route with no reason", tostring(g.provider or "?"),
                tostring(g.key):match("^(%a[%a_]*):") or "a quest's"))
        else seen[g.key] = "none" end
    end
    return n
end
ns:OnLoad(function()
    ns.perf.Every(W.EVERY, "why it's here: steps with no reason (every 5 s)", function()
        if ns.tests and ns.tests.running then return end
        W.Check(ns.nav.plan, judged, ns.problems.Note)
    end, { calm = true, outside = true })
end)
