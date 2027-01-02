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

local dist = ns.api.Dist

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

-- (0.35.862) Held over a reload. "Flow sent me to accept Bodyguard for Hire, then switched to Befouled by
-- Satyr": the switch was the /reload at 18:23:39. The step you'd arrived at was held in memory only, so
-- the first plan after the reload started from nothing and put another step first ("<- nothing" in the
-- route changes, no broken promise). Now the held step is saved (per character, nav.arrivedHold, as the
-- trip your hearthstone was used for is: nav.trip), and in the first RW.RELOAD_WAIT seconds after a load
-- it's held again once it's back on the route, if you're still within RW.FAR yards of it and it was held
-- less than RW.RELOAD_KEEP seconds ago.
RW.RELOAD_WAIT = 60
RW.RELOAD_KEEP = 900
-- Pure: the saved hold to take up again, or nil. saved: { key, cont, wx, wy, at }; present: the route's
-- keys; p: you; now: time(); loaded: time() of the load.
function RW.Restored(saved, present, p, now, loaded)
    if type(saved) ~= "table" or not saved.key or not (present and present[saved.key]) then return nil end
    if not (now and loaded and now - loaded <= RW.RELOAD_WAIT) then return nil end
    if not (saved.at and now - saved.at <= RW.RELOAD_KEEP) then return nil end
    if not (type(p) == "table" and p.wx and saved.wx and saved.cont == p.cont) then return nil end
    if dist(p.wx, p.wy, saved.wx, saved.wy) > RW.FAR then return nil end
    return saved.key
end
RW.loadedAt = time and time() or 0
-- (26.53.157) "Flow told me to come to Stranglethorn Vale ... and now it's telling me to cast Teleport: Moonglade." A step
-- you can do wherever you are has your own spot for its place, so you were "within 450 yd of it" wherever you went, and the
-- hold never let go. No such step is arrived at: a cast, your hearthstone, a thing to use or make where you stand.
-- Pure: is it one? goal: the step
function RW.InPlace(goal) return type(goal) == "table" and (goal.anywhere or goal.cast) and true or false end
-- The route's step of that key, or nil
local function stepOf(key)
    for _, g in ipairs(key and ns.nav and ns.nav:Goals() or {}) do if g.key == key then return g end end
    return nil
end
local function saveHold(key, text, point)
    if not (ns.db and ns.db.nav) then return end
    local had = ns.db.nav.arrivedHold
    if key and type(had) == "table" and had.key == key then
        had.at = time()   -- (still held: only when)
    elseif key and point then
        ns.db.nav.arrivedHold = { key = key, text = text, cont = point.cont, wx = point.wx, wy = point.wy, at = time(), placed = true }
    elseif not key then
        ns.db.nav.arrivedHold = nil
    end
end

