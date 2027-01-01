-- Self-tests for what each zone's quests give you to wear (Nav/ZoneRewards.lua, 26.53.197). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local ZR, W, K = ns.zoneRewards, ns.whereNext, ns.keepSets

local ROLES = { "dps", "tank", main = "dps" }
local function gear(name, slot, key, diffs) return { name = name, slot = slot, key = key, canUse = true, diffs = diffs } end
local ITEMS = {
    [1] = gear("Pants A", "legs", 7, { dps = 4, tank = 1 }), [2] = gear("Pants B", "legs", 7, { dps = 9 }),
    [3] = gear("Ring", "ring", 11, { tank = 6 }), [4] = gear("Cloak", "back", 15, { dps = 2 }), [5] = false,
    [6] = { name = "Recipe: Stew", prof = "Cooking" }, [7] = gear("Boots", "feet", 8, { dps = 0.1, tank = -3 }),
}
local function quest(id, kind) return { id = id, name = "Quest " .. id, kind = kind or "take" } end
local function kindOf(q) return q.kind end
local function of(list, got, after) return ZR.Of(list, kindOf, { got = got, items = ITEMS, roles = ROLES, after = after }) end
local function names(rows) local out = {} for i, r in ipairs(rows) do out[i] = r.name end return table.concat(out, ", ") end

