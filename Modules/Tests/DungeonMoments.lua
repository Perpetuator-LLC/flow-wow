-- Self-tests for when a dungeon is worked out (26.53.81: Nav/DungeonMoments.lua): at a few moments, never between them.
--
-- "We just need it to recalculate, like maybe after each boss fight. Get very selective."

local _, ns = ...

local NAME = "A Test's Dungeon"

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- A dungeon of its own: two quests in it (one with two lines), three bosses, a clock that only w.Run moves. Flow's own
-- functions are stood in for and counted (w.n), never a game one. fn(w)
local function play(fn)
    local MO, DL, DT, D, P, Q = ns.dungeonMoments, ns.dungeonLeft, ns.dungeonTracker, ns.dungeons, ns.perf, ns.quests
    local w = { t = 0, name = NAME, n = { log = 0, build = 0, tracker = 0, lines = 0 }, ids = { [1] = true, [2] = true, [3] = true }, line = {}, said = {} }
    w.log = {
        { id = 1, title = "Tubers", header = NAME, objectives = { { text = "Tuber: 0/9", finished = false }, { text = "Root: 0/1", finished = false } } },
        { id = 2, title = "Its Boss", header = NAME, objectives = { { text = "Second slain: 0/1", finished = false } } },
        { id = 3, title = "Elsewhere", header = "Outside", objectives = { { text = "Wolf: 0/5", finished = false } } },
    }
    -- Time goes on: what Flow put off runs when it's due.
    function w.Run(secs)
        local stop = w.t + secs
        while true do
            local k
            for i, e in ipairs(w.line) do if e.at <= stop and (not k or e.at < w.line[k].at) then k = i end end
            if not k then break end
            local e = table.remove(w.line, k)
            w.t = math.max(w.t, e.at)
            e.fn()
        end
        w.t = stop
    end
    local bosses = {}
    for i, b in ipairs({ "First", "Second", "Third" }) do bosses[i] = { name = b, boss = { npcs = { 100 + i } }, rows = {} } end
    swaps({
        { DL, "cur", nil }, { DL, "copy", nil }, { DL, "check", nil }, { DL, "pending", nil }, { DT, "wasIn", nil }, { MO, "live", nil }, { MO, "runs", {} },
        { MO, "n", 0 }, { MO, "counts", 0 }, { MO, "worked", 0 }, { MO, "quests", 0 },
        { DL, "Inside", function() if w.name then return w.name, 999 end end }, { DT, "Inside", function() return w.name end },
        { DL.Store(), "visits", {} }, { DL, "Ghost", function() return false end },
        { DL, "NeedsOf", function() return nil end }, { DL, "EnterLines", function() return {} end },
        { D, "Indexing", function() return false end }, { D, "WingNames", function() return w.wings end }, { D, "DoneIn", function() return nil end },
        { D, "IsRare", function() return false end }, { ns.dungeonWings, "Now", function() return w.wing end },
        { ns.questHeld, "Of", function() return {} end }, { DT, "Moved", function(_, _, log) w.left = DT.LeftLines(DT.wasIn, log, D.DoneIn); DT.wasIn = nil end },
        { ns, "InFight", function() return w.fight == true end }, { ns, "Print", function(_, s) w.said[#w.said + 1] = s end },
        { Q, "Log", function() w.n.log = w.n.log + 1 return w.log end }, { Q, "LogIds", function() return w.ids end },
        { Q, "Objectives", function(id) w.n.lines = w.n.lines + 1 for _, q in ipairs(w.log) do if q.id == id then return q.objectives end end end },
        { ns.dungeonBosses, "Build", function() w.n.build = w.n.build + 1 return { bosses = bosses, loading = w.loading or 0 } end },
        { ns.dungeonPickups, "Look", function() end },
        { ns.routeTracker, "Refresh", function() w.n.tracker = w.n.tracker + 1; w.rows = DT.Collect(10) end },
        { P, "Later", function(secs, run) w.line[#w.line + 1] = { at = w.t + secs, fn = run } end },
    }, function() MO.Own(function() fn(w, MO, DL) end) end)
    ns.dungeonNotice.Hide()
end
local function rowOf(w, words)
    for _, r in ipairs(w.rows or {}) do if r.text:find(words, 1, true) then return r.text end end
end

ns:Register("test", "dungeon moments: a minute with two fights, 120 quest-log events and a boss works it out twice, and nothing in a fight", function(t)
    play(function(w, MO, DL)
        local H, n = MO.Heard, w.n
        H.Moved(5)
        w.Run(6)
        t:ok(MO.here == NAME and n.log == 1 and n.build == 1 and n.tracker == 1, string.format("coming in: once (log %d, bosses %d, tracker %d)", n.log, n.build, n.tracker))
        t:ok(rowOf(w, "0/9 Tuber") and rowOf(w, "First"), "and the Flow Tracker has it")
        -- A fight of thirty seconds, two events a second, a count that goes up on the way.
        w.fight = true
        for i = 1, 60 do
            if i % 20 == 0 then w.log[1].objectives[1].text = string.format("Tuber: %d/9", i / 20) end
            H.Log(); w.Run(0.5)
        end
        t:ok(n.log == 1 and n.build == 1 and n.tracker == 1 and n.lines == 0, "in the fight nothing is read at all")
        w.fight = nil
        H.FightOver(); w.Run(3)
        t:ok(n.log == 1 and n.build == 1 and n.lines == 2, "after it: the lines of your two quests here, not the log, nor the bosses")
        t:ok(n.tracker == 2 and rowOf(w, "3/9 Tuber"), "the count is written: " .. n.tracker .. ", " .. tostring(rowOf(w, "Tuber")))
        t:eq(MO.counts, 1, "as a number that went up")
        -- The second boss, whose quest is finished with it: 60 more events, half of them after the fight.
        w.fight = true
        for i = 1, 60 do
            if i == 20 then
                w.log[2].objectives[1].text, w.log[2].objectives[1].finished, w.log[2].complete = "Second slain: 1/1", true, true
                DL.Killed(102); DL.Killed(nil, "Second")
            end
            if i == 30 then w.fight = nil; H.FightOver() end
            H.Log(); w.Run(0.25)
        end
        w.Run(10)
        t:ok(n.log == 2 and n.build == 2, string.format("the boss and its quest: one working out for both (log %d, bosses %d)", n.log, n.build))
        t:ok(MO.runs.boss == 1 and MO.runs.quest == 1 and MO.worked == 2, "told as both")
        t:ok(rowOf(w, "Its Boss: done") and rowOf(w, "1 of 3") == nil and rowOf(w, "First"), "the quest ticked off, the first boss still ahead")
        local f = MO.Facts(NAME)
        t:ok(f.beaten == 1 and f.last == "Second" and f.all == 3 and #f.left == 2, "one of three, the last one by name, two things left")
        t:ok(n.tracker <= 4, "the tracker was written four times at most, not every two seconds: " .. n.tracker)
        -- Quiet: nothing is asked by itself.
        local lines, tracker = n.lines, n.tracker
        w.Run(600)
        t:ok(n.log == 2 and n.build == 2 and n.lines == lines and n.tracker == tracker and #w.line == 0, "ten minutes with nothing happening: nothing, and nothing waits")
    end)
end)

ns:Register("test", "dungeon moments: a quest taken, another wing, the hearthstone and leaving", function(t)
    play(function(w, MO, DL)
        local H, n = MO.Heard, w.n
        w.wings, w.wing = { "East", "West" }, "East"
        H.Moved(5); w.Run(6)
        t:eq(MO.Facts(NAME).wing, "East", "the wing you came in at")
        H.Moved(1.5); w.Run(3)
        t:ok(n.log == 1 and n.tracker == 1, "another room of the same wing: nothing")
        w.wing = nil
        H.Moved(1.5); w.Run(3)
        t:ok(n.log == 1 and MO.wing == "East", "a room Flow can't tell the wing of: still the same")
        w.wing = "West"
        H.Moved(1.5); w.Run(3)
        t:ok(n.log == 2 and MO.Facts(NAME).wing == "West" and MO.runs.wing == 1, "another wing: worked out for it")
        t:eq(n.build, 1, "its bosses are in the list there is: " .. MO.why)
        table.insert(w.log, { id = 4, title = "New", header = NAME, objectives = { { text = "Thing: 0/2", finished = false } } })
        w.ids[4] = true
        H.Quest(); H.Log(); H.Log(); w.Run(3)
        t:ok(n.log == 3 and n.build == 2 and rowOf(w, "0/2 Thing"), "a quest taken: once, and the drops it asks for")
        -- A line is finished, and the stone is cast before Flow has looked.
        w.log[1].objectives[2].finished, w.log[1].objectives[2].text = true, "Root: 1/1"
        H.Log()
        swaps({ { DL, "On", function() return true end } }, function() DL.Moment("cast") end)
        t:eq(#MO.Facts(NAME).left, 3, "the look comes first: what the reminder says is how it is")
        t:ok(DL.cur.open == "cast" and ns.dungeonNotice.Up(), "and it's up")
        w.fight = true; DL.Refresh()
        t:ok(not ns.dungeonNotice.Up(), "a fight: gone")
        w.fight = nil; H.FightOver(); w.Run(3)
        t:ok(ns.dungeonNotice.Up() and n.log == 4, "back after it, nothing read for that")
        w.name = nil
        H.Moved(1.5); w.Run(3)
        t:ok(DL.cur.out and MO.here == nil and MO.snap == nil and MO.runs.out == 1, "out: told once, and nothing is kept")
        t:eq(w.left and #w.left, 3, "what's not done is said")
        local log = n.log
        H.Log(); H.Quest(); w.Run(30)
        t:eq(n.log, log, "outside, your quest log is nothing to it")
    end)
end)

ns:Register("test", "dungeon moments: nothing known yet says when, missing names are asked for three times, a part that fails stops no other", function(t)
    play(function(w, MO)
        local H, n = MO.Heard, w.n
        w.fight = true
        H.Moved(5); w.Run(10)
        t:ok(MO.Facts(NAME) == nil and n.log == 0, "a reload in a fight: nothing is read")
        ns.routeTracker:Refresh()
        t:ok(rowOf(w, "after this fight"), "and the Flow Tracker says when")
        w.fight, w.loading = nil, 2
        H.FightOver(); w.Run(3)
        t:ok(n.build == 1 and rowOf(w, "0/9 Tuber"), "after it, all there")
        w.Run(120)
        t:eq(n.build, 1 + MO.DROP_TRIES, "drops the game hadn't named yet: three more looks, no more")
        t:eq(MO.runs.drops, MO.DROP_TRIES, "each a moment")
        w.loading = nil
        local noted, tracker = 0, n.tracker
        swaps({ { ns:Get("dungeonMoment", "left"), "at", function() error("a test's own", 0) end }, { ns.problems, "Note", function() noted = noted + 1 end } }, function()
            H.Quest(); w.Run(3)
        end)
        t:ok(noted == 1 and n.tracker == tracker + 1, "on the problems list, and the tracker still written")
    end)
end)

ns:Register("test", "dungeon moments: the Flow Tracker looks by itself only when Questie's tracker, which it hangs from, moved", function(t)
    local RT = ns.routeTracker
    local f = RT._Frame and RT._Frame()
    if not f then t:ok(true, "the Flow Tracker isn't built yet (4 s after login)") return end
    local still, up = true, f:IsShown()
    f:Show()
    local q = { GetWidth = function() return 240 end }
    swaps({ { RT, "groupStill", function() return still end }, { f, "docked", true }, { f, "dockedW", 240 } }, function()
        t:ok(RT.Still(q), "nothing new: no look")
        f.dockedW = 200
        t:ok(not RT.Still(q), "Questie's got wider: a look")
        t:ok(not RT.Still(nil), "or went away")
        f.docked = false
        t:ok(RT.Still(nil), "hanging from nothing: no look")
        still = false
        t:ok(not RT.Still(nil), "the first moment is still to come: it looks")
        RT.groupStill = nil
        t:ok(not RT.Still(nil), "your route: as ever")
    end)
    f:SetShown(up)
end)
