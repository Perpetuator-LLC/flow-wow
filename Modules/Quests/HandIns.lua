-------------------------------------------------------------------------------
-- Flow - Quests/HandIns.lua
-- A finished quest is always handed in (26.52.13).
--
-- "It says tidy up your quest log. 5 finished quests from your route doesn't show ... We just go turn them
-- in, even if they're low XP, or maybe they're just part of a chain."
--
-- Those five were handed in across the sea and waited behind the zeppelin, but nothing said so. And a look
-- at every rule that takes steps off the route found some that really could lose a finished quest's
-- hand-in: a zone you haven't picked, the Battlegrounds tick (off from the start), a rival quest, the 30
-- nearest steps the planner weighs (where little XP pushed it further back), and a flight step that was
-- off the route. So a hand-in with nothing left to do before it is marked goal.finished (Goals.lua), and
-- those rules leave it alone. Only a crossing, or something you chose yourself, may delay it.
--
-- N:Collect tells H.Left what is left after each of its cuts, so every finished hand-in that went says
-- which cut took it, a cut added later too: Flow Quest Log, its Tidy up view and Flow Improvements read
-- where each one stands from H.Stand.
-------------------------------------------------------------------------------

local _, ns = ...
local H = {}
ns.handIns = H

-- What each cut of N:Collect means for a finished hand-in. state:
--   "you"   you chose it: said in the Tidy up view, never nagged about
--   "wait"  it comes by itself
--   "none"  no way onto the route: Flow Improvements says so, with the reason
-- bug: a cut that must never take one (it goes on the problems list).
H.STAGES = {
    kinds = { state = "you", why = "Current quests is unticked (Flow menu, Route)" },
    run = { state = "you", why = "your route is only the dungeon run now" },
    custom = { state = "you", why = "your custom route leaves it out" },
    party = { state = "you", why = "your route is only a party member's quests now" },
    inside = { state = "wait", why = "you're in a dungeon: it's back on your route once you're out" },
    hidden = { state = "you", why = "you skipped its step (" .. ns.nav.CLEAR_SKIP .. ")" },
    order = { state = "you", why = "what your route is set to go for leaves it out (Flow Router)" },
    round = { state = "wait", why = "you're on a trip there and back: it's on your route again once you're home" },   -- (RoundTrip.lua)
    held = { state = "none", why = "its step is held" },
    zones = { state = "none", why = "Flow left it out by mistake (/flow problems)", bug = true },
}

-- Pure: is this step a finished quest's hand-in?
function H.Is(g) return type(g) == "table" and g.finished == true end

-- Pure: the finished hand-ins of a list, to watch through the cuts. nil when there are none.
function H.Watch(list)
    local w
    for _, g in ipairs(list or {}) do
        if H.Is(g) and type(g.key) == "string" then
            w = w or { on = {}, off = {} }
            w.on[g.key] = g
        end
    end
    return w
end
-- Pure: after a cut: those no longer in `list` are off the route, by `stage`.
function H.Left(w, stage, list)
    if not (w and next(w.on)) then return end
    local here = {}
    for _, g in ipairs(list or {}) do if g.key then here[g.key] = true end end
    for key, g in pairs(w.on) do
        if not here[key] then
            w.off[key] = { goal = g, stage = stage }
            w.on[key] = nil
        end
    end
end
-- Pure: the ones a cut took that must never take one: { key, ... }.
function H.Mistakes(off)
    local out = {}
    for key, e in pairs(off or {}) do
        local s = H.STAGES[e.stage]
        if s and s.bug then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end
-- The end of a gathering (Nav.lua): kept for Flow Quest Log, and a mistake noted.
function H.Done(w)
    H.off = w and w.off or {}
    for _, key in ipairs(H.Mistakes(H.off)) do
        local e = H.off[key]
        if ns.problems and ns.problems.Note then
            pcall(ns.problems.Note, "route", "finished quest", "a finished quest's hand-in left the route by the cut: " .. tostring(e.stage))
        end
    end
end
H.off = {}

-- Pure: a crossing step's words without what it's for: "Zeppelin to Undercity".
function H.CrossingName(text)
    return (tostring(text or "the crossing"):gsub("%s*%b()%s*$", ""):gsub(", for [^,]*$", ""))
end

