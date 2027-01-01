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
      says = "Your target, an easy one: green, its number and the ring." },
    { left = true, level = 42, class = "elite", says = "Elite: the gold dragon." },
    { left = true, level = 39, class = "rare", todo = { kind = "item", label = "2/6" }, says = "Rare: the silver star. Drops something you need, if it's in your way." },
    { left = true, level = 43, class = "rareelite", says = "Rare elite: the dragon in silver." },
    { left = true, level = -1, class = "worldboss", says = "A boss, or a level the game won't say." },
    { left = true, level = 42, class = "elite", mark = 8, own = { level = "soft" }, ground = true, says = "Level, Soft circle: dark behind each sign, here with a raid mark." },
    { left = true, level = 45, unit = "player", target = true, own = { picture = function() return X.Pictured() end }, todo = { kind = "kill", label = "3/10" }, now = "route",
      says = "A hard one: red. Kill it for the step you're on." },
    { left = true, level = 42, class = "elite", mark = 7, todo = { kind = "kill", label = "3/10" }, now = "route", says = "All of it at once." },
    { left = true, level = 42, class = "elite", unit = "player", target = true, always = true, notch = 0.20, own = { picture = function() return X.Pictured() end }, todo = { kind = "kill", label = "3/10" }, now = "route",
      says = "The same one as your target: the dragon. Thin line: Execute." },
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
-- The unit frames' samples. x, y: where in their part of the window; color and power: as UF.NameColor and UF.POWER_COLORS
-- have them; hp, mp: how much of how much.
X.UNITS = {
    { kind = "player", name = "You", x = 0, y = 0, hp = { 1902, 2010 }, mp = { 1450, 1900 }, power = 0, you = true, friend = true },
    { kind = "target", name = "Your target", x = 300, y = 0, level = 42, class = "elite", hp = { 1249, 2010 }, mp = { 30, 100 }, power = 1, reaction = 2, unit = "player" },
    { kind = "targettarget", name = "Its target", x = 0, y = 60, hp = { 1880, 1880 }, mp = { 620, 1200 }, power = 0, reaction = 5, friend = true },
    { kind = "pet", name = "Your pet", x = 150, y = 60, level = 39, hp = { 890, 1420 }, mp = { 80, 100 }, power = 3, reaction = 5, friend = true },
    { kind = "party", name = "Your party", x = 300, y = 60, level = 41, mark = 1, hp = { 640, 1880 }, mp = { 900, 2400 }, power = 0, role = "PRIEST", friend = true },
}
X.UNITS_H = 96          -- how high they stand together
X.HP = { { 2010, 2010 }, { 1902, 2010 }, { 1249, 2010 }, { 12345, 45600 }, { 640, 1880 }, { 1880, 1880 },
    { 1249, 2010 }, { 187, 2010 }, { 1500, 1920 }, { 123456, 456000 }, { 2010, 2010 }, { 95, 1880 },
    { 1900, 1900 }, { 6800, 6800 }, { 1700, 1850 }, { 5210, 6100 }, { 190000, 200000 }, { 6100, 6100 }, { 4100, 6100 }, { 5900, 6400 },
    { 980, 6100 }, { 3900, 6100 }, { 98000, 200000 } }
for i, row in ipairs(X.ROWS) do
    row.hp = X.HP[i]
    row.target = row.target or row.dots ~= nil or i == 3 or i == 4 or i == 10
end
X.LINES, X.LEFTS = 6, #X.ROWS - 12       -- how many stand under each other, in the first two columns and in the third
X.TOP = 1000
X.CAST_SECS = 3
X.GRASS = { 0.36, 0.44, 0.24 }

X.NOTE = "Blue: the tank's threat, drawn to one scale on every enemy. In front: yours, or while you tank, the closest player's. Where the blue ends, the enemy turns. Combo points turn green when a finisher is ready. The brighter samples are your target, with its numbers. A big one is drawn a little smaller here than it will be, but for the last two. With the game's own nameplates, the bar stands under the health bar of the game's own nameplates."

