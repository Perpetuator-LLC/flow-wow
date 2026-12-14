-------------------------------------------------------------------------------
-- Flow - UnitFrames.lua
-- "Flow Unit Frames": your player, target, target's target, pet and party as
-- plain frames of Flow's own, in place of the game's. Off until switched on
-- (Flow Settings, On your screen, or /flow frames on).
--
-- Each frame is one click-to-target button (the game's secure unit button, so
-- left-click targets and right-click opens the unit's menu, in a fight too):
--   - a health bar coloured by class (players) or by how the unit feels about
--     you (everything else), with the name and the health as text on it;
--   - a thin power bar under it;
--   - a cast bar for you and your target (when the game tells it);
--   - the target's buffs above and debuffs below, and the party's debuffs at
--     the right, yours first.
-- Dead, ghost and offline say so. A party member out of range fades.
--
-- Written fresh, copied from no other add-on. Look only: nothing here casts or
-- changes the game; the frames only read health, power, auras and casts.
--
-- Secure frames can't be made, moved, resized or shown by add-on code in a
-- fight: all of that waits for the fight to end (UF.pending). The game's own
-- frames are made invisible and unclickable (not hidden, not taken apart), so
-- nothing of theirs is touched that a fight could block.
--
-- /flow frames: on | off | lock | unlock | reset | scale <0.5-2> |
--   text <both|percent|current|none> | stock on|off
-------------------------------------------------------------------------------

local _, ns = ...
local UF = {}
ns.unitFrames = UF

UF.UNITS = { "player", "target", "targettarget", "pet", "party1", "party2", "party3", "party4" }
UF.SIZE = { player = { 200, 44 }, target = { 200, 44 }, targettarget = { 110, 26 }, pet = { 110, 26 }, party = { 150, 34 } }
UF.POWER_H = 6          -- the power bar's height
UF.CAST_H = 10          -- the cast bar's height
UF.MAX_AURAS = 8        -- icons in a row
UF.ICON = 16            -- an aura icon's size
UF.EVERY = 0.1          -- seconds between reads of the cast bars and the range
UF.TEXT_MODES = { "both", "percent", "current", "none" }
-- The game's own frames that these stand in for. Not every client has every one.
UF.STOCK = { "PlayerFrame", "TargetFrame", "TargetFrameToT", "PetFrame",
    "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4" }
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
UF.POWER_COLORS = {
    [0] = { 0.2, 0.4, 1 }, [1] = { 0.9, 0.15, 0.15 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 0.9, 0.2 },
    [4] = { 0.9, 0.9, 0.9 }, [6] = { 0, 0.8, 0.9 },
}
UF.DEBUFF_COLORS = {
    Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
}

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
-- The game may hide a number in a fight: ns.api.Safe gives nil for one it hides.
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
-- The game's frames stay out of the way while these are on, unless asked to stay.
function UF.StockHidden() return not (ns.db and ns.db.screen and ns.db.screen.unitFrameStock == false) end
function UF.Locked() return not (ns.db and ns.db.screen and ns.db.screen.unitFrameLocked == false) end
function UF.TextMode()
    local v = ns.db and ns.db.screen and ns.db.screen.unitFrameText
    for _, m in ipairs(UF.TEXT_MODES) do if v == m then return v end end
    return "both"
end
function UF.Scale()
    local v = ns.db and ns.db.screen and ns.db.screen.unitFrameScale
    return ns.ClampScale and ns.ClampScale(v) or 1
end

-- 1234 -> "1.2k", 25000 -> "25k", 1500000 -> "1.5m"; nil for a number the game hides.
function UF.Short(n)
    if not finite(n) then return nil end
    n = math.floor(n + 0.5)
    if n >= 1000000 then return string.format("%.1fm", n / 1000000) end
    if n >= 10000 then return string.format("%.0fk", n / 1000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(n)
end

-- How full: 0 to 1, or nil when either number isn't readable.
function UF.Frac(cur, max)
    if not finite(cur) or not finite(max) or max <= 0 then return nil end
    return math.max(0, math.min(1, cur / max))
end

-- "Offline", "Ghost", "Dead" or nil.
function UF.StateText(dead, ghost, offline)
    if offline then return "Offline" end
    if ghost then return "Ghost" end
    if dead then return "Dead" end
    return nil
end

-- The words on the bar: the state if there is one, else per mode "1.2k / 3.4k", "36%", "1.2k" or nothing.
function UF.HealthText(cur, max, mode, state)
    if state then return state end
    if mode == "none" then return nil end
    local f = UF.Frac(cur, max)
    if not f then return nil end
    if mode == "percent" then return string.format("%d%%", math.floor(f * 100 + 0.5)) end
    if mode == "current" then return UF.Short(cur) end
    return UF.Short(cur) .. " / " .. UF.Short(max)
end

-- The unit's name, with its level in front when it has one ("35 Zen-Tao"; -1, a skull, is "??").
function UF.NameLine(name, level)
    if type(name) ~= "string" or name == "" then return "" end
    if finite(level) then
        if level < 0 then return "?? " .. name end
        if level > 0 then return level .. " " .. name end
    end
    return name
end

-- How the unit feels about you (the game's reaction, 1 hostile to 8 exalted) -> r, g, b.
function UF.ReactionColor(reaction)
    if not finite(reaction) then return 0.7, 0.7, 0.7 end
    if reaction <= 2 then return 0.85, 0.2, 0.2 end
    if reaction == 3 then return 0.95, 0.55, 0.15 end
    if reaction == 4 then return 0.95, 0.85, 0.25 end
    return 0.3, 0.8, 0.3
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
function UF.Place(unit, saved)
    if type(saved) == "table" and type(saved[1]) == "string" and type(saved[2]) == "string"
        and finite(saved[3]) and finite(saved[4]) then
        return { saved[1], saved[2], saved[3], saved[4] }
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
-- Every aura of one kind on a unit (filter "HELPFUL" or "HARMFUL"). Empty when the game won't say.
local function readAuras(unit, filter)
    local out = {}
    for i = 1, 40 do
        local name, icon, count, kind, duration, expires, caster
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not ok or not a then break end
            name, icon, count = safe(a.name), safe(a.icon), safe(a.applications)
            kind, duration, expires, caster = safe(a.dispelName), safe(a.duration), safe(a.expirationTime), safe(a.sourceUnit)
        elseif UnitAura then
            local n, ic, c, k, d, e, src = UnitAura(unit, i, filter)
            if not n then break end
            name, icon, count, kind, duration, expires, caster = n, ic, c, k, d, e, src
        else
            break
        end
        if icon then
            out[#out + 1] = { name = name, icon = icon, count = finite(count) and count or 0, kind = kind,
                duration = finite(duration) and duration or 0, expires = finite(expires) and expires or 0,
                mine = caster == "player" or caster == "pet" }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The frames
-------------------------------------------------------------------------------
local frames = {}        -- unit -> its button
local movers = {}        -- unit -> the drag overlay shown while unlocked
local built = false
local ticker
UF.pending = false       -- something waits for the fight to end

local BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local BAR_BG = { 0, 0, 0, 0.55 }

local function newBar(parent)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(BAR)
    b:SetMinMaxValues(0, 1)
    b:SetValue(1)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    bg:SetColorTexture(BAR_BG[1], BAR_BG[2], BAR_BG[3], BAR_BG[4])
    return b
end

local function newText(parent, font, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetJustifyH(justify or "LEFT")
    t:SetWordWrap(false)
    t:SetShadowOffset(1, -1)
    t:SetShadowColor(0, 0, 0, 1)
    return t
end

local function newIcon(parent)
    local b = CreateFrame("Frame", nil, parent)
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
    end
    b:Hide()
    return b
end

-- A row of aura icons that grows from `where` of the frame: "top" and "bottom" run to the right, "right" too.
local function newRow(f, where, below)
    local row = { icons = {}, where = where }
    for i = 1, UF.MAX_AURAS do
        local ic = newIcon(f)
        if i == 1 then
            if where == "top" then ic:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2)
            elseif where == "bottom" then ic:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2 - below)
            else ic:SetPoint("LEFT", f, "RIGHT", 4, 0) end
        else
            ic:SetPoint("LEFT", row.icons[i - 1], "RIGHT", 1, 0)
        end
        row.icons[i] = ic
    end
    return row
end

local function colorFor(unit)
    local isPlayer = safe(UnitIsPlayer and UnitIsPlayer(unit)) == true
    local class
    if isPlayer and UnitClass then local _, token = UnitClass(unit); class = safe(token) end
    local reaction = UnitReaction and safe(UnitReaction(unit, "player")) or nil
    return UF.NameColor(isPlayer, class, reaction)
end

-- Fill a bar from two numbers. One the game hides in a fight is handed to the bar as it is
-- (a bar may take it; Flow never tests it), and then there is no text. Returns the readable numbers.
local function fillBar(bar, rawCur, rawMax)
    local cur, max = safe(rawCur), safe(rawMax)
    if finite(cur) and finite(max) and max > 0 then
        bar:SetMinMaxValues(0, max)
        bar:SetValue(cur)
    else
        pcall(function() bar:SetMinMaxValues(0, rawMax); bar:SetValue(rawCur) end)
    end
    return cur, max
end

local function updateHealth(f)
    local unit = f.unit
    local bar = f.health
    local exists = UnitExists(unit)
    local cur, max = fillBar(bar, UnitHealth(unit), UnitHealthMax(unit))
    if not exists then
        bar:SetMinMaxValues(0, 1); bar:SetValue(1)
        bar:SetStatusBarColor(0.4, 0.4, 0.45)
        f.name:SetText(unit)
        f.hpText:SetText("")
        return
    end
    local r, g, b = colorFor(unit)
    bar:SetStatusBarColor(r, g, b)
    local level = UnitLevel and safe(UnitLevel(unit)) or nil
    f.name:SetText(UF.NameLine(safe(UnitName(unit)), (f.showLevel and level) or nil))
    local dead = safe(UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)) == true
    local ghost = safe(UnitIsGhost and UnitIsGhost(unit)) == true
    local offline = safe(UnitIsConnected and UnitIsConnected(unit)) == false
    local mode = f.compact and (UF.TextMode() == "none" and "none" or "percent") or UF.TextMode()
    f.hpText:SetText(UF.HealthText(cur, max, mode, UF.StateText(dead, ghost, offline)) or "")
end

local function updatePower(f)
    local unit = f.unit
    local bar = f.power
    local ptype = UnitPowerType and safe((UnitPowerType(unit))) or 0
    fillBar(bar, UnitPower(unit), UnitPowerMax(unit))
    bar:SetStatusBarColor(UF.PowerColor(ptype))
end

local function updateRaidIcon(f)
    local idx = GetRaidTargetIndex and safe(GetRaidTargetIndex(f.unit))
    if finite(idx) and idx > 0 and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(f.raid, idx)
        f.raid:Show()
    else
        f.raid:Hide()
    end
end

local function drawRow(row, list)
    if not row then return end
    local picked = UF.PickAuras(list, UF.MAX_AURAS)
    for i, ic in ipairs(row.icons) do
        local a = picked[i]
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
    end
end

local function updateAuras(f)
    if not f.auras then return end
    if not UnitExists(f.unit) then
        drawRow(f.auras.helpful, {}); drawRow(f.auras.harmful, {})
        return
    end
    if f.auras.helpful then drawRow(f.auras.helpful, readAuras(f.unit, "HELPFUL")) end
    if f.auras.harmful then drawRow(f.auras.harmful, readAuras(f.unit, "HARMFUL")) end
end

local function updateCast(f)
    local cb = f.cast
    if not cb then return end
    local unit = f.unit
    local name, startMs, endMs, channel
    if UnitCastingInfo then
        local n, _, _, s, e = UnitCastingInfo(unit)
        name, startMs, endMs = safe(n), safe(s), safe(e)
    end
    if not name and UnitChannelInfo then
        local n, _, _, s, e = UnitChannelInfo(unit)
        name, startMs, endMs, channel = safe(n), safe(s), safe(e), true
    end
    if type(name) == "string" and finite(startMs) and finite(endMs) and endMs > startMs then
        local total = endMs - startMs
        local gone = math.max(0, math.min(total, GetTime() * 1000 - startMs))
        cb:SetMinMaxValues(0, total)
        cb:SetValue(channel and (total - gone) or gone)
        cb.text:SetText(name)
        cb:Show()
    else
        cb:Hide()
    end
end

local function updateRange(f)
    if not f.party then return end
    local inRange, checked
    if UnitInRange and UnitExists(f.unit) then inRange, checked = UnitInRange(f.unit) end
    f:SetAlpha((safe(inRange) == false and safe(checked) ~= false) and 0.5 or 1)
end

local function updateAll(f)
    if not f then return end
    updateHealth(f); updatePower(f); updateRaidIcon(f); updateAuras(f); updateCast(f); updateRange(f)
end

local function tick(_, dt)
    ticker = (ticker or 0) + dt
    if ticker < UF.EVERY then return end
    ticker = 0
    for _, f in pairs(frames) do
        if f:IsShown() then updateCast(f); updateRange(f) end
    end
end

local function build(unit)
    local key = UF.SizeKey(unit)
    local size = UF.SIZE[key]
    local w, h = size[1], size[2]
    local f = CreateFrame("Button", "FlowUnitFrame_" .. unit, UIParent, "SecureUnitButtonTemplate")
    f.unit = unit
    f.party = key == "party"
    f.compact = key == "targettarget" or key == "pet"
    f.showLevel = unit ~= "player" and unit ~= "pet"
    f:SetSize(w, h)
    f:SetFrameStrata("LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetAttribute("unit", unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")

    local edge = f:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0, 0, 0, 0.9)

    f.health = newBar(f)
    f.health:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.health:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, UF.POWER_H + 1)
    f.power = newBar(f)
    f.power:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    f.power:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.power:SetHeight(UF.POWER_H)

    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 5)
    f.hpText = newText(top, nil, "RIGHT")
    f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -4, 0)
    f.name = newText(top, nil, "LEFT")
    f.name:SetPoint("LEFT", f.health, "LEFT", 4, 0)
    f.name:SetPoint("RIGHT", f.hpText, "LEFT", -2, 0)
    f.raid = top:CreateTexture(nil, "OVERLAY")
    f.raid:SetSize(16, 16)
    f.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    f.raid:SetPoint("CENTER", f, "TOP", 0, 2)
    f.raid:Hide()

    if UF.CASTERS[unit] then
        local cb = newBar(f)
        cb:SetStatusBarColor(1, 0.75, 0.2)
        cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
        cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -2)
        cb:SetHeight(UF.CAST_H)
        cb.text = newText(cb, "GameFontHighlightSmall", "LEFT")
        cb.text:SetPoint("LEFT", 3, 0)
        cb:Hide()
        f.cast = cb
    end

    local rows = UF.AURAS[unit]
    if rows then
        f.auras = {}
        local below = f.cast and (UF.CAST_H + 2) or 0
        if rows.helpful then f.auras.helpful = newRow(f, rows.helpful, below) end
        if rows.harmful then
            f.auras.harmful = newRow(f, rows.harmful, below)
            f.auras.harmful.harmful = true
        end
    end

    f:SetScript("OnEnter", function(self)
        if not UnitExists(self.unit) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetUnit, GameTooltip, self.unit)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnShow", function(self) updateAll(self) end)
    f:Hide()
    return f
