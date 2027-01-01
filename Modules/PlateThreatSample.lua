-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- Flow Unit Frames: the one place for Flow's nameplates and its unit frames (26.53.148), with samples of both and every choice.
-- It was Flow Threat Bars (26.52.88). The samples of the nameplates are Flow's own slim ones, drawn by their own code (PlateSlim.lua) with
-- made-up numbers; each choice changes every sample at once, and the real ones when you use them. The unit frames' page: Frames/Page.lua.
--
-- (26.53.205) ONE page, wherever it's opened from: "it looks like we have almost 2 different menus. Those need to all be merged into one."
-- What you see (the two tabs and all under them) is one frame, X.body, made once. It stands in one of two hosts:
--   * the window of its own (/flow frames, /flow plates config, /flow threat config);
--   * the options of Flow Edit Mode's window, at Unit Frames (EditPanes.lua, `page`). While Flow Edit Mode is open it's always there.
-- And fewer samples: eight, which between them show what threat says (fine, close, lost; tanking and not), your target with its picture, an
-- elite, a cast and a friend. What only differs by a choice is seen by making the choice.
--
--   X.Show(on, tab)   tab: "plates" or "units" (nil: the one it had)
--   X.Host(parent)    the page stands in there from now on -> the page, its width, its height
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B, S, O, Q, SM = P.bar, ns.plateSlim, ns.plateOwn, ns.plateSquare, ns.frameSample
local X = {}
P.sample = X

X.TITLE = "Flow Unit Frames"
X.W = ns.framePage.W
X.TABS_H = 20                               -- the two pages' tabs
X.PAGE_Y = X.TABS_H + 10                    -- and where a page starts under them
X.H = X.PAGE_Y + 4 + ns.framePage.H         -- (both pages the same size: nothing jumps as you go from one to the other)
X.COL, X.ROW = 412, 54                      -- a sample's room (a big one's too)
X.ROOM = 50                                 -- at its left: the level, the signs, a picture
X.LINES = 3                                 -- how many stand under each other before the last line

-- What each sample shows. back: the threat behind, as a share of a full track (nil: none); vals: the bars in front; dots: combo points
-- { how many, a finisher is ready }; target: this one is your target; hp: its health, of how much. level, class, mark, todo, now: what it is
-- and what you want of it (level X.MINE, normal, nothing); unit: whose picture stands in for your target's; always: it casts whether the
-- others do or not; notch: where a finishing blow starts; own: what it always has, whatever you chose; who: a friend (PlateSlim.lua, S.Who).
-- The first column's, top to bottom, then the second's.
X.ROWS = {
    { mode = "hold", back = 0.80, vals = { 20, 12 }, hp = { 2010, 2010 }, says = "Yours, well ahead." },
    { mode = "hold", back = 0.55, vals = { 95, 60 }, hp = { 1249, 2010 }, says = "Somebody is about to take it: hit this one." },
    { mode = "lost", back = 0.55, vals = { 60 }, hp = { 640, 1880 }, says = "On somebody else. Blue fills the red: yours again." },
    { level = 42, class = "elite", mark = 8, todo = { kind = "kill", label = "3/10" }, now = "route", always = true, vals = {}, hp = { 3900, 6100 },
      says = "Casting. An elite with a raid mark, and a quest's sign." },
    { mode = "pull", back = 0.80, vals = { 35 }, dots = { 5, true }, target = true, unit = "player", level = 42, class = "elite", notch = 0.20, hp = { 1249, 2010 },
      own = { picture = function() return X.Pictured() end }, says = "Your target, an elite, safe to hit. Green points: a finisher is ready. Thin line: a finishing blow works from there." },
    { mode = "pull", back = 0.55, vals = { 94 }, level = 42, class = "elite", hp = { 4100, 6100 }, says = "About to turn on you: stop." },
    { mode = "onyou", back = 0.55, vals = { 60 }, hp = { 95, 1880 }, says = "It's on you. Blue fills the red: the tank has it back." },
    { who = "friend", name = "Sample friend", role = "PRIEST", vals = {}, hp = { 1180, 2010 }, heal = 420, says = "A friend. Lighter: the healing on its way." },
}
X.HEADS = { [1] = "Tanking", [4] = "An enemy outside a fight", [5] = "Not tanking", [8] = "A friend" }   -- (over which sample)
-- The sample with your target's picture has one before you chose any, too.
function X.Pictured()
    local kind = S.PictureKind()
    return kind == "none" and "still" or kind
