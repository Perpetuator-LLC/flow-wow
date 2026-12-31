-------------------------------------------------------------------------------
-- Flow - TextFit.lua
-- (26.52.1) A button's words stay inside the button, on every Flow window.
--
-- "The situation select button text goes past the boundaries of the button": Flow Buttons' View picker
-- read "Travel Form, out of a fight (now)" on a 170 px button; the game's button template draws its words
-- centred and unclipped, so they ran out of both ends, over the "View" beside it. Every Flow window made
-- the same way could do it (a long spell, zone or item name on a fixed-width button).
--
-- One rule, for every button with words in a Flow window:
--   it fits             -> as it is
--   a step smaller fits -> the words a step smaller (at most two steps: F.SCALES)
--   neither             -> the smallest step, cut with "..." by the game, and the whole words on hover
-- The shared maker (ns.theme.PanelButton) watches its buttons from the start; every other button with words
-- in a Flow window (Modules/Windows.lua) is watched when its window is shown. Watched: fitted again whenever
-- its words or its size change. A button that places its own words (two points) or a secure one is left be.
--
-- And it looks: a button's words past its edges, or a label running into a button beside it, goes on Flow
-- Problems once a window ("overlap"), so the next one is caught without a screenshot. So does a link past its
-- window's edge or over the next link (F.CheckLinks, 26.52.22: the step card's).
-------------------------------------------------------------------------------

local _, ns = ...
local F = {}
ns.textFit = F

