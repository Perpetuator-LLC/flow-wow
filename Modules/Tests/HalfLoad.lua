-- Self-tests for Modules/HalfLoad.lua: Flow updated while the game loads it (26.53.233). Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local H = ns.halfLoad
local HALF = "toc 1.1.1, files 1.1.2"

ns:Register("test", "half loaded: told whichever of the two came first, the game or the update", function(t)
    t:eq(H.Why("1.1.1", "1.1.1", "1.1.1"), nil, "all of one version: nothing")
    t:eq(H.Why("?", "1.1.1", "1.1.1"), nil, "the game doesn't say its version: the two files agree")
    -- A game reading and git writing, each in its own order, one file at a time: every way the two can fall together.
    local toc = { "Flow.toc", "Version.lua", "Core.lua", "Modules/Style.lua", "Modules/Choices.lua", "AtEnd.lua" }
    local git = { "AtEnd.lua", "Core.lua", "Flow.toc", "Modules/Choices.lua", "Modules/Style.lua", "Version.lua" }
    local mixed, told, wrong = 0, 0, 0
    local function at(read, wrote, i, j)   -- i files read, j files written; read: file -> version
        if i == #toc then
            local one, n = read["Flow.toc"], 0
            for _, f in ipairs(toc) do if read[f] ~= one then n = 1 end end
            local why = H.Why(read["Flow.toc"], read["Version.lua"], read["AtEnd.lua"])
            mixed, told = mixed + n, told + (why and 1 or 0)
            if (why ~= nil) ~= (n == 1) then wrong = wrong + 1 end
            return
        end
        local f = toc[i + 1]
        read[f] = wrote[f] and "1.1.2" or "1.1.1"
        at(read, wrote, i + 1, j)
        read[f] = nil
        if j < #git then
            wrote[git[j + 1]] = true
            at(read, wrote, i, j + 1)
            wrote[git[j + 1]] = nil
        end
    end
    at({}, {}, 0, 0)
    t:ok(mixed > 100 and told == mixed and wrong == 0, string.format("every mix is told, and nothing else: %d mixed, %d told, %d wrong", mixed, told, wrong))
    t:eq(H.Why("26.53.222", "26.53.222", "26.53.223"), "toc 26.53.222, files 26.53.222 to 26.53.223", "1 January's: the files changed under it")
    t:eq(H.Why("1.1.2", "1.1.1", "1.1.1"), "toc 1.1.2, files 1.1.1", "the new Flow.toc with the old files")
    t:eq(H.Why("1.1.2", "1.1.2", nil), "toc 1.1.2, files 1.1.2 to unknown", "the last file never ran")
    -- The same at two loads in a row: no update under way, and nothing is held back for it.
    local half, stuck = H.Judge(HALF, nil)
    t:ok(half == HALF and stuck == nil, "once: half loaded")
    half, stuck = H.Judge(HALF, HALF)
    t:ok(half == nil and stuck == HALF, "twice: the files are wrong, and a /reload won't help")
    t:ok(H.Judge("toc 1.1.2, files 1.1.3", HALF) ~= nil and H.Judge(nil, HALF) == nil, "another two: half loaded again; all well: nothing")
end)

ns:Register("test", "half loaded: this Flow's own two files say the version of its Flow.toc", function(t)
    t:eq(H.Why(ns.Version(), ns.stampFirst, ns.stampLast), nil, "Version.lua, AtEnd.lua and Flow.toc agree (tools\\lint.ps1 writes them)")
end)

ns:Register("test", "half loaded: no self-tests, and the run that was kept stays as it was", function(t)
    local R, run, said, printed, kept, told = ns.testRun, { version = "x", done = {} }, {}, nil, nil, {}
    local began = 0
    with(ns.db.tests, "run", run, function() with(R, "Open", function() began = began + 1 end, function() with(R, "Keeper", function() began = began + 1 end, function()
        with(ns, "Print", function(_, l) said[#said + 1] = l end, function() with(H, "why", HALF, function()
            t:runs("/flow test", R.Typed, "")
            -- (26.53.242) Its line stood in the player's diagnostics as if their Flow were half loaded.
            with(R, "Say", function(l) told[#told + 1] = l end, function() t:eq(R.AtLogout(0), "half", "at a reload: none") end)
            printed = R.Top()
            kept = ns.db.tests.run == run
        end) end)
    end) end) end)
    t:ok(#told == 1 and told[1]:find(HALF, 1, true) ~= nil, "and the diagnostics say why: " .. tostring(told[1]))
    t:ok(began == 0 and kept and run.version == "x", "nothing was run, or begun anew")
    t:ok(#said == 1 and said[1]:find("loaded half of two versions: " .. HALF, 1, true) and said[1]:find(H.SAY, 1, true), "/flow test says why: " .. tostring(said[1]))
    t:ok(printed:find(HALF, 1, true) ~= nil and R.Top():find(HALF, 1, true) == nil, "so do the diagnostics, and only then")
end)

ns:Register("test", "half loaded: what goes wrong is told for the session and not kept on your list", function(t)
    local PR, list, half = ns.problems, {}, {}
    with(ns.db.diag, "problems", list, function() with(PR, "half", half, function()
        with(H, "why", HALF, function()
            PR.Caught("Interface/AddOns/Flow/Modules/Frames/Choices.lua:71: attempt to call a nil value")
            PR.Caught("Interface/AddOns/Flow/Modules/Frames/Choices.lua:71: attempt to call a nil value")
            PR.Note("blocked", "TestFrame:Show()", "made up")
            t:ok(#list == 0 and #half == 2 and half[1].count == 2, "not on your list")
            t:ok(table.concat(PR.Lines(), "\n"):find("2 more this session, not kept: loaded half of two versions", 1, true) ~= nil, "the diagnostics have them, and say why")
        end)
        PR.Caught("Interface/AddOns/Flow/Modules/Frames/Choices.lua:71: attempt to call a nil value")
        t:ok(#list == 1 and #half == 2, "with all of one version: kept, as ever")
    end) end)
end)

ns:Register("test", "click: half loaded: the Flow menu begins with a way to reload, and has nothing of it otherwise", function(t)
    local function row()
        for i, it in ipairs(ns.menu:RouteItems()) do if it.halfLoad then return it, i end end
    end
    t:ok(row() == nil, "all of one version: nothing")
    local reloads = 0
    with(ns.testWindow, "Reload", function() reloads = reloads + 1 end, function() with(H, "why", HALF, function()
        local it, i = row()
        t:ok(it and i == 2 and it.tip == H.SAY, "first in the menu, with what happened")
        if it then t:runs("clicked", it.func) end
    end) end)
    t:eq(reloads, 1, "a click reloads")
end)
