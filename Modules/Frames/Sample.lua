-------------------------------------------------------------------------------
-- Flow - Frames/Sample.lua
-- (Flow Unit Frames, stage b) Made-up people on a unit frame: on the page Flow Unit Frames, and on every frame in Flow Edit Mode where nobody
-- is there. The drawing and the areas are the real ones.
--
--   SM.PEOPLE[kind]                a row, or a list of them: { name, level, hp, mp, power, role, reaction, signs, ill, state }
--                                  signs: the buffs you give ("there", "missing", "unknown"); ill: false for no debuffs
--   SM.New(parent, kind, i) -> h   a plain frame with the i-th of them
--   SM.Put(h, whole)               drawn as chosen now, in its own size (whole: nothing over it has the frame's scale)
--   SM.Show(p, areas, row)         the same people on a drawing that's somebody's own
--   SM.casting, SM.full            what all samples show now; SM.SetCasting, SM.SetFull; SM.OnChange(fn)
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
    player = { name = "You", you = true, hp = { 1902, 2010 }, mp = { 1450, 1900 }, power = 0, friend = true, combo = 3,
        mana = { 1450, 1900 }, form = { mp = { 80, 100 }, power = 3 } },          -- (a druid in a form, where their mana has a line of its own)
    target = { name = "Ogre Warlord", combo = 3, level = 42, class = "elite", hp = { 1249, 2010 }, mp = { 30, 100 }, power = 1, reaction = 2,
        mark = 1, todo = { kind = "kill", label = "3/10" }, now = "route" },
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
SM.USUAL = 4             -- buffs and debuffs on one, when they aren't asked for full
function SM.Row(kind, i)
    local p = SM.PEOPLE[kind]
    return p[1] and p[((i or 1) - 1) % #p + 1] or p
end
function SM.Many(kind) local p = SM.PEOPLE[kind] return p[1] and #p or 1 end

-------------------------------------------------------------------------------
-- What they show (26.53.205): "It'd be nice if we could toggle ... they're casting, everyone's just casting, so you can see how that lays
-- out." One answer for every sample: the nameplates', the page's, and the frames on the screen in Flow Edit Mode.
-------------------------------------------------------------------------------
SM.casting = false       -- they all cast, again and again; over when nobody looks any more
SM.full = true           -- as many buffs and debuffs as there may be: what you leave room for
SM.CAST_SECS = 3
SM.heard = {}
function SM.OnChange(fn) SM.heard[#SM.heard + 1] = fn end
local function changed() for _, fn in ipairs(SM.heard) do fn() end end
function SM.SetCasting(on) SM.casting = on and true or false; changed() end
function SM.SetFull(on) SM.full = on and true or false; changed() end
-- Nobody looks at the page now. (In Flow Edit Mode the frames on the screen go on: they're what you look at.)
function SM.Rest() if not ns.unitFrames.editing then SM.casting = false end end

local function again(p)
    local now = GetTime() * 1000
    S.Cast(p, { name = "Healing Wave", start = now, finish = now + SM.CAST_SECS * 1000, channel = false, locked = false,
        after = function(g) if (SM.casting or g.always) and g:IsVisible() then again(g) else g.made = nil end end })
    p.made = true
end
-- A drawing casts while that's asked for, or (p.always) without. can: it has a cast bar. -> true: a made-up cast is on it
function SM.Casts(p, can)
    if (SM.casting or p.always) and can then
        if not (p.made and S.Casting(p)) then again(p) end
    elseif p.made then
        p.made = nil
        S.CastOver(p)
    end
    return p.made or false
end

-- Its buffs and debuffs. unit: whose own come first (nil: all of them made up).
function SM.Fill(areas, row, unit)
    AR.Sample(areas[1], SM.full and math.huge or row.ill == false and 0 or SM.USUAL, row.signs, unit)
    AR.Sample(areas[2], SM.full and math.huge or SM.USUAL, row.signs, unit)
end
-- Whose side they're on, as NameTone.lua wants it told.
local function whose(row)
    local player = row.role ~= nil or row.you or false
    local foe = (row.reaction or 5) < 4
    if row.side then foe = row.side ~= ns.api.Safe((UnitFactionGroup("player"))) end
    return { player = player, class = row.role or row.you and select(2, UnitClass("player")) or nil, feels = row.reaction or 5, attack = foe }
end
function SM.Show(p, areas, row)
    local UF = ns.unitFrames
    row = SM.Sided(p, row)
    S.Name(p, row.name)
    S.Tint(p, not (p.layout and not p.lay.nameY) and ns.nameTone.Sample(whose(row)) or nil)
    S.Square(p, { level = row.level or SM.LEVEL, mine = SM.LEVEL, range = SM.RANGE, class = row.class or "normal", mark = row.mark, friend = row.friend })
    S.Marks(p, row.todo, row.now)
    local role = ns.style.Colour() == "class" and (row.role or row.you and select(2, UnitClass("player"))) or nil
    p.health:SetStatusBarColor(UF.NameColor(role ~= nil, role, row.reaction or 5))
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    UF.Without(p, false)
    local has = SM.Power(p, row)
    p.power:SetStatusBarColor(UF.PowerColor(has.power))
    p.power:SetMinMaxValues(0, has.mp[2]); p.power:SetValue(has.mp[1])
    SM.Fill(areas, row)
    ns.frameExtra.Sample(p, row)
    S.PlaceWords(p)
    p.told = nil
    UF.Numbers(p, nil, row.hp[1], row.hp[2], row.state)
    UF.PowerText(p, nil, has.mp[1], has.mp[2])
end
-- With "Horde or Alliance" ticked the two on their own page are players (p.nth, Page.lua), one of each side beside each other.
local SIDES = { { name = "Horde player", class = "Horde", side = "Horde", role = "SHAMAN", level = 42, power = 0 }, { name = "Alliance player", class = "Alliance", side = "Alliance", role = "PALADIN", level = 41, power = 0 } }
function SM.Sided(p, row)
    return SIDES[p.nth] and setmetatable(SIDES[p.nth], { __index = row }) or row
end
function SM.Power(p, row) return row.form and ns.frameExtra.Has(p.kind, "mana") and row.form or row end
function SM.New(parent, kind, i)
    local UF, row = ns.unitFrames, SM.Row(kind, i)
    local h = CreateFrame("Frame", nil, parent)
    h.unit, h.row = false, row
    h.draw = UF.Draw(h, kind, 1, false)

    h.areas = { AR.New(h, true, true), AR.New(h, false, true) }
    h.draw.tell = function(q) UF.Numbers(q, nil, row.hp[1], row.hp[2], row.state); UF.PowerText(q, nil, unpack(SM.Power(q, row).mp)) end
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
