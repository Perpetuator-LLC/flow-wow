-- Self-tests: a quest that starts an escort or a fight the moment it's accepted waits for you (Quests/StartsNow.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); what they touch is put back (the held page, the visit
-- and the lines said by the testAside "starts at once").
local _, ns = ...

local with = ns.tests.With

-- Two quests of one NPC, made up: an ordinary one, and one like Extinguishing the Idol in Razorfen Downs.
local FIRST, IDOL = 987654101, 987654102
local RECORDS = {
    [FIRST] = { name = "Scourge of the Test", objectivesText = { "If you agree to aid Testnistrasz, speak with him again." } },
    [IDOL] = { name = "Extinguishing the Test", questFlags = 2, triggerEnd = { "Protect Testnistrasz while he performs the ritual to shut down the idol" },
               objectivesText = { "Escort Testnistrasz to the Quilboar's idol.", "Protect Testnistrasz while he performs the ritual." } },
}

-- Both ticks as asked, the quest data above, no key held, room in the log, nothing said in chat, and the route caught up.
local function stand(o, fn)
    local AT, Q, q = ns.autoTurnIn, ns.quests, ns.db.quests
    local said, took = {}, {}
    local plan = {}
    for _, id in ipairs(o.route or {}) do plan[#plan + 1] = { goal = { key = "pickup:" .. id, title = RECORDS[id].name } } end
    ns.startsNow.page, ns.startsNow.visit, ns.startsNow.said = nil, nil, {}
    local wait, route, all = q.waitEscort, q.autoAccept, q.acceptAll
    q.waitEscort, q.autoAccept, q.acceptAll = not o.off, o.routeTick ~= false, o.all == true
    local ok, err = pcall(function()
        with(Q, "QuestieGet", function(_, what, id) return what == "GetQuest" and RECORDS[id] or nil end, function()
            with(Q, "FreeSlots", function() return 10 end, function()
                with(AT, "Paused", function() return false end, function()
                    with(AT, "Take", function() took[#took + 1] = true end, function()
                        with(AT, "trail", {}, function()
                            with(AT, "changedAt", nil, function()
                                with(ns.nav, "plan", plan, function()
                                    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() fn(said, took) end)
                                end)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end)
    q.waitEscort, q.autoAccept, q.acceptAll = wait, route, all
    ns.autoTurnIn.byFlow[IDOL], ns.autoTurnIn.byFlow[FIRST] = nil, nil
    if not ok then error(err, 0) end
end
-- An NPC's list with these quests: what was opened.
local function npc(ids)
    local opened = {}
    return { GetAvailableQuests = function()
        local list = {}
        for _, id in ipairs(ids) do list[#list + 1] = { questID = id, title = RECORDS[id].name, questLevel = 37 } end
        return list
    end, SelectAvailableQuest = function(id) opened[#opened + 1] = id end }, opened
end
local PAGE = { title = "Extinguishing the Test", text = "Protect Testnistrasz while he performs the ritual." }

ns:Register("test", "starts at once: the NPC's ordinary quest is taken, then the escort's page waits for you, under both ticks", function(t)
    local AT, SN = ns.autoTurnIn, ns.startsNow
    for _, o in ipairs({ { all = true, routeTick = false, name = "everything" }, { route = { FIRST, IDOL }, name = "Flow's route" } }) do
        stand(o, function(said, took)
            SN.Window("Testnistrasz", 100)
            local G, opened = npc({ IDOL, FIRST })   -- (the escort first in his list)
            AT._gossipNew(G)
            t:eq(opened[1], FIRST, o.name .. ": the ordinary one is opened first")
            AT._detailOffer(FIRST, nil, { title = RECORDS[FIRST].name, text = RECORDS[FIRST].objectivesText[1] })
            t:ok(#took == 1 and not SN.page, o.name .. ": and accepted")
            G, opened = npc({ IDOL })
            AT._gossipNew(G)
            t:eq(opened[1], IDOL, o.name .. ": then the escort's page")
            AT._detailOffer(IDOL, nil, PAGE)
            t:eq(#took, 1, o.name .. ": which isn't accepted")
            t:ok(SN.page and SN.page.id == IDOL and SN.page.kind == "escort", o.name .. ": it's held")
            t:ok(#said == 1 and said[1]:find("escort", 1, true), o.name .. ": one line in chat")
            t:ok(AT.trail[#AT.trail]:find("hold", 1, true) and AT.trail[#AT.trail]:find("quest's words", 1, true), "the diagnostics say why: " .. tostring(AT.trail[#AT.trail]))
            -- Declined: the list comes back at once, and nothing opens it again. A click of yours shows the line, not the chat.
            SN.Closed(true, 110)
            t:ok(not SN.page, "the line goes with the page")
            SN.Window("Testnistrasz", 110.2)
            AT._gossipNew(G)
            t:eq(#opened, 1, o.name .. ": closed by you, it isn't opened again")
            AT._detailOffer(IDOL, nil, PAGE)
            t:ok(SN.page and #said == 1 and #took == 1, "opened by you: held, not said again")
        end)
    end
end)

ns:Register("test", "starts at once: with the setting off it's accepted as any quest", function(t)
    local AT, SN = ns.autoTurnIn, ns.startsNow
    stand({ all = true, off = true }, function(said, took)
        local G, opened = npc({ IDOL, FIRST })
        AT._gossipNew(G)
        t:eq(opened[1], IDOL, "the first in the list, as before")
        AT._detailOffer(IDOL, nil, PAGE)
        t:ok(#took == 1 and not SN.page and #said == 0, "accepted, nothing said")
    end)
end)

ns:Register("test", "starts at once: told by the quest's words, the party flag and what was seen", function(t)
    local SN = ns.startsNow
    local function is(f, kind, by, msg)
        local k, b = SN.Of(f)
        t:ok(k == kind and b == by, string.format("%s: %s, %s", msg, tostring(k), tostring(b)))
    end
    local function raw(text, flags, event) return { objectivesText = text and { text } or nil, questFlags = flags, triggerEnd = event and { event } or nil } end
    is({ raw = RECORDS[IDOL] }, "escort", "words", "Extinguishing the Idol")
    is({ raw = RECORDS[FIRST] }, nil, nil, "his first quest")
    -- By words, the flag there or not (the new escorts have none).
    is({ raw = raw("Help Pal'juh escape Kolkar Crag.", 0, "Escort Pal'juh out of Kolkar Crag.") }, "escort", "words", "an escort without the flag")
    is({ raw = raw("Protect Kanati Greycloud from the attack.", 2) }, "event", "words", "someone to protect")
    is({ raw = raw("Help Graal break out of the stronghold, then inform Korsa.") }, "escort", "words", "help someone out")
    is({ raw = raw(nil, nil, "Gizelton Caravan to the south end") }, "event", "words", "a caravan")
    is({ raw = raw("Speak with the escort at the gate.") }, nil, nil, "someone called an escort")
    is({ raw = raw("Take the key to the smith, and help yourself to a drink.") }, nil, nil, "an errand")
    is({ raw = raw("Slay 8 Razormane Defenders.", 8) }, nil, nil, "a kill quest")
    -- By the flag, with an objective that begins with a fight; a story or an errand that carries it is taken.
    is({ raw = raw("Defeat Dashel Stonefist in Stormwind.", 2) }, "event", "flag", "a fight at once")
    is({ raw = raw("Defeat Dashel Stonefist in Stormwind.", 8) }, nil, nil, "the same words without the flag: a walk away")
    is({ raw = raw("Listen to the Fallen Hero tell his story.", 2) }, nil, nil, "a story")
    is({ raw = raw("Use the Cleansing Totem at the well.", 10) }, nil, nil, "an errand with the flag")
    is({ raw = raw("Show Tooga the way back to Torta.", 2), never = true }, "event", "flag", "the flag, and Questie leaves it too")
    is({ raw = raw(nil, 2) }, "event", "flag", "the flag and no words at all")
    is({ raw = raw("Höre dem Helden zu.", 2), english = false }, "event", "flag", "the flag, in words Flow can't read")
    is({ raw = raw("Help Sleebo test his creation."), never = true }, "event", "questie", "no flags known, Questie leaves it")
    is({ raw = raw("Bring the stout to the Pit Boss."), never = true }, nil, nil, "Questie leaves it for another reason")
    is({ raw = raw(nil, 8), never = true }, nil, nil, "a membership card")
    -- As seen: only where the data doesn't already say the party is asked.
    is({ raw = raw("Speak with Bob."), learned = true }, "event", "learned", "a party was asked to join it")
    is({ raw = raw("Listen to his story.", 2), learned = true }, nil, nil, "a story stays one")
    -- Nothing known of it: the page's words, then its name.
    is({ page = "Escort Nobody to safety." }, "escort", "words", "no data, the page says it")
    is({ title = "Escorting Nobody" }, "escort", "title", "only a name")
    is({ title = "The Caravan Road" }, nil, nil, "a name that says nothing: taken")
    is({}, nil, nil, "nothing at all")
end)

ns:Register("test", "starts at once: one decision for every way it's offered", function(t)
    local AT, QS = ns.autoTurnIn, ns.questShare
    local function d(o) o.route = o.route ~= false; o.free = 10; o.starts = "it starts an escort at once"; return (AT.Decide(o)) end
    t:eq(d({ onRoute = true }), "hold", "its page, on the route")
    t:eq(d({ behind = true }), "hold", "its page straight after a hand-in: no wait for the route")
    t:eq(d({ all = true }), "hold", "Accept everything")
    t:eq(d({ fromItem = true }), "hold", "an item starts it")
    t:eq(d({ onRoute = true, list = true }), "hold", "in a list: Flow would have taken it, so its page is opened last")
    t:eq(d({ list = true }), "leave", "in a list, not on the route: left as any other")
    t:eq(d({ list = true, behind = true }), "wait", "in a list, the route behind: it waits first")
    t:eq(d({ all = true, held = true }), "skip", "Ctrl held")
    t:eq(d({ route = false }), "skip", "neither tick")
    t:eq(d({ all = true, rival = "it undoes another" }), "rival", "a rival quest stays a rival")
    -- Shared by your party: held too, whatever is ticked there. Sharing off: as before.
    local take, verdict = QS.TakeShared(true, true, false, 10, { starts = "it starts an escort at once", all = true })
    t:ok(not take and verdict == "hold", "a shared one waits, Accept everything my party shares or not")
    take = QS.TakeShared(true, true, false, 10, {})
    t:ok(take, "a shared ordinary quest is taken")
    t:eq(select(2, QS.TakeShared(false, true, false, 10, { starts = "x" })), "skip", "sharing off")
    -- In a list: the route's wait comes before an escort's page, and that before one that isn't Flow's.
    local verdicts = { "leave", "shown", "hold", "wait" }
    local function pick(n) return select(5, AT.PickAvailable({ { id = 1 }, { id = 2 }, { id = 3 }, { id = 4 } }, function(q) return false, "no", q.id <= n and verdicts[q.id] or "leave" end)) end
    t:ok(pick(4) == "wait" and pick(3) == "hold" and pick(2) == "leave", "which one a list settles on")
end)

ns:Register("test", "starts at once: one a party member started is still joined for you", function(t)
    local QS, q = ns.questShare, ns.db.quests
    local joined = 0
    local share, wait = q.share, q.waitEscort
    q.share, q.waitEscort = true, true
    with(QS, "Join", function() joined = joined + 1 end, function()
        t:ok(QS.Asked(true) and joined == 1, "\"Join?\" from your group: yes, the setting on")
        t:ok(not QS.Asked(false) and joined == 1, "from anyone else: left to you")
        q.share = false
        t:ok(not QS.Asked(true) and joined == 1, "sharing off: left to you, as before")
    end)
    q.share, q.waitEscort = share, wait
end)

ns:Register("test", "starts at once: a quest a party member started is learned from the game's question", function(t)
    local SN, F, S = ns.startsNow, ns.facts, ns.share
    local store = {}
    SN.Asked("Testing the Bridge", 100)
    t:ok(not SN.Took(5, "Another Quest", nil, store, 101) and not next(store), "another quest taken meanwhile: nothing learned")
    t:ok(SN.Took(987654103, "Testing the Bridge", nil, store, 102) and store[987654103], "the one you joined, by its number")
    t:ok(not SN.Took(987654104, "Testing the Bridge", nil, store, 103), "one question, one quest")
    SN.Asked("Testing the Bridge", 100)
    t:ok(not SN.Took(987654105, "Testing the Bridge", nil, store, 100 + SN.JOIN_WAIT + 1), "too long after")
    SN.Asked("Testing the Bridge", 100)
    t:ok(not SN.Took(987654106, "Testing the Bridge", { questFlags = 2 }, store, 101) and not store[987654106], "the data says it already: not kept")
    SN.Asked(nil)
    t:eq(SN.asked, nil, "no name given: nothing to match")
    -- Held from then on.
    with(ns.db.facts, "startsNow", store, function()
        t:ok(SN.Learned(987654103) and not SN.Learned(987654105), "known now")
        stand({ all = true }, function(_, took)
            ns.autoTurnIn._detailOffer(987654103, nil, { title = "Testing the Bridge", text = "Speak with Bob." })
            t:ok(#took == 0 and SN.page and SN.page.kind == "event", "and held the next time")
        end)
    end)
    -- Shared as its number, nothing else.
    local lines, n = F.ShareLines({ startsNow = store }), 0
    for _, l in ipairs(lines) do if l:sub(1, 2) == "E|" then n = n + 1; t:eq(l, "E|987654103", "the line") end end
    t:eq(n, 1, "one line")
    if S and S.FactRecords then
        local rec = S.FactRecords({ "E|987654103" })[1] or ""
        t:ok(rec:find("startsnow", 1, true) and rec:find("987654103", 1, true), "its record: " .. rec)
    end
end)

ns:Register("test", "starts at once: a visit to an NPC ends when their windows have been closed a while", function(t)
    local SN = ns.startsNow
    SN.Window("A", 10); SN.MarkShown(1, "One")
    t:ok(SN.WasShown(1) and SN.WasShown(nil, "One") and not SN.WasShown(2, "Two"), "by number, or by name in a list with no numbers")
    SN.Closed(false, 11); SN.Window("A", 11.1)
    t:ok(SN.WasShown(1), "the next window at once: the same visit")
    SN.Closed(true, 60); SN.Window("A", 60 + SN.GAP + 1)
    t:ok(not SN.WasShown(1), "you came back later: a new one")
    SN.MarkShown(1); SN.Window("B", 63)
    t:ok(not SN.WasShown(1), "someone else: a new one")
end)

ns:Register("test", "starts at once: the line stands over the quest window's bar, and goes with the page", function(t)
    local B, SN = ns.acceptBar, ns.startsNow
    t:eq(SN.Line("escort", true), "This starts an escort: Flow leaves it to you. Accept it when everyone's ready.", "in a group")
    t:ok(SN.Line("escort", false):find("when you're ready", 1, true) and SN.Line("event", false):find("fight or an event", 1, true), "alone, and for a fight")
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 300)
    local ok, bar = pcall(B.Build, host)
    t:ok(ok and bar and bar.line, "the bar has it: " .. tostring(not ok and bar or ""))
    if ok and bar then
        t:ok(not bar.line:IsShown(), "nothing held: no line")
        with(B, "bars", { Test = bar }, function()
            with(ns, "Print", function() end, function() SN.Hold(IDOL, "Extinguishing the Test", "escort", 100) end)
            t:ok(bar.line:IsShown() and tostring(bar.line.text:GetText()):find("This starts an escort", 1, true), "held: it says why")
            t:ok((bar.line:GetHeight() or 0) >= 10, "with room for its words")
            SN.Closed(false, 101)
            t:ok(bar.line:IsShown(), "the NPC's list closing behind the page leaves it")
            SN.Closed(true, 102)
            t:ok(not bar.line:IsShown(), "the page closed: gone")
        end)
        bar:Hide()
    end
    host:Hide()
end)

ns:Register("test", "click: the setting Wait for me before starting an escort", function(t)
    local S, SN = ns.settings, ns.startsNow
    local was = ns.db.quests.waitEscort
    ns.db.quests.waitEscort = nil
    t:ok(SN.On(), "on to start with")
    local def
    for _, c in ipairs(S.extraChecks) do if c.label == "Wait for me before starting an escort" then def = c end end
    t:ok(def ~= nil, "it's in Flow Settings")
    if def then
        local parent = CreateFrame("Frame", nil, UIParent)
        local c
        c = ns.ui.Check(parent, { onClick = function() def.set(c:GetChecked() and true or false) end })
        c:Put(def.label, 260, def.get(), def.tip)
        c:SetChecked(false)
        t:runs("unticking it", c:GetScript("OnClick"), c, "LeftButton")
        t:ok(not SN.On() and def.get() == false, "off")
        t:eq(SN.Now(IDOL, "Escorting Nobody", "Escort Nobody to safety."), nil, "and no quest is held")
        c:SetChecked(true)
        t:runs("ticking it", c:GetScript("OnClick"), c, "LeftButton")
        t:ok(SN.On() and def.get() == true, "and on")
        parent:Hide()
    end
    ns.db.quests.waitEscort = was
end)
