-- Alignment lines while you move Flow's buttons, bars and frames.
--
-- "When the user is moving the easy buttons around, can we show alignment
-- highlights like the WoW UI does? Centre to vertical, centre to horizontal,
-- and if we set it on top it kind of magnets to the bottom of it, or centre
-- to centre, the same with left to right. Just something so it's easy to
-- align and check if they're close to aligned." (0.35.327)
--
-- While you drag anything that has a move handle (MoveHandle.lua), Flow
-- compares its left edge, middle and right edge, and its top, middle and
-- bottom, with:
--   * the middle of the screen, both ways (a line right across the screen);
--   * every other Flow piece with a move handle, when it's on screen and
--     doesn't move with the one you're dragging: edge with the same edge,
--     middle with middle, and edge against edge when it's set beside it, on
--     it or under it;
--   * the middle of Flow's arrow, when it's on screen.
-- When one is within a few pixels, a line is drawn there. Let go while a
-- line shows and the piece settles exactly on it.
--
-- (26.52.111) "It would be nice if the different flow elements align to each
-- other ... the buff bar and the cooldown bar should snap to each other." Only
-- the target and self buttons and the arrow were ever lined up with. Now a
-- piece joins by having a move handle (ns.MovePieces), and goes by the box you
-- see (ns.BoxOf): Flow Buffs' and Flow Cooldowns' frames are one line and one
-- face in size, whatever they show. Two set against each other keep
-- G.TOUCH between them, for the thin edges drawn round icons; empty room
-- inside a box counts toward it (frame.FlowPad), so the icons at the bottom
-- of Flow Buffs keep the same room above and under. An edge isn't lined up
-- with another piece's middle: with this many pieces that was mostly noise.
-- (26.53.211) A piece that can be tied (Ties.lua: unit frames, Flow Buffs, Flow Cooldowns) locks to another of those: bold white outline, and
-- the handle says so before you let go. Anything else is a settling in line: move one later and the other stays. The room between two goes by
-- what each takes at its fullest (rect.room).
-- (26.53.230) Which one it locks to is the one you move the mouse over (G.Picked); it stays picked while you line up with others, until you
-- move over another or well away. The thin lines never decide it then. Such a piece has only a few to line up with (G.Few): the picked one,
-- the nearest, and of a group its outer edges and the nearest of it. Very faint lines at halves, thirds and quarters of the screen show
-- while anything is dragged (G.GridOn), and it lines up with those both ways.
--
-- 0.35.330, "they're all out of whack; I don't see what it's aligning to;
-- maybe it should align to things that are visual, only currently
-- displayed": with the two buttons docked, the one you drag was compared
-- with its own docked partner, which moves with it and so always "lined up"
-- (a line through the pair wherever it was, and a snap toward nothing); and
-- with the edges of the arrow's frame, a box you can't see. Now only what's
-- on screen and stays put is used, a line to another thing runs just from
-- the button to that thing (so you see what it lines up with), and that
-- thing is outlined while the line shows.
-- (A frame the game is dragging can't be nudged while it moves, so the snap
-- happens at the release; the line is the promise.)
-- Off: Flow Settings, On your screen.

local _, ns = ...
local G = {}
ns.guides = G

