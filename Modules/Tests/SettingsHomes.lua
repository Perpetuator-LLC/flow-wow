-- Self-tests: each setting lives on its window or says why it's general (Modules/SettingsHomes.lua, Settings.lua).
local _, ns = ...

ns:Register("test", "settings: every setting has a window or a reason to be general", function(t)
    local S = ns.settings
    local missing, badHome = {}, {}
    for _, def in ipairs(S.extraChecks) do
        local home, why = S.Home(def), S.General(def)
        if not home and not why then missing[#missing + 1] = tostring(def.label) end
        if home and not S.HOMES[home] then badHome[#badHome + 1] = tostring(def.label) .. " -> " .. tostring(home) end
    end
    t:eq(#missing, 0, "no window and no reason: " .. table.concat(missing, "; "))
    t:eq(#badHome, 0, "a window Flow doesn't know (add it to S.HOMES): " .. table.concat(badHome, "; "))
    t:eq(S.Home({ label = "x", window = { "tracker", "arrow" } }), "tracker", "several windows: the first is its home")
    t:eq(S.Home({ label = "Self button beside Flow's icon", general = "it is" }), nil, "a reason given on the tick keeps it general")
    t:eq(S.General({ label = "Show Questie's tracker" }), nil, "a tick with a window isn't general")
    t:ok(S.General({ label = "The Flow key skins a looted corpse" }) ~= nil, "a far-reaching tick says why it stays")
end)

ns:Register("test", "click: a window's menu opens Flow Settings at its own settings", function(t)
    local S = ns.settings
    local rows = S.WindowRows({ { label = "Show Questie's tracker", get = function() return true end, set = function() end } }, "tracker", "")
    local tick, open
    for _, it in ipairs(rows) do
        if it.setting == "tracker" then tick = it end
        if it.openFor == "tracker" then open = it end
    end
    t:ok(tick ~= nil, "a tick whose home is the window is in its menu, without naming the window itself")
    t:ok(open ~= nil and open.text:find("Flow Tracker", 1, true) ~= nil, "the menu ends with its settings in Flow Settings")
    if open then
        local asked
        local old = S.OpenFor
        S.OpenFor = function(_, w) asked = w return true end
        local ok = pcall(open.func)
        S.OpenFor = old
        t:ok(ok and asked == "tracker", "click: Flow Settings opens at Flow Tracker's part")
    end
    t:ok(S.HomeOfTitle("Flow Banker") == "banker", "a view's title finds its home (its title bar gets the cog)")
    t:eq(S.HomeOfTitle("Flow Copy"), nil, "a view with no settings of its own: no cog")
    local homes = S.HomesInUse()
    t:ok(#homes >= 8, "several windows hold settings now (" .. #homes .. ")")
    -- The cog on a title bar, clicked as a click would.
    local f = CreateFrame("Frame")
    local bar = ns.theme:TitleBar(f, "Flow Banker")
    t:ok(bar.settingsCog ~= nil and bar.settingsHome == "banker", "Flow Banker's title bar has the cog")
    if bar.settingsCog then
        local asked
        local old = S.OpenFor
        S.OpenFor = function(_, w) asked = w return true end
        local ok = pcall(bar.settingsCog:GetScript("OnClick"), bar.settingsCog)
        S.OpenFor = old
        t:ok(ok and asked == "banker", "click: the cog opens Flow Settings at Flow Banker's part")
    end
    f:Hide()
end)
