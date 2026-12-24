-------------------------------------------------------------------------------
-- Flow - EditPanes.lua
-- (0.35.1020) Flow Edit Mode's one options window: click an element, get its options.
--
-- "The Flow Buttons window opens, and that's not necessarily what the user's editing (maybe the buff bar,
-- maybe the cooldowns). That window can stay (keep the gear) and switch from Flow Buttons to Flow Cooldowns
-- to Flow Buffs. In WoW's Edit Mode, clicking a pane switches the options to it."
--
-- The window is Flow Buttons' (ButtonsView.lua, the gear on its title bar). In Flow Edit Mode its title bar
-- carries a switcher: Buttons, Cooldowns, Buffs, Unit Frames. A left-click on an element's handle selects it
-- (MoveHandle.lua, opts.pane) and the window shows that element's options under its own name. Buttons is
-- Flow Buttons as it was; any other pane lies over it.
--
-- Registry "editPane": ns:Register("editPane", key, { name = "Flow Cooldowns", short = "Cooldowns", order,
--   grow = { get = fn, set = fn(dir) }   -- a "Grow: up / down / left / right" row
--   rows = fn -> menu items            -- the rest, drawn as ticks (a menu's items: title, text, checked, func)
--   note = "..." })
-- An element with a handle but no pane of its own (Flow Tracker, the arrow, Flow Meters: EditFrames.lua) gets
-- a plain one: its name, its size and Reset size.
-------------------------------------------------------------------------------

local _, ns = ...
local P = { selected = "buttons" }
ns.editPanes = P

P.TAB_W, P.TAB_GAP = 74, 2
P.ROW = 22

ns:Register("editPane", "buttons", { name = "Flow Buttons", short = "Buttons", order = 1 })
ns:Register("editPane", "cooldowns", { name = "Flow Cooldowns", short = "Cooldowns", order = 2,
    note = "The spells you used that are cooling, beside Flow's buttons. Drag the row to move it; Ctrl + wheel sizes it.",
    grow = { get = function() return ns.cooldowns and ns.cooldowns.Grow() end,
             set = function(d) return ns.cooldowns and ns.cooldowns.SetGrow(d) end,
             chosen = function() return ns.db.cooldowns and ns.db.cooldowns.grow end },
    rows = function()
        local CD = ns.cooldowns
        if not CD then return {} end
        return { { text = "Show the cooldown row", checked = CD.On(), func = function() CD.SetOn(not CD.On()) end } }
    end })
ns:Register("editPane", "buffs", { name = "Flow Buffs", short = "Buffs", order = 3,
    note = "Your buffs, each with its time left. Drag the list to move it; Ctrl + wheel sizes it. Right-click a buff for how many, icons, their size and debuffs.",
    grow = { get = function() return ns.buffStrip and ns.buffStrip.Grow() end,
             set = function(d) return ns.buffStrip and ns.buffStrip.SetGrow(d) end,
             chosen = function() local s = ns.db.screen and ns.db.screen.buffStripPlace; return s and s.grow end },
    rows = function()
        local B = ns.buffStrip
        if not B then return {} end
        return { { text = "Show your buffs", checked = B.Shown(), func = function() B.Set(not B.Shown()) end } }
    end })
ns:Register("editPane", "unitframes", { name = "Flow Unit Frames", short = "Unit Frames", order = 4,
    note = "Drag a frame to move it; Ctrl + wheel sizes it.",
    rows = function()
        local UF = ns.unitFrames
        if not (UF and UF.MenuRows) then return {} end
        local ok, items = pcall(UF.MenuRows)
        return ok and items or {}
    end })

-- The panes in order (the switcher's buttons).
function P.List()
    local out = {}
    for key, def in ns:Each("editPane") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b) return (a.def.order or 50) < (b.def.order or 50) end)
    return out
