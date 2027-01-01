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
--   grow = { get = fn, set = fn(dir), choice = "Grow" }   -- a "Grow: up / down / left / right" row (choice: what `rows` calls it)
--   page = fn(parent) -> frame, w, h    -- (26.53.205) a page made elsewhere that stands in the window whole, in its own size; nothing else
--                                          is drawn then. at = fn(at): which part of it, before it's shown (an element's opts.paneAt)
--   rows = fn -> menu items            -- the rest, a menu's items (title, text, checked, func): a tick each, and (26.52.75)
--                                         a run of radio rows with the same `choice` as one row of buttons, as in Flow
--                                         Settings; menuOnly rows, its own name and a choice `grow` draws are left out
--   note = "..." })
-- The window is as high as what's in it, its right end and its top staying where they are (so the switcher stays under the mouse), and a
-- list longer than the screen goes on in another column: nothing runs out of it (P.Size, P.Outside).
-- An element with a handle but no pane of its own (Flow Tracker, the arrow, Flow Meters: EditFrames.lua) gets
-- a plain one: its name, its size and Reset size.
-------------------------------------------------------------------------------

local _, ns = ...
local P = { selected = "buttons" }
ns.editPanes = P

P.TAB_W, P.TAB_GAP = 74, 2
P.ROW = 22
P.FOOT = 36             -- Done, and the room round it
P.COL = 300             -- a second column of ticks, when one is longer than the screen

ns:Register("editPane", "buttons", { name = "Flow Buttons", short = "Buttons", order = 1 })
ns:Register("editPane", "cooldowns", { name = "Flow Cooldowns", short = "Cooldowns", order = 2,
    note = "The spells you used that are cooling, beside Flow's buttons. Drag the row to move it; Ctrl + wheel sizes it. Right-click a face, or the box here, for these options too.",
    grow = { get = function() return ns.cooldowns and ns.cooldowns.Grow() end,
             set = function(d) return ns.cooldowns and ns.cooldowns.SetGrow(d) end,
             chosen = function() return ns.db.cooldowns and ns.db.cooldowns.grow end, choice = "Grow" },
    rows = function() return ns.cooldowns and ns.cooldowns.MenuRows() or {} end })
