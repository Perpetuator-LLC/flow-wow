-------------------------------------------------------------------------------
-- Flow - Frames/Choices.lua
-- (Flow Unit Frames) Every choice there is for a unit frame, its first value for each kind of frame, and the ones you
-- made. What all frames share (the bars' picture, letters, gap, colours) is ns.style's (UI/Style.lua), not here.
--
--   ns.frameChoices.KINDS             the frames: { key, label, one (what each of several is called, with its number), tab, units, off (not on at first) }
--   ns.frameChoices.FIELDS            the choices: { key, label, options = { { key, words, tip }, ... } or fn(kind), more, only, tip }
--   C.Get(kind, field) -> its value: yours, else the first one for that kind, else the first one for all
--   C.Set(kind, field, value)         a value that is the first one is saved as none
--   C.Spec(kind) -> all of them in one table, for whoever draws (made again after a change)
--   C.Reset(kind)                     C.Take(kind) before it, and C.Give(kind, that) after it, bring all of it back
--   C.Copy(from, kind)                as another one is
--   C.OnChange(fn(kind))
--   C.Options(kind, f), C.Say(kind, f) what there is to choose from for it now, and what the line is called. C.Own(kind, f): its number of your own
--
-- least, most (26.53.317): any number between the two will do; the options are a few to click, and the page has a box for the rest ("Own").
--
-- more: behind "More" on the page (few choices in sight), but not for the kinds in front. only = { kind = true }: this one is for those kinds only.
-- Saved for each character: ns.db.screen.unitFrameLook[kind][field], and .most (C.Most).
-------------------------------------------------------------------------------

local _, ns = ...
local C = {}
ns.frameChoices = C

C.KINDS = {
    { key = "player", label = "You", tab = "You", units = { "player" } },
    { key = "target", label = "Your target", tab = "Target", units = { "target" } },
    { key = "targettarget", label = "Target's target", tab = "Its target", units = { "targettarget" } },
    { key = "focus", label = "Your focus", tab = "Focus", units = { "focus" } },
    { key = "focustarget", label = "Focus's target", tab = "Focus target", units = { "focustarget" }, off = true },
    { key = "pet", label = "Your pet", tab = "Pet", units = { "pet" } },
    { key = "party", label = "Your party", one = "Party", tab = "Party", units = { "party1", "party2", "party3", "party4" } },
    { key = "partypet", label = "Your party's pets", one = "Party pet", tab = "Party pets", units = { "partypet1", "partypet2", "partypet3", "partypet4" }, off = true },
    { key = "raid", label = "Your raid", tab = "Raid", units = {}, many = 40 },        -- (the game gives each button its unit: Frames/Raid.lua)
    { key = "boss", label = "Bosses", one = "Boss", tab = "Bosses", units = { "boss1", "boss2", "boss3", "boss4", "boss5" } },
}
local byKey, ofUnit = {}, {}
for _, k in ipairs(C.KINDS) do
    byKey[k.key] = k
    for _, u in ipairs(k.units) do ofUnit[u] = k.key end
    for i = 1, k.many or 0 do ofUnit[k.key .. i] = k.key end
end
function C.Kind(key) return byKey[key] end
-- "party3" -> "party"; one Flow has no frame for is its own.
function C.KindOf(unit) return ofUnit[unit] or unit end

-------------------------------------------------------------------------------
-- The choices
-------------------------------------------------------------------------------
local function numbers(list)
    local out = {}
    for i, n in ipairs(list) do out[i] = { n, tostring(n) } end
    return out
end
C.ON = { { true, "On" }, { false, "Off" } }
C.CASTS = {
    { "in", "In the frame", "Health and power make room for it while somebody casts. The frame is as high either way." },
    { "under", "Below it", "It hangs under the frame, and its room is kept free." },
    { false, "Off" },
}
-- (26.53.272) Yours may have a place of its own: Flow Cast Bar, which stands without Flow's frames too. Its own switch, said here as well.
C.OWN = { "own", "On its own", "Flow Cast Bar: you move it where you like, in place of the game's. Its choices are on the tab Cast bar." }
C.CASTS_YOU = { C.CASTS[1], C.CASTS[2], C.OWN, C.CASTS[3] }
C.CASTS_SLIM = { { "in", "On", "Over the bars." }, { false, "Off" } }      -- (one way only there)
C.WHERE = {
    { "off", "Off", "None on this frame." },
    { "top", "Above", "Over the frame, the next ones upward." },
    { "bottom", "Below", "Under the frame, clear of its cast bar." },
    { "left", "Left", "Beside the frame, at its left." },
    { "right", "Right", "Beside the frame, at its right." },
    { "on", "On it", "On the frame itself: debuffs at its right end, buffs at its lower left." },
}
C.SIZES = { { 12, "Tiny" }, { 16, "Small" }, { 22, "Medium" }, { 30, "Big" }, { 40, "Huge" } }
C.COUNTS = numbers({ 1, 2, 4, 8, 12, 16 })
-- (26.53.317) "Specify how many of the debuffs and buffs they want to go wide ... if you've got a clear run, you can just let it go completely from the
-- left to the right." Over and under the frame how many stand in a row, beside it how many under each other. AR.Plan keeps it on the screen.
C.ROW = { { "fit", "What fits", "As many as fit the frame's width. More start the next row, further out." },
    { "all", "All", "All in one row, past the frame's end. On to the other side where the screen or a frame locked to it is in the way, and a second row only where neither has room." } }
C.COLUMN = { { "fit", "What fits", "As many under each other as the frame is high. More stand beside them, further out." },
    { "all", "All", "All under each other, past the frame's lower end. Upward where the screen or a frame locked to it is in the way, and a second column only where neither has room." } }
local ROWS = {}                                   -- (not the raid's: its frames stand side by side, with no room past their ends)
for _, k in ipairs(C.KINDS) do ROWS[k.key] = k.key ~= "raid" end
local function rowOf(area) return { key = area .. "Row", label = "In a row", area = area .. "s", row = true, only = ROWS, least = 1, most = 16, options = C.ROW,
    beside = { label = "How high", options = C.COLUMN } } end
local GROUP = { party = true, raid = true }      -- (what these are for: in sight there, under More for the rest)
-- Its health's numbers: every mix of the three ticks (BP.NumberTicks), the nameplates' too.
C.NUMBERS = {}
for i, d in ipairs(ns.barParts.MIXES) do C.NUMBERS[i] = { d.key, d.label } end
-- (What they were called until 26.53.223.)
function C.Renamed(numbers)
    if numbers == "both" then return ns.style.LeftOnly() and "amount" or "full" end
    return numbers == "current" and "amount" or numbers
end
-- The cards of the page (ns.ui.ChoiceLines' Cards), and which of them each choice is in.
C.CARDS = { { key = "size", title = "Size and place", col = 1 }, { key = "picture", title = "Picture", col = 1 }, { key = "words", title = "Name and numbers", col = 1 },
    { key = "auras", title = "Buffs and debuffs", col = 2 }, { key = "bars", title = "Bars and casting", col = 2 } }
local CARD = { look = "size", width = "size", high = "size", groups = "size", picture = "picture", side = "picture", words = "words", numbers = "words", powerText = "words", level = "words" }
function C.CardOf(f) return f.card or CARD[f.key] or (f.area or f.key == "buffs" or f.key == "debuffs") and "auras" or "bars" end
C.FIELDS = {
    { key = "look", label = "Look", options = {
        { "full", "Full", "High bars with the words in and over them, and a picture beside them." },
        { "slim", "Slim", "Flat and low, drawn as Flow's nameplates are." } } },
    { key = "width", label = "Width", full = true, tip = "How wide its bars are. A picture stands beside them and makes the frame wider: the whole frame's size is said over the sample.", least = 30, most = 400, sizes = true, options = numbers({ 90, 120, 150, 180 }) },
    { key = "high", label = "Height", full = true, tip = "How high its health is. A picture grows with it, away from the bars: they stay as wide, where they are.", least = 10, most = 60, sizes = true, options = numbers({ 16, 20, 26, 32 }) },
    { key = "picture", label = "Picture", full = true, options = {
        { "none", "None", "No picture." },
        { "still", "Still", "Round, in the game's own dragon frame for an elite, gold, or a rare one, silver." },
        { "moving", "Moving", "The person itself, moving, in a square: the game can't cut it round. An elite or a rare one has its small sign at the corner. In dungeons the game may keep it from add-ons: then a still one stands in the same square." } } },
    { key = "words", label = "Name", full = true, options = {
        { "above", "Over the bars", "The level and the name have a line of their own." },
        { "in", "In the bar", "In the health bar, and the numbers at its end." } } },
    { key = "numbers", label = "Health as", options = C.NUMBERS },
    { key = "powerText", label = "Power as", full = true, tip = "Mana, rage or energy, in its bar.", options = C.NUMBERS },
    { key = "debuffs", label = "Debuffs", options = C.WHERE },
    { key = "debuffWhich", label = "Which", area = "debuffs", more = true, front = GROUP, options = {
        { "all", "All" }, { "mine", "Mine", "Only the ones from you or your pet." },
        { "remove", "I can remove", "Only the kinds your own spells take off: curses, poisons, diseases or magic." } } },
    { key = "debuffSize", label = "Their size", area = "debuffs", options = C.SIZES },
    rowOf("debuff"),
    { key = "debuffCount", label = "At most", area = "debuffs", more = true, options = C.COUNTS },
    { key = "buffs", label = "Buffs", options = C.WHERE },
    { key = "buffWhich", label = "Which", area = "buffs", more = true, front = GROUP, options = { { "all", "All" }, { "mine", "Mine", "Only the ones from you or your pet." },
        { "watch", "The ones I give", "The buffs your class has for others, by the spells you know: each is there, or marked red while it's missing. Too far away to tell: a question mark." } } },
    { key = "buffSize", label = "Their size", area = "buffs", options = C.SIZES },
    rowOf("buff"),
    { key = "buffCount", label = "At most", area = "buffs", more = true, options = C.COUNTS },

    { key = "groups", label = "Groups", only = { raid = true }, options = { { "across", "Side by side", "Each group of five under one another, the groups side by side." },
        { "down", "In rows", "Each group of five side by side, the groups under one another." } } },
    { key = "combo", label = "Combo points", only = { player = true, target = true }, class = { ROGUE = true, DRUID = true }, options = C.ON,
        tip = "Dashes or dots, as on the nameplates, in a line of their own in the frame. They turn green when a finisher is ready. WoW's own go while these show." },
    { key = "mana", label = "Mana in a form", full = true, only = { player = true }, class = { DRUID = true }, options = C.ON,
        tip = "A thin line of your mana while you have energy or rage. WoW's own goes while this shows." },
    { key = "level", label = "Level", full = true, more = true, options = C.ON },
    { key = "crest", label = "Horde or Alliance", only = { target = true, targettarget = true, focus = true, focustarget = true }, options = C.ON, card = "words",
        tip = "A small crest of their side by a player's name. Nothing for anybody else." },
    { key = "side", label = "Picture at", full = true, more = true, options = { { "left", "Left" }, { "right", "Right" } } },
    { key = "power", label = "Power", full = true, more = true, tip = "Mana, rage or energy.", options = C.ON },
    { key = "cast", label = "Cast bar", only = { player = true, target = true, focus = true, boss = true, party = true }, options = C.CASTS, slim = C.CASTS_SLIM },
    { key = "range", label = "Fade far away", more = true, only = { party = true, raid = true }, tip = "Fainter while your spells don't reach them.", options = C.ON },
}
local fields = {}
for _, f in ipairs(C.FIELDS) do fields[f.key] = f end
function C.Field(key) return fields[key] end

-- What each has until you choose: for all, and for one kind over that. (You: Flow Buffs has your buffs; what hurts you is big, and off while
-- Flow Buffs lists it: C.First.)
C.FIRST = {
    all = { look = "full", width = 180, high = 20, picture = "none", words = "above", side = "left", numbers = "full", level = true, power = true, cast = "in", range = true, groups = "across", powerText = "none", combo = false, mana = true, crest = true,
        debuffs = "off", debuffSize = 22, debuffRow = "fit", debuffWhich = "all", debuffCount = 8, buffs = "off", buffSize = 22, buffRow = "fit", buffWhich = "all", buffCount = 8 },
    player = { width = 139, high = 26, powerText = "total", picture = "still", debuffs = "top", debuffSize = 30 },
    target = { width = 139, high = 26, powerText = "percent", combo = true, picture = "still", side = "right", debuffs = "top", debuffSize = 30, buffs = "bottom", buffCount = 16 },
    focus = { width = 122, picture = "still", side = "right", debuffs = "top" },
    targettarget = { width = 120, high = 16, words = "in", numbers = "percent" },
    focustarget = { width = 120, high = 16, words = "in", numbers = "percent" },
    pet = { width = 120, high = 16, words = "in", numbers = "percent" },
    partypet = { width = 90, high = 12, words = "in", numbers = "none", level = false, power = false },
    boss = { width = 180, high = 20, power = false },
    -- (Somebody in your group: only what you can do something about.)
    party = { width = 150, debuffs = "right", debuffWhich = "remove", debuffSize = 30, debuffCount = 4, buffs = "bottom", buffWhich = "watch", buffSize = 16 },
    raid = { width = 90, high = 32, words = "in", numbers = "none", level = false, power = false, debuffs = "on", debuffWhich = "remove", debuffSize = 22, debuffCount = 1,
        buffs = "on", buffWhich = "watch", buffSize = 12 },
}

-------------------------------------------------------------------------------
-- Yours
-------------------------------------------------------------------------------
local function saved(make)
    local d = ns.db and ns.db.screen
    if not d then
        if not (make and ns.db) then return nil end
        d = {}
        ns.db.screen = d
    end
    if type(d.unitFrameLook) ~= "table" then
        if not make then return nil end
        d.unitFrameLook = {}
    end
    return d.unitFrameLook
end
-- What there is to choose from for this kind, as it is now.
function C.Options(kind, f)
    local slim = C.Get(kind, "look") ~= "full"
    if kind == "player" and f.key == "cast" then return slim and { C.CASTS_SLIM[1], C.OWN, C.CASTS_SLIM[2] } or C.CASTS_YOU end
    if f.sizes then return C.Sizes(kind, f) end
    if f.beside and C.Beside(kind, f) then return f.beside.options end
    return f.slim and slim and f.slim or f.options
end
-- Do its icons stand beside the frame?
function C.Beside(kind, f)
    local where = C.Get(kind, f.area)
    return where == "left" or where == "right"
end
-- What a choice is called for this kind, as it is now, and its tip.
function C.Say(kind, f) return f.beside and C.Beside(kind, f) and f.beside.label or f.label, f.tip end
-- The number of your own it may have (ns.ui.ChoiceLines' `own`), or nil. What the box begins with while no number is chosen: as many as there may be.
function C.Own(kind, f)
    if not f.least then return nil end
    return { id = kind .. "." .. f.key, least = f.least, most = f.most, tip = f.row and (C.Beside(kind, f) and "So many under each other." or "So many in a row.") or nil, now = f.row and function()
        local key = f.area:gsub("s$", "")
        return math.min(f.most, C.Get(kind, key .. "Which") == "watch" and math.max(1, #ns.frameActs.Gives()) or C.Get(kind, key .. "Count"))
    end or nil }
end
-- Pure: has a list of options this one?
function C.Has(options, value)
    for _, o in ipairs(options) do if o[1] == value then return true end end
    return false
end
-- (A size may be any between its bounds: the ones offered are only the usual.)
function C.Fits(f, value)
    if f.least and type(value) == "number" then return value >= f.least and value <= f.most end
    return C.Has(f.options, value)
end
-- (26.53.317) "Let's just give them, like, you know, 4 options. And then the 5th ... they can enter a field." Four, the default one always among them: in
-- place of the usual one that's nearest to it.
function C.Sizes(kind, f)
    local first, near = C.First(kind, f.key), 1
    if C.Has(f.options, first) then return f.options end
    local out = {}
    for i, o in ipairs(f.options) do
        out[i] = o
        if math.abs(o[1] - first) < math.abs(f.options[near][1] - first) then near = i end
    end
    out[near] = { first, tostring(first) }
    return out
end
-- (26.53.207) Your own debuffs stand once: "I like using the buff bar ... I've got buffs, debuffs, cooldowns all grouped together in one
-- area". While Flow Buffs lists them your own frame has none, until you choose otherwise. (elsewhere: a self-test says it, nil: asked.)
function C.Elsewhere()
    if C.elsewhere ~= nil then return C.elsewhere end
    return ns.buffStrip.ShowsDebuffs()
end
function C.First(kind, key)
    local own = C.FIRST[kind] and C.FIRST[kind][key]
    if kind == "player" and key == "debuffs" and C.Elsewhere() then return "off" end
    -- (The numbers had one choice for all frames until now: /flow frames text. It's still the first one of the large ones.)
    if key == "numbers" and own == nil then
        return ns.unitFrames.TextMode()
    end
    -- (So has its power's now: every frame's, on the page All.)
    local every = key == "powerText" and ns.db and ns.db.screen and ns.db.screen.unitFramePower or nil
    if every and C.Has(C.NUMBERS, every) then return every end
    if own == nil then own = C.FIRST.all[key] end
    return own
end
-- What's chosen for the frame itself.
local function chosen(kind, key)
    local look = saved()
    local own = look and look[kind] and look[kind][key]
    if key == "numbers" then own = C.Renamed(own) end
    if own ~= nil and C.Fits(fields[key], own) then return own end
    return C.First(kind, key)
end
function C.Get(kind, key)
    if kind == "player" and key == "cast" and ns.castBar.Ticked() then return "own" end
    return chosen(kind, key)
end
-- Is this choice one for this kind, and for your class?
function C.Class() return (select(2, UnitClass("player"))) end          -- (the self-tests stand in for it)
function C.For(kind, f) return not (f.only and not f.only[kind] or f.class and not f.class[C.Class()]) end
-- Does this choice do anything for this kind, as it is now? (A slim one has no height of its own; no debuffs, no size of them.)
function C.Used(kind, f)
    if not C.For(kind, f) then return false end
    if f.key == "powerText" and not C.Get(kind, "power") then return false end
    if f.full and C.Get(kind, "look") ~= "full" then return false end
    if f.key == "side" and C.Get(kind, "picture") == "none" then return false end
    if f.area and C.Get(kind, f.area) == "off" then return false end
    if f.row and C.Get(kind, f.area) == "on" then return false end
    if f.key == "buffCount" and C.Get(kind, "buffWhich") == "watch" then return false end        -- (as many as you have)
    return true
end
-- Is it under More for this kind?
function C.Behind(kind, f) return (f.more and not (f.front and f.front[kind])) and true or false end
-- No picture larger than this (26.53.280, Widths.lua: one on a low, narrow frame was less high than the frame, and stays so until you choose
-- a height or a picture for it). nil: as high as the frame.
function C.Most(kind)
    local look = saved()
    local n = look and look[kind] and look[kind].most
    return type(n) == "number" and n > 0 and n or nil
end
local specs = {}
function C.Spec(kind)
    local s = specs[kind]
    if not s then
        s = { kind = kind }
        for _, f in ipairs(C.FIELDS) do
            if C.For(kind, f) then s[f.key] = C.Get(kind, f.key) else s[f.key] = false end
        end
        -- (None on the frame; after an error of Flow Cast Bar's, what you had chosen for the frame: 26.53.273.)
        if s.cast == "own" then s.cast = not ns.castBar.On() and chosen(kind, "cast") or false end
        s.most = C.Most(kind)
        specs[kind] = s
    end
    return s
end
C.heard = {}
function C.OnChange(fn) C.heard[#C.heard + 1] = fn end
function C.Changed(kind)
    wipe(specs)
    for _, fn in ipairs(C.heard) do fn(kind) end
end
function C.Forget() wipe(specs) end          -- (the saved choices are others now: a login, a test)
-- Kept, and nobody told: for what goes on changing (a corner being dragged), which says C.Changed when it's done.
function C.Put(kind, key, value)
    local look = saved(true)
    local own = look[kind] or {}
    look[kind] = own
    own[key] = nil
    if key == "high" or key == "picture" then own.most = nil end
    if C.First(kind, key) ~= value then own[key] = value end
    if next(own) == nil then look[kind] = nil end
    wipe(specs)
end
function C.Set(kind, key, value)
    local f = fields[key]
    if kind == "player" and key == "cast" then
        if value == "own" then if not ns.castBar.Ticked() then ns.castBar.SetOn(true) end return true end
        if f and C.Has(f.options, value) and ns.castBar.Ticked() then ns.castBar.SetOn(false) end
    end
    if not (f and byKey[kind] and C.Fits(f, value)) then return false end
    C.Put(kind, key, value)
    C.Changed(kind)
    return true
end
-- All that both have a choice for, as it is on `from` now. What only `kind` has stays as it is; so do its place and its size.
function C.Copy(from, kind)
    if from == kind or not (byKey[from] and byKey[kind]) then return false end
    local own = {}
    for _, f in ipairs(C.FIELDS) do
        if not f.only or f.only[kind] then
            local value = chosen((not f.only or f.only[from]) and from or kind, f.key)
            if value ~= C.First(kind, f.key) then own[f.key] = value end
        end
    end
    own.most = C.Most(from)
    saved(true)[kind] = next(own) ~= nil and own or nil
    C.Changed(kind)
    return true
end
-- (Widths.lua) A width from before, said as the bars' (nil: the default one), and its picture no larger than that.
function C.Carry(kind, width, most)
    local look = saved(true)
    local own = look[kind] or {}
    own.width, own.most = width, most
    look[kind] = next(own) ~= nil and own or nil
    wipe(specs)
end
function C.Reset(kind)
    local look = saved()
    if look then look[kind] = nil end
    C.Changed(kind)
end
function C.Take(kind)
    local look, out = saved(), {}
    for key, v in pairs(look and look[kind] or {}) do out[key] = v end
    return out
end
function C.Give(kind, own)
    local now = {}
    for key, v in pairs(own) do now[key] = v end
    saved(true)[kind] = next(now) ~= nil and now or nil
    C.Changed(kind)
end
ns:PerCharacter("screen.unitFrameLook", { adopt = function(old) return old end })
ns:OnLoad(function() C.Forget() end)
-- (A self-test starts with none of yours.)
ns:Register("testAside", "unit frame choices", {
    take = function()
        local d = ns.db.screen or {}
        local that = { d, d.unitFrameLook, C.elsewhere }
        d.unitFrameLook, C.elsewhere = nil, false
        C.Forget()
        return that
    end,
    back = function(that)
        that[1].unitFrameLook, C.elsewhere = that[2], that[3]
        C.Forget()
    end,
})
