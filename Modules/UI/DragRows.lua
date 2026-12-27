-------------------------------------------------------------------------------
-- Flow - UI/DragRows.lua
-- (26.52.52) Rows you drag to put in another order: Flow Plan's stops, the first to use it.
--
--   ns.ui.DragRows(list, { rows = rows, item = fn(row) -> 3 or nil, name = fn(3) -> "Undercity",
--                          onMove = fn(from, to), onScroll = fn(-1 or 1) })
--
-- The house rules, built in (docs/UI.md):
--   * a press and a pull takes a row along; a plain click is still the row's own;
--   * its name goes with the mouse, and a line shows where it would land;
--   * let go outside the list, or press the right button, and nothing moves;
--   * near the list's top or bottom it scrolls;
--   * the key that moves windows still moves the window, also when you pull at a row.
--   * (26.52.83) opts.across: the things stand beside each other, left to right (gear set icons on your bags); the line is upright;
--   * (26.52.83) opts.still: that key moves no window here (the list stands on one of the game's windows).
-- A thing made after the list was: ns.ui.DragRow(list, row).
-- A window with it also has buttons that do the same: not everybody can drag.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.DRAG_EDGE = 14     -- this near the list's end it scrolls
U.DRAG_SCROLL = 0.15 -- seconds between two scrolls
U.DRAG_ASIDE = 40    -- this far beside the list still counts as in it

-- Pure: where a thing let go at height y lands, in the order without it: its new place, or nil (it's not near one).
--   spans: { { item, top, bottom } }: the things on screen, each by the rows it has (y goes up), top to bottom
function U.DropAt(spans, y, from)
    local things = {}
    for _, s in ipairs(spans) do
        local last = things[#things]
        if last and last.item == s.item then last.bottom = s.bottom
        else things[#things + 1] = { item = s.item, top = s.top, bottom = s.bottom } end
    end
    if #things == 0 then return nil end
    for _, t in ipairs(things) do
        if y > (t.top + t.bottom) / 2 then return t.item > from and t.item - 1 or t.item, t.top end
    end
    local t = things[#things]
    return t.item >= from and t.item or t.item + 1, t.bottom
end

local ghost   -- the name that goes with the mouse, and the line where it lands: one for all lists
local function ghostFrame()
    if ghost then return ghost end
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetSize(10, 18)
    ghost.bg = ghost:CreateTexture(nil, "BACKGROUND"); ghost.bg:SetAllPoints()
    ns.theme:PaintGround(ghost.bg, 0.95)
    ghost.text = ghost:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ghost.text:SetPoint("LEFT", 6, 0)
    ghost.line = ghost:CreateTexture(nil, "OVERLAY")
    ghost.line:SetHeight(2)
    ghost.line:SetColorTexture(1, 0.82, 0, 1)
    ghost:Hide()
    return ghost
end

local function spansOf(list, o)
    local out = {}
    for _, r in ipairs(o.rows) do
        local item = r:IsShown() and o.item(r)
        local top, bottom = r:GetTop(), r:GetBottom()
        -- (Across: the left edge is the "top", counted down to the right, so one rule does for both.)
        if o.across then
            local a, b = r:GetLeft(), r:GetRight()
            top, bottom = a and -a, b and -b
        end
        if item and top and bottom then out[#out + 1] = { item = item, top = top, bottom = bottom } end
    end
    return out
end
-- The mouse, in the list's own measure.
local function mouse(list)
    local x, y = GetCursorPosition()
    local s = list:GetEffectiveScale()
    return x / s, y / s
end

-- Where the thing dragged would land now (nil: nowhere), and the height of the line.
function U.DragLook(list)
    local d = list.flowDrag
    local x, y = d.mouse(list)
    local left, right, top, bottom = list:GetLeft(), list:GetRight(), list:GetTop(), list:GetBottom()
    if not (left and top) then return nil end
    if x < left - U.DRAG_ASIDE or x > right + U.DRAG_ASIDE or y > top + U.DRAG_ASIDE or y < bottom - U.DRAG_ASIDE then return nil end
    if d.o.across then
        local to, at = U.DropAt(spansOf(list, d.o), -x, d.from)
        return to, at and -at, nil
    end
    local to, at = U.DropAt(spansOf(list, d.o), y, d.from)
    return to, at, y > top - U.DRAG_EDGE and -1 or y < bottom + U.DRAG_EDGE and 1 or nil
end
local function follow(list, dt)
    local d, g = list.flowDrag, ghostFrame()
    if not (d and d.from) then return end
    if not list:IsVisible() or (IsMouseButtonDown and IsMouseButtonDown("RightButton")) then U.DragStop(list, true) return end
    local to, at, edge = U.DragLook(list)
    local x, y = d.mouse(list)
    local k = list:GetEffectiveScale() / g:GetEffectiveScale()
    g:ClearAllPoints()
    g:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x * k + 14, y * k)
    g:SetAlpha(to and 1 or 0.5)
    g.line:SetShown(to ~= nil)
    if to then
        g.line:ClearAllPoints()
        if d.o.across then
            local bottom = list:GetBottom() or 0
            g.line:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", at * k, bottom * k - 3)
            g.line:SetSize(3, ((list:GetTop() or bottom) - bottom) * k + 6)
        else
            g.line:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", list:GetLeft() * k, at * k + 1)
            g.line:SetSize((list:GetRight() - list:GetLeft()) * k, 2)
        end
    end
    d.wait = (d.wait or 0) - (dt or 0)
    if edge and d.o.onScroll and d.wait <= 0 then d.wait = U.DRAG_SCROLL; d.o.onScroll(edge) end
end
U._dragFollow = follow   -- (tests)

function U.DragStart(list, row)
    local d = list.flowDrag
    local item = d.o.item(row)
    if not item then return false end
    d.from = item
    local g = ghostFrame()
    g.text:SetText(tostring(d.o.name(item)))
    g:SetWidth((g.text:GetStringWidth() or 60) + 12)
    -- (Above every window: it goes with the mouse, as the game's own dragged things do.)
    g:SetFrameStrata("TOOLTIP")
    g:Show()
    ns.perf.SetOnUpdate(g, function(_, dt) follow(list, dt) end)
    follow(list, 0)
    return true
end
-- Let go. no: nothing moves. -> true when it moved
function U.DragStop(list, no)
    local d = list.flowDrag
    local from = d.from
    if not from then return false end
    local to = not no and U.DragLook(list) or nil
    d.from = nil
    local g = ghostFrame()
    ns.perf.SetOnUpdate(g, nil)
    g:Hide()
    if to and to ~= from then d.o.onMove(from, to) return true end
    return false
end

-- list: the frame the rows stand in; opts: above. Every row must be a button or take the mouse.
function U.DragRow(list, row)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self)
        if not list.flowDrag.o.still and ns.MoveKeyDown() then
            local form = U.FormOf(list)
            local fn = form:GetScript("OnDragStart")
            list.flowDrag.window = fn and true or nil
            if fn then fn(form) end
            return
        end
        U.DragStart(list, self)
    end)
    row:SetScript("OnDragStop", function()
        if list.flowDrag.window then
            list.flowDrag.window = nil
            local form = U.FormOf(list)
            local fn = form:GetScript("OnDragStop")
            if fn then fn(form) end
            return
        end
        U.DragStop(list)
    end)
end
function U.DragRows(list, opts)
    list.flowDrag = { o = opts, mouse = mouse }
    for _, row in ipairs(opts.rows) do U.DragRow(list, row) end
    list:HookScript("OnHide", function() U.DragStop(list, true) end)
    return list
end
