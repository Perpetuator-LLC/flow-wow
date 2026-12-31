-------------------------------------------------------------------------------
-- Flow - BagWorth.lua
-- What the things in your bags would bring (26.53.60).
--
-- "I have no idea what the total bag value is right now ... it'd be nice if it was telling me up there on the flow top
-- bar where it has the gold ... We know it's not going to be precise."
--
-- Only what Flow would part with now, by its own verdicts (Disposition.lua): what's kept never counts.
--   * for the auction house: the price Flow Auctions would ask (P.RowOf, the very function its Sell list is made of),
--     or what the thing usually goes for where that's lower, less the house's cut; never under a vendor's price;
--   * for a vendor: the vendor's price. So is what's marked for the auction house and can't or won't be listed;
--   * no price yet, or held until Flow has looked: not counted, and said so. Nothing is guessed.
--
-- One sum for all: the number by your gold on Flow Top Bar, its tooltip, and the amount in the route's auction house step.
-- It follows the verdicts. Nothing is decided for it: once all of them are in (D.Follow) it adds up what they say, a few
-- ms a frame at most, never in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local W = {}
ns.bagWorth = W

W.MIN = 500              -- copper: under this the bar shows no number
W.WAIT = 0.5             -- seconds from the last word of a change to the sum (several come together)
W.MS = 2                 -- ms a frame at most: it's in no hurry, and your bags have more to do as they change
W.OLD = 3 * 86400        -- a price older than this is old
W.OLD_SHARE = 0.10       -- as much of the auction house's part by old prices, and the tooltip says so
W.TOP = 5                -- things named with Ctrl
W.SETTLE = 60            -- seconds after the first sum in which things still loading belong to what you came with
W.AFTER = 3              -- seconds after a mailbox, a bank, an auction house or a trade before the bags count again
W.LABEL = "What your bags would bring"
W.PERF = "bags: what they'd bring"

