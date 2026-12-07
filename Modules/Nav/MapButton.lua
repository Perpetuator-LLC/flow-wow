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
-- Now one button there, at the top of Flow's part of that column: Flow's
-- arrow, "Flow" and its version.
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

MB.PAD, MB.GAP = 6, 4
-- Pure: the button's width for its height and its words' widths.
function MB.Width(h, nameW, versionW)
    return math.floor(h + (nameW or 24) + MB.GAP + (versionW or 40) + MB.PAD + 0.5)
end
-- Pure: the tooltip's lines. on: everything shown; shown: labels of the ticks that are on.
function MB.TipLines(version, on, shown)
    local out = { "Flow " .. tostring(version or "") }
    if on then
        out[#out + 1] = "On the map: " .. (#shown > 0 and table.concat(shown, ", ") or "nothing ticked")
        out[#out + 1] = "Click: hide everything Flow draws on the world map."
    else
        out[#out + 1] = "Flow's marks on the map are hidden."
        out[#out + 1] = "Click: show them again."
    end
    out[#out + 1] = "Right-click: choose what Flow shows here, and open Flow Dungeon Map or Flow Quest Log."
    return out
end

function MB.Button()
    if button then return button end
    if not WorldMapFrame then return nil end
    local b = CreateFrame("Button", "FlowMapButton", WorldMapFrame)
    b:SetSize(96, 28)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.edge = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                           { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "BORDER")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        b.edge[i] = t
    end
    -- Flow's arrow (the Flow Router button's filled arrow, pointing on), then "Flow" and the version.
    b.tri = {}
    local M = ns.mapOverlay
    local nLines = (M and M.ARROW_LINES) or 9
    for i = 1, nLines do
        b.tri[i] = b:CreateLine(nil, "ARTWORK")
        b.tri[i]:SetThickness(1.7)
    end
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.name:SetText("Flow")
    b.version = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.theme:HoverGlow(b)
    function b:CornerWidth(h)
        self.version:SetText(tostring(ns.Version and ns.Version() or ""))
        return MB.Width(h, self.name:GetStringWidth(), self.version:GetStringWidth())
    end
    function b:Draw()
        local on, hot = MB.AllOn(), self:IsMouseOver()
        local look = ns.theme.ToggleLook(on, hot, ns.theme.route)
        self.look = look
        local MO = ns.mapOverlay
        if MO and MO.PaintToggle then MO.PaintToggle(self, look)
        else
            self.bg:SetColorTexture(look.bg[1], look.bg[2], look.bg[3], 0.92)
            for _, t in ipairs(self.edge) do t:SetColorTexture(look.edge[1], look.edge[2], look.edge[3], look.edge[4]) end
        end
        local h = self:GetHeight()
        local a = on and ns.theme.arrow or look.ink
        local size = h * 0.42
        local lines = MO and MO.ArrowLines and MO.ArrowLines(#self.tri, size, 1) or {}
        for i, seg in ipairs(lines) do
            local l = self.tri[i]
            l:SetStartPoint("LEFT", self, h / 2 + seg.x, seg.half)
            l:SetEndPoint("LEFT", self, h / 2 + seg.x, -seg.half)
            l:SetColorTexture(a[1], a[2], a[3], hot and 1 or 0.95)
        end
        self.name:ClearAllPoints()
        self.name:SetPoint("LEFT", self, "LEFT", h, 0)
        self.version:ClearAllPoints()
        self.version:SetPoint("LEFT", self.name, "RIGHT", MB.GAP, -1)
        self.version:SetText(tostring(ns.Version and ns.Version() or ""))
        if on then self.name:SetTextColor(1, 0.82, 0); self.version:SetTextColor(0.75, 0.75, 0.75)
        else
            local g = ns.theme.OFF_GREY
            self.name:SetTextColor(g, g, g); self.version:SetTextColor(g * 0.8, g * 0.8, g * 0.8)
        end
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
        local shown = {}
        for _, e in ipairs(MB.List("mapLayer")) do
            if not e.def.under and MB.Ticked(e.def) then shown[#shown + 1] = tostring(e.def.label) end
        end
        for i, line in ipairs(MB.TipLines(ns.Version and ns.Version(), MB.AllOn(), shown)) do
            if i == 1 then GameTooltip:AddLine(line)
            else GameTooltip:AddLine(line, i == 2 and 1 or 0.8, i == 2 and 1 or 0.8, i == 2 and 1 or 0.8, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self:Draw(); GameTooltip:Hide() end)
    button = b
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
        table.concat(parts, ", "), where) }
end
