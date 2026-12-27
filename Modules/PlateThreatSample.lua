-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- (26.52.88) Flow Threat Bars: each thing the threat bar can say, on sample nameplates, so it can be seen before
-- the next dungeon. Drawn by the bar's own code (PlateThreatBar.lua B.Paint), with made-up numbers. The tick
-- draws them the way they come when the game hides the numbers. /flow threat sample; shown by Flow Edit Mode too.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B = P.bar
local X = {}
P.sample = X

X.TITLE = "Flow Threat Bars"
X.W, X.COL, X.ROW, X.PLATE = 500, 244, 52, 110

-- What each sample shows. others: the others' shares (the longest is the closest one); says: beside it.
X.ROWS = {
    { tank = true,  holds = true,  mine = 100, others = { 48, 22 }, name = "Ana",  says = "It's on you. Nobody is close." },
    { tank = true,  holds = true,  mine = 100, others = { 81, 35 }, name = "Ana",  says = "Someone is getting close." },
    { tank = true,  holds = true,  mine = 100, others = { 95, 60 }, name = "Ana",  says = "About to lose it: hit this one." },
    { tank = true,  holds = false, mine = 64,  others = { 100, 40 }, says = "On someone else. Full: it's yours again." },
    { tank = false, holds = false, mine = 45,  others = { 100, 20 }, says = "Your threat is well under." },
    { tank = false, holds = false, mine = 82,  others = { 100, 20 }, says = "Careful." },
    { tank = false, holds = false, mine = 94,  others = { 100, 20 }, says = "About to pull it: stop." },
    { tank = false, holds = true,  mine = 100, others = { 70, 20 }, name = "Ana", says = "It's on you. Full: the tank has it back." },
}

-- Pure: a sample as B.Read would have found it. hidden: the way it comes while the game hides the numbers, told by `way`.
function X.Made(row, hidden, way)
    local r = { tank = row.tank, mine = row.mine, tanking = row.holds, vals = {}, has = {}, n = #row.others, listed = #row.others, way = "read" }
    for i, v in ipairs(row.others) do r.vals[i], r.has[i] = v, true end
    if hidden then
        r.way, r.plain, r.mineHidden = way, false, true
        return r
    end
    r.mode, r.plain = B.Mode(row.tank, row.holds, false), true
    if B.OfOthers(r.mode) then r.closest, r.name = math.max(unpack(row.others)), row.name end
    return r
end
-- The way a hidden "is it on you" would be told on this game.
function X.HiddenWay()
    B.Calibrate()
    return B.PickWay(false, false, B.can.alpha ~= false, B.can.curve ~= false, false)
end

function X.Fill()
    local f = X.frame
    if not f then return end
    local way = X.HiddenWay()
    for i, p in ipairs(f.plates) do B.Paint(p.bar, X.Made(X.ROWS[i], X.hidden, way)) end
    f.tick:Put("As in a dungeon, where the game hides the numbers", X.W - 24, X.hidden, { "As in a dungeon",
        "The game lets Flow draw a hidden number but not read it. So the bars look the same, with no name and no figure for the others." })
    f.note:SetText(X.hidden and way == "two" and "This game doesn't let Flow tell whose the mob is while numbers are hidden: tanking, two thin bars, yours above and the others' below."
        or X.hidden and "No names here: the longest bar is the closest player."
        or "Full always means: about to switch.")
end

local function plate(f, i)
    local row = X.ROWS[i]
    local col, line = row.tank and 0 or 1, (i - 1) % 4
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(X.PLATE, 9)
    p:SetPoint("TOPLEFT", 14 + col * X.COL, -(ns.theme.TITLE_H + 40 + line * X.ROW))
    p.name = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.name:SetPoint("BOTTOM", p, "TOP", 0, 2)
    p.name:SetText("Sample enemy")
    p.health = CreateFrame("StatusBar", nil, p)
    p.health:SetAllPoints(p)
    p.health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    p.health:SetStatusBarColor(0.8, 0.1, 0.1)
    p.health:SetMinMaxValues(0, 100); p.health:SetValue(70)
    p.back = p:CreateTexture(nil, "BACKGROUND"); p.back:SetAllPoints(p); p.back:SetColorTexture(0, 0, 0, 0.8)
    p.bar = B.New(p)
    p.bar:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 0, -B.DROP); p.bar:SetPoint("TOPRIGHT", p, "BOTTOMRIGHT", 0, -B.DROP)
    p.says = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.says:SetPoint("LEFT", p, "RIGHT", 8, -4)
    p.says:SetWidth(X.COL - X.PLATE - 24)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

local function build()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, ns.theme.TITLE_H + 40 + 4 * X.ROW + 46)
    f:SetPoint("CENTER", 0, 120)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, X.TITLE, "Interface\\Icons\\Ability_Physical_Taunt")
    local at = ns.db.plateThreat.samplePoint
    if at then f:ClearAllPoints(); f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.plateThreat end, "samplePoint"), true)
    tinsert(UISpecialFrames, "FlowThreatBars")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    for i, words in ipairs({ "Tanking", "Not tanking" }) do
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 14 + (i - 1) * X.COL, -(ns.theme.TITLE_H + 6))
        h:SetText(words)
    end
    f.plates = {}
    for i = 1, #X.ROWS do f.plates[i] = plate(f, i) end
    f.tick = ns.ui.Check(f, { onClick = function(c) X.hidden = c:GetChecked() and true or false; X.Fill() end })
    f.tick:SetPoint("BOTTOMLEFT", 10, 28)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("BOTTOMLEFT", 14, 8); f.note:SetPoint("BOTTOMRIGHT", -14, 8)
    f.note:SetJustifyH("LEFT")
    f:SetScript("OnHide", function(self)
        for _, p in ipairs(self.plates) do B.Off(p.bar) end   -- (nothing left pulsing)
    end)
    f:Hide()
    return f
end

function X.Shown() return X.frame ~= nil and X.frame:IsShown() end
function X.Show(on)
    if not on then
        if X.frame then X.frame:Hide() end
        return
    end
    X.frame = X.frame or build()
    X.frame:Show()
    X.Fill()
end
function X.Toggle() X.Show(not X.Shown()) end

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Threat bars on nameplates (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Each thing the bar under an enemy's health bar can say, tanking and not. Also /flow threat sample.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
