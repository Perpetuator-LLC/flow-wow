local _, ns = ...

-------------------------------------------------------------------------------
-- Lists you point along (0.35.857): Flow Router, Flow Tracker, Flow Quest Log,
-- Flow Quest Line, Flow Dungeon Quests, menus.
--
-- Pointing at a row of the Flow Router lights its step on the map (and the
-- Flow Tracker's on the minimap too); pointing away goes back to the step
-- you're heading to. The rows stood a pixel or two apart, and in that gap
-- nothing was pointed at: running the mouse down the list went step A,
-- current step, step B, current step, a flicker all the way down.
--
-- Two things stop it, for every list that uses this:
--   HL.Cover(row, pitch)  a row's mouse area reaches down over the gap to
--                         the next row, so the rows' areas touch.
--   HL.New(name, clear)   going back to the default waits HL.GRACE (0.15 s)
--                         after the mouse leaves a row, and doesn't happen at
--                         all if another row of the list is entered first: the
--                         list's edge, or a gap still left, doesn't flash.
-------------------------------------------------------------------------------

local HL = {}
ns.hoverList = HL

HL.GRACE = 0.15        -- seconds the list waits before going back to the default
HL.pending = {}        -- lists waiting to go back (HL.Flush, tests)

-- (A Flow function, not the game's: tests stand in for this one, never for C_Timer.)
function HL.After(secs, fn)
    if C_Timer and C_Timer.After then C_Timer.After(secs, fn) else fn() end
end

-- A row's mouse area reaches down over the gap to the row under it. pitch: how
-- far apart the rows' tops are; height: the row's own (default: its height now).
-- Returns the gap covered.
function HL.Cover(row, pitch, height)
    height = height or row:GetHeight() or 0
    local gap = math.max(0, (pitch or height) - height)
    row:SetHitRectInsets(0, 0, 0, -gap)
    row.hoverGap = gap
    return gap
end

-- Where a row answers the mouse, top and bottom, from its first anchor's y
-- offset (rows of a list hang from their parent's top), with its insets.
-- nil for a row placed some other way.
function HL.HitSpan(row)
    local point, _, _, _, y = row:GetPoint(1)
    if not (point and y and point:find("^TOP")) then return nil end
    local _, _, top, bottom = row:GetHitRectInsets()
    return y - (top or 0), y - row:GetHeight() + (bottom or 0)
end

-- The widest gap between neighbouring rows' mouse areas, in pixels (0: they
-- touch or overlap), and how many rows it looked at. Only rows that hang from the
-- same frame count, and only the shown ones unless all (rows past a list's end
-- still stand where they'd go).
-- heads (26.53.43): the list's headings ("At my level"). The space a shown one stands in is no gap: it's a line of its
-- own between two groups, with nothing to point at.
function HL.WidestGap(rows, all, heads)
    local spans, parent = {}, nil
    for _, r in ipairs(rows or {}) do
        if all or r:IsShown() then
            local _, rel = r:GetPoint(1)
            parent = parent or rel
            local top, bottom = HL.HitSpan(r)
            if top and rel == parent then spans[#spans + 1] = { top, bottom } end
        end
    end
    table.sort(spans, function(a, b) return a[1] > b[1] end)
    local function headed(from, to)
        for _, h in ipairs(heads or {}) do
            local _, rel, _, _, y = h:GetPoint(1)
            if h:IsShown() and rel == parent and y and y <= from and y > to then return true end
        end
        return false
    end
    local widest = 0
    for i = 2, #spans do
        local from, to = spans[i - 1][2], spans[i][1]
        if from - to > widest and not headed(from, to) then widest = from - to end
    end
    return widest, #spans
end

-- One list's pointing: Enter(row) when a row that shows something is entered,
-- Leave(row) when it's left; clear() puts the default back, once the grace
-- has run out with no other row entered.
local Hover = {}
Hover.__index = Hover

function HL.New(name, clear)
    return setmetatable({ name = name, clear = clear, gen = 0 }, Hover)
end

function Hover:Enter(row)
    self.gen = self.gen + 1          -- a leave still waiting won't go back now
    self.waiting = nil
    HL.pending[self] = nil
    self.row = row
end

-- Only the row last entered can start the wait: a late leave from a row the
-- mouse already left behind (another row was entered first) changes nothing.
function Hover:Leave(row)
    if row ~= self.row then return end
    self.gen = self.gen + 1
    local gen = self.gen
    self.waiting = true
    HL.pending[self] = true
    HL.After(HL.GRACE, function() self:Settle(gen) end)
end

-- The wait ran out (gen: the leave it's for; nil: whichever is waiting).
function Hover:Settle(gen)
    if not self.waiting or (gen and gen ~= self.gen) then return false end
    self.waiting = nil
    HL.pending[self] = nil
    self.row = nil
    if self.clear then self.clear() end
    return true
end

function Hover:Waiting() return self.waiting == true end

-- Every list waiting goes back now (tests).
function HL.Flush()
    for h in pairs(HL.pending) do h:Settle() end
end
