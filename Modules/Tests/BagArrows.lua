-- Self-tests for 26.53.182: the marks on your bag slots fit in the turn all of Flow's work shares (Items/BagIcons.lua), and the
-- specs' arrows are worked out beside the painting (Gear/KeepSets.lua, K.AskMarks).
-- "bags: marks on the slots" took 50 ms and more in one frame now and then: the first slot painted after a change of gear
-- made the whole plan of each spec's set.
local _, ns = ...
local with = ns.tests.With
local B, K, D, G = ns.bagIcons, ns.keepSets, ns.disposition, ns.gear

local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::|h[Thing " .. id .. "]|h|r" end
-- Your bags (bags[i]: the item in slot i, all of it gear), one spec, and what its plan says. w: { bags, view(role, pace), again(keys), grid() }
local function world(w, fn)
    local list = {
        { D, "EachBagItem", function(_, each) for i, id in ipairs(w.bags) do if id then each(0, i, link(id)) end end end },
        { K, "IsGear", function() return true end },
        { K, "CountRoles", function() return { "dps" } end },
        { K, "View", w.view },
        { G, "WornLink", function() return nil end },
        { B, "SlotsAgain", w.again or function() end },
        { ns.banker, "GridAgain", w.grid or function() end },
    }
    local function nest(i)
        if not list[i] then K.ForgetMarks() return fn() end
        with(list[i][1], list[i][2], list[i][3], function() nest(i + 1) end)
    end
    local ok, err = pcall(nest, 1)
    K.ForgetMarks()
    if not ok then error(err, 0) end
end
local function up(id, slot) return { id = id, link = link(id), bag = 0, bagSlot = slot } end

ns:Register("test", "bags: a slot painted never works out a spec's arrows, and its old one stays until the new is known", function(t)
    local plans, keys, grids = 0, nil, 0
    local answer = function() return { up(101, 1) }, {} end
    local w = { bags = { 101, 102 }, view = function(...) plans = plans + 1 return answer(...) end,
        again = function(k) keys = k end, grid = function() grids = grids + 1 end }
    world(w, function()
        for i = 1, 20 do t:eq(K.MarkStates({ dps = 6 }, "0:" .. i % 2 + 1, 101 + i % 2).dps, false, "not known yet: no arrow") end
        t:eq(plans, 0, "twenty slots painted: not one plan made")
        local job = K.marksJob
        t:ok(job and not job.over and job.hand, "one job does it, as the bag is open")
        job.Rush()
        t:eq(plans, 1, "one plan for all of them")
        t:ok(keys and keys["0:1"] and keys["0:2"] and grids == 1, "the slots left without are painted again")
        t:eq(K.MarkStates({ dps = 6 }, "0:1", 101).dps, "up", "the one a click puts on")
        t:eq(K.MarkStates({ dps = 6 }, "0:2", 102).dps, "same", "the other")
        t:eq(K.marksJob, job, "known: nothing more is asked for")
        -- Your gear changes, and now the other one is better.
        keys, answer = nil, function() return { up(102, 2) }, {} end
        K.ForgetMarks()
        t:eq(K.MarkStates({ dps = 6 }, "0:1", 101).dps, "up", "as it was, meanwhile")
        t:eq(K.MarkStates({ dps = 6 }, "0:2", 102).dps, "same", "this one too")
        t:eq(plans, 1, "and still no plan in the slot's turn")
        K.marksJob.Rush()
        t:ok(keys and keys["0:1"] and keys["0:2"], "both say something else now: painted again")
        t:eq(K.MarkStates({ dps = 6 }, "0:2", 102).dps, "up", "the new answer")
        -- A change that changes nothing.
        keys = nil
        K.ForgetMarks()
        K.MarkStates({ dps = 6 }, "0:1", 101)
        K.marksJob.Rush()
        t:eq(keys, nil, "the same answer: nothing is painted again")
        -- Old by the clock only: it stands while a new one is made.
        K.marks.dps.at = K.marks.dps.at - K.MARKS_FOR - 1
        local _, sure = K.Marks("dps")
        t:ok(sure and not K.marksJob.over, "a minute old: still sure, and asked for again")
        K.marksJob.Rush()
    end)
end)

ns:Register("test", "bags: your gear changing while the arrows are worked out begins them anew, a few times at most", function(t)
    local plans, changes = 0, 1
    world({ bags = { 101 }, view = function()
        plans = plans + 1
        if plans <= changes then K.ForgetMarks() end
        return { up(101, 1) }, {}
    end }, function()
        K.AskMarks("dps").Rush()
        t:eq(plans, 2, "changed once meanwhile: made again")
        local _, sure = K.Marks("dps")
        t:ok(sure, "and what's kept is of now")
        local old = K.marks.dps
        plans, changes = 0, 100
        K.ForgetMarks()
        K.AskMarks("dps").Rush()
        t:eq(plans, K.MARKS_ROUNDS, "changing all the time: it gives up after a few")
        t:eq(K.marks.dps, old, "and the old one stays")
        changes = 0
        t:eq(K.MarkStates({ dps = 6 }, "0:1", 101).dps, "up", "the next paint")
        t:ok(not K.marksJob.over, "asks again")
        K.marksJob.Rush()
    end)
end)

