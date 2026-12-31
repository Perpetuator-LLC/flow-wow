-- Self-tests for items left from a quest you no longer have (0.35.829): dropped, handed in, closed by
-- the game, a holiday that's over, outgrown. Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- anything they touch is put back.
--
-- "I abandoned Hypercapacitor Gizmo, Encrusted Tail Fins, The Swarm Grows and Catch of the Day from Flow
-- Quest Log. Is there anything in my bags that belonged to those and can go now?"

local _, ns = ...

local with = ns.tests.With

local QID, IID = 987654320, 987654321   -- (made up: the player's own saved data is never touched)

ns:Register("test", "leftovers: a quest you dropped is told apart from one in your log or handed in (the journal)", function(t)
    local J = ns.journal
    local events = {
        { e = "a", q = 1, t = 10 },                      -- taken, gone from the log: dropped
        { e = "a", q = 2, t = 11 }, { e = "d", q = 2, t = 12 },   -- handed in
        { e = "a", q = 3, t = 13 },                      -- still in your log
        { e = "a", q = 4, t = 14 },                      -- the game counts it done
        { e = "a", q = 5, t = 15 }, { e = "d", q = 5, t = 16 }, { e = "a", q = 5, t = 17 },   -- repeatable, taken again, dropped
        { e = "l", t = 18 },
    }
    local function inLog(q) return q == 3 end
    local function done(q) return q == 4 end
    local d = J.Dropped(events, inLog, done, false)
    t:eq(d[1], 10, "taken and left the log without a hand-in: dropped")
    t:eq(d[2], nil, "handed in: not dropped")
    t:eq(d[3], nil, "still in your log: not dropped")
    t:eq(d[4], nil, "done by the game's count: not dropped")
    t:eq(d[5], 17, "a repeatable taken again after a hand-in, then dropped: dropped")
    t:eq(next(J.Dropped(events, inLog, done, true)), nil, "a quest log the game hasn't read yet: nothing counts as dropped")
    t:ok(pcall(J.DroppedNow), "reading the player's own journal runs")
end)

ns:Register("test", "leftovers: which quests you can't finish any more (dropped, event over, closed, outgrown)", function(t)
    local L = ns.leftovers
    local raw = { level = 30 }
    local none = function() return nil end
    t:eq(L.Gone(QID, raw, 32, { [QID] = 1 }, function() return false end, none, none), "dropped", "dropped, and your route doesn't offer it again")
    t:eq(L.Gone(QID, raw, 32, { [QID] = 1 }, function() return true end, none, none), nil, "dropped, but your route offers it again: still open")
    local what, event = L.Gone(QID, raw, 32, {}, nil, function() return "Hallow's End" end, none)
    t:eq(what, "over", "its holiday is over")
    t:eq(event, "Hallow's End", "and which holiday")
    t:eq(L.Gone(QID, raw, 32, {}, nil, none, function() return "outgrown" end), "past", "past its top level: can't take it any more")
    t:eq(L.Gone(QID, raw, 32, {}, nil, none, function() return "exclusive" end), "past", "closed by another quest")
    t:eq(L.Gone(QID, raw, 32, {}, nil, none, function() return "needs" end), nil, "waiting for another quest first: still open")
    t:eq(L.Gone(QID, raw, 32, {}, nil, none, function() return "high" end), nil, "too high for now: still open")
    t:eq(L.Gone(QID, { level = 22 }, 32, {}, nil, none, none), "outgrown", "10 levels below you: outgrown")
    t:eq(L.Gone(QID, { level = 23 }, 32, {}, nil, none, none), nil, "9 below: not yet")
    t:eq(L.Gone(QID, nil, 32, nil, nil, nil, nil), nil, "nothing known: open (Flow doesn't guess)")
end)

ns:Register("test", "leftovers: an item for a quest you dropped or handed in goes, sold or to destroy", function(t)
    local L = ns.leftovers
    local fins = { name = "Encrusted Tail Fins", level = 36, done = false, gone = "dropped" }
    local what, why = L.Advice({ fins }, 0, 32)
    t:eq(what, "destroy", "dropped, and vendors won't buy it: destroy")
    t:ok(why:find("for Encrusted Tail Fins, which you dropped", 1, true) ~= nil, "naming the quest you dropped: " .. tostring(why))
    what, why = L.Advice({ fins }, 25, 32)
    t:eq(what, "sell", "dropped, and a vendor pays: sell")
    t:ok(why:find("which you dropped: sell it", 1, true) ~= nil, "in words")
    what, why = L.Advice({ { name = "Old Quest", level = 12, done = true } }, 0, 32)
    t:eq(what, "destroy", "handed in, no vendor price: destroy")
    t:ok(why:find("quest you've done", 1, true) ~= nil, "saying it's left from a quest you've done")
    what, why = L.Advice({ { name = "Pumpkin Run", level = 30, done = false, gone = "over", event = "Hallow's End" } }, 0, 32)
    t:eq(what, "destroy", "its holiday is over: destroy")
    t:ok(why:find("Hallow's End is over", 1, true) ~= nil, "naming the holiday")
    what, why = L.Advice({ { name = "Low Quest", level = 18, done = false, gone = "outgrown" } }, 40, 32)
    t:eq(what, "sell", "outgrown, a vendor pays: sell")
    t:ok(why:find("outgrown", 1, true) ~= nil, "in words")
end)

ns:Register("test", "leftovers: an item another quest you can still do needs is kept", function(t)
    local L = ns.leftovers
    local what, why = L.Advice({ { name = "Encrusted Tail Fins", level = 36, done = false, gone = "dropped" },
                                 { name = "Fins for the Chef", level = 34, done = false } }, 0, 32)
    t:eq(what, "keep", "one quest dropped, another not done uses it: keep")
    t:ok(why:find("Fins for the Chef", 1, true) ~= nil, "naming the quest that still wants it")
    -- In your log: L.For leaves it to the usual rules (nil), whatever the dropped quest says.
    with(L, "LogNeeds", function() return { [IID] = true }, {} end, function()
        t:eq(L.For(IID, "Shared Thing", 0), nil, "a quest in your log uses it: not a leftover")
    end)
    -- A profession that keeps it outranks "left over".
    local keeps = { check = function() return { action = "keep", reason = "for Cooking" } end }
    local sells = { check = function() return { action = "sell", reason = "spare" } end }
    t:eq(L.ProfessionKeeps({ id = IID }, keeps), true, "a profession keeps it: the leftover rule steps aside")
    t:eq(L.ProfessionKeeps({ id = IID }, sells), false, "no profession keeps it")
    t:eq(L.ProfessionKeeps({ id = IID }, nil), false, "no profession rule: nothing to step aside for")
end)

ns:Register("test", "leftovers: an item that starts (or restarts) a quest is kept", function(t)
    local L, Q = ns.leftovers, ns.quests
    if not Q then t:ok(false, "quest data loaded") return end
    with(L, "LogNeeds", function() return {}, {} end, function()
    with(Q, "QuestieGet", function(_, what, id)
        if what == "GetItem" and id == IID then return { startQuest = QID } end
    end, function()
        t:eq(L.For(IID, "A Letter", 0), nil, "it starts a quest: never flagged, whatever its quest's state")
    end)
    end)
    local rows = { { id = IID, name = "A Letter", kind = "Quest", count = 1 }, { id = IID + 1, name = "Old Fin", kind = "Quest", count = 2 } }
    local picked = L.Pick(rows, {}, {}, function(id) return id == IID end)
    t:eq(#picked, 1, "Flow Improvements lists only the one that doesn't start a quest")
    t:eq(picked[1] and picked[1].name, "Old Fin", "the fin")
end)

ns:Register("test", "leftovers: an item a quest gave you counts even when it isn't of the Quest kind", function(t)
    local L = ns.leftovers
    local quests = { [1] = { sourceItemId = IID }, [2] = { requiredSourceItems = { IID } }, [3] = { ObjectiveData = { { Type = "item", Id = IID } } } }
    local function questOf(q) return quests[q] end
    t:eq(L.ProvidedBy(IID, 0, { relatedQuests = { 1 } }, questOf), true, "the quest hands it over: a Crate With Holes")
    t:eq(L.ProvidedBy(IID, 0, { relatedQuests = { 1, 2 } }, questOf), true, "every quest tied to it provides it")
    t:eq(L.ProvidedBy(IID, 0, { relatedQuests = { 1, 3 } }, questOf), false, "one only asks for it (a Mark of Honor): it has other uses")
    t:eq(L.ProvidedBy(IID, 50, { relatedQuests = { 1 } }, questOf), false, "a vendor buys it: the other rules sell it")
    t:eq(L.ProvidedBy(IID, 0, { relatedQuests = {} }, questOf), false, "no quest known: not this rule's")
    t:eq(L.ProvidedBy(IID, 0, nil, questOf), false, "no item data: not this rule's")
    local rows = { { id = IID, name = "Crate", kind = "Consumable: Other", count = 1 }, { id = IID + 1, name = "Food", kind = "Consumable: Food & Drink", count = 1 } }
    local picked = L.Pick(rows, {}, {}, nil, function(r) return r.id == IID end)
    t:eq(#picked, 1, "Flow Improvements lists the provided one, not the food")
    -- The bags' rule: asks for it, and leaves other kinds alone.
    local rule = ns:Get("disposition", "leftover")
    with(L, "ProvidedOnly", function(id) return id == IID end, function()
    with(L, "For", function() return "destroy", "for Blueleaf Tubers, which you dropped, and vendors won't take it: destroy it for the slot" end, function()
        local v = rule.check({ classID = 0, id = IID, name = "Crate", sellPrice = 0 })
        t:ok(v and v.destroy and v.reason:find("which you dropped", 1, true) ~= nil, "a provided item of the dropped quest: marked to destroy")
        t:eq(rule.check({ classID = 0, id = IID + 1, name = "Food", sellPrice = 0 }), nil, "not provided by a quest: not this rule's")
    end)
    end)
end)

ns:Register("test", "click: a leftover's Flow Improvements line opens the item when it has no step", function(t)
    local L, Adv = ns.leftovers, ns.advisor
    if not (Adv and Adv.LinkOf and Adv.Open) then t:ok(false, "Flow Improvements loaded") return end
    local link = "|cffffffff|Hitem:5796::::::::|h[Encrusted Tail Fin]|h|r"
    local entry
    with(L, "For", function() return "destroy", "for Encrusted Tail Fins, which you dropped, and vendors won't take it: destroy it for the slot" end, function()
    with(L, "StepKey", function() return nil end, function()
    with(ns.api, "ItemInfo", function() return "Encrusted Tail Fin", link end, function()
        entry = L.Entry({ id = 5796, name = "Encrusted Tail Fin", count = 3, sell = 0 })
    end)
    end)
    end)
    t:ok(entry and entry.text:find("which you dropped", 1, true) ~= nil, "the line says which quest you dropped: " .. tostring(entry and entry.text))
    t:ok(entry and entry.text:find(link, 1, true) == 1, "and starts with the item's link")
    t:eq(entry and entry.goalKey, nil, "no link to the dropped quest's step")
    t:eq(Adv.LinkOf(entry or {}, function() return nil end), "item", "its link opens the item")
    local shown = ItemRefTooltip and ItemRefTooltip:IsShown()
    local ok = pcall(Adv.Open, entry)
    t:ok(ok, "clicking it opens without an error")
    if ItemRefTooltip then
        -- (0.35.930) A tooltip with no lines doesn't show: at a reload the game hadn't loaded the fin
        -- (no one carries it), so its tooltip was empty. Flow asks for the item and shows it once it's
        -- there (Adv.ShowItemLink); an item the game has (the hearthstone in your bags) is up at once.
        t:ok(ItemRefTooltip:IsShown() or Adv.itemWait ~= nil, "the fin's tooltip is up, or waits for the game to load it")
        Adv.itemWait = nil
        local hearth = { text = "|cffffffff|Hitem:6948::::::::|h[Hearthstone]|h|r: which you dropped" }
        t:ok(pcall(Adv.Open, hearth), "clicking one the game has usually loaded")
        -- (A new level 1 warlock's game hadn't loaded the hearthstone either at the reload: up, or waiting.)
        t:ok(ItemRefTooltip:IsShown() or Adv.itemWait ~= nil, "the item's tooltip is up, or waits for the game to load it")
        Adv.itemWait = nil
        if not shown then ItemRefTooltip:Hide() end
    end
    local adv = ns:Get("advisor", "leftovers")
    t:ok(adv and pcall(adv.check), "the Flow Improvements check runs")
end)

ns:Register("test", "click: the 'Sell a quest item you chose to sell' tick, both ways", function(t)
    local D = ns.disposition
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == "Sell a quest item you chose to sell" then def = d end end
    t:ok(def and def.get and def.set and def.group == "loot", "the tick is there, under Loot and selling")
    if not (def and def.get and def.set) then return end
    ns.db.sell = ns.db.sell or {}
    local saved = ns.db.sell.questChoiceKeeps
    local rule = ns:Get("disposition", "yourChoice")
    local quest = { classID = 12, id = IID, name = "Writ", sellPrice = 10, quality = 1 }
    with(D, "Choice", function() return "sell" end, function()
    with(ns, "itemGoals", nil, function()
        ns.db.sell.questChoiceKeeps = nil
        t:eq(def.get(), true, "ticked as it comes (the maintainer's way)")
        local v = rule.check(quest)
        t:ok(v and v.action == "sell", "ticked: a quest item you chose to sell is sold")
        t:ok(pcall(def.set, false), "unticking runs")
        t:eq(def.get(), false, "unticked")
        t:eq(rule.check(quest), nil, "unticked: the choice leaves a quest item to the quest rules")
        v = rule.check({ classID = 2, id = IID + 1, name = "Sword", sellPrice = 10, quality = 1 })
        t:ok(v and v.action == "sell", "unticked: other things you chose to sell still sell")
        t:ok(pcall(def.set, true), "ticking again runs")
        t:eq(def.get(), true, "ticked again")
        v = rule.check(quest)
        t:ok(v and v.action == "sell", "and the quest item sells again")
    end)
    end)
    ns.db.sell.questChoiceKeeps = saved
    D:Invalidate()
end)

ns:Register("test", "leftovers: an item asked about before the quest data is in is looked up once it is (26.52.53)", function(t)
    local L, Q = ns.leftovers, ns.quests
    local questie = ns:Get("questSource", "questie")
    local ready, ids, asked = false, {}, 0
    local quests = { [-1] = { ObjectiveData = { { Type = "item", Id = IID } } }, [-2] = { requiredSourceItems = { IID } }, [-3] = { sourceItemId = IID + 1 } }
    local function done() for _ = 1, 9 do if L.scanning then L.scanning.job.Rush() end end end
    with(L, "scan", {}, function() with(L, "scanning", nil, function() with(L, "scanQueue", {}, function()
    with(questie, "available", function() return ready end, function()
    with(questie, "allIds", function() asked = asked + 1 return ids end, function()
    with(Q, "QuestieGet", function(_, what, id) return what == "GetQuest" and quests[id] or nil end, function()
        -- The bags' marks ask right after login, before Questie is ready.
        L.StartScan(IID)
        t:ok(L.scan[IID] == nil and L.scanning == nil, "Questie not ready: no answer kept")
        ready = true
        L.StartScan(IID)
        t:ok(asked == 1 and L.scan[IID] == nil and L.scanning == nil, "ready, but no quests in it yet: no answer kept")
        ids = { -1, -2, -3 }
        L.StartScan(IID)
        t:ok(L.scanning ~= nil and L.scan[IID] == nil, "the quests are in: looked through, no answer until it's done")
        L.StartScan(IID + 1)
        t:ok(L.scanQueue[IID + 1], "another item asked for meanwhile waits")
        local first = L.scanning.job
        done()
        local found = L.scan[IID] or {}
        t:ok(found[-1] and found[-2] and not found[-3], "both quests that use it")
        t:ok(L.scan[IID + 1] and L.scan[IID + 1][-3], "and the other item's after it")
        local was = asked
        L.StartScan(IID)
        t:eq(asked, was, "looked through once a session")
        L.StartScan(IID + 2)
        local i = L.scanning.i
        first.Rush()
        t:eq(L.scanning.i, i, "a look that's over doesn't move the next one along")
        done()
        t:ok(L.scan[IID + 2] and next(L.scan[IID + 2]) == nil, "an item no quest uses: none, and that is kept")
    end) end) end) end) end) end)
end)

ns:Register("test", "leftovers: what upcoming quests ask for is read again once the quest data is in (26.52.53)", function(t)
    local Q = ns.quests
    t:eq(Q.ItemsDue(true, false, false), true, "a quest taken or handed in: read again")
    t:eq(Q.ItemsDue(false, true, false), false, "read too early, the data still not in: wait")
    t:eq(Q.ItemsDue(false, true, true), true, "read too early, and now it's in: again")
    t:eq(Q.ItemsDue(false, false, true), false, "read with the data in: kept")
end)
