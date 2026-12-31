-------------------------------------------------------------------------------
-- Flow - Items/Letters.lua
-- Which auction letters in your mailbox are new: each is counted once (26.53.77).
--
-- The ledger (Ledger.lua) counts a letter when it comes, not when you take it. Until now it knew one by all it says, and
-- kept only what the last look saw. Both went wrong, as the save of 30 Dec shows (docs/TRADING.md, "A letter once"):
--   * ten sales stood twice, 1 to 11 seconds apart, alike in all the ledger keeps. The one part of what it knew a letter
--     by that isn't kept is the buyer's name: the game seems to hand that over later than the rest, so the letter read
--     again with its buyer was another one. (By elimination: nobody saw it happen. LT.Lines says how often it does.)
--   * seven returned auctions were counted at each of seven visits. The first look of a visit often comes before the
--     game's list, sees no letter at all, and the look a moment later took every one lying there for new.
--
-- So a letter is known by what never changes in it (LT.Key: no buyer) and by when the game will throw it away, which is
-- the moment it came: two sales alike in item, count and price are two letters, because they came at two moments, or
-- because both lie there at once. What's been seen is remembered after it's gone from the mailbox too (LT.KEEP).
--
-- What it can still miss: a letter alike in everything that came within LT.SAME seconds of one you had already taken.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.ledger
local LT = {}
ns.letters = LT

LT.SAME = 60          -- seconds: two readings of one letter's end differ by less
LT.DRIFT = 600        -- the days left aren't counted down while a list stands: a letter still there may read this much later
LT.KEEP = 3 * 86400   -- a letter gone from the mailbox is remembered this long (one pushed out of a full list comes back)
LT.TWICE = 10         -- seconds between the two halves of a sale that was counted twice
LT.REACH = 3 * 86400  -- the post log must go back this long before a sale to say what was up for it

-- What a letter is, whenever it's read.
function LT.Key(m)
    return table.concat({ tostring(m.kind), tostring(m.name), tostring(m.bid), tostring(m.deposit), tostring(m.cut), tostring(m.subject) }, "|")
end

