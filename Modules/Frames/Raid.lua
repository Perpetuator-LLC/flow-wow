-------------------------------------------------------------------------------
-- Flow - Frames/Raid.lua
-- (Flow Unit Frames, stage b) Your raid, in groups of five.
--
-- WHO MAKES A FRAME FOR WHOM. Somebody who joins, leaves or changes group in a fight needs a frame at once, and an add-on may not touch a
-- secure button then. So each group of five is one of the game's own secure group headers: it gives its buttons their people itself, in a
-- fight too. All its five buttons are made ahead, so that it never has to make one (it would be a bare one: Flow can't dress it in a fight).
-- Flow hears who a button has now from the button's "unit" and draws it again, which is allowed: the drawing isn't secure.
--
-- They're made when you're first in a raid, a group at a time: nobody pays for forty frames at a login.
--   RF.Apply(on, editing)   out of a fight (UF.Apply): made, placed, dressed, or away. -> do they stand?
-- All eight groups move as one: RF.base, which Flow Edit Mode has the handle of.
-------------------------------------------------------------------------------

local _, ns = ...
local C, AR, SM, FB = ns.frameChoices, ns.auraArea, ns.frameSample, ns.frameBack
local RF = {}
ns.raidFrames = RF

RF.GROUPS, RF.EACH = 8, 5
RF.GAP = 3                -- between two of a group
RF.APART = 6              -- and between two groups
RF.SHOWN = 5              -- so many groups stand in Flow Edit Mode while there's no raid
RF.NAME = "FlowUnitFrame_RaidGroup"
RF.groups, RF.buttons, RF.samples = {}, {}, {}

-- Pure: how the groups stand. w, h: one frame; l, r, t, b: how far its auras reach out of it; down: each group in a row, the rows under
-- one another. -> { point, x, y (from one of a group to the next), gx, gy (from a group to the next) }
function RF.Plan(w, h, l, r, t, b, down)
    local across, under = w + l + r, h + t + b
    if down then return { point = "LEFT", x = l + r + RF.GAP, y = 0, gx = 0, gy = -(under + RF.APART) } end
    return { point = "TOP", x = 0, y = -(t + b + RF.GAP), gx = across + RF.APART, gy = 0 }
end
-- Pure: how large all of so many groups is.
function RF.Size(P, w, h, groups)
    if P.point == "LEFT" then return RF.EACH * w + (RF.EACH - 1) * P.x, groups * h + (groups - 1) * (-P.gy - h) end
    return groups * w + (groups - 1) * (P.gx - w), RF.EACH * h + (RF.EACH - 1) * -P.y
end
function RF.InRaid() return ns.rotation.Yes(IsInRaid and IsInRaid(), false) end
function RF.Built() return RF.groups[RF.GROUPS] ~= nil end

-------------------------------------------------------------------------------
-- Made
-------------------------------------------------------------------------------
function RF.Base()
    if not RF.base then
        RF.base = CreateFrame("Frame", "FlowUnitFrame_Raid", UIParent)
        RF.base:SetFrameStrata("LOW")
        RF.base:SetClampedToScreen(true)
        RF.base:SetMovable(true)
        RF.base:SetSize(1, 1)
    end
    return RF.base
end
-- The game has given a button somebody (or nobody). In a fight too. (An error here would be one in the game's own header.)
function RF.Given(f, name, unit)
    if name ~= "unit" then return end
    local ok, err = pcall(ns.unitFrames.Take, f, type(unit) == "string" and unit or false)
    if not ok then FB.Broke("raid", err, f) end
end
function RF.NewHeader(i) return CreateFrame("Frame", RF.NAME .. i, RF.Base(), "SecureGroupHeaderTemplate") end
function RF.Make(i)
    local g = RF.NewHeader(i)
    RF.making = g
    g:SetAttribute("template", "SecureUnitButtonTemplate")
    g:SetAttribute("templateType", "Button")
    g:SetAttribute("groupFilter", tostring(i))
    g:SetAttribute("sortMethod", "INDEX")
    g:SetAttribute("showParty", false)
    g:SetAttribute("unitsPerColumn", RF.EACH)       -- (and one column: never a sixth button, which would be a bare one)
    g:SetAttribute("showRaid", false)
    -- (The header makes as many buttons as it would show from here on: all five of them, with nobody there.)
    g:SetAttribute("startingIndex", 1 - RF.EACH)
    g:Show()
    g:SetAttribute("startingIndex", 1)
    for n = 1, RF.EACH do
        local f = g:GetAttribute("child" .. n)
        if not f then error("the game's group header made no button " .. n) end
        ns.unitFrames.Furnish(f, "raid", false)
        f:HookScript("OnAttributeChanged", RF.Given)
        f.group, f.place = i, n
        RF.buttons[#RF.buttons + 1] = f
    end
    RF.groups[i], RF.making = g, nil
end
-- All of it out of sight, each by itself (out of a fight): something in it broke, and the game's raid frames are back.
function RF.Away()
    RF.on = false
    local all = { RF.base }
    all[#all + 1] = RF.making                   -- (half made)
    for _, g in pairs(RF.groups) do all[#all + 1] = g end
    for _, h in ipairs(RF.samples) do all[#all + 1] = h end
    for _, f in pairs(all) do pcall(f.Hide, f) end
end

-- All eight, one group a turn (a turn of Flow's own work in a frame, Modules/Turns.lua): forty frames at once would be felt. A fight stops
-- it, and its end goes on with it. When they're all there, UF.Apply shows them. One the game refuses: no more tries till the next /reload.
local function wanted() return not RF.Built() and not RF.failed and FB.off.raid == nil and RF.InRaid() and ns.unitFrames.Enabled() and ns.unitFrames.Shows("raid") end
-- Are Flow's about to stand: still being made, nothing wrong with them?
RF.Coming = wanted
function RF.Build()
    if not wanted() or InCombatLockdown() then return end
    local ok, err = pcall(RF.Make, #RF.groups + 1)
    if not ok then
        RF.failed = tostring(err)
        FB.Broke("raid", err)
    elseif RF.Built() then ns.unitFrames.Apply()
    else RF.Later() end
end
function RF.Later() ns.perf.Soon("raid frames", RF.Build) end
function RF.Say()
    if RF.failed then return "one couldn't be made: " .. RF.failed end
    return string.format("%d groups made, %d frames, showing %s", #RF.groups, #RF.buttons, tostring(RF.on or false))
end

-------------------------------------------------------------------------------
-- Placed and dressed (out of a fight)
-------------------------------------------------------------------------------
-- Made-up people, while there's no raid to place the frames by.
local function samples(on, scale)
    if not on then
        for _, h in ipairs(RF.samples) do h:Hide() end
        return
    end
    local P
    for i = 1, RF.SHOWN * RF.EACH do
        local h = RF.samples[i]
        if not h then
            h = SM.New(RF.Base(), "raid", i)
            RF.samples[i] = h
        end
        local w, high = SM.Put(h, scale, false)
        if not P then P = RF.Plan(w, high, RF.Rooms(h.areas)) end
        local g, n = math.floor((i - 1) / RF.EACH), (i - 1) % RF.EACH
        local step = P.point == "LEFT" and w or high
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", RF.base, "TOPLEFT", g * P.gx + n * (P.point == "LEFT" and step + P.x or 0), g * P.gy + n * (P.point == "TOP" and P.y - step or 0))
        h:Show()
    end
end
-- (The ticks for what samples show were changed.)
function RF.Pose() for _, h in ipairs(RF.samples) do if h:IsShown() then SM.Show(h.draw, h.areas, h.row) end end end
function RF.Rooms(areas)
    local l, r, t, b = AR.Room(areas)
    return l, r, t, b, C.Get("raid", "groups") == "down"
end

-- (26.53.259) The made-up people edit mode still lacks, one at a time (UF.Turn): all twenty-five in one go would be felt. -> was there one to make?
function RF.MakeSample()
    if RF.InRaid() and RF.Built() or #RF.samples >= RF.SHOWN * RF.EACH then return false end
    local h = SM.New(RF.Base(), "raid", #RF.samples + 1)
    h:Hide()
    RF.samples[#RF.samples + 1] = h
    return true
end
-- A fight starts in edit mode: the made-up people away, and the base as the raid has it, while it still may change.
function RF.ToFight()
    samples(false)
    if RF.base then RF.base:SetShown(RF.on or false) end
end

function RF.Dress(scale)
    local UF, w, h = ns.unitFrames, nil, nil
    for _, f in ipairs(RF.buttons) do
        w, h = UF.Fit(f, scale)
        f:ClearAllPoints()                          -- (the header hangs them again, by its point)
    end
    local P = RF.Plan(w, h, RF.Rooms(RF.buttons[1].areas))
    for i, g in ipairs(RF.groups) do
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", RF.base, "TOPLEFT", (i - 1) * P.gx, (i - 1) * P.gy)
        g:SetAttribute("showRaid", false)           -- (one look again at the end, not one for each of these)
        g:SetAttribute("point", P.point)
        g:SetAttribute("xOffset", P.x)
        g:SetAttribute("yOffset", P.y)
        g:SetAttribute("showRaid", true)
        g:Show()
    end
end
function RF.Groups(editing) return editing and RF.SHOWN or math.max(1, math.ceil((GetNumGroupMembers() or 0) / RF.EACH)) end

function RF.Apply(on, editing)
    local UF, raid = ns.unitFrames, RF.InRaid()
    local show = on and (raid or editing) and true or false
    if show and raid and not RF.Built() then
        RF.Later()
        show = editing
    end
    RF.on = on and RF.Built()
    if not show and not RF.base then return false end
    local sampled = show and editing and not (raid and RF.Built())
    if show then
        local scale = UF.PlaceOf("raid", RF.Base())
        if RF.Built() then RF.Dress(scale) end
        samples(sampled, scale)
        local one = sampled and RF.samples[1] or RF.buttons[1]
        local w, h = one:GetWidth(), one:GetHeight()
        RF.base:SetSize(RF.Size(RF.Plan(w, h, RF.Rooms(one.areas)), w, h, RF.Groups(sampled)))
        RF.base:Show()
    else samples(false) end
    for _, g in ipairs(RF.groups) do g:SetShown(RF.on) end
    if not show then RF.base:SetShown(RF.on) end
    for _, f in ipairs(RF.buttons) do UF.Take(f, f.unit, true) end
    return RF.on
end
-- In a raid for the first time, or a fight over that came while they were made.
local function make() if wanted() then RF.Later() end end
ns:On("GROUP_ROSTER_UPDATE", make)
ns:On("PLAYER_REGEN_ENABLED", make)
