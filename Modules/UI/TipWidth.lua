-------------------------------------------------------------------------------
-- Flow - UI/TipWidth.lua
-- How wide a tooltip of Flow's is (26.53.257).
--
-- "There are these tooltips that could really use much wider views, perhaps only when we hold Ctrl?" A step's tooltip was a
-- column of 35 letters a line, 44 lines high. Flow had asked for more room since 0.35.261, and never got any: it asked before
-- it gave the tooltip its owner, and SetOwner (as ClearLines and SetText) empties the tooltip, its least width too. The game's
-- own windows ask after SetOwner and before the lines (Blizzard_UIPanels_Game, Blizzard_PVPUI), or with `force`, which keeps
-- it through an emptying (Blizzard_ItemSocketingUI). Never `force` here: what the game lets go of by itself can't stay behind.
--
--   short    no wider than its longest line
--   text     ns.TIP_WIDTH, some 55 letters a line: when a line is longer than that
--   wide     ns.TIP_WIDE, some 85: with Ctrl held, or when it would be higher than half the screen (TW.TALL)
--   never more than TW.SHARE of the screen, never off it, never over the mouse (TW.OffMouse)
--
-- ns.TipOwn(tooltip, owner), which ns.Tip calls, is all a tooltip needs. The room is asked for at once, and settled when the
-- lines are in and it shows (TW.Fit); again when Ctrl goes down or up. Nothing runs while it stands still. The width is given
-- back when the tooltip empties or closes, and by the game itself when another one begins. Only the game's public calls, and
-- nothing is kept on its frame.
--
-- An item's, a spell's or a unit's tooltip is the game's and other add-ons' too: left as it is. Only Flow's own lines under an
-- item may ask for room, with Ctrl (TW.Room, ItemTip.lua).
--
-- Nobody says what becomes of lines already wrapped when the width changes after. So TW.Fit looks: where it didn't take, the
-- lines go in again (TW.Refill). "--- tooltip width" in the diagnostics says how often.
-------------------------------------------------------------------------------

local _, ns = ...
local TW = {}
ns.tipWidth = TW

ns.TIP_WIDTH = 360    -- with its edges (TW.PAD); a letter of a tooltip is about 6.2 wide
ns.TIP_WIDE = 550
ns.TIP_MAX_W = 520    -- a line that doesn't wrap may make a tooltip this wide, no wider (0.35.814)
TW.PAD = 20           -- the game's edge, both sides
TW.GAP = 20           -- between the two halves of a double line
TW.LETTER = 6.2
TW.FONT = 12          -- the letters these widths are for: bigger ones get more room
TW.SHARE = 0.4        -- of the screen's width, at most
TW.TALL = 0.5         -- of the screen's height: higher than this, it goes wide by itself
TW.OFF = 16           -- from the mouse

local owned, hooked, asked, kept, room = {}, {}, {}, {}, {}
-- owned: [tooltip] = who Flow opened it for; asked: the width Flow gave it; kept: what Fit last made of it, { ctrl, width, how };
-- room: true when it's the game's, with room for Flow's lines
TW.seen = { short = 0, text = 0, wide = 0, after = 0, again = 0, moved = 0 }   -- (the diagnostics)
local function safe(v) return ns.api.Safe(v) end

