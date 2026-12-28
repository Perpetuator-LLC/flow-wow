-------------------------------------------------------------------------------
-- Self-tests for quest things that drop rarely from nearly every mob around (Modules/Nav/RareDrops.lua, 26.53.5):
-- one step on the way, one step to buy them, three "on the way" rows in the Flow Tracker, and what Flow Seller keeps
-- and buys back. "Should the Green Hills pages be one route step instead of a dozen?" "Yes, one step."
-- Same harness as Modules/Tests.lua. The numbers are the shape of what the drop table says, not its content.
-------------------------------------------------------------------------------

local _, ns = ...
local RD = ns.rareDrops
local with = ns.tests.With

-- n mobs at `body`, the first of them at the rates in `top`.
local function rates(n, body, top)
    local r = {}
    for i = 1, n do r[i] = top and top[i] or body end
    return r
end
local function mobs(n, body, top)
    local out = {}
    for i, v in ipairs(rates(n, body, top)) do out[i] = { id = i, name = "Mob " .. i, rate = v } end
    return out
end
local CHAPTERS = { { 339, "Chapter I", { 1, 4, 6, 8 } }, { 340, "Chapter II", { 10, 11, 14, 16 } },
    { 341, "Chapter III", { 18, 20, 21, 24 } }, { 342, "Chapter IV", { 25, 26, 27 } } }
local ITEM = 987600000   -- (made up: no saved data of yours is touched)
local function page(quest, title, i, n, more)
    local g = { key = quest .. ":" .. i, kind = "collect", title = title, level = 38, item = ITEM + n, left = 1, area = true,
        target = "Green Hills of Stranglethorn - Page " .. n, npcs = { "Bookie Herod" }, droppers = mobs(100, 1),
        points = {}, text = "Kill Bookie Herod, Murkgill Oracle or others for Green Hills of Stranglethorn - Page " .. n }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