end
X.MINE, X.RANGE = 40, 8
X.TOP = 1000
X.CAST_SECS = 3
X.NOTE = "Blue: the tank's threat. In front of it: yours, or while you tank, the closest player's. Where the blue ends, the enemy turns."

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
-- (Casting: one tick for both pages, and for the frames on the screen in Flow Edit Mode: Frames/Sample.lua.)
X.TICKS = {
    { key = "casting", label = "Casting", width = 90, tip = "Shows every sample casting. Amber can be interrupted, grey can't. The spell takes the name's place, with its seconds behind it.",
      get = function() return SM.casting end, set = function(on) SM.SetCasting(on) end },
    { key = "use", label = "Use these nameplates", width = 170, tip = O.TIP, get = function() return O.Chosen() end, set = function(on) O.Set(on) end },
    { key = "all", label = O.WHOSE[1].label, width = 86, radio = true, tip = function() return O.WhoseTip("all") end, get = O.Everyone, set = function() O.SetWhose("all") end },
    { key = "enemies", label = O.WHOSE[2].label, width = 116, radio = true, tip = function() return O.WhoseTip("enemies") end, get = function() return not O.Everyone() end, set = function() O.SetWhose("enemies") end },
    { key = "threat", label = "Threat line", width = 120, tip = "The thin line under the health: who has how much threat, in a group and in a fight. Off, the game's own nameplates have none of Flow's either.",
      get = function() return P.On() end, set = function(on) P.Set(on) end },
    { key = "bigger", label = "Bigger for elites and bosses", width = 210, tip = "Elites and bosses in the big size, with the words in their bars, whatever size the rest have.",
      get = function() return S.Bigger() end, set = function(on) S.SetBigger(on) end },
}
X.CHOICE_H, X.CHOICE_X, X.CHOICE_W, X.TICK_H = 18, 100, 96, 24
function X.TicksAt() return #X.CHOICES * X.CHOICE_H + 2 end
function X.Top() return X.TicksAt() + X.TICK_H + 8 end                 -- where the samples' headings start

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
        locked = locked, after = function(g) if (SM.casting or g.always) and g:IsVisible() then castAgain(g) end end })
end

function X.Fill()
    local f = X.body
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
        S.Fit(p)
        local casts = SM.casting or p.always
        if casts and not S.Casting(p) then castAgain(p) elseif not casts then S.CastOver(p) end
        if row.mode and P.On() then
            local r = X.Made(row)
            B.Paint(p.bar, r, row.target)
            S.Threat(p, r)
        else S.Threat(p, nil) end
        if p.unit and not (p.picture and p.picture.shows) then S.Picture(p) end
        if row.dots then S.Combo(p, row.dots[1], 5, row.dots[2]) end
        if row.who then
            local tone, tint = O.Tones(row.who, ns.style.Colour() == "class" and row.role or nil, 5, false, p.bare)
            S.Color(p, tone); S.Tint(p, tint)
        end
    end
end

-------------------------------------------------------------------------------
-- The page
-------------------------------------------------------------------------------
-- Pure: where the i-th sample stands, and its heading's place if it has one over it. -> x, y, its heading's y (nil: none)
function X.At(i)
    local col, line = math.floor((i - 1) / (X.LINES + 1)), (i - 1) % (X.LINES + 1)
    local x, y = 14 + col * X.COL, X.Top() + 30 + line * X.ROW + (line == X.LINES and 26 or 0)
    return x, y, line == 0 and X.Top() or line == X.LINES and y - 32 or nil
end
local function plate(f, i)
    local row = X.ROWS[i]
    local x, y = X.At(i)
    local p = S.New(f)
    p.index, p.always, p.own = i, row.always or false, row.own or false
    if row.who then S.Who(p, row.who) else S.Big(p, O.IsBig(row.level or X.MINE, row.class)) end
    S.Place(p)
    S.Wide(p, math.max(90, math.min(S.WIDTH, O.Wide())))
    p:SetPoint("TOPLEFT", f, "TOPLEFT", x + X.ROOM, -y)
    S.Name(p, row.name or "Sample enemy")
    S.Square(p, { level = row.level or X.MINE, mine = X.MINE, range = X.RANGE, class = not row.who and (row.class or "normal") or nil, mark = row.mark, friend = p.ally })
    p.unit = row.unit
    p.tell = function(q) S.Health(q, nil, row.hp[1], row.hp[2]) end
    S.Marks(p, row.todo, row.now)
    S.Target(p, row.target or false)
    if row.notch then S.Notch(p, true, row.notch) end
    p.tell(p)
    S.Color(p, S.HOSTILE)
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    if row.heal then S.Coming(p, row.hp[2], row.heal) end
    p.says = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local past = math.max(34, S.Past(p) + 8)           -- (past the threat in numbers, or the quest signs)
    p.says:SetPoint("LEFT", p, "RIGHT", past, 2)
    p.says:SetWidth(X.COL - X.ROOM - p.wide - past - 10)
    p.says:SetJustifyH("LEFT")
    p.says:SetText(row.says)
    return p
end

