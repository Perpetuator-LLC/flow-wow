-- Self-tests for the returns counted again at every visit (Modules/Items/LettersBack.lua, 26.53.78). Same harness as
-- Modules/Tests.lua. The ledgers, posts and ladders are made up and stood in: yours aren't read or changed.

local _, ns = ...
local with = ns.tests.With
local LB, LT, L = ns.lettersBack, ns.letters, ns.ledger
local HOUR, DAY = 3600, 86400
local T0 = LB.BEFORE - 10 * DAY

local function back(at, name, qty) return { t = T0 + at, kind = "expired", src = "mail", name = name, qty = qty or 1, deposit = 40 } end
local function sale(at, name, qty, each) return { t = T0 + at, kind = "sale", src = "mail", name = name, qty = qty, bid = qty * each, cut = 1, money = qty * each - 1 } end
local function post(at, name, qty, each, more)
    local p = { t = T0 + at, id = 900001, name = name, qty = qty, each = each, dep = 40 * qty, dur = 2, hrs = 8, sold = 0, back = 0 }
    for k, v in pairs(more or {}) do p[k] = v end
    return p
end
local OLD = post(-9 * DAY, "Test Old", 1, 5, { sold = 1, out = "sold", outT = T0 - 8 * DAY })
-- fn with a ledger, posts and ladders of a test's own; nothing goes in the log.
local function stand(s, fn)
    ns.tests.WithLedger({ entries = s.entries, known = s.known }, function()
        with(ns.db, "postLog", { list = s.posts, testPairsGone = true, replayed = ns.postLog.RULES }, function()
            with(ns.db, "ladders", s.ladders or {}, function() with(ns, "Log", function() end, fn) end)
        end)
    end)
end
-- Two things that ran out at hour 8 and lay in the mailbox at three visits.
local function three()
    return { back(9 * HOUR, "Test Hide"), back(9 * HOUR, "Test Root", 5), back(11 * HOUR, "Test Hide"), back(11 * HOUR, "Test Root", 5),
        back(20 * HOUR, "Test Hide"), back(20 * HOUR, "Test Root", 5) }, { OLD, post(0, "Test Hide", 1, 700), post(0, "Test Root", 5, 260) }
end

