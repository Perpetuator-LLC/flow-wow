-------------------------------------------------------------------------------
-- Flow - UI/WaitMark.lua
-- (26.53.40) "Clicked, and it's coming": the mark on an icon whose click waits for something, such as a gear set
-- clicked in a fight. "Maybe it's glowing or indicating somehow that it is pending."
--
--   ns.ui.WaitMark(button, true)    a gold edge and glow round it, pulsing, and a small clock in its corner
--   ns.ui.WaitMark(button, false)   gone
--
-- The clock stands still and full: the mark never rests on colour or motion alone, and at the dimmest moment of the beat
-- it's still there. The beat is the one everything of Flow's pulses on (Pulse.lua); the gold is a gear set's own (the one
-- you wear has a thin, steady gold edge: this one is twice as thick, and outside it).
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.WAIT_COLOR = { 1, 0.82, 0 }
U.WAIT_EDGE = 2           -- pixels
U.WAIT_HALO = 1.75        -- the glow's size, in button widths
U.WAIT_CLOCK = "Interface\\Icons\\INV_Misc_PocketWatch_01"
U.WAIT_CLOCK_MIN = 12     -- pixels: it reads on the smallest icon

-- Pure: the clock's size on a button this wide.
function U.WaitClockSize(width) return math.max(U.WAIT_CLOCK_MIN, math.floor((width or 0) * 0.5)) end

local function build(b)
    local c, e = U.WAIT_COLOR, U.WAIT_EDGE
    local m = CreateFrame("Frame", nil, b)
    m:SetAllPoints()
    m:SetFrameLevel(b:GetFrameLevel() + 3)
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetPoint("TOPLEFT", -e, e); m.glow:SetPoint("BOTTOMRIGHT", e, -e)
    m.halo = m.glow:CreateTexture(nil, "ARTWORK")
    m.halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    m.halo:SetBlendMode("ADD")
    m.halo:SetVertexColor(c[1], c[2], c[3], 0.9)
    m.halo:SetPoint("CENTER")
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = m.glow:CreateTexture(nil, "OVERLAY")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(e) else t:SetWidth(e) end
        t:SetColorTexture(c[1], c[2], c[3], 1)
    end
    m.top = CreateFrame("Frame", nil, m)
    m.top:SetPoint("TOPRIGHT", e, e)
    m.top:SetFrameLevel(m:GetFrameLevel() + 3)
    m.top.back = m.top:CreateTexture(nil, "BACKGROUND")
    m.top.back:SetAllPoints()
    m.top.back:SetColorTexture(0, 0, 0, 1)
    m.clock = m.top:CreateTexture(nil, "ARTWORK")
    m.clock:SetPoint("TOPLEFT", 1, -1); m.clock:SetPoint("BOTTOMRIGHT", -1, 1)
    m.clock:SetTexture(U.WAIT_CLOCK)
    m.clock:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    m:Hide()
    return m
end

-- -> the mark (nil: it never had one)
function U.WaitMark(b, on)
    local m = b and b.flowWait
    if not on then
        if m and m:IsShown() then ns.pulse.Remove(m.glow); m:Hide() end
        return m
    end
    if not m then m = build(b); b.flowWait = m end
    local w, h = b:GetWidth(), b:GetHeight()
    m.halo:SetSize(w * U.WAIT_HALO, h * U.WAIT_HALO)
    local size = U.WaitClockSize(w)
    m.top:SetSize(size, size)
    if not m:IsShown() then ns.pulse.Add(m.glow); m:Show() end
    return m
end
-- Is it marked?
function U.Waits(b) return b ~= nil and b.flowWait ~= nil and b.flowWait:IsShown() and true or false end
