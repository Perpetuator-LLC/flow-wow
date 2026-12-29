-- Self-tests: a visit to an NPC you do by hand (Quests/Visit.lua): nothing is accepted, handed in or picked for you until it ends.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). The visit you're really on is put aside by the testAside "visit to an NPC".
local _, ns = ...

local with = ns.tests.With

-- Quests made up: one like Scourge of the Downs, one that starts at once like Extinguishing the Idol, one repeatable.
local FIRST, IDOL, AGAIN = 987654111, 987654112, 987654113
local RECORDS = {
    [FIRST] = { name = "Scourge of the Test", objectivesText = { "Speak with Testnistrasz again." } },
    [IDOL] = { name = "Extinguishing the Test", questFlags = 2, objectivesText = { "Escort Testnistrasz to the idol." } },
    [AGAIN] = { name = "Shards of the Test", IsRepeatable = true, objectivesText = { "Bring a shard." } },
}
local function who(name, guid) return { there = true, name = name, guid = guid } end

-- Several stand-ins at once: { { tbl, key, value }, ... }, then fn.
local function stand(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() stand(list, fn, i + 1) end)
end
-- Accept everything and hand-ins on, no key held, room in the log, the quest data above. fn(took, key): key(k) holds one down.
local function visit(fn)
    local AT, Q, V, q = ns.autoTurnIn, ns.quests, ns.visit, ns.db.quests
    local took, down = {}, nil
    local was = { q.autoTurnIn, q.autoAccept, q.acceptAll, q.waitEscort }
    q.autoTurnIn, q.autoAccept, q.acceptAll, q.waitEscort = true, true, true, true
    local ok, err = pcall(stand, {
        { Q, "QuestieGet", function(_, what, id) return what == "GetQuest" and RECORDS[id] or nil end },
        { Q, "FreeSlots", function() return 10, 20 end },
        { V, "Key", function() return down end },
        { V, "WindowUp", function() return false end },
        { AT, "Take", function() took[#took + 1] = true end },
        { AT, "trail", {} },
        { AT, "changedAt", nil },
        { ns, "Print", function() end },
    }, function() fn(took, function(k) down = k end) end)
    q.autoTurnIn, q.autoAccept, q.acceptAll, q.waitEscort = was[1], was[2], was[3], was[4]
    AT.byFlow[FIRST], AT.byFlow[IDOL] = nil, nil
    if not ok then error(err, 0) end
end

ns:Register("test", "by hand: Ctrl at the first window only, and nothing is done for you until the visit ends", function(t)
    local AT, V, SN = ns.autoTurnIn, ns.visit, ns.startsNow
    visit(function(took, key)
        local npc, now = who("Testnistrasz", "Creature-0-1-1-1-8516-0"), GetTime()
        key("Ctrl")
        V.Window(false, now, npc)                       -- his first quest's page, Ctrl down
        key(nil)
        t:ok(AT.Paused() and not AT.Enabled() and not AT.AcceptEnabled(), "the key let go: still yours")
        AT.DetailByHand(FIRST, { title = "Scourge of the Test" })
        V.Closed(false, now + 0.1)                      -- you press Accept; the hand-in page comes in the same moment
        V.Window(false, now + 0.3, npc)
        t:ok(AT.Paused() and not AT.Enabled(), "the hand-in page: Complete isn't pressed")
        V.Window(false, now + 0.5, npc)                 -- the reward
        t:ok(not AT.Enabled(), "nor the reward taken")
        V.Closed(false, now + 0.6)
        V.Window(false, now + 0.9, npc)                 -- the next quest's page
        t:ok(not AT.AcceptEnabled(), "nor the next quest accepted")
        AT.DetailByHand(IDOL, { title = "Extinguishing the Test", text = "Escort Testnistrasz to the idol." })
        t:ok(SN.page and SN.page.kind == "escort", "what it starts is still said over the bar")
        t:eq(#took, 0, "nothing accepted all through")
        -- Closed, and talked to again without Ctrl.
        V.Closed(false, now + 2)
        t:ok(V.ByHand(now + 2 + V.GAP + 0.1) == nil, "the windows closed a while: over")
        V.Window(false, now + 20, npc)
        t:ok(not AT.Paused() and AT.Enabled() and AT.AcceptEnabled(), "without Ctrl: Flow does it, as before")
        AT._detailOffer(FIRST, nil, { title = "Scourge of the Test", text = "Speak with Testnistrasz again." })
        t:eq(#took, 1, "and accepts")
        local line = table.concat(AT.Lines(), "\n")
        t:ok(line:find("by hand, ", 1, true) and line:find("accept Scourge of the Test", 1, true) and line:find("the windows were closed", 1, true),
            "the diagnostics say from when to when, and what Flow left")
    end)
end)

ns:Register("test", "by hand: Ctrl pressed later makes the rest of the visit yours; Shift only as a window comes up", function(t)
    local AT, V = ns.autoTurnIn, ns.visit
    visit(function(_, key)
        local now = GetTime()
        V.Pressed("Ctrl", true, now)
        t:eq(V.now, nil, "pressed with nobody there: nothing")
        V.Window(true, now, who("A"))
        t:ok(not AT.Paused(), "no key: Flow's")
        V.Pressed("Shift", true, now + 1)
        t:ok(not AT.Paused(), "Shift with the window up is a capital typed in chat")
        V.Pressed("Ctrl", true, now + 1)
        V.Pressed("Ctrl", false, now + 1.2)
        t:ok(AT.Paused() and V.now.hand.later, "Ctrl: from here on yours")
        V.Window(false, now + 9, who("A"))
        t:ok(AT.Paused(), "and the next window")
        V.End("test", now + 9)
        key("Shift")
        V.Window(true, now + 10, who("A"))
        key(nil)
        t:ok(AT.Paused() and V.now.hand.key == "Shift", "Shift held as the window comes up counts, as before")
        -- Let go just before the first window came up: the click was made with it.
        V.End("test", now + 10)
        V.Pressed("Ctrl", false, now + 20)
        V.Window(true, now + 20.2, who("A"))
        t:ok(AT.Paused(), "let go while the window was on its way")
        t:ok(V.KeyFor(nil, { key = "Ctrl", at = 20 }, 20 + V.JUST + 0.1) == nil and V.KeyFor(nil, nil, 20) == nil, "let go long before: not")
    end)
end)

ns:Register("test", "by hand: it ends with another NPC, the target let go, or a new click, never sooner", function(t)
    local V = ns.visit
    visit(function(_, key)
        local now = GetTime()
        local a, b = who("A", "Creature-0-1-1-1-1-0"), who("B", "Creature-0-1-1-1-2-0")
        local function start(at) V.now = nil; key("Ctrl"); V.Window(true, at, a); key(nil); V.now.target = true end
        start(now)
        V.Window(true, now + 1, b)
        t:ok(V.ByHand(now + 1) == nil, "another NPC's window: automatic again")
        start(now)
        V.TargetChanged(false, now + 1)
        V.Clicked("RightButton", a, now + 1)
        t:ok(V.ByHand(now + 1), "the target or a click with the window up changes nothing")
        V.Closed(true, now + 2)
        V.TargetChanged(true, now + 2.1)
        t:ok(V.ByHand(now + 2.1), "closed, and still your target: a moment for the next window")
        V.TargetChanged(false, now + 2.2)
        t:ok(V.ByHand(now + 2.2) == nil, "closed and the target let go: over")
        start(now)
        V.Closed(true, now + 2)
        V.Clicked("LeftButton", a, now + 2.1)
        V.Clicked("RightButton", b, now + 2.1)
        t:ok(V.ByHand(now + 2.1), "a left click, or someone else: not a new talk with them")
        V.Clicked("RightButton", a, now + 2.2)
        t:ok(V.ByHand(now + 2.2) == nil, "clicked again: a new visit, without the key it's Flow's")
        -- The list closing behind the page it opened isn't the end of anything; nor is a window still up after a close.
        start(now)
        V.Window(false, now + 1, a)
        V.Closed(true, now + 1.1)
        t:eq(V.now.closedAt, nil, "the NPC's list closing behind a quest's page")
        V.Closed(false, now + 3)
        V.Check(V.now, now + 3 + V.GAP + 1, true)
        t:ok(V.now and V.now.closedAt == nil, "a window still up: it goes on")
        V.Closed(false, now + 6)
        V.Check(V.now, now + 6 + V.GAP + 1, false)
        t:eq(V.now, nil, "none up: over")
        -- Who is who, when the game hides part of it.
        t:ok(V.Same(a, who("A")) and not V.Same(who("A"), who("B")) and not V.Same(a, b), "by number, else by name")
        t:ok(V.Same(a, { there = true }) and not V.Same(a, { there = false }), "hidden: taken for the same, so nothing is done you didn't want")
    end)
end)

ns:Register("test", "by hand: every list is only noted, and a shared quest is a visit of its own", function(t)
    local AT, V = ns.autoTurnIn, ns.visit
    visit(function(took, key)
        local now, opened = GetTime(), 0
        local G = { GetAvailableQuests = function()
            return { { questID = FIRST, title = "Scourge of the Test" }, { questID = IDOL, title = "Extinguishing the Test" }, { questID = AGAIN, title = "Shards of the Test" } }
        end, SelectAvailableQuest = function() opened = opened + 1 end }
        key("Ctrl")
        V.Window(true, now, who("A"))
        key(nil)
        AT._gossipNew(G, nil, true)
        t:eq(opened, 0, "nothing in the list is opened")
        t:eq(table.concat(V.now.left, "; "), "accept Scourge of the Test", "only what Flow would have taken is noted")
        V.Left("accept Scourge of the Test")
        t:eq(#V.now.left, 1, "once")
        V.Window(false, now + 1, { there = true, name = "B", player = true })
        t:ok(not AT.Paused() and V.With("player"), "a party member's quest: their window, their own rule")
        t:ok(not V.Says(V.past[#V.past]):find("nothing, Flow", 1, true), "what was left is kept")
        key("Ctrl")
        V.Window(false, now + 5, { there = true, name = "C", player = true })
        t:ok(AT.Paused() and not V.Says(V.now):find("C,", 1, true), "with the key held it's yours, and no player's name is kept")
        t:eq(#took, 0, "nothing accepted")
    end)
end)

ns:Register("test", "by hand: the tooltip's line, where Flow would act, by hand and where it has nothing to do", function(t)
    local AT, V, SN = ns.autoTurnIn, ns.visit, ns.startsNow
    t:eq(AT.TipFor(true, nil), AT.TIP, "an NPC Flow acts at")
    t:eq(AT.TipFor(true, "By hand"), "By hand", "one you're with by hand")
    t:eq(AT.TipFor(false, "By hand"), nil, "one Flow would do nothing at")
    t:ok(AT.HOLD_ALSO:find("^hold Ctrl as you click an NPC"), "the same words in the middle of a line")
    -- By the quest data: which NPC has something for Flow.
    local function acts(o)
        o.raw = function(id) return RECORDS[id] end
        o.isRepeat = function(raw) return raw.IsRepeatable == true end
        o.available = o.available or function() return true end
        o.done = function(id) return o.ready == id end
        o.on = function(id) return o.ready == id or o.log == id end
        o.onRoute = function(id) return o.routed == id end
        return AT.ActsAt(o)
    end
    t:ok(acts({ ends = { FIRST }, ready = FIRST, turnIn = true }), "a finished quest of yours, on the route or not")
    t:ok(not acts({ ends = { FIRST }, ready = FIRST, turnIn = false }), "handing in is off")
    t:ok(not acts({ ends = { FIRST }, turnIn = true }), "not finished")
    t:ok(not acts({ ends = { AGAIN }, ready = AGAIN, turnIn = true }), "a repeatable hand-in is yours anyway")
    t:ok(acts({ starts = { FIRST }, all = true }), "Accept everything: any quest you can take")
    t:ok(not acts({ starts = { FIRST }, all = true, available = function() return false end }), "one you can't take")
    t:ok(not acts({ starts = { FIRST }, all = true, log = FIRST }), "one you're on")
    t:ok(not acts({ starts = { FIRST }, route = true }) and acts({ starts = { FIRST }, route = true, routed = FIRST }), "Flow's route: only the route's")
    t:ok(not acts({ starts = { FIRST }, routed = FIRST }), "neither tick")
    -- The words for a visit by hand, and the bar's line.
    visit(function(_, key)
        t:eq(V.Line(), nil, "no visit: no line")
        key("Ctrl")
        V.Window(true, GetTime(), who("A"))
        key(nil)
        t:ok(V.Line():find("By hand", 1, true) and V.Line():find("without Ctrl", 1, true), "it says so, and how to have Flow back: " .. tostring(V.Line()))
        t:eq(ns.acceptBar.Line(), V.Line(), "the same over the bar")
        with(ns.party, "InGroup", function() return false end, function()
            SN.Page(IDOL, "Extinguishing the Test", "escort")
            t:eq(ns.acceptBar.Line(), V.Line() .. "\nThis starts an escort. Accept it when you're ready.", "with what the page starts under it")
        end)
        SN.PageGone()
        local q = ns.db.quests
        q.autoTurnIn, q.autoAccept, q.acceptAll = false, false, false
        t:eq(ns.acceptBar.Line(), nil, "everything off: Flow would do nothing here, so nothing is said")
    end)
end)

ns:Register("test", "click: the bar on the quest window says when a visit is by hand, and still takes its ticks", function(t)
    local B, V = ns.acceptBar, ns.visit
    visit(function()
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(300, 300)
        local ok, bar = pcall(B.Build, host)
        t:ok(ok and bar, "the bar: " .. tostring(not ok and bar or ""))
        if ok and bar then
            with(B, "bars", { Test = bar }, function()
                V.Window(true, GetTime(), who("A"))
                t:ok(not bar.line:IsShown(), "Flow's visit: no line")
                V.Pressed("Ctrl", true, GetTime(), true)
                t:ok(bar.line:IsShown() and tostring(bar.line.text:GetText()):find("By hand", 1, true), "Ctrl pressed: it says so at once")
                bar.all:SetChecked(false)
                t:runs("unticking Accept everything", bar.all:GetScript("OnClick"), bar.all, "LeftButton")
                t:ok(ns.autoTurnIn.AllOn() == false and bar.line:IsShown(), "the tick is set, the visit stays yours")
                V.End("test")
                t:ok(not bar.line:IsShown(), "over: the line goes")
            end)
            bar:Hide()
        end
        host:Hide()
    end)
end)
