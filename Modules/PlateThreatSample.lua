-------------------------------------------------------------------------------
-- Flow - PlateThreatSample.lua
-- The nameplates' page: the tab Nameplates of Flow HUD (EditPanes.lua), with samples and every choice for them (it was the window Flow
-- Threat Bars, 26.52.88, then half of Flow Unit Frames, 26.53.148). The samples are Flow's own slim nameplates, drawn by their own code
-- (PlateSlim.lua) with made-up numbers; each choice changes every sample at once, and the real ones when you use them.
--
-- (26.53.205) Eight samples, which between them show what threat says (fine, close, lost; tanking and not), your target with its picture,
-- an elite, a cast and a friend; and (26.53.243) two more beside the one that casts, as close as enemies' nameplates get. What only differs by a choice is seen by making the choice.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.plateThreat
local B, S, O, Q, SM = P.bar, ns.plateSlim, ns.plateOwn, ns.plateSquare, ns.frameSample
local X = {}
P.sample = X

X.W = ns.framePage.W
X.COL, X.ROW = 412, 60                      -- a sample's room (casting, with large letters in its bars)
X.HEAD = 46                                 -- from a heading to the health bar under it: the name and a cast stand between
X.ROOM = 50                                 -- at its left: the level, the signs, a picture
X.LINES = 3                                 -- how many stand under each other before the last line