G.SNAP = 8          -- pixels (at the screen's own scale): closer than this lines up
G.THICK = 2
G.REACH = 14        -- how far a line to another thing runs past the two
G.TOUCH = 4         -- (26.52.111) left between two pieces set against each other
G.FEW, G.NEAR = 4, 250                                  -- one that can be tied lines up with so many others, this near
G.PICK_NEAR, G.PICK_FAR, G.PICK_WAIT = 90, 250, 1       -- a picked one stays picked this near; further for so many seconds; never this far
G.FAINT, G.FAINT_MIDDLE = 0.12, 0.22                    -- the faint lines over the screen

function G.GridOn() return not (ns.db and ns.db.settings and ns.db.settings.moveGrid == false) end
function G.On() return not (ns.db and ns.db.settings and ns.db.settings.moveGuides == false) end

-- Pure: a rectangle's three places along each way.
--   r: { l, r, b, t } -> xs { l, c, r }, ys { b, c, t }
function G.Marks(r)
    return { r.l, (r.l + r.r) / 2, r.r }, { r.b, (r.b + r.t) / 2, r.t }
end

-- Pure: the nearest line-up one way. mine: the moving thing's three places;
-- (one that's false isn't compared); theirs: every place it could line up with
-- (a number, or { v = number, src = what it belongs to, only = the one of mine
-- it's for }). As near as makes no difference: the first. -> how far to move (nil: none within `snap`), the
-- place it lines up on, and what that place belongs to (nil: the screen).
function G.Nearest(mine, theirs, snap)
    local best, bestAt, bestSrc, bestLabel, bestDraw, bestTouch
    for i, m in ipairs(mine or {}) do
        for _, at in ipairs(theirs or {}) do
            local v = type(at) == "table" and at.v or at
            local d = m and not (type(at) == "table" and at.only and at.only ~= i) and v - m or nil
            if d and math.abs(d) <= (snap or G.SNAP) and (not best or math.abs(d) < math.abs(best) - 0.001) then
                bestTouch = type(at) == "table" and at.touch or nil
                best, bestAt, bestSrc = d, v, type(at) == "table" and at.src or nil
                bestLabel = type(at) == "table" and at.label or nil
                bestDraw = type(at) == "table" and at.draw or nil   -- (0.35.626: where its line shows, when not at v)
            end
        end
    end
    return best, bestAt, bestSrc, bestLabel, bestDraw, bestTouch
end

-- Pure (26.52.111): the places another thing offers one way, into `out`: its low edge, middle and high edge, each for
-- the same one of the moving thing's (1, 2, 3); and its far side for each edge, to be set against. gap: the room left
-- there. beside: the two stand side by side the other way (or one over the other), so they'd touch: else edge on edge.
-- (touch: they'd be set against each other, the moving one at its low or its high side.)
function G.Offer(out, o, lo, hi, gapLo, gapHi, beside, middle)
    if not o.edges then out[#out + 1] = { v = (lo + hi) / 2, src = o, only = 2 } end
    if middle then return out end
    out[#out + 1] = { v = lo, src = o, only = 1 }
    out[#out + 1] = { v = hi, src = o, only = 3 }
    out[#out + 1] = { v = lo - (beside and gapLo or 0), src = o, only = 3, touch = beside and "lo" or nil }
    out[#out + 1] = { v = hi + (beside and gapHi or 0), src = o, only = 1, touch = beside and "hi" or nil }
    return out
end
-- Pure: do two stretches overlap, or nearly?
function G.Beside(lo1, hi1, lo2, hi2, near) return hi1 > lo2 - (near or 0) and lo1 < hi2 + (near or 0) end
-- Pure: the room to leave where a's edge `ea` meets b's edge `eb` ("l", "r", "b", "t"): what b asks for (b.gap), less
-- the empty room either has inside its own edge (pad), and what either may still take outside it (room, 26.53.211).
function G.Gap(a, ea, b, eb)
    return math.max(0, (b.gap or 0) - ((a.pad and a.pad[ea]) or 0) - ((b.pad and b.pad[eb]) or 0)) + (a.room and a.room[ea] or 0) + (b.room and b.room[eb] or 0)
end

-- Pure: where a rectangle would settle. rect: the moving thing; screen:
-- { w, h }; others: rectangles to line up with ({ l, r, b, t }; one with
-- `middle = true` offers only its middle: the arrow; gap: the room it wants
-- when something is set against it; pad: see G.Gap).
--   -> { dx, dy (how far it moves; 0 when nothing's near), x, y (the upright
--        and the level line's place, or nil), xSrc, ySrc (the rectangle each
--        lines up with; nil: the middle of the screen), rect }
-- (0.35.601) "It'd be nice if we had a thirds and quarters, at least vertical, splitting the page going
-- from left to right": upright lines at these shares of the screen's width, each named while it shows. (26.53.230: level ones too.)
G.SCREEN_X = { { 0.25, "1/4" }, { 1 / 3, "1/3" }, { 0.5, "middle" }, { 2 / 3, "2/3" }, { 0.75, "3/4" } }
-- (0.35.626) extraYs: more level places for the thing's middle ({ v, label, draw }): the arrow's own, with its
-- text on the screen's top or bottom edge, or itself on it (Nav.lua N.EdgeSnapYs).
function G.Snap(rect, screen, others, snap, extraYs)
    local xs, ys = {}, {}
    for _, e in ipairs(extraYs or {}) do ys[#ys + 1] = e end
    for _, f in ipairs(G.SCREEN_X) do
        xs[#xs + 1] = { v = screen.w * f[1], label = f[2] }
        ys[#ys + 1] = { v = screen.h * f[1], label = f[2] }
    end
    for _, o in ipairs(others or {}) do
        -- (A thing whose own box you can't see, the arrow, lines up by
        -- middles only, whichever of the two is the one you drag.)
        local middle, near = o.middle or rect.middle, snap or G.SNAP
        G.Offer(xs, o, o.l, o.r, G.Gap(rect, "r", o, "l"), G.Gap(rect, "l", o, "r"), G.Beside(rect.b, rect.t, o.b, o.t, near), middle)
        G.Offer(ys, o, o.b, o.t, G.Gap(rect, "t", o, "b"), G.Gap(rect, "b", o, "t"), G.Beside(rect.l, rect.r, o.l, o.r, near), middle)
    end
    local mx, my = G.Marks(rect)
    if rect.middle then mx, my = { false, mx[2], false }, { false, my[2], false } end
    local dx, x, xSrc, xLabel, _, xTouch = G.Nearest(mx, xs, snap)
    local dy, y, ySrc, yLabel, yDraw, yTouch = G.Nearest(my, ys, snap)
    return { dx = dx or 0, dy = dy or 0, x = x, y = y, xSrc = xSrc, ySrc = ySrc, rect = rect, xLabel = xLabel, yLabel = yLabel, yDraw = yDraw, xTouch = xTouch, yTouch = yTouch }
end

-- Pure: the magnet (0.35.480). Where the middle of a thing you hold goes:
-- where the mouse has it, pulled onto any line within reach.
--   cx, cy: its middle as the mouse has it; w, h: its size
--   -> x, y (its middle), and the line-up as G.Snap gives it (rect: where it ends up)
function G.Pull(cx, cy, w, h, screen, others, snap, extraYs)
    local rect = { l = cx - w / 2, r = cx + w / 2, b = cy - h / 2, t = cy + h / 2, middle = true }
    local s = G.Snap(rect, screen, others, snap, extraYs)
    local x, y = cx + s.dx, cy + s.dy
    s.rect = { l = x - w / 2, r = x + w / 2, b = y - h / 2, t = y + h / 2, middle = true }
    return x, y, s
end
-- Pure: how far a line to another thing runs: from the nearer end of the two
-- to the further, and a little past. lo1, hi1: the moving thing; lo2, hi2: the other.
function G.Span(lo1, hi1, lo2, hi2, reach)
    return math.min(lo1, lo2) - (reach or G.REACH), math.max(hi1, hi2) + (reach or G.REACH)
end

-- Pure (26.52.111): does this frame move with the ones in `moving` ({ [frame] = true })? It's one of them, hangs from
-- one, or stands in one (a docked button, a bar hung under another). It would always "line up": no guide.
function G.MovesWith(frame, moving, deep)
    if not frame then return false end
    if moving[frame] then return true end
    if (deep or 0) >= 6 then return false end
    local _, hung = nil, nil
    if frame.GetPoint then _, hung = frame:GetPoint(1) end
    local parent = frame.GetParent and frame:GetParent() or nil
    if type(hung) == "table" and hung ~= frame and G.MovesWith(hung, moving, (deep or 0) + 1) then return true end
    return parent ~= nil and parent ~= hung and G.MovesWith(parent, moving, (deep or 0) + 1)
end
-- Pure (26.52.111): how far apart two rectangles are (0: they touch or overlap).
function G.Apart(a, b)
    local dx = math.max(0, a.l - b.r, b.l - a.r)
    local dy = math.max(0, a.b - b.t, b.b - a.t)
    return math.sqrt(dx * dx + dy * dy)
end

-------------------------------------------------------------------------------
-- On screen
-------------------------------------------------------------------------------
-- A frame's rectangle in the screen's own units (UIParent's), whatever its
-- scale. nil unless it's really on screen (shown, and its parents too).
function G.RectOf(frame)
    if not (frame and frame.GetLeft and frame:IsVisible()) then return nil end
    local l, r, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (l and r and b and t) then return nil end
    local s = (frame:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    return { l = l * s, r = r * s, b = b * s, t = t * s }
end

-- (26.52.111) The rectangle of a whole piece: the box you see of it, with the empty room inside it, and by its middle
-- only when it's the arrow (its frame is a box you can't see).
function G.PieceRect(frame)
    local r = G.RectOf(ns.BoxOf(frame))
    if not r then return nil end
    r.name = frame.GetName and frame:GetName() or nil
    r.middle = frame == _G.FlowNavArrow or nil
    r.frame, r.room = frame, ns.ties.Beyond(frame, r)
    local p = frame.FlowPad
    if p then
        local s = (frame:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        r.pad = {}
        for side, v in pairs(p) do r.pad[side] = v * s end
    end
    return r
end
-- What a drag of this frame moves: it, Flow's buttons that go with it, and what's locked to it. -> { [frame] = true }
function G.Moving(target)
    local out, key = {}, target and ns.ties.KeyOf(target)
    if target then out[target] = true end
    for _, other in ipairs(key and ns.ties.Under(key) or {}) do out[ns.ties.pieces[other].target] = true end
    for _, n in ipairs(G.GroupNow(target)) do
        if _G[n] then out[_G[n]] = true end
    end
    return out
end
-- What the frame you drag may line up with, besides the middle of the screen: every Flow piece with a move handle, and
-- the arrow, that's on screen and stays put. rect: the moving thing (the nearest piece is first: it wins a tie).
-- Each on its own: one that can't be read is left out, the others stay.
local pieces, seen = {}, {}
function G.Others(target, rect)
    local out, moving = {}, G.Moving(target)
    for i = #pieces, 1, -1 do pieces[i] = nil end
    for k in pairs(seen) do seen[k] = nil end
    ns.MovePieces(pieces)
    pieces[#pieces + 1] = _G.FlowNavArrow
    for _, f in ipairs(pieces) do
        if not seen[f] then
            seen[f] = true
            local ok, r = pcall(function() return not G.MovesWith(f, moving) and G.PieceRect(f) or nil end)
            if ok and r then
                r.gap, r.key = G.TOUCH, ns.ties.KeyOf(f)
                r.far = rect and G.Apart(rect, r) or 0
                out[#out + 1] = r
            end
        end
    end
    if rect then table.sort(out, function(a, b) return a.far < b.far end) end
    return out
end

-- (26.53.230) "Fewer things to snap to." Pure: of all it could line up with (nearest first), what one that can be tied (me: its tie's
-- options) does: the picked one, its twin, and the nearest few. Of a group the nearest stands for all, with the outer edges of them all.
-- ties: key -> a piece's tie's options. me nil (a button, the arrow): what can't be tied all the same, of the others the nearest few.
function G.Few(list, me, pick, ties)
    local out, groups, n = {}, {}, 0
    local function add(r) out[#out + 1] = r end
    for _, r in ipairs(list) do if r.key and r.key == pick then add(r) end end
    for _, r in ipairs(list) do
        local tie = r.key and ties(r.key)
        local group = tie and tie.group
        if r.key and r.key == pick then                 -- (there already)
        elseif not me and not tie or me and me.twin and me.twin == r.key then add(r)
        elseif (r.far or 0) <= G.NEAR and n < G.FEW and not (group and groups[group]) then
            n = n + 1
            add(r)
            if group then groups[group] = {} end
        end
    end
    for _, r in ipairs(list) do
        local tie = r.key and ties(r.key)
        local all = tie and tie.group and groups[tie.group]
        if all then all[#all + 1] = r end
    end
    for _, all in pairs(groups) do
        if #all > 1 then
            local u = G.Union(all)
            u.edges, u.gap = true, G.TOUCH
            add(u)
        end
    end
    return out
end
-- Pure: which piece you've picked. pick: { key, at } before; over: the key the mouse is over; far: from the picked one to the mouse or to what
-- you drag, the nearer; lined: it's in line with another piece; now: seconds.
function G.Picked(pick, over, far, lined, now)
    if over then return { key = over, at = now } end
    if not pick or far > G.PICK_FAR then return nil end
    if far <= G.PICK_NEAR or lined then pick.at = now end
    return now - pick.at <= G.PICK_WAIT and pick or nil
end
-- The one of these under a spot, the smallest when they overlap.
function G.Over(list, x, y)
    local best, least
    for _, r in ipairs(list) do
        if r.key and x >= r.l and x <= r.r and y >= r.b and y <= r.t then
            local size = (r.r - r.l) * (r.t - r.b)
            if not least or size < least then best, least = r.key, size end
        end
    end
    return best
end

-- (0.35.601) "Include the snap of the middle of the paired grouping or individual grouping for the
-- buttons. So that way it takes the total height into consideration and centers that." What moves
-- with the button you drag: the self button docked under the target button, buttons 3 and 4 placed
-- from them (a row, a column, beside), button 4 under button 3 in Two pairs. Their box together is
-- what lines up.
-- Pure: the names that move with `dragging`. docked: the self button is docked; layout: buttons 3
-- and 4's; count: how many buttons.
function G.GroupNames(dragging, docked, layout, count)
    local out = { dragging }
    count = tonumber(count) or 2
    local mainPair = dragging == "FlowCastButton" or (dragging == "FlowBuffButton" and docked)
    if mainPair then
        if docked then out[#out + 1] = dragging == "FlowCastButton" and "FlowBuffButton" or "FlowCastButton" end
        if layout == "row" or layout == "column" or layout == "beside" then
            for b = 3, math.min(count, 4) do out[#out + 1] = "FlowButton" .. b end
        end
    elseif dragging == "FlowButton3" and layout == "pairs" and count >= 4 then
        out[#out + 1] = "FlowButton4"
    end
    return out
end
-- Pure: the box round some boxes (nil for none).
function G.Union(rects)
    local u
    for _, r in ipairs(rects or {}) do
        if r then
            if not u then u = { l = r.l, r = r.r, b = r.b, t = r.t }
            else u.l, u.r, u.b, u.t = math.min(u.l, r.l), math.max(u.r, r.r), math.min(u.b, r.b), math.max(u.t, r.t) end
        end
    end
    return u
end
-- The names that move with this frame as your buttons stand now, itself first ({} for a frame with no name).
function G.GroupNow(target)
    local name = target and target.GetName and target:GetName()
    if not name then return {} end
    local BB, J = ns.buffButton, ns.buttons
    local docked = BB and BB.Docked and BB.Docked() and true or false
    local layout = J and J.Layout and J.Layout() or nil
    local count = J and J.Count and J.Count() or 2
    return G.GroupNames(name, docked, layout, count)
end
function G.GroupRect(target)
    if target and target.FlowRefit then pcall(target.FlowRefit) end   -- (26.52.111: it grows the way it will where it is now)
    local rect = target and G.PieceRect(target)   -- (26.52.75: a row that grows: all that shows of it)
    local names = rect and G.GroupNow(target) or {}
    if #names < 2 then return rect end
    local rects = { rect }
    for i = 2, #names do rects[#rects + 1] = G.RectOf(_G[names[i]]) end
    return G.Union(rects)
end

local host
local function tieOf(key) return ns.ties.pieces[key].opts.tie end
function G.Now(target)
    local rect = G.GroupRect(target)
    if not rect then return nil end
    local list, me = G.Others(target, rect), ns.ties.KeyOf(target)
    local pick
    if me and host and host.target == target and ns.ties.Moved(ns.ties.pieces[me]) then
        local x, y = G.Cursor()
        local was, far = host.pick, math.huge
        for _, r in ipairs(list) do
            if was and r.key == was.key then far = math.min(r.far, G.Apart(r, { l = x, r = x, b = y, t = y })) end
        end
        pick = G.Picked(was, G.Over(list, x, y), far, host.lined, GetTime())
        host.pick = pick
    end
    local s = G.Snap(rect, { w = UIParent:GetWidth() or 0, h = UIParent:GetHeight() or 0 }, G.Few(list, me and tieOf(me), pick and pick.key, tieOf))
    s.pick, s.list = pick and pick.key, list
    if host then host.lined = s.xSrc ~= nil or s.ySrc ~= nil end
    return s
end

local function build()
    host = CreateFrame("Frame", "FlowMoveGuides", UIParent)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("TOOLTIP")
    local c = ns.theme and ns.theme.arrow or { 1, 0.6, 0.1 }
    local function line()
        local t = host:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], 0.9)
        t:Hide()
        return t
    end
    host.v, host.h = line(), line()
    host.v:SetWidth(G.THICK)
    host.h:SetHeight(G.THICK)
    -- (0.35.601) Which share of the screen an upright line is: "a third", "the middle".
    host.label = host:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    host.label:SetTextColor(c[1], c[2], c[3])
    host.label:Hide()
    host.label2 = host:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    host.label2:SetTextColor(c[1], c[2], c[3])
    host.label2:Hide()
    -- The outline round what a line lines up with: four thin edges, twice; and a bold one round what it would be locked to.
    host.box = { {}, {}, {} }
    for _, edges in ipairs(host.box) do
        for i = 1, 4 do edges[i] = line() end
    end
    -- "Very faint gray vertical and horizontal lines at quarters, thirds and halves ... so that I can use those to get my alignment and bearings."
    host.grid = {}
    for _, f in ipairs(G.SCREEN_X) do
        for _, way in ipairs({ "x", "y" }) do
            local e = host:CreateTexture(nil, "BACKGROUND")
            e:SetColorTexture(0.8, 0.8, 0.8, f[1] == 0.5 and G.FAINT_MIDDLE or G.FAINT)
            e.way, e.share = way, f[1]
            host.grid[#host.grid + 1] = e
        end
    end
    host:Hide()
    ns.perf.SetOnUpdate(host, function(self)
        if self.held then
            -- (The button came up somewhere the release wasn't heard: let go.)
            if not self.held.cursor and not ns.hands.Mouse(self.held.button) then G.Release(self.held.target) return end
            pcall(G.HoldTick)
            return
        end
        -- (A fight began mid-drag: the release won't move anything, so no promise.)
        if not self.target or InCombatLockdown() then self.target = nil; self:Hide() return end
        local ok, s = pcall(G.Now, self.target)
        G.Draw(ok and s or nil)
    end)
    return host
end

-- The faint lines over the whole screen, one pixel each, where the screen's size has them now.
local function grid()
    local on, w, h = G.GridOn(), UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local px = 1 / ns.barParts.PixelsOf(host)
    for _, e in ipairs(host.grid) do
        e:ClearAllPoints()
        if e.way == "x" then
            e:SetPoint("TOP", UIParent, "TOPLEFT", w * e.share, 0); e:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", w * e.share, 0); e:SetWidth(px)
        else
            e:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, h * e.share); e:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, h * e.share); e:SetHeight(px)
        end
        e:SetShown(on)
    end
end
-- locks: what you drag would be locked to it: bold.
local function outline(edges, r, locks)
    local d = locks and 3 or 1
    for _, e in ipairs(edges) do
        e:ClearAllPoints(); e:SetShown(r ~= nil)
        e:SetColorTexture(1, 1, 1, locks and 1 or 0.6)
    end
    if not r then return end
    local function at(e, x0, y0, x1, y1)
        e:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x0, y0)
        e:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x1, y1)
    end
    at(edges[1], r.l - d, r.t, r.r + d, r.t + d)
    at(edges[2], r.l - d, r.b - d, r.r + d, r.b)
    at(edges[3], r.l - d, r.b, r.l, r.t)
    at(edges[4], r.r, r.b, r.r + d, r.t)
end

-- Draws (or hides) the two lines for a line-up, and what each lines up with.
function G.Draw(s)
    if not host then return end
    host.v:ClearAllPoints()
    host.h:ClearAllPoints()
    local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    if s and s.x then
        -- The middle of the screen: right across. Another thing: from the
        -- button to it.
        local y0, y1 = 0, sh
        if s.xSrc and s.rect then y0, y1 = G.Span(s.rect.b, s.rect.t, s.xSrc.b, s.xSrc.t) end
        host.v:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", s.x, y0)
        host.v:SetPoint("TOP", UIParent, "BOTTOMLEFT", s.x, y1)
    end
    if s and s.y then
        local x0, x1 = 0, sw
        if s.ySrc and s.rect then x0, x1 = G.Span(s.rect.l, s.rect.r, s.ySrc.l, s.ySrc.r) end
        host.h:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x0, s.yDraw or s.y)
        host.h:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", x1, s.yDraw or s.y)
    end
    host.v:SetShown(s ~= nil and s.x ~= nil)
    host.h:SetShown(s ~= nil and s.y ~= nil)
    if host.label then
        local label = s and s.x and not s.xSrc and s.xLabel or nil
        if label then
            host.label:ClearAllPoints()
            host.label:SetPoint("TOPLEFT", UIParent, "TOPLEFT", s.x + 6, -60)
            host.label:SetText(label)
        end
        host.label:SetShown(label ~= nil)
        label = s and s.y and not s.ySrc and s.yLabel or nil
        if label then
            host.label2:ClearAllPoints()
            host.label2:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 60, (s.yDraw or s.y) + 4)
            host.label2:SetText(label)
        end
        host.label2:SetShown(label ~= nil)
    end
    local a = s and s.x and s.xSrc and not s.xSrc.middle and s.xSrc or nil
    local b = s and s.y and s.ySrc and not s.ySrc.middle and s.ySrc or nil
    if b == a then b = nil end
    local T = ns.ties
    local h = T.pieces[host.target and T.KeyOf(host.target)]
    local moved = h and s and T.Moved(h)
    local key = moved and T.Would(host.target, s) or nil
    local to
    for _, r in ipairs(key and s.list or {}) do if r.key == key then to = r end end
    if a and key and a.key == key then a = nil end
    if b and key and b.key == key then b = nil end
    outline(host.box[1], a)
    outline(host.box[2], b)
    outline(host.box[3], to, true)
    if h then h:Say(key and "Locks to " .. T.Name(key) or moved and T.FREE or nil) end
end

-- A drag begins: the lines watch this frame.
function G.Start(target)
    if not G.On() then return false end
    host = host or build()
    host.target, host.pick, host.lined = target, nil, nil
    grid()
    host:Show()
    return true
end

-- The drag ends: the frame settles on the lines that show. Out of a fight
-- only (the caller checks). -> dx, dy it moved (screen units)
function G.Drop(target)
    local was = host and host.target
    G.settled = nil
    local ok, s = false, nil
    if was and was == target and G.On() then ok, s = pcall(G.Now, target) end
    if host then host.target, host.pick = nil, nil; host:Hide() end
    G.settled = ok and s or nil                -- (on what, for a tie)
    if G.settled then s.settled = true end     -- (it stands there from here on)
    if not ok or not s or (s.dx == 0 and s.dy == 0) then return 0, 0 end
    local x, y = target:GetCenter()
    if not x then return 0, 0 end
    -- (The frame's own units: its scale may differ from the screen's.)
    local k = (UIParent:GetEffectiveScale() or 1) / (target:GetEffectiveScale() or 1)
    target:ClearAllPoints()
    target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + s.dx * k, y + s.dy * k)
    if ns.PinToScreen then ns.PinToScreen(target, "CENTER") end   -- (0.35.547: kept from the nearest edge)
    G.last = string.format("%s settled by %.1f, %.1f (%s; %s)", tostring(target.GetName and target:GetName() or "?"), s.dx, s.dy,
        s.x and (s.xSrc and tostring(s.xSrc.name) or ("the screen's " .. (s.xLabel or "middle"))) or "no upright line",
        s.y and (s.ySrc and tostring(s.ySrc.name) or ("the screen's " .. (s.yLabel or "middle"))) or "no level line")
    -- (0.35.547: only a frame with a name: the self-tests' own frames have none, and their
    -- lines read as if you had moved something.)
    if ns.Log and target.GetName and target:GetName() then ns:Log("move", G.last) end
    return s.dx, s.dy
end
G._Host = function() return host end   -- (tests)

-------------------------------------------------------------------------------
-- The magnet: Flow's arrow (0.35.480)
--
-- "I was just doing that with the arrow, and it does not seem to center
-- horizontally. I'd expect it to ... show a line and kind of magnet attach to
-- the middle, a little snappy behavior." The lines above were only ever for
-- the two buttons, and they settle at the release: a frame the game drags
-- can't be nudged. The arrow isn't a protected frame, so Flow moves it
-- itself while you hold it: it follows the mouse, and within a few pixels of
-- the middle of the screen (either way) or the middle of one of Flow's
-- buttons it jumps onto the line and stays until you pull it off.
-------------------------------------------------------------------------------
-- The mouse, in the screen's own units.
function G.Cursor()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale() or 1
    return x / s, y / s
end
-- You take hold of a frame. done(): called at the release (save its place).
-- false: the lines are off, or it isn't on screen (drag it the game's way).
-- (cursor: where the mouse is, for tests. button: the mouse button that holds it, "LeftButton" if
-- nil; the small profession arrow is pulled away with the right one.)
function G.Hold(target, done, cursor, button)
    if not G.On() then return false end
    local r = G.RectOf(target)
    if not r then return false end
    local cx, cy = (cursor or G.Cursor)()
    host = host or build()
    host.target = nil
    host.held = { target = target, done = done, cursor = cursor, button = button or "LeftButton", ox = (r.l + r.r) / 2 - cx, oy = (r.b + r.t) / 2 - cy, w = r.r - r.l, h = r.t - r.b }
    grid()
    host:Show()
    return true
end
-- While you hold it: it goes where the mouse has it, pulled onto a line.
function G.HoldTick()
    local hd = host and host.held
    if not hd then return nil end
    local cx, cy = (hd.cursor or G.Cursor)()
    -- (0.35.626) A frame may offer level lines of its own (the arrow: its text, then itself, on the
    -- screen's top and bottom edges): target.FlowEdgeYs(target) -> { { v, label, draw } }.
    local extra
    if hd.target.FlowEdgeYs then
        local okE, list = pcall(hd.target.FlowEdgeYs, hd.target)
        extra = okE and type(list) == "table" and list or nil
    end
    local x, y, s = G.Pull(cx + hd.ox, cy + hd.oy, hd.w, hd.h,
        { w = UIParent:GetWidth() or 0, h = UIParent:GetHeight() or 0 }, G.Few(G.Others(hd.target, G.RectOf(hd.target)), nil, nil, tieOf), nil, extra)
    local k = (UIParent:GetEffectiveScale() or 1) / (hd.target:GetEffectiveScale() or 1)
    hd.target:ClearAllPoints()
    hd.target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
    G.Draw(s)
    return s
end
-- You let go. true: Flow was holding it (it's placed, and done() was called).
function G.Release(target)
    local hd = host and host.held
    if not (hd and hd.target == target) then return false end
    local ok, s = pcall(G.HoldTick)
    G.lastSnap = ok and s or nil   -- (0.35.613: what it settled on, for a frame with no name too: the small profession arrow)
    host.held = nil
    if ns.PinToScreen then pcall(ns.PinToScreen, target, "CENTER") end   -- (0.35.547: kept from the nearest edge)
    G.Draw(nil)
    host:Hide()
    if ok and s and (s.x or s.y) then
        G.last = string.format("%s let go on a line (%s; %s)", tostring(target.GetName and target:GetName() or "?"),
            s.x and (s.xSrc and tostring(s.xSrc.name) or ("the screen's " .. (s.xLabel or "middle"))) or "no upright line",
            s.y and (s.ySrc and tostring(s.ySrc.name) or ("the screen's " .. (s.yLabel or "middle"))) or "no level line")
        if ns.Log and target.GetName and target:GetName() then ns:Log("move", G.last) end
    end
    if hd.done then pcall(hd.done) end
    return true
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        window = { "arrow", "buttons" }, part = "looks", short = "Alignment lines while you move a button", label = "Alignment lines while you move Flow's buttons or arrow",
        note = "(everything in Flow Edit Mode, the arrow with Ctrl + drag)",
        tip = "While you drag something of Flow's in Flow Edit Mode (a button, with the ones that move with it; Flow Buffs, Flow Cooldowns, any other), a line shows when its edge or middle is level with the middle of the screen, a third or a quarter of its width, "
            .. "or with another piece of Flow's near it: edge with edge, middle with middle, or set right against it. Let go while a line shows and it settles exactly on it. "
            .. "A unit frame, Flow Buffs or Flow Cooldowns locks to another of those: move the mouse over that one (a bold white outline), then put it where you want it beside it. It moves along with it from then on; drag it away to free it. "
            .. "The arrow goes further: while you drag it, it jumps onto the line (the middle of the screen, or the middle of another piece) and stays there until you pull it away.",
        get = function() return G.On() end,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.moveGuides = on and true or false
        end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        window = "buttons", part = "looks", short = "Faint lines over the screen while you move", label = "Faint lines over the screen while you move something",
        tip = "While you drag something of Flow's: very faint lines at the middle, the thirds and the quarters of the screen, both ways, to see where you are. With the alignment lines on.",
        get = function() return G.GridOn() end,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.moveGrid = on and true or false
        end,
    })
end
