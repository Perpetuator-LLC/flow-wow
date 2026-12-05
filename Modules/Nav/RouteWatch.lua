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

-- Called by Nav.lua (N.NoteFirst) when the first step changes.
function RW.Changed(old, new, steps, why, now)
    if not (new and new.key) then return nil end
    local level = UnitLevel and ns.api and ns.api.Safe and ns.api.Safe(UnitLevel("player")) or nil
    local zone = GetZoneText and GetZoneText() or nil
    local e = { t = now or time(), from = old and old.key, fromText = old and old.text, to = new.key, toText = new.text,
                level = level, steps = steps, why = why, zone = zone, yards = new.yards and math.floor(new.yards + 0.5) }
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
    local out = { string.format("Flow: the route's first step changed %d time(s) this session (the last %d below), %d of them back to the one before; arrived and held: %s",
        #RW.history, math.min(#RW.history, RW.KEEP), RW.flips, tostring(RW.heldText or RW.held or "nothing")) }
    for _, e in ipairs(RW.history) do out[#out + 1] = "  " .. (e.flip and "FLIP " or "") .. RW.Line(e) end
    return out
end
