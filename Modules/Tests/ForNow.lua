-- Self-tests: quests dropped for now (Quests/ForNow.lua, ForNowWindow.lua), Flow Quest Log by what you're working on
-- (QuestGroups.lua, GR.Focus), and what's left alone at the edge of a zone you haven't ticked.
-- What you dropped yourself is put aside by the testAside "for now saved".
local _, ns = ...

local with = ns.tests.With
local function standIns(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() standIns(list, fn, i + 1) end)
end

local CROWN, HIDES, GEM, FAR, DONE, VALE = 900101, 900102, 900103, 900104, 900105, 900106
local STV, ARATHI, TANARIS = 900601, 900602, 900603
local NAMES = { [STV] = "Stranglethorn Vale", [ARATHI] = "Arathi Highlands", [TANARIS] = "Tanaris" }

local function row(id, title, zone, more)
    local r = { id = id, title = title, level = 42, word = "later", why = "a reason", inLog = true, zone = zone, zoneName = NAMES[zone],
        place = { key = "z:" .. zone, zone = zone, name = NAMES[zone], cont = 0 }, zones = { [zone] = { name = NAMES[zone] } } }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end
local function log()
    return {
        row(CROWN, "Test Crown", STV, { heldAt = 44, heldWhy = "elite", tough = true, level = 45 }),
        row(HIDES, "Test Hides", TANARIS, {}),
        row(GEM, "Test Gem", ARATHI, { dungeon = "Test Halls", place = { key = "d:Test Halls", zone = "d:Test Halls", name = "Test Halls", dungeon = true, cont = 0 } }),
        row(FAR, "Test Class Quest", TANARIS, {}),
        row(DONE, "Test Done", ARATHI, { complete = true, handTo = "Test Giver" }),
        row(VALE, "Test Vale", STV, { word = "now", onRoute = true, at = 1 }),
    }
end

