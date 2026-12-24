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
    -- (26.52.36) A home never hangs on "(not checked in game yet)", which goes once it's checked.
    local moved = {}
    for _, def in ipairs(S.extraChecks) do
        local label = tostring(def.label)
        local plain = label:gsub("%s*%(not [^)]-yet%)%s*$", "")
        if plain ~= label then
            local d = { label = plain, window = def.window, general = def.general }
            if S.Home(d) ~= S.Home(def) or S.General(d) ~= S.General(def) then moved[#moved + 1] = label end
        end
    end
    t:eq(#moved, 0, "the same home without its \"(not checked in game yet)\": " .. table.concat(moved, "; "))
    t:eq(S.Home({ label = "Minimap frame is a thin ring" }), "map", "the minimap's frame: with the maps")
    t:eq(S.Home({ label = "Shift+right-click the minimap for Flow's minimap options" }), "map", "and its menu")
    t:eq(S.Home({ label = "Boss drops: only what your class can use, other specs faded" }), "dungeonmap", "a boss's drops: Flow Dungeon Map")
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

-- (26.51.6) A cog opens the game's Options at Flow's "On their windows" sub-page, scrolled to that window's
-- part and the part glowing: "Flow Router's cog opens the Flow Router settings", not the general page.
-- S.Open (Flow's own) is stood in for, so a test never opens the game's Options; the rest is the real code.
ns:Register("test", "click: a title bar's cog opens Flow Settings at that window's part, scrolled and lit", function(t)
    local S = ns.settings
    if InCombatLockdown() then t:ok(true, "(in a fight: Options don't open; runs again out of one)") return end
    t:eq(S.ScrollFor(-340), 330, "a part at y -340 comes to the top with a scroll of 330")
    t:eq(S.ScrollFor(5), 0, "a part at the very top needs no scroll")
    t:ok(not S.ScrolledTo(0, 330, 0), "a page not laid out yet (range 0) hasn't scrolled: try again")
    t:ok(S.ScrolledTo(330, 330, 900), "there")
    t:ok(S.ScrolledTo(200, 330, 200), "a part in the last screenful: the end of the page is as far as it goes")
    ns.db.settings = ns.db.settings or {}
    local keep = ns.db.settings.cogLast
    local oldOpen = S.Open
    for _, w in ipairs({ { "map", "Flow Router" }, { "seller", "Flow Seller" }, { "tracker", "Flow Tracker" } }) do
        local key, title = w[1], w[2]
        local f = CreateFrame("Frame")
        local bar = ns.theme:TitleBar(f, title)
        t:ok(bar.settingsCog ~= nil and bar.settingsHome == key, title .. "'s title bar has the cog, for its home " .. key)
        if bar.settingsCog then
            local asked
            S.Open = function(_, section) asked = section S.lastOpen = { section = section, sub = true, how = "test", ok = true } return true end
            local ok, err = pcall(bar.settingsCog:GetScript("OnClick"), bar.settingsCog)
            S.Open = oldOpen
            t:ok(ok, title .. ": the click runs (" .. tostring(err) .. ")")
            t:eq(asked, S.COG_PAGE, title .. ": asks the game for the \"On their windows\" sub-page")
            local rec = ns.db.settings.cogLast or {}
            t:eq(rec.window, key, title .. ": the click is recorded for the diagnostics, by its home")
            t:ok(rec.top ~= nil, title .. ": the page shown has its part (" .. tostring(rec.shown) .. ")")
            local page = S.CogPage()
            if page and rec.top then
                t:eq(page.homeTop[key], rec.top, title .. ": the part asked for is its own, on the page shown")
                t:ok(page.homeGlow and page.homeGlow:IsShown() and page.homeGlowKey == key, title .. ": its part glows")
                local _, _, _, _, gy = page.homeGlow:GetPoint(1)
                t:near(gy or 0, rec.top + 4, 0.01, title .. ": the glow lies over its part")   -- (the game keeps points as floats)
                t:eq(rec.want, S.ScrollFor(rec.top), title .. ": the scroll asked for brings its part to the top")
                local range = page.scroll:GetVerticalScrollRange() or 0
                t:near(page.scroll:GetVerticalScroll() or 0, math.min(rec.want, range), 1,
                    title .. ": scrolled to it as far as the page lets it now (range " .. range .. ")")
                page.homeGlow:Hide()
            end
        end
        f:Hide()
    end
    S.Open = oldOpen
    ns.db.settings.cogLast = keep
    t:eq(S.HomeOfTitle("Flow Copy"), nil, "a window with no settings of its own has no cog")
    local lines = S.CogLines()
    t:ok(#lines >= 2 and lines[1]:find("OpenToCategory", 1, true) ~= nil, "the diagnostics say what this client has and the last cog")
end)

ns:Register("test", "taint: a cog opens the game's Options without touching the game's own", function(t)
    local function secure(tbl, name)
        if not issecurevariable then return true end
        if tbl then return tbl[name] == nil or (issecurevariable(tbl, name) and true or false) end
        return _G[name] == nil or (issecurevariable(name) and true or false)
    end
    t:ok(secure(nil, "Settings") and secure(nil, "SettingsPanel") and secure(nil, "ShowUIPanel") and secure(nil, "HideUIPanel"),
        "Flow assigns none of the game's Options globals")
    t:ok(Settings == nil or (secure(Settings, "OpenToCategory") and secure(Settings, "RegisterCanvasLayoutSubcategory")),
        "Settings.OpenToCategory and RegisterCanvasLayoutSubcategory are still the game's own")
    t:ok(secure(nil, "InterfaceOptionsFrame_OpenToCategory"), "the older client's opener too")
end)
