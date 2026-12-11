-- Self-tests for the one Flow button on the world map (Modules/Nav/MapButton.lua, 0.35.810).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- Every map layer's saved choice, to put back after a test clicks them.
local function keepLayers()
    local saved = { all = ns.db.nav.mapRoute, ticks = {} }
    for key, def in ns:Each("mapLayer") do saved.ticks[key] = ns.mapButton.Ticked(def) end
    return saved
end
local function putBack(saved)
    for key, on in pairs(saved.ticks) do
        local def = ns:Get("mapLayer", key)
        if def and ns.mapButton.Ticked(def) ~= on then pcall(def.set, on) end
    end
    ns.db.nav.mapRoute = saved.all
    pcall(ns.mapButton.Refresh)
end

-- "Questie has one button. Click it and all Questie's stuff is hidden ... right-click and you pick what you see."
ns:Register("test", "map button: the menu is built from the registry, in order, choices under their tick", function(t)
    local MB = ns.mapButton
    local sorted = MB.Sorted({ { key = "b", def = { order = 20 } }, { key = "a", def = { order = 20 } }, { key = "z", def = { order = 1 } },
                                { key = "m", def = {} } })
    t:eq(sorted[1].key .. sorted[2].key .. sorted[3].key .. sorted[4].key, "zabm", "by order, then name; no order: 50")
    local row = MB.LayerRow("route", { label = "Route", tip = "x" }, true)
    t:ok(row.checked == true and row.stay == true and row.text == "Route" and not row.indent, "a tick that keeps the menu open")
    local sub = MB.LayerRow("overview", { label = "One mark", under = "route" }, false, false)
    t:ok(sub.indent == true and sub.minor == true and sub.disabled == true, "a choice under a tick: indented, and greyed while that tick is off")
    t:ok(not MB.LayerRow("overview", { label = "One mark", under = "route" }, false, true).disabled, "and live while it's on")
    t:eq(MB.ViewRow("dungeonMap", { label = "Flow Dungeon Map" }).text, "Open Flow Dungeon Map", "a view: Open and its name")
    -- What the player asked for is registered: route, flight masters, walked paths; Flow Dungeon Map and Flow Quest Log.
    for _, key in ipairs({ "route", "flights", "paths", "zones" }) do
        local def = ns:Get("mapLayer", key)
        t:ok(def and type(def.get) == "function" and type(def.set) == "function" and def.label, "a tick: " .. key)
    end
    for _, key in ipairs({ "dungeonMap", "questLog" }) do
        local def = ns:Get("mapView", key)
        t:ok(def and type(def.open) == "function" and def.label:find("^Flow ") ~= nil, "a view, named Flow <Name>: " .. key)
    end
    for key, def in ns:Each("mapLayer") do
        if def.under then t:ok(ns:Get("mapLayer", def.under) ~= nil, key .. ": under a tick that exists") end
    end
    -- (0.35.816) "hover over it and it shows Flow and the version number; click it and it toggles everything"
    local tip = MB.TipLines("0.35.816")
    t:eq(#tip, 3, "three lines")
    t:eq(tip[1], "Flow 0.35.816", "the tooltip's title: Flow and its version")
    t:eq(tip[2], "Click: show or hide everything Flow draws on the map", "what a click does")
    t:eq(tip[3], "Right-click: choose what's shown", "what a right-click does")
end)

-- "It should just be a circle icon, a Flow button ... the same game-coloured circle as Questie's."
ns:Register("test", "map button: round, Flow's icon in the game's ring, no words on it", function(t)
    local MB = ns.mapButton
    if InCombatLockdown() or not WorldMapFrame then return end
    local b = MB.Button()
    if not b then t:ok(false, "no button") return end
    t:ok(pcall(b.Draw, b), "it draws")
    t:ok(b.round == true, "round")
    t:ok(b.mmRing and b.mmRing:IsShown() and b.mmGround and b.mmGround:IsShown(), "the game's tracking ring over a dark round ground")
    t:ok(b.GetHighlightTexture and b:GetHighlightTexture() ~= nil, "and the game's round highlight")
    t:ok(b.icon and b.icon:GetTexture() ~= nil and b.icon:IsShown(), "Flow's icon inside")
    t:near(b.icon:GetWidth(), b:GetWidth() * MB.ICON_SHARE, 0.5, "sized to sit inside the ring")
    local words = {}
    for _, r in ipairs({ b:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsShown() then
            local s = r:GetText()
            if s and s ~= "" then words[#words + 1] = s end
        end
    end
    t:eq(#words, 0, "no words on the button (they're in its tooltip): " .. table.concat(words, ", "))
    local saved = keepLayers()
    ns.db.nav.mapRoute = false
    pcall(b.Draw, b)
    t:ok(b.icon:IsDesaturated() and b.look and b.look.on == false, "hidden: the icon goes grey")
    ns.db.nav.mapRoute = nil
    pcall(b.Draw, b)
    t:ok(not b.icon:IsDesaturated(), "shown: in colour")
    putBack(saved)
end)

ns:Register("test", "click: pointing at the Flow button on the world map shows Flow, its version and what the clicks do", function(t)
    local MB = ns.mapButton
    if InCombatLockdown() or not WorldMapFrame then return end
    local b = MB.Button()
    if not b then t:ok(false, "no button") return end
    local ok = pcall(b:GetScript("OnEnter"), b)
    local owned = GameTooltip:IsOwned(b)
    local lines = {}
    for i = 1, GameTooltip:NumLines() do
        local fs = _G["GameTooltipTextLeft" .. i]
        lines[i] = fs and fs:GetText() or ""
    end
    pcall(b:GetScript("OnLeave"), b)
    t:ok(ok and owned, "its tooltip opens, beside the button")
    t:eq(lines[1], "Flow " .. tostring(ns.Version and ns.Version() or ""), "first: Flow and its version")
    t:eq(lines[2], "Click: show or hide everything Flow draws on the map", "then what a click does")
    t:eq(lines[3], "Right-click: choose what's shown", "and a right-click")
end)

ns:Register("test", "click: the Flow button on the world map hides everything Flow draws, and brings it back", function(t)
    local MB = ns.mapButton
    if InCombatLockdown() or not WorldMapFrame then return end
    local b = MB.Button()
    t:ok(b ~= nil and b:GetName() == "FlowMapButton" and b:GetParent() == WorldMapFrame, "one Flow button, on the world map")
    if not b then return end
    local saved = keepLayers()
    ns.db.nav.mapRoute = nil
    pcall(MB.Refresh)
    t:ok(MB.AllOn(), "on unless switched off")
    local ok = pcall(b:GetScript("OnClick"), b, "LeftButton")
    t:ok(ok and not MB.AllOn() and ns.db.nav.mapRoute == false, "a click: everything off, remembered")
    t:ok(not ns.mapFlights.Showing() and not ns.mapPaths.Showing(), "flight masters and walked paths aren't drawn")
    t:ok(not MB.Shows("route"), "nor the route")
    t:ok(b.look and b.look.on == false, "the button goes grey")
    t:ok(pcall(b:GetScript("OnEnter"), b), "its tooltip says what a click does")
    pcall(b:GetScript("OnLeave"), b)
    ok = pcall(b:GetScript("OnClick"), b, "LeftButton")
    t:ok(ok and MB.AllOn(), "another click: back")
    t:ok(MB.Shows("route") == MB.Ticked(ns:Get("mapLayer", "route")), "each layer as ticked again")
    -- /flow map off and on do the same.
    with(ns, "Print", function() end, function() ns.commands.map("off") end)
    t:ok(not MB.AllOn(), "/flow map off: the same switch")
    with(ns, "Print", function() end, function() ns.commands.map("on") end)
    t:ok(MB.AllOn(), "/flow map on: back")
    putBack(saved)
end)

ns:Register("test", "click: the Flow button's right-click opens its menu, and each tick runs", function(t)
    local MB = ns.mapButton
    if InCombatLockdown() or not WorldMapFrame then return end
    local b = MB.Button()
    if not b then t:ok(false, "no button") return end
    local saved = keepLayers()
    local got
    with(ns.menu, "Open", function(_, items) got = items; return true end, function()
        local ok = pcall(b:GetScript("OnClick"), b, "RightButton")
        t:ok(ok and type(got) == "table", "right-click: the menu opens")
    end)
    t:ok(MB.AllOn() == (saved.all ~= false), "right-click switches nothing")
    if type(got) ~= "table" then putBack(saved) return end
    t:ok(got[1].title and got[1].text:find("^Flow ") ~= nil, "titled with Flow and its version")
    local byLayer, byView, all = {}, {}, nil
    for _, it in ipairs(got) do
        if it.layer then byLayer[it.layer] = it end
        if it.view then byView[it.view] = it end
        if it.all then all = it end
    end
    for key in ns:Each("mapLayer") do t:ok(byLayer[key] ~= nil, "a tick for " .. key) end
    for key in ns:Each("mapView") do t:ok(byView[key] ~= nil, "an entry for " .. key) end
    -- Each tick runs: once to flip it, once to put it back.
    for key, it in pairs(byLayer) do
        local def = ns:Get("mapLayer", key)
        local was = MB.Ticked(def)
        if not it.disabled then
            local ok1 = pcall(it.func)
            local flipped = MB.Ticked(def) ~= was
            local ok2 = pcall(it.func)
            t:ok(ok1 and ok2 and flipped and MB.Ticked(def) == was, key .. ": ticks and unticks")
            if it.refresh then t:ok(pcall(it.refresh, it) and it.checked == was, key .. ": its tick follows") end
        end
    end
    -- Ticking one while everything is hidden shows Flow again: you want to see it.
    ns.db.nav.mapRoute = false
    local flights = ns:Get("mapLayer", "flights")
    local fwas = MB.Ticked(flights)
    if fwas then pcall(flights.set, false) end
    MB.SetLayer("flights", true)
    t:ok(MB.AllOn() and MB.Shows("flights"), "ticking one while all is hidden turns Flow on the map back on")
    t:ok(all and pcall(all.func) and not MB.AllOn(), "the menu's first tick: everything, as the click")
    -- The views: each one's open runs (stood in for, so nothing opens during the tests).
    for key, it in pairs(byView) do
        local def = ns:Get("mapView", key)
        local ran = 0
        with(def, "open", function() ran = ran + 1 end, function()
            local fresh = MB.ViewItem(key, def)
            t:ok(pcall(fresh.func) and ran == 1, key .. ": " .. tostring(it.text))
        end)
    end
    putBack(saved)
end)

ns:Register("test", "map button: one failing entry doesn't stop the menu opening", function(t)
    local MB = ns.mapButton
    local orig = MB.LayerItem
    local items
    with(MB, "LayerItem", function(key, def) if key == "flights" then error("broken on purpose") end return orig(key, def) end, function()
        items = MB.SafeMenuItems()
    end)
    local has = {}
    for _, it in ipairs(items or {}) do if it.layer then has[it.layer] = true end end
    t:ok(has.route and has.paths and not has.flights, "the others are there; the broken one is left out (and logged)")
    with(MB, "MenuItems", function() error("all broken") end, function() items = MB.SafeMenuItems() end)
    t:ok(items and items[2] and items[2].func == MB.Toggle, "the whole menu broken: still the on/off switch")
    t:ok(type(MB.Lines()[1]) == "string", "the diagnostics line builds")
end)

-- On Blizzard's world map: only Flow's own frame, a child of the map. No game function called, nothing of the
-- game's set, the map's quest panel left as it was.
ns:Register("test", "taint: the Flow button on the world map touches only Flow's own frames", function(t)
    local MB = ns.mapButton
    if InCombatLockdown() or not WorldMapFrame then return end
    local b = MB.Button()
    if not b then return end
    local q = QuestMapFrame
    local qWas = q and q:IsShown()
    local mapWas = WorldMapFrame:IsShown()
    local saved = keepLayers()
    with(ns.menu, "Open", function() return true end, function()
        pcall(b:GetScript("OnClick"), b, "LeftButton")
        pcall(b:GetScript("OnClick"), b, "LeftButton")
        pcall(b:GetScript("OnClick"), b, "RightButton")
    end)
    pcall(ns.mapOverlay.PlaceCorners)
    putBack(saved)
    t:eq(WorldMapFrame:IsShown(), mapWas, "the map is neither opened nor closed")
    if q then t:eq(q:IsShown(), qWas, "its quest panel is left as it was") end
    t:ok(issecurevariable("WorldMapFrame") ~= false, "the game's map global is untouched")
    t:ok(issecurevariable(WorldMapFrame, "ScrollContainer") ~= false, "and its scroll container")
    t:ok(issecurevariable("ShowUIPanel") ~= false and issecurevariable("HideUIPanel") ~= false, "the game's panel functions are untouched")
    t:ok(rawget(WorldMapFrame, "FlowMapButton") == nil and rawget(WorldMapFrame, "flowButton") == nil, "nothing of Flow's written on the map's own table")
end)

-- (0.35.827) "Use 4, three currents": Flow's logo on what stands for Flow itself.
ns:Register("test", "logo: Flow's logo is on the map button, the minimap button, Flow Tracker and Flow Router", function(t)
    local logo = ns.theme.LOGO
    t:ok(type(logo) == "string" and logo:find("Interface\\AddOns\\Flow\\Modules\\", 1, true) == 1 and not logo:find("%.tga$"),
        "an add-on texture path, doubled backslashes and no extension")
    -- What the game reports for the logo, read the same way as each place's (a path or a file number).
    local probe = UIParent:CreateTexture(nil, "BACKGROUND")
    probe:SetTexture(logo)
    local want = probe:GetTexture()
    probe:SetTexture(nil); probe:Hide()
    t:ok(want ~= nil, "the logo's file is there")
    -- (0.35.833: the map and minimap buttons' icons are masked round, and the game then names
    -- them "mask40": the test failed on that name, not on the picture. Read through IconFile,
    -- and a masked one by the file it was given.)
    local function has(tex, name)
        if not (tex and tex.GetTexture) then return end   -- (not made in this session: nothing to check)
        local got, byMask = ns.theme.IconFile(tex)
        t:eq(got, byMask and logo or want, name .. " shows Flow's logo")
    end
    t:eq(ns.mapButton.ICON, logo, "the world map's Flow button takes it")
    if not InCombatLockdown() and WorldMapFrame then
        local b = ns.mapButton.Button()
        has(b and b.icon, "the world map's Flow button")
    end
    has(_G.FlowAdviceButton and _G.FlowAdviceButton.icon, "the minimap button")
    has(_G.FlowTracker and _G.FlowTracker.header and _G.FlowTracker.header.icon, "Flow Tracker's title bar")
    has(_G.FlowMapRoute and _G.FlowMapRoute.header and _G.FlowMapRoute.header.icon, "Flow Router's title bar")
end)

-- (0.35.833) A round icon is masked, and the game names a masked texture by its mask ("mask40"),
-- not its file: ns.theme.IconFile reads back the file RoundIcon gave it, and an unmasked one
-- as the game names it.
ns:Register("test", "theme: a round icon says which picture it shows, masked or not", function(t)
    local T = ns.theme
    -- Pure: stand-in textures, the game's answer given.
    local function fake(name, file) return { GetTexture = function() return name end, flowFile = file } end
    t:eq(T.IconFile(fake("mask40", T.LOGO)), T.LOGO, "a masked icon reads as the file it was given")
    local _, byMask = T.IconFile(fake("mask7", T.LOGO))
    t:ok(byMask, "and says it was read by its mask")
    t:eq(T.IconFile(fake(12345, T.LOGO)), 12345, "an unmasked one reads as the game names it (a file number)")
    t:eq(T.IconFile(fake("mask40", nil)), "mask40", "a mask with no file kept: the game's own answer")
    t:eq(T.IconFile(nil), nil, "no texture: nothing")
    -- In the game: a real texture, masked the same way the buttons are.
    local tex = UIParent:CreateTexture(nil, "BACKGROUND")
    local ok, masked = pcall(T.RoundIcon, tex, T.LOGO)
    t:ok(ok, "RoundIcon runs: " .. tostring(masked))
    t:eq(tex.flowFile, T.LOGO, "it keeps the file on the texture")
    t:eq(tex.masked, masked and true or false, "and whether it's masked")
    if ok then
        local probe = UIParent:CreateTexture(nil, "BACKGROUND")
        probe:SetTexture(T.LOGO)
        local want = probe:GetTexture()
        probe:SetTexture(nil); probe:Hide()
        local got, byMask2 = T.IconFile(tex)
        t:eq(got, byMask2 and T.LOGO or want, "IconFile names the logo, however the game names the texture")
    end
    tex:SetTexture(nil); tex:Hide()
end)

-- "Can we make a separate button on the map for dungeons instead of it being in the same Flow menu button? Make it optional."
ns:Register("test", "map button: the Dungeons button is optional, off until ticked, and its menu row follows it", function(t)
    local MB = ns.mapButton
    with(ns.db.nav, "dungeonButton", nil, function()
        t:ok(not MB.DungeonButtonOn(), "off by default")
        local function row()
            for _, it in ipairs(MB.MenuItems()) do if it.text == "Dungeons button on the map" then return it end end
        end
        local r = row()
        t:ok(r ~= nil and r.checked == false and r.stay == true, "a tick in the Flow button's menu, unticked, keeping the menu open")
        r.func()
        t:ok(MB.DungeonButtonOn() and row().checked == true, "ticking turns it on")
        MB.SetDungeonButton(false)
        t:ok(not MB.DungeonButtonOn(), "and off again")
    end)
    t:ok(#MB.DungeonTipLines() >= 3, "its tooltip says what click and right-click do")
end)

ns:Register("test", "map button: the minimap Dungeons button is optional and off by default", function(t)
    local MB = ns.mapButton
    with(ns.db.nav, "dungeonMinimap", nil, function()
        t:ok(not MB.DungeonMinimapOn(), "off by default")
        local found
        for _, it in ipairs(MB.MenuItems()) do if it.text == "Dungeons button on the minimap" then found = it end end
        t:ok(found ~= nil and found.checked == false, "a tick in the Flow button's menu, unticked")
    end)
end)

-- (0.35.888, review of pull request 52) What a click on either Dungeons button does, a drag without the move key
-- keeps no place, and both are rows in Flow Settings beside the map's other ticks.
ns:Register("test", "click: the Dungeons buttons open Flow Dungeon Map, right-click its picker; a drag without the move key keeps no place", function(t)
    local MB = ns.mapButton
    local shown, picked = 0, 0
    local fake = { Show = function() shown = shown + 1 end, OpenPicker = function() picked = picked + 1 end }
    with(ns, "dungeonMap", fake, function()
        with(ns.db.nav, "dungeonMiniPoint", nil, function()
            local mini = MB.DungeonMinimap()
            t:ok(mini ~= nil, "the minimap button is made")
            local wasShown = mini:IsShown()
            local ok = pcall(mini:GetScript("OnClick"), mini, "LeftButton")
            t:ok(ok and shown == 1, "minimap button, click: Flow Dungeon Map")
            ok = pcall(mini:GetScript("OnClick"), mini, "RightButton")
            t:ok(ok and picked == 1, "minimap button, right-click: the dungeon picker")
            with(ns, "MoveKeyDown", function() return false end, function()
                pcall(mini:GetScript("OnDragStart"), mini)
                pcall(mini:GetScript("OnDragStop"), mini)
            end)
            t:eq(ns.db.nav.dungeonMiniPoint, nil, "a drag without the move key keeps no place")
            if not wasShown then mini:Hide() end
        end)
        local d = MB.DungeonButton()
        if d then
            local wasShown = d:IsShown()
            local ok = pcall(d:GetScript("OnClick"), d, "LeftButton")
            t:ok(ok and shown == 2, "map button, click: Flow Dungeon Map")
            ok = pcall(d:GetScript("OnClick"), d, "RightButton")
            t:ok(ok and picked == 2, "map button, right-click: the dungeon picker")
            if not wasShown then d:Hide() end
        end
    end)
    local rows = {}
    for _, row in ipairs(ns.settings.extraChecks or {}) do
        if row.label == "Dungeons button on the world map" or row.label == "Dungeons button on the minimap" then rows[#rows + 1] = row end
    end
    t:eq(#rows, 2, "both are rows in Flow Settings")
    for _, row in ipairs(rows) do
        t:ok(row.group == "route" and row.topic == "travel.map", row.label .. ": in Finding your way, filed under the map")
    end
    with(ns.db.nav, "dungeonButton", nil, function()
        local row
        for _, r in ipairs(rows) do if r.label == "Dungeons button on the world map" then row = r end end
        if row then
            t:ok(not row.get(), "the row reads off by default")
            row.set(true)
            t:ok(MB.DungeonButtonOn(), "ticking the row turns it on")
            row.set(false)
        end
    end)
end)
