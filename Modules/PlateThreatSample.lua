-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- (26.52.88) Flow Threat Bars: each thing the threat bar can say, on sample nameplates, so it can be seen before
-- the next dungeon. (26.53.99) The samples are Flow's own slim nameplates, drawn by their own code (PlateSlim.lua) with
-- made-up numbers, and the window is where you try things: the style of the bars, the sizes, how combo points look, what a
-- cast looks like, the threat in numbers. Each changes every sample at once, and the real ones when you use them.
-- /flow threat sample; shown by Flow Edit Mode too.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B, S, O = P.bar, ns.plateSlim, ns.plateOwn
local X = {}
P.sample = X

X.TITLE = "Flow Threat Bars"
X.W, X.COL, X.ROW = 664, 324, 34

-- What each sample shows. back: the threat behind, as a share of a full track (nil: none); vals: the bars in front;
-- dots: combo points { how many, a finisher is ready }; target: this one is your target (one in each column, and the ones
-- with combo points: only your target has them). hp: its health, of how much.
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
X.HP = { { 2010, 2010 }, { 1902, 2010 }, { 1249, 2010 }, { 12345, 45600 }, { 640, 1880 }, { 1880, 1880 },
    { 1249, 2010 }, { 187, 2010 }, { 1500, 1920 }, { 123456, 456000 }, { 2010, 2010 }, { 95, 1880 } }
for i, row in ipairs(X.ROWS) do
    row.hp = X.HP[i]
    row.target = row.dots ~= nil or i == 3 or i == 4 or i == 10
end
X.LINES = 6
X.TOP = 1000
X.CAST_SECS = 3

X.NOTE = "Blue: the tank's threat, drawn to one scale on every enemy. In front: yours, or while you tank, the closest player's. Where the blue ends, the enemy turns. Combo points turn green when a finisher is ready. The brighter samples are your target, with its numbers. Without the tick above, the bar stands under the health bar of the game's own nameplates."

-------------------------------------------------------------------------------
-- What you can try: a line for each choice, then the ticks
-------------------------------------------------------------------------------
-- { key, label, options() = { { key, words, tip, width }, ... }, get(), set(key) }
local function listed(list, tip)
    return function()
        local out = {}
        for i, d in ipairs(list) do out[i] = { d.key, d.label, d.tip or tip } end
        return out
    end
end
X.CHOICES = {
    { key = "style", label = ns.bars.CHOICE, get = function() return ns.bars.Style() end, set = function(k) ns.bars.Set(k) end,
      options = function()
          local out = {}
          for k, def in ns:Each("barStyle") do out[#out + 1] = { k, def.label, def.tip .. " " .. ns.bars.TIP } end
          return out
      end },
    { key = "size", label = "Sizes", get = function() return S.Size().key end, set = function(k) S.Choose("size", k) end,
      options = listed(S.SIZES, "How high health, threat and combo points are, in that order. Always whole pixels of your screen, never less than one.") },
    { key = "combo", label = "Combo points", get = function() return S.Look() end, set = function(k) S.Choose("combo", k) end,
      options = listed(S.LOOKS) },
    { key = "numbers", label = "Numbers", get = function() return S.Numbers() end, set = function(k) S.Choose("numbers", k) end,
      options = listed(S.NUMBERS) },
}
X.casting = false       -- the samples cast (only while the window is looked at)
X.TICKS = {
    { key = "casting", label = "Casting", width = 90, tip = "Shows every sample casting. Amber can be interrupted, grey can't. The seconds left stand where its health was.",
      get = function() return X.casting end, set = function(on) X.casting = on end },
    { key = "use", label = "Use these nameplates", width = 300, words = "Use these nameplates (not checked in game yet)", tip = O.TIP,
      get = function() return ns.db.plateOwn.on == true end, set = function(on) O.Set(on) end },
}
X.CHOICE_H, X.CHOICE_X, X.CHOICE_W, X.TICK_H = 18, 100, 96, 24
function X.TicksAt() return ns.theme.TITLE_H + 6 + #X.CHOICES * X.CHOICE_H + 2 end
function X.Top() return X.TicksAt() + X.TICK_H + 6 end                 -- where the samples' headings start

-- Pure: a sample as B.Read would have found it.
function X.Made(row)
    local r = { mode = row.mode, top = X.TOP, back = row.back and row.back * X.TOP, whole = false, past = false, n = #row.vals, vals = {}, has = {}, tankOn = row.back ~= nil }
    for i, v in ipairs(row.vals) do r.vals[i], r.has[i] = v, true end
    return r
end

-- A made-up cast, again and again while the tick is on.
local function castAgain(f)
    local now = GetTime() * 1000
    local locked = f.index % 2 == 0
    S.Cast(f, { name = locked and "Can't be interrupted" or "Can be interrupted", start = now, finish = now + X.CAST_SECS * 1000, channel = false,
        locked = locked, after = function(g) if X.casting and X.Shown() then castAgain(g) end end })
end

function X.Fill()
    local f = X.frame
    if not f then return end
    for _, c in ipairs(f.choices) do
        c:Put(c.option[2], c.option[4] or X.CHOICE_W, c.choice.get() == c.option[1], { c.option[2], c.option[3] })
    end
    for _, c in ipairs(f.ticks) do
        c:Put(c.tick.words or c.tick.label, c.tick.width, c.tick.get(), { c.tick.label, c.tick.tip })
    end
    for i, p in ipairs(f.plates) do
        local row = X.ROWS[i]
        if X.casting and not S.Casting(p) then castAgain(p) elseif not X.casting then S.CastOver(p) end
        local r = X.Made(row)
        B.Paint(p.bar, r, row.target)
        S.Threat(p, r)
        if row.dots then S.Combo(p, row.dots[1], 5, row.dots[2]) end
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function plate(f, i)
    local row = X.ROWS[i]
    local col, line = row.tank and 0 or 1, (i - 1) % X.LINES
    local p = S.New(f)
    p.index = i
    S.Wide(p, math.max(90, math.min(140, O.Wide())))
    p:SetPoint("TOPLEFT", 14 + col * X.COL, -(X.Top() + 34 + line * X.ROW))
    S.Name(p, "Sample enemy", "")
    p.tell = function(q) S.Health(q, nil, row.hp[1], row.hp[2]) end
    S.Target(p, row.target)
    p.tell(p)
    S.Color(p, S.HOSTILE)
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    p.says = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.says:SetPoint("LEFT", p, "RIGHT", 34, 2)        -- (past the threat in numbers)
    p.says:SetWidth(X.COL - p.wide - 44)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

local function choiceRows(f)
    f.choices, f.ticks = {}, {}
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
    local x = 11
    for _, tick in ipairs(X.TICKS) do
        local c = ns.ui.Check(f, { onClick = function(self) self.tick.set(not self.tick.get()); X.Fill() end })
        c.tick = tick
        c:SetPoint("TOPLEFT", x, -X.TicksAt())
        x = x + tick.width
        f.ticks[#f.ticks + 1] = c
    end
end

local function build()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, X.Top() + 34 + X.LINES * X.ROW + 54)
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
        X.casting = false
        for _, p in ipairs(self.plates) do B.Off(p.bar); S.CastOver(p) end   -- (nothing left pulsing or running)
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
-- (Changed elsewhere: what's lit here follows.)
local function follow() if X.Shown() then X.Fill() end end
ns.bars.OnChange(follow)
S.OnChange(follow)

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Nameplates and threat bars (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Each thing Flow's bars on an enemy's nameplate can say, tanking and not, and the looks to choose from. Also /flow threat sample.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
