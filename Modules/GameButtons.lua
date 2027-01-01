-- Flow's buttons on the game's own windows: a "Flow Talents" tab standing
-- on the top edge of WoW's talent window opens the Flow Talents view, and so
-- on for the other windows that have a Flow view to go with them. The Flow
-- view stays closed until you click: nothing opens by itself.
--
-- Registry "gameButton" (add one from any file):
--   ns:Register("gameButton", "talents", {
--       order = 10,
--       frames = { "PlayerSpellsFrame.TalentsFrame", "PlayerTalentFrame" },
--                      -- the game's window: the first of these that exists.
--                      -- Dots walk into a window's parts, so a button can sit
--                      -- on one tab of a window only.
--       label = "Flow Talents",              -- the Flow view it opens
--       tip = "...",
--       click = function() ... end,          -- opens the view (or closes it)
--       isOpen = function() return ... end,  -- optional: lit while it's open
--       icon = T.ICON,                       -- its view's title-bar icon (none: Flow's logo; a test fails)
--       x = -52,                             -- optional: from the window's top right corner
--       beside = "professions",              -- optional: left of that tab on the same window
--       action = true,                       -- optional: it does something, it opens no view (named for what it does)
--       above = true,                        -- optional: one strata above the window when the tab
--                                            -- has to drop inside it (the world map, maximized)
--   })
--
-- The button is a child of the frame it names, so the game shows and hides
-- it with that frame, and it stands on the top edge of the window the frame
-- belongs to, near its right end: its bottom on the window's top edge (the
-- border's outer line, GB.LIP above the frame: 0.35.899), touching it like a
-- folder tab, so nothing of the window covers it and nothing of it covers the
-- window (GB.PlaceTab, 0.35.834, 0.35.849). Flow only adds a
-- child: it never moves, shows, hides or calls anything on the game's
-- window, so nothing of the game's is tainted. Windows the game loads only
-- when you first open them get their button then (ADDON_LOADED).
--
-- "Flow buttons on WoW's windows" in Flow Settings (On your screen) turns
-- them all off. /flow buttons lists them and the windows they found (also in
-- the diagnostics: the frame names differ between clients).

local _, ns = ...
local GB = {}
ns.gameButtons = GB

-- A tab standing on the window's top edge, near its right end (0.35.190).
-- It used to be a small dark button inside the title bar: the game reported
-- it attached to the talent window, and the player asked for a button there.
-- On top of the window nothing of the window's own can cover it.
GB.X, GB.HEIGHT = -40, 22
GB.ICON = 14
-- Pure: a tab's width for its words, with or without an icon.
function GB.Width(textWidth, icon)
    return math.max(70, (textWidth or 70) + 22 + (icon and (GB.ICON + 4) or 0))
end
-- Pure: is a button to show? on: the setting; when: its own condition (a
-- function, or none: always). A tab can belong to a moment (Flow Seller's, on
-- your bags, only at a vendor).
function GB.ShownNow(on, when)
    if not on then return false end
    if type(when) ~= "function" then return true end
    local ok, v = pcall(when)
    return ok and v and true or false
end

function GB.On() return ns.db.settings.gameButtons ~= false end

-------------------------------------------------------------------------------
-- Pure parts (the tests pass their own tables in)
-------------------------------------------------------------------------------

-- "A.B.C" walked from env (the game's globals), to a frame; nil when any
-- part is missing or what's there isn't a frame.
function GB.Resolve(path, env)
    local at = env or _G
    for part in tostring(path):gmatch("[^%.]+") do
        if type(at) ~= "table" then return nil end
        at = at[part]
    end
    if type(at) == "table" and type(at.IsShown) == "function" then return at end
    return nil
end

-- The first of a button's frames that exists: the frame and its path.
function GB.Find(def, env)
    for _, path in ipairs(def.frames or {}) do
        local f = GB.Resolve(path, env)
        if f then return f, path end
    end
end

-- The window a frame belongs to: its outermost parent under the screen.
function GB.Window(frame, screen)
    screen = screen or UIParent
    local at = frame
    for _ = 1, 12 do
        local p = at.GetParent and at:GetParent()
        if not p or p == screen then return at end
        at = p
    end
    return at
end

-- In order, for the settings, the report and the tests: { key, def }.
function GB.List()
    local out = {}
    for key, def in ns:Each("gameButton") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b)
        local ao, bo = a.def.order or 50, b.def.order or 50
        if ao ~= bo then return ao < bo end
        return a.key < b.key
    end)
    return out