-- The auction house's letters in your open mailbox. -> { { kind = "seller" | "buyer" | "expired" | "cancelled", name, qty,
-- subject, bid, deposit, cut, money, who (its other half's name was there), ends (nil: the game doesn't say), i (its place in the mailbox) } }.
-- One whose words or price aren't there yet is left for the next look.
function LT.Read(now)
    local out = {}
    local okN, n = pcall(GetInboxNumItems)
    n = okN and tonumber(A.Safe(n)) or 0
    for i = 1, n do
        local okI, kind, item, player, bid, _, deposit, cut = pcall(GetInboxInvoiceInfo, i)
        local okH, _, _, _, subject, money, _, days = pcall(GetInboxHeaderInfo, i)
        subject, days = okH and A.Safe(subject) or nil, okH and tonumber(A.Safe(days)) or nil
        -- (A whole number of days would be a rounded one: it says nothing of the moment.)
        local ends = days and days % 1 ~= 0 and now + days * 86400 or nil
        kind, item = okI and A.Safe(kind) or nil, okI and A.Safe(item) or nil
        local said = type(subject) == "string" and subject ~= ""
        if said and (kind == "seller" or kind == "buyer") then
            local m = { i = i, kind = kind, name = item, qty = L.SubjectCount(subject), subject = subject, ends = ends, money = tonumber(A.Safe(money)),
                bid = tonumber(A.Safe(bid)) or 0, deposit = tonumber(A.Safe(deposit)) or 0, cut = tonumber(A.Safe(cut)) or 0 }
            local who = A.Safe(player)
            m.who = type(who) == "string" and who ~= ""
            if type(item) == "string" and item ~= "" and m.bid > 0 then out[#out + 1] = m end
        elseif said and okI then
            -- (0.35.524) No invoice: an auction that came back unsold, or that you cancelled.
            local back, name, qty = L.ReturnOf(subject, _G.AUCTION_EXPIRED_MAIL_SUBJECT, _G.AUCTION_REMOVED_MAIL_SUBJECT)
            if back then out[#out + 1] = { i = i, kind = back, name = name, qty = qty, subject = subject, bid = 0, deposit = 0, cut = 0, ends = ends } end
        end
    end
    return out
end

-- Pure: may this be the letter remembered as r? ends: the letter's (nil: not said). early: the first look of a visit,
-- which can show a list from before: its days left are as old as that list.
function LT.May(r, ends, now, early)
    if not (ends and r.lo) then return not r.gone or now - r.gone <= LT.SAME end
    local since = math.max(0, now - (r.at or now))
    local late = early and since or (r.gone and 0 or math.min(since, LT.DRIFT))
    return ends >= r.lo - LT.SAME and ends <= r.hi + LT.SAME + late
end

-- Which of these letters are new, and what's remembered brought up to date. known: { [key] = { { lo, hi (when it ends, as
-- first and last read; nil: never said), at (last seen), gone (when it first wasn't there), who } } }, changed in place.
-- early: as for LT.May; such a look only adds, and takes nobody for gone.
-- -> { the new ones }, how many got their buyer's name since the last look, how far an end moved at most (seconds)
function LT.Sort(letters, known, now, early)
    local byKey, fresh, new, late, moved = {}, {}, {}, 0, 0
    for _, m in ipairs(letters) do
        local k = LT.Key(m)
        byKey[k] = byKey[k] or {}
        table.insert(byKey[k], m)
    end
    for k, list in pairs(byKey) do
        local rs, used = known[k] or {}, {}
        -- (The one that ends first takes, of those it may be, the one that ends first: so as many as can be are known again.)
        table.sort(list, function(a, b) return (a.ends or 0) < (b.ends or 0) end)
        table.sort(rs, function(a, b) return (a.hi or 0) < (b.hi or 0) end)
        for _, m in ipairs(list) do
            local r
            for _, c in ipairs(rs) do
                if not used[c] and LT.May(c, m.ends, now, early) then r = c break end
            end
            if r then
                if m.who and not r.who then late, r.who = late + 1, true end
                if not early then
                    if m.ends then
                        if r.hi then moved = math.max(moved, math.abs(m.ends - r.hi)) end
                        r.lo, r.hi = math.min(r.lo or m.ends, m.ends), m.ends
                    end
                    r.at, r.gone = now, nil
                end
            else
                local ends = not early and m.ends or nil   -- (an early look's may be as old as its list: the next says)
                r = { lo = ends, hi = ends, at = now, who = m.who or nil }
                rs[#rs + 1] = r
                fresh[m] = true
            end
            used[r] = true
        end
        known[k] = rs
        if not early then for _, r in ipairs(rs) do if not used[r] then r.gone = r.gone or now end end end
    end
    if not early then
        for k, rs in pairs(known) do
            for i = #rs, 1, -1 do
                local r = rs[i]
                if not byKey[k] then r.gone = r.gone or now end
                if r.gone and now - r.gone > LT.KEEP then table.remove(rs, i) end
            end
            if #rs == 0 then known[k] = nil end
        end
    end
    for _, m in ipairs(letters) do if fresh[m] then new[#new + 1] = m end end   -- (in the mailbox's order)
    return new, late, moved
end

-- Pure: what the last look saw, as it was saved before 26.53.77 ({ [key with the buyer's name] = how many }), as letters
-- remembered: still there, their end not known.
function LT.FromOld(inbox, now)
    local known = {}
    for key, n in pairs(inbox or {}) do
        local kind, name, rest = tostring(key):match("^([^|]*)|([^|]*)|[^|]*|(.*)$")
        if kind then
            local k = kind .. "|" .. name .. "|" .. rest
            known[k] = known[k] or {}
            for _ = 1, tonumber(n) or 0 do table.insert(known[k], { at = now }) end
        end
    end
    return known
end

-------------------------------------------------------------------------------
-- The sales that were counted twice, taken out once
-------------------------------------------------------------------------------
local ALIKE = { "name", "qty", "bid", "cut", "money", "back", "inv" }
local function twin(a, b)
    if a.kind ~= "sale" or a.src ~= "mail" then return false end
    for _, k in ipairs(ALIKE) do if a[k] ~= b[k] then return false end end
    return true
end
local function unitOf(e) return (tonumber(e.bid) or 0) / math.max(1, tonumber(e.qty) or 1) end
-- Pure: the second halves. Only what's certain: alike in every field, seconds apart, in two looks (one look gives all it
-- reads one time), and without it the other sales at that very price already come to everything you ever had up at it, so
-- there was nothing left for it to be the sale of. entries: the ledger's; posts: the post log's.
-- -> { [index] = true }, how many
function LT.Doubles(entries, posts)
    local drop, n = {}, 0
    local from = posts and posts[1] and posts[1].t
    if not from then return drop, 0 end
    for i, e in ipairs(entries or {}) do
        if e.kind == "sale" and e.src == "mail" and (e.t or 0) - from >= LT.REACH and unitOf(e) > 0 then
            local first
            for j = i - 1, 1, -1 do
                local o = entries[j]
                local dt = (e.t or 0) - (o.t or 0)
                if dt > LT.TWICE then break end
                if dt > 0 and not drop[j] and twin(e, o) then first = j break end
            end
            if first then
                local up, sold, unit = 0, 0, unitOf(e)
                for _, p in ipairs(posts) do
                    if p.name == e.name and (p.t or 0) <= e.t and p.each and math.abs(p.each - unit) < 0.5 then up = up + (tonumber(p.qty) or 1) end
                end
                for j, o in ipairs(entries) do
                    if j ~= i and not drop[j] and o.kind == "sale" and o.name == e.name and (o.t or 0) <= e.t and math.abs(unitOf(o) - unit) < 0.5 then
                        sold = sold + (tonumber(o.qty) or 1)
                    end
                end
                if up > 0 and sold >= up then drop[i], n = true, n + 1 end
            end
        end
    end
    return drop, n
end
-- Takes them out of this character's ledger, once. -> how many went
function LT.MendOnce()
    local s, posts = ns.db.ledger, ns.db.postLog and ns.db.postLog.list
    if not (s and s.entries) or s.doubles then return 0 end
    local drop, n = LT.Doubles(s.entries, posts)
    s.doubles = n
    if n == 0 then return 0 end
    local keep = {}
    for i, e in ipairs(s.entries) do
        if drop[i] then ns:Log("trader", string.format("ledger: taken out, a sale counted twice: %d x %s for %s", e.qty or 1, tostring(e.name), ns.Money(e.money or 0)))
        else keep[#keep + 1] = e end
    end
    s.entries = keep   -- (a new list: what's worked out from it is worked out again)
    ns.houseFees.Dirty()
    ns.priceLearn.Dirty()
    return n
end
ns:On("PLAYER_LOGIN", function() pcall(LT.MendOnce) end)

-- For the diagnostics, under the ledger's own lines.
function LT.Lines()
    local s = ns.db.ledger or {}
    local there, gone = 0, 0
    for _, rs in pairs(s.known or {}) do
        for _, r in ipairs(rs) do if r.gone then gone = gone + 1 else there = there + 1 end end
    end
    return { string.format("  letters known: %d there at the last look, %d gone since; %d got the buyer's name only later (each would have counted twice before 26.53.77); a letter's end moved %d s at most between two looks",
        there, gone, s.lateNames or 0, math.floor(s.endMoved or 0)),
        string.format("  sales counted twice before 26.53.77 and taken out: %s", s.doubles and tostring(s.doubles) or "not looked at yet"),
        ns.lettersBack.Line(s.falseBacks) }
end
