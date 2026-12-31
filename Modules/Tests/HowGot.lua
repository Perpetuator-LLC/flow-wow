-- Self-tests for how you got each item (Modules/Items/HowGot.lua, 26.53.94). Same harness as Modules/Tests.lua. The letters, bags
-- and what's kept are made up and stood in: yours aren't read or changed.

local _, ns = ...
local with = ns.tests.With
local G = ns.howGot
local DAY = 86400
local T0 = time({ year = 2026, month = 12, day = 30, hour = 21, min = 0, sec = 0 })
local BOOTS, SILK, HAT = 900101, 900102, 900103
local WORDS = { expired = "Auction expired: %s", cancelled = "Auction cancelled: %s", won = "Auction won: %s", sold = "Auction successful: %s", outbid = "Outbid on %s" }
local function coin(c) return c .. "c" end
local function letter(sender, subject, items, more)
    local l = { sender = sender, subject = subject, cod = 0, items = {} }
    for i, it in ipairs(items) do l.items[i] = { id = it[1], name = it[2], count = it[3] or 1 } end
    for k, v in pairs(more or {}) do l[k] = v end
    return l
end
local function rows(...) return G.Rows({ ... }, WORDS) end
-- fn with an empty record of its own and bags of its own: bags = { [id] = count (stacks) or { [guid] = name } }
local function stand(bags, fn)
    local function count(id)
        local b, n = bags[id], 0
        if type(b) ~= "table" then return b or 0 end
        for _ in pairs(b) do n = n + 1 end
        return n
    end
    local keep = { "Single", "InBags", "Held", "Scan", "Boe", "expect", "tips", "proven", "open", "seen", "visit" }
    local own = {
        Single = function(id) return id ~= SILK end, InBags = count, Held = count, Boe = function(id) return id == BOOTS end, expect = {}, tips = { copy = 0, none = 0 }, proven = 0, open = 0,   -- (seen, visit: none)
        Scan = function(want)
            local out = {}
            for id, b in pairs(bags) do
                if type(b) == "table" and want(id) then out[id] = {}; for g, name in pairs(b) do out[id][g] = name end end
            end
            return out
        end,
    }
    local function nest(i)
        if i > #keep then return with(ns.db, "howGot", { copies = {}, stacks = {}, notes = {} }, fn) end
        with(G, keep[i], own[keep[i]], function() nest(i + 1) end)
    end
    nest(1)
end

ns:Register("test", "how you got it: each way in words, and how long ago", function(t)
    local function line(o, days) o.at = T0 - (days or 0) * DAY return G.Line(o, T0, coin) end
    t:eq(line({ how = "sent", who = "Bagz" }, 2), "Sent by Bagz, 2 days ago", "a friend's")
    t:eq(line({ how = "sent", who = "Bagz", paid = 240 }), "Sent by Bagz, you paid 240c, today", "one you paid for on delivery")
    t:eq(line({ how = "unsold" }), "Came back from the auction house unsold, today", "an auction that ran out")
    t:eq(line({ how = "cancelled" }), "You took it off the auction house, today", "one you took down is told apart")
    t:eq(line({ how = "won", paid = 24000 }, 3), "Bought at the auction house for 24000c, 3 days ago", "one you won")
    t:eq(line({ how = "loot", what = "kills", who = "Mosh'Ogg Brute" }), "Looted from Mosh'Ogg Brute, today", "a corpse's")
    t:eq(line({ how = "loot", what = "herbs" }, 1), "Picked, yesterday", "a plant")
    t:eq(line({ how = "quest", what = "Raptor Mastery" }), "Quest reward: Raptor Mastery, today", "a quest's")
    t:eq(line({ how = "vendor", who = "Nerrist" }), "Bought from Nerrist, today", "a vendor's")
    t:eq(line({ how = "trade", who = "Bagz" }), "Traded by Bagz, today", "a trade")
    t:eq(line({ how = "made" }), "You made it, today", "your own work")
    t:eq(line({ how = "returned", who = "Bagz" }), "Your letter to Bagz came back, today", "a letter of yours that came back")
    t:eq(line({ how = "unsold", first = { how = "sent", who = "Bagz" } }), "Came back from the auction house unsold, today (sent by Bagz)", "and what it was before")
    t:eq(G.Ago(T0 - 22 * 3600, T0), "yesterday", "by the day, not by 24 hours")
end)