end

-- Pure: where a button showed up, for the log.
function GB.Where(label, left, bottom, strata, level, window)
    return string.format("%s button shown at %d, %d (%s, level %d) on %s", tostring(label), math.floor((left or -1) + 0.5),
        math.floor((bottom or -1) + 0.5), tostring(strata), level or 0, tostring(window or "a window with no name"))
end

-- One line of /flow buttons. place: the tab's tabPlace (GB.PlaceTab), once it has been placed; measure:
-- GB.Measure's (its bottom and the window's top, 0.35.849).
function GB.Line(def, path, shown, place, measure)
    if not path then
        return string.format("%s: its window isn't loaded yet (looked for %s)", def.label, table.concat(def.frames or {}, ", "))
    end
    return string.format("%s: on %s%s%s", def.label, path, shown and ", showing now" or "", GB.PlaceWords(place, measure))
end

-------------------------------------------------------------------------------
-- Where a tab stands (0.35.834, 0.35.849)
-------------------------------------------------------------------------------
-- "I think all Flow tabs are going to look better if we just move them up a little bit. Then there isn't
-- in front or behind on z-index: it's just aligned with the top of the WoW native window."
-- Every Flow tab on a game window stood 3 pixels into the window's top edge, so which was drawn on top
-- kept mattering: the Flow Quest Log tab went behind the map (0.35.806 put it a strata up), the Flow
-- Talents tab behind the talent window's pieces (0.35.585 raised it over all of them). Now a tab's bottom
-- sits on the window's top edge, like a folder tab: no overlap, nothing to stack. Every tab goes through
-- GB.PlaceTab: the gameButton tabs, the gear set icons on your bags, the accept ticks on the quest window.
-- (The history: inside the title bar at 0.35.170, on top of the edge since 0.35.190, never back: one
-- direction, not contributors flipping it, so no setting.)
-- 0.35.849: "they're far too high, they float above the windows". 0.35.834 stood the tab on the highest
-- piece of art crossing the window's top over the tab, measured by its rectangle. On the bags and the
-- talent window some piece's rectangle reaches 16-17 above the frame (the diagnostics said "its art
-- stands 16 above the frame") while the border the player sees is at the frame's top, so the tab
-- floated 16-17 above it: the strip above is clear (most likely the metal border's corner pieces; the
-- diagnostics now name the piece). A texture's rectangle isn't what it draws, and the game can't tell an
-- add-on which of its pixels are clear, so the frame's own top is the edge: the game's windows draw their
-- border's outer line there (before 0.35.834 the tabs stood 3 into it and covered it). The art above it
-- is still measured, only for the diagnostics (GB.ArtAbove).
-- 0.35.899: "they're still off by like 3 or 4 pixels. They're just a little low": the metal border's
-- outer line stands a little above the frame's own top (the game lays its border pieces out about 3 of
-- the window's units above it), so a tab standing on the frame's top had its bottom 3 behind the border.
-- Every tab now stands GB.LIP above the frame's top. It's in the window's own units, so it grows and
-- shrinks with the border at any UI scale and window scale.
GB.REACH = 32   -- art more than this above a window's top isn't its frame (a menu, a tooltip)
GB.INSIDE = 2   -- no room above the window on the screen: the tab's top this far under the window's top
GB.LIP = 3      -- the border's outer line above the window frame's top, in the window's units: the tab's bottom

