-- Self-tests for "are you in a dungeon?" (Modules/Inside.lua, 26.53.27). Same harness as Modules/Tests.lua. They say where
-- you are with Flow's own ns.inside.stand, never by standing in for the game's functions.

local _, ns = ...
local with = ns.tests.With
local I = ns.inside

ns:Register("test", "inside: a self-test starts outside, wherever you really are, and may stand in a dungeon of its own", function(t)
    t:ok(I.stand == I.OUTSIDE and not I.Where() and select(2, I.Where()) == "none", "outside")
    local mine = { kind = "party", name = "Razorfen Downs", difficulty = 1, id = 129 }
    local acc = { passed = 0, failed = 0, checks = 0, out = {} }
    local seen
    with(I, "stand", mine, function()     -- (as if you were in there when the self-tests run)
        ns.tests.RunOne("test: inside", function(tt)
            seen = I.stand
            I.stand = { kind = "raid" }
            tt:ok(true, "ran")
            error("stopped here", 0)
        end, acc)
        t:ok(seen == I.OUTSIDE, "a test run in there is outside")
        t:ok(I.stand == mine, "and you're back in there after it, also when it stopped half-way")
    end)
    t:ok(type(select(2, I.Where())) == "string", "it always says which kind")
    with(I, "stand", nil, function()
        local inside, kind = I.Where()
        t:ok(type(inside) == "boolean" and type(kind) == "string", "the game's own answer is a plain yes or no, and a kind")
    end)
end)

ns:Register("test", "inside: each part of Flow keeps what it means by a dungeon", function(t)
    local DM, L, FM, BI, R = ns.dungeonMap, ns.look, ns.focusMode, ns.buffItems, ns.meterRuns
    -- For each place: Flow Dungeon Map and food before a fight (a dungeon or a raid), a run (Flow Meters' own kinds), nothing
    -- judged and no quest XP counted (anything inside), and light mode.
    for _, w in ipairs({ { "none" }, { "party", true, true }, { "raid", true, true }, { "pvp", false, true }, { "arena", false, true } }) do
        local kind, fights, inside = w[1], w[2] or false, w[3] or false
        with(I, "stand", { kind = kind, name = "A place", difficulty = 1, id = 129, map = 7 }, function()
            t:eq(I.Where(), inside, kind .. ": inside")
            local name, map = DM.Inside()
            t:eq(name, fights and "A place" or nil, kind .. ": Flow Dungeon Map")
            t:eq(map, fights and 7 or nil, kind .. ": its map")
            t:eq(BI.InDungeon(), fights, kind .. ": a fight ahead")
            t:eq(FM.Inside(), inside, kind .. ": the route isn't judged")
            t:eq(L.Place(), inside and "129" or "", kind .. ": which one")
            local run, id = R.Where()
            t:eq(run, inside and R.RUN_KIND[kind] and true or false, kind .. ": a run")
            if run then t:eq(id, 129, kind .. ": its number") end
            t:eq(ns.fight:Info().inInstance, inside, kind .. ": the kind of fight")
        end)
    end
end)

ns:Register("test", "inside: light mode isn't carried from where you are into a self-test, nor back", function(t)
    local why = ns.liteWhy
    with(ns.db.perf, "lite", nil, function()
        -- (All within the second an answer is kept for. By the reason: you may be in a raid group while this runs.)
        local function ask(kind) return with(I, "stand", { kind = kind }, function() ns.Lite(); t.said = ns.liteWhy end) or t.said end
        t:ok(ask("raid") == "in a raid" or t.said == "a boss fight", "in a raid: " .. tostring(t.said))
        t:ok(ask("none") ~= "in a raid", "outside, asked at once: " .. tostring(t.said))
        t:ok(ask("party") == "in a dungeon" or t.said == "a boss fight", "in a dungeon: " .. tostring(t.said))
    end)
    ns.liteWhy = why
end)