ns:Register("editPane", "buffs", { name = "Flow Buffs", short = "Buffs", order = 3,
    note = "Your buffs, each with its time left. Drag the list to move it; Ctrl + wheel sizes it. Right-click a buff for how many, icons, their size and debuffs.",
    grow = { get = function() return ns.buffStrip and ns.buffStrip.Grow() end,
             set = function(d) return ns.buffStrip and ns.buffStrip.SetGrow(d) end,
             chosen = function() local s = ns.db.screen and ns.db.screen.buffStripPlace; return s and s.grow end },
    rows = function()
        local B = ns.buffStrip
        if not B then return {} end
        local out = { { text = "Show your buffs", checked = B.Shown(), func = function() B.Set(not B.Shown()) end }, B.CollapseRow() }
        for _, it in ipairs(ns.menu.SafeRows(B.AlignParts(), "buffs")) do out[#out + 1] = it end   -- (26.52.111: where its icons stand)
        return out
    end })
ns:Register("editPane", "unitframes", { name = "Flow Unit Frames", short = "Unit Frames", order = 4,
    page = function(parent)
        local X = ns.plateThreat.sample
        local b, w, h = X.Host(parent, 4)
        X.Turn(X.tab)
        return b, w, h
    end,
    -- at: "plates" or "units", or whose frame was clicked (nil: the unit frames).
    at = function(at)
        local X, PG = ns.plateThreat.sample, ns.framePage
        X.tab = at == "plates" and at or "units"
        local kind = at and ns.frameChoices.KindOf(at)
        if kind and ns.frameChoices.Kind(kind) then PG.picked = kind end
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

-- Pure (26.52.75): a menu's items as a pane draws them: { { title = "..." }, { item = it }, { choice, items } }.
-- Left out: dividers, rows only for the menu, the pane's own name, a choice the Grow row already draws, and a
-- heading that only names the choice under it (its row of buttons says it).
function P.PaneRows(items, name, growChoice)
    local out = {}
    for _, it in ipairs(items or {}) do
        local last = out[#out]
        local skip = it.sep or it.menuOnly or (it.title and it.text == name) or (it.choice and it.choice == growChoice)
        if skip then   -- (nothing to draw)
        elseif it.title then
            out[#out + 1] = { title = tostring(it.text) }
        elseif it.choice then
            if last and last.title == it.choice then table.remove(out); last = nil end
            if last and last.choice == it.choice then last.items[#last.items + 1] = it
            else out[#out + 1] = { choice = it.choice, items = { it } } end
        else
            out[#out + 1] = { item = it }
        end
    end
    for i = #out, 1, -1 do if out[i].title and out[i].title == growChoice then table.remove(out, i) end end
    return out
end

-- (26.52.75) Flow Edit Mode with one element's options in its window, and the menu row that goes there: one for
-- every bar's right-click menu.
function P.Open(key, at)
    local E = ns.buttonEdit
    if not E then return false end
    if not E.active then E.Enter() end
    pcall(P.Select, key, at)
    return true
end
function P.MoveRow(key)
    return { kind = key, key = "edit", text = "Move in Flow Edit Mode", menuOnly = true,
        tip = "Drag " .. nameOf(key) .. " where you want it; Ctrl + wheel sizes it.", func = function() return P.Open(key) end }
end

local function window() return ns.buttonsView and ns.buttonsView._Frame and ns.buttonsView._Frame() or nil end

local function small(parent, text, w) return ns.theme.PanelButton(parent, text, w, 20) end

-------------------------------------------------------------------------------
-- The window's size
-------------------------------------------------------------------------------
-- Pure: the window's new left and top, from its right end and top as they are: both stay, moved only as far as it takes to be on the screen.
function P.Spot(right, top, w, h, screenW, screenH)
    return math.max(0, math.min(screenW - w, right - w)), ns.buttonsView.TopFor(top, h, screenH)
end
function P.Size(f, w, h)
    if math.abs((f:GetWidth() or 0) - w) < 0.5 and math.abs((f:GetHeight() or 0) - h) < 0.5 then return end
    local right, top = f:GetRight(), f:GetTop()
    f:SetSize(w, h)
    if not (right and top) then return end
    local x, y = P.Spot(right, top, w, h, UIParent:GetWidth(), UIParent:GetHeight())
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end
-- Is another pane than Buttons over the window? (ButtonsView.lua leaves its size alone then.)
function P.Over()
    local f = window()
    return f ~= nil and f.pane ~= nil and f.pane:IsShown()
end
-- What's on the window and reaches out of it: { { what, how far } }. (A title bar's own close button does a little, all over Flow.)
P.SLACK = 6
local function named(r)
    local words = r.GetText and ns.api.Safe(r:GetText()) or r.label and ns.api.Safe(r.label:GetText())
    return type(words) == "string" and words ~= "" and words:sub(1, 40) or r.GetName and r:GetName() or r:GetObjectType()
end
function P.Outside(f)
    local out, l, b, w, h = {}, f:GetRect()
    if not l then return out end
    local e = f:GetEffectiveScale()
    l, b, w, h = l * e, b * e, w * e, h * e
    local function look(r)
        local rl, rb, rw, rh = r:GetRect()
        if not rl then return end
        local k = r.GetEffectiveScale and r:GetEffectiveScale() or r:GetParent():GetEffectiveScale()
        local far = math.max(l - rl * k, rl * k + rw * k - l - w, b - rb * k, rb * k + rh * k - b - h) / e
        if far > P.SLACK then out[#out + 1] = { named(r), far } end
    end
    local function walk(x)
        for _, r in ipairs({ x:GetRegions() }) do if r:IsShown() then look(r) end end
        for _, c in ipairs({ x:GetChildren() }) do
            if c:IsShown() and not (c.IsForbidden and c:IsForbidden()) then
                look(c)
                if not (c.DoesClipChildren and c:DoesClipChildren()) then walk(c) end
            end
        end
    end
    walk(f)
    return out
end
-- (Once a session for each pane, a little after it's drawn: on the problems list, so that the next one is seen without a report.)
local looked = {}
local function check(key)
    if looked[key] or ns.tests and ns.tests.running then return end
    looked[key] = true
    ns.perf.Later(0.5, function()
        local f = window()
        if not (f and f:IsShown() and P.selected == key) then return end
        for _, o in ipairs(P.Outside(f)) do
            ns.problems.Note("screen", "Flow Edit Mode: " .. key, string.format("\"%s\" runs %d out of the window", o[1], o[2]))
        end
    end)
end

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
    o.rows, o.picks = {}, {}
    o.done = small(o, "Done", 80)
    o.done:SetPoint("BOTTOMRIGHT", -12, 10)
    o.done:SetScript("OnClick", function() if ns.buttonEdit then ns.buttonEdit.Leave() end end)
    o:Hide()
    f.pane = o
    return f
end

local function tickRow(o, i)
    local r = o.rows[i]
    if r then return r end
    r = ns.ui.Check(o, { onClick = function(self)
        if self.item and self.item.func then pcall(self.item.func, self.item) end
        P.Fill()
    end })
    r.title = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    o.rows[i] = r
    return r
end

-- (26.52.75) A choice of a few: its name and a button for each, the one in use lit, as Grow is.
local function pickRow(o, i, x0, y, run)
    local r = o.picks[i]
    if not r then
        r = { buttons = {}, label = o:CreateFontString(nil, "OVERLAY", "GameFontNormal") }
        o.picks[i] = r
    end
    r.label:ClearAllPoints()
    r.label:SetPoint("TOPLEFT", o, "TOPLEFT", x0 + 12, y - 4)
    r.label:SetText(run.choice)
    r.label:Show()
    local x = x0 + math.max(70, 12 + math.ceil(r.label:GetStringWidth() or 0) + 10)   -- (26.52.111: a long name, and long words, get their room)
    for n, it in ipairs(run.items) do
        local b = r.buttons[n]
        if not b then
            b = small(o, "", 60)
            b:SetScript("OnClick", function(self)
                if self.item and self.item.func then pcall(self.item.func, self.item) end
                P.Fill()
            end)
            ns.TipOnHover(b, function() return { tostring(b.item and b.item.text or ""), b.item and b.item.tip or nil } end)
            r.buttons[n] = b
        end
        b.item = it
        b:SetText(tostring(it.text))
        local words = b:GetFontString()
        local w = math.max(60, math.ceil(words and words:GetStringWidth() or 0) + 16)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", o, "TOPLEFT", x, y)
        if it.checked then b:LockHighlight() else b:UnlockHighlight() end
        b:Show()
        x = x + w + 4
    end
    for n = #run.items + 1, #r.buttons do r.buttons[n]:Hide() end
    return x - x0 + 8                       -- (the room it takes)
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
    local o, V = f.pane, ns.buttonsView
    if key == "buttons" then
        o:Hide()
        P.Size(f, V.WIDTH, V.high or V.MIN_H)
        return
    end
    local def = ns:Get("editPane", key)
    local whole = def and def.page
    for _, r in ipairs({ o.note, o.growLabel, o.growAuto, o.size, o.reset }) do r:SetShown(not whole) end
    for _, r in ipairs(o.grows) do r:SetShown(not whole) end
    for _, r in ipairs(o.rows) do r:Hide(); r.title:Hide() end
    for _, r in ipairs(o.picks) do r.label:Hide(); for _, b in ipairs(r.buttons) do b:Hide() end end
    if o.page and not whole then o.page:Hide() end
    if whole then
        o:Show()
        local page, w, h = whole(o)
        o.page = page
        P.Size(f, w, ns.theme.TITLE_H + h)
        check(key)
        return
    end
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
    -- (26.52.19: a menu's divider is no row here; it was drawn as a tick that said "nil")
    local top, picks = (grow or plain) and -76 or -46, 0
    local x, y, low, across = 0, top, top, 0
    local longest = math.min(V.MAX_H, UIParent:GetHeight()) - ns.theme.TITLE_H - P.FOOT
    for i, run in ipairs(P.PaneRows(def and def.rows and def.rows() or {}, nameOf(key), grow and grow.choice)) do
        local r, it = tickRow(o, i), run.item
        r.item = it
        r:ClearAllPoints()
        if y - P.ROW < -longest then x, y = x + math.max(P.COL, across), top; across = 0 end       -- (longer than the screen: another column)
        if run.choice then
            picks = picks + 1
            across = math.max(across, pickRow(o, picks, x, y, run))
        elseif run.title then
            r.title:ClearAllPoints()
            r.title:SetPoint("TOPLEFT", o, "TOPLEFT", x + 12, y - 4)
            r.title:SetText(run.title)
            r.title:Show()
        else
            r:SetPoint("TOPLEFT", o, "TOPLEFT", x + 10, y)
            r:Put(tostring(it.text), x > 0 and P.COL - 20 or V.WIDTH - 24, it.checked, it.tip)
            r:Show()
        end
        y = y - P.ROW
        low = math.min(low, y)
    end
    o:Show()
    P.Size(f, math.max(V.WIDTH, x + math.max(across, x > 0 and P.COL or 0)), math.max(V.MIN_H, ns.theme.TITLE_H - low + P.FOOT))
    check(key)
end

-- (26.52.111) An option of an element changed somewhere else (its right-click menu, the wheel): its pane, when it's the
-- one showing in Flow Edit Mode, says so.
function P.Again(key)
    if P.selected == key and ns.FlowEditing and ns.FlowEditing() then pcall(P.Fill) end
end

-- Select an element's options (a click on its handle, or the switcher). at: which one of several it is (a
-- button's number: its own tab, 26.52.57). -> true when shown.
function P.Select(key, at)
    if key == nil then return false end
    P.selected = key
    local f = P.Attach()
    if not f then return false end
    if key == "buttons" and at then ns.buttonsView.SetTab(at) end
    local def = ns:Get("editPane", key)
    if def and def.at then def.at(at) end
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
