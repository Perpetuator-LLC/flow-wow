-------------------------------------------------------------------------------
-- Flow - UI/TextBox.lua
-- (26.52.32) Flow's own text box: every box you type in is made here, so they all behave the same.
--
-- "Flow Price Ladder tab does not move through the inputs (this should be part of our standards)." Each window
-- made its own box and set its own keys: one had Tab, some had no Escape, some threw away what you typed.
--
-- The house rules, built in (docs/UI.md):
--   * a box never takes the keyboard by itself (a window may give it, once, as you open it);
--   * Enter keeps what you typed and leaves the box; so does a click elsewhere;
--   * Escape puts back what was there and leaves the box (a search box: empties it, then leaves);
--   * Tab goes to the next box of the form, Shift+Tab to the one before, round and round, with its text
--     selected; a hidden or switched-off box is skipped;
--   * the theme's font, and room between the text and the box's edge.
--
--   local box = ns.ui.TextBox(parent, { width = 48, numeric = true, onCommit = function(box, text) ... end })
--
-- A form is the window the box is in (its outermost frame): boxes join its Tab order as they're made.
-- opts.form gives another (a row of a list keeps Tab in the row), ns.ui.TabOrder another order.
--
-- ns.ui.TextArea is the box of many lines: words to write, paste or copy.
-------------------------------------------------------------------------------

local _, ns = ...
ns.ui = ns.ui or {}
local U = ns.ui

U.BOX_FONT = "GameFontHighlightSmall"
U.AREA_FONT = "ChatFontNormal"   -- many lines: the size of the chat's, to read and write in
U.BOX_H = 20
U.BOX_PAD = 5   -- room inside a box, either side of the text (0.35.543)

-- Every box made here, and each form's boxes in Tab's order. Kept here, never on the frames: a form can be
-- one of the game's own (Flow Settings' page stands in the game's options window).
U.boxes = setmetatable({}, { __mode = "k" })   -- [box] = its form
U.forms = setmetatable({}, { __mode = "k" })   -- [form] = { box, box, ... }

-- The outermost frame a frame is in, short of the whole screen.
function U.FormOf(frame)
    local n = 0
    while frame and n < 50 do
        local up = ns.ParentOf(frame)
        if not up or up == UIParent then return frame end
        frame, n = up, n + 1
    end
    return frame
end

-------------------------------------------------------------------------------
-- Tab
-------------------------------------------------------------------------------
-- Pure: the box Tab goes to from `box`, round the list. back: Shift+Tab. usable(box): can it be typed in now?
-- nil when there's no other.
function U.NextBox(list, box, back, usable)
    local n, at = #(list or {}), nil
    for i = 1, n do if list[i] == box then at = i end end
    if not at then return nil end
    for step = 1, n - 1 do
        local b = list[(at - 1 + (back and -step or step)) % n + 1]
        if usable(b) then return b end
    end
    return nil
end
local function usable(b) return b:IsVisible() and b:IsEnabled() end

-- Tab pressed in a box (back: with Shift). -> the box it went to, or nil (no other: the cursor stays)
function U.Tab(box, back)
    local list = U.forms[U.boxes[box] or false]
    if not U.NextBox(list, box, back, usable) then return nil end
    box:ClearFocus()   -- (first: what you typed is kept, and that may repaint, hide or switch off boxes)
    local to = U.NextBox(list, box, back, usable)
    if not to then return nil end
    to:SetFocus()
    to:HighlightText()
    return to
end

-- Sets a form's Tab order: these boxes, in this order.
function U.TabOrder(form, list)
    U.forms[form] = list
    for _, b in ipairs(list) do U.boxes[b] = form end
end

local function join(box, form)
    U.boxes[box] = form
    U.forms[form] = U.forms[form] or {}
    table.insert(U.forms[form], box)
end

-------------------------------------------------------------------------------
-- Keeping and putting back
-------------------------------------------------------------------------------
-- Shows a value of Flow's in a box, also while you're in it: Escape then goes back to this one.
function U.Put(box, text)
    text = tostring(text or "")
    box.flowWas = text
    box:SetText(text)
end

-- Leaves the box with what was there before you typed (Escape).
function U.Revert(box)
    if not box:HasFocus() then return false end
    box.flowRevert = true
    box:ClearFocus()
    return true
end

-- The box has the keyboard: what's in it now is what Escape puts back.
local function gained(box)
    box.flowRevert = nil
    box.flowWas = box:GetText()
    box:HighlightText()
    U.LookKeys()   -- (a window that waits for a key lets go of the keyboard: KeyCatch.lua)
end

-- The box let go (Enter, Tab, a click elsewhere, its window closing; Escape came through U.Revert).
local function lost(box)
    local o = box.flowOpts
    local reverted = box.flowRevert
    box.flowRevert = nil
    box:HighlightText(0, 0)
    if reverted then
        if box:GetText() ~= box.flowWas then box:SetText(box.flowWas or "") end
    elseif o.onCommit then
        o.onCommit(box, box:GetText() or "")
    end
    if o.onLeave then o.onLeave(box, not reverted) end
end

local function escape(box)
    local o = box.flowOpts
    if o.onEscape then return o.onEscape(box) end
    if o.search and (box:GetText() or "") ~= "" then box:SetText("") return end
    if o.search then box:ClearFocus() return end
    U.Revert(box)
end

