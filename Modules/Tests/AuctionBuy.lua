-- Self-tests for buying at the auction house (26.51.41): a bought item comes off the list at once, a quest's
-- buy stops at what the quest needs, the button says the next step (greyed with its reason), a press looks
-- the item up first in line and never asks for more than still needed, and the buy log's checks catch a loop.
-- Same harness as Modules/Tests.lua.
--
-- "It's trying to buy the blood belly fish, and it keeps saying that there's 5 things to buy ... it says
-- quoting, and then it comes back and doesn't really have anything figured out ... sometimes it yells at me
-- and says it can't do this while it's scanning ... after I buy things on the buy window, it doesn't update."
--
-- Listings, counts and the game's answers are passed in; the tests stand in for Flow's own functions
-- (T.IsOpen, T.Search, T.Quote, T.Pay, T.LeftOf, T.Has, T.SlotReady), never for the game's.

local _, ns = ...

-- Stands in for several of Flow's own functions (never a game one) for the length of fn.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

local FISH = { key = "qbuy:5386:1", kind = "buy", item = 13546, cost = 698, qty = 2, questLeft = 2,
               text = "Buy 2 Bloodbelly Fish at the auction house (about 6.98s): Catch of the Day" }

ns:Register("test", "auction buy: a bought item comes off the route's buy list at once; a quest's buy stops at its need", function(t)
    local T, QB, BL = ns.trader, ns.questBuy, ns.buyLog
    local function extra(n) return function(_, _, quest) return n, { coming = n, quest = quest } end end
    local rows, met = T.RouteNeeds({ FISH }, extra(0))
    t:ok(#rows == 1 and rows[1].qty == 2 and rows[1].need == 2 and #met == 0, "nothing held: buy 2 of 2")
    rows = T.RouteNeeds({ FISH }, extra(1))
    t:ok(#rows == 1 and rows[1].qty == 1 and rows[1].max == 1, "one on its way by mail: buy 1, never more")
    t:eq(rows[1].cost, 349, "and its cost is for the one")
    t:ok(rows[1].parts and rows[1].parts.quest == true, "a quest's step counts your bank too (asked as a quest's)")
    rows, met = T.RouteNeeds({ FISH }, extra(2))
    t:eq(#rows, 0, "two bought: off the list at once")
    t:ok(met[1] and met[1].id == 13546 and met[1].need == 2 and met[1].held == 2, "and said to be met, with what you hold")
    rows = T.RouteNeeds({ FISH }, extra(5))
    t:eq(#rows, 0, "more than enough: still nothing to buy")
    local other = { key = "need:2592", kind = "buy", cost = 400, text = "Buy 4 Wool Cloth at the auction house (about 4s)",
                    buys = { item = 2592, name = "Wool Cloth", need = 4, price = 100, from = "ah", bank = "counted", same = "craft" } }
    local asked
    rows = T.RouteNeeds({ other }, function(_, _, quest) asked = quest return 1, {} end)
    t:ok(rows[1] and rows[1].qty == 3 and asked == false, "another buy step: what's on its way taken off, not asked as a quest's")
    t:eq(#T.RouteNeeds({ FISH }), 1, "no count given: as the step says")

    -- The route's own step.
    local quests = { { id = 5386, title = "Catch of the Day", objectives = { { i = 1, itemId = 13546, name = "Bloodbelly Fish", left = 2 } } } }
    local function steps(n)
        return QB.Steps(quests, function() return 349 end, { {} }, function(k, name) return "Buy " .. k .. " " .. name .. " at the auction house" end,
            tostring, n and function() return n end or nil)
    end
    t:eq(#steps(2), 0, "the quest's two bought: no buy step")
    local s = steps(1)[1]
    t:ok(s and s.qty == 1 and s.questLeft == 2 and s.text:find("^Buy 1 Bloodbelly Fish") ~= nil, "one held: the step buys the one still missing")
    s = steps(nil)[1]
    t:ok(s and s.qty == 2 and s.cost == 698, "nothing held: both")

    -- The words when the need is met.
    t:eq(BL.EnoughWords("Bloodbelly Fish", 2, 2, { coming = 2 }),
        "You already have 2 of 2 Bloodbelly Fish (2 bought, on its way by mail): not buying more.", "the confirm says you have 2 of 2")
    t:eq(T.EnoughWords("Bloodbelly Fish", 0, 2, { bags = 1, coming = 1 }),
        "You already have 2 of 2 Bloodbelly Fish (1 in your bags, 1 bought, on its way by mail): not buying more.", "counting each place")
    t:ok(T.EnoughWords("Odd Thing", 0, 3, nil):find("No step on your route needs", 1, true) ~= nil, "a step gone: said so")
    t:eq(BL.HeldWords({}), "none", "nothing held: none")
    -- What's on its way is crossed off when the mailbox shows it.
    t:ok(BL.Arrived({ n = 2, box = 1 }, 3), "the mailbox holds the two more: arrived")
    t:ok(not BL.Arrived({ n = 2, box = 1 }, 2), "only one more: still on its way")
    t:eq(BL.ComingOf({ [5] = { n = 3 } }, 5), 3, "what's on its way, by item")
    t:eq(BL.ComingOf({}, 5), 0, "none")
end)

ns:Register("test", "auction buy: the button says what a press does next, greyed with its reason while the game is busy", function(t)
    local T, H, AH = ns.trader, ns.auctionHub, ns.auction
    local has = { search = true, commodity = true, item = true, slot = true }
    local label, can, why = T.Button(nil, 7, has)
    t:ok(label == "Buy" and can and why == nil, "nothing under way: Buy (it looks the item up first)")
    _, can, why = T.Button(nil, 7, has, false)
    t:ok(not can and why:find("Open the auction house", 1, true) ~= nil, "the auction house shut: greyed, and says so")
    label, can = T.Button({ id = 7, stage = "search" }, 7, has)
    t:ok(label == "Looking up..." and not can, "looking it up: greyed, saying so")
    label, can = T.Button({ id = 7, stage = "ready", commodity = true, qty = 2 }, 7, has)
    t:ok(label == "Buy 2" and can, "found, stackable: Buy 2 (asks the game its price)")
    label, can, why = T.Button({ id = 7, stage = "ready", commodity = true, qty = 2 }, 7, { search = true, commodity = true, item = true, slot = false })
    t:ok(label == "Buy 2" and not can and why:find("busy", 1, true) ~= nil, "the game's slot busy: greyed with the reason, not an error")
    label, can = T.Button({ id = 7, stage = "quoting" }, 7, has)
    t:ok(label == "Getting price..." and not can, "the price asked: greyed")
    label, can = T.Button({ id = 7, stage = "quoted", total = 712 }, 7, has)
    t:ok(label:find("^Pay ") ~= nil and can, "the game quoted: Pay, with the sum")
    label, can = T.Button({ id = 7, stage = "paying" }, 7, has)
    t:ok(label == "Paying..." and not can, "paying: greyed")
    label, can = T.Button({ id = 7, stage = "ready", auctions = { {}, {} }, done = 1 }, 7, has)
    t:ok(label == "Buy 2 of 2" and can, "single auctions: one a press")
    label, can, why = T.Button({ id = 8, name = "Other", stage = "quoting" }, 7, has)
    t:ok(label == "Buy" and not can and why:find("Finishing Other", 1, true) ~= nil, "another purchase under way: greyed until it's done")
    _, can = T.Button({ id = 8, stage = "ready", commodity = true }, 7, has)
    t:ok(can, "another row only found, not being paid: this one can still be pressed")
    _, can = T.Button(nil, 7, { search = false })
    t:ok(not can, "a client without the search: greyed")
    label, can, why = T.Button(nil, 7, has, true, { unit = 1200, limit = 1047 })
    t:ok(label == "Too dear" and not can and tostring(why):find("Listed at", 1, true) ~= nil,
        "found over its limit a moment ago: greyed 'Too dear' with the price, not looked up again at every press")

    -- What holds Flow's other look-ups back: a purchase under way.
    t:ok(T.Holds({ stage = "quoting" }, 100), "a quote asked: held")
    t:ok(T.Holds({ stage = "ready", readyAt = 90 }, 100), "a listing found and waiting for your press: held")
    t:ok(not T.Holds({ stage = "ready", readyAt = 0 }, 100 + T.READY_HOLD), "but not for ever")
    t:ok(not T.Holds({ stage = "search" }, 100), "its own look-up: not held (it goes first)")
    t:ok(not T.Holds(nil, 100), "nothing under way: not held")
    -- A purchase's look-up goes first in line; the Market view's round behind it.
    local q = { { kind = "buy" }, { kind = "post" }, { kind = "sell" } }
    t:eq(AH.FrontAt(q, "buy"), 1, "a purchase's look-up: first")
    t:eq(AH.FrontAt(q, "market"), 2, "the Market view's round: after the purchases waiting")
    t:eq(AH.FrontAt({}, "post"), 1, "an empty line: first")
    t:eq(type(AH.Held()), "boolean", "the searches say whether they're held")

    -- Flow Auctions' bar: the price beside the words, and where a purchase stands after a press.
    local row = { id = 7, name = "Bloodbelly Fish", cost = 698 }
    t:eq(H.LabelRow(row, { id = 7, cost = 640 }, "Buy 2").cost, 640, "found: the price found, not the guess")
    t:eq(H.LabelRow(row, { id = 7, cost = 640 }, "Pay 6s 40c").cost, nil, "Pay: the sum is in the words already")
    t:eq(H.LabelRow(row, nil, "Buy").cost, 698, "nothing found yet: the step's guess")
    t:ok(H.StageWords({ stage = "search" }):find("first in line", 1, true) ~= nil, "after the first press: looking it up, first in line")
    t:ok(H.StageWords({ stage = "ready", commodity = true, qty = 2 }):find("press again", 1, true) ~= nil, "found: press again")
    t:ok(H.StageWords(nil):find("mail", 1, true) ~= nil, "done: it comes by mail")
end)

ns:Register("test", "auction buy: the buy log's checks catch a loop, a list that didn't follow and a slow scan, not normal buying", function(t)
    local BL, T, AH = ns.buyLog, ns.trader, ns.auction
    local function ev(kind, id, at) return { kind = kind, id = id, at = at } end
    -- The reported pattern: Bloodbelly Fish looked up again and again, nothing bought.
    local loop = { ev("search", 1, 0), ev("search", 1, 60), ev("search", 1, 120) }
    t:eq(BL.Loop(loop, 1, 130), 3, "three look-ups in two minutes with nothing bought: a loop")
    t:eq(BL.Loop(loop, 2, 130), nil, "another item: not")
    t:eq(BL.Loop({ ev("search", 1, 0), ev("search", 1, 60) }, 1, 70), nil, "two: not yet")
    t:eq(BL.Loop({ ev("search", 1, 0), ev("bought", 1, 30), ev("search", 1, 60), ev("search", 1, 90) }, 1, 100), nil, "a purchase between: not a loop")
    t:eq(BL.Loop({ ev("search", 1, 0), ev("search", 1, 200), ev("search", 1, 400) }, 1, 410, 300), nil, "spread over more than five minutes: not")
    -- Normal buying: one look-up an item, each bought.
    local normal = { ev("search", 1, 0), ev("bought", 1, 20), ev("search", 2, 30), ev("bought", 2, 50), ev("search", 3, 60), ev("search", 1, 70) }
    t:ok(not BL.Loop(normal, 1, 80) and not BL.Loop(normal, 2, 80) and not BL.Loop(normal, 3, 80), "normal buying: no loop")

    -- A route row still shown after its need is met.
    local shown = { { id = 1, kind = "route", name = "A" }, { id = 2, kind = "route", name = "B" }, { id = 3, kind = "vendor", name = "C" } }
    local stale = T.Stale(shown, { { id = 2, qty = 1 } })
    t:ok(#stale == 1 and stale[1].id == 1, "the met one is caught; the one still needed and the deal aren't")
    t:eq(#T.Stale(shown, { { id = 1, qty = 1 }, { id = 2, qty = 1 } }), 0, "all still needed: nothing caught")

    -- A slow scan.
    t:ok(AH.SlowWords("your bags' look-ups", 120, 90) ~= nil, "over the limit: said")
    t:eq(AH.SlowWords("your bags' look-ups", 60, 90), nil, "under it: nothing")
    t:eq(AH.SlowWords("the whole list", nil, 90), nil, "no time known: nothing")

    -- The game's own lines are read from its format strings.
    local p = BL.Pattern("You won an auction for %s")
    t:ok(p and ("You won an auction for Bloodbelly Fish"):find(p) ~= nil, "the game's 'won' line is known")
    t:ok(not ("Your auction of X sold"):find(p), "and nothing else")
    -- (26.52.62) A line the game hides from add-ons is left alone, never looked into.
    local line = tostring(_G.ERR_AUCTION_BID_PLACED or "")
    local kept, hide = 0, true
    swaps({ { ns.api, "Safe", function(v) if not hide then return v end end }, { BL, "Add", function() kept = kept + 1 end } }, function()
        t:ok(pcall(BL.SystemLine, line), "a hidden line from the game: no error")
        t:eq(kept, 0, "and it isn't looked into")
        hide = false
        BL.SystemLine(line)
        if line ~= "" then t:eq(kept, 1, "one the game shows is kept") end
    end)
    -- A search's answer in words: listings, the cheapest, what was picked.
    local words = T.AnswerWords({ { unit = 300, qty = 5 }, { unit = 320, qty = 3 } }, { qty = 2, cost = 600 }, 1047, 1.2)
    t:ok(words:find("2 listing(s), 8 listed", 1, true) and words:find("picked 2", 1, true), "an answer's line: " .. words)
end)

ns:Register("test", "click: auction buy: a press looks it up first in line, asks the price for what's still needed, and refuses past the need", function(t)
    local T = ns.trader
    if T.IsOpen() then return end   -- (at an auction house a press would really buy)
    local job = T.job
    local searched, quotes, paid = {}, {}, {}
    local left = 2
    local row = { id = 990101, name = "Test Fish", kind = "route", qty = 2, need = 2, limit = 1000, max = 2 }
    T.job = nil
    swaps({
        { T, "IsOpen", function() return true end },
        { T, "Has", function() return { search = true, commodity = true, item = true } end },
        { T, "SlotReady", function() return true end },
        { T, "Search", function(id) searched[#searched + 1] = id return true, "first in line" end },
        { T, "Quote", function(id, qty) quotes[#quotes + 1] = { id, qty } return true end },
        { T, "Pay", function(id, qty) paid[#paid + 1] = { id, qty } return true end },
        { T, "CancelQuote", function() end },
        { T, "LeftOf", function() return left, 2, { coming = 2 - left } end },
    }, function()
        local ok = T:Click(row)
        t:ok(ok and T.job and T.job.stage == "search" and searched[1] == 990101, "press 1: looks it up, first in line")
        t:eq(T.job and T.job.max, 2, "for no more than still needed")
        -- The game's answer: five listed at 3c (a price any character can pay).
        T._Results({ { unit = 3, qty = 5 } }, true)
        t:ok(T.job and T.job.stage == "ready" and T.job.qty == 2 and T.job.cost == 6, "the answer: 2 picked of the 5 listed")
        -- Meanwhile one came another way: press 2 asks the price of 1, not 2.
        left = 1
        ok = T:Click(row)
        t:ok(ok and quotes[1] and quotes[1][2] == 1 and T.job.stage == "quoting", "press 2: asks the price of the 1 still needed")
        T.Priced(3, 3)
        t:ok(T.job and T.job.stage == "quoted" and T.job.total == 3, "the game's price: ready to pay")
        -- And then it was met: press 3 refuses, says you have it, pays nothing.
        left = 0
        local did, why = T:Click(row)
        t:ok(not did and tostring(why):find("You already have 2 of 2 Test Fish", 1, true) ~= nil, "press 3, the need met: 'you already have 2 of 2': " .. tostring(why))
        t:eq(#paid, 0, "and nothing is paid")
        t:eq(T.job, nil, "the purchase is dropped")
        -- A new press on a met need doesn't even look it up.
        did = T:Click(row)
        t:ok(not did and #searched == 1, "a met need: no look-up")
    end)
    -- The auction house shut: refused with the reason.
    swaps({ { T, "IsOpen", function() return false end } }, function()
        local did, why = T:Click(row)
        t:ok(not did and tostring(why):find("Open the auction house", 1, true) ~= nil, "the auction house shut: refused, saying why")
    end)
    T.job = job
end)

ns:Register("test", "click: Flow Auctions' Buy for my route says why it can't, on the button and after a press", function(t)
    local H, T = ns.auctionHub, ns.trader
    if InCombatLockdown() or T.IsOpen() then return end
    local putBack = H.Keep()
    local job = T.job
    T.job = nil
    swaps({
        { T, "Needs", function() return { { id = 990102, name = "Test Fish", kind = "route", qty = 2, need = 2, cost = 698 } }, {} end },
    }, function()
        local okS = pcall(H.Show, H, "sum")
        local f = H._Frame()
        t:ok(okS and f and f.next:IsShown(), "the Summary's Buy for my route is there")
        if not f then return end
        pcall(H.PaintButtons)
        t:ok(not f.next:IsEnabled() and tostring(f.next.flowWhy):find("Open the auction house", 1, true) ~= nil,
            "away from the auction house: greyed, its tooltip says why: " .. tostring(f.next.flowWhy))
        local okC = pcall(f.next:GetScript("OnClick"), f.next)
        t:ok(okC and tostring(f.status:GetText()):find("Open the auction house", 1, true) ~= nil,
            "a press anyway: the status line says why, not 'Flow reading prices': " .. tostring(f.status:GetText()))
    end)
    T.job = job
    putBack()
end)
