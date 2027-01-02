-------------------------------------------------------------------------------
-- Flow - UnitFrames.lua
-- "Flow Unit Frames": you, your target, its target, your focus, its target, your pet, your party, your raid and bosses as frames of Flow's own, in place
-- of the game's. Off until switched on (Flow Settings, On your screen, or /flow frames on), and not checked in game yet. While it is
-- off this file makes no frame, listens to no unit event and touches nothing of the game's.
--
-- Each frame is one click-to-target button (the game's secure unit button, so left-click targets and right-click opens the unit's
-- menu, in a fight too) with a drawing on it. This file makes the buttons, places them, listens, and hides the game's own; the rest:
--   Frames/Choices.lua   what can be chosen for each kind of frame, and its first value
--   Frames/Draw.lua      the full look; the slim one is a nameplate's drawing (PlateSlim.lua), which the full one uses too
--   Frames/Auras.lua     the two areas, buffs and debuffs, which the game itself fills in a fight
--   Frames/Page.lua      the page Unit frames of Flow HUD
--   Frames/Sample.lua    the made-up people: on the page, and in Flow Edit Mode on every frame where nobody is there
--   Frames/Back.lua      an error in one of them: the game's own comes back. So nothing here draws, places or listens unguarded: timed()
--                        and run() for one frame, guarded() for its part of UF.Apply, step() for what no frame hangs on
-- The button is secure: made, placed, sized and shown out of a fight only. The drawing isn't: nothing secure hangs on it, so
-- it may change in one.
-- Dead, ghost and offline say so. A party member out of range fades.
--
-- Written fresh, copied from no other add-on. Look only: nothing here casts or
-- changes the game; the frames only read health, power and casts.
--
-- Secure frames can't be made, moved, resized or shown by add-on code in a
-- fight: all of that waits for the fight to end (UF.pending); which frames
-- stand is the game's own doing (RegisterUnitWatch), so a party member who
-- joins mid-fight gets a frame without Flow touching it.
-- Moved like Flow's buttons and the cooldown row: in edit mode (right-click a
-- Flow button, Edit buttons), each frame has a handle to drag and to resize
-- with the mouse wheel (ns:MoveHandle, edit = true); never in a fight.
-- The game's own frames go while Flow's stand in for them (a second tick, on
-- at first): see-through and not clickable, kept so, and put back as they were
-- (Modules/Fade.lua, which says why not Hide()). Only what Flow has a frame
-- for: the party frames stay while Flow's are off (UF.StockPlan).
--
-- /flow frames: the window with the samples and the choices, the nameplates' too (PlateThreatSample.lua); on | off | reset |
--   scale <0.5-2> | text <full|total|amount|percent|none> | game hide|show
-------------------------------------------------------------------------------

local _, ns = ...
local S, Q, C, FD, AR, FB = ns.plateSlim, ns.plateSquare, ns.frameChoices, ns.frameDraw, ns.auraArea, ns.frameBack
local UF = {}
ns.unitFrames = UF

