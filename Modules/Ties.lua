-------------------------------------------------------------------------------
-- Flow - Ties.lua
-- (26.53.211) Pieces that are locked together: "if you move other frames to be positioned to another frame, they become children of that one.
-- And then that parent frame will move all the children ... whichever one you want to move underneath another one, it locks to it."
--
-- A tie is: this piece hangs from that one, at that side, lined up so, with the usual gap (G.TOUCH). Let go of a piece while the lines
-- (MoveGuides.lua) have it set against another's edge and it's tied; lined up with the screen, or with an edge far off, it isn't. Move a
-- piece and all that hangs from it moves along; drag one away and it's free, with what hangs from it.
--
-- The distance goes by the room a piece takes at its fullest: every row of buffs and debuffs it may show, its cast bar (opts.tie.room). So
-- nothing overlaps as they come, and nothing moves while you play. More or bigger icons chosen: what hangs there makes room by itself.
--
-- No piece is anchored to another: the game would lock Flow Buffs in a fight as soon as a unit frame hung from it. Flow works the places out
-- and hangs each from the screen. A secure one waits for the end of a fight.
--
-- A piece joins by its move handle: opts.tie = {
--   key, name            what it's saved as, and what it's called in a line ("Locks under your target")
--   room = fn(frame)     -> left, right, up, down: how far it reaches out of the frame at its fullest (its own units)
--   whole = true         the room is the piece: others line up with its edges, not with the frame's (Flow Buffs' frame is one row)
--   stands = fn()        is it there at all (switched on; not: is that unit there now)
--   placed = fn()        have you put it somewhere yourself
--   first = fn()         may it have its first tie now (nil: yes)
-- }
-- Saved per character: ns.db.screen.ties[key] = { to, side, at, off }, or false (you dragged it free). Nothing saved: its first tie
-- (T.FIRST), unless you had put it somewhere. ns.db.screen.tieSpots[key]: where it last hung, for when what it hangs from is switched off.
-------------------------------------------------------------------------------

local _, ns = ...
local T = {}
ns.ties = T

T.pieces = {}            -- key -> its move handle
T.SIDES = { bottom = "under", top = "over", left = "left of", right = "right of" }
-- Locked from the start.
T.FIRST = {
    targettarget = { to = "target", side = "right", at = "c" },
    focustarget = { to = "focus", side = "right", at = "c" },
    pet = { to = "player", side = "right", at = "c" },
    buffs = { to = "player", side = "left", at = "b" },
}
for i = 1, 4 do T.FIRST["partypet" .. i] = { to = "party" .. i, side = "right", at = "c" } end
for i = 2, 4 do T.FIRST["party" .. i] = { to = "party" .. (i - 1), side = "bottom", at = "l" } end
for i = 2, 5 do T.FIRST["boss" .. i] = { to = "boss" .. (i - 1), side = "bottom", at = "l" } end

ns:PerCharacter("screen.ties")
ns:PerCharacter("screen.tieSpots")
-- (A self-test has no piece but its own: yours stay where they are, and are looked at again after it when something placed them.)
ns:Register("testAside", "pieces locked together", {
    take = function()
        local d = ns.db and ns.db.screen or {}
        local that = { d, d.ties, d.tieSpots, T.pieces, T.testing }
        d.ties, d.tieSpots, T.pieces, T.testing = nil, nil, {}, true
        return that
    end,
    back = function(that)
        that[1].ties, that[1].tieSpots, T.pieces, T.testing = that[2], that[3], that[4], that[5]
        if T.owed and not T.testing then T.owed = nil; T.Later() end
    end,
})

function T.Fight() return InCombatLockdown() and true or false end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- A piece's box: { l, r, b, t, rl, rr, rb, rt (how far its room goes past each), x, y (its frame's middle) }.
function T.Shift(d, dx, dy)
    d.l, d.r, d.x = d.l + dx, d.r + dx, d.x + dx
    d.b, d.t, d.y = d.b + dy, d.t + dy, d.y + dy
    return d