-------------------------------------------------------------------------------
-- What you can try: a line for each choice, then the ticks
-------------------------------------------------------------------------------
-- { key, label, options() = { { key, words, tip, width }, ... }, get(), set(key), units = line (a unit frames' one, at the right) }
-- The first two are for both.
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
    { key = "unittext", label = "Health", units = 3, get = function() return ns.unitFrames.TextMode() end, set = function(k) ns.unitFrames.SetText(k) end,
      options = function()
          local out, UF = {}, ns.unitFrames
          for i, m in ipairs(UF.TEXT_MODES) do out[i] = { m, UF.TEXT_NAMES[m], "Health in numbers on the unit frames. The small ones have room for the percent only." } end
          return out
      end },
}
X.casting = false       -- the samples cast (only while the window is looked at)
X.TICKS = {
    { key = "casting", label = "Casting", width = 90, tip = "Shows every sample casting. Amber can be interrupted, grey can't. The spell takes the name's place, with its seconds behind it.",
      get = function() return X.casting end, set = function(on) X.casting = on end },
    { key = "use", label = "Use these nameplates", width = 170, tip = O.TIP, get = function() return O.Chosen() end, set = function(on) O.Set(on) end },
    { key = "threat", label = "Threat line", width = 120, tip = "The thin line under the health: who has how much threat, in a group and in a fight. Off, the game's own nameplates have none of Flow's either.",
      get = function() return P.On() end, set = function(on) P.Set(on) end },
    { key = "bigger", label = "Bigger for elites and bosses", width = 210, tip = "Elites and bosses in the big size, with the words in their bars, whatever size the rest have.",
      get = function() return S.Bigger() end, set = function(on) S.SetBigger(on) end },
    { key = "frames", units = 1, label = "Use these unit frames", width = 190, tip = "Flow's own frames for you, your target, its target, your pet and your party. Click one to target it, right-click for its menu; your click casts work on them. To move them: Flow Edit Mode. In a fight they come, or go, when it's over. Not checked in game yet.",
      get = function() return ns.unitFrames.Enabled() end, set = function(on) ns.unitFrames.SetEnabled(on) end },
    { key = "hidegame", units = 1, label = "Hide the game's own", width = 190, tip = "While Flow's are used, the game's own go, each only where Flow's stands in for it. Unticked, or with Flow's off, they're back as they were.",
      get = function() return ns.unitFrames.StockHidden() end, set = function(on) ns.unitFrames.SetStockHidden(on) end },
}
for _, u in ipairs({ { "player", "You", 62 }, { "target", "Target", 76 }, { "targettarget", "Target's target", 116 }, { "pet", "Pet", 60 }, { "party", "Party", 70 } }) do
    X.TICKS[#X.TICKS + 1] = { key = "show " .. u[1], units = 2, label = u[2], width = u[3], tip = "This one of Flow's unit frames. Unticked, the game's own stays.",
        get = function() return ns.unitFrames.Shows(u[1]) end, set = function(on) ns.unitFrames.SetShows(u[1], on) end }
end
X.CHOICE_H, X.CHOICE_X, X.CHOICE_W, X.TICK_H = 18, 100, 96, 24
X.HEAD_H, X.UNITS_X, X.LINE_H = 16, 540, 22         -- over the two halves; where the unit frames' half starts, and how high a line of it
function X.ChoicesAt() return ns.theme.TITLE_H + 6 + X.HEAD_H end
function X.TicksAt()
    local n = 0
    for _, c in ipairs(X.CHOICES) do if not c.units then n = n + 1 end end
    return X.ChoicesAt() + n * X.CHOICE_H + 2
end
function X.UnitsAt() return X.Top() + 34 + X.LINES * X.ROW + 2 end     -- the unit frames' samples, with their heading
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
    for _, c in ipairs(f.choices) do
        c:Put(c.option[2], c.option[4] or X.CHOICE_W, c.choice.get() == c.option[1], { c.option[2], c.option[3] })
    end
    for _, c in ipairs(f.ticks) do
        c:Put(c.tick.label, c.tick.width, c.tick.get(), { c.tick.label, c.tick.tip })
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
    end
    for _, p in ipairs(f.units) do
        p:SetShown(ns.unitFrames.Shows(p.row.kind))
        local tall = ns.unitFrames.Tall(p.first)
        if p.tall ~= tall then
            p.tall = tall
            ns.unitFrames.Dress(p, p.row.kind, p.first, true)
            p.moved()
        end
        local casts = X.casting and p.index and p:IsShown()
        if casts and not S.Casting(p) then castAgain(p) elseif not casts then S.CastOver(p) end
        S.PlaceWords(p); p.tell(p)
        if p.unit and not (p.picture and p.picture.shows) then S.Picture(p) end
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
    local p = S.New(f)
    p.index, p.always, p.size, p.own = i, row.always or false, row.size or false, row.own or false
    S.Big(p, O.IsBig(row.level or X.MINE, row.class))
    S.Place(p)
    S.Wide(p, math.max(90, math.min(S.WIDTH, O.Wide())))
    p.atX, p.atY = 14 + X.ROOM[col + 1] + col * X.COL, X.Top() + 38 + line * X.ROW + (row.drop or 0)
    fit(p)
    S.Name(p, "Sample enemy")
    S.Square(p, { level = row.level or X.MINE, mine = X.MINE, range = X.RANGE, class = row.class or "normal", mark = row.mark })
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
    p.says = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")           -- (the window's: the plate may be drawn smaller)
    local past = math.max(34, S.Past(p) + 8)           -- (past the threat in numbers, or the quest signs)
    p.says:SetPoint("LEFT", p, "RIGHT", past, 2)
    p.says:SetWidth(X.COL + (col == 2 and X.MORE or 0) - X.ROOM[col + 1] - p.wide - past - 10)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

-- One of the unit frames, drawn by their own code (UnitFrames.lua) on a plain frame. Your party's is a priest's, for the colour.
local function unitSample(f, row, n)
    local UF = ns.unitFrames
    local first = UF.ScaleFor(nil, 1, row.kind)                -- (each in the size it has until you choose another)
    local p = UF.Draw(f, row.kind, first, true)
    p.row, p.first, p.tall = row, first, UF.Tall(first)
    p.moved = function()
        p:ClearAllPoints()
        local k = p:GetScale()
        p:SetPoint("TOPLEFT", f, "TOPLEFT", (14 + row.x) / k + S.Room(p), -(X.UnitsAt() + 26 + row.y) / k - p.lay.above)
    end
    p.moved()
    p.index = n <= 2 and n or false                          -- (you and your target cast)
    S.Name(p, row.name)
    S.Square(p, { level = row.level or X.MINE, mine = X.MINE, range = X.RANGE, class = row.class or "normal", mark = row.mark, friend = row.friend })
    local role = row.role or row.you and select(2, UnitClass("player")) or nil
    p.health:SetStatusBarColor(UF.NameColor(role ~= nil, role, row.reaction))
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    p.power:SetStatusBarColor(UF.PowerColor(row.power))
    p.power:SetMinMaxValues(0, row.mp[2]); p.power:SetValue(row.mp[1])
    p.tell = function(q) UF.Numbers(q, nil, row.hp[1], row.hp[2]) end
    if row.unit then p.unit, p.target = row.unit, true end
    return p
end

local function choiceRows(f)
    f.choices, f.ticks = {}, {}
    local line = 0
    for _, choice in ipairs(X.CHOICES) do
        local y, x = -(X.ChoicesAt() + line * X.CHOICE_H), 14
        if choice.units then y, x = -(X.ChoicesAt() + (choice.units - 1) * X.LINE_H + 3), X.UNITS_X else line = line + 1 end
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetPoint("TOPLEFT", x, y - 3)
        l:SetText(choice.label)
        x = x + (choice.units and 50 or X.CHOICE_X - 14)
        for _, o in ipairs(choice.options()) do
            local c = ns.ui.Check(f, { radio = true, onClick = function(self) self.choice.set(self.option[1]); X.Fill() end })
            c.choice, c.option = choice, o
            c:SetPoint("TOPLEFT", x, y)
            x = x + (o[4] or X.CHOICE_W)
            f.choices[#f.choices + 1] = c
        end
    end
    local xs = {}                      -- (where the next one of each line goes)
    for _, tick in ipairs(X.TICKS) do
        local at = tick.units or 0
        local x = xs[at] or (at == 0 and 11 or X.UNITS_X - 3)
        local c = ns.ui.Check(f, { onClick = function(self) self.tick.set(not self.tick.get()); X.Fill() end })
        c.tick = tick
        c:SetPoint("TOPLEFT", x, at == 0 and -X.TicksAt() or -(X.ChoicesAt() + (at - 1) * X.LINE_H))
        xs[at] = x + tick.width
        f.ticks[#f.ticks + 1] = c
    end
end

local function build()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, math.max(X.UnitsAt() + 26 + X.UNITS_H + 54, X.Top() + 38 + X.LEFTS * X.ROW + 18))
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
    for i, words in ipairs({ "Nameplates", "Unit frames", "Unit frames" }) do
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", i == 2 and X.UNITS_X or 14, i == 3 and -X.UnitsAt() - 4 or -(ns.theme.TITLE_H + 6))
        h:SetText(words)
    end
    for i, words in ipairs({ "Tanking", "Not tanking", "Signs, and looks to choose" }) do
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 14 + (i - 1) * X.COL, -X.Top())
        h:SetText(words)
    end
    choiceRows(f)
    f.plates = {}
    for i = 1, #X.ROWS do f.plates[i] = plate(f, i) end
    f.units = {}
    for i, row in ipairs(X.UNITS) do f.units[i] = unitSample(f, row, i) end
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 14, -(X.UnitsAt() + 26 + X.UNITS_H + 4))
    f.note:SetWidth(2 * X.COL - 40)
    f.note:SetText(X.NOTE)
    f.note:SetJustifyH("LEFT")
    f:SetScript("OnHide", function(self)
        X.casting = false
        for _, p in ipairs(self.plates) do                                  -- (nothing left pulsing or running)
            B.Off(p.bar); S.CastOver(p)
            if p.picture then Q.Picture(p.picture, nil) end
        end
        for _, p in ipairs(self.units) do
            S.CastOver(p)
            if p.picture then Q.Picture(p.picture, nil) end
        end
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
X.Follow = follow

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Nameplates and unit frames (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Flow's nameplates and unit frames as samples: each thing they can say, and the sizes and looks to choose from. Also /flow frames and /flow threat config.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
