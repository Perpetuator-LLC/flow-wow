-------------------------------------------------------------------------------
-- Flow - Items/BuyLog.lua
-- What Flow did at the auction house to buy something, with timings, kept
-- across a reload, and the odd patterns in it noted as problems (26.51.41).
--
-- "It's trying to buy the blood belly fish, and it keeps saying that there's
-- 5 things to buy, and then it must scan ... it says quoting, and then it
-- comes back and doesn't really have anything figured out ... It still says
-- 5 things to do. And then sometimes it yells at me and says it can't do
-- this while it's scanning ... after I buy things on the buy window, it
-- doesn't update ... I don't know if I'm overbuying stuff. Make sure that
-- you're capturing all the data so you can see exactly what's going on."
--
-- Nothing of that visit could be read afterwards: Flow Trader wrote a line or
-- two to the 400-line log, which a reload's self-tests fill. Now:
--   * every buy action has its own log, per character, the last BL.SESSIONS
--     sessions of BL.LINES lines each: each click and what it did (or why it
--     was refused), each search sent and answered (how many listings, the
--     cheapest, how long it took), each quote and the price chosen, each
--     payment and what the game said, the scan of your bags and the whole
--     list (start, end, seconds), the game's own errors while the window is
--     open, and the route's buy list before and after a purchase. The
--     diagnostics' "--- auction house actions" prints it.
--   * what you bought and is on its way by mail is counted as yours (BL.Coming)
--     until the mailbox shows it, so a buy step comes off the list at once and
--     a quest's buy stops at what the quest needs (Trader.lua T.LeftOf).
--   * the patterns that mean something is wrong go on Flow's problems list
--     (Problems.lua), read at every diagnostics read without anyone telling:
--       - the same item looked up BL.LOOP_MIN times in BL.LOOP_SECS with nothing bought
--       - a buy row still shown after its need is met
--       - a scan of your bags or the whole list taking over BL.SLOW_SCAN / BL.SLOW_FULL seconds
--       - a search for a purchase with no answer in BL.SLOW_SEARCH seconds
--       - a game error or a refusal right after a click the button allowed
--       - buying past what a step needed
-- Only game words go in: item numbers and names, prices, counts, the game's
-- error text. Never a player's name.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local BL = {}
ns.buyLog = BL

BL.SESSIONS = 3        -- sessions kept
BL.LINES = 250         -- lines a session
BL.LOOP_MIN = 3        -- the same item looked up this many times ...
BL.LOOP_SECS = 300     -- ... within this many seconds, with nothing bought: a loop
BL.SLOW_SCAN = 90      -- seconds: your bags' look-ups taking longer than this
BL.SLOW_FULL = 150     -- seconds: the whole list, asked to read
BL.SLOW_SEARCH = 10    -- seconds: a purchase's search with no answer
BL.ERROR_AFTER = 3     -- seconds: a game error this soon after a click is that click's
BL.RECENT = 80         -- events kept in memory for the checks

