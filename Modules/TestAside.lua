-------------------------------------------------------------------------------
-- Flow - TestAside.lua
-- What you're in the middle of, put aside while a self-test runs and put back exactly after it (26.53.12).
--
-- On 28 Dec a druid reloaded in Moonglade, on a trip there and back (RoundTrip.lua). Three self-tests failed, and none of
-- them for a fault in Flow: one asked where the class trainer step goes and got the trip's own trainer; two put a
-- made-up step of the Eastern Kingdoms first and got the crossing that leads there, as a player would. The second is
-- worse than a failure: that test's click ran for real, so it left a custom route of one quest in the saved data. The
-- self-tests run at a reload before the step you were on and your picks are saved (Diag.lua comes before Nav/ in
-- Flow.toc), so what a test leaves behind is what you find when you're back.
--
-- So every test starts with nothing under way, wherever you stand, and none can end or change yours: ns.tests.RunOne calls
-- A.Take before a test and A.Back after it, and so does the mending of a test the game stopped (TestRun.lua R.MendLight).
-- A part of Flow with a state of this kind registers it here or in its own file:
--
--   ns:Register("testAside", key, {
--     of = fn() -> the table it's in,
--     none = { names },     -- nothing (nil) during a test
--     empty = { names },    -- an empty table of its own during a test
--     keep = { names },     -- as it is during a test, put back after it when the test left another
--     start = fn(tbl),      -- after those, for what's neither
--   })
--
-- What isn't a value in a table (26.53.48: the keys Flow has bound, Rotation/Binds.lua) says how instead:
--
--   ns:Register("testAside", key, {
--     take = fn() -> what's there now,
--     back = fn(that) -> nil, or what of it a test had changed, in words (put back by then),
--   })
--
-- Only which value a name holds is put back, not what a test changed inside a table it was given (keep): a test that
-- writes into one of yours stands its own in, as ever.
-------------------------------------------------------------------------------

local _, ns = ...
local A = {}
ns.testAside = A

