-------------------------------------------------------------------------------
-- Flow - Frames/Sample.lua
-- (Flow Unit Frames, stage b) Made-up people on a unit frame: for the page in the window Flow Unit Frames, and for your party and raid in
-- Flow Edit Mode while nobody is there. The drawing and the areas are the real ones.
--
--   SM.PEOPLE[kind]                a row, or a list of them: { name, level, hp, mp, power, role, reaction, signs, ill, state }
--                                  signs: the buffs you give ("there", "missing", "unknown"); ill: false for no debuffs
--   SM.New(parent, kind, i) -> h   a plain frame with the i-th of them
--   SM.Put(h, whole)               drawn as chosen now, in its own size (whole: nothing over it has the frame's scale)
--   SM.Show(p, areas, row)         the same people on a drawing that's somebody's own
-------------------------------------------------------------------------------

local _, ns = ...
local S, AR = ns.plateSlim, ns.auraArea
local SM = {}
ns.frameSample = SM

-- hp, mp: how much of how much; power, role and reaction: as UF.PowerColor and UF.NameColor have them.
local GROUP = {
    { name = "Warrior", level = 41, hp = { 1880, 2600 }, mp = { 30, 100 }, power = 1, role = "WARRIOR", friend = true, signs = { "there" }, ill = false },
    { name = "Priest", level = 41, mark = 1, hp = { 640, 1880 }, mp = { 900, 2400 }, power = 0, role = "PRIEST", friend = true, signs = { "missing", "there" } },
    { name = "Mage", level = 40, hp = { 1500, 1500 }, mp = { 2100, 2600 }, power = 0, role = "MAGE", friend = true, signs = { "there", "missing" }, ill = false },
    { name = "Rogue", level = 42, hp = { 1700, 1900 }, mp = { 80, 100 }, power = 3, role = "ROGUE", friend = true, signs = { "unknown" }, ill = false },
    { name = "Druid", level = 39, hp = { 0, 2100 }, mp = { 0, 2100 }, power = 0, role = "DRUID", friend = true, state = "Dead", signs = { false }, ill = false },
}
SM.PEOPLE = {
    player = { name = "You", you = true, hp = { 1902, 2010 }, mp = { 1450, 1900 }, power = 0, friend = true },
    target = { name = "Ogre Warlord", level = 42, class = "elite", hp = { 1249, 2010 }, mp = { 30, 100 }, power = 1, reaction = 2 },
    targettarget = { name = "Its target", hp = { 1880, 1880 }, mp = { 620, 1200 }, power = 0, reaction = 5, friend = true },
    focus = { name = "Dark Caster", level = 41, hp = { 1500, 1920 }, mp = { 900, 1400 }, power = 0, reaction = 2 },
    focustarget = { name = "Its target", hp = { 980, 2010 }, mp = { 620, 1200 }, power = 0, reaction = 5, friend = true },
    pet = { name = "Your pet", level = 39, hp = { 890, 1420 }, mp = { 80, 100 }, power = 3, reaction = 5, friend = true },
    partypet = {
        { name = "Wolf", level = 40, hp = { 900, 1300 }, mp = { 80, 100 }, power = 2, reaction = 5, friend = true },
        { name = "Imp", level = 41, hp = { 620, 620 }, mp = { 700, 900 }, power = 0, reaction = 5, friend = true },
    },
    boss = {
        { name = "Boss", level = -1, class = "worldboss", mark = 8, hp = { 41200, 60000 }, mp = { 100, 100 }, power = 1, reaction = 2 },
        { name = "Its guard", level = 42, class = "elite", hp = { 4100, 8200 }, mp = { 100, 100 }, power = 1, reaction = 2 },
        { name = "Its healer", level = 42, class = "elite", hp = { 5200, 5200 }, mp = { 2100, 3000 }, power = 0, reaction = 2 },
    },
    party = { GROUP[2], GROUP[1], GROUP[3], GROUP[4] },
    raid = GROUP,
}
SM.LEVEL, SM.RANGE = 40, 8
SM.BARS = { 4, 4 }       -- debuffs and buffs at most
function SM.Row(kind, i)
    local p = SM.PEOPLE[kind]
    return p[1] and p[((i or 1) - 1) % #p + 1] or p
end
function SM.Many(kind) local p = SM.PEOPLE[kind] return p[1] and #p or 1 end

function SM.Show(p, areas, row)
    local UF = ns.unitFrames
    S.Name(p, row.name)
    S.Square(p, { level = row.level or SM.LEVEL, mine = SM.LEVEL, range = SM.RANGE, class = row.class or "normal", mark = row.mark, friend = row.friend })
    local role = ns.style.Colour() == "class" and (row.role or row.you and select(2, UnitClass("player"))) or nil
    p.health:SetStatusBarColor(UF.NameColor(role ~= nil, role, row.reaction or 5))
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    p.power:SetStatusBarColor(UF.PowerColor(row.power))
    p.power:SetMinMaxValues(0, row.mp[2]); p.power:SetValue(row.mp[1])
    AR.Sample(areas[1], row.ill == false and 0 or SM.BARS[1], row.signs)
    AR.Sample(areas[2], SM.BARS[2], row.signs)
    S.PlaceWords(p)
    p.told = nil
    UF.Numbers(p, nil, row.hp[1], row.hp[2], row.state)
end
function SM.New(parent, kind, i)
    local UF, row = ns.unitFrames, SM.Row(kind, i)
    local h = CreateFrame("Frame", nil, parent)
    h.unit, h.row = false, row
    h.draw = UF.Draw(h, kind, 1, false)
    h.areas = { AR.New(h, true, true), AR.New(h, false, true) }
    h.draw.tell = function(q) UF.Numbers(q, nil, row.hp[1], row.hp[2], row.state) end
    return h
end
function SM.Put(h, scale, whole)
    local UF, p = ns.unitFrames, h.draw
    UF.Dress(p, p.kind, scale, whole)
    UF.Hang(p)
    local w, high = UF.Extent(p)
    h:SetSize(w, high)
    UF.DressAreas(h.areas, p, w, high)
    SM.Show(p, h.areas, h.row)
    return w, high
end
-- Away for good: its drawing isn't kept up to date any more.
function SM.Drop(h) S.CastOver(h.draw); S.all[h.draw] = nil; h:Hide() end
