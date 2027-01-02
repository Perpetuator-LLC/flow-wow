-- Moving and resizing Flow's secure buttons (the Flow key): a handle that
-- appears over the button while you hold Ctrl (ns.MoveKeyDown, Core.lua), out
-- of combat. Drag it to move the button, turn the mouse wheel to resize it.
-- (0.35.858) Flow's buttons and the cooldown row (opts.edit) have theirs in edit mode instead (Flow
-- Buttons open), with no key held; a right-click on one there is the button's menu (opts.menu).
-- (Kept out of Core.lua: the core holds registries and the event bus; this
-- is UI, and the Flow key is its only user so far. Loaded after Theme.lua.)

local _, ns = ...

-- Sizes a button can take with Ctrl + mouse wheel: half to double size, in
-- steps of a tenth. ClampScale rounds to the nearest 5 % and keeps it in range.
ns.SCALE_MIN, ns.SCALE_MAX, ns.SCALE_STEP = 0.5, 2, 0.1
-- The "drag to move" note: this far under the button (clear of the line of
-- text the button has under it), and this faint.
ns.MOVE_NOTE_DROP, ns.MOVE_NOTE_ALPHA = 20, 0.6
ns.GRIP = 14              -- the corner you drag (opts.corner)
function ns.ClampScale(s)
    s = tonumber(s) or 1
    s = math.floor(s * 20 + 0.5) / 20
    return math.max(ns.SCALE_MIN, math.min(ns.SCALE_MAX, s))
end

