-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- Flow Unit Frames: the one window for Flow's nameplates and its unit frames (26.53.148), with samples of both and every choice.
-- It was Flow Threat Bars (26.52.88): each thing the threat bar can say, on sample nameplates, so it can be seen before
-- the next dungeon. (26.53.99) The samples are Flow's own slim nameplates, drawn by their own code (PlateSlim.lua) with
-- made-up numbers, and the window is where you try things: the style of the bars, the sizes, how combo points look, what a
-- cast looks like, the threat in numbers. Each changes every sample at once, and the real ones when you use them.
-- (26.53.147) A third column: what can stand beside one (PlateSquare.lua), for a made-up you of level X.MINE. (26.53.153) Five
-- choices, "We don't want to overdo it": level, gap, size, picture, numbers.
-- /flow frames, /flow plates config or /flow threat config; shown by Flow Edit Mode too.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B, S, O, Q = P.bar, ns.plateSlim, ns.plateOwn, ns.plateSquare
local X = {}
P.sample = X

X.TITLE = "Flow Unit Frames"
X.COL, X.ROW, X.MORE = 330, 42, 44          -- (the third column is wider by MORE)
X.W = 14 + 3 * X.COL + X.MORE
X.ROOM = { 20, 20, 50 }        -- at the left of each column's plates: the level, and in the third everything there can be
X.SHRINK = 0.84                -- the big size, in rows of this height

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
    -- What stands beside one. level, class, mark, todo, now: what it is and what you want of it (level X.MINE, normal, nothing).
    -- unit: whose picture stands in for your target's; always: it casts whether the others do or not; notch: where a finishing
    -- blow starts; size and own: what it always has, whatever you chose, so that each look can be seen without a click; ground: on a
    -- bit of grass (the dark behind a sign can't be seen on a dark window); drop: this much lower (a big one is higher than its row).
    { left = true, level = 37, unit = "player", target = true, own = { picture = function() return X.Pictured() end },
      says = "Your target, an easy one: green, its number and the line round its picture." },
    { left = true, level = 42, class = "elite", says = "Elite: the gold dragon." },
    { left = true, level = 39, class = "rare", todo = { kind = "item", label = "2/6" }, says = "Rare: the silver star. Drops something you need, if it's in your way." },
    { left = true, level = 43, class = "rareelite", says = "Rare elite: the dragon in silver." },
    { left = true, level = -1, class = "worldboss", says = "A boss, or a level the game won't say." },
    { left = true, level = 42, class = "elite", mark = 8, own = { level = "soft" }, ground = true, says = "Level, Soft circle: dark behind each sign, here with a raid mark." },
    { left = true, level = 45, unit = "player", target = true, own = { picture = function() return X.Pictured() end }, todo = { kind = "kill", label = "3/10" }, now = "route",
      says = "A hard one: red. Kill it for the step you're on." },
    { left = true, level = 42, class = "elite", mark = 7, todo = { kind = "kill", label = "3/10" }, now = "route", says = "All of it at once." },
    { left = true, level = 42, class = "elite", unit = "player", target = true, always = true, notch = 0.20, own = { picture = function() return X.Pictured() end }, todo = { kind = "kill", label = "3/10" }, now = "route",
      says = "The same one as your target. Thin line: Execute." },
    { left = true, level = 42, class = "elite", target = true, always = true, size = S.BIG, own = { written = "both" }, mode = "pull", back = 0.80, vals = { 35 }, drop = 6,
      says = "Size, Big: the words in the bars. Health as Both." },
    { left = true, level = -1, class = "worldboss", target = true, always = true, size = S.BIG, own = { written = "split" }, mode = "pull", back = 0.55, vals = { 82 }, drop = 16,
      says = "Big, a boss. Health as Split: the amount over the bar, the percent in it." },
}
-- The sample with your target's picture has one before you chose any, too.
function X.Pictured()
    local kind = S.PictureKind()
    return kind == "none" and "still" or kind
