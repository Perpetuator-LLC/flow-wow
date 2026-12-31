-- Self-tests for the frame a fight begins in (26.53.85: Rotation/PullReady.lua) and for what waits till after it.
--
-- "We don't want to constantly recalculate because that is really bad." A pull took 33 to 53 ms in one frame.

local _, ns = ...

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- A character of its own: what the layouts go by is in w, and w.made counts the times one is worked out.
local function play(fn)
    local PY, E, S, FO = ns.pullReady, ns.rotation, ns.situations, ns.fightOrder
    local w = { made = 0, known = { Claw = true }, def = {}, buttons = { { b = 1 } }, taken = {}, keep = true, saved = { a = 1 }, lock = "Claw", base = "Cat Form", spell = "Claw" }
    swaps({
        { E, "KnownSpells", function() return w.known end }, { FO, "Def", function() return w.def end },
        { FO, "FightButtons", function() return ns.DeepCopy(w.buttons) end }, { ns.emergencyHeals, "Taken", function() return ns.DeepCopy(w.taken) end },
        { FO, "KeepOn", function() return w.keep end }, { FO, "Saved", function() return w.saved end },
        { FO, "LockOf", function() return w.lock end }, { S, "StealthBase", function() return w.base end },
        { S, "WorkOut", function() w.made = w.made + 1; return { [1] = { key = { step = { spell = w.spell } } } } end },
        { PY, "count", { ready = 0, made = 0, differed = 0 } },
    }, function() fn(w, PY) end)
end

ns:Register("test", "pull: a form's presses are worked out once, and again when anything they go by changes", function(t)
    play(function(w, PY)
        local a = PY.Fight("Cat Form")
        a[1].key.step.spell = "changed by who asked"
        t:eq(PY.Fight("Cat Form")[1].key.step.spell, "Claw", "who asks gets a copy of its own")
        t:eq(w.made, 1, "asked twice, worked out once")
        PY.Fight("Bear Form")
        t:eq(w.made, 2, "another form has its own")
        for _, c in ipairs({ { "known", { Claw = true }, "the game said your spells changed" }, { "def", {}, "another class's lists" },
            { "buttons", { { b = 1 }, { b = 2 } }, "a second button fights" }, { "taken", { x = 1 }, "an emergency heal took a press" },
            { "keep", false, "presses aren't kept any more" }, { "saved", { a = 2 }, "a spell has a press of its own now" },
            { "lock", "Rake", "the pull would lock another spell" }, { "base", "Bear Form", "you hide in another form" } }) do
            local was = w.made
            w[c[1]] = c[2]
            PY.Fight("Cat Form")
            t:eq(w.made, was + 1, c[3] .. ": worked out again")
            PY.Fight("Cat Form")
            t:eq(w.made, was + 1, c[3] .. ": once")
        end
        -- A spell whose words the game hasn't sent yet is a guess: never kept.
        local FK, S = ns.fightKinds, ns.situations
        local work, unread, was = S.WorkOut, FK.unread, w.made
        S.WorkOut = function(form) FK.unread = FK.unread + 1 return work(form) end
        w.saved = { a = 3 }
        PY.Fight("Cat Form")
        PY.Fight("Cat Form")
        S.WorkOut, FK.unread = work, unread
        t:eq(w.made, was + 2, "a guess isn't kept")
        PY.Fight("Cat Form")
        -- What's kept is held against a fresh one now and then.
        PY.Fight("Cat Form", true)
        t:eq(PY.count.differed, 0, "the same again: nothing to say")
        w.spell = "Rake"
        t:eq(PY.Fight("Cat Form")[1].key.step.spell, "Claw", "(kept)")
        t:eq(PY.Fight("Cat Form", true)[1].key.step.spell, "Rake", "made anew when asked to")
        t:eq(PY.count.differed, 1, "and a difference with nothing changed is told")
    end)
end)

ns:Register("test", "pull: what's kept for a form is what working it out says", function(t)
    local PY, S = ns.pullReady, ns.situations
    if not ns.fightOrder.Def() then return end
    for i, form in ipairs(S.Forms()) do
        if i > 3 then break end
        local kept = PY.Fight(form)
        t:ok(PY.Same(kept, S.WorkOut(form)), "the same presses: " .. tostring(form))
        t:ok(PY.Same(PY.Fight(form), kept), "and again the second time: " .. tostring(form))
    end
end)

ns:Register("test", "pull: made ready before it, so the pull itself works out no form", function(t)
    local PY, S, E, C, FO = ns.pullReady, ns.situations, ns.rotation, ns.cast, ns.fightOrder
    local def = E:Definition()
    if not (def and FO.Def()) then return end
    PY.Together(function()
        for _, job in ipairs(PY.Jobs()) do job() end
        swaps({ { PY, "count", { ready = 0, made = 0, differed = 0 } } }, function()
            for _, form in ipairs(S.Forms()) do PY.Fight(form) end
            if def.formKeys and C.FormKeyOn() and FO.On() then PY.Keys(def.formKeys(E), def, C.FormSlots()) end
            t:eq(PY.count.made, 0, "nothing left to work out")
            t:ok(PY.count.ready > 0, "all of it was ready")
        end)
    end)
    swaps({ { ns, "InFight", function() return true end } }, function() t:eq(PY.Make(), false, "never made in a fight") end)
end)

