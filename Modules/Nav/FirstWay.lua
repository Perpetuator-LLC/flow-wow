-------------------------------------------------------------------------------
-- Flow - Nav/FirstWay.lua
-- The arrow in the first seconds after a login or a /reload.
--
-- "There's a flow text thing that shows above the arrow ... It looks like we're trying to hide something. It's just not
-- necessary." A picture played on the arrow for 4.6 seconds: FLOW on a dark patch, the ring spinning. It's gone (26.53.151).
-- It did hide something, though: the quest data comes in late and your quests a few at a time, so a route made at once has
-- a handful of steps, and the arrow would point at one of those and turn away a second later.
--
-- So until the first step is known there's no arrow at all, only its two lines of text: "Flow", and what it waits for.
-- The wait is as long as what it waits for, and never longer than W.MOST:
--   quests   Questie is installed and can't be read yet
--   log, done, steps: your quest log, the quests you've done, or the steps made from them aren't all in (RouteReady.lua)
--   run      the step you were on at logout is your dungeon run's, and its quests aren't worked out yet (W.RUN at most)
--   steps    the steps haven't been gathered once with it
--   last     the step you were on at logout isn't among them yet (W.LATE after that gathering: then it's done, or gone)
--   order    the route is being put in order (PlanJob.lua)
-- Which step leads then is for the planner and LoginPromise.lua. Your corpse, your own waypoint and someone you follow
-- need none of it: the arrow points there at once. New to Flow: no arrow before you walk (Reveal.lua). In a dungeon: its panel
-- (InsideView.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local W = { MOST = 10, LATE = 3, RUN = 20, LOOK = 0.5 }
ns.firstWay = W

W.WORDS = {
    quests = "Questie is starting up",
    log = "Reading your quest log",
    done = "Reading which quests you've done",
    run = "Getting your dungeon run ready",
    steps = "Looking through your quests",
    last = "Looking for the step you were on",
    order = "Planning your route",
}

-- Pure: what the arrow waits for, or nil: nothing. o: { since = seconds since the world was there, starting = Questie is there
-- and can't be read yet (or which of W.WORDS isn't in), gathered = seconds since the first gathering with it (nil: none yet), owed = the
-- step first at logout isn't on the route yet, run = and it's one of a dungeon run that isn't worked out }
function W.Why(o)
    if o.owed and o.run and (o.since or 0) <= W.RUN then return "run" end
    if (o.since or 0) > W.MOST then return nil end
    if o.starting then return W.WORDS[o.starting] and o.starting or "quests" end
    if not o.gathered then return "steps" end
    if o.owed and o.gathered < W.LATE then return "last" end
    return nil
end

function W.QuestieInstalled()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not loaded then return false end
    local ok, yes = pcall(loaded, "Questie")
    return ok and yes and true or false
end

-- Is the step first at logout still to come? (LoginPromise.lua)
function W.Owed()
    local present = {}
    for _, g in ipairs(ns.nav:Goals()) do if g.key then present[g.key] = true end end
    local _, owed = ns.loginPromise.Pending(present, time())
    return owed
end

-- Is that one a dungeon run's, which has no steps before its quests are worked out? (A pick-up may be: it's waited for too.)
function W.OwedRun()
    local L = ns.loginPromise.login
    local key = L and L.rec and L.rec.key
    return type(key) == "string" and (key:find("^dungeon:") or key:find("^pickup:")) ~= nil and not ns.routeReady.RunsRead()
end
-- Still waiting for the first step? (The Flow Tracker's and the map's words: RouteReady.lua.)
function W.Waiting() return not W.over and W.world ~= nil and GetTime() - W.world <= W.RUN end

-- From the arrow's own look (Nav.lua), before it asks for a step: what it waits for, or nil.
function W.Waits()
    if W.over then return nil end
    local N, now = ns.nav, GetTime()
    local starting = not ns.quests:Source() and W.QuestieInstalled() or ns.routeReady.Half() or false
    if starting then W.late = true
    elseif W.late then
        -- (It can be read now: what was gathered without it doesn't count.)
        W.late, W.readyAt = nil, now
        N.RequestCollect("the quest data can be read")
    end
    -- (The first gathering with it: a later one doesn't make the wait begin again.)
    local at = N.gatheredAt
    if at and W.readyAt and at <= W.readyAt then at = nil end
    if not starting then W.firstAt = W.firstAt or at end
    at = W.firstAt
    local owed = at and W.Owed()
    return W.Why({ since = W.world and now - W.world or 0, starting = starting, gathered = at and now - at, owed = owed, run = owed and W.OwedRun() })
end

-- And with what it found. choice: the step (or your waypoint, or who you follow), or nil; wait: what W.Waits said.
-- -> true: nothing to point at yet, and the text says so
function W.Say(f, choice, wait)
    if W.over then return false end
    if choice then
        if not wait then W.over = true end   -- (a waypoint of yours in the meantime: the route is still to come)
        return false
    end
    if not wait and ns.planJob.Is("route") then wait = "order" end
    if not wait then W.over = true return false end
    f.text:SetText("|cffffd200Flow|r")
    f.sub:SetText(W.WORDS[wait])
    f.arrow:Hide()
    f.arrow.atOnce = true   -- (when it comes it points the way at once: it doesn't swing round to it)
    if f.prof then f.prof:Hide() end
    f:Show()
    ns.perf.Later(W.LOOK, ns.nav.Poke)
    return true
end

ns:On("PLAYER_ENTERING_WORLD", function()
    if W.world then return end
    W.world = GetTime()
    ns.nav.Poke()
end)

-- (The picture's own switch.)
ns:OnLoad(function(saved) saved.splash = nil end)
