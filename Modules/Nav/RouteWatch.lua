-------------------------------------------------------------------------------
-- Flow - Nav/RouteWatch.lua
-- The route's first step: held once you've arrived, and every change of it kept (0.35.704).
--
-- "I just got to Thunder Bluff with the intention of doing the training ... as soon as I land, it's
-- telling me to take off and go to the Kolkar of Desolace quest ... then set the Hearthstone ... then
-- there it goes again ... if the user just went to Thunder Bluff to do something, that needs to be a
-- more persistent memory, because the user's trying to do what we told them, and then in the middle
-- of it, we can't change it on them." (Level 30 had just come, and with it a set of new quests.)
--
-- Two parts:
--   * Arrived: once you're within RW.NEAR yards of the step the route has you heading to, it stays
--     first until it's done, while you stay within RW.FAR yards of it. A step you pick yourself, a
--     hearthstone or flight trip (Nav.lua, N.Commit) and an urgent step (full bags) still come first.
--   * Kept: each change of the first step, with the time, your level, the route's length and what
--     held it, in the diagnostics ("--- route changes"), so a reroute can be read back without the
--     player having to tell it. Going back and forth between the same two steps is noted in the
--     problems list (with no step names: those records can be shared).
-------------------------------------------------------------------------------

local _, ns = ...
local RW = {}
ns.routeWatch = RW

RW.NEAR = 450        -- yards: this near the step you're heading to, it stays first
RW.FAR = 900         -- yards: held until you're further than this from it
RW.FLAP_SECS = 180   -- a step back first within this many seconds of being replaced: a flip
RW.KEEP = 40         -- changes kept
RW.history = RW.history or {}
RW.flips = RW.flips or 0

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- Pure: the step that stays first because you've arrived at it, or nil.
--   cur: { key, cont, wx, wy }: the step first now; held: the key held already (nil: none);
--   present: keys of the route's steps; p: you { cont, wx, wy }
function RW.Hold(cur, held, present, p, near, far)
    if not (type(cur) == "table" and cur.key and present and present[cur.key]) then return nil end
    if not (type(p) == "table" and p.wx and cur.wx and cur.cont == p.cont) then return nil end
    local limit = (held == cur.key) and (far or RW.FAR) or (near or RW.NEAR)
    if dist(p.wx, p.wy, cur.wx, cur.wy) <= limit then return cur.key end
    return nil
end

-- Called from N:Options with the step first now (N.current) and you: the key to keep first, or nil.
function RW.Arrived(present, p)
    local N = ns.nav
    local c = N and N.current
    local cur = c and c.goal and c.point and { key = c.goal.key, cont = c.point.cont, wx = c.point.wx, wy = c.point.wy } or nil
    local key = RW.Hold(cur, RW.held, present, p)
    if key ~= RW.held then
        if key then
            ns:Log("nav", string.format("arrived: %s stays first until it's done (you're within %d yd of it)",
                tostring(c.goal.text or key), RW.NEAR))
        elseif RW.held then
            ns:Log("nav", string.format("arrived: %s no longer held (done, picked over, or you're over %d yd away)",
                tostring(RW.heldText or RW.held), RW.FAR))
        end
        RW.held, RW.heldText = key, key and c.goal.text or nil
    end
    return key
end

-- (0.35.705) "The arrows kept popping between two next steps ... the text would go from short to long,
-- short to long ... it should just point to the area, not be bouncing like that and thrashing, and it
-- should stay that way for a while. Kind of like a buffer or a debounce." Two steps that cost nearly the
-- same swap places at each replan. Now a step that's just become first stays first for RW.SETTLE seconds,
-- unless it's done (off the route); a step you pick, a held trip, full bags and arriving come before this.
RW.SETTLE = 60
-- Pure: the step kept first because it only just became first, or nil. cur: its key; since: when it
-- became first (time()); present: the route's keys.
function RW.Settle(cur, since, present, now, secs)
    if not (cur and since and present and present[cur]) then return nil end
    if (now or 0) - since < (secs or RW.SETTLE) then return cur end
    return nil
end
-- From N:Options: the step first now, if it became first under RW.SETTLE seconds ago.
function RW.Settled(present, now)
    local N = ns.nav
    local c = N and N.current
    local key = c and c.goal and c.goal.key
    if key ~= RW.sinceKey then return nil end   -- (the first step as RW.Changed last saw it)
    return RW.Settle(key, RW.since, present, now or time())
end

