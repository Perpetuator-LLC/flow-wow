-- Self-tests for what works from the first frame, in a fight too (Modules/FirstUp.lua, 26.53.54), and for leaving quickly.
-- Whether the game has its buttons locked is stood in for (FU.Locked): nothing here touches yours.

local _, ns = ...
local with = ns.tests.With
local FU = ns.firstUp

-- (Out of the way of a load that's still going on.)
ns:Register("testAside", "what comes up first", { of = function() return FU end, none = { "held", "loading", "settling", "fighting" } })

local function go(parts, o)
    local g = { parts = parts, done = {}, errors = {}, failed = function() end }
    for k, v in pairs(o or {}) do g[k] = v end
    return g, FU.Go(g)
end

ns:Register("test", "first up: one part that fails doesn't keep the others away, and it's tried again", function(t)
    local ran, told, broken = {}, {}, true
    local parts = {
        { "one", { run = function() ran[#ran + 1] = "one" return true end } },
        { "two", { run = function() ran[#ran + 1] = "two" if broken then error("made up", 0) end return true end } },
        { "three", { run = function() ran[#ran + 1] = "three" return true end } },
    }
    local g, waiting = go(parts, { failed = function(name) told[#told + 1] = name end })
    t:eq(table.concat(ran, " "), "one two three", "all three had their turn")
    t:eq(waiting, 0, "none waits for a fight")
    t:ok(g.done.one and g.done.three and not g.done.two, "two aren't to be done again")
    FU.Go(g)
    t:eq(table.concat(told, " "), "two", "the same failure is told once")
    broken = false
    FU.Go(g)
    t:ok(g.done.two and g.errors.two == nil, "it works later: done, and its error gone")
    t:eq(#ran, 5, "the others weren't set up twice")
end)

ns:Register("test", "first up: with the buttons locked by a fight, only what touches none runs, and the rest at its end", function(t)
    local ran, got = {}, nil
    local parts = {
        { "button", { run = function(kept) ran[#ran + 1] = "button"; got = kept return true end } },
        { "spells", { free = true, run = function() ran[#ran + 1] = "spells" return true end } },
    }
    local g, waiting = go(parts, { locked = true, kept = { button = { step = "x" } } })
    t:eq(waiting, 1, "the button waits")
    t:eq(table.concat(ran, " "), "spells", "what's free doesn't")
    g.locked = false
    t:eq(FU.Go(g), 0, "the fight has ended")
    t:eq(table.concat(ran, " "), "spells button", "the button now")
    t:eq(got and got.step, "x", "with what was kept for it")
end)

ns:Register("test", "first up: what waits for the fight is said shortly", function(t)
    local list = { { "a", { order = 1 } }, { "b", { order = 2, words = "the b" } }, { "c", { order = 3, free = true } } }
    with(FU, "Parts", function() return list end, function()
        t:eq(FU.WaitWords({}), "a and the b", "by name, without what needn't wait")
        t:eq(FU.WaitWords({ a = true }), "the b", "one")
        t:eq(FU.WaitWords({ a = true, b = true }), "nothing", "none")
        for i = 4, 8 do list[i] = { "part " .. i, { order = i } } end
        t:eq(FU.WaitWords({}), "Flow's buttons and keys", "many: no list")
    end)
end)

ns:Register("test", "first up: the buttons, the key, the forms and the threat bars are all in it", function(t)
    local have, before = {}, 0
    for _, p in ipairs(FU.Parts()) do
        have[p[1]] = true
        t:ok(p[2].order >= before, p[1] .. " is in its place")
        before = p[2].order
    end
    for _, name in ipairs({ "the spells you know", "button 1", "the key in each form", "button 2", "button 2's presses", "buttons 3 and 4", "every button's change of form", "threat bars", "unit frames" }) do
        t:ok(have[name], name)
    end
end)

ns:Register("test", "first up: only a button's plain values are kept", function(t)
    local s = FU.Plain({ spell = "Regrowth", unit = "player", kind = "heal", n = 2, fn = function() end, goal = {} })
    t:eq(FU.Text(s), "{kind=heal,n=2,spell=Regrowth,unit=player}", "words and numbers")
    t:eq(FU.Plain({ kind = "sit" }), nil, "no spell and no item: nothing for a fight")
    t:eq(FU.Plain(nil), nil, "nothing")
end)

ns:Register("test", "first up: leaving keeps the last pull's buttons unless you're in a fight or changed the set-up", function(t)
    local kept = { v = FU.V, sig = "a" }
    t:eq(FU.Stale(kept, false, "a"), false, "as at the last pull")
    t:eq(FU.Stale(kept, true, "a"), true, "in a fight: as they are now")
    t:eq(FU.Stale(kept, false, "b"), true, "another set-up")
    t:eq(FU.Stale(nil, false, "a"), true, "never kept")
    t:eq(FU.Stale({ v = FU.V - 1, sig = "a" }, false, "a"), true, "kept by an older Flow")
    t:eq(FU.LeftFighting({ at = 100, fight = true }, 110), true, "ten seconds ago, in a fight")
    t:eq(FU.LeftFighting({ at = 100 }, 110), false, "out of one")
    t:eq(FU.LeftFighting({ at = 100, fight = true }, 100 + FU.LEFT + 1), false, "long over")
end)

ns:Register("test", "first up: what was put back stays until the fight ends, then the live buttons look", function(t)
    local looked = 0
    with(FU, "Each", function(what) if what == "live" then looked = looked + 1 end end, function()
        with(FU, "Locked", function() return false end, function()
            with(FU, "held", true, function()
                t:eq(FU.Holds(), true, "held")
                FU.Release()
                t:eq(FU.Holds(), false, "given way")
                t:eq(looked, 1, "and looked at once")
            end)
        end)
        with(FU, "Locked", function() return true end, function() FU.Release() end)
        t:eq(looked, 1, "not while the game has them locked")
    end)
end)

ns:Register("test", "first up: the diagnostics have what the game allowed at each event", function(t)
    with(FU, "marks", { { event = "ADDON_LOADED", t = 5, locked = true, combat = true, bound = "X" }, { event = "ADDON_LOADED", ms = 2, waiting = 3 } }, function()
        local text = table.concat(FU.Lines(), "\n")
        t:ok(text:find("ADDON_LOADED, 0 ms on: buttons locked by the game: YES, in combat: YES, your key does: X", 1, true) ~= nil, "the event")
        t:ok(text:find("set up at ADDON_LOADED: 2.0 ms, 3 waiting for the fight to end", 1, true) ~= nil, "what was done in it")
    end)
end)

ns:Register("test", "reload: leaving in a fight, or in a group inside a dungeon, is quick", function(t)
    local RT, D = ns.reloadTime, ns.diag
    t:eq(RT.ShortWhy(true, nil, false), "in a fight", "a fight")
    t:eq(RT.ShortWhy(false, "party", true), "in a group inside a dungeon", "a group in a dungeon")
    t:eq(RT.ShortWhy(false, "party", false), nil, "alone in one: nobody waits")
    t:eq(RT.ShortWhy(false, "none", true), nil, "a group outside")
    t:eq(D.CutLines("in a fight")[1], "(left out: you left in a fight)", "a section says it was left out")
    local kept = D.CutLines("in a fight", { lines = { "a line" }, at = "10:00", ms = 30 })
    t:eq(kept[#kept], "a line", "read after login: told as it was then")
    for _, name in ipairs({ "problems", "first up", "pauses", "tests", "reload" }) do t:ok(D.QUICK[name], name .. " is always there") end
    for _, name in ipairs({ "nav why", "export", "gear why" }) do t:ok(not D.QUICK[name], name .. " isn't read then") end
end)