-- Pure: a tab's bottom from its window's top (y), and whether it's dropped inside. All in one scale:
-- winTop the window's top, screenTop the screen's; h the tab's height. On the top edge: y = GB.LIP.
function GB.TabY(winTop, screenTop, h)
    h = h or GB.HEIGHT
    if not winTop then return GB.LIP, false end
    if screenTop and winTop + GB.LIP + h > screenTop + 0.5 then
        return math.min(winTop, screenTop) - GB.INSIDE - h - winTop, true
    end
    return GB.LIP, false
end

-- Diagnostics only (0.35.849: not where a tab goes): the highest of a window's shown pieces, two deep,
-- that cross its top edge over left..right (in the window's scale; nil: all of it), at most GB.REACH
-- above it, and that piece's name. A piece standing wholly above the window is someone else's tab.
-- nil when the game hasn't laid the window out; the window's own top when nothing stands out.
-- (0.35.913) Pure: none of the values is one the game hides (a secret: a piece of a window laid out
-- from a hidden value answers GetRect with them). Maths on one is blocked and written to taint.log
-- as taint from Flow, even inside a pcall ("GameButtons.lua:179 look()", 0.35.910's self-test).
-- nil is fine: it's checked for after.
function GB.Plain(...)
    local safe = ns.api and ns.api.Safe
    if not safe then return true end
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil and safe(v) == nil then return false end
    end
    return true
end

function GB.ArtAbove(win, left, right)
    local okT, top = pcall(win.GetTop, win)
    if not okT or not GB.Plain(top) or type(top) ~= "number" then return nil end
    local ws = win:GetEffectiveScale() or 1
    if not GB.Plain(ws) then return nil end
    local best, bestPiece = top, nil
    local function look(piece, scale)
        local okR, l, b, w, h = pcall(piece.GetRect, piece)
        if not (okR and GB.Plain(l, b, w, h, scale) and l and b and w and h) then return end
        local k = (scale or ws) / ws
        l, b, w, h = l * k, b * k, w * k, h * k
        local t = b + h
        if t > best and t - top <= GB.REACH and b < top - 0.5 and (not left or l < right) and (not right or l + w > left) then
            best, bestPiece = t, piece
        end
    end
    local function walk(f, depth)
        local s = f:GetEffectiveScale() or ws
        if not GB.Plain(s) then return end
        for _, r in ipairs({ f:GetRegions() }) do
            pcall(function() if r:IsShown() then look(r, s) end end)
        end
        if depth >= 2 then return end
        for _, c in ipairs({ f:GetChildren() }) do
            pcall(function()
                if not c.flowTab and c:IsShown() then
                    look(c, c:GetEffectiveScale())
                    walk(c, depth + 1)
                end
            end)
        end
    end
    pcall(walk, win, 0)
    local name
    if bestPiece then
        local ok, n = pcall(function()
            local d = bestPiece.GetDebugName and bestPiece:GetDebugName() or bestPiece:GetName()
            local atlas = bestPiece.GetAtlas and bestPiece:GetAtlas()
            if atlas and atlas ~= "" then d = tostring(d or "a piece") .. " (" .. atlas .. ")" end
            return d
        end)
        name = ok and n or nil
        name = name or "a piece with no name"
    end
    return best, name
end

-- Where a tab stands now, measured: its bottom and its window's border (the frame's top and GB.LIP), in
-- screen pixels (the window's effective scale), the gap between them, and the art above the window over
-- the tab (not counted). nil when either isn't laid out.
function GB.Measure(tab)
    local p = tab and tab.tabPlace
    if not (p and p.win) then return nil end
    local ok, m = pcall(function()
        local win = p.win
        local ws, ts = win:GetEffectiveScale() or 1, tab:GetEffectiveScale() or 1
        local wt, tb, tl, tr = win:GetTop(), tab:GetBottom(), tab:GetLeft(), tab:GetRight()
        if not (GB.Plain(ws, ts, wt, tb, tl, tr) and wt and tb) then return nil end
        local art, artName = GB.ArtAbove(win, tl and tl * ts / ws, tr and tr * ts / ws)
        local edge = (wt + GB.LIP) * ws
        return { bottom = tb * ts, top = edge, gap = tb * ts - edge,
            art = artName and art and (art - wt) * ws or nil, artName = artName }
    end)
    return ok and m or nil
end

-- Pure: what /flow buttons says of where a tab stands (the diagnostics have it too). m: GB.Measure's.
function GB.PlaceWords(p, m)
    if not (p and p.y) then return "" end
    local s = p.inside and ", inside its top (no room above it on the screen)" or ", on its top edge"
    if m and m.gap then
        s = s .. string.format(" (its bottom %d, the window's border %d: %s)", math.floor(m.bottom + 0.5), math.floor(m.top + 0.5),
            math.abs(m.gap) < 0.5 and "touching" or string.format("%+d", math.floor(m.gap + 0.5)))
        if m.art and m.art >= 0.5 then
            s = s .. string.format("; art over it %d above the window, not counted: %s", math.floor(m.art + 0.5), tostring(m.artName))
        end
    end
    return s
end

local placed = {}   -- [tab] = true: every tab GB.PlaceTab has placed (the tests check them all)
function GB.Placed()
    local out = {}
    for tab in pairs(placed) do out[#out + 1] = tab end
    return out
end

-- Puts a tab where it goes now: on the window's top edge (or inside it), from the frame's own top. Again
-- each time the tab shows (the window may have moved, grown, or been maximized). Only Flow's tab moves.
function GB.Replace(tab)
    local p = tab and tab.tabPlace
    if not p then return end
    local win = p.win
    -- (A Flow frame isn't protected, but its window may be: nothing moves in a fight; it stays where it
    -- stood, and is placed again the next time it shows.)
    if InCombatLockdown() and win.IsProtected and win:IsProtected() then return p.y, p.inside end
    local ok, err = pcall(function()
        local beside = p.beside and p.beside()
        tab:ClearAllPoints()
        if beside then
            -- (Beside another tab, bottoms level: that tab already stands where tabs go.)
            tab:SetPoint("BOTTOMRIGHT", beside, "BOTTOMLEFT", -(p.gap or 6), 0)
            local o = beside.tabPlace or {}
            p.y, p.inside = o.y, o.inside
            return
        end
        local ws = win:GetEffectiveScale() or 1
        local ts = tab:GetEffectiveScale() or ws
        -- (All in the window's scale; the offsets SetPoint takes are in the tab's own.)
        local h = (tab:GetHeight() or GB.HEIGHT) * ts / ws
        local st = UIParent:GetTop()
        local screenTop = st and st * UIParent:GetEffectiveScale() / ws
        local y, inside = GB.TabY(win:GetTop(), screenTop, h)
        p.y, p.inside = y, inside
        local corner = p.side == "LEFT" and "LEFT" or "RIGHT"
        tab:SetPoint("BOTTOM" .. corner, win, "TOP" .. corner, p.x, y * ws / ts)
    end)
    if not ok then ns:Log("buttons", "placing a tab: " .. tostring(err)) end
    -- Standing on top, nothing overlaps: the window's own strata. Dropped inside, it's over the window's
    -- pieces again: a strata up for a window whose pieces climb over its own (above: the world map).
    if p.lift then GB.OnTop(tab, win, p.inside and p.above) end
    return p.y, p.inside
end

-- (0.35.834) Every Flow tab on a game window is placed by this: its bottom on the window's top edge.
-- tab: Flow's frame (a child of the window or of one of its parts); win: the window (GB.Window). opt:
--   side = "RIGHT" (the default) or "LEFT": the corner x counts from; x: from it (GB.X);
--   lift = true: over every piece of the window (GB.OnTop: a gameButton tab);
--   above = true: and a strata up when it has to drop inside (the world map);
--   beside = function() -> another tab or nil: stand left of that one, bottoms level (gap between them).
function GB.PlaceTab(tab, win, opt)
    opt = opt or {}
    tab.flowTab = true
    local p = tab.tabPlace or {}
    tab.tabPlace = p
    p.win, p.side, p.x, p.lift, p.above, p.beside, p.gap = win, opt.side or "RIGHT", opt.x or GB.X, opt.lift, opt.above, opt.beside, opt.gap
    placed[tab] = true
    if not p.hooked then
        p.hooked = true
        tab:HookScript("OnShow", function(self)
            GB.Replace(self)
            -- (And once the game has laid the window out: one shown this frame may not have its size yet.)
            C_Timer.After(0, function() if self:IsVisible() then GB.Replace(self) end end)
        end)
    end
    return GB.Replace(tab)
end

-------------------------------------------------------------------------------
-- The buttons
-------------------------------------------------------------------------------

local buttons = {}   -- [key] = the button
local paths = {}     -- [key] = the frame path it was put on
local waiting        -- a window appeared during a fight: its button comes after

local function paint(b, def)
    local open = false
    if def.isOpen then
        local ok, v = pcall(def.isOpen)
        open = ok and v and true or false
    end
    local bar, o = ns.theme.BAR, ns.theme.arrow
    if open then b.bg:SetColorTexture(o[1] * 0.45, o[2] * 0.45, o[3] * 0.45, 0.95)
    else b.bg:SetColorTexture(bar[1], bar[2], bar[3], bar[4]) end
    b.open = open
end

function GB.Click(key)
    local def = ns:Get("gameButton", key)
    if not def then return false end
    local ok, err = pcall(def.click)
    if not ok then ns:Log("buttons", (def.label or key) .. ": " .. tostring(err)) end
    if buttons[key] then paint(buttons[key], def) end
    return ok
end

-- (0.35.585) The highest frame level among a window and its pieces (three deep): a tab goes over all
-- of them. "The Flow Talents tab on the Talents view ... and Flow Key Bindings under Spellbook show
-- up behind the window." Those two windows have pieces above the window frame's own level + 520.
function GB.TopLevel(win, depth)
    if not (win and win.GetFrameLevel) then return 0 end
    local top = win:GetFrameLevel() or 0
    if (depth or 0) >= 3 or not win.GetChildren then return top end
    for _, child in ipairs({ win:GetChildren() }) do
        if not child.flowTab then   -- (not a Flow tab itself: it would climb each time)
            local ok, lvl = pcall(GB.TopLevel, child, (depth or 0) + 1)
            if ok and lvl > top then top = lvl end
        end
    end
    return top
end
-- (0.35.806) Pure: the strata one above a window's. "The Flow Quest Log tab ... it's still behind the map":
-- the world map's own pieces (its canvas, its pins, Flow's route drawn on it one strata up) cover a tab
-- that is only higher in frame level, as they did Flow's route lines (MapOverlay.lua's aboveMap).
GB.STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG" }
function GB.Above(strata)
    for i, name in ipairs(GB.STRATA) do
        if name == strata then return GB.STRATA[math.min(i + 1, #GB.STRATA)] end
    end
    return "DIALOG"
end
-- Puts a tab in its window's strata, over every piece of it. above (the def's `above`): one strata up,
-- for a window whose pieces climb over anything in its own (the world map). Only Flow's tab changes.
function GB.OnTop(b, win, above)
    if not (b and win) then return end
    pcall(function()
        b:SetFrameStrata(above and GB.Above(win:GetFrameStrata()) or win:GetFrameStrata())
        b:SetFrameLevel(math.min(math.max((win:GetFrameLevel() or 1) + 520, GB.TopLevel(win) + 5), 9990))
    end)
end

-- Its view's own icon, as on that view's title bar (0.35.466: "they have the icon when the window's
-- open, but not when they're just that little tab"). 26.51.16: every tab has one ("I don't see an icon
-- next to the Flow Professions or the Flow Batch tabs"): a tab registered without one gets Flow's logo,
-- and the self-test names it, so the view's own icon goes on it. So does one whose picture this client
-- doesn't have (26.51.15: Flow Top Bar's star wasn't, and its slot stood empty): has(path) -> false.
-- Only the game's own icons are asked about: a picture Flow brings (the Dungeon Map's key) may have no
-- file number for the game to give.
function GB.GameIcon(path)
    return type(path) == "string" and path:lower():find("^interface\\icons\\") ~= nil
end
function GB.IconOf(def, has)
    local icon = def and def.icon
    if has == nil then has = ns.infoBar and ns.infoBar.GameHasIcon end
    if type(icon) ~= "string" or icon == "" then return ns.theme.LOGO end
    if has and GB.GameIcon(icon) and has(icon) == false then return ns.theme.LOGO end
    return icon
end

-- Puts the icon left of the tab's words and widens the tab for it. b: a tab with its b.text. Returns
-- false when the game couldn't load the picture (the tests check every tab's).
function GB.AddIcon(b, icon)
    b.icon = b.icon or b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(GB.ICON, GB.ICON)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("LEFT", 7, 0)
    local ok = b.icon:SetTexture(icon)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b:SetWidth(GB.Width(b.text:GetStringWidth(), true))
    return ok ~= false
end

local function make(key, def, frame)
    local win = GB.Window(frame)
    local b = CreateFrame("Button", "FlowGameButton_" .. key, frame)
    b.flowTab = true
    b:SetHeight(GB.HEIGHT)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    local o = ns.theme.arrow
    b.accent = b:CreateTexture(nil, "BORDER")
    b.accent:SetPoint("TOPLEFT"); b.accent:SetPoint("BOTTOMLEFT"); b.accent:SetWidth(3)
    b.accent:SetColorTexture(o[1], o[2], o[3], 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER", 2, 0)
    b.text:SetText(def.label)
    GB.AddIcon(b, GB.IconOf(def))
    b.hover = b:CreateTexture(nil, "HIGHLIGHT")
    b.hover:SetAllPoints()
    b.hover:SetColorTexture(1, 1, 1, 0.12)
    -- Over the window's own art (the game puts its title and close button at 510).
    b:SetFrameLevel(math.min((win:GetFrameLevel() or 1) + 520, 9990))
    -- A gold line round it, so it reads as a button.
    b.edge = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local e = b:CreateTexture(nil, "OVERLAY")
        e:SetColorTexture(1, 0.82, 0, 0.9)
        e:SetPoint(side[1]); e:SetPoint(side[2])
        if i == 1 then e:SetHeight(1) else e:SetWidth(1) end
        b.edge[i] = e
    end
    b:SetScript("OnClick", function() GB.Click(key) end)
    b:SetScript("OnShow", function(self)
        -- (GB.PlaceTab's own hook places it again: its bottom on the window's top, and over every piece of
        -- the window again (0.35.585: the window may have been raised or rebuilt).)
        paint(self, def)
        if not self.logged then
            self.logged = true
            ns:Log("buttons", GB.Where(def.label, self:GetLeft(), self:GetBottom(), self:GetFrameStrata(), self:GetFrameLevel(), win:GetName()))
        end
    end)
    b:SetScript("OnEnter", function(self)
        paint(self, def)
        ns.Tip(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:AddLine(def.label)
        if def.tip then GameTooltip:AddLine(def.tip, 1, 1, 1, true) end
        GameTooltip:AddLine(self.open and "Click to close it." or "Click to open it.", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("These buttons on or off: Flow Settings, On your screen.", 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if def.arm then b:HookScript("OnEnter", function(self) def.arm(self) end) end   -- (26.53.144: a secure button laid over it, ClickOpen.lua)
    -- Its bottom on the window's top edge, near its right end: a tab standing on it (0.35.834).
    -- (After its OnShow is set: PlaceTab hooks it.)
    -- (26.51.16) beside = another tab's key on the same window: it stands left of that one, so a tab that
    -- grows (an icon, longer words) never runs into it. Without that tab, at its own x.
    local beside = def.beside and function()
        local o = buttons[def.beside]
        return o and o:IsShown() and o:GetParent() == b:GetParent() and o or nil
    end
    GB.PlaceTab(b, win, { x = def.x, lift = true, above = def.above, beside = beside })
    paint(b, def)
    return b
end

-- Puts each button on its window, for the windows that exist by now; shows
-- or hides them all with the setting. Cheap: a few table lookups a button.
function GB:Attach()
    if not (ns.db and ns.db.settings) then return end   -- (a game add-on loaded before Flow's saved data)
    if InCombatLockdown() then waiting = true return end
    waiting = nil
    local on = GB.On()
    for _, e in ipairs(GB.List()) do
        local key, def = e.key, e.def
        if not buttons[key] and on then
            local frame, path = GB.Find(def)
            if frame then
                local ok, b = pcall(make, key, def, frame)
                if ok then buttons[key], paths[key] = b, path
                else ns:Log("buttons", (def.label or key) .. ": " .. tostring(b)) end
            end
        end
        if buttons[key] then buttons[key]:SetShown(GB.ShownNow(on, def.when)) end
    end
end

function GB:Set(on)
    ns.db.settings.gameButtons = on and true or false
    GB:Attach()
end

GB._Buttons = function() return buttons end   -- (tests)
-- Its view opened or closed some other way than by this button: its colour follows.
function GB.Repaint(key)
    local def = ns:Get("gameButton", key)
    if def and buttons[key] then paint(buttons[key], def) end
end

ns:On("ADDON_LOADED", function() GB:Attach() end)
ns:On("PLAYER_ENTERING_WORLD", function() GB:Attach() end)
ns:On("PLAYER_REGEN_ENABLED", function() if waiting then GB:Attach() end end)

-------------------------------------------------------------------------------
-- The built-in ones
-------------------------------------------------------------------------------

-- The talent view is one of several frames, depending on the client (and a
-- client can have more than one of them, only one in use): a Flow Talents
-- button on each that exists, so it's on the one you open.
for i, frames in ipairs({
    { "PlayerSpellsFrame.TalentsFrame" },
    { "ClassTalentFrame.TalentsTab", "ClassTalentFrame" },
    { "PlayerTalentFrame", "TalentFrame" },
}) do
    ns:Register("gameButton", i == 1 and "talents" or ("talents" .. i), {
    order = 10 + (i - 1) * 0.1,
    alt = i > 1 or nil,
    frames = frames,
    label = "Flow Talents",
    icon = ns.talents.ICON,
    tip = "Your talent trees with Flow's levelling build over them: what to take now, what comes at each level, and where it ends up.",
    isOpen = function() local f = ns.talents and ns.talents._Frame(); return f and f:IsShown() end,
    click = function()
        local T = ns.talents
        local f = T._Frame()
        if f and f:IsShown() then f:Hide() else T:Show() end
    end,
    })
end

ns:Register("gameButton", "spellbook", {
    order = 20,
    frames = { "PlayerSpellsFrame.SpellBookFrame", "SpellBookFrame" },
    label = "Flow Key Bindings",
    icon = ns.bind.ICON,
    tip = "Hover any action button and press a key to bind it. Nothing changes until you click Save.",
    isOpen = function() return ns.bind and ns.bind.Active and ns.bind:Active() end,
    click = function()
        local B = ns.bind
        if B:Active() then B:Stop() else B:Start() end
    end,
})

ns:Register("gameButton", "professions", {
    order = 30,
    frames = { "ProfessionsFrame", "TradeSkillFrame" },
    label = "Flow Professions",
    icon = ns.professions.ICON,
    tip = "Which professions Flow plans for you: tick the ones you want, and the route takes you to their trainers and skill-ups.",
    isOpen = function() local f = ns.professions and ns.professions._Frame and ns.professions._Frame(); return f and f:IsShown() end,
    click = function()
        local P = ns.professions
        local f = P._Frame and P._Frame()
        if f and f:IsShown() then f:Hide() else P:Open() end
    end,
})

ns:Register("gameButton", "character", {
    order = 40,
    frames = { "CharacterFrame" },
    label = "Flow Improvements",
    icon = ns.advisor.ICON,
    tip = "What would make your character stronger right now: spells to train, gear to put on, things to set up.",
    click = function() ns.advisor:TogglePanel() end,
})

-------------------------------------------------------------------------------
-- Settings, /flow buttons, help
-------------------------------------------------------------------------------

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        label = "Flow buttons on WoW's windows", editMode = true,
        note = "(Flow Talents on the talent window...)",
        tip = "A Flow tab on top of the game's talent window, spellbook, profession window and "
            .. "character window opens the Flow view that goes with it (Flow Talents, Flow Key Bindings, Flow "
            .. "Professions, Flow Improvements). The Flow view stays closed until you click. /flow buttons lists them.",
        get = function() return GB.On() end,
        set = function(on) GB:Set(on) end,
    })
end

-- The game's windows that are open right now, by name: how to find what a
-- client calls a window Flow has no button on yet (open it, type /flow
-- buttons; the names go into the log too, so the diagnostics have them).
function GB.OpenWindows()
    local out = {}
    for _, f in ipairs({ UIParent:GetChildren() }) do
        local ok, name = pcall(function()
            local n = f:IsShown() and f:GetName()
            if n and not n:find("^Flow") and (f:GetWidth() or 0) >= 250 and (f:GetHeight() or 0) >= 250 then return n end
        end)
        if ok and name then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

ns.commands.buttons = function(arg)
    arg = (arg or ""):lower()
    -- (0.35.866) /flow buttons pull: what each easy button held at the last pull, and why (PullRecord.lua).
    if arg == "pull" and ns.pullRecord then
        for i, l in ipairs(ns.pullRecord.PrintLines()) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    -- (0.35.879) /flow buttons pins: the presses you gave a spell in Flow Buttons (ButtonPins.lua), each by form and
    -- situation (0.35.910).
    if arg == "pins" and ns.buttonPins then
        for i, l in ipairs(ns.buttonPins.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
        if ns.afterFight then print("  " .. ns.afterFight.Line()) end
        return
    end
    -- (0.35.990) /flow buttons situations: the situation you're in and where you chose a press yourself (Situations.lua).
    if arg == "situations" and ns.situations then
        for i, l in ipairs(ns.situations.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    if arg == "on" or arg == "off" then GB:Set(arg == "on") end
    GB:Attach()
    ns:Print("Flow buttons on WoW's windows: " .. (GB.On() and "on" or "off") .. "  (/flow buttons on|off)")
    for _, e in ipairs(GB.List()) do
        local b = buttons[e.key]
        -- (A second home for a view, on a window this client doesn't have: not worth a line.)
        if b or not e.def.alt then print("  " .. GB.Line(e.def, paths[e.key], b and b:IsVisible(), b and b.tabPlace, b and GB.Measure(b))) end
    end
    if ns.mapOpen then
        for _, l in ipairs(ns.mapOpen.Lines()) do print("  " .. l) end
    end
    local open = GB.OpenWindows()
    if #open > 0 then
        local line = "WoW windows open now: " .. table.concat(open, ", ")
        print("  " .. line)
        ns:Log("buttons", line)
    end
end

ns:Register("help", "buttons", { order = 47, title = "Flow buttons on WoW's windows", lines = {
    "A Flow tab on top of the talent window, spellbook, profession window and character window opens the Flow view that goes with it.",
    "/flow buttons on|off: all of them. /flow buttons: which windows they found.",
    "/flow buttons pull: what each of your easy buttons held at the last pull, and why.",
} })
