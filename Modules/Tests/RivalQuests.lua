-- Self-tests for rival quests (0.35.844, Rivals.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); everything they stand in for is Flow's own, and put back.
--
-- "Gelkis Alliance and Magram Alliance were both in my log. I finished Gelkis and handed it in; Magram
-- is still there and Flow never said a word. Shouldn't it tell me that before?"

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- Made-up numbers in the shape of the quest data's two Desolace quests, and two reputation quests
-- that have nothing to do with each other.
local GELKIS, MAGRAM, TIMBER, CENARION = 987654601, 987654602, 987654603, 987654604
local UTHEK, WARUG, MAG1, MAG2, GEL1, GEL2 = 987654610, 987654611, 987654612, 987654613, 987654614, 987654615
local TGIVER, CGIVER, DEAD1, TWI1 = 987654620, 987654621, 987654622, 987654623
local F_GEL, F_MAG, F_TIMB, F_CEN = 92, 93, 576, 609
local T = { [UTHEK] = 1001, [GEL1] = 1001, [GEL2] = 1001, [WARUG] = 1002, [MAG1] = 1002, [MAG2] = 1002,
    [TGIVER] = 1003, [DEAD1] = 1004, [CGIVER] = 1005, [TWI1] = 1006 }

local function repQuest(id, name, fid, giver, kills, extra)
    local spawnList = {}
    for _, k in ipairs(kills) do spawnList[k] = { Id = k, Name = "creature " .. k, Spawns = { [405] = { { 50, 50 } } } } end
    local q = { Id = id, name = name, Starts = { NPC = { giver } }, Finisher = { NPC = { giver } },
        ObjectiveData = { { Type = "reputation", Id = fid, RequiredRepValue = 3000 } },
        SpecialObjectives = { [1] = { Type = "monster", Id = kills[1], Icon = 1, spawnList = spawnList } } }
    for k, v in pairs(extra or {}) do q[k] = v end
    return q
end

local function quests(extra)
    extra = extra or {}
    return {
        [GELKIS] = repQuest(GELKIS, "Gelkis Alliance", F_GEL, UTHEK, { MAG1, MAG2 }, extra[GELKIS]),
        [MAGRAM] = repQuest(MAGRAM, "Magram Alliance", F_MAG, WARUG, { GEL1, GEL2 }, extra[MAGRAM]),
        [TIMBER] = repQuest(TIMBER, "Timbermaw Ally", F_TIMB, TGIVER, { DEAD1 }, extra[TIMBER]),
        [CENARION] = repQuest(CENARION, "Cenarion Task", F_CEN, CGIVER, { TWI1 }, extra[CENARION]),
    }
end

local NAMES = { [F_GEL] = "Gelkis Clan Centaur", [F_MAG] = "Magram Clan Centaur", [F_TIMB] = "Timbermaw Hold", [F_CEN] = "Cenarion Circle" }