end

-- The overlay that is dragged while the frames are unlocked.
local function buildMover(unit, f)
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetAllPoints(f)
    m:SetFrameStrata("DIALOG")
    m:EnableMouse(true)
    m:RegisterForDrag("LeftButton")
    local t = m:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints(m)
    t:SetColorTexture(0.2, 0.8, 0.3, 0.35)
    local label = newText(m, "GameFontNormalSmall", "CENTER")
    label:SetPoint("CENTER")
    label:SetText(unit)
    m:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        f:StartMoving()
    end)
    m:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local p, _, rp, x, y = f:GetPoint(1)
        if p then
            db().unitFramePlaces = type(db().unitFramePlaces) == "table" and db().unitFramePlaces or {}
            db().unitFramePlaces[unit] = { p, rp or p, x, y }
        end
    end)
    m:Hide()
    return m
end

local function place(unit, f)
    local p = UF.Place(unit, db().unitFramePlaces and db().unitFramePlaces[unit])
    if not p then return end
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- The game's own frames: invisible and not clickable while these stand in for them (and back).
local function stock(hide)
    for _, name in ipairs(UF.STOCK) do
        local g = _G[name]
        if g and g.SetAlpha then
            g:SetAlpha(hide and 0 or 1)
            if g.EnableMouse then g:EnableMouse(not hide) end
        end
    end
