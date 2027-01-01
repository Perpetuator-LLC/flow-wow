-------------------------------------------------------------------------------
-- Flow - Quests/QuestSteps.lua
-- A quest's objectives and the route's steps, tied together (26.53.134).
--
-- "How do I correlate the quests with the objectives?" The game's log lists objectives, the Flow Router steps, and nothing
-- said which was which: "You're Hired!" is one quest, "Waylaid Crates delivered" its objective, and the steps were called
-- after neither. In Flow Quest Text each objective now says which step of the route it is ("step 3", the number the Flow
-- Router and the map give it), or why it's none, and a click shows it on the map. So do the hand-in, once it's due, and the pickup of
-- a quest you haven't got.
--
-- The quest line is there too, a line a quest: a click on a quest in Flow Quest Log opened Flow Quest Line as well, one window
-- more for the same quest. That window still opens from a quest's badge, and from the link under the line here.
-------------------------------------------------------------------------------

local _, ns = ...
local QP = {}
ns.questSteps = QP

QP.MARK_SECS = 20    -- how long a step stays lit on the map
QP.AROUND = 3        -- quests of the line shown before and after the one that's open
QP.LINK = "59b3ff"   -- (the blue of Flow's other links)
QP.WHOLE = "Open its quest line in a window of its own"

-- What a step's key is, for a quest: which: an objective's number, "done" (the hand-in), "pickup"
function QP.Key(id, which) return which == "pickup" and ("pickup:" .. id) or (id .. ":" .. which) end
-- (26.53.142) An objective whose thing is in your bank has no step of its own: the one that takes it out stands for it.
-- had: QuestHeld.lua's word for objective i
function QP.Which(i, had) return had == "bank" and "bank" or i end

-- Pure: the step with this key. lists: { { state, steps }, ... }, looked through in order; a step may stand for several
-- (goal.parts). -> { goal, state, n (its place in its list) }, or nil
function QP.Find(key, lists)
    for _, l in ipairs(lists) do
        for n, g in ipairs(l[2] or {}) do
            local is = g.key == key or g.takesQuest ~= nil and key == QP.Key(g.takesQuest, "pickup")   -- (TakeStep.lua)
            for _, part in ipairs(g.parts or {}) do is = is or part.key == key end
            if is then return { goal = g, state = l[1], n = n } end
        end
    end
    return nil
end
-- Why one isn't on the route, in a few words: by WhyOff.lua's code. (Any other: "not on your route", and why with the mouse.)
QP.NONE = "not on your route"
QP.OFF = { after = "after the rest", over = "after the crossing", feeds = "waits for your bank", zones = "after your zones", far = "later", sea = "across the sea" }
-- Pure: what stands behind the objective. short, why: what holds it, in a word or two and whole; off: its code there
function QP.Say(found, short, why, off)
    if not found then return QP.NONE, "Flow has no step for it. Your quest log says how." end
    if found.state == "route" then
        -- (The Flow Router's own number: an area's row has one for all its steps, a quest to pick up has "!2".)
        local label = tostring(found.label or found.n):match("^!?%d+") or tostring(found.n)
        return (label:sub(1, 1) == "!" and "on your route, " or "step ") .. label, nil
    end
    if found.state == "along" then return "comes as you go", "From many mobs around: it comes while you fight there." end
    if found.state == "skipped" then return "skipped", "You skipped this step: " .. ns.nav.CLEAR_SKIP .. "." end
    if found.state == "held" then return "waits: " .. tostring(short), why end
    if off == "bank" then return found.goal and found.goal.toHand and "later" or "waits for your bank", why end   -- (26.53.258)
    return QP.OFF[off or ""] or QP.NONE, why
end

local labels, labelsFor, labelsAt
local function labelOf(n)
    local N = ns.nav
    if labelsFor ~= N.plan or labelsAt ~= N.planVersion then labels, labelsFor, labelsAt = N:PlanLabels(N.plan), N.plan, N.planVersion end
    return labels[n]
end

-- An objective's step as the route is now. -> { words, tip (lines), key (nil: none), map, on (it's on the route), deps (the keys it waits for) }
function QP.Of(id, which)
    local N, WO = ns.nav, ns.whyOff
    local plan, cut = {}, {}
    for i, s in ipairs(N.plan or {}) do plan[i] = s.goal end
    for _, e in pairs(WO.cut or {}) do cut[#cut + 1] = e.goal end
    local key = QP.Key(id, which)
    local found = QP.Find(key, { { "route", plan }, { "along", N.alongGoals }, { "skipped", N.hiddenGoals }, { "held", N.blockedGoals },
        { "off", N:Goals() }, { "off", cut } })
    local g = found and found.goal
    if found and found.state == "route" then found.label = labelOf(found.n) end
    local why, off
    if g and found.state ~= "route" then why, off = WO.Of(g) end
    local words, more = QP.Say(found, g and g.blockedBy and N.ShortBlocked(g), why, off)
    local tip = { g and tostring(g.text or g.title) or nil }
    if more then tip[#tip + 1] = more end
    local map = g and N.GoalMap(g) or nil
    if map then tip[#tip + 1] = "Click: show it on the map." end
    return { words = words, tip = tip, key = g and g.key or nil, map = map, on = found ~= nil and found.state == "route", deps = g and g.deps or nil }
end

-- A click: the step is lit on the map. (The game's own button opens the map, MapOpen.lua; in a fight it's yours to open.)
function QP.Mark(step)
    if not (step and step.key and step.map) then return false end
    ns.mapOverlay:Focus(step.key, QP.MARK_SECS)
    return true
end
function QP.Click(step)
    if QP.Mark(step) and not (WorldMapFrame and WorldMapFrame:IsShown()) then ns:Print("press M: Flow highlights it on your map.") end
end
function QP.Arm(button, step)
    if step and step.key and step.map then pcall(ns.mapOpen.Arm, button, "map", nil, function() QP.Mark(step) end, nil, step.map) end
end

-- Pure: the part of the line to show. -> from, to
function QP.Window(n, at, around)
    local from, to = math.max(1, at - around), math.min(n, at + around)
    if to - from < 2 * around then from = math.max(1, to - 2 * around); to = math.min(n, from + 2 * around) end
    return from, to
end
-- The quest's line: { at, n, before, after (quests left out), rows = { { id, name, n, state, on (the one open) } } }, or nil: it has none
function QP.Line(id)
    local QL = ns.questLine
    local ids, at = QL.ChainOf(id)
    if #ids < 2 then return nil end
    local from, to = QP.Window(#ids, at, QP.AROUND)
    local out = { at = at, n = #ids, before = from - 1, after = #ids - to, rows = {} }
    for i, r in ipairs(QL.Rows({ unpack(ids, from, to) })) do
        out.rows[i] = { id = r.id, name = r.name, n = from + i - 1, state = r.state, on = from + i - 1 == at }
    end
    return out
end

-- The route changed: what the objectives say may have. (Asked twice a second while the text is on screen.)
function QP.Sig()
    local N = ns.nav
    return tostring(N.plan) .. tostring(N.planVersion) .. "/" .. #(N.blockedGoals or {}) .. "/" .. #(N.hiddenGoals or {}) .. "/" .. tostring(ns.onlyQuest.On())
end
