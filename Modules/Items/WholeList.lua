-------------------------------------------------------------------------------
-- Flow - Items/WholeList.lua
-- Every auction at once: asking the game for its whole list, waiting for it, reading it (26.53.36; out of Auction.lua).
--
-- "There should be an X on the AH scanner progress bar ... it would be great if the user left and came back if it would
-- just resume where it left off from." On 28 Dec 2026 the bar never finished on two of three visits: Flow asked for the
-- whole list again 2 and 11 minutes after the first ask, the list never came, and nothing ended the wait. The game seems
-- to send it about once in 15 minutes (docs/TRADING.md: a reading of those three visits and of the public API notes, not
-- something the game says), and Flow only kept when it had last READ it whole.
--
-- So now:
--   * every ask is kept (ns.db.ah.asks, for the account, across a reload): when, how long after the ask before, whether
--     and when the list came, whether it was read. Flow asks again only WL.EVERY after the last one. The diagnostics
--     ("auction visit") say each ask and how many made that far apart were answered.
--   * a list that hasn't come after WL.WAIT seconds ends that part of the read, and says when Flow can ask again. One
--     that comes later in the visit is still read.
--   * a read that stops part-way (you left, paused, or pressed the X) keeps its place. Next time it goes on from there
--     when the game still holds the same list (as many listings, and the rows Flow kept read the same); one that came
--     after the window closed is read then too. Which it was is said in the visit's lines, since whether the game keeps
--     its list once the window closes isn't known yet.
--   * reading takes at most WL.MS a frame, and so does what follows a whole read.
-------------------------------------------------------------------------------
local _, ns = ...
local AH = ns.auction
local WL = {}
ns.wholeList = WL
local CA = C_AuctionHouse

WL.EVERY = 900         -- seconds between asks
WL.SLACK = 15          -- and this many more, to be sure
WL.WAIT = 45           -- seconds a list may take to come (it has come in 17 to 23)
WL.ASKS = 12           -- asks kept
WL.MS = 4              -- a frame's reading, in ms
WL.LEAST, WL.MOST = 25, 2000   -- listings read between two looks at the clock; a frame's most
WL.MARK_EVERY = 20000  -- a row kept every so many, to know the list again by

-- due: wanted once the searches are done; wait: the ask whose list hasn't come; askedAt: when (GetTime); old: rows of
-- the list the game held before that ask; job: the list being read (WL.Take); tasks: what follows a whole read.
local st = { gen = 0 }
WL.st = st

-- The game's parts, as Flow's own (the self-tests stand in for these).
function WL.Can() return CA ~= nil and CA.ReplicateItems ~= nil and CA.GetReplicateItemInfo ~= nil and CA.GetNumReplicateItems ~= nil end
function WL.Ask() return pcall(CA.ReplicateItems) end
function WL.Count()
    if not WL.Can() then return nil end
    local ok, n = pcall(CA.GetNumReplicateItems)
    return ok and type(n) == "number" and n or nil
end
-- One listing (i from 0) -> its item, how many, its buyout, who sells it
function WL.Row(i)
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, id = CA.GetReplicateItemInfo(i)
    return id, count, buyout, owner
end
function WL.Now() return GetTime() end
function WL.Clock() return debugprofilestop and debugprofilestop() or 0 end
function WL.After(secs, fn) if C_Timer and C_Timer.After then ns.perf.Later(secs, fn) end end

function WL.Asks()
    ns.db.ah.asks = ns.db.ah.asks or {}
    return ns.db.ah.asks
end
local function ago(secs) return AH.Ago(math.max(0, secs)) end

-------------------------------------------------------------------------------
-- What to do about the whole list now
-------------------------------------------------------------------------------
-- Rows of the list the game holds, to know it again by: { { i, id, count, buyout } }.
function WL.MarkOf(i)
    local ok, id, count, buyout = pcall(WL.Row, i)
    return ok and { i, id, count, buyout } or nil
end
function WL.SameRows(marks, tail)
    local function same(m)
        local now = WL.MarkOf(m[1])
        return now ~= nil and now[2] == m[2] and now[3] == m[3] and now[4] == m[4]
    end
    for _, m in ipairs(marks or {}) do if not same(m) then return false end end
    return tail == nil or same(tail)
