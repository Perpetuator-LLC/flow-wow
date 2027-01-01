-------------------------------------------------------------------------------
-- Flow - Frames/Extra.lua
-- (26.53.245) What only some classes have on a unit frame, and the game draws on its own frames: combo points, and a druid's mana in a form.
-- "The combo points still show up for the default WoW unit frames, in the place of the old default frames, not on our unit frame."
--
-- The combo points are the nameplates' own (PlateCombo.lua counts them and knows when a finisher is ready, PlateSlim.lua's S.Combo draws
-- them: dashes or dots, as chosen there). The mana is a thin bar. Each has a line inside the frame, which health makes room for
-- (Draw.lua, FD.Lay): the frame stays as high as it is, and nothing outside of it moves when one comes or goes.
--
-- The game's own of each goes only while Flow's stands in for it: for that class, ticked, on a frame that's there. An error here gives
-- just that one back (fallBack "combo points", "druid mana"), and the frame goes on without it.
--
--   ns.frameExtra.Draw(f)           both, as they are now, on one of Flow's frames
--   ns.frameExtra.Takes(stands)     -> { [a frame of the game's] = true }: what Flow shows itself. stands: kind -> does Flow's stand
--   ns.frameExtra.Sample(p, row)    made-up ones on a sample
-------------------------------------------------------------------------------

local _, ns = ...
local S, C, PC = ns.plateSlim, ns.frameChoices, ns.plateCombo
local A = ns.api
local FX = {}
ns.frameExtra = FX

FX.EVERY = 0.2           -- seconds between looks at the combo points while they show: the game doesn't tell of every one
-- key: the choice (Choices.lua) and the line (Draw.lua); names: the game's own, each client has one or the other.
FX.PARTS = {
    { key = "combo", back = "combo points", name = "Combo points on the unit frames", names = { "ComboFrame", "ComboPointPlayerFrame" } },
    { key = "mana", back = "druid mana", name = "Your mana in a form, on your unit frame", names = { "AlternatePowerBar" } },
}
local BACK = {}
for _, d in ipairs(FX.PARTS) do BACK[d.key] = d.back end

-- Does this frame have that line, as chosen? (For your class only: C.Spec.)
function FX.Has(kind, key)
    if ns.fallBack.IsDown(BACK[key]) then return false end
    local spec = C.Spec(kind)
    return spec[key] == true and (key ~= "mana" or spec.look == "full")
end
function FX.Takes(stands)
    local out = {}
    for _, d in ipairs(FX.PARTS) do
        for kind in pairs(C.Field(d.key).only) do
            if stands[kind] and FX.Has(kind, d.key) then for _, name in ipairs(d.names) do out[name] = true end end
        end
    end
    return out
end
-- The game's, in sight now: one of these, or what sat on a frame that broke.
function FX.Names(kind)
    local out = {}
    for _, d in ipairs(FX.PARTS) do
        if C.Field(d.key).only[kind] then for _, name in ipairs(d.names) do out[#out + 1] = name end end
    end
    return out
end

-- (Asked through these: the self-tests stand in for them.)
function FX.Class() return C.Class(), A.Form and A.Form() or nil end
function FX.Hostile() return PC.Hostile() end
function FX.Points() return PC.Now() end
-- Your mana while something else is your power. -> now, most (either may be hidden), or nil
function FX.Mana()
    local kind = A.Safe((UnitPowerType("player")))
    if kind == nil or kind == 0 then return nil end
    return UnitPower("player", 0), UnitPowerMax("player", 0)
end

-- Pure: combo points on this one? kind: whose frame; hostile: your target can be fought.
function FX.Wanted(kind, class, form, hostile)
    return PC.Uses(class, form) and (kind == "player" or hostile) and true or false
end

-- (One that stands in edit mode shows somebody made up: FX.Sample.)
local function combo(f)
    if f.posed then return end
    local p = f.draw
    local on = false
    if FX.Has(f.kind, "combo") then
        local class, form = FX.Class()
        on = FX.Wanted(f.kind, class, form, FX.Hostile())
    end
    if on then S.Combo(p, FX.Points()) elseif p.points ~= nil then S.Combo(p, nil) end
    f.combos = on
end
-- A thin bar under the power. cur nil: none.
function FX.Line(p, cur, most)
    local on = cur ~= nil
    if on and not p.mana then
        p.mana = ns.ui.Bar(p, { area = "plates" })
        p.mana:SetFrameLevel(p:GetFrameLevel() + 1)
        ns.barParts.Track(p.mana)
        p.mana:SetStatusBarColor(ns.unitFrames.PowerColor(0))
    end
    if not p.mana then return end
    if (p.has.mana or false) ~= on then
        p.has.mana = on
        S.Place(p)
    end
    p.mana:SetShown(on)
    if on then ns.unitFrames.FillBar(p.mana, cur, most) end
end
local function mana(f)
    if f.posed then return end
    if FX.Has(f.kind, "mana") then FX.Line(f.draw, FX.Mana()) else FX.Line(f.draw, nil) end
end

local DRAWS = { combo = combo, mana = mana }
for _, d in ipairs(FX.PARTS) do
    ns:Register("fallBack", d.back, { name = d.name, many = ns.fallBack.LONG,
        words = d.name .. " had an error, so WoW's own are back until your next /reload.",
        back = {
            { "the game's own", function() ns.unitFrames.FadeBack(d.names) end, fight = true },
            { "Flow's away", function() FX.Away(d.key) end, fight = true },
            { "the frames without it", function() ns.unitFrames.Later() end },
        } })
end
-- Off every frame. (Nothing of it is secure.)
function FX.Away(key)
    for _, unit in ipairs({ "player", "target" }) do
        local f = ns.unitFrames.Of(unit)
        if f and key == "combo" then f.combos = false; S.Combo(f.draw, nil) end
        if f and key == "mana" then FX.Line(f.draw, nil) end
    end
end

local ticker
local function wants()
    for _, unit in ipairs({ "player", "target" }) do
        local f = ns.unitFrames.Of(unit)
        if f and f.combos and f:IsVisible() then return true end
    end
    return false
end
local function look()
    for _, unit in ipairs({ "player", "target" }) do
        local f = ns.unitFrames.Of(unit)
        if f and f:IsVisible() and not f.plain then ns.fallBack.Run(BACK.combo, combo, f) end
    end
    if ticker and not wants() then ticker:Cancel(); ticker = nil end
end
function FX.Draw(f)
    if not C.Field("combo").only[f.kind] then return end
    for _, d in ipairs(FX.PARTS) do
        if C.Field(d.key).only[f.kind] then ns.fallBack.Run(d.back, DRAWS[d.key], f) end
    end
    if f.combos and not ticker then ticker = ns.perf.NewTicker(FX.EVERY, look) end
end
local function again(unit)
    if unit ~= nil and unit ~= "player" then return end
    if not ns.unitFrames.Enabled() then return end
    for _, of in ipairs({ "player", "target" }) do
        local f = ns.unitFrames.Of(of)
        if f and f:IsVisible() and not f.plain then FX.Draw(f) end
    end
end
FX.Again = again
ns:On("UPDATE_SHAPESHIFT_FORM", function() again() end)
ns:On("UNIT_DISPLAYPOWER", again)
ns:On("UNIT_POWER_UPDATE", again)

-- row: one of SM.PEOPLE: { combo = 3, mana = { 900, 1900 } }.
function FX.Sample(p, row)
    local has = row.combo and FX.Has(p.kind, "combo")
    if has then S.Combo(p, row.combo, 5, false) elseif p.points ~= nil then S.Combo(p, nil) end
    FX.Line(p, row.mana and FX.Has(p.kind, "mana") and row.mana[1] or nil, row.mana and row.mana[2])
end

function FX.Lines()
    local out = {}
    for _, d in ipairs(FX.PARTS) do
        local on, there = {}, {}
        for _, kind in ipairs({ "player", "target" }) do
            if C.Field(d.key).only[kind] and FX.Has(kind, d.key) then on[#on + 1] = kind end
        end
        for _, name in ipairs(d.names) do if type(_G[name]) == "table" then there[#there + 1] = name end end
        out[#out + 1] = string.format("%s: Flow's on %s; the game's: %s%s", d.back, #on > 0 and table.concat(on, ", ") or "no frame",
            #there > 0 and table.concat(there, ", ") or "not on this client", ns.fallBack.IsDown(d.back) and "; GIVEN BACK after an error" or "")
    end
    return out
end