-- What each sample shows. back: the threat behind, as a share of a full track (nil: none); vals: the bars in front; dots: combo points
-- { how many, a finisher is ready }; target: this one is your target; hp: its health, of how much. level, class, mark, todo, now: what it is
-- and what you want of it (level X.MINE, normal, nothing); unit: whose picture stands in for your target's; always: it casts whether the
-- others do or not; notch: where a finishing blow starts; own: what it always has, whatever you chose; who: a friend (PlateSlim.lua, S.Who).
-- by: beside that sample, to its right; left: so much further left (it has only its dragon there).
-- The first column's, top to bottom, then the second's.
X.ROWS = {
    { mode = "hold", back = 0.80, vals = { 20, 12 }, hp = { 2010, 2010 }, mark = 8, todo = { kind = "kill", label = "3/10" }, now = "route", says = "Yours, well ahead. With a raid mark, the (o) and a quest's count." },
    { mode = "hold", back = 0.55, vals = { 95, 60 }, hp = { 1249, 2010 }, says = "Somebody is about to take it: hit this one." },
    { mode = "lost", back = 0.55, vals = { 60 }, hp = { 640, 1880 }, says = "On somebody else. Blue fills the red: yours again." },
    { level = 42, always = true, vals = {}, hp = { 1700, 2010 }, left = 30 },
    { mode = "pull", back = 0.80, vals = { 35 }, dots = { 5, true }, target = true, unit = "player", level = 42, class = "elite", notch = 0.20, hp = { 1249, 2010 }, mark = 1, todo = { kind = "item", label = "2/6" }, now = "route",
      own = { picture = function() return X.Pictured() end }, says = "Your target, an elite, safe to hit. (o): it's for your step. Green points: a finisher is ready. Thin line: a finishing blow works from there." },
    { mode = "pull", back = 0.55, vals = { 94 }, level = 42, class = "elite", hp = { 4100, 6100 }, says = "About to turn on you: stop." },
    { mode = "onyou", back = 0.55, vals = { 60 }, hp = { 95, 1880 }, says = "It's on you. Blue fills the red: the tank has it back." },
    { who = "friend", name = "Sample friend", role = "PRIEST", vals = {}, hp = { 1180, 2010 }, heal = 420, says = "A friend. Lighter: the healing on its way." },
    { vals = {}, hp = { 1610, 2010 }, by = 4 },
    { vals = {}, hp = { 1020, 2010 }, by = 4 },
}
X.BY = ns.plateApart.SIDE * 2 + 14          -- between two side by side: what real ones keep, and a level at the left
X.HEADS = { [1] = "Tanking", [4] = "Side by side, and one casts", [5] = "Not tanking", [8] = "A friend" }   -- (over which sample)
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
-- What you can choose (ns.ui.ChoiceLines' rows)
-------------------------------------------------------------------------------
-- (The first and the gap are the unit frames' too: UI/Style.lua.)
local function listed(list, tip)
    local out = {}
    for i, d in ipairs(list) do out[i] = { d.key, d.label, d.tip or tip } end
    return out
end
local function slim(key, label, list, get, tip, card)
    return { key = key, label = label, options = listed(list, tip), get = get, set = function(k) S.Choose(key, k) end, card = card or "bars" }
end
local AP = ns.plateApart
X.CARDS = { { key = "bars", title = "Bars", col = 1 }, { key = "picture", title = "Picture and signs", col = 1 }, { key = "words", title = "Name and numbers", col = 2 },
    { key = "threat", title = "Threat and combo points", col = 2 } }
-- Questie's own icon on nameplates, while it's on: the same switch as in Flow Setup (Setup.lua), and only ever your click. -> that row, or nil
function X.Questie()
    local d = ns:Get("setupItem", "questieNameplates")
    return d and O.On() and d.available() and d.isOn() and d or nil
end
function X.SetQuestie(on)
    ns:Get("setupItem", "questieNameplates").set(on)
    O.All()                                                 -- (the level and the dragon back where they were)
end
-- whole: also what does nothing as it is now (the room is measured with it).
function X.Rows(whole)
    local whose, threat = {}, {}
    for i, d in ipairs(O.WHOSE) do whose[i] = { d.key, d.label, O.WhoseTip(d.key) } end
    -- (What the threat and the points do on anybody's nameplate, the game's own too: their ticks, as they were added.)
    for i, t in ipairs(X.TICKS) do threat[i] = { key = t.key, label = t.label, tip = t.tip, get = t.get, set = t.set, grey = t.grey and t.grey() } end
    local mode, own = S.Mode(), X.Questie()
    local signs = { { key = "crest", label = "Faction crest", tip = S.CREST_TIP, get = S.Crest, set = S.SetCrest, grey = not O.Everyone() } }
    if own then signs[2] = { key = "questie", label = "Questie's own icon is on too", tip = own.why, get = own.isOn, set = X.SetQuestie } end
    local rows = {
        { ticks = {
            { key = "use", label = "Use these nameplates", tip = O.TIP, get = O.Chosen, set = O.Set },
            { key = "apart", label = AP.LABEL, tip = AP.Now() == nil and AP.NONE or AP.TIP, get = AP.On, set = AP.Set, grey = AP.Now() == nil or not O.On() },
            -- (Casting: one tick for both pages, and for the frames on the screen in Flow Edit Mode: Frames/Sample.lua.)
            { key = "casting", label = "Casting", tip = "Shows every sample casting. Amber can be interrupted, grey can't.",
              get = function() return SM.casting end, set = SM.SetCasting },
        } },
        { key = "whose", label = "On whom", card = "bars", options = whose, get = function() return O.Everyone() and "all" or "enemies" end, set = O.SetWhose },
        slim("words", "Words", S.MODES, S.Mode, nil, "words"),
        mode == "above" and slim("size", "Lines", S.SIZES, function() return S.Thin().key end, "How high health, threat and combo points are, in that order. Always whole pixels of your screen, never less than one.")
            or slim("letters", "Letters", S.LETTERS, function() return S.Letters().key end, "How large the words are. The bars are as high as they need.", "words"),
        slim("level", "Level", S.LEVELS, S.Level, nil, "words"),
        slim("gap", "Gap", S.GAPS, S.Gap),
        slim("line", "Line round bars", ns.barParts.LINES, S.Line),

        slim("numbers", "Numbers", S.NUMBERS, S.Numbers, nil, "words"),
        { key = "written", label = "Health as", card = "words", ticks = ns.barParts.NumberTicks(S.Written, function(k) S.Choose("written", k) end) },
        slim("picture", "Picture", S.PICTURES, S.PictureKind, nil, "picture"),
        { label = "Signs", ticks = signs, card = "picture" },
        { label = "Threat", ticks = threat, card = "threat", said = true },
        slim("combo", "Combo points", S.LOOKS, S.Look, nil, "threat"),
    }
    -- (How they're filled; the samples are under it, so the list opens upward.)
    for i, row in ipairs(ns.bars.Choices(function() return X.page end, true)) do row.card = "bars"; table.insert(rows, 2 + i, row) end
    -- (Everything in the bars: the level stands before the name there.)
    if mode == "all" and not whole then
        for i, r in ipairs(rows) do if r.key == "level" then table.remove(rows, i) break end end
    end
    return rows
end
-- What of the numbers you ticked there's no room for, on your target's sample or only on the others'.
function X.Less()
    local others
    for _, p in ipairs(X.page.plates) do
        if p.less and p.target then return "Too narrow here for " .. p.less .. "." end
        others = others or p.less
    end
    return others and "Too narrow on the others for " .. others .. "." or nil
end
-- The ticks of the threat and the points: PlateThreat.lua and PlateCombo.lua say what they do.
X.TICKS = {
    { key = "threat", label = "Threat line", tip = "The thin line under the health: who has how much threat, in a group and in a fight. Off, the game's own nameplates have none of Flow's either.",
      get = function() return P.On() end, set = function(on) P.Set(on) end },
    { key = "alone", label = "On your own too", tip = P.ALONE_TIP, grey = function() return not P.On() end, get = function() return P.Always() end, set = function(on) P.SetAlways(on) end },
    { key = "badge", label = "A badge instead", tip = P.BADGE_TIP, grey = function() return not P.On() end,
      get = function() return P.Badge() end, set = function(on) P.SetBadge(on) end },
    { key = "points", label = "Combo points", tip = ns.plateCombo.TIP, get = function() return ns.plateCombo.On() end, set = function(on) ns.plateCombo.Set(on) end },
}
X.ROWS_Y, X.LINE_H = 4, 18
-- Where the samples' headings start: under the lines of choices.
function X.Top() return X.top or X.ROWS_Y + 12 * X.LINE_H + 8 end

-- Pure: a sample as B.Read would have found it.
function X.Made(row)
    local r = { mode = row.mode, top = X.TOP, back = row.back and row.back * X.TOP, whole = false, past = false, n = #row.vals, vals = {}, has = {}, tankOn = row.back ~= nil }
    for i, v in ipairs(row.vals) do r.vals[i], r.has[i] = v, true end
    return r
end

-- A made-up cast, again and again while the tick is on.
local function castAgain(f)
    local now = GetTime() * 1000
    local locked = not f.always and f.index % 2 == 0
    S.Cast(f, { name = f.always and "Frostbolt" or locked and "Can't be interrupted" or "Can be interrupted", start = now, finish = now + X.CAST_SECS * 1000, channel = false,
        locked = locked, after = function(g) if (SM.casting or g.always) and g:IsVisible() then castAgain(g) end end })
end

function X.Fill()
    local f = X.page
    if not f then return end
    local lines = f.lines
    lines:Begin()
    local rows = X.Rows()
    lines:Draw({ rows[1] }, X.ROWS_Y)
    lines:Cards(rows, X.CARDS, X.ROWS_Y + X.LINE_H + 4)
    lines:End()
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
            X.Square(p, row)
        end
    end
    local less = X.Less()
    f.note:SetText((less and less .. " " or "") .. X.NOTE)
end

-------------------------------------------------------------------------------
-- The page
-------------------------------------------------------------------------------
X.EIGHT = 8                                    -- the last of those in two columns
function X.Wide() return math.max(90, math.min(S.WIDTH, (O.Wide()))) end
-- Where the i-th sample stands, and its heading's place if it has one over it. -> x, y, its heading's y (nil: none)
function X.At(i)
    local by = X.ROWS[i].by
    if by then
        local x, y = X.At(by)
        return x + (i - X.EIGHT) * (X.Wide() + X.BY), y, nil
    end
    local col, line = math.floor((i - 1) / (X.LINES + 1)), (i - 1) % (X.LINES + 1)
    local x, y = 14 + col * X.COL, X.Top() + X.HEAD + line * X.ROW + (line == X.LINES and 20 or 0)
    return x - (X.ROWS[i].left or 0), y, (line == 0 or line == X.LINES) and y - X.HEAD or nil
end
-- (A friend's has your own side's crest.)
function X.Square(p, row)
    local class = row.class or "normal"
    if row.who then class = S.Crest() and O.SideOf("player") or nil end
    S.Square(p, { level = row.level or X.MINE, mine = X.MINE, range = X.RANGE, class = class, mark = row.mark, friend = p.ally })
end
local function plate(f, i)
    local row = X.ROWS[i]
    local x, y = X.At(i)
    local p = S.New(f)
    p.index, p.always, p.own = i, row.always or false, row.own or false
    if row.who then S.Who(p, row.who) end
    S.Place(p)
    S.Wide(p, X.Wide())
    p:SetPoint("TOPLEFT", f, "TOPLEFT", x + X.ROOM, -y)
    S.Name(p, row.name or "Sample enemy")
    X.Square(p, row)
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
    p.says:SetText(row.says or "")
    return p
end

function X.Build(parent)
    local f = CreateFrame("Frame", nil, parent)
    X.page = f
    f.lines = ns.ui.ChoiceLines(f, { width = X.W, row = X.LINE_H, again = X.Fill })
    X.top = X.ROWS_Y + X.LINE_H + 4 + f.lines:CardsHigh(X.Rows(true), X.CARDS) + 8
    f.plates = {}
    for i = 1, #X.ROWS do
        f.plates[i] = plate(f, i)
        local x, _, y = X.At(i)
        if y then
            local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", x + (X.ROWS[i].left or 0), -y)
            h:SetText(X.HEADS[i])
        end
    end
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", 14, 14)
    f.note:SetWidth(X.W - 130)
    f.note:SetText(X.NOTE)
    f.note:SetJustifyH("LEFT")
    f:SetScript("OnHide", function()
        for _, p in ipairs(f.plates) do                                  -- (nothing left pulsing or running)
            B.Off(p.bar); S.CastOver(p)
            if p.picture then Q.Picture(p.picture, nil) end
        end
    end)
    return f
end
function X.Shown() return ns.editPanes.Shown("plates") end
ns:Register("editPane", "plates", { name = "Flow's nameplates", short = "Nameplates", order = 5, icon = "Interface\\Icons\\Ability_Physical_Taunt",
    page = X.Build, fill = X.Fill, follow = true })

-- "Flow Edit Mode: what shows" has it with everything else, and it's gone when that ends.
ns:Register("editEntry", "threatbars", {
    label = "Nameplates and unit frames (samples)", place = "On your screen", frame = "FlowHUD", sample = true,
    tip = "Flow HUD: samples of Flow's nameplates and unit frames, and the sizes and looks to choose from. Also /flow frames and /flow plates config.",
    get = function() return X.Shown() end,
    set = function(on) if on then ns.editPanes.Show("plates") else ns.editPanes.Close() end end,
})
