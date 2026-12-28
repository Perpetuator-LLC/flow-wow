-------------------------------------------------------------------------------
-- Flow - Gear/SetIcons.lua
-- Your gear sets as icons on your bags, beside the Flow Banker tab (0.35.368).
--
-- "Just above the inventory it says Flow Banker. It would be nice if we had
-- an icon there of each of my gear sets, right next to Flow Banker ... each
-- has a different icon, it has a name when you hover it, and if the user
-- clicks it, it's so close."
--
-- One small icon for each of the game's own equipment sets (character
-- window, Equipment Manager), up to twelve, standing on the bag window's top
-- edge to the left of the Flow Banker tab. The icon is the set's own. The one
-- you're wearing has a gold edge. Hover: its name and how much of it you
-- have. Click: put it on (the game's own "equip set", so out of a fight;
-- in one the game only swaps weapons, and Flow says so instead of trying).
-- (26.52.83) Hovering also lights up the pieces in your bags a click puts on, and the
-- tooltip lists them (SetChange.lua), and what's better for the spec but stays behind, with why (26.52.126). Left to right they stand in your order: drag one,
-- or its right-click menu (SetOrder.lua, SetEdit.lua), which also changes the set.
--
-- Flow only adds children to the bag window; it never moves, shows or hides
-- the game's frame.
-------------------------------------------------------------------------------

local _, ns = ...
local SI = {}
ns.setIcons = SI

SI.MAX = 12
SI.SIZE, SI.GAP = 26, 3      -- (20 until 0.35.375: "make those buttons a little bigger")
-- The sizes its right-click menu offers.
SI.SIZES = { { key = "small", label = "Small", px = 20 }, { key = "medium", label = "Medium", px = 26 }, { key = "large", label = "Large", px = 34 } }
-- Pure: the size in pixels for a saved choice (anything else: medium).
function SI.SizeOf(saved)
    for _, s in ipairs(SI.SIZES) do if s.key == saved then return s.px, s.key end end
    return SI.SIZE, "medium"
end
function SI.Size() return (SI.SizeOf(ns.db and ns.db.gear and ns.db.gear.setIconSize)) end
SI.FRAMES = { "ContainerFrameCombinedBags", "ContainerFrame1" }
SI.FALLBACK = "Interface\\Icons\\INV_Chest_Chain_04"

function SI.On() return not (ns.db and ns.db.gear and ns.db.gear.setIcons == false) end