ns:OnLoad(function(saved) saved.buyLog = saved.buyLog or {} end)
ns:PerCharacter("buyLog")   -- (your purchases, your mail: this character's)

local function store()
    ns.db.buyLog = ns.db.buyLog or {}
    local s = ns.db.buyLog
    s.sessions = s.sessions or {}
    s.coming = s.coming or {}
    return s
end
local function testing() return ns.tests and ns.tests.running end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Pure: how many times item `id` was looked up in the last `secs` seconds with nothing of it bought since
-- the first of them. recent: { { kind, id, at } }, oldest first; kinds "search" and "bought". -> n
function BL.LoopCount(recent, id, now, secs)
    secs = secs or BL.LOOP_SECS
    local n = 0
    for _, e in ipairs(recent or {}) do
        if e.id == id and (now - (e.at or 0)) <= secs then
            if e.kind == "bought" then n = 0
            elseif e.kind == "search" then n = n + 1 end
        end
    end
    return n
end
-- Pure: is that a loop? -> n when it is (nil: not)
function BL.Loop(recent, id, now, secs, min)
    local n = BL.LoopCount(recent, id, now, secs)
    return n >= (min or BL.LOOP_MIN) and n or nil
end

-- Pure: the rows still shown whose need is met. rows: { { id, name, need } }; leftOf(row) -> what's still
-- to buy (nil: no need to count, a deal). -> { row, ... }
function BL.StillShown(rows, leftOf)
    local out = {}
    for _, r in ipairs(rows or {}) do
        local left = leftOf(r)
        if left and left <= 0 then out[#out + 1] = r end
    end
    return out
end

-- Pure: what you hold of an item in words. parts: { bags, bank, mail, coming }; -> "1 in your bags, 1 on
-- its way by mail" ("none" when nothing).
function BL.HeldWords(parts)
    parts = parts or {}
    local out = {}
    if (parts.bags or 0) > 0 then out[#out + 1] = parts.bags .. " in your bags" end
    if (parts.bank or 0) > 0 then out[#out + 1] = parts.bank .. " in your bank" end
    if (parts.mail or 0) > 0 then out[#out + 1] = parts.mail .. " in your mailbox" end
    if (parts.coming or 0) > 0 then out[#out + 1] = parts.coming .. " bought, on its way by mail" end
    return #out > 0 and table.concat(out, ", ") or "none"
end
-- Pure: the words when a step's need is met. -> "You already have 2 of 2 Bloodbelly Fish (2 bought, on its
-- way by mail): not buying more."
function BL.EnoughWords(name, have, need, parts)
    return string.format("You already have %d of %d %s (%s): not buying more.", have or 0, need or 0, tostring(name or "of it"), BL.HeldWords(parts))
end

-- Pure: a purchase still on its way, crossed off by the mailbox. entry: { n, box (the mailbox's count when
-- it was bought), bags (your bags' then) }; box: the mailbox's count now; bags: your bags' now (26.52.30: a letter
-- taken before Flow read it is in your bags, not in the mailbox). -> true when it's all there
function BL.Arrived(entry, box, bags)
    local got = (box or 0) - (entry.box or 0)
    if bags and entry.bags then got = got + math.max(0, bags - entry.bags) end
    return got >= (entry.n or 0)
end
-- Pure (26.52.30): how many of an item left the mailbox after its last read: your bags hold that many more.
function BL.TookOf(before, now, inBox)
    return math.max(0, math.min((now or 0) - (before or 0), inBox or 0))
end

-- Pure: the bought amounts of items on their way. coming: { [id] = { n, ... } } -> n for id
function BL.ComingOf(coming, id) local e = coming and coming[id] return e and e.n or 0 end

-------------------------------------------------------------------------------
-- The log
-------------------------------------------------------------------------------
BL.recent = {}
BL.session = nil
local startedAt
local function session()
    if BL.session then return BL.session end
    local s = store()
    local all = s.sessions
    all[#all + 1] = { at = time(), v = ns.Version and ns.Version() or "?", lines = {} }
    while #all > BL.SESSIONS do table.remove(all, 1) end
    BL.session, startedAt = all[#all], GetTime()
    return BL.session
end
-- A problem for the list ("--- problems"), noted once and counted (Problems.lua).
function BL.Problem(where, text)
    if testing() then return nil end
    BL.problems = (BL.problems or 0) + 1
    local line = "problem noted: " .. tostring(where) .. ": " .. tostring(text)
    local ses = session()
    ses.lines[#ses.lines + 1] = date("%H:%M:%S") .. " " .. line
    if ns.problems and ns.problems.Note then return ns.problems.Note("auction", where, text) end
    return nil
end
-- One action. kind: what it was (click, search, answer, quote, pay, bought, refused, error, scan, list,
-- game); text: what happened; id: the item (for the checks). Kept in this character's log (not while the
-- self-tests run: they never write into your log) and to Flow's own log.
function BL.Add(kind, text, id)
    local now = GetTime()
    local r = BL.recent
    r[#r + 1] = { kind = kind, id = id, at = now }
    while #r > BL.RECENT do table.remove(r, 1) end
    if testing() then return end
    ns:Log("buy", tostring(kind) .. ": " .. tostring(text))
    local ses = session()
    ses.lines[#ses.lines + 1] = string.format("%s +%.1fs %s: %s", date("%H:%M:%S"), now - (startedAt or now), tostring(kind), tostring(text))
    if #ses.lines > BL.LINES then table.remove(ses.lines, 1); ses.cut = (ses.cut or 0) + 1 end
    -- The loop: the same item looked up again and again with nothing bought.
    if kind == "search" and id then
        local n = BL.Loop(r, id, now)
        if n then BL.Problem("buy loop", string.format("item %d looked up %d times in %d min with nothing bought", id, n, math.floor(BL.LOOP_SECS / 60))) end
    end
end
-- A click on a buy button, so a game error just after it is known as that click's.
BL.lastClick = nil
function BL.Clicked(text, id)
    BL.lastClick = { at = GetTime(), text = text, id = id }
    BL.Add("click", text, id)
end

-------------------------------------------------------------------------------
-- What you hold of an item, and what's on its way by mail
-------------------------------------------------------------------------------
-- The mailbox's count of an item at its last read (Ledger.lua's L.ReadMailbox), by ID or name.
function BL.MailCount(id, name)
    local box = ns.db and ns.db.ledger and ns.db.ledger.mailbox
    local n = 0
    for _, l in ipairs(box and box.letters or {}) do
        for _, it in ipairs(l.items or {}) do
            if (id and it.id == id) or (name and it.name == name) then n = n + (it.count or 1) end
        end
    end
    -- (26.52.30) Less what you took out after that read, before closing the mailbox (BL.MailClosed).
    local took = ns.db and ns.db.buyLog and ns.db.buyLog.took
    if n > 0 and id and took and box and took.at == box.at then n = math.max(0, n - (took.n[id] or 0)) end
    return n
end
local function bagsOf(id) return A.Count and tonumber(A.Count(id)) or 0 end
-- (26.52.30) Is anything in your mailbox, or on its way?
function BL.AnyMail()
    if next(store().coming) then return true end
    local box = ns.db and ns.db.ledger and ns.db.ledger.mailbox
    for _, l in ipairs(box and box.letters or {}) do if l.items and #l.items > 0 then return true end end
    return false
end
-- (26.52.30) What the mailbox holds changed: the route's buy steps are worked out again.
local function replan(why)
    if testing() then return end
    local N = ns.nav
    if N and N.RequestCollect then pcall(N.RequestCollect, why) end
end
-- The mailbox was just read (Ledger.lua L.ReadMailbox): your bags' counts of what's in it.
function BL.Snap()
    local box = ns.db and ns.db.ledger and ns.db.ledger.mailbox
    local s = { at = box and box.at, n = {} }
    for _, l in ipairs(box and box.letters or {}) do
        for _, it in ipairs(l.items or {}) do if it.id then s.n[it.id] = bagsOf(it.id) end end
    end
    BL.snap = s
    -- (After every read, so what arrived is crossed off and the route follows: a timer of its own could look before it.)
    if not testing() then C_Timer.After(0.1, function() pcall(BL.MailRead); replan("the mailbox was read") end) end
end
-- The mailbox closed: Flow reads it again only once its updates have settled, so letters emptied and the mailbox shut
-- at once were counted as still there. What your bags hold more than at the last read came out of it.
function BL.MailClosed()
    if testing() then return end
    local s, box = BL.snap, ns.db and ns.db.ledger and ns.db.ledger.mailbox
    if s and box and s.at == box.at then
        local n = {}
        store().took = nil
        for id, before in pairs(s.n) do
            local k = BL.TookOf(before, bagsOf(id), BL.MailCount(id))
            if k > 0 then n[id] = k end
        end
        if next(n) then store().took = { at = box.at, n = n } end
    end
    BL.MailRead()
    replan("the mailbox closed")
end
function BL.Coming(id) return BL.ComingOf(store().coming, id) end
-- Bought through Flow: counted as yours until the mailbox shows it. (A payment is counted when it's sent;
-- one the game then turns down is taken off again: n below 0.)
function BL.AddComing(id, n, name)
    if not (id and n and n ~= 0) or testing() then return end
    local c = store().coming
    local e = c[id]
    if e then
        e.n, e.at = e.n + n, time()
        if e.n <= 0 then c[id] = nil end
    elseif n > 0 then
        c[id] = { n = n, at = time(), name = name, box = BL.MailCount(id, name), bags = bagsOf(id) }
    end
    replan("bought at the auction house")
    BL.Add("coming", string.format("%s%d x %s: %d on its way by mail", n > 0 and "+" or "", n, tostring(name or id), c[id] and c[id].n or 0), id)
end
-- The mailbox was read: what arrived is in its count now. (A week on, whatever's left is forgotten; and so is what a
-- mailbox read over BL.MAIL_LATE after the purchase doesn't show: it came, and you took it.)
BL.MAIL_LATE = 7200
function BL.MailRead()
    local c = store().coming
    local box = ns.db and ns.db.ledger and ns.db.ledger.mailbox
    for id, e in pairs(c) do
        if BL.Arrived(e, BL.MailCount(id, e.name), bagsOf(id)) or time() - (e.at or 0) > 7 * 86400
            or (box and (box.at or 0) > (e.at or 0) + BL.MAIL_LATE) then
            BL.Add("mail", string.format("%d x %s bought earlier has come by mail", e.n or 0, tostring(e.name or id)), id)
            c[id] = nil
        end
    end
end
-- Everything you hold of an item. -> parts { bags, bank, mail, coming }
function BL.Held(id, name)
    local parts = { bags = 0, bank = 0, mail = BL.MailCount(id, name), coming = BL.Coming(id) }
    local HC = ns.haveCount
    if HC and HC.Counts then
        local ok, bags, bank = pcall(HC.Counts, id)
        if ok then parts.bags, parts.bank = tonumber(bags) or 0, tonumber(bank) or 0 end
    end
    return parts
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------
local function ahOpen() return ns.auction and ns.auction.IsOpen and ns.auction.IsOpen() end
-- An error the game showed (its own words) while the auction house is open; right after a buy click it's
-- that click's, and the button should have stopped it.
function BL.GameError(msg)
    if not ahOpen() then return end
    msg = ns.api and ns.api.Safe and ns.api.Safe(msg) or msg
    if type(msg) ~= "string" or msg == "" then return end
    local c = BL.lastClick
    local after = c and (GetTime() - c.at) or nil
    BL.Add("error", string.format("the game said \"%s\"%s", msg, after and after <= BL.ERROR_AFTER and string.format(" %.1f s after the click \"%s\"", after, tostring(c.text)) or ""), c and c.id)
    if after and after <= BL.ERROR_AFTER then BL.Problem("buy button", "the game said \"" .. msg .. "\" after a buy click") end
end
ns:On("UI_ERROR_MESSAGE", function(_, msg) BL.GameError(msg) end)
ns:On("AUCTION_HOUSE_SHOW_ERROR", function(err) BL.GameError("auction house error " .. tostring(err)) end)
ns:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID) BL.Add("game", "purchase completed (auction " .. tostring(auctionID) .. ")") end)
ns:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() if ahOpen() then BL.Add("game", "the game dropped a throttled message (too many at once)") end end)
-- The game's lines about auctions ("You won an auction for Bloodbelly Fish"), from its own format strings.
local SYSTEM = { "ERR_AUCTION_WON_S", "ERR_AUCTION_BID_PLACED", "ERR_AUCTION_STARTED", "ERR_AUCTION_DATABASE_ERROR", "ERR_AUCTION_HIGHER_BID", "ERR_AUCTION_MIN_BID" }
-- Pure: a format string as a pattern ("You won an auction for %s" -> "^You won an auction for (.+)$").
function BL.Pattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end
ns:On("CHAT_MSG_SYSTEM", function(msg)
    msg = ns.api and ns.api.Safe and ns.api.Safe(msg) or msg
    if type(msg) ~= "string" then return end
    for _, g in ipairs(SYSTEM) do
        local p = BL.Pattern(_G[g])
        if p and msg:find(p) then BL.Add("game", msg) return end
    end
end)
ns:On("MAIL_CLOSED", function() C_Timer.After(0.6, function() pcall(BL.MailClosed) end) end)
ns:On("AUCTION_HOUSE_SHOW", function() BL.Add("open", "the auction house opened") end)
ns:On("AUCTION_HOUSE_CLOSED", function() BL.lastClick = nil; BL.Add("close", "the auction house closed") end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function BL.Lines()
    local s = ns.db and ns.db.buyLog
    local all = s and s.sessions or {}
    local out = {}
    local coming = {}
    for id, e in pairs(s and s.coming or {}) do coming[#coming + 1] = string.format("%d x %s [%d] (bought %s)", e.n or 0, tostring(e.name or "?"), id, date("%d %b %H:%M", e.at or 0)) end
    table.sort(coming)
    out[1] = string.format("Flow: auction house actions: %d session(s) kept (26.51.41); on their way by mail: %s", #all, #coming > 0 and table.concat(coming, "; ") or "nothing")
    for i = #all, 1, -1 do
        local ses = all[i]
        out[#out + 1] = string.format("  session from %s on %s: %d line(s)%s", date("%d %b %H:%M", ses.at or 0), tostring(ses.v), #(ses.lines or {}),
            ses.cut and string.format(", the first %d cut", ses.cut) or "")
        for _, l in ipairs(ses.lines or {}) do out[#out + 1] = "    " .. l end
    end
    return out
end
ns.commands.buylog = function()
    for i, l in ipairs(BL.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