-- (26.53.157) A hold that began right after you changed a mode or the order, kept for the diagnostics: that's how the cast stuck.
RW.MODE_HOLDS = 6
function RW.NoteModeHold(text, mode, now)
    RW.modeHolds = RW.modeHolds or {}
    RW.modeHolds[#RW.modeHolds + 1] = { t = now, text = text, mode = mode }
    while #RW.modeHolds > RW.MODE_HOLDS do table.remove(RW.modeHolds, 1) end
end

-- Called from N:Options with the step first now (N.current) and you: the key to keep first, or nil.
function RW.Arrived(present, p)
    local N = ns.nav
    -- (26.52.95) A step done on the way to the others isn't one to stand at: with its mobs all over the area you're
    -- always "there", and it held the route (Spread.lua). The step the arrow leads to now can be held instead.
    if RW.held and ns.spread and ns.spread.IsAlong(RW.held) then
        ns:Log("nav", string.format("arrived: %s no longer held (it's done on the way)", tostring(RW.heldText or RW.held)))
        RW.held, RW.heldText = nil, nil
        saveHold(nil)
    end
    local c = N and N.current
    local saved = ns.db and ns.db.nav and ns.db.nav.arrivedHold
    -- (26.53.157) One done where you stand (it may have had a place until now: the boat, before your hearthstone was ready).
    for _, key in ipairs({ RW.held or false, saved and saved.key or false }) do
        if key and RW.InPlace(stepOf(key)) then
            ns:Log("nav", string.format("arrived: %s no longer held (it's done where you stand)", tostring(RW.heldText or saved and saved.text or key)))
            RW.held, RW.heldText, saved = nil, nil, nil
            saveHold(nil)
            break
        end
    end
    -- Just reloaded: the step held before it, once it's back (see above).
    if not RW.held and saved then
        local back = RW.Restored(saved, present, p, time(), RW.loadedAt)
        if back then
            RW.held, RW.heldText = back, saved.text
            ns:Log("nav", string.format("arrived: %s held again after the reload (you're within %d yd of it)", tostring(saved.text or back), RW.FAR))
            if not (c and c.goal and c.goal.key == back) then
                saved.at = time()
                return back
            end
        elseif time() - (RW.loadedAt or 0) > RW.RELOAD_WAIT then
            saveHold(nil)
        end
    end
    local cur = c and c.goal and c.point and { key = c.goal.key, cont = c.point.cont, wx = c.point.wx, wy = c.point.wy } or nil
    -- (26.53.56) You were at whoever has the key, and have it now: the hold goes on to what it opens (NeedsFirst.lua).
    local after = cur and ns.needsFirst.After(cur.key, present, p) or nil
    local text, point = c and c.goal and c.goal.text, c and c.point
    if after then cur, text, point = after, after.text, after end
    if cur and RW.InPlace(stepOf(cur.key) or not after and c.goal) then cur = nil end
    local key = RW.Hold(cur, RW.held, present, p)
    if key and key == RW.held and point then saveHold(key, RW.heldText, point) end
    if key ~= RW.held then
        if key then
            local mode = ns.modeBack.Since(time())
            ns:Log("nav", string.format("arrived: %s stays first until it's done (you're within %d yd of it)%s",
                tostring(text or key), RW.NEAR, mode and ("; right after " .. mode) or ""))
            if mode then RW.NoteModeHold(text or key, mode, time()) end
        elseif RW.held then
            ns:Log("nav", string.format("arrived: %s no longer held (done, picked over, or you're over %d yd away)",
                tostring(RW.heldText or RW.held), RW.FAR))
        end
        RW.held, RW.heldText = key, key and text or nil
        saveHold(key, RW.heldText, key and point or nil)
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
    if RW.Mine() then ns.modeBack.Noted(result); RW.SentAway(result, time()) end   -- (26.53.157)
end
-- From N:Options: the step it put first and why ("you picked it", "trip", "urgent", "arrived", "settling").
-- (26.52.101) What you put first was undone (Picks.lua): none of those steps is held any longer. keys: { [key] = any }
function RW.Forget(keys)
    if RW.held and keys[RW.held] then RW.held, RW.heldText = nil, nil end
    local saved = ns.db.nav.arrivedHold
    if saved and keys[saved.key] then saveHold(nil) end
    if RW.sinceKey and keys[RW.sinceKey] then RW.sinceKey, RW.since = nil, nil end
    if RW.forced and keys[RW.forced.key] then RW.forced = nil end
end
function RW.Forced(key, by) RW.forced = key and { key = key, by = by } or nil end

-- (0.35.708) The arrow's way for one step ("direct", "path", "gate", "entrance", "fly", "ride", "hop")
-- going back and forth, as its second line did in Thunder Bluff: each change is counted, a change back
-- within RW.HOW_SECS is a flip, and the flips are logged (once per step and pair) and noted as a problem.
RW.HOW_SECS = 10
RW.howFlips = RW.howFlips or 0
-- Pure: a change of way. last: { key, how, prev, at }; -> "same", "new" (another step), "change", "flip"
-- (0.35.936) target: what the arrow leads to for this step now ("step", a gate by its place, "fly",
-- "ride"). Another target is a new start, not a flip: "Turn in: Going, Going, Guano!: gate and path"
-- (12 Dec 17:49) was the trail to Undercity's gate, the gate itself from 80 yd, then the trail to the
-- step once through it: three ways in a few seconds, each the next part of one walk.
-- (26.52.7) pt: where the step is now ({ wx, wy }). A step whose spot moved RW.HOW_MOVED yards or more since the
-- last change is a new start too: "Portals of the Legion: direct: close by (after path ...; about 0 yd away)" was
-- the next portal becoming the step's spot, and a giver who walks moves the step with them.
RW.HOW_MOVED = 100
function RW.Moved(a, b)
    if not (type(a) == "table" and type(b) == "table" and a.wx and b.wx and a.wy and b.wy) then return false end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return dx * dx + dy * dy >= RW.HOW_MOVED * RW.HOW_MOVED
end
function RW.HowChange(last, key, how, now, secs, target, pt)
    if not (last and last.key == key) then return "new" end
    if target ~= nil and last.target ~= nil and last.target ~= target then return "new" end
    if RW.Moved(last.pt, pt) then return "new" end
    if last.how == how then return "same" end
    if last.prev == how and now - (last.at or 0) <= (secs or RW.HOW_SECS) then return "flip" end
    return "change"
end
local lastHow, howLogged = nil, {}
-- (0.35.723) The arrow's flips, by step and the two ways: { text, a, b, count, first, last }, at most RW.HOW_KEEP.
RW.HOW_KEEP = 10
RW.howHist = RW.howHist or {}
-- (0.35.812) Kept across sessions (ns.db.nav.howFlips): the problems list counted 64 flips on 0.35.807,
-- and the reload that saved it began a session with none, so nothing said which step or which ways.
-- Each record carries the version it was last seen on (e.v).
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.howFlips = saved.nav.howFlips or {}
    for _, e in ipairs(RW.howHist) do saved.nav.howFlips[#saved.nav.howFlips + 1] = e end
    RW.howHist = saved.nav.howFlips
    -- (0.35.825) Asked-for first steps recorded by the self-tests' own clocks (time 100, 5000: 1970) were
    -- kept as the player's until 0.35.825 stopped the tests making them: dropped.
    RW.DropTestIgnored(saved.nav.firstIgnored)
    -- (26.53.157) A hold on a crossing from before it was known whether that's a place or a cast: dropped. The step first at logout
    -- is still weighed first (LoginPromise.lua).
    local hold = saved.nav.arrivedHold
    if type(hold) == "table" and not hold.placed and (tostring(hold.key):find("^cross:") or tostring(hold.key):find("^tour:")) then saved.nav.arrivedHold = nil end
end)
-- (0.35.862) The step you'd arrived at, kept over a reload: one character's (RW.Restored).
ns:PerCharacter("nav.arrivedHold")
ns:PerCharacter("nav.sentOver")   -- (26.53.157: what the last crossing was for, RW.Landed)
-- Pure: drop the records whose time is a test's made-up clock (before 2001). -> how many dropped
function RW.DropTestIgnored(list)
    local n = 0
    for i = #(list or {}), 1, -1 do
        if type(list[i]) ~= "table" or (tonumber(list[i].t) or 0) < 1e9 then table.remove(list, i); n = n + 1 end
    end
    return n
end
-- Pure-ish: whether a route change is the player's, not a self-test's (0.35.825). Three tests called
-- RW.Changed with steps of their own while the player's real "arrived" step was still the one asked
-- first: every test run noted "the route was asked to start with one step (arrived) and started with
-- another" three times (x102) and kept three made-up cases across sessions. While the tests run, a
-- change is theirs, unless a test asks for the record itself (RW.recordInTests).
function RW.Mine(running, recordInTests)
    if running == nil then running = ns.tests and ns.tests.running end
    if recordInTests == nil then recordInTests = RW.recordInTests end
    return (not running) or (recordInTests == true)
end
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
function RW.NoteHowFlip(text, a, b, now, why)
    local e = RW.CountHowFlip(RW.howHist, tostring(text), a, b, now, why)
    if e and ns.Version then e.v = ns.Version() end
    return e
end
-- (0.35.880) Pure: does the arrow's way count as a flip now? Not on a flight: you aren't walking, and the
-- way to a step after you land changes as you fly over trails and gates ("Turn in: Shipping Label: gate and
-- path, 5 times" in 16 s of a flight to Zoram'gar; three of the session's six were in the air).
function RW.HowCounts(onTaxi) return not onTaxi end
-- (0.35.936) Pure: a flip's reason in full: the way it went to and why, the way it left and why, and
-- how far the step was (to the nearest 100 yd, so the same flip counts as one reason):
-- "direct: no trail near you (after path: a trail you've walked; about 200 yd away)". A record that
-- said only "direct: no trail near you x1" (Zeppelin to Undercity, 12 Dec 17:47) couldn't tell a
-- trail lost beside you from one flown over aboard the zeppelin.
-- (26.52.38) firstWhy: why it went the way it's back to, the time before: "direct: the trail ends here (after
-- path: ...)" couldn't say what had made it straight to begin with, which is half of a flip.
function RW.FlipWhy(how, why, wasHow, wasWhy, yards, firstWhy)
    if not why then return nil end
    local s = tostring(how) .. ": " .. tostring(why)
    local bits = {}
    if wasHow then bits[#bits + 1] = "after " .. tostring(wasHow) .. (wasWhy and (": " .. tostring(wasWhy)) or "") end
    if firstWhy and firstWhy ~= why then bits[#bits + 1] = "before that " .. tostring(how) .. ": " .. tostring(firstWhy) end
    if type(yards) == "number" then bits[#bits + 1] = string.format("about %d yd away", math.floor(yards / 100 + 0.5) * 100) end
    return #bits > 0 and (s .. " (" .. table.concat(bits, "; ") .. ")") or s
end
-- (0.35.954) Pure: did the planner ignore what it was asked to put first? at: where the asked step is in the
-- planner's last plan (1: first, as asked; false: not on it; nil: not known); shared: the plan shown is
-- your party's shared route, not the planner's.
function RW.PlannerIgnored(at, shared)
    if shared then return false end
    return at ~= 1
end
function RW.NoteHow(key, text, how, now, why, target, yards, pt)
    if not key then return nil end
    local c = RW.HowChange(lastHow, key, how, now, nil, target, pt)
    if c == "same" then return c end
    if c == "flip" then
        RW.howFlips = RW.howFlips + 1
        -- (0.35.723) Kept in the record itself, by step and pair: the log line scrolled out of the 60 kept.
        pcall(RW.NoteHowFlip, text or key, lastHow.how, how, time(), RW.FlipWhy(how, why, lastHow.how, lastHow.why, yards, lastHow.prevWhy))
        local pair = key .. ":" .. table.concat({ tostring(lastHow.how), tostring(how) }, "/")
        if not howLogged[pair] then
            howLogged[pair] = true
            ns:Log("nav", string.format("the arrow's way for %s flipped between %s and %s", tostring(text or key), tostring(lastHow.how), tostring(how)))
            if ns.problems and ns.problems.Note then ns.problems.Note("route", "arrow", "the arrow's way for one step flipped back and forth (see the log)") end
        end
    end
    lastHow = { key = key, how = how, prev = c ~= "new" and lastHow.how or nil, prevWhy = c ~= "new" and lastHow.why or nil,
        at = now, target = target, why = why,
        pt = type(pt) == "table" and { wx = pt.wx, wy = pt.wy } or nil }
    return c
end

-- Pure: is this change a flip back? history: earlier changes, newest last; e: this one. -> true/false
-- (0.35.938) Not when the step it came back from has left the route (e.fromGone: done, or no longer a
-- step): "Learn the flight path: Urda" went first, was learned 49 s later and the step before came back.
-- That is the route carrying on, not going back and forth.
function RW.IsFlip(history, e, secs)
    local prev = history and history[#history]
    if not (prev and e and prev.to and e.to) or e.fromGone or e.mode then return false end   -- (e.mode: you changed the mode or the order)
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
    if e.kept then parts[#parts + 1] = "keep-first rule: " .. e.kept end   -- (26.53.97: P.KeepWords, always there)
    if e.mode then parts[#parts + 1] = "right after " .. e.mode end   -- (26.53.157)
    if e.chose then parts[#parts + 1] = "just before: " .. e.chose end
    if e.took then parts[#parts + 1] = "a quicker way, taken by " .. (e.took == "countdown" and "the countdown" or "your click") end
    if e.forced then
        parts[#parts + 1] = (e.ignored and "ASKED FOR ANOTHER FIRST: " or "asked first: ") .. tostring(e.forced) .. " (" .. tostring(e.forcedBy) .. ")"
            .. ((e.waits and e.via) and (", but it waits for " .. tostring(e.via) .. ": that goes first") or "")
            .. ((e.waits and not e.via) and ", but it waits for another step: planned without it" or "")
            .. (e.beside and ", after the steps beside you (Beside.lua)" or "")
            .. ((e.ignored and e.forcedAt) and string.format(", it was step %d of the plan", e.forcedAt) or "")
            .. ((e.ignored and e.forcedAt == false) and ", and it wasn't on the plan at all" or "")
    end
    return #parts > 0 and table.concat(parts, " | ") or nil
end

-------------------------------------------------------------------------------
-- Broken promises (0.35.775)
--
-- "This one told me to go to Undercity. I got here. And that's going to be a really terrible experience
-- because some people are just going to go to Orgrimmar. And it should have stuck with me getting all my
-- quest stuff here ... capture enough data that you're going to be able to figure out when that happens,
-- and then prevent it in the future, and keep examining the problems and the themes."
--
-- A promise: the route sent you toward a step, and you went (RW.PROMISE_YARDS nearer, or RW.PROMISE_SECS
-- on the way). Broken: before that step was done (it's still on the route), another went first, and not
-- one on the way to it, not one you picked. Each is kept with what you'd put in (yards nearer, seconds,
-- yards left), what took over, and a theme: the kind of rule that did it (RW.Theme). The themes are
-- counted across sessions (ns.db.nav.promises), so the ones that keep coming back are the ones to fix
-- with a rule that covers them all (see CLAUDE.md, "Broken promises").
-------------------------------------------------------------------------------
RW.PROMISE_YARDS = 300   -- yards nearer the step: you went for it
RW.PROMISE_SECS = 90     -- or this long heading there (a zeppelin, a long road)
RW.PROMISE_KEEP = 25     -- broken promises kept in the record (themes are counted apart, for good)
RW.promisesNow = RW.promisesNow or {}
-- Pure: is the new first step on the way to the old one? yards: you to new, new to old, you to old.
function RW.OnTheWay(toNew, newToOld, toOld)
    if not (toNew and newToOld and toOld) or toOld < 0 then return false end
    return toNew + newToOld <= toOld * 1.2 + 150
end
-- Pure: was a promise broken? c: { progress, elapsed, onRoute, onTheWay, picked, atTravel }
-- (0.35.852: atTravel: you stood at the flight master or tower of a travel step: you'd gone for it,
-- however short the walk there was.)
RW.AT_TRAVEL = 150   -- yards from a travel step's spot
function RW.Broken(c)
    if type(c) ~= "table" or not c.onRoute or c.picked or c.onTheWay then return false end
    -- (0.35.927: c.login: the step first when you logged out, a promise however far you'd gone: LoginPromise.lua.)
    return RW.Went(c) or (c.login or c.taken) and true or false
end
RW.AT_HELD = 100   -- yards from a step: you were at it
-- Pure: have you gone for a step? c: { progress, elapsed, atTravel } (TravelPromise.lua asks too)
function RW.Went(c)
    return (c.progress or 0) >= RW.PROMISE_YARDS or ((c.elapsed or 0) >= RW.PROMISE_SECS and (c.progress or 0) > 50) or c.atTravel and true or false
end
-- Pure: the kind of rule that took over. c: { newKey, newText, added = { texts }, forcedBy, oldAway, steadyWon }
RW.THEMES = {
    urgent = "an urgent step (full bags, broken gear)",
    crossing = "a crossing (zeppelin, boat, hearthstone) went first",
    hold = "a hold for another step (arrived, settling, a trip)",
    zone = "the step went behind your zones (the zone rule)",
    came = "a new step came onto the route and went first",
    cost = "a shorter order (the planner), clear enough to change",
    travel = "a flight or zeppelin you went for lost the step it was for",
    waits = "the step was made to wait for another (an escort, a pickup or a hand-in put before it)",   -- (0.35.863)
    cut = "the step fell out of the steps planned (the cut to the nearest)",                -- (0.35.863)
    held = "the step you were at was taken off the route by a hold: a death there, its elites or its level (the record says which)",   -- (26.53.299)
    gone = "the step itself wasn't there any more: what makes it had let it go (the record says why)",   -- (26.53.72)
    pass = "a later part of the plan put another step first, after the keep-first rule (the record says which)",   -- (26.53.97)
    login = "the step first when you logged out (or reloaded) wasn't first after it",       -- (0.35.927)
    countdown = "a quicker way was taken by the countdown, not by your click (the Flow menu, Planner)",   -- (0.35.945)
    other = "reordered, cause not known",
}
-- (0.35.945) A quicker way taken (BetterRoute.lua BR.Take): the hold on `held` ended, by "click" (Take it:
-- your pick, no broken promise) or by "countdown" (nobody clicked: recorded, as its own theme, so the
-- record shows how far you'd gone for the step each time; it isn't a problem to fix, you can turn it off).
RW.TOOK_SECS = 60   -- the change of first step that follows comes with the next plan; later ones aren't its doing
function RW.Took(held, how, now) RW.took = held and { held = held, how = how, t = now or time() } or nil end
-- Pure: is a change away from the step `oldKey` at `now` the doing of that take? -> "click", "countdown" or nil
function RW.TookHow(took, oldKey, now, secs)
    if type(took) ~= "table" or not oldKey or took.held ~= oldKey then return nil end
    if (now or 0) - (took.t or 0) > (secs or RW.TOOK_SECS) or (now or 0) < (took.t or 0) then return nil end
    return took.how
end
-- c.keep: the planner's P.KeepWhy for the step you were heading to (0.35.863): it couldn't stay first
-- because it waited for another step, or wasn't planned at all.
function RW.Theme(c)
    if type(c) ~= "table" then return "other" end
    local key = tostring(c.newKey or "")
    if c.took == "countdown" then return "countdown" end   -- (0.35.945: whatever went first, the countdown let it)
    if c.held then return "held" end
    if c.forcedBy == "urgent" or c.forcedBy == "started" then return "urgent" end   -- (26.53.200: a quest that began: StartedQuest.lua)
    if c.login then return "login" end   -- (0.35.927: whatever took over, it did so across a logout)
    if c.keep == "waits" or c.keep == "after" then return "waits" end
    if c.keep == "cut" then return "cut" end
    if c.keep == "gone" then return "gone" end   -- (26.53.72: a travel step not made again; it was counted as "cut")
    if c.travel and not c.steadyWon then return "travel" end   -- (0.35.852)
    if c.led then return "pass" end   -- (26.53.97: P.led)
    if key:find("^cross:") or key:find("^ride:") or key:find("^tour:") then return "crossing" end
    local holds = { arrived = true, settling = true, trip = true, hearthstone = true, flight = true, ride = true, zeppelin = true, crossing = true,
                    ["flight step"] = true,    -- (0.35.807: N:Options put a flight step first, FlightStep.lua)
                    frozen = true }            -- (0.35.852: at the flight master, the flight map open: RouteSettle.lua)
    if holds[c.forcedBy or ""] then return "hold" end
    if c.oldAway then return "zone" end
    for _, a in ipairs(c.added or {}) do if a == c.newText then return "came" end end
    if c.steadyWon then return "cost" end
    return "other"
end
-- Pure-ish: count one in the saved record. rec: ns.db.nav.promises ({ themes = { [theme] = { n, last } }, recent }).
function RW.KeepPromise(rec, e, max)
    rec.themes = rec.themes or {}
    local th = rec.themes[e.theme] or { n = 0 }
    th.n, th.last = th.n + 1, e.t
    rec.themes[e.theme] = th
    rec.recent = rec.recent or {}
    rec.recent[#rec.recent + 1] = e
    while #rec.recent > (max or RW.PROMISE_KEEP) do table.remove(rec.recent, 1) end
    return rec
end
-- Pure: one as a line.
function RW.PromiseLine(e, clock)
    clock = clock or function(t) return date and date("%m-%d %H:%M", t) or tostring(t) end
    return string.format("%s  [%s] turned from %s (%d yd nearer in %ds, %d yd left) to %s%s%s", clock(e.t or 0), tostring(e.theme),
        tostring(e.fromText), math.floor(e.progress or 0), math.floor(e.elapsed or 0), math.floor(e.left or 0), tostring(e.toText),
        e.zone and (" in " .. e.zone) or "", e.more and ("; " .. e.more) or "")
end
-- (0.35.807) Pure: is the new first step the way to the old one? A flight step (FlightStep.lua) or a
-- zeppelin's (Crossings.lua C.RideStep) says which step waits for it (goal.before): going there first
-- keeps the promise, wherever the flight master stands. goals: the route's steps.
function RW.WayTo(goals, newKey, oldKey)
    if not (newKey and oldKey) then return false end
    for _, g in ipairs(goals or {}) do
        -- (26.53.107: the bank visit is the way to each craft that waits for it.)
        -- (26.53.194: an errand before you leave town, Errands.lua.)
        if type(g) == "table" and g.key == newKey then return g.before == oldKey or (g.serves ~= nil and g.serves[oldKey] == true) or g.errand == true and ns.errands.OnTheWay(newKey) end
    end
    return false
end
-- (0.35.931) Pure-ish: did you change what you chose for the route (your custom route, the order, a pick) since
-- this trip started? start: RW.trip0 (its choice: LP.ChoiceKey then; none: not known, not changed).
function RW.ChoiceChanged(start)
    local LPm = ns.loginPromise
    if not (type(start) == "table" and start.choice and LPm and LPm.ChoiceKey) then return false end
    return start.choice ~= LPm.ChoiceKey(LPm.Choice())
end
-- (26.52.17) Pure: is the new first step one of the steps beside you put before the long way off you were sent
-- on (Beside.lua, P.beside)? The trip comes after them, so it isn't turned away from.
function RW.PutOff(info, oldKey, newKey)
    if type(info) ~= "table" or not (oldKey and newKey) then return false end
    return (info.key == oldKey or info.leads == oldKey) and info.set ~= nil and info.set[newKey] == true
end
-- Called from RW.Changed. old/new: N.NoteFirst's (old has onRoute, away, toNew/newToOld), e: the change.
function RW.CheckPromise(old, new, e)
    local start = RW.trip0
    -- (0.35.927) Across a logout the promise is the step first at logout (LoginPromise.lua), not a trip this session.
    if old and old.login then start = { key = old.key, yards = old.yards, t = e.t } end
    if not (old and start and start.key == old.key and old.yards and old.yards >= 0 and start.yards) then return nil end
    local wayTo = ns.nav and ns.nav.Goals and RW.WayTo(ns.nav:Goals(), new.key, old.key)
    -- (0.35.852) A travel step's promise is the trip: a step near the flight master isn't "on the way" to it.
    local c = { progress = start.yards - old.yards, elapsed = (e.t or 0) - (start.t or 0), onRoute = old.onRoute or old.held ~= nil,
                -- (26.53.299) Held while you were at it: broken however near you started. A death there is always that.
                taken = old.held and (old.held.why == "died" or old.yards <= RW.AT_HELD) or nil,
                -- (26.52.95) One done on the way to the fixed steps isn't turned from: it goes on as you walk (Spread.lua).
                onTheWay = not old.held and (wayTo or (ns.spread and ns.spread.IsAlong(old.key)) or RW.PutOff(ns.planner and ns.planner.beside, old.key, new.key)
                    or (ns.roundTrip and ns.roundTrip.PutOff(old.key, new.key))   -- (26.53.15: a town's steps before the way home)
                    or (old.leads ~= nil and new.key == old.leads) or (not old.travel and not RW.Leaves(new.key) and RW.OnTheWay(new.yards, old.newToOld, old.yards))),
                -- (0.35.945: Take it, clicked on the quicker-way bar, is your pick too.)
                picked = e.why == "you picked it" or e.forcedBy == "you picked it" or e.took == "click" or RW.ChoiceChanged(start),
                atTravel = old.travel and old.yards <= RW.AT_TRAVEL or nil, login = old.login }
    if not RW.Broken(c) then return nil end
    local PL = ns.planner
    local steady = PL and PL.steady
    -- (0.35.863) This plan's word on keeping the old step first (Planner.lua P.KeepWhy). When the keep rule
    -- didn't weigh it, P.steady is an older plan's and says nothing about this change.
    local kw = PL and PL.keepWhy
    if kw and kw.key ~= old.key then kw = nil end
    local steadyWon = steady and steady.newKey == new.key and not steady.kept and not (kw and kw.code ~= "weighed")
    local theme = RW.Theme({ newKey = new.key, newText = new.text, added = e.added, forcedBy = e.forcedBy or e.why,
                             led = PL and PL.led and PL.led.from == old.key and PL.led.by or nil,
                             oldAway = old.away, steadyWon = steadyWon, travel = old.travel, held = old.held ~= nil, keep = kw and kw.code, login = old.login,
                             took = e.took })
    local more = {}
    if e.took == "countdown" then more[#more + 1] = "a quicker way, taken by the countdown (nobody clicked)" end
    if old.held then more[#more + 1] = "held: " .. tostring(old.held.words) end
    if old.login then more[#more + 1] = "first at logout" .. (old.loginWhy and (" (held: " .. tostring(old.loginWhy) .. ")") or "") end
    if old.travel then more[#more + 1] = string.format("you were %d yd from it", math.floor(old.yards + 0.5)) end
    -- (26.53.97) Whatever it answered: "first" and "weighed" said nothing here, and a broken promise of theme "other" was bare.
    if PL then more[#more + 1] = "kept first? " .. PL.KeepWords(old.key, kw, steady, PL.led) end
    -- (0.35.863) How near the new step was, and over how many spots: a step spread along a road (a giver
    -- who walks a path) is near wherever you are on that road.
    if new.yards then
        more[#more + 1] = string.format("the new step %d yd from you%s", math.floor(new.yards + 0.5),
            (new.spots and new.spots > 1) and string.format(" (its nearest of %d spots)", new.spots) or "")
    end
    -- (0.35.852) What the route forced, besides the first step: this hub's pickups before you leave.
    local tour = ns.nav and ns.nav.lastTour
    if tour and tour[new.key] then more[#more + 1] = "a quest to pick up here before you leave" end
    if e.forcedBy then more[#more + 1] = "asked first: " .. tostring(e.forcedBy) end
    if old.away then more[#more + 1] = "it now waits " .. tostring(old.away) end
    if steadyWon and not kw and PL.SteadyWords then more[#more + 1] = PL.SteadyWords(steady) end
    if e.added and #e.added > 0 then more[#more + 1] = "came in: " .. table.concat(e.added, "; ", 1, math.min(3, #e.added)) end
    local p = { t = e.t, theme = theme, fromText = old.text, toText = new.text, progress = c.progress, elapsed = c.elapsed,
                left = old.yards, zone = e.zone, more = #more > 0 and table.concat(more, " | ") or nil,
                said = old.held and old.held.why == "died" or nil }   -- (told in chat with the way back: counted, not a problem)
    return RW.NotePromise(p)
end
-- Keeps one: this session's list, the saved record, the log and the problems list. p: RW.PromiseLine's
function RW.NotePromise(p)
    local theme = p.theme
    RW.promisesNow[#RW.promisesNow + 1] = p
    while #RW.promisesNow > RW.PROMISE_KEEP do table.remove(RW.promisesNow, 1) end
    if ns.db and ns.db.nav then
        ns.db.nav.promises = ns.db.nav.promises or {}
        RW.KeepPromise(ns.db.nav.promises, p)
    end
    ns:Log("nav", "broken promise: " .. RW.PromiseLine(p))
    -- (0.35.945: the countdown's is counted and logged, not a problem: it's a setting doing what it says.)
    if theme ~= "countdown" and not p.said and ns.problems and ns.problems.Note then
        ns.problems.Note("route", "broken promise", "the route turned away from a step you'd travelled toward: " .. tostring(RW.THEMES[theme] or theme))
    end
    return p
end
-- (26.53.157) A step that's a cast over the sea is 0 yd from you and as far from the old step as you are: "on the way" to
-- anything. It takes you away.
function RW.Leaves(key)
    local g = stepOf(key)
    return g ~= nil and g.cast ~= nil
end

-- (26.53.157) Sent over the sea and sent away again. The player had crossed to Grom'gol for the quests in Stranglethorn, and 96 s
-- later the first step was the way back, with 28 of them left: no broken promise, for the step that led then was 373 yd off
-- and hardly begun. The promise was the crossing's: what it was for. So the steps of the zone it went for are noted
-- as you land, and a crossing away that leads with half of them still to do is a broken promise of theme "crossing".
RW.SENT_LEARN = 60    -- seconds after landing in which the steps there are counted (they come in a few at a time)
RW.SENT_KEEP = 7200   -- and this long it counts
RW.SENT_LEFT = 0.5    -- the share of them still to do
-- From Crossings.lua C.Tick, as you come to another continent. steps: the crossings on the route
function RW.Landed(steps, cont, now)
    local nav = ns.db and ns.db.nav
    if not (nav and RW.Mine()) then return nil end
    nav.sentOver = nil
    local last = RW.history[#RW.history]
    for _, g in ipairs(steps or {}) do
        -- (Only one the route had put first: elsewhere you went by yourself.)
        if g.toCont == cont and (RW.sinceKey == g.key or last and (last.from == g.key or last.to == g.key)) then
            nav.sentOver = { cont = cont, zone = g.forZone, t = now, choice = ns.modeBack.Key(), keys = {}, n = 0 }
            break
        end
    end
    return nav.sentOver
end
-- From RW.NotePlan, with each plan of the route. -> the broken promise, or nil
function RW.SentAway(result, now)
    local nav = ns.db and ns.db.nav
    local s, first = nav and nav.sentOver, result and result[1] and result[1].goal
    if not (type(s) == "table" and first) then return nil end
    if now - s.t > RW.SENT_KEEP then nav.sentOver = nil return nil end
    if s.choice ~= ns.modeBack.Key() then return nil end   -- (another mode or order: yours)
    local N = ns.nav
    if first.toCont == nil or first.toCont == s.cont then
        if now - s.t > RW.SENT_LEARN then return nil end
        for _, r in ipairs(result) do
            local key, pt = r.goal and tostring(r.goal.key) or "", r.point
            if pt and pt.cont == s.cont and not s.keys[key] and (key:find("^%d+:") or key:find("^pickup:"))
                and (not s.zone or pt.map and N.ZoneOf(pt.map) == s.zone) then
                s.keys[key], s.n = true, s.n + 1
            end
        end
        return nil
    end
    local left, near, me = 0, nil, N:PlayerPos()
    for _, r in ipairs(result) do
        if r.goal and s.keys[r.goal.key] then
            left = left + 1
            local pt = r.point
            local d = me and me.wx and pt and pt.wx and pt.cont == me.cont and dist(me.wx, me.wy, pt.wx, pt.wy)
            if d and (not near or d < near) then near = d end
        end
    end
    local by = RW.forced and RW.forced.by
    if s.n == 0 or left < s.n * RW.SENT_LEFT or by == "you picked it" or ns.picks.Is(first.key) then return nil end
    nav.sentOver = nil   -- (said once)
    local mode = ns.modeBack.Since(now)
    return RW.NotePromise({ t = now, theme = "crossing", fromText = string.format("what it had crossed the sea for, %d of %d step(s) still to do", left, s.n),
        toText = first.text or first.key, progress = 0, elapsed = now - s.t, left = near or 0, zone = GetZoneText and GetZoneText() or nil,
        more = (by and ("asked first: " .. tostring(by)) or "nothing asked first") .. (mode and (" | right after " .. mode) or "") })
end

function RW.PromiseLines()
    local rec = ns.db and ns.db.nav and ns.db.nav.promises or {}
    local out = { string.format("Flow: broken promises (the route turned away from a step you'd travelled toward, before it was done): %d this session", #RW.promisesNow) }
    local list = {}
    for th, v in pairs(rec.themes or {}) do list[#list + 1] = { th = th, n = v.n or 0, last = v.last } end
    table.sort(list, function(a, b) return a.n > b.n end)
    for _, v in ipairs(list) do
        out[#out + 1] = string.format("  theme %s x%d (last %s): %s", v.th, v.n, v.last and date and date("%m-%d %H:%M", v.last) or "?", tostring(RW.THEMES[v.th] or v.th))
    end
    for _, e in ipairs(rec.recent or {}) do out[#out + 1] = "  " .. RW.PromiseLine(e) end
    if #list == 0 then out[#out + 1] = "  none seen yet" end
    return out
end

-- (0.35.803) An asked-for first step the plan didn't start with, kept across sessions (at most
-- RW.IGNORED_KEEP, newest last): { t, by, forced, to, at, tests, v }.
RW.IGNORED_KEEP = 8
function RW.KeepIgnored(list, rec)
    list[#list + 1] = rec
    while #list > RW.IGNORED_KEEP do table.remove(list, 1) end
    return list
end
-- Pure-ish: whether the self-tests ran within RW.TESTS_SECS of now (their stand-in steps and routes
-- may still be replanning).
RW.TESTS_SECS = 10
function RW.AfterTests(now, lastAt)
    lastAt = lastAt or (ns.tests and ns.tests.lastAt)
    return (lastAt ~= nil and now ~= nil and now - lastAt <= RW.TESTS_SECS) or false
end
function RW.IgnoredLine(r)
    local where = ""
    if r.at then where = string.format(", it was step %d", r.at)
    elseif r.at == false then where = ", it wasn't on the plan" end
    return string.format("%s asked first (%s): %s; started with %s%s%s%s",
        (date and r.t) and date("%m-%d %H:%M:%S", r.t) or "?", tostring(r.by), tostring(r.forced), tostring(r.to),
        where, r.tests and ", right after the self-tests" or "", r.v and (" (v" .. r.v .. ")") or "")
end

-- Called by Nav.lua (N.NoteFirst) when the first step changes.
function RW.Changed(old, new, steps, why, now)
    if not (new and new.key) then return nil end
    local level = UnitLevel and ns.api and ns.api.Safe and ns.api.Safe(UnitLevel("player")) or nil
    local zone = GetZoneText and GetZoneText() or nil
    local e = { t = now or time(), from = old and old.key, fromText = old and old.text, to = new.key, toText = new.text,
                level = level, steps = steps, why = why, zone = zone, yards = new.yards and math.floor(new.yards + 0.5) }
    -- (0.35.938) The step before isn't on the route any more (Nav.lua N.NoteFirst looks for it): it was done.
    if old and old.gone then e.fromGone = true end
    e.mode = ns.modeBack.Since(e.t)   -- (26.53.157: you'd just changed the mode or the order)
    ns.routeChoices.Mark()
    e.chose = ns.routeChoices.Before(e.t)   -- (26.53.240: and any other choice for the route, to the second)
    -- (0.35.945) A quicker way was just taken over this step: by your click or by the countdown.
    local took = RW.TookHow(RW.took, old and old.key, e.t)
    if took then
        e.took, RW.took = took, nil
        ns:Log("nav", string.format("better route: the route now starts with %s, not %s: taken by %s", tostring(new.text or new.key),
            tostring(old.text or old.key), took == "countdown" and "the countdown" or "your click"))
    end
    -- (26.53.97) What the keep-first rule said of the step that led: every change carries it, a broken promise or not.
    if old and old.key and ns.planner then e.kept = ns.planner.KeepWords(old.key, ns.planner.keepWhy, ns.planner.steady, ns.planner.led) end
    -- What came and went since the plan before, and what Flow asked to put first.
    if RW.lastDiff then e.added, e.removed, RW.lastDiff = RW.lastDiff.added, RW.lastDiff.removed, nil end
    if RW.forced then
        e.forced, e.forcedBy = RW.forced.key, RW.forced.by
        local PL = ns.planner
        local refused = PL and PL.firstRefused and PL.firstRefused.key == RW.forced.key
        if refused then
            e.waits = true   -- (0.35.719: it waits for another step: planned without it, Planner.lua P.FirstReady)
            e.via = PL.firstRefused.via   -- (0.35.909: or what it waits for goes first, P.ReadyDep)
        elseif PL and PL.travelHold and PL.travelHold.released and PL.travelHold.key == RW.forced.key then
            e.letGo = true   -- (0.35.852: a travel step let go, clearly beaten: Planner.lua, not a planner fault)
            local TP = ns.travelPromise
            if TP.went and TP.went.key == RW.forced.key then TP.End("another order of your steps is clearly shorter") end
        elseif RW.PutOff(PL and PL.beside, RW.forced.key, new.key) then
            e.beside = true   -- (26.52.17: a step beside you, or on your way, goes first and it comes after: Beside.lua)
        elseif RW.forced.key ~= new.key then
            e.ignored = true
            -- (0.35.731) Where it went instead: step N of the plan, or not on it at all.
            local fa = PL and PL.firstAt
            if fa and fa.key == RW.forced.key then e.forcedAt = fa.at or false end
            -- (0.35.954) Only when the planner didn't put it first. "it was step 1" on all eight kept cases of
            -- 13 Dec: the planner had done as asked, and the plan shown was another (your party's shared
            -- route, which asks the planner nothing). RW.PlannerIgnored is the rule.
            local mine = RW.Mine() and RW.PlannerIgnored(e.forcedAt, ns.nav and ns.nav.planShared)
            if not mine then e.ignored, e.elsewhere = nil, true end
            if mine and ns.problems and ns.problems.Note then
                ns.problems.Note("route", "planner", "the route was asked to start with one step (" .. tostring(RW.forced.by) .. ") and started with another")
            end
            -- (0.35.803) 96 of these over three days, the latest two seconds after the self-tests, and
            -- no case left to read: this session's changes were all the record kept. Now the last few
            -- are kept across sessions, with whether the self-tests had just run.
            if mine and ns.db and ns.db.nav then
                ns.db.nav.firstIgnored = ns.db.nav.firstIgnored or {}
                RW.KeepIgnored(ns.db.nav.firstIgnored, {
                    t = e.t, by = RW.forced.by, forced = (RW.planKeys and RW.planKeys[RW.forced.key]) or RW.forced.key,
                    to = new.text or new.key, at = e.forcedAt, tests = RW.AfterTests(e.t),
                    v = ns.Version and ns.Version() or nil })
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
    -- (0.35.775) A promise broken? Then where this new trip starts from.
    pcall(RW.CheckPromise, old, new, e)
    -- (0.35.931) With what you chose for the route then: a change you make later (your custom route, the order,
    -- a pick) is yours, not a broken promise (LoginPromise.lua LP.Choice).
    local LPm = ns.loginPromise
    RW.trip0 = ns.modeBack.Trip(new.key) or { key = new.key, yards = new.yards, t = e.t, choice = LPm and LPm.ChoiceKey(LPm.Choice()) or nil }
    return e
end

function RW.Lines()
    local out = { string.format("Flow: the route's first step changed %d time(s) this session (the last %d below), %d of them back to the one before; the arrow's way flipped %d time(s); arrived and held: %s",
        #RW.history, math.min(#RW.history, RW.KEEP), RW.flips, RW.howFlips or 0, tostring(RW.heldText or RW.held or "nothing")) }
    -- (0.35.812: any session, the last RW.HOW_KEEP; the day and the version say which.)
    for _, e in ipairs(RW.howHist or {}) do
        local why = RW.WhyWords(e.whys)
        out[#out + 1] = string.format("  ARROW %s: its way flipped between %s and %s, %d time(s), %s to %s%s%s", tostring(e.text), e.a, e.b, e.count,
            date and date("%m-%d %H:%M:%S", e.first) or tostring(e.first), date and date("%H:%M:%S", e.last) or tostring(e.last),
            e.v and (" (v" .. tostring(e.v) .. ")") or "", why and ("; why: " .. why) or "")
    end
    for _, e in ipairs(RW.history) do
        out[#out + 1] = "  " .. (e.flip and "FLIP " or "") .. RW.Line(e)
        local more = RW.MoreLine(e)
        if more then out[#out + 1] = "      " .. more end
    end
    for _, h in ipairs(RW.modeHolds or {}) do
        out[#out + 1] = string.format("  HELD RIGHT AFTER A MODE CHANGED: %s  %s (arrived), right after %s", date and date("%H:%M:%S", h.t) or tostring(h.t), tostring(h.text), h.mode)
    end
    for _, l in ipairs(ns.routeChoices.Lines()) do out[#out + 1] = l end
    local ign = ns.db and ns.db.nav and ns.db.nav.firstIgnored
    if ign and #ign > 0 then
        out[#out + 1] = string.format("  asked-for first steps the plan didn't start with (the last %d, any session):", #ign)
        for _, r in ipairs(ign) do out[#out + 1] = "    " .. RW.IgnoredLine(r) end
    end
    return out
end