ns:Register("test", "letters: a return counted again at every visit is taken out, one of each stays", function(t)
    local entries, posts = three()
    local drop, n, left = LB.Find(entries, posts)
    t:ok(n == 4 and left == 0 and drop[3] and drop[4] and drop[5] and drop[6], "both, at the second and the third visit: " .. n)
    local first = entries[1]
    stand({ entries = entries, posts = posts }, function()
        t:eq(LB.MendOnce(LB.BEFORE), 4, "taken out of the ledger")
        t:ok(#ns.db.ledger.entries == 2 and ns.db.ledger.entries[1] == first, "the first of each is there")
        t:ok(L.BackSince("Test Hide", "Horde") == 1 and L.BackSince("Test Root", "Horde") == 1, "giving up goes by one of each")
        local line = LT.Lines()[3]
        t:ok(line:find("taken out: 4", 1, true) and line:find("2 times 5 x Test Root", 1, true), "the diagnostics say how many of what: " .. line)
    end)
end)

ns:Register("test", "letters: what truly came back twice stays twice", function(t)
    -- Put up again after the first visit: the second letters are its own.
    local entries, posts = three()
    posts[#posts + 1], posts[#posts + 2] = post(10 * HOUR, "Test Hide", 1, 690), post(10 * HOUR, "Test Root", 5, 250)
    local drop, n, left = LB.Find(entries, posts)
    t:ok(n == 2 and drop[3] and drop[4] and not drop[5] and not drop[6], "up again at hour 10: back at the third visit for real, not at the second")
    t:eq(left, 2, "and the two are said to be left")
    -- Up again before each visit: all real.
    posts[#posts + 1], posts[#posts + 2] = post(2 * HOUR, "Test Hide", 1, 690), post(2 * HOUR, "Test Root", 5, 250)
    t:eq(select(2, LB.Find(entries, posts)), 0, "one that ran out between each two visits: all stay")
    -- How long it was up isn't known: anything from the shortest to the longest.
    local e2, p2 = three()
    p2[#p2 + 1], p2[#p2 + 2] = post(-20 * HOUR, "Test Hide", 1, 690, { dur = false, hrs = false }), post(-20 * HOUR, "Test Root", 5, 250, { dur = false, hrs = false })
    t:eq(select(2, LB.Find(e2, p2)), 0, "a post whose length isn't known may be the one: all stay")
    -- What was sold can't have come back.
    for i = #p2 - 1, #p2 do p2[i].sold = p2[i].qty end
    t:eq(select(2, LB.Find(e2, p2)), 4, "but not once it's sold")
end)

ns:Register("test", "letters: a return that can't be told from a real one is left", function(t)
    local entries, posts = three()
    t:eq(select(2, LB.Find({ entries[1], entries[3] }, posts)), 0, "one thing alone, back twice: a post Flow never saw could be it")
    t:eq(select(2, LB.Find(entries, { posts[2], posts[3] })), 0, "posts kept only since then: what else was up isn't known")
    t:eq(select(2, LB.Find(entries, {})), 0, "no posts kept")
    t:eq(select(2, LB.Find(entries, posts, T0 + 15 * HOUR)), 2, "only those from before the day it was put right")
    local far = { back(9 * HOUR, "Test Hide"), back(9 * HOUR, "Test Root", 5), back(9 * HOUR + LB.GAP + 60, "Test Hide"), back(9 * HOUR + LB.GAP + 60, "Test Root", 5) }
    t:eq(select(2, LB.Find(far, posts)), 0, "visits too far apart")
    t:eq(select(2, LB.Find({ back(9 * HOUR, "Test Hide"), back(9 * HOUR, "Test Hide"), back(9 * HOUR, "Test Root", 5) }, posts)), 0, "two alike at one visit are two letters")
end)

ns:Register("test", "letters: the posts false returns had closed are put right, only when it's known which", function(t)
    local now = LB.BEFORE
    -- As it was: an older post of each was still open, and the false letters closed it.
    local entries, posts = three()
    posts[4] = post(-5 * DAY, "Test Hide", 1, 600)
    posts[5] = post(-5 * DAY, "Test Root", 9, 110)
    local list = { posts[1], posts[4], posts[5], posts[2], posts[3] }
    for _, e in ipairs(entries) do ns.postLog.Letter(list, e) end
    local hide, root = list[2], list[3]
    t:ok(hide.out == "expired" and root.back == 9, "the older ones took the false letters")
    stand({ entries = entries, posts = list }, function()
        t:eq(LB.MendOnce(now), 4, "the four false ones go")
        t:ok(hide.out == "unknown" and hide.back == 0 and hide.backKind == nil, "closed still, its time is long up, but not as unsold: " .. tostring(hide.out))
        t:ok(root.out == "unknown" and root.back == 0, "the other too")
        t:ok(list[4].out == "expired" and list[4].back == 1 and list[5].back == 5, "the real returns stay on their own posts")
        t:ok(ns.priceLearn.Result(hide) == nil and ns.priceLearn.Result(list[4]) == 0, "learned prices count no failure that wasn't one")
        local tot = ns.postLog.Totals(list)
        t:ok(tot.unknown == 2 and tot.back == 2, "the totals say so")
        t:ok(ns.postLog.Outcome(hide):find("isn't known", 1, true) ~= nil, "and the words")
        t:eq(ns.db.ledger.falseBacks.posts, 2, "two put right, for the diagnostics")
    end)
    -- One still up opens again.
    local e2, p2 = three()
    p2[2].life = 8 * HOUR
    local late = post(12 * HOUR, "Test Hide", 1, 900, { dur = 3, hrs = 24, back = 1, backKind = "expired", out = "expired", outT = T0 + 20 * HOUR })
    p2[2].back, p2[2].backKind, p2[2].out, p2[2].outT = 1, "expired", "expired", T0 + 9 * HOUR
    p2[4] = late
    local drop = { [3] = true, [5] = true }
    local fix = LB.Posts(p2, e2, drop, T0 + 21 * HOUR)
    t:ok(#fix == 1 and fix[1].p == late and fix[1].to.out == nil and fix[1].to.back == 0, "a post still up is open again: " .. #fix)
    -- What the letters can't explain is left.
    late.outT = T0 + 19 * HOUR
    local none, _, unsure = LB.Posts(p2, e2, drop, T0 + 21 * HOUR)
    t:ok(#none == 0 and unsure == 1, "posts that don't stand as the letters would leave them: not touched")
end)

ns:Register("test", "letters: a sale after the false returns stays on its post", function(t)
    local entries, posts = three()
    entries[7] = sale(30 * HOUR, "Test Root", 2, 300)
    posts[4] = post(21 * HOUR, "Test Root", 2, 300)
    for _, e in ipairs(entries) do ns.postLog.Letter(posts, e) end
    local changed = LB.Posts(posts, entries, (LB.Find(entries, posts)), LB.BEFORE)
    t:ok(posts[4].out == "sold" and #changed == 0, "sold, and nothing of it changes")
end)

ns:Register("test", "letters: a ladder's rung closed by a false return is out again", function(t)
    local entries, posts = three()
    local function rung(at) return { p = 700, t = T0, out = "expired", backT = T0 + at } end
    local l = { name = "Test Hide", at = T0, rungs = { rung(9 * HOUR), rung(11 * HOUR), rung(20 * HOUR), { p = 800, t = T0, out = "sold", soldT = T0 + 11 * HOUR } } }
    local other = { name = "Test Leather", at = T0, rungs = { rung(11 * HOUR) } }
    stand({ entries = entries, posts = posts, ladders = { [1] = l, [2] = other } }, function()
        LB.MendOnce(LB.BEFORE)
        t:ok(l.rungs[1].out == "expired" and l.rungs[2].out == nil and l.rungs[2].backT == nil and l.rungs[3].out == nil, "the true one stays back, two are out")
        t:ok(l.rungs[4].out == "sold" and other.rungs[1].out == "expired", "a sale and another item's rung are left")
        t:eq(ns.db.ledger.falseBacks.rungs, 2, "counted for the diagnostics")
    end)
end)

ns:Register("test", "letters: the false returns are looked for once, whoever you are", function(t)
    local entries, posts = three()
    stand({ entries = entries, posts = posts }, function()
        t:eq(LB.MendOnce(LB.BEFORE), 4, "the first login")
        for _, e in ipairs((three())) do table.insert(ns.db.ledger.entries, e) end
        t:eq(LB.MendOnce(LB.BEFORE), 0, "not at the next")
    end)
    stand({ posts = {} }, function() t:eq(LB.MendOnce(), 0, "no ledger yet") end)
    stand({ entries = { sale(0, "Test Hide", 1, 700) }, posts = posts }, function()
        t:eq(LB.MendOnce(), 0, "none to find")
        t:ok(ns.db.ledger.falseBacks.n == 0 and #ns.db.ledger.entries == 1, "said so, and nothing goes")
        t:ok(LT.Lines()[3]:find("taken out: 0", 1, true) ~= nil, "in the diagnostics too")
    end)
    -- Letters counted since 26.53.77 are right: only what's older is looked at.
    local e2, p2 = three()
    for _, e in ipairs(e2) do e.t = e.t + 11 * DAY end
    for i = 2, #p2 do p2[i].t = p2[i].t + 11 * DAY end
    stand({ entries = e2, posts = p2, known = {} }, function() t:eq(LB.MendOnce(), 0, "counted by the new way: left") end)
end)