end

-- Everything that follows the switches: made on first use, placed, shown or put away. Waits out a fight.
function UF.Apply()
    if InCombatLockdown and InCombatLockdown() then UF.pending = true; return end
    UF.pending = false
    if not ns.db then return end
    local on = UF.Enabled()
    if on and not built then
        for _, unit in ipairs(UF.UNITS) do
            frames[unit] = build(unit)
            movers[unit] = buildMover(unit, frames[unit])
        end
        built = true
    end
    if built then
        local scale, unlocked = UF.Scale(), not UF.Locked()
        for _, unit in ipairs(UF.UNITS) do
            local f = frames[unit]
            if on then
                f:SetScale(scale)
                place(unit, f)
                if unlocked then
                    -- Unlocked: every frame stands, party or not, so each can be put where it goes.
                    UnregisterUnitWatch(f)
                    f:Show()
                else
                    RegisterUnitWatch(f)
                end
                updateAll(f)
                movers[unit]:SetShown(unlocked)
            else
                UnregisterUnitWatch(f)
                f:Hide()
                movers[unit]:Hide()
            end
        end
        if on then
            if not UF.watch then UF.watch = CreateFrame("Frame") end
            ns.perf.SetOnUpdate(UF.watch, tick)
        elseif UF.watch then
            ns.perf.SetOnUpdate(UF.watch, nil)
        end
    end
    stock(on and UF.StockHidden())
