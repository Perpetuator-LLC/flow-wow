-- How Flow's windows stack (0.35.817). One rule for every Flow window, so one window
-- is always wholly above or wholly under another.
--
-- The report: Flow Dungeon Map, Flow Quest Log and Flow Quest Line open together, and
-- their parts were shuffled: Flow Quest Line's title bar inside Flow Quest Log's rows,
-- the dungeon's picture through Flow Quest Log's table. "I don't care which of these
-- windows is on top. If one's on top of the other, all of its elements should be on
-- top of the other."
--
-- Why it happened: the game draws frames of one strata by frame level. Every Flow
-- window was made at the same level (the one under UIParent), so each window's
-- background sat at that level and its rows a level or two up: one window's rows
-- landed above the other's background, and its background above the other's rows.
-- No window was ever raised.
--
-- The rule (W.Register; ns.theme:TitleBar does it for every window that has one):
--   * every Flow window you open lives in one strata, W.STRATA. Flow's on-screen
--     pieces that sit under the game's own windows on purpose (Flow Tracker, MEDIUM,
--     0.35.163) and full-screen overlays (Flow Edit Mode) keep theirs, and stack among
--     their own kind the same way. MEDIUM is kept only for the windows W.UNDER names:
--     it's also what a window has when it set no strata at all;
--   * SetToplevel(true), and raised when shown, clicked (anywhere on it, its rows
--     too) or dragged;
--   * raised means: the whole window (every child in its strata) goes above the top
--     child of every other shown window in that strata. Children keep their level
--     relative to their window, so nothing of one window lands between the parts
--     of another;
--   * a window opened or refreshed by a click in another window (Flow Quest Line from
--     Flow Quest Log) comes up above the one it came from: the click raises the window
--     clicked first, then the one it opens.
-- Never Blizzard's frames: only windows Flow made and registered. A window that is
-- protected (has a secure child) is not moved in a fight.

local _, ns = ...

local W = { list = {}, known = {}, clickAt = -10, asked = setmetatable({}, { __mode = "k" }) }
ns.windows = W

W.STRATA = "DIALOG"
W.BASE = 20        -- the lowest level a Flow window is put at when they're packed
W.GAP = 2          -- levels between one window's top child and the next window
W.CEILING = 8000   -- past this, the windows are packed down again (the game stops near 10000)
W.CLICK_SECS = 0.5 -- a window shown again this soon after a click was opened by it
-- Stratas a window keeps (not moved to W.STRATA): under the game's windows on purpose,
-- or above everything on purpose.
W.KEEP = { BACKGROUND = true, LOW = true, MEDIUM = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
-- MEDIUM is also what a frame has when nobody set its strata, and the game can't say which it was. So
-- MEDIUM is kept only for the windows named here, the ones under the game's windows on purpose; any
-- other window found at MEDIUM never chose it and goes to W.STRATA with the rest. (Review of pull
-- request 74: Flow Dungeon Quests set no strata, was "kept" at MEDIUM, and so lay under Flow Dungeon
-- Map at DIALOG where no click could raise it. Flow Buttons and Flow Feedback were in the same state.)
-- A new on-screen piece that belongs under the game's windows: its name here, or
-- ns.windows.Register(f, { strata = "MEDIUM" }) before its title bar.
W.UNDER = {
    FlowTracker = true,     -- Flow Tracker: on screen all the time, under the game's windows (0.35.163)
    FlowBossFight = true,   -- Flow Boss Drops: look only, up by itself in a boss fight; never over a window you opened
    FlowInsideView = true,  -- what the arrow is in a dungeon: on screen all the time (Nav/InsideView.lua, 26.53.33)
}

local function strataOf(f) return f.GetFrameStrata and f:GetFrameStrata() or nil end

-- The lowest and highest frame level of a window and every child of it that is drawn
-- in the window's strata (a child moved to another strata, a TOOLTIP-strata code box,
-- doesn't stack with the window and isn't counted). -> lo, hi
function W.Range(f, strata, lo, hi)
    strata = strata or strataOf(f)
    local l = f:GetFrameLevel() or 0
    if strataOf(f) == strata then
        if not lo or l < lo then lo = l end
        if not hi or l > hi then hi = l end
    end
    local kids = { f:GetChildren() }
    for i = 1, #kids do lo, hi = W.Range(kids[i], strata, lo, hi) end
    return lo or l, hi or l
