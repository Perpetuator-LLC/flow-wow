-------------------------------------------------------------------------------
-- Flow - Items/LettersBack.lua
-- The returns counted again at every visit to the mailbox, taken out of your ledger once (26.53.78).
--
-- Before 26.53.77 (Letters.lua) a returned auction whose letter you left in the mailbox was counted as "back unsold" again
-- at each visit: seven auctions stood 49 times on the character this was found on. Flow gives up on an item by those
-- (Ledger.lua L.BackSince, Posting.lua P.GaveUp), so it sent to a vendor what would have sold. The player's choice, 30 Dec:
-- take them out; one of each real return stays.
--
-- A thing can truly come back twice, so a repeat goes only when it can't be a return of its own:
--   * the same thing and count came back at an earlier look at the mailbox, LB.GAP before at most;
--   * nothing of yours could have run out between the two looks: no post of it whose time was up then with that many left
--     (LB.Ends: as read from the house, else anything from the shortest auction to the longest);
--   * it isn't alone: the fault counted all that lay there, so at least LB.SET of them stand together. One alone could be
--     a return of a post Flow never saw.
-- The deposit isn't compared: no letter says it, Flow puts it there itself (from the item's latest post).
--
-- What they fed: giving up, the trades and the deposits lost are worked out from the ledger each time, and an item's own
-- record never counted a letter. Kept, and put right here: the posts they closed (LB.Posts) and a ladder's rungs (LB.Rungs).
-------------------------------------------------------------------------------

local _, ns = ...
local LB = {}
ns.lettersBack = LB

LB.BEFORE = 1798688791   -- when 26.53.77 was made: what a character who has had it counted later is right
LB.GAP = 3 * 86400       -- seconds between two looks, at most
LB.SET = 2               -- repeats in one look, at least
LB.SHORT, LB.LONG = 2 * 3600, 48 * 3600   -- the shortest and the longest an auction can be up, where its time isn't known
LB.SLACK = 1800          -- a letter can come this much off its auction's end

-- Pure: between when and when a post's time is up.
function LB.Ends(p)
    local t, runs = p.t or 0, p.life or p.dur and p.hrs and p.hrs * 3600
    if runs then return t + runs, t + runs end
    return t + LB.SHORT, t + LB.LONG
end
-- Pure: how many auctions of `name` could have come back, `qty` each, after `from` and up to `to`. What's sold can't: a sale's
-- letter says its price, so that's sure; what a return closed isn't, it may be one of the false.
function LB.Could(posts, name, qty, from, to)
    local n = 0
    for _, p in ipairs(posts) do
        if p.name == name and (p.t or 0) <= to then
            local lo, hi = LB.Ends(p)
            if hi + LB.SLACK > from and lo - LB.SLACK <= to then n = n + math.max(0, math.floor(((p.qty or 1) - (p.sold or 0)) / qty)) end
        end
    end
    return n
end

