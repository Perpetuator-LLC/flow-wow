-------------------------------------------------------------------------------
-- Flow - PlateOwn.lua
-- (26.53.99) Flow's own nameplates on the real ones. (26.53.147) On for everyone who hasn't chosen; one switch goes back to
-- the game's: "Use these nameplates" (/flow threat sample), the row in Flow Settings, or /flow plates off. How one looks:
-- PlateSlim.lua.
--
-- THE GAME'S PLATE ISN'T TAKEN AWAY. Its visible parts are made see-through (SetAlpha 0: its health bar, cast bar, name,
-- level, elite dragon and raid mark) and Flow's lines are drawn on the same nameplate. Nothing is hidden or given another
-- parent, nothing is written into the game's own tables, no function of the game's is hooked. One thing moves, the enemy's own
-- buffs, a step to the left (O.Beside): they'd lie on the square. So:
--   * the nameplate is still what you click: the game finds it by where its parts stand, seen or not;
--   * your debuffs on it, the quest marks and the soft target's icon are the game's (or Flow's) own, as before;
--   * the raid mark is drawn by Flow, big, in the square. Where the game hides which one it is and won't let Flow hand it on,
--     the game's own mark shows there instead (26.53.147, O.Mark);
--   * the alpha of the parts is what's remembered, and put back as it was: when the nameplate goes, when the mob is one
--     Flow doesn't draw, and at once for all of them when you switch it off.
-- Not `UnitFrame` itself: the game sets its alpha to 1 again at every change of the unit's flags (a fight begins), and
-- its debuffs would go with it.
--
-- THE NAME comes back by itself: the game colours it again when the mouse or your target moves on, and a colour brings its own
-- alpha. Each plate's event frame is registered after the game's (NAME_PLATE_UNIT_ADDED reaches the game first), so it
-- hears the same event later in the same frame and nothing shows. O.stats.back counts what was found visible all
-- the same.
--
-- WHOSE: enemies you may attack, bosses too since 26.53.147 (the square has the skull for them). Players and their pets,
-- friends, plates the game keeps to itself ("forbidden") and those that are only a widget keep the game's own (O.Whose).
--
-- WORK: events only, each plate's own. A health event hands one number to one bar. The threat line and the points come
-- with the looks PlateThreat.lua and PlateCombo.lua take anyway.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S, Q = ns.plateSlim, ns.plateSquare
local B = ns.plateThreat.bar
local O = {}
ns.plateOwn = O

O.LABEL = "Flow's own slim nameplates"
local function cfg() return ns.db and ns.db.plateOwn or {} end
O.broken = nil          -- why they're off for this session, though ticked (an error of Flow's, or parts it mustn't touch)
-- (26.53.147) Yours, or Flow's until you say: on, unless another add-on draws nameplates (two sets would lie over each other).
O.OTHERS = { "Plater", "Platynator", "Kui_Nameplates", "TidyPlates", "TidyPlates_ThreatPlates", "NeatPlates", "BetterBlizzPlates", "ElvUI" }
function O.Loaded(addon)
    local is = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return is and is(addon) and true or false
end
function O.Other()
    for _, addon in ipairs(O.OTHERS) do if O.Loaded(addon) then return addon end end
    return nil
end
local other                 -- (asked once: they don't come and go while you play)
function O.Chosen()
    local on = cfg().on
    if on ~= nil then return on end
    if other == nil then other = O.Other() or false end
    return not other
end
function O.AskAgain() other = nil end      -- (tests; and when the last add-on is in)
ns:On("PLAYER_LOGIN", O.AskAgain)
function O.On() return ns.db ~= nil and O.Chosen() and not O.broken end

local units = {}        -- [unit] = true: every nameplate on the screen
local mine = {}         -- [plate] = its record, while Flow draws it
local by = {}           -- [unit] = the same record
local kept = setmetatable({}, { __mode = "k" })     -- [plate] = its record, kept for the next mob
O._mine = mine   -- (tests)
O.stats = { drawn = 0, left = {}, back = 0, nameBack = 0, casts = 0, castsHidden = 0, noSecs = 0, marks = 0, marksHidden = 0, marksLeft = 0, beside = 0 }

-- Flow's own drawing on a nameplate, or nil: the game's shows.
function O.Of(plate) local r = plate and mine[plate]; return r and r.f or nil end

-------------------------------------------------------------------------------
-- The game's calls, each through one of Flow's own (the self-tests stand in for these, never for the game's: taint)
-------------------------------------------------------------------------------
function O.PlateOf(unit) return C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit) end
-- What Flow asks about a unit, before it draws it. Yes/no, or the game's word; what it hides reads as nil.
local facts = {}
function O.Facts(unit)
    local Yes = ns.rotation.Yes
    facts.attack = Yes(UnitCanAttack("player", unit), false)
    facts.player = Yes(UnitIsPlayer(unit), true) or Yes(UnitPlayerControlled(unit), false)
    facts.widget = UnitNameplateShowsWidgetsOnly and Yes(UnitNameplateShowsWidgetsOnly(unit), false) or false
    return facts
end
-- The raid mark it wears: 1 to 8, or nil. May be hidden.
function O.MarkOf(unit) return GetRaidTargetIndex and (GetRaidTargetIndex(unit)) end
-- Its level as the game's own nameplates have it, and what kind it is.
local LevelOf = UnitEffectiveLevel or UnitLevel
function O.Kind(unit) return A.Safe((LevelOf(unit))), A.Safe((UnitClassification(unit))) end
function O.CastNow(unit) return ns.plateCombo.Casting(unit) end

-- Pure: does Flow draw it? -> true, or false and whose it stays.
function O.Whose(k)
    if not k.attack then return false, "not yours to attack" end
    if k.player then return false, "players and their pets" end
    if k.widget then return false, "only a widget" end
    return true
end

-------------------------------------------------------------------------------
-- The game's parts, see-through and back
-------------------------------------------------------------------------------
O.PARTS = { "HealthBarsContainer", "CastBarsContainer", "name", "LevelFrame", "PlayerLevelDiffFrame", "ClassificationFrame", "RaidTargetFrame",
    "selectionHighlight", "aggroHighlightBase", "aggroHighlightAdditive" }
-- May its alpha be set? Not for a part the game keeps to itself or protects.
function O.May(part)
    if type(part) ~= "table" or not part.SetAlpha then return false end
    if part.IsForbidden and part:IsForbidden() then return false end
    if part.IsProtected and part:IsProtected() then return false end
    return true
end
-- rec.parts, rec.was: what was touched, and how visible it was. -> true, or false and why nothing was done
function O.Clear(rec, uf)
    if type(uf) ~= "table" or (uf.IsForbidden and uf:IsForbidden()) then return false, "the game keeps it to itself" end
    if not O.May(uf.HealthBarsContainer) or not O.May(uf.name) then return false, "its health bar or name is protected, or isn't where Flow looks" end
    rec.parts, rec.was = rec.parts or {}, rec.was or {}
    wipe(rec.parts); wipe(rec.was)
    for _, key in ipairs(O.PARTS) do
        local part = uf[key]
        if O.May(part) then
            local n = #rec.parts + 1
            rec.parts[n], rec.was[n] = part, tonumber(A.Safe(part:GetAlpha())) or 1
            part:SetAlpha(0)
            if key == "RaidTargetFrame" then rec.mark, rec.markWas = part, rec.was[n] end
        end
    end
    rec.name, rec.theirs = uf.name, false
    return true
end
function O.Restore(rec)
    if not rec.parts then return end
    O.BesideBack(rec)
    rec.mark, rec.theirs = nil, false
    for i, part in ipairs(rec.parts) do part:SetAlpha(rec.was[i]) end
    wipe(rec.parts); wipe(rec.was)
    rec.name = nil
end
-- Still see-through? What isn't is made so again, and counted.
function O.Keep(rec)
    for _, part in ipairs(rec.parts) do
        if A.Safe(part:GetAlpha()) ~= 0 and not (rec.theirs and part == rec.mark) then
            part:SetAlpha(0)
            local st = O.stats
            if part == rec.name then st.nameBack = st.nameBack + 1 else st.back = st.back + 1 end
        end
    end
end

-- The enemy's own buffs stand at the left of the game's health bar, where the square is: a step further left for as long as
-- Flow draws this one. They hang on one point, which the game sets once; it's put back as it was.
function O.Beside(rec)
    local b = rec.beside
    if not b then
        local uf = rec.plate.UnitFrame
        local list = type(uf) == "table" and type(uf.AurasFrame) == "table" and uf.AurasFrame.BuffListFrame or nil
        if not O.May(list) or not list.GetPoint then return end
        if A.Safe(list:GetNumPoints()) ~= 1 then return end
        local point, to, toPoint, x, y = list:GetPoint(1)
        x, y = tonumber(A.Safe(x)), tonumber(A.Safe(y))
        if not (x and y and A.Safe(point) and A.Safe(toPoint) and type(to) == "table") then return end
        b = { list = list, point = point, to = to, toPoint = toPoint, x = x, y = y }
        rec.beside = b
        O.stats.beside = O.stats.beside + 1
    end
    local mine, its = tonumber(A.Safe(rec.f:GetEffectiveScale())) or 1, tonumber(A.Safe(b.list:GetEffectiveScale())) or 1
    local by = math.floor(S.Side(rec.f) * mine / (its > 0 and its or 1) + 0.5)
    if b.by == by then return end
    b.by = by
    b.list:SetPoint(b.point, b.to, b.toPoint, b.x - by, b.y)
end
function O.BesideBack(rec)
    local b = rec.beside
    rec.beside = nil
    if b then pcall(b.list.SetPoint, b.list, b.point, b.to, b.toPoint, b.x, b.y) end
end
-- (Where the game won't say where they stand, they stay there, over the square.)
local function beside(rec)
    if O.stats.besideWhy then return end
    local ok, err = pcall(O.Beside, rec)
    if not ok then O.stats.besideWhy = tostring(err) end
end

-------------------------------------------------------------------------------
-- What one says
-------------------------------------------------------------------------------
local function wide()
    local ok, w = false, nil
    if C_NamePlate and C_NamePlate.GetNamePlateSize then ok, w = pcall(C_NamePlate.GetNamePlateSize) end
    w = ok and tonumber(A.Safe(w)) or nil
    if not w then return S.WIDTH end
    local opt = _G.NamePlateSetupOptions
    local inset = type(opt) == "table" and tonumber(A.Safe(opt.insetWidth)) or w * 0.06
    return math.max(40, w - 2 * inset)
end
O.Wide = wide
-- The game's name stands inside a tall health bar in some of its looks: then Flow's name does too, and its bars under it.
local function inside()
    local opt, C = _G.NamePlateSetupOptions, _G.NamePlateConstants
    local style = type(opt) == "table" and opt.unitNameAnchorStyle or nil
    return style ~= nil and type(C) == "table" and type(C.NAME_ANCHOR_STYLES) == "table" and style == C.NAME_ANCHOR_STYLES.InsideHealthBar
end

local function name(rec) S.Name(rec.f, (UnitName(rec.unit))) end
-- The square: level, sign and raid mark. Which mark it is may be hidden; then whether there is one is told by the game's own,
-- which is shown or not (see-through as it is).
-- -> the mark (nil: none), and whether the game has to draw it
function O.Mark(rec)
    local index = O.MarkOf(rec.unit)
    if not Q.Hidden(index) then
        index = tonumber(index)
        return index and index > 0 and index or nil, false
    end
    if not rec.mark then return nil, true end
    if not ns.rotation.Yes(rec.mark:IsShown(), false) then return nil, Q.refused ~= nil end
    return index, Q.refused ~= nil
end
local function theirs(rec, on)
    if not rec.mark or rec.theirs == on then return end
    rec.theirs = on
    rec.mark:SetAlpha(on and rec.markWas or 0)
end
local function square(rec)
    local s, st = rec.square, O.stats
    s.level, s.class = O.Kind(rec.unit)
    s.mine = A.Safe((LevelOf("player")))
    local index, left = O.Mark(rec)
    local hid = Q.Hidden(index)
    local has = hid or index ~= nil
    s.mark, s.theirs = nil, has and left
    if has and not left then s.mark = index end
    if not S.Square(rec.f, s) then                          -- (refused just now: the game's own, and the room for it)
        s.mark, s.theirs, left = nil, true, true
        S.Square(rec.f, s)
    end
    theirs(rec, left)
    if not has then return end
    st.marks = st.marks + 1
    if hid then st.marksHidden = st.marksHidden + 1 end
    if left then st.marksLeft = st.marksLeft + 1 end
end
-- Your target's picture, again when the game has a new one.
local function picture(rec) if rec.f.target and S.PictureKind() ~= "none" then S.Picture(rec.f) end end
-- Health in numbers: at once when the last is O.EVERY old, else with the next look at those waiting (O.EVERY apart, and
-- only while one waits). So a text changes four times a second at most, however often the game says the health changed.
O.EVERY = 0.25
local waiting = {}
O._waiting = waiting   -- (tests)
local later = CreateFrame("Frame")
later:Hide()
function O.Tell(rec, now)
    rec.toldAt, waiting[rec] = now, nil
    if mine[rec.plate] ~= rec then return end
    S.Health(rec.f, rec.unit, UnitHealth(rec.unit), UnitHealthMax(rec.unit))
end
local function numbers(rec)
    if not rec.f.nums[rec.f.what] then return end           -- (none on this one, or it casts)
    local now = GetTime()
    if now - (rec.toldAt or 0) >= O.EVERY then O.Tell(rec, now) return end
    waiting[rec] = true
    later:Show()
end
function O.TellWaiting(now)
    if next(waiting) == nil then later:Hide() return end
    for rec in pairs(waiting) do O.Tell(rec, now) end
end
local function health(rec) rec.f.health:SetValue((UnitHealth(rec.unit))); numbers(rec) end
local function most(rec) rec.f.health:SetMinMaxValues(0, (UnitHealthMax(rec.unit))); health(rec) end
local function color(rec)
    S.Color(rec.f, S.Tone(A.Safe(UnitReaction(rec.unit, "player")), ns.rotation.Yes(UnitIsTapDenied(rec.unit), false)))
end
local function target(rec) S.Target(rec.f, ns.rotation.Yes(UnitIsUnit(rec.unit, "target"), false)) end

-- The cast as the game says it, a table a plate kept for the next. (What isn't hidden about times is worked with, the rest handed on.)
local function said(rec, channel, ...)
    if select("#", ...) < 5 then return false end
    local c = rec.cast
    local spell, _, _, start, finish, _, seventh, eighth = ...
    c.name, c.start, c.finish, c.channel = spell, start, finish, channel
    if channel then c.locked = seventh else c.locked = eighth end
    c.tenth, c.noSecs = nil, nil
    return true
end
local function cast(rec)
    local unit = rec.unit
    if not (said(rec, false, UnitCastingInfo(unit)) or said(rec, true, UnitChannelInfo(unit))) then S.CastOver(rec.f) return end
    local new = not S.Casting(rec.f)
    S.Cast(rec.f, rec.cast)
    if not new then return end
    local st = O.stats
    st.casts = st.casts + 1
    if not rec.cast.readable then
        st.castsHidden = st.castsHidden + 1
        if rec.cast.noSecs then st.noSecs = st.noSecs + 1 end
    end
end
local function newCast(rec)
    return {
        over = function() return not O.CastNow(rec.unit) end,
        left = function()
            local get = rec.cast.channel and UnitChannelDuration or UnitCastingDuration
            return get(rec.unit):GetRemainingDuration()
        end,
    }
end

-------------------------------------------------------------------------------
-- Taking one, giving it back
-------------------------------------------------------------------------------
local EVENTS = {
    UNIT_HEALTH = health, UNIT_MAXHEALTH = most, UNIT_NAME_UPDATE = name, UNIT_LEVEL = square, UNIT_CLASSIFICATION_CHANGED = square,
    UNIT_PORTRAIT_UPDATE = picture, UNIT_MODEL_CHANGED = picture,
    UNIT_FACTION = "again", UNIT_FLAGS = "again", UNIT_THREAT_LIST_UPDATE = false,
    UNIT_SPELLCAST_START = cast, UNIT_SPELLCAST_STOP = cast, UNIT_SPELLCAST_DELAYED = cast, UNIT_SPELLCAST_FAILED = cast,
    UNIT_SPELLCAST_INTERRUPTED = cast, UNIT_SPELLCAST_CHANNEL_START = cast, UNIT_SPELLCAST_CHANNEL_UPDATE = cast,
    UNIT_SPELLCAST_CHANNEL_STOP = cast, UNIT_SPELLCAST_INTERRUPTIBLE = cast, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = cast,
}
local ALL = { PLAYER_TARGET_CHANGED = target, UPDATE_MOUSEOVER_UNIT = false, RAID_TARGET_UPDATE = square }

function O.Give(plate)
    local rec = mine[plate]
    if not rec then return end
    mine[plate] = nil
    if by[rec.unit] == rec then by[rec.unit] = nil end
    rec.ev:UnregisterAllEvents()
    S.CastOver(rec.f)
    S.Threat(rec.f, nil)
    S.Combo(rec.f, nil)
    waiting[rec] = nil
    rec.f.unit = nil
    if rec.f.picture then S.Picture(rec.f) end
    rec.f:Hide()
    rec.f:ClearAllPoints()      -- (what it hung on goes to another nameplate)
    O.Restore(rec)
end

-- An error of Flow's own: the game's plates are back at once, and these stay off until the next /reload.
function O.Failed(err)
    O.broken = tostring(err)
    for plate in pairs(mine) do
        local ok = pcall(O.Give, plate)
        if not ok then local rec = mine[plate]; mine[plate] = nil; if rec then pcall(O.Restore, rec) end end
    end
    wipe(by)
    ns:Log("plates", "Flow's own nameplates are off until a reload: " .. O.broken)
    local PR = ns.problems
    if PR and not PR.Caught(O.broken) then PR.Note("nameplates", "own", O.broken) end
end

local function heard(ev, event)
    local rec = ev.rec
    if rec.name then rec.name:SetAlpha(0) end        -- (the game has just coloured it again, or may have)
    local what = EVENTS[event]
    if what == nil then what = ALL[event] end
    if what == "again" then O.Take(rec.unit)
    elseif what then what(rec) end
end

local function record(plate)
    local rec = kept[plate]
    if rec then return rec end
    rec = { plate = plate, f = S.New(plate, 6), ev = CreateFrame("Frame") }
    if rec.f.bar.SetIgnoreParentAlpha then rec.f.bar:SetIgnoreParentAlpha(true) end     -- (its layers would show through each other: B.Alpha)
    rec.ev.rec = rec
    rec.cast, rec.square = newCast(rec), {}
    rec.f.moved = function() if mine[plate] == rec then beside(rec) end end
    rec.f.tell = function() if mine[plate] == rec then O.Tell(rec, GetTime()) end end
    rec.ev:SetScript("OnEvent", function(ev, event)
        local ok, err = pcall(heard, ev, event)
        if not ok then O.Failed(err) end
    end)
    rec.f:Hide()
    kept[plate] = rec
    return rec
end

-- Draws this unit's plate, or leaves it to the game. Again for one that's drawn: is it still one of Flow's, and its colour.
function O.Take(unit)
    local plate = O.PlateOf(unit)
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
    local yes, whose = false, nil
    if O.On() then yes, whose = O.Whose(O.Facts(unit)) end
    local rec = mine[plate]
    if not yes then
        if whose then O.stats.left[whose] = (O.stats.left[whose] or 0) + 1 end
        if rec then O.Give(plate); O.Told(plate, unit) end
        return
    end
    if rec and rec.unit == unit then color(rec) return end
    if rec then O.Give(plate) end
    rec = record(plate)
    local uf = plate.UnitFrame
    local ok, why = O.Clear(rec, uf)
    if not ok then O.stats.left[why] = (O.stats.left[why] or 0) + 1 return end
    rec.unit = unit
    mine[plate], by[unit] = rec, rec
    O.stats.drawn = O.stats.drawn + 1
    local f = rec.f
    f.wide = wide()
    S.Place(f)
    f:ClearAllPoints()
    f:SetPoint("TOP", uf.HealthBarsContainer, "TOP", 0, inside() and -(S.NAME + S.GAP) or 0)
    S.CastOver(f)
    f.unit = unit
    name(rec); square(rec); most(rec); color(rec); target(rec)
    if f.target and not (f.picture and f.picture.shows) then S.Picture(f) end
    beside(rec)
    for event in pairs(EVENTS) do pcall(rec.ev.RegisterUnitEvent, rec.ev, event, unit) end
    for event in pairs(ALL) do rec.ev:RegisterEvent(event) end
    f:Show()
    if O.CastNow(unit) then cast(rec) end
    O.Told(plate, unit)
end
-- The threat line and the points go where they belong now.
function O.Told(plate, unit)
    if plate.FlowThreatBar then B.Off(plate.FlowThreatBar) end
    ns.plateThreat.Soon()
    if ns.rotation.Yes(UnitIsUnit(unit, "target"), false) then ns.plateCombo.Again() end
end

local function safely(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then O.Failed(err) end
end
-- One look at what's still see-through, for all of them (after a new plate, and with each look at the threat).
function O.Check() for _, rec in pairs(mine) do O.Keep(rec) end end
local function check() safely(O.Check) end
ns.perf.SetOnUpdate(later, function() safely(O.TellWaiting, GetTime()) end, O.EVERY)
-- Your level went up: every level has another colour. (The game says the new one a moment after the event.)
local function squares() for _, rec in pairs(mine) do square(rec) end end
ns:On("PLAYER_LEVEL_UP", function() if next(mine) then ns.perf.Later(1, function() safely(squares) end) end end)
function O.Look(plate) local rec = mine[plate]; if rec then O.Keep(rec) end end      -- (PlateThreatBar.lua, with its look at this one)

ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    units[unit] = true
    if not O.On() then return end
    safely(O.Take, unit)
    ns.perf.Soon("nameplates still see-through", check)
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
    units[unit] = nil
    local rec = by[unit]
    if rec then safely(O.Give, rec.plate) end
end)

-- On or off for every nameplate on the screen, at once.
function O.All()
    for plate in pairs(mine) do safely(O.Give, plate) end
    if O.On() then for unit in pairs(units) do safely(O.Take, unit) end end
    ns.plateThreat.Soon()
    ns.plateCombo.Again()
end
function O.Set(on)
    ns.db.plateOwn.on = on and true or false
    if on then O.broken = nil end
    O.All()
    for _, fn in ipairs(S.heard) do fn() end
end

-------------------------------------------------------------------------------
-- Settings, /flow plates, diagnostics
-------------------------------------------------------------------------------
O.TIP = "Each enemy as a few thin lines on its nameplate: name, health, threat, and your combo points on your target, with your target's health and threat in numbers. While it casts, the spell's name takes the place of its own, with the seconds left. "
    .. "The square at its left has its level, in the game's colours for how hard it is for you, a dragon for an elite and a star for a rare one; a raid mark fills it. Your debuffs and quest marks stay. Players and friends keep the game's nameplates. With another nameplate add-on they stay off until you tick this.\nOff, the game's are back at once, with Flow's threat bar and combo points on them."
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = O.LABEL, editMode = true,
        note = "(off: the game's own)",
        tip = O.TIP .. "\nSizes and looks to try: /flow threat sample.",
        get = function() return O.Chosen() end,
        set = function(on) O.Set(on) end,
    })
    -- (26.53.101) Numbers: none, my target, all enemies: one row.
    ns:Register("settingsSection", "plateNumbers", { group = "screen", topic = "combat.plates", title = "Numbers on Flow's nameplates", build = function()
        local rows = {}
        for _, d in ipairs(S.NUMBERS) do
            rows[#rows + 1] = ns.menu.Radio("platenumbers", "Numbers", d.label, function() return S.Numbers() == d.key end,
                function() S.Choose("numbers", d.key) end, d.tip)
        end
        return rows
    end })
end

function O.Lines()
    local n, st = 0, O.stats
    for _ in pairs(mine) do n = n + 1 end
    local out = { string.format("Flow's own nameplates: %s; sizes %s, combo points as %s, numbers: %s; %d on screen now, %d drawn this session", O.Chosen() and (O.broken and "on, but off until a reload" or cfg().on and "on, chosen" or "on, as Flow comes") or cfg().on == nil and "off, because of " .. tostring(O.Other()) or "off, chosen",
        S.Size().label, S.Look(), S.Numbers(), n, st.drawn) }
    if O.broken then out[#out + 1] = "  why: " .. O.broken end
    local left = {}
    for why, k in pairs(st.left) do left[#left + 1] = why .. " " .. k end
    table.sort(left)
    out[#out + 1] = "  left to the game: " .. (#left > 0 and table.concat(left, ", ") or "none yet")
    out[#out + 1] = string.format("  the game showed a part again before Flow looked: its name %d time(s), others %d", st.nameBack, st.back)
    out[#out + 1] = string.format("  casts: %d, their times hidden %d, no seconds shown %d; hidden shares written as text: %d%s", st.casts, st.castsHidden, st.noSecs, S.wrote,
        S.refused and ("; the game refused one: " .. S.refused) or "")
    out[#out + 1] = string.format("  raid marks: %d, which one hidden %d, left to the game %d; enemies' own buffs moved beside the square %d%s", st.marks, st.marksHidden, st.marksLeft, st.beside,
        st.besideWhy and ("; not any more: " .. st.besideWhy) or "")
    for _, l in ipairs(Q.Lines()) do out[#out + 1] = l end
    out[#out + 1] = string.format("  a plate is %.0f wide; one unit is %.2f pixels here", wide(), S.PerUnit(A.Safe(UIParent:GetEffectiveScale()), GetPhysicalScreenSize and select(2, GetPhysicalScreenSize()) or nil))
    return out
end
ns.commands.plates = function(arg)
    arg = (arg or ""):lower()
    if arg == "sample" then ns.plateThreat.sample.Toggle() return end
    local which = arg:match("^numbers%s+(%a+)$")
    if which then
        S.Choose("numbers", which == "target" and "mine" or which)
        ns:Print("Numbers on Flow's nameplates: " .. S.Of(S.NUMBERS, S.Numbers()).label)
        return
    end
    if arg == "on" or arg == "off" then
        O.Set(arg == "on")
        ns:Print("Flow's own nameplates: " .. arg .. (arg == "on" and " (/flow plates off brings the game's back)" or " (the game's are back; /flow plates on for Flow's)"))
        return
    end
    for i, l in ipairs(O.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow plates on|off   /flow plates sample (sizes and looks to try)   /flow plates numbers none, target or all")
end
