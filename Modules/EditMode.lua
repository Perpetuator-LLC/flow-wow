-------------------------------------------------------------------------------
-- Flow - EditMode.lua
-- Flow edit mode: everything Flow can show, on at once, and you pick what stays.
--
-- "an option to turn everything on temporarily, see what's available to you and say leave this on or
-- turn off these things that are on, instead of having to go through checkbox by checkbox";
-- "a graphical option similar to edit mode ... turn on every graphical feature and then we can click
-- show or hide"; "The visibility options should show up in the right click menu from the arrow".
--
-- How it works (the game's own Edit Mode and the bar mods do the same):
--   * In a fight too (26.51.47; Flow's buttons, secure frames, turn as it ends). Entering remembers each feature as it was, then turns every one on.
--   * A box over each Flow window or button that's on screen, with its name and a Show / Hide button
--     (blue: it stays, grey: it goes); a panel lists every feature, the ones not on screen now too.
--   * Done keeps what you picked. Put back returns everything to how it was before.
--   * A /reload or logging out before Done puts things back, like the game's Edit Mode drops changes
--     you didn't save. In a fight Flow's buttons (secure frames) go back as it ends.
-- The features are the ticks Flow already has (nothing new is saved per feature):
--   * Flow's windows (registry "window": the arrow, the tracker, the target button)
--   * every tick added with ns.settings:AddCheck that opts in: `frame = "<global name>"` or a
--     function returning a frame with no name (what it draws; edit mode boxes it), or
--     `editMode = true` (something you see with no one frame).
--     Behaviour ticks never opt in, so edit mode can't flip how Flow acts. Listed under the tick's
--     window (arrow, tracker or buttons), else "On your screen".
--   * a few ticks drawn by Flow Settings itself (E.EXTRAS: the minimap's)
--   * registry "editEntry" (0.35.941): what another file lists here that isn't a tick; with
--     `sample = true` a stand-in that only shows while edit mode is open (the roll window's)
-------------------------------------------------------------------------------

local _, ns = ...
local E = {}
ns.editMode = E

-- The frame each Flow window draws (registry "window" key -> global name).
E.WINDOW_FRAMES = { arrow = "FlowNavArrow", tracker = "FlowTracker", easybutton = "FlowCastButton" }
-- The windows whose right-click menus have their own ticks (S.InWindow), and where those go here.
E.WINDOW_PLACES = { arrow = "Arrow", tracker = "Flow Tracker", buttons = "Flow buttons" }
E.PLACES = { "Windows", "Arrow", "Flow Tracker", "Flow buttons", "On your screen", "Minimap" }
E.MIN_BOX = 40   -- a smaller frame gets a box this size, so it can be found and clicked

-- Ticks drawn by Flow Settings itself (Settings.lua, rows.route): the same get and set.
E.EXTRAS = {
    { label = "Minimap frame", place = "Minimap", frame = "Minimap",
      tip = "Flow's own ring round the minimap, with the compass letters. Off: the game's own border. Its groove can carry small markers (your step, profession step, a party member, a prepared dungeon): each has its own tick in the minimap's menu (right-click the Flow button on the world map, Minimap), off until you set it.",
      get = function() return ns.db.nav.minimapFrame == true end,
      set = function(on)
          ns.db.nav.minimapFrame = on
          if ns.minimapFrame then ns.minimapFrame:Refresh() end
      end },
    { label = "Step areas on the minimap", place = "Minimap", frame = "Minimap",
      tip = "The area of the step the arrow points at, on the minimap.",
      get = function() return ns.db.nav.minimapAreas ~= false end,
      set = function(on)
          ns.db.nav.minimapAreas = on
          if ns.minimapPin then ns.minimapPin:Hide() end
      end },
    { label = "Profession nodes near you", place = "Minimap", frame = "Minimap",
      tip = "Ore and herb clouds on the minimap, and \"Nearby\" under the Flow Tracker's steps.",
      get = function() return ns.db.nav.nearbyNodes ~= false end,
      set = function(on)
          ns.db.nav.nearbyNodes = on
          if ns.minimapPin then ns.minimapPin:Hide() end
      end },
}

-- Pure: where an added tick belongs here, or nil when it isn't something you see.
function E.Place(def)
    if type(def) ~= "table" or not def.get or not def.set then return nil end
    if not def.frame and def.editMode ~= true then return nil end
    -- editPlace: listed under a place without joining that window's own menu (the profession arrow).
    for _, p in ipairs(E.PLACES) do
        if def.editPlace == p then return p end
    end
    local w = def.window
    if type(w) == "string" and E.WINDOW_PLACES[w] then return E.WINDOW_PLACES[w] end
    if type(w) == "table" then
        for _, x in ipairs(w) do
            if E.WINDOW_PLACES[x] then return E.WINDOW_PLACES[x] end
        end
    end
    return "On your screen"
end

-- Pure: the features, in E.PLACES order.
--   windows: { { key, name, order, hidden, show, hide } }; defs: the added ticks; extras: E.EXTRAS
-- Each: { id, label, tip, place, frame (global name or nil), get, set }. A label met twice in one
-- place is listed once.
function E.Entries(windows, defs, extras)
    local out, seen = {}, {}
    local function add(e)
        e.id = e.place .. ": " .. e.label
        if not seen[e.id] then
            seen[e.id] = true
            out[#out + 1] = e
        end
    end
    local wins = {}
    for _, w in ipairs(windows or {}) do wins[#wins + 1] = w end
    table.sort(wins, function(a, b) return (a.order or 50) < (b.order or 50) end)
    for _, w in ipairs(wins) do
        if w.hidden and w.show and w.hide then
            add({ label = "Show the " .. tostring(w.name), place = "Windows", frame = E.WINDOW_FRAMES[w.key],
                tip = "Off hides it. While it's hidden, every Flow menu offers to show it again.",
                get = function()
                    local ok, h = pcall(w.hidden)
                    return not (ok and h)
                end,
                set = function(on)
                    if on then pcall(w.show) else pcall(w.hide) end
                end })
        end
    end
    for _, def in ipairs(defs or {}) do
        local place = E.Place(def)
        if place then
            add({ label = tostring(def.label), tip = def.tip, place = place, frame = def.frame,
                get = def.get, set = def.set })
        end
    end
    for _, x in ipairs(extras or {}) do
        add({ label = x.label, tip = x.tip, place = x.place, frame = x.frame, get = x.get, set = x.set, sample = x.sample })
    end
    local rank = {}
    for i, p in ipairs(E.PLACES) do rank[p] = i end
    local order = {}
    for i, e in ipairs(out) do order[e] = i end
    table.sort(out, function(a, b)
        local ra, rb = rank[a.place] or 99, rank[b.place] or 99
        if ra ~= rb then return ra < rb end
        return order[a] < order[b]
    end)
    return out
end

-- The features as Flow has them now.
function E.Build()
    local windows = {}
    for key, w in ns:Each("window") do
        windows[#windows + 1] = { key = key, name = w.name, order = w.order, hidden = w.hidden, show = w.show, hide = w.hide }
    end
    local defs = ns.settings and ns.settings.extraChecks
    -- (0.35.941) Registry "editEntry": something another file lists here that isn't a tick of Flow
    -- Settings (the roll window's sample, Gear/RollWindow.lua).
    local extras = {}
    for _, x in ipairs(E.EXTRAS) do extras[#extras + 1] = x end
    for _, x in ns:Each("editEntry") do extras[#extras + 1] = x end
    return E.Entries(windows, defs, extras)
end

-- (0.35.941) A sample (`sample = true`: a stand-in Flow shows only so you can see and move something
-- of the game's) is never kept: it goes when edit mode ends, however it ends.
function E.HideSamples(list)
    local n = 0
    for _, e in ipairs(list or {}) do
        if e.sample then
            pcall(e.set, false)
            n = n + 1
        end
    end
    return n
end

-- Is a feature on? (A get that errors counts as off.)
function E.IsOn(e)
    local ok, on = pcall(e.get)
    if ok and on then return true end
    return false
end

-- Pure: the features to turn back, from what they were (undo: id -> on) and what they are now
-- (now: id -> on). Only the ones that differ, in the order of `entries`.
function E.ToPutBack(entries, undo, now)
    local out = {}
    for _, e in ipairs(entries or {}) do
        local was = undo and undo[e.id]
        if was ~= nil and now[e.id] ~= was then out[#out + 1] = { entry = e, on = was } end
    end
    return out
end

-- In a fight? (Its own function, so the self-tests can stand in for the game's.)
function E.InFight() return InCombatLockdown() end
-- Run fn a moment later (its own function, so the self-tests can stand in for the game's timer).
function E.Later(sec, fn) C_Timer.After(sec, fn) end

E.active = false
local entries = {}

-- (0.35.716, review of pull request 46) What edit mode puts back is per character: some of it is (the
-- game pin, the buttons), and a logout in edit mode then a login on another character put one's back on the other.
ns:OnLoad(function(db) db.editMode = db.editMode or {} end)
ns:PerCharacter("editMode")
local function saved()
    ns.db.editMode = ns.db.editMode or {}
    return ns.db.editMode
end

local function draw()
    if E.Draw then pcall(E.Draw) end
end
local function undraw()
    if E.overlay then pcall(E.overlay.Hide, E.overlay) end
end

-- (26.51.47) Does turning this feature show or hide a secure frame (Flow's buttons)? Those the game won't
-- show or hide in a fight: in one they're turned as it ends. Everything else turns at once.
function E.Secure(e)
    if not e then return false end
    if e.place == "Flow buttons" or e.frame == "FlowCastButton" then return true end
    local f = e.frame
    if type(f) == "function" then local ok, got = pcall(f); f = ok and got or nil end
    if type(f) == "string" then f = _G[f] end
    if type(f) == "table" and f.IsProtected then
        local ok, p = pcall(f.IsProtected, f)
        return ok and p and true or false
    end
    return false
end

-- Turn a feature on or off. In a fight a secure one waits for the end of it (-> true, "later").
-- fight: stands in for the game's lockdown (tests).
function E.Choose(e, on, fight)
    if fight == nil then fight = E.InFight() end
    if fight and E.Secure(e) then
        ns.afterCombat.Held("editMode:" .. tostring(e.id), function() E.Choose(e, on, false) end, true)
        return true, "later"
    end
    local ok = pcall(e.set, on == true)
    draw()
    return ok
end

-- Enter: remember each feature, turn them all on, show the boxes and the panel. In a fight too (26.51.47):
-- Flow's buttons come up as it ends.
function E.Begin(fight)
    if E.active then return true end
    if fight == nil then fight = E.InFight() end
    -- (0.35.716) A put-back still waiting from the last session (closed before Done): first, so this
    -- edit mode's own list doesn't write over it.
    if saved().undo and E.Restore then pcall(E.Restore, fight) end
    entries = E.Build()
    local undo = {}
    for _, e in ipairs(entries) do undo[e.id] = E.IsOn(e) end
    -- Saved first: if the game closes before Done, the next login puts these back.
    saved().undo = undo
    E.active = true
    local later = 0
    for _, e in ipairs(entries) do
        if not undo[e.id] and select(2, E.Choose(e, true, fight)) == "later" then later = later + 1 end
    end
    if later > 0 and not (ns.tests and ns.tests.running) then
        ns:Print("edit mode: Flow's buttons come up when this fight ends; the rest is on now.")
    end
    draw()
    -- Some features show a moment after they're turned on (the profession arrow waits for its
    -- route): draw again then, so they get their box too.
    pcall(E.Later, 0.5, draw)
    return true
end

-- Put everything back as it was before edit mode. In a fight what isn't secure goes back now, and Flow's
-- buttons as the fight ends. -> how many were put back (or wait to be).
function E.Restore(fight)
    local undo = saved().undo
    if not undo then return 0 end
    if fight == nil then fight = E.InFight() end
    local list = E.Build()
    local now = {}
    for _, e in ipairs(list) do now[e.id] = E.IsOn(e) end
    local back = E.ToPutBack(list, undo, now)
    for _, b in ipairs(back) do E.Choose(b.entry, b.on, fight) end
    saved().undo = nil
    return #back
end

-- Done: keep what you picked.
function E.Done()
    if not E.active then return end
    E.active = false
    saved().undo = nil
    E.HideSamples(entries)
    undraw()
    ns:Print("edit mode: your choices are kept.")
end

-- (0.35.858) The buttons' own edit mode (ButtonsView.lua, ns.buttonEdit): this one ends (Done) first.
-- In a fight it opens too (its buttons come up as the fight ends).
function E.EditButtons()
    local BE = ns.buttonEdit
    if not BE then return false end
    E.Done()
    return BE.Enter()
end

-- Put back: everything as it was before edit mode.
function E.PutBack()
    if not E.active then return end
    E.active = false
    undraw()
    E.Restore()
    ns:Print("edit mode: everything is back as it was.")
end

-- (26.51.47) A fight starting no longer closes edit mode (it did from 0.35.716): its boxes and panel are
-- Flow's own plain frames, and a secure feature turned in the fight waits for the end of it (E.Choose).
-- Closed by a /reload or a logout before Done: put back (after the rest of Flow is up).
ns:On("PLAYER_LOGIN", function()
    if not (ns.db and ns.db.editMode and ns.db.editMode.undo) then return end
    ns.perf.After(2, function() E.Restore() end, "see")
end)

-------------------------------------------------------------------------------
-- The menu rows: in the arrow's right-click menu (Nav.lua), and anywhere else.
-------------------------------------------------------------------------------

-- skip: a place left out (the arrow's menu lists the Arrow's own ticks just above).
function E.MenuItems(skip)
    local items = { { title = true, text = "What Flow shows" } }
    items[#items + 1] = { text = "Edit mode: show everything, pick what stays",
        tip = "Turns on everything Flow can show, with a box over each window and button: click Hide on what you "
            .. "don't want. Done keeps it; Put back returns everything to how it was. In a fight too: Flow's buttons come up as it ends. Also /flow edit.",
        func = function() E.Begin() end }
    for _, e in ipairs(E.Build()) do
        if e.place ~= skip then
            items[#items + 1] = { text = e.label, tip = e.tip, stay = true, setting = "editmode",
                checked = E.IsOn(e),
                refresh = function(it) it.checked = E.IsOn(e) end,
                func = function() E.Choose(e, not E.IsOn(e)) end }
        end
    end
    return items
end

-------------------------------------------------------------------------------
-- What you see: the boxes and the panel.
-------------------------------------------------------------------------------

local SHOWN = ns.theme.GLOW   -- blue: it stays (the theme's, 0.35.716)
local HIDDEN = { ns.theme.OFF_GREY, ns.theme.OFF_GREY, ns.theme.OFF_GREY }  -- grey: it goes

local function edge(f, color)
    f.edges = f.edges or {}
    if #f.edges == 0 then
        for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                               { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local t = f:CreateTexture(nil, "BORDER")
            t:SetPoint(pts[1]); t:SetPoint(pts[2])
            if i <= 2 then t:SetHeight(2) else t:SetWidth(2) end
            f.edges[i] = t
        end
    end
    for _, t in ipairs(f.edges) do t:SetColorTexture(color[1], color[2], color[3], 1) end
end

local function tipFor(owner, e, on)
    ns.Tip(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(e.label, 1, 1, 1)
    if on then
        GameTooltip:AddLine("On: it stays when you press Done. Click Hide to turn it off.", 0.6, 0.85, 1, true)
    else
        GameTooltip:AddLine("Off: it goes when you press Done. Click Show to keep it.", 0.8, 0.8, 0.8, true)
    end
    if e.tip then GameTooltip:AddLine(e.tip, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
end

-- One Show / Hide button a box or row, made once; each draw sets the feature it turns (self.entry).
local function toggleButton(parent)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(58, 20)
    b:SetScript("OnClick", function(self) E.Choose(self.entry, not E.IsOn(self.entry)) end)
    b:SetScript("OnEnter", function(self) tipFor(self, self.entry, E.IsOn(self.entry)) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function setToggle(b, e, on)
    b.entry = e
    if on then b:SetText("Hide") else b:SetText("Show") end
    b:Show()
end

local boxes, rows = {}, {}

local function box(i, e, target)
    local b = boxes[i]
    if not b then
        b = CreateFrame("Frame", nil, E.overlay)
        b:SetFrameStrata("DIALOG")
        b.fill = b:CreateTexture(nil, "BACKGROUND")
        b.fill:SetAllPoints()
        b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.name:SetPoint("BOTTOM", b, "TOP", 0, 3)
        b.button = toggleButton(b)
        b.button:SetPoint("TOP", b, "BOTTOM", 0, -2)
        boxes[i] = b
    end
    b:ClearAllPoints()
    local w, h = target:GetWidth() or 0, target:GetHeight() or 0
    if w < E.MIN_BOX or h < E.MIN_BOX then
        b:SetPoint("CENTER", target, "CENTER")
        b:SetSize(math.max(w, E.MIN_BOX), math.max(h, E.MIN_BOX))
    else
        b:SetAllPoints(target)
    end
    local on = E.IsOn(e)
    local c = HIDDEN
    if on then c = SHOWN end
    b.fill:SetColorTexture(c[1], c[2], c[3], 0.18)
    edge(b, c)
    b.name:SetText(e.label)
    setToggle(b.button, e, on)
    b:Show()
end

local function buildOverlay()
    local o = CreateFrame("Frame", "FlowEditMode", UIParent)
    o:SetAllPoints(UIParent)
    o:SetFrameStrata("DIALOG")
    o.tint = o:CreateTexture(nil, "BACKGROUND")
    o.tint:SetAllPoints()
    o.tint:SetColorTexture(0, 0, 0, 0.25)
    local p = CreateFrame("Frame", "FlowEditModePanel", o)
    p:SetSize(380, 470)
    p:SetPoint("TOP", UIParent, "TOP", 0, -90)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:EnableMouse(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", function(self) self:StartMoving() end)
    p:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    local T = ns.theme
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.bg:SetColorTexture(T.BAR[1], T.BAR[2], T.BAR[3], 0.97)
    edge(p, SHOWN)
    -- (0.35.716) Flow's own title bar, as every Flow panel has (CLAUDE.md, Style).
    p.bar = T:TitleBar(p, "Flow Edit Mode: what shows")
    p.title = p.bar.text
    p.note = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.note:SetPoint("TOPLEFT", p.bar, "BOTTOMLEFT", 14, -8)
    p.note:SetPoint("RIGHT", -14, 0)
    p.note:SetJustifyH("LEFT")
    p.note:SetText("Everything Flow can show is on. Blue boxes stay, grey ones go: click Hide or Show, on a box or "
        .. "here. Some only show when they have something to do. Done keeps it; Put back returns everything to how it was.")
    p.scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT", 12, -86)
    p.scroll:SetPoint("BOTTOMRIGHT", -32, 44)
    p.list = CreateFrame("Frame", nil, p.scroll)
    p.list:SetSize(330, 10)
    p.scroll:SetScrollChild(p.list)
    p.done = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.done:SetSize(110, 24)
    p.done:SetPoint("BOTTOMRIGHT", -14, 12)
    p.done:SetText("Done")
    p.done:SetScript("OnClick", function() E.Done() end)
    p.back = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.back:SetSize(110, 24)
    p.back:SetPoint("RIGHT", p.done, "LEFT", -8, 0)
    p.back:SetText("Put back")
    p.back:SetScript("OnClick", function() E.PutBack() end)
    -- (0.35.858) Moving the buttons, how many and where: their own edit mode (Flow Buttons). This one
    -- ends first, keeping what you picked, so the two never lie over each other.
    p.buttons = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.buttons:SetSize(110, 24)
    p.buttons:SetPoint("BOTTOMLEFT", 14, 12)
    p.buttons:SetText("Move and size")
    p.buttons:SetScript("OnClick", function() E.EditButtons() end)
    p.buttons:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Flow Edit Mode: move and size", 1, 0.82, 0)
        GameTooltip:AddLine("Every Flow element you can place stands up: drag to move, Ctrl + wheel to size. This panel ends first, keeping your choices.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.buttons:SetScript("OnLeave", function() GameTooltip:Hide() end)
    o.panel = p
    return o
end

local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, E.overlay.panel.list)
    r:SetSize(330, 22)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 4, 0)
    r.text:SetPoint("RIGHT", -66, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.button = toggleButton(r)
    r.button:SetPoint("RIGHT", 0, 0)
    rows[i] = r
    return r
end

-- The frame a feature's box goes over: a global name, or a function for a frame with no name
-- (the small profession arrow is a part of the arrow's frame). nil: no box, a row in the panel only.
function E.FrameOf(e)
    if type(e) ~= "table" then return nil end
    local f = e.frame
    if type(f) == "function" then
        local ok, got = pcall(f)
        if ok and type(got) == "table" then return got end
        return nil
    end
    if type(f) == "string" then return _G[f] end
    return nil
end

-- Draw the boxes and the panel for the features as they are now.
function E.Draw()
    if not E.active then return end
    E.overlay = E.overlay or buildOverlay()
    for _, b in ipairs(boxes) do b:Hide() end
    for _, r in ipairs(rows) do r:Hide() end
    local undo = saved().undo or {}
    local nb, nr, y, place = 0, 0, 0, nil
    for _, e in ipairs(entries) do
        local target = E.FrameOf(e)
        -- One box a frame (the minimap's three ticks share the panel's rows, not three boxes).
        if target and target.GetLeft and target:GetLeft() and e.place ~= "Minimap" then
            nb = nb + 1
            box(nb, e, target)
        end
        if e.place ~= place then
            place = e.place
            nr = nr + 1
            local h = row(nr)
            h.button:Hide()
            h:SetPoint("TOPLEFT", 0, -y)
            h.text:SetText("|cffffd100" .. place .. "|r")
            h:Show()
            y = y + 22
        end
        nr = nr + 1
        local r = row(nr)
        local words = e.label
        if undo[e.id] == false then words = words .. " |cff888888(was off)|r" end
        r.text:SetText(words)
        setToggle(r.button, e, E.IsOn(e))
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + 22
    end
    E.overlay.panel.list:SetHeight(math.max(y, 10))
    E.overlay:Show()
end

-------------------------------------------------------------------------------
-- /flow edit, and /flow help.
-------------------------------------------------------------------------------

ns.commands = ns.commands or {}
ns.commands.edit = function(arg)
    if arg == "done" then E.Done()
    elseif arg == "back" then E.PutBack()
    else E.Begin() end
end

ns:Register("help", "editmode", { order = 12.5, title = "Edit mode: pick what Flow shows", lines = {
    "/flow edit: everything Flow can show turns on, with a box over each window and button. Click Hide on what you don't want.",
    "Done keeps it; Put back (or /flow edit back) returns everything to how it was. Also in the arrow's right-click menu: What Flow shows.",
} })
