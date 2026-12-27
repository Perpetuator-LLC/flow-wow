-- Self-tests for what a quest is for (Quests/Purpose.lua, 26.52.85). Same harness as Modules/Tests.lua.

local _, ns = ...

local QP = ns.questPurpose

-- A made-up chain: 1 -> 2 -> 3 (next in line), 4 waits for 3 (only the turned-round index knows), and so on.
local function world(quests, o)
    o = o or {}
    local before = {}
    for id, q in pairs(quests) do q.raw = q.raw or {}; q.name = q.name or ("Quest " .. id); QP.Note(before, id, q.raw) end
    return {
        get = function(id) return quests[id] end,
        done = function(id) return o.done ~= nil and o.done[id] == true end,
        forMe = function(raw) return raw.other ~= true end,
        follows = function(id) return before[id] end,
        run = function(id) return o.run and o.run[id] end,
        boon = function(id) return o.boon and o.boon[id] end,
        prof = function(raw) return raw.requiredSkill and o.prof and o.prof[raw.requiredSkill[1]] or nil end,
        worth = function(_, q) return (q.level or 0) >= 34 and 3000 or nil end,
    }
end

ns:Register("test", "quest purpose: a quest in itself: your class's, a ticked run's, a bonus's, a profession's", function(t)
    local w = world({ [1] = { raw = { requiredClasses = 1024 } }, [2] = {}, [3] = {}, [4] = { raw = { requiredSkill = { 185, 50 } } }, [5] = { raw = { requiredSkill = { 164, 50 } } }, [6] = {} },
        { run = { [2] = "Razorfen Downs" }, boon = { [3] = "Darkmoon bonus" }, prof = { [185] = "Cooking" } })
    t:eq(QP.Of(1, w).code, "class", "the class's")
    t:eq(QP.Short(QP.Of(2, w)), "needed for Razorfen Downs", "the run's")
    t:eq(QP.Of(3, w).code, "boon", "the bonus's")
    t:eq(QP.Of(4, w).code, "profession", "a profession you have")
    t:eq(QP.Of(5, w), nil, "one you haven't")
    t:eq(QP.Of(6, w), nil, "nothing needs it")
    t:eq(QP.Of(99, w), nil, "a quest the data doesn't know")
end)

ns:Register("test", "quest purpose: it walks forward through the chain, past what's done, and takes the strongest reason", function(t)
    local quests = { [1] = { raw = { nextQuestInChain = 2 } }, [2] = {}, [3] = { raw = { preQuestSingle = { 2 } } },
        [4] = { name = "The Cure", raw = { preQuestGroup = { 3 }, requiredClasses = 1024 } }, [5] = { level = 38, raw = { preQuestSingle = { 1 } } } }
    local p = QP.Of(1, world(quests, { done = { [2] = true } }))
    t:eq(p and p.code, "class", "the class quest three further on goes before XP one further on")
    t:eq(p and p.to, 4, "which one")
    t:eq(p and p.ahead, 3, "how far")
    t:eq(QP.Short(p), "needed for your class quest The Cure", "in words")
    quests[4].raw.other = true
    p = QP.Of(1, world(quests))
    t:eq(p and p.code, "xp", "another class's isn't yours")
    t:ok(QP.Words(p):find("a quest at your level", 1, true), QP.Words(p))
end)

ns:Register("test", "quest purpose: a good quest far along isn't a reason, a circle ends, and a long chain is cut", function(t)
    local quests = {}
    for i = 1, 30 do quests[i] = { raw = { nextQuestInChain = i + 1 } } end
    quests[QP.XP_AHEAD + 2] = { level = 38, raw = { nextQuestInChain = QP.XP_AHEAD + 3 } }
    t:eq(QP.Of(1, world(quests)), nil, "one too many on")
    t:eq((QP.Of(2, world(quests)) or {}).code, "xp", "near enough from the second")
    t:eq(QP.Of(1, world({ [1] = { raw = { nextQuestInChain = 2 } }, [2] = { raw = { nextQuestInChain = 1 } } })), nil, "a circle")
    local _, seen = QP.Of(20, world(quests))
    t:ok(#QP.Touched({ [20] = seen, [5] = { [5] = true } }, 25) == 1, "a quest on the way done: only that answer is asked again")
    t:eq(QP.Of(20, world(quests, { run = { [31] = "x" } })), nil, "a quest the data doesn't have ends it")
end)

ns:Register("test", "quest purpose: Flow Quest Log says it, and never calls such a quest one to drop", function(t)
    local QR = ns.questReview
    local low = { level = 22, myLevel = 37, title = "x" }
    t:eq((QR.Verdict(low)), "drop", "nothing needs it")
    low.purpose = "needed for Razorfen Downs"
    local word, why = QR.Verdict(low)
    t:eq(word, "later", "needed")
    t:ok(why:find("needed for Razorfen Downs", 1, true), why)
    low.onRoute = true
    t:eq(select(2, QR.Verdict(low)), "on your route: needed for Razorfen Downs", "on the route")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, dungeon = "Razorfen Downs", purpose = "needed for Razorfen Downs" })), "run", "a ticked run's quest waits for the run")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, dungeon = "Razorfen Downs" })), "drop", "unticked: as before")
end)

ns:Register("test", "quest purpose: Flow Plan's fast way keeps a low quest something needs; the step says why", function(t)
    local PS, WH = ns.planStops, ns.whyHere
    local want = { fast = true, level = 37 }
    t:eq(select(2, PS.Chosen({ id = 1, doable = true, level = 27 }, want)), "low", "left out")
    t:eq((PS.Chosen({ id = 1, doable = true, level = 27, purpose = "needed for x" }, want)), "fast", "kept")
    local r = WH.Reasons({ quest = true, log = true, purpose = "It's needed for Razorfen Downs." })
    t:eq(r[1] and r[1].code, "need", "a reason of its own")
    r = WH.Reasons({ quest = true, log = true, class = true, purpose = "It's a quest for your class." })
    t:eq(r[1] and r[1].code, "class", "not said twice")
    for _, x in ipairs(r) do t:ok(x.code ~= "need", "not said twice") end
end)

ns:Register("test", "quest purpose: asking the game never errors, and an answer is kept", function(t)
    for id in pairs(ns.quests:LogIds()) do
        local p = QP.For(id)
        t:eq(QP.For(id), p, "the same answer")
        t:ok(p == nil or type(QP.Short(p)) == "string", "words")
    end
    t:eq(QP.For(nil), nil, "no quest")
    t:eq(QP.For("x"), nil, "not a number")
    t:eq(QP.Short(nil), nil, "no words for none")
end)
