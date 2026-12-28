-- Self-tests for the bank's bags (Modules/Items/BankBags.lua, BagSlots.lua) and the vendor sales kept (SalesLog.lua),
-- 26.52.119. "It should not sell a bag that's 12 slots if I have 10-slot bags in the bank."
-- Same harness as Modules/Tests.lua. The bags are made up; only Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local BB, D, S = ns.bankBags, ns.disposition, ns.bagSlots

local function places(...)
    local out = {}
    for i, n in ipairs({ ... }) do out[i] = { bag = 5 + i, size = n, used = 0 } end
    return out
end
local function bags(...)
    local out = {}
    for i, n in ipairs({ ... }) do out[i] = { key = "k" .. i, size = n, kind = 0 } end
    return out
end

ns:Register("test", "bank bags: a bigger bag goes on you, then in the bank, and only as many as there are places", function(t)
    local worn, bank = places(12, 12, 12, 12), places(10, 10, 10)
    local by = BB.Judge(bags(12), worn, bank, true)
    t:eq(by.k1.what, "bank", "worn all 12, three 10s in the bank: the 12 you carry isn't spare")
    t:eq(BB.Words(12, by.k1), "a 12-slot bag, bigger than a 10-slot one in your bank: swap it in there", "said so")
    by = BB.Judge(bags(12, 12), worn, bank, true)
    t:ok(by.k1.what == "bank" and by.k2.what == "bank" and by.k1.place ~= by.k2.place, "two of them: a place each")
    by = BB.Judge(bags(12, 12, 14), worn, places(10), true)
    t:eq(by.k3.what, "wear", "the biggest goes on you first")
    t:eq(BB.Words(14, by.k3), "a 14-slot bag, bigger than a 12-slot one you wear: put it on", "in words")
    t:ok(by.k1.what == "bank" and by.k2.what == "spare", "one place in the bank: one kept, the other spare")
    t:eq(BB.Words(12, by.k2), "spare 12-slot bag: other bags of yours take every place for one", "and why")
    by = BB.Judge(bags(12), worn, places(12, 0), true)
    t:eq(BB.Words(12, by.k1), "a 12-slot bag, and a bag slot of your bank is empty: put it in there", "an empty bag slot you bought")
    by = BB.Judge(bags(12), worn, places(10, 6, 8), true)
    t:eq(by.k1.place.size, 6, "the smallest there goes first")
    by = BB.Judge(bags(12), worn, places(12, 14), true)
    t:eq(BB.Words(12, by.k1), "spare 12-slot bag: every bag you wear, and every one in your bank, is as big or bigger", "no use anywhere: spare")
    by = BB.Judge(bags(10), worn, places(12, 10, 10), true)
    t:eq(by.k1.what, "spare", "the 10 that came out: spare by the same rule")
    by = BB.Judge(bags(8), places(8, 0, 10, 8), {}, true)
    t:eq(BB.Words(8, by.k1), "an 8-slot bag, and a bag slot of yours is empty: put it on", "an empty slot on you")
end)

