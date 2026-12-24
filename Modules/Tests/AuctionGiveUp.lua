-- Self-tests for giving up at the auction house, a price of nothing, and the Sell page's one line (26.52.31). Same
-- harness as Modules/Tests.lua.
--
-- A Craftsman's Writ: Tranquil Mechanical Yeti, bought by Flow Trader to resell, came back unsold 28 times by mail,
-- was refused by a vendor twice, and was seen at 0c: Flow still marked the spares "Auction house" with "no auction
-- price known yet" under a tooltip that showed the 0c. And the Sell page's words ran over its first row.
--
-- Pure parts take their inputs; the click test stands in for Flow's own functions (P.List, P.LookUnpriced), never
-- for a game one.

local _, ns = ...

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

local WRIT = "Craftsman's Writ: Tranquil Mechanical Yeti"

ns:Register("test", "auctions: what came back unsold by mail counts toward giving up (the Writ, 28 back)", function(t)
    local L, P = ns.ledger, ns.posting
    local entries = {
        { kind = "post", name = WRIT, qty = 1 },
        { kind = "expired", name = WRIT, qty = 1, deposit = 5 },
        { kind = "expired", name = WRIT, qty = 1, deposit = 5 },
        { kind = "sale", name = WRIT, qty = 1, money = 20 },
        { kind = "expired", name = WRIT, qty = 1, deposit = 3 },
        { kind = "cancelled", name = WRIT, qty = 1 },
        { kind = "expired", name = "Something Else", qty = 1 },
    }
    local back = L.BackSinceOf(entries)
    t:ok(back[WRIT] and back[WRIT].n == 1 and back[WRIT].lost == 3, "only what came back since the last sale, not a cancel")
    t:ok(back["Something Else"] and back["Something Else"].n == 1, "each item on its own")
    local many = {}
    for i = 1, 28 do many[i] = { kind = "expired", name = WRIT, qty = 1, deposit = 0 } end
    t:eq(L.BackSinceOf(many)[WRIT].n, 28, "28 back unsold")
    t:ok(P.GivesUp(nil, 28, 0), "28 back by mail, no record of Flow's own: given up")
    t:ok(not P.GivesUp(nil, P.MAX_UNSOLD - 1, 0), "one under the limit: not yet")
    t:ok(P.GivesUp({ lastGain = 50 }, 2, 60), "the deposits lost ate the gain: given up")
    t:ok(not P.GivesUp({ lastGain = 50 }, 0, 60), "nothing back since a sale: not given up")
    t:ok(not P.GivesUp(nil, 0, 0), "no record, nothing back: not given up")
end)

ns:Register("test", "auctions: a price of 0c is known, worth nothing there; given up goes to a vendor, or to drop when vendors refuse it", function(t)
    local D = ns.disposition
    local money = function(c) return c .. "c" end
    local what = "more than the one copy its quest takes (1 kept, it begins a quest)"
    local zero = D.MaterialVerdict(what, 0, nil, money)
    t:eq(zero.action, "sell", "seen at 0c: not for the auction house")
    t:ok(zero.reason:find("worth nothing there", 1, true) ~= nil, "and it says what was seen: " .. zero.reason)
    t:ok(not zero.reason:find("no auction price known", 1, true), "never 'no price known' for a price it knows")
    local none = D.MaterialVerdict(what, nil, nil, money)
    t:eq(none.action, "ah", "no price at all: still looked up at the auction house, as before")
    local gave = D.MaterialVerdict(what, 500, "didn't sell at auction 28 time(s) (deposits 0c)", money)
    t:eq(gave.action, "sell", "given up: to a vendor")
    t:ok(gave.reason:find("28 time(s)", 1, true) ~= nil and gave.reason:find("to a vendor", 1, true) ~= nil, "and says why: " .. gave.reason)
    local dropped = D.RefusedVerdict(gave, true, false)
    t:ok(dropped.action == "keep" and dropped.destroy == true, "a vendor refused it too: marked to drop")
    t:ok(dropped.reason:find("drop it when you need the room", 1, true) ~= nil, "and says so: " .. dropped.reason)
    local p = D.PriceFacts(0, 1, 0.05, nil, true)
    t:ok(p.zero and not p.held and not p.ah, "the facts: seen at nothing, not held for the auction house")
    t:ok(D.PriceReason(p, money):find("worth nothing there", 1, true) ~= nil, "the short words say so")
    t:ok(D.PriceWords(p, 0, money):find("worth nothing there", 1, true) ~= nil, "the long words too")
    local AH = ns.auction
    t:eq(AH.UnitFrom({ buyoutAmount = 10, quantity = 95 }), nil, "under a copper each isn't a price")
    t:eq(AH.UnitFrom({ unitPrice = 10 }), 10, "10c is")
    t:eq(AH.RowWords({ buyoutAmount = 10, quantity = 95 }), "unit -, buyout 10, bid -, quantity 95", "the answer's line says what the game sent")
end)

ns:Register("test", "click: the Sell page's words are one line, the whole of them when you point at it", function(t)
    if InCombatLockdown() then return end
    local P, H = ns.posting, ns.auctionHub
    t:ok(not P.ShortNote(4, 0, 0, 1, ""):find("vs vendor", 1, true), "pure: the line is short")
    t:ok(P.ShortNote(4, 0, 0, 1, ""):find("1 with no price yet", 1, true) ~= nil, "and says what has no price yet")
    t:ok(P.ShortNote(0, 2, 0, 0, ""):find("Nothing in your bags", 1, true) ~= nil, "nothing to post: says so")
    local putBack = H.Keep and H.Keep() or function() end
    local rows = { { id = 990301, name = "Test Fish", count = 6, have = 6, each = 400, vendor = 62, gain = 1900 } }
    local wasOffset = P.offset
    swaps({
        { P, "List", function(_, unpriced) if unpriced then unpriced[1] = { id = 990302, name = WRIT } end return rows end },
        { P, "LookUnpriced", function() return 0 end },
    }, function()
        P.offset = 0
        local okS = pcall(H.Show, H, "sell")
        local pf = P._Frame()
        t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
        if not pf then return end
        pcall(P.Fill, P)
        t:ok(pf.note.CanWordWrap == nil or not pf.note:CanWordWrap(), "the line doesn't wrap into the rows")
        t:ok((pf.noteFull or ""):find(WRIT, 1, true) ~= nil, "the whole words name what has no price yet")
        local enter = pf.noteHit and pf.noteHit:GetScript("OnEnter")
        t:ok(enter ~= nil, "pointing at the line does something")
        if not enter then return end
        local ok = pcall(enter, pf.noteHit)
        t:ok(ok and GameTooltip:IsShown() and GameTooltip:GetOwner() == pf.noteHit, "a tooltip opens on it")
        local first = _G["GameTooltipTextLeft1"]
        t:eq(first and first:GetText(), pf.noteFull, "with the whole words")
        pcall(pf.noteHit:GetScript("OnLeave"), pf.noteHit)
        t:ok(not GameTooltip:IsShown(), "and goes when you leave it")
    end)
    P.offset = wasOffset or 0
    pcall(P.Fill, P)
    putBack()
end)