-- o: { level, ticked = { [zone] = true }, lost = { [id] = objectives }, kept = { [id] = true } (the game keeps it in the log), run (its dungeon's ticked) }
-- fn(FN, seen): seen = { dropped = { ids }, said = { lines }, asked = { why }, o = o }
local function stand(o, fn)
    local FN, Q, N, QR = ns.forNow, ns.quests, ns.nav, ns.questReview
    local seen = { dropped = {}, said = {}, asked = {}, o = o }
    local out = {}
    o.ticked = o.ticked or { [STV] = true }
    standIns({
        { ns, "Print", function(_, text) seen.said[#seen.said + 1] = tostring(text) end },
        { ns.perf, "Later", function(_, f) seen.later = f end },
        { N, "RequestCollect", function(why) seen.asked[#seen.asked + 1] = why end },
        { N, "ZoneOn", function(z) return o.ticked[z] == true end },
        { N, "Includes", function() return o.low == true end },
        { N, "ZoneNameOf", function(z) return NAMES[z] or "?" end },
        { ns.dungeons, "Unpicked", function(_, id) return id == GEM and not o.run and { name = "Test Halls", words = "not one of your runs" } or nil end },
        { Q, "AddMissed", function(_, id) seen.added = id return true end },
        { Q, "IsOnQuest", function(id) return not out[id] end },
        { QR, "InLog", function(id) return not out[id] end },
        { QR, "GameAbandon", function(id) seen.dropped[#seen.dropped + 1] = id; if not (o.kept and o.kept[id]) then out[id] = true end return true end },
        { QR, "Refresh", function() end },
        { QR, "Rows", function() return log() end },
        { ns.tidy, "HeldNow", function() return { { id = 900701, name = "Test Thing", bags = 1, bank = 1, quest = HIDES } } end },
        { FN, "Facts", function(r) return { known = true, class = r.id == FAR }, { name = "Test Giver", zone = "Test Town" }, nil end },
        { FN, "Objectives", function(id) return o.lost and o.lost[id] or {} end },
        { FN, "stale", false }, { FN, "may", {} },
    }, function()
        seen.level = o.level or 43
        -- (Your level, as Flow's own question asks it.)
        local waits = FN.Waits
        with(FN, "Waits", function(e, a) a.level = seen.level; if a.floor then a.floor = seen.level - 5 end return waits(e, a) end, function() fn(FN, seen) end)
    end)
end
local function entry(list, id) for _, c in ipairs(list) do if c.id == id then return c end end end

-------------------------------------------------------------------------------
-- The rules
-------------------------------------------------------------------------------
ns:Register("test", "for now: which quests can wait, and why", function(t)
    local FN = ns.forNow
    local function why(r, o)
        o = o or {}
        o.level = o.level or 43
        local w = FN.Why(r, o)
        return w and w.why or nil, w and w.till or nil
    end
    local w, till = why({ heldAt = 44, heldWhy = "elite", tough = true })
    t:ok(w == "group" and till == 44, "its mobs are elite: a group's, or level 44")
    t:eq(why({ heldAt = 46, heldWhy = "level", tough = true }), "level", "too high")
    t:eq(why({ heldAt = 46, heldWhy = "level" }), nil, "a part of it can be done now: it stays")
    t:eq(why({ heldAt = 43, tough = true }), nil, "your level reached it")
    t:eq(why({ dungeon = "Test Halls" }, { unpicked = true }), "dungeon", "for a dungeon that isn't ticked")
    t:eq(why({ dungeon = "Test Halls" }, {}), nil, "for one that is")
    t:eq(why({}, { zonesOff = { 5 } }), "zone", "in a zone that isn't ticked")
    t:eq(why({ place = { unknown = true } }, { zonesOff = { 5 } }), nil, "nobody knows where: it stays")
    t:eq(why({ onRoute = true }, { zonesOff = { 5 } }), nil, "on your way: it stays")
    for _, k in ipairs({ "complete", "parked", "had", "deliver" }) do t:eq(why({ [k] = true, heldAt = 50, tough = true }), nil, "a finished quest is never one (" .. k .. ")") end
    local on = function(z) return z == 1 end
    t:eq(FN.ZonesOff({ [1] = {}, [2] = {} }, on), nil, "one of its zones is ticked")
    t:eq((FN.ZonesOff({ [3] = {}, [2] = {}, [1] = { hand = true } }, on) or {})[1], 2, "only its hand-in is in a ticked one")
    t:eq(FN.ZonesOff({ ["?"] = {} }, on), nil, "no zone known")
end)
ns:Register("test", "for now: what is never offered says why", function(t)
    local FN = ns.forNow
    t:eq(FN.Bar({ known = true }), nil, "a plain quest may go")
    for key, words in pairs({ class = "class", chosen = "chose", nextRun = "run", event = "event", timed = "timer", item = "item", object = "object", repeatable = "repeatable", cant = "again" }) do
        t:ok((FN.Bar({ known = true, [key] = key == "nextRun" and "Test Halls" or key == "cant" and "only up to level 40" or true }) or ""):find(words, 1, true) ~= nil, key .. ": kept, and its row says so")
    end
    t:ok(FN.Bar({}) ~= nil, "no known giver: kept")
end)
ns:Register("test", "for now: a quest's facts are read from the quest data", function(t)
    local FN, Q = ns.forNow, ns.quests
    local DATA = {
        [900120] = { id = 900120, name = "Test A", starter = { name = "Test Giver", zoneId = 1, spawns = {} }, raw = { Starts = { NPC = { 1 } } } },
        [900121] = { id = 900121, name = "Test B", raw = { Starts = { Item = { 900701 } } } },
        [900122] = { id = 900122, name = "Test C", objectStarter = { name = "Test Poster" }, raw = { Starts = { GameObject = { 1 } } } },
        [900123] = { id = 900123, name = "Test D", starter = { name = "Test Giver", spawns = {} }, raw = { requiredClasses = 1024 } },
        [900124] = { id = 900124, name = "Test E", starter = { name = "Test Giver", spawns = {} }, raw = { Id = 900124 } },
    }
    standIns({
        { Q, "Source", function() return { get = function(id) return DATA[id] end } end }, { Q, "ZoneName", function() return "Test Town" end },
        { Q, "WhyNot", function(_, raw) if raw.Id == 900124 then return "outgrown", 40 end end }, { ns.flowPlan, "Wants", function() return false end },
        { ns.events, "State", function() return false end }, { ns.repeatables, "Is", function() return false end }, { ns.picks, "At", function() return nil end },
        { FN, "Timed", function() return false end }, { ns.newQuests, "Offer", function(id) return id == 900125 and { npc = "Test New Giver", m = 1, x = 0.5 } or nil end },
        { ns.nav, "ZoneOf", function() return STV end }, { ns.nav, "ZoneNameOf", function() return "Stranglethorn Vale" end },
    }, function()
        local function bar(id)
            local b, giver = FN.Facts({ id = id })
            return FN.Bar(b), giver
        end
        local no, giver = bar(900120)
        t:ok(no == nil and giver and giver.name == "Test Giver" and giver.zone == "Test Town", "a plain one: who gives it, and where")
        t:ok((bar(900121) or ""):find("item", 1, true) ~= nil, "begun by an item")
        t:ok((bar(900122) or ""):find("object", 1, true) ~= nil, "by an object")
        t:ok((bar(900123) or ""):find("class", 1, true) ~= nil, "your class's")
        t:ok((bar(900124) or ""):find("only up to level 40", 1, true) ~= nil, "one you couldn't take again")
        no, giver = bar(900125)
        t:ok(no == nil and giver and giver.name == "Test New Giver", "one only WoW: Forever has: as its NPC offered it")
        t:ok((bar(900126) or ""):find("who gives it", 1, true) ~= nil, "nothing known of it: kept")
    end)
end)
ns:Register("test", "for now: what dropping one loses", function(t)
    local FN = ns.forNow
    t:eq(FN.Lost({ { done = 7, need = 10 } }, { { id = 1, n = 2 } }), "7/10, and 2 quest items", "count and things")
    t:eq(FN.Lost({ { done = 0, need = 10 }, { done = 0, need = 1 } }, {}), nil, "nothing done: nothing lost")
    t:eq(FN.Lost({ { done = 7, need = 10 } }, { { id = 1, n = 7 } }, { [1] = true }), "7/10", "the objective's own things count once")
    t:eq(FN.Lost({}, { { id = 2, n = 1 } }), "1 quest item", "one thing")
end)
ns:Register("test", "for now: when one comes back", function(t)
    local FN, none = ns.forNow, function() return nil end
    local function waits(e, level, on, unpicked, floor)
        return (FN.Waits(e, { level = level, floor = floor, on = function(z) return on == z end, unpicked = unpicked and function() return true end or none }))
    end
    t:eq(waits({ till = 44, zones = { 5 } }, 43, 5), "level", "a level short")
    t:eq(waits({ till = 44, zones = { 5 } }, 44, 6), "zone", "the level, but its zone isn't ticked")
    t:eq(waits({ till = 44, zones = { 5 } }, 44, 5), nil, "both: it's time")
    t:eq(waits({ dungeon = "Test Halls" }, 44, nil, true), "dungeon", "its dungeon isn't ticked")
    t:eq(waits({ dungeon = "Test Halls" }, 44, nil, false), nil, "it is")
    t:eq(waits({ zones = { 5 }, ql = 30 }, 44, 5, nil, 39), "low", "outgrown meanwhile: not sent back for it")
    t:eq(waits({ till = 60, now = true }, 44), nil, "asked for by you: now")
end)

-------------------------------------------------------------------------------
-- Dropping, waiting, coming back
-------------------------------------------------------------------------------
ns:Register("test", "for now: dropped, remembered, left alone while it waits, and back at its level", function(t)
    stand({}, function(FN, seen)
        local list = FN.Now()
        t:eq(#list, 4, "the crown, the hides, the gem and the class quest; not the finished one, nor the one to do here")
        t:eq(FN.Count(list), 3, "the class quest isn't one to drop")
        t:eq(list[#list].id, FAR, "what stays comes last")
        local hides = entry(list, HIDES)
        t:ok(hides and hides.lost == "2 quest items" and not hides.tick, "the hides hold two things: offered, not ticked")
        t:eq(FN.Drop({ entry(list, CROWN), entry(list, FAR) }), 1, "one dropped: never the class quest, ticked or not")
        t:eq(seen.dropped[1], CROWN, "the game was asked for it")
        t:eq(#seen.said, 0, "nothing said until the game did it")
        if seen.later then seen.later() end
        t:ok((seen.said[1] or ""):find("dropped 1 quest for now", 1, true) ~= nil, "then one line")
        t:eq((FN.Waiting(CROWN)), "level", "it waits")
        t:ok((FN.WaitWords(CROWN) or ""):find("44", 1, true) ~= nil, "for level 44")
        t:ok(not FN.Due(CROWN) and not FN.Due(HIDES), "not time yet; one never dropped is never due")
        t:eq(#FN.Look(), 0, "nothing comes back")
        seen.level = 44
        t:eq(FN.Look()[1], "Test Crown", "level 44: it's back")
        t:ok(FN.Due(CROWN) and seen.added == CROWN, "one to pick up again")
        t:eq(#FN.Look(), 0, "said once")
        t:eq(#FN.Keep({}, { { key = "pickup:" .. CROWN }, { key = "pickup:" .. HIDES } }), 1, "a cut by zone leaves it on the route, and no other")
        t:ok(FN.Taken(CROWN), "taken again")
        t:eq(next(FN.Store().list), nil, "and no longer remembered")
        t:ok(#FN.Store().log >= 3, "the history has each")
    end)
end)
ns:Register("test", "for now: one the game kept isn't remembered as dropped", function(t)
    stand({ kept = { [CROWN] = true } }, function(FN, seen)
        with(ns.problems, "Note", function() end, function()
            FN.Drop({ entry(FN.Now(), CROWN) })
            if seen.later then seen.later() end
        end)
        t:eq(next(FN.Store().list), nil, "not in the list")
        t:ok((seen.said[1] or ""):find("still in your log: Test Crown", 1, true) ~= nil, "and you're told")
    end)
end)
ns:Register("test", "for now: back by its zone's tick or its dungeon's, or by hand; or forgotten", function(t)
    stand({}, function(FN, seen)
        local list = FN.Now()
        FN.Drop({ entry(list, HIDES), entry(list, GEM) })
        t:eq((FN.Waiting(HIDES)), "zone", "its zone isn't ticked")
        t:eq((FN.Waiting(GEM)), "dungeon", "nor its dungeon")
        seen.o.ticked[TANARIS] = true
        t:eq(FN.Look()[1], "Test Hides", "the zone ticked: back")
        seen.o.ticked[TANARIS] = nil
        FN.Look()
        t:eq((FN.Waiting(HIDES)), "zone", "unticked again: it waits again")
        t:ok(FN.BringBack(HIDES) and FN.Due(HIDES), "taken back by hand, ticked or not")
        seen.o.run = true
        t:eq(FN.Look()[1], "Test Gem", "the dungeon ticked: back")
        t:ok(FN.Forget(GEM) and FN.Waiting(GEM) == nil and not FN.Due(GEM), "forgotten: a quest like any other")
        t:ok(not FN.Forget(GEM) and not FN.BringBack(GEM), "once")
    end)
end)
ns:Register("test", "for now: its things in your bank are said to be no longer needed", function(t)
    stand({}, function(FN)
        FN.Store().list[HIDES] = { id = HIDES, title = "Test Hides", zones = { TANARIS }, items = { 900701, 900702 } }
        with(ns.db, "bank", { items = { [900701] = 3, [900702] = 1 } }, function()
            with(ns.leftovers, "For", function(id) return id == 900701 and "destroy" or "keep" end, function()
                local list = FN.InBank()
                t:ok(#list == 1 and list[1].id == 900701 and list[1].n == 3, "the one nothing else needs")
                t:ok(FN.BankWords(list):find("3 x ", 1, true) ~= nil, "with how many")
            end)
        end)
    end)
end)

-------------------------------------------------------------------------------
-- The offer
-------------------------------------------------------------------------------
ns:Register("test", "for now: offered once a visit, and never again after a No", function(t)
    stand({}, function(FN)
        FN.count = 5
        local line = FN.Say(STV, "Stranglethorn Vale", 7) or ""
        t:ok(line:find("Stranglethorn Vale is done for now: 7 quests handed in. 5 quests in your log can wait:", 1, true) ~= nil, "what was finished, and how many can wait")
        t:ok(line:find("|H" .. FN.LINK .. "|h", 1, true) ~= nil, "with a link")
        t:eq(FN.LeaveWords(STV), nil, "not again when you leave")
        t:ok((FN.LeaveWords(ARATHI) or ""):find("^5 quests in your log can wait") ~= nil, "another zone: once there too")
        local list = FN.Now()
        FN.No(list)
        t:eq(FN.Count(list, FN.Store().no), 0, "after a No none of them counts")
        t:eq(FN.Count(list), 3, "the window still has them")
        t:eq(FN.Say(TANARIS), nil, "and nothing is offered")
        t:ok(FN.Done({ zone = 1 }, { zone = 2, tally = {} }) and FN.Done({ zone = 1 }, nil), "done: another zone is being finished, or none is")
        t:ok(not FN.Done({ zone = 1 }, { zone = 2, tally = { [1] = { n = 2 } } }) and not FN.Done(nil, { zone = 2 }), "not with quests left there")
        t:eq(FN.HandedSince({ { e = "d", t = 5 }, { e = "d", t = 20 }, { e = "a", t = 21 }, { e = "d", t = 22 } }, 10), 2, "handed in since it began")
    end)
end)
ns:Register("test", "for now: how full the log is is noted when it changes much", function(t)
    local FN = ns.forNow
    t:ok(FN.Changed(nil, 26, 10), "the first time")
    t:ok(not FN.Changed({ n = 26, z = 10 }, 25, 9), "one quest less: no line")
    t:ok(FN.Changed({ n = 26, z = 10 }, 20, 9) and FN.Changed({ n = 26, z = 10 }, 26, 8), "six quests, or two headings, less")
    t:ok(not FN.Changed({ n = 26, z = 10 }, 0, 0), "not while the log isn't read yet")
end)

-------------------------------------------------------------------------------
-- Flow Drop for Now
-------------------------------------------------------------------------------
ns:Register("test", "click: Flow Drop for Now ticks, drops what's ticked, and No keeps them all", function(t)
    if InCombatLockdown() then return end
    local W = ns.forNowWindow
    stand({}, function(FN, seen)
        local up = W._Frame() and W._Frame():IsShown()
        local _, f = t:runs("the link in the chat opens it", function() t:ok(FN.Clicked(FN.LINK) and not FN.Clicked("item:5"), "only its own link") return W._Frame() end)
        if not f then return end
        t:ok(f:IsShown() and f.rows[1]:IsShown() and not f.rows[5]:IsShown(), "four rows")
        t:eq(f.go:GetText(), "Drop for now (2)", "the crown and the gem are ticked; the hides have something to lose")
        for _, r in ipairs(f.rows) do
            if r.quest and r.quest.id == HIDES then t:runs("a tick", r:GetScript("OnClick"), r) end
            if r.quest and r.quest.id == FAR then
                t:ok(not r:IsEnabled() and (r.under:GetText() or ""):find("Stays: your class's quest", 1, true) ~= nil, "what stays is grey and says why")
            end
        end
        t:eq(f.go:GetText(), "Drop for now (3)", "the hides ticked too")
        t:runs("the wheel", f:GetScript("OnMouseWheel"), f, -1)
        t:runs("Drop for now", f.go:GetScript("OnClick"), f.go)
        t:eq(#seen.dropped, 3, "three dropped with the one click")
        t:ok(not f:IsShown(), "and it closes")
        FN.Store().list = {}
        W.Show(HIDES)
        t:eq(#W.Picked(W.list, W.ticked), 1, "opened from one quest's row: that one ticked")
        t:runs("No thanks", f.no:GetScript("OnClick"), f.no)
        t:ok(not f:IsShown() and FN.Store().no[CROWN] ~= nil, "No is kept")
        if up then W.Show() end
    end)
end)

-------------------------------------------------------------------------------
-- Flow Quest Log by what you're working on
-------------------------------------------------------------------------------
ns:Register("test", "quest groups: the zone being finished, what's ready, and the rest folded (26.53.150)", function(t)
    local GR = ns.questGroups
    local o = { key = "z:" .. STV, name = "Stranglethorn Vale", finishing = true, away = { { id = 900107, title = "Test Away", away = true, why = "back at level 46" } } }
    local groups = GR.Focus(log(), o)
    local keys = {}
    for _, g in ipairs(groups) do keys[#keys + 1] = g.key .. "=" .. g.n end
    t:eq(table.concat(keys, " "), "z:" .. STV .. "=1 g:hand=1 g:later=4 g:away=1", "the zone, hand in, Later, Dropped for now")
    t:ok(GR.Title(groups[1]):find("being finished", 1, true) ~= nil, "the first says it's being finished")
    t:eq(GR.Title(groups[3]), "Later: 4", "Later says how many, and no more")
    local lines = GR.Lines(groups, {})
    t:eq(#lines, 6, "four headings and two quests: Later and the dropped ones start folded")
    local folds = {}
    GR.SetFolded(groups[3], folds, false)
    t:eq(#GR.Lines(groups, folds), 10, "Later opened")
    t:eq(GR.Reason(groups[3].rows[1]):find("^" .. tostring(groups[3].rows[1].place.name)), 1, "a quest there says its zone first")
    t:eq(#GR.Lines(GR.Focus(log(), { key = o.key, name = o.name, open = true }), {}), 9, "looking for something: all open, nothing dropped listed")
end)
ns:Register("test", "click: Flow Quest Log's Drop for now, and a dropped quest's menu", ns.tests.QuestLogAside(function(t)
    if InCombatLockdown() then return end
    stand({}, function(FN)
        local QR, GR, W = ns.questReview, ns.questGroups, ns.forNowWindow
        FN.Store().list[900107] = { id = 900107, title = "Test Away", till = 46, zones = { STV }, at = 43, giver = "Test Giver" }
        standIns({ { QR, "sortBy", { log = "focus", zones = "what" } }, { ns.db.questReview, "folded", {} }, { ns.questHere, "OPENS_HERE", true },
            { GR, "Main", function() return { key = "z:" .. STV, name = "Stranglethorn Vale", here = true } end } }, function()
            local f = QR:Show()
            f.list, f.waitN = log(), FN.Fresh(log())
            QR.Paint()
            t:ok(not QR.hereOn, "it opens on everything, its zone first")
            t:eq(#f.lines, 6, "six lines, where there were four zones")
            t:eq(#f.shown, 6, "the dropped one isn't counted among yours")
            t:eq(f.wait:GetText(), "Drop for now (3)", "the button says how many can wait")
            t:runs("the button", f.wait:GetScript("OnClick"), f.wait)
            t:ok(W._Frame() and W._Frame():IsShown(), "Flow Drop for Now opens")
            if W._Frame() then W._Frame():Hide() end
            local last = f.rows[6]
            t:ok(last.group and last.group.key == GR.AWAY, "Dropped for now is the last heading")
            t:runs("a click opens it", last:GetScript("OnClick"), last, "LeftButton")
            local r = f.rows[7] and f.rows[7].row
            t:ok(r and r.away and r.why == "back at level 46", "the quest, and what it waits for")
            local function item(list, text) for _, it in ipairs(list) do if it.text == text then return it end end end
            local items = r and QR.RowItems(r) or {}
            t:ok(item(items, "Take it again now") and item(items, "Forget it") and not item(items, "Drop it..."), "its menu: take it again, or forget it")
            if item(items, "Take it again now") then t:runs("take it again", item(items, "Take it again now").func) end
            t:ok(FN.Due(900107), "it's back")
            if item(items, "Forget it") then t:runs("forget it", item(items, "Forget it").func) end
            t:eq(FN.Store().list[900107], nil, "or forgotten")
            local drop = item(QR.RowItems(log()[1]), "Drop it for now...")
            t:ok(drop ~= nil and item(QR.RowItems(log()[4]), "Drop it for now...") == nil, "a quest that can wait has it in its menu, one that can't hasn't")
            if drop then t:runs("drop it for now", drop.func) end
            t:eq(#W.Picked(W.list, W.ticked), 1, "opens with that one ticked")
            if W._Frame() then W._Frame():Hide() end
            QR.SetView("zones")
            t:ok(QR.hereOn, "the Zones view still starts on the zone you're in")
        end)
    end)
end))

-------------------------------------------------------------------------------
-- A zone you haven't ticked
-------------------------------------------------------------------------------
ns:Register("test", "for now: one that waits isn't taken for you, Accept everything or not", function(t)
    local AT = ns.autoTurnIn
    local v, why = AT.Decide({ free = 20, route = true, all = true, forNow = "you dropped it for now: back at level 44" })
    t:ok(v == "leave" and why:find("back at level 44", 1, true) ~= nil, "left, and it says why")
    t:eq(AT.Decide({ free = 20, route = true, onRoute = true }), "accept", "on the route again: taken")
    local r = ns.offRoute.Reason({ key = "pickup:1", known = true, here = true, forNow = "you dropped it for now: back at level 44" })
    t:ok(r and r.code == "fornow", "the quest window says it")
end)
ns:Register("test", "new quests: one the quest data doesn't have waits for its zone's tick like any other (26.53.150)", function(t)
    local N = ns.nav
    t:ok(N.ZONE_PROVIDERS.newQuests, "its step is cut by zone")
    local offers = { [900108] = { t = "Test Errand", lv = 50, m = 1, x = 0.5, y = 0.5 } }
    local o = { taken = function() return false end, floor = 38, ceiling = 45 }
    t:eq(#ns.newQuests.Steps(offers, o), 0, "too high")
    o.due = function() return true end
    t:eq(#ns.newQuests.Steps(offers, o), 1, "one it's time for is a step whatever its level")
    o.taken = function() return true end
    t:eq(#ns.newQuests.Steps(offers, o), 0, "one that waits isn't")
end)
ns:Register("test", "for now: at the edge of a zone only what ends here, or is done in the zone being finished, is taken", function(t)
    local OR = ns.offRoute
    local brief = { Starts = { NPC = { 7 } } }
    standIns({
        { ns.finishZone, "now", { zone = STV } },
        { ns.quests, "FinisherOf", function(raw) return raw == brief and { NPC = { 7 } } or { NPC = { 8 } } end },
        { ns.nav, "CityQuestLeadsTo", function(g) return g.key == "pickup:900109" and { [STV] = true } or { [TANARIS] = true } end },
    }, function()
        t:ok(OR.Near(900110, brief), "handed straight back to who gives it")
        t:ok(OR.Near(900109, { Starts = { NPC = { 7 } }, ObjectiveData = { {} } }), "done in the zone being finished")
        t:ok(not OR.Near(900110, { Starts = { NPC = { 7 } }, ObjectiveData = { {} } }), "the next part, done in the new zone: left")
        t:ok(not OR.Near(900110, nil), "nothing known of it: left")
    end)
end)
ns:Register("test", "zone notice: says once what a zone has when you hand in the quest that led you there", function(t)
    local Z, N = ns.zoneNotice, ns.nav
    local choice = { zone = TANARIS, name = "Tanaris", where = { quests = 10, min = 40, max = 47 } }
    t:eq((Z.Words(choice, true)), "Tanaris has 10 quests for you. Tick it to start here", "its words")
    t:ok((Z.Words({ name = "Tanaris" }, true)):find("You're in Tanaris", 1, true) ~= nil, "nothing to pick up there: not those")
    if InCombatLockdown() then return end
    local at, shown, ticked = TANARIS, nil, nil
    standIns({
        { N, "PlayerPos", function() return { map = at } end }, { N, "ZoneOf", function(m) return m end }, { N, "ZoneOn", function() return ticked == true end },
        { N, "ZoneChoicesNow", function() return { choice } end }, { N, "SetZoneOn", function(z, on) ticked = z == TANARIS and on end },
        { N, "ZoneNameOf", function() return "Tanaris" end },
        { ns.routeMode, "On", function() return nil end }, { ns.focus, "Active", function() return false end }, { ns, "Print", function() end },
        { ns.perf, "Later", function() end }, { Z, "accepted", {} }, { Z, "lastHere", TANARIS }, { Z, "enteredAt", GetTime() }, { Z, "Declined", function() return false end },
        { Z, "On", function() return true end }, { ns, "Log", function() end },
    }, function()
        Z.Check()
        shown = Z._Bar()
        t:ok(not (shown and shown:IsShown()), "nothing handed in: nothing said")
        Z.HandedIn(TANARIS)
        Z.Check()
        shown = Z._Bar()
        t:ok(shown and shown:IsShown() and shown.title:GetText():find("has 10 quests", 1, true) ~= nil, "handed in: the note")
        at = STV
        Z.Check()
        at = TANARIS
        Z.Check()
        t:ok(not (shown and shown:IsShown()), "gone when you leave, and not said again")
        Z.HandedIn(TANARIS)
        Z.Check()
        shown = Z._Bar()
        if shown then t:runs("Quest here", shown.go:GetScript("OnClick"), shown.go) end
        t:ok(ticked == true, "one click ticks the zone")
        Z.Hide()
    end)
end)
ns:Register("test", "journal: a quest taken in a zone you haven't ticked says so, and by which rule", function(t)
    local N, AT = ns.nav, ns.autoTurnIn
    standIns({ { ns.db, "journal", {} }, { N, "PlayerPos", function() return { map = 1, x = 0.5, y = 0.5 } end }, { N, "ZoneOf", function() return TANARIS end },
        { N, "ZoneOn", function() return false end }, { N, "ZoneNameOf", function() return "Tanaris" end },
        { AT, "byFlow", { [900111] = true } }, { AT, "byRule", { [900111] = "one for Flow's route" } } }, function()
        local e, mine = ns.journal.Note("a", 900111), ns.journal.Note("a", 900112)
        t:ok(e and e.off == "Tanaris" and e.rule == "one for Flow's route", "Flow's: the zone and the rule")
        t:ok(mine and mine.off == "Tanaris" and mine.rule == nil and mine.by == "you", "yours: by you")
    end)
    t:runs("the diagnostics' lines", ns.forNow.Lines)
end)