ns:Register("test", "bags: what an old list says of a thing that moved, a new one, and one of two alike", function(t)
    local list = { ["0:1"] = { state = "up" }, ["0:4"] = { state = "wait" }, id = { [101] = { state = "up" }, [104] = { state = "wait" } },
        at = { ["0:1"] = 101, ["0:2"] = 102, ["0:3"] = 104, ["0:4"] = 104 }, one = { [101] = "0:1", [102] = "0:2", [104] = false } }
    t:eq(K.StateOf(nil, false, "0:1", 101), false, "no list yet: not known")
    t:eq(K.StateOf(list, true, "0:1", 101), "up", "sure: as it says")
    t:eq(K.StateOf(list, true, "0:9", 109), "same", "sure: better for the spec, and no click puts it on")
    t:eq(K.StateOf(list, false, "0:1", 101), "up", "old, and it lies where it lay")
    t:eq(K.StateOf(list, false, "0:7", 101), "up", "moved: its mark goes with it")
    t:eq(K.StateOf(list, false, "0:1", 102), "same", "another thing in that slot has its own, not the slot's")
    t:eq(K.StateOf(list, false, "0:1", 109), false, "one the list never saw: nothing is said")
    t:eq(K.StateOf(list, false, "0:7", 104), false, "two alike, and one of them moved: which one isn't known")
    t:eq(K.StateOf(list, false, "0:4", 104), "wait", "but for the one that stayed")
    t:eq(K.StateOf(list, false, nil, 101), "up", "by its item, in Flow Banker's grid")
    t:eq(K.StateOf(list, false, nil, 102), "same", "known, and better for none")
    t:eq(K.StateOf(list, false, nil, 109), false, "new there too")
    -- What is painted again.
    local new = { ["0:7"] = { state = "up" }, id = { [101] = { state = "up" } }, at = { ["0:7"] = 101, ["0:2"] = 102 }, one = { [101] = "0:7", [102] = "0:2" } }
    local out = K.MarksDiffer(list, new, nil, { slots = {} })
    t:ok(next(out.slots) == nil and not out.grid, "moved only: the marks are right already")
    new.at["0:5"], new.one[105] = 105, "0:5"
    t:eq(next(K.MarksDiffer(list, new, nil, { slots = {} }).slots), nil, "one it never saw, and no slot asked for it")
    out = K.MarksDiffer(list, new, true, { slots = {} })
    t:ok(out.slots["0:5"] and not out.slots["0:2"] and out.grid, "a slot was left without: that one only")
    new["0:2"], new.id[102] = { state = "wait" }, { state = "wait" }
    out = K.MarksDiffer(list, new, nil, { slots = {} })
    t:ok(out.slots["0:2"] and not out.slots["0:7"] and out.grid, "another answer: that slot")
end)

ns:Register("test", "bags: a spec whose arrow isn't known yet shows nothing, not a green one", function(t)
    with(K, "CountRoles", function() return { "dps", main = "dps", row = { "dps" } } end, function()
        local b = ns:SpecBadge(UIParent, 10)
        b:Set({ dps = 6 }, { dps = false })
        t:ok(not b:IsShown(), "not known: nothing")
        b:Set({ dps = 6 }, { dps = "wait" })
        t:ok(b:IsShown(), "known: its arrow")
        b:Set({ dps = -6 }, nil)
        t:ok(b:IsShown(), "worse: its own mark, nothing to wait for")
        b:Set({ dps = 6 })
        t:ok(b:IsShown(), "where nobody asks the sets: the score's own")
        b:Hide()
    end)
end)

ns:Register("test", "bags: Flow Banker's lists take a turn each, and the slots only what's left of one", function(t)
    local now, done, stop = 0, {}, false
    local function step(name, ms) return { name, function() now = now + ms end } end
    local list = { step("a", 1), step("b", 5), step("c", 5) }
    local function steps(at) return B.Steps(list, at, 2, function() return now end, function() return stop end, function(name) done[#done + 1] = name end) end
    local at = steps(1)
    t:ok(at == 3 and #done == 2, "a short one and the next: then the turn is used up")
    at = steps(at)
    t:ok(at == 4 and #done == 3, "the last in the next turn, whatever it takes")
    stop = true
    t:ok(steps(1) == nil and #done == 3, "your things being decided again: none is made")
    t:eq(#B.LISTS, 3, "what the quests use, Flow Banker's list, what it takes out")
    t:eq(B.SlotShare(6, 0), 6, "the slots alone: all of their share")
    t:eq(B.SlotShare(6, 4), 2, "after a list: what it left")
    t:eq(B.SlotShare(6, 5.5), nil, "next to nothing: the next turn")
    t:eq(B.SlotShare(6, 11), nil, "nothing left: the next turn (it was 11 ms of lists and 6 of slots)")
    t:eq(B.SlotShare(0.5, 0), 0.5, "a slot always comes on when nothing went before it")
end)

ns:Register("test", "bags: a slot that took long is kept with its dearest part, for the diagnostics", function(t)
    local s = { ms = 0, most = 0, id = 101 }
    B.SlotPart(s, "its border", 1)
    B.SlotPart(s, "making its marks", 9)
    B.SlotPart(s, "its marks", 2)
    t:ok(s.ms == 12 and s.most == 9 and s.part == "making its marks", "all of it, and the dearest")
    local list = {}
    t:ok(not B.KeepLong(list, { ms = B.SLOT_LONG - 1, most = 1 }, 1) and #list == 0, "a quick one isn't kept")
    for i = 1, 8 do B.KeepLong(list, { ms = 10 + i, most = 5, part = "x", id = i }, 1) end
    t:ok(#list == B.SLOTS_KEPT and list[1].ms == 18 and list[#list].ms == 14, "the longest few")
    list = {}
    B.KeepLong(list, s, 1000)
    with(B, "longSlots", list, function()
        with(ns.itemName, "Diag", function(id) return "Thing " .. id end, function()
            local said = B.SlotLines()
            t:eq(#said, 1, "a line")
            t:ok(said[1]:find("one slot in your bags took 12 ms to paint, 9 of them making its marks: Thing 101", 1, true), said[1])
        end)
    end)
end)
