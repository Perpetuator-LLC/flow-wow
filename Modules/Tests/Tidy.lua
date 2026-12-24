-- Self-tests for 0.35.950: shared quests are chosen (QuestShare.lua, QS.Fit), Flow Quest Log's words for a
-- finished dungeon quest, an old run's quest and a custom route in force (QuestReview.lua), and the tidy
-- list (Quests/Tidy.lua) with its button. Same harness as Modules/Tests.lua; anything they touch is put back.
--
-- The case: a level 35 druid, 29 quests in the log, a route of one step. 13 of the quests had come from a
-- dungeon group in 21 minutes on 12 Dec, when the druid was 34 and stood in Undercity with Kalimdor's
-- zones picked.

local _, ns = ...

ns:Register("test", "shared quests: a quest your party shares is taken only when it fits you", function(t)
    local QS, AT = ns.questShare, ns.autoTurnIn
    if not (QS and QS.Fit and AT) then t:ok(false, "QS.Fit is there") return end
    local function fit(extra)
        local o = { known = true, myLevel = 34, free = 20, bgOn = false, onRoute = false }
        for k, v in pairs(extra) do o[k] = v end
        return QS.Fit(o)
    end
    -- The 12 Dec quests, as the rule reads them.
    local ok, why = fit({ level = 42, dungeon = "Scarlet Monastery" })
    t:ok(not ok and why:find("42", 1, true) ~= nil, "Into The Scarlet Monastery (42) at 34: left, and it says the level: " .. tostring(why))
    t:ok(not fit({ level = 39, zone = 1416, zoneName = "Alterac Mountains", zoneOn = false }), "The Crown of Will (39): 5 above, left")
    ok, why = fit({ level = 33, zone = 1416, zoneName = "Alterac Mountains", zoneOn = false })
    t:ok(not ok and why:find("Alterac Mountains", 1, true) ~= nil, "Stone Tokens (33), a zone you haven't picked: left, naming the zone: " .. tostring(why))
    t:ok(fit({ level = 35, zone = 1441, zoneName = "Thousand Needles", zoneOn = true }), "The Swarm Grows (35), one of your zones: taken")
    t:ok(fit({ level = 33, zone = 1416, zoneName = "Alterac Mountains", zoneOn = false, here = true }), "a quest done in the zone you stand in: taken")
    t:ok(fit({ level = 33, dungeon = "City of Dalaran" }), "a dungeon's quest at your level: taken, wherever the dungeon is")
    t:ok(fit({ level = 34 + QS.ABOVE, dungeon = "X" }) and not fit({ level = 34 + QS.ABOVE + 1, dungeon = "X" }), "up to QS.ABOVE levels above you")
    t:ok(fit({ level = 34 - QS.BELOW, dungeon = "X" }) and not fit({ level = 34 - QS.BELOW - 1, dungeon = "X" }), "down to QS.BELOW below")
    -- The other reasons.
    t:ok(fit({ level = 60, onRoute = true }), "a pickup on your route is taken whatever else")
    ok, why = fit({ known = false })
    t:ok(not ok and why:find("quest data", 1, true) ~= nil, "a quest the quest data doesn't have: left: " .. tostring(why))
    t:ok(not fit({ level = 34, battleground = true, dungeon = nil, zone = 1, zoneOn = true }), "a battleground's quest with battlegrounds off your route: left")
    t:ok(fit({ level = 34, battleground = true, bgOn = true, zone = 1, zoneOn = true }), "with battlegrounds on: taken")
    ok, why = fit({ level = 34, free = QS.ROOM, zone = 1, zoneOn = true })
    t:ok(not ok and why:find("slot", 1, true) ~= nil, "a quest log nearly full keeps its last slots for your route: " .. tostring(why))
    t:ok(fit({ level = 34, free = QS.ROOM + 1, zone = 1, zoneOn = true }), "one slot more: taken")
    t:ok(not fit({ level = 34 }), "nowhere Flow knows it's done: left")
    t:ok(fit({ zone = 1, zoneOn = true }), "a quest with no level in the data is judged by the rest")
    -- The one decision (AT.Decide).
    local d = AT.Decide
    t:eq(d({ fromPlayer = true, party = true, shared = true }), "accept", "nothing known of it: taken, as before")
    t:eq(d({ fromPlayer = true, party = true, shared = true, fit = true }), "accept", "it fits: taken")
    local verdict, vwhy = d({ fromPlayer = true, party = true, shared = true, fit = false, fitWhy = "a level 42 quest, and you're 34" })
    t:eq(verdict, "leave", "it doesn't fit: left to you")
    t:eq(vwhy, "a level 42 quest, and you're 34", "with the reason")
    t:eq(d({ fromPlayer = true, party = true, shared = true, fit = false, sharedAll = true }), "accept", "Accept everything my party shares: taken")
    t:eq(d({ fromPlayer = true, party = true, shared = true, fit = true, rival = "undoes Stealing Supplies" }), "rival", "a rival of a quest you're on (Magram Alliance): never")
    t:eq(d({ fromPlayer = true, party = true, shared = true, sharedAll = true, rival = "x" }), "rival", "not with Accept everything either")
    t:eq(d({ fromPlayer = true, party = true, shared = true, fit = true, held = true }), "skip", "Ctrl or Shift held: yours")
    t:eq(d({ fromPlayer = true, party = true, shared = true, fit = true, free = 0 }), "skip", "a full log: not")
    t:eq(d({ fromPlayer = true, party = false, shared = true, fit = true }), "skip", "a stranger's: not")
    -- QS.TakeShared hands those on.
    t:ok(QS.TakeShared(true, true, false, 20), "TakeShared as it was called before: taken")
    local take, v2 = QS.TakeShared(true, true, false, 20, { fit = false, why = "x" })
    t:ok(not take and v2 == "leave", "a quest that doesn't fit: not taken, verdict leave")
    t:ok(QS.TakeShared(true, true, false, 20, { fit = false, all = true }), "with Accept everything: taken")
    -- What chat says of the ones left: one line.
    local text = QS.LeftText({ { title = "Stone Tokens", why = "it's done in Alterac Mountains, which isn't one of your zones" },
        { title = "A", why = "a" }, { title = "B", why = "b" }, { title = "C", why = "c" }, { title = "D", why = "d" } })
    t:ok(text:find("5 quests", 1, true) ~= nil and text:find("Stone Tokens", 1, true) ~= nil and text:find("and 1 more", 1, true) ~= nil,
        "names the first four and counts the rest: " .. text)
    t:ok(text:find("Accept everything my party shares", 1, true) ~= nil, "and names the setting")
    -- The game's side runs on a quest that isn't there, and the diagnostics' lines.
    t:ok(pcall(QS.Facts, 987654399), "QS.Facts runs on a quest the data doesn't have")
    t:eq(QS.Facts(nil), nil, "no quest number: nothing known (taken as before)")
    local okL, lines = pcall(QS.Lines)
    t:ok(okL and type(lines) == "table" and #lines >= 1, "the diagnostics' shared quests lines")
end)

ns:Register("test", "click: Accept everything my party shares is a tick under In a group, off until ticked", function(t)
    local QS = ns.questShare
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do if d.label == "Accept everything my party shares" then def = d end end
    if not def then t:ok(false, "the tick is registered") return end
    t:eq(def.group, "group", "under In a group")
    local was = ns.db.quests.shareAll
    ns.db.quests.shareAll = nil
    t:eq(def.get(), false, "off on a fresh install")
    local ok = pcall(def.set, true)
    t:ok(ok and QS.AllOn() and def.get() == true, "ticking it turns it on")
    pcall(def.set, false)
    t:ok(not QS.AllOn(), "and off again")
    ns.db.quests.shareAll = was
end)

ns:Register("test", "quests: Flow Quest Log hands in a finished dungeon quest, drops an old run's, and names a custom route in force", function(t)
    local QR = ns.questReview
    local function v(extra)
        local i = { myLevel = 35, myCont = 1 }
        for k, x in pairs(extra) do i[k] = x end
        return QR.Verdict(i)
    end
    -- Finished: never "Run", never one to drop.
    local word, why = v({ level = 35, dungeon = "Gnomeregan", complete = true, cont = 0, handTo = "Scooty", handZone = "Stranglethorn Vale" })
    t:eq(word, "later", "Chief Engineer Scooty, finished: to hand in, not for a run")
    t:ok(why:find("ready to hand in", 1, true) ~= nil and why:find("to Scooty, Stranglethorn Vale", 1, true) ~= nil, "and says who takes it and where: " .. why)
    word = v({ level = 31, dungeon = "Excavation Site", complete = true, onRoute = true, handTo = "X" })
    t:eq(word, "now", "a finished dungeon quest with its hand-in on your route: do now")
    t:eq(v({ level = 22, complete = true }), "later", "a finished quest far under you is still one to hand in")
    t:eq(v({ level = 19, battleground = true, bgOff = true, complete = true }), "later", "a finished battleground quest too")
    t:eq(QR.ToWords({ handTo = "Scooty" }), "", "who takes it is said only of a finished quest")
    -- A run you won't make.
    word, why = v({ level = 22, dungeon = "Ruins of Lordaeron" })
    t:eq(word, "drop", "Light's Justice (22) at 35: could drop")
    t:ok(why:find("13 levels under you", 1, true) ~= nil, "and says how far under: " .. why)
    t:eq(v({ level = 35 - QR.OLD, dungeon = "X" }), "run", "a dungeon's quest QR.OLD under you is still for a run")
    t:eq(v({ level = 35, dungeon = "Gnomeregan" }), "run", "Rig Wars: for a run")
    word, why = v({ level = 19, battleground = true, bgOff = true })
    t:eq(word, "drop", "Battle of Warsong Gulch with battlegrounds off your route: could drop")
    t:ok(why:find("battlegrounds are off your route", 1, true) ~= nil, "and says so: " .. why)
    t:eq(v({ level = 29, battleground = true, bgOff = false }), "run", "with battlegrounds on: for a run")
    -- Far under you, on its own, off the route.
    t:eq(v({ level = 35 - QR.GREY, steps = 2 }), "drop", "a quest on its own, grey and off your route: could drop")
    t:eq(v({ level = 35 - QR.GREY, chainAfter = true }), "later", "one a quest line goes on from: kept")
    t:eq(v({ level = 35 - QR.GREY, onRoute = true }), "now", "one on your route: do now")
    t:eq(v({ level = 35 - QR.GREY + 1 }), "later", "a level less far: kept")
    -- A custom route in force.
    word, why = v({ level = 35, steps = 2, aside = "Gnomeregan" })
    t:eq(word, "later", "a quest your custom route leaves out: later")
    t:ok(why:find("custom route (Gnomeregan)", 1, true) ~= nil and why:find("zones", 1, true) == nil, "because of the custom route, not your zones: " .. why)
    _, why = v({ level = 33, complete = true, aside = "Gnomeregan", handTo = "Melisara", handZone = "Hillsbrad Foothills", cont = 0 })
    t:ok(why:find("Melisara", 1, true) ~= nil and why:find("custom route (Gnomeregan) leaves it out", 1, true) ~= nil, "a finished one says both: " .. why)
    _, why = v({ level = 35, steps = 0 })
    t:ok(why:find("can't place", 1, true) ~= nil, "a quest with no step at all: Flow can't place it: " .. why)
    _, why = v({ level = 35 })
    t:ok(why:find("outside your zones", 1, true) ~= nil, "nothing known of its steps: as before")
    -- Focus.lua: the steps a custom route sets aside.
    local F = ns.focus
    if F and F.SetAside then
        local okA, all = pcall(F.SetAside)
        t:ok(okA, "F.SetAside runs")
        if not F.Active() then t:eq(all, nil, "no custom route: nothing set aside") end
    end
    t:ok(pcall(QR.Rows), "the rows of your own log run")
end)

ns:Register("test", "tidy: one list of what to hand in, what Flow can't place, what to drop and the quest things you hold", function(t)
    local T = ns.tidy
    if not T then t:ok(false, "Tidy.lua is loaded") return end
    local quests = {
        { id = 1, title = "Source of Power", complete = false, items = { [101] = true } },
        { id = 2, title = "Warsong Supplies", complete = false, items = { [201] = true, [202] = true, [203] = true } },
        { id = 3, title = "Elder Knowledge", complete = true, items = { [301] = true } },
        { id = 4, title = "Stone Tokens", complete = false, items = { [401] = true } },
        { id = 5, title = "Also Elder", complete = false, items = { [301] = true } },
    }
    local bags = { [301] = 1, [203] = 2 }
    local bank = { [101] = 6, [201] = 1, [202] = 1 }
    local names = { [101] = "Cracked Sentry Core", [201] = "Warsong Oil", [202] = "Logging Rope", [203] = "Warsong Axe Shipment", [301] = "Titan Relic" }
    local held = T.Held(quests, function(id) return bags[id] end, function(id) return bank[id] end, function(id) return names[id] end)
    t:eq(#held, 5, "every quest thing you hold, bags or bank; one you don't own (Worn Stone Token) isn't listed")
    local by = T.ByQuest(held)
    t:eq(by[1][1].bank, 6, "6 Cracked Sentry Core in your bank")
    t:eq(#by[2], 3, "Warsong Supplies' three things")
    t:ok(by[3] and by[3][1].name == "Titan Relic" and by[5] == nil, "a thing two quests ask for is listed once, under the finished one")
    t:eq(T.BankWords(by[1]), "6 x Cracked Sentry Core", "what to take out of the bank first")
    t:eq(T.BankWords(by[3]), nil, "nothing of it in the bank: nothing to take out")
    t:eq(T.Frees(nil), "frees a quest log slot", "a quest with nothing held frees its log slot")
    local frees = T.Frees(by[2], 1)
    t:ok(frees:find("1 bag slot", 1, true) ~= nil and frees:find("2 kind(s) in your bank", 1, true) ~= nil, "and says what its things hold: " .. frees)
    -- Which part each quest belongs in.
    t:eq(T.Kind({ complete = true, word = "later" }), "handin", "finished: hand in")
    t:eq(T.Kind({ parked = true, word = "later" }), "handin", "its things wait in your bank: hand in")
    t:eq(T.Kind({ word = "drop", placed = true }), "drop", "could drop")
    t:eq(T.Kind({ word = "later", placed = false }), "stuck", "no step Flow can place")
    t:eq(T.Kind({ word = "run", placed = false, dungeon = "Gnomeregan" }), nil, "inside a dungeon: for the run, nothing to tidy")
    t:eq(T.Kind({ word = "now", placed = true }), nil, "in progress on your route: nothing to tidy")
    local rows = {
        { id = 1, title = "Source of Power", level = 33, word = "later", parked = true, placed = true, handTo = "Doctor Martin Felben", handZone = "Undercity", aside = "Gnomeregan" },
        { id = 2, title = "Warsong Supplies", level = 27, word = "drop", why = "on its own", placed = true },
        { id = 3, title = "Elder Knowledge", level = 31, word = "later", complete = true, stand = "none", standWhy = "Flow doesn't know where it's handed in" },
        { id = 4, title = "Stone Tokens", level = 33, word = "now", placed = true, onRoute = true },
        { id = 6, title = "Conquering Arathi Basin", level = 29, word = "later", placed = false },
    }
    local b = T.Build(rows, held, { objectives = function(id) return id == 6 and { "0/3 Arathi Basin Mark of Honor" } or {} end,
        bagSlots = { [2] = 1 }, aside = "Gnomeregan", asideN = 153, free = 3, max = 40, leftovers = { { name = "Old Note", count = 1 } } })
    t:eq(#b.handin, 2, "two to hand in")
    t:eq(#b.drop, 1, "one to drop")
    t:eq(#b.stuck, 1, "one Flow can't place")
    local text = table.concat(T.TextLines(b), "\n")
    t:ok(text:find("Elder Knowledge: hand in (Flow has no place", 1, true) ~= nil, "a hand-in with no place says so")
    t:ok(text:find("Source of Power: hand in to Doctor Martin Felben, Undercity; first take 6 x Cracked Sentry Core out of your bank; your custom route leaves it out", 1, true) ~= nil,
        "a hand-in says who, where, what to take out and why it isn't on your route:\n" .. text)
    t:ok(text:find("Warsong Supplies (27): on its own. Dropping it frees a quest log slot", 1, true) ~= nil, "a quest to drop says why and what it frees")
    t:ok(text:find("Conquering Arathi Basin: 0/3 Arathi Basin Mark of Honor", 1, true) ~= nil, "one Flow can't place says what your quest log says")
    t:ok(text:find("Cracked Sentry Core (6 in your bank): for Source of Power (ready to hand in)", 1, true) ~= nil, "each thing held says where it is and what it waits for")
    t:ok(text:find("Warsong Axe Shipment (2 in your bags): for Warsong Supplies (a quest you could drop)", 1, true) ~= nil, "one of a quest to drop says so")
    t:ok(text:find("153 other step(s) are set aside", 1, true) ~= nil, "a custom route in force is named with what it sets aside")
    t:ok(text:find("5 quest(s) in your log (3 of 40 slots free)", 1, true) ~= nil, "the first line counts it all: " .. T.Summary(b))
    t:ok(text:find("Old Note", 1, true) ~= nil, "and the leftovers no quest wants")
    local only, n = T.Only(b)
    t:ok(n == 4 and only[1] and only[2] and only[3] and only[6] and not only[4], "Flow Quest Log shows those four, not the quest in progress")
    local empty = T.TextLines(T.Build({}, {}, {}))
    t:ok(empty[#empty]:find("Nothing to tidy", 1, true) ~= nil, "nothing in your log: nothing to tidy")
    -- Flow Improvements: quiet unless there's something.
    t:eq(#T.Advice(T.Build({ rows[4] }, {}, {})), 0, "only quests in progress: no line")
    local adv = T.Advice(b)
    -- (26.52.13: two lines, a finished quest with no way onto the route and an unfinished one to drop; the one your
    -- custom route leaves out isn't counted. More in HandIns.lua beside this.)
    t:ok(#adv == 2 and adv[1].text:find("1 finished quest with no way", 1, true) ~= nil and adv[2].text:find("1 unfinished quest you could drop", 1, true) ~= nil,
        "else a line for each: " .. tostring(adv[1] and adv[1].text) .. " / " .. tostring(adv[2] and adv[2].text))
    t:ok(adv[1] and type(adv[1].onClick) == "function", "that can be clicked")
    -- Your own log.
    local okN, lines = pcall(T.Lines)
    t:ok(okN and type(lines) == "table" and #lines >= 1 and not tostring(lines[1]):find("^tidy: "), "the list for your own quests runs: " .. tostring(okN and lines[1] or lines))
    t:ok(pcall(T.RowLine, { id = 987654398, inLog = true, word = "drop" }), "a row's line of what you hold runs")
end)

ns:Register("test", "click: Tidy up in Flow Quest Log shows only the quests to tidy, and Show every quest goes back", ns.tests.QuestLogAside(function(t)
    local QR, T = ns.questReview, ns.tidy
    if InCombatLockdown() or not (QR and T) then return end
    local wasOnly, wasWords, wasView = QR.only, QR.onlyWords, QR.view
    local f = QR:Show()
    local open = f and f:IsShown()
    t:ok(open and f.tidy and f.tidy:IsShown(), "Flow Quest Log has a Tidy up button on Your quests")
    if not (open and f.tidy) then return end
    local ok, err = pcall(f.tidy:GetScript("OnClick"), f.tidy, "LeftButton")
    t:ok(ok, "its click runs" .. (ok and "" or (": " .. tostring(err))))
    t:ok(type(QR.only) == "table", "and the window shows only the quests to tidy")
    t:ok(type(QR.onlyWords) == "string" and QR.onlyWords:find("Tidy up", 1, true) ~= nil, "under a line that says so: " .. tostring(QR.onlyWords))
    t:ok(f.sum:GetText() == QR.onlyWords, "the line on screen is that line")
    local shown = 0
    for _, r in ipairs(f.shown or {}) do
        shown = shown + 1
        if not QR.only[r.id] then t:ok(false, "a quest not on the list is shown: " .. tostring(r.title)) end
    end
    t:ok(f.all:IsShown(), "Show every quest is there to go back (" .. shown .. " shown)")
    t:ok(pcall(f.tidy:GetScript("OnEnter"), f.tidy), "pointing at the button says what it does")
    pcall(f.tidy:GetScript("OnLeave"), f.tidy)
    local ok2 = pcall(f.all:GetScript("OnClick"), f.all, "LeftButton")
    t:ok(ok2 and QR.only == nil and QR.onlyWords == nil, "Show every quest shows them all again")
    -- A row you point at says what you hold of it (the panel's lines run for every row shown).
    for _, r in ipairs(f.shown or {}) do
        local okD, lines = pcall(QR.DetailLines, r)
        if not (okD and type(lines) == "table" and #lines >= 4) then t:ok(false, "the details of " .. tostring(r.title) .. ": " .. tostring(lines)) end
    end
    -- Flow Improvements' line opens the same.
    local adv = T.Advice({ handin = { { title = "A Test Quest", stand = "none", row = {} } }, drop = {}, stuck = {} })
    local ok3 = pcall(adv[1].onClick)
    t:ok(ok3 and f:IsShown() and type(QR.only) == "table", "the Flow Improvements line opens Flow Quest Log on the list")
    f:Hide()
    QR.only, QR.onlyWords, QR.view = wasOnly, wasWords, wasView
end))