-- Pure: the icons to show. ids: the game's set IDs; info(id) -> name, icon,
-- worn (bool), items, wearing (counts, may be nil). In your order (names; nil: by name), at most `max`.
--   -> { { id, name, icon, worn, items, wearing } }, how many were left out
function SI.List(ids, info, max, order)
    local out = {}
    for _, id in ipairs(ids or {}) do
        local name, icon, worn, items, wearing = info(id)
        if type(name) == "string" and name ~= "" then
            out[#out + 1] = { id = id, name = name, icon = icon, worn = worn and true or false, items = items, wearing = wearing }
        end
    end
    ns.setOrder.Sort(out, order)
    local left = math.max(0, #out - (max or SI.MAX))
    for i = #out, (max or SI.MAX) + 1, -1 do out[i] = nil end
    return out, left
end

-- Pure: an icon's tooltip lines. changes: what a click changes, a line each (SetChange.lua; nil: not known)
-- stays: what's better for it and a click leaves behind, a line each with why
function SI.Tip(set, inCombat, changes, stays)
    local out = { set.name }
    if set.worn then out[#out + 1] = "You're wearing it."
    elseif set.items and set.wearing then out[#out + 1] = string.format("You're wearing %d of its %d pieces.", set.wearing, set.items) end
    out[#out + 1] = inCombat and "In a fight the game only swaps weapons: click it after the fight." or (set.worn and "Click: put it on again." or "Click: put it on.")
    if changes then
        out[#out + 1] = #changes == 0 and "Nothing would change: you have all of it on." or (inCombat and "It would put on:" or "It puts on:")
        for _, l in ipairs(changes) do out[#out + 1] = l end
    end
    if stays and #stays > 0 then
        out[#out + 1] = "|cffffff66Better for it, but not put on:|r"
        for _, l in ipairs(stays) do out[#out + 1] = l end
    end
    out[#out + 1] = "Right-click: its pieces, order, name, picture. Drag: another place."
    return out
end

-- An icon's right-click menu (0.35.375): put it on, pick its picture, the
-- size of the icons, sets Flow can build, and where the game keeps the rest.
function SI.MenuItems(set)
    local SR = ns.setRecipes
    local items = { { title = true, text = tostring(set and set.name or "Gear set") } }
    items[#items + 1] = { text = "Put it on", disabled = InCombatLockdown(), func = function() SI.Click(set, "LeftButton") end }
    -- (26.52.126) What Flow asks you about before it goes on: the two answers, here too.
    local SN = ns.sellNotWear
    for _, p in ipairs(select(2, ns.setChange.For(set)) or {}) do
        if p.why == "ask" and p.id then
            local name = ns.setChange.Name(p)
            local plain = tostring(p.link):match("%[(.-)%]")
            items[#items + 1] = { text = "Wear " .. name, tip = SN.WEAR_TIP, func = function() SN.Choose(p.id, "wear", plain) end }
            items[#items + 1] = { text = "Sell " .. name .. ", don't wear it", tip = SN.LIST_TIP, func = function() SN.Choose(p.id, "list", plain) end }
        end
    end
    local okE, edit = pcall(ns.setEdit.MenuItems, set or {})
    if not okE then ns:Log("gear", "gear set menu: " .. tostring(edit)) end
    for _, it in ipairs(okE and edit or {}) do items[#items + 1] = it end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { title = true, text = "Picture" }
    for _, ch in ipairs(SR and SR.Choices() or {}) do
        items[#items + 1] = { text = string.format("|T%s:14:14|t %s", ch.texture, ch.label), func = function() SR.SetIcon(set, ch.texture) end }
    end
    -- (0.35.376) The default: one per set name, for every set Flow knows and any you name.
    if SR and set and set.name then
        local def, from = SR.DefaultFor(set.name, nil)
        local shown = SR.IconFor(set.name, set.icon)
        items[#items + 1] = { text = def and string.format("Reset to the default (|T%s:14:14|t)", tostring(def)) or "Reset to the default (the game's picture)",
            func = function() SR.Reset(set) end }
        if shown and shown ~= def then
            items[#items + 1] = { text = string.format("Make this the default for %s (|T%s:14:14|t)", set.name, tostring(shown)),
                func = function() SR.SetDefault(set, shown) end }
        end
        if from == "default" then
            items[#items + 1] = { text = "Forget my default: back to Flow's", func = function() SR.SetDefault(set, nil) end }
        end
    end
    items[#items + 1] = { text = "|cff999999Any other: character window, Equipment Manager, pick the set, Change Name/Icon|r", disabled = true }
    items[#items + 1] = { sep = true }
    items[#items + 1] = { title = true, text = "Icon size" }
    for _, s in ipairs(SI.SIZES) do
        items[#items + 1] = { text = s.label, radio = true, stay = true,
            checked = select(2, SI.SizeOf(ns.db.gear.setIconSize)) == s.key,
            refresh = function(it) it.checked = select(2, SI.SizeOf(ns.db.gear.setIconSize)) == s.key end,
            func = function() ns.db.gear.setIconSize = s.key; SI.Refresh() end }
    end
    -- (0.35.528) Sets you deleted: restore one, or let it go (SetCopies.lua).
    if ns.setCopies and ns.setCopies.MenuItems then
        local okC, extra = pcall(ns.setCopies.MenuItems)
        for _, it in ipairs(okC and extra or {}) do items[#items + 1] = it end
    end
    local offers = SR and SR.Offers() or {}
    if #offers > 0 then
        items[#items + 1] = { sep = true }
        items[#items + 1] = { title = true, text = "Build a set" }
        for _, r in ipairs(offers) do
            items[#items + 1] = { text = string.format("|T%s:14:14|t %s (%s)", tostring(r.icon), r.name, tostring(r.def.what or "its pieces")),
                disabled = InCombatLockdown(), func = function() SR.Build(r.key) end }
        end
    end
    return items
end

local CE = C_EquipmentSet
function SI.Has() return CE ~= nil and CE.GetEquipmentSetIDs ~= nil and CE.GetEquipmentSetInfo ~= nil end

function SI.Ids()
    if not SI.Has() then return {} end
    local ok, ids = pcall(CE.GetEquipmentSetIDs)
    return ok and type(ids) == "table" and ids or {}
end
-- Your sets, as the game has them now.
function SI.Sets()
    if not SI.Has() then return {}, 0 end
    return SI.List(SI.Ids(), function(id)
        -- name, icon, setID, isEquipped, numItems, numEquipped
        local okI, name, icon, _, worn, items, wearing = pcall(CE.GetEquipmentSetInfo, id)
        if not okI then return nil end
        -- (Its picture: yours, its recipe's or its spec's before the game's own: SetRecipes.lua.)
        if ns.setRecipes and name then icon = ns.setRecipes.IconFor(name, icon) end
        return name, icon, worn, tonumber(items), tonumber(wearing)
    end, nil, ns.setOrder.Saved())
end

-- An icon was clicked: put the set on. -> true when asked of the game.
function SI.Use(set, quiet)
    if not (set and set.id and SI.Has() and CE.UseEquipmentSet) then return false end
    if InCombatLockdown() then
        if not quiet then ns:Print(tostring(set.name) .. ": the game only swaps gear sets out of a fight.") end
        return false
    end
    local ok, err = pcall(CE.UseEquipmentSet, set.id)
    ns:Log("gear", string.format("gear set icon: %s -> %s", tostring(set.name), ok and "asked" or tostring(err)))
    if not ok and not quiet then ns:Print("couldn't put on " .. tostring(set.name) .. ": " .. tostring(err)) end
    return ok and true or false
end

-------------------------------------------------------------------------------
-- The icons
-------------------------------------------------------------------------------
local bars = {}   -- [frame path] = the row of icons

-- (26.52.83) The mouse is on an icon: its tooltip with what a click changes, and those pieces lit up in your bags.
-- b.clicked: a click has asked for it; the lights stay out until the mouse has been away.
function SI.Hover(b)
    if not (b and b.set) then return SI.Leave() end
    local drag = b:GetParent().flowDrag
    if drag and drag.from then return end   -- (another one is being dragged past it)
    SI.on = b
    local SX = ns.setChange
    local rows, stay = SX.For(b.set)
    ns.Tip(b, "ANCHOR_TOPLEFT")
    for n, line in ipairs(SI.Tip(b.set, InCombatLockdown(), SX.Lines(rows, SX.Name, SX.Icon), SX.StayLines(stay, SX.Name, SX.Icon))) do
        if n == 1 then GameTooltip:AddLine(line, 1, 0.82, 0) else GameTooltip:AddLine(line, 1, 1, 1, true) end
    end
    GameTooltip:Show()
    local B = ns.bagIcons
    if B and B.Highlight then
        if b.clicked then B.HighlightBack() else B.Highlight((SX.Slots(rows))) end
    end
    return rows
end
function SI.Leave()
    if not SI.on then return end
    SI.on.clicked = nil
    SI.on = nil
    GameTooltip:Hide()
    if ns.bagIcons and ns.bagIcons.HighlightBack then ns.bagIcons.HighlightBack() end
end
-- Your bags or gear changed under the mouse: read again.
function SI.Again()
    local b = SI.on
    if not b then return false end
    if not (b.set and b:IsVisible()) then SI.Leave() return false end
    SI.Hover(b)
    return true
end
-- (A set going on is a dozen changes in a row: one look for them all.)
local soon
function SI.AgainSoon()
    if soon or not SI.on then return end
    soon = true
    C_Timer.After(0.15, function() soon = nil; pcall(SI.Again) end)
end

local function makeIcon(bar, i)
    local b = CreateFrame("Button", nil, bar)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.25)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then SI.Leave() else
            self.clicked = true
            if ns.bagIcons and ns.bagIcons.HighlightBack then ns.bagIcons.HighlightBack() end
        end
        SI.Click(self.set, button)
    end)
    b:SetScript("OnEnter", function(self) SI.Hover(self) end)
    b:SetScript("OnLeave", function() SI.Leave() end)
    b:SetScript("OnHide", function(self) if SI.on == self then SI.Leave() end end)
    if bar.flowDrag then
        ns.ui.DragRow(bar, b)
        b:HookScript("OnDragStart", function() SI.Leave() end)
    end
    return b
end

-- A click on an icon: left puts the set on, right opens its menu.
function SI.Click(set, button)
    if not set then return nil end
    if button == "RightButton" then
        if ns.menu and ns.menu.Open then ns.menu:Open(SI.MenuItems(set), { again = function() return SI.MenuItems(set) end }) end
        return "menu"
    end
    -- (26.53.1: Flow is building sets: it stops, puts your gear back, then this one goes on.)
    if ns.setBuild.Clicked(set) then
        ns:Print("Flow stops building gear sets and puts on " .. tostring(set.name) .. ".")
        return "wait"
    end
    if ns.setEdit.busy then ns:Print("Flow is still swapping your gear: try again in a moment.") return "busy" end
    local rows, stay = ns.setChange.For(set)   -- (before it goes on: what the tooltip said)
    if SI.Use(set) then
        C_Timer.After(0.6, function() SI.Refresh() end)
        -- (A spec's set is then brought up to date with your bags: KeepSets.lua, 0.35.385.)
        if ns.keepSets and ns.keepSets.Clicked then pcall(ns.keepSets.Clicked, set.name, rows, stay) end
    end
    return "use"
end

local function makeBar(frame)
    local GB = ns.gameButtons
    local win = GB.Window(frame)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(10, SI.Size())
    bar:SetFrameLevel(math.min((win:GetFrameLevel() or 1) + 520, 9990))
    bar.win = win
    bar.icons = {}
    -- (26.52.83) Drag an icon to another place: a gold line shows where. (The bag window is the game's: nothing here moves it.)
    ns.ui.DragRows(bar, { rows = bar.icons, across = true, still = true,
        item = function(b) return b.set and b.place end,
        name = function(place) local b = bar.icons[place]; return b and b.set and b.set.name or "" end,
        onMove = function(from, to) ns.setOrder.MoveTo(from, to) end })
    bar:SetScript("OnShow", function() SI.Refresh() end)
    return bar
end

-- Where the row stands: on the bag window's top edge, to the left of the
-- Flow Banker tab (when that tab is there), its bottom on the edge like the tab's
-- (GB.PlaceTab, as every Flow tab: 0.35.834).
local function place(bar)
    local GB = ns.gameButtons
    GB.PlaceTab(bar, bar.win, { beside = function()
        local tab = GB._Buttons and GB._Buttons().bags
        if tab and tab:IsShown() and tab:GetParent() == bar:GetParent() then return tab end
    end })
end

function SI.Refresh()
    local on = SI.On() and SI.Has()
    local sets = on and SI.Sets() or {}
    local size = SI.Size()
    for _, bar in pairs(bars) do
        bar:SetHeight(size)
        for i = 1, math.max(#sets, #bar.icons) do
            local s = sets[i]
            local b = bar.icons[i]
            if s then
                b = b or makeIcon(bar, i)
                bar.icons[i] = b
                b:SetSize(size, size)
                b:ClearAllPoints()
                b:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + SI.GAP), 0)
                b.set, b.place = s, i
                b.tex:SetTexture(s.icon or SI.FALLBACK)
                -- Gold round the one you're wearing; a thin dark edge round the rest.
                if s.worn then b.edge:SetColorTexture(1, 0.82, 0, 1) else b.edge:SetColorTexture(0, 0, 0, 0.9) end
                b:Show()
            elseif b then
                b.set = nil
                b:Hide()
            end
        end
        bar:SetWidth(math.max(10, #sets * (size + SI.GAP) - SI.GAP))
        place(bar)   -- (once its size is known: GB.PlaceTab needs its height to tell whether it fits above)
        bar:SetShown(on and #sets > 0)
    end
    SI.count = #sets
    SI.AgainSoon()
end

function SI.Attach()
    if not (ns.db and ns.db.gear and ns.gameButtons) then return end
    for _, path in ipairs(SI.FRAMES) do
        if not bars[path] then
            local frame = ns.gameButtons.Resolve(path)
            if frame then
                local ok, bar = pcall(makeBar, frame)
                if ok then bars[path] = bar else ns:Log("gear", "gear set icons: " .. tostring(bar)) end
            end
        end
    end
    SI.Refresh()
end
SI._Bars, SI._MakeBar = function() return bars end, makeBar   -- (tests)

for _, ev in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }) do
    ns:On(ev, function() pcall(SI.Attach) end)
end
for _, ev in ipairs({ "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED" }) do
    ns:On(ev, function() pcall(SI.Refresh) end)
end
ns:On("BAG_UPDATE_DELAYED", function() SI.AgainSoon() end)

function SI.Lines()
    local sets, left = SI.Sets()
    local out = { string.format("gear set icons on your bags: %s; %d set(s)%s", SI.On() and "on" or "off", #sets, left > 0 and string.format(" (%d more not shown)", left) or "") }
    for _, s in ipairs(sets) do
        out[#out + 1] = string.format("  %s%s", s.name, s.worn and " (wearing it)" or (s.items and s.wearing and string.format(" (%d of %d on)", s.wearing, s.items) or ""))
    end
    local n = 0
    for _ in pairs(bars) do n = n + 1 end
    out[#out + 1] = string.format("  on %d bag window(s); the game's equipment sets: %s", n, SI.Has() and "there" or "not on this client")
    for _, l in ipairs(ns.setEdit.Lines()) do out[#out + 1] = l end
    -- (26.52.83) What a click on each would change now.
    for _, s in ipairs(sets) do
        local SX = ns.setChange
        local rows, stay = SX.For(s)
        local lines = SX.Lines(rows, SX.Name, function() return 0 end)
        out[#out + 1] = string.format("  a click on %s: %s", s.name, #lines == 0 and "nothing changes" or (table.concat(lines, "; "):gsub("|T0:14:14|t ", "")))
        for _, w in ipairs(ns.keepSets.StayWords(stay)) do out[#out + 1] = "    better, but stays behind: " .. w end
    end
    -- (26.52.126) What the last clicks did.
    for _, r in ipairs(ns.db.gear.setClicks or {}) do out[#out + 1] = "  clicked " .. ns.keepSets.ClickText(r, date("%d %b %H:%M", r.at or 0)) end
    for _, l in ipairs(ns.setBuild.Lines()) do out[#out + 1] = l end
    return out
end
ns.commands.setsicons = function()
    for i, l in ipairs(SI.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "gear",
        label = "Gear set icons on your bags", editMode = true,
        note = "(beside the Flow Banker tab)",
        tip = "An icon for each of the game's equipment sets on top of your bag window, left of the Flow Banker tab: hover to see what it would put on, lit up in your bags; click to put it on (out of a fight). "
            .. "Drag one to another place; right-click for its pieces, name and picture. The one you're wearing has a gold edge. Off: no icons; your sets are untouched.",
        get = function() return SI.On() end,
        set = function(on) ns.db.gear.setIcons = on and true or false; SI.Refresh() end,
    })
end
