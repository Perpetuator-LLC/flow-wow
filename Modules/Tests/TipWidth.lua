-- Self-tests for how wide a tooltip of Flow's is (Modules/UI/TipWidth.lua, 26.53.257). Same harness as Modules/Tests.lua.
-- The tooltip stood in for does what the game's own code shows of the real one: SetOwner hides and empties it, emptying takes
-- the least width with it unless it was forced, and its size is made as it shows. The last test asks a real one.

local _, ns = ...
local with = ns.tests.With
local TW = ns.tipWidth
local LETTER = 6

-- stuck: a game where lines already in keep the width they were wrapped at.
local function model(stuck)
    local tt = { lines = {}, min = 0, scripts = {}, owner = nil, up = false, w = 0, h = 0, refills = 0 }
    local function run(what) for _, fn in ipairs(tt.scripts[what] or {}) do fn(tt) end end
    function tt:HookScript(what, fn) self.scripts[what] = self.scripts[what] or {}; table.insert(self.scripts[what], fn) end
    function tt:SetMinimumWidth(w, force) self.min, self.forced = w, force and true or false end
    function tt:GetMinimumWidth() return self.min end
    function tt:ClearLines()
        self.lines, self.refills = {}, self.refills + 1
        if not self.forced then self.min = 0 end
        run("OnTooltipCleared")
    end
    function tt:Hide() if self.up then self.up = false; self.owner = nil; run("OnHide") end end
    function tt:SetOwner(owner, anchor) self:Hide(); self:ClearLines(); self.owner, self.anchor = owner, anchor end
    function tt:GetOwner() return self.owner end
    function tt:GetAnchorType() return self.anchor end
    function tt:SetAnchorType(a) self.anchor = a end
    function tt:AddLine(s, r, g, b, wrap) self.lines[#self.lines + 1] = { s, r = r, g = g, b = b, wrap = wrap, at = self.min } end
    function tt:AddDoubleLine(l, r) self.lines[#self.lines + 1] = { l, r, at = self.min } end
    function tt:NumLines() return #self.lines end
    function tt:IsShown() return self.up end
    function tt:GetWidth() return self.w end
    function tt:GetHeight() return self.h end
    function tt:GetName() return nil end
    local function layout()
        local w = tt.min
        for _, l in ipairs(tt.lines) do
            local all = (#l[1] + #(l[2] or "")) * LETTER + 20
            w = math.max(w, l.wrap and math.min(all, 240) or all)   -- (one that wraps: no wider than the game's own width for them)
        end
        tt.w, tt.h = w, 20
        for _, l in ipairs(tt.lines) do
            local inner = (stuck and math.max(l.at, 240) or w) - 20
            local all = #l[1] * LETTER
            l.width = l.wrap and math.min(all, inner) or all
            tt.h = tt.h + (l.wrap and math.ceil(all / inner) or 1) * 14
        end
    end
    function tt:Show()
        local was = self.up
        self.up = true
        layout()
        if not was then run("OnShow") end
    end
    return tt
end
-- Its lines' font strings.
local function fonts(tt)
    return function(side, i)
        local l = tt.lines[i]
        local s = l and l[side == "Left" and 1 or 2]
        return { GetText = function() return s end, IsShown = function() return s ~= nil end, GetFont = function() return "f", 12 end,
            GetTextColor = function() return l.r or 1, l.g or 1, l.b or 1 end,
            GetUnboundedStringWidth = function() return #(s or "") * LETTER end, GetStringWidth = function() return l.width or 0 end }
    end
end
local OWNER = {}
local LONG = string.rep("Gather the skulls first. ", 8)     -- 200 letters
-- Opened the way any tooltip of Flow's is, its words in, and shown. ctrl: held
local function open(tt, lines, ctrl, anchor)
    ns.hands.stand = ctrl and { ctrl = true } or ns.hands.NOTHING
    with(ns, "TipsAtGameSpot", function() return false end, function() ns.Tip(OWNER, anchor or "ANCHOR_TOP", tt) end)
    for _, l in ipairs(lines) do
        if type(l) == "table" then tt:AddDoubleLine(l[1], l[2]) else tt:AddLine(l, 1, 1, 1, true) end
    end
    tt:Show()
end
-- (The fonts of a tooltip without a name: Fit is given them by standing in for Measure's and ReadLines' own way.
-- And a screen of the tests' own, 26.53.266: how wide a tooltip may be goes by yours.)
local SCREEN_W, SCREEN_H = 2133, 1200
local function fitted(tt, fn)
    local measure, read = TW.Measure, ns.TipReadLines
    with(TW, "Measure", function(a, f) return measure(a, f or fonts(tt)) end, function()
        with(ns, "TipReadLines", function(a, f) return read(a, f or fonts(tt)) end, function()
            with(TW, "Screen", function() return SCREEN_W, SCREEN_H, 1 end, fn)
        end)
    end)
end

ns:Register("test", "tooltip width: as small as its words, room for a sentence, wide with Ctrl or when it's too high", function(t)
    local screen = { w = 2133, h = 1200 }
    local function pick(need, ctrl, n, s)
        local lines = {}
        for i = 1, n or 1 do lines[i] = { need = need, h = 12 } end
        return TW.Pick(lines, { ctrl = ctrl, w = (s or screen).w, h = (s or screen).h })
    end
    local w, how = pick(100)
    t:ok(w == 120 and how == "short", "short words: no wider than they are, " .. w)
    w, how = pick(100, true)
    t:ok(w == 120 and how == "short", "with Ctrl too")
    w, how = pick(900)
    t:ok(w == ns.TIP_WIDTH and how == "text", "a sentence: room to read it")
    local letters = (w - TW.PAD) / TW.LETTER
    t:ok(letters >= 50 and letters <= 60, "50 to 60 letters a line: " .. letters)
    w, how = pick(900, true)
    t:ok(w == ns.TIP_WIDE and how == "wide", "Ctrl held: wide")
    letters = (w - TW.PAD) / TW.LETTER
    t:ok(letters >= 80 and letters <= 90, "80 to 90 letters a line: " .. letters)
    t:eq(pick(420, true), 440, "Ctrl and a line that needs less: no more than it needs")
    w, how = pick(900, false, 20)
    t:ok(how == "wide" and w == ns.TIP_WIDE, "higher than half the screen: wide by itself")
    t:eq(pick(900, true, 1, { w = 1024, h = 768 }), 409, "never more than 40% of the screen")
    local big = TW.Pick({ { need = 900, h = 18 } }, { w = 2133, h = 1200 })
    t:eq(big, ns.TIP_WIDTH * 1.5, "bigger letters: as many of them on a line")
end)

ns:Register("test", "tooltip width: its share of the screen is counted in the tooltip's own units, at any UI scale", function(t)
    local ui, sw, sh = UIParent:GetEffectiveScale(), UIParent:GetWidth(), UIParent:GetHeight()
    local function at(scale) return TW.Screen({ GetEffectiveScale = function() return scale end }) end
    local w, h = at(ui)
    t:near(w, sw, 0.5, "the screen's own scale: as wide as it says")
    t:near(h, sh, 0.5, "and as high")
    t:near((at(ui * 2)), sw / 2, 0.5, "one drawn twice as big: half as much room")
    t:near((TW.Screen({})), sw, 0.5, "one that doesn't say: the screen's own scale")
    t:near((TW.Screen(nil)), sw, 0.5, "none yet: the same")
    with(TW, "Screen", function() return 1024, 768 end, function() t:eq(TW.Ask({}), ns.TIP_WIDTH, "a small screen: a sentence has its room") end)
    with(TW, "Screen", function() return 800, 600 end, function() t:eq(TW.Ask({}), 320, "a tiny one: 40% of it") end)
end)

ns:Register("test", "tooltip width: never over the mouse, beside it on the side with room", function(t)
    t:eq(TW.OffMouse(100, 100, 300, 200, 50, 150, 2000), nil, "beside it already: it stays")
    t:eq(TW.OffMouse(100, 100, 300, 200, 200, 350, 2000), nil, "over its top: it stays")
    t:eq(TW.OffMouse(100, 100, 300, 200, 200, 150, 2000), 200 + TW.OFF, "over the mouse: to its right")
    t:eq(TW.OffMouse(1600, 100, 400, 200, 1700, 150, 2000), 1700 - TW.OFF - 400, "the screen ends there: to its left")
    t:eq(TW.OffMouse(0, 100, 600, 200, 300, 150, 700), nil, "no room on either: it stays")
    t:eq(TW.OffMouse(nil, nil, 600, 200, 300, 150, 700), nil, "its place isn't known: it stays")
    -- One that stands where Flow put it is moved there, in the tooltip's own units.
    local tt = model()
    local at
    function tt:GetLeft() return 100 end
    function tt:GetBottom() return 50 end
    function tt:GetEffectiveScale() return 1 end
    function tt:ClearAllPoints() at = nil end
    function tt:SetPoint(_, _, _, x, y) at = { x, y } end
    fitted(tt, function()
        with(TW, "cursor", function() return 150, 60 end, function() open(tt, { LONG }, false, "ANCHOR_NONE") end)
    end)
    t:ok(at and at[1] == 150 + TW.OFF and at[2] == 50, "moved off the mouse, no higher or lower")
    tt:Hide()
end)

ns:Register("test", "tooltip width: given after its owner, changed by Ctrl at once, and given back", function(t)
    local tt = model()
    fitted(tt, function()
        open(tt, { "Grim Message", LONG })
        t:eq(tt.w, ns.TIP_WIDTH, "a sentence: room (it was asked for before SetOwner, which took it)")
        local rows = tt.h
        open(tt, { "Grim Message", LONG }, true)
        t:eq(tt.w, ns.TIP_WIDE, "opened again while it was up, Ctrl held: wide (the game hides it first)")
        t:ok(tt.h < rows, "and less high")
        -- Ctrl let go, the mouse still: nobody fills it again.
        local fills = tt.refills
        ns.hands.stand = ns.hands.NOTHING
        t:ok(TW.CtrlChanged() >= 1 and tt.w == ns.TIP_WIDTH, "Ctrl let go: back to the usual at once")
        ns.hands.stand = { ctrl = true }
        TW.CtrlChanged()
        t:eq(tt.w, ns.TIP_WIDE, "and down again: wide")
        t:eq(tt.refills, fills, "its lines weren't touched for it")
        local shows = 0
        with(tt, "Show", function() shows = shows + 1 end, function() TW.CtrlChanged() end)
        t:eq(shows, 0, "Ctrl as it was: nothing to do")
        tt:Hide()
        t:ok(tt.min == 0 and TW.Asked(tt) == nil, "closed: no width left on it")
        -- The game's own next.
        tt:SetOwner({}, "ANCHOR_RIGHT")
        tt:AddLine(LONG, 1, 1, 1, true)
        tt:Show()
        t:eq(tt.w, 240, "the game's tooltip after it: as the game makes it")
        ns.hands.stand = ns.hands.NOTHING
        TW.CtrlChanged()
        t:eq(tt.w, 240, "Ctrl changes nothing of it")
        tt:Hide()
        open(tt, { "Vendor" })
        t:eq(tt.w, 6 * LETTER + 20, "short words: a small tooltip")
        tt:Hide()
        -- Emptied by the game without a hide, and an error before it shows.
        with(ns, "TipsAtGameSpot", function() return false end, function() ns.Tip(OWNER, "ANCHOR_TOP", tt) end)
        t:eq(tt.min, ns.TIP_WIDTH, "asked for before the lines, as the game's own windows do")
        t:eq(tt.forced, false, "never forced: what the game empties has no width left")
        tt:SetOwner({}, "ANCHOR_RIGHT")
        t:ok(tt.min == 0 and TW.Asked(tt) == nil, "never shown, for an error: the next one starts with none")
    end)
end)

ns:Register("test", "tooltip width: where it doesn't take after the lines are in, they go in again", function(t)
    local tt = model(true)
    fitted(tt, function()
        local again = TW.seen.again
        open(tt, { "Grim Message", LONG, { "Hand in", "two zones away" } })
        t:ok(tt.w == ns.TIP_WIDTH and TW.seen.again == again, "asked for before the lines: no need")
        ns.hands.stand = { ctrl = true }
        TW.CtrlChanged()
        t:eq(TW.seen.again, again + 1, "Ctrl on a game that leaves them wrapped as they were: seen")
        t:eq(tt.lines[2].at, ns.TIP_WIDE, "and the lines are in again, at the new width")
        t:ok(#tt.lines == 3 and tt.lines[3][2] == "two zones away", "every one, both halves of a double line")
        t:eq(TW.Asked(tt), ns.TIP_WIDE, "the width is still Flow's to give back")
        tt:Hide()
        t:eq(tt.min, 0, "and given back")
    end)
end)

ns:Register("test", "tooltip width: an item's tooltip is the game's, and only Flow's own lines there ask, with Ctrl", function(t)
    local tt = model()
    function tt:GetItem() return "Linen Cloth", "item:2589" end
    fitted(tt, function()
        open(tt, { LONG }, true)
        t:ok(tt.min == 0 and tt.w == 240, "an item's: as the game makes it, Ctrl or not")
        tt:ClearLines()
        ns.hands.stand = ns.hands.NOTHING
        t:eq(TW.Room(tt, { LONG }), nil, "Flow's lines under it, no Ctrl: no wider")
        ns.hands.stand = { ctrl = true }
        t:eq(TW.Room(tt, { "Score 12" }), nil, "short lines: no wider")
        t:eq(TW.Room(tt, { "|cff999999" .. LONG .. "|r" }), ns.TIP_WIDE, "sentences and Ctrl: room")
        tt:Hide()
        tt:SetOwner({}, "ANCHOR_RIGHT")
        t:eq(tt.min, 0, "gone with it")
    end)
end)

ns:Register("test", "tooltip width: beside what you point at, on the other side when it gets too wide for this one", function(t)
    local tt = model()
    local sw, side = SCREEN_W, ns.TipSide
    local s = UIParent:GetEffectiveScale()
    local owner = { GetEffectiveScale = function() return s end }
    function owner:GetLeft() return sw - ns.TIP_WIDTH - 130 end
    function owner:GetRight() return sw - ns.TIP_WIDTH - 30 end
    local anchor
    fitted(tt, function()
        with(ns, "TipSide", function(l, r, _, need, want) return side(l, r, sw, need, want) end, function()
            with(ns, "TipsAtGameSpot", function() return false end, function()
                ns.Tip(owner, "ANCHOR_RIGHT", tt)
                tt:AddLine(LONG, 1, 1, 1, true)
                tt:Show()
                anchor = tt.anchor
                ns.hands.stand = { ctrl = true }
                TW.CtrlChanged()
            end)
        end)
    end)
    t:eq(anchor, "ANCHOR_RIGHT", "room on the right: there")
    t:eq(tt.anchor, "ANCHOR_LEFT", "wide with Ctrl, past the screen's edge there: on the left")
    tt:Hide()
end)

ns:Register("test", "tooltip width: an error in it leaves the game's own tooltip, with its words", function(t)
    local tt = model()
    fitted(tt, function()
        ns.fallBack.OnPurpose(function()
            with(TW, "Pick", function() error("broken on purpose", 0) end, function() open(tt, { LONG }) end)
        end)
        t:ok(tt.up and #tt.lines == 1, "it shows, its words in it")
        t:ok(tt.min == 0 and TW.Asked(tt) == nil, "and no width of Flow's left on it")
        ns.fallBack.OnPurpose(function() ns.fallBack.Fail("tipWidth", "broken on purpose") end)
        -- (Nothing was asked for then, so it was only noted. Once more with one up.)
        open(tt, { LONG })
        ns.fallBack.OnPurpose(function() ns.fallBack.Fail("tipWidth", "broken on purpose") end)
        t:ok(ns.fallBack.IsDown("tipWidth") and tt.min == 0, "too many: the game's own width, until a /reload")
        open(tt, { LONG })
        t:ok(tt.up and tt.min == 0 and tt.w == 240, "Flow's tooltips go on, as narrow as the game makes them")
        tt:Hide()
    end)
end)

ns:Register("test", "tooltip width: a real tooltip does what the code goes by", function(t)
    local tt = _G.FlowTestTooltip or CreateFrame("GameTooltip", "FlowTestTooltip", UIParent, "GameTooltipTemplate")
    tt:SetOwner(UIParent, "ANCHOR_NONE")
    tt:SetPoint("CENTER")
    ns.TipOwn(tt, UIParent)
    tt:AddLine("Grim Message")
    tt:AddLine(string.rep(LONG, 2), 1, 1, 1, true)
    tt:Show()
    if tt:NumLines() ~= 2 or not _G.FlowTestTooltipTextLeft2 then t:ok(true, "(no tooltips here)") return end
    local most = UIParent:GetWidth() * TW.SHARE
    t:near(tt:GetWidth(), math.min(ns.TIP_WIDTH, most), 25, "as wide as asked for")
    local rows = tt:GetHeight()
    ns.hands.stand = { ctrl = true }
    TW.CtrlChanged()
    t:near(tt:GetWidth(), math.min(ns.TIP_WIDE, most), 25, "Ctrl, while it's up: wide")
    t:ok(tt:GetHeight() < rows or most < ns.TIP_WIDTH, "and its lines go along: less high")
    tt:Hide()
    t:near(tt:GetMinimumWidth(), 0, 0.5, "closed: none left")
end)
