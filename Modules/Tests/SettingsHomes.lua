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
    t:eq(S.Home({ label = "Minimap frame is a thin ring" }), "minimap", "the minimap's frame: on the minimap")
    t:eq(S.Home({ label = "Shift+right-click the minimap for Flow's minimap options" }), "minimap", "and its menu")
    t:eq(S.Home({ label = "Boss drops: only what your class can use, other specs faded" }), "dungeonmap", "a boss's drops: Flow Dungeon Map")
    t:eq(S.Home({ label = "x", window = { "tracker", "arrow" } }), "tracker", "several windows: the first is its home")
    t:eq(S.Home({ label = "Self button beside Flow's icon", general = "it is" }), nil, "a reason given on the tick keeps it general")
    t:eq(S.General({ label = "Show Questie's tracker" }), nil, "a tick with a window isn't general")
    t:ok(S.General({ label = "The Flow key skins a looted corpse" }) ~= nil, "a far-reaching tick says why it stays")
end)

-- Runs fn with one of Flow's own functions stood in for, and puts it back whatever happens.
local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
-- What ns.menu:Open was asked to show while fn ran: its rows and its options.
local function opened(fn)
    local items, opts
    with(ns.menu, "Open", function(_, list, o) items, opts = list, o return true end, fn)
    return items, opts
end
local function byText(items, text)
    for _, it in ipairs(items or {}) do if it.text and ns.settings.Plain(it.text) == text then return it end end
end

