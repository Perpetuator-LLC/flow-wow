-------------------------------------------------------------------------------
-- Flow - UnitFrames.lua
-- "Flow Unit Frames": your player, target, target's target, pet and party as
-- plain frames of Flow's own. Off until switched on (Flow Settings, On your
-- screen, or /flow frames on), and not checked in game yet. While it is off this
-- file makes no frame, listens to no unit event and touches nothing of the game's.
--
-- (26.53.148) Each is drawn as Flow's own nameplates are, by the same code (Modules/PlateSlim.lua, PlateSquare.lua), a little
-- larger: thin flat lines, no borders. A change there is a change here. Each frame is one click-to-target button (the game's
-- secure unit button, so left-click targets and right-click opens the unit's menu, in a fight too) with that drawing on it:
--   - at the left the level, and what there is beside it: a skull, elite or rare, the raid mark; your target's picture, if you
--     chose one, round, in the game's own dragon frame for an elite or a rare one;
--   - the name, with the health in numbers at the end of its line;
--   - (26.53.153) each has its own size (the wheel in edit mode), and the taller it is, the more is written in it: from UF.TALL on
--     its bars are high enough for words, and health has its amount and its percent inside. Your target is as tall as that at first;
--   - a line for health, coloured by class (players) or by how the unit feels about you, and one for power;
--   - a cast of yours or your target's in the name's line, as on a nameplate;
--   - the target's buffs above and debuffs below, and the party's debuffs at
--     the right, yours first; point at one for the game's own tooltip of it (AuraTip.lua, 26.52.18).
-- The button is secure: made, placed, sized and shown out of a fight only. The drawing isn't: nothing secure hangs on it, so
-- it may change in one.
-- Dead, ghost and offline say so. A party member out of range fades.
--
-- Written fresh, copied from no other add-on. Look only: nothing here casts or
-- changes the game; the frames only read health, power, auras and casts.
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
--   scale <0.5-2> | text <both|percent|current|none> | game hide|show
-------------------------------------------------------------------------------

local _, ns = ...
local S, Q = ns.plateSlim, ns.plateSquare
local UF = {}
ns.unitFrames = UF

UF.UNITS = { "player", "target", "targettarget", "pet", "party1", "party2", "party3", "party4" }
-- How each kind is drawn: how wide its lines are, in a nameplate's units, and how much larger than a nameplate.
-- tall: the same for the big size, which is about as wide on the screen, with more height.
UF.SHAPE = { player = { wide = 140, k = 1.5, tall = { wide = 190, k = 1.1 } }, target = { wide = 140, k = 1.5, tall = { wide = 190, k = 1.1 } },
    targettarget = { wide = 84, k = 1.1, tall = { wide = 104, k = 1 } }, pet = { wide = 84, k = 1.1, tall = { wide = 104, k = 1 } },
    party = { wide = 124, k = 1.25, tall = { wide = 155, k = 1 } } }
UF.TALL = 1.25          -- from this size on, a frame has its words in its bars
UF.START = { target = 1.3 }     -- how large one is beside the others until you size it yourself
UF.REACH = 3            -- a click this far above or under a frame is still on it: they're thin
UF.MAX_AURAS = 8        -- icons in a row
UF.ICON = 16            -- an aura icon's size
UF.EVERY = 0.25         -- seconds between looks at whether an edit mode came or went
UF.SLOW = 2             -- every this many of those: the range, and the target's target (the game sends no events for it)
UF.TEXT_MODES = { "both", "percent", "current", "none" }
-- The game's own frames that these stand in for, by Flow's kind. Not every client has every one: Forever's party
-- is PartyFrame, with CompactPartyFrame in it (its "raid-style" look); the numbered ones are older clients'.
UF.STOCK_OF = { player = { "PlayerFrame" }, target = { "TargetFrame" }, targettarget = { "TargetFrameToT" }, pet = { "PetFrame" },
    party = { "PartyFrame", "CompactPartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4" } }
-- What sits in those and Flow has nothing for yet: it stays (combo points round the target's portrait, totems,
-- a druid's mana in a form, how happy the pet is).
UF.EXTRAS = { "ComboFrame", "ComboPointPlayerFrame", "TotemFrame", "AlternatePowerBar", "PetFrameHappiness" }
UF.HIDE_LABEL = "Hide the game's own player and target frames"
-- What each frame is called on its handle and while its unit isn't there (edit mode).
UF.LABELS = { player = "You", target = "Your target", targettarget = "Target's target", pet = "Your pet",
    party1 = "Party 1", party2 = "Party 2", party3 = "Party 3", party4 = "Party 4" }
-- The unit events each part is drawn again on (asked of the game for that one unit only).
UF.HEALTH_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_FLAGS" }
UF.WHO_EVENTS = { "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED", "UNIT_FACTION" }
UF.CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }
UF.PICTURE_EVENTS = { "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }
UF.POWER_EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }
-- Where each frame goes at first: { point, x, y } from the screen's centre / corner.
UF.DEFAULTS = {
    player = { "CENTER", -260, -140 }, target = { "CENTER", 260, -140 },
    targettarget = { "CENTER", 260, -200 }, pet = { "CENTER", -260, -200 },
    party1 = { "TOPLEFT", 30, -200 }, party2 = { "TOPLEFT", 30, -262 },
    party3 = { "TOPLEFT", 30, -324 }, party4 = { "TOPLEFT", 30, -386 },
}
-- Which aura rows a frame has: "top", "bottom" or "right" for each of buffs and debuffs.
UF.AURAS = { target = { helpful = "top", harmful = "bottom" } }
for i = 1, 4 do UF.AURAS["party" .. i] = { harmful = "right" } end
UF.CASTERS = { player = true, target = true }
-- Power, debuff kind and reaction wear the game's usual colours (what every unit frame uses), so they
-- are kept here; what is Flow's own (an empty frame) takes its colour from ns.theme.
UF.POWER_COLORS = {
    [0] = { 0.2, 0.4, 1 }, [1] = { 0.9, 0.15, 0.15 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 0.9, 0.2 },
    [4] = { 0.9, 0.9, 0.9 }, [6] = { 0, 0.8, 0.9 },
}
UF.DEBUFF_COLORS = {
    Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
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
-- sit in a frame that goes (the target's target in the target's, the pet in yours). -> go, stay
function UF.StockPlan(stands)
    local go, stay = {}, {}
    for _, k in ipairs(UF.KINDS) do
        for _, name in ipairs(UF.STOCK_OF[k[1]]) do
            local list = stands[k[1]] and go or stay
            list[#list + 1] = name
        end
    end
    for _, name in ipairs(UF.EXTRAS) do stay[#stay + 1] = name end
    return go, stay
end
-- Pure: what turning Flow Unit Frames on says: the first time, where WoW's own went and how to have them back;
-- in a fight, that all of it waits. nil: nothing to say.
function UF.OnWords(first, fight, hides)
    local out = {}
    if first and hides then
        out[1] = "Flow Unit Frames are on, so WoW's own are hidden. To have those back too, untick \"" .. UF.HIDE_LABEL
            .. "\": Flow Settings, or right-click a frame's handle in Flow Edit Mode."
    end
    if fight then
        out[#out + 1] = hides and "You're in a fight: Flow's frames come, and WoW's go, when it's over."
            or "You're in a fight: Flow Unit Frames come when it's over."
    end
    return #out > 0 and table.concat(out, " ") or nil
end
function UF.TextMode()
    local v = ns.db and ns.db.screen and ns.db.screen.unitFrameText
    for _, m in ipairs(UF.TEXT_MODES) do if v == m then return v end end
    return "both"
end
function UF.Scale()
    local v = ns.db and ns.db.screen and ns.db.screen.unitFrameScale
    return ns.ClampScale and ns.ClampScale(v) or 1
end
-- Pure: one frame's size: its own (the wheel in edit mode) or the one for all (/flow frames scale).
-- unit: whose (UF.START; nil: as the rest).
function UF.ScaleFor(saved, all, unit)
    local own = type(saved) == "table" and saved.scale or nil
    if not finite(own) then own = (finite(all) and all or 1) * (unit and UF.START[UF.SizeKey(unit)] or 1) end
    return ns.ClampScale and ns.ClampScale(own) or 1
end
-- Pure but for the size you chose: is one of this size tall enough for words in its bars?
function UF.Tall(scale) return (scale or 1) >= UF.TALL - 0.001 or S.Size().words == true end
function UF.Label(unit) return UF.LABELS[unit] or tostring(unit) end
-- Pure: the events one frame listens to: { { event, unit, part } }, part "health", "who", "power", "auras", "cast", "picture" or "all".
-- The target's target gets none of its own from the game: it is drawn again when the target picks another
-- (and looked at a couple of times a second, UF.SLOW).
function UF.EventsFor(unit, auras, casts)
    local out = {}
    if unit == "targettarget" then
        out[1] = { "UNIT_TARGET", "target", "all" }
        return out
    end
    for _, ev in ipairs(UF.HEALTH_EVENTS) do out[#out + 1] = { ev, unit, "health" } end
    for _, ev in ipairs(UF.WHO_EVENTS) do out[#out + 1] = { ev, unit, "who" } end
    for _, ev in ipairs(UF.POWER_EVENTS) do out[#out + 1] = { ev, unit, "power" } end
    if auras then out[#out + 1] = { "UNIT_AURA", unit, "auras" } end
    if casts then for _, ev in ipairs(UF.CAST_EVENTS) do out[#out + 1] = { ev, unit, "cast" } end end
    if unit == "target" then for _, ev in ipairs(UF.PICTURE_EVENTS) do out[#out + 1] = { ev, unit, "picture" } end end
    if unit == "pet" then out[#out + 1] = { "UNIT_PET", "player", "all" } end
    return out
end

-- "Offline", "Ghost", "Dead" or nil.
function UF.StateText(dead, ghost, offline)
    if offline then return "Offline" end
    if ghost then return "Ghost" end
    if dead then return "Dead" end
    return nil
end

-- Its health's numbers (S.Words' first answer): "health" for the numbers and for "Dead", "percent", "ends" (both, at the two ends of its bar), or "" for nothing.
-- compact: a small frame, which has room for the percent only; big: a tall one, with room for both in its bar.
function UF.Says(mode, compact, state, big)
    if state then return "health" end
    if mode == "none" then return "" end
    if big and mode == "both" then return "ends" end
    if big then return mode == "percent" and "percent" or "health" end
    return (compact or mode == "percent") and "percent" or "health"
end

-- How the unit feels about you (the game's reaction, 1 hostile to 8 exalted) -> r, g, b.
function UF.ReactionColor(reaction)
    if not finite(reaction) then return 0.7, 0.7, 0.7 end
    if reaction > 4 then return 0.3, 0.8, 0.3 end
    local c = S.Tone(reaction)                  -- (an enemy's: the nameplates' own)
    return c[1], c[2], c[3]
end

-- A player is its class's colour; everything else by reaction. -> r, g, b
function UF.NameColor(isPlayer, class, reaction)
    if isPlayer and type(class) == "string" then
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
    end
    return UF.ReactionColor(reaction)
end

function UF.PowerColor(powerType)
    local c = UF.POWER_COLORS[powerType] or { 0.5, 0.5, 0.6 }
    return c[1], c[2], c[3]
end
function UF.DebuffColor(kind)
    local c = UF.DEBUFF_COLORS[kind] or { 0.8, 0.1, 0.1 }
    return c[1], c[2], c[3]
end

-- Pure: the auras to draw, at most `max`, your own first (then in the game's order).
-- list: { { icon, mine, ... } }; an aura with no icon is left out.
function UF.PickAuras(list, max)
    local own, others = {}, {}
    for _, a in ipairs(list or {}) do
        if type(a) == "table" and a.icon then
            if a.mine then own[#own + 1] = a else others[#others + 1] = a end
        end
    end
    local out = {}
    for _, a in ipairs(own) do if #out < max then out[#out + 1] = a end end
    for _, a in ipairs(others) do if #out < max then out[#out + 1] = a end end
    return out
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

-- Pure: "party3" -> "party"; every other unit is its own size.
function UF.SizeKey(unit) return unit:find("^party") and "party" or unit end

-------------------------------------------------------------------------------
-- The game read
-------------------------------------------------------------------------------
-- Is there such a unit now? (Unwrapped first: a value the game hides is never tested.)
local function there(unit) return safe(UnitExists(unit)) and true or false end

-- Every aura of one kind on a unit (filter "HELPFUL" or "HARMFUL"). Empty when the game won't say.
local function readAuras(unit, filter)
    local out = {}
    for i = 1, 40 do
        local name, icon, count, kind, duration, expires, caster, inst, spell
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not ok or type(a) ~= "table" then break end
            name, icon, count = safe(a.name), safe(a.icon), safe(a.applications)
            kind, duration, expires, caster = safe(a.dispelName), safe(a.duration), safe(a.expirationTime), safe(a.sourceUnit)
            inst, spell = safe(a.auraInstanceID), safe(a.spellId)
        elseif UnitAura then
            local ok, n, ic, c, k, d, e, src, _, _, id = pcall(UnitAura, unit, i, filter)
            n = ok and safe(n) or nil
            if not n then break end
            name, icon, count, kind, duration, expires, caster = n, safe(ic), safe(c), safe(k), safe(d), safe(e), safe(src)
            spell = safe(id)
        else
            break
        end
        if icon then
            out[#out + 1] = { name = name, icon = icon, count = finite(count) and count or 0, kind = kind,
                duration = finite(duration) and duration or 0, expires = finite(expires) and expires or 0,
                mine = caster == "player" or caster == "pet", inst = inst, spell = spell, harm = filter == "HARMFUL" or nil }
        end
    end
    return out
end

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

-- One of Flow's colours (Theme.lua), or the one given when the theme hasn't it.
local function themed(key, r, g, b)
    local c = ns.theme and ns.theme[key]
    if type(c) == "table" and c[1] then return c[1], c[2], c[3] end
    return r, g, b
end

local function newText(parent, font, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetJustifyH(justify or "LEFT")
    t:SetWordWrap(false)
    t:SetShadowOffset(1, -1)
    t:SetShadowColor(0, 0, 0, 1)
    return t
end

-- What an icon shows, for its tooltip (AuraTip.lua). who: a target can be another one the next moment.
function UF.AuraOf(ic)
    local a = ic.aura
    if not a then return nil end
    return { unit = ic.auraUnit, who = UnitGUID and safe(UnitGUID(ic.auraUnit)) or nil, name = a.name, harm = a.harm, inst = a.inst,
        spell = a.spell, at = a.expires > 0 and a.expires or math.huge, view = "Flow Unit Frames (" .. tostring(ic.auraUnit) .. ")" }
end

local function newIcon(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.auraUnit = parent.unit   -- (not .unit: a frame with that is a unit frame to click-casting and Flow's click card)
    b:SetSize(UF.ICON, UF.ICON)
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetAllPoints(b)
    b.border:SetColorTexture(0, 0, 0, 1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 1, -1)
    b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = newText(b, "NumberFontNormalSmall", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", 0, 1)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        b.cd = cd
        cd:SetAllPoints(b.tex)
        cd:EnableMouse(false)
    end
    -- (26.52.18) Pointing at it shows its tooltip; a click goes through, as it did when it took no mouse.
    ns.auraTip.Attach(b, UF.AuraOf)
    b:Hide()
    return b
end

-- Where a row starts. The one at the top is clear of the name, which goes up by the cast bar while it casts.
local function hangRow(f, row)
    if row.where ~= "top" then return end
    local above = f.reading and math.ceil(-f.draw.lay.castY * f.draw:GetScale()) or 0
    if row.above == above then return end
    row.above = above
    row.icons[1]:ClearAllPoints()
    row.icons[1]:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2 + above)
end
-- A row of aura icons that grows from `where` of the frame: "top" and "bottom" run to the right, "right" too.
local function newRow(f, where)
    local row = { icons = {}, where = where }
    for i = 1, UF.MAX_AURAS do
        local ic = newIcon(f)
        if i == 1 then
            if where == "bottom" then ic:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
            else ic:SetPoint("LEFT", f, "RIGHT", 4, 0) end
        else
            ic:SetPoint("LEFT", row.icons[i - 1], "RIGHT", 1, 0)
        end
        row.icons[i] = ic
    end
    hangRow(f, row)
    return row
end

local function colorFor(unit)
    local isPlayer = safe(UnitIsPlayer and UnitIsPlayer(unit)) == true
    local class
    if isPlayer and UnitClass then local _, token = UnitClass(unit); class = safe(token) end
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

-- One drawing of a kind, real or a sample, on `parent` (which is never anchored to it). Its room: UF.Extent.
-- (Where it stands follows the square's size, in a fight too: p.moved.)
function UF.Hang(p)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", p:GetParent(), "TOPLEFT", S.Room(p), -p.lay.above)
end
-- Its shape for the size it has. scale: the frame's own (the wheel); whole: nothing above it has that scale, so the drawing takes it.
function UF.Dress(p, kind, scale, whole)
    local shape = UF.SHAPE[kind]
    local tall = UF.Tall(scale)
    if tall then shape = shape.tall end
    p.size = tall and S.BIG or false
    p:SetScale(shape.k * (whole and scale or 1))
    p.wide = shape.wide
    S.Place(p)
    S.DashesAgain(p)
end
function UF.Draw(parent, kind, scale, whole)
    local compact = kind == "targettarget" or kind == "pet"
    local p = S.New(parent, 1, { power = true, bright = true, ending = function(f, big) return UF.Says(UF.TextMode(), compact, f.state, big) end })
    p.moved, p.state, p.unit = UF.Hang, false, false
    UF.Dress(p, kind, scale or 1, whole)
    UF.Hang(p)
    return p
end
-- How wide and high the whole of it is, in its parent's units. (What isn't always there hangs out at the left: an elite's sign, a
-- raid mark, your target's picture.)
function UF.Extent(p)
    local k = p:GetScale()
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
    if UF.TextMode() == "current" and p.what == "health" then max = nil end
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

local function updateSquare(f)
    local unit, s = f.unit, f.square
    s.level, s.class, s.mark = nil, nil, nil
    if there(unit) then
        s.level, s.class = ns.plateOwn.Kind(unit)
        s.mine = (ns.plateOwn.Kind("player"))
        s.friend = not (UnitCanAttack and ns.rotation.Yes(UnitCanAttack("player", unit), false))
        s.mark = UF.Mark(unit)
    end
    if not S.Square(f.draw, s) then s.mark = nil; S.Square(f.draw, s) end
    if unit == "target" then S.Notch(f.draw, s.friend == false and there(unit)) end
end

local function updateHealth(f)
    local unit, p = f.unit, f.draw
    if not there(unit) then return end
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    fillBar(p.health, cur, max)
    local dead = safe(UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) == true
    local ghost = safe(UnitIsGhost and UnitIsGhost(unit)) == true
    local offline = safe(UnitIsConnected and UnitIsConnected(unit)) == false
    UF.Numbers(p, unit, cur, max, UF.StateText(dead, ghost, offline))
end

local function updateWho(f)
    local unit, p = f.unit, f.draw
    if there(unit) then
        S.Name(p, (UnitName(unit)))
        p.health:SetStatusBarColor(colorFor(unit))
    else
        -- Nobody there (the frame stands only to be moved, in edit mode): what it is for, in grey.
        local r, g, b = themed("muted", 0.7, 0.7, 0.7)
        p.health:SetMinMaxValues(0, 1); p.health:SetValue(1)
        p.health:SetStatusBarColor(r * 0.6, g * 0.6, b * 0.6)
        S.Name(p, UF.Label(unit))
        UF.Numbers(p, unit, nil, nil, "")
    end
    updateSquare(f)
end

local function updatePower(f)
    local unit, bar = f.unit, f.draw.power
    if not there(unit) then bar:SetMinMaxValues(0, 1); bar:SetValue(0) return end
    local ptype = UnitPowerType and safe((UnitPowerType(unit))) or 0
    fillBar(bar, UnitPower(unit), UnitPowerMax(unit))
    bar:SetStatusBarColor(UF.PowerColor(ptype))
end

-- Your target's picture, if you chose one: again for each new target.
local function updatePicture(f) if f.draw.unit then S.Picture(f.draw) end end

local function drawRow(row, list)
    if not row then return end
    local picked = UF.PickAuras(list, UF.MAX_AURAS)
    for i, ic in ipairs(row.icons) do
        local a = picked[i]
        ic.aura = a
        if a then
            ic.tex:SetTexture(a.icon)
            ic.count:SetText(a.count > 1 and tostring(a.count) or "")
            if row.harmful then ic.border:SetColorTexture(UF.DebuffColor(a.kind)) else ic.border:SetColorTexture(0, 0, 0, 1) end
            if ic.cd then
                if a.duration > 0 and a.expires > 0 then pcall(ic.cd.SetCooldown, ic.cd, a.expires - a.duration, a.duration)
                else pcall(ic.cd.Clear, ic.cd) end
            end
            ic:Show()
        else
            ic:Hide()
        end
        ns.auraTip.Changed(ic)
    end
end

local function updateAuras(f)
    if not f.auras then return end
    if not there(f.unit) then
        drawRow(f.auras.helpful, {}); drawRow(f.auras.harmful, {})
        return
    end
    if f.auras.helpful then drawRow(f.auras.helpful, readAuras(f.unit, "HELPFUL")) end
    if f.auras.harmful then drawRow(f.auras.harmful, readAuras(f.unit, "HARMFUL")) end
end

local function updateCast(f)
    if not f.reading then return end
    if there(f.unit) then S.CastNow(f.draw, f.reading, f.unit) else S.CastOver(f.draw) end
end

local function updateRange(f)
    if not f.party then return end
    local inRange, checked
    if UnitInRange and there(f.unit) then inRange, checked = UnitInRange(f.unit) end
    f:SetAlpha((safe(inRange) == false and safe(checked) ~= false) and 0.5 or 1)
end

local function updateAll(f)
    if not f then return end
    updateWho(f); updateHealth(f); updatePower(f); updateAuras(f); updateCast(f); updateRange(f); updatePicture(f)
end

-- Every UF.EVERY seconds while the frames are on: edit mode coming or going (every frame stands in it, to be moved).
-- Every UF.SLOW-th time: the range of the party, and the target's target.
local function tick(_, dt)
    ticker = (ticker or 0) + dt
    if ticker < UF.EVERY then return end
    ticker = 0
    slow = ((slow or 0) + 1) % UF.SLOW
    if slow == 0 then
        for _, f in pairs(frames) do
            if f:IsShown() then
                if f.party then updateRange(f) end
                if f.unit == "targettarget" then updateWho(f); updateHealth(f); updatePower(f) end
            end
        end
    end
    local editing = UF.EditingNow()
    if editing ~= UF.editing and not UF.pending then UF.Apply() end
end

-- One part of a frame drawn again, by the event that came for its unit.
local PARTS = { health = updateHealth, who = updateWho, power = updatePower, auras = updateAuras, cast = updateCast, picture = updatePicture, all = updateAll }
local function heard(l, ev, unit)
    local f = l.owner
    local part = l.parts[ev]
    if not part or not f:IsShown() then return end
    if l.plain and unit ~= l.units[ev] then return end   -- (a client without RegisterUnitEvent: every unit's comes)
    PARTS[part](f)
end
-- Listen for this frame's unit (on), or for nothing (off). A plain frame of its own listens, not the
-- secure button, and only for that one unit: a health change of some other unit costs nothing.
local function listen(f, on)
    local l = f.listen
    if not l then
        if not on then return end
        l = CreateFrame("Frame")
        l.owner, l.parts, l.units = f, {}, {}
        l:SetScript("OnEvent", heard)
        f.listen = l
    end
    if l.on == on then return end
    l.on = on
    l:UnregisterAllEvents()
    if not on then return end
    for _, e in ipairs(UF.EventsFor(f.unit, f.auras ~= nil, f.reading ~= nil)) do
        l.parts[e[1]], l.units[e[1]] = e[3], e[2]
        if l.RegisterUnitEvent then
            pcall(l.RegisterUnitEvent, l, e[1], e[2])
        else
            l.plain = true
            pcall(l.RegisterEvent, l, e[1])
        end
    end
end

local function build(unit)
    local key = UF.SizeKey(unit)
    local f = CreateFrame("Button", "FlowUnitFrame_" .. unit, UIParent, "SecureUnitButtonTemplate")
    f.unit = unit
    f.party = key == "party"
    f:SetHitRectInsets(0, 0, -UF.REACH, -UF.REACH)
    f:SetFrameStrata("LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetAttribute("unit", unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")

    f.square = {}
    f.draw = UF.Draw(f, key)
    f:SetSize(UF.Extent(f.draw))
    f.draw.tell = function() if there(unit) then updateHealth(f) end end
    if unit == "target" then f.draw.unit, f.draw.target = unit, true end      -- (the one with a picture)
    if UF.CASTERS[unit] then f.reading = S.NewCast(function() return unit end) end

    local rows = UF.AURAS[unit]
    if rows then
        f.auras = {}
        if rows.helpful then f.auras.helpful = newRow(f, rows.helpful) end
        if rows.harmful then
            f.auras.harmful = newRow(f, rows.harmful)
            f.auras.harmful.harmful = true
        end
    end

    f:SetScript("OnEnter", function(self)
        if not there(self.unit) then return end
        if ns.Tip then ns.Tip(self, "ANCHOR_RIGHT") else GameTooltip:SetOwner(self, "ANCHOR_RIGHT") end
        pcall(GameTooltip.SetUnit, GameTooltip, self.unit)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnShow", function(self) updateAll(self) end)
    f:SetScript("OnHide", function(self) S.CastOver(self.draw) end)      -- (nothing of it goes on running)
    f:Hide()
    return f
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

local function place(unit, f)
    local saved = savedFor(unit)
    local scale = UF.ScaleFor(saved, UF.Scale(), unit)
    f:SetScale(scale)
    UF.Dress(f.draw, UF.SizeKey(unit), scale)                     -- (whole pixels at the size it has now, and its words where they go)
    for _, row in pairs(f.auras or {}) do hangRow(f, row) end
    UF.Hang(f.draw)
    f:SetSize(UF.Extent(f.draw))
    local p = UF.Place(unit, saved)
    if not p then return end
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- Moved or sized by its handle: what's written in it goes by its size.
function UF.Sized(unit)
    if frames[unit] and not (InCombatLockdown and InCombatLockdown()) then place(unit, frames[unit]) end
end
-- The game's own frames that Flow's stand in for: away while asked, and kept away (Modules/Fade.lua: one way for
-- all of Flow). stands: kind -> true. Called out of a fight only (UF.Apply).
local asked = false
local function stock(hide, stands)
    if not hide and not asked then return end   -- (with the tick off nothing of the game's is ever touched)
    asked = hide
    local go, stay = UF.StockPlan(hide and stands or {})
    UF.FadeGame(go, hide, stay)
end
-- Everything that hides the game's unit frames goes through this one name (the tests stand in for it).
function UF.FadeGame(go, on, stay) if ns.fade then return ns.fade.Set("unitFrames", go, on, { deep = true, keep = stay }) end end

-- One frame's part of UF.Apply. An error in it is noted and the rest goes on: until 26.52.19 an error in any one
-- frame ended UF.Apply before it reached the game's frames, which then stayed.
local function guarded(unit, fn)
    local ok, err = ns.problems.Call(fn)
    if ok then return end
    ns.problems.Caught(err)
    ns:Log("unitframes", unit .. ": " .. tostring(err))
end

-- Everything that follows the switches: made on first use, placed, shown or put away. Waits out a fight.
-- noEdit: a fight is starting (the last moment a secure frame may change): no frame stands to be moved.
function UF.Apply(noEdit)
    if InCombatLockdown and InCombatLockdown() then UF.pending = true; return end
    UF.pending = false
    if not ns.db then return end
    local on = UF.Enabled()
    if on and not built then
        for _, unit in ipairs(UF.UNITS) do guarded(unit, function()
            local f = build(unit)
            frames[unit] = f
            if ns.MoveHandle then
                movers[unit] = ns:MoveHandle(f, { name = "Flow Unit Frames: " .. UF.Label(unit), edit = true, pane = "unitframes",
                    editAlso = function() return ns.editMode ~= nil and ns.editMode.active == true end,
                    off = function() return UF.Locked() end,
                    menu = function() return UF.OpenMenu(unit) end,
                    onDone = function() UF.Sized(unit) end,
                    save = function() return savedFor(unit, true) end })
            end
        end) end
        built = true
    end
    local stands = {}
    if built then
        local editing = (on and not noEdit and UF.EditingNow()) and true or false
        UF.editing = editing
        for _, unit in ipairs(UF.UNITS) do guarded(unit, function()
            local f = frames[unit]
            if not f then return end
            local show = on and UF.Shows(unit)   -- (a kind you switched off stands nowhere, edit mode too)
            listen(f, show)
            if show then
                place(unit, f)
                if editing then
                    -- Edit mode: every frame stands, its unit there or not, so each can be put where it goes.
                    UnregisterUnitWatch(f)
                    f:Show()
                else
                    -- The game shows and hides it with its unit, in a fight too.
                    RegisterUnitWatch(f)
                end
                stands[UF.SizeKey(unit)] = true
                updateAll(f)
            else
                UnregisterUnitWatch(f)
                f:Hide()
            end
        end) end
        if on then
            if not UF.watch then UF.watch = CreateFrame("Frame") end
            ns.perf.SetOnUpdate(UF.watch, tick)
        elseif UF.watch then
            ns.perf.SetOnUpdate(UF.watch, nil)
        end
        -- (The handles follow the frames: up in edit mode, away with it.)
        if movers.player and ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    end
    stock(on and UF.StockHidden(), stands)
    ns.plateThreat.sample.Follow()
end
-- (Other sizes chosen: the buttons follow, after the fight if there is one. The drawings have already.)
S.OnChange(function() if built and UF.Enabled() then UF.Apply() end end)

-------------------------------------------------------------------------------
-- What a player controls (0.35.1004: "I need to be able to control and edit these unit frames as
-- well"). In Flow Edit Mode (or Edit buttons) each frame's handle drags it and its wheel sizes it;
-- a right-click on the handle opens this menu: which frames stand (you, your target, its target,
-- your pet, the party), the health as numbers or percent, this frame bigger or smaller, lock them
-- all where they are, and back to the first places. The frame itself keeps the game's right-click
-- (the unit's own menu). All of it is kept per character (UF.PER_CHAR): each has its own screen.
-------------------------------------------------------------------------------
UF.KINDS = { { "player", "You" }, { "target", "Your target" }, { "targettarget", "Target's target" },
    { "pet", "Your pet" }, { "party", "Your party" } }
UF.TEXT_NAMES = { both = "1.24K/2.01K", percent = "62%", current = "1.24K", none = "None" }
UF.LOCK_LABEL = "Lock Flow Unit Frames"
-- Pure: a frame's kind: "party3" -> "party", the rest their own.
function UF.KindOf(unit) return UF.SizeKey(tostring(unit)) end
-- Pure: does a unit's frame stand, by the saved choices (kind -> false: off; anything else: on)?
function UF.ShowsIn(show, unit)
    return not (type(show) == "table" and show[UF.KindOf(unit)] == false)
end
function UF.Shows(unit) return UF.ShowsIn(ns.db and ns.db.screen and ns.db.screen.unitFrameShow, unit) end
function UF.Locked() return ns.db ~= nil and ns.db.screen ~= nil and ns.db.screen.unitFrameLocked == true end
function UF.SetShows(kind, on)
    local d = db()
    d.unitFrameShow = type(d.unitFrameShow) == "table" and d.unitFrameShow or {}
    if on then d.unitFrameShow[kind] = nil else d.unitFrameShow[kind] = false end
    if next(d.unitFrameShow) == nil then d.unitFrameShow = nil end
    UF.Apply()
end
function UF.SetText(mode)
    if not UF.TEXT_NAMES[mode] then return false end
    db().unitFrameText = mode
    UF.Apply()
    return true
end
function UF.SetLocked(on)
    db().unitFrameLocked = on and true or nil
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end
-- Pure: one frame's size after a step of `by` (its own, else the one for all), clamped. -> scale
function UF.Stepped(saved, all, by, unit) return ns.ClampScale(UF.ScaleFor(saved, all, unit) + by) end
function UF.Resize(unit, by)
    local t = savedFor(unit, true)
    if by == nil then t.scale = nil else t.scale = UF.Stepped(t, UF.Scale(), by, unit) end
    UF.Apply()
end

-- The menu's rows (each built in a pcall: one that fails is left out and the menu still opens).
function UF.MenuRows(unit)
    local parts = {}
    local function add(fn) parts[#parts + 1] = fn end
    add(function() return { title = true, text = "Flow Unit Frames" .. (unit and (": " .. UF.Label(unit)) or "") } end)
    for _, k in ipairs(UF.KINDS) do
        add(function()
            return { kind = "show", unitKind = k[1], text = k[2], stay = true, checked = UF.Shows(k[1]),
                refresh = function(it) it.checked = UF.Shows(k[1]) end,
                func = function() UF.SetShows(k[1], not UF.Shows(k[1])) end }
        end)
    end
    -- (26.52.19: here too, not only in Flow Settings; Flow Edit Mode's options window draws these same rows.)
    add(function()
        return { kind = "hidegame", text = UF.HIDE_LABEL, stay = true, checked = UF.StockHidden(),
            refresh = function(it) it.checked = UF.StockHidden() end,
            tip = "WoW's own frames go only for the ones ticked above; the others stay. Unticked, all of them are back as they were.",
            func = function() UF.SetStockHidden(not UF.StockHidden()) end }
    end)
    add(function() return { title = true, text = "Health shows" } end)
    for _, m in ipairs(UF.TEXT_MODES) do
        add(function()
            return { kind = "text", mode = m, text = UF.TEXT_NAMES[m], radio = true, stay = true, checked = UF.TextMode() == m,
                refresh = function(it) it.checked = UF.TextMode() == m end,
                func = function() UF.SetText(m) end }
        end)
    end
    -- (26.53.93) The same choice as in Flow Settings and in the window with the samples.
    add(function() return { title = true, text = ns.bars.CHOICE .. " (every bar of Flow's)" } end)
    for i = 1, #ns.bars.Rows() do add(function() return ns.bars.Rows()[i] end) end
    if unit then
        add(function() return { title = true, text = "Size of " .. UF.Label(unit) } end)
        add(function() return { kind = "bigger", text = "Bigger", stay = true, func = function() UF.Resize(unit, 0.1) end } end)
        add(function() return { kind = "smaller", text = "Smaller", stay = true, func = function() UF.Resize(unit, -0.1) end } end)
        add(function() return { kind = "samesize", text = "Its first size", func = function() UF.Resize(unit, nil) end } end)
    end
    add(function() return { sep = true } end)
    add(function()
        return { kind = "lock", text = "Lock them where they are", stay = true, checked = UF.Locked(),
            refresh = function(it) it.checked = UF.Locked() end,
            tip = "No handles in edit mode; untick here, in Flow Settings (" .. UF.LOCK_LABEL .. ") or /flow frames unlock.",
            func = function() UF.SetLocked(not UF.Locked()) end }
    end)
    add(function() return { kind = "samples", text = "Samples, sizes and looks", func = function() ns.plateThreat.sample.Show(true) end } end)
    add(function() return { kind = "reset", text = "Back to their first places and size", func = function() UF.Reset() end } end)
    add(function() return { kind = "settings", text = "Settings (Flow Settings, at Flow Unit Frames')", func = function() ns.settings:OpenFor("unitframes") end } end)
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
UF.PER_CHAR = { "screen.unitFramePlaces", "screen.unitFrameScale", "screen.unitFrameText", "screen.unitFrameShow",
    "screen.unitFrameLocked" }
for _, path in ipairs(UF.PER_CHAR) do ns:PerCharacter(path, { adopt = function(old) return old end }) end

-- The place back to where it began (out of combat).
function UF.Reset()
    db().unitFramePlaces = nil
    UF.Apply()
end

local function refreshUnit(unit)
    if not built or not UF.Enabled() then return end
    local f = frames[unit]
    if f and f:IsShown() then updateAll(f) end
end
local function refreshAll()
    if not built or not UF.Enabled() then return end
    for _, f in pairs(frames) do if f:IsShown() then updateAll(f) end end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
-- The unit events are each frame's own (listen, above), asked for only while the frames are on. These few
-- are for everyone and rare; each does nothing while the frames are off.
ns:On("PLAYER_TARGET_CHANGED", function()
    refreshUnit("target"); refreshUnit("targettarget")
end)
ns:On("GROUP_ROSTER_UPDATE", refreshAll)
ns:On("RAID_TARGET_UPDATE", function()
    if not built or not UF.Enabled() then return end
    for _, f in pairs(frames) do if f:IsShown() then updateSquare(f) end end
end)
ns:On("PLAYER_LEVEL_UP", function() if built then ns.perf.Later(1, refreshAll) end end)      -- (every level has another colour)
ns:On("PLAYER_ENTERING_WORLD", function() if built or UF.Enabled() then UF.Apply() end end)
ns:On("PLAYER_REGEN_ENABLED", function() if UF.pending then UF.Apply() end end)
-- (FirstUp.lua: with them, your click casts on them: they're made known to the game as they're built.)
ns:Register("firstUp", "unit frames", { order = 90, run = function()
    if UF.Enabled() then UF.Apply() end
    return not UF.pending
end })
-- A fight starts with every frame standing to be moved: back to the game's showing and hiding, while it
-- still may (MoveHandle.lua finishes any drag at the same moment).
ns:On("PLAYER_REGEN_DISABLED", function() if built and UF.editing then UF.Apply(true) end end)

-------------------------------------------------------------------------------
-- /flow frames and Flow Settings
-------------------------------------------------------------------------------
UF.HELP = "/flow frames config (samples and choices) | on | off | reset | menu | lock | unlock | show|hide <player|target|targettarget|pet|party> | scale <0.5-2> | text <both|percent|current|none> | game hide|show. "
    .. "To move one: Flow Edit Mode, then drag its handle (mouse wheel: its size; right-click: its options)."
ns.commands.frames = function(arg)
    arg = (arg or ""):lower()
    local word, rest = arg:match("^(%S*)%s*(.-)%s*$")
    local d = db()
    local say
    if word == "on" or word == "off" then
        d.unitFrames = (word == "on")
        say = "Flow Unit Frames " .. word
        if word == "on" then UF.SayOn(false) end   -- (the fight is said below)
    elseif word == "reset" then
        d.unitFramePlaces = nil
        say = "Flow Unit Frames back in their first places"
    elseif word == "scale" then
        local n = tonumber(rest)
        if n then
            d.unitFrameScale = ns.ClampScale(n)
            -- One size for all again: a frame's own (the wheel in edit mode) is let go.
            for _, t in pairs(type(d.unitFramePlaces) == "table" and d.unitFramePlaces or {}) do
                if type(t) == "table" then t.scale = nil end
            end
            say = "Flow Unit Frames at " .. UF.Scale() .. "x"
        end
    elseif word == "text" then
        for _, m in ipairs(UF.TEXT_MODES) do
            if rest == m then d.unitFrameText = m; say = "Flow Unit Frames text: " .. m end
        end
    elseif word == "game" and (rest == "hide" or rest == "show") then
        d.unitFrameHideGame = (rest == "hide")
        say = rest == "hide" and "the game's own frames are hidden while Flow Unit Frames are on" or "the game's own frames stay showing"
    elseif word == "lock" or word == "unlock" then
        UF.SetLocked(word == "lock")
        say = "Flow Unit Frames " .. (word == "lock" and "locked where they are" or "unlocked: Flow Edit Mode moves them")
    elseif (word == "show" or word == "hide") and rest ~= "" then
        for _, k in ipairs(UF.KINDS) do
            if rest == k[1] then
                d.unitFrameShow = type(d.unitFrameShow) == "table" and d.unitFrameShow or {}
                if word == "show" then d.unitFrameShow[k[1]] = nil else d.unitFrameShow[k[1]] = false end
                say = "Flow Unit Frames: " .. k[2] .. " " .. (word == "show" and "shown" or "hidden")
            end
        end
    elseif word == "menu" then
        UF.OpenMenu()
        return
    end
    if word == "" or word == "config" or word == "sample" then   -- (sample: its name until 26.53.163)
        ns.plateThreat.sample.Toggle()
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
        tip = "Flow's own frames for you, your target, its target, your pet and your party, drawn as its nameplates are: a thin line for health and one for power, the level, elite or raid mark in the square at the left, your casts and your target's in the name's line, the target's buffs and debuffs. Click one to target it. /flow frames shows samples, with the sizes and looks. The game's own player and target frames go while these are on (the next tick). To move one: right-click a Flow button, Flow Edit Mode, then drag it (mouse wheel: its size). Off until you switch it on; not checked in game yet.",
        get = function() return UF.Enabled() end,
        set = function(on) UF.SetEnabled(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = UF.HIDE_LABEL, synonyms = SYN,
        note = "(not checked in game yet)",
        tip = "While Flow Unit Frames are on, the game's own player, target, target's target, pet and party frames are out of sight and not clickable, each only while Flow's own stands in for it. Combo points, totems, a druid's mana in a form and the pet's happiness stay: Flow has none of its own. Untick, or switch Flow Unit Frames off, and they are back as they were. In a fight it waits for the fight to end. On at first; not checked in game yet.",
        get = function() return UF.StockHidden() end,
        set = function(on) UF.SetStockHidden(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = UF.LOCK_LABEL, synonyms = SYN,
        note = "(not checked in game yet)",
        tip = "Flow Unit Frames stay where they are: no handles in Flow Edit Mode. Unlocked, each has a handle there: drag it, mouse wheel for its size, right-click for which frames show, numbers or percent, and lock. Kept for this character. /flow frames menu",
        get = function() return UF.Locked() end,
        set = function(on) UF.SetLocked(on) end,
    })
end

-- The one switch (Flow Settings and the Flow menu's Windows tick, 0.35.987): saved, then shown or put away
-- at once (after the fight, if you're in one: UF.Apply waits).
function UF.SetEnabled(on)
    db().unitFrames = on and true or false
    if on then UF.SayOn(InCombatLockdown()) end
    UF.Apply()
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
-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua). In a fight too (26.51.47): the tick is saved
-- at once and the frames, secure, follow as the fight ends (UF.Apply waits).
ns:Register("menuWindow", "unitframes", { label = "Unit Frames", title = "Flow Unit Frames", kind = "bar", order = 60,
    tip = "Flow Unit Frames: your own frames for you, your target, its target, your pet and your party. Not checked in game yet.",
    get = function() return UF.Enabled() end, set = function(on) UF.SetEnabled(on) end })
-- The second tick: saved (false only when unticked: on at first), then the game's frames follow (after a fight).
function UF.SetStockHidden(on)
    db().unitFrameHideGame = on and true or false
    if UF.Enabled() and InCombatLockdown() and not UF.Testing() then
        ns:Print("You're in a fight: WoW's own frames " .. (on and "go" or "come back") .. " when it's over.")
    end
    UF.Apply()
end
-- Every one of the game's frames these may hide, in order.
UF.STOCK = {}
for _, k in ipairs(UF.KINDS) do for _, name in ipairs(UF.STOCK_OF[k[1]]) do UF.STOCK[#UF.STOCK + 1] = name end end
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
    local none = {}
    local function say(name)
        if type(_G[name]) == "table" then out[#out + 1] = "  " .. ns.fade.Say(name) else none[#none + 1] = name end
    end
    for _, name in ipairs(UF.STOCK) do say(name) end
    for _, name in ipairs(UF.EXTRAS) do say(name) end
    say("PlayerCastingBarFrame")
    if #none > 0 then out[#out + 1] = "  not on this client: " .. table.concat(none, ", ") end
    return out
end