end
X.MINE, X.RANGE = 40, 8
X.HP = { { 2010, 2010 }, { 1902, 2010 }, { 1249, 2010 }, { 12345, 45600 }, { 640, 1880 }, { 1880, 1880 },
    { 1249, 2010 }, { 187, 2010 }, { 1500, 1920 }, { 123456, 456000 }, { 2010, 2010 }, { 95, 1880 },
    { 1900, 1900 }, { 6800, 6800 }, { 1700, 1850 }, { 5210, 6100 }, { 190000, 200000 }, { 6100, 6100 }, { 4100, 6100 }, { 5900, 6400 },
    { 980, 6100 }, { 3900, 6100 }, { 98000, 200000 } }
for i, row in ipairs(X.ROWS) do
    row.hp = row.hp or X.HP[i]
    row.target = row.target or row.dots ~= nil or i == 3 or i == 4 or i == 10
end
X.LINES, X.LEFTS = 6, #X.ROWS - 12       -- how many stand under each other, in the first two columns and in the third
-- (26.53.188) Everybody else, under the first two columns: who (PlateSlim.lua, S.Who), name, class and how the game says they feel about you.
X.NOTE_H, X.PAIRS = 50, 3                -- the note's room over them, and how many under each other
X.ELSE = "Everyone else"
for _, row in ipairs({
    { who = "friend", name = "Sample friend", class = "PRIEST", hp = { 1180, 2010 }, target = true, heal = 420, says = "A friend, your target: its numbers, and lighter the healing on its way." },
    { who = "friend", name = "Sample friend", class = "WARRIOR", hp = { 2400, 2400 }, says = "A friend: no threat, no points, no colours for how hard." },
    { who = "foe", name = "Sample player", class = "ROGUE", level = 42, hp = { 1500, 1920 }, says = "A player you can fight: the name in red." },
    { who = "calm", name = "Sample innkeeper", hp = { 2100, 2100 }, level = 30, todo = { kind = "talk" }, now = "route", says = "In a town: level and name, here with a quest's sign." },
    { who = "calm", name = "Sample pet", hp = { 610, 1400 }, says = "A friend's pet or one of a town, hurt: then it has a bar." },
    { who = "friend", name = "Sample player", class = "PALADIN", feels = 2, hp = { 2200, 2200 }, says = "Of the other side, and you can't fight: a yellow name." },
}) do
    row.vals, row.target = {}, row.target or false
    X.ROWS[#X.ROWS + 1] = row
end
X.OTHERS = #X.ROWS - 12 - X.LEFTS
X.TOP = 1000
X.CAST_SECS = 3
X.GRASS = { 0.36, 0.44, 0.24 }

X.NOTE = "Blue: the tank's threat, drawn to one scale on every enemy. In front: yours, or while you tank, the closest player's. Where the blue ends, the enemy turns. Combo points turn green when a finisher is ready. The brighter samples are your target, with its numbers. A big one is drawn a little smaller here than it will be, but for the last two. With the game's own nameplates, the bar stands under the health bar of the game's own nameplates."

-------------------------------------------------------------------------------
-- What you can try: a line for each choice, then the ticks
-------------------------------------------------------------------------------
-- { key, label, options() = { { key, words, tip, width }, ... }, get(), set(key) }
-- (The first and the gap are the unit frames' too: UI/Style.lua.)
local function listed(list, tip)
    return function()
        local out = {}
        for i, d in ipairs(list) do out[i] = { d.key, d.label, d.tip or tip, d.width } end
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
    { key = "level", label = "Level", get = function() return S.Level() end, set = function(k) S.Choose("level", k) end,
      options = listed(S.LEVELS) },
    { key = "gap", label = "Gap", get = function() return S.Gap() end, set = function(k) S.Choose("gap", k) end,
      options = listed(S.GAPS) },
    { key = "size", label = "Size", get = function() return S.Size().key end, set = function(k) S.Choose("size", k) end,
      options = listed(S.SIZES, "How high health, threat and combo points are, in that order. Always whole pixels of your screen, never less than one.") },
    { key = "combo", label = "Combo points", get = function() return S.Look() end, set = function(k) S.Choose("combo", k) end,
      options = listed(S.LOOKS) },
    { key = "numbers", label = "Numbers", get = function() return S.Numbers() end, set = function(k) S.Choose("numbers", k) end,
      options = listed(S.NUMBERS) },
    { key = "written", label = "Health as", get = function() return S.Written() end, set = function(k) S.Choose("written", k) end,
      options = listed(S.WRITTEN) },
    { key = "picture", label = "Picture", get = function() return S.PictureKind() end, set = function(k) S.Choose("picture", k) end,
      options = listed(S.PICTURES) },
}
X.casting = false       -- the samples cast (only while the window is looked at)
X.TICKS = {
    { key = "casting", label = "Casting", width = 90, tip = "Shows every sample casting. Amber can be interrupted, grey can't. The spell takes the name's place, with its seconds behind it.",
      get = function() return X.casting end, set = function(on) X.casting = on end },
    { key = "use", label = "Use these nameplates", width = 170, tip = O.TIP, get = function() return O.Chosen() end, set = function(on) O.Set(on) end },
    { key = "all", label = O.WHOSE[1].label, width = 86, radio = true, tip = function() return O.WhoseTip("all") end, get = O.Everyone, set = function() O.SetWhose("all") end },
    { key = "enemies", label = O.WHOSE[2].label, width = 116, radio = true, tip = function() return O.WhoseTip("enemies") end, get = function() return not O.Everyone() end, set = function() O.SetWhose("enemies") end },
    { key = "threat", label = "Threat line", width = 120, tip = "The thin line under the health: who has how much threat, in a group and in a fight. Off, the game's own nameplates have none of Flow's either.",
      get = function() return P.On() end, set = function(on) P.Set(on) end },
    { key = "bigger", label = "Bigger for elites and bosses", width = 210, tip = "Elites and bosses in the big size, with the words in their bars, whatever size the rest have.",
      get = function() return S.Bigger() end, set = function(on) S.SetBigger(on) end },
}
X.CHOICE_H, X.CHOICE_X, X.CHOICE_W, X.TICK_H = 18, 100, 96, 24
X.TABS_H = 20                -- the two pages' tabs, under the title
function X.ChoicesAt() return ns.theme.TITLE_H + X.TABS_H + 12 end
function X.TicksAt() return X.ChoicesAt() + #X.CHOICES * X.CHOICE_H + 2 end
function X.Top() return X.TicksAt() + X.TICK_H + 6 end                 -- where the samples' headings start

function X.Below() return X.LINES * X.ROW + X.NOTE_H + 24 end           -- and how far under the first row everybody else's first is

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
    S.Cast(f, { name = f.always and "Frostbolt" or locked and "Can't be interrupted" or "Can be interrupted", start = now, finish = now + X.CAST_SECS * 1000, channel = false,
        locked = locked, after = function(g) if (X.casting or g.always) and X.Shown() then castAgain(g) end end })
end

-- A sample in its place, and the big size small enough for its row (but for the one that always has it).
local function fit(p)
    local k = S.SizeOf(p).words and not p.size and X.SHRINK or 1
    if p.fitted == k then return end
    p.fitted = k
    p:SetScale(k)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", p:GetParent(), "TOPLEFT", p.atX / k, -p.atY / k)
    S.Fit(p)
end
function X.Fill()
    local f = X.frame
    if not f then return end
    if X.tab == "units" then ns.framePage.Fill() return end
    for _, c in ipairs(f.choices) do
        c:Put(c.option[2], c.option[4] or X.CHOICE_W, c.choice.get() == c.option[1], { c.option[2], c.option[3] })
    end
    for _, c in ipairs(f.ticks) do
        local tip = c.tick.tip
        if type(tip) == "function" then tip = tip() end
        c:Put(c.tick.label, c.tick.width, c.tick.get(), { c.tick.label, tip })
    end
    for i, p in ipairs(f.plates) do
        local row = X.ROWS[i]
        fit(p)
        local casts = X.casting or p.always
        if casts and not S.Casting(p) then castAgain(p) elseif not casts then S.CastOver(p) end
        if row.mode and P.On() then
            local r = X.Made(row)
            B.Paint(p.bar, r, row.target)
            S.Threat(p, r)
        else S.Threat(p, nil) end
        if p.unit and not (p.picture and p.picture.shows) then S.Picture(p) end
        if row.dots then S.Combo(p, row.dots[1], 5, row.dots[2]) end
        if row.who then
            local tone, tint = O.Tones(row.who, ns.style.Colour() == "class" and row.class or nil, row.feels or row.who == "foe" and 2 or 5, false, p.bare)
            S.Color(p, tone); S.Tint(p, tint)
        end
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function plate(f, i)
    local row = X.ROWS[i]
    local first = 2 * X.LINES                                -- (the two columns of the threat bar, then the signs')
    local col = row.left and 2 or row.tank and 0 or 1
    local line = row.left and i - first - 1 or (i - 1) % X.LINES
    local other = row.who and i - first - X.LEFTS - 1 or nil
    if other then col, line = math.floor(other / X.PAIRS), other % X.PAIRS end
    local p = S.New(f)
    p.index, p.always, p.size, p.own = i, row.always or false, row.size or false, row.own or false
    if other then
        S.Who(p, row.who)
        S.Bare(p, row.who == "calm" and row.hp[1] == row.hp[2])
    else S.Big(p, O.IsBig(row.level or X.MINE, row.class)) end
    S.Place(p)
    S.Wide(p, math.max(90, math.min(S.WIDTH, O.Wide())))
    p.atX, p.atY = 14 + X.ROOM[col + 1] + col * X.COL, X.Top() + 38 + line * X.ROW + (row.drop or 0) + (other and X.Below() or 0)
    fit(p)
    S.Name(p, row.name or "Sample enemy")
    S.Square(p, { level = row.level or X.MINE, mine = X.MINE, range = X.RANGE, class = not other and (row.class or "normal") or nil, mark = row.mark, friend = p.ally })
    if row.ground then
        p.ground = f:CreateTexture(nil, "BORDER")
        p.ground:SetColorTexture(X.GRASS[1], X.GRASS[2], X.GRASS[3], 1)
        p.ground:SetPoint("TOPLEFT", f, "TOPLEFT", p.atX - 42, -p.atY + 14)
        p.ground:SetSize(p.wide + 48, 32)
    end
    p.unit = row.unit
    p.tell = function(q) S.Health(q, nil, row.hp[1], row.hp[2]) end
    S.Marks(p, row.todo, row.now)
    S.Target(p, row.target)
    if row.notch then S.Notch(p, true, row.notch) end
    p.tell(p)
    S.Color(p, S.HOSTILE)
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    if row.heal then S.Coming(p, row.hp[2], row.heal) end
    p.says = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")           -- (the window's: the plate may be drawn smaller)
    local past = math.max(34, S.Past(p) + 8)           -- (past the threat in numbers, or the quest signs)
    p.says:SetPoint("LEFT", p, "RIGHT", past, 2)
    p.says:SetWidth(X.COL + (col == 2 and X.MORE or 0) - X.ROOM[col + 1] - p.wide - past - 10)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

local function choiceRows(f, sheet)
    f.choices, f.ticks = {}, {}
    local line = 0
    for _, choice in ipairs(X.CHOICES) do
        local y, x = -(X.ChoicesAt() + line * X.CHOICE_H), 14
        line = line + 1
        local l = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetPoint("TOPLEFT", x, y - 3)
        l:SetText(choice.label)
        x = X.CHOICE_X
        for _, o in ipairs(choice.options()) do
            local c = ns.ui.Check(sheet, { radio = true, onClick = function(self) self.choice.set(self.option[1]); X.Fill() end })
            c.choice, c.option = choice, o
            c:SetPoint("TOPLEFT", x, y)
            x = x + (o[4] or X.CHOICE_W)
            f.choices[#f.choices + 1] = c
        end
    end
    local x = 11
    for _, tick in ipairs(X.TICKS) do
        local c = ns.ui.Check(sheet, { radio = tick.radio, onClick = function(self) self.tick.set(not self.tick.get()); X.Fill() end })
        c.tick = tick
        c:SetPoint("TOPLEFT", x + (tick.radio and 3 or 0), -X.TicksAt() - (tick.radio and 3 or 0))         -- (a round one is smaller)
        x = x + tick.width
        f.ticks[#f.ticks + 1] = c
    end
end

local function build()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, X.High())
    f:SetPoint("CENTER", 0, 0)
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
    f.tabs = ns.ui.Tabs(f, { height = X.TABS_H, tint = function() return ns.theme.muted end, onClick = function(tab) X.Turn(tab.key) end })
    f.tabs:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 4))
    f.tabs:SetSize(300, X.TABS_H)
    f.tabs:Put({ { key = "plates", name = "Nameplates", icon = "Interface\\Icons\\Ability_Physical_Taunt" }, { key = "units", name = "Unit frames", icon = "Interface\\Icons\\INV_Misc_GroupLooking" } }, 300)
    local sheet = CreateFrame("Frame", nil, f)
    sheet:SetAllPoints(f)
    f.sheet = sheet
    f.page = ns.framePage.Build(f)
    f.page:SetPoint("TOPLEFT", 0, -(ns.theme.TITLE_H + X.TABS_H + 10))
    f.page:SetPoint("BOTTOMRIGHT", 0, 0)
    for i, words in ipairs({ "Tanking", "Not tanking", "Signs, and looks to choose" }) do
        local h = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 14 + (i - 1) * X.COL, -X.Top())
        h:SetText(words)
    end
    choiceRows(f, sheet)
    f.plates = {}
    for i = 1, #X.ROWS do f.plates[i] = plate(sheet, i) end
    f.note = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 14, -(X.Top() + 38 + X.LINES * X.ROW + 8))
    f.note:SetWidth(2 * X.COL - 40)
    f.note:SetText(X.NOTE)
    f.note:SetJustifyH("LEFT")
    f.others = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.others:SetPoint("TOPLEFT", 14, -(X.Top() + X.Below() + 2))
    f.others:SetText(X.ELSE)
    local function rest()
        X.casting = false
        for _, p in ipairs(f.plates) do                                  -- (nothing left pulsing or running)
            B.Off(p.bar); S.CastOver(p)
            if p.picture then Q.Picture(p.picture, nil) end
        end
    end
    sheet:SetScript("OnHide", rest)
    f:SetScript("OnHide", function() rest(); ns.framePage.Rest() end)
    f:Hide()
    return f
