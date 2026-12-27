-------------------------------------------------------------------------------
-- Flow - UnitTip.lua
-- Everything Flow says on a mob's, an NPC's or a player's tooltip, from one hook.
--
-- Six files each hooked the unit tooltip themselves, so their lines came in whatever order the files
-- loaded. Now each registers a part and one hook asks them, in order, as ItemTip.lua does for items:
--
--   ns:Register("unitTipPart", key, { order = n, write = function(tooltip, unit, full) ... end,
--       ctrl = true (asked only while Ctrl is held: it costs nothing otherwise) })
--
-- unit: "mouseover", "target", ...; full: Ctrl is held. A part adds its lines with tooltip:AddLine and
-- returns true when it added some and left the tooltip to be sized here. Pressing or letting go of Ctrl
-- over a unit asks them again.
-------------------------------------------------------------------------------

local _, ns = ...
local UT = {}
ns.unitTip = UT

-- The parts in order (kept until another one registers).
local sorted
function UT.Parts()
    local n = 0
    for _ in ns:Each("unitTipPart") do n = n + 1 end
    if sorted and #sorted == n then return sorted end
    sorted = {}
    for key, def in ns:Each("unitTipPart") do sorted[#sorted + 1] = { key = key, def = def } end
    table.sort(sorted, function(a, b)
        local oa, ob = a.def.order or 50, b.def.order or 50
        if oa ~= ob then return oa < ob end
        return tostring(a.key) < tostring(b.key)
    end)
    return sorted
end

-- Asks each part about the unit the tooltip shows. full: Ctrl held; parts: UT.Parts' (tests give their own).
-- -> how many parts were asked
function UT.Fill(tt, full, parts)
    local unit = ns.TipUnit(tt)
    if not unit then return 0 end
    local asked, grew = 0, false
    for _, p in ipairs(parts or UT.Parts()) do
        if full or not p.def.ctrl then
            asked = asked + 1
            local ok, more = pcall(p.def.write, tt, unit, full)
            if ok then
                grew = grew or more == true
            elseif ns.problems and ns.problems.Caught and not (ns.tests and ns.tests.running) then
                pcall(ns.problems.Caught, more)   -- (each hook dropped its errors: now they're on the list)
            end
        end
    end
    if grew and tt.Show then tt:Show() end
    return asked
end

local function onUnit(tt)
    if tt ~= GameTooltip then return end
    pcall(UT.Fill, tt, IsControlKeyDown and IsControlKeyDown() or false)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnit)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", onUnit)
end

-- Ctrl pressed or let go over a unit: its tooltip again, with or without the details.
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key ~= "LCTRL" and key ~= "RCTRL" then return end
    if not (GameTooltip and GameTooltip:IsShown() and ns.TipUnit(GameTooltip)) then return end
    if GameTooltip.RefreshData then pcall(GameTooltip.RefreshData, GameTooltip) end
end)