-- A box's tooltip. tip: a sentence, or lines (the first a title in gold), or a function giving either.
local function showTip(box)
    local tip = box.flowOpts.tip
    if type(tip) == "function" then tip = tip(box) end
    if not tip then return end
    ns.Tip(box, box.flowOpts.tipSide or "ANCHOR_TOP")
    if type(tip) == "string" then
        GameTooltip:AddLine(tip, 1, 1, 1, true)
    else
        for i, l in ipairs(tip) do GameTooltip:AddLine(l, 1, i == 1 and 0.82 or 1, i == 1 and 0 or 1, true) end
    end
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- The box
-------------------------------------------------------------------------------
-- A one-line box. opts, all optional:
--   width, height   its size (height: U.BOX_H)
--   numeric         numbers only
--   max             the most letters it takes
--   justify         "RIGHT" for numbers in a column
--   tip, tipSide    its tooltip (see showTip) and where ("ANCHOR_TOP")
--   search          a search box: Escape empties it, and leaves it once empty
--   form            the frame whose boxes Tab goes through (default: the window it's in)
--   onChange(box, text, user)   the text changed (user: you typed it)
--   onCommit(box, text)         it let go of the keyboard and what's in it is kept (changed or not)
--   onLeave(box, kept)          it let go, after onCommit; kept: false after Escape
--   onEnter(box), onEscape(box) instead of the house rule; say why where you use it
function U.TextBox(parent, opts)
    opts = opts or {}
    local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    b.flowOpts = opts
    b:SetSize(opts.width or 120, opts.height or U.BOX_H)
    b:SetAutoFocus(false)
    b:SetFontObject(U.BOX_FONT)
    b:SetTextInsets(U.BOX_PAD, U.BOX_PAD, 0, 0)
    if opts.justify then b:SetJustifyH(opts.justify) end
    if opts.numeric then b:SetNumeric(true) end
    if opts.max then b:SetMaxLetters(opts.max) end
    b:SetScript("OnEditFocusGained", gained)
    b:SetScript("OnEditFocusLost", lost)
    b:SetScript("OnEnterPressed", opts.onEnter or function(self) self:ClearFocus() end)
    b:SetScript("OnEscapePressed", escape)
    b:SetScript("OnTabPressed", function(self) U.Tab(self, ns.hands.Shift()) end)
    if opts.onChange then
        b:SetScript("OnTextChanged", function(self, user) opts.onChange(self, self:GetText() or "", user) end)
    end
    if opts.tip then
        b:SetScript("OnEnter", showTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    join(b, opts.form or U.FormOf(parent))
    return b
end

-- Many lines: a click on the empty part of its scroll frame puts the cursor in it, its width follows the
-- frame's, and the frame scrolls with the cursor.
local function intoScroll(b, scroll)
    local w = scroll:GetWidth() or 0
    b:SetWidth(w > 0 and w or 400)
    scroll:SetScrollChild(b)
    scroll:HookScript("OnSizeChanged", function(_, wide) if wide and wide > 0 then b:SetWidth(wide) end end)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() b:SetFocus() end)
    b:SetScript("OnCursorChanged", function(_, _, y, _, h)
        local top, view = scroll:GetVerticalScroll(), scroll:GetHeight()
        y = -y
        if y < top then scroll:SetVerticalScroll(y)
        elseif y + h > top + view then scroll:SetVerticalScroll(y + h - view) end
    end)
end

-- A box of many lines. Enter is a new line, and Escape leaves the box with your words in it: a text you wrote
-- isn't thrown away by one key. Tab goes on through the form, as from any box. parent: a scroll frame (above),
-- or a frame you place it in. opts, all optional:
--   max        the most letters (none: no end)
--   font       U.AREA_FONT unless it's a small box in a small panel
--   readOnly   to copy from: whatever is typed, the text U.Put gave it comes back, selected (or a function: now?)
--   form, onChange(box, text, user), onEscape(box)   as for a one-line box
--   onFocus(box, has)   it has the keyboard now, or let go of it
--   onPutBack(box)      (readOnly) something was typed, and the text is back, all of it selected
function U.TextArea(parent, opts)
    opts = opts or {}
    local b = CreateFrame("EditBox", nil, parent)
    b.flowOpts = opts
    b:SetMultiLine(true)
    b:SetAutoFocus(false)
    b:SetFontObject(opts.font or U.AREA_FONT)
    b:SetMaxLetters(opts.max or 0)
    if parent.SetScrollChild then intoScroll(b, parent) end
    b:SetScript("OnEditFocusGained", function(self)
        U.LookKeys()
        if opts.onFocus then opts.onFocus(self, true) end
    end)
    if opts.onFocus then b:SetScript("OnEditFocusLost", function(self) opts.onFocus(self, false) end) end
    b:SetScript("OnEscapePressed", opts.onEscape or function(self) self:ClearFocus() end)
    b:SetScript("OnTabPressed", function(self) U.Tab(self, ns.hands.Shift()) end)
    b:SetScript("OnTextChanged", function(self, user)
        local ro = opts.readOnly
        if type(ro) == "function" then ro = ro(self) end
        if ro and user and self:GetText() ~= self.flowWas then
            self:SetText(self.flowWas or "")
            self:HighlightText()
            if opts.onPutBack then opts.onPutBack(self) end
        elseif opts.onChange then
            opts.onChange(self, self:GetText() or "", user)
        end
    end)
    join(b, opts.form or U.FormOf(parent))
    return b
end
