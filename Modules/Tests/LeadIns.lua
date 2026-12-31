-- Self-tests: a quest and the one that leads to it (Quests/LeadIns.lua), quests the game's list leaves out
-- (QuestData.lua, Goals.lua) and those that leave your log without a hand-in (Journal.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
local _, ns = ...

local with = ns.tests.With

local function judge(more)
    local f = { step = true, placed = true, planned = true, here = true, startYards = 2000, endYards = 2000, extra = 3000 }
    for k, v in pairs(more or {}) do if v == "none" then f[k] = nil else f[k] = v end end
    return ns.leadIns.Judge(f)
end

ns:Register("test", "lead-ins: one goes first only when that costs little", function(t)
    local L = ns.leadIns
    local function is(more, holds, code, msg)
        local h, c = judge(more)
        t:ok(h == holds and c == code, string.format("%s: %s, %s", msg, tostring(h), tostring(c)))
    end
    -- Sigil of Strom in Hammerfall, Trollbane at Grom'gol, handed in at the same Zengu.
    is({ startYards = "none", endYards = 0, extra = 9000 }, false, "far", "given across the sea: not held")
    is({ startYards = "none", endYards = 0, extra = "none" }, false, "far", "no way there known: not held")
    is({ startYards = "none", endYards = 0, extra = 300 }, true, "near", "you stand beside its giver: that one first")
    is({ startYards = "none", endYards = 0, extra = 9000, leadAt = 2, thereAt = 5 }, true, "onWay", "the route picks it up before it gets there")
    is({ startYards = "none", endYards = 0, extra = 9000, leadAt = 5, thereAt = 2 }, false, "far", "the route gets there first: not held")
    is({ endYards = 2000, leadAt = 2, thereAt = 5 }, false, "far", "picked up on the way, handed in elsewhere: not held")
    -- A Humble Task: part 1 is given 340 yards from where it's handed in, and part 2 is given there.
    is({ startYards = 340, endYards = 0 }, true, "beside", "part 1 beside part 2 goes first")
    is({ startYards = 340, endYards = 0, freed = true }, true, "beside", "whatever was decided before")
    is({ startYards = 340, endYards = "none" }, true, "beside", "where it's handed in isn't known: still beside")
    is({ startYards = 340, endYards = 0, waived = true }, false, "offered", "its giver offers part 2: it waits for nothing")
    -- In your log.
    is({ inLog = true, endYards = 0 }, true, "log", "in your log, handed in at the same place")
    is({ inLog = true, endYards = 3000 }, false, "logElsewhere", "in your log, handed in elsewhere")
    is({ inLog = true, endYards = 3000, crumb = true }, true, "log", "the game itself keeps it back while you have it")
    -- What never holds one.
    is({ step = false, startYards = 0, endYards = 0 }, false, "notStep", "a lead-in that isn't a step of yours")
    is({ loop = true, startYards = 0, endYards = 0 }, false, "loop", "each leads to the other")
    is({ met = true, startYards = 0, endYards = 0 }, false, "met", "you've done the other quest that opens it")
    is({ placed = false }, false, "place", "a giver with no known place")
    -- Once let go it stays, and nothing is let go before there's a route to go by.
    is({ freed = true, extra = 100 }, false, "freed", "let go, then near: it stays a step")
    is({ planned = false }, true, "looking", "no route yet: not decided")
    is({ here = false }, true, "looking", "the game doesn't say where you are: not decided")
    for _, code in ipairs({ "offered", "met", "loop", "log", "logElsewhere", "notStep", "beside", "freed", "place", "looking", "onWay", "near", "far" }) do
        t:ok(type(L.WORDS[code]) == "string", "words for " .. code)
    end
end)

ns:Register("test", "lead-ins: which quests before one aren't needed when it's offered", function(t)
    local L = ns.leadIns
    local did = { [1] = true }
    local function done(id) return did[id] == true end
    local function ids(raw, before) return table.concat(L.Undone(raw, before, done), ",") end
    t:eq(ids({}, { [638] = true }), "638", "the one that leads to it")
    t:eq(ids({ preQuestGroup = { 1, 2, 3 } }), "2,3", "every undone part of a group")
    t:eq(ids({ preQuestSingle = { 4, 5 } }), "4,5", "none of several done")
    t:eq(ids({ preQuestSingle = { 1, 5 } }, { [5] = true }), "", "one of several done: the others were never needed")
    t:eq(ids({ breadcrumbs = { 6 } }, { [6] = true }), "6", "each once")
    t:eq(ids({ preQuestSingle = { 1 } }), "", "all done: nothing to learn")
    t:ok(L.Loops({ [2] = { [1] = true }, [1] = { [2] = true } }, 2, 1), "two that lead to each other")
    t:ok(L.Loops({ [3] = { [2] = true }, [2] = { [1] = true }, [1] = { [3] = true } }, 3, 2), "round three")
    t:ok(not L.Loops({ [3] = { [2] = true }, [2] = { [1] = true } }, 3, 2), "a chain isn't a loop")
    t:ok(L.FromWorld("Creature-0-1-0-1-2121-000000") and L.FromWorld("GameObject-0-1-0-1-55-0"), "an NPC, a board")
    t:ok(not L.FromWorld("Player-1-0000") and not L.FromWorld(nil), "not another player, not an item of yours")
    t:eq(L.MissWords({ name = "Trollbane", giver = "Nimboya", zone = "Stranglethorn Vale", xp = 925 }),
        "Trollbane, from Nimboya in Stranglethorn Vale, leads here: 925 XP if you do it first. Take this one first and it's gone.", "what you'd miss")
    t:eq(L.MissWords({ name = "Trollbane" }), "Trollbane leads here. Take this one first and it's gone.", "no XP said that isn't known")
end)

-- Two quests of the test's own: 90000639 is led to by 90000638. All stands on Flow's own functions.
local LEAD, NEXT = 90000638, 90000639
local function world(o, fn)
    local L, Q, F = ns.leadIns, ns.quests, ns.flowPlan
    local quests = {
        [LEAD] = { Id = LEAD, name = "Trollbane", level = 37, nextQuestInChain = NEXT },
        [NEXT] = { Id = NEXT, name = "Sigil of Strom", level = 37, preQuestSingle = o.pre },
    }
    local function entry(id, giver, x)
        return { id = id, name = quests[id].name, level = 37, raw = quests[id],
            starter = { id = id, name = giver, zoneId = 0, spawns = { x = x } } }
    end
    local list = { [LEAD] = entry(LEAD, "Nimboya", o.lead), [NEXT] = entry(NEXT, "Zengu", o.next or 0) }
    local freed, notNeeded, prevOf = ns.db.quests.leadFreed, ns.db.facts.notNeeded, Q.prevOf
    ns.db.quests.leadFreed, ns.db.facts.notNeeded, Q.prevOf = {}, {}, { [NEXT] = { [LEAD] = true } }
    L.Forget(true)
    local ok, err = pcall(function()
        with(Q, "QuestieGet", function(_, kind, id) if kind == "GetQuest" then return quests[id] end return { spawns = { x = o.next or 0 } } end, function()
        with(Q, "Source", function() return { get = function(id) return list[id] end } end, function()
        with(Q, "SpawnPoints", function(s) return { s } end, function()
        with(Q, "FinisherOf", function() return { NPC = { 1 } } end, function()
        with(Q, "AddMissed", function() return true end, function()
        with(F, "SpotOf", function(s) return s and s.x and { cont = 0, wx = s.x, wy = 0 } or nil end, function()
        with(F, "Me", function() return { cont = 0, wx = o.me or 0, wy = 0 } end, function()
        with(F, "KeptCost", function() return function(a, b) return math.abs(a.wx - b.wx) end end, function()
        with(L, "IsStep", function() return o.step ~= false, "you skipped it" end, function()
        with(ns.nav, "planReadAt", 1, function()
        with(ns.nav, "plan", o.plan or {}, function() fn(L, Q, quests) end)
        end) end) end) end) end) end) end) end) end) end)
    end)
    ns.db.quests.leadFreed, ns.db.facts.notNeeded, Q.prevOf = freed, notNeeded, prevOf
    L.Forget(true)
    if not ok then error(err, 0) end
end

ns:Register("test", "lead-ins: a far one lets go for good, a near one goes first", function(t)
    world({ lead = 9100 }, function(L)
        t:eq(L.Hold(NEXT), nil, "9,100 yards away: the next quest is yours to take")
        t:eq(ns.db.quests.leadFreed[NEXT][LEAD], "far", "kept: it doesn't come and go as you walk")
    end)
    world({ lead = 9200, me = 9200 }, function(L)
        local h = L.Hold(NEXT)
        t:ok(h and h.by == LEAD and h.name == "Trollbane" and h.code == "near", "beside its giver: that one first: " .. tostring(h and h.code))
    end)
    world({ lead = 300 }, function(L)
        t:eq((L.Hold(NEXT) or {}).code, "beside", "part 1 beside part 2")
        t:eq(L.Hold(LEAD), nil, "the lead-in itself waits for nothing")
    end)
    world({ lead = 300, step = false }, function(L)
        t:eq(L.Hold(NEXT), nil, "a lead-in you skipped holds nothing")
        t:eq(L.Look(NEXT)[1].words, "you skipped it", "and the diagnostics say why")
        local line = L.Line({ id = NEXT, name = "Sigil of Strom", by = LEAD, byName = "Trollbane", words = "you skipped it", giver = "Nimboya", f = {} })
        t:ok(line:find("free: Sigil of Strom", 1, true) and line:find("Nimboya", 1, true), line)
    end)
end)

ns:Register("test", "lead-ins: offered by its NPC, a quest waits for nothing, on every character", function(t)
    local AT = ns.autoTurnIn
    local changed = AT.changedAt
    world({ lead = 300, pre = { LEAD } }, function(L, Q, quests)
        AT.changedAt = nil
        with(ns.nav, "RequestCollect", function() end, function()
            t:ok(L.Hold(NEXT) ~= nil, "held before")
            t:eq(L.NotNeeded(NEXT, LEAD), false, "nothing known yet")
            t:eq(L.Offered(NEXT), true, "its giver offers it")
            t:eq(L.Hold(NEXT), nil, "it's let go at once")
            t:ok(AT.changedAt ~= nil, "auto accept waits for the route to know it")
            t:eq(L.Offered(NEXT), false, "the second time there's nothing new")
            t:ok(L.NotNeeded(NEXT, LEAD), "the part before isn't needed")
            t:ok(({ Q:WhyNot(quests[NEXT]) })[1] ~= "needs", "nor does the quest data's word for it count")
            if L.Confirm(NEXT) > 0 then   -- (0 just after a hand-in of yours: it isn't judged then)
                ns.db.quests.leadFreed = {}   -- (another character)
                t:ok(L.NotNeeded(NEXT, LEAD), "known on another character too")
                L.Forget()
                t:eq((L.Hold(NEXT) or {}).code, "beside", "where part 1 beside it still goes first: it pays, and costs nothing")
            end
        end)
    end)
    AT.changedAt = changed
end)

ns:Register("test", "lead-ins: shared as two quest numbers", function(t)
    local F, S = ns.facts, ns.share
    local lines = F.ShareLines({ notNeeded = { [639] = { [638] = true }, ["x|y"] = { [1] = true } } })
    local n = 0
    for _, l in ipairs(lines) do if l:sub(1, 2) == "B|" then n = n + 1; t:eq(l, "B|639|638", "the line") end end
    t:eq(n, 1, "one line, numbers only")
    local rec = S.FactRecords({ "B|639|638" })[1] or ""
    t:ok(rec:find("notneeded", 1, true) and rec:find("639", 1, true) and rec:find("638", 1, true), "its record: " .. rec)
end)

ns:Register("test", "lead-ins: one whose next quest you're on or past is gone", function(t)
    local Q = ns.quests
    local id = next(Q:LogIds()) or next(Q:CompletedIds())
    if id then
        t:eq(({ Q:WhyNot({ Id = LEAD, nextQuestInChain = id }) })[1], "crumb", "the next one is in your log or done")
        t:ok(Q.Past({ Id = LEAD, nextQuestInChain = id }), "off the route at once, not after the next look")
    end
    t:eq(Q.Past({ Id = LEAD, nextQuestInChain = NEXT }), false, "the next one isn't yours yet")
    t:eq(Q.Past({ Id = LEAD, nextQuestInChain = LEAD }), false, "one that names itself")
    t:eq(Q.WhyText("crumb", 1, 30, function() return "Sigil of Strom" end), "it leads to Sigil of Strom, which you're on or past", "in words")
end)

ns:Register("test", "quest log: a quest the game's list leaves out is still yours", function(t)
    local Q = ns.quests
    local on = { [639] = true, [7] = true }
    local un = Q.Unlisted({ [7] = true }, { { [7] = true, [8] = true }, { [639] = true } }, function(id) return on[id] == true end)
    t:ok(un[639] and not un[8] and not un[7], "the one you're on, not one you dropped, not one that's listed")
    local out = Q.AddUnlisted({ { id = 7 } }, { ids = { [7] = true, [90000001] = true, [8] = true },
        isOn = function(id) return id ~= 8 end, title = function() return "Sigil of Strom" end, complete = function() return false end,
        objectives = function() return { { text = "Sigil of Strom: 0/1", finished = false } } end })
    t:eq(#out, 2, "added once")
    t:ok(out[2].id == 90000001 and out[2].title == "Sigil of Strom" and #out[2].objectives == 1, "with its title and objectives")
end)

ns:Register("test", "quest journal: one that left your log without a hand-in is written down", function(t)
    local J = ns.journal
    local now = 100000
    local took = { e = "a", q = 639, t = now - 30 }
    t:eq(J.LeftOnly({ took }, 639, now, false, false), true, "taken, then gone: dropped")
    t:eq(J.LeftOnly({ took, { e = "d", q = 639, t = now + 1 } }, 639, now, false, false), false, "handed in")
    t:eq(J.LeftOnly({ took }, 639, now, true, false), false, "on it again")
    t:eq(J.LeftOnly({ took }, 639, now, false, true), false, "the game counts it done")
    local s = J.Summary({ took, { e = "x", q = 639, t = now } })
    t:ok(s.left == 1 and s.done == 0, "counted apart")
    local d = J.Dropped({ took, { e = "x", q = 639, t = now } }, function() return false end, function() return false end)
    t:eq(d[639], now - 30, "still one you dropped, by when you took it")
end)