-- Pure: the returns that are only a letter read again. entries: the ledger's; posts: the post log's; before: only those
-- counted before then (nil: all). -> { [index] = true }, how many, how many repeats were left as they can't be told
function LB.Find(entries, posts, before)
    local drop, n, left = {}, 0, 0
    local from = posts and posts[1] and posts[1].t
    if not from then return drop, 0, 0 end
    -- A look at the mailbox gives all it counts one time.
    local looks, at = {}, {}
    for i, e in ipairs(entries or {}) do
        if e.kind == "expired" and e.src == "mail" and e.name and e.t and (not before or e.t < before) then
            local k = at[e.t]
            if not k then
                k = { t = e.t, by = {}, order = {} }
                at[e.t], looks[#looks + 1] = k, k
            end
            local key = e.name .. "|" .. (e.qty or 1)
            if not k.by[key] then k.by[key] = {}; k.order[#k.order + 1] = key end
            table.insert(k.by[key], i)
        end
    end
    table.sort(looks, function(a, b) return a.t < b.t end)
    local last = {}
    for _, k in ipairs(looks) do
        local found = {}
        for _, key in ipairs(k.order) do
            local list, was = k.by[key], last[key]
            if was and k.t - was.t <= LB.GAP then
                local e = entries[list[1]]
                local again = math.min(was.n, #list)
                -- (The post log has to go back past anything that could have been up at the look before.)
                local sure = was.t - from >= LB.LONG and math.max(0, math.min(again, #list - LB.Could(posts, e.name, e.qty or 1, was.t, k.t))) or 0
                left = left + again - sure
                for j = #list - sure + 1, #list do found[#found + 1] = list[j] end
            end
            last[key] = { t = k.t, n = #list }
        end
        if #found >= LB.SET then
            for _, i in ipairs(found) do drop[i], n = true, n + 1 end
        else left = left + #found end
    end
    return drop, n, left
end

local RESULT = { "sold", "back", "backKind", "out", "outT", "paidAt", "merged" }
local function copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
-- Pure: the posts the false returns were put on, as they are without them. Item by item: its letters from the first false
-- one on are put on its posts again (PostLog.lua's own rules), first with the false ones. Only when that gives the posts just
-- as they stand is it known what did what; then without them. Else that item's posts are left.
-- A post one of them had closed, and whose time is long up, is closed still, as "unknown": nobody can say what became of it.
-- Open, it would take the next return of that item for its own.
-- -> { { p = the post, to = its results } }, { { e = an entry, deposit, house, com } }, items left
function LB.Posts(posts, entries, drop, now)
    local PL = ns.postLog
    local first, names, out, fix, unsure = {}, {}, {}, {}, 0
    for i, e in ipairs(entries) do
        if drop[i] and not first[e.name] then first[e.name] = e.t; names[#names + 1] = e.name end
    end
    for _, name in ipairs(names) do
        local t0, mine = first[name], {}
        for _, p in ipairs(posts) do if p.name == name then mine[#mine + 1] = p end end
        local function again(all)
            local list, pairsOf = {}, {}
            for i, p in ipairs(mine) do
                local c = copy(p)
                if (c.outT or 0) >= t0 or not c.out and ((c.back or 0) > 0 or (c.paidAt or 0) >= t0) then
                    c.sold, c.back = 0, 0
                    c.backKind, c.out, c.outT, c.paidAt, c.merged = nil, nil, nil, nil, nil
                end
                list[i] = c
            end
            for i, e in ipairs(entries) do
                if e.name == name and (e.t or 0) >= t0 and (e.kind == "sale" or e.kind == "expired" or e.kind == "cancelled") and (all or not drop[i]) then
                    local c = copy(e)
                    PL.Letter(list, c)
                    if e.kind ~= "sale" then pairsOf[#pairsOf + 1] = { e = e, deposit = c.deposit, house = c.house, com = c.com } end
                end
            end
            return list, pairsOf
        end
        local with, same = again(true), true
        for i, p in ipairs(mine) do
            local w = with[i]
            if (w.sold or 0) ~= (p.sold or 0) or (w.back or 0) ~= (p.back or 0) or w.out ~= p.out or w.outT ~= p.outT then same = false end
        end
        if same then
            local right, letters = again(false)
            for i, p in ipairs(mine) do
                local r, changed = right[i], false
                if p.out and not r.out and (r.sold or 0) == 0 and (r.back or 0) == 0 and select(2, LB.Ends(p)) + LB.SLACK < now then r.out = "unknown" end
                for _, k in ipairs(RESULT) do if r[k] ~= p[k] then changed = true end end
                if changed then out[#out + 1] = { p = p, to = r } end
            end
            for _, x in ipairs(letters) do fix[#fix + 1] = x end
        else unsure = unsure + 1 end
    end
    return out, fix, unsure
end

-- Pure: the rungs (PriceLadder.lua) a false return closed: of those closed at that look the last, as many as were false.
function LB.Rungs(ladders, entries, drop)
    local out = {}
    for _, l in pairs(ladders or {}) do
        local n = {}
        for i, e in ipairs(entries) do if drop[i] and e.name == l.name then n[e.t] = (n[e.t] or 0) + 1 end end
        for i = #(l.rungs or {}), 1, -1 do
            local r = l.rungs[i]
            if r.out == "expired" and (n[r.backT] or 0) > 0 then
                n[r.backT] = n[r.backT] - 1
                out[#out + 1] = r
            end
        end
    end
    return out
end

-- Once a character, at login. All is worked out first and changed then, in one go: a reload finds it done or not begun.
-- -> how many went
function LB.MendOnce(now)
    local s, log = ns.db.ledger, ns.db.postLog
    if not (s and s.entries) or s.falseBacks then return 0 end
    local posts = log and log.list or {}
    -- (No letter counted since 26.53.77: all there is comes from before, whenever that was.)
    local drop, n, left = LB.Find(s.entries, posts, s.known and LB.BEFORE or nil)
    local note = { n = n, left = left, posts = 0, rungs = 0, unsure = 0, of = {} }
    if n == 0 then s.falseBacks = note return 0 end
    local closed, letters, unsure = LB.Posts(posts, s.entries, drop, now or time())
    local rungs = LB.Rungs(ns.db.ladders, s.entries, drop)
    note.posts, note.rungs, note.unsure = #closed, #rungs, unsure
    local keep = {}
    for i, e in ipairs(s.entries) do
        if drop[i] then
            local k = string.format("%d x %s", e.qty or 1, e.name)
            note.of[k] = (note.of[k] or 0) + 1
        else keep[#keep + 1] = e end
    end
    for _, c in ipairs(closed) do for _, k in ipairs(RESULT) do c.p[k] = c.to[k] end end
    for _, x in ipairs(letters) do x.e.deposit, x.e.house, x.e.com = x.deposit, x.house, x.com end
    for _, r in ipairs(rungs) do r.out, r.backT = nil, nil end
    s.entries, s.falseBacks = keep, note   -- (a new list: what's worked out from it is worked out again)
    ns.houseFees.Dirty()
    ns.priceLearn.Dirty()
    ns:Log("trader", "ledger:" .. LB.Line(note))
    return n
end
ns:On("PLAYER_LOGIN", function() pcall(LB.MendOnce) end)   -- (after LT.MendOnce, before PL.ReplayOnce: in the order of Flow.toc)

-- For the diagnostics and /flow trades, under Letters.lua's own.
function LB.Line(note)
    if not note then return "  returns counted again at later visits before 26.53.77 and taken out: not looked at yet" end
    local of = {}
    for k, c in pairs(note.of or {}) do of[#of + 1] = string.format("%d times %s", c, k) end
    table.sort(of)
    return string.format("  returns counted again at later visits before 26.53.77 and taken out: %d%s%s%s", note.n, #of > 0 and " (" .. table.concat(of, ", ") .. ")" or "",
        note.n > 0 and string.format("; %d post(s) and %d ladder rung(s) they had closed put right%s", note.posts, note.rungs,
            note.unsure > 0 and string.format(", the posts of %d item(s) left as they were", note.unsure) or "") or "",
        (note.left or 0) > 0 and string.format("; %d more came back more than once and may be real: left", note.left) or "")
end