ns:Register("test", "pull: what was on your buttons is read in its frame, and written down after it", function(t)
    local PR = ns.pullRecord
    local logged, later, checked = 0, nil, 0
    swaps({ { ns.db, "pulls", { list = {}, next = 1 } }, { ns, "Log", function(_, cat) if cat == "pull" then logged = logged + 1 end end },
        { ns.pressWatch, "Check", function() checked = checked + 1 end } }, function()
        PR.OnPull(function(fn) later = fn end)
        t:eq(#ns.db.pulls.list, 1, "read at once: your form may change in the next frame")
        t:eq(logged + checked, 0, "compared and logged later")
        later()
        t:eq(logged, 1, "then logged")
        t:eq(checked, 1, "and compared with the pulls before")
    end)
end)

ns:Register("test", "pull: lists that never change are made once", function(t)
    local J, FS = ns.buttons, ns.formSpells
    t:ok(J.Jobs() == J.Jobs(), "a button's jobs, in order")
    t:eq(#J.Jobs(), (function() local n = 0; for _ in ns:Each("buttonJob") do n = n + 1 end return n end)(), "all of them")
    t:ok(FS.FormAbilities("DRUID") == FS.FormAbilities("DRUID"), "which form a druid's spells belong to")
    t:eq(FS.FormAbilities("DRUID")["Claw"], "Cat Form", "Claw is a cat's")
    t:eq(next(FS.FormAbilities("NO SUCH CLASS")), nil, "a class with none has its own answer")
end)

ns:Register("test", "after a fight: an item that teaches nothing is read once, not after every loot", function(t)
    local X = ns.actions
    t:eq(X.MayTeach({ "Heavy Leather", "Trade Goods" }, 7), false, "leather never teaches")
    t:eq(X.MayTeach({ "Pattern: Vest" }, 9), true, "a recipe may")
    t:eq(X.MayTeach({ "Tome", "Use: Teaches you a spell." }, 0), true, "a book may")
    t:eq(X.MayTeach({ "Retrieving item information", "" }, 0, "Retrieving item information"), nil, "the game hasn't its words yet: no telling")
    t:eq(X.MayTeach(nil, 0), nil, "no words: no telling")
    swaps({ { X, "dull", { [999911] = true, [999912] = true } } }, function()
        ns:Get("tipReadAgain", "learnables")(999911)
        t:eq(X.dull[999911], nil, "its tooltip came late: read again")
        t:eq(X.dull[999912], true, "the others stay")
    end)
end)

ns:Register("test", "in a fight: gear isn't read a second time", function(t)
    local G = ns.gear
    local asked, read, fight = 0, 0, true
    swaps({ { ns, "InFight", function() return fight end }, { G, "TipCheck", function() read = read + 1 end },
        { ns.perf, "Later", function() asked = asked + 1 end } }, function()
        t:eq(G.TipDue(), false, "it waits")
        t:eq(asked, 1, "and asks again later")
        t:eq(read, 0, "nothing read")
        fight = false
        t:eq(G.TipDue(), true, "out of the fight: read")
        t:eq(read, 1, "once")
    end)
    -- (The look that waits for its time was only stood in for: a real one, or gear you find next wouldn't be read again.)
    G.TipDue()
end)

ns:Register("test", "inside pause: a stay's cost in fights and out of them, apart", function(t)
    local IP, P = ns.insidePause, ns.perf
    local from = { ["rotation: a test"] = { 0, 0, 0, 0, 0 }, ["bags: a test"] = { 0, 0, 0, 0, 0 } }
    local to = { ["rotation: a test"] = { 100, 900, 100, 800, 60 }, ["bags: a test"] = { 5, 100, 40, 0, 0 } }
    local c = IP.Cost(from, to, 100, IP.IsRow, nil, 20)
    t:near(c.ms, 10, 0.001, "in all")
    t:near(c.fight.ms, 40, 0.001, "800 ms in 20 s of fights")
    t:near(c.fight.kb, 3, 0.001, "and their garbage")
    t:near(c.calm.ms, 2.5, 0.001, "200 ms in the other 80 s")
    t:eq(c.calm.top[1].name, "bags: a test", "each with its own dearest")
    t:eq(#c.fight.top, 1, "what didn't run in a fight isn't named there")
    local text = table.concat(IP.StayLines({ name = "A Test's Dungeon", kind = "party", t = 0, cost = c, on = true }), "\n")
    t:ok(text:find("in fights (0m 20s): 40.0 ms", 1, true) ~= nil, "said: " .. text)
    t:ok(text:find("out of them (1m 20s): 2.5 ms", 1, true) ~= nil, "both")
    t:eq(IP.Cost(from, to, 100, IP.IsRow).fight, nil, "a stay from before this was counted has neither")
    t:eq(IP.Cost(from, to, 100, IP.IsRow, nil, 0).fight, nil, "no fight: only the other")
    -- The clock of it, and a reload in a group in there keeps these lines.
    local was, secs = P.fighting, P.FightSecs()
    P.Fighting(true); P.Fighting(true); P.Fighting(false)
    t:near(P.FightSecs(), secs, 0.5, "a fight of no time adds none")
    P.Fighting(was)
    t:ok(ns.diag.QUICK.inside, "in the short diagnostics")
end)

ns:Register("test", "turns: an event's long run names its handlers, the longest first", function(t)
    local P = ns.perf
    local st = { parts = { ["A.lua:1"] = { max = 3.21 }, ["B.lua:2"] = { max = 14.6 }, ["C.lua:3"] = { max = 0.4 } } }
    t:eq(P.LongestParts(st), "B.lua:2 14.6, A.lua:1 3.2", "those of a millisecond on")
    t:eq(P.LongestParts(st, 1), "B.lua:2 14.6", "as many as asked")
    t:eq(P.LongestParts({}), nil, "none")
end)