ns:Register("test", "bank bags: a bank never seen keeps a bag bigger than 6; one read before counts by its containers", function(t)
    local worn = places(12, 12, 12, 12)
    t:eq(BB.Judge(bags(10), worn, {}, false).k1.what, "unread", "kept until you've been there")
    t:eq(BB.Judge(bags(6), worn, {}, false).k1.what, "spare", "a 6-slot bag isn't worth waiting for")
    t:eq(BB.Judge(bags(10), worn, {}, true).k1.what, "spare", "seen, and no bags there: spare")
    local old = BB.FromParts({ { bag = -1, slots = 32, used = 1 }, { bag = 6, slots = 48, used = 18 }, { bag = 7, slots = 10, used = 0 }, { bag = 8, slots = 10, used = 0 } }, { [-1] = true })
    t:ok(#old == 2 and old[1].bag == 7 and old[1].size == 10, "a read from before: its two 10-slot bags, not the bank itself")
    with(ns.db, "bank", nil, function()
        local list, seen = BB.Bank()
        t:ok(#list == 0 and seen == false, "nothing remembered: never seen")
    end)
end)

ns:Register("test", "bank bags: a profession's bag only takes its own kind's place, or an empty slot", function(t)
    local herbs = { { key = "h", size = 12, kind = 2 } }
    t:eq(BB.Judge(herbs, places(8, 8, 8, 8), places(8), true).h.what, "spare", "not an ordinary bag's")
    local bank = places(8, 8); bank[2].kind = 2
    t:eq(BB.Judge(herbs, places(8, 8, 8, 8), bank, true).h.place, bank[2], "a smaller herb bag's")
    t:eq(BB.Judge(bags(12), places(14, 14, 14, 14), { bank[2] }, true).k1.what, "spare", "and an ordinary bag not a herb bag's")
    local pouch = { size = 0, bag = 5, only = true }
    t:eq(BB.Judge(herbs, { pouch }, {}, true).h.what, "wear", "the empty profession pouch takes it")
    t:eq(BB.Judge(bags(8), { pouch }, {}, true).k1.what, "spare", "but not an ordinary bag")
end)

ns:Register("test", "bank bags: the bank's bags are read from what the game says of each container", function(t)
    local size = { [6] = 48, [7] = 10, [8] = 0, [9] = 0, [-1] = 32 }
    local function read(bought, item)
        return BB.Read({ -1, 6, 7, 8, 9 }, { main = { [-1] = true }, slots = function(id) return size[id] end, used = function(id) return id == 7 and 2 or nil end,
            inv = function(id) return 100 + id end, item = item or function(inv) return inv == 107 and 5763 or nil end, kind = function() return 0 end, bought = bought })
    end
    local list = read(function(id) return id == 8 end)
    t:eq(#list, 2, "not the keyring, not the bank itself, not a slot you haven't bought")
    t:ok(list[1].bag == 7 and list[1].size == 10 and list[1].used == 2 and list[1].id == 5763 and list[1].sure, "the bag: its size, item and how full")
    t:ok(list[2].bag == 8 and list[2].size == 0, "an empty slot you've bought")
    list = read(function(_, i) return i <= 2 end)
    t:ok(#list == 2 and list[2].bag == 8, "bought by a count: the first two bag slots")
    list = read(function() return false end, function() return nil end)
    t:ok(#list == 1 and not list[1].sure, "a bag whose item the game doesn't name still counts, by its size")
    list = BB.Read({ 7 }, { main = {}, slots = function() return 10 end, used = function() end, inv = function() return 16 end,
        item = function() return 2092 end, kind = function() return nil end, bought = function() return true end })
    t:ok(#list == 1 and not list[1].sure and list[1].inv == nil, "a slot that holds something other than a bag is never used")
    local a = { { bag = 7, size = 10, id = 1, used = 3 } }
    t:ok(BB.Moved(a, { { bag = 7, size = 12, id = 2, used = 3 } }), "swapped with 3 things in it, and they're there: this game carries them over")
    t:eq(BB.Moved(a, { { bag = 7, size = 12, id = 2, used = 0 } }), nil, "gone from it: nothing learned")
    t:eq(BB.Moved({ { bag = 7, size = 10, id = 1, used = 0 } }, { { bag = 7, size = 12, id = 2, used = 0 } }), nil, "it was empty: nothing learned")
    t:ok(BB.Same(a, { { bag = 7, size = 10, id = 1, used = 9 } }) and not BB.Same(a, { { bag = 7, size = 12, id = 2 } }), "how full they are isn't a change of bags")
    local SP = ns.skillPlan
    t:ok(not SP.IsBank(-1, -1, nil) and SP.IsBank(-1, -2, nil) and SP.IsBank(-1, -1, -1) and SP.IsBank(6, -1, nil) and not SP.IsBank(nil, -1, nil),
        "the keyring's container isn't the bank's, unless the game says so")
end)

ns:Register("test", "bank bags: the verdict: kept for the bank; a spare auctioned, or to a vendor when soulbound", function(t)
    local rule = ns:Get("disposition", "spareBag")
    local bank = places(10)
    local function item(slot, bound) return { classID = 1, subclassID = 0, link = "x" .. slot, bag = 0, slot = slot, sellPrice = 700, bound = bound } end
    local mine = { { key = "0:1", bag = 0, slot = 1, size = 12, kind = 0, link = "x1" }, { key = "0:2", bag = 0, slot = 2, size = 10, kind = 0, link = "x2" } }
    local decided = "keep"   -- (what all the rules together say of the bag in the first slot)
    local function judged(inner)
        BB.Forget()
        local function fn() with(D, "Decide", function() return { action = decided } end, inner) end
        with(BB, "Worn", function() return places(12, 12, 12, 12) end, function()
            with(BB, "Bank", function() return bank, true end, function()
                with(BB, "Carried", function() return { unpack(mine) } end, function()
                    with(BB, "SizeOf", function(link) return link == "x1" and 12 or 10 end, function()
                        with(D, "SaleOf", function(_, why) return { action = "ah", reason = why } end, fn)
                    end)
                end)
            end)
        end)
        BB.Forget()
    end
    judged(function()
        local v = rule.check(item(1))
        t:ok(v.action == "keep" and v.reason:find("in your bank", 1, true) ~= nil, "the 12: kept, for the bank")
        v = rule.check(item(2))
        t:ok(v.action == "ah" and v.reason:find("^spare 10%-slot bag") ~= nil, "the 10 goes: the auction house")
        t:eq(rule.check(item(2, true)).action, "sell", "soulbound: a vendor")
        local free = item(2); free.sellPrice = 0
        t:eq(rule.check(free), nil, "no vendor price: not this rule's")
        t:eq(rule.check({ classID = 7, link = "x3" }), nil, "not a bag: not this rule's")
        t:ok(rule.check(item(3)) ~= nil, "a bag it hasn't listed is judged beside the others")
        local swaps = BB.Swaps()
        t:ok(#swaps == 1 and swaps[1].size == 12 and swaps[1].place == bank[1], "one swap to do")
        decided = "sell"
        t:eq(#BB.Swaps(), 0, "one another rule sells (bought to sell again) isn't offered")
        decided = "keep"
    end)
    -- The 12 is in the bank now, the 10 that was there is in your bags.
    bank = places(12); table.remove(mine, 1); mine[1].key = "0:1"
    judged(function()
        t:eq(rule.check(item(1, true)).action, "sell", "the bag that came out is judged by the same rule, and sold")
        t:eq(#BB.Swaps(), 0, "nothing left to swap")
    end)
end)

ns:Register("test", "bank bags: remembered for this character only", function(t)
    t:ok(ns:Get("charData", "bank") ~= nil, "the bank, and its bags with it")
    t:ok(ns:Get("charData", "sales") ~= nil, "and what you sold")
    t:runs("the diagnostics", BB.Lines)
    t:runs("the sales", ns.salesLog.Lines)
end)

ns:Register("test", "bank bags: a full one isn't swapped by Flow until this game was seen to carry its things over", function(t)
    local p = { bag = 7, size = 10, used = 3, inv = 107, sure = true }
    local at = { atBank = true, free = 20 }
    t:ok(BB.WhyNot(p, at):find("^Take the 3 thing%(s%) out") ~= nil, "it says to empty it first")
    t:ok(BB.WhyNot(p, { atBank = true, free = 1 }):find("no room", 1, true) ~= nil, "or that there's no room for them")
    t:eq(BB.WhyNot(p, { atBank = true, free = 1, moves = true }), nil, "seen to carry them over: a click")
    p.used = 0
    t:eq(BB.WhyNot(p, at), nil, "an empty one: a click")
    t:eq(BB.WhyNot(p, { free = 9 }), "At a bank.", "not away from one")
    t:eq(BB.WhyNot(p, { atBank = true, fight = true }), "After the fight.", "not in a fight")
    t:ok(BB.WhyNot(p, { atBank = true, failed = true }):find("yourself", 1, true) ~= nil, "the game didn't do it once: by hand")
    p.sure = nil
    t:ok(BB.WhyNot(p, at):find("can't reach", 1, true) ~= nil, "a bag slot the game doesn't name: by hand")
    t:eq(BB.StepWords({ { size = 12, place = { size = 10 } } }), "swap a 12-slot bag in", "the bank step says it")
    t:eq(BB.StepWords({ { size = 12, place = { size = 0 } } }), "put a 12-slot bag in", "into an empty slot")
    t:eq(BB.StepWords({}), nil, "none: nothing said")
    local B = ns.banker
    t:eq(B.StepText(4, 0, "swap a 12-slot bag in"), "Bank: put 4 stack(s) away, swap a 12-slot bag in", "with the step's other words")
    t:ok(B.Because(4, 0, "x"):find("bigger than one there", 1, true) ~= nil, "and why")
end)

-- A made-up bank to click in: what the game would do is `game`; Flow's own hands (BagSlots.lua) stand in for it.
local function atBank(game, fn)
    local hand, link = nil, "|Hitem:10051|h[Test Mageweave Bag]|h"
    local s = { bag = 1, slot = 3, link = link, id = 10051, name = "Test Mageweave Bag", size = 12, place = { bag = 7, size = 10, used = 0, inv = 107, sure = true } }
    local bank = { size = 10, id = 5763 }
    local calls = {}
    local stands = {
        { BB, "Swaps", function() return bank.size == 12 and {} or { s } end }, { BB, "Look", function(one) BB.Done(one, BB.Settled(one, bank.size, bank.id)) end },
        { ns.banker, "AtBank", function() return true end }, { S, "CursorFull", function() return hand ~= nil end },
        { S, "LinkAt", function() return link end }, { S, "Drop", function() calls[#calls + 1] = "drop"; hand = nil end },
        { S, "Pick", function(bag, slot) calls[#calls + 1] = "pick " .. bag .. ":" .. slot; if hand then hand = nil else hand = s.id end end },
        { S, "Call", function(kind, inv) calls[#calls + 1] = kind .. " " .. inv; if game then bank.size, bank.id = 12, s.id; hand = nil end return true end },
        { ns.skillPlan, "ReadBank", function() end }, { ns, "Print", function() end }, { ns, "Log", function() end },
        { ns.banker, "List", function() return {} end }, { ns.banker, "TakeOut", function() return {} end },
    }
    local function go(i)
        if not stands[i] then return fn(s, bank, calls, function() return hand end) end
        with(stands[i][1], stands[i][2], stands[i][3], function() go(i + 1) end)
    end
    go(1)
    BB.failed[7], BB.busy = nil, nil
end

ns:Register("test", "click: Flow Banker's Swap bag puts the bigger bag in the bank; if the game doesn't, nothing stays on your pointer", function(t)
    local B = ns.banker
    with(B, "List", function() return {} end, function() B:Show("sum") end)
    local f = B._Frame()
    atBank(true, function(s, bank, calls)
        f.bag:GetScript("OnClick")(f.bag)
        t:ok(bank.size == 12 and bank.id == s.id, "the 12 is in the bank's bag slot")
        t:eq(table.concat(calls, ", "), "pick 1:3, put 107", "picked up, and put in that slot")
        t:ok(not BB.failed[7] and not BB.busy, "and it's done with")
    end)
    atBank(false, function(s, bank, calls, hand)
        t:runs("a click the game ignores", f.bag:GetScript("OnClick"), f.bag)
        t:ok(bank.size == 10 and hand() == nil and calls[#calls] == "drop", "nothing changed, and the bag went back where it was")
        t:ok(BB.Why(s):find("yourself", 1, true) ~= nil, "it says to do it by hand")
        local n = #calls
        t:eq(BB.Swap(s), false, "and isn't tried again")
        t:eq(#calls, n, "nothing touched")
    end)
    atBank(true, function(s, _, calls)
        with(S, "CursorFull", function() return true end, function() t:eq(BB.Swap(s), false, "something on your pointer: nothing is done") end)
        with(S, "LinkAt", function() return nil end, function() t:eq(BB.Swap(s), false, "the bag isn't there any more: nothing is done") end)
        t:eq(#calls, 0, "nothing touched either time")
        -- The Summary's line does the same, and says why.
        local lines, ids, rows = B.SumLines({}, {}, { s })
        t:ok(#lines == 2 and lines[2]:find("Test Mageweave Bag, 12 slots (for a 10-slot one)", 1, true) ~= nil, "the Summary lists it")
        t:ok(B.RowTip("sum", rows[2])[2]:find("bigger than the 10%-slot bag there") ~= nil, "pointing at it says why")
        with(B, "view", "sum", function() t:eq(B:RowClick({ id = ids[2], row = rows[2] }), true, "a click on the line swaps it") end)
        t:ok(B.SumNote(0, 0, true, nil, 1):find("bigger than one in your bank", 1, true) ~= nil, "nothing else to move: the note is about the bag")
    end)
    f:Hide()
end)

ns:Register("test", "vendor sales: the last 200 are kept with their reason; yours are read from the buyback tab", function(t)
    local SL = ns.salesLog
    local list = {}
    for i = 1, 5 do SL.Add(list, { id = i }, 3) end
    t:ok(#list == 3 and list[1].id == 3, "the oldest go")
    local a, b = { link = "a", id = 1 }, { link = "b", id = 2 }
    local new, counts = SL.New({ a, a, b }, { a = 1 })
    t:ok(#new == 2 and new[1] == a and new[2] == b and counts.a == 2, "new in the tab: one more of a, and b")
    t:eq(#SL.New({ a }, { a = 1 }), 0, "nothing new")
    local coin = function(c) return c .. "c" end
    local day = function() return "27 Dec 11:49" end
    t:eq(SL.Line({ id = 5763, name = "Red Woolen Bag", n = 1, slots = 10, price = 700, why = "spare 10-slot bag" }, coin, day),
        "27 Dec 11:49  1 x Red Woolen Bag [5763] (a 10-slot bag) for 700c: spare 10-slot bag", "a bag says its size")
    t:ok(SL.Line({ id = 1, name = "X", back = true }, coin, day):find("sold by you (bought back)", 1, true) ~= nil, "yours, and bought back")
    with(ns.db, "sales", {}, function()
        local link = "|Hitem:999811|h[Test Cloak]|h"
        SL.Note({ id = 999811, link = link, count = 1, price = 50, reason = "no use" })
        SL.Note({ id = 999812, link = link, junk = true, price = 5 })
        t:ok(#ns.db.sales == 1 and ns.db.sales[1].why == "no use", "Flow's sale is kept; a grey item isn't")
        with(SL, "Tab", function() return { { link = link, id = 999811, n = 1, price = 50 }, { link = "|Hitem:999812|h[Test Rag]|h", id = 999812 }, { link = "|Hitem:999813|h[Test Boot]|h", id = 999813, n = 1, price = 9 } } end, function()
            t:eq(SL.Look(), 1, "in the tab: Flow's two aren't yours, the third is")
        end)
        t:ok(#ns.db.sales == 2 and ns.db.sales[2].id == 999813 and ns.db.sales[2].why == nil, "sold by you")
        with(SL, "Tab", function() return {} end, SL.Look)
        t:ok(SL.Back(999811) and ns.db.sales[1].back and not SL.Back(999811), "bought back: marked once")
    end)
end)
