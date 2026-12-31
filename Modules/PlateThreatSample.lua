-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- (26.52.88) Flow Threat Bars: each thing the threat bar can say, on sample nameplates, so it can be seen before
-- the next dungeon. Drawn by the bar's own code (PlateThreatBar.lua B.Paint), with made-up numbers. (26.53.87: with the
-- numbers hidden, as in a dungeon, the bars are drawn the same way, so there's no second set of samples any more.)
-- /flow threat sample; shown by Flow Edit Mode too.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B = P.bar
local X = {}
P.sample = X

X.TITLE = "Flow Threat Bars"
X.W, X.COL, X.ROW, X.PLATE = 520, 254, 46, 110

-- What each sample shows. back: the threat behind, as a share of a full track (nil: none); vals: the bars in front;
-- dots: combo points { how many, a finisher is ready }.
X.ROWS = {
    { mode = "hold", tank = true, back = 0.80, vals = { 20, 12 }, says = "Yours, well ahead." },
    { mode = "hold", tank = true, back = 0.15, vals = { 30 },     says = "Yours, barely hit yet." },
    { mode = "hold", tank = true, back = 0.55, vals = { 82, 35 }, says = "Someone is getting close." },
    { mode = "hold", tank = true, back = 0.55, vals = { 95, 60 }, says = "About to lose it: hit this one." },
    { mode = "lost", tank = true, back = 0.55, vals = { 60 },     says = "On someone else. Blue fills the red: yours again." },
    { mode = "lost", tank = true, back = 0.30, vals = {},         says = "On someone else, and you haven't hit it." },
    { mode = "pull", back = 0.80, vals = { 35 }, dots = { 3, false }, says = "The tank has plenty: safe to hit." },
    { mode = "pull", back = 0.15, vals = { 40 }, dots = { 5, true },  says = "The tank has little on it yet." },
    { mode = "pull", back = 0.55, vals = { 82 }, says = "Careful." },
    { mode = "pull", back = 0.55, vals = { 94 }, says = "About to turn on you: stop." },
    { mode = "loose", vals = {},                 says = "The tank hasn't touched it." },
    { mode = "onyou", back = 0.55, vals = { 60 }, says = "It's on you. Blue fills the red: the tank has it back." },
}
-- What you can try at the top of the window, a line each: { label, options = { { key, words, tip, width }, ... }, get(), set(key) }.
-- Every one is one of a few, and every bar here is drawn again at once.
X.CHOICES = {
    { key = "style", label = ns.bars.CHOICE, get = function() return ns.bars.Style() end, set = function(k) ns.bars.Set(k) end,
      options = function()
          local out = {}
          for k, def in ns:Each("barStyle") do out[#out + 1] = { k, def.label, def.tip .. " " .. ns.bars.TIP } end
          return out
      end },
}
X.CHOICE_H, X.CHOICE_X, X.CHOICE_W = 18, 84, 84
function X.Top() return ns.theme.TITLE_H + 6 + #X.CHOICES * X.CHOICE_H + 6 end   -- where the samples' headings start

X.LINES = 6
X.TOP = 1000

X.NOTE = "Blue: the tank's threat, drawn to one scale on every enemy. In front: yours, or while you tank, the closest player's. Where the blue ends, the enemy turns. Dots: your combo points, green when a finisher is ready."

-- Pure: a sample as B.Read would have found it.
function X.Made(row)
    local r = { mode = row.mode, top = X.TOP, back = row.back and row.back * X.TOP, whole = false, past = false, n = #row.vals, vals = {}, has = {}, tankOn = row.back ~= nil }
    for i, v in ipairs(row.vals) do r.vals[i], r.has[i] = v, true end
    return r
end

function X.Fill()
    local f = X.frame
    if not f then return end
    for _, c in ipairs(f.choices) do
        c:Put(c.option[2], c.option[4] or X.CHOICE_W, c.choice.get() == c.option[1], { c.option[2], c.option[3] })
    end
    for i, p in ipairs(f.plates) do
        local row = X.ROWS[i]
        B.Paint(p.bar, X.Made(row), true)
        if p.dots then ns.plateCombo.Draw(p.dots, row.dots[1], 5, row.dots[2]); p.dots:Show() end
    end
end

local function plate(f, i)
    local row = X.ROWS[i]
    local col, line = row.tank and 0 or 1, (i - 1) % X.LINES
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(X.PLATE, 9)
    p:SetPoint("TOPLEFT", 14 + col * X.COL, -(X.Top() + 36 + line * X.ROW))
    p.name = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.name:SetPoint("BOTTOM", p, "TOP", 0, 2)
    p.name:SetText("Sample enemy")
    p.health = ns.ui.Bar(p, { area = "threat" })
    p.health:SetAllPoints(p)
    p.health:SetStatusBarColor(0.8, 0.1, 0.1)
    p.health:SetMinMaxValues(0, 100); p.health:SetValue(70)
    p.back = p:CreateTexture(nil, "BACKGROUND"); p.back:SetAllPoints(p); p.back:SetColorTexture(0, 0, 0, 0.8)
    p.bar = B.New(p)
    p.bar:SetHeight(B.TARGET_HEIGHT)
    p.bar:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 0, -B.DROP); p.bar:SetPoint("TOPRIGHT", p, "BOTTOMRIGHT", 0, -B.DROP)
    if row.dots then
        p.dots = ns.plateCombo.New(p)
        p.dots:SetPoint("TOP", p.bar, "BOTTOM", 0, -ns.plateCombo.DROP - 1)
    end
    p.says = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.says:SetPoint("LEFT", p, "RIGHT", 8, -4)
    p.says:SetWidth(X.COL - X.PLATE - 24)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

local function choiceRows(f)
    f.choices = {}
    for n, choice in ipairs(X.CHOICES) do
        local y = -(ns.theme.TITLE_H + 6 + (n - 1) * X.CHOICE_H)
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetPoint("TOPLEFT", 14, y - 3)
        l:SetText(choice.label)
        local x = X.CHOICE_X
        for _, o in ipairs(choice.options()) do
            local c = ns.ui.Check(f, { radio = true, onClick = function(self) self.choice.set(self.option[1]); X.Fill() end })
            c.choice, c.option = choice, o
            c:SetPoint("TOPLEFT", x, y)
            x = x + (o[4] or X.CHOICE_W)
            f.choices[#f.choices + 1] = c
        end
    end
end

local function build()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, X.Top() + 36 + X.LINES * X.ROW + 50)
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
        h:SetPoint("TOPLEFT", 14 + (i - 1) * X.COL, -X.Top())
        h:SetText(words)
    end
    choiceRows(f)
    f.plates = {}
    for i = 1, #X.ROWS do f.plates[i] = plate(f, i) end
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("BOTTOMLEFT", 14, 10); f.note:SetPoint("BOTTOMRIGHT", -14, 10)
    f.note:SetText(X.NOTE)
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
ns.bars.OnChange(function() if X.Shown() then X.Fill() end end)   -- (changed elsewhere: the lit one here follows)

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Threat bars on nameplates (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Each thing the bar under an enemy's health bar can say, tanking and not. Also /flow threat sample.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