end
-- Pure. o: { now, house, n (listings the game holds), last (the last ask), lastFull (when a list was last read whole,
-- from before asks were kept), job, same (the game still holds the job's list) }.
-- -> "resume" (go on where it stopped), "read" (a list Flow asked for is there, unread), "wait" (it's on its way),
--    "ask", or "later" and when; then true when a list left part-way is gone
function WL.Plan(o)
    local last, job, gone = o.last, o.job, false
    if job and job.house == o.house and o.now - job.at < WL.EVERY then
        if o.same then return "resume" end
        gone = true
    end
    if last and last.house == o.house and not last.done and o.now - last.at < WL.EVERY then
        local n = o.n or 0
        if not gone and n > 0 and (last.n and n == last.n or not last.n and n ~= (last.n0 or 0)) then return "read" end
        if not (last.n or last.none) and o.now - last.at < WL.WAIT then return "wait" end
        if last.n then gone = true end
    end
    local from = last and last.at or o.lastFull
    local nextAt = from and from + WL.EVERY + WL.SLACK
    -- (A clock set back: never held for longer than one wait.)
    if not nextAt or o.now >= nextAt or nextAt - o.now > WL.EVERY + WL.SLACK then return "ask", nil, gone end
    return "later", nextAt, gone
end
function WL.Choose(now)
    if not WL.Can() then return "no" end
    local asks, job, n = WL.Asks(), st.job, WL.Count()
    if job and job.over then job = nil end
    return WL.Plan({ now = now or time(), house = (AH.RealmKey()), n = n, last = asks[#asks], lastFull = ns.db.ah.lastFull, job = job,
        same = job ~= nil and n == job.n and WL.SameRows(job.marks, job.tail) })
end
-- Is there anything to read or ask for at this visit?
function WL.Wanted(now)
    local what = WL.Choose(now)
    return what ~= "no" and what ~= "later"
end
-- Minutes until Flow may ask again (at least 1).
function WL.Minutes(now)
    local _, at = WL.Choose(now)
    return math.max(1, math.ceil(((at or 0) - (now or time())) / 60))
end
function WL.SetDue(on) st.due = on and true or false end
function WL.Due() return st.due end
function WL.Busy() return st.job ~= nil and st.job.on == true end
-- How far the reading is, for the bar.
function WL.Progress()
    if not st.job then return 0, 0 end
    return st.job.i, st.job.n
end

-------------------------------------------------------------------------------
-- Asking, and the list coming
-------------------------------------------------------------------------------
-- The searches are done: the whole list's turn (Auction.lua idle). -> what it did; "held": try again in a moment
function WL.Start()
    if not (AH.IsOpen() and st.due) or AH.Quiet() or WL.Busy() then return nil end
    local now = time()
    local what, _, gone = WL.Choose(now)
    if what == "ask" and (AH.Held() or not AH.Ready()) then return "held" end
    st.due = false
    if gone then
        AH.Note(string.format("the list left part-way is gone: the game holds %s listing(s) now", tostring(WL.Count())))
        st.job = nil
    end
    local asks = WL.Asks()
    local last = asks[#asks]
    if what == "resume" then
        AH.Note(string.format("the game still holds the whole list from %s: going on at %d of %d", ago(now - st.job.at), st.job.i, st.job.n))
        WL.Go()
    elseif what == "read" then
        AH.Note(string.format("the game still holds the whole list asked for %s (%s): reading it", ago(now - last.at), last.n and "left part-way" or "it came unseen"))
        last.n, last.came = WL.Count(), last.came or nil
        st.wait = nil
        WL.Take(last.n, last.at + (last.came or 0), last)
        WL.Go()
    elseif what == "wait" then
        AH.Note(string.format("the whole list was asked for %s: still waiting for it", ago(now - last.at)))
        st.wait, st.askedAt = last, WL.Now() - (now - last.at)
        AH.FullPart("asked")
    elseif what == "ask" then WL.AskNow(now)
    else AH.FullPart("done") end
    return what
end
-- Tried again each second while a purchase or a post is under way.
function WL.TryStart()
    if not AH.IsOpen() or AH.Busy() then return end
    if WL.Start() == "held" then WL.After(1, WL.TryStart) end
end
function WL.AskNow(now)
    local asks = WL.Asks()
    local last = asks[#asks]
    local n0 = WL.Count() or 0
    st.old = {}
    for _, i in ipairs(n0 > 0 and { 0, math.floor(n0 / 2), n0 - 1 } or {}) do st.old[#st.old + 1] = WL.MarkOf(i) end
    local ok, err = WL.Ask()
    local before = last and string.format("the ask before was %s, and its list %s", ago(now - last.at),
        last.n and "came" or last.closed and string.format("hadn't come when the window closed %d s later", last.closed) or "never came") or "the first ask kept"
    local words = "asked for the whole list: " .. (ok and "sent" or tostring(err)) .. "; " .. before
    AH.Note(words)
    AH.Buy("scan", words)
    if not ok then AH.FullPart("done") return end
    local rec = { at = now, gap = last and now - last.at or nil, house = (AH.RealmKey()), n0 = n0 }
    asks[#asks + 1] = rec
    while #asks > WL.ASKS do table.remove(asks, 1) end
    st.wait, st.askedAt, st.job, st.saidOld = rec, WL.Now(), nil, nil
    AH.FullPart("asked")
end
-- The game sends this event again and again while the window stays open, for the list from before too: only the first
-- list after an ask counts (0.35.268).
function WL.Came()
    local rec = st.wait
    local n = rec and WL.Count()
    if not n or n <= 0 then return false end
    if n == rec.n0 and WL.SameRows(st.old) then
        if not st.saidOld then st.saidOld = true; AH.Note("the game still holds the list from before this ask", true) end
        return false
    end
    rec.came = math.floor((WL.Now() - (st.askedAt or WL.Now())) * 10 + 0.5) / 10
    rec.n = n
    -- (26.53.173: how long it is tells which house this is, before any price of it is kept.)
    if AH.IsOpen() and ns.houseCheck.List(n, rec.at) then rec.house = (AH.RealmKey()) end
    local late = rec.none and " (after Flow had stopped waiting)" or ""
    st.wait, st.old = nil, nil
    WL.Take(n, time(), rec)
    local words = string.format("the whole list came: %d listings, %.1f s after asking%s", n, rec.came, late)
    AH.Buy("scan", words)
    if not AH.IsOpen() then
        local first = WL.MarkOf(0)
        AH.NoteLast(string.format("%s, with the window already closed; its first listing %s", words, first and first[2] and "can still be read" or "can't be read"))
        return true
    end
    AH.Note(words)
    if not (AH.scan or AH.Quiet()) then AH.scan = AH.NewScan(1) end   -- (asked for at a visit before this one: its bar)
    if AH.scan then AH.scan.full = "reading" end
    if not AH.Quiet() then WL.Go() end
    return true
end
-- Called a few times a second at the auction house: a list that doesn't come ends its part of the read.
function WL.Tick()
    local rec = st.wait
    if not (rec and st.askedAt) or rec.none or WL.Now() - st.askedAt < WL.WAIT then return false end
    if WL.Came() then return false end
    rec.none = true
    AH.FullPart("none")
    local min = WL.Minutes()
    AH.Note(string.format("the whole list hasn't come after %d s: not waiting any longer (Flow asks again in %d min)", WL.WAIT, min))
    AH.Buy("scan", "the whole list never came")
    -- (Asked as rarely as this, it should have: a problem, with how far apart the asks were.)
    local BL = ns.buyLog
    if BL and BL.Problem then BL.Problem("scan", "the whole list never came" .. (rec.gap and string.format(", asked %d min after the ask before", math.floor(rec.gap / 60)) or "")) end
    ns:Print(string.format("the game didn't send the list of every auction this time. Flow can ask for it again in %d min.", min))
    return true
end

-------------------------------------------------------------------------------
-- Reading it, some a frame
-------------------------------------------------------------------------------
-- A list to read: n listings, as they stood at `at`. ask: its record.
function WL.Take(n, at, ask)
    st.job = { i = 0, n = n, at = at, house = ask and ask.house or (AH.RealmKey()), ask = ask, marks = {}, best = {}, qty = {}, auctions = {} }
    return st.job
end
local function readRows(job)
    local from, t0 = job.i, WL.Clock()
    local last = math.min(job.n, from + WL.MOST)
    local best, qty, auctions, follow = job.best, job.qty, job.auctions, st.follow
    st.at = 0   -- (whose turn it is, for an error: a follower's, or 0)
    for i = from, last - 1 do
        job.i = i + 1   -- (first: a listing that can't be read is passed over, not met again)
        local id, count, buyout, owner = WL.Row(i)
        if i % WL.MARK_EVERY == 0 then job.marks[#job.marks + 1] = { i, id, count, buyout } end
        if id and buyout and buyout > 0 and count and count > 0 then
            local unit = buyout / count
            if not best[id] or unit < best[id] then best[id] = unit end
            qty[id], auctions[id] = (qty[id] or 0) + count, (auctions[id] or 0) + 1
            -- (Flow Trader, and the "auctionRead" registry: whoever looks at every listing.)
            for f = 1, #follow do st.at = f; follow[f](id, count, buyout, owner) end
            st.at = 0
        end
        if (i - from) % WL.LEAST == WL.LEAST - 1 and WL.Clock() - t0 >= WL.MS then break end
    end
end
local function step(gen)
    local job = st.job
    if gen ~= st.gen or not (job and job.on) then return end
    if not AH.IsOpen() or AH.Quiet() then job.on = false return end
    local t0 = WL.Clock()
    repeat
        local ok, err = pcall(readRows, job)
        if not ok then
            -- (One that fails is left out from here on, so it can't slow the read to a listing a frame.)
            if st.at > 0 then table.remove(st.follow, st.at) end
            if st.at > 0 or not job.saidErr then AH.Note("reading a listing failed: " .. tostring(err)) end
            job.saidErr = true
        end
    until ok or job.i >= job.n or WL.Clock() - t0 >= WL.MS
    if job.i < job.n then
        local line = AH.Progress(job.i, job.n, job.saidAt, WL.Now())
        if line then job.saidAt = WL.Now(); ns:Debug(line) end
        WL.After(0, st.next)
        return
    end
    job.on = false
    WL.Finish(job)
end
-- Reads on from where the list is.
function WL.Go()
    local job = st.job
    if not job or job.on or job.over then return false end
    st.gen = st.gen + 1
    local gen, T = st.gen, ns.trader
    job.on, job.saidAt = true, WL.Now()
    st.follow = {}
    if T and T.ReadListing then st.follow[1] = T.ReadListing end
    for _, r in ns:Each("auctionRead") do if r.listing then st.follow[#st.follow + 1] = r.listing end end
    if not job.begun then
        job.begun = true
        if T then pcall(T.ReadStart) end
        for _, r in ns:Each("auctionRead") do if r.start then pcall(r.start) end end
    end
    WL.timed = WL.timed or ns.perf.Wrap("prices: reading every auction (some a frame)", step)
    st.next = function() WL.timed(gen) end
    AH.FullPart("reading")
    WL.After(0, st.next)
    return true
end
-- Stops part-way: what was read is kept (at the time the list came), and its place.
function WL.Stop(why)
    st.gen = st.gen + 1
    local job = st.job
    if not job or job.over then return end
    job.on = false
    if job.i == 0 or job.kept == job.i then return end
    job.kept = job.i
    job.tail = WL.MarkOf(job.i - 1)
    if job.ask then job.ask.read = job.i end
    pcall(AH.KeepSoon, job.best, nil, job.at)
    local words = string.format("the whole list left at %d of %d listings (%s): the prices read are kept", job.i, job.n, why)
    AH.Note(words)
    AH.Buy("scan", words)
end
-- Read to its end: the prices kept, then whoever follows a whole read, one after the other, some a frame.
function WL.Finish(job)
    job.over = true
    if job.ask then job.ask.done, job.ask.read = true, nil end
    local tasks = { { "prices: keeping every auction's price", function(breathe) WL.KeepAll(job, breathe) end } }
    local T = ns.trader
    if T then tasks[2] = { "prices: Flow Trader's deals after a whole read", function(breathe) T.ReadDone(job.at, breathe) end } end
    for key, r in ns:Each("auctionRead") do
        if r.done then tasks[#tasks + 1] = { "prices: after a whole read, " .. tostring(key), function(breathe) r.done(job.at, breathe) end } end
    end
    for _, task in ipairs(tasks) do task.house = AH.HouseIn(job.house) end
    st.tasks = tasks
    WL.NextTask()
end
-- (26.53.111) Each share as at the house the list was read at (AH.At): you may have left it by then. Before that, all that was
-- left was done in the frame a neutral house closed.
function WL.NextTask()
    local task = st.tasks and table.remove(st.tasks, 1)
    if not task then st.tasks, st.task = nil, nil return end
    st.task = ns.perf.Spread(task[1], task[2], function(ok, err)
        if not ok then AH.Note(task[1] .. " failed: " .. tostring(err)) end
        WL.NextTask()
    end, function(secs, go) WL.After(secs, function() AH.At(task.house, go) end) end)
    st.task.house, st.task.from = task.house, task
end
-- (26.53.173) The house turned out to be another (HouseCheck.lua): what is being read or kept goes there. was, key: realm keys
function WL.Rehouse(was, key)
    local job, house = st.job, AH.HouseIn(key)
    if job and job.house == was then
        job.house = key
        if job.ask then job.ask.house = key end
    end
    for _, task in ipairs(st.tasks or {}) do task.house = house end
    if st.task then st.task.house, st.task.from.house = house, house end
end
-- All of it now: the game is saving.
function WL.Rush() while st.task do AH.At(st.task.house, st.task.Rush) end end
function WL.KeepAll(job, breathe)
    local kept = AH.KeepWhole(job.best, job.qty, job.auctions, job.at, breathe)
    -- What you carry and nobody lists was looked at too.
    for _, item in ipairs(AH:WantedAll()) do
        if not job.best[item.id] then AH.NoneSeen(item.id, job.at) end
    end
    ns.db.ah.lastFull = job.at
    if st.job == job then st.job = nil end
    local secs = job.ask and time() - job.ask.at or nil
    AH.FullPart("done")
    ns:Debug(string.format("auction house: read %d listings, prices for %d different items.", job.n, kept))
    AH.Note(string.format("full scan: %d listings, %d items, at the %s house", job.n, kept, AH.House()))
    AH.Buy("scan", string.format("the whole list read: %d listings, %d items%s", job.n, kept, secs and string.format(", %d s after asking", secs) or ""))
end

-------------------------------------------------------------------------------
-- The window closed
-------------------------------------------------------------------------------
function WL.Closed()
    WL.Stop("the window closed")
    st.due = false
    local rec = st.wait
    if rec and not rec.closed then
        rec.closed = math.floor(WL.Now() - (st.askedAt or WL.Now()) + 0.5)
        AH.Note(string.format("the whole list hadn't come: the window closed %d s after asking", rec.closed))
    end
end

-- The diagnostics: each ask and what came of it, and how the 15 minutes hold up.
function WL.Lines()
    local out, n, came = {}, 0, 0
    for _, a in ipairs(ns.db and ns.db.ah and ns.db.ah.asks or {}) do
        out[#out + 1] = string.format("  whole list asked for %s (%s): %s%s", date("%d %b %H:%M:%S", a.at),
            a.gap and string.format("%.1f min after the ask before", a.gap / 60) or "no ask before it kept",
            a.n and string.format("came after %s s%s, %d listings, %s", tostring(a.came or "?"), a.closed and ", the window closed by then" or "", a.n,
                a.done and "read whole" or string.format("read to %d", a.read or 0))
                or a.none and string.format("hadn't come after %d s", WL.WAIT) or "never came",
            (not a.n and a.closed) and string.format("; the window closed %d s after asking", a.closed) or "")
        if a.gap and (a.n or a.none) then n = n + 1; if a.n then came = came + 1 end end
    end
    if #out > 0 then
        table.insert(out, 1, string.format("Flow: the whole list, asked for no sooner than %d min after the ask before: it came %d of %d times (an ask whose window closed first isn't counted)",
            WL.EVERY / 60, came, n))
    end
    return out
end

-- Before the game saves (Auction.lua): what's read of it, and what a finished read hasn't kept yet.
function WL.Saving()
    WL.Stop("the game was saving")
    WL.Rush()
end
ns:On("REPLICATE_ITEM_LIST_UPDATE", function() WL.Came() end)
