-------------------------------------------------------------------------------
-- Flow - Nav/GameFocus.lua
-- "Only this quest" from the game's own quest list (26.53.125).
--
-- "If I right click and say focus, what would be cool is if it cleared my custom route and then just took me there."
--
-- The game says which quest it follows (C_SuperTrack, SUPER_TRACKING_CHANGED), not who asked for it: it changes too when
-- a quest is taken, handed in or moves on, at a login, at a click on a quest's mark, and each time Flow puts the game's
-- pin on your next step (GamePin.lua). Changing the route for one of those would be the worst thing Flow could do. What
-- tells your own choice apart is the menu Focus is in: the game lets an add-on look on as it opens (Menu.ModifyMenu, as
-- Tracking.lua does), and says which quest it's for. So:
--   the menu was opened on quest A, and the quest the game follows becomes A while that menu can still be the reason
--   (GF.SECS), with no news of any quest in that same moment (GF.QUIET) -> you pressed Focus.
-- Anything less sure does nothing. Flow only reads: it never calls or stands in for the game's functions here.
--
-- For what Flow can't tell (a client that names the menu differently: "--- only this quest" in the diagnostics says so)
-- the same menu gets Flow's own entry, and the quest's text in the map window gets a tab, "Only this quest", that needs no
-- right click.
-------------------------------------------------------------------------------

local _, ns = ...
local GF = {}
ns.gameFocus = GF
local OQ = ns.onlyQuest

GF.TAGS = { "MENU_QUEST_MAP_LOG_TITLE", "MENU_QUEST_OBJECTIVE_TRACKER" }   -- the game's names for its two quest menus
GF.SECS = 30      -- how long an open menu can be the reason
GF.QUIET = 0.5    -- a quest taken, handed in or moved on this close to it: the game's own doing
GF.seen = {}      -- [tag] = how often it was opened, for the diagnostics

-- Pure: did you press Focus? menu: { id, at } (the last one opened), id: the quest followed now, was: the one before,
-- now: the time, news: when a quest last changed (nil: not yet)
function GF.Judge(menu, id, was, now, news)
    if not (menu and id and menu.id == id) or id == was then return false end
    if now - menu.at > GF.SECS then return false end
    return not (news and now - news <= GF.QUIET)
end
-- Pure: which quest a menu is for: what the game hands the menu, else the button it was opened on.
function GF.QuestOf(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "table" then
            local id = ns.api.Safe(v.questID) or ns.api.Safe(v.id)
            if type(id) == "number" and id > 0 then return id end
        end
    end
    return nil
end

function GF.Opened(tag, owner, root, context)
    GF.seen[tag] = (GF.seen[tag] or 0) + 1
    local id = GF.QuestOf(context, owner)
    GF.menu = id and { id = id, at = GetTime() } or nil
    if not id then GF.noQuest = tag return end
    if root and root.CreateButton then
        if root.CreateDivider then root:CreateDivider() end
        root:CreateButton("Flow: " .. OQ.Item(id).text, function() OQ.Toggle(id) end)
    end
end
function GF.Hook()
    local GM = _G.Menu
    if GF.hooked or not (GM and GM.ModifyMenu) then return false end
    local all = true
    for _, tag in ipairs(GF.TAGS) do
        local ok, err = pcall(GM.ModifyMenu, tag, function(owner, root, context) GF.Opened(tag, owner, root, context) end)
        if not ok then all = false; ns:Log("nav", "the game's quest menu: " .. tostring(err)) end
    end
    GF.hooked = all
    return all
end

-- The game follows another quest now. id: which (nil: none)
function GF.Changed(id, now)
    local was = GF.was
    GF.was = id
    if not GF.Judge(GF.menu, id, was, now, GF.news) then return false end
    GF.menu = nil
    ns:Log("nav", "you pressed Focus on quest " .. id .. " in the game's quest list")
    if not OQ.Is(id) then OQ.Start(id) end
    return true
end
ns:On("SUPER_TRACKING_CHANGED", function() GF.Changed(ns.mapOverlay.GameQuest(), GetTime()) end)
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    ns:On(ev, function() GF.news = GetTime() end)
end
ns:OnLoad(function() GF.Hook() end)
ns:Register("testAside", "the game's Focus", { of = function() return GF end, none = { "menu", "was", "news" } })

-- A way in with no right click: on the map window while a quest's text is open.
ns:Register("gameButton", "onlyquest", {
    order = 42, frames = { "QuestMapFrame.DetailsFrame" }, beside = "dungeonsmap", above = true, action = true,
    needsWindow = true,   -- (it's about the quest whose text is open: with none, a click has nothing to do)
    label = OQ.WORDS, icon = "Interface\\Icons\\INV_Misc_Map_01",
    tip = OQ.TIP .. " Click again: " .. OQ.BACK:lower() .. ".",
    isOpen = function() return OQ.Is(ns.mapOpen.TextShown()) end,
    click = function()
        local id = ns.api.Safe(ns.mapOpen.TextShown())
        if type(id) == "number" then OQ.Toggle(id) end
    end,
})

function GF.Lines()
    local seen = {}
    for _, tag in ipairs(GF.TAGS) do seen[#seen + 1] = tag .. " " .. (GF.seen[tag] and ("opened " .. GF.seen[tag] .. " time(s)") or "not opened yet, or named differently here") end
    return { string.format("the game's Focus: its quest menus %s: %s%s", GF.hooked and "can be read" or "can't be read on this client",
        table.concat(seen, "; "), GF.noQuest and ("; no quest found in " .. GF.noQuest) or "") }
end
