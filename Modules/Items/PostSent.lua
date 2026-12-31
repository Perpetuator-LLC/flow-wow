-------------------------------------------------------------------------------
-- Flow - Items/PostSent.lua
-- A post counts once the auction house has taken it (26.52.35).
--
-- "Let's say I have 4 items, and I'll say I want to do 4 stacks of 1 each ... when I hit post 1 of 4, 2 of 4, 3 of 4,
-- or 4 of 4 at the end, I still have 2 left." Flow counted a post as made as soon as the game's posting call came back
-- without an error. That only means the message was handed over: the auction house takes one message at a time, and one
-- sent while it's busy is dropped (AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED). On 24 Dec 2026, 08:37, five posts were
-- called, three messages dropped and three auctions made; Flow counted five, and the ladder went past two rungs.
--
-- So now, for every post, Flow's and the game's own window's:
--   * PS.Block: nothing is sent while the last one waits for its answer, or while the message slot is busy (the
--     game's own Sell page asks the same: IsThrottledMessageSystemReady). The buttons grey for that moment.
--   * PS.Hold: while you post, Flow's own look-ups wait, so they can't take the slot from your next press.
--   * PS.Sent keeps what was sent. AUCTION_HOUSE_AUCTION_CREATED (with the auction's number) confirms it. A dropped
--     message or an error only makes it suspect: those events don't say which message they're about. A moment later
--     (or after PS.WAIT seconds with no answer) your bags decide: the things gone, it went up; still there, it didn't.
--   * An answer that comes after that still counts, once (each auction number is used once, and a post never counts
--     more than it sent).
--   * Only then does it go in the ledger, the post log, the item's record, the experiments and the ladder
--     (P.Record in Posting.lua, X.NotePost in Experiments.lua).
-- Each step is a "post" line in the auction house action log (BuyLog.lua).
-- From Blizzard's own auction house code for this client (1.60.1, 22 Dec 2026): the posting calls return true when they
-- want a confirmation (ConfirmPostCommodity, ConfirmPostItem, the same values again); the game then also fires
-- AUCTION_HOUSE_POST_WARNING, or AUCTION_HOUSE_POST_ERROR when it won't take that price at all.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local PS = {}
ns.postSent = PS

PS.WAIT = 5            -- seconds for the auction house to answer
PS.LOOK = 1.5          -- seconds after a dropped message or an error before your bags decide
PS.LATE = 60           -- seconds an answer may still come after that and count
PS.PRESS_HOLD = 4      -- seconds after a press Flow's other look-ups wait (your next press needs the slot)
PS.HOVER_HOLD = 15     -- seconds they wait, at most, while you point at a Post button
PS.PLACED_HOLD = 8     -- seconds they wait after you put something in the game's own sell slot (26.53.36)
PS.BUSY_MAX = 10       -- seconds the buttons stay greyed for a busy slot, at most
PS.PURSE_WAIT = 2      -- seconds after a post went up in which its deposit may still leave your purse (26.53.73)
PS.WAITING = "waiting for the auction house to answer the last one"
PS.BUSY = "the auction house is busy for a moment: press again"
PS.FAILED = "The auction house was busy: that one didn't go up. Press again."

PS.sent = {}      -- waiting for an answer, oldest first
PS.done = {}      -- decided in the last PS.LATE seconds: a late answer may still be about one
PS.seen = {}      -- auction numbers used: { [auctionID] = true }

-- The game's parts, as Flow's own (the self-tests stand in for these).
function PS.Now() return GetTime() end
function PS.After(sec, fn) if C_Timer and C_Timer.After then C_Timer.After(sec, fn) end end
function PS.Bags(id) return A.Count and tonumber(A.Count(id)) or nil end
function PS.Money() return GetMoney and tonumber(A.Safe(GetMoney())) or nil end
function PS.SlotFree() local AH = ns.auction return not (AH and AH.Ready) or AH.Ready() end
-- What an auction number is, when the game says: { id, price } (each, or the whole auction's), or nil.
function PS.Info(aid)
    local CA = C_AuctionHouse
    if not (CA and CA.GetAuctionInfoByID and aid) then return nil end
    local ok, info = pcall(CA.GetAuctionInfoByID, aid)
    if not (ok and type(info) == "table") then return nil end
    local id = type(info.itemKey) == "table" and tonumber(A.Safe(info.itemKey.itemID)) or nil
    return id and { id = id, price = tonumber(A.Safe(info.buyoutAmount)) } or nil
end

local function log(text, id)
    local BL = ns.buyLog
    if BL and BL.Add then pcall(BL.Add, "post", text, id) end
end
local function words(rec) return string.format("%d x %s at %d", rec.qty, tostring(rec.name), rec.each or 0) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- How many of what a post sent have left your bags. before, now: how many you carried then and now. (nil: unknown)
function PS.Gone(before, now, qty)
    if not (before and now) then return nil end
    return math.max(0, math.min(qty or 0, before - now))
end
-- Does an auction the game names stand for this post? Its price may be each or the whole auction's.
function PS.Fits(rec, info)
    if not info then return true end
    if info.id ~= rec.id then return false end
    if not (info.price and rec.each) then return true end
    return info.price == rec.each or info.price == rec.each * rec.qty
end
-- Which post an "auction made" answer is about. sent: waiting, oldest first; done: decided a moment ago, oldest first;
-- info: PS.Info's (nil: the game doesn't say); gone(rec) -> how many of it left your bags. -> the post, or nil
--   1. one waiting whose things have left your bags;
--   2. one counted by your bags with its answer still to come (so that answer isn't given to the next post);
--   3. the oldest waiting;
--   4. one that was given up on: the latest (it went up after all).
function PS.Pick(sent, done, info, gone)
    local first
    for _, r in ipairs(sent) do
        if PS.Fits(r, info) then
            first = first or r
            if (gone(r) or 0) > (r.heard or 0) then return r end
        end
    end
    for _, r in ipairs(done) do if PS.Fits(r, info) and (r.counted or 0) > (r.heard or 0) then return r end end
    if first then return first end
    for i = #done, 1, -1 do
        local r = done[i]
        if PS.Fits(r, info) and (r.counted or 0) < r.qty then return r end
    end
    return nil
end
-- The auction house's errors that can be about a post (Enum.AuctionHouseError), in words. The others (a higher bid,
-- your own bid, too many favorites) are about buying.
PS.ERRORS = {
    [0] = "you don't have the money for the deposit", [4] = "it wasn't found in your bags", [7] = "it was busy",
    [8] = "it's unavailable", [10] = "it had an error of its own", [12] = "you don't hold that many",
    [25] = "the item isn't available", [26] = "it's bound to your account",
}
for i = 13, 22 do PS.ERRORS[i] = "it doesn't take that item" end
PS.ERRORS[5], PS.ERRORS[6] = "your account can't use it", "your account can't use it"

-------------------------------------------------------------------------------
-- Before a post
-------------------------------------------------------------------------------
-- A press of a Post button (Flow's look-ups wait a little: your next press needs the slot).
function PS.Press() PS.pressedAt = PS.Now() end
-- Pointing at a Post button: about to press.
function PS.Hover(on) PS.hoverAt = on and PS.Now() or nil end
-- (26.53.36) The game's own Sell page, the same: something put in its sell slot (PostPick.lua K.Follow), or the mouse on
-- its button. Only Flow's own buttons held the look-ups back; there, a press went out beside them.
function PS.Placed() PS.placedAt = PS.Now() end
function PS.OverGamePost()
    local game = _G.AuctionHouseFrame
    for _, page in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
        local ok, over = pcall(function() return game[page].PostButton:IsVisible() and game[page].PostButton:IsMouseOver() end)
        if ok and over then return true end
    end
    return false
end
-- May a post go now? -> nil, or why not
function PS.Block()
    if #PS.sent > 0 then return PS.WAITING end
    if not PS.SlotFree() then
        if not PS.busyAt then log("a press while the game's message slot was busy: not sent") end
        PS.busyAt = PS.Now()
        PS.Watch()
        return PS.BUSY
    end
    PS.busyAt = nil
    return nil
end
-- Why the Post buttons are greyed now (nil: they aren't).
function PS.Waiting()
    if #PS.sent > 0 then return PS.WAITING end
    if PS.busyAt then
        if PS.Now() - PS.busyAt < PS.BUSY_MAX and not PS.SlotFree() then return PS.BUSY end
        PS.busyAt = nil
    end
    return nil
end
local function paint()
    local P = ns.posting
    if P and P.PaintPosts then pcall(P.PaintPosts) end
end
-- The slot was busy at a press: the buttons come back as soon as it's free.
function PS.Watch()
    if PS.watching then return end
    PS.watching = true
    PS.After(0.2, function()
        PS.watching = nil
        if PS.busyAt and PS.Waiting() then PS.Watch() else paint() end
    end)
end
-- What Flow's look-ups wait for (Auction.lua AH.holds). kind: who asked for the next one. While a post waits for its
-- answer nothing goes; while you're posting, only what you pressed for does (a purchase's, a post's own price).
-- (26.53.36) And with nothing in the list ready to post, the prices it waits for: held back by the mouse on a greyed
-- Post button, neither would ever go.
function PS.Hold(kind)
    if #PS.sent > 0 then return true, "a post is waiting for its answer" end
    if kind == "buy" or kind == "post" then return false end
    local now = PS.Now()
    PS.overAt = PS.OverGamePost() and (PS.overAt or now) or nil
    if PS.overAt and now - PS.overAt < PS.HOVER_HOLD then return true, "you're about to post" end
    if PS.placedAt and now - PS.placedAt < PS.PLACED_HOLD then return true, "you're about to post" end
    local P = ns.posting
    if kind == "sell" and P and P.live == 0 then return false end
    if PS.pressedAt and now - PS.pressedAt < PS.PRESS_HOLD then return true, "you're posting" end
    if PS.hoverAt and now - PS.hoverAt < PS.HOVER_HOLD then return true, "you're about to post" end
    return false
end
if ns.auction and ns.auction.holds then ns.auction.holds.post = function(kind) return PS.Hold(kind) end end

-------------------------------------------------------------------------------
-- After it
-------------------------------------------------------------------------------
local function look(rec, sec)
    rec.due = PS.Now() + sec
    PS.After(sec, function() PS.Check(rec) end)
end
-- (26.53.73) What a post really cost. The quote and what came back with a sale don't agree for things that stack at the
-- neutral house: 12 Thick Leather, 1.08g quoted, 21.6s back. Either the quote is wrong or the rest is kept even when they
-- sell, and only your purse can say: your gold is read just before a post, and followed until PS.PURSE_WAIT seconds after
-- it went up. One fall in that time, no larger than the quote, is the deposit. Anything else (no change, two, a rise, the
-- post before still to pay) is written down as not known. PostLog.lua PL.Paid keeps it with the post.
-- Pure: p: { m0, m1 (before, after), moves (how often your gold changed), mixed (the post before hadn't paid yet), part (not
-- all of it went up) }; quote: the game's deposit (nil: none given). -> copper, or nil and why
function PS.PaidOf(p, quote)
    if not p.m0 then return nil, "your gold couldn't be read" end
    if p.part then return nil, "not all of it went up" end
    if p.mixed then return nil, "the post before hadn't been paid for yet" end
    if (p.moves or 0) == 0 then
        if quote == 0 then return 0 end
        return nil, "your gold didn't change in time"
    end
    if p.moves > 1 then return nil, "your gold changed more than once" end
    local paid = p.m0 - (p.m1 or p.m0)
    if paid <= 0 then return nil, "your gold went up meanwhile" end
    if quote and paid > quote + 1 then return nil, "more left your purse than the quote" end
    return paid
end
function PS.PurseStart(rec)
    local was = PS.purse
    local late = was ~= nil and was.moves == 0 and (was.rec.counted or 0) > 0 and was.rec.deposit ~= 0
    PS.PurseEnd()
    PS.purse = { rec = rec, m0 = PS.Money(), moves = 0, mixed = late or nil }
end
function PS.MoneyMoved()
    local p, m = PS.purse, PS.Money()
    if p and m and m ~= (p.m1 or p.m0) then p.m1, p.moves = m, p.moves + 1 end
end
function PS.PurseSoon(rec)
    local p = PS.purse
    if not (p and p.rec == rec) then return end
    if (rec.counted or 0) <= 0 then PS.purse = nil return end
    PS.After(PS.PURSE_WAIT, function() if PS.purse == p then PS.PurseEnd() end end)
end
function PS.PurseEnd()
    local p = PS.purse
    PS.purse = nil
    if not p or (p.rec.counted or 0) <= 0 then return nil end
    p.part = p.rec.counted < p.rec.qty or nil
    local paid, why = PS.PaidOf(p, p.rec.deposit)
    pcall(ns.postLog.Paid, p.rec, p.m0, p.m1 or p.m0, paid, why)
    return paid, why
end
ns:On("PLAYER_MONEY", function() PS.MoneyMoved() end)
ns:Register("testAside", "a post's gold", { of = function() return PS end, none = { "purse" } })
-- How many you carry, less what a post counted a moment ago still has to take out of your bags.
function PS.Before(id)
    local n = PS.Bags(id)
    if not n then return nil end
    for _, r in ipairs(PS.done) do
        if r.id == id and r.before and (r.counted or 0) > 0 and PS.Now() - (r.doneAt or 0) < PS.WAIT * 2 then n = math.min(n, math.max(0, r.before - r.counted)) end
    end
    return n
end
-- A post handed to the game. rec: { id, name, qty, each, commodity, before, src ("flow" | "game"), row, deposit, seenAt }
function PS.Sent(rec)
    rec.at, rec.t = PS.Now(), time()
    rec.house = rec.house or ns.houseFees.House()   -- (26.53.73: whose fees it pays, kept with it)
    ns.houseFees.Saw(rec.id, rec.commodity)
    PS.PurseStart(rec)
    rec.heard, rec.counted = 0, 0
    PS.sent[#PS.sent + 1] = rec
    log(string.format("sent %s%s%s", words(rec), rec.src == "game" and " (the game's own window)" or "",
        rec.row and rec.row.rungI and string.format(" (rung %d of %d)", rec.row.rungI, rec.row.rungN or 0) or ""), rec.id)
    look(rec, PS.WAIT)
    -- (What the game said during the call itself, before there was a post here to say it of.)
    local e = PS.early
    PS.early = nil
    if e and rec.src == "flow" and e.at == rec.at then PS.Suspect(e.why, e.said, e.price) end
    paint()
    return rec
end
-- Counts n more of a post: this is the one place a post goes into Flow's records. by: "game" | "bags"
function PS.Count(rec, n, by)
    n = math.min(n, rec.qty - rec.counted)
    if n <= 0 then return 0 end
    rec.counted = rec.counted + n
    local sent = { src = rec.src, by = by, aid = rec.aid, t = rec.t, house = rec.house, com = rec.commodity and true or nil, dur = rec.dur }
    -- (26.53.111: as at the house it was posted at, AH.At: a post may be decided after you walked away, and the price and the
    -- listings kept beside it are that house's.)
    local AH = ns.auction
    local house = rec.house or AH.House()
    if rec.src == "flow" then
        local P = ns.posting
        if P and P.Record then pcall(AH.At, house, P.Record, rec, n, sent) end
    else
        local X = ns.experiments
        if X and X.NotePost then pcall(AH.At, house, X.NotePost, rec.id, rec.name, n, rec.each, sent) end
    end
    return n
end
-- Decided. n: how many went up (0: none).
function PS.Settle(rec, n, by)
    for i, r in ipairs(PS.sent) do if r == rec then table.remove(PS.sent, i) break end end
    rec.doneAt = PS.Now()
    PS.done[#PS.done + 1] = rec
    while PS.done[1] and rec.doneAt - PS.done[1].doneAt > PS.LATE do table.remove(PS.done, 1) end
    -- (26.53.36: on the event's row in /flow perf, what the records take and what the window does.)
    local mark = by == "game" and ns.perf.Marker("event AUCTION_HOUSE_AUCTION_CREATED") or function() end
    mark()
    if n > 0 then PS.Count(rec, n, by) end
    PS.PurseSoon(rec)
    mark("the records")
    local took = rec.doneAt - rec.at
    if n >= rec.qty then
        log(string.format("%s went up, %.1f s after the press%s", words(rec), took, by == "bags" and " (by your bags: they've left them)" or ""), rec.id)
    else
        log(string.format("%s: %s, %.1f s after the press: %s", words(rec), rec.why or "no answer", took,
            n > 0 and string.format("%d of %d went up", n, rec.qty) or string.format("it didn't go up (you carried %s, now %s)", tostring(rec.before), tostring(PS.Bags(rec.id)))), rec.id)
    end
    local P = ns.posting
    if P and P.PostSettled then pcall(P.PostSettled, rec) end
    mark("the window")
end
-- Its time is up: your bags say whether it went. now: decide at once (you're logging out).
function PS.Check(rec, now)
    if rec.doneAt or rec.asking or (not now and PS.Now() < (rec.due or 0) - 0.05) then return nil end
    local gone = PS.Gone(rec.before, PS.Bags(rec.id), rec.qty) or 0
    -- (A stack goes up whole or not at all; single things one auction each.)
    if rec.commodity and gone < rec.qty then gone = 0 end
    local n = math.max(gone, rec.heard)
    PS.Settle(rec, n, n > rec.heard and "bags" or "game")
    return n
end
-- The game made one of your auctions. aid: its number. -> the post it's about, or nil
function PS.Created(aid)
    aid = tonumber(A.Safe(aid))
    if aid then
        if PS.seen[aid] then return nil end
        PS.seen[aid] = true
    end
    local now, done = PS.Now(), {}
    for _, r in ipairs(PS.done) do if now - r.doneAt <= PS.LATE then done[#done + 1] = r end end
    local rec = PS.Pick(PS.sent, done, PS.Info(aid), function(r) return PS.Gone(r.before, PS.Bags(r.id), r.qty) end)
    if not rec then
        log(string.format("auction %s was made, and Flow saw no post for it", tostring(aid)))
        return nil
    end
    rec.aid = rec.aid or aid
    rec.heard = math.min(rec.qty, rec.heard + (rec.commodity and rec.qty or 1))
    if not rec.doneAt then
        log(string.format("the game made auction %s, %.1f s after the press", tostring(aid), now - rec.at), rec.id)
        if rec.heard >= rec.qty then PS.Settle(rec, rec.heard, "game") else look(rec, PS.WAIT) end
    elseif rec.heard > rec.counted then
        PS.Count(rec, rec.heard - rec.counted, "game")
        rec.late = true
        log(string.format("a late answer: %s went up after all (auction %s, %.1f s after the press)", words(rec), tostring(aid), now - rec.at), rec.id)
        local P = ns.posting
        if P and P.PostSettled then pcall(P.PostSettled, rec) end
    end
    return rec
end
-- Something went wrong, and the game doesn't say with which message: your bags decide a moment later.
function PS.Suspect(why, said, price)
    local rec = PS.sent[#PS.sent]
    if not rec then
        PS.early = { at = PS.Now(), why = why, said = said, price = price }
        return nil
    end
    rec.why, rec.said, rec.badPrice = rec.why or why, rec.said or said, rec.badPrice or price
    log(string.format("%s: %s; looking at your bags in a moment", words(rec), why), rec.id)
    if PS.Now() + PS.LOOK < (rec.due or 0) then look(rec, PS.LOOK) end
    return rec
end
-- A post made in the game's own window (Experiments.lua's hooks: after the game's call has run). confirm: its second
-- step, after the game's "are you sure".
function PS.FromGame(id, name, qty, each, commodity, confirm, dur)
    if not (id and name and tonumber(each)) then return nil end
    PS.Press()   -- (26.53.36: your next one needs the slot too)
    if not confirm and PS.warnedAt == PS.Now() then return nil end   -- (it asked first, in this same moment: not sent yet)
    return PS.Sent({ id = id, name = name, qty = math.max(1, tonumber(qty) or 1), each = tonumber(each), commodity = commodity and true or nil,
        before = PS.Before(id), src = "game", dur = dur })
end
-- The game asks "are you sure" about a price: a post of its own window isn't sent until you say yes (then its second
-- step is a post of its own here). Flow's own post was confirmed in the same press.
function PS.Asked()
    PS.warnedAt = PS.Now()
    local rec = PS.sent[#PS.sent]
    if not (rec and rec.src == "game") then return nil end
    table.remove(PS.sent)
    rec.asking = true
    log(words(rec) .. ": the game asks you to confirm its price", rec.id)
    paint()
    return rec
end
-- Everything put back: the auction house closed, or a self-test done with it. The posts still waiting stay.
function PS.Unhold() PS.pressedAt, PS.hoverAt, PS.busyAt, PS.placedAt, PS.overAt = nil, nil, nil, nil, nil end

ns:On("AUCTION_HOUSE_AUCTION_CREATED", function(aid) PS.Created(aid) end)
ns:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() PS.Suspect("the game dropped a message") end)
ns:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() if PS.busyAt then PS.busyAt = nil; paint() end end)
ns:On("AUCTION_HOUSE_SHOW_ERROR", function(err)
    local said = PS.ERRORS[tonumber(A.Safe(err)) or -1]
    if said then PS.Suspect("the auction house said: " .. said, said) end
end)
ns:On("AUCTION_HOUSE_POST_ERROR", function() PS.Suspect("the game won't take that price", "it won't take that price", true) end)
ns:On("AUCTION_HOUSE_POST_WARNING", function() PS.Asked() end)
ns:On("AUCTION_MULTISELL_FAILURE", function() PS.Suspect("the game stopped partway through several") end)
ns:On("AUCTION_HOUSE_CLOSED", function() PS.Unhold(); PS.PurseEnd() end)
-- (Before the game saves: a post still waiting is decided by your bags now, or it would be lost.)
ns:On("PLAYER_LOGOUT", function()
    for i = #PS.sent, 1, -1 do pcall(PS.Check, PS.sent[i], true) end
    pcall(PS.PurseEnd)
end)
