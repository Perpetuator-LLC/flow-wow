-- Self-tests for counting each auction letter once (Modules/Items/Letters.lua, 26.53.77). Same harness as Modules/Tests.lua.
-- The letters are made up and handed in: nothing here reads your mailbox or writes your ledger.

local _, ns = ...
local with = ns.tests.With
local LT, L = ns.letters, ns.ledger
local T0, DAY = 1798687743, 86400

-- A letter as LT.Read gives it. left: seconds until the game throws it away.
local function sale(now, name, qty, bid, left, who)
    return { kind = "seller", name = name, qty = qty, subject = "Auction successful: " .. name .. " (" .. qty .. ")", bid = bid, deposit = 9, cut = 4,
        money = bid + 5, who = who or false, ends = left and now + left or nil }
end
local function back(now, name, left)
    return { kind = "expired", name = name, qty = 1, subject = "Auction expired: " .. name, bid = 0, deposit = 0, cut = 0, ends = now + left }
end
-- A ledger of a test's own. fn(look, entries): look(at, letters, early) -> how many new
local function mailbox(fn)
    ns.tests.WithLedger({}, function()
        with(ns, "Log", function() end, function()
            fn(function(at, letters, early) return L.ScanInbox(early, letters, T0 + at) end, function() return ns.db.ledger.entries or {} end)
        end)
    end)
end

