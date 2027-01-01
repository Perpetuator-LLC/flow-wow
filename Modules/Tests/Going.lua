-------------------------------------------------------------------------------
-- Flow - Tests/Going.lua
-- Self-tests for Modules/Going.lua (26.53.149): a flight, a mount or a swim while the tests run isn't theirs. They say how
-- you're getting about with ns.going.stand, never by standing in for the game's functions.
-------------------------------------------------------------------------------

local _, ns = ...
local with = ns.tests.With
local G = ns.going

ns:Register("test", "going: a self-test starts standing on the ground, whatever carries you, and may ride or fly itself", function(t)
    local function none() return not (G.Flight() or G.Flying() or G.Air() or G.Mounted() or G.Swimming()) and G.Speed() == 0 end
    t:ok(G.stand == G.STILL and next(G.STILL) == nil and none(), "no flight, no mount, no swim, standing still")
    local acc = { passed = 0, failed = 0, checks = 0, out = {} }
    local mine, seen = { flight = true, speed = 30 }, nil
    with(G, "stand", mine, function()   -- (as if you were on a flight when the self-tests run)
        t:ok(G.Flight() and G.Air() and G.Speed() == 30 and not G.Mounted(), "what it says, and nothing else")
        ns.tests.RunOne("test: going", function(tt)
            seen = none()
            G.stand = { swimming = true }
            tt:ok(true, "ran")
            error("stopped here", 0)
        end, acc)
        t:ok(seen == true, "a test run up there stands on the ground")
        t:ok(G.stand == mine, "and you're back on your flight after it, also when it stopped half-way")
    end)
    with(G, "stand", { flying = true }, function() t:ok(G.Air() and not G.Flight(), "flying yourself is in the air, and no flight") end)
    -- Out of a test the game is asked: yes, no, or nothing when it won't say.
    with(G, "stand", nil, function()
        for _, k in ipairs({ "Flight", "Flying", "Mounted", "Swimming" }) do
            local v = G[k]()
            t:ok(v == nil or type(v) == "boolean", k .. ": a plain yes or no from the game, or nothing")
        end
        local v = G.Speed()
        t:ok(v == nil or type(v) == "number", "and a plain speed")
    end)
end)

ns:Register("test", "going: each part of Flow goes by it: no way, no buffs and no button 1 on a flight, as on the ground else", function(t)
    local N, T, P, FM, LS, E, BI, BC, KS = ns.nav, ns.transit, ns.minimapPin, ns.focusMode, ns.learnedSpots, ns.rotation, ns.buffItems, ns.buffCycle, ns.keyStays
    local here, there = { cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 5000, wy = 0 }
    for _, w in ipairs({ { "on the ground", {} }, { "on a flight", { flight = true, speed = 30 } }, { "riding", { mounted = true, speed = 14 } } }) do
        local name, stand = w[1], w[2]
        local flight, ride = stand.flight == true, stand.mounted == true
        with(G, "stand", stand, function() with(N, "lastSpeed", nil, function()
            t:ok(N.OnFlight() == flight and P.OnFlight() == flight and FM.OnTaxi() == flight, name .. ": on a flight?")
            t:eq(E.Mounted(), ride, name .. ": mounted?")
            if flight then t:eq(LS.Busy(), true, name .. ": busy") end
            local asked = false
            with(T, "Masters", function() asked = true return {} end, function() t:runs("a way to a step", T.Now, here, there, 5000, 7, true) end)
            t:eq(asked, not flight, name .. ": a way is looked for")
            t:eq(N.TravelSpeed(), ride and 14 or N.RUN_SPEED, name .. ": your own speed, never the flight's")
            t:eq(BI.Speed(), stand.speed or 0, name .. ": how fast you go")
            with(BC, "stand", nil, function()
                BC.ForgetState()
                local s = BC.State()
                t:ok(s.taxi == flight and s.mounted == ride, name .. ": what the buffs go by")
            end)
            BC.ForgetState()
            with(ns.fightOrder, "Enemy", function() return true end, function() with(ns.buttonPreview, "TargetStep", function() return { spell = "Wrath" } end, function()
                if not (UnitIsDeadOrGhost and ns.api.Safe(UnitIsDeadOrGhost("player"))) then
                    t:eq(KS.Now(nil, false) ~= nil, not flight, name .. ": button 1 with an enemy targeted")
                end
            end) end)
        end) end)
    end
end)

ns:Register("test", "going: the flight you're on, where it lands and how fast you last moved are back after a test", function(t)
    local N, AP = ns.nav, ns.aloftPlan
    local trip = { from = "A", to = "B", start = 1, begun = true }
    local plan, ship = { trip = trip, planned = true, to = "B", kind = "flight" }, { key = "org-uc", at = 1 }
    local saved = ns.db.nav
    with(N, "taxiTrip", trip, function() with(saved, "taxiTrip", trip, function() with(N, "lastSpeed", 11, function()
    with(AP, "state", plan, function() with(AP, "aboard", ship, function()
        local seen
        ns.tests.RunOne("test: going", function()
            seen = { N.taxiTrip == nil, saved.taxiTrip == nil, N.lastSpeed == nil, AP.state == nil, AP.aboard == nil }
            -- (What a test may run: the plan as on the ground, and a look at whether you're on a flight.)
            AP.Before({ cont = 1, wx = 0, wy = 0 }, true)
            N.NoteTaxi(false, 5, nil, saved)
            N.lastSpeed = 7
        end, { passed = 0, failed = 0, checks = 0, out = {} })
        for i, what in ipairs({ "no flight", "none saved", "no speed of yours", "no plan for a landing", "on no ship" }) do t:ok(seen and seen[i], "in a test: " .. what) end
        t:ok(N.taxiTrip == trip and saved.taxiTrip == trip, "your flight is still yours")
        t:ok(AP.state == plan and AP.aboard == ship, "planned from where it lands, as before")
        t:eq(N.lastSpeed, 11, "and your speed")
    end) end)
    end) end) end)
end)