-- The trip there and back, the picks, the custom route, a crossing or a flight you've set off with, the step you've arrived at.
-- (26.53.49) And how you've folded the Flow Router: with "On your way" folded it has no line and no tabs for your professions,
-- and five tests that point at them failed (29 Dec). The Router is open and unfolded in a test, no drawer kept open.
-- (26.53.77) And the dungeon runs you've ticked: The Drowned City was on the route (30 Dec), so a test's Flow Router, standing on
-- the other continent, had its steps under the test's own ("away" rows), one more than the test had put there.
ns:Register("testAside", "nav saved", {
    of = function() return ns.db and ns.db.nav end,
    none = { "roundTrip", "roundDone", "selectedKey", "picks", "trip", "arrivedHold", "mapListCollapsed", "wayFolded", "profPinned",
        "dungeonOnly", "dungeonGo", "taxiTrip" },
    empty = { "focus", "focusLog", "hidden", "dungeonIn", "dungeonRun" },   -- (dungeonIn: the dungeon you're in or just left)
    keep = { "sorter", "baseSorter" },
    -- (A custom route without its lines is your usual order, as at a load: Focus.lua.)
    start = function(nav) if nav.sorter == "custom" or nav.sorter == "selected" then nav.sorter = nav.baseSorter end end,
})
ns:Register("testAside", "nav", {
    of = function() return ns.nav end,
    none = { "selection", "trip", "keepBack", "addFirst", "addFree", "addingCustom", "taxiTrip", "lastSpeed", "looking" },
    keep = { "plan", "blockedGoals", "hiddenGoals", "profGoals", "alongGoals", "allSteps", "allGathered" },
})
-- (26.53.215) Auto as you have it: its zones, and what you had put first before it. What a test clicks is said to one that's off.
ns:Register("testAside", "focus", { of = function() return ns.db end, empty = { "focusMode" } })
ns:Register("testAside", "focus, a zone asked for", { of = function() return ns.focusMode end, none = { "asking" } })   -- (26.53.307)
-- (26.53.314) The run you said yes to, and what Auto last looked at for its dungeon.
ns:Register("testAside", "auto, the dungeon", { of = function() return ns.autoDungeons end, none = { "seen", "holds", "outAt" }, empty = { "on" } })
-- (26.53.149) The flight or the ship you're on: Going.lua says you stand on the ground, and a plan made with that would be the one
-- kept for your landing. (taxiTrip and lastSpeed, above: the flight itself, and how fast you last moved.)
ns:Register("testAside", "aloft", { of = function() return ns.aloftPlan end, none = { "state", "aboard" } })
ns:Register("testAside", "round trip", { of = function() return ns.roundTrip end, none = { "on", "rows", "why" } })
-- (last: with no crossing on the route a step of the other continent is picked like any other, whichever one you're on.)
ns:Register("testAside", "crossings", { of = function() return ns.crossings end, none = { "last", "ride", "offNow" }, keep = { "weighed" } })
ns:Register("testAside", "picks", { of = function() return ns.picks end, none = { "before", "news" } })
ns:Register("testAside", "custom route", { of = function() return ns.focus end, none = { "idle", "stuck", "empty", "all" } })
ns:Register("testAside", "route watch", { of = function() return ns.routeWatch end, none = { "held", "heldText", "sinceKey", "since", "forced", "trip0" } })
ns:Register("testAside", "route settle", { of = function() return ns.routeSettle end, none = { "pending", "frozen" } })
ns:Register("testAside", "beside", { of = function() return ns.beside end, none = { "owed" } })
ns:Register("testAside", "login", { of = function() return ns.loginPromise end, none = { "login" } })

local list, takers
function A.Forget() list = nil end   -- (a test that registers one)
local function all()
    if not list then
        list, takers = {}, {}
        for key, def in ns:Each("testAside") do
            if def.take then takers[#takers + 1] = { key = key, def = def } else list[#list + 1] = def end
        end
    end
    return list, takers
end

-- The tests running now (one, or a test that runs another): what each put aside, as table, name, value one after
-- another. (The lists are used again for the next test: a run is 2,700 of them.)
local open, depth = {}, 0
local function note(kept, n, tbl, names)
    for i = 1, #names do
        local k = names[i]
        kept[n + 1], kept[n + 2], kept[n + 3] = tbl, k, tbl[k]
        n = n + 3
    end
    return n
end
local NONE = {}
-- Puts it all aside. -> how many are open
function A.Take()
    local defs, takes = all()
    local kept, n = open[depth + 1] or {}, 0
    local took = kept.took or {}
    kept.took, took.by = took, takes
    for i = 1, #takes do took[i] = takes[i].def.take() end
    for i = 1, #defs do
        local def = defs[i]
        local tbl = def.of()
        if type(tbl) == "table" then
            n = note(kept, n, tbl, def.none or NONE)
            n = note(kept, n, tbl, def.empty or NONE)
            n = note(kept, n, tbl, def.keep or NONE)
        end
    end
    kept.n, kept.goals = n, ns.nav._Goals()
    -- (On the list before anything is changed: stopped half-way, all of it still goes back.)
    depth = depth + 1
    open[depth] = kept
    for i = 1, #defs do
        local def = defs[i]
        local tbl = def.of()
        if type(tbl) == "table" then
            for _, k in ipairs(def.none or NONE) do if tbl[k] ~= nil then tbl[k] = nil end end
            for _, k in ipairs(def.empty or NONE) do tbl[k] = {} end
            if def.start then def.start(tbl) end
        end
    end
    return depth
end
-- Puts back what the last A.Take put aside, whatever the test made of it. -> true when there was one, and what the
-- `back`s say the test had changed: { [key] = words }, or nil
function A.Back()
    local kept = open[depth]
    if depth == 0 then return false end
    for i = 1, kept.n, 3 do
        local tbl, k, v = kept[i], kept[i + 1], kept[i + 2]
        if tbl[k] ~= v then tbl[k] = v end
        kept[i + 2] = nil
    end
    if ns.nav._Goals() ~= kept.goals then
        ns.nav._Goals(kept.goals)
        ns.nav.planDirty = true   -- (the route's windows may show the test's steps: drawn again from yours)
    end
    kept.goals = nil
    depth = depth - 1
    -- (Last: these go by your settings, which are back by now.)
    local took, left = kept.took, nil
    for i, e in ipairs(took.by) do
        local ok, words = pcall(e.def.back, took[i])
        took[i] = nil
        if not ok then words = "not put back: " .. tostring(words) end
        if words then left = left or {}; left[e.key] = words end
    end
    return true, left
end
-- Every one still open, from the n-th (the game stopped the run: all). -> how many
function A.BackAll(from)
    local n = 0
    while depth >= (from or 1) and A.Back() do n = n + 1 end
    return n
end