ns:Register("test", "letters: a sale read again with its buyer's name is the same sale", function(t)
    mailbox(function(look, entries)
        t:eq(look(0, { sale(T0, "Test Scroll", 1, 83, 29.5 * DAY), sale(T0, "Test Meat", 11, 7337, 29.4 * DAY) }), 2, "two letters, their buyers not said yet")
        t:eq(look(5, { sale(T0 + 5, "Test Meat", 11, 7337, 29.4 * DAY - 5, true), sale(T0 + 5, "Test Scroll", 1, 83, 29.5 * DAY - 5, true) }), 0,
            "five seconds later, the buyers there and the order another: nothing new")
        t:eq(#entries(), 2, "each stands once")
        t:eq(ns.db.ledger.lateNames, 2, "and the diagnostics count the names that came late")
        t:ok(entries()[1].kind == "sale" and entries()[1].money == 88 and entries()[1].back == 9, "with what it paid and the deposit back")
    end)
end)

ns:Register("test", "letters: two sales alike count as two, together or one after the other", function(t)
    mailbox(function(look, entries)
        local a, b = 29.9 * DAY, 29.9 * DAY + 2
        t:eq(look(0, { sale(T0, "Test Leather", 4, 140, a), sale(T0, "Test Leather", 4, 140, b) }), 2, "both there at once: two")
        t:eq(look(3, { sale(T0 + 3, "Test Leather", 4, 140, a - 3), sale(T0 + 3, "Test Leather", 4, 140, b - 3) }), 0, "read again: the same two")
        t:eq(look(6, {}), 0, "both taken")
        t:eq(look(1800, { sale(T0 + 1800, "Test Leather", 4, 140, 29.99 * DAY) }), 1, "one more half an hour later, alike in everything: a third")
        -- One still lies there when the next comes.
        t:eq(look(5400, { sale(T0 + 5400, "Test Leather", 4, 140, 29.99 * DAY), sale(T0 + 5400, "Test Leather", 4, 140, 29.99 * DAY - 3600) }), 1, "beside it: a fourth")
        t:eq(#entries(), 4, "four in all")
    end)
end)

ns:Register("test", "letters: what lies in the mailbox isn't counted again at each visit", function(t)
    mailbox(function(look, entries)
        local function there(at) return { back(T0 + at, "Test Hide", 20.3 * DAY - at), sale(T0 + at, "Test Ring", 1, 70000, 29.2 * DAY - at) } end
        t:eq(look(0, {}, true), 0, "just opened: the game's list isn't there yet")
        t:eq(look(1, there(1)), 2, "then it is: two")
        for visit = 1, 3 do
            local at = visit * 7200
            t:eq(look(at, {}, true), 0, "opened again, no list yet")
            t:eq(look(at + 1, there(at + 1)), 0, "and the same two letters: nothing new")
        end
        -- The first look can show the list from before, its days left as old as that list.
        t:eq(look(30000, { back(T0 + 30000, "Test Hide", 20.3 * DAY - 21601) }, true), 0, "an old list at the first look: known")
        t:eq(look(30001, there(30001)), 0, "and the right one after it")
        -- A list that failed for a moment, and one that stood without being counted down.
        t:eq(look(30002, {}), 0, "an error: nothing there")
        t:eq(look(30004, there(30004)), 0, "there again: still the same two")
        t:eq(look(30300, { back(T0 + 30300, "Test Hide", 20.3 * DAY - 30004), sale(T0 + 30300, "Test Ring", 1, 70000, 29.2 * DAY - 30004) }), 0, "the days left not counted down for five minutes: the same two")
        t:eq(#entries(), 2, "two in all")
    end)
end)

ns:Register("test", "letters: a game that doesn't say when a letter ends still counts each once", function(t)
    mailbox(function(look, entries)
        t:eq(look(0, { sale(T0, "Test Ore", 1, 138) }), 1, "one")
        t:eq(look(2, { sale(T0 + 2, "Test Ore", 1, 138, nil, true) }), 0, "read again")
        t:eq(look(9000, { sale(T0 + 9000, "Test Ore", 1, 138), sale(T0 + 9000, "Test Ore", 1, 138) }), 1, "two there now: one more")
        look(9001, {})
        t:eq(look(20000, { sale(T0 + 20000, "Test Ore", 1, 138) }), 1, "gone, and one there hours later: another")
        t:eq(#entries(), 3, "three in all")
    end)
end)

ns:Register("test", "letters: what the last look saw before 26.53.77 isn't counted again", function(t)
    ns.tests.WithLedger({ inbox = { ["seller|Test Hood|Somebody|500|10|25|Auction successful: Test Hood"] = 1, ["expired|Test Hide|nil|0|0|0|Auction expired: Test Hide"] = 2 } }, function()
        with(ns, "Log", function() end, function()
            local hood = { kind = "seller", name = "Test Hood", qty = 1, subject = "Auction successful: Test Hood", bid = 500, deposit = 10, cut = 25, ends = T0 + 5.5 * DAY }
            local n = L.ScanInbox(false, { hood, back(T0, "Test Hide", 3.3 * DAY), back(T0, "Test Hide", 4.3 * DAY), back(T0, "Test Hide", 5.3 * DAY) }, T0)
            t:eq(n, 1, "the sale and two of the three hides were known")
            t:ok(ns.db.ledger.inbox == nil and ns.db.ledger.known ~= nil, "kept the new way from here on")
            t:eq(L.ScanInbox(false, { hood }, T0 + 9), 0, "and known by when it ends now")
            local n2 = 0
            for _ in pairs(ns.db.ledger.known) do n2 = n2 + 1 end
            t:eq(n2, 2, "the hides are remembered though they're gone")
            L.ScanInbox(false, {}, T0 + 9 + LT.KEEP + 60)
            L.ScanInbox(false, {}, T0 + 9 + 2 * LT.KEEP + 120)
            t:ok(next(ns.db.ledger.known) == nil, "until LT.KEEP later")
        end)
    end)
end)

ns:Register("test", "letters: a sale counted twice is taken out of the ledger once, and only when it's certain", function(t)
    local function e(at, name, qty, bid, more)
        local x = { t = T0 + at, kind = "sale", src = "mail", name = name, qty = qty, bid = bid, cut = 4, money = bid + 5, back = 9, inv = 9 }
        for k, v in pairs(more or {}) do x[k] = v end
        return x
    end
    local function post(at, name, qty, each) return { t = T0 + at, name = name, qty = qty, each = each } end
    local posts = { post(-9 * DAY, "Old", 1, 5), post(-3600, "Test Scroll", 1, 83), post(-3600, "Test Meat", 11, 667), post(-3600, "Test Leather", 8, 35), post(-3600, "Test Fish", 1, 40) }
    local list = {
        e(0, "Test Scroll", 1, 83), e(0, "Test Meat", 11, 7337), e(0, "Test Leather", 4, 140), e(0, "Test Fish", 1, 40), e(0, "Test Pelt", 1, 60),
        e(5, "Test Scroll", 1, 83), e(5, "Test Meat", 11, 7337),
        e(5, "Test Leather", 4, 140),             -- (eight were up at that price: both can be real)
        e(5, "Test Fish", 1, 40, { back = 3 }),   -- (another deposit back: another sale)
        e(5, "Test Pelt", 1, 60),                 -- (no post of it is known: can't be told)
    }
    local drop, n = LT.Doubles(list, posts)
    t:ok(n == 2 and drop[6] and drop[7], "the scroll and the meat: one post each, sold twice within seconds: " .. n)
    t:eq(select(2, LT.Doubles({ e(0, "Test Scroll", 1, 83), e(0, "Test Scroll", 1, 83) }, posts)), 0, "two in one look are two letters")
    t:eq(select(2, LT.Doubles({ e(0, "Test Scroll", 1, 83), e(60, "Test Scroll", 1, 83) }, posts)), 0, "a minute apart: left alone")
    t:eq(select(2, LT.Doubles(list, { post(-3600, "Test Scroll", 1, 83) })), 0, "posts kept only since an hour before: can't be told")
    ns.tests.WithLedger({ entries = list }, function()
        with(ns.db, "postLog", { list = posts }, function() with(ns, "Log", function() end, function()
            t:eq(LT.MendOnce(), 2, "taken out of the saved ledger")
            t:ok(#ns.db.ledger.entries == 8 and ns.db.ledger.entries[1] == list[1] and ns.db.ledger.entries[6] == list[8], "the first of each stays, and all else in its order")
            table.insert(ns.db.ledger.entries, e(5, "Test Scroll", 1, 83))
            t:eq(LT.MendOnce(), 0, "once")
            t:ok(LT.Lines()[2]:find("taken out: 2", 1, true) ~= nil, "the diagnostics say how many")
        end) end)
    end)
end)

ns:Register("test", "letters: reading the mailbox leaves a letter that isn't whole yet for the next look", function(t)
    t:runs("the game's own answers, whatever they are here", LT.Read, T0)
    local r = { lo = T0 + 100, hi = T0 + 100, at = T0 }
    t:ok(LT.May(r, T0 + 130, T0 + 1) and not LT.May(r, T0 + 30, T0 + 1), "half a minute off: the same one; earlier than it ends: another")
    t:ok(LT.May(r, T0 + 600, T0 + 500) and not LT.May(r, T0 + 900, T0 + 3600), "later by what a list can stand still, no more")
    r.gone = T0 + 1
    t:ok(not LT.May(r, T0 + 600, T0 + 500) and LT.May(r, T0 + 130, T0 + 500), "one that's gone stands still no more")
    t:ok(LT.May(r, T0 + 3700, T0 + 3600, true), "a visit's first look: as old as its list")
end)