-- Runs fn with Flow's quest data, factions and saved pairs stood in for. o: { quests, standing = { [fid] = n },
-- template (true: the NPCs' factions known), learned = { [npc] = { [fid] = change } }, done = { [id] = true } }
local function world(o, fn)
    local RV, Q = ns.rivals, ns.quests
    local db = o.quests or quests()
    local ctx = {
        template = function(npc) return o.template ~= false and T[npc] or nil end,
        repOfKill = function(npc) return o.learned and o.learned[npc] or nil end,
    }
    local saved = ns.db.quests.rivals
    ns.db.quests.rivals = o.pairs or {}
    local ok, err = pcall(function()
        with(RV, "Quest", function(id) return db[id] end, function()
        with(RV, "Faction", function(fid) return NAMES[fid], o.standing and o.standing[fid] or 0 end, function()
        with(RV, "After", function() return 0 end, function()
        with(RV, "ctx", ctx, function()
        with(Q, "IsCompleted", function(_, id) return o.done and o.done[id] or false end, function()
            fn(RV)
        end) end) end) end) end)
    end)
    ns.db.quests.rivals = saved
    RV.last = nil
    if not ok then error(err, 0) end
end

local function goalsFor(ids)
    local out = {}
    for _, id in ipairs(ids) do
        out[#out + 1] = { key = id .. ":wp", title = "work " .. id }
        out[#out + 1] = { key = id .. ":done", title = "turn in " .. id }
    end
    return out
end
local function byKey(goals)
    local t = {}
    for _, g in ipairs(goals) do t[g.key] = g end
    return t
end

ns:Register("test", "rival quests: found from the quest data and the game, not from a list of quests", function(t)
    local RV = ns.rivals
    local db = quests()
    local people = { template = function(npc) return T[npc] end }
    t:eq(RV.Rivals(db[GELKIS], db[MAGRAM], people), "people", "each one's kills are the other's own people")
    t:eq(RV.Rivals(db[GELKIS], db[MAGRAM], {}), nil, "with no word from the data or the game, not rivals")
    local reward = quests({ [GELKIS] = { reputationReward = { { F_GEL, 350 }, { F_MAG, -350 } } } })
    t:eq(RV.Rivals(reward[GELKIS], reward[MAGRAM], {}), "reward", "handing one in lowers the other's faction")
    local learned = { repOfKill = function(npc) return npc == MAG1 and { [F_GEL] = 20, [F_MAG] = -100 } or nil end }
    t:eq(RV.Rivals(db[GELKIS], db[MAGRAM], learned), "kill", "the game said a kill for one lowered the other's faction")
    -- (ns.facts.RepOfKill keys by the faction's name, as the game's message gives it.)
    local byName = { nameOf = function(f) return NAMES[f] end,
        repOfKill = function(npc) return npc == MAG2 and { ["Gelkis Clan Centaur"] = 20, ["Magram Clan Centaur"] = -100 } or nil end }
    t:eq(RV.Rivals(db[GELKIS], db[MAGRAM], byName), "kill", "the same with the faction's name")
    local gives = { nameOf = function(f) return NAMES[f] end, repOfKill = function() return { ["Gelkis Clan Centaur"] = 20 } end }
    t:eq(RV.Rivals(db[GELKIS], db[TIMBER], gives), nil, "a kill that only raises a faction makes no rival")
    local excl = quests({ [MAGRAM] = { exclusiveTo = { GELKIS } } })
    t:eq(RV.Rivals(excl[GELKIS], excl[MAGRAM], {}), "exclusive", "the quest data says only one can be taken")
    t:eq(RV.Rivals(db[TIMBER], db[CENARION], people), nil, "two reputation quests that don't touch each other aren't rivals")
    t:eq(RV.Rivals(db[GELKIS], db[TIMBER], people), nil, "nor Gelkis and Timbermaw")
end)

ns:Register("test", "rival quests: both in your log, the route plans one side and says why", function(t)
    local log = { { id = GELKIS, title = "Gelkis Alliance" }, { id = MAGRAM, title = "Magram Alliance" },
        { id = TIMBER, title = "Timbermaw Ally" }, { id = CENARION, title = "Cenarion Task" } }
    world({ standing = { [F_GEL] = 1800, [F_MAG] = 300 } }, function(RV)
        local now = RV.Now(log)
        local g, m = now.verdicts[GELKIS], now.verdicts[MAGRAM]
        t:eq(g and g.status, "keep", "Gelkis Alliance is planned: you're further along")
        t:eq(m and m.status, "drop", "Magram Alliance is the one to drop")
        t:ok(m and m.why:find("further along", 1, true) ~= nil and m.why:find("60%", 1, true) ~= nil, "the reason says how far: " .. tostring(m and m.why))
        t:eq(now.verdicts[TIMBER], nil, "Timbermaw Ally has no rival")
        local goals = RV.Apply(goalsFor({ GELKIS, MAGRAM, TIMBER }), now)
        local k = byKey(goals)
        t:ok(k[MAGRAM .. ":wp"].blockedBy and k[MAGRAM .. ":wp"].blockedBy:find("^Rivals with Gelkis Alliance") ~= nil,
            "Magram's kills are off the route with the reason: " .. tostring(k[MAGRAM .. ":wp"].blockedBy))
        t:ok(k[MAGRAM .. ":done"].blockedBy ~= nil, "and its turn-in")
        t:eq(k[GELKIS .. ":wp"].blockedBy, nil, "Gelkis' steps stay on the route")
        t:ok(k[GELKIS .. ":wp"].details and k[GELKIS .. ":wp"].details[1]:find("Rivals with Magram Alliance: Flow plans this side", 1, true) == 1,
            "and say why it's this side")
        t:eq(k[TIMBER .. ":wp"].blockedBy, nil, "Timbermaw's untouched")
        t:ok(ns.db.quests.rivals[GELKIS] and ns.db.quests.rivals[GELKIS][MAGRAM] == "people", "the pair is remembered for after the hand-in")
        local QR = ns.questReview
        local word, why = QR.Verdict({ title = "Magram Alliance", rival = m, level = 33, myLevel = 33 })
        t:eq(word, "drop", "Flow Quest Log: Magram is one to drop (its Drop button)")
        t:ok(why:find("rivals with Gelkis Alliance", 1, true) == 1, "and says why: " .. tostring(why))
        local w2, why2 = QR.Verdict({ title = "Gelkis Alliance", rival = g, onRoute = true })
        t:eq(w2, "now", "Gelkis is still Do now")
        t:ok(why2:find("Flow plans this side", 1, true) ~= nil, "and says it's the side Flow plans: " .. tostring(why2))
        local adv = RV.Advice(now.verdicts, function(id) return id == MAGRAM and "Magram Alliance" or "?" end)
        t:eq(#adv, 1, "one line in Flow Improvements")
        t:eq(adv[1] and adv[1].text, "Drop Magram Alliance: rivals with Gelkis Alliance", "which says what to drop")
    end)
    -- The other way round when Magram is further along.
    world({ standing = { [F_GEL] = 0, [F_MAG] = 2400 } }, function(RV)
        local now = RV.Now(log)
        t:eq(now.verdicts[MAGRAM] and now.verdicts[MAGRAM].status, "keep", "Magram further along: Magram is planned")
        t:eq(now.verdicts[GELKIS] and now.verdicts[GELKIS].status, "drop", "and Gelkis is the one to drop")
    end)
    -- A finished side wins whatever the standing.
    world({ standing = { [F_GEL] = 0, [F_MAG] = 2400 } }, function(RV)
        local now = RV.Now({ { id = GELKIS, title = "Gelkis Alliance", complete = true }, { id = MAGRAM, title = "Magram Alliance" } })
        t:eq(now.verdicts[MAGRAM] and now.verdicts[MAGRAM].status, "lost", "Gelkis finished: Magram can't be")
    end)
end)

ns:Register("test", "rival quests: one side handed in, the other is flagged to abandon", function(t)
    world({ pairs = { [GELKIS] = { [MAGRAM] = "people" }, [MAGRAM] = { [GELKIS] = "people" } }, done = { [GELKIS] = true } }, function(RV)
        local now = RV.Now({ { id = MAGRAM, title = "Magram Alliance" } })
        local v = now.verdicts[MAGRAM]
        t:eq(v and v.status, "lost", "Magram Alliance can't be finished")
        t:eq(RV.Words(v, "Magram Alliance", "log"), "can't finish: rivals with Gelkis Alliance (you handed in Gelkis Alliance)", "Flow Quest Log's words")
        local adv = RV.Advice(now.verdicts, function() return "Magram Alliance" end)
        t:ok(adv[1] and adv[1].text:find("^Abandon Magram Alliance: it can't be finished") ~= nil, "Flow Improvements: " .. tostring(adv[1] and adv[1].text))
        local k = byKey(RV.Apply(goalsFor({ MAGRAM }), now))
        t:ok(k[MAGRAM .. ":wp"].blockedBy and k[MAGRAM .. ":wp"].blockedBy:find("^Can't finish: rivals with Gelkis Alliance") ~= nil,
            "its kills are off the route: " .. tostring(k[MAGRAM .. ":wp"].blockedBy))
        local word, why = ns.questReview.Verdict({ title = "Magram Alliance", rival = v, onRoute = false })
        t:eq(word, "drop", "Flow Quest Log gives it the Drop button")
        t:ok(why:find("^can't finish") ~= nil, "marked can't finish")
    end)
    -- From the quest data alone (exclusive), with nothing remembered.
    world({ quests = quests({ [MAGRAM] = { exclusiveTo = { GELKIS } } }), done = { [GELKIS] = true } }, function(RV)
        local now = RV.Now({ { id = MAGRAM, title = "Magram Alliance" } })
        t:eq(now.verdicts[MAGRAM] and now.verdicts[MAGRAM].status, "lost", "the data's exclusive quest you handed in: can't finish")
    end)
end)

ns:Register("test", "rival quests: an offer of the rival is not taken for you, and says why", function(t)
    world({}, function(RV)
        local words = RV.OfferWords(MAGRAM, "Magram Alliance", RV.Now({ { id = GELKIS, title = "Gelkis Alliance" } }))
        t:eq(words, "Magram Alliance: you're working for the Gelkis Clan Centaur (Gelkis Alliance); this one undoes it", "the words")
        t:eq(RV.OfferWords(TIMBER, "Timbermaw Ally", RV.Now({ { id = GELKIS, title = "Gelkis Alliance" } })), nil, "a quest that isn't a rival: nothing")
        local AT = ns.autoTurnIn
        local base = { route = true, all = true, onRoute = true }
        local v, why = AT.Decide({ route = true, all = true, onRoute = true, rival = words })
        t:eq(v, "rival", "not accepted, even with Accept everything")
        t:eq(why, words, "and the reason is the words")
        t:eq((AT.Decide(base)), "accept", "the same offer with no rival is taken")
        t:eq((AT.Decide({ held = true, rival = words })), "skip", "Ctrl or Shift held: still yours")
        local k = byKey(RV.Apply({ { key = "pickup:" .. MAGRAM, title = "Magram Alliance" }, { key = "pickup:" .. TIMBER, title = "Timbermaw Ally" } },
            RV.Now({ { id = GELKIS, title = "Gelkis Alliance" } })))
        t:ok(k["pickup:" .. MAGRAM].blockedBy ~= nil, "the route doesn't send you to pick it up")
        t:eq(k["pickup:" .. TIMBER].blockedBy, nil, "another reputation quest's pickup stays")
    end)
end)

ns:Register("test", "rival quests: a pair of reputation quests that aren't rivals is unchanged", function(t)
    world({ standing = { [F_TIMB] = 100, [F_CEN] = 2000 } }, function(RV)
        local now = RV.Now({ { id = TIMBER, title = "Timbermaw Ally" }, { id = CENARION, title = "Cenarion Task" } })
        t:eq(next(now.verdicts), nil, "no verdicts")
        local goals = RV.Apply(goalsFor({ TIMBER, CENARION }), now)
        for _, g in ipairs(goals) do
            t:ok(g.blockedBy == nil and g.details == nil, g.key .. " untouched")
        end
        t:eq(#RV.Advice(now.verdicts, tostring), 0, "nothing in Flow Improvements")
        t:eq(next(ns.db.quests.rivals), nil, "nothing remembered")
    end)
end)

ns:Register("test", "click: the rival quest's Flow Improvements line opens Flow Quest Log on it", function(t)
    local QR, Adv = ns.questReview, ns.advisor
    world({ standing = { [F_GEL] = 1800, [F_MAG] = 300 } }, function(RV)
        local now = RV.Now({ { id = GELKIS, title = "Gelkis Alliance" }, { id = MAGRAM, title = "Magram Alliance" } })
        local entry = RV.Advice(now.verdicts, function() return "Magram Alliance" end)[1]
        t:ok(entry and entry.onClick ~= nil, "the line can be clicked")
        local shownWith
        with(QR, "Show", function(_, only) shownWith = only end, function()
            local ok = pcall(Adv and Adv.Open or entry.onClick, entry)
            t:ok(ok, "clicking it raises no error")
        end)
        t:ok(shownWith and shownWith[MAGRAM] == true, "Flow Quest Log opens on Magram Alliance, with its Drop button")
    end)
    local adv = ns:Get("advisor", "rivalQuests")
    t:ok(adv and pcall(adv.check), "the Flow Improvements check runs")
    t:ok(pcall(ns.rivals.Lines), "the diagnostics lines run")
end)