-- Pure: where a finished quest's hand-in stands. i = {
--   onRoute, off ({ goal, stage }: H.off's), routed (it's among the route's steps), away (the continent's name when
--   it's across the sea), crossing (that crossing step's text, on the route), crossingHidden, crossingsOff,
--   read (Flow has gathered your steps) }
-- -> state ("route" | "wait" | "you" | "none"), why (nil: on the route), the crossing it waits for (or nil)
function H.Stand(i)
    if i.onRoute then return "route" end
    if i.off then
        if i.mode then return "you", i.mode end   -- (26.53.201: professions mode took it off, no tick of yours)
        local s = H.STAGES[i.off.stage] or H.STAGES.held
        local why = i.off.goal and i.off.goal.blockedBy
        if s == H.STAGES.held and type(why) == "string" then return s.state, (why:gsub("%.%s*$", "")) end
        return s.state, s.why
    end
    if i.routed then
        if not i.away then return "wait", "later on your route" end
        if i.crossing then
            local name = H.CrossingName(i.crossing)
            return "wait", "waits for your crossing (" .. name .. ")", name
        end
        if i.crossingHidden then return "you", "you skipped the crossing to " .. i.away .. " (" .. ns.nav.CLEAR_SKIP .. ")" end
        if i.crossingsOff then return "none", "it's in " .. i.away .. ", and crossings are unticked (Flow menu, Route)" end
        return "none", "it's in " .. i.away .. ", and Flow knows no way over from here"
    end
    if not i.read then return "wait", "Flow is still reading your quests" end
    return "none", "Flow has no step for it: your quest log says who takes it"
end

-- Pure: "Source of Power, The Grave Knight and 3 more". titles: names; max: how many are named.
function H.Names(titles, max)
    local n, shown = #(titles or {}), {}
    max = max or 8
    for k = 1, math.min(max, n) do shown[k] = tostring(titles[k]) end
    return table.concat(shown, ", ") .. (n > max and string.format(" and %d more", n - max) or "")
end
-- Pure: "5 finished quests to hand in there: Source of Power, ...", or nil for none.
function H.ThereWords(titles, max)
    local n = #(titles or {})
    if n == 0 then return nil end
    return string.format("%d finished quest%s to hand in there: %s", n, n == 1 and "" or "s", H.Names(titles, max))
end
-- Pure: a crossing step's lines for what waits over there: the finished quests by name first, then up to
-- five of the other steps. goals: those steps; where: the continent.
function H.CrossingLines(goals, where)
    local titles, rest, n = {}, {}, #(goals or {})
    for _, g in ipairs(goals or {}) do
        if H.Is(g) then titles[#titles + 1] = g.title or g.text or g.key
        else rest[#rest + 1] = "- " .. tostring(g.text or g.title or g.key) end
    end
    local out = { H.ThereWords(titles) }
    out[#out + 1] = string.format("%d step%s of yours %s in %s, where the route can't take you on foot%s", n, n == 1 and "" or "s",
        n == 1 and "is" or "are", where or "another continent", #rest == 0 and "." or (#titles > 0 and ". The others:" or ":"))
    for k = 1, math.min(5, #rest) do out[#out + 1] = rest[k] end
    if #rest > 5 then out[#out + 1] = string.format("- and %d more", #rest - 5) end
    return out
end

-- From the game: H.Stand for a quest in your log. planned: { [key] = true }; cont, myCont: the hand-in's
-- continent and yours (nil: not known); had: QuestHeld.lua's "bank" | "mail" | "both", when that's all it still asks for.
function H.Now(id, planned, cont, myCont, had)
    local N, C = ns.nav, ns.crossings
    local goals = N and N.Goals and N:Goals() or {}
    local done, wp = id .. ":done", id .. ":wp"
    -- (26.53.142) The game calls that one unfinished, so its hand-in isn't watched through the cuts: the step that's held says why.
    if had and not (planned[done] or planned[wp]) then
        for _, g in ipairs(N and N.blockedGoals or {}) do
            if g.key == done and g.blockedBy then
                return ns.bankFetch.Skipped(id) and "you" or g.blockedShort == ns.questHeld.WORDS.mail and "wait" or "none", (g.blockedBy:gsub("%.%s*$", ""))
            end
        end
        local waits = ns.bankFetch.WaitWhy(done)   -- (26.53.217)
        if waits then return "wait", waits end
        local cut = ns.whyOff.cut[done]
        if cut and cut.stage == "zones" then return "you", ns.whyOff.STAGES.zones end
        if cut then return H.Stand({ off = cut, mode = ns.whyOff.ProfMode(cut.stage, cut.goal) }) end
    end
    local i = { off = H.off[done] or H.off[wp], onRoute = planned[done] or planned[wp], read = #goals > 0 or #(N and N.blockedGoals or {}) > 0 }
    i.mode = i.off and ns.whyOff.ProfMode(i.off.stage, i.off.goal) or nil
    for _, g in ipairs(goals) do if g.key == done or g.key == wp then i.routed = true break end end
    if not (i.off or i.routed or i.onRoute) then
        -- (Finished since the last gathering: its step is still held as unfinished.)
        for _, g in ipairs(N and N.blockedGoals or {}) do if g.key == done and not H.Is(g) then i.read = false end end
    end
    if cont ~= nil and myCont ~= nil and cont ~= myCont then
        i.away = C and C.NAMES and C.NAMES[cont] or "another continent"
        local step = C and C.StepFor and C.StepFor(cont, goals)
        i.crossing = step and (step.text or step.title) or nil
        i.crossingHidden = C and C.StepFor and C.StepFor(cont, N and N.hiddenGoals) ~= nil or nil
        i.crossingsOff = not (C and C.On and C.On() and N and N:Includes("crossings")) or nil
    end
    return H.Stand(i)
end
