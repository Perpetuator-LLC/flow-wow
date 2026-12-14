local _, ns = ...

-- A Flow Dungeon Map tab on the game's group finder (the idea is pull request 65's: a way to Flow's
-- dungeon views from the window where you look for a dungeon group).
--
-- It is one more of Flow's buttons on the game's windows (the "gameButton" registry, GameButtons.lua),
-- not a tab of its own making: it stands on the window's top edge like Flow Talents and Flow Quest Log
-- (GB.PlaceTab), "Flow buttons on WoW's windows" in Flow Settings turns it off with the others, and
-- /flow buttons and the diagnostics say which of the frames below this client has. The pull request
-- built a side tab by hand, measured the game's own tabs to stand under them and had a setting of its
-- own; all of that is the registry's now.
--
-- Click: Flow Dungeon Map opens (the dungeon you're in, or your next run; with neither, its list of
-- dungeons opens by itself: DM:Show). Click again: it closes. Nothing in the group finder is clicked
-- or changed from here.
-- Not checked in game yet: which of these frames Forever has. One that isn't there gets no tab.
ns:Register("gameButton", "groupfinder", {
    order = 45,
    -- The window first (retail's, then classic's), then the lists inside them should the window go by
    -- another name: the tab stands on the top edge of the window the frame belongs to either way.
    frames = { "PVEFrame", "LFGParentFrame", "LFGListFrame", "LFGBrowseFrame" },
    label = "Flow Dungeon Map",
    icon = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\DungeonKey",
    tip = "The map of the dungeon you're in, or of your next dungeon run, with its bosses and their loot. "
        .. "With neither, pick a dungeon from the list.",
    isOpen = function()
        local DM = ns.dungeonMap
        local f = DM and DM._Frame and DM._Frame()
        return f and f:IsShown()
    end,
    click = function()
        local DM = ns.dungeonMap
        local f = DM._Frame and DM._Frame()
        if f and f:IsShown() then f:Hide() else DM:Show() end
    end,
})