-- ns:MoveHandle(target, opts): moving and resizing a secure button (the
-- Flow button). Out of combat, hold Ctrl and a handle appears over it: drag
-- it to move the button, turn the mouse wheel over it to resize it. (Ctrl,
-- as in Questie, since 0.35.138: Shift now shows what Shift + your key casts.
-- The handle shows while Ctrl is down, so a Ctrl key binding flashes it.)
-- Dragging the secure button itself didn't work
-- (it takes the press as a click), and a secure button can't move or change
-- size in a fight, so the handle does both, and only out of combat.
-- opts.name: what it's called in the tooltip ("the Flow button").
-- opts.save: table (or function returning it) where .point and .scale go.
-- opts.also: function returning frames that resize along with it.
-- opts.onDone: called after each move or resize.
-- opts.off: function, true while something else moves this button (the buff
--   button docked under Flow's icon): then it has no handle of its own.
-- opts.fixed: function, true while the button can't be dragged (docked: it
--   goes where Flow's icon goes) but can still be resized with the wheel.
-- opts.wheel: function(delta) that does the resize itself and returns true
--   (docked: the size is kept apart and the button is put back in its dock).
-- opts.quiet: function, true to leave this handle's own note out (docked:
--   the one note under both buttons is Flow's).
-- opts.noteUnder: function returning the frame the note goes under (the
--   docked self button: one note, under both), or nil for the button itself.
-- opts.dragVia: function returning another handle that a drag on this one
--   moves instead (the docked self button: dragging it moves Flow's button,
--   and so the pair, 0.35.315), or nil.
-- opts.pair: { docked = fn, dock = fn(on) -> true when done } for a button that docks to
--   another (the self button): Ctrl + right-drag pulls it away, Ctrl + right-click docks it.
--   pair.merge: { onto = fn() -> frame, off = fn() }: let go of it, free, over that frame (Flow's
--   button) and it's turned off: its work goes back to that button.
-- opts.spawn: { ready = fn() -> true while the second button is off, out = fn() -> its handle } on the
--   first button (Flow's): Ctrl + right-drag on it turns the second one on and pulls it out under the mouse.
-- opts.edit (0.35.858): moved in edit mode only (ns.ButtonsEditing), not with Ctrl; drawn all through it.
-- opts.menu (0.35.858): fn opening the button's right-click menu, for a right-click on the handle.
-- opts.pane, opts.paneAt (0.35.1020, 26.52.57): the pane of Flow Edit Mode a click on it shows, and where in it (a button's tab).
-- opts.title (26.53.205): what it is, as its tooltip's first line. opts.light: what's under it stays easy to see (a frame drawn as it will
--   be): no colour over it, a thin outline, a bold one with the mouse on it. opts.tag: fn -> a name that stands over it all the time, or nil.
-- opts.tie (26.53.211): this piece can be locked to another, and others to it (Ties.lua has what's in it).
-- opts.corner (26.53.317): { on = fn(), to = fn(w, h) -> words, done = fn(), tip }: its lower right corner can be dragged. `to` makes it that large, as
--   near as it can (in its own units), again and again while you drag; done: you let go. Its scale (the wheel) is another thing.
-- opts.about (26.53.317): fn -> a line on it in the tooltip, or nil.
-- Pure: does a handle show?
function ns.HandleWanted(keyDown, inCombat, shown, off)
    return (keyDown and not inCombat and shown and not off) and true or false
end
-- (26.51.47) Pure: is a handle held back for a fight? Only a secure frame's (the game won't move one in a fight),
-- and any outside Flow Edit Mode (in a fight Ctrl is a casting key: no handle comes up over a button for it).
-- In Flow Edit Mode the cooldowns, buffs, meters, tracker and the rest move in a fight too.
function ns.HandleLocked(inCombat, protected, editing)
    return (inCombat and (protected or not editing)) and true or false
end
-- Pure: has the mouse gone far enough (screen units) for a press to be a drag, not a click?
ns.PULL_START = 4
function ns.PulledFar(dx, dy)
    return (dx or 0) * (dx or 0) + (dy or 0) * (dy or 0) >= ns.PULL_START * ns.PULL_START
end
-- Pure: the line a handle's tooltip adds on pulling it apart. docked: it hangs from Flow's button now.
function ns.PullTip(docked)
    if docked then return "Drag: move both buttons · right-drag: pull this one away" end
    return "Right-click: back under the Flow button · drop it on the Flow button: turn it off"
end
-- The mouse, through ns so a test can stand in for it (a test must not swap the game's own functions).
function ns.CursorAt() return GetCursorPosition() end
function ns.MouseHeld(button) return ns.hands.Mouse(button) end
-- Pure: the line Flow's button adds while the self button is off.
ns.SPAWN_TIP = "Right-drag: pull out the self button (your buffs, heals and cures go on it)"
-- Pure: is the point (x, y) inside the box with its bottom-left at (l, b), w wide and h high?
function ns.InsideRect(x, y, l, b, w, h)
    if not (x and y and l and b and w and h) then return false end
    return x >= l and x <= l + w and y >= b and y <= b + h
end
-- Is frame's centre over onto (both on screen)? In screen units, whatever their sizes.
function ns.DroppedOn(frame, onto)
    if not (frame and onto and onto:IsVisible()) then return false end
    local x, y = frame:GetCenter()
    local l, b, w, h = onto:GetRect()
    if not (x and l) then return false end
    local e1, e2 = frame:GetEffectiveScale() or 1, onto:GetEffectiveScale() or 1
    return ns.InsideRect(x * e1, y * e1, l * e2, b * e2, w * e2, h * e2)
end
-- (0.35.858) "Let's just do it like WoW does": Flow's buttons and the cooldown row (opts.edit) move only in
-- edit mode (Flow Buttons open: ButtonsView.lua, ns.buttonEdit), with no key held; other frames still on Ctrl.
-- (0.35.1018) Its name now: Flow Edit Mode (every Flow element that can be placed, not the buttons only).
function ns.ButtonsEditing() return ns.buttonEdit ~= nil and ns.buttonEdit.active == true end
ns.FlowEditing = ns.ButtonsEditing
-- Pure (0.35.1018): does a handle's note show? Only on the one under the mouse, or the one being dragged.
function ns.NoteWanted(hovered, moving) return (hovered or moving) and true or false end
-- Pure (0.35.1018): does a wheel notch size it? Only with Ctrl held (Ctrl mode holds it anyway).
function ns.WheelSizes(ctrl) return ctrl and true or false end

-- (0.35.1020) "For the cooldowns or the buff bar, let me choose whether they grow up or down: at the bottom
-- of the screen I want them growing up." Which way a row of things (the cooldowns, your buffs) adds the next.
ns.GROWS = { "up", "down", "left", "right" }
function ns.IsGrow(dir) return dir == "up" or dir == "down" or dir == "left" or dir == "right" end
-- Pure: the way it grows when you haven't chosen, by which half of the screen it's in. shape "row" (side
-- by side: the cooldowns) grows away from the nearer side edge; "list" (one under another: your buffs)
-- away from the nearer top or bottom. xShare, yShare: its centre, 0..1 from the left and from the bottom.
function ns.GrowDefault(shape, xShare, yShare)
    if shape == "list" then return (yShare or 1) < 0.5 and "up" or "down" end
    return (xShare or 0) > 0.5 and "left" or "right"
end
-- Pure: how the next one hangs from the one before: point, the one before's point, x, y.
function ns.GrowChain(dir, gap)
    gap = gap or 0
    if dir == "left" then return "RIGHT", "LEFT", -gap, 0 end
    if dir == "up" then return "BOTTOM", "TOP", 0, gap end
    if dir == "down" then return "TOP", "BOTTOM", 0, -gap end
    return "LEFT", "RIGHT", gap, 0
end
-- (26.52.75) "When there's 2 or 3, the area shoots off to the left, even though the buttons fill to the right." A
-- frame that grows by one thing at a time stays the size of the first, so its place never moves; what it holds has a
-- box of its own (frame.FlowBox), and that is what the move handle covers and the alignment lines go by.
-- Lays box over the first to the last of a chain that grows dir (any two shown regions; the same one twice for one).
function ns.BoxOver(box, first, last, dir)
    local back = dir == "left" or dir == "up"   -- (then the last is the upper or left one)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", back and last or first, "TOPLEFT", 0, 0)
    box:SetPoint("BOTTOMRIGHT", back and first or last, "BOTTOMRIGHT", 0, 0)
end
-- What you see of a frame: its box, else the frame itself.
-- (26.52.111) Two more a frame may have, for the alignment lines: frame.FlowPad = { l, r, b, t } (its own units), empty
-- room inside its box's edge, which counts toward the gap to what's set against it; and frame.FlowRefit(), called while
-- you drag it, to lay itself out again when where it is now changes that (the way it grows by its place).
function ns.BoxOf(frame) return frame and frame.FlowBox or frame end
-- (26.52.111) "Center, top to bottom in the middle, but then keep it left aligned, or let the user pick all those
-- things." Where things stand in room they don't fill: one rule for every bar. (Which way a bar fills is ns.GrowOf.)
-- Pure: how far from the left (or the bottom) edge they start. where: "left" "center" "right", "bottom" "middle" "top".
local ALIGN = { left = 0, center = 0.5, right = 1, bottom = 0, middle = 0.5, top = 1 }
function ns.AlignShift(where, free) return (ALIGN[where] or 0) * math.max(0, free or 0) end
-- The way something grows: chosen, else by where its frame is now.
-- (26.53.211: one that hangs from another piece grows away from that.)
function ns.GrowOf(chosen, frame, shape)
    if ns.IsGrow(chosen) then return chosen end
    local way = frame and ns.ties.Way(frame, shape)
    if way then return way end
    local x, y, w, h
    pcall(function()
        x, y = frame:GetCenter()
        local s = (frame:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        x, y = x and x * s, y and y * s
        w, h = UIParent:GetWidth(), UIParent:GetHeight()
    end)
    if not (x and w and w > 0 and h and h > 0) then return ns.GrowDefault(shape, 0, 1) end
    return ns.GrowDefault(shape, x / w, y / h)
end
-- (26.53.248) "When 'By its place' is selected ... it would be nice if in parentheses next to it, it showed what it's currently at."
-- Pure: the choice's words. way: what it comes to now, by the bar's own rule (nil: there's no bar to ask).
ns.BY_PLACE = "By its place"
function ns.ByPlaceText(way) return ns.IsGrow(way) and string.format("%s (%s)", ns.BY_PLACE, way) or ns.BY_PLACE end
-- Is this handle's move "key" down? (Ctrl, or edit mode for the buttons.)
function ns.MoveKeyFor(opts)
    -- (0.35.993) editAlso: a function, true while the handle stands anyway (Flow Unit Frames in Flow Edit Mode).
    if opts and opts.editAlso and opts.editAlso() then return true end
    if opts and opts.edit then return ns.ButtonsEditing() end
    return ns.MoveKeyDown()
end
local handles = {}
-- (26.52.111) Everything of Flow's that has a move handle, into `out`: what the alignment lines may line up with.
-- Having a handle is joining; there is no list of names.
function ns.MovePieces(out)
    out = out or {}
    for _, h in ipairs(handles) do out[#out + 1] = h.target end
    return out
end
-- (0.35.608) "When we hold control ... not show like any of the special stuff, just make it show like
-- all the spells that the user can cast. And then only if they hover the mouse over one of the flow
-- buttons, then we show the thing underneath it, the sizes and all that." Holding Ctrl the handles are
-- there to take the mouse but draw nothing; with the mouse over one (or a drag going), every one shows:
-- its box, its size and the note.
local hovering
function ns.MoveLit() return hovering ~= nil or (ns.moveStats and ns.moveStats.dragging == true) or false end
local function paintLit()
    local on = ns.MoveLit()
    for _, h in ipairs(handles) do if h:IsShown() then h:SetAlpha((on or (h.opts and h.opts.edit and ns.ButtonsEditing())) and 1 or 0) end end   -- (0.35.858: drawn all through edit mode)
end
ns.PaintMoveLit = paintLit
-- What happened this session, for the diagnostics (0.35.315: "I'm no longer
-- able to use Ctrl to move the easy button or the buff button"): Ctrl
-- changes the game told Flow about, the ones only Flow's own look caught,
-- handles shown, drags begun and finished, and what lay under the mouse
-- when Ctrl went down over a button.
local stats = { events = 0, polled = 0, shown = 0, drags = 0, saved = 0, errors = 0 }
ns.moveStats = stats
function ns:MoveHandle(target, opts)
    local h = CreateFrame("Frame", nil, UIParent)
    h.target, h.opts = target, opts
    local function locked()
        if not InCombatLockdown() then return false end
        return ns.HandleLocked(true, target.IsProtected and target:IsProtected() and true or false, ns.ButtonsEditing())
    end
    h:SetFrameStrata("DIALOG")
    h:EnableMouse(true)
    h:EnableMouseWheel(true)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.edge = {}
    local o = ns.theme.arrow
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                           { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = h:CreateTexture(nil, "BORDER")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(2) else t:SetWidth(2) end
        h.edge[i] = t
    end
    -- The note sits BELOW the button and its own line of text, small and
    -- faint (0.35.194). It used to sit above, bright, on a dark tab: Ctrl is
    -- also a cast modifier, so every Ctrl + key flashed it over the key's
    -- bind and the modifier names.
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.text:SetPoint("TOP", h, "BOTTOM", 0, -(ns.MOVE_NOTE_DROP))
    h.text:SetAlpha(ns.MOVE_NOTE_ALPHA)
    h.tab = h:CreateTexture(nil, "BACKGROUND")
    h.tab:SetPoint("TOPLEFT", h.text, "TOPLEFT", -4, 2)
    h.tab:SetPoint("BOTTOMRIGHT", h.text, "BOTTOMRIGHT", 4, -2)
    h.tab:SetColorTexture(0, 0, 0, 0.3)
    -- (0.35.602) Each button's own size, on it, while Ctrl is held: "the text, though, needs to update
    -- for whichever one the user is actually scrolling on ... maybe each has its own like size text on
    -- it ... It can just show all of them." (The note under a pair had the size of only the one it hung from.)
    h.size = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h.size:SetPoint("BOTTOM", h, "BOTTOM", 0, 3)
    h.sizeTab = h:CreateTexture(nil, "ARTWORK")
    h.sizeTab:SetPoint("TOPLEFT", h.size, "TOPLEFT", -3, 1)
    h.sizeTab:SetPoint("BOTTOMRIGHT", h.size, "BOTTOMRIGHT", 3, -1)
    h.sizeTab:SetColorTexture(0, 0, 0, 0.6)

    -- Hover: it lights up, so it's clear you can grab it.
    -- (0.35.1018) "Every element has this 'drag to move, wheel to resize' text: show it only when hovering,
    -- because they overlap a lot of things." The note and the size show on the handle under the mouse (or
    -- being dragged) only.
    function h:Notes()
        local hot = ns.NoteWanted(hovering == self, self.moving or self.sizing)
        local quiet = (opts.quiet and opts.quiet()) and true or false
        self.text:SetShown(hot and not quiet)
        self.tab:SetShown(hot and not quiet)
        self.size:SetShown(hot)
        self.sizeTab:SetShown(hot)
    end
    function h:Paint(hot)
        -- (0.35.1018) A quiet outline until the mouse is on it: in Flow Edit Mode every element stands at once.
        -- (26.53.205) A light one (opts.light) lets what's under it be seen: "readable", and the one under the mouse told by its bold outline.
        self.bg:SetColorTexture(o[1], o[2], o[3], opts.light and (hot and 0.12 or 0) or hot and 0.35 or 0.08)
        for i, t in ipairs(self.edge) do
            t:SetColorTexture(o[1], o[2], o[3], hot and 1 or opts.light and 0.3 or 0.45)
            if opts.light then if i <= 2 then t:SetHeight(hot and 3 or 1) else t:SetWidth(hot and 3 or 1) end end
        end
        self:Notes()
        -- (Faint until the mouse is over the handle: then it's what you're doing.)
        self.text:SetTextColor(hot and 1 or 0.7, hot and 1 or 0.7, hot and 1 or 0.7)
        self.text:SetAlpha(hot and 1 or ns.MOVE_NOTE_ALPHA)
    end
    function h:Label()
        local pct = math.floor(target:GetScale() * 100 + 0.5)
        -- (0.35.602: the size is on each button now; the note says how.)
        self.text:SetText(self.says or "drag to move · Ctrl + wheel to resize")
        self.size:SetText(pct .. "%")
    end
    -- (26.53.211) While you drag it: what it would be locked to if you let go now (nil: nothing).
    function h:Say(words)
        if self.says == words then return end
        self.says = words
        self:Label()
        if words then self.text:SetTextColor(1, 0.82, 0) else self.text:SetTextColor(1, 1, 1) end
        if hovering == self then self:Tip() end
    end
    -- (26.53.205) Its name over it, where what's under it doesn't say it itself.
    function h:Tag()
        local words = opts.tag and opts.tag() or nil
        if words and not self.tag then
            self.tag = self:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            self.tag:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 3)
        end
        if self.tag then self.tag:SetText(words or ""); self.tag:SetShown(words ~= nil) end
    end
    -- Show while Ctrl is held (out of combat, button on screen).
    function h:Refresh()
        local want = ns.HandleWanted(ns.MoveKeyFor(opts), locked(), target:IsShown(), opts.off and opts.off())
        if want then
            self:ClearAllPoints()
            self:SetAllPoints(ns.BoxOf(target))
            local under = opts.noteUnder and opts.noteUnder() or self
            self.noteUnder = under
            self.text:ClearAllPoints()
            self.text:SetPoint("TOP", under, "BOTTOM", 0, -(ns.MOVE_NOTE_DROP))
            self:Notes()
            self:Label()
            self:Tag()
            if not self:IsShown() then stats.shown = stats.shown + 1; stats.lastShown = (opts.name or "?") .. " at " .. date("%H:%M:%S") end
            if self.grip then self.grip:SetShown(opts.corner.on() and true or false) end
            self:Show()
            self:SetAlpha((ns.MoveLit() or (opts.edit and ns.ButtonsEditing()) or (opts.editAlso and opts.editAlso())) and 1 or 0)   -- (0.35.608: drawn only with the mouse over a Flow button; 0.35.858: all through edit mode)
        elseif not (self.moving or self.sizing or self.via) then   -- (mid-drag it stays, so the release lands on it)
            self.spawnPress = nil; ns.perf.SetOnUpdate(self, nil)   -- (0.35.716: a press left waiting could pull later)
            self:Hide()
        end
    end
    -- Remember the spot by the button's centre on the screen, so it no
    -- longer depends on whatever it was first attached to.
    -- (0.35.547: from the nearest edge or the middle, not the bottom-left corner, so a
    -- smaller screen doesn't slide it up and across: ScreenChange.lua. And the game
    -- keeps no copy of its own, which overruled this one.)
    function h:Save()
        local x = target:GetCenter()
        if not x then return end
        local point = ns.PinToScreen(target, "CENTER")
        if not point then return end
        if ns.screenChange then ns.screenChange.AfterDrag(target) end
        local save = type(opts.save) == "function" and opts.save() or opts.save
        -- (26.53.211: one that hangs from another has no place of its own. What hangs from this one goes along.)
        if not opts.tie or ns.ties.Keeps(opts.tie.key, point) then save.point = point end
        save.scale = ns.ClampScale(target:GetScale())   -- the game keeps 1.1 as 1.1000000238
        if opts.onDone then opts.onDone() end
        if opts.tie then ns.ties.Apply() end
    end
    -- A drag still going when a fight starts is finished at the start of the
    -- fight (still allowed then); a release during the fight does nothing.
    -- (0.35.716) atFight: finished because a fight began: no drop-to-turn-off then (the player didn't let go).
    function h:Finish(atFight)
        if not self.moving or locked() then return end
        self.moving = false; self:Notes()
        stats.dragging = nil; paintLit()
        target:StopMovingOrSizing()
        -- (26.53.211: a click on it, to see its choices, is no move.)
        if opts.tie and not ns.ties.LetGo(self) then
            self:Say(nil)
            if ns.guides then pcall(ns.guides.Drop, target) end   -- (only to put the lines away)
            ns.ties.Apply()
            if ns.screenChange then ns.screenChange.AfterDrag(target) end
            return
        end
        -- (Unreleased) "Dragging it back on top of the flow button turns it off."
        local merge = opts.pair and opts.pair.merge
        -- (0.35.716) The drop only turns the self button off when it may (BB.PutAway says no with buttons 3 and
        -- 4 up); otherwise the drag ends as any other, where you let go.
        if merge and not atFight and not opts.pair.docked() and ns.DroppedOn(target, merge.onto()) and merge.off() ~= false then
            if ns.guides then pcall(ns.guides.Drop, target) end   -- (only to put the lines away)
            if ns.screenChange then ns.screenChange.AfterDrag(target) end   -- (0.35.716: the game keeps no copy of its place)
            stats.lastSaved = (opts.name or "?") .. " turned off at " .. date("%H:%M:%S")
            return
        end
        -- (Alignment lines, MoveGuides.lua: it settles on the line that shows.)
        if ns.guides then pcall(ns.guides.Drop, target) end
        if opts.tie then self:Say(nil); ns.ties.Dropped(self, ns.guides.settled) end
        self:Save()
        stats.saved = stats.saved + 1
        stats.lastSaved = (opts.name or "?") .. " at " .. date("%H:%M:%S")
    end
    -- A drag begins (Ctrl held, out of combat). true when it did.
    function h:BeginDrag()
        if locked() or not ns.MoveKeyFor(opts) then return false end
        if opts.tie then ns.ties.Grab(self) end
        target:StartMoving()
        self.moving = true; self:Notes()
        stats.dragging = true; paintLit()
        if ns.guides then pcall(ns.guides.Start, target) end
        stats.drags = stats.drags + 1
        stats.lastDrag = (opts.name or "?") .. " at " .. date("%H:%M:%S")
        return true
    end
    -- (26.53.317) Its corner in your hand: as large as the mouse says, however the piece grows (one that's locked to another may move as it does).
    function h:SizeNow()
        local k, e = UIParent:GetEffectiveScale() or 1, target:GetEffectiveScale() or 1
        local x, y = ns.CursorAt()
        local r, b = target:GetRight(), target:GetBottom()
        if not (r and b) then return end
        local s = self.sizing
        -- (A click that doesn't move is no size: an edge near by would pull at it.)
        if not s.gone and not ns.PulledFar((x - s.px) / k, (y - s.py) / k) then return end
        s.gone = true
        x, y = x / e - s.x, y / e - s.y
        if s.at and math.abs(s.at[1] - x) < 0.5 * k / e and math.abs(s.at[2] - y) < 0.5 * k / e and s.still then return end
        local w, high = target:GetWidth(), target:GetHeight()
        self:Say(opts.corner.to(w + x - r, high + b - y))
        -- (The same place again and nothing moved: it's as near as it gets.)
        s.still = s.at ~= nil and math.abs(target:GetWidth() - w) < 0.01 and math.abs(target:GetHeight() - high) < 0.01
        s.at = { x, y }
    end
    function h:BeginSize()
        if locked() or not ns.MoveKeyFor(opts) or not opts.corner.on() then return false end
        local e = target:GetEffectiveScale() or 1
        local x, y = ns.CursorAt()
        local r, b = target:GetRight(), target:GetBottom()
        if not (r and b) then return false end
        self.sizing = { x = x / e - r, y = y / e - b, px = x, py = y }
        self:Notes()
        ns.perf.SetOnUpdate(self.grip, function() self:SizeNow() end, 0.04)
        return true
    end
    function h:EndSize()
        if not self.sizing then return end
        ns.perf.SetOnUpdate(self.grip, nil)
        local gone = self.sizing.gone
        self.sizing = nil
        self:Say(nil)
        self:Notes()
        if locked() or not gone then return end
        opts.corner.done()
        stats.saved = stats.saved + 1
        stats.lastSaved = (opts.name or "?") .. " sized at " .. date("%H:%M:%S")
    end
    -- One wheel notch with Ctrl held: a tenth bigger or smaller.
    -- (0.35.1018) Ctrl + wheel, as the note says (in Flow Edit Mode a plain wheel did it before).
    function h:Resize(delta)
        if ns.MoveKeyFor(opts) and ns.WheelSizes(ns.MoveKeyDown()) then self:ScaleBy(delta) end
    end
    -- Resize keeping the centre still on the screen.
    function h:ScaleBy(delta)
        if locked() then return end
        if opts.wheel and opts.wheel(delta) then self:Label() return end
        self:ScaleTo(target:GetScale() + (delta > 0 and ns.SCALE_STEP or -ns.SCALE_STEP))
    end
    -- (26.52.75) To one size, its centre still on the screen: the wheel's notch, and a size picked in a menu (a plain
    -- frame's in a fight too). -> true when it changed
    function h:ScaleTo(size)
        if InCombatLockdown() and target.IsProtected and target:IsProtected() then return false end
        local old = target:GetScale()
        local new = ns.ClampScale(size)
        if new == old then return false end
        local x, y = target:GetCenter()
        target:SetScale(new)
        for _, f in ipairs(opts.also and opts.also() or {}) do f:SetScale(new) end
        if x then
            target:ClearAllPoints()
            target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * old / new, y * old / new)
        end
        self:Save()
        self:Label()
        return true
    end

    if opts.corner then
        local g = CreateFrame("Frame", nil, h)
        h.grip = g
        g:SetSize(ns.GRIP, ns.GRIP)
        g:SetPoint("BOTTOMRIGHT", 0, 0)
        g:EnableMouse(true)
        for i = 1, 2 do
            local t = g:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(o[1], o[2], o[3], 1)
            t:SetPoint("BOTTOMRIGHT", 0, 0)
            t:SetSize(i == 1 and ns.GRIP or 4, i == 1 and 4 or ns.GRIP)
        end
        g:SetAlpha(0.5)
        g:SetScript("OnEnter", function(self) self:SetAlpha(1); h:GetScript("OnEnter")(h) end)
        g:SetScript("OnLeave", function(self) self:SetAlpha(0.5); h:GetScript("OnLeave")(h) end)
        g:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" then return end
            if opts.pane and ns.FlowEditing() and ns.editPanes then pcall(ns.editPanes.Select, opts.pane, opts.paneAt) end
            h:BeginSize()
        end)
        g:SetScript("OnMouseUp", function(_, button)
            if button == "RightButton" and opts.menu then h:OpenMenu() else h:EndSize() end
        end)
    end

    h:Paint(false)
    function h:Tip()
        ns.Tip(self, "ANCHOR_TOP")
        -- (0.35.617) A Flow button's own tooltip, full, under the handle too: "if they hold control, we're
        -- in that mode to move, but the user can also hover over all of the things that are being
        -- suggested and understand what they are." Then one line for the moving.
        if opts.tip then
            pcall(opts.tip, GameTooltip)
            GameTooltip:AddLine("Drag: move it · mouse wheel: resize it", 0.6, 0.6, 0.6)
            if opts.pair then GameTooltip:AddLine(ns.PullTip(opts.pair.docked()), 0.6, 0.6, 0.6) end
            if opts.spawn and opts.spawn.ready() then GameTooltip:AddLine(ns.SPAWN_TIP, 0.6, 0.6, 0.6) end
        elseif opts.title then
            GameTooltip:AddLine(opts.title, 1, 1, 1)
            local about = opts.about and opts.about()
            if about then GameTooltip:AddLine(about, 1, 1, 1, true) end
            GameTooltip:AddLine("Drag: move it · Ctrl + wheel: resize it", 0.7, 0.7, 0.7)
            if self.grip and self.grip:IsShown() then GameTooltip:AddLine(opts.corner.tip, 0.7, 0.7, 0.7) end
            if opts.pane then GameTooltip:AddLine("Click: its choices" .. (opts.menu and " · right-click: its menu" or ""), 0.7, 0.7, 0.7) end
        else
            GameTooltip:AddLine("Move or resize " .. (opts.name or "this button"), 1, 1, 1)
            GameTooltip:AddLine("Ctrl: drag to move, mouse wheel to resize.", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Let go of the key to use it again.", 0.7, 0.7, 0.7)
        end
        if self.sizing then GameTooltip:AddLine(self.says or opts.corner.tip, 1, 0.82, 0)
        elseif self.says then GameTooltip:AddLine(self.says .. (self.says == ns.ties.FREE and ": it stays where you let go" or ": let go"), 1, 0.82, 0)
        elseif opts.tie then for _, line in ipairs(ns.ties.Tip(self)) do GameTooltip:AddLine(line, 1, 0.82, 0) end end
        GameTooltip:Show()
    end
    h:SetScript("OnEnter", function(self)
        hovering = self; paintLit()   -- (0.35.608)
        self:Paint(true)
        ns.SetFlowCursor(self, "UI_MOVE_CURSOR")   -- (0.35.621: put back by Core.lua whenever the mouse is off it)
        self:Tip()
    end)
    h:SetScript("OnLeave", function(self)
        if hovering == self then hovering = nil end
        paintLit()
        self:Paint(false)
        ns.ResetFlowCursor(self)
        GameTooltip:Hide()
    end)
    -- (Unreleased) "I would like everything to move when you do that. The only time the secondary element
    -- ... would be if you had to hold control and right-click to drag the secondary item away from the
    -- primary element." opts.pair (the self button): { docked = fn, dock = fn(on) }. A right-press on it
    -- undocks it at once, under the mouse, and moves it alone; let go without moving and it's docked again.
    function h:Pull()
        local pair = opts.pair
        if not pair or locked() or not ns.MoveKeyFor(opts) then return false end
        local wasDocked = pair.docked() and true or false
        local x, y = target:GetCenter()
        local e = target:GetEffectiveScale() or 1
        if wasDocked then
            if not pair.dock(false) then return false end
            -- (Undocked it goes to its own spot: put it back under the mouse first, so it moves from there.)
            if x then
                local e2 = target:GetEffectiveScale() or 1
                target:ClearAllPoints()
                target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * e / e2, y * e / e2)
            end
        end
        local cx, cy = GetCursorPosition()
        self.pull = { wasDocked = wasDocked, x = cx, y = cy }
        self:BeginDrag()
        return true
    end
    -- The right button up: moved, it stays where you let go (undocked); not moved, it's docked again.
    function h:PullDone()
        local p = self.pull
        if locked() then self.pull = nil return end   -- (0.35.716)
        if not p then return end
        self.pull = nil
        local cx, cy = GetCursorPosition()
        local s = UIParent:GetEffectiveScale() or 1
        if ns.PulledFar((cx - p.x) / s, (cy - p.y) / s) then
            self:Finish()
            return
        end
        if self.moving then
            self.moving = false
            stats.dragging = nil; paintLit()
            target:StopMovingOrSizing()
            if ns.guides then pcall(ns.guides.Drop, target) end   -- (only to put the lines away)
            if ns.screenChange then ns.screenChange.AfterDrag(target) end   -- (0.35.716: the game keeps no copy of its place)
        end
        -- (0.35.858) In edit mode a right-click is the button's menu (its jobs): docked, it docks again first;
        -- apart, it stays apart (Where they go docks it).
        if opts.menu and opts.edit and ns.ButtonsEditing() then
            if p.wasDocked then opts.pair.dock(true) end
            self:OpenMenu()
            return
        end
        opts.pair.dock(true)
    end
    -- (0.35.858) opts.menu: the button's own right-click menu, for a right-click on its handle in edit mode.
    function h:OpenMenu()
        if not opts.menu or locked() then return false end
        local ok = pcall(opts.menu)
        return ok
    end
    -- (Unreleased) "Ctrl + right-click drag turns on the buff button." opts.spawn (Flow's button): a
    -- right-press while the self button is off waits; once the mouse has moved past ns.PULL_START the
    -- self button is turned on, under the mouse, and this drag moves it. Let go first: nothing happens.
    function h:SpawnWatch(_, _)
        local p = self.spawnPress
        if not p or locked() or not ns.MouseHeld("RightButton") then
            self.spawnPress = nil
            ns.perf.SetOnUpdate(self, nil)
            return
        end
        local cx, cy = ns.CursorAt()
        local s = UIParent:GetEffectiveScale() or 1
        if not ns.PulledFar((cx - p.x) / s, (cy - p.y) / s) then return end
        self.spawnPress, self.menuPress = nil, nil
        ns.perf.SetOnUpdate(self, nil)
        local other = opts.spawn.out()
        if other and other:BeginDrag() then self.via = other end
    end
    h:SetScript("OnMouseDown", function(self, button)
        -- (0.35.1020) In Flow Edit Mode a click on an element selects it: the options window shows its options.
        if button == "LeftButton" and opts.pane and ns.FlowEditing() and ns.editPanes then pcall(ns.editPanes.Select, opts.pane, opts.paneAt) end
        if button == "RightButton" and opts.pair then self:Pull() return end
        if button == "RightButton" and opts.spawn and opts.spawn.ready() then
            if locked() or not ns.MoveKeyFor(opts) then return end
            local cx, cy = ns.CursorAt()
            self.spawnPress = { x = cx, y = cy }
            self.menuPress = opts.menu ~= nil or nil   -- (0.35.858: let go before it's a drag: the menu)
            ns.perf.SetOnUpdate(self, self.SpawnWatch)
            return
        end
        -- (0.35.858) A right-press with a menu waits for the right button up: the menu, not a drag.
        if button == "RightButton" and opts.menu then self.menuPress = true return end
        -- Docked: a drag on the self button moves Flow's button, which it hangs from.
        local via = opts.dragVia and opts.dragVia()
        if via and via ~= self then
            if via:BeginDrag() then self.via = via end
            return
        end
        if opts.fixed and opts.fixed() then return end
        self:BeginDrag()
    end)
    h:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" and self.pull then self:PullDone() return end
        if self.spawnPress then self.spawnPress = nil; ns.perf.SetOnUpdate(self, nil) end
        if button == "RightButton" and self.menuPress then self.menuPress = nil; self:OpenMenu() return end
        local via = self.via
        if via then self.via = nil; via:Finish() return end
        self:Finish()
    end)
    h:SetScript("OnMouseWheel", function(self, delta) self:Resize(delta) end)
    h:Hide()
    target:SetMovable(true)
    target:SetClampedToScreen(true)
    handles[#handles + 1] = h
    if opts.tie then ns.ties.Add(h) end
    return h
end

-- Put a button back where and at the size you left it (x0, y0: the default
-- spot from the screen centre).
function ns.RestorePlace(frame, save, x0, y0)
    frame:SetScale(ns.ClampScale(save.scale or 1))
    local p = save.point
    frame:ClearAllPoints()
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else frame:SetPoint("CENTER", UIParent, "CENTER", x0 or 0, y0 or 0) end
end

-- Each handle on its own: one that fails can't keep the others from showing.
local function refreshAll()
    for _, h in ipairs(handles) do
        local ok, err = pcall(h.Refresh, h)
        if not ok then
            stats.errors = stats.errors + 1
            stats.lastError = (h.opts and h.opts.name or "?") .. ": " .. tostring(err)
        end
    end
end
-- (0.35.577: a button shown while Ctrl is down, by the Ctrl preview: its handle comes up too.)
ns.RefreshMoveHandles = refreshAll
-- (0.35.1037) A handle a self-test made, gone from the list (else it stays in it until the next reload).
function ns.DropMoveHandle(h)
    for i = #handles, 1, -1 do
        if handles[i] == h then table.remove(handles, i); ns.ties.Drop(h); h:Hide(); return true end
    end
    return false
end

-- Pure: the name of what takes the mouse (the first of the game's list, or
-- the one), for the diagnostics.
function ns.MouseFocusName(foci, focus)
    local f = (type(foci) == "table" and foci[1]) or focus
    if not f then return "nothing" end
    local ok, name = pcall(function() return f.GetName and f:GetName() end)
    local Safe = ns.api and ns.api.Safe or function() return nil end
    name = ok and Safe(name) or nil
    if type(name) == "string" then return name end
    local okP, pn = pcall(function() local p = f:GetParent(); return p and p:GetName() end)
    pn = okP and Safe(pn) or nil
    return type(pn) == "string" and ("a child of " .. pn) or "an unnamed frame"
end
-- Ctrl just went down: over one of the buttons, what's under the mouse?
-- (The handle, when all is well.)
local function noteFocus()
    for _, h in ipairs(handles) do
        local t = h.target
        local okO, over = pcall(t.IsMouseOver, t)
        if okO and over and t:IsVisible() and h.opts and h.opts.name ~= "test" then
            stats.focus = string.format("Ctrl down over %s at %s: under the mouse %s (its handle %s)", h.opts.name, date("%H:%M:%S"),
                ns.MouseFocusName(ns.UnderMouse()), h:IsShown() and "showing" or "not showing")
            return
        end
    end
end

local ctrlWas = false
local function ctrlChanged()
    local down = ns.MoveKeyDown()
    if down == ctrlWas then return false end
    ctrlWas = down
    refreshAll()
    if down then pcall(noteFocus) end
    return true
end
ns:On("MODIFIER_STATE_CHANGED", function()
    stats.events = stats.events + 1
    ctrlChanged()
end)
-- Flow looks for itself too, ten times a second: the handles show even when
-- the game doesn't say a key changed (0.35.315).
do
    local poll = CreateFrame("Frame")
    ns.perf.SetOnUpdate(poll, function()
        if ctrlChanged() then stats.polled = stats.polled + 1 end
    end, 0.1)
end
-- Every drag finished where it is, and the handles put away: at a fight's start (the last moment a
-- secure button may still move) and when edit mode ends (0.35.858). atFight: no drop-to-turn-off then.
-- editOnly: only the buttons' handles (edit mode's), the others left to Ctrl.
function ns.FinishMoves(atFight, editOnly)
    for _, h in ipairs(handles) do
        if not editOnly or (h.opts and h.opts.edit) then
            h.pull = nil
            if h.via then h.via:Finish(atFight) end
            h:EndSize()
            h:Finish(atFight); h.moving = false; h.via = nil
            h.spawnPress, h.menuPress = nil, nil; ns.perf.SetOnUpdate(h, nil)
            h:Hide()
        end
    end
    stats.dragging = nil
    paintLit()
end
ns:On("PLAYER_REGEN_DISABLED", function() ns.FinishMoves(true) end)

-- The diagnostics' "moving buttons" lines.
function ns.MoveLines()
    local out = { string.format("moving buttons (Ctrl): Ctrl now %s; changes the game told Flow about %d, only Flow's own look caught %d; "
        .. "handles shown %d, drags %d, saved %d; errors %d", ns.MoveKeyDown() and "down" or "up", stats.events, stats.polled,
        stats.shown, stats.drags, stats.saved, stats.errors) }
    for _, h in ipairs(handles) do
        local name = h.opts and h.opts.name or "?"
        if name ~= "test" then
            local t = h.target
            out[#out + 1] = string.format("  %s: on screen %s, handle %s, can't be dragged itself %s, drags move %s",
                name, tostring(t:IsVisible()), h:IsShown() and "showing" or "hidden",
                tostring((h.opts.fixed and h.opts.fixed()) and true or false),
                (h.opts.dragVia and h.opts.dragVia()) and "Flow's button (docked)" or "itself")
        end
    end
    for _, k in ipairs({ "lastShown", "lastDrag", "lastSaved", "focus", "lastError" }) do
        if stats[k] then out[#out + 1] = "  " .. k .. ": " .. tostring(stats[k]) end
    end
    return out
end

