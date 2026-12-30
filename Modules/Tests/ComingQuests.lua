-- Self-tests for 26.53.70: a quest coming up keeps things in your bags only when your route would send you to it
-- (Quests/QuestData.lua Q.ComingRefused, Items/Disposition.lua's questNeeds). Same harness as Modules/Tests.lua; what they
-- change is stood in, and put back.

local _, ns = ...

local with = ns.tests.With

-- Stands several of Flow's own in at once: { { table, name, value }, ... }
local function all(list, fn, i)
    i = i or 1
    local e = list[i]
    if not e then return fn() end
    return with(e[1], e[2], e[3], function() return all(list, fn, i + 1) end)
end
local function no() return false end
-- What it goes by, for somebody of level 41. o: what's different
local function rules(o)
    local r = { level = 41, low = true, asked = no, hidden = no, continues = no }
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end

ns:Register("test", "quests coming up: one your route won't send you to is refused, one a level or two off isn't (26.53.70)", function(t)
    local Q = ns.quests
    local above, fit = 2, nil
    all({ { Q, "Above", function() return above end }, { ns.dungeons, "Fit", function() return fit end } }, function()
        local function why(level, o) return Q.ComingRefused({ id = 987654401, level = level }, rules(o)) end
        t:eq(why(60), "high", "a level 60 quest at 41, though it asks for level 26 only: the Donation of Silk")
        t:eq(why(43), nil, "2 above: the route takes it now")
        t:eq(why(46), nil, "5 above: it will within 3 levels")
        t:eq(why(47), "high", "6 above: not soon")
        above = 0
        t:eq(why(45), "high", "Quest levels at your level and below: 4 above is refused")
        above = Q.ANY_ABOVE
        t:eq(why(60), nil, "Quest levels at any level: it counts")
        above = 2
        t:eq(why(36), nil, "a low one, with Low-level quests ticked")
        t:eq(why(36, { low = false }), "low", "and without")
        t:eq(why(37, { low = false }), nil, "4 below you isn't low")
        t:eq(why(20, { low = false, continues = function() return true end }), nil, "the next part of a chain you're doing")
        t:eq(why(41, { hidden = function() return true end }), "hidden", "one you took off your route")
        t:eq(why(60, { asked = function() return true end }), nil, "one you asked for always counts")
        t:eq(why(0), nil, "a level the data doesn't say")
        t:eq(why(60, { reading = true }), nil, "nothing is let go while the quest data is read")
        fit = { ok = true }
        t:eq(why(60), nil, "a dungeon's quest goes by its dungeon")
        t:eq(why(20, { low = false }), nil, "and is never a low-level one")
        fit = { ok = false }
        t:eq(why(41), "high", "a dungeon too high for you")
    end)
end)

ns:Register("test", "quests coming up: the bags and the route judge a quest's level alike (26.53.70)", function(t)
    local Q, N = ns.quests, ns.nav
    all({ { ns.dungeons, "Fit", function() return nil end }, { N, "Includes", function(_, kind) return kind ~= "lowQuests" end } }, function()
        local route = Q.PickupRules()
        local mine = ns.api.Safe(UnitLevel("player"))
        local bad = 0
        for level = 1, 70 do
            local q = { id = 987654402, level = level, starter = { spawns = {} }, raw = {} }
            local code = Q.ComingRefused(q, rules({ level = mine, low = false }))
            local takes = route.within(q) and level >= route.floor
            if (takes and code) or (code == "low") ~= (level < route.floor) or (code == "high") ~= (level > route.ceiling + 3) then bad = bad + 1 end
        end
        t:eq(bad, 0, "what the route takes is never refused, and what's refused the route doesn't take")
    end)
end)

ns:Register("test", "quests coming up: what counts as asked for, and what you hid for good (26.53.70)", function(t)
    local Q, N = ns.quests, ns.nav
    local ID, claimed, added = 987654403, false, false
    all({ { ns.dungeons, "Indexing", no }, { ns.dungeons, "Claims", function() return claimed end }, { ns.dungeons, "PreparedKeys", function() return {} end },
          { ns.focus, "Sets", function() return { [ID + 1] = true }, {}, {} end }, { Q, "AskedAnywhere", function() return added end }, { Q, "handOver", { [ID + 2] = true } },
          { ns.db.nav, "hidden", { ["pickup:" .. ID] = true, ["pickup:" .. ID + 1] = time() + 600, ["pickup:" .. ID + 2] = { level = 90 } } } }, function()
        local r = Q.ComingRules()
        t:eq(r.asked({ id = ID, raw = {} }), false, "nothing asked for")
        t:ok(r.asked({ id = ID + 1, raw = {} }), "on a custom route of yours")
        t:ok(r.asked({ id = ID + 2, raw = {} }), "a quest of yours makes it a step")
        t:ok(r.asked({ id = ID, raw = { requiredClasses = 1024 } }), "your class's")
        claimed = true
        t:ok(r.asked({ id = ID, raw = {} }), "a dungeon run's")
        claimed, added = false, true
        t:ok(r.asked({ id = ID, raw = {} }), "added to your plan, or a boon's")
        t:ok(r.hidden(ID) and not r.hidden(ID + 1) and not r.hidden(ID + 2) and not r.hidden(ID + 3), "hidden for good, not for a while or a few levels")
        -- What makes it judged again.
        local was = Q.ComingStamp()
        t:eq(Q.ComingStamp(), was, "nothing changed: the same")
        with(Q, "Above", function() return 77 end, function() t:ok(Q.ComingStamp() ~= was, "Quest levels") end)
        with(ns.db.nav, "hidden", {}, function() t:ok(Q.ComingStamp() ~= was, "put back on your route") end)
        with(N, "YourTick", function() return "other" end, function() t:ok(Q.ComingStamp() ~= was, "Low-level quests") end)
        with(ns.focus, "Sets", function() return {}, {}, {} end, function() t:ok(Q.ComingStamp() ~= was, "your picks") end)
    end)
    -- Professions mode puts quests off the route for a while: your own tick is what counts.
    all({ { ns.db.nav, "kinds", { lowQuests = true } }, { ns.profFocus, "Kind", no } }, function()
        t:eq(N:Includes("lowQuests"), false, "off the route in professions mode")
        t:eq(N:YourTick("lowQuests"), true, "your tick stands")
    end)
    with(ns.db.nav, "kinds", {}, function() t:eq(N:YourTick("lowQuests"), false, "never ticked: as Flow comes") end)
end)

ns:Register("test", "quests coming up: one that counts goes before one that doesn't (26.53.70)", function(t)
    local Q = ns.quests
    local function quest(name, level) return { name = name, level = level, ObjectiveData = { { Type = "item", Id = 777 } } } end
    local function map(...)
        local m = {}
        for _, a in ipairs({ ... }) do Q.AddQuestItems(m, quest(a[1], a[2]), a[3], a[4], a[5]) end
        return m[777]
    end
    local far, near, log = { "Far", 60, 1, false, "high" }, { "Near", 44, 2, false }, { "On", 40, 3, true }
    for _, x in ipairs({ map(far, near), map(near, far) }) do
        t:ok(x.quest == "Near" and x.refused == nil and x.questID == 2, "the one that counts is named, whichever comes first")
    end
    local low = { "Low", 20, 4, false, "low" }
    for _, x in ipairs({ map(low, near), map(near, low) }) do t:ok(x.quest == "Near" and not x.refused, "though the other's level is lower") end
    t:eq(map(far, low).refused, "low", "neither counts: the lower one is named")
    for _, x in ipairs({ map(log, far), map(far, log) }) do
        t:ok(x.quest == "On" and x.inLog and not x.later and x.laterOut and not x.refused, "in your log, and a refused one later")
    end
    for _, x in ipairs({ map(log, far, near), map(far, near, log), map(near, log, far) }) do t:ok(x.later and not x.refused, "and one that counts later") end
    local a, b = { [1] = { questID = 1, level = 60 } }, { [1] = { questID = 1, level = 60 } }
    t:ok(Q.SameItems(a, b), "the same list: your things aren't decided again")
    b[1].refused = "high"
    t:ok(not Q.SameItems(a, b) and not Q.SameItems(a, {}) and not Q.SameItems({}, a), "a refusal more, a thing less, a thing more: they are")
end)

ns:Register("test", "quests coming up: silk isn't kept for a quest your route won't send you to (26.53.70)", function(t)
    local D, Q = ns.disposition, ns.quests
    local rule = ns:Get("disposition", "questNeeds").check
    local need, price, keys = nil, 194, {}
    local function item(o)
        local i = { id = 987654404, classID = 7, link = "item:987654404", name = "Test Cloth", sellPrice = 150 }
        for k, v in pairs(o or {}) do i[k] = v end
        return i
    end
    all({ { Q, "QuestItems", function() return { [987654404] = need } end }, { D, "BuyBackEach", function() return price end },
          { ns.api, "Count", function() return 169 end }, { Q, "CountInLog", function() return 12 end }, { ns.leftovers, "RouteKeys", function() return keys end } }, function()
        need = { quest = "A Donation", level = 60, questID = 5, refused = "high" }
        local i = item()
        t:eq(rule(i), nil, "too high for the route: the usual rules decide, however many you hold")
        t:eq(i.cheapLater, "A Donation (level 60) is too high for you to be sent to", "and the reason can say so")
        local function kept(it, msg)
            local v = rule(it)
            t:ok(v and v.action == "keep" and v.reason:find("for an upcoming quest: A Donation (level 60)", 1, true) and not v.keepCount, msg)
        end
        kept(item({ bound = true }), "soulbound: kept")
        kept(item({ classID = 12 }), "a quest's own item: kept")
        price = nil
        kept(item(), "no price known: kept")
        price, keys = 194, { ["pickup:5"] = true }
        kept(item(), "a step of your route all the same: kept")
        keys, need = {}, { quest = "A Donation", level = ns.api.Safe(UnitLevel("player")), questID = 5 }
        t:ok(rule(item()), "one the route takes: kept as before")
        -- In your log: the number it asks for, unless one that counts comes later.
        need = { quest = "On", level = 40, questID = 6, inLog = true }
        t:eq(rule(item()).keepCount, 12, "a quest in your log: its number")
        need.laterOut = true
        t:eq(rule(item()).keepCount, 12, "a refused one later adds nothing")
        t:eq(rule(item({ bound = true })).keepCount, nil, "unless it can't be had again")
        need.later = true
        t:eq(rule(item()).keepCount, nil, "one that counts later: all of it, as before")
    end)
    t:eq(Q.ComingWords("hidden", "A Donation", 60), "you took A Donation off your route", "hidden, in words")
    t:eq(Q.ComingWords("low", "A Donation", 12), "A Donation (level 12) is low-level for you, and those are off your route", "low, in words")
    t:runs("the diagnostics' lines", Q.ComingLines)
end)
