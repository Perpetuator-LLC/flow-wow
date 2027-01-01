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
    t:ok(S.General({ label = "Short item tooltips (hold Ctrl for everything)" }) ~= nil, "a far-reaching tick says why it stays")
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
        if home and S.HOMES[home] then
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
        t:ok(type(h.where) == "string" or h.hud and ns:Get("editPane", h.hud) ~= nil, key .. ": says how you get to its menu (where), or its tab of Flow HUD")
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

ns:Register("test", "click: a window's cog asks for that window's own settings", function(t)
    local S = ns.settings
    local def = { label = "Show Questie's tracker", get = function() return true end, set = function() end }
    local tick, open
    for _, it in ipairs(S.WindowRows({ def }, "tracker", "")) do
        if it.setting == "tracker" then tick = it end
        open = open or it.openFor
    end
    t:ok(tick ~= nil, "a tick whose home is the window is in its menu, without naming the window itself")
    t:eq(open, nil, "its settings are all in its menu: no way to Flow's page (26.53.210)")
    t:ok(S.HomeOfTitle("Flow Banker") == "banker", "a view's title finds its home (its title bar gets the cog)")
    t:eq(S.HomeOfTitle("Flow Copy"), nil, "a view with no settings of its own: no cog")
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
        t:ok(ok and asked == "banker", "click: the cog asks for Flow Banker's settings")
    end
    f:Hide()
end)

-- (26.53.226) The buttons, cooldowns, buffs, unit frames and nameplates: a tab each of Flow HUD, and off Flow's page.
local HUD = { "buttons", "cooldowns", "buffs", "unitframes", "plates" }
ns:Register("test", "settings: what has a tab of Flow HUD isn't on Flow's page, but for what switches it on", function(t)
    local S = ns.settings
    local hud, n = {}, 0
    for _, key in ipairs(HUD) do
        hud[key] = true
        t:ok((S.HOMES[key] or {}).hud ~= nil, key .. ": its home is a tab")
    end
    for _, filing in ipairs({ "use", "subject" }) do
        local has = {}
        for _, r in ipairs(S._Build(filing).searchRows) do has[r.label] = true end
        for _, def in ipairs(S.extraChecks) do
            if hud[S.Home(def)] then
                n = n + 1
                t:eq(has[S.Plain(def.label)] or has[def.label] or false, S.Shows(def), def.label .. " (" .. filing .. "): on the page only under What Flow shows")
            end
        end
        for _, d in ipairs(ns.keyRules.OWN) do t:ok(not has[d.label], d.label .. ": under Key rules, not on the page") end
        t:ok(not has["Show Flow Buffs"] and not has["Show the cooldown row"], filing .. ": nor the rows of their menus")
    end
    t:ok(n > 80, n .. " looked at")
    for _, label in ipairs({ "Cooldowns", "List my buffs and their time left", "Flow Unit Frames", "Flow's own slim nameplates" }) do
        t:ok(S.SHOWS[label], label .. ": can be switched on where you look for what Flow shows")
    end
    S._Build()
end)

