-- Self-tests for 26.53.69: the quest on your screen is judged by itself, at once, by the route's own rules
-- (OffRoute.lua, OR.Judge), and one left to you says why on the quest window (AutoTurnIn.lua, AT.LeftWords).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back (what's left by the
-- testAside "left to you").

local _, ns = ...

local with = ns.tests.With

-- Stands several of Flow's own in at once: { { table, name, value }, ... }
local function all(list, fn, i)
    i = i or 1
    local e = list[i]
    if not e then return fn() end
    return with(e[1], e[2], e[3], function() return all(list, fn, i + 1) end)
end

-- The one handed in, the one that follows it, and a third of the same NPC's. Made up, as is their giver.
local FIRST, NEXT, THIRD = 987654301, 987654302, 987654303
local NAME = "Test Enchantment"   -- (the first two have one name, as in the report)
local ZONE = 1434

-- An NPC of a zone of yours with quests of your level, and nothing in the way. o: { level (against yours), zoneOn, read (when the
-- route read the game), changed, source (false: the quest data isn't read yet), all, more = stand-ins }
-- fn(took, S): took = { how many accepted }; S: what a test may change on the way.
local function stand(o, fn)
    local AT, N, Q = ns.autoTurnIn, ns.nav, ns.quests
    local mine = ns.api.Safe(UnitLevel("player")) or 1
    local S = { zoneOn = o.zoneOn ~= false, source = o.source ~= false, plan = {} }
    local quests = {}
    for id, name in pairs({ [FIRST] = NAME, [NEXT] = NAME, [THIRD] = "Test Errand" }) do
        quests[id] = { id = id, name = name, level = mine + (o.level or 0), raw = { name = name, preQuestSingle = id == NEXT and { FIRST } or nil },
                       starter = { name = "Test Seer", zoneId = 33, spawns = { [33] = { { 32, 29 } } } } }
    end
    local src = { get = function(id) return quests[id] end }
    local took, said = {}, {}
    local list = {
        { Q, "Source", function() return S.source and src or nil end },
        { Q, "QuestieGet", function(_, what, id) return what == "GetQuest" and quests[id] and quests[id].raw or nil end },
        { Q, "IsCompleted", function(_, id) return id == FIRST end }, { Q, "InLog", function() return false end },
        { Q, "FreeSlots", function() return o.free or 10 end },
        { ns.dungeons, "Fit", function() return nil end }, { ns.dungeons, "Unpicked", function() return nil end },
        { ns.dungeons, "Claims", function() return false end }, { ns.dungeons, "RunOnly", function() return false end },
        { ns.dungeons, "Indexing", function() return not S.source end },
        { ns.partyHelp, "FilterGoals", function(_, l) return l end }, { ns.profFocus, "On", function() return false end },
        { ns.routeMode, "Ask", function() return nil end }, { ns.leanLog, "Judge", function() return nil end },
        { ns.leanLog, "Offer", function() return nil end }, { ns.logRoom, "Waits", function() return nil end },
        { ns.startsNow, "Now", function() return nil end }, { ns.rivals, "OfferWords", function() return nil end },
        { ns.leadIns, "OfferedHere", function() end },
        { N, "ZoneOn", function() return S.zoneOn end }, { N, "IsCity", function() return false end },
        { N, "ZoneNameOf", function() return "Hillsbrad Foothills" end }, { ns.zoneQuests, "UiOf", function() return ZONE end },
        { N, "Includes", function(_, kind) return o[kind] ~= false end }, { N, "plan", S.plan }, { N, "blockedGoals", {} }, { N, "hiddenGoals", {} },
        { N, "planReadAt", o.read or 100 }, { AT, "changedAt", o.changed or 101 }, { AT, "trail", {} },
        { AT, "Paused", function() return S.hand == true end }, { AT, "RouteOn", function() return true end }, { AT, "AllOn", function() return S.all == true end },
        { AT, "OfferedBy", function() return "npc" end }, { AT, "StillUp", function() return S.gone ~= true end }, { AT, "Take", function() took[#took + 1] = true end },
        { ns.acceptBar, "On", function() return o.bar ~= false end }, { ns, "Print", function(_, s) said[#said + 1] = tostring(s) end },
    }
    S.said = said
    all(list, function() fn(took, S) end)
    AT.byFlow[NEXT], AT.byFlow[THIRD] = nil, nil
end
local function offer(id) ns.autoTurnIn._detailOffer(id, nil, { title = NAME, text = "Bring them to me." }) end

ns:Register("test", "offers: the quest a hand-in opens is accepted at once, the route still reading (22:39 on 29 Dec)", function(t)
    -- Handed in at 970211.30, the next one's page 0.2 s later; the route had read your quests before that, and heard of the
    -- new one five seconds later. It was "left to you" after two, with "Flow can't say why".
    stand({ read = 970211.14, changed = 970211.30 }, function(took)
        local AT, Q = ns.autoTurnIn, ns.quests
        t:ok(AT.RouteBehind(AT.changedAt, AT.RouteReadAt()), "the route is behind")
        with(Q, "MissedScanning", function() return true end, function() offer(NEXT) end)
        t:eq(#took, 1, "accepted all the same, in the same moment")
        t:ok(AT.left == nil and AT.LeftWords(AT.left) == nil, "nothing left to you, no line")
        local line = AT.trail[#AT.trail] or ""
        t:ok(line:find("accepted", 1, true) and not line:find("after", 1, true), "without a wait: " .. line)
    end)
end)

ns:Register("test", "offers: the route counts as read from when the look its quests came from began", function(t)
    local N = ns.nav
    t:eq(N.KnowsFrom(200, 150), 150, "gathered at 200 from a look begun at 150: what changed at 180 isn't in it")
    t:eq(N.KnowsFrom(200, 210), 200, "a look begun later: from when the log was read")
    t:eq(N.KnowsFrom(200, math.huge), 200, "no quest data, or no quests wanted: nothing to look for")
    t:eq(N.KnowsFrom(200, nil), 0, "the first look isn't over: it knows of none yet")
    t:ok(ns.autoTurnIn.RouteBehind(180, N.KnowsFrom(200, 150)), "a hand-in in between: behind")
end)

ns:Register("test", "offers: judged alone at once; a wait only when that can't be said, and never \"not on your route\" after it", function(t)
    local AT, LOOKING = ns.autoTurnIn, ns.offRoute.LOOKING
    local function is(more, verdict, msg)
        local o = { route = true, free = 10, behind = true, waited = 0 }
        for k, v in pairs(more) do o[k] = v end
        local v, why = AT.Decide(o)
        t:eq(v, verdict, msg .. " (" .. tostring(why) .. ")")
        return why
    end
    is({ judged = true }, "accept", "one of the route's, the route behind: taken")
    t:eq(is({ judged = false, off = "3 levels above yours" }, "leave", "not one of them: left at once"), "3 levels above yours", "with its reason")
    is({}, "wait", "not known yet: a moment")
    t:eq(is({ waited = 99 }, "leave", "waited in vain"), LOOKING, "said as that")
    is({ judged = true, lean = "waits" }, "lean", "one that waits for room in the log: said at once too")
    is({ judged = false, all = true }, "accept", "Accept everything: whatever is said of it")
    is({ judged = false, fromItem = true }, "accept", "an item of yours starts it: you asked for it")
end)

ns:Register("test", "offers: one rule for the look through all quests and for the one on your screen", function(t)
    local Q = ns.quests
    local src = { doable = function(id) return id ~= 3 end }
    local zones = { [33] = true }
    local function q(id, level, zone) return { id = id, level = level, zoneId = zone, raw = { name = "Test" }, starter = { zoneId = zone, spawns = {} } } end
    with(Q, "WhyNot", function() return nil end, function()
        t:eq(Q.PickUp(q(1, 30, 33), zones, 30, src), "take", "in a zone looked through, near your level")
        t:eq(Q.PickUp(q(1, 30, 40), zones, 30, src), "zone", "another zone's")
        local later = q(1, 40, 33)
        later.minLevel = 31
        t:eq(Q.PickUp(later, zones, 30, src), "level", "not offered at your level")
        t:eq(Q.PickUp(q(3, 30, 33), zones, 30, src), "notDoable", "Questie says you can't take it yet")
        t:eq(Q.PickUp(q(3, 40, 40), nil, 30, src, true), "take", "on an NPC's window: the game itself says you can")
    end)
end)

ns:Register("test", "offers: left to you: the window says why, once in the diagnostics, nothing in chat", function(t)
    local AT = ns.autoTurnIn
    stand({ level = 5 }, function(took, S)
        with(ns.quests, "Above", function() return 2 end, function()
            offer(NEXT)
            t:eq(#took, 0, "five levels above: left")
            t:eq(AT.LeftWords(AT.left), "Left to you: 5 levels above yours (Flow takes up to 2 above).", "the line")
            local tip = table.concat(AT.LeftTip(AT.left) or {}, "\n")
            t:ok(tip:find("Flow menu, Quest levels", 1, true) and tip:find("Accept everything", 1, true), "its tooltip says where to change it")
            t:eq(#S.said, 0, "chat stays quiet: the window says it")
            t:ok((AT.trail[#AT.trail] or ""):find("level: 5 levels above yours", 1, true) ~= nil, "in the diagnostics: " .. tostring(AT.trail[#AT.trail]))
            local n = #AT.trail
            AT.LookAgain()
            t:ok(#AT.trail == n and AT.left ~= nil, "looked at again, the same: not written twice")
        end)
    end)
    stand({ zoneOn = false }, function()
        offer(NEXT)
        t:eq(AT.LeftWords(AT.left), "Left to you: Hillsbrad Foothills isn't one of your zones. Click to make Hillsbrad Foothills one of your zones.", "a zone's, with what a click does")
    end)
    stand({ free = 0 }, function()
        offer(NEXT)
        t:eq(AT.LeftWords(AT.left), "Left to you: your quest log is full.", "a full log")
    end)
end)

ns:Register("test", "offers: a quest that turns out to be the route's while its window is up is taken then", function(t)
    local AT = ns.autoTurnIn
    stand({ zoneOn = false }, function(took, S)
        offer(NEXT)
        t:ok(#took == 0 and AT.left ~= nil, "not a zone of yours: left")
        S.zoneOn = true
        AT.LookAgain()
        t:eq(#took, 1, "the zone ticked meanwhile: taken")
        t:ok(AT.left == nil and (AT.trail[#AT.trail] or ""):find("left to you until now", 1, true) ~= nil, "and the line goes")
    end)
    stand({ zoneOn = false }, function(took, S)
        offer(NEXT)
        S.zoneOn, S.hand = true, true
        t:ok(AT.LookAgain() == false and #took == 0, "in a visit you do by hand: never")
    end)
    -- What a verdict goes by: anything of it changed is a reason to look again.
    local was = AT.Stamp()
    t:eq(AT.Stamp(), was, "nothing changed: the same")
    with(ns.nav, "planVersion", -1, function() t:ok(AT.Stamp() ~= was, "a new route") end)
    with(AT, "AllOn", function() return "other" end, function() t:ok(AT.Stamp() ~= was, "a tick") end)
    with(ns.nav, "ZonesSel", function() return { [987654] = true } end, function() t:ok(AT.Stamp() ~= was, "your zones") end)
end)

ns:Register("test", "offers: the quest data still being read: waited for, then said as that", function(t)
    local AT, OR = ns.autoTurnIn, ns.offRoute
    local real = OR.Judge
    stand({ source = false }, function(took, S)
        with(OR, "Judge", function(...)
            if S.source then return real(...) end
            return nil, { code = "looking", words = OR.LOOKING }, {}
        end, function()
            offer(NEXT)
            t:ok(#took == 0 and AT.left == nil, "nothing said yet, nothing left")
            AT._detailOffer(NEXT, GetTime() - AT.ROUTE_WAIT - 1, { title = NAME })
            t:eq(AT.LeftWords(AT.left), "Left to you: " .. OR.LOOKING .. ".", "too long: what it waits for")
            S.source = true
            AT.LookAgain()
            t:eq(#took, 1, "read by now: taken")
        end)
    end)
end)

ns:Register("test", "offers: an NPC's list: the route's are opened, the rest are counted with their reasons", function(t)
    local AT = ns.autoTurnIn
    local opened
    local function G(ids)
        opened = {}
        return { GetAvailableQuests = function()
            local l = {}
            for _, id in ipairs(ids) do l[#l + 1] = { questID = id, title = id == NEXT and NAME or "Test Errand", questLevel = ns.api.Safe(UnitLevel("player")) or 1, isTrivial = id == THIRD } end
            return l
        end, SelectAvailableQuest = function(id) opened[#opened + 1] = id end }
    end
    stand({}, function()
        AT._gossipNew(G({ THIRD, NEXT }))
        t:eq(opened[1], THIRD, "a grey one your route wants is opened like any other")
    end)
    stand({ zoneOn = false }, function()
        AT._gossipNew(G({ NEXT }))
        t:ok(#opened == 0 and (AT.LeftWords(AT.left) or ""):find("^" .. NAME .. " is left to you: Hillsbrad"), "one left: which and why: " .. tostring(AT.LeftWords(AT.left)))
        AT._gossipNew(G({ THIRD, NEXT }))
        t:eq(AT.LeftWords(AT.left), "2 quests are left to you. Point here to see why.", "two: how many")
        local tip = table.concat(AT.LeftTip(AT.left), "\n")
        t:ok(tip:find("Test Errand: ", 1, true) and tip:find(NAME .. ": ", 1, true), "the reasons under it")
        AT._gossipNew(G({ THIRD }))
        t:ok((AT.LeftWords(AT.left) or ""):find("^Test Errand is left"), "only a grey one: said too")
    end)
end)

ns:Register("test", "offers: a list that gives only names: which quest it is, by its giver", function(t)
    local AT, Q = ns.autoTurnIn, ns.quests
    local names, done, soon = { [1] = NAME, [2] = NAME, [3] = NAME, [4] = "Test Errand" }, { [1] = true }, { [3] = true }
    all({ { Q, "QuestieGet", function(_, what, id) return what == "GetNPC" and { questStarts = { 1, 2, 3, 4 } } or names[id] and { name = names[id], id = id } or nil end },
          { Q, "InLog", function() return false end }, { Q, "IsCompleted", function(_, id) return done[id] == true end },
          { Q, "WhyNot", function(_, raw) return soon[raw.id] and "needs" or nil end } }, function()
        t:eq(AT.IdByTitle(NAME, 99), 2, "the first is done and the third comes later: the second")
        t:eq(AT.IdByTitle("Test Errand", 99), 4, "a name of its own")
        t:eq(AT.IdByTitle("Something Else", 99), nil, "a name nobody has: not said")
        soon[3] = nil
        t:eq(AT.IdByTitle(NAME, 99), nil, "two you could take: not guessed")
    end)
end)

ns:Register("test", "click: the line over the quest window's bar shows the reason, and a click changes it", function(t)
    local B, N = ns.acceptBar, ns.nav
    stand({ zoneOn = false }, function(took, S)
        local bar = B.Build(CreateFrame("Frame", nil, UIParent))
        with(B, "bars", { Test = bar }, function()
            offer(NEXT)
            t:ok(bar.line:IsShown() and (bar.line.text:GetText() or ""):find("Left to you: Hillsbrad", 1, true) ~= nil, "the line: " .. tostring(bar.line.text:GetText()))
            t:ok(bar.line:IsMouseEnabled() ~= false, "it can be pointed at")
            t:runs("its tooltip", function() bar.line:GetScript("OnEnter")(bar.line) bar.line:GetScript("OnLeave")(bar.line) end)
            local picked
            with(N, "SetZoneOn", function(z, on) picked = z; S.zoneOn = on end, function()
                t:runs("a click", function() bar.line:GetScript("OnMouseUp")(bar.line, "LeftButton") end)
            end)
            t:eq(picked, ZONE, "the zone is one of yours now")
            t:eq(#took, 1, "and the quest is taken")
            t:ok(not bar.line:IsMouseEnabled(), "the line is out of the way again")
        end)
        bar:Hide()
    end)
    -- Accept everything ticked on the bar with a quest left: taken at once.
    stand({ zoneOn = false }, function(took, S)
        offer(NEXT)
        with(ns.db.quests, "acceptAll", false, function()
            S.all = true
            t:runs("the tick", function() B.SetAll(true) end)
        end)
        t:eq(#took, 1, "Accept everything: the one on your screen too")
    end)
end)

ns:Register("test", "offers: every reason in short words, and what a click does about it", function(t)
    local OR = ns.offRoute
    local function why(more)
        local f = { level = 40, myLevel = 36, above = 2, floor = 32, lowOn = true, newOn = true, known = true, giver = true, zoneOn = true, looked = true, zoneName = "Mulgore", zone = 7 }
        for k, v in pairs(more) do f[k] = v end
        return OR.Reason(f)
    end
    local r = why({})
    t:eq(r.words, "4 levels above yours (Flow takes up to 2 above)", "its level")
    t:eq(OR.Words(r), "4 levels above yours (Flow takes up to 2 above: Flow menu, Quest levels)", "one bracket, not two")
    t:eq(why({ level = 39 }).words, "3 levels above yours (Flow takes up to 2 above)", "three")
    t:eq(why({ above = 3, level = 40 }).words, "4 levels above yours (Flow takes up to 3 above)", "by your setting")
    t:eq(why({ custom = true }).words, "you're on a custom route", "a custom route")
    for _, own in ipairs({ { chosen = true }, { class = true }, { level = 37 } }) do t:eq(why(own), nil, "no reason: one for the route") end
    local fixes = { { { level = 30, lowOn = false }, "lowQuests" }, { { level = 36, newOn = false }, "newQuests" }, { { level = 36, bgOff = true }, "battlegrounds" } }
    for _, e in ipairs(fixes) do
        r = why(e[1])
        t:ok(r.fix and r.fix.kind == e[2] and OR.FixWords(r.fix) ~= nil, r.words .. ": a click ticks it")
    end
    t:eq(why({ level = 36, zoneOn = false }).fix.zone, 7, "a zone: a click picks it")
    t:eq(OR.FixWords(why({}).fix), nil, "a level: no click")
    t:eq(why({ level = 30, lowOn = false, chain = true }), nil, "the next part of a chain you're doing: low or not")
    -- Offered by an NPC: what only says "you can't get it yet" is no reason.
    t:eq(why({ level = 36, here = true, known = false }), nil, "one the quest data doesn't have")
    t:eq(why({ level = 36, here = true, giver = false }), nil, "nor where its giver stands")
    t:eq(why({ level = 36, object = true }).code, "object", "started by an object: yours")
end)

ns:Register("test", "offers: the diagnostics judge some of your route's own steps, and say when one comes out otherwise", function(t)
    local OR, N = ns.offRoute, ns.nav
    local goals = { { key = "pickup:987654391", provider = "pickups", title = "One" }, { key = "pickup:987654392", provider = "pickups", title = "Two" },
        { key = "pickup:987654393", provider = "pickups", title = "Held", blockedBy = "later" }, { key = "turnin:987654394", provider = "log" } }
    with(N, "Goals", function() return goals end, function()
        with(OR, "Judge", function(id) if id == 987654391 then return true end return false, { code = "zone", words = "Mulgore isn't one of your zones" } end, function()
            local line, bad = OR.Agree()
            t:ok(line:find("1 of 2", 1, true) ~= nil and #bad == 1 and bad[1]:find("Two", 1, true) and bad[1]:find("Mulgore", 1, true), tostring(line) .. "; " .. tostring(bad[1]))
        end)
    end)
    t:runs("one nobody knows", OR.Judge, 987654399, { here = "npc", level = 30, fresh = true })
end)
