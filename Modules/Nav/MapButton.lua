-------------------------------------------------------------------------------
-- Flow - Nav/MapButton.lua
-- One Flow button on the world map (0.35.810).
--
-- "On the world map, Questie has one button. Click it and all Questie's stuff
-- is hidden, click again and it's back, right-click and you pick what you see.
-- Flow should do the same ... Make it one button, just 'Flow', with its version
-- on it like Questie has." There were four round switches in the map's top
-- left corner: the route, flight masters, walked paths, Flow Dungeon Map.
--
-- Now one button there, at the top of Flow's part of that column: round, in
-- the game's minimap-button style, Flow's icon in it (0.35.816; it was a wide
-- block with Flow's arrow, "Flow" and its version: those are its tooltip now).
--   Click: everything Flow draws on the world map on or off (the route, its
--     steps and areas, your waypoint, flight masters, walked paths, the zone
--     card, the hearthstone's dot). Remembered (nav.mapRoute, the switch
--     /flow map on|off always set; shared by your characters).
--   Right-click: a menu with a tick for each thing Flow draws, and the Flow
--     views that go with the map (Flow Dungeon Map, Flow Quest Log, Flow Router).
-- The old switches' settings are the ticks' settings, so everyone keeps their
-- choices. No "Flow Dungeons" tab on top of the map: one button keeps it clean.
--
-- Registries (add one from any file; the menu is built from them):
--   ns:Register("mapLayer", "flights", {
--       order = 20,                  -- place in the menu
--       label = "Flight masters", tip = "...",
--       get = function() return on end, set = function(on) ... end,
--       under = "route",             -- optional: a choice under another tick (indented)
--       refresh = function() ... end,-- optional: the Flow button turned on or off: show or hide what you drew
--   })
--   ns:Register("mapView", "dungeonMap", {
--       order = 10, label = "Flow Dungeon Map", tip = "...",
--       open = function() ... end,   -- the menu's "Open <label>"
--   })
-- A layer that draws checks ns.mapButton.AllOn() (or MB.Shows(key)) before drawing.
--
-- Flow's own frame, a child of the map window, like Flow's other map pieces:
-- it never moves, shows, hides or calls anything of the game's map, so the
-- map's own buttons can't be blocked by it.
-------------------------------------------------------------------------------

local _, ns = ...
local MB = {}
ns.mapButton = MB

-- Everything Flow draws on the world map: on unless switched off.
function MB.AllOn() return not (ns.db and ns.db.nav and ns.db.nav.mapRoute == false) end

-- The Dungeons button (optional, off until you tick it in the Flow button's menu): its own round button under
-- the Flow one, for the dungeon maps, so they need no trip through the menu. nav.dungeonButton.
function MB.DungeonButtonOn() return (ns.db and ns.db.nav and ns.db.nav.dungeonButton == true) or false end
-- The same button on the minimap's rim (optional too, off until ticked): nav.dungeonMinimap. Drag it with
-- the move key held; where you drop it is kept (nav.dungeonMiniPoint).
MB.MINI_ANGLE = 250
function MB.DungeonMinimapOn() return (ns.db and ns.db.nav and ns.db.nav.dungeonMinimap == true) or false end
function MB.SetDungeonMinimap(on)
    ns.db.nav.dungeonMinimap = on and true or false
    if on then MB.DungeonMinimap():Show() elseif MB.miniButton then MB.miniButton:Hide() end
end
function MB.DungeonMinimap()
    if MB.miniButton then return MB.miniButton end
    local b = CreateFrame("Button", "FlowDungeonMiniButton", UIParent)
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local p = ns.db.nav.dungeonMiniPoint
    local mm = _G.Minimap
    local x, y
    if ns.advisor and ns.advisor.MinimapSpot and mm and mm.GetWidth then x, y = ns.advisor.MinimapSpot(mm:GetWidth(), MB.MINI_ANGLE) end
    if p then b:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif mm and x then b:SetPoint("CENTER", mm, "CENTER", x, y)
    else b:SetPoint("CENTER", UIParent, "CENTER", 52, -190) end
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetSize(24, 24)
    b.back:SetPoint("CENTER")
    b.back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    b.back:SetVertexColor(0, 0, 0, 0.85)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(19, 19)
    b.icon:SetPoint("CENTER")
    ns.theme.RoundIcon(b.icon, MB.DUNGEON_ICON)
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetSize(52, 52)
    b.ring:SetPoint("TOPLEFT", -1, 1)
    b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetSize(28, 28)
    b.hl:SetPoint("CENTER")
    b.hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.hl:SetBlendMode("ADD")
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        if ns.MoveKeyDown and ns.MoveKeyDown() and ns.MovableNow(self) then self:StartMoving(); self.moving = true end   -- (26.51.47: in a fight too)
    end)
    -- Only a real move is kept: a drag without the move key never moved it, and its point is still the
    -- minimap's, which read back against UIParent would put it somewhere else at the next login.
    b:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        local a, _, r, px, py = self:GetPoint()
        ns.db.nav.dungeonMiniPoint = { a, r, px, py }
        if ns.screenChange then ns.screenChange.AfterDrag(self) end   -- (the game keeps no copy of its own)
    end)
    -- Put back where you left it after login and when the screen changes, as the Flow minimap button is.
    if ns.Placed then
        ns.Placed(b, function()
            local q = ns.db.nav.dungeonMiniPoint
            if q then b:ClearAllPoints(); b:SetPoint(q[1], UIParent, q[2], q[3], q[4]) end
        end)
    end
    b:Hide()   -- (made hidden: SetDungeonMinimap and the login timer show it when it's ticked)
    b:SetScript("OnClick", function(_, mouse)
        local DM = ns.dungeonMap
        if not DM then return end
        if mouse == "RightButton" then pcall(DM.OpenPicker, DM) else pcall(DM.Show, DM) end
    end)
    b:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_LEFT")
        for i, line in ipairs(MB.DungeonTipLines()) do
            if i == 1 then GameTooltip:AddLine(line, 1, 0.82, 0)
            else GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    MB.miniButton = b
    return b
end

function MB.SetDungeonButton(on)
    ns.db.nav.dungeonButton = on and true or false
    if MB.dungeonButton then
        if on then MB.dungeonButton:Show() else MB.dungeonButton:Hide() end
    end
end

-- Pure: a registry kind's entries in menu order ({ key, def }); `list` for the tests.
function MB.Sorted(list)
    table.sort(list, function(a, b)
        local ao, bo = a.def.order or 50, b.def.order or 50
        if ao ~= bo then return ao < bo end
        return tostring(a.key) < tostring(b.key)
    end)
    return list
end
function MB.List(kind)
    local out = {}
    for key, def in ns:Each(kind) do out[#out + 1] = { key = key, def = def } end
    return MB.Sorted(out)
end

-- A layer's own tick (true/false; an error reads as off).
function MB.Ticked(def)
    if not (def and def.get) then return false end
    local ok, on = pcall(def.get)
    return ok and on and true or false
end
-- Is a layer drawn now: ticked, and the Flow button on.
function MB.Shows(key)
    return MB.AllOn() and MB.Ticked(ns:Get("mapLayer", key))
end

local button

-- Every layer brought in line with the switch (one failing doesn't stop the rest).
function MB.Refresh()
    for _, e in ipairs(MB.List("mapLayer")) do
        if e.def.refresh then
            local ok, err = pcall(e.def.refresh)
            if not ok then ns:Log("map", "the Flow button: " .. tostring(e.key) .. " didn't follow: " .. tostring(err)) end
        end
    end
    if button then pcall(button.Draw, button) end
end
function MB.SetAll(on)
    ns.db.nav.mapRoute = on and true or false
    MB.Refresh()
end
function MB.Toggle() MB.SetAll(not MB.AllOn()) end
-- One tick. Ticking something on while the Flow button is off turns it on too: you want to see it.
function MB.SetLayer(key, on)
    local def = ns:Get("mapLayer", key)
    if not (def and def.set) then return false end
    local ok, err = pcall(def.set, on and true or false)
    if not ok then ns:Log("map", "the Flow button: " .. tostring(key) .. ": " .. tostring(err)) end
    if on and not MB.AllOn() then MB.SetAll(true) end
    if button then pcall(button.Draw, button) end
    return ok
end

-------------------------------------------------------------------------------
-- The right-click menu
-------------------------------------------------------------------------------

-- Pure: a layer's row. on: its tick; parentOn: the tick it's under (nil: none).
function MB.LayerRow(key, def, on, parentOn)
    local under = def.under ~= nil
    return { text = tostring(def.label or key), tip = def.tip, checked = on and true or false, stay = true,
             indent = under or nil, minor = under or nil, disabled = (under and parentOn == false) or nil, layer = key }
end
function MB.LayerItem(key, def)
    local function parentOn()
        if not def.under then return nil end
        return MB.Ticked(ns:Get("mapLayer", def.under))
    end
    local it = MB.LayerRow(key, def, MB.Ticked(def), parentOn())
    it.func = function() MB.SetLayer(key, not MB.Ticked(def)) end
    it.refresh = function(row)
        row.checked = MB.Ticked(def)
        local p = parentOn()
        row.disabled = (def.under and p == false) or nil
    end
    return it
end
-- Pure: a view's row.
function MB.ViewRow(key, def)
    return { text = "Open " .. tostring(def.label or key), tip = def.tip, view = key }
end
function MB.ViewItem(key, def)
    local it = MB.ViewRow(key, def)
    it.func = function() def.open() end
    return it
end

-- Every row; one failing entry is logged and left out, and the menu still opens.
function MB.MenuItems()
    local items = { { title = true, text = "Flow " .. tostring(ns.Version and ns.Version() or "") .. " on the world map" } }
    items[#items + 1] = { text = "Show Flow on the map", checked = MB.AllOn(), stay = true, all = true,
        tip = "Everything below at once: the same as a click on the Flow button.",
        func = MB.Toggle, refresh = function(row) row.checked = MB.AllOn() end }
    items[#items + 1] = { rule = true }
    for _, e in ipairs(MB.List("mapLayer")) do
        local ok, it = pcall(MB.LayerItem, e.key, e.def)
        if ok and it then items[#items + 1] = it
        else ns:Log("menu", "the Flow map button's " .. tostring(e.key) .. ": " .. tostring(it)) end
    end
    local views = MB.List("mapView")
    if #views > 0 then items[#items + 1] = { rule = true } end
    for _, e in ipairs(views) do
        local ok, it = pcall(MB.ViewItem, e.key, e.def)
        if ok and it then items[#items + 1] = it
        else ns:Log("menu", "the Flow map button's " .. tostring(e.key) .. ": " .. tostring(it)) end
    end
    items[#items + 1] = { rule = true }
    items[#items + 1] = { text = "Dungeons button on the minimap", checked = MB.DungeonMinimapOn(), stay = true,
        tip = "The same button on the minimap's rim. Hold the move key and drag to place it.",
        func = function() MB.SetDungeonMinimap(not MB.DungeonMinimapOn()) end,
        refresh = function(row) row.checked = MB.DungeonMinimapOn() end }
    items[#items + 1] = { text = "Dungeons button on the map", checked = MB.DungeonButtonOn(), stay = true,
        tip = "A round button of its own under this one: click for the dungeon map, right-click to pick a dungeon.",
        func = function() MB.SetDungeonButton(not MB.DungeonButtonOn()) end,
        refresh = function(row) row.checked = MB.DungeonButtonOn() end }
    return items
end
function MB.SafeMenuItems()
    local ok, items = pcall(MB.MenuItems)
    if ok and type(items) == "table" then return items end
    ns:Log("menu", "the Flow map button's menu: " .. tostring(items))
    return { { title = true, text = "Flow on the world map" },
             { text = "Show Flow on the map", checked = MB.AllOn(), func = MB.Toggle },
             { text = "(something went wrong here: it's logged)", disabled = true } }
end
function MB.OpenMenu()
    if not (ns.menu and ns.menu.Open) then return false end
    return ns.menu:Open(MB.SafeMenuItems())
end

-- Flow Quest Log, from the map too (QuestReview.lua has its own tab on top of the map).
ns:Register("mapView", "questLog", {
    order = 20,
    label = "Flow Quest Log",
    tip = "Every quest in your log with what to do with it, and its Zones tab: am I done here?",
    open = function() ns.questReview:Show() end,
})

-------------------------------------------------------------------------------
-- The button
-------------------------------------------------------------------------------

-- (0.35.816) "The Flow icon on the map is this gigantic block that says Flow and the version
-- number. What I meant was: hover over it and it shows Flow and the version number ... It
-- should just be a circle icon, a Flow button ... the same game-coloured circle as Questie's."
-- So: round, the game's minimap-button pieces (the dark round ground, the gold tracking ring,
-- the round highlight: MapOverlay's PaintToggle, as the corner's other buttons are made), and
-- Flow's icon masked to a circle inside. No words on it: Flow and its version are its tooltip.
-- The icon is Flow's logo (ns.theme.LOGO, 0.35.827; until then the minimap button's spyglass).
MB.ICON = ns.theme.LOGO
MB.ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
MB.SIZE = 28            -- (until it's placed: then the size of the corner's other buttons)
MB.ICON_SHARE = 0.66    -- the icon's size, in button widths (inside the ring's dark ground)
-- Pure: the tooltip's lines.
function MB.TipLines(version)
    return { "Flow " .. tostring(version or ""),
             "Click: show or hide everything Flow draws on the map",
             "Right-click: choose what's shown" }
end

function MB.Button()
    if button then return button end
    if not WorldMapFrame then return nil end
    local b = CreateFrame("Button", "FlowMapButton", WorldMapFrame)
    b:SetSize(MB.SIZE, MB.SIZE)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.round = true
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    ns.theme.RoundIcon(b.icon, MB.ICON, MB.ROUND_MASK)
    function b:Draw()
        local on, hot = MB.AllOn(), self:IsMouseOver()
        local look = ns.theme.ToggleLook(on, hot, ns.theme.route)
        self.look = look
        self.round = true
        local MO = ns.mapOverlay
        if MO and MO.PaintToggle then MO.PaintToggle(self, look) end
        local s = (self:GetWidth() or MB.SIZE) * MB.ICON_SHARE
        self.icon:ClearAllPoints()
        if self.mmGround then self.icon:SetPoint("CENTER", self.mmGround, "CENTER", 0, 0)
        else self.icon:SetPoint("CENTER") end
        self.icon:SetSize(s, s)
        -- Off: the icon grey and dimmer, as the ring dims (PaintToggle).
        self.icon:SetDesaturated(not on)
        local v = on and 1 or 0.6
        self.icon:SetVertexColor(v, v, v, 1)
    end
    b:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then MB.OpenMenu()
        else MB.Toggle() end
        self:Draw()
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    b:SetScript("OnEnter", function(self)
        self:Draw()
        ns.Tip(self, "ANCHOR_RIGHT")
        for i, line in ipairs(MB.TipLines(ns.Version and ns.Version())) do
            if i == 1 then GameTooltip:AddLine(line, 1, 0.82, 0)
            else GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self:Draw(); GameTooltip:Hide() end)
    button = b
    pcall(b.Draw, b)
    return b
end

-- The Dungeons button: the Flow button's look, a different picture (the dungeon key), under it.
MB.DUNGEON_ICON = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\DungeonKey"
-- Pure: its tooltip's lines.
function MB.DungeonTipLines()
    return { "Flow Dungeons",
             "Click: the map of the dungeon you're in, or of your next run",
             "Right-click: pick a dungeon",
             "(Optional: Flow button, right-click, \"Dungeons button on the map\")" }
end
function MB.DungeonButton()
    if MB.dungeonButton then return MB.dungeonButton end
    if not WorldMapFrame then return nil end
    local b = CreateFrame("Button", "FlowDungeonMapButton", WorldMapFrame)
    b:SetSize(MB.SIZE, MB.SIZE)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.round = true
    b.icon = b:CreateTexture(nil, "ARTWORK")
    ns.theme.RoundIcon(b.icon, MB.DUNGEON_ICON, MB.ROUND_MASK)
    function b:Draw()
        local look = ns.theme.ToggleLook(true, self:IsMouseOver(), ns.theme.route)
        self.look = look
        self.round = true
        local MO = ns.mapOverlay
        if MO and MO.PaintToggle then MO.PaintToggle(self, look) end
        local s = (self:GetWidth() or MB.SIZE) * MB.ICON_SHARE
        self.icon:ClearAllPoints()
        if self.mmGround then self.icon:SetPoint("CENTER", self.mmGround, "CENTER", 0, 0)
        else self.icon:SetPoint("CENTER") end
        self.icon:SetSize(s, s)
    end
    b:SetScript("OnClick", function(_, mouse)
        local DM = ns.dungeonMap
        if not DM then return end
        if mouse == "RightButton" then pcall(DM.OpenPicker, DM) else pcall(DM.Show, DM) end
    end)
    b:SetScript("OnEnter", function(self)
        self:Draw()
        ns.Tip(self, "ANCHOR_RIGHT")
        for i, line in ipairs(MB.DungeonTipLines()) do
            if i == 1 then GameTooltip:AddLine(line, 1, 0.82, 0)
            else GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self:Draw(); GameTooltip:Hide() end)
    b:Hide()   -- (made hidden: MB.Tick shows it while the map is open and it is ticked)
    MB.dungeonButton = b
    pcall(b.Draw, b)
    return b
end

-- While the map is open: the button in its place (again now and then: another add-on's buttons
-- in the corner may come or go), and its look kept up with the route's colour.
MB.PLACE_EVERY = 3
function MB.Tick()
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    if InCombatLockdown() and not button then return end   -- (made out of a fight: nothing new on the map in one)
    local b = MB.Button()
    if not b then return end
    local now = GetTime()
    local M = ns.mapOverlay
    if (not b.placedAt or now - b.placedAt > MB.PLACE_EVERY) and M and M.PlaceCorner then
        b.placedAt = now
        pcall(M.PlaceCorner, b, 1)
    end
    -- The Dungeons button, if you ticked it: under the Flow one.
    if MB.DungeonButtonOn() and not (InCombatLockdown() and not MB.dungeonButton) then
        local d = MB.DungeonButton()
        if d then
            d:Show()
            if (not d.placedAt or now - d.placedAt > MB.PLACE_EVERY) and M and M.PlaceCorner then
                d.placedAt = now
                pcall(M.PlaceCorner, d, 2)
            end
        end
    elseif MB.dungeonButton and MB.dungeonButton:IsShown() then
        MB.dungeonButton:Hide()
    end
    local ck = tostring(MB.AllOn()) .. ":" .. tostring(M and M.ColKey and M.ColKey(ns.theme.route))
    if b.ck ~= ck then b.ck = ck; pcall(b.Draw, b) end
end
ns:OnLoad(function()
    local acc = 0
    local driver = CreateFrame("Frame")
    ns.perf.SetOnUpdate(driver, function(_, dt)
        acc = acc + dt
        if acc < 0.5 then return end
        acc = 0
        if WorldMapFrame and WorldMapFrame:IsShown() then pcall(MB.Tick) end
    end)
    -- the minimap button, if you ticked it, is there from login (the tick above only runs with the map open)
    C_Timer.After(2, function()
        if MB.DungeonMinimapOn() then pcall(function() MB.DungeonMinimap():Show() end) end
    end)
end)

-- The diagnostics' line: the switch, each tick, and whether the button is made and where.
function MB.Lines()
    local parts = {}
    for _, e in ipairs(MB.List("mapLayer")) do parts[#parts + 1] = tostring(e.key) .. (MB.Ticked(e.def) and " on" or " off") end
    local where = "not made yet"
    if button then
        local l, t = button:GetLeft(), button:GetTop()
        where = string.format("made, %d x %d at %s, %s", math.floor((button:GetWidth() or 0) + 0.5), math.floor((button:GetHeight() or 0) + 0.5),
            l and tostring(math.floor(l + 0.5)) or "?", t and tostring(math.floor(t + 0.5)) or "?")
    end
    return { string.format("Flow button on the world map: %s; %s; %s", MB.AllOn() and "on" or "off (everything hidden)",
        table.concat(parts, ", "), where),
        string.format("Dungeons button: on the map %s, on the minimap %s", MB.DungeonButtonOn() and "on" or "off", MB.DungeonMinimapOn() and "on" or "off") }
end

-- The two Dungeons buttons in Flow Settings too, beside the map's other ticks (the Flow button's menu has them
-- as well): both off until ticked.
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Dungeons button on the world map",
        note = "(under the Flow button: click for Flow Dungeon Map)",
        tip = "A round button of its own under the Flow button on the world map: click for the dungeon map, right-click to pick a dungeon. Also in the Flow button's right-click menu.",
        get = function() return MB.DungeonButtonOn() end,
        set = function(on) MB.SetDungeonButton(on) end }
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Dungeons button on the minimap",
        note = "(on the minimap's rim; hold the move key and drag to place it)",
        tip = "The same Dungeons button on the minimap's rim: click for Flow Dungeon Map, right-click to pick a dungeon.",
        get = function() return MB.DungeonMinimapOn() end,
        set = function(on) MB.SetDungeonMinimap(on) end }
end