-- The four chapters' pages and hand-ins, and a kill beside them.
local function chapters()
    local list = { { key = "7:1", kind = "kill", text = "Kill Jungle Trolls 0/8", points = {} } }
    for _, c in ipairs(CHAPTERS) do
        local deps = {}
        for i, n in ipairs(c[3]) do list[#list + 1] = page(c[1], c[2], i, n); deps[i] = c[1] .. ":" .. i end
        list[#list + 1] = { key = c[1] .. ":done", kind = "turnin", title = c[2], text = "Barnil: turn in " .. c[2], points = {}, deps = deps }
    end
    return list
end
local function byKey(list) local o = {}; for _, g in ipairs(list) do o[g.key] = g end return o end
local function no() return false end
local function opts(more)
    local o = { hidden = {}, own = no, first = no, gone = function() end, tally = function() end, chain = function() return "green hills" end }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
end

ns:Register("test", "rare drops: which things: rarely, from more than twenty kinds of mob, and none that drops it well", function(t)
    t:ok(RD.Rare(rates(100, 0.9, { 50, 3, 2, 1.4, 1.4, 1.4, 1.4, 1.4, 1.4, 1.4, 1.4 })), "a page: one mob \"at 50%\" is a few kills counted")
    t:ok(RD.Rare(rates(27, 1.2, { 12 })), "a pendant from 27 kinds, one well")
    t:ok(RD.Rare(rates(90, 0.3)), "rarer still, no good one")
    t:ok(not RD.Rare(rates(90, 0.1, { 40, 35, 30, 22 })), "wolf meat from four wolves: go to the wolves")
    t:ok(not RD.Rare(rates(90, 0.1, { 30 })), "nearly never elsewhere, one good place: go there")
    t:ok(not RD.Rare(rates(90, 3)), "3 in 100 everywhere: worth a walk")
    t:ok(not RD.Rare(rates(20, 1)), "twenty kinds: a few camps")
    t:ok(not RD.Rare({}), "nothing known: never guessed")
    t:ok(not RD.Rare({ false, false, false }), "nor with the chances missing")
    local rare = function() return true, 1 end
    t:ok(RD.Is(page(339, "Chapter I", 1, 1), rare), "one of them")
    t:ok(not RD.Is(page(339, "Chapter I", 1, 1, { inWorld = true }), rare), "picked up in the world too: go there")
    t:ok(not RD.Is(page(339, "Chapter I", 1, 1, { dungeonStep = true }), rare), "a dungeon's")
    t:ok(not RD.Is(page(339, "Chapter I", 1, 1, { blockedBy = "in your mail" }), rare), "in your mail: its own step")
    t:ok(RD.Is(page(339, "Chapter I", 1, 1, { blockedBy = "too hard yet", heldAt = 41, heldWhy = "level" }), rare), "held for its level: it drops from what you fight anyway")
    t:ok(not RD.Is(page(339, "Chapter I", 1, 1), rare, function() return { looted = 80, got = 6 } end), "your own looting says it drops: a place to go")
    t:ok(RD.Is(page(339, "Chapter I", 1, 1), rare, function() return { looted = 20, got = 6 } end), "twenty corpses say little")
end)

-- As the first save on 26.53.5 had it: at login the quest data has its quests seconds before its drop chances.
ns:Register("test", "rare drops: a look before the chances are in doesn't count for the session", function(t)
    local store, seen = {}, {}
    local early = page(339, "Chapter I", 1, 1, { droppers = mobs(98, false) })
    for _, m in ipairs(early.droppers) do m.rate = nil end
    local rare, _, words, enough = RD._judge(early, store, seen)
    t:ok(not rare and not enough, "none known yet: not guessed")
    t:ok(words:find("0 of 98", 1, true) ~= nil, "and it says so: " .. words)
    local late = page(339, "Chapter I", 1, 1, { droppers = mobs(98, 0.9, { 50, 2.1, 1.6 }) })
    t:eq((RD._judge(late, store, seen)), true, "they came in: judged again, rare")
    t:eq((RD._judge(late, store, seen)), true, "and it stays")
    local wolf = page(1, "Wolves", 1, 3, { droppers = mobs(90, 0.1, { 40, 35, 30, 22 }) })
    local r2, _, _, e2 = RD._judge(wolf, store, seen)
    t:ok(not r2 and e2, "a thing that drops well: no, with its chances known")
    -- At the next login: as last time until they're in, then by what they say.
    seen[late.item] = 0.9
    local r3, chance = RD._judge(early, {}, seen)
    t:ok(r3 == true and chance == 0.9, "rare last time: one step from the first plan on")
    local other = page(339, "Chapter I", 1, 1, { droppers = mobs(98, 5) })
    t:eq((RD._judge(other, {}, seen)), false, "the chances in say otherwise: they count")
    -- The whole fold, before and after.
    local early15, late15 = chapters(), chapters()
    for _, g in ipairs(early15) do for _, m in ipairs(g.droppers or {}) do m.rate = nil end end
    local st = {}
    local o = opts({ judge = function(g) return RD._judge(g, st, {}) end })
    local _, made, loose = RD.Fold(early15, o)
    t:ok(#made == 0 and #loose == 15, "before: fifteen steps, each with its reason")
    _, made, loose = RD.Fold(late15, o)
    t:ok(#made == 1 and #loose == 0, "after: one")
    -- And the route is gathered again when the quest data is ready.
    with(RD, "waiting", nil, function()
        local asked, went = nil, 0
        local api = { isReady = false, RegisterOnReady = function(fn) asked = fn end }
        t:ok(RD.WhenReady(api, function() went = went + 1 end), "it asks to be told")
        t:ok(not RD.WhenReady(api, function() end), "once")
        if asked then asked() end
        t:eq(went, 1, "and then the route is gathered")
    end)
    with(RD, "waiting", nil, function()
        t:ok(not RD.WhenReady({ isReady = true, RegisterOnReady = function() end }, function() end), "ready already: nothing to wait for")
        t:ok(not RD.WhenReady(nil, function() end), "no quest data: nothing")
    end)
end)

ns:Register("test", "rare drops: one that stays its own step says why, and isn't bought for more than its quest gives", function(t)
    local function unknown(g) g.droppers = mobs(100, 1); for _, m in ipairs(g.droppers) do m.rate = nil end return g end
    local st = {}
    local function judge(g) return RD._judge(g, st, {}) end
    local function why(g, tallied) local _, _, w = RD.Is(g, judge, function() return tallied end) return w end
    t:eq(why(unknown(page(1, "Q", 1, 1))), "too few of its chances are known", "chances missing")
    t:eq(why(page(1, "Q", 1, 2, { inWorld = true })), "picked up in the world too", "in the world")
    t:eq(why(page(1, "Q", 1, 2, { dungeonStep = true })), "a dungeon's", "a dungeon's")
    t:eq(why(page(1, "Q", 1, 2, { blockedBy = "x", blockedShort = "in your bank" })), "held back for something else", "held")
    t:eq(why(page(1, "Q", 1, 2), { looted = 80, got = 6 }), "your own looting says it drops", "your looting")
    t:eq(why(page(1, "Q", 1, 2, { droppers = mobs(5, 1) })), nil, "a few kinds of mob: never a question, no line")
    -- Unknown chances, so single steps; two buying steps, one cheap and one dear, as pages 10 and 6 were (4s and 60s).
    local wolf = page(9, "Wolves", 1, 30, { droppers = mobs(90, 0.1, { 40, 35, 30, 22 }) })
    local list = { unknown(page(340, "Chapter II", 1, 10)), unknown(page(339, "Chapter I", 3, 6)), wolf }
    for _, g in ipairs({ list[1], list[2], wolf }) do
        g.details = {}
        list[#list + 1] = { key = "qbuy:" .. g.key, kind = "buy", item = g.item, qty = 1, title = g.title, points = {}, cost = g == list[1] and 400 or 6000 }
    end
    with(RD, "_pay", function() return 5000 end, function() with(RD, "_toSave", function() return nil end, function()
    with(RD, "Budget", function() return 100000 end, function()
        local gone = {}
        local out, made, loose = RD.Fold(list, opts({ judge = judge, gone = function(l) for _, g in ipairs(l) do gone[g.key] = true end end }))
        local by = byKey(out)
        t:ok(#made == 0 and #loose == 3 and by["340:1"] and by["339:3"], "no group")
        t:ok(by["qbuy:340:1"] ~= nil, "4s for a quest that gives 50s: still offered")
        t:eq(by["qbuy:339:3"], nil, "60s: not")
        t:ok(gone["qbuy:339:3"], "and not listed as cut from the route")
        t:eq(by["339:3"].details[1], RD.DEAR_LINE, "its card says so")
        t:ok(by["qbuy:9:1"] ~= nil, "what drops well somewhere is bought as any quest's materials are")
        RD.Fold(list, opts({ judge = judge }))
        t:eq(#by["339:3"].details, 1, "once")
        t:ok(byKey((RD.Fold(list, opts({ judge = judge, own = function(k) return k == "qbuy:339:3" end }))))["qbuy:339:3"], "put first by you: your call")
        local lines = table.concat(RD.WhyLines(loose), "\n")
        t:ok(lines:find("2 on their own", 1, true) and lines:find("0 of 100", 1, true) and lines:find("340:1, 339:3", 1, true) and lines:find("1 not to be bought", 1, true),
            "the diagnostics: " .. lines)
    end) end) end)
    with(RD, "Budget", function() return 300 end, function() with(RD, "_pay", function() return nil end, function()
        t:eq(byKey((RD.Fold(list, opts({ judge = judge }))))["qbuy:340:1"], nil, "more than you can spare: not even the cheap one")
    end) end)
    t:runs("the section now", RD.DiagLines)
    with(RD, "failed", nil, function() with(ns.problems, "Caught", function() end, function()
        RD.Failed("Modules/Nav/RareDrops.lua:1: x")
        t:ok(table.concat(RD.DiagLines(), "\n"):find("FAILED", 1, true) ~= nil, "a failure is said there too")
    end) end)
end)

ns:Register("test", "rare drops: fifteen pages are one step on the way, and a chapter waits for its own pages", function(t)
    local gone = {}
    local list, made = RD.Fold(chapters(), opts({ gone = function(l) for _, g in ipairs(l) do gone[g.key] = true end end }))
    local by = byKey(list)
    t:eq(#made, 1, "one step")
    local g = made[1]
    t:eq(#list, 6, "the kill, four hand-ins and the pages")
    t:eq(g.title, "Green Hills pages", "named by what you get")
    t:eq(g.text, "Green Hills pages: 15 to get", "and how many")
    t:ok(g.along and not g.area and #g.points == 0 and not g.npcs, "on the way: no place, no mob, nothing on the map")
    t:eq(#g.parts, 15, "with the pages in it")
    t:ok(gone["339:1"] and gone["342:3"], "and they aren't listed as cut from the route")
    t:ok(by["339:done"].blockedBy:find(RD.WAITS, 1, true) == 1 and by["339:done"].blockedBy:find("4 to get", 1, true) ~= nil, "Chapter I waits: " .. tostring(by["339:done"].blockedBy))
    t:eq(by["342:done"].blockedShort, "3 pages to get", "in a few words")
    t:ok(not by["7:1"].blockedBy, "the kill is as it was")
    local card = table.concat(g.details, "\n")
    t:ok(card:find("Chapter I [38]: pages 1, 4, 6, 8", 1, true) ~= nil, "its card lists them by chapter: " .. card)
    t:ok(card:find("Chapter IV [38]: pages 25, 26, 27", 1, true) ~= nil and card:find("1 in", 1, true) ~= nil, "each, and the chance of any")
    -- One chapter complete: its hand-in is a step as ever.
    local some = {}
    for _, x in ipairs(chapters()) do
        if not x.key:find("^339:%d") then some[#some + 1] = x end
        if x.key == "339:done" then x.deps = {} end
    end
    list, made = RD.Fold(some, opts())
    t:eq(made[1].left, 11, "eleven left")
    t:eq(byKey(list)["339:done"].blockedBy, nil, "Chapter I can be handed in")
end)

ns:Register("test", "rare drops: a page put first or hidden by itself stays its own step, the group goes as one", function(t)
    local list, made = RD.Fold(chapters(), opts({ hidden = { ["339:1"] = true }, own = function(k) return k == "340:1" end }))
    local by = byKey(list)
    t:ok(by["339:1"] and by["340:1"], "those two are steps still")
    t:eq(made[1].left, 13, "the others are the group")
    local key = made[1].key
    local pts = { { map = 1434, x = 0.5, y = 0.5 } }
    local all = chapters()
    all[2].points = pts
    made = select(2, RD.Fold(all, opts({ first = function(k) return k == key end })))
    t:eq(#made, 1, "put first: one step still")
    t:ok(not made[1].along and made[1].points == pts and made[1].area, "and now it's one to walk to")
    -- Before the fold it lasts through a custom route's and a pick's cuts as the pages in it.
    all = chapters()
    RD.Tag(all, true)
    t:eq(all[2].inGroup, key, "each page says where it goes")
    t:eq(#ns.focus.FilterBy(all, {}, { [key] = true }), 15, "a custom route of the pages keeps the pages")
    local n = 0
    for _ in pairs(ns.picks.StepsOf({ key = key }, all)) do n = n + 1 end
    t:eq(n, 15, "and putting them first does")
    -- A friend's stay apart from yours.
    local two = { page(339, "Chapter I", 1, 1), page(339, "Chapter I", 2, 4, { key = "party:Bob:339:2", helping = "Bob" }) }
    list, made = RD.Fold(two, opts())
    t:eq(#made, 2, "Bob's are a step of their own")
    t:eq(#list, 2, "and nothing else")
    t:ok(made[1].key ~= made[2].key, "each by its own key")
    -- One thing alone is one too, by its own name.
    list, made = RD.Fold({ page(1, "The Lost Pendant", 1, 2, { target = "Troll's Pendant" }) }, opts())
    t:eq(made[1].text, "Troll's Pendant: 1 to get", "one thing alone")
    t:eq(#list, 1, "in its place")
    -- And what drops well stays as it is.
    list, made = RD.Fold({ page(1, "Wolves", 1, 3, { droppers = mobs(90, 0.1, { 40, 35, 30, 22 }), item = ITEM + 99 }) }, opts())
    t:ok(#made == 0 and list[1].key == "1:1" and list[1].npcs ~= nil, "wolf meat is led to as before")
end)

ns:Register("test", "rare drops: what's cheap against its quests is bought, the rest stays on the way", function(t)
    local things = {}
    for i = 1, 4 do things[i] = { key = "a" .. i, quest = 1, n = 1, price = i * 100 } end
    things[5] = { key = "b1", quest = 2, n = 1, price = 5000 }
    local function pay(q) return q == 1 and 700 or 6000 end
    local take, cost, dear = RD.Shop(things, pay)
    t:ok(take.a1 and take.a2 and take.a3 and not take.a4 and take.b1, "the cheapest first, while the quest pays for them")
    t:eq(cost, 5600, "what they cost"); t:eq(dear, 1, "one too dear")
    take, cost = RD.Shop(things, pay, 650)
    t:ok(take.a3 and not take.b1 and cost == 600, "never past what may go on them")
    take = RD.Shop(things, function() return nil end, 10000)
    t:ok(take.a4 and take.b1, "a quest whose pay isn't known: only the budget")
    t:eq(RD.Budget(500000, 300000), 30000, "saving for riding, 30g short: a tenth of that at most")
    t:eq(RD.Budget(10000, 300000), 10000, "never more than you have")
    t:eq(RD.Budget(40000, nil), 10000, "not saving: a quarter of your money")
    local own, booty = { house = "own", n = 15, cost = 6000 }, { house = "neutral", n = 15, cost = 9000 }
    t:eq(RD.House({ own, booty }).house, "own", "the cheaper house")
    own.n = 3
    t:eq(RD.House({ own, booty }).house, "neutral", "the one that has them")
    t:eq(RD.House({ { house = "own", n = 0, cost = 0 } }), nil, "none: no step")
end)

ns:Register("test", "rare drops: buying them is one step, at the house whose prices they are, and Flow Auctions lists each", function(t)
    local AH, BS = ns.auction, ns.buySteps
    local list = chapters()
    local home, booty = { map = 1454, x = 0.5, y = 0.6 }, { map = 1434, x = 0.27, y = 0.77 }
    for _, g in ipairs(chapters()) do
        if g.item then
            list[#list + 1] = { key = "qbuy:" .. g.key, provider = "questbuy", kind = "buy", item = g.item, qty = 1, questLeft = 1, title = g.title,
                points = { home, booty }, cost = 400, optional = true }
        end
    end
    local prices = {}   -- [neutral] = copper
    with(AH, "house", nil, function() with(AH, "PriceAt", function(_, id, neutral)
        if id == ITEM + 27 then return nil end   -- (not listed)
        return prices[neutral or false]
    end, function()
    with(RD, "_pay", function() return 5000 end, function() with(RD, "_toSave", function() return nil end, function()
    with(RD, "Budget", function() return 100000 end, function()
        prices[false], prices[true] = 400, nil
        local out = byKey((RD.Fold(list, opts())))
        local buy = out["qbuy:rare:green hills of stranglethorn"]
        if not buy then for k, g in pairs(out) do if g.rareBuy then buy = g; t:ok(k:find("^qbuy:rare:"), "its key: " .. k) end end end
        t:ok(buy ~= nil, "one step to buy them")
        if not buy then return end
        t:ok(buy.text:find("Buy 14 Green Hills pages at the auction house", 1, true) == 1, buy.text)
        t:eq(buy.cost, 5600, "for all of them"); t:eq(#buy.parts, 14, "the one not listed stays on the way")
        t:ok(#buy.points == 1 and buy.points[1] == home, "your own side's prices: at its auctioneer, not Booty Bay's")
        t:ok(not out["qbuy:339:1"], "none a page")
        t:eq(BS.LooksBought(buy), false, "not a problem to note")
        with(BS, "FieldOf", BS.FieldOf, function() t:ok(BS.FieldOf(buy.parts[1]) ~= nil, "each says what it buys") end)
        t:runs("the lines under it", BS.NoteLines, buy)
        -- Booty Bay's own prices: there.
        prices[false], prices[true] = nil, 500
        for _, g in pairs(byKey((RD.Fold(list, opts())))) do if g.rareBuy then buy = g end end
        t:ok(#buy.points == 1 and buy.points[1] == booty and buy.cost == 7000, "a neutral house's prices: at that house")
        -- Too dear: no step, and the card says why.
        prices[true] = 90000
        local res, made = RD.Fold(list, opts())
        for _, g in ipairs(res) do t:ok(not g.rareBuy and not g.key:find("^qbuy:"), "too dear: nothing to buy, " .. g.key) end
        t:ok(table.concat(made[1].details, "\n"):find("cost too much", 1, true) ~= nil, "and its card says so")
        -- Hidden: neither.
        prices[true] = 500
        for _, g in ipairs((RD.Fold(list, opts({ hidden = { [made[1].key] = true } })))) do t:ok(not g.rareBuy, "hidden: not bought either") end
    end) end) end) end) end)
end)

ns:Register("test", "rare drops: pages in your mail are one trip to the mailbox", function(t)
    local BS, W = ns.buySteps, ns.questHeld.WORDS
    local names = { [ITEM + 1] = "Green Hills of Stranglethorn - Page 1", [ITEM + 4] = "Green Hills of Stranglethorn - Page 4", [ITEM + 50] = "Bear Claw" }
    with(BS, "NameOf", function(id) return names[id] or "?" end, function()
        local list = { { key = "mail:" .. (ITEM + 1), item = ITEM + 1, mailN = 1, title = "Chapter I", points = {}, text = "a" },
            { key = "mail:" .. (ITEM + 4), item = ITEM + 4, mailN = 1, title = "Chapter I", points = {}, text = "b" },
            { key = "mail:" .. (ITEM + 50), item = ITEM + 50, mailN = 3, title = "Bears", points = {}, text = "c" },
            page(339, "Chapter I", 1, 1, { blockedBy = "in your mail", blockedShort = W.mail }),
            page(339, "Chapter I", 2, 4, { blockedBy = "in your mail", blockedShort = W.mail }),
            { key = "339:done", kind = "turnin", points = {}, deps = { "339:1", "339:2" } } }
        local out = byKey(RD.FoldMail(list))
        local n = 0
        for k in pairs(out) do if k:find("^mail:") then n = n + 1 end end
        t:eq(n, 2, "the pages, and the claws")
        t:ok(out["mail:" .. (ITEM + 50)] ~= nil, "the claws as they were")
        t:ok(not out["339:1"] and out["339:done"].blockedShort == W.mail, "the pages' own rows go, the hand-in says where they are")
    end)
end)

ns:Register("test", "rare drops: the tracker lists three things on the way, the rest behind one row", function(t)
    local RT = ns.routeTracker
    local function plan(steps, ways)
        local p = {}
        for i = 1, steps do p[#p + 1] = { goal = { key = "s" .. i } } end
        for i = 1, ways do p[#p + 1] = { goal = { key = "w" .. i, item = 1, target = "Thing " .. i, left = 2, text = "x", points = {} }, along = {} } end
        return p
    end
    local function say(rows)
        local o = {}
        for i, r in ipairs(rows) do o[i] = r.i and tostring(r.i) or r.goal and r.goal.key or r.more and ("+" .. r.more) or "-" end
        return table.concat(o, " ")
    end
    local group = { key = "rare:x", rare = true, along = true, title = "Green Hills pages", left = 15 }
    local rows = RT.Rows(plan(4, 1), { 1, 2 }, 2, { group })
    t:eq(say(rows), "1 2 5 rare:x", "your steps first, then what's done on the way")
    rows = RT.Rows(plan(4, 9), { 1, 2, 3, 4 }, 4, { group })
    t:eq(say(rows), "1 2 3 4 5 6 7 +7", "three of ten, and one row for the others")
    rows = RT.Rows(plan(10, 9), { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, 10, { group })
    t:eq(say(rows), "1 2 3 4 5 6 7 8 9 +10", "a full tracker: your steps keep their place")
    rows = RT.Rows(plan(4, 9), { 1, 2, 3, 4 }, 4, { group }, true)
    t:ok(#rows <= 10 and rows[1].i == 1 and rows[#rows].fewer, "opened: they're listed, your next step is still first: " .. say(rows))
    rows = RT.Rows(plan(3, 0), { 1, 2, 3 }, 3, {})
    t:eq(say(rows), "1 2 3", "none: as it was")
    local _, n = RT.Rows(plan(2, 1), { 1, 2 }, 6, {})
    t:eq(n, 7, "room left for the locked ones")
end)

ns:Register("test", "click: \"and 4 more on the way\" opens them, and the pages' row has no eye", function(t)
    local RT, E = ns.routeTracker, ns.lookEye
    local goals = {}
    for i = 1, 4 do goals[i] = { key = "9:" .. i, item = 1, target = "Surgical Spidersilk", text = "Kill Plains Creeper", left = 7, points = {}, npcs = { "Plains Creeper" } } end
    goals[4] = { key = "rare:x", rare = true, title = "Green Hills pages", left = 15 }
    local e = RT.WayEntry({ more = 4, goals = goals })
    t:ok(e.text:find("and 4 more on the way", 1, true) ~= nil, e.text)
    local tip = table.concat(e.tip, "\n")
    t:ok(tip:find("Green Hills pages, 15 to get", 1, true) and tip:find("Surgical Spidersilk", 1, true) and not tip:find("Plains Creeper", 1, true), "pointing at it says what they are: " .. tip)
    with(RT, "waysOpen", false, function() with(RT, "Refresh", function() end, function()
        t:ok(RT.ClickEntry({ entry = e }, "LeftButton"), "a click works")
        t:eq(RT.waysOpen, true, "and opens them")
        t:ok(RT.ClickEntry({ entry = RT.WayEntry({ fewer = true }) }, "LeftButton"), "so does the row that closes them")
        t:eq(RT.waysOpen, false, "closed again")
    end) end)
    local _, made = RD.Fold(chapters(), opts())
    t:eq(E.RowSpecs(made[1]), nil, "no eye: whatever you fight will do")
    local row = ns.nav:FormatStop(0, made[1])
    t:ok(row:find("On the way: Green Hills pages, 15 to get", 1, true) ~= nil and not row:find("Bookie", 1, true), "its row: " .. row)
    t:runs("its tooltip", function() ns.nav:FillTooltip(GameTooltip, made[1]); GameTooltip:Hide() end)
end)

ns:Register("test", "rare drops: whoever looks a step up by its quest or item finds those in the group", function(t)
    local list, made = RD.Fold(chapters(), opts())
    local all = byKey(RD.With(list))
    t:ok(all["339:1"] and all["342:3"] and all["7:1"], "the pages are found in the route's list")
    t:ok(byKey(RD.With({}, made))["339:1"], "and in what's got on the way")
    local none = { { key = "1:1" } }
    t:ok(RD.With(none) == none, "no group: the list itself")
    local rows = ns.dropTip.StepsFor(RD.With(list), "Bookie Herod")
    t:eq(#rows, 15, "a mob's tooltip still knows them")
    local word, why = ns.questReview.Verdict({ inLog = true, steps = 4, rare = "on the way: " .. made[1].text })
    t:eq(word, "now", "Flow Quest Log: something to do now")
    t:ok(why:find("15 to get", 1, true) ~= nil, why)
end)

ns:Register("test", "leftovers: pages for chapters you can take now aren't sold, far quests' things still are", function(t)
    local L = ns.leftovers
    -- As they stood at 23:56: 338 there to be taken, 341 and 342 offered only while it's in your log.
    local why = { [338] = {}, [341] = { "parent", 338 }, [342] = { "parent", 338 }, [500] = { "high", 55 }, [501] = { "needs", 502 }, [502] = {}, [600] = { "parent", 601 }, [601] = { "parent", 600 } }
    local here = { [338] = true, [341] = true, [342] = true, [500] = true }
    local o = { log = no, route = no, why = function(id) return unpack(why[id]) end, near = function(id) return here[id] or false end }
    t:eq(L.Reach(342, o), true, "Page 25, for Chapter IV: 338 is here to take")
    t:eq(L.Reach(341, o), true, "Page 18, for Chapter III")
    t:eq(L.Reach(338, o), true, "and what goes into 338 itself")
    t:eq(L.Reach(500, o), false, "a quest for level 55: not yet")
    t:eq(L.Reach(501, o), false, "one in a far zone")
    t:eq(L.Reach(600, o), false, "a circle in the data ends")
    here = {}
    t:eq(L.Reach(342, o), false, "you're elsewhere, and picked another zone")
    o.route = function(id) return id == 338 end
    t:eq(L.Reach(342, o), true, "unless 338 is on your route")
    o.route, o.log = no, function(id) return id == 338 end
    t:eq(L.Reach(342, o), true, "or in your log")
    local opt = { letGo = true }
    local what = L.Advice({ { name = "Chapter IV", level = 40, onRoute = true } }, 375, 40, opt)
    t:eq(what, "keep", "so Page 25 is kept")
    what = L.Advice({ { name = "Chapter IV", level = 40, onRoute = false } }, 375, 40, opt)
    t:eq(what, "sell", "and sold where none of that holds")
end)

ns:Register("test", "click: Flow Seller buys back what it sold and a quest asks for now", function(t)
    local V, L = ns.vendor, {}
    local function link(id) return "|cffffffff|Hitem:" .. id .. "::::|h[Page]|h|r" end
    local p18, p25, junk = ITEM + 18, ITEM + 25, ITEM + 70
    local tab = { { link = link(junk), id = junk, n = 1, price = 5 }, { link = link(p18), id = p18, n = 1, price = 375 }, { link = link(p25), id = p25, n = 1, price = 375 } }
    local sales = { { id = p18, why = "off your route" }, { id = p25, why = "off your route" }, { id = junk, why = "junk" } }
    local miss = { [p18] = 1, [p25] = 1 }
    local function missing(id) return miss[id] or 0 end
    local function ids(l) local o = {}; for i, e in ipairs(l) do o[i] = e.id - ITEM end return table.concat(o, " ") end
    t:eq(ids(V.WantBack(tab, sales, missing, 10000)), "25 18", "both pages, the last place first")
    t:eq(ids(V.WantBack(tab, sales, missing, 400)), "25", "as far as your money goes")
    sales[1].back = true
    t:eq(ids(V.WantBack(tab, sales, missing, 10000)), "25", "not one bought back already")
    sales[2].why = nil
    t:eq(ids(V.WantBack(tab, sales, missing, 10000)), "", "nor one you sold yourself")
    miss = {}
    t:eq(ids(V.WantBack(tab, { { id = p18, why = "x" } }, missing, 10000)), "", "nor one no quest asks for")
    with(ns.nav, "alongGoals", { { key = "rare:x", rare = true, parts = { page(341, "Chapter III", 1, 18) } } }, function()
        t:eq(V.QuestMissing()[p18], 1, "a page in the group counts as missing")
    end)
    local done = 0
    V.BuyBack(L, function() return true end, function() done = done + 1 end)
    t:eq(done, 1, "nothing to take: on to selling at once")
    V.BuyBack({ tab[2] }, no, function() done = done + 1 end)
    t:eq(done, 2, "the vendor closed: over")
end)