end

-- True when every part of window a is drawn above every part of window b (both shown
-- or not: it's about their levels). Different stratas: the higher strata is above.
W.ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
            FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function W.Above(a, b)
    local sa, sb = strataOf(a), strataOf(b)
    if sa ~= sb then return (W.ORDER[sa] or 0) > (W.ORDER[sb] or 0) end
    local alo = W.Range(a, sa)
    local _, bhi = W.Range(b, sb)
    return alo > bhi
end

-- Every child's level, as an offset from the window's, before the window moves.
local function offsets(f, strata, base, out)
    for _, c in ipairs({ f:GetChildren() }) do
        if strataOf(c) == strata then out[c] = (c:GetFrameLevel() or 0) - base end
        offsets(c, strata, base, out)
    end
    return out
end

-- Puts a window's own level at `level` and keeps every child where it was relative to
-- it. (The game moves children with their parent; a child it didn't move, one with a
-- fixed level, is moved here, so the window comes up whole either way.)
function W.SetBase(f, level)
    local old = f:GetFrameLevel() or 0
    if old == level then return end
    local strata = strataOf(f)
    local offs = offsets(f, strata, old, {})
    f:SetFrameLevel(level)
    local fight = InCombatLockdown()
    for c, off in pairs(offs) do
        local want = math.max(0, level + off)
        if c:GetFrameLevel() ~= want and not (fight and c:IsProtected()) then c:SetFrameLevel(want) end
    end
end

local function canMove(f)
    return not (InCombatLockdown() and f.IsProtected and f:IsProtected())
end

-- Every shown Flow window in a strata, lowest first.
function W.Shown(strata, except)
    local out = {}
    for _, f in ipairs(W.list) do
        if f ~= except and f:IsShown() and strataOf(f) == strata then out[#out + 1] = f end
    end
    table.sort(out, function(a, b) return (a:GetFrameLevel() or 0) < (b:GetFrameLevel() or 0) end)
    return out
end

-- Puts the shown windows of a strata back near W.BASE, in the order they're in, with
-- `top` last: levels only ever climb as windows are raised, and the game stops near 10000.
function W.Pack(strata, top)
    local order = W.Shown(strata, top)
    if top then order[#order + 1] = top end
    local at = W.BASE
    for _, f in ipairs(order) do
        if canMove(f) then
            local lo = W.Range(f, strata)
            W.SetBase(f, (f:GetFrameLevel() or 0) + (at - lo))
        end
        local _, hi = W.Range(f, strata)
        at = hi + W.GAP
    end
end

-- Brings a Flow window up, whole, above every other shown Flow window in its strata.
-- -> true when it's on top
function W.Raise(f)
    if not (f and W.known[f]) then return false end
    if not canMove(f) then return false end
    W.LiftBar(f)   -- (its own title bar and close X above its contents first)
    local strata = strataOf(f)
    local top
    for _, o in ipairs(W.Shown(strata, f)) do
        local _, hi = W.Range(o, strata)
        if not top or hi > top then top = hi end
    end
    if not top then return true end   -- (alone in its strata)
    local lo, hi = W.Range(f, strata)
    if lo > top then return true end  -- (on top already: nothing moves)
    local delta = top + W.GAP - lo
    if hi + delta > W.CEILING then W.Pack(strata, f); return true end
    W.SetBase(f, (f:GetFrameLevel() or 0) + delta)
    return true
end

-- The Flow window a frame belongs to (the frame itself, or the window it's part of).
function W.WindowOf(frame)
    local n = 0
    while frame and n < 50 do
        if W.known[frame] then return frame end
        frame = frame.GetParent and frame:GetParent() or nil
        n = n + 1
    end
    return nil
end

-- The frames under the mouse (the game's own answer; nothing of ours is guessed).
local function mouseFrames()
    if GetMouseFoci then
        local ok, foci = pcall(GetMouseFoci)
        if ok and type(foci) == "table" then return foci end
    elseif GetMouseFocus then
        local ok, one = pcall(GetMouseFocus)
        if ok and one then return { one } end
    end
    return {}
end
function W.UnderMouse(frames)
    for _, fr in ipairs(frames or mouseFrames()) do
        local win = W.WindowOf(fr)
        if win then return win end
    end
    return nil
end

-- A mouse button went down: the Flow window under it comes up (its rows count: a
-- click on a row of Flow Quest Log raises Flow Quest Log), before the click opens
-- anything from it. W.clickedWin: the window the click is in, for what it opens.
function W.OnMouseDown(frames)   -- (frames: the tests pass their own)
    W.clickAt = GetTime()
    local win = W.UnderMouse(frames)
    W.clickedWin = win
    if win then W.Raise(win) end
    return win
end
function W.ClickedNow() return GetTime() - (W.clickAt or -10) <= W.CLICK_SECS end

-------------------------------------------------------------------------------
-- Refilled by a click (0.35.823)
-------------------------------------------------------------------------------
-- "The player clicks the log (it comes forward), then clicks another quest in it. Flow Quest
-- Line updates its contents but stays behind the log." A window shown again or refilled by a
-- click comes to the front as if it were opened, and is raised once more a frame later: the
-- game raises a toplevel window it was clicked in as the click ends, which could otherwise
-- cover what that click opened. Every Flow window's open function calls Show(), so the hook
-- on Show() catches them all; one that refills without it calls W.Refilled(f).
W.later = {}
function W.Flush()
    local q = W.later
    W.later = {}
    W.flushing = nil
    for _, f in ipairs(q) do if f:IsShown() then W.Raise(f) end end
end
local function raiseLater(f)
    for _, q in ipairs(W.later) do if q == f then return end end
    W.later[#W.later + 1] = f
    if not W.flushing and C_Timer and C_Timer.After then
        W.flushing = true
        C_Timer.After(0, W.Flush)
    end
end

-- The window a window was opened from (closing that one closes it too).
W.opener = setmetatable({}, { __mode = "k" })
function W.OpenerOf(f) return W.opener[f] end

-- f was shown again or refilled. from: the window it was opened from (default: the one the
-- click is in, or the one under the mouse). -> true when it was raised
function W.Refilled(f, from)
    if not (f and W.known[f]) then return false end
    if from == nil then
        from = (W.ClickedNow() and W.clickedWin) or W.UnderMouse()
    end
    if from and from ~= f and W.known[from] and W.opener[from] ~= f then W.opener[f] = from end
    W.Raise(f)
    raiseLater(f)
    return true
end

-- Shown again while open: a click did it (the game's mouse-down came just now), or, on a
-- client without that event, the mouse is over another Flow window as it's shown.
function W.ShownAgain(f)
    if W.ClickedNow() then return W.Refilled(f) end
    if not W.mouseEvent then
        local from = W.UnderMouse()
        if from and from ~= f then return W.Refilled(f, from) end
    end
    return false
end

-- A window closed: the windows opened from it close with it (Flow Quest Line with Flow
-- Quest Log). Only when it was closed itself, not when the whole interface is hidden (Alt+Z:
-- it's still "shown" then, and comes back with them).
function W.Closed(f)
    if f:IsShown() then return end
    W.opener[f] = nil
    for _, c in ipairs(W.list) do
        if W.opener[c] == f then
            W.opener[c] = nil
            if c:IsShown() and canMove(c) then c:Hide() end
        end
    end
end

-------------------------------------------------------------------------------
-- The title bar's controls above the window's own contents (0.35.823)
-------------------------------------------------------------------------------
-- "Flow Quest Line's own close X is underneath, so it can't be closed." A window's close X
-- and the other buttons on its title bar are made after the title bar, and its rows after
-- them, all one level above the window, so a row or picture reaching up could lie over the X.
-- Every time a window comes up, its title bar goes above everything else in it and what lies
-- on the bar above that.
W.BAR_SLACK = 10   -- how far above the bar (screen units) a control may stick out (the X sits 2 up)

-- The window's direct children that lie on its title bar (their middle in the bar's strip),
-- the bar itself apart. -> bar, { controls on it }, { the rest }
function W.BarParts(f)
    local top = f.GetTop and f:GetTop()
    local barH = (ns.theme and ns.theme.TITLE_H) or 24
    local bar, on, rest = nil, {}, {}
    for _, c in ipairs({ f:GetChildren() }) do
        if c.flowTitleBar and not bar then
            bar = c
        else
            local ct, cb = c:GetTop(), c:GetBottom()
            local mid = ct and cb and (ct + cb) / 2
            if top and mid and mid >= top - barH and mid <= top + W.BAR_SLACK and c:IsShown() then
                on[#on + 1] = c
            else
                rest[#rest + 1] = c
            end
        end
    end
    return bar, on, rest
end

-- Moves c (and what's in it) up so its lowest part is above level `above`. -> its top level
local function lift(c, strata, above)
    local lo = W.Range(c, strata)
    if lo <= above and canMove(c) then W.SetBase(c, (c:GetFrameLevel() or 0) + (above + 1 - lo)) end
    local _, hi = W.Range(c, strata)
    return hi
end
function W.LiftBar(f)
    local bar, on, rest = W.BarParts(f)
    if not bar and #on == 0 then return nil end
    local strata = strataOf(f)
    local top = f:GetFrameLevel() or 0
    for _, c in ipairs(rest) do
        local _, hi = W.Range(c, strata)
        if hi > top then top = hi end
    end
    if bar then top = lift(bar, strata, top) end
    for _, c in ipairs(on) do lift(c, strata, top) end
    return top
end

-- The strata a window lives in: the one asked for, else its own when W.KEEP keeps it
-- (under the game's windows, or a full-screen overlay), else W.STRATA. MEDIUM, which is also "never
-- set", is kept only for a window named in W.UNDER. name: the window's. Pure.
function W.StrataFor(own, asked, name)
    if asked then return asked end
    if own == "MEDIUM" then return (name and W.UNDER[name]) and own or W.STRATA end
    if own and W.KEEP[own] then return own end
    return W.STRATA
end

local function shown(f)
    W.Raise(f)
    local name = f.GetName and f:GetName()
    if name then ns.pauses.Opened(name); ns.startUp.Opened(name) end
end
local function pressed(f)
    W.clickAt, W.clickedWin = GetTime(), f
    W.Raise(f)
end
W.HOOKED = { OnShow = shown, OnMouseDown = pressed, OnDragStart = shown, OnHide = W.Closed }

-- Makes a frame one of Flow's windows (see the rule at the top). opts.strata: the
-- strata it lives in (W.STRATA unless its own is one W.KEEP keeps).
function W.Register(f, opts)
    if not f or W.known[f] then return f end
    opts = opts or {}
    local s = W.StrataFor(strataOf(f), opts.strata, f.GetName and f:GetName() or nil)
    if opts.strata then W.asked[f] = opts.strata end
    if s and strataOf(f) ~= s and canMove(f) then f:SetFrameStrata(s) end
    if f.SetToplevel then f:SetToplevel(true) end
    W.known[f] = true
    W.list[#W.list + 1] = f
    -- Raised when shown, clicked (and below, a click on any of its rows) or dragged; the
    -- windows opened from it close with it. Most windows set their own OnShow or
    -- OnDragStart after their title bar made them a window (ns:MakeMovable does): that
    -- would drop the hook, so it's put back after.
    -- (0.35.912) Hooking OnMouseDown turns the mouse on: a window made look only (Flow Boss Drops,
    -- EnableMouse(false), clicks go through to the game) took clicks again. It keeps its choice.
    local lookOnly = f.IsMouseEnabled and not f:IsMouseEnabled()
    for name, fn in pairs(W.HOOKED) do f:HookScript(name, fn) end
    if lookOnly then f:EnableMouse(false) end
    hooksecurefunc(f, "SetScript", function(self, name)
        if W.HOOKED[name] then self:HookScript(name, W.HOOKED[name]) end
    end)
    -- Shown again while it's open, by a click somewhere (Flow Quest Log's row showing
    -- another quest in Flow Quest Line): it comes up too.
    hooksecurefunc(f, "Show", W.ShownAgain)
    if f:IsShown() then W.Raise(f) end
    return f
end

-- For the tests: a window they made is forgotten again.
function W.Forget(f)
    if not W.known[f] then return end
    W.known[f] = nil
    for i = #W.list, 1, -1 do if W.list[i] == f then table.remove(W.list, i) end end
end

-- ns.theme:TitleBar(parent) registers the parent when it's a window of its own
-- (made on UIParent): a bar on a game window or inside another frame isn't one.
function W.FromTitleBar(parent)
    if parent and parent.GetParent and parent:GetParent() == UIParent then W.Register(parent) end
end

do
    local ev = CreateFrame("Frame")
    W.mouseEvent = pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_DOWN")
    pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_UP")
    ev:SetScript("OnEvent", function(_, event)
        if event == "GLOBAL_MOUSE_DOWN" then W.OnMouseDown() else W.clickAt = GetTime() end
    end)
end