ns:Register("test", "zone rewards: one thing a quest, one a slot for each spec, and only from quests counted there", function(t)
    local u = of({ quest(1) }, { [1] = { 1, 2, 4, 5 } })
    t:eq(names(u.rows), "Pants B", "of a choice, the best one")
    t:eq(u.looked, 4, "every reward was looked at")
    u = of({ quest(1), quest(2) }, { [1] = { 1 }, [2] = { 2 } })
    t:eq(names(u.rows), "Pants B", "two for the same slot: one")
    u = of({ quest(1), quest(2), quest(3) }, { [1] = { 3 }, [2] = { 4 }, [3] = { 2 } })
    t:eq(names(u.rows), "Pants B, Cloak, Ring", "the spec you play first, the biggest first")
    t:eq(u.rows[3].role, "tank", "and another ticked spec's after them")
    u = of({ quest(1, "hidden"), quest(2, "not"), quest(4, "dungeon") }, { [1] = { 1 }, [2] = { 2 }, [4] = { 3 } })
    t:eq(#u.rows + u.unread, 0, "nothing from quests that aren't counted")
    t:eq(names(of({ quest(1) }, { [1] = { 7 } }).rows), "", "a hair better isn't an upgrade")
    u = of({ quest(1), quest(2) }, { [1] = { 6, 4 }, [2] = { 6 } })
    t:eq(names(u.recipes) .. "|" .. names(u.rows), "Recipe: Stew|Cloak", "a recipe counts beside them, once")
end)

ns:Register("test", "zone rewards: a chain's quests count, with how many come before; what isn't read is said, never 'none'", function(t)
    local u = of({ quest(1, "after"), quest(2, "level"), quest(3) }, { [1] = { 2 }, [2] = { 3 }, [3] = { 4 } }, function(id) return id == 1 and 3 or 0 end)
    t:eq(ZR.When(u.rows[1]), "after 3 other quests", "down a chain")
    t:eq(ZR.When(u.rows[2]), "to take now", "now")
    t:eq(ZR.When(u.rows[3]), "from a higher level", "later")
    t:eq(ZR.When({ kind = "after", after = 1 }), "after 1 other quest", "one")
    t:eq(ZR.When({ kind = "after", after = 0 }), "after something else first", "something that isn't a quest")
    u = of({ quest(1), quest(2), quest(3) }, { [1] = { 99, 4 }, [3] = {} })
    t:eq(u.unread, 2, "a quest not asked, and one with a reward not read")
    t:eq(names(u.rows), "Cloak", "what is known shows already")
    t:eq(ZR.UnreadWords(u), "2 quests' rewards aren't known yet", "said")
    t:eq(ZR.UnreadWords({ unread = 1 }), "1 quest's reward isn't known yet", "one")
    t:eq(ZR.UnreadWords({ unread = 0 }), nil, "all known: no words")
end)

ns:Register("test", "zone rewards: the row's few words, a line in the tooltip, the whole list with Ctrl", function(t)
    local u = of({ quest(1), quest(2), quest(3), quest(4) }, { [1] = { 3 }, [2] = { 4 }, [3] = { 2 }, [4] = { 6 } })
    t:eq(ZR.RowWords(u), "3 upgrades, 1 recipe", "the row")
    t:eq(ZR.RowWords(of({ quest(1) }, { [1] = { 2 } })), "1 upgrade", "one")
    t:eq(ZR.RowWords(of({ quest(1) }, { [1] = { 5 } })), nil, "nothing for you: no words")
    t:eq(ZR.RowWords(nil), nil, "not worked out: no words")
    local tip = ZR.TipLines(u)
    t:eq(tip[1], string.format("Upgrades: Pants B (%s, legs) from Quest 3, Cloak (%s, back) from Quest 2", K.Short("dps"), K.Short("dps")), "the best two")
    t:eq(tip[2], "and 2 more. " .. ns.tipRows.HINT, "and that there are more")
    t:eq(#tip, 2, "nothing else")
    tip = ZR.TipLines(u, true)
    t:eq(#tip, 5, "with Ctrl: a heading and all four")
    t:ok(tip[2]:find("+9: Quest 3, to take now", 1, true), tip[2])
    t:ok(tip[5]:find("Recipe: Stew (Cooking): Quest 4", 1, true), tip[5])
    t:eq(ZR.TipLines(of({ quest(1) }, { [1] = { 6 } }))[1], "To learn: Recipe: Stew (Cooking) from Quest 1", "only a recipe")
    t:eq(#ZR.TipLines(nil), 0, "nothing worked out, nothing said (no quest data)")
    local many = { rows = {}, recipes = {}, unread = 0 }
    for i = 1, 40 do many.rows[i] = { name = "Thing", role = "dps", slot = "legs", gain = 5, quest = quest(i), kind = "take" } end
    t:ok(#ZR.TipLines(many, true) <= ns.tipRows.LONG + 1, "a long list is cut: " .. #ZR.TipLines(many, true))
end)

ns:Register("test", "where next: upgrades decide between two zones about as good, never against one clearly worth more", function(t)
    local function zones(a, b, ua, ub)
        return { { name = "A", quests = 10, take = 5, xp = a, upgrades = ua }, { name = "B", quests = 10, take = 5, xp = b, upgrades = ub } }
    end
    local function first(list) W.Suggest(list, 1); return list[1].suggested and "A" or "B", list[1].why or list[2].why end
    t:eq((first(zones(10000, 9500, 0, 3))), "B", "about as good: the one with upgrades")
    local _, why = first(zones(10000, 9500, 0, 3))
    t:ok(why:find("more upgrades than A, about as good otherwise", 1, true), why)
    t:eq((first(zones(10000, 8000, 0, 9))), "A", "clearly more XP stays first")
    local _, plain = first(zones(10000, 9500, 3, 3))
    t:ok(plain:find("upgrades", 1, true) == nil, "nothing decided by them, nothing said: " .. plain)
    t:eq((first(zones(10000, 9500, nil, nil))), "A", "not known yet: they don't count")
    -- Three in a row: each is held against every one it passes, not only the next.
    local three = { { name = "A", quests = 9, take = 5, xp = 10000, upgrades = 0 }, { name = "B", quests = 9, take = 5, xp = 9200, upgrades = 1 }, { name = "C", quests = 9, take = 5, xp = 8500, upgrades = 5 } }
    local order = W.Suggest(three, 3)
    t:eq(order[1].z.name .. order[2].z.name .. order[3].z.name, "BAC", "the third, 15% under the first, doesn't climb over it")
end)

-------------------------------------------------------------------------------
-- The work, with a game of its own
-------------------------------------------------------------------------------
-- world: { quests = { [id] = items, or false: refused; nil: never answers }, items = ITEMS-like, slow = pauses before something
--   comes, data = the add-on's } -> what was asked, and the most at a time. fn(list, run) works in it.
local function play(t, world, list, fn)
    local E, keepE, asked = ZR.E, {}, { quests = 0, items = 0, data = 0, most = 0 }
    for k, v in pairs(E) do keepE[k] = v end
    local was = { zones = W.zones, db = ns.db.zoneRewards, failed = ZR.failed, failedItem = ZR.failedItem, stats = ZR.stats, sig = ZR.Sig, roles = K.CountRoles }
    local clock, due, open = 0, {}, 0
    local function ask(key) due[key] = clock + (world.slow or 0.2); open = open + 1; asked.most = math.max(asked.most, open) end
    local function there(key) if due[key] and clock >= due[key] then open = open - 1; due[key] = nil; return true end return false end
    local have = {}
    E.now = function() return clock end
    E.trusted = function() return world.trusted ~= false end
    E.askQuest = function(id) asked.quests = asked.quests + 1; if world.quests[id] ~= nil then ask("q" .. id) end end
    E.hasQuest = function(id)
        if there("q" .. id) then have["q" .. id] = true end
        if not have["q" .. id] then return nil end
        return world.quests[id] ~= false
    end
    E.rewards = function(id) return world.quests[id] end
    E.kind = function(id) local it = world.items[id]; if it == nil or it == "late" then return "gear" end return it == false and "no" or (it.prof and "recipe") or "gear", it and it.prof end
    E.askItem = function(id) asked.items = asked.items + 1; if world.items[id] ~= "late" then ask("i" .. id) end end
    E.hasItem = function(id) if there("i" .. id) then have["i" .. id] = true end return have["i" .. id] == true end
    E.judge = function(id) return world.items[id] or false end
    E.fromData = function(want)
        asked.data = asked.data + 1
        local out = {}
        for id in pairs(want) do out[id] = world.data and world.data[id] and { unpack(world.data[id]) } or nil end
        return out
    end
    ns.db.zoneRewards = {}
    ZR.failed, ZR.failedItem, W.zones = {}, {}, list
    K.CountRoles = function() return ROLES end
    ZR.Sig = function() return world.sig or "gear 1" end
    local ok, err = pcall(fn, asked, function()
        asked.quests, asked.items, asked.data = 0, 0, 0
        return ZR.Work(list, function() end, function(secs) clock = clock + secs; return true end)
    end)
    for k, v in pairs(keepE) do E[k] = v end
    W.zones, ns.db.zoneRewards, ZR.failed, ZR.failedItem, ZR.stats, ZR.Sig, K.CountRoles = was.zones, was.db, was.failed, was.failedItem, was.stats, was.sig, was.roles
    t:ok(ok, "it runs: " .. tostring(err))
end
local function zoneOf(from, to, kind)
    local z = { name = "Zone " .. from, zone = from, quests = to - from + 1, take = to - from + 1, xp = 1000, list = {} }
    for id = from, to do z.list[#z.list + 1] = quest(id, kind) end
    return z
end

ns:Register("test", "zone rewards: a few are asked at a time and filled in as they come; kept, so nothing is asked twice", function(t)
    local world = { quests = {}, items = ITEMS, slow = 0.5 }
    for id = 1, 30 do world.quests[id] = id % 2 == 0 and { (id % 7) + 1 } or {} end
    local list = { zoneOf(1, 20), zoneOf(21, 30) }
    play(t, world, list, function(asked, run)
        t:eq(run(), true, "done")
        t:eq(asked.quests, 30, "each quest once")
        t:ok(asked.most <= math.max(ZR.QUESTS, ZR.ITEMS), "a few at a time: " .. asked.most)
        t:eq(asked.data, 0, "the game answered all: the quest data wasn't gone through")
        t:ok(list[1].ups.unread == 0 and #list[1].ups.rows >= 2 and #list[1].ups.recipes == 1, "the zone has its upgrades: " .. tostring(ZR.RowWords(list[1].ups)))
        t:ok(list[1].upgrades == #list[1].ups.rows and list[2].upgrades ~= nil, "and both count between zones")
        run()
        t:eq(asked.quests + asked.items, 0, "again: nothing asked, all of it kept")
        -- Other gear on: judged anew from what the game has, no quest asked.
        world.sig, world.items = "gear 2", { false, false, false, false, false, false, false }
        t:eq(run(), true, "again")
        t:eq(asked.quests, 0, "what quests give doesn't change with your gear")
        t:eq(#list[1].ups.rows, 0, "but whether it's better does")
    end)
end)

ns:Register("test", "zone rewards: what the game won't say is asked of the quest data, and what neither knows is said", function(t)
    local world = { quests = { { 2 }, false, nil, { 3 } }, items = { [2] = ITEMS[2], [3] = "late", [4] = ITEMS[4] }, data = { [2] = { 4 } } }
    local list = { zoneOf(1, 4) }
    play(t, world, list, function(asked, run)
        run()
        t:eq(asked.data, 1, "the quest data is gone through once")
        t:eq(names(list[1].ups.rows), "Pants B, Cloak", "the game's, and the one only the quest data knows")
        t:ok(ns.db.zoneRewards.got[2].data, "kept as the quest data's")
        t:eq(list[1].ups.unread, 2, "one without an answer, one whose reward never came")
        t:eq(ZR.Whys(ZR.failed), "1 the game didn't answer", "and why")
        t:eq(ZR.Whys(ZR.failedItem), "1 the game didn't send the item", "both")
        t:ok(list[1].upgrades == 2, "tried: it counts between zones all the same")
    end)
    play(t, { quests = { { 2 } }, items = ITEMS, trusted = false, data = { { 4 } } }, { zoneOf(1, 1) }, function(asked, run)
        run()
        t:eq(asked.quests, 0, "a game that answers about another quest isn't asked")
        t:eq(ns.db.zoneRewards.got[1][1], 4, "the quest data's instead")
    end)
end)

ns:Register("test", "zone rewards: new zones meanwhile: nothing of the old is kept as done", function(t)
    local list = { zoneOf(1, 3) }
    play(t, { quests = { { 2 }, {}, {} }, items = ITEMS }, list, function(_, run)
        W.zones = { zoneOf(1, 1) }
        t:eq(run(), false, "not done")
        t:eq(ns.db.zoneRewards.sig, nil, "and it's due again")
    end)
end)

ns:Register("test", "zone rewards: a near tie waits until every zone's are known, so it's settled once", function(t)
    local list = { zoneOf(1, 2), zoneOf(3, 4) }
    local got = { [1] = { 2 }, [2] = {}, [3] = {} }
    t:eq(ZR.Settled(list, kindOf, got, ITEMS, {}, {}), false, "one quest isn't known")
    t:eq(ZR.Settled(list, kindOf, got, ITEMS, { [4] = "why" }, {}), true, "it couldn't be read: that's all there'll be")
    got[4] = { 99 }
    t:eq(ZR.Settled(list, kindOf, got, ITEMS, {}, {}), false, "a reward not judged")
    list[2].list[2].kind = "not"
    t:eq(ZR.Settled(list, kindOf, got, ITEMS, {}, {}), true, "of a quest that isn't counted: no matter")
end)

ns:Register("test", "zone rewards: looked at again only when you look and something changed, never in a dungeon", function(t)
    local began, job = 0, ZR.job
    ZR.job = nil
    with(ns.perf, "Spread", function() began = began + 1; return {} end, function()
        with(ZR, "Due", function() return false end, function() t:eq(ZR.Look(), false, "nothing changed: nothing to do") end)
        with(ZR, "Due", function() return true end, function()
            ns.inside.stand = { kind = "party" }
            t:eq(ZR.Look(), false, "in a dungeon: not now")
            ns.inside.stand = { kind = "none" }
            t:eq(ZR.Look(), true, "outside: it begins")
            t:eq(ZR.Look(), false, "one at a time")
        end)
    end)
    t:eq(began, 1, "begun once")
    ZR.job = job
    t:eq(ZR.Worn("item:123:0:0:0:0:0:0:0:43:0"), ZR.Worn("item:123:0:0:0:0:0:0:0:44:0"), "your level isn't a change of gear")
    t:ok(ZR.Worn("item:123:0:0:0:0:0:15") ~= ZR.Worn("item:123"), "of the Bear is another ring than of the Owl")
    t:eq(ZR.Worn(nil), "0", "an empty slot")
    t:runs("what your gear is now", ZR.Sig)
end)

ns:Register("test", "zone rewards: what's kept of a reward, and what the game and the quest data are asked", function(t)
    local item = { equipLoc = "INVTYPE_LEGS", slots = { 7 } }
    t:eq(ZR.Record({ item = item, canUse = true, diffs = { dps = 0.1, tank = -2 } }, "X", ROLES), false, "no better: nothing for you")
    t:eq(ZR.Record({ item = item, canUse = false, diffs = { dps = 9 } }, "X", ROLES), false, "you can't wear it")
    t:eq(ZR.Record(nil, "X", ROLES), false, "not gear")
    local r = ZR.Record({ item = item, canUse = true, diffs = { dps = 3.14, tank = -2, heal = 5 } }, "X", ROLES)
    t:ok(r and r.diffs.dps == 3.1 and r.diffs.heal == nil and r.key == 7, "its gain for the specs that count, and its slot")
    local db = { GetAllIds = function() return { 10, 11, 12 } end, GetRaw = function(id) return id ~= 11 and { 1, id } or nil end }
    local found = ZR.E.fromData({ [1] = true, [12] = true }, function() end, db)
    t:eq(table.concat(found[1], ","), "10,12", "each item that says the quest gives it")
    t:eq(table.concat(found[12], ","), "12", "and only the quests asked for")
    t:eq(found[10], nil, "no others")
    t:eq((ZR.E.fromData({}, function() end, {})), nil, "a quest data that can't list its items")
    t:runs("the game's rewards of a quest nobody has", ZR.E.rewards, ZR.NOBODY)
    t:runs("does it answer about the quest asked for", ZR.E.trusted)
    t:runs("the diagnostics", ZR.Lines)
end)

ns:Register("test", "where next: herbs you gathered in a zone count as growing there; none known is said, not left out", function(t)
    local defs = { Briarthorn = { prof = "Herbalism", skill = 70 }, Copper = { prof = "Mining", skill = 1 }, Liferoot = { prof = "Herbalism", skill = 150 } }
    local out = W.WithYours("Herbalism", { { name = "Liferoot", skill = 150 } }, defs, function() return true end)
    t:eq(names(out), "Briarthorn, Liferoot", "yours beside the quest data's, each once, no ore among them")
    t:eq(#W.WithYours("Herbalism", {}, defs, function() return false end), 0, "none gathered there")
    local N, Q, SP = ns.nav, ns.quests, ns.skillPlan
    local seen = {}
    with(Q, "UiMapForArea", function() return 990001 end, function() with(N, "ZoneOf", function(m) return m end, function() with(N, "IsCity", function(z) return seen.city == z end, function()
        with(SP, "NodesHere", function() return {} end, function() with(ns.gatherSpots, "Of", function() return seen.spots or {} end, function()
            with(ns.api, "Skill", function(p) if p == "Herbalism" then return 1, 75 end end, function()
                t:eq(W._gatherFor(1), W.UnknownText("Herbalism"), "a herbalist: not known")
                seen.city = 990001
                t:eq(W._gatherFor(1), nil, "a city: nobody asks")
                seen.city, seen.spots = nil, { { map = 990001, x = 0.5, y = 0.5 } }
                local said = W._gatherFor(1)
                t:ok(said and said ~= W.UnknownText("Herbalism") and said:find("Herbalism", 1, true), "gathered there: named, " .. tostring(said))
            end)
            with(ns.api, "Skill", function() return nil end, function() t:eq(W._gatherFor(1), nil, "no gatherer: no line") end)
        end) end)
    end) end) end)
end)

ns:Register("test", "click: a zone's row in the Zones list says its upgrades; its tooltip follows Ctrl; the click still ticks it", function(t)
    local N = ns.nav
    local w = { name = "Zone", quests = 6, take = 6, later = 0, xp = 9000, min = 40, max = 43, class = 0, kinds = { take = 6 },
        ups = of({ quest(1), quest(2), quest(3) }, { [1] = { 3 }, [2] = { 4 }, [3] = { 2 } }) }
    local ticked
    with(N, "ZoneChoicesNow", function() return { { zone = 990002, name = "Zone", where = w } } end, function() with(ZR, "Look", function() return false end, function()
        with(N, "SetZoneOn", function(z, on) ticked = z == 990002 and on end, function() with(N, "ZoneTicked", function() return false end, function()
            local row
            for _, it in ipairs(N.ZoneMenuItems()) do if it.zoneRow then row = it end end
            t:ok(row and row.text:find("3 upgrades", 1, true), "the row: " .. tostring(row and row.text))
            if not row then return end
            ns.hands.stand = {}
            local short = table.concat(row.tipLines, "\n")
            ns.hands.stand = { ctrl = true }
            local long = table.concat(row.tipLines, "\n")
            ns.hands.stand = {}
            t:ok(short:find("Upgrades: Pants B", 1, true) and not short:find("to take now", 1, true), "the best ones: " .. short)
            t:ok(long:find("- Ring", 1, true) and long:find("to take now", 1, true), "all of them with Ctrl: " .. long)
            local ok, err = pcall(row.func)
            t:ok(ok and ticked == true, "a click ticks it: " .. tostring(err))
            w.ups = nil
            row.refresh(row)
            t:ok(not row.text:find("upgrade", 1, true), "drawn again: what's known by then")
        end) end)
    end) end)
    -- The mouse stays and Ctrl goes down: filled again.
    local f, filled = CreateFrame("Button", nil, UIParent), 0
    f:SetScript("OnEnter", function() filled = filled + 1 end)
    f.item = { zoneRow = true }
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    GameTooltip:AddLine("x")
    GameTooltip:Show()
    if GameTooltip:IsShown() and GameTooltip:GetOwner() == f then
        ZR.CtrlChanged()
        t:eq(filled, 1, "its tooltip is filled again")
        f.item = {}
        ZR.CtrlChanged()
        t:eq(filled, 1, "another row's isn't")
    end
    GameTooltip:Hide()
    f:Hide()
end)