F.SCALES = { 1, 0.92, 0.85 }   -- the steps tried, largest first
F.PAD = 6                      -- room kept inside each side of a button (the template's border)
F.SLACK = 2                    -- pixels of overlap not worth a note (rounding, a glyph's tail)
F.NEAR = 2                     -- (26.52.35) words closer to a button's edge than this nearly touch it
F.DEPTH = 6                    -- how deep into a window the sweep looks for buttons
F.MAX = 400                    -- buttons checked in one sweep at most (a long list's rows)
F.swept = 0

-- Pure: words textW wide on a button with room px for them. -> the scale to draw them at, and whether
-- they still don't fit at the smallest (cut with "..."). Unknown sizes: as they are.
function F.Plan(textW, room, scales)
    scales = scales or F.SCALES
    if type(textW) ~= "number" or type(room) ~= "number" or room <= 0 or textW <= room then return 1, false end
    for _, s in ipairs(scales) do
        if textW * s <= room then return s, false end
    end
    return scales[#scales], true
end

-- Pure: how far two boxes ({ l, r, b, t }, screen units) run into each other side by side: the pixels of
-- width they share, when they share at least half the shorter one's height (on one row). 0: apart.
function F.Overlap(a, b)
    if not (a and b) then return 0 end
    for _, v in ipairs({ a.l, a.r, a.b, a.t, b.l, b.r, b.b, b.t }) do if type(v) ~= "number" then return 0 end end
    local short = math.min(a.t - a.b, b.t - b.b)
    if short <= 0 or math.min(a.t, b.t) - math.max(a.b, b.b) < short / 2 then return 0 end
    local w = math.min(a.r, b.r) - math.max(a.l, b.l)
    return w > 0 and w or 0
end

-- Pure: where the words of a label stand inside its box: a label as wide as its window with a few words at
-- its left only covers those. box { l, r, b, t }, textW the words' width, justify "LEFT" / "CENTER" / "RIGHT".
function F.WordsBox(box, textW, justify)
    if not box or type(textW) ~= "number" then return box end
    local w = math.min(textW, box.r - box.l)
    local l = box.l
    if justify == "RIGHT" then l = box.r - w elseif justify == "CENTER" then l = (box.l + box.r - w) / 2 end
    return { l = l, r = l + w, b = box.b, t = box.t }
end

local function boxOf(r)
    if not (r and r.GetLeft) then return nil end
    local l, rr, b, t = r:GetLeft(), r:GetRight(), r:GetBottom(), r:GetTop()
    if not (l and rr and b and t) then return nil end
    return { l = l, r = rr, b = b, t = t }
end
local function setScale(fs, s)
    if fs.SetTextScale then pcall(fs.SetTextScale, fs, s) end
end
-- The words' whole width at full size; nil while the game doesn't know it yet. For a card sized to its words too (F.FullWidth).
local function fullWidth(fs)
    if fs.GetUnboundedStringWidth then
        local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
        if ok and type(w) == "number" and w > 0 then return w end
    end
    local ok, w = pcall(fs.GetStringWidth, fs)
    return ok and type(w) == "number" and w or nil
end
F.FullWidth = fullWidth
-- The words placed the template's way (one point, centred). A button that placed its own (two points: cut at
-- its edges already, as AuctionHub's bar does) is left to it.
local function fitsOurWay(b)
    local fs = b and b.GetFontString and b:GetFontString()
    if not fs then return nil end
    if fs.GetNumPoints and fs:GetNumPoints() > 1 then return nil end
    return fs
end

F.buttons = setmetatable({}, { __mode = "k" })   -- every button watched

-- Undoes a fit: full size, no width of its own. Done the moment the words change, so code that sizes a button
-- to its words (Flow Quest Line's Add, KeepSets' Build) measures them whole.
function F.Unfit(b)
    local st = b and b.flowFit
    local fs = b and b.GetFontString and b:GetFontString()
    if not (st and fs) then return end
    if st.scale and st.scale ~= 1 then setScale(fs, 1) end
    if st.cut then fs:SetWidth(0) end
    st.scale, st.cut = 1, false
end

-- Fits button b's words to it (see the top). -> the scale used and whether they were cut.
function F.Fit(b)
    local fs = fitsOurWay(b)
    if not fs then return nil end
    if b.IsProtected and b:IsProtected() and InCombatLockdown() then return nil end
    local st = b.flowFit or {}
    b.flowFit = st
    F.Unfit(b)
    local text = fs:GetText()
    st.full = text
    local room = (b:GetWidth() or 0) - 2 * F.PAD
    -- (No words, a button not sized yet, words on purpose on two lines: left as they are.)
    if type(text) ~= "string" or text == "" or room <= 0 or text:find("\n", 1, true) then return 1, false end
    local s, cut = F.Plan(fullWidth(fs), room)
    if fs.SetTextScale == nil and s ~= 1 then s, cut = 1, true end   -- (a client that can't scale words: cut them)
    if s ~= 1 then setScale(fs, s) end
    if cut then
        -- The game cuts words wider than their own width with "...".
        fs:SetWordWrap(false)
        fs:SetWidth(room)
    end
    st.scale, st.cut = s, cut
    return s, cut
end

-- Fitted on the next frame, once however often its words change in this one.
local pending, flushing = {}, false
local function flush()
    flushing = false
    local list = pending
    pending = {}
    for b in pairs(list) do pcall(F.Fit, b) end
end
function F.Soon(b)
    pending[b] = true
    if flushing then return end
    if C_Timer and C_Timer.After then
        flushing = true
        C_Timer.After(0, flush)
    else
        flush()
    end
end

-- Hovering a button whose words were cut shows them whole: under the button's own tip when it has one.
local function enter(b)
    local st = b.flowFit
    if not (st and st.cut and type(st.full) == "string") then return end
    if GameTooltip:GetOwner() == b and GameTooltip:IsShown() then
        GameTooltip:AddLine(st.full, 1, 1, 1, true)
    else
        ns.Tip(b, "ANCHOR_TOP")
        GameTooltip:SetText(st.full, 1, 1, 1, 1, true)
        st.ownTip = true
    end
    GameTooltip:Show()
end
local function leave(b)
    local st = b.flowFit
    if st and st.ownTip then
        st.ownTip = nil
        if GameTooltip:GetOwner() == b then GameTooltip:Hide() end
    end
end
local function changed(b)
    pcall(F.Unfit, b)
    F.Soon(b)
end
F.Enter = enter   -- (for the tests)
local HOOKS = { OnEnter = enter, OnLeave = leave, OnSizeChanged = F.Soon }

-- Button b is fitted now and again whenever its words or size change. Once a button. -> b
function F.Watch(b)
    if not fitsOurWay(b) then return b end
    if b.IsForbidden and b:IsForbidden() then return b end
    if b.flowFitWatched then return b end
    if b.IsProtected and b:IsProtected() then return b end   -- (a secure button is never touched)
    b.flowFitWatched = true
    F.buttons[b] = true
    hooksecurefunc(b, "SetText", changed)
    if b.SetFormattedText then hooksecurefunc(b, "SetFormattedText", changed) end
    b:HookScript("OnSizeChanged", F.Soon)
    b:HookScript("OnEnter", enter)
    b:HookScript("OnLeave", leave)
    -- Most buttons get their own tip after they're made (ns.TipOnHover sets OnEnter): the hooks go back on.
    hooksecurefunc(b, "SetScript", function(self, name)
        if HOOKS[name] then self:HookScript(name, HOOKS[name]) end
    end)
    pcall(F.Fit, b)
    return b
end

-------------------------------------------------------------------------------
-- Every Flow window: its buttons watched, and anything running out of its place noted
-------------------------------------------------------------------------------
local function titleOf(win)
    for _, c in ipairs({ win:GetChildren() }) do
        if c.flowTitleBar and c.text and c.text.GetText then
            local t = c.text:GetText()
            if type(t) == "string" and t ~= "" then return t end
        end
    end
    return win.GetName and win:GetName() or "a Flow window"
end
local function note(where, text)
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "overlap", where, text) end
end
-- A label's words, where they stand.
local function wordsOf(r)
    local box = boxOf(r)
    if not box then return nil end
    local ok, w = pcall(r.GetStringWidth, r)
    return F.WordsBox(box, ok and w or nil, r.GetJustifyH and r:GetJustifyH() or "CENTER")
end
-- Pure (26.52.35): do words (box fb) come within F.NEAR of both sides of their button (box bb)? Both: they're drawn
-- in its middle; a list's row starts its words at its left edge on purpose.
function F.Near(fb, bb)
    return fb.l - bb.l < F.NEAR and bb.r - fb.r < F.NEAR
end
-- A button drawn as one (the game's button template), not a link or a row as wide as its words.
local function drawn(b) return b.Left ~= nil or (b.GetNormalTexture and b:GetNormalTexture() ~= nil) end
-- The words a button shows, and the plain labels beside it (its parent's own words), measured.
-- -> what was found: { past = n, near = n, into = n } (the window is named on Flow Problems for each kind once).
function F.Check(b, where)
    local found = { past = 0, near = 0, into = 0 }
    if not (b and b.IsVisible and b:IsVisible()) then return found end
    local fs = b.GetFontString and b:GetFontString()
    local bb = boxOf(b)
    if not (fs and bb) then return found end
    local text = fs:GetText()
    if type(text) ~= "string" or text == "" then return found end
    local fb = wordsOf(fs)
    if fb and (bb.l - fb.l > F.SLACK or fb.r - bb.r > F.SLACK) then
        found.past = 1
        note(where, "a button's words run past its edges")
    elseif fb and drawn(b) and F.Near(fb, bb) then
        -- (26.52.35) "The ladder button text almost goes off at the edges": a fitted button keeps F.PAD each side, so
        -- this only finds one that wasn't fitted, and doesn't fill the list.
        found.near = 1
        note(where, "a button's words nearly touch its edges")
    end
    local parent = b:GetParent()
    if parent and parent.GetRegions then
        for _, r in ipairs({ parent:GetRegions() }) do
            if r ~= fs and r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() then
                local words = r:GetText()
                if type(words) == "string" and words ~= "" and F.Overlap(wordsOf(r), fb or bb) > F.SLACK then
                    found.into = found.into + 1
                    note(where, "a label runs into a button beside it")
                end
            end
        end
    end
    return found
end
-- (26.52.22) "The text is running off of the background": a link (Nav.lua's uiLink) is a button that draws its
-- own words, with nothing of the game's to cut them, so F.Check never saw it.
-- Pure: how far box runs past the left or right edge of win's box.
function F.Past(box, win)
    if not (box and win) then return 0 end
    for _, v in ipairs({ box.l, box.r, win.l, win.r }) do if type(v) ~= "number" then return 0 end end
    return math.max(0, win.l - box.l, box.r - win.r)
end
-- The links straight on window win: their words, and the room kept for their longest, inside its edges and
-- clear of each other. -> { links = n, past = n, into = n }
function F.CheckLinks(win, where)
    local found = { links = 0, past = 0, into = 0 }
    local wb = win and win.IsVisible and win:IsVisible() and boxOf(win)
    if not wb then return found end
    where = where or titleOf(win)
    local boxes = {}
    for _, c in ipairs({ win:GetChildren() }) do
        if c.flowLink and c.text and c:IsShown() then
            local words, room = wordsOf(c.text), boxOf(c)
            if words and room then
                found.links = found.links + 1
                local all = { l = math.min(words.l, room.l), r = math.max(words.r, room.r), b = room.b, t = room.t }
                if F.Past(all, wb) > F.SLACK then
                    found.past = found.past + 1
                    note(where, "a link runs past the window's edge")
                end
                for _, other in ipairs(boxes) do
                    if F.Overlap(all, other) > F.SLACK then
                        found.into = found.into + 1
                        note(where, "a link runs into another link")
                    end
                end
                boxes[#boxes + 1] = all
            end
        end
    end
    return found
end
-- Watches and checks every button with words in window win (and its parts, F.DEPTH deep), and its links.
-- where: the window's name, for a page of one (nil: its own title).
function F.Sweep(win, where)
    if not (win and win.GetChildren) then return nil end
    where = where or titleOf(win)
    local seen = { buttons = 0, past = 0, near = 0, into = 0 }
    local function walk(f, depth)
        if depth > F.DEPTH or seen.buttons >= F.MAX then return end
        for _, c in ipairs({ f:GetChildren() }) do
            if not (c.IsForbidden and c:IsForbidden()) and c:IsShown() then
                if c.GetObjectType and c:GetObjectType() == "Button" and fitsOurWay(c) then
                    F.Watch(c)
                    seen.buttons = seen.buttons + 1
                    local found = F.Check(c, where)
                    seen.past, seen.near, seen.into = seen.past + found.past, seen.near + found.near, seen.into + found.into
                end
                walk(c, depth + 1)
            end
        end
    end
    walk(win, 1)
    local links = F.CheckLinks(win, where)
    seen.buttons, seen.past, seen.into = seen.buttons + links.links, seen.past + links.past, seen.into + links.into
    F.swept = F.swept + 1
    F.last = { where = where, buttons = seen.buttons, past = seen.past, near = seen.near, into = seen.into }
    return seen
end
-- After the window has laid itself out (its own OnShow fills it, and its buttons fit on the next frame).
F.EVERY = 2                                       -- a window shown again sooner isn't walked again
F.sweptAt = setmetatable({}, { __mode = "k" })
function F.SweepSoon(win, where)
    local now = GetTime()
    if F.sweptAt[win] and now - F.sweptAt[win] < F.EVERY then return end
    F.sweptAt[win] = now
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, function() pcall(F.Sweep, win, where) end)
    else
        pcall(F.Sweep, win, where)
    end
end

-- (26.52.35) How wide button b has to be for its words at full size, with pad each side (0: it has none).
function F.Need(b, pad)
    local fs = b and b.GetFontString and b:GetFontString()
    local text = fs and fs:GetText()
    if type(text) ~= "string" or text == "" then return 0 end
    F.Unfit(b)
    local w = fullWidth(fs)
    return w and math.ceil(w) + 2 * (pad or F.PAD) or 0
end

-- For the diagnostics.
function F.Lines()
    local n, smaller, cut = 0, 0, 0
    for b in pairs(F.buttons) do
        n = n + 1
        local st = b.flowFit
        if st and st.cut then cut = cut + 1 elseif st and st.scale and st.scale < 1 then smaller = smaller + 1 end
    end
    local out = { string.format("Button words: %d buttons watched, %d drawn smaller, %d cut with \"...\" (%d window shows checked)",
        n, smaller, cut, F.swept) }
    local l = F.last
    if l then
        out[#out + 1] = string.format("  last checked: %s, %d buttons and links, %d with words past their edges, %d nearly touching them, %d labels running into one",
            tostring(l.where), l.buttons, l.past, l.near or 0, l.into)
    end
    return out
end

-- Every Flow window sweeps when it's shown (Windows.lua hooks W.HOOKED onto each window it registers).
local W = ns.windows
if W and W.HOOKED then
    local shown = W.HOOKED.OnShow
    W.HOOKED.OnShow = function(f)
        if shown then shown(f) end
        F.SweepSoon(f)
    end
end