end

function X.Shown() return X.frame ~= nil and X.frame:IsShown() end
-- Which page: "plates" or "units". Each has the window in its own size.
X.tab = "plates"
function X.High() return X.Top() + 38 + X.LEFTS * X.ROW + 18 end
function X.Turn(tab)
    local f = X.frame
    X.tab = tab == "units" and "units" or "plates"
    local units = X.tab == "units"
    f:SetSize(units and ns.framePage.W or X.W, units and ns.theme.TITLE_H + X.TABS_H + 10 + ns.framePage.H or X.High())
    f.sheet:SetShown(not units); f.page:SetShown(units)
    f.tabs:Choose(X.tab)
    X.Fill()
end
-- tab: the page to open it at (nil: the one it had).
function X.Show(on, tab)
    if not on then
        if X.frame then X.frame:Hide() end
        return
    end
    X.frame = X.frame or build()
    X.frame:Show()
    X.Turn(tab or X.tab)
end
function X.Toggle(tab) X.Show(not (X.Shown() and (not tab or X.tab == tab)), tab) end
-- (Changed elsewhere: what's lit here follows.)
local function follow() if X.Shown() then X.Fill() end end
ns.bars.OnChange(follow)
S.OnChange(follow)
X.Follow = follow

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Nameplates and unit frames (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Flow's nameplates and unit frames as samples: each thing they can say, and the sizes and looks to choose from. Also /flow frames and /flow threat config.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