UF.UNITS = {}
UF.LABELS = {}          -- what each frame is called, and has for its name in edit mode
for _, k in ipairs(C.KINDS) do
    for i, unit in ipairs(k.units) do
        UF.UNITS[#UF.UNITS + 1] = unit
        UF.LABELS[unit] = k.one and k.one .. " " .. i or k.label
    end
    if k.many then UF.LABELS[k.key] = k.label end       -- (all of them are one to place)
end
-- The slim look: how wide each kind's lines are, in a nameplate's units, and how much larger than a nameplate.
-- tall: the same with words in its bars, which is about as wide on the screen, with more height.
local LARGE = { wide = 140, k = 1.5, tall = { wide = 190, k = 1.1 } }
local SMALL = { wide = 84, k = 1.1, tall = { wide = 104, k = 1 } }
UF.SHAPE = { player = LARGE, target = LARGE, focus = { wide = 124, k = 1.25, tall = { wide = 155, k = 1 } }, targettarget = SMALL, focustarget = SMALL,
    pet = SMALL, party = { wide = 124, k = 1.25, tall = { wide = 155, k = 1 } }, partypet = SMALL, raid = SMALL, boss = { wide = 124, k = 1.25, tall = { wide = 155, k = 1 } } }
UF.TALL = 1.25          -- from this size on, a slim frame has its words in its bars
UF.START = { target = 1.3 }     -- how large a slim one is beside the others until you size it yourself
UF.REACH = 3            -- a click this far above or under a frame is still on it: slim ones are thin
UF.EVERY = 0.25         -- seconds between looks at whether an edit mode came or went
UF.SLOW = 2             -- every this many of those: the range, and somebody's target (the game sends no events for it)
UF.FAR = 0.5            -- how faint one out of range is
UF.TEXT_MODES = {}           -- (the nameplates' "Health as", and none: Frames/Choices.lua)
for i, d in ipairs(C.NUMBERS) do UF.TEXT_MODES[i] = d[1] end
-- The game's own frames that these stand in for, by Flow's kind. Not every client has every one: Forever's party
-- is PartyFrame, with CompactPartyFrame in it (its "raid-style" look); the numbered ones are older clients'.
UF.STOCK_OF = { player = { "PlayerFrame" }, target = { "TargetFrame" }, targettarget = { "TargetFrameToT" }, pet = { "PetFrame" },
    focus = { "FocusFrame" }, focustarget = { "FocusFrameToT" },
    party = { "PartyFrame", "CompactPartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4" },
    raid = { "CompactRaidFrameContainer" },          -- (its strip at the screen's side is a tick of its own: Frames/Hide.lua)
    partypet = {},                                    -- (the game's party frames have them, and go with those)
    boss = { "BossTargetFrameContainer" } }
-- What sits in those and isn't a part of what Flow's stand for: it stays (combo points round the target's portrait, totems, a druid's mana
-- in a form, how happy the pet is). Two of them go too, while Flow's own of each shows: Frames/Extra.lua.
UF.EXTRAS = { "ComboFrame", "ComboPointPlayerFrame", "TotemFrame", "AlternatePowerBar", "PetFrameHappiness" }
UF.HIDE_LABEL = "Hide the game's own player and target frames"
UF.HIDE_GROUP = "Hide the game's own party and raid frames"
-- The unit events each part is drawn again on (asked of the game for that one unit only).
UF.HEALTH_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_FLAGS" }
UF.WHO_EVENTS = { "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED", "UNIT_FACTION" }
UF.CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }
UF.PICTURE_EVENTS = { "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }
-- Is somebody of your group in reach? (Where the game tells, nothing looks.)
UF.RANGE_EVENT = "UNIT_IN_RANGE_UPDATE"
UF.POWER_EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }
-- Whose target each of these is: the game sends nothing for them itself.
UF.OF = { targettarget = "target", focustarget = "focus" }
-- In a raid these make room for the raid's frames, once Flow's stand.
UF.OFGROUP = { party = true, partypet = true }
-- Where each frame goes at first: { point, x, y } from the screen's centre / corner. (26.53.211) Of those locked together at first
-- (Ties.lua, T.FIRST) only the first of each stands here by itself: the others hang from it, and these are for when it's switched off.
-- Measured for a screen 768 high (16:9 at a UI scale of 1, the tightest) up to 1200: nothing on anything else, each at its fullest.
UF.DEFAULTS = {
    player = { "CENTER", -300, -148 }, target = { "CENTER", 300, -148 },
    targettarget = { "CENTER", 480, -148 }, pet = { "CENTER", -131, -148 },
    focus = { "CENTER", -300, -17 }, focustarget = { "CENTER", -146, -17 },
    party1 = { "TOPLEFT", 12, -40 }, party2 = { "TOPLEFT", 12, -117 }, party3 = { "TOPLEFT", 12, -194 }, party4 = { "TOPLEFT", 12, -271 },
    raid = { "TOPLEFT", 410, -30 },
    partypet1 = { "TOPLEFT", 296, -56 }, partypet2 = { "TOPLEFT", 296, -133 }, partypet3 = { "TOPLEFT", 296, -210 }, partypet4 = { "TOPLEFT", 296, -287 },
    boss1 = { "TOPRIGHT", -260, -176 }, boss2 = { "TOPRIGHT", -260, -226 }, boss3 = { "TOPRIGHT", -260, -276 }, boss4 = { "TOPRIGHT", -260, -326 }, boss5 = { "TOPRIGHT", -260, -376 },
}
-- Where they went at first before that. A click on one in Flow Edit Mode kept its place as if you had put it there: UF.Unmoved.
UF.WAS = {
    player = { "CENTER", -300, -140 }, target = { "CENTER", 300, -140 },
    targettarget = { "CENTER", 480, -140 }, pet = { "CENTER", -480, -140 },
    focus = { "CENTER", -300, 60 }, focustarget = { "CENTER", -120, 60 },
    party1 = { "TOPLEFT", 30, -200 }, party2 = { "TOPLEFT", 30, -262 },
    party3 = { "TOPLEFT", 30, -324 }, party4 = { "TOPLEFT", 30, -386 },
    raid = { "TOPLEFT", 30, -200 },
    partypet1 = { "TOPLEFT", 330, -214 }, partypet2 = { "TOPLEFT", 330, -276 }, partypet3 = { "TOPLEFT", 330, -338 }, partypet4 = { "TOPLEFT", 330, -400 },
    boss1 = { "TOPRIGHT", -260, -240 }, boss2 = { "TOPRIGHT", -260, -300 }, boss3 = { "TOPRIGHT", -260, -360 }, boss4 = { "TOPRIGHT", -260, -420 }, boss5 = { "TOPRIGHT", -260, -480 },
}
-- Power wears the game's usual colours (what every unit frame uses), so they
-- are kept here; what is Flow's own (an empty frame) takes its colour from ns.theme.
UF.POWER_COLORS = {
    [0] = { 0.2, 0.4, 1 }, [1] = { 0.9, 0.15, 0.15 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 0.9, 0.2 },
    [4] = { 0.9, 0.9, 0.9 }, [6] = { 0, 0.8, 0.9 },
}

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
-- The game may hide a value in a fight: ns.api.Safe gives nil for one it hides.
local function safe(v)
    if ns.api and ns.api.Safe then return ns.api.Safe(v) end
    return v
end
local function db()
    ns.db.screen = ns.db.screen or {}
    return ns.db.screen
end

-------------------------------------------------------------------------------
-- Pure helpers (tested)
-------------------------------------------------------------------------------
function UF.Enabled() return ns.db ~= nil and ns.db.screen ~= nil and ns.db.screen.unitFrames == true end
-- The game's own player and target frames (and pet, party) go while Flow's are on, unless you untick it
-- (0.35.993: "if I turn on the unit frames, how do I hide the regular unit frames?"; on at first now).
function UF.StockHidden() return ns.db ~= nil and ns.db.screen ~= nil and ns.db.screen.unitFrameHideGame ~= false end
-- Every frame stands to be moved: the buttons' edit mode (Edit buttons) or Flow Edit Mode (0.35.993: the
-- frames whose unit isn't there, your target and party, weren't up to move in Flow Edit Mode).
function UF.Standing(buttons, flowEdit) return (buttons or flowEdit) and true or false end
function UF.EditingNow()
    return UF.Standing(ns.ButtonsEditing and ns.ButtonsEditing(), ns.editMode ~= nil and ns.editMode.active == true)
end
-- Pure: which of the game's frames go and which stay. stands: kind -> true when Flow's own frame of that kind
-- stands. A frame goes only for one of Flow's: nobody is left without any. The rest are named too, since one may
-- sit in a frame that goes (the target's target in the target's, the pet in yours). hides: your ticks, { units, group } (nil: both).
-- takes: those of UF.EXTRAS that Flow shows itself (nil: none). bar: the names of the game's own cast bar, when nothing of Flow's on your
-- frame stands in for it (26.53.284: locked to your frame in the game's Edit Mode it may sit in there, and would go with it; not read from the game). -> go, stay
function UF.StockPlan(stands, hides, takes, bar)
    local go, stay = {}, {}
    for _, k in ipairs(C.KINDS) do
        for _, name in ipairs(UF.STOCK_OF[k.key]) do
            local list = stands[k.key] and (not hides or hides[ns.frameHide.Of(k.key)]) and go or stay
            list[#list + 1] = name
        end
    end
    for _, name in ipairs(UF.EXTRAS) do
        local list = takes and takes[name] and (not hides or hides.units) and go or stay
        list[#list + 1] = name
    end
    for _, name in ipairs(bar or {}) do stay[#stay + 1] = name end
    return go, stay
end
-- Pure: what turning Flow Unit Frames on says: the first time, where WoW's own went and how to have them back;
-- in a fight, that all of it waits. nil: nothing to say.
function UF.OnWords(first, fight, hides)
    local out = {}
    if first and hides then
        out[1] = "Flow Unit Frames are on, so WoW's own are hidden. To have those back too, untick \"" .. UF.HIDE_LABEL
            .. "\": Flow Settings, or /flow frames, under All."
    end
    if fight then
        out[#out + 1] = hides and "You're in a fight: Flow's frames come, and WoW's go, when it's over."
            or "You're in a fight: Flow Unit Frames come when it's over."
    end
    return #out > 0 and table.concat(out, " ") or nil
end
function UF.TextMode()
    local v = C.Renamed(ns.db and ns.db.screen and ns.db.screen.unitFrameText or "both")
    for _, m in ipairs(UF.TEXT_MODES) do if v == m then return v end end
    return C.Renamed("both")
end
function UF.Scale()
    local v = ns.db and ns.db.screen and ns.db.screen.unitFrameScale
    return ns.ClampScale and ns.ClampScale(v) or 1
end
-- One frame's size: its own (the wheel in edit mode) or the one for all (/flow frames scale).
-- unit: whose (UF.START; nil: as the rest).
function UF.ScaleFor(saved, all, unit)
    local own = type(saved) == "table" and saved.scale or nil
    if not finite(own) then
        local kind = unit and C.KindOf(unit)
        own = (finite(all) and all or 1) * (kind and C.Get(kind, "look") == "slim" and UF.START[kind] or 1)
    end
    return ns.ClampScale and ns.ClampScale(own) or 1
end
-- Pure but for the size you chose: is one of this size tall enough for words in its bars?
function UF.Tall(scale)
    local d = S.Size()
    return (scale or 1) >= UF.TALL - 0.001 or (d.words or d.solo) == true
end
function UF.Label(unit) return UF.LABELS[unit] or tostring(unit) end
-- Pure: the events one frame listens to: { { event, unit, part } }, part "health", "who", "power", "auras", "cast", "picture", "range" or "all".
-- Somebody's target gets none of its own from the game: it is drawn again when they pick another
-- (and looked at a couple of times a second, UF.SLOW).
function UF.EventsFor(unit, auras, casts, picture, range)
    local out = {}
    if UF.OF[unit] then
        out[1] = { "UNIT_TARGET", UF.OF[unit], "all" }
        return out
    end
    for _, ev in ipairs(UF.HEALTH_EVENTS) do out[#out + 1] = { ev, unit, "health" } end
    for _, ev in ipairs(UF.WHO_EVENTS) do out[#out + 1] = { ev, unit, "who" } end
    out[#out + 1] = { "UNIT_FLAGS", unit, "side" }                             -- (flagged for PvP, or in a fight with you)
    for _, ev in ipairs(UF.POWER_EVENTS) do out[#out + 1] = { ev, unit, "power" } end
    if auras then out[#out + 1] = { "UNIT_AURA", unit, "auras" } end
    if casts then for _, ev in ipairs(UF.CAST_EVENTS) do out[#out + 1] = { ev, unit, "cast" } end end
    if picture then for _, ev in ipairs(UF.PICTURE_EVENTS) do out[#out + 1] = { ev, unit, "picture" } end end
    if range then out[#out + 1] = { UF.RANGE_EVENT, unit, "range" } end
    local whose = unit == "pet" and "player" or unit:match("^partypet(%d)$")
    if whose then out[#out + 1] = { "UNIT_PET", whose == "player" and whose or "party" .. whose, "all" } end
    return out
end

-- "Offline", "Ghost", "Dead" or nil.
function UF.StateText(dead, ghost, offline)
    if offline then return "Offline" end
    if ghost then return "Ghost" end
    if dead then return "Dead" end
    return nil
end

-- Its health's numbers (S.Words' first answer): "health" for the amount and the total and for "Dead", "amount", "percent", "both" (without the total),
-- "full", "ends" and "apart" (with the percent at the other end of its bar), or "" for nothing. mode: a key of BP.MIXES.
-- big: a tall one, with its words in the bars. What there's no room for goes after this (S.Fitting), and is never another thing than was ticked.
function UF.Says(mode, state, big)
    if state then return "health" end
    local what = ns.barParts.Mix(mode).says
    return big and FD.TWO[what] or what
end

-- How the unit feels about you (the game's reaction, 1 hostile to 8 exalted) -> r, g, b.
function UF.ReactionColor(reaction)
    if not finite(reaction) then return 0.7, 0.7, 0.7 end
    local c = reaction > 4 and S.FRIENDLY or S.Tone(reaction)                  -- (the nameplates' own)
    return c[1], c[2], c[3]
end

-- A player is its class's colour; everything else by reaction. -> r, g, b
function UF.NameColor(isPlayer, class, reaction)
    local c = isPlayer and S.ClassTone(class)
    if c then return c[1], c[2], c[3] end
    return UF.ReactionColor(reaction)
end

function UF.PowerColor(powerType)
    local c = UF.POWER_COLORS[powerType] or { 0.5, 0.5, 0.6 }
    return c[1], c[2], c[3]
end
-- Pure: where a frame goes: { point, relPoint, x, y } from what was saved, else its default.
-- saved: { point = { point, relPoint, x, y }, scale = n }, as ns:MoveHandle keeps it (or the bare four, as
-- this file first kept them).
function UF.Place(unit, saved)
    local at = type(saved) == "table" and (type(saved.point) == "table" and saved.point or saved) or nil
    if at and type(at[1]) == "string" and type(at[2]) == "string" and finite(at[3]) and finite(at[4]) then
        return { at[1], at[2], at[3], at[4] }
    end
    local d = UF.DEFAULTS[unit]
    if not d then return nil end
    return { d[1], d[1], d[2], d[3] }
end


-------------------------------------------------------------------------------
-- The game read
-------------------------------------------------------------------------------
-- Is there such a unit now? (Unwrapped first: a value the game hides is never tested.)
local function there(unit) return unit and safe(UnitExists(unit)) and true or false end

-------------------------------------------------------------------------------
-- The frames
-------------------------------------------------------------------------------
local frames = {}        -- unit -> its button
local movers = {}        -- unit -> its handle in edit mode (ns:MoveHandle)
local built = false
local ticker, slow
UF.pending = false       -- something waits for the fight to end
UF.editing = false       -- every frame stands now, its unit there or not, to be moved (edit mode)
function UF.Built() return built end


local function colorFor(unit)
    local isPlayer = safe(UnitIsPlayer and UnitIsPlayer(unit)) == true
    local class
    if isPlayer and UnitClass and ns.style.Colour() == "class" then local _, token = UnitClass(unit); class = safe(token) end
    if not isPlayer and UnitIsTapDenied and ns.rotation.Yes(UnitIsTapDenied(unit), false) then return unpack(S.TAPPED) end
    local reaction = UnitReaction and safe(UnitReaction(unit, "player")) or nil
    return UF.NameColor(isPlayer, class, reaction)
end

-- Fill a bar from two numbers. One the game hides in a fight is handed to the bar as it is
-- (a bar may take it; Flow never tests it).
local function fillBar(bar, rawCur, rawMax)
    local cur, max = safe(rawCur), safe(rawMax)
    if finite(cur) and finite(max) then
        bar:SetMinMaxValues(0, max > 0 and max or 1)
        bar:SetValue(max > 0 and cur or 0)       -- (a mob without any power: an empty line)
    else
        pcall(function() bar:SetMinMaxValues(0, rawMax); bar:SetValue(rawCur) end)
    end
end

UF.FillBar = fillBar
-- Its power in numbers, where it has room and you want them. One without any (a beast) has none.
function UF.PowerText(p, unit, cur, max)
    local what = p.powered
    if not p.layout or not what or what == "" then return end
    if safe(max) == 0 then p.pows.health:SetText(""); p.pows.percent:SetText("") return end
    ns.barParts.Health(p.pows, what, unit, cur, max, true)
    -- (26.53.275: "0/0" of somebody whose power the game hides. Its words go with the last of it.)
    local hidden = unit and ns.numbers.Hidden(max)
    if not (hidden or p.gated) then return end
    p.gated = hidden or nil
    for _, t in ipairs({ p.pows.health, p.pows.percent }) do
        if not (hidden and ns.numbers.WhileAny(t, unit)) then t:SetAlpha(1) end
    end
end
-- (For every frame: one that had its own goes along, as with health's: UF.SetText.)
function UF.PowerMode() return C.First("player", "powerText") end
function UF.SetPower(mode)
    if not C.Has(C.NUMBERS, mode) then return false end
    db().unitFramePower = mode
    for _, look in pairs(type(db().unitFrameLook) == "table" and db().unitFrameLook or {}) do look.powerText = nil end
    C.Forget()
    UF.Apply()
    return true
end

-- One drawing of a kind, real or a sample, on `parent` (which is never anchored to it). Its room: UF.Extent.
-- (Where it stands follows the square's size, in a fight too: p.moved.)
function UF.Hang(p)
    p:ClearAllPoints()
    if p.layout then p:SetPoint("TOPLEFT", p:GetParent(), "TOPLEFT", 0, 0) return end
    p:SetPoint("TOPLEFT", p:GetParent(), "TOPLEFT", S.Room(p), -p.lay.above)
end
-- Its shape for what's chosen and the size it has. scale: the frame's own (the wheel); whole: nothing above it has that scale, so the
-- drawing takes it.
function UF.Dress(p, kind, scale, whole)
    local spec = C.Spec(kind)
    FD.Use(p, spec)
    if p.layout then
        p.size = false
        p:SetScale(whole and scale or 1)
    else
        local shape = UF.SHAPE[kind]
        local tall = UF.Tall(scale)
        if tall then shape = shape.tall end
        p.size = tall and S.BIG or false
        p:SetScale(shape.k * (whole and scale or 1))
        p.wide = shape.wide
    end
    S.Place(p)
    S.DashesAgain(p)
end
function UF.Draw(parent, kind, scale, whole)
    local function mode() return C.Get(kind, "numbers") end
    local p = S.New(parent, 1, { power = true, bright = true, extra = FB.Extra, ending = function(f, big) return UF.Says(mode(), f.state, big) end })
    p.moved, p.state, p.unit, p.kind, p.numbers = UF.Hang, false, false, kind, mode
    p.lined = ns.style.Line
    UF.Dress(p, kind, scale or 1, whole)
    UF.Hang(p)
    return p
end
-- How wide and high the whole of it is, in its parent's units. (What isn't always there hangs out of it: a slim one's signs and picture
-- at the left, a full one's cast bar under it.)
function UF.Extent(p)
    local k = p:GetScale()
    if p.layout then return p.lay.width * k, p.lay.high * k end
    return (S.Room(p) + p.wide) * k, p.lay.side * k
end
-- Its health at the end of the name's line; cur and max may be hidden. state: "Dead" and the like, instead.
function UF.Numbers(p, unit, cur, max, state)
    state = state or false
    if p.state ~= state then
        p.state, p.told = state, nil
        S.PlaceWords(p)
    end
    if state then p.nums.health:SetText(state) return end

    S.Health(p, unit, cur, max)
end
-- Whether a mark the game hides is there at all is told by the unit's nameplate. -> the mark (may be hidden), or nil
function UF.Mark(unit)
    local O = ns.plateOwn
    local index = O.MarkOf(unit)
    if not Q.Hidden(index) then return finite(index) and index > 0 and index or nil end
    if Q.refused then return nil end
    local plate = O.PlateOf(unit)
    local its = plate and not (plate.IsForbidden and plate:IsForbidden()) and plate.UnitFrame and plate.UnitFrame.RaidTargetFrame or nil
    if its and ns.rotation.Yes(its:IsShown(), false) then return index end
    return nil
end

-- A player's side: "Horde", "Alliance", or nil for anybody else, and where the game won't say.
function UF.SideOf(unit)
    if not ns.rotation.Yes(UnitIsPlayer(unit), false) then return nil end
    local side = ns.plateOwn.SideOf(unit)
    return (side == "Horde" or side == "Alliance") and side or nil
end
local function updateSquare(f)
    local unit, s = f.unit, f.square
    s.level, s.class, s.mark = nil, nil, nil
    if there(unit) then
        s.level, s.class = ns.plateOwn.Kind(unit)
        s.mine = (ns.plateOwn.Kind("player"))
        s.friend = not (UnitCanAttack and ns.rotation.Yes(UnitCanAttack("player", unit), false))
        s.mark = UF.Mark(unit)
        s.class = C.Spec(f.kind).crest and UF.SideOf(unit) or s.class
    end
    if not S.Square(f.draw, s) then s.mark = nil; S.Square(f.draw, s) end
    if unit == "target" then S.Notch(f.draw, s.friend == false and there(unit)) end
end

-- (26.53.253) Your target's and your focus' say what a nameplate says: the (o) when it's for your step, what to do with them and how many. "The flow
-- target icon doesn't show on the unit frame of my target and I'd expect it to." One that sneaks may have no nameplate at all.
UF.MARKED = { target = true, focus = true }
function UF.Marks(f)
    if not UF.MARKED[f.unit] then return end
    local todo, now
    if there(f.unit) then todo, now = ns.questMarks.For(f.unit) end
    S.Marks(f.draw, todo, now)
end

-- (The one place that reads it. Either may be hidden: handed on, never compared, and never read back from a bar.)
function UF.Health(unit) return UnitHealth(unit), UnitHealthMax(unit) end
local function updateHealth(f)
    local unit, p = f.unit, f.draw
    if not there(unit) then return end
    local cur, max = UF.Health(unit)
    fillBar(p.health, cur, max)
    local dead = safe(UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) == true
    local ghost = safe(UnitIsGhost and UnitIsGhost(unit)) == true
    local offline = safe(UnitIsConnected and UnitIsConnected(unit)) == false
    local state = UF.StateText(dead, ghost, offline)
    UF.Numbers(p, unit, cur, max, state)
    if f.was ~= state then f.was = state; FB.Extra("auras", AR.Update, f.areas[2], true) end      -- (nobody dead is missing a buff)
end

-- Whose side they're on, in the colour of the name (26.53.264; UI/NameTone.lua, one choice with the nameplates). A name in the health bar stays
-- white: that bar has a colour of its own, and a name in another is hard to read on it.
function UF.Side(f)
    local unit, p = f.unit, f.draw
    if not there(unit) or p.layout and not p.lay.nameY then S.Tint(p, nil) return end
    local class
    if ns.nameTone.Choice() == "class" and safe(UnitIsPlayer(unit)) == true then class = safe((select(2, UnitClass(unit)))) end
    S.Tint(p, ns.nameTone.For(unit, class))
end
local function updateSide(f) FB.Extra("names", UF.Side, f) end

local function updateWho(f)
    local unit, p = f.unit, f.draw
    updateSide(f)
    if there(unit) then
        S.Name(p, (UnitName(unit)))
        p.health:SetStatusBarColor(colorFor(unit))
    else
        S.Name(p, UF.Label(unit))               -- (nobody: it isn't to be seen)
        UF.Numbers(p, unit, nil, nil, "")
    end
    updateSquare(f)
    FB.Extra("signs", UF.Marks, f)
end

function UF.Power(unit) return UnitPower(unit), UnitPowerMax(unit) end
-- (26.53.270) Has it no power at all, as most beasts and demons? "0/0" and "0%" stood in an empty bar on a Voidwalker Minion. max: the game hides
-- it for every creature. cur: it hides that too, but for one that has no power of that kind (its own notes on UnitPower say so): a 0 that can
-- be read beside a most that can't is "none". Unless that kind's amounts are never hidden: then a 0 may be an empty bar.
-- (26.53.275) "0/0" on a Syndicate Prowler all the same: it has a kind of power, rage, and none of it, and both are hidden. Every creature
-- without mana is so: in the maintainer's combat logs of December 2026, 553 kinds of them with rage, 189,599 lines of 0 of 0, and no more
-- than two that could have any (a druid in bear form, a change caught half way). What has mana is told as having mana. So a creature's rage
-- is none. creature: nobody's pet, and no player (theirs can be read).
UF.RAGE = 1
function UF.Creature(unit) return safe(UnitIsPlayer(unit)) == false and safe(UnitPlayerControlled(unit)) == false end
function UF.NeverHidden(ptype)
    local level = C_Secrets and C_Secrets.GetPowerTypeSecrecy and Enum and Enum.SecrecyLevel and Enum.SecrecyLevel.NeverSecret
    if level == nil then return false end
    local ok, v = pcall(C_Secrets.GetPowerTypeSecrecy, ptype)
    return ok and safe(v) == level
end
UF.powers, UF.powerLast = {}, {}        -- what the game told, for the diagnostics: words -> how often, and the last creature's name
function UF.Powerless(ptype, cur, max, creature)
    local most, left = safe(max), safe(cur)
    local none
    if most ~= nil then none = most <= 0
    else none = creature and ptype == UF.RAGE or left == 0 and not UF.NeverHidden(ptype) end
    return none, most, left
end
-- (A self-test's own stay out of it: they're about you, and no creature.)
ns:Register("testAside", "what the game told of power", { of = function() return UF end, empty = { "powers", "powerLast" } })
-- The kind of power, whose it is and its class go with it. (A creature's name as an example; never a player's.)
UF.POWER_WORDS = { [0] = "mana", [1] = "rage", [2] = "focus", [3] = "energy" }
local function noted(unit, ptype, creature, none, most, left)
    local class = safe((select(2, UnitClass(unit))))
    local said = (creature and "a creature" or "a player or a pet") .. ", class " .. tostring(class or "hidden") .. ", " .. (UF.POWER_WORDS[ptype] or "power " .. tostring(ptype or "hidden")) .. ": " .. (most == nil and "most hidden" or most <= 0 and "most 0" or "most told") .. (left == nil and ", amount hidden" or left == 0 and ", amount 0" or ", amount told")
        .. (none and ": no bar" or ": a bar")
    UF.powers[said] = (UF.powers[said] or 0) + 1
    if creature then UF.powerLast[said] = safe((UnitName(unit))) end
end
function UF.PowersSaid()
    local out = {}
    for said, n in pairs(UF.powers) do out[#out + 1] = said .. " (" .. n .. "x" .. (UF.powerLast[said] and ", the last " .. UF.powerLast[said] or "") .. ")" end
    table.sort(out)
    return "  power, as the game told it: " .. (#out > 0 and table.concat(out, "; ") or "nothing yet")
end
-- (The one place that asks: 0 mana, 1 rage, 2 focus, 3 energy; nil: hidden.) -> kind, is it a creature
function UF.PowerKind(unit) return UnitPowerType and safe((UnitPowerType(unit))), UF.Creature(unit) end
-- (26.53.287) Does it have mana? true, false, or nil: the game doesn't say. For every class's rules, so none asks a creature's most itself:
-- the game hides that (lint refuses it). The kind tells: in the combat logs of December 2026 every creature told as having mana had some.
UF.MANA = 0
function UF.HasMana(unit)
    local kind, creature = UF.PowerKind(unit)
    if kind == nil then return nil end
    if kind ~= UF.MANA then return false end
    local cur, max = UF.Power(unit)
    return not UF.Powerless(kind, cur, max, creature)
end
-- A drawing without a power bar, or with one again. (The slim look keeps the room of that thin line: only the bar goes.)
function UF.Without(p, none)
    none = none and true or false
    if (p.has.powerless or false) == none then return end
    p.has.powerless = none
    p.power:SetAlpha(none and not p.layout and 0 or 1)
    if not p.layout then return end
    local was = p.what
    S.Place(p)
    if p.what ~= was and p.tell then p.tell(p) end             -- (its health's numbers stood in the power bar)
end
local function updatePower(f)
    local unit, bar = f.unit, f.draw.power
    if f.draw.layout and not f.draw.spec.power then return end
    if not there(unit) then bar:SetMinMaxValues(0, 1); bar:SetValue(0); UF.PowerText(f.draw, unit, 0, 0) return end
    local ptype, creature = UF.PowerKind(unit)
    local cur, max = UF.Power(unit)
    local none, most, left = UF.Powerless(ptype, cur, max, creature)
    -- (Once for each new one, and when it changes.)
    if f.powerTold ~= none then f.powerTold = none; noted(unit, ptype, creature, none, most, left) end
    UF.Without(f.draw, none)
    f.draw.has.powerless = none
    if none then return end
    fillBar(bar, cur, max)
    FB.Extra("power", UF.PowerText, f.draw, unit, cur, max)
    bar:SetStatusBarColor(UF.PowerColor(ptype or 0))
end

-- Its picture, if you chose one: again for each new one.
local function updatePicture(f)
    local p = f.draw
    p.unit = there(f.unit) and f.unit or false
    if p.picture or S.PictureOf(p) ~= "none" then S.Picture(p) end
end

-- (Only where the game doesn't fill the areas itself.)
local function updateAuras(f)
    local here = there(f.unit)
    for _, a in ipairs(f.areas) do FB.Extra("auras", AR.Update, a, here) end
end
local function aurasAgain(f) for _, a in ipairs(f.areas) do FB.Extra("auras", AR.Again, a) end end

local function casts(f)
    local here = there(f.unit)
    if f.casts and here then S.CastNow(f.draw, f.reading, f.unit) else S.CastOver(f.draw) end
    -- (Somebody else: as they are, without a glide from how the last one was.)
    local who = here and safe(UnitGUID(f.unit)) or false
    if f.castOf ~= who then f.castOf = who; ns.frameSqueeze.Settle(f.draw) end
end

local function updateCast(f) FB.Extra("cast", casts, f) end

-- Whether somebody is in range may be hidden: then the game sets how faint the frame is from its own answer.
-- (The drawing fades, never the secure button itself. With it goes whether the game can tell their buffs: too far off it can't.)
local function updateRange(f)
    local p = f.draw
    if not f.grouped then return end
    local unit = f.unit
    local seen = ns.rotation.Yes(unit and UnitIsVisible(unit), true)
    if f.seen ~= seen then f.seen = seen; FB.Extra("auras", AR.Update, f.areas[2], there(unit)) end
    local inRange, checked
    if C.Get(f.kind, "range") and UnitInRange and there(unit) then inRange, checked = UnitInRange(unit) end
    if Q.Hidden(inRange) then
        if p.SetAlphaFromBoolean then pcall(p.SetAlphaFromBoolean, p, inRange, 1, UF.FAR) end
        return
    end
    p:SetAlpha((inRange == false and safe(checked) ~= false) and UF.FAR or 1)
end

-- (26.53.205) In edit mode a frame is drawn as it will look: "I wish you would have just done it with the name and kept the image and all the
-- other parts of it." Where nobody is there, somebody made up, whole; on somebody who is, made-up buffs and debuffs after their own, to the
-- most there may be. And what the frame is for stands where the name goes: "is this target, is this me?" (A raid's stand as one: UF.Handle.)
UF.NAMED = { 1, 0.82, 0 }
local function posing(f) return UF.editing and f.kind ~= "raid" end
local function pose(f)
    local SM, p, unit = ns.frameSample, f.draw, f.unit
    local row = SM.Row(f.kind, f.many or 1)
    if there(unit) then SM.Fill(f.areas, row, unit)
    else
        p.unit = "player"                       -- (for its picture, whichever it is for)
        SM.Show(p, f.areas, row)
        p:SetAlpha(1)
        if p.picture or S.PictureOf(p) ~= "none" then S.Picture(p) end
    end
    SM.Casts(p, f.casts)
    S.Name(p, UF.Label(unit))
    S.Tint(p, UF.NAMED)
end
-- What no frame hangs on: noted, and the rest goes on. -> did it work?
local function step(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then pcall(ns.fallBack.Note, "unit frames", err) end
    return ok
end
local function updateAll(f)
    if not f then return end
    local posed = posing(f)
    f.powerTold = nil
    if posed then f.posed = true
    elseif f.posed then
        f.posed, f.draw.made = nil, nil
        S.CastOver(f.draw)
    end
    if not posed or there(f.unit) then
        updateWho(f); updateHealth(f); updatePower(f); updateAuras(f); updateRange(f); updatePicture(f)
        if not f.draw.made then updateCast(f) end
    end
    if posed then step(pose, f) else ns.frameExtra.Draw(f) end
end

-- What all of it took, for the diagnostics.
UF.cost = { n = 0, ms = 0, most = 0 }
local clock = debugprofilestop
local function timed(fn, f)
    if f.plain then return end                  -- (it broke, and the fight isn't over: Frames/Back.lua)
    local t = clock and clock() or 0
    local ok, err = pcall(fn, f)
    local c = UF.cost
    t = (clock and clock() or 0) - t
    c.n, c.ms = c.n + 1, c.ms + t
    if t > c.most then c.most = t end
    if not ok then UF.Slip(f, err) end
end
-- The same for what isn't worth a measure.
local function run(f, fn)
    if f.plain then return end
    local ok, err = pcall(fn, f)
    if not ok then UF.Slip(f, err) end
end
-- An error on one button: that kind is the game's again.
function UF.Slip(f, err) FB.Broke(f.kind, err, f) end

-- (The one place that asks whether a fight keeps the buttons from being changed.)
function UF.Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function draw(f) timed(updateAll, f) end

-- Edit mode: the ticks for what the samples show were changed on the page.
ns.frameSample.OnChange(function()
    if not UF.editing then return end
    for _, f in pairs(frames) do if posing(f) and f:IsVisible() then draw(f) end end
    step(ns.raidFrames.Pose)
end)

-- Every UF.EVERY seconds while the frames are on: edit mode coming or going (every frame stands in it, to be moved).
-- Every UF.SLOW-th time: the range of the party, and somebody's target.
local function target(f)
    if posing(f) then
        if there(f.unit) then updateAll(f) end
        return
    end
    updateWho(f); updateHealth(f); updatePower(f)
end
local function tick(_, dt)
    ticker = (ticker or 0) + dt
    if ticker < UF.EVERY then return end
    ticker = 0
    slow = ((slow or 0) + 1) % UF.SLOW
    if slow == 0 then
        for _, f in pairs(frames) do
            if f:IsVisible() then
                if f.grouped and not f.rangeTold then timed(updateRange, f) end
                if UF.OF[f.unit] then timed(target, f) end
            end
        end
    end
    if not step(UF.LookAtEditing) then UF.Ticks(false) end          -- (an error there: once, not four times a second)
end
-- (26.53.224) A few ms a frame, one button after the other: all of them dressed and filled in one go was 78 ms as Flow Edit Mode opened.
function UF.LookAtEditing()
    if UF.EditingNow() ~= UF.editing and not UF.pending and not UF.turning then UF.Turn() end
end
function UF.Ticks(on)
    if on and not UF.watch then UF.watch = CreateFrame("Frame") end
    if UF.watch then ns.perf.SetOnUpdate(UF.watch, on and tick or nil) end
end

-- One part of a frame drawn again, by the event that came for its unit.
local PARTS = { health = updateHealth, who = updateWho, side = updateSide, power = updatePower, auras = updateAuras, cast = updateCast, picture = updatePicture, range = updateRange, all = updateAll }
local function heard(l, ev, unit)
    local f = l.owner
    local part = l.parts[ev]
    if not part or not f:IsVisible() then return end
    if l.plain and unit ~= l.units[ev] then return end   -- (a client without RegisterUnitEvent: every unit's comes)
    if posing(f) then draw(f) return end
    timed(PARTS[part], f)
    if part == "all" then run(f, aurasAgain) end
end
-- Listen for this frame's unit (on), or for nothing (off). A plain frame of its own listens, not the
-- secure button, and only for that one unit: a health change of some other unit costs nothing.
local function listen(f, on)
    local l = f.listen
    if not l then
        if not on then return end
        l = CreateFrame("Frame")
        l:SetScript("OnEvent", heard)
        f.listen = l
    end
    on = on and f.unit and true or false
    local wants = on and table.concat({ f.unit, AR.Fills() and "" or "auras", f.casts and "casts" or "", f.draw.pic ~= "none" and "picture" or "" }, " ") or false
    if l.on == wants then return end
    l.on = wants
    l:UnregisterAllEvents()
    l.owner, l.parts, l.units = f, {}, {}
    if not on then return end
    f.rangeTold = false
    for _, e in ipairs(UF.EventsFor(f.unit, not AR.Fills(), f.casts, f.draw.pic ~= "none", f.grouped)) do
        l.parts[e[1]], l.units[e[1]] = e[3], e[2]
        if l.RegisterUnitEvent then
            local ok = pcall(l.RegisterUnitEvent, l, e[1], e[2])
            if e[1] == UF.RANGE_EVENT then f.rangeTold = ok end
        else
            l.plain = true
            pcall(l.RegisterEvent, l, e[1])
        end
    end
end

-- What one of Flow's frames has on it, whoever made the secure button (Flow, or the game's group header: Frames/Raid.lua).
-- unit: whose it is, or false: nobody's yet.
function UF.Furnish(f, kind, unit)
    f.unit, f.kind = unit, kind
    f.grouped = kind == "party" or kind == "raid"
    f:SetHitRectInsets(0, 0, -UF.REACH, -UF.REACH)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")

    f.square = {}
    f.draw = UF.Draw(f, kind)
    f:SetSize(UF.Extent(f.draw))
    f.draw.tell = function() if there(f.unit) then run(f, updateHealth); run(f, updatePower) end end
    f.draw.slip = function(err) UF.Slip(f, err) end          -- (the shared drawing, drawing it again by itself)
    f.reading = S.NewCast(function() return f.unit end)
    f.reading.slip = function(err) FB.ExtraFailed("cast", err) end
    f.areas = { AR.New(f, true), AR.New(f, false) }

    f:SetScript("OnEnter", function(self)
        if not there(self.unit) then return end
        if ns.Tip then ns.Tip(self, "ANCHOR_RIGHT") else GameTooltip:SetOwner(self, "ANCHOR_RIGHT") end
        pcall(GameTooltip.SetUnit, GameTooltip, self.unit)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnShow", draw)
    f:SetScript("OnHide", function(self) step(S.CastOver, self.draw) end)      -- (nothing of it goes on running)
end
function UF.NewButton(unit) return CreateFrame("Button", "FlowUnitFrame_" .. unit, UIParent, "SecureUnitButtonTemplate") end
local function build(unit)
    local f = UF.NewButton(unit)
    f:Hide()                                    -- (whatever goes wrong below, no half of one stands there)
    f:SetFrameStrata("LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetAttribute("unit", unit)
    f.many = tonumber(unit:match("^%a+(%d)$")) or false      -- (the how-manieth of its kind)
    UF.Furnish(f, C.KindOf(unit), unit)
    return f
end
-- A raid's button has somebody else now, in a fight too: who it listens for, whose auras, and all of it drawn.
-- again: the same one, drawn again (after a change of the choices).
function UF.Take(f, unit, again)
    local other = f.unit ~= unit
    if not (other or again) then return end
    f.unit = unit
    if f.plain then return end                  -- (its plain bar reads who it is by itself)
    local on = ns.raidFrames.on and UF.Enabled()
    listen(f, on)
    if not (on and unit) then S.CastOver(f.draw) return end
    frames[f] = f
    if other then for _, a in ipairs(f.areas) do FB.Extra("auras", AR.Whose, a) end end
    f.guid = safe(UnitGUID(unit))
    if f:IsVisible() then draw(f) end
end

-- Where one frame's place and size are kept (made when asked for: the handle writes .point and .scale).
local function savedFor(unit, make)
    local d = db()
    if type(d.unitFramePlaces) ~= "table" then
        if not make then return nil end
        d.unitFramePlaces = {}
    end
    local t = d.unitFramePlaces[unit]
    if type(t) == "table" and type(t[1]) == "string" then   -- (the bare four, as first kept)
        t = { point = { t[1], t[2], t[3], t[4] } }
        d.unitFramePlaces[unit] = t
    end
    if type(t) ~= "table" and make then
        t = {}
        d.unitFramePlaces[unit] = t
    end
    return type(t) == "table" and t or nil
end

-- (26.53.280) Before anything is placed, or chosen on the page.
function UF.Carry() step(ns.frameWidths.Carry, savedFor) end

-- Both areas of a frame, real or a sample's, as chosen. w, h: the frame's. swing: "left" or "right": what's chosen for there stands at the
-- other side, outside of what belongs there. free: the room round the frame (UF.Rows; nil: a sample, or not known yet).
function UF.DressAreas(areas, p, w, h, swing, free)
    local spec, k, other = C.Spec(p.kind), p:GetScale(), ns.ties.OTHER[swing]
    local over, under, lift = FD.Over(p) * k, FD.Under(p) * k, FD.Inside(p) * k
    local first, second = areas[1], areas[2]
    if swing and spec.debuffs == swing and spec.buffs ~= swing then first, second = second, first end
    local function where(a) return swing and spec[a.harm and "debuffs" or "buffs"] == swing and other or nil end
    AR.Dress(first, spec, w, h, over, under, nil, where(first), lift, free)
    -- (A row past the frame's end keeps off a column that's higher than the frame, and the other way round.)
    local box = first.on and first.plan.past > 0 and AR.Rect(first.plan, w, h) or nil
    if box then
        free = free and { l = free.l, r = free.r, b = free.b, t = free.t, unpack(free) } or { l = -math.huge, r = math.huge, b = -math.huge, t = math.huge }
        free[#free + 1] = box
    end
    AR.Dress(second, spec, w, h, over, under, first.plan, where(second), lift, free)
end
-- (26.53.234; Ties.lua asks, with the frame's box on the screen.) "If it's too close to one of the edges, the buffs or the pets have to swap
-- sides": its icons at a side go to the other while there's no room for them on the screen. Not in a fight. -> did that change
function UF.Swing(f, d)
    if not f.areas or f.plain then return false end
    local T, l, r = ns.ties, AR.Sides(f.areas)
    local was = f.swing
    local k = (d.r - d.l) / math.max(1, f:GetWidth())
    local left, right = d.l - l * k, (UIParent:GetWidth() or 0) - d.r - r * k
    local now
    if r > 0 and T.Swings(right, left - r * k, was == "right") then now = "right"
    elseif l > 0 and T.Swings(left, right - l * k, was == "left") then now = "left" end
    if now == was then return false end
    if UF.Fight() then T.pending = true return false end
    f.swing = now
    FB.Extra("auras", UF.DressAreas, f.areas, f.draw, f:GetWidth(), f:GetHeight(), now, f.free)
    draw(f)
    return true
end
-- (26.53.317; Ties.lua asks, once everything is where it belongs.) Rows longer than the frame ("In a row") run past its end, over what's free there: how
-- much that is goes by the screen's edges and by what's locked together with the frame. d: its box on the screen, boxes: those of all it's locked
-- together with, by key. Not in a fight. -> did a row change
local function rowsOf(f)
    local out = {}
    for _, a in ipairs(f.areas) do
        local P = a.on and a.plan
        out[#out + 1] = P and table.concat({ P.where, P.line, P.point, P.deep }, " ") or ""
    end
    return table.concat(out, "/")
end
function UF.Rows(f, d, boxes)
    if not f.areas or f.plain then return false end
    local spec = C.Spec(f.kind)
    local long = false
    for _, a in ipairs(f.areas) do if a.on and (spec[a.harm and "debuffRow" or "buffRow"] or "fit") ~= "fit" then long = true end end
    if not long then f.free = nil return false end
    if UF.Fight() then ns.ties.pending = true return false end
    local w, h = f:GetWidth(), f:GetHeight()
    local k = (d.r - d.l) / math.max(1, w)
    local free = { l = -d.l / k, b = -d.b / k, r = ((UIParent:GetWidth() or 0) - d.l) / k, t = ((UIParent:GetHeight() or 0) - d.b) / k }
    for _, n in pairs(boxes) do
        if n ~= d then free[#free + 1] = { l = (n.l - n.rl - d.l) / k, r = (n.r + n.rr - d.l) / k, b = (n.b - n.rb - d.b) / k, t = (n.t + n.rt - d.b) / k } end
    end
    f.free = free
    local was = rowsOf(f)
    FB.Extra("auras", UF.DressAreas, f.areas, f.draw, w, h, f.swing, free)
    if rowsOf(f) == was then return false end
    draw(f)
    return true
end
-- A frame's drawing and areas as chosen, and its own size. scale: what it or what it stands on has. -> width, height
function UF.Fit(f, scale)
    UF.Dress(f.draw, f.kind, scale)                     -- (whole pixels at the size it has now, and its words where they go)
    UF.Hang(f.draw)
    local w, h = UF.Extent(f.draw)
    f:SetSize(w, h)
    f.casts = not FB.Down("cast") and C.Spec(f.kind).cast
    FB.Extra("auras", UF.DressAreas, f.areas, f.draw, w, h, f.swing, f.free)
    return w, h
end
-- (26.53.211) Once for each place kept from before: still where it was at first? Then you hadn't put it there, and it goes where that is now.
function UF.Unmoved(unit, f, saved)
    if saved.looked or type(saved.point) ~= "table" then return false end
    saved.looked = true
    local was, p = UF.WAS[unit], UF.Place(unit, saved)
    if not (was and p) then return false end
    f:ClearAllPoints()
    f:SetPoint(was[1], UIParent, was[1], was[2], was[3])
    local x, y = f:GetCenter()
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    local x2, y2 = f:GetCenter()
    if not (x and x2) or math.abs(x - x2) > 3 or math.abs(y - y2) > 3 then return false end
    saved.point = nil
    return true
end
-- What you move and size: a frame, or what a raid's all stand on. -> its scale
-- (26.53.227: an offset counts in the frame's own size. One in its default place keeps that place at any size; a place of yours is turned
-- into the new size as it changes, UF.SizeTo.)
function UF.PlaceOf(unit, f)
    local saved = savedFor(unit)
    local scale = UF.ScaleFor(saved, UF.Scale(), unit)
    f:SetScale(scale)
    if saved then UF.Unmoved(unit, f, saved) end
    local p = UF.Place(unit, saved)
    if p then
        local k = saved and saved.point and 1 or UF.ScaleFor(nil, 1, unit) / scale
        f:ClearAllPoints()
        f:SetPoint(p[1], UIParent, p[2], p[3] * k, p[4] * k)
    end
    return scale
end
local function place(unit, f)
    UF.Fit(f, UF.PlaceOf(unit, f))
    ns.frameWidths.Keep(f, savedFor(unit))         -- (a larger picture grows away from the bars)
end

-- (Frames/Corner.lua) Every frame of a kind as large as chosen now, while you drag one's corner. And one's upper left corner back there, its place kept.
function UF.Shape(kind)
    if UF.Fight() then return end
    for unit, f in pairs(frames) do if f.kind == kind and UF.Stands(unit) then run(f, function() place(unit, f); draw(f) end) end end
end
function UF.Corner(unit, x, y)
    local f, t = frames[unit], savedFor(unit, true)
    if UF.Fight() then return end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    t.point = ns.PinToScreen(f, "CENTER")
    if t.point then ns.frameWidths.Keep(f, t) end
end
-- Moved or sized by its handle: what's written in it goes by its size.
function UF.Sized(unit)
    if UF.Fight() then return end
    if frames[unit] then run(frames[unit], function(f) place(unit, f) end) elseif C.Kind(unit) and C.Kind(unit).many then UF.Apply() end
end
-- The game's own frames that Flow's stand in for: away while asked, and kept away (Modules/Fade.lua: one way for
-- all of Flow). stands: kind -> true. Called out of a fight only (UF.Apply).
-- Does a frame of that kind stand: you want it, and it hasn't broken?
local function stand(unit) return UF.Shows(unit) and FB.off[C.KindOf(unit)] == nil end
local asked = false
local function stock(on, stands)
    local HD = ns.frameHide
    local hides = { units = HD.On("units"), group = HD.On("group") }
    local strip = on and HD.On("strip")
    local hide = on and (hides.units or hides.group or strip)
    if not hide and not asked then return end   -- (with the ticks off nothing of the game's is ever touched)
    asked = hide
    -- (The game's raid frames go out of a raid too, where nobody is in them: its own edit mode shows them there. In one they go as Flow's
    -- stand, or while Flow's are being made, which takes a moment: UF.RaidCheck sees to a fight that starts before they're done.)
    if on and not stands.raid and stand("raid") and (not ns.raidFrames.InRaid() or ns.raidFrames.Coming()) then stands.raid = true end
    local go, stay = UF.StockPlan(hide and stands or {}, hides, hide and ns.frameExtra.Takes(stands), not C.Spec("player").cast and ns.castBar.STOCK or nil)
    if strip then for _, name in ipairs(HD.What("strip").names) do go[#go + 1] = name end end
    UF.FadeGame(go, hide, stay)
end
-- You're in a raid, and Flow's raid frames can't be made before the fight is over: the game's are in sight till then.
function UF.RaidCheck(fight)
    if asked and ns.frameHide.On("group") and ns.raidFrames.InRaid() and not ns.raidFrames.on and (fight or UF.Fight()) then
        UF.FadeBack(UF.STOCK_OF.raid)
        return true
    end
    return false
end
-- Everything that hides the game's unit frames goes through this one name (the tests stand in for it).
function UF.FadeGame(go, on, stay) if ns.fade then return ns.fade.Set("unitFrames", go, on, { deep = true, keep = stay }) end end
function UF.FadeBack(names) if ns.fade then return ns.fade.Give("unitFrames", names) end end
-- (Frames/Back.lua) The game's own for this kind, now, in a fight too. -> is there one, and had Flow hidden it?
function UF.GiveBack(kind)
    if kind == "player" then step(ns.frameHide.Buffs) end          -- (the debuffs on it went with it)
    local names = UF.STOCK_OF[kind]
    if not asked or #names == 0 then return false end
    UF.FadeBack(names)
    local extras = ns.frameExtra.Names(kind)               -- (what sat on it: combo points, a druid's mana)
    if #extras > 0 then UF.FadeBack(extras) end
    return true
end
function UF.Of(unit) return frames[unit] end
function UF.Every(fn) for _, f in pairs(frames) do fn(f) end end

-- One frame's part of UF.Apply. An error in it gives that kind back to the game and the rest goes on: until 26.52.19 an error in any one
-- frame ended UF.Apply before it reached the game's frames, which then stayed.
local function guarded(unit, fn)
    local ok, err = ns.problems.Call(fn)
    if not ok then FB.Broke(C.KindOf(unit), err, frames[unit]) end
end

-- When a frame is there, which the game sees to by itself, in a fight too. how: "unit": while its unit is; "stands": always (edit mode);
-- "gone": never; else the game's own words for when. Out of a fight only.
UF.PARTY = "[group:raid] hide; [@%s,exists] show; hide"
local function watch(f, how) return UF.Watch(f, how) end
function UF.Watch(f, how)
    if f.driven and f.driven ~= how then UnregisterStateDriver(f, "visibility"); f.driven = nil end
    if how == "unit" then RegisterUnitWatch(f) return end
    UnregisterUnitWatch(f)
    if how == "stands" then f:Show()
    elseif how == "gone" then f:Hide()
    elseif f.driven ~= how then
        f.driven = how
        RegisterStateDriver(f, "visibility", how)
    end
end

-- (26.53.211) How far one reaches out of its frame at its fullest, for what's locked to it (Ties.lua): every row of buffs and debuffs it may
-- show, its cast bar, a slim one's words. -> left, right, up, down
function UF.Room(f)
    if not f.areas then return 0, 0, 0, 0 end
    local k = f.draw:GetScale()
    local l, r, t, b = AR.Room(f.areas)
    return l, r, math.max(t, FD.Over(f.draw) * k), math.max(b, FD.Under(f.draw) * k)
end
function UF.Tie(unit)
    local kind = C.KindOf(unit)
    return { key = unit, group = #C.Kind(kind).units > 1 and kind or nil, twin = unit == "player" and "target" or unit == "target" and "player" or nil, name = (UF.Label(unit):gsub("^Your ", "your ")):gsub("^You$", "your frame"),
        room = UF.Room, swing = unit ~= "raid" and UF.Swing or nil, rows = unit ~= "raid" and UF.Rows or nil,
        stands = function() if unit == "raid" then return UF.Enabled() and stand(unit) end return UF.Stands(unit) end,
        placed = function() local s = savedFor(unit) return s ~= nil and s.point ~= nil end,
        lean = function(f) return f.draw and ns.frameWidths.Lean(f.draw) end }
end
-- Its handle in either edit mode: what a frame (or all of a raid's) is moved and sized by.
function UF.Handle(unit, f)
    if not ns.MoveHandle then return end
    movers[unit] = ns:MoveHandle(f, { name = "Flow Unit Frames: " .. UF.Label(unit), edit = true, pane = "unitframes", paneAt = unit,
        title = UF.Label(unit), light = true, tie = UF.Tie(unit), tag = function() return UF.Tag(unit, f) end,
        editAlso = function() return ns.editMode ~= nil and ns.editMode.active == true end,
        off = function() return UF.Locked() end,
        corner = unit ~= "raid" and ns.frameCorner.Handle(unit, f) or nil,
        about = function() return f.draw and f.draw.layout and ns.frameCorner.Say(f.draw.lay, C.Spec(f.kind)) or nil end,
        menu = function() return UF.OpenMenu(unit) end,
        onDone = function() UF.Sized(unit) end,
        save = function() return savedFor(unit, true) end })
end
-- What stands over a frame in edit mode: its name where the drawing has no room to say it (a raid's, where each has somebody's own; a slim one that casts).
function UF.Tag(unit, f)
    if C.KindOf(unit) == "raid" or f.draw and not f.draw.name:IsShown() then return UF.Label(unit) end
    return nil
end
-- One unit's button, made the first time it's shown. One that can't be made isn't tried again until the next /reload.
local tried = {}
local function frameOf(unit, show)
    if show and not tried[unit] then
        tried[unit] = true
        local f = build(unit)
        frames[unit] = f
        step(UF.Handle, unit, f)
    end
    return frames[unit]
end
-- Does one unit's frame stand now?
function UF.Stands(unit) return UF.Enabled() and frames[unit] ~= nil and stand(unit) end
-- (Frames/Back.lua) Every one of a kind away, out of a fight, each by itself. And ready for another try.
function UF.PutAway(kind)
    for _, f in pairs(frames) do
        if f.kind == kind then
            step(listen, f, false)
            if kind ~= "raid" then step(watch, f, "gone") end
        end
    end
    if kind == "raid" then ns.raidFrames.Away() end
end
function UF.Anew(kind)
    for _, f in pairs(frames) do if f.kind == kind then step(FB.Whole, f) end end
    for _, unit in ipairs(C.Kind(kind).units) do if not frames[unit] then tried[unit] = nil end end
    if kind == "raid" then ns.raidFrames.failed = nil end
end
function UF.Later() ns.perf.Soon("unit frames", UF.Apply) end
-- For the self-tests: none made, and all of it put back by what this gives.
function UF.Fresh()
    if UF.turning then UF.Apply() end           -- (yours, half done: finished first)
    local was = { frames, movers, built, tried, asked, UF.pending, UF.editing }
    frames, movers, built, tried, asked = {}, {}, false, {}, false
    return function()
        if UF.turning then UF.turning.Stop(); UF.turning = nil end
        frames, movers, built, tried, asked, UF.pending, UF.editing = unpack(was, 1, 7)
    end, frames
end

-- Everything that follows the switches: made on first use, placed, shown or put away. Waits out a fight.
-- noEdit: a fight is starting (the last moment a secure frame may change): no frame stands to be moved.
-- breathe: called between two buttons (UF.Turn), never inside a pcall.
local function apply(noEdit, breathe)
    if UF.Fight() then UF.pending = true; return end
    UF.pending = false
    if not ns.db then return end
    UF.Carry()
    local on = UF.Enabled()
    if on and not built then
        built = true
        step(function() UF.Handle("raid", ns.raidFrames.Base()) end)
    end
    local stands = {}
    if built then
        local editing = (on and not noEdit and UF.EditingNow()) and true or false
        if UF.editing and not editing then ns.frameSample.casting = false end
        UF.editing = editing
        step(function()
            ns.frameActs.Forget()
            UF.mark = ns.frameActs.Mark()
        end)
        if breathe then
            breathe()
            local more = editing and stand("raid")
            while more do
                guarded("raid", function() more = ns.raidFrames.MakeSample() end)
                more = more and stand("raid")
                breathe()
            end
        end
        -- (The raid first: once its frames are made, your party is among them while you're in one.)
        guarded("raid", function() stands.raid = ns.raidFrames.Apply(on and stand("raid"), editing) or nil end)
        for _, unit in ipairs(UF.UNITS) do
            if breathe then breathe() end
            guarded(unit, function()
                local show = on and stand(unit)   -- (a kind you switched off stands nowhere, edit mode too)
                local f = frameOf(unit, show)
                if not f then return end
                if show then place(unit, f) end
                show = show and stand(unit)       -- (the game may have asked for an icon as it was placed, and that broke)
                listen(f, show)
                if show then
                    watch(f, editing and "stands" or UF.OFGROUP[f.kind] and stands.raid and UF.PARTY:format(unit) or "unit")
                    stands[C.KindOf(unit)] = true
                    draw(f)
                end
                if not (show and stand(unit)) then watch(f, "gone") end
            end)
        end
        if breathe then breathe() end
        for kind in pairs(FB.off) do stands[kind] = nil end         -- (one of a kind broke after others of it stood)
        step(UF.Ticks, on)
        -- (The handles follow the frames: up in edit mode, away with it.)
        if movers.player and ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    end
    for _, last in ipairs({ ns.ties.Apply, function() stock(on, stands) end, ns.frameHide.Buffs, ns.editPanes.Follow }) do
        if breathe then breathe() end
        step(last)
    end
end
-- (An error in what they all share, outside any one's part: all of them are the game's again.)
function UF.Apply(noEdit)
    if UF.turning then UF.turning.Stop(); UF.turning = nil end     -- (this does all of it)
    local ok, err = ns.problems.Call(function() apply(noEdit) end)
    if not ok then FB.Broke(nil, err) end
end
-- The same over some frames, for edit mode coming or going, and (waited) for what waited for a fight's end.
function UF.Turn(waited)
    if UF.turning then UF.turning.Stop() end
    UF.waited = waited or false
    UF.turning = ns.perf.Spread("unit frames: edit mode", function(breathe) apply(false, breathe) end, function(ok, err)
        UF.turning = nil
        if not ok then FB.Broke(nil, err) end
    end)
end
-- (26.53.259) A fight starts with every frame standing to be moved, or half way there: back to the game's showing and hiding while it still may,
-- and no more than that. All of it done anew here was 62 ms, in the one moment a press counts most. What's drawn follows in the next
-- frames, and the rest waits for the fight's end.
function UF.ToFight()
    if not built or not (UF.editing or UF.turning) then return end
    -- (Half way with something else than edit mode: the switches may say other than what stands. All of it, then.)
    if UF.turning and UF.waited then UF.Apply(true) return end
    if UF.turning then UF.turning.Stop(); UF.turning = nil end
    UF.editing, ns.frameSample.casting = false, false
    local on, raid = UF.Enabled(), ns.raidFrames.on
    for unit, f in pairs(frames) do
        if f.kind ~= "raid" then
            guarded(unit, function() watch(f, not (on and stand(unit)) and "gone" or UF.OFGROUP[f.kind] and raid and UF.PARTY:format(unit) or "unit") end)
        end
    end
    guarded("raid", ns.raidFrames.ToFight)
    UF.pending = true
    ns.perf.Spread("unit frames: out of edit mode", function(breathe)
        for _, f in pairs(frames) do
            -- (One that comes later is drawn as it comes.)
            if f:IsVisible() then draw(f); run(f, aurasAgain) end
            breathe()
        end
        step(ns.editPanes.Follow)
    end)
end
C.OnChange(function() if built then UF.Apply() end end)
-- (Other sizes chosen: the buttons follow, after the fight if there is one. The drawings have already.)
S.OnChange(function() if built and UF.Enabled() then UF.Apply() end end)

-------------------------------------------------------------------------------
-- What a player controls (0.35.1004: "I need to be able to control and edit these unit frames as
-- well"). In Flow Edit Mode (or Edit buttons) each frame's handle drags it and its wheel sizes it;
-- a click on the handle shows that frame's choices on the page (Frames/Page.lua), which also has what
-- they all share: which ones stand, health as numbers or percent, lock them, back to the first places;
-- a right-click on the handle is that frame's own short menu. The frame itself keeps the game's right-click
-- (the unit's own menu). All of it is kept per character (UF.PER_CHAR): each has its own screen.
-------------------------------------------------------------------------------
UF.TEXT_NAMES = {}
for _, d in ipairs(C.NUMBERS) do UF.TEXT_NAMES[d[1]] = d[2] end
UF.LOCK_LABEL = "Lock Flow Unit Frames"
-- Pure: does a unit's frame stand, by the saved choices (kind -> true or false; nothing saved: as that kind starts)?
function UF.ShowsIn(show, unit)
    local kind = C.KindOf(unit)
    if type(show) == "table" and type(show[kind]) == "boolean" then return show[kind] end
    local k = C.Kind(kind)
    return k ~= nil and not k.off
end
function UF.Shows(unit) return UF.ShowsIn(ns.db and ns.db.screen and ns.db.screen.unitFrameShow, unit) end
function UF.Locked() return ns.db ~= nil and ns.db.screen ~= nil and ns.db.screen.unitFrameLocked == true end
function UF.SetShows(kind, on)
    local d = db()
    d.unitFrameShow = type(d.unitFrameShow) == "table" and d.unitFrameShow or {}
    on = on and true or false
    if on then FB.Again(kind) end               -- (ticked again after an error: another try)
    d.unitFrameShow[kind] = nil
    if UF.ShowsIn(d.unitFrameShow, kind) ~= on then d.unitFrameShow[kind] = on end
    if next(d.unitFrameShow) == nil then d.unitFrameShow = nil end
    UF.Apply()
end
-- (For every frame: one that had its own goes along. One frame's: C.Set(kind, "numbers", mode).)
function UF.SetText(mode)
    if not UF.TEXT_NAMES[mode] then return false end
    db().unitFrameText = mode
    for _, look in pairs(type(db().unitFrameLook) == "table" and db().unitFrameLook or {}) do look.numbers = nil end
    C.Forget()
    UF.Apply()
    return true
end
function UF.SetLocked(on)
    db().unitFrameLocked = on and true or nil
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end
-- Pure: one frame's size after a step of `by` (its own, else the one for all), clamped. -> scale
function UF.Stepped(saved, all, by, unit) return ns.ClampScale(UF.ScaleFor(saved, all, unit) + by) end
-- (26.53.227) One frame's size (nil: its default), where it stands: "we should just keep it in the current location, either center or off of
-- whatever it's locked to". A free one grows round its middle; one that's locked hangs as it did (Ties.lua). quiet: no UF.Apply yet.
function UF.SizeTo(unit, size, quiet)
    local t, f = savedFor(unit, true), frames[unit]
    local was = UF.ScaleFor(t, UF.Scale(), unit)
    if not t.point and f and UF.DEFAULTS[unit] and UF.DEFAULTS[unit][1] ~= "CENTER" and not ns.ties.Of(unit) and not UF.Fight() then
        t.point = ns.PinToScreen(f, "CENTER")          -- (in its default place by a corner: from now on by its middle)
    end
    t.scale = size and ns.ClampScale(size) or nil
    UF.Turned(unit, was)
    if next(t) == nil then db().unitFramePlaces[unit] = nil end
    if not quiet then UF.Apply() end
end
-- Its place, kept in the units of the size it had (was), said in those of the one it has now.
function UF.Turned(unit, was)
    local t = savedFor(unit)
    local k = was / UF.ScaleFor(t, UF.Scale(), unit)
    if t and t.point then t.point = { t.point[1], t.point[2], t.point[3] * k, t.point[4] * k } end
    ns.ties.Turned(unit, k)
end
function UF.SizeNow(unit) return UF.ScaleFor(savedFor(unit), UF.Scale(), unit) end
function UF.Resize(unit, by) UF.SizeTo(unit, by and UF.Stepped(savedFor(unit), UF.Scale(), by, unit) or nil) end
-- The sizes of all of a kind: unit -> its own (false: none), to bring back with UF.SetSizes(that). {}: all to their default.
function UF.Sizes(kind)
    local out, k = {}, C.Kind(kind)
    for _, unit in ipairs(k.many and { kind } or k.units) do local t = savedFor(unit); out[unit] = t and t.scale or false end
    return out
end
function UF.SetSizes(sizes)
    for unit, size in pairs(sizes) do UF.SizeTo(unit, size or nil, true) end
    UF.Apply()
end

-- One frame back to where it began. Its size stays.
function UF.Home(unit)
    local t = savedFor(unit)
    if t then t.point, t.first = nil, nil end
    ns.ties.Home(unit)
    UF.Apply()
end
-- A frame's own menu (26.53.205): short, what you do to this one where it stands, and the way to the page, which has every choice.
-- (Each row built in a pcall: one that fails is left out and the menu still opens.)
function UF.MenuRows(unit)
    local kind, parts = C.KindOf(unit), {}
    local function add(fn) parts[#parts + 1] = fn end
    add(function() return { title = true, text = UF.Label(unit) } end)
    add(function()
        return { kind = "show", unitKind = kind, text = (C.Kind(kind).one or C.Kind(kind).many) and "Show " .. C.Kind(kind).label:lower() or "Show this frame", stay = true, checked = UF.Shows(kind),
            refresh = function(it) it.checked = UF.Shows(kind) end,
            func = function() UF.SetShows(kind, not UF.Shows(kind)) end }
    end)
    add(function() return { kind = "size", text = "Size", label = true, step = function(way) UF.Resize(unit, way * ns.SCALE_STEP) end,
        says = function() return math.floor(UF.SizeNow(unit) * 100 + 0.5) .. "%" end } end)
    local first = math.floor(UF.ScaleFor(nil, UF.Scale(), unit) * 100 + 0.5)
    add(function() return { kind = "samesize", text = "Back to " .. first .. "%", stay = true, func = function() UF.Resize(unit, nil) end } end)
    add(function() return { kind = "home", text = "Back to its default place", func = function() UF.Home(unit) end } end)
    add(function() return { sep = true } end)
    add(function() return { kind = "samples", text = "All options for this frame...", func = function() ns.framePage.Open(kind) end } end)
    if kind == "target" then add(function() return { kind = "plates", text = "Nameplates...", func = function() ns.editPanes.Show("plates") end } end) end
    local rows = {}
    for _, fn in ipairs(parts) do
        local ok, row = pcall(fn)
        if ok and type(row) == "table" then rows[#rows + 1] = row
        elseif not ok then ns:Log("unitframes", "a menu row failed: " .. tostring(row)) end
    end
    return rows
end
function UF.OpenMenu(unit)
    if InCombatLockdown() then return false end
    return ns.menu:Open(UF.MenuRows(unit), { again = function() return UF.MenuRows(unit) end })
end

-- Each character keeps its own (adopting what the account had before, the first time).
UF.PER_CHAR = { "screen.unitFramePlaces", "screen.unitFrameScale", "screen.unitFrameText", "screen.unitFramePower", "screen.unitFrameShow",
    "screen.unitFrameLocked", "screen.unitFrameHideGame", "screen.unitFrameHide" }
for _, path in ipairs(UF.PER_CHAR) do ns:PerCharacter(path, { adopt = function(old) return old end }) end

-- The place back to where it began (out of combat).
function UF.Reset()
    db().unitFramePlaces = nil
    for _, unit in ipairs(UF.UNITS) do ns.ties.Home(unit) end
    ns.ties.Home("raid")
    UF.Apply()
end

local function refreshUnit(unit)
    if not built or not UF.Enabled() then return end
    local f = frames[unit]
    if f and f:IsVisible() then draw(f); run(f, aurasAgain) end
end
-- (A raid: whoever is still who they were keeps their drawing. The game tells of every change in it, forty people or not.)
local function refreshAll()
    if not built or not UF.Enabled() then return end
    for _, f in pairs(frames) do
        local who = f.unit and f.kind == "raid" and safe(UnitGUID(f.unit)) or nil
        if f:IsVisible() and not (who and who == f.guid) then
            f.guid = who
            draw(f); run(f, aurasAgain)
        end
    end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
-- The unit events are each frame's own (listen, above), asked for only while the frames are on. These few
-- are for everyone and rare; each does nothing while the frames are off.
ns:On("PLAYER_TARGET_CHANGED", function()
    refreshUnit("target"); refreshUnit("targettarget")
end)
ns:On("PLAYER_FOCUS_CHANGED", function()
    refreshUnit("focus"); refreshUnit("focustarget")
end)
ns:On("GROUP_ROSTER_UPDATE", function() refreshAll(); UF.RaidCheck() end)
ns:On("PLAYER_REGEN_DISABLED", function() UF.RaidCheck(true) end)
-- A boss fight: who is which boss is told once they're there, in the fight. (The frames come by themselves.)
ns:On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", function()
    for _, unit in ipairs(C.Kind("boss").units) do refreshUnit(unit) end
end)
ns:On("RAID_TARGET_UPDATE", function()
    if not built or not UF.Enabled() then return end
    for _, f in pairs(frames) do if f:IsVisible() then run(f, updateSquare) end end
end)
-- Your quests or the route changed: their (o) and counts.
ns.questMarks.heard[#ns.questMarks.heard + 1] = function()
    if not built or not UF.Enabled() then return end
    for unit in pairs(UF.MARKED) do
        local f = frames[unit]
        if f and f:IsVisible() and not posing(f) then FB.Extra("signs", UF.Marks, f) end
    end
end
-- (You changed sides, or flagged yourself: everybody is something else to you. Each hears of itself by its own listener.)
ns:On("UNIT_FACTION", function(unit)
    if unit ~= "player" or not built or not UF.Enabled() then return end
    for _, f in pairs(frames) do if f:IsVisible() and not posing(f) then run(f, updateSide) end end
end)
ns:On("PLAYER_LEVEL_UP", function()                                                        -- (every level has another colour)
    if not built then return end
    for _, f in pairs(frames) do f.guid = nil end
    ns.perf.Later(1, refreshAll)
end)
-- Other spells: other buffs to look for, other debuffs to take off. (Looked at a little after: the game tells of each spell by itself.)
local function spells()
    ns.frameActs.Forget()
    if UF.Enabled() and ns.frameActs.Mark() ~= UF.mark then UF.Apply() end
end
ns:On("SPELLS_CHANGED", function() if built then ns.perf.Soon("unit frames: your spells", spells) end end)
-- A fight: from its start to its end the game keeps people's buffs to itself. Where it covers the signs (Frames/Signs.lua) that changes nothing.
local function buffs(f) FB.Extra("auras", AR.Update, f.areas[2], true) end
local function signs(fight)
    ns.groupSigns.fight = fight
    if not built or UF.pending or not UF.Enabled() then return end
    for _, f in pairs(frames) do if f.areas[2].spots and not f.areas[2].slots and f:IsVisible() then run(f, buffs) end end
end
ns:On("PLAYER_REGEN_DISABLED", function() signs(true) end)
ns:On("PLAYER_REGEN_ENABLED", function() signs(false) end)
ns:On("PLAYER_ENTERING_WORLD", function() if built or UF.Enabled() then UF.Apply() end end)
ns:On("PLAYER_REGEN_ENABLED", function() if UF.pending then UF.Turn(true) end end)
-- (Another screen or UI scale: another size of pixel, and every line and ring is whole ones.)
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    ns:On(event, function() if built and UF.Enabled() then UF.Later() end end)
end
-- (FirstUp.lua: with them, your click casts on them: they're made known to the game as they're built.)
ns:Register("firstUp", "unit frames", { order = 90, run = function()
    if UF.Enabled() then UF.Apply() end
    return not UF.pending
end })
-- (MoveHandle.lua finishes any drag at the same moment.)
ns:On("PLAYER_REGEN_DISABLED", UF.ToFight)

-------------------------------------------------------------------------------
-- /flow frames and Flow Settings
-------------------------------------------------------------------------------
UF.HELP = "/flow frames config (samples and choices) | on | off | reset | menu | lock | unlock | show|hide <player|target|targettarget|focus|focustarget|pet|party|partypet|raid|boss> | scale <0.5-2> | text <full|total|amount|percent|none> | game hide|show. "
    .. "To move one: Flow Edit Mode, then drag its handle (mouse wheel: its size; right-click: its options)."
ns.commands.frames = function(arg)
    arg = (arg or ""):lower()
    local word, rest = arg:match("^(%S*)%s*(.-)%s*$")
    local d = db()
    local say
    if word == "on" or word == "off" then
        d.unitFrames = (word == "on")
        if word == "on" then FB.Again() end
        say = "Flow Unit Frames " .. word
        if word == "on" then UF.SayOn(false) end   -- (the fight is said below)
    elseif word == "reset" then
        UF.Reset()
        say = "Flow Unit Frames back in their default places"
    elseif word == "scale" then
        local n = tonumber(rest)
        if n then
            local was, all = {}, { "raid", unpack(UF.UNITS) }
            for _, unit in ipairs(all) do was[unit] = UF.SizeNow(unit) end
            d.unitFrameScale = ns.ClampScale(n)
            -- One size for all again: a frame's own (the wheel in edit mode) is let go.
            for _, unit in ipairs(all) do
                local t = savedFor(unit)
                if t then t.scale = nil end
                UF.Turned(unit, was[unit])
            end
            say = "Flow Unit Frames at " .. UF.Scale() .. "x"
        end
    elseif word == "text" then
        local m = C.Renamed(rest)                -- (both, current: its words until 26.53.223)
        if UF.TEXT_NAMES[m] then d.unitFrameText = m; say = "Flow Unit Frames text: " .. m end
    elseif word == "game" and (rest == "hide" or rest == "show") then
        ns.frameHide.Pin()
        d.unitFrameHideGame = (rest == "hide")
        d.unitFrameHide.group = d.unitFrameHideGame
        say = rest == "hide" and "the game's own frames are hidden while Flow Unit Frames are on" or "the game's own frames stay showing"
    elseif word == "lock" or word == "unlock" then
        UF.SetLocked(word == "lock")
        say = "Flow Unit Frames " .. (word == "lock" and "locked where they are" or "unlocked: Flow Edit Mode moves them")
    elseif (word == "show" or word == "hide") and rest ~= "" then
        local k = C.Kind(rest)
        if k then
            UF.SetShows(rest, word == "show")
            say = "Flow Unit Frames: " .. k.label .. " " .. (word == "show" and "shown" or "hidden")
        end
    elseif word == "menu" then
        ns.framePage.Open(C.KindOf(rest))           -- (menu player: that one's. The menu of one frame is on its handle, in Flow Edit Mode.)
        return
    end
    if word == "" or word == "config" or word == "sample" then   -- (sample: its name until 26.53.163)
        ns.editPanes.Toggle("unitframes")
        if word ~= "" then return end
    end
    if not say then
        ns:Print("Flow Unit Frames are " .. (UF.Enabled() and "on" or "off") .. ". " .. UF.HELP)
        return
    end
    UF.Apply()
    refreshAll()
    if UF.pending then say = say .. " (when the fight is over)" end
    ns:Print(say)
end

if ns.settings and ns.settings.AddCheck then
    local SYN = { "unit", "frames", "player", "target", "party", "pet", "health", "mana", "portrait", "threat bars", "nameplates" }
    -- (No `frame =` here: Flow Edit Mode turns on every tick that has one, and this one hasn't been checked in game.)
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Flow Unit Frames", synonyms = SYN,
        note = "(not checked in game yet)",
        tip = "Flow's own frames for you, your target, its target, your pet and your party, in place of the game's. Health, power, name, level, a picture, a cast bar, and buffs and debuffs where you want them: every choice is in the window /flow frames, on the page Unit frames. Left-click targets, right-click opens the menu, and your click casts work on them. Move and size them in Flow Edit Mode. Off until you tick it; not checked in game yet.",
        get = function() return UF.Enabled() end,
        set = function(on) UF.SetEnabled(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = UF.HIDE_LABEL, synonyms = SYN,
        note = "(not checked in game yet)",
        tip = "While Flow Unit Frames are on, the game's own player, target, focus, pet and boss frames and their targets' are out of sight and not clickable, each only while Flow's own stands in for it. Combo points, totems, a druid's mana in a form and the pet's happiness stay: Flow has none of its own. Untick, or switch Flow Unit Frames off, and they are back as they were. In a fight it waits for the fight to end. On at first; not checked in game yet.",
        get = function() return UF.StockHidden() end,
        set = function(on) UF.SetStockHidden(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = UF.HIDE_GROUP, synonyms = { "unit", "frames", "party", "raid", "compact", "hide" },
        note = "(not checked in game yet)",
        tip = "While Flow Unit Frames are on, the game's own party and raid frames are out of sight and not clickable, in a raid and out of one. The strip at the side of the screen with the raid marks and the ready check stays: it has a tick of its own, with those for your buffs and debuffs, in /flow frames under All. On at first; not checked in game yet.",
        get = function() return ns.frameHide.On("group") end,
        set = function(on) ns.frameHide.Set("group", on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = UF.LOCK_LABEL, synonyms = SYN,
        note = "(not checked in game yet)",
        tip = "Flow Unit Frames stay where they are: no handles in Flow Edit Mode. Unlocked, each has a handle there: drag it, mouse wheel for its size, right-click for which frames show, numbers or percent, and lock. Kept for this character. /flow frames menu",
        get = function() return UF.Locked() end,
        set = function(on) UF.SetLocked(on) end,
    })
end

-- The one switch (Flow Settings and the Flow menu's tick under Show, 0.35.987): saved, then shown or put away
-- at once (after the fight, if you're in one: UF.Apply waits).
function UF.SetEnabled(on)
    db().unitFrames = on and true or false
    if on then FB.Again(); UF.SayOn(InCombatLockdown()) end
    UF.Apply()
    ns.cooldowns.Home()
end
-- One short chat line as they come on (UF.OnWords): where WoW's own went, once; and that it waits for a fight.
-- (The self-tests click this switch too: nothing is said, or used up, for them.)
function UF.Testing() return ns.tests ~= nil and ns.tests.running == true end
function UF.SayOn(fight)
    if UF.Testing() then return end
    local d, hides = db(), UF.StockHidden()
    local words = UF.OnWords(not d.unitFrameTold, fight and true or false, hides)
    if hides then d.unitFrameTold = true end
    if words then ns:Print(words) end
end
-- The Flow menu, Show (0.35.987: Modules/MenuWindows.lua; 26.53.297: ShowMenu.lua). In a fight too (26.51.47): the tick is saved
-- at once and the frames, secure, follow as the fight ends (UF.Apply waits).
ns:Register("menuWindow", "unitframes", { label = "Unit frames", title = "Flow Unit Frames", kind = "bar", part = "bars", order = 40, same = "Flow Unit Frames",
    tip = "Flow Unit Frames: your own frames for you, your target, your focus, their targets, your pet, your party and your raid. Not checked in game yet.",
    get = function() return UF.Enabled() end, set = function(on) UF.SetEnabled(on) end })
-- The second tick: saved (false only when unticked: on at first), then the game's frames follow (after a fight).
function UF.SetStockHidden(on)
    db()
    ns.frameHide.Pin()           -- (the other ticks stay as they are)
    db().unitFrameHideGame = on and true or false
    if UF.Enabled() and InCombatLockdown() and not UF.Testing() then
        ns:Print("You're in a fight: WoW's own frames " .. (on and "go" or "come back") .. " when it's over.")
    end
    UF.Apply()
end
-- Every one of the game's frames these may hide, in order.
UF.STOCK = {}
for _, k in ipairs(C.KINDS) do for _, name in ipairs(UF.STOCK_OF[k.key]) do UF.STOCK[#UF.STOCK + 1] = name end end
-- For the taint test: the game's unit frames Flow has out of sight now, by name.
function UF.StockChanged()
    local mine, out = {}, {}
    for _, name in ipairs(UF.STOCK) do mine[name] = true end
    for _, name in ipairs(ns.fade and ns.fade.Changed() or {}) do if mine[name] then out[#out + 1] = name end end
    return out
end
-- The diagnostics (with Flow Top Bar's, "unit frames:"): is it asked for, and a line for each of the game's frames:
-- there or not, its alpha and mouse now, hidden by Flow or not, how often the game put it back, any refused call.
-- The cast bar is only looked at: Flow hides it only where the game has it locked to its player frame.
function UF.Lines()
    local out = { string.format("game's unit frames: hide %s, Flow's made %s, waiting for a fight to end %s",
        tostring(UF.StockHidden()), tostring(UF.Built()), tostring(UF.pending)) }
    local c = UF.cost
    out[#out + 1] = string.format("  Flow's frames drawn %d times: %.1f ms in all, %.2f the longest", c.n, c.ms, c.most)
    out[#out + 1] = "  " .. FB.Line()
    out[#out + 1] = UF.PowersSaid()
    out[#out + 1] = "  " .. ns.frameWidths.Line(frames)
    out[#out + 1] = "  raid frames: " .. ns.raidFrames.Say()
    for _, line in ipairs(AR.Lines()) do out[#out + 1] = "  " .. line end
    local none = {}
    local function say(name)
        if type(_G[name]) == "table" then out[#out + 1] = "  " .. ns.fade.Say(name) else none[#none + 1] = name end
    end
    for _, name in ipairs(UF.STOCK) do say(name) end
    for _, name in ipairs(UF.EXTRAS) do say(name) end
    say("PlayerCastingBarFrame")
    if #none > 0 then out[#out + 1] = "  not on this client: " .. table.concat(none, ", ") end
    for _, line in ipairs(ns.frameHide.Lines()) do out[#out + 1] = "  " .. line end
    for _, line in ipairs(ns.frameExtra.Lines()) do out[#out + 1] = "  " .. line end
    out[#out + 1] = "  " .. ns.frameMenu.Line()
    for _, line in ipairs(ns.ties.Lines()) do out[#out + 1] = "  " .. line end
    return out
end
