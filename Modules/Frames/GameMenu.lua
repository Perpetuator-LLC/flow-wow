-------------------------------------------------------------------------------
-- Flow - Frames/GameMenu.lua
-- (26.53.207) "Edit Flow's frames" in the menu a right-click on somebody's frame opens, Flow's or the game's: "can we add into the default
-- game menu, like edit flow frames too?" It opens Flow Edit Mode at Unit Frames, on the frame you clicked.
--
-- These menus hold what an add-on must never touch: Set Focus and Target are refused as soon as Flow's name is on them. So:
--   * only the game's own way for add-ons is used, Menu.ModifyMenu: the game builds its menu whole, and then asks who has something to add
--     (each asked by itself, its errors kept apart). Its guide promises that an entry added so leaves no mark on the others.
--   * the entry goes at the end, as in that guide. The game's "Edit Mode" stands in the last part of each of these menus, so it's close by;
--     right under it would push the game's later entries along, which is a write on each of them.
--   * nothing of the menu is read but whose it is, and nothing of it is kept.
-- None in a fight, and none while Flow Unit Frames are off.
-- (26.53.219) Under it on your target's, Flow's nameplates: Flow HUD at Nameplates, without Flow Edit Mode. There too with only the
-- nameplates Flow's.
-------------------------------------------------------------------------------

local _, ns = ...
local GM = {}
ns.frameMenu = GM

GM.TEXT, GM.PLATES = "Edit Flow's frames", "Flow's nameplates..."
GM.WHO = { "SELF", "TARGET", "PARTY", "PLAYER", "ENEMY_PLAYER", "RAID_PLAYER", "PET", "OTHERPET", "FOCUS", "BOSS", "VEHICLE" }
GM.seen = {}             -- which of them opened, how often (for the diagnostics)
ns:Register("testAside", "the game's unit menus", { of = function() return GM end, empty = { "seen" } })

function GM.Fight() return InCombatLockdown() and true or false end
-- Pure: whose page for the unit the menu is about: one Flow has a frame for, else all of them (nil).
function GM.Of(unit)
    unit = type(unit) == "string" and unit:lower() or nil
    local C = ns.frameChoices
    return unit and C.Kind(C.KindOf(unit)) and unit or nil
end
function GM.Go(unit)
    if GM.Fight() then
        ns:Print("You're in a fight: Flow Edit Mode opens when it's over.")
        return false
    end
    return ns.editPanes.Open("unitframes", GM.Of(unit))
end
-- The game asks. root: its menu; context: whose.
function GM.Opened(who, root, context)
    GM.seen[who] = (GM.seen[who] or 0) + 1
    if GM.Fight() then return false end
    local unit = type(context) == "table" and ns.api.Safe(context.unit) or nil
    local frames, plates = ns.unitFrames.Enabled(), GM.OfTarget(who, unit) and (ns.unitFrames.Enabled() or ns.plateOwn.Chosen())
    if frames then root:CreateButton(GM.TEXT, function() GM.Go(unit) end) end
    if plates then root:CreateButton(GM.PLATES, function() ns.editPanes.Show("plates") end) end
    return frames or plates or false
end
-- Pure: is it your target's menu? (A player you target has the menu of a player, its unit "target".)
function GM.OfTarget(who, unit) return who == "TARGET" or unit == "target" end
function GM.Hook()
    local M = _G.Menu
    if GM.hooked or not (M and M.ModifyMenu) then return false end
    for _, who in ipairs(GM.WHO) do
        ns.fallBack.Try("the game's unit menus", M.ModifyMenu, "MENU_UNIT_" .. who, function(_, root, context)
            ns.fallBack.Try("the game's unit menus", GM.Opened, who, root, context)
        end)
    end
    GM.hooked = true
    return true
end
ns:OnLoad(function() GM.Hook() end)
function GM.Line()
    local out = {}
    for who, n in pairs(GM.seen) do out[#out + 1] = who:lower() .. " " .. n end
    table.sort(out)
    return "\"" .. GM.TEXT .. "\" in the game's menus: " .. (GM.hooked and "asked for" or "this client has no way for it") .. "; opened: " .. (#out > 0 and table.concat(out, ", ") or "none yet")
end