ns:Register("test", "settings: a tab's line and the tick it stands for are one setting", function(t)
    local S = ns.settings
    local by = {}
    for _, def in ipairs(S.extraChecks) do by[def.label] = def end
    for key, same in pairs(S.HUD_SAME) do
        local rows = {}
        for _, it in ipairs(S.HomeRows(key)) do if it.same then rows[it.same] = it end end
        for line, label in pairs(same) do
            if label then
                t:ok(by[label] ~= nil and S.Home(by[label]) == key, label .. ": a tick, and its home is " .. key)
                t:ok(rows[label] ~= nil, line .. ": a line of that tab (renamed? S.HUD_SAME names them by key)")
                if by[label] and rows[label] then t:eq(rows[label].checked, by[label].get() and true or false, label .. ": both say the same") end
            end
        end
    end
    local on, pick = false, "a"
    local rows = S.LineRows({ { head = "Words" }, { label = "Two", options = { { "a", "A" }, { "b", "B" } }, get = function() return pick end, set = function(v) pick = v end },
        { label = "Hide", ticks = { { key = "x", label = "X", get = function() return on end, set = function(v) on = v end }, { key = "show", label = "Sample", get = function() return on end, set = function() end } } } },
        { x = "The long words for X", show = false })
    t:ok(#rows == 3 and rows[1].checked and not rows[2].checked and rows[1].choice == "Two", "a line of choices: a round mark each, the one in use lit")
    t:ok(rows[3].text == "Hide: X" and rows[3].same == "The long words for X", "a tick with its line's name; what only changes the sample is left out")
    rows[2].func(); rows[3].func()
    t:ok(pick == "b" and on, "each does what the tab's does")
end)

ns:Register("test", "click: what the search finds in Flow HUD, and a cog, open it there", function(t)
    local S, B, V = ns.settings, ns.buttons, ns.buttonsView
    local key, at, job
    local function ask(...)
        local args = { ... }
        key, at, job = nil, nil, nil
        with(ns.editPanes, "Show", function(k, a) key, at = k, a return true end, function()
            with(V, "SetOptions", function(j) job = j end, function() t:ok(S.OpenMenu(unpack(args)) == true, tostring(args[1]) .. " opens") end)
        end)
    end
    for _, home in ipairs(HUD) do
        ask(home)
        t:eq(key, S.HOMES[home].hud, home .. ": at its tab")
    end
    with(ns.editPanes, "Show", function(k) key = k end, function() S:OpenFor("buffs") end)
    t:eq(key, "buffs", "and so does what asks for its settings (a cog, its menu)")
    ask("buttons", "Key rules", "Start auto attack at the pull")
    t:eq(at, "keys", "a rule for the keys: the tab Key rules")
    ask("buttons", "All buttons", "The same buttons on every character")
    t:eq(at, "all", "what holds for all of them: All buttons")
    with(B, "Count", function() return 3 end, function()
        ask("buttons", "When a button shows", "Button 3 always shows")
        t:eq(at, 3, "when button 3 shows: button 3")
        ask("buttons", "When a button shows", "Button 4 always shows")
        t:eq(at, 3, "one you don't have: the last you do")
        local heal = ns:Get("buttonJob", "heal")
        with(B, "Has", function(b, j) return b == 2 and j == "heal" end, function() ask("buttons", heal.name, "Tune heals from your own fights") end)
        t:ok(at == 2 and job == "heal", "a job's: the button that has it, with its options open")
        with(B, "Has", function() return false end, function() ask("buttons", heal.name, "Tune heals from your own fights") end)
        t:ok(at == "all" and job == nil, "a job on no button: All buttons")
    end)
    -- Found from the page, with the words of where it is.
    local function find(words, label)
        for _, e in ipairs(S.ElsewhereFind(S.Elsewhere(), S.SearchWords(words), {})) do if e.label == label then return e end end
    end
    local e = find("auto attack", "Start auto attack at the pull")
    t:eq(e and S.WhereText(e.home, e.section), "Flow HUD, Buttons: Key rules", "the search finds a rule for the keys and says where")
    e = find("threat badge", "Threat: A badge instead")
    t:eq(e and S.WhereText(e.home, e.section), "Flow HUD, Nameplates", "a tick of the nameplates, by its old words too")
    t:ok(find("icon size", "Icon size") ~= nil and find("heal yourself", "Heal yourself: hold") ~= nil, "and the lines of choices")
    -- The way in from the page itself.
    local page = S._Build("use")
    t:ok(page.hudButton ~= nil, "Flow HUD... stands with the keys")
    with(ns.editPanes, "Show", function(k) key = k end, function() key = nil; page.hudButton:GetScript("OnClick")(page.hudButton) end)
    t:eq(key, "buttons", "a click opens it at Buttons")
    S._Build()
end)

ns:Register("test", "settings: a page scrolls to a part as soon as the game has laid it out", function(t)
    local S = ns.settings
    t:eq(S.ScrollFor(-340), 330, "a part at y -340 comes to the top with a scroll of 330")
    t:eq(S.ScrollFor(5), 0, "a part at the very top needs no scroll")
    t:ok(not S.ScrolledTo(0, 330, 0), "a page not laid out yet (range 0) hasn't scrolled: try again")
    t:ok(S.ScrolledTo(330, 330, 900), "there")
    t:ok(S.ScrolledTo(200, 330, 200), "a part in the last screenful: the end of the page is as far as it goes")
end)

ns:Register("test", "taint: Flow Settings opens the game's Options without touching the game's own", function(t)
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