end
-- How far C goes to hang from P by this tie.
function T.Hang(P, C, tie)
    local gap, off, at = ns.guides.TOUCH, tie.off or 0, tie.at
    local dx, dy
    if tie.side == "bottom" or tie.side == "top" then
        if tie.side == "bottom" then dy = (P.b - P.rb) - gap - (C.t + C.rt) else dy = (P.t + P.rt) + gap - (C.b - C.rb) end
        if at == "r" then dx = P.r - C.r elseif at == "c" then dx = (P.l + P.r - C.l - C.r) / 2 else dx = P.l - C.l end
        return dx + off, dy
    end
    if tie.side == "right" then dx = (P.r + P.rr) + gap - (C.l - C.rl) else dx = (P.l - P.rl) - gap - (C.r + C.rr) end
    if at == "t" then dy = P.t - C.t elseif at == "b" then dy = P.b - C.b else dy = (P.b + P.t - C.b - C.t) / 2 end
    return dx, dy + off
end
-- How C is lined up with P, at that side: the nearest of their edges and middles, and what it's off by. -> at, off (nil: level)
function T.Align(P, C, side)
    local list
    if side == "bottom" or side == "top" then list = { { "l", C.l - P.l }, { "c", (C.l + C.r - P.l - P.r) / 2 }, { "r", C.r - P.r } }
    else list = { { "c", (C.b + C.t - P.b - P.t) / 2 }, { "t", C.t - P.t }, { "b", C.b - P.b } } end
    local best
    for _, a in ipairs(list) do if not best or math.abs(a[2]) < math.abs(best[2]) - 0.5 then best = a end end
    return best[1], math.abs(best[2]) >= 1 and math.floor(best[2] * 10 + 0.5) / 10 or nil
end
-- How far these go to be on the screen, all of them. Too many for it: the upper left ones are.
function T.Into(list, w, h)
    local l, r, b, t = math.huge, -math.huge, math.huge, -math.huge
    for _, d in ipairs(list) do
        l, r, b, t = math.min(l, d.l - d.rl), math.max(r, d.r + d.rr), math.min(b, d.b - d.rb), math.max(t, d.t + d.rt)
    end
    if l == math.huge then return 0, 0 end
    local dx, dy = math.min(0, w - r), math.max(0, -b)
    return math.max(dx, -l), math.min(dy, h - t)
end

-------------------------------------------------------------------------------
-- Who hangs from whom
-------------------------------------------------------------------------------
local function saved(make)
    local d = ns.db and ns.db.screen
    if not d then return nil end
    if type(d.ties) ~= "table" and make then d.ties = {} end
    return type(d.ties) == "table" and d.ties or nil
end
local function how(key) local h = T.pieces[key] return h and h.opts.tie or nil end
function T.Add(h) T.pieces[h.opts.tie.key] = h end
function T.Drop(h) if h.opts.tie and T.pieces[h.opts.tie.key] == h then T.pieces[h.opts.tie.key] = nil end end
function T.KeyOf(frame)
    for key, h in pairs(T.pieces) do if h.target == frame then return key end end
    return nil
end
function T.Stands(key)
    local o = how(key)
    return o ~= nil and (not o.stands or o.stands() and true or false)
end
-- The tie a piece has by what's chosen, whether what it hangs from is there or not.
local function tieOf(key)
    local s, o = saved(), how(key)
    if not o then return nil end
    local own
    if s then own = s[key] end
    if own == false then return nil end
    if type(own) == "table" and T.SIDES[own.side] and T.pieces[own.to] and own.to ~= key then return own end
    local first = T.FIRST[key]
    if first and T.pieces[first.to] and not (o.placed and o.placed()) and not (o.first and not o.first()) then return first end
    return nil
end
-- (A ring, which only a hand in the saved file could make, is no tie.)
function T.Of(key)
    local tie = tieOf(key)
    local at, n = tie, 0
    while at do
        n = n + 1
        if at.to == key or n > 40 then return nil end
        at = tieOf(at.to)
    end
    return tie
end
-- What it hangs from now: a tie to something that stands. (held: in your hand it hangs from nothing.)
function T.Held(key)
    local h = T.pieces[key]
    local tie = h and not h.moving and T.Of(key) or nil
    return tie and T.Stands(tie.to) and tie or nil