-- (26.53.210) "Everything else should be right-click what you see and edit it": nothing that left Flow's page is lost.
ns:Register("test", "settings: what isn't on Flow's page is in the menu of the thing it's about", function(t)
    local S = ns.settings
    local lost, menus = {}, {}
    for _, def in ipairs(S.extraChecks) do
        local home = S.Home(def)
        if home and S.HOMES[home] and not S.HOMES[home].onPage then
            if not menus[home] then
                menus[home] = {}
                for _, it in ipairs(S.HomeRows(home)) do
                    if it.func then
                        if it.text then menus[home][it.text] = true end
                        if it.same then menus[home][it.same] = true end
                    end
                end
            end
            if not menus[home][def.label] then lost[#lost + 1] = tostring(def.label) .. " (" .. home .. ")" end
        end
    end
    t:eq(#lost, 0, "a setting with no row in its thing's menu: " .. table.concat(lost, "; "))
    for key, h in pairs(S.HOMES) do
        t:ok(h.onPage or type(h.where) == "string", key .. ": says how you get to its menu (where)")
    end
end)

ns:Register("test", "settings: every row on Flow's page says why it's global", function(t)
    local S = ns.settings
    local page = S._Build("use")
    t:ok(page ~= nil and #(page.ownRows or {}) > 0, "the page builds")
    for i, r in ipairs(page and page.ownRows or {}) do
        t:ok(type(r.why) == "string" and r.why ~= "", "row " .. i .. " (" .. tostring(r.group) .. ") says why it's here: a setting of one thing goes on that thing")
    end
    local silent = {}
    for _, g in ipairs(S.GROUPS) do
        for _, def in ipairs(S.ExtrasFor(g.key, "use")) do if not S.General(def) then silent[#silent + 1] = tostring(def.label) end end
    end
    t:eq(#silent, 0, "ticks on the page without a reason (general in SettingsHomes.lua, or a home): " .. table.concat(silent, "; "))
    for _, def in ipairs(S.ShowChecks()) do t:ok(S.Home(def) ~= nil, "under What Flow shows, and in its own menu: " .. tostring(def.label)) end
    for label in pairs(S.SHOWS) do
        local found = false
        for _, def in ipairs(S.ShowChecks()) do found = found or def.label == label end
        t:ok(found, "What Flow shows names a tick there is: " .. label)
    end
    S._Build()
end)

ns:Register("test", "settings: a thing's menu: everyday rows first, then its named sections, nothing twice", function(t)
    local S = ns.settings
    local function def(label, under) return { label = label, window = "tracker", under = under, get = function() return true end, set = function() end } end
    local own = { { title = true, text = "Mine" }, { text = "A", same = "The long words for A" }, { title = true, text = "Looks" }, { text = "B" } }
    local rows = S.WindowRows({ def("C"), def("D", "Looks"), def("E", "New part"), def("The long words for A"), def("B") }, "tracker", "x", own)
    local words = {}
    for _, it in ipairs(rows) do words[#words + 1] = (it.title and "#" or "") .. it.text end
    t:eq(table.concat(words, " "), "#Mine A C #Looks B D #New part E", "each tick in its section, the one a row stands for left out")
    with(S.HOMES.tracker, "rows", function() return { { title = true, text = "Mine" }, { text = "A", func = function() end }, { title = true, text = "Looks" }, { text = "B", func = function() end } } end, function()
        with(S, "extraChecks", {}, function()
            local sec = S.HomeSection("tracker", "Tracker")
            t:ok(sec[1].title and sec[1].text == "Tracker" and not sec[2].title, "as a section of a bigger menu: one title")
            t:ok(sec[4] and sec[4].caption and sec[4].disabled and sec[4].text == "Looks", "its own sections are grey headings in it")
        end)
    end)
end)

ns:Register("test", "click: a cog, and a right-click on a title bar, open that window's own menu", function(t)
    local S = ns.settings
    for _, title in ipairs({ "Flow Banker", "Flow Seller", "Flow Auctions", "Flow Quest Log" }) do
        local f = CreateFrame("Frame")
        local bar = ns.theme:TitleBar(f, title)
        local key = bar.settingsHome
        t:ok(bar.settingsCog ~= nil and key ~= nil, title .. " has the cog")
        if bar.settingsCog then
            local items, opts = opened(function() bar.settingsCog:GetScript("OnClick")(bar.settingsCog) end)
            t:ok(items and items[1].title and #items > 1, title .. ": the cog opens its settings")
            t:ok(opts and type(opts.again) == "function", title .. ": and it can be drawn again after a tick")
            local up, over = f:GetScript("OnMouseUp"), true
            with(bar, "IsMouseOver", function() return over end, function()
                t:ok(up ~= nil and opened(function() up(f, "RightButton") end) ~= nil, title .. ": a right-click on the bar does the same")
                t:ok(up ~= nil and opened(function() up(f, "LeftButton") end) == nil, title .. ": a left-click doesn't")
                over = false
                t:ok(up ~= nil and opened(function() up(f, "RightButton") end) == nil, title .. ": nor one elsewhere on the window")
            end)
            t:ok(not bar:IsMouseEnabled(), title .. ": the bar itself lets clicks through to what stands on it")
        end
        f:Hide()
    end
    t:eq(S.OpenMenu("no such thing"), false, "a thing Flow doesn't know: nothing opens")
end)

ns:Register("test", "click: Flow's bar on the quest window has its settings on a right-click and a cog", function(t)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(300, 300)
    local bar = ns.acceptBar.Build(f)
    t:ok(bar.head.settingsCog ~= nil and bar.head.settingsHome == "questwindow", "the cog, for its own home")
    local items = bar.head.settingsCog and opened(function() bar.head.settingsCog:GetScript("OnClick")(bar.head.settingsCog) end)
    t:ok(byText(items, "Turn in finished quests for you") and byText(items, "Accept every quest for you"), "what Flow does at an NPC, in its menu")
    local tick = byText(items, "Turn in finished quests for you")
    with(ns.db.quests, "autoTurnIn", nil, function()
        tick.func()
        t:eq(ns.autoTurnIn.TurnInOn(), false, "a click turns it off")
        tick.func()
        t:eq(ns.autoTurnIn.TurnInOn(), true, "and on")
    end)
    f:Hide()
end)

-- The search on Flow's page: what's on the thing itself is found, said where, and opened there.
ns:Register("test", "click: Flow Settings' search finds what's on the thing itself and opens it there", function(t)
    local S = ns.settings
    local page = S._Build("use")
    t:ok(page and page.search and page.findPanel, "the page has the search and the list under it")
    if not (page and page.findPanel) then return end
    local p = page.findPanel
    local list = { { label = "Alignment lines", home = "arrow", section = "More", text = "Alignment lines", synonyms = { "needle" }, groupWords = "The arrow" },
        { label = "On the page", home = "arrow", text = "On the page" } }
    local found = S.ElsewhereFind(list, { "needle" }, { ["On the page"] = true })
    t:ok(#found == 1 and found[1] == list[1], "found by its other words")
    t:eq(#S.ElsewhereFind(list, { "page" }, { ["On the page"] = true }), 0, "one the page has itself isn't listed twice")
    local many = {}
    for i = 1, S.FIND_MAX + 2 do many[i] = list[1] end
    local rows, more = S.FindRows(many)
    t:ok(#rows == S.FIND_MAX and more:find("2 more", 1, true) ~= nil, "a few, and how many more there are")
    p:Fill(found)
    t:ok(p:IsShown() and p.rows[1]:IsShown() and not p.rows[2]:IsShown(), "one row for one found")
    t:eq(p.rows[1].place:GetText(), "The arrow: right-click it, More", "it says where it is")
    local asked
    with(S, "OpenMenu", function(...) asked = { ... } return true end, function() p.rows[1]:GetScript("OnClick")(p.rows[1]) end)
    t:ok(asked and asked[1] == "arrow" and asked[2] == "More" and asked[3] == "Alignment lines", "a click opens that menu at that row")
    p:Fill()
    t:ok(not p:IsShown(), "an empty search: no list")
    -- The row asked for is gold, in the section it's in.
    local items, opts = opened(function() S.OpenMenu("seller", nil, "Flow Seller: auto-sell grey junk") end)
    local row = byText(items, "Flow Seller: auto-sell grey junk")
    t:ok(row and row.text:find("|cffffd200", 1, true) ~= nil, "the row you asked for is gold")
    t:ok(opts and opts.section == nil, "in the first section: nothing to pop out")
    S._Build()
end)

-- The sliders of the page, as a few choices on the map's button.
ns:Register("test", "click: the path's look on the world map: how strong it is and how close tracks join", function(t)
    local M, nav = ns.mapOverlay, ns.db.nav
    t:eq(table.concat(M.WithNow({ 10, 50 }, 50), " "), "10 50", "the choices, when yours is one")
    t:eq(table.concat(M.WithNow({ 10, 50 }, 30), " "), "10 30 50", "yours among them when it isn't")
    with(nav, "pathAlpha", 0.3, function()
        with(nav, "pathJoin", nil, function()
            with(M, "PathChanged", function() end, function()
                local now = byText(M.PathRows(), "30%")
                t:ok(now and now.checked, "an older choice is still shown, ticked")
                byText(M.PathRows(), "75%").func()
                t:near(nav.pathAlpha, 0.75, 1e-6, "a click sets the strength")
                byText(M.PathRows(), "24 yd").func()
                t:eq(nav.pathJoin, 24, "and how close tracks join")
                t:ok(byText(M.PathRows(), "24 yd").checked and byText(M.PathRows(), "30%") == nil, "both show it")
            end)
        end)
    end)
end)

ns:Register("test", "click: a window's menu opens Flow Settings at its own settings", function(t)
    local S = ns.settings
    local def = { label = "Show Questie's tracker", get = function() return true end, set = function() end }
    local tick, open
    for _, it in ipairs(S.WindowRows({ def }, "tracker", "")) do
        if it.setting == "tracker" then tick = it end
        open = open or it.openFor
    end
    t:ok(tick ~= nil, "a tick whose home is the window is in its menu, without naming the window itself")
    t:eq(open, nil, "its settings are all in its menu: no way to Flow's page (26.53.210)")
    for key, h in pairs(S.HOMES) do
        if h.onPage then
            open = nil
            for _, it in ipairs(S.WindowRows({}, key, "")) do if it.openFor == key then open = it end end
            t:ok(open ~= nil and open.text:find(h.title, 1, true) ~= nil, key .. ", still on the page: the way there")
            local asked
            if open then with(S, "OpenFor", function(_, w) asked = w return true end, open.func) end
            t:eq(asked, key, "click: Flow Settings opens at " .. h.title .. "'s part")
        end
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
    for _, w in ipairs({ { "buttons", "Flow Buttons" }, { "unitframes", "Flow Unit Frames" } }) do   -- (the ones still on the page)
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