-------------------------------------------------------------------------------
-- Pure: the sum
-------------------------------------------------------------------------------
-- (26.53.82) One row, all of it. r: as D.Inventory's; copper: P.AllowCopper's; rowOf: P.RowOf. -> copper (nil: it doesn't go, or
-- no price is known yet), whether by the auction house, how many of it, whether it's a price Flow Auctions asks, whether it
-- waits for one. The sum below, and what costs least to drop (BagRoom.lua), go by this one answer.
function W.Brings(r, cut, copper, rowOf)
    local P = ns.posting
    local n, sell = r.count or 1, math.max(0, tonumber(r.sell) or 0)
    if r.action == "sell" then return sell * n, false, n end
    if r.action ~= "ah" then return nil end
    local ok, row, thin, wait
    if not (r.bound or P.CantList(r, copper)) then ok, row, thin, wait = pcall(rowOf or P.RowOf, r, cut) end
    if ok and (wait or (row and row.noPrice)) then return nil, false, n, false, true end
    if ok and row then return P.WorthOf(row, cut, P.UsualOf(r, cut)), true, row.have or n, true end
    if ok and thin and thin.elsewhere then   -- (26.53.73: at the neutral house, and for your own side's)
        return math.max(thin.each * (1 - ns.houseFees.Cut(ns.houseFees.Own())), sell) * thin.have, true, thin.have
    end
    n = thin and thin.have or n
    return sell * n, false, n   -- (the list leaves it out, or can't take it: a vendor's)
end
-- rows: D.Inventory's. o: { cut, now, copper (P.AllowCopper), row (P.RowOf), breathe, unsure (slots with no verdict yet) }
-- -> { ah, vendor, total (copper), wait (things not counted: no price yet), top = { { name, n, v, ah } } dearest first,
--      oldest, newest (when the prices were seen), old (copper that goes by old ones), cut, unsure }
function W.Sum(rows, o)
    o = o or {}
    local P = ns.posting
    local cut, now, rowOf = o.cut or P.Cut(), o.now or time(), o.row or P.RowOf
    local s = { ah = 0, vendor = 0, wait = 0, old = 0, top = {}, cut = cut, unsure = o.unsure or 0 }
    for _, r in ipairs(rows or {}) do
        if o.breathe then o.breathe() end
        local v, ah, n, asked, wait = W.Brings(r, cut, o.copper, rowOf)
        if wait then s.wait = s.wait + 1 end
        local at = asked and v and tonumber(r.ahAt)
        if at then
            s.oldest, s.newest = math.min(s.oldest or at, at), math.max(s.newest or at, at)
            if now - at > W.OLD then s.old = s.old + v end
        end
        if v and v > 0 then
            v = math.floor(v + 0.5)
            if ah then s.ah = s.ah + v else s.vendor = s.vendor + v end
            s.top[#s.top + 1] = { name = r.name or "?", n = n, v = v, ah = ah }
        end
    end
    s.total = s.ah + s.vendor
    table.sort(s.top, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.name < b.name end)
    return s
end

-- Pure: what your bags gained this session, kept in st from sum to sum. What you came with is the first sum (and what was
-- still loading then); a sale at a vendor moves gold from here to your purse. What you post, bank, mail or trade away
-- isn't lost, and what you take out isn't earned, so nothing counts while one of those is open (st.away), and what the
-- bags hold after it is the new start (st.anew: until when).
function W.Book(st, total, unsure, now)
    if st.away and next(st.away) then return st.gain end
    if not st.start or (st.loading and now - st.at < W.SETTLE) then
        st.start, st.at, st.loading = total, st.at or now, (unsure or 0) > 0
    elseif st.anew then
        st.start = total - (st.gain or 0)
        if now >= st.anew then st.anew = nil end
    end
    st.gain = total - st.start
    return st.gain
end

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------
-- By your gold on the bar: "+2.4g", or nil (under a few silver).
function W.BarText(s) return s and s.total >= W.MIN and ("+" .. ns.Money(s.total)) or nil end

-- What you're saving for. goal: GP.Goal's (the "goldGoal" registry); have: your gold; bags: what they'd bring (nil: not
-- known); level: yours.
function W.GoalLine(goal, have, bags, level)
    if not goal then return nil end
    local head = string.format("%s, %s%s: ", goal.what, ns.Money(goal.need), goal.level and level and level < goal.level and (" at level " .. goal.level) or "")
    if have >= goal.need then return head .. "you have it" end
    local left = goal.need - have - (bags or 0)
    if left <= 0 then return head .. "enough with your bags sold" end
    return head .. ns.Money(left) .. " to go" .. ((bags or 0) >= W.MIN and " with your bags sold" or "")
end

-- The gold's tooltip under "Gold: 63.4g". gold: yours; c: { goldStart, worth (W.Sum's, nil: off or not known yet), gain
-- (W.Book's), goal, level (yours), rate (copper an hour), ctrl, now }.
function W.Lines(gold, c)
    local out, s, money = {}, c.worth, ns.Money
    if s and s.total > 0 then
        local parts = {}
        if s.ah > 0 then parts[1] = "auction house " .. money(s.ah) end
        if s.vendor > 0 then parts[#parts + 1] = "vendor " .. money(s.vendor) end
        out[1] = string.format("In your bags: about %s (%s)", money(s.total), table.concat(parts, ", "))
        out[2] = "Together: about " .. money(gold + s.total)
    end
    if s and s.wait > 0 then
        out[#out + 1] = string.format("%d thing%s with no price yet, not counted", s.wait, s.wait == 1 and "" or "s")
    end
    if s and s.ah > 0 and s.old >= s.ah * W.OLD_SHARE then
        out[#out + 1] = string.format("Some of the prices are over %d days old", W.OLD / 86400)
    end
    if type(c.goldStart) == "number" then
        local function signed(v) return (v >= 0 and "+" or "") .. money(v) end
        local line = "This session: " .. signed(gold - c.goldStart)
        if s and c.gain and math.abs(c.gain) >= 100 then line = line .. ", and about " .. signed(c.gain) .. " in your bags" end
        out[#out + 1] = line
    end
    if s and c.rate then out[#out + 1] = string.format("Farming: about %s an hour this session", money(c.rate)) end
    out[#out + 1] = s and W.GoalLine(c.goal, gold, s.total, c.level) or nil
    if not (s and s.total > 0) then return out end
    if not c.ctrl then
        out[#out + 1] = ns.tipRows.HINT
        return out
    end
    for i = 1, math.min(W.TOP, #s.top) do
        local x = s.top[i]
        out[#out + 1] = string.format("  %s%s: %s%s", x.name, x.n > 1 and (" x" .. x.n) or "", money(x.v), x.ah and "" or " (vendor)")
    end
    if #s.top > W.TOP then out[#out + 1] = "  " .. ns.tipRows.More(#s.top - W.TOP) end
    if s.oldest then
        local now, ago = c.now or time(), ns.auction.Ago
        local a, b = ago(math.max(0, now - s.newest)), ago(math.max(0, now - s.oldest))
        out[#out + 1] = "Prices seen " .. (a == b and a or (a .. " to " .. b))
        out[#out + 1] = string.format("After the house's %d%% cut; Flow Auctions shows what it asks, before it", math.floor(s.cut * 100 + 0.5))
    end
    return out
end

-------------------------------------------------------------------------------
-- Following the verdicts
-------------------------------------------------------------------------------
W.book = {}        -- W.Book's: this session's, in memory
local waiting, job, owed = false, nil, false

function W.On() return not (ns.db and ns.db.screen and ns.db.screen.infoBarBagWorth == false) end
function W.SetOn(on)
    ns.db.screen = ns.db.screen or {}
    if on then ns.db.screen.infoBarBagWorth = nil else ns.db.screen.infoBarBagWorth = false end
    ns.infoBar.Again("gold")
end

-- The sum is in: kept, and the bar told.
function W.Take(s, now)
    W.sum = s
    W.Book(W.book, s.total, s.unsure, now or GetTime())
    if ns.infoBar and ns.infoBar.Again then ns.infoBar.Again("gold") end
end
-- Add it up, over as many frames as it takes. later: for the tests. -> the job, or nil (in a fight, or verdicts still to come:
-- it's called again after either)
function W.Go(later)
    local D, P = ns.disposition, ns.posting
    if job and not job.over then job.Stop() end
    if ns.InFight() then owed = true return nil end
    if not D.Warmed() then return nil end
    owed = false
    job = ns.perf.Spread(W.PERF, function(breathe)
        local rows, _, _, unsure = D:Inventory(breathe, true)
        return W.Sum(rows, { breathe = breathe, copper = P.AllowCopper(), unsure = unsure })
    end, function(ok, s)
        if ok then W.Take(s) else ns:Log("bags", "what they'd bring: " .. tostring(s)) end
    end, later)
    job.ms = W.MS
    return job
end
-- Something it goes by changed. Several within W.WAIT seconds are one sum.
function W.Soon()
    if waiting or (ns.tests and ns.tests.running) then return end
    waiting = true
    ns.perf.After(W.WAIT, function() waiting = false; W.Go() end)
end
ns.disposition.Follow(W.Soon)

ns:On("PLAYER_REGEN_DISABLED", function()
    if job and not job.over then job.Stop(); owed = true end
end)
ns:On("PLAYER_REGEN_ENABLED", function() if owed then W.Soon() end end)

-- Where things leave your bags without being sold, or come in without being earned.
function W.Away(what, open, now)
    local st = W.book
    st.away = st.away or {}
    if open then st.away[what] = true return end
    if not st.away[what] then return end   -- (the game says closed twice)
    st.away[what] = nil
    st.anew = (now or GetTime()) + W.AFTER
    if not (ns.tests and ns.tests.running) then ns.perf.After(W.AFTER, W.Soon) end
end
for what, ev in pairs({ auction = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }, bank = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED" },
                        mail = { "MAIL_SHOW", "MAIL_CLOSED" }, trade = { "TRADE_SHOW", "TRADE_CLOSED" } }) do
    ns:On(ev[1], function() W.Away(what, true) end)
    ns:On(ev[2], function() W.Away(what, false) end)
end

-- For the bar (InfoBar.lua): the sum while the tick is on; and, as the tooltip opens, what else it says.
function W.ForBar(c)
    c.worth = W.On() and W.sum or nil
    c.gain = c.worth and W.book.gain or nil
end
function W.Hover(c)
    W.ForBar(c)
    c.ctrl = ns.hands.Ctrl()
    c.goal, c.rate = nil, nil
    if not c.worth then return end
    c.goal, c.level = ns.goldPlan.Goal(), ns.api.Safe(UnitLevel("player"))
    local okR, rate = pcall(ns.farmLog.SessionRate)
    c.rate = okR and rate or nil
end
-- A click on the gold: Flow Auctions on its Sell list, or away again.
function W.Click()
    local H = ns.auctionHub
    if H.IsOpen() and H.view == "sell" then H:Hide() else H:Show("sell") end
end

-- A self-test has no sum but its own; yours is back after it.
ns:Register("testAside", "bags' worth", { of = function() return W end, none = { "sum" }, empty = { "book" } })
ns:Register("testAside", "farm session", { of = function() return ns.farmLog end, none = { "out" }, empty = { "session" } })

-- One line for /flow auctions and the diagnostics.
function W.Line()
    local s = W.sum
    if not s then return "  in your bags: not added up yet" end
    return string.format("  in your bags: about %s (auction house %s, vendor %s); %d not counted, %d slot(s) with no verdict; gained this session: %s",
        ns.Money(s.total), ns.Money(s.ah), ns.Money(s.vendor), s.wait, s.unsure, W.book.gain and ns.Money(W.book.gain) or "?")
end
