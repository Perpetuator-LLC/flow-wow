-- Your combo points on your target's nameplate.
--
-- "Show combo points on the nameplates, or if there's already a native
-- option built into WoW that exposes that, make it one of the default Flow
-- options and turn it on for me." (0.35.333)
--
-- Newer versions of the game have their own setting for it (the class
-- resource shown on the target's nameplate, "nameplateResourceOnTarget").
-- Whether WoW: Forever has it, and whether it draws combo points there, isn't
-- known: /flow combo (and the diagnostics) say what the game answers. So Flow
-- draws its own, which needs nothing from the game but the nameplate and the
-- count, both of which Flow already reads.
--
-- (26.53.87) How it looks: a small round dot for each point you can hold, in a row under the threat bar (under the
-- health bar where there's none), dark until you have it, then in the game's own combo point colour
-- (PowerBarColor.COMBO_POINTS). All you have turn green when a finisher is ready. (From 0.35.334 it was a bar in five
-- sections, as wide as the health bar and as high: with the threat bar over it a plate stood twice as tall.)
--
-- "Ready" is Flow's own advice, not a count of its own (PC.Ready): one of the finishers in your rotation's list for
-- this kind of fight has its rule met (Ferocious Bite at 4 points, Rip at 4 when it isn't on) and could be cast this
-- moment: known, enough energy, no cooldown. Range isn't asked. A class whose rotation Flow doesn't use never gets green.
--
-- Only for a class that uses them now (a rogue; a druid in Cat Form), with an enemy targeted whose nameplate is on
-- screen. It's on from the start. Off: Flow Settings (On your screen), /flow combo off.

local _, ns = ...
local A = ns.api
local PC = {}
ns.plateCombo = PC

PC.HEIGHT, PC.GAP = 5, 4              -- a dot, and the space between two
PC.DROP = 1                           -- the gap under the bar above them
PC.WIDTH = 110                        -- a nameplate's width, when its health bar can't be found (the threat bar)
PC.TICK = 0.2                         -- seconds between looks while it shows (the game's events come first)
PC.READY_SECS = 0.15
PC.DOT = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- (a plain round one)
PC.EMPTY, PC.GREEN = { 0.22, 0.21, 0.16 }, { 0.25, 0.95, 0.30 }
PC.COLOR = { 1.00, 0.96, 0.41 }       -- the game's combo point colour, where its own table doesn't say

ns:OnLoad(function(saved) saved.plateCombo = saved.plateCombo or {} end)
local function cfg() return ns.db.plateCombo or {} end
function PC.On() return cfg().off ~= true end

-- Pure: does this class use combo points right now?
function PC.Uses(class, form)
    if class == "ROGUE" then return true end
    return class == "DRUID" and form == "Cat Form"
end

-- Pure: show them? on: the setting; hostile: an enemy is targeted.
function PC.Wanted(on, class, form, hostile)
    return (on and hostile and PC.Uses(class, form)) and true or false
end

-- Pure: how many dots are filled. -> points (0..max), max
function PC.Fill(points, max)
    max = math.max(1, math.min(tonumber(max) or 5, 10))
    return math.max(0, math.min(tonumber(points) or 0, max)), max
end

-- Pure: a filled dot's colour: the game's own for combo points, else Flow's copy of it.
--   colors: the game's PowerBarColor table (or nil)
function PC.BarColor(colors)
    local c = type(colors) == "table" and (colors.COMBO_POINTS or colors[4]) or nil
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
    return PC.COLOR[1], PC.COLOR[2], PC.COLOR[3]
end

-- Pure: what the bar hangs under: the nameplate's power bar when it shows
-- one, else its health bar, else the nameplate itself.
--   uf: the nameplate's unit frame (or nil); shown(frame) -> is it showing
--   -> frame, "cast" | "power" | "health" | "plate"
PC.CAST_BARS = { "castBar", "CastBar", "castingBar", "CastingBar", "CastingBarFrame" }
PC.POWER_BARS = { "powerBar", "PowerBar", "manabar", "ManaBar" }
function PC.Under(plate, uf, shown)
    if type(uf) == "table" then
        -- While it casts, its cast bar comes out under the health bar, right
        -- where the points sit (0.35.417: "the combo points on nameplates cover
        -- the casting bar"). Then the points hang under the cast bar, and go
        -- back up when the cast is over.
        for _, key in ipairs(PC.CAST_BARS) do
            local c = uf[key]
            if c and shown(c) then return c, "cast" end
        end
    end
    return PC.UnderBars(plate, uf, shown)
end
-- Pure: the same, its cast bar aside.
function PC.UnderBars(plate, uf, shown)
    if type(uf) == "table" then
        for _, key in ipairs(PC.POWER_BARS) do
            local p = uf[key]
            if p and shown(p) then return p, "power" end
        end
        local h = uf.healthBar or uf.HealthBar
            or (type(uf.HealthBarsContainer) == "table" and (uf.HealthBarsContainer.healthBar or uf.HealthBarsContainer))
        if h and shown(h) then return h, "health" end
    end
    return plate, "plate"
end

-- Pure: is a finisher ready? list: the rotation's rules; points: yours; finisher(spell); can(rule) -> its rule is met
-- and it could be cast now.
function PC.ReadyOf(list, points, finisher, can)
    if (tonumber(points) or 0) < 1 then return false end
    for _, rule in ipairs(list or {}) do
        if finisher(rule.spell) and can(rule) then return true end
    end
    return false
end
local isFin = {}      -- (a spell's kind doesn't change: asked once)
local function finisher(spell)
    local v = isFin[spell]
    if v == nil then v = ns.fightKinds.Of(spell) == "finisher"; isFin[spell] = v end
    return v
end
local ruleCtx
local function can(rule)
    local E = ns.rotation
    if not E:Knows(rule.spell) then return false end
    if rule.when then
        local ok, met = pcall(rule.when, ruleCtx)
        if not (ok and met) then return false end
    end
    return E:Ready(rule.spell)
end
-- Now, by what the rotation last looked at (only read).
function PC.Ready(points)
    local E = ns.rotation
    local def = E and E:Definition()
    ruleCtx = E and E.lastCtx
    if not (def and ruleCtx and ns.fightKinds) then return false end
    return PC.ReadyOf((def.priorities and def.priorities[ruleCtx.fightType]) or def.priority, points, finisher, can)
end

local function maxPoints()
    local n
    if UnitPowerMax and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        local ok, v = pcall(UnitPowerMax, "player", Enum.PowerType.ComboPoints)
        n = ok and A.Safe(v) or nil
    end
    n = tonumber(n)
    return (n and n > 0) and n or 5
end

local function hostileTarget()
    local Yes = ns.rotation and ns.rotation.Yes
    if not Yes then return false end
    return Yes(UnitExists("target"), false) and Yes(UnitCanAttack("player", "target"), false) and not Yes(UnitIsDead("target"), false)
end

PC.Hostile = hostileTarget
-- How many you have now. (The nameplates and the unit frames ask: Frames/Extra.lua.) -> points, how many there can be, is a finisher ready
-- (The game says every bit of energy: the rules are asked at a new point, else at most every PC.READY_SECS.)
function PC.Now()
    local points, max = PC.Fill(A.ComboPoints(), maxPoints())
    local now = GetTime()
    if points ~= PC.readyFor or not PC.readyAt or now - PC.readyAt >= PC.READY_SECS or now < PC.readyAt then
        PC.readyFor, PC.readyAt, PC.readyNow = points, now, PC.Ready(points)
        if PC.readyNow then PC.readySeen = (PC.readySeen or 0) + 1 end
    end
    return points, max, PC.readyNow
end

-- A row of dots; the threat bar's samples have one too. parent: what it's on.
function PC.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(PC.HEIGHT, PC.HEIGHT)
    f.dots = {}
    f:Hide()
    return f
end
local function round(f, layer, size, k)
    local t = f:CreateTexture(nil, layer)
    t:SetTexture(PC.DOT)
    t:SetSize(size, size)
    t:SetPoint("CENTER", f, "LEFT", PC.HEIGHT / 2 + (k - 1) * (PC.HEIGHT + PC.GAP), 0)
    return t
end
-- points of max, green when a finisher is ready.
function PC.Draw(f, points, max, ready)
    if f.points == points and f.max == max and f.ready == ready then return end
    if f.max ~= max then
        f:SetWidth(max * PC.HEIGHT + (max - 1) * PC.GAP)
        for k = 1, math.max(#f.dots, max) do
            local d = f.dots[k]
            if not d then
                d = { rim = round(f, "BACKGROUND", PC.HEIGHT + 2, k), fill = round(f, "ARTWORK", PC.HEIGHT, k) }
                d.rim:SetVertexColor(0, 0, 0, 0.9)
                f.dots[k] = d
            end
            d.rim:SetShown(k <= max); d.fill:SetShown(k <= max)
        end
    end
    f.points, f.max, f.ready = points, max, ready
    local r, g, b = PC.BarColor(_G.PowerBarColor)
    if ready then r, g, b = PC.GREEN[1], PC.GREEN[2], PC.GREEN[3] end
    for k = 1, max do
        local t = f.dots[k].fill
        if k <= points then t:SetVertexColor(r, g, b) else t:SetVertexColor(PC.EMPTY[1], PC.EMPTY[2], PC.EMPTY[3]) end
    end
end

local bar

local ticker
-------------------------------------------------------------------------------
-- While your target casts (0.35.507). "The combo points on the nameplates
-- overlap the casting bar, can we have it move below it when they are
-- casting?" 0.35.417 did that by finding the nameplate's cast bar by name,
-- and on this game it still overlapped: the name isn't one of those. Now,
-- while the game says your target is casting:
--   * any other bar the nameplate shows besides the one the points hang
--     under is taken for the cast bar, and the points hang under it;
--   * failing that, the points step down by a cast bar's height.
-- What was found is kept for the diagnostics (/flow combo), so the cast
-- bar's real name can be added to PC.CAST_BARS.
-------------------------------------------------------------------------------
PC.CAST_DROP = 13   -- a cast bar's height and its gap, when the bar itself isn't found
-- Is your target casting or channelling? Told from how much the game hands
-- back, never from the values (it may hide them).
-- unit: another one (Flow's threat bars ask for every nameplate, 26.52.88); nil: your target.
function PC.Casting(unit)
    unit = unit or "target"
    if UnitCastingInfo and select("#", pcall(UnitCastingInfo, unit)) > 3 then return true end
    return (UnitChannelInfo and select("#", pcall(UnitChannelInfo, unit)) > 3) and true or false
end
-- Pure: another bar the nameplate shows, besides `under`. kids: its unit
-- frame's children; isBar(frame) -> it's a status bar; shown(frame).
function PC.OtherBar(kids, under, isBar, shown)
    for _, k in ipairs(kids or {}) do
        if k ~= under and isBar(k) and shown(k) then return k end
    end
    return nil
end
-- Pure: the cast bar inside a nameplate's cast bar container: one of its
-- named bars that's showing, else the container itself when it shows and has
-- a height. shown(frame); heightOf(frame) -> number.
PC.CONTAINER_BARS = { "castBar", "CastBar", "castingBar", "CastingBar" }
function PC.InContainer(box, shown, heightOf)
    if type(box) ~= "table" then return nil end
    for _, key in ipairs(PC.CONTAINER_BARS) do
        local c = box[key]
        if type(c) == "table" and shown(c) then return c end
    end
    if shown(box) and (heightOf(box) or 0) > 1 then return box end
    return nil
end
-- Pure: how much further down the points sit: a cast bar's height while it
-- casts and no cast bar was found to hang under.
function PC.ExtraDrop(what, casting)
    return (casting and what ~= "cast") and PC.CAST_DROP or 0
end

-- (0.35.627) "It's only enough to see the spell casting bar, not the title of the spell. And that's really
-- important to know if I want to interrupt ... just move it below the text and we're rocking." The cast
-- bar's spell name sits under the cast bar: the points go under that too. Its height is read from the
-- name when the game lets Flow (else PC.CAST_TEXT), and kept for the diagnostics.
PC.CAST_TEXT = 12   -- the spell name's line under a cast bar, and a little air
PC.TEXT_KEYS = { "Text", "text", "Name", "name", "SpellName", "spellName" }
-- Pure: the spell name's line on a cast bar (or in its container): a shown font string.
--   isText(region) -> it's a font string; shown(region)
function PC.CastText(castBar, isText, shown)
    for _, holder in ipairs({ castBar, type(castBar) == "table" and (castBar.castBar or castBar.CastBar) or nil }) do
        if type(holder) == "table" then
            for _, key in ipairs(PC.TEXT_KEYS) do
                local t = holder[key]
                if type(t) == "table" and isText(t) and shown(t) then return t end
            end
        end
    end
    return nil
end
-- Pure: room for the spell name while your target casts (0: not casting). textH: its measured height (nil:
-- not known, or 0: hidden by the game).
function PC.TextDrop(casting, textH)
    if not casting then return 0 end
    textH = tonumber(textH)
    if textH and textH > 4 and textH < 30 then return math.floor(textH + 0.5) + 2 end
    return PC.CAST_TEXT
end

local function stop()
    if ticker then ticker:Cancel(); ticker = nil end
    if bar then bar:Hide() end
    PC.shown = false
    PC.OnOwn(nil)
end
-- (26.53.99) On a nameplate of Flow's own they're one of its lines (PlateSlim.lua), and this file's row is put away. own: that
-- plate, or nil: none has them now.
local ownNow
function PC.OnOwn(own, points, max, ready)
    if ownNow and ownNow ~= own then ns.plateSlim.Combo(ownNow, nil) end
    ownNow = own
    if own then ns.plateSlim.Combo(own, points, max, ready) end
end

local function callShown(frame) return frame:IsShown() end
local function isShown(frame)
    local ok, v = pcall(callShown, frame)
    return ok and v and true or false
end
local function heightOf(f)
    local ok, h = pcall(f.GetHeight, f)
    return ok and tonumber(A.Safe(h)) or 0
end
local function isBar(k) return k.GetObjectType and k:GetObjectType() == "StatusBar" end
local function isText(r) return r.GetObjectType and r:GetObjectType() == "FontString" end
local function otherBar(uf, under) return PC.OtherBar({ uf:GetChildren() }, under, isBar, isShown) end

-- What the threat bar goes by: the nameplate's power bar, else its health bar, else the plate. -> frame, what
function PC.Health(plate)
    local ok, under, what = pcall(PC.UnderBars, plate, plate.UnitFrame, isShown)
    if not ok then return plate, "plate" end
    return under, what
end
-- What the dots hang under on one nameplate, and how far below it.
--   -> frame, "cast" | "power" | "health" | "plate", how much further down, what was learned of the
--      spell's name (while it casts), casting?
function PC.Hang(plate, unit)
    local uf = plate.UnitFrame
    local okU, under, what = pcall(PC.Under, plate, uf, isShown)
    if not okU then under, what = plate, "plate" end
    local casting = PC.Casting(unit)
    if not casting then return under, what, 0, nil, false end
    local holder = type(uf) == "table" and uf.CastBarsContainer or nil
    -- (0.35.511: on this game the cast bar lives in the nameplate's
    -- CastBarsContainer, as the diagnostics showed: "hung under health,
    -- stepped down 13 (no cast bar found); its parts: CastBarsContainer,
    -- HealthBarsContainer, healthBar".)
    if what ~= "cast" and type(uf) == "table" then
        local okC, inBox = pcall(PC.InContainer, holder, isShown, heightOf)
        if okC and inBox then under, what = inBox, "cast" end
    end
    if what ~= "cast" and type(uf) == "table" then
        local okK, other = pcall(otherBar, uf, under)
        if okK and other then under, what = other, "cast" end
    end
    -- (0.35.627) And under the spell's name, which sits under the cast bar.
    local textH, textHow
    local okT, text = pcall(PC.CastText, what == "cast" and under or holder, isText, isShown)
    if okT and text then
        local okH, h = pcall(text.GetStringHeight, text)
        textH = okH and tonumber(A.Safe(h)) or nil
        textHow = textH and string.format("its name %d high", math.floor(textH + 0.5)) or "its name found, height hidden"
    else
        textHow = "its name not found"
    end
    return under, what, PC.ExtraDrop(what, true) + PC.TextDrop(true, textH), textHow, true
end

-- Draws (or puts away) the dots for now.
function PC.Update()
    local _, class = UnitClass("player")
    local wanted = PC.Wanted(PC.On(), class, A.Form and A.Form() or nil, hostileTarget())
    local plate = wanted and C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target") or nil
    if not plate then
        if bar then bar:Hide() end
        PC.shown = false
        PC.OnOwn(nil)
        -- (No nameplate for it yet: keep looking while the target is there.)
        if not wanted then stop() end
        return false
    end
    local points, max = PC.Now()
    local own = ns.plateOwn and ns.plateOwn.Of(plate) or nil
    PC.OnOwn(own, points, max, PC.readyNow)
    if own then
        if bar then bar:Hide(); bar.under = nil end
        PC.under, PC.shown, PC.last = "Flow's own nameplate", true, points
        return true
    end
    bar = bar or PC.New(UIParent)
    PC.Draw(bar, points, max, PC.readyNow)
    local under, what, drop, textHow, casting = PC.Hang(plate, "target")
    if casting then
        -- (Kept for the diagnostics: what the nameplate was made of during a cast.)
        local c = PC.castSeen or { n = 0 }
        PC.castSeen = c
        c.n = c.n + 1
        c.text = textHow
        if c.what ~= what or c.drop ~= drop then
            c.what, c.drop = what, drop
            local okP, parts = pcall(PC.PlateParts)
            c.parts = okP and parts or nil
        end
    end
    -- (26.52.88) Flow's threat bar sits right under the health bar: the points go under it. (While it casts that one is
    -- inside the health bar, and they go under the spell's name.)
    local threat = plate.FlowThreatBar
    if threat and not casting and threat:IsShown() then under, what, drop = threat, "threat", 0 end
    if bar.under ~= under or bar.drop ~= drop then
        bar.under, PC.under, bar.drop = under, what, drop
        bar:SetParent(plate)
        bar:ClearAllPoints()
        bar:SetPoint("TOP", under, "BOTTOM", 0, -PC.DROP - 1 - drop)   -- (1: the edge of the bar above)
        bar:SetFrameLevel((plate:GetFrameLevel() or 0) + 10)
    end
    bar:Show()
    PC.shown, PC.last = true, points
    return true
end

local function refresh()
    local ok, err = pcall(PC.Update)
    if not ok then PC.lastError = tostring(err) end
    -- While there's an enemy targeted and this class uses them: keep looking
    -- (points can change with no event an add-on is sent).
    local _, class = UnitClass("player")
    local want = PC.Wanted(PC.On(), class, A.Form and A.Form() or nil, hostileTarget())
    if want and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = ns.perf.NewTicker(PC.TICK, function()
            local okT, errT = pcall(PC.Update)
            if not okT then PC.lastError = tostring(errT) end
        end)
    elseif not want then
        stop()
    end
end
for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    ns:On(ev, refresh)
end
ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    if ns.rotation and ns.rotation.Yes and ns.rotation.Yes(UnitIsUnit(unit, "target"), false) then
        if bar then bar.under = nil end   -- (a nameplate is handed out anew: hang the bar again)
        refresh()
    end
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function()
    if bar and bar:IsShown() then bar.under = nil; refresh() end
end)
-- (PlateOwn.lua: a plate became Flow's own, or the game's again.)
function PC.Again()
    if bar then bar.under = nil end
    refresh()
end
ns:On("UNIT_POWER_UPDATE", function(unit) if unit == "player" and PC.shown then pcall(PC.Update) end end)
-- Your target starts or stops a cast: at once, not at the next look.
for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
                      "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
    ns:On(ev, function(unit) if unit == "target" and PC.shown then pcall(PC.Update) end end)
end

function PC.Set(on)
    ns.db.plateCombo = ns.db.plateCombo or {}
    ns.db.plateCombo.off = (not on) or nil
    refresh()
end

-- (Also on the page Nameplates of Flow HUD: PlateThreatSample.lua.)
PC.TIP = "Small dots under your target's health bar, one for each combo point you can hold, filled as you gain them. They turn green when a finisher is ready: enough points for Flow's advice to spend them, and the energy to cast it now."
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = "Combo points on your target's nameplate", editMode = true,
        note = "(rogue; druid in Cat Form)",
        tip = PC.TIP,
        get = function() return PC.On() end,
        set = function(on) PC.Set(on) end,
    })
end

-- What the game's own setting for this answers (names only read).
function PC.Native()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local out = {}
    for _, name in ipairs({ "nameplateResourceOnTarget", "nameplateShowSelf", "nameplateShowEnemies" }) do
        local ok, v = pcall(get, name)
        out[#out + 1] = name .. " = " .. ((ok and v ~= nil) and tostring(v) or "not on this game")
    end
    return out
end

-- What your target's nameplate is made of, by name (for hanging the bar).
function PC.PlateParts()
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
    if not plate then return "no nameplate for your target on screen" end
    local uf = plate.UnitFrame
    if type(uf) ~= "table" then return "the nameplate has no UnitFrame" end
    local names = {}
    for k, v in pairs(uf) do
        if type(k) == "string" and type(v) == "table" and (k:lower():find("bar") or k:lower():find("health") or k:lower():find("power") or k:lower():find("cast")) then
            names[#names + 1] = k .. (isShown(v) and "" or " (hidden)")
        end
    end
    table.sort(names)
    return "its parts: " .. (#names > 0 and table.concat(names, ", "):sub(1, 300) or "none with bar, health or power in the name")
end

function PC.Lines()
    local _, class = UnitClass("player")
    local out = { string.format("combo points on the nameplate: %s; this class uses them now: %s; shown: %s; points: %d of %d; a finisher ready: %s (%d look(s) this session); hung under: %s", PC.On() and "on" or "off",
        tostring(PC.Uses(class, A.Form and A.Form() or nil)), tostring(PC.shown and true or false), A.ComboPoints(), maxPoints(), tostring(PC.readyNow and true or false), PC.readySeen or 0, tostring(PC.under or "nothing yet")) }
    out[#out + 1] = "  the game's own settings: " .. table.concat(PC.Native(), "; ")
    local okP, parts = pcall(PC.PlateParts)
    out[#out + 1] = "  your target's nameplate: " .. (okP and parts or ("unreadable: " .. tostring(parts)))
    local c = PC.castSeen
    out[#out + 1] = c and string.format("  while your target cast (%d look(s)): hung under %s, stepped down %d (%s%s); %s", c.n, tostring(c.what),
            c.drop or 0, c.what == "cast" and "" or "no cast bar found; ", tostring(c.text or "?"), tostring(c.parts or "its parts weren't readable"))
        or "  while your target cast: not seen yet this session"
    if PC.lastError then out[#out + 1] = "  last error: " .. PC.lastError end
    return out
end
ns.commands.combo = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        PC.Set(arg == "on")
        ns:Print("combo points on your target's nameplate: " .. arg)
        return
    end
    for i, l in ipairs(PC.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