end
-- Pure: the name a selected key shows under (a pane's, else an editFrame's, else the key).
function P.NameOf(key, panes, frames)
    local d = panes and panes[key]
    if d then return d.name end
    local e = frames and frames[key]
    if e then return e.name end
    return tostring(key)
end
local function nameOf(key)
    local fr = ns:Get("editFrame", key)
    return P.NameOf(key, { [key] = ns:Get("editPane", key) }, { [key] = fr })
end

local function window() return ns.buttonsView and ns.buttonsView._Frame and ns.buttonsView._Frame() or nil end

local function small(parent, text, w) return ns.theme.PanelButton(parent, text, w, 20) end

-- The switcher on the window's title bar, and the pane that lies over the buttons' own controls.
function P.Attach()
    local f = window()
    if not f or f.switch then return f end
    f.switch = {}
    local x = -28
    local list = P.List()
    for i = #list, 1, -1 do
        local key = list[i].key
        local b = small(f.head, list[i].def.short or list[i].def.name, P.TAB_W)
        b:SetPoint("RIGHT", f.head, "RIGHT", x, 0)
        b:SetFrameLevel(f.head:GetFrameLevel() + 3)
        b:SetScript("OnClick", function() P.Select(key) end)
        b.key = key
        f.switch[key] = b
        x = x - P.TAB_W - P.TAB_GAP
    end
    local o = CreateFrame("Frame", nil, f)
    o:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, 0)
    o:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    o:SetFrameLevel(f:GetFrameLevel() + 30)
    o:EnableMouse(true)
    o.bg = o:CreateTexture(nil, "BACKGROUND")
    o.bg:SetAllPoints()
    o.bg:SetColorTexture(0.05, 0.05, 0.08, 1)
    o.note = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    o.note:SetPoint("TOPLEFT", 12, -10); o.note:SetPoint("TOPRIGHT", -12, -10)
    o.note:SetJustifyH("LEFT")
    o.growLabel = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    o.growLabel:SetPoint("TOPLEFT", 12, -46)
    o.growLabel:SetText("Grow")
    o.grows = {}
    for i, d in ipairs(ns.GROWS) do
        local b = small(o, d:sub(1, 1):upper() .. d:sub(2), 60)
        b:SetPoint("TOPLEFT", 70 + (i - 1) * 64, -42)
        b:SetScript("OnClick", function() P.SetGrow(d) end)
        b.dir = d
        o.grows[i] = b
    end
    o.growAuto = small(o, "By its place", 100)
    o.growAuto:SetPoint("TOPLEFT", 70 + #ns.GROWS * 64, -42)
    o.growAuto:SetScript("OnClick", function() P.SetGrow(nil) end)
    o.size = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    o.size:SetPoint("TOPLEFT", 12, -46)
    o.reset = small(o, "Reset size", 100)
    o.reset:SetPoint("LEFT", o.size, "RIGHT", 12, 0)
    o.reset:SetScript("OnClick", function() P.ResetSize() end)
    o.rows = {}
    o.done = small(o, "Done", 80)
    o.done:SetPoint("BOTTOMRIGHT", -12, 8)
    o.done:SetScript("OnClick", function() if ns.buttonEdit then ns.buttonEdit.Leave() end end)
    o:Hide()
    f.pane = o
    return f
end

local function tickRow(o, i)
    local r = o.rows[i]
    if r then return r end
    r = CreateFrame("CheckButton", nil, o, "UICheckButtonTemplate")
    r:SetSize(22, 22)
    r.label = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.label:SetPoint("LEFT", r, "RIGHT", 2, 0)
    r:SetScript("OnClick", function(self)
        if self.item and self.item.func then pcall(self.item.func, self.item) end
        P.Fill()
    end)
    o.rows[i] = r
    return r
end

-- Draw the selected pane (nothing to draw for Buttons: the window's own controls show).
function P.Fill()
    local f = window()
    if not (f and f.pane) then return end
    local key = P.selected
    if f.head and f.head.text then f.head.text:SetText(nameOf(key)) end
    for k, b in pairs(f.switch) do
        if k == key then b:LockHighlight() else b:UnlockHighlight() end
    end
    local o = f.pane
    if key == "buttons" then o:Hide() return end
    local def = ns:Get("editPane", key)
    o.note:SetText(def and def.note or (nameOf(key) .. ": drag it to move it; Ctrl + wheel sizes it. Its other choices are on its own right-click."))
    local grow = def and def.grow
    o.growLabel:SetShown(grow ~= nil)
    o.growAuto:SetShown(grow ~= nil)
    local dir = grow and grow.get() or nil
    local chosen = grow and grow.chosen and grow.chosen() or nil
    for _, b in ipairs(o.grows) do
        b:SetShown(grow ~= nil)
        if b.dir == dir then b:LockHighlight() else b:UnlockHighlight() end
    end
    if grow and not chosen then o.growAuto:LockHighlight() else o.growAuto:UnlockHighlight() end
    -- No pane of its own (EditFrames.lua): its size and Reset size.
    local plain = def == nil
    local fr = ns:Get("editFrame", key)
    local sized = plain and not (fr and fr.noSize)   -- (0.35.1037: Flow Top Bar's height is its own setting)
    o.size:SetShown(sized); o.reset:SetShown(sized)
    if sized then
        local h = ns.editFrames and ns.editFrames.handles[key]
        local s = h and h.target and h.target:GetScale() or 1
        o.size:SetText(string.format("Size: %d%%", math.floor(s * 100 + 0.5)))
    end
    for _, r in ipairs(o.rows) do r:Hide(); r.label:Hide() end
    local items = {}   -- (26.52.19: a menu's divider is no row here; it was drawn as a tick that said "nil")
    for _, it in ipairs(def and def.rows and def.rows() or {}) do if not it.sep then items[#items + 1] = it end end
    local y = (grow or plain) and -76 or -46
    for i, it in ipairs(items) do
        local r = tickRow(o, i)
        r.item = it
        r:ClearAllPoints()
        if it.title then
            r:Hide()
            r.label:ClearAllPoints()
            r.label:SetPoint("TOPLEFT", o, "TOPLEFT", 12, y - 4)
            r.label:SetText("|cffffd100" .. tostring(it.text) .. "|r")
        else
            r:SetPoint("TOPLEFT", o, "TOPLEFT", 10, y)
            r:SetChecked(it.checked and true or false)
            r:Show()
            r.label:ClearAllPoints()
            r.label:SetPoint("LEFT", r, "RIGHT", 2, 0)
            r.label:SetText(tostring(it.text))
        end
        r.label:Show()
        y = y - P.ROW
    end
    o:Show()
end

-- Select an element's options (a click on its handle, or the switcher). -> true when shown.
function P.Select(key)
    if key == nil then return false end
    P.selected = key
    local f = P.Attach()
    if not f then return false end
    P.Fill()
    return true
end

function P.SetGrow(dir)
    local def = ns:Get("editPane", P.selected)
    if not (def and def.grow) then return false end
    local ok = pcall(def.grow.set, dir)
    P.Fill()
    return ok
end

function P.ResetSize()
    local h = ns.editFrames and ns.editFrames.handles[P.selected]
    if not (h and ns.MovableNow(h.target)) then return false end   -- (26.51.47: in a fight too, but a secure frame)
    -- (A tenth a step, as the wheel: at most a dozen steps, stopping within one of 100%.)
    for _ = 1, 20 do
        local s = h.target:GetScale()
        if math.abs(s - 1) < 0.06 then break end
        h:ScaleBy(s > 1 and -1 or 1)
    end
    P.Fill()
    return true
end

-- Flow Edit Mode opening: the switcher, on Buttons. Leaving: back to Buttons for next time.
function P.OnEnter()
    P.selected = "buttons"
    P.Attach()
    P.Fill()
end