end
-- Everybody's: key -> { { key, tie }, ... } of what hangs right from it.
function T.Kids()
    local kids = {}
    for key in pairs(T.pieces) do
        local tie = T.Stands(key) and T.Held(key)
        if tie then
            kids[tie.to] = kids[tie.to] or {}
            table.insert(kids[tie.to], { key = key, tie = tie })
        end
    end
    return kids
end
-- All that hangs from it, whatever hangs nearer first.
function T.Under(key, kids, out)
    kids, out = kids or T.Kids(), out or {}
    for _, kid in ipairs(kids[key] or {}) do
        out[#out + 1] = kid.key
        T.Under(kid.key, kids, out)
    end
    return out
end
-- The way a row or a list grows when you haven't chosen: away from what it hangs from. nil: by where it is.
function T.Way(frame, shape)
    local key = T.KeyOf(frame)
    local tie = key and T.Held(key)
    if not tie then return nil end
    local upright = tie.side == "bottom" or tie.side == "top"
    if shape == "list" then
        if upright then return tie.side == "bottom" and "down" or "up" end
        return tie.at == "b" and "up" or tie.at == "t" and "down" or nil
    end
    if not upright then return tie.side end
    return tie.at == "l" and "right" or tie.at == "r" and "left" or nil
end

-------------------------------------------------------------------------------
-- Places
-------------------------------------------------------------------------------
-- Where a piece is now and the room it takes, in the screen's own units. nil: the game hasn't placed it.
function T.Box(h)
    local f, o = h.target, h.opts.tie
    local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
    if not (l and r and b and t) then return nil end
    local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local rl, rr, rt, rb = 0, 0, 0, 0
    if o.room then rl, rr, rt, rb = o.room(f) end
    local d = { l = l * s, r = r * s, b = b * s, t = t * s, rl = rl * s, rr = rr * s, rt = rt * s, rb = rb * s }
    d.x, d.y = (d.l + d.r) / 2, (d.b + d.t) / 2
    if o.whole then
        d.l, d.r, d.t, d.b = d.l - d.rl, d.r + d.rr, d.t + d.rt, d.b - d.rb
        d.rl, d.rr, d.rt, d.rb = 0, 0, 0, 0
    end
    return d
end
-- For the alignment lines: how far its room goes past the box you see of it (rect), each way. nil: it takes no part.
function T.Beyond(frame, rect)
    local key = T.KeyOf(frame)
    local d = key and T.Box(T.pieces[key])
    if not d then return nil end
    return { l = math.max(0, rect.l - (d.l - d.rl)), r = math.max(0, d.r + d.rr - rect.r), b = math.max(0, rect.b - (d.b - d.rb)), t = math.max(0, d.t + d.rt - rect.t) }
end
-- Puts a frame's middle there, hung from the nearest edge of the screen. false: not in a fight.
local function put(f, x, y)
    if T.Fight() and ns.api.Safe(f:IsProtected()) ~= false then T.pending = true return false end
    local k = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
    return ns.PinToScreen(f, "CENTER")
end
local function keep(key, point)
    local d = ns.db.screen
    local was = type(d.tieSpots) == "table" and d.tieSpots[key]
    if was and was[2] == point[2] and math.abs(was[3] - point[3]) < 0.5 and math.abs(was[4] - point[4]) < 0.5 then return end
    d.tieSpots = type(d.tieSpots) == "table" and d.tieSpots or {}
    d.tieSpots[key] = point
end
-- What hangs from one piece (live: you're dragging it), each from the one before. boxes: what's known so far.
local function hang(key, boxes, kids, live)
    for _, kid in ipairs(kids[key] or {}) do
        local h = T.pieces[kid.key]
        if not live and h.target.FlowRefit then pcall(h.target.FlowRefit) end
        local d = T.Box(h)
        if d then
            d.fromX, d.fromY, d.tied = d.x, d.y, true
            boxes[kid.key] = T.Shift(d, T.Hang(boxes[key], d, kid.tie))
            hang(kid.key, boxes, kids, live)
        end
    end
end
local function settle(boxes, live)
    for key, d in pairs(boxes) do
        local off = d.fromX and (math.abs(d.x - d.fromX) > 0.05 or math.abs(d.y - d.fromY) > 0.05)
        if off or d.tied and not live and not (ns.db.screen.tieSpots or {})[key] then
            local point = put(T.pieces[key].target, d.x, d.y)
            if point and d.tied and not live then keep(key, point) end
        end
    end
end
local function apply()
    if not (ns.db and ns.db.screen) then return end
    T.pending = false
    for key, h in pairs(T.pieces) do
        local tie = not h.moving and T.Stands(key) and T.Of(key) or nil
        if tie and not T.Stands(tie.to) then
            -- What it hangs from is switched off: it stays where it last hung.
            local at = (ns.db.screen.tieSpots or {})[key]
            if at and not (T.Fight() and ns.api.Safe(h.target:IsProtected()) ~= false) then
                h.target:ClearAllPoints()
                h.target:SetPoint(at[1], UIParent, at[2], at[3], at[4])
            end
        end
    end
    local kids = T.Kids()
    for key, h in pairs(T.pieces) do
        if T.Stands(key) and not h.moving and not T.Held(key) then
            local d = T.Box(h)
            if d then
                local boxes = { [key] = d }
                hang(key, boxes, kids)
                -- One at its first place still comes onto the screen with all that hangs from it. One you placed is where you placed it.
                if h.opts.tie.placed and not h.opts.tie.placed() then
                    local list = {}
                    for _, box in pairs(boxes) do list[#list + 1] = box end
                    local dx, dy = T.Into(list, UIParent:GetWidth() or 0, UIParent:GetHeight() or 0)
                    if dx ~= 0 or dy ~= 0 then
                        d.fromX, d.fromY = d.x, d.y
                        for _, box in ipairs(list) do T.Shift(box, dx, dy) end
                    end
                end
                settle(boxes)
            end
        end
    end
end
-- Everything where it hangs. After anything that places a piece, sizes it, or changes how much it may show. An error leaves each where its
-- own part of Flow put it.
function T.Apply()
    if T.testing then T.owed = true end
    if T.busy then return end
    T.busy = true
    local ok, err = ns.perf.Guard(apply)
    T.busy = false
    if not ok then ns.fallBack.Try("pieces locked together", error, err, 0) end
end
function T.Later() if not T.busy then ns.perf.Soon("pieces locked together", T.Apply) end end
ns:On("PLAYER_REGEN_ENABLED", function() if T.pending then T.Apply() end end)
ns:On("DISPLAY_SIZE_CHANGED", function() T.Later() end)
ns:On("UI_SCALE_CHANGED", function() T.Later() end)

-------------------------------------------------------------------------------
-- A piece in your hand (MoveHandle.lua)
-------------------------------------------------------------------------------
-- The drag begins: all that hangs from it follows, and it stops where the last of those meets the edge of the screen.
function T.Grab(h)
    local f = h.target
    h.from = { f:GetPoint(1) }
    h.fromX, h.fromY = f:GetCenter()
    h.hung = T.Of(h.opts.tie.key) ~= nil
    T.driver = T.driver or CreateFrame("Frame")
    local kids = T.Kids()
    h.kids = nil
    if not kids[h.opts.tie.key] then return end
    h.kids = kids
    ns.perf.SetOnUpdate(T.driver, function() T.Follow(h) end)
    local boxes = { [h.opts.tie.key] = T.Box(h) }
    if not boxes[h.opts.tie.key] then return end
    hang(h.opts.tie.key, boxes, kids, true)
    local me = boxes[h.opts.tie.key]
    local l, r, b, t = 0, 0, 0, 0
    for _, d in pairs(boxes) do
        if d ~= me then l, r, b, t = math.max(l, me.l - d.l), math.max(r, d.r - me.r), math.max(b, me.b - d.b), math.max(t, d.t - me.t) end
    end
    local k = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
    f:SetClampRectInsets(-l * k, r * k, t * k, -b * k)
    h.clamped = true
end
function T.Follow(h)
    if not (h.moving and h.kids) then ns.perf.SetOnUpdate(T.driver, nil) return end
    local boxes = { [h.opts.tie.key] = T.Box(h) }
    if boxes[h.opts.tie.key] then
        hang(h.opts.tie.key, boxes, h.kids, true)
        settle(boxes, true)
    end
end
-- Let go. false: it was only a click (or a hair's breadth), and everything is as it was.
function T.LetGo(h)
    local f = h.target
    if T.driver then ns.perf.SetOnUpdate(T.driver, nil) end
    if h.clamped then f:SetClampRectInsets(0, 0, 0, 0); h.clamped = nil end
    local x, y = f:GetCenter()
    local far = h.hung and ns.PULL_START or 1
    if x and h.fromX and h.from[1] and math.abs(x - h.fromX) < far and math.abs(y - h.fromY) < far then
        f:ClearAllPoints()
        f:SetPoint(unpack(h.from, 1, 5))
        T.Apply()
        return false
    end
    return true
end
-- What a line-up would tie it to: one of Flow's pieces it's set against. -> its key, the side, or nil
function T.Would(target, s)
    if not (s and T.KeyOf(target)) then return nil end
    local key = s.yTouch and s.ySrc and T.KeyOf(s.ySrc.frame)
    if key then return key, s.yTouch == "lo" and "bottom" or "top" end
    key = s.xTouch and s.xSrc and T.KeyOf(s.xSrc.frame)
    if key then return key, s.xTouch == "lo" and "left" or "right" end
    return nil
end
function T.Words(key, side) return T.SIDES[side] .. " " .. how(key).name end
-- It has settled: tied to what it's set against, or free.
function T.Dropped(h, s)
    local key = h.opts.tie.key
    local to, side = T.Would(h.target, s)
    local all = saved(true)
    if not all then return nil end
    local P, C = to and T.Box(T.pieces[to]), T.Box(h)
    if P and C then
        local at, off = T.Align(P, C, side)
        all[key] = { to = to, side = side, at = at, off = off }
        ns:Log("move", key .. " locked " .. T.Words(to, side))
    else
        if h.hung then ns:Log("move", key .. " is free") end
        all[key] = false
        if not T.FIRST[key] then all[key] = nil end
    end
    return all[key] or nil
end
-- It has another size: where it last hung, in its new units. k: the old size by the new one.
function T.Turned(key, k)
    local at = ns.db and ns.db.screen and type(ns.db.screen.tieSpots) == "table" and ns.db.screen.tieSpots[key]
    if at then at[3], at[4] = at[3] * k, at[4] * k end
end
-- A piece was sized where it stands, or let go: has it a place of its own to keep (no: it's locked, and hangs where that puts it)?
function T.Keeps(key, point)
    if not T.Of(key) then return true end
    if not T.Held(key) then keep(key, point) end        -- (what it hangs from is switched off: where it stands meanwhile)
    return false
end
-- Back to its first tie, or to none when it has none.
function T.Home(key)
    local all = saved()
    if all then all[key] = nil end
    if all and next(all) == nil then ns.db.screen.ties = nil end
end
-- For a handle's tip: what it's locked to and how to free it, and what moves with it.
function T.Tip(h)
    local key = h.opts.tie.key
    local tie, n = T.Held(key), #T.Under(key)
    local out = {}
    if tie then out[1] = "Locked " .. T.Words(tie.to, tie.side) .. ": drag it away to free it." end
    if n > 0 then out[#out + 1] = n == 1 and "One more moves with it." or n .. " more move with it." end
    return out
end
function T.Lines()
    local out, all = {}, saved() or {}
    for key in pairs(T.pieces) do
        local tie = T.Of(key)
        if tie then out[#out + 1] = key .. " " .. tie.side .. " of " .. tie.to .. (tie.off and " off by " .. tie.off or "") .. (all[key] and " (yours)" or "") .. (T.Stands(tie.to) and "" or " (not there)")
        elseif all[key] == false then out[#out + 1] = key .. " freed" end
    end
    table.sort(out)
    return { "pieces locked together: " .. (#out > 0 and table.concat(out, ", ") or "none") .. (T.pending and "; some wait for the end of the fight" or "") }
end