-- (0.35.706) "Are you getting all of this strangeness?" The record showed the first step going back and
-- forth every 30 s while the route went 18 steps, 17, 18, 17: one step came and went and took the order
-- with it, and which one wasn't said. Nor was what Flow had asked to put first. Now each plan's steps are
-- compared with the last plan's (RW.NotePlan), and N:Options says what it forced first and why
-- (RW.Forced); a change of first step carries both, and a plan that didn't start with the step asked for
-- is a problem of its own.
-- Pure: what came and went between two plans. before, after: { key = text }. -> added, removed (texts, sorted)
function RW.Diff(before, after)
    local added, removed = {}, {}
    for k, text in pairs(after or {}) do if before and not before[k] then added[#added + 1] = text end end
    for k, text in pairs(before or {}) do if not (after and after[k]) then removed[#removed + 1] = text end end
    table.sort(added); table.sort(removed)
    return added, removed
end
function RW.NotePlan(result)
    local now = {}
    for _, s in ipairs(result or {}) do
        if s.goal and s.goal.key then now[s.goal.key] = tostring(s.goal.text or s.goal.key) end
    end
    local added, removed = RW.Diff(RW.planKeys, now)
    if #added > 0 or #removed > 0 then RW.lastDiff = { added = added, removed = removed } end
    RW.planKeys = now
end
-- From N:Options: the step it put first and why ("you picked it", "trip", "urgent", "arrived", "settling").
function RW.Forced(key, by) RW.forced = key and { key = key, by = by } or nil end

-- (0.35.708) The arrow's way for one step ("direct", "path", "gate", "entrance", "fly", "ride", "hop")
-- going back and forth, as its second line did in Thunder Bluff: each change is counted, a change back
-- within RW.HOW_SECS is a flip, and the flips are logged (once per step and pair) and noted as a problem.
RW.HOW_SECS = 10
RW.howFlips = RW.howFlips or 0
-- Pure: a change of way. last: { key, how, prev, at }; -> "same", "new" (another step), "change", "flip"
function RW.HowChange(last, key, how, now, secs)
    if not (last and last.key == key) then return "new" end
    if last.how == how then return "same" end
    if last.prev == how and now - (last.at or 0) <= (secs or RW.HOW_SECS) then return "flip" end
    return "change"
end
local lastHow, howLogged = nil, {}
-- (0.35.723) The arrow's flips, by step and the two ways: { text, a, b, count, first, last }, at most RW.HOW_KEEP.
RW.HOW_KEEP = 10
RW.howHist = RW.howHist or {}
-- Pure-ish: count one flip in hist (the two ways in either order are one pair).
-- (0.35.731) why: what made the arrow take the way it flipped to ("close by", "the trail led off at a wide
-- angle", N.howWhy in Nav.lua), counted per reason: e.whys = { ["direct: close by"] = 3 }.
function RW.CountHowFlip(hist, text, a, b, now, why)
    local x, y = tostring(a), tostring(b)
    if x > y then x, y = y, x end
    local function addWhy(e)
        if why then e.whys = e.whys or {}; e.whys[why] = (e.whys[why] or 0) + 1 end
        return e
    end
    for _, e in ipairs(hist) do
        if e.text == text and e.a == x and e.b == y then e.count, e.last = e.count + 1, now return addWhy(e) end
    end
    local e = { text = text, a = x, b = y, count = 1, first = now, last = now }
    hist[#hist + 1] = e
    while #hist > RW.HOW_KEEP do table.remove(hist, 1) end
    return addWhy(e)
end
-- Pure: a flip's reasons, most first ("direct: close by x3, path: a trail you've walked x2"), or nil.
function RW.WhyWords(whys)
    if type(whys) ~= "table" then return nil end
    local list = {}
    for w, n in pairs(whys) do list[#list + 1] = { w = w, n = n } end
    if #list == 0 then return nil end
    table.sort(list, function(p, q) if p.n ~= q.n then return p.n > q.n end return p.w < q.w end)
    local parts = {}
    for _, e in ipairs(list) do parts[#parts + 1] = e.w .. " x" .. e.n end
    return table.concat(parts, ", ")
end
function RW.NoteHowFlip(text, a, b, now, why) return RW.CountHowFlip(RW.howHist, tostring(text), a, b, now, why) end
function RW.NoteHow(key, text, how, now, why)
    if not key then return nil end
    local c = RW.HowChange(lastHow, key, how, now)
    if c == "same" then return c end
    if c == "flip" then
        RW.howFlips = RW.howFlips + 1
        -- (0.35.723) Kept in the record itself, by step and pair: the log line scrolled out of the 60 kept.
        pcall(RW.NoteHowFlip, text or key, lastHow.how, how, time(), why and (tostring(how) .. ": " .. why) or nil)
        local pair = key .. ":" .. table.concat({ tostring(lastHow.how), tostring(how) }, "/")
        if not howLogged[pair] then
            howLogged[pair] = true
            ns:Log("nav", string.format("the arrow's way for %s flipped between %s and %s", tostring(text or key), tostring(lastHow.how), tostring(how)))
            if ns.problems and ns.problems.Note then ns.problems.Note("route", "arrow", "the arrow's way for one step flipped back and forth (see the log)") end
        end
    end
    lastHow = { key = key, how = how, prev = c ~= "new" and lastHow.how or nil, at = now }
    return c
end

-- Pure: is this change a flip back? history: earlier changes, newest last; e: this one. -> true/false
function RW.IsFlip(history, e, secs)
    local prev = history and history[#history]
    if not (prev and e and prev.to and e.to) then return false end
    return e.to == prev.from and e.from == prev.to and (e.t or 0) - (prev.t or 0) <= (secs or RW.FLAP_SECS)
end

-- Pure: one change as a line. e: { t, from, fromText, to, toText, level, steps, why, zone, yards }
function RW.Line(e, clock)
    clock = clock or function(t) return date and date("%H:%M:%S", t) or tostring(t) end
    return string.format("%s  %s  <-  %s  (level %s, %s step(s), %s%s%s)",
        clock(e.t or 0), tostring(e.toText or e.to), tostring(e.fromText or e.from or "nothing"),
        tostring(e.level or "?"), tostring(e.steps or "?"), e.zone and ("in " .. e.zone) or "zone ?",
        e.yards and string.format(", %d yd away", e.yards) or "", e.why and ("; held: " .. e.why) or "")
end

-- Pure: the second line of a change: what came and went, what was asked for first. nil: nothing to say.
function RW.MoreLine(e)
    local parts = {}
    local function list(t) return #t > 3 and (table.concat({ t[1], t[2], t[3] }, "; ") .. string.format(" and %d more", #t - 3)) or table.concat(t, "; ") end
    if e.added and #e.added > 0 then parts[#parts + 1] = "came in: " .. list(e.added) end
    if e.removed and #e.removed > 0 then parts[#parts + 1] = "went: " .. list(e.removed) end
    if e.forced then
        parts[#parts + 1] = (e.ignored and "ASKED FOR ANOTHER FIRST: " or "asked first: ") .. tostring(e.forced) .. " (" .. tostring(e.forcedBy) .. ")"
            .. (e.waits and ", but it waits for another step: planned without it" or "")
            .. ((e.ignored and e.forcedAt) and string.format(", it was step %d of the plan", e.forcedAt) or "")
            .. ((e.ignored and e.forcedAt == false) and ", and it wasn't on the plan at all" or "")
    end
    return #parts > 0 and table.concat(parts, " | ") or nil
end

-- Called by Nav.lua (N.NoteFirst) when the first step changes.
function RW.Changed(old, new, steps, why, now)
    if not (new and new.key) then return nil end
    local level = UnitLevel and ns.api and ns.api.Safe and ns.api.Safe(UnitLevel("player")) or nil
    local zone = GetZoneText and GetZoneText() or nil
    local e = { t = now or time(), from = old and old.key, fromText = old and old.text, to = new.key, toText = new.text,
                level = level, steps = steps, why = why, zone = zone, yards = new.yards and math.floor(new.yards + 0.5) }
    -- What came and went since the plan before, and what Flow asked to put first.
    if RW.lastDiff then e.added, e.removed, RW.lastDiff = RW.lastDiff.added, RW.lastDiff.removed, nil end
    if RW.forced then
        e.forced, e.forcedBy = RW.forced.key, RW.forced.by
        local PL = ns.planner
        local refused = PL and PL.firstRefused and PL.firstRefused.key == RW.forced.key
        if refused then
            e.waits = true   -- (0.35.719: it waits for another step: planned without it, Planner.lua P.FirstReady)
        elseif RW.forced.key ~= new.key then
            e.ignored = true
            -- (0.35.731) Where it went instead: step N of the plan, or not on it at all.
            local fa = PL and PL.firstAt
            if fa and fa.key == RW.forced.key then e.forcedAt = fa.at or false end
            if ns.problems and ns.problems.Note then
                ns.problems.Note("route", "planner", "the route was asked to start with one step (" .. tostring(RW.forced.by) .. ") and started with another")
            end
        end
    end
    local h = RW.history
    if RW.IsFlip(h, e) then
        e.flip = true
        RW.flips = RW.flips + 1
        if RW.flips >= 2 and ns.problems and ns.problems.Note then
            ns.problems.Note("route", "first step", "the route's first step went back and forth between two steps (see route changes)")
        end
    end
    h[#h + 1] = e
    while #h > RW.KEEP do table.remove(h, 1) end
    RW.sinceKey, RW.since = new.key, e.t   -- (RW.Settled keeps it first for a while)
    return e
end

function RW.Lines()
    local out = { string.format("Flow: the route's first step changed %d time(s) this session (the last %d below), %d of them back to the one before; the arrow's way flipped %d time(s); arrived and held: %s",
        #RW.history, math.min(#RW.history, RW.KEEP), RW.flips, RW.howFlips or 0, tostring(RW.heldText or RW.held or "nothing")) }
    for _, e in ipairs(RW.howHist or {}) do
        local why = RW.WhyWords(e.whys)
        out[#out + 1] = string.format("  ARROW %s: its way flipped between %s and %s, %d time(s), %s to %s%s", tostring(e.text), e.a, e.b, e.count,
            date and date("%H:%M:%S", e.first) or tostring(e.first), date and date("%H:%M:%S", e.last) or tostring(e.last),
            why and ("; why: " .. why) or "")
    end
    for _, e in ipairs(RW.history) do
        out[#out + 1] = "  " .. (e.flip and "FLIP " or "") .. RW.Line(e)
        local more = RW.MoreLine(e)
        if more then out[#out + 1] = "      " .. more end
    end
    return out
end