ns:Register("test", "how you got it: whose letter it is", function(t)
    local function how(l) return G.LetterOrigin(l, WORDS).how end
    t:eq(how(letter("Bagz", "hi", {})), "sent", "a person")
    t:eq(how(letter("Horde Auction House", "Auction expired: Test Boots", {})), "unsold", "the auction house isn't a person")
    t:eq(how(letter("Horde Auction House", "Auction cancelled: Test Boots", {})), "cancelled", "nor when you took it down")
    t:eq(how(letter("Horde Auction House", "Auction won: Test Boots", {})), "won", "nor when you won it")
    t:eq(how(letter(nil, "Enchere", {}, { house = "buyer" })), "won", "by the invoice, whatever the words")
    t:eq(how(letter("Bagz", "hi", {}, { returned = true })), "returned", "your own letter come back")
    t:eq(how(letter("Postmaster", "Thanks", {}, { reply = false })), "npc", "nobody to answer")
    t:eq(how(letter(nil, "hi", {})), "mail", "its sender not said")
    local r = rows(letter("Horde Auction House", "Auction won: Test Silk (20)", { { SILK, "Test Silk", 20 } }, { house = "buyer", bid = 4800 }))
    t:eq(r[1].o.paid, 240, "what each cost")
end)

ns:Register("test", "how you got it: several letters emptied at once", function(t)
    local bagz = letter("Bagz", "for you", { { BOOTS, "Test Boots" }, { SILK, "Test Silk", 20 } })
    local back = letter("Horde Auction House", "Auction expired: Test Hat", { { HAT, "Test Hat" } })
    local stays = letter("Yin", "later", { { SILK, "Test Silk", 5 } })
    local got, wait = G.FromLetters(rows(bagz, back, stays), rows(stays),
        { [BOOTS] = { n = 1, copies = { old = "Test Boots" } }, [SILK] = { n = 3 }, [HAT] = { n = 0, copies = {} } },
        { [BOOTS] = { n = 2, copies = { old = "Test Boots", new = "Test Boots" } }, [SILK] = { n = 23 }, [HAT] = { n = 1, copies = { hat = "Test Hat" } } })
    t:eq(#got, 3, "three things came"); t:eq(#wait, 0, "none is missing")
    local by = {}
    for _, e in ipairs(got) do by[e.id] = e end
    t:ok(by[BOOTS].guid == "new" and by[BOOTS].rec.o.who == "Bagz", "the new pair of boots is Bagz's, not the one you had")
    t:ok(by[SILK].n == 20 and by[SILK].o.who == "Bagz", "his 20 silk, not the 5 still in the mail")
    t:ok(by[HAT].guid == "hat" and by[HAT].rec.o.how == "unsold", "the hat is the auction house's")
end)

ns:Register("test", "how you got it: a letter that went without its thing coming to you says nothing", function(t)
    local a, b = letter("Bagz", "a", { { SILK, "Test Silk", 10 } }), letter("Yin", "b", { { SILK, "Test Silk", 10 } })
    local got, wait = G.FromLetters(rows(a), {}, { [SILK] = { n = 0 } }, { [SILK] = { n = 0 } })
    t:ok(#got == 0 and #wait == 1, "deleted or sent back: no story, looked at once more")
    got = G.FromLetters(rows(a, b), {}, { [SILK] = { n = 0 } }, { [SILK] = { n = 10 } })
    t:eq(#got, 0, "two went and one came: which can't be told")
    got = G.FromLetters(rows(a, a), {}, { [SILK] = { n = 0 } }, { [SILK] = { n = 10 } })
    t:ok(#got == 1 and got[1].n == 10 and got[1].o.who == "Bagz", "both were Bagz's: it's his either way")
    -- A letter read before its sender's name was there.
    got = G.Gone(rows(letter(nil, "a", { { SILK, "Test Silk", 10 } })), rows(a))
    t:eq(#got, 0, "the same letter with its sender's name isn't one that went")
    -- Shut before it could be read again.
    got = G.FromLetters(rows(a), nil, { [SILK] = { n = 2 } }, { [SILK] = { n = 12 } })
    t:ok(#got == 1 and got[1].n == 10, "shut at once: your bags say it came")
    got = G.FromLetters(rows(a, b), nil, { [SILK] = { n = 2 } }, { [SILK] = { n = 12 } })
    t:eq(#got, 0, "shut at once, and either letter could be the one: nothing")
end)

ns:Register("test", "how you got it: two alike that came together say both", function(t)
    local bagz, house = { name = "Test Boots", n = 1, o = { how = "sent", who = "Bagz", at = T0 } }, { name = "Test Boots", n = 1, o = { how = "unsold", at = T0 } }
    local m = G.Match({ bagz, house }, { a = "Test Boots", b = "Test Boots" })
    t:ok(m.a.either and m.b.either, "neither is given to one of them")
    local lines, told = G.CopyLines(m.a, T0, coin, false)
    t:eq(lines[1], "Sent by Bagz, or back from the auction house unsold, today (alike, and they came together)", "said as it is")
    t:ok(told, "by itself")
    m = G.Match({ bagz }, { a = "Test Boots", b = "Test Boots" })
    t:ok(next(m) == nil, "one came and two are new: none is said")
    -- One item to the game, two names.
    bagz.name, house.name = "Test Boots of the Bear", "Test Boots of the Eagle"
    m = G.Match({ bagz, house }, { a = "Test Boots of the Eagle", b = "Test Boots of the Bear" })
    t:ok(m.a.o and m.a.o.how == "unsold" and m.b.o and m.b.o.who == "Bagz", "told apart by their names")
end)

ns:Register("test", "how you got it: a stack of two stories, and one that's partly used", function(t)
    local rec = G.AddLots({ lots = {} }, { { how = "sent", who = "Bagz", at = T0 - DAY, n = 20 } }, 20)
    local lines, told = G.StackLines(rec, 20, T0, coin)
    t:eq(lines[1], "Sent by Bagz, yesterday", "one story"); t:ok(told, "a person's: by itself")
    t:eq(G.StackLines(rec, 27, T0, coin)[1], "20 of 27: sent by Bagz, yesterday", "with some whose story isn't known")
    G.AddLots(rec, { { how = "loot", what = "kills", at = T0, n = 5 } }, 25); G.AddLots(rec, { { how = "loot", what = "kills", at = T0, n = 7 } }, 32)
    lines = G.StackLines(rec, 32, T0, coin)
    t:eq(lines[1], "12 looted, 20 sent by Bagz", "both, the last first"); t:eq(#lines, 3, "each with its day under Ctrl")
    lines, told = G.StackLines(rec, 15, T0, coin)
    t:eq(lines[1], "The last that came: looted, today", "some used: which can't be told, only what came last"); t:ok(not told, "and looted is under Ctrl")
    t:eq(#G.StackLines(rec, 0, T0, coin), 0, "none left, no line")
    G.AddLots(rec, { { how = "made", at = T0, n = 3 } }, 3)
    t:ok(#rec.lots == 1 and rec.lots[1].how == "made" and not rec.cut, "all gone before these came: they start anew")
end)

ns:Register("test", "how you got it: what left for the auction house and came back is still your friend's", function(t)
    local bags = { [BOOTS] = { a = "Test Boots" }, [SILK] = 20 }
    stand(bags, function()
        local s = ns.db.howGot
        G.Note(BOOTS, 1, { how = "trade", who = "Bagz" }, "Test Boots", T0 - 2 * DAY); G.Note(SILK, 20, { how = "sent", who = "Bagz" }, nil, T0 - 2 * DAY)
        G.Settle(nil, T0 - 2 * DAY)
        t:ok(s.copies.a and s.copies.a.o.who == "Bagz" and s.stacks[SILK], "both are known")
        bags[BOOTS], bags[SILK] = {}, 0
        G.Tidy(T0 - DAY)
        t:ok(s.copies.a.gone and s.stacks[SILK].gone, "up for sale: not yours for now, still remembered")
        -- Back, the boots with another ID of the game's.
        do
            local mail = { letter("Horde Auction House", "Auction expired: Test Boots", { { BOOTS, "Test Boots" } }), letter("Horde Auction House", "Auction expired: Test Silk (20)", { { SILK, "Test Silk", 20 } }) }
            G.MailRead(mail, T0)
            bags[BOOTS], bags[SILK] = { b = "Test Boots" }, 20
            G.MailRead({}, T0); G.MailShut(T0)
        end
        local lines, told = G.LinesFor(BOOTS, "b", T0)
        t:eq(lines[1], "Came back from the auction house unsold, today (first traded by Bagz)", "the boots"); t:ok(told, "by itself")
        t:eq(G.LinesFor(SILK, "any", T0)[1], "Came back from the auction house unsold, today (sent by Bagz)", "and the silk")
        t:ok(s.copies.a == nil, "one record for one pair of boots")
        bags[BOOTS], bags[SILK] = {}, 0
        G.Tidy(T0); G.Tidy(T0 + G.KEEP + 1)
        t:ok(next(s.copies) == nil and next(s.stacks) == nil, "sold for good: dropped")
    end)
end)

ns:Register("test", "how you got it: what you had before isn't given a story", function(t)
    local bags = { [BOOTS] = { old = "Test Boots", new = "Test Boots" } }
    stand(bags, function()
        G.Note(BOOTS, 1, { how = "made" }, "Test Boots", T0); G.Settle(nil, T0)
        t:ok(next(ns.db.howGot.copies) == nil, "one made, two there with no story: which can't be told")
        t:eq(#G.LinesFor(BOOTS, "old", T0), 0, "no line")
        t:eq(#ns.db.howGot.notes, 0, "and not asked again")
        bags[BOOTS] = nil
        G.Note(BOOTS, 1, { how = "made" }, "Test Boots", T0); G.Settle(nil, T0 + 1)
        t:eq(#ns.db.howGot.notes, 1, "not in your bags yet: looked for once more")
        G.Settle(nil, T0 + G.LATE + 1)
        t:eq(#ns.db.howGot.notes, 0, "and then no more")
    end)
end)

ns:Register("test", "how you got it: a loot line is the open window's, a roll's, or nobody's", function(t)
    local F = ns.farmLog
    local w = { items = { [HAT] = "Creature-1", [SILK] = true }, names = { ["Creature-1"] = "Test Brute" }, open = false, shut = 100 }
    local last = { kind = "corpse", again = false }
    local o = G.LootOrigin(w, last, HAT, nil, 101)
    t:ok(o and o.how == "loot" and o.what == "kills" and o.who == "Test Brute", "from the corpse that was your target")
    o = G.LootOrigin(w, last, SILK, nil, 101)
    t:ok(o and o.how == "loot" and o.who == nil, "whose corpse isn't said: no name")
    t:eq(G.LootOrigin(w, last, BOOTS, nil, 101), nil, "it wasn't in the window: not looted")
    t:eq(G.LootOrigin(w, last, HAT, nil, 100 + G.LOOTED + 1), nil, "long shut: neither")
    t:eq(G.LootOrigin(nil, last, HAT, 90, 101).how, "roll", "won on a roll")
    t:eq(G.LootOrigin(w, { kind = "item" }, HAT, nil, 101).how, "box", "out of a box")
    t:ok(F.last ~= nil, "the farming log says what its window was on")
    local link = "|cff0070dd|Hitem:900103::::::::42:::::|h[Test Hat]|h|r"
    local f = { { "loot", "You receive loot: %sx%d." }, { "loot", "You receive loot: %s." }, { "made", "You create: %s." }, { "won", "You won: %s" } }
    local kind, id, n, name = G.Said("You receive loot: " .. link .. "x3.", f)
    t:ok(kind == "loot" and id == HAT and n == 3 and name == "Test Hat", "read from the game's line")
    t:eq(G.Said("You create: " .. link .. ".", f), "made", "made"); t:eq(G.Said("You won: " .. link, f), "won", "won")
    t:eq(G.Said("Bagz receives loot: " .. link .. ".", f), nil, "somebody else's isn't yours")
end)

ns:Register("test", "how you got it: a quest, a vendor and a trade count once your bags hold it", function(t)
    local bags = { [SILK] = 5 }
    stand(bags, function()
        G.Expect(SILK, { how = "vendor", who = "Nerrist" })
        G.Expect(HAT, { how = "quest", what = "Raptor Mastery" })
        G.Check()
        t:eq(#ns.db.howGot.notes, 0, "nothing came yet")
        bags[SILK] = 25
        G.Check(); G.Check()
        t:ok(next(G.expect) == nil, "the reward you didn't choose is given up")
        t:eq(#ns.db.howGot.notes, 1, "what came is noted")
        G.Settle()
        t:eq(G.LinesFor(SILK, "any")[1], "20 of 25: bought from Nerrist, today", "20 of them bought")
    end)
end)

ns:Register("test", "how you got it: the tooltip says it by itself or under Ctrl", function(t)
    local IT, part = ns.itemTip, ns:Get("itemTipPart", "howGot")
    stand({ [BOOTS] = { a = "Test Boots", b = "Test Boots" }, [HAT] = { h = "Test Hat", s = "Test Hat" } }, function()
        local c = ns.db.howGot.copies
        c.a, c.b = { id = BOOTS, o = { how = "loot", what = "kills", at = time() } }, nil
        c.h, c.s = { id = HAT, o = { how = "made", at = time() } }, { id = HAT, o = { how = "sent", who = "Bagz", at = time() } }
        local function shown(id, guid, full)
            local out = {}
            with(G, "GuidOf", function() return guid end, function()
                with(ns.db, "settings", {}, function()
                    local rec = IT.Recorder(nil)
                    part.write(rec, nil, id)
                    for _, r in ipairs(IT.Layout({ { key = "howGot", lines = rec.lines, brief = part.brief(rec.lines) } }, full)) do
                        if r.text then out[#out + 1] = r.text end
                    end
                end)
            end)
            return table.concat(out, "; ")
        end
        t:eq(shown(HAT, "s", false), "Sent by Bagz, today", "a friend's: without Ctrl")
        t:eq(shown(HAT, "h", false), "", "one like it you made: not without Ctrl")
        t:eq(shown(HAT, "h", true), "You made it, today", "with Ctrl")
        t:eq(shown(BOOTS, "a", false), "Looted, today", "gear that binds when equipped: without Ctrl")
        t:eq(shown(BOOTS, "b", true), "", "no story known: no line, Ctrl or not")
        t:eq(shown(BOOTS, nil, true), "", "a link or a vendor's: no line")
    end)
end)

ns:Register("test", "how you got it: names stay with this character", function(t)
    t:ok(ns:Get("charData", "howGot") ~= nil, "kept for this character alone")
    stand({}, function()
        local s = ns.db.howGot
        s.copies.a = { id = HAT, o = { how = "sent", who = "Testbagz", at = T0 } }
        s.stacks[SILK] = { lots = { { how = "trade", who = "Testbagz", at = T0, n = 3 } } }
        local text = table.concat(G.Lines(), " ")
        t:ok(text:find("sent 1", 1, true) and text:find("trade 1", 1, true), "the diagnostics count: " .. text)
        t:ok(not text:find("Testbagz", 1, true), "and name nobody")
        t:ok(not table.concat(ns.share.Lines(), " "):find("Testbagz", 1, true), "nor does what Flow shares")
    end)
end)