local function choiceRows(f, sheet)
    f.choices, f.ticks = {}, {}
    for line, choice in ipairs(X.CHOICES) do
        local y, x = -(line - 1) * X.CHOICE_H, X.CHOICE_X
        local l = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetPoint("TOPLEFT", 14, y - 3)
        l:SetText(choice.label)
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

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(X.W, X.H)
    f.tabs = ns.ui.Tabs(f, { height = X.TABS_H, tint = function() return ns.theme.muted end, onClick = function(tab) X.Turn(tab.key) end })
    f.tabs:SetPoint("TOPLEFT", 12, 0)
    f.tabs:SetSize(300, X.TABS_H)
    f.tabs:Put({ { key = "plates", name = "Nameplates", icon = "Interface\\Icons\\Ability_Physical_Taunt" }, { key = "units", name = "Unit frames", icon = "Interface\\Icons\\INV_Misc_GroupLooking" } }, 300)
    local sheet = CreateFrame("Frame", nil, f)
    f.sheet, f.page = sheet, ns.framePage.Build(f)
    for _, page in ipairs({ sheet, f.page }) do
        page:SetPoint("TOPLEFT", 0, -X.PAGE_Y)
        page:SetSize(ns.framePage.W, ns.framePage.H)
    end
    choiceRows(f, sheet)
    f.plates = {}
    for i = 1, #X.ROWS do
        f.plates[i] = plate(sheet, i)
        local x, _, y = X.At(i)
        if y then
            local h = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", x, -y)
            h:SetText(X.HEADS[i])
        end
    end
    f.note = sheet:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", 14, 14)
    f.note:SetWidth(X.W - 130)
    f.note:SetText(X.NOTE)
    f.note:SetJustifyH("LEFT")
    -- (In the window of its own. In Flow Edit Mode that corner has Done.)
    f.move = ns.theme.PanelButton(f, "Move them", 84, 20)
    f.move:SetPoint("BOTTOMRIGHT", -12, 10)
    f.move:SetScript("OnClick", function() ns.editPanes.Open("unitframes", X.tab) end)
    ns.TipOnHover(f.move, { "Move them", "Opens Flow Edit Mode with this page in it: drag your frames where you want them, and click one for its choices." })
    sheet:SetScript("OnHide", function()
        for _, p in ipairs(f.plates) do                                  -- (nothing left pulsing or running)
            B.Off(p.bar); S.CastOver(p)
            if p.picture then Q.Picture(p.picture, nil) end
        end
    end)
    f:SetScript("OnHide", function() SM.Rest() end)
    return f
end

-------------------------------------------------------------------------------
-- Where it stands
-------------------------------------------------------------------------------
-- The window of its own. (Its name in the game is its first one: the game keeps nothing by it, the tests and a player's macro may.)
local function window()
    local f = CreateFrame("Frame", "FlowThreatBars", UIParent)
    f:SetSize(X.W, ns.theme.TITLE_H + 4 + X.H)
    f:SetPoint("CENTER", 0, 0)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, X.TITLE, "Interface\\Icons\\Ability_Physical_Taunt")
    local at = ns.db.plateThreat.samplePoint
    if at then f:ClearAllPoints(); f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.plateThreat end, "samplePoint"), true)
    f:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "FlowThreatBars")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f:Hide()
    return f
end
-- The page stands in there from now on. -> the page, its width, its height
function X.Host(parent, y)
    local b = X.body
    if not b then b = build(parent); X.body = b
    elseif b:GetParent() ~= parent then
        b:Hide()
        b:SetParent(parent)
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(y or 0))
    b.move:SetShown(parent == X.frame)
    if X.frame and parent ~= X.frame then X.frame:Hide() end
    b:Show()
    return b, X.W, (y or 0) + X.H
end
function X.Shown() return X.body ~= nil and X.body:IsVisible() end
-- Which page: "plates" or "units".
X.tab = "plates"
function X.Turn(tab)
    X.tab = tab == "units" and "units" or "plates"
    local f = X.body
    if not f then return end
    f.sheet:SetShown(X.tab == "plates"); f.page:SetShown(X.tab == "units")
    f.tabs:Choose(X.tab)
    X.Fill()
end
local function editing() return ns.FlowEditing ~= nil and ns.FlowEditing() end
function X.Show(on, tab)
    if not on then
        if X.frame then X.frame:Hide() end
        if X.Shown() and editing() then ns.editPanes.Select("buttons") end
        return
    end
    tab = tab or X.tab
    if editing() then ns.editPanes.Select("unitframes", tab) return end
    X.frame = X.frame or window()
    X.Host(X.frame, ns.theme.TITLE_H + 4)
    X.frame:Show()
    X.Turn(tab)
end
function X.Toggle(tab) X.Show(not (X.Shown() and (not tab or X.tab == tab)), tab) end
-- (Changed elsewhere: what's lit here follows.)
local function follow() if X.Shown() then X.Fill() end end
ns.bars.OnChange(follow)
S.OnChange(follow)
SM.OnChange(follow)
X.Follow = follow

-- Flow Edit Mode shows it with everything else, and it's gone when edit mode ends.
ns:Register("editEntry", "threatbars", {
    label = "Nameplates and unit frames (samples)", place = "On your screen", frame = "FlowThreatBars", sample = true,
    tip = "Flow's nameplates and unit frames as samples: each thing they can say, and the sizes and looks to choose from. Also /flow frames and /flow threat config.",
    get = function() return X.Shown() end,
    set = function(on) X.Show(on) end,
})