end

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
for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
    "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_AURA",
    "UNIT_CONNECTION", "UNIT_FLAGS" }) do
    ns:On(ev, function(unit)
        if type(unit) == "string" then refreshUnit(unit) end
    end)
end
ns:On("UNIT_TARGET", function(unit)
    if unit == "target" then refreshUnit("targettarget") end
end)
ns:On("PLAYER_TARGET_CHANGED", function()
    refreshUnit("target"); refreshUnit("targettarget")
end)
ns:On("UNIT_PET", function() refreshUnit("pet") end)
ns:On("GROUP_ROSTER_UPDATE", refreshAll)
ns:On("RAID_TARGET_UPDATE", refreshAll)
ns:On("PLAYER_ENTERING_WORLD", function() UF.Apply() end)
ns:On("PLAYER_REGEN_ENABLED", function() if UF.pending then UF.Apply() end end)

-------------------------------------------------------------------------------
-- /flow frames and Flow Settings
-------------------------------------------------------------------------------
ns.commands.frames = function(arg)
    arg = (arg or ""):lower()
    local word, rest = arg:match("^(%S*)%s*(.-)%s*$")
    local d = db()
    local say
    if word == "on" or word == "off" then
        d.unitFrames = (word == "on")
        say = "unit frames " .. word
    elseif word == "lock" or word == "unlock" then
        d.unitFrameLocked = (word == "lock")
        say = word == "lock" and "unit frames locked" or "unit frames unlocked: drag the green squares, then /flow frames lock"
    elseif word == "reset" then
        d.unitFramePlaces = nil
        say = "unit frames back in their first places"
    elseif word == "scale" then
        local n = tonumber(rest)
        if n then d.unitFrameScale = ns.ClampScale(n); say = "unit frames at " .. UF.Scale() .. "x" end
    elseif word == "text" then
        for _, m in ipairs(UF.TEXT_MODES) do
            if rest == m then d.unitFrameText = m; say = "unit frame text: " .. m end
        end
    elseif word == "stock" and (rest == "on" or rest == "off") then
        d.unitFrameStock = (rest == "off")   -- "stock off": the game's own frames stay showing
        say = rest == "on" and "the game's own frames stay hidden" or "the game's own frames stay showing"
    end
    if not say then
        ns:Print("unit frames are " .. (UF.Enabled() and "on" or "off") .. ". /flow frames on | off | lock | unlock | reset | scale <0.5-2> | text <both|percent|current|none> | stock on|off")
        return
    end
    UF.Apply()
    refreshAll()
    if UF.pending then say = say .. " (when the fight is over)" end
    ns:Print(say)
end

if ns.settings and ns.settings.AddCheck then
    local SYN = { "unit", "frames", "player", "target", "party", "pet", "health", "mana", "shadowed", "suf", "portrait" }
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Unit frames", synonyms = SYN,
        tip = "Flow's own frames for you, your target, its target, your pet and your party, in place of the game's: a bar for health and one for power, a cast bar, the target's buffs and debuffs. Off until you switch it on. /flow frames for more.",
        get = function() return UF.Enabled() end,
        set = function(on) db().unitFrames = on and true or false; UF.Apply() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Unit frames: move them", synonyms = SYN,
        tip = "Unlocked, every frame shows as a green square you can drag. Lock them again when they're where you want them.",
        get = function() return not UF.Locked() end,
        set = function(on) db().unitFrameLocked = not on; UF.Apply() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Unit frames: hide the game's own", synonyms = SYN,
        tip = "While Flow's unit frames are on, the game's player, target and party frames are made invisible. Untick to see both.",
        get = function() return UF.StockHidden() end,
        set = function(on) db().unitFrameStock = on and true or false; UF.Apply() end,
    })
end