-------------------------------------------------------------------------------
-- Deciding (no tooltip needed)
-------------------------------------------------------------------------------
-- Pure: a width, no more than its share of the screen.
function TW.Cap(want, screenW) return screenW and screenW > 0 and math.min(want, math.floor(screenW * TW.SHARE)) or want end
-- Pure: about how high these lines are at a width. lines: { { need = its width on one row, h = its letters' height } }
function TW.Height(lines, width)
    local inner, high = (width - TW.PAD) * 0.95, TW.PAD   -- (a row ends at a word: rarely full)
    for _, l in ipairs(lines) do high = high + math.max(1, math.ceil(l.need / inner)) * ((l.h or TW.FONT) + 2) end
    return high
end
-- Pure: how wide. o: { ctrl, w, h: the screen's, in the tooltip's units }. -> width, "short", "text" or "wide"
function TW.Pick(lines, o)
    local need, h = 0, nil
    for _, l in ipairs(lines) do
        need = math.max(need, l.need)
        if l.h and l.h > 0 then h = math.min(h or l.h, l.h) end
    end
    need = math.ceil(need) + TW.PAD
    local k = math.max(1, math.min(1.6, (h or TW.FONT) / TW.FONT))
    local text, wide = TW.Cap(ns.TIP_WIDTH * k, o.w), TW.Cap(ns.TIP_WIDE * k, o.w)
    if need <= text then return need, "short" end
    if o.ctrl or (o.h and TW.Height(lines, text) > o.h * TW.TALL) then return math.min(need, wide), "wide" end
    return text, "text"
end
-- Pure: where a tooltip goes that lies over the mouse: its new left edge, beside the mouse on the side with room (right first);
-- nil when it isn't over it, or there's room on neither. All in the same units; l, b: its left and bottom edges
function TW.OffMouse(l, b, w, h, cx, cy, screenW)
    if not (l and b and w and h and cx and cy and screenW) then return nil end
    if cx < l or cx > l + w or cy < b or cy > b + h then return nil end
    if cx + TW.OFF + w <= screenW then return cx + TW.OFF end
    if cx - TW.OFF - w >= 0 then return cx - TW.OFF - w end
    return nil
end
-- Pure: is a tooltip this wide too wide?
function ns.TipTooWide(width, maxW)
    return type(width) == "number" and width > (maxW or ns.TIP_MAX_W)
end

-------------------------------------------------------------------------------
-- Reading a tooltip
-------------------------------------------------------------------------------
-- The screen's size in a tooltip's own units. (One that doesn't say its scale has the screen's. 26.53.266: it was taken as 1, and
-- three self-tests' tooltips were narrower at a UI scale of 0.64. Tests stand a screen of their own in here.)
function TW.Screen(tooltip)
    local own = tooltip and tooltip.GetEffectiveScale and tooltip:GetEffectiveScale()
    local s = own and own > 0 and (UIParent:GetEffectiveScale() or 1) / own or 1
    return UIParent:GetWidth() * s, UIParent:GetHeight() * s, s
end
-- What a tooltip asks for before its lines are known.
function TW.Ask(tooltip) return TW.Cap(ns.hands.Ctrl() and ns.TIP_WIDE or ns.TIP_WIDTH, (TW.Screen(tooltip))) end

-- fontAt(side, i): a line's font string (the game's, by the tooltip's name, unless a test passes its own).
local function fontsOf(tooltip, fontAt)
    local name = tooltip.GetName and tooltip:GetName()
    return fontAt or function(side, i) return name and _G[name .. "Text" .. side .. i] end
end
-- A tooltip's lines as { left, right, colours }
function ns.TipReadLines(tooltip, fontAt)
    fontAt = fontsOf(tooltip, fontAt)
    local out = {}
    for i = 1, (tooltip:NumLines() or 0) do
        local L, R = fontAt("Left", i), fontAt("Right", i)
        local line = { left = L and L:GetText() or " " }
        if L and L.GetTextColor then line.r, line.g, line.b = L:GetTextColor() end
        local rt = R and R:IsShown() and R:GetText()
        if rt and rt ~= "" then
            line.right = rt
            if R.GetTextColor then line.rr, line.rg, line.rb = R:GetTextColor() end
        end
        out[#out + 1] = line
    end
    return out
end
-- How wide a text is on one row.
local function across(fs)
    local w = fs and fs.GetUnboundedStringWidth and safe(fs:GetUnboundedStringWidth())
    return w or (fs and fs.GetStringWidth and safe(fs:GetStringWidth())) or 0
end
function TW.Measure(tooltip, fontAt)
    fontAt = fontsOf(tooltip, fontAt)
    local out = {}
    for i = 1, (safe(tooltip:NumLines()) or 0) do
        local L, R = fontAt("Left", i), fontAt("Right", i)
        local right = R and safe(R:IsShown()) and across(R) or 0
        local _, h
        if L and L.GetFont then _, h = L:GetFont() end
        out[i] = { need = across(L) + (right > 0 and right + TW.GAP or 0), h = safe(h), fs = L }
    end
    return out
end
-- Is it about an item, a spell or a unit? (What the game says may be hidden from add-ons: any doubt, and it's the game's.)
local function theirs(tooltip)
    for _, get in ipairs({ "GetItem", "GetSpell", "GetUnit" }) do
        if tooltip[get] then
            local ok, has = pcall(function() local a, b = tooltip[get](tooltip); return (a or b) and true or false end)
            if not ok or has then return true end
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- Giving the width, and giving it back
-------------------------------------------------------------------------------
local function put(tooltip, width)
    if not tooltip.SetMinimumWidth then return end
    asked[tooltip] = width
    tooltip:SetMinimumWidth(width)
end
local function back(tooltip)
    room[tooltip] = nil
    if not asked[tooltip] then return false end
    asked[tooltip] = nil
    tooltip:SetMinimumWidth(0, false)
    return true
end
function TW.Asked(tooltip) return asked[tooltip], kept[tooltip] end   -- (tests, the diagnostics)

ns:Register("fallBack", "tipWidth", {
    name = "The width of Flow's tooltips",
    words = "The width of Flow's tooltips had an error: they're as narrow as the game makes them. /reload tries again.",
    stands = function() return next(asked) ~= nil end,
    back = { { "the game's own width", function() for tt in pairs(asked) do back(tt) end end, fight = true } },
})

-- Its lines again, wrapped at `width`: where the width didn't take, or a line that doesn't wrap made it too wide.
function TW.Refill(tooltip, fontAt, width)
    local lines = ns.TipReadLines(tooltip, fontAt)
    tooltip:ClearLines()
    if width then put(tooltip, width) end   -- (after the emptying, which takes it)
    for _, l in ipairs(lines) do
        if l.right then
            tooltip:AddDoubleLine(l.left, l.right, l.r or 1, l.g or 1, l.b or 1, l.rr or 1, l.rg or 1, l.rb or 1)
        else
            tooltip:AddLine(l.left, l.r or 1, l.g or 1, l.b or 1, true)
        end
    end
    tooltip:Show()
end
-- A Flow tooltip wider than ns.TIP_MAX_W (or maxW): its lines again, wrapped. (Not one that shows an item, a
-- spell or a unit: those are the game's lines, with pictures and money a copy would lose.) -> true when it did.
function ns.FitTip(tooltip, fontAt, maxW, width)
    if not (tooltip and tooltip.GetWidth and ns.TipTooWide(safe(tooltip:GetWidth()), maxW)) or theirs(tooltip) then return false end
    TW.Refill(tooltip, fontAt, width)
    return true
end

-- Has the width taken? Too narrow, a short one still too wide, or a long line wrapped as if nothing had been asked: no.
function TW.Took(tooltip, lines, width, how)
    local got = safe(tooltip:GetWidth())
    if not got or got == 0 then return true end   -- (not known: as it is)
    if got < width - 8 or (how == "short" and got > width + 30) then return false end
    local inner = width - TW.PAD
    for _, l in ipairs(lines) do
        if l.need > inner * 1.3 then
            local row = l.fs and l.fs.GetStringWidth and safe(l.fs:GetStringWidth()) or 0
            return row == 0 or row >= inner * 0.8
        end
    end
    return true
end

-- On the side of its owner with room for it, and not over the mouse, now that its size is known.
local function place(tooltip, width, sw)
    local at = tooltip.GetAnchorType and safe(tooltip:GetAnchorType())
    if at == "ANCHOR_RIGHT" or at == "ANCHOR_LEFT" then
        local side = ns.TipBeside(owned[tooltip], at, width)
        if side ~= at and tooltip.SetAnchorType then tooltip:SetAnchorType(side); tooltip:Show() end
    elseif at == "ANCHOR_NONE" and tooltip.GetLeft then
        local cx, cy = (TW.cursor or GetCursorPosition)()
        local s = tooltip:GetEffectiveScale() or 1
        local l, b = safe(tooltip:GetLeft()), safe(tooltip:GetBottom())
        local x = TW.OffMouse(l, b, safe(tooltip:GetWidth()), safe(tooltip:GetHeight()), cx and cx / s, cy and cy / s, sw)
        if x then
            TW.seen.moved = TW.seen.moved + 1
            tooltip:ClearAllPoints()
            tooltip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, b)
        end
    end
end

-- The tooltip has its lines: as wide as they need. -> its width, and which of the three; nil: the game's, left alone
function TW.Fit(tooltip, fontAt)
    if theirs(tooltip) then
        if asked[tooltip] and not room[tooltip] then back(tooltip); tooltip:Show() end
        return nil
    end
    local lines = TW.Measure(tooltip, fontAt)
    if #lines == 0 then return nil end
    local sw, sh = TW.Screen(tooltip)
    local ctrl, seen = ns.hands.Ctrl(), TW.seen
    local width, how = TW.Pick(lines, { ctrl = ctrl, w = sw, h = sh })
    if asked[tooltip] ~= width then
        put(tooltip, width)
        tooltip:Show()   -- (the game sizes it as it shows)
        seen.after = seen.after + 1
    end
    if not TW.Took(tooltip, lines, width, how) then
        seen.again = seen.again + 1
        TW.Refill(tooltip, fontAt, width)
    else
        ns.FitTip(tooltip, fontAt, math.max(ns.TIP_MAX_W, width + TW.PAD), width)
    end
    kept[tooltip] = { ctrl = ctrl, width = width, how = how }
    seen[how] = seen[how] + 1
    seen.last = string.format("%s, %d asked, %d got, %d lines", how, width, safe(tooltip:GetWidth()) or 0, #lines)
    place(tooltip, width, sw)
    return width, how
end

local fitting = false
local function fit(tooltip)
    fitting = true
    local ok, err = pcall(TW.Fit, tooltip)
    fitting = false
    if not ok then
        pcall(back, tooltip)
        error(err, 0)
    end
end
-- Is it still the one Flow opened?
local function mine(tooltip)
    if owned[tooltip] == nil then return false end
    local ok, now = pcall(tooltip.GetOwner, tooltip)
    if ok and now == owned[tooltip] then return true end
    owned[tooltip], kept[tooltip] = nil, nil   -- (someone else's tooltip now)
    return false
end

local function hook(tooltip)
    if hooked[tooltip] or not tooltip.HookScript then return end
    hooked[tooltip] = true
    tooltip:HookScript("OnShow", function(self)
        if not fitting and mine(self) then ns.fallBack.Run("tipWidth", fit, self) end
    end)
    tooltip:HookScript("OnHide", function(self) owned[self], kept[self] = nil, nil; back(self) end)
    -- (A client whose tooltips don't say so: OnHide and the game's own SetOwner are enough.)
    pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(self) back(self) end)
end

-- A tooltip Flow opened for `owner`: as wide as its words need, and on the screen. (Every Flow tooltip goes through ns.Tip;
-- one that calls SetOwner itself calls this right after it.)
function ns.TipOwn(tooltip, owner)
    if not tooltip then return end
    owned[tooltip] = owner
    if tooltip.IsClampedToScreen and not tooltip:IsClampedToScreen() then pcall(tooltip.SetClampedToScreen, tooltip, true) end
    hook(tooltip)
    if not ns.fallBack.IsDown("tipWidth") then ns.fallBack.Try("tipWidth", put, tooltip, TW.Ask(tooltip)) end
end

-- Flow's lines are about to go under the game's (an item's tooltip), and Ctrl is held: room for them. texts: { words }.
-- By their letters, since they aren't in yet. It only ever asks for more. -> the width, or nil (none needed)
function TW.Room(tooltip, texts)
    if not (ns.hands.Ctrl() and tooltip and tooltip.SetMinimumWidth) or ns.fallBack.IsDown("tipWidth") then return nil end
    local most = 0
    for _, s in pairs(texts) do most = math.max(most, #ns.stepTip.Plain(s)) end
    local width = math.min(most * TW.LETTER + TW.PAD, TW.Cap(ns.TIP_WIDE, (TW.Screen(tooltip))))
    local now = tooltip.GetMinimumWidth and safe(tooltip:GetMinimumWidth()) or 0
    if width <= math.max(now, ns.TIP_WIDTH) then return nil end
    hook(tooltip)
    put(tooltip, width)
    room[tooltip] = true
    return width
end

-- Ctrl went down or up, and the mouse stays: the same tooltip, wider or not. (One whose words change too is filled again by
-- who shows it, and comes through OnShow.) -> how many
function TW.CtrlChanged()
    local ctrl, n = ns.hands.Ctrl(), 0
    for tooltip, k in pairs(kept) do
        if k.ctrl ~= ctrl and tooltip:IsShown() and mine(tooltip) then
            ns.fallBack.Run("tipWidth", fit, tooltip)
            n = n + 1
        end
    end
    return n
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if type(key) == "string" and key:find("CTRL") then TW.CtrlChanged() end
end)

-- For the diagnostics.
function TW.Lines()
    local s = TW.seen
    return { string.format("tooltips of Flow's: %d as small as their words, %d with room for sentences, %d wide (Ctrl, or too high); "
        .. "the width changed after the lines: %d, and didn't take (filled again): %d; moved off the mouse: %d; the last: %s",
        s.short, s.text, s.wide, s.after, s.again, s.moved, s.last or "none") }
end
