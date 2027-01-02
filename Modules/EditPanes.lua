-------------------------------------------------------------------------------
-- Flow - EditPanes.lua
-- Flow HUD (26.53.219): the one window for what Flow puts on your screen, a tab each: Buttons, Cooldowns, Buffs, Cast bar, Unit frames, Nameplates.
--
-- "We have a third area ... in the actual game settings options ... They just all need to be merged into one thing." "I really like the
-- format of the nameplate config ... take all of those other ones in the other menu and merge them into that layout. So we have those nice
-- tabs across the top, and it's a bigger window too with a lot more options. And then the buttons, I don't want to change the new button
-- setup. I like it. I just want to take those options in that layout and move it into the new window frame."
--
-- It opens two ways, and is the same window in both:
--   * by itself (/flow hud, /flow frames, /flow plates config, /flow threat config): to look and choose. "Move them" at its foot starts
--     Flow Edit Mode with the tab you're on;
--   * with Flow Edit Mode (ButtonsView.lua, ns.buttonEdit: /flow jobs, a right-click on a bar): your bars and frames can be dragged while
--     it's open, a click on one shows its tab, and closing it (Done, the X, Escape) ends Flow Edit Mode.
--
-- Registry "editPane", a tab each: ns:Register("editPane", key, { name = "Flow Cooldowns", short = "Cooldowns", icon = texture, order = n,
--   page = fn(parent) -> frame     made once, when it's first looked at; the window gives it its place and P.W by P.PAGE_H (or its high)
--   fill = fn()                    draws what's true now: each time it's shown, and after a change anywhere (P.Again, P.Follow)
--   high = fn() -> height          for a page that isn't always P.PAGE_H
--   at = fn(at)                    which part of it, before it's drawn (a button's number, whose frame was clicked)
--   home = fn()                    back to its first place: the button P.HomeButton(page) asks it
--   follow = true                  drawn again when a look they share changes (bars, plates, samples)
-- Cooldowns and Buffs: RowPages.lua. Cast bar: Rotation/CastPage.lua. Unit frames: Frames/Page.lua. Nameplates: PlateThreatSample.lua. Buttons: ButtonsView.lua.
-- The lines of choices are all ns.ui.ChoiceLines.
--
-- An element with a handle in Flow Edit Mode but no tab (Flow Tracker, the arrow, Flow Meters: EditFrames.lua) shows a plain page when
-- it's clicked: its name, its size and Reset size. No tab is lit then.
-------------------------------------------------------------------------------

local _, ns = ...
local P = { selected = "buttons", pages = {} }
ns.editPanes = P

P.TITLE = "Flow HUD"
P.W, P.PAGE_H = ns.framePage.W, ns.framePage.H  -- a page's room: the same for every tab, so that nothing jumps
P.TABS_H = 20
P.TABS_Y = ns.theme.TITLE_H + 5
P.PAGE_Y = P.TABS_Y + P.TABS_H + 7              -- where a page starts

P.PLAIN = "|plain"                              -- the page of an element with no tab

ns:OnLoad(function(db) db.hudWindow = db.hudWindow or {} end)

local function editing() return ns.buttonEdit ~= nil and ns.buttonEdit.active end

-- The tabs in order.
function P.List()
    local out = {}
    for key, def in ns:Each("editPane") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b) return (a.def.order or 50) < (b.def.order or 50) end)
    return out
end
-- Pure: the name a selected key shows under (a tab's, else an editFrame's, else the key).
function P.NameOf(key, panes, frames)
    local d = panes and panes[key]
    if d then return d.name end
    local e = frames and frames[key]
    if e then return e.name end
    return tostring(key)
end
local function nameOf(key) return P.NameOf(key, { [key] = ns:Get("editPane", key) }, { [key] = ns:Get("editFrame", key) }) end

-------------------------------------------------------------------------------
-- A menu's rows as lines of choices (26.52.75; ns.ui.ChoiceLines since 26.53.219)
-------------------------------------------------------------------------------
-- Pure: items: a right-click menu's. A run of round ones with the same `choice` is a line with its name, ticks after each other are one
-- row of ticks. Round ones with an `own` (26.53.317: { id, least, most, get, set }, the same on each, and each its `value`) have a box for a number of
-- yours after them. Left out: dividers, rows only for the menu, the element's own name, and a heading that only names the line under it.
function P.PaneRows(items, name)
    local out = {}
    for _, it in ipairs(items or {}) do
        local last, skip = out[#out], it.sep or it.menuOnly or (it.title and it.text == name)
        if skip then   -- (nothing to draw)
        elseif it.title then out[#out + 1] = { head = tostring(it.text) }
        elseif it.choice then
            if last and last.head == it.choice then table.remove(out); last = out[#out] end
            if not (last and last.key == it.choice) then
                local items2 = {}
                last = { key = it.choice, label = it.choice, options = {}, items = items2,
                    get = function() for i, x in ipairs(items2) do if x.checked then return i end end end,
                    set = function(i) items2[i].func(items2[i]) end }
                out[#out + 1] = last
            end
            last.items[#last.items + 1] = it
            last.options[#last.options + 1] = { it.own and it.value or #last.items, tostring(it.text), it.tip }
            if it.own then last.own, last.get, last.set = it.own, it.own.get, it.own.set end
        else
            if not (last and last.ticks) then last = { ticks = {}, cols = 2 }; out[#out + 1] = last end
            last.ticks[#last.ticks + 1] = { key = it.key or it.text, label = tostring(it.text), tip = it.tip, grey = it.disabled,
                get = function() return it.checked end, set = function() it.func(it) end }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- What reaches out of it
-------------------------------------------------------------------------------
-- { { what, how far } }. (A title bar's own close button does a little, all over Flow.)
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
-- (Once a session for each tab, a little after it's drawn: on the problems list, so that the next one is seen without a report.)
local looked = {}
local function check(key)
    if looked[key] or ns.tests and ns.tests.running then return end
    looked[key] = true
    ns.perf.Later(0.5, function()
        if not P.Shown(key) then return end
        for _, o in ipairs(P.Outside(P.frame)) do
            ns.problems.Note("screen", P.TITLE .. ": " .. key, string.format("\"%s\" runs %d out of the window", o[1], o[2]))
        end
    end)
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function build()
    local f = CreateFrame("Frame", "FlowHUD", UIParent)
    P.frame = f
    f:SetSize(P.W, P.PAGE_Y + P.PAGE_H)
    f:SetPoint("CENTER", 0, 0)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, P.TITLE, "Interface\\Icons\\INV_Misc_Gear_01")
    local at = ns.db.hudWindow.point
    if at then f:ClearAllPoints(); f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) end
    ns:MakeMovable(f, ns.db.hudWindow, true)
    f:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "FlowHUD")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", P.Close)          -- (our own: the game's handler can't close an add-on window in a fight)

    f.tabs = ns.ui.Tabs(f, { height = P.TABS_H, tint = function() return ns.theme.muted end, onClick = function(tab) P.Select(tab.key) end })
    f.tabs:SetPoint("TOPLEFT", 12, -P.TABS_Y)
    f.tabs:SetSize(P.W - 24, P.TABS_H)
    local list = {}
    for i, t in ipairs(P.List()) do list[i] = { key = t.key, name = t.def.short or t.def.name, icon = t.def.icon } end
    f.tabs:Put(list, P.W - 24)

    f.corner = ns.theme.PanelButton(f, "", 84, 20)
    f.corner:SetPoint("BOTTOMRIGHT", -12, 10)
    f.corner:SetFrameLevel(f:GetFrameLevel() + 20)         -- (over a page; the buttons' first-time guide lies over it)
    f.corner:SetScript("OnClick", function() if editing() then ns.buttonEdit.Leave() else ns.buttonEdit.Enter() end end)
    ns.TipOnHover(f.corner, function()
        if editing() then return { "Done", "Flow Edit Mode ends: the empty buttons go, and everything stays where you put it." } end
        return { "Move them", "Starts Flow Edit Mode: drag your buttons, bars and frames where you want them, and click one for its choices here." }
    end)
    f.watch = CreateFrame("Frame", nil, f)          -- (looks only while the window shows)
    ns.perf.SetOnUpdate(f.watch, P.Watch, P.WATCH)
    f:Hide()
    f:SetScript("OnHide", function()               -- (after that first Hide: it's made as Flow Edit Mode starts)
        ns.buttonEdit.Off()                        -- (closed any way, Flow Edit Mode ends with it)
        ns.frameSample.Rest()
        ns.framePage.Closed()
    end)
    return f
end
function P.Window() return P.frame or build() end

-- "Back to its first place": of what you're on, by its tab (home, above) or its "editFrame". The same button wherever it stands.
local function wayHome()
    local tab, fr = ns:Get("editPane", P.selected), ns:Get("editFrame", P.selected)
    return tab and tab.home or fr and fr.home
end
function P.HomeButton(parent)
    local b = ns.theme.PanelButton(parent, "Back to its first place", 170, 20)
    b:SetScript("OnClick", function()
        local home = wayHome()
        if home then home(); P.Fill() end
    end)
    return b
end
-- An element with no tab: its name, its size, and back to its first size.
local function plain(parent)
    local o = CreateFrame("Frame", nil, parent)
    o.name = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    o.name:SetPoint("TOPLEFT", 14, -10)
    o.note = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    o.note:SetPoint("TOPLEFT", 14, -32)
    o.note:SetText("Drag it to move it; Ctrl + wheel sizes it. Its other choices are on its own right-click.")
    o.size = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    o.size:SetPoint("TOPLEFT", 14, -60)
    o.reset = ns.theme.PanelButton(o, "Reset size", 100, 20)
    o.reset:SetPoint("LEFT", o.size, "RIGHT", 12, 0)
    o.reset:SetScript("OnClick", function() P.ResetSize() end)
    o.home = P.HomeButton(o)
    o.home:SetPoint("TOPLEFT", 14, -88)
    return o
end
local function fillPlain(o, key)
    local fr, h = ns:Get("editFrame", key), ns.editFrames and ns.editFrames.handles[key]
    local name = nameOf(key)
    o.name:SetText(name:sub(1, 1):upper() .. name:sub(2))
    local sized = not (fr and fr.noSize)   -- (0.35.1037: Flow Top Bar's height is its own setting)
    o.size:SetShown(sized); o.reset:SetShown(sized)
    o.home:SetShown(fr ~= nil and fr.home ~= nil)
    o.size:SetText(string.format("Size: %d%%", math.floor((h and h.target and h.target:GetScale() or 1) * 100 + 0.5)))
end

-- A tab's page, made when it's first wanted.
function P.Page(key)
    local page = P.pages[key]
    if not page then
        local def = ns:Get("editPane", key)
        local f = P.Window()
        page = (def and def.page or plain)(f)
        P.pages[key] = page
        page:ClearAllPoints()
        page:SetPoint("TOPLEFT", 0, -P.PAGE_Y)
        page:SetSize(P.W, P.PAGE_H)
        page:Hide()
    end
    return page
end

-- Pure: where the window's top goes when its height changes: where it was, moved up only as far as it takes to keep its foot on the screen.
function P.TopFor(top, height, screenH) return math.min(screenH or top, math.max(top, height)) end
-- As high as the page on it: its top and its left stay, so the tabs stay under the mouse.
function P.Fit()
    local f, key = P.frame, P.selected
    if not f then return end
    local def = ns:Get("editPane", key)
    local page = def and def.high and def.high() or P.PAGE_H
    local h = P.PAGE_Y + page
    P.Page(def and key or P.PLAIN):SetHeight(page)
    if math.abs((f:GetHeight() or 0) - h) < 0.5 then return end
    local left, top = f:GetLeft(), f:GetTop()
    f:SetHeight(h)
    if left and top then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, P.TopFor(top, h, UIParent:GetHeight()))
    end
end

-- Draws the tab you're on with what's true now.
function P.Fill()
    local f, key = P.frame, P.selected
    if not f then return end
    local def = ns:Get("editPane", key)
    local own = def and key or P.PLAIN
    f.tabs:Choose(def and key or nil)
    f.corner:SetText(editing() and "Done" or "Move them")
    local page = P.Page(own)
    for k, other in pairs(P.pages) do if k ~= own then other:Hide() end end
    page:Show()
    if not (def and def.follow) then ns.frameSample.Rest() end
    if def then def.fill() else fillPlain(page, key) end
    P.Fit()
    check(key)
end
-- An option changed somewhere else (a right-click menu, the wheel): its tab says so when it's the one that shows.
function P.Again(key) if P.Shown(key) then P.Fill() end end
-- (26.53.248) "By its place (up)": the bar was dragged, locked to another or put back, and it's another way now: the tab is drawn again.
-- Looked at, not told: where a bar hangs changes in many places. -> true when it drew
P.WATCH = 0.1
function P.Watch()
    local g = ns.menu.grows[P.selected]
    if not (g and g.place and P.Shown()) then return false end
    local way = g.place()
    if way == g.said then return false end
    g.said = way   -- (said once, whatever comes of the drawing)
    P.Fill()
    return true
end
-- A look that several of them have in common changed.
function P.Follow()
    local def = P.Shown() and ns:Get("editPane", P.selected)
    if def and def.follow then P.Fill() end
end
for _, from in ipairs({ ns.bars, ns.plateSlim, ns.frameSample, ns.style }) do from.OnChange(P.Follow) end

-------------------------------------------------------------------------------
-- The ways in
-------------------------------------------------------------------------------
-- Is it open (at this tab)?
function P.Shown(key) return P.frame ~= nil and P.frame:IsVisible() and (key == nil or P.selected == key) end
-- To a tab of it (a click on one, or on an element's handle). at: which part (a button's number, whose frame). -> true when there is one
function P.Select(key, at)
    if key == nil then return false end
    P.selected = key
    P.Window()
    local def = ns:Get("editPane", key)
    if def and def.at and at ~= nil then P.Page(key); def.at(at) end
    P.Fill()
    return true
end
-- Opens it as it is: no Flow Edit Mode unless that's on already.
function P.Show(key, at)
    P.Window():Show()
    return P.Select(key or P.selected, at)
end
function P.Close() if P.frame then P.frame:Hide() end end
function P.Toggle(key, at) if P.Shown(key) then P.Close() else P.Show(key, at) end end
-- Opens it with Flow Edit Mode: what a bar's right-click menu does.
function P.Open(key, at)
    local E = ns.buttonEdit
    if not E then return false end
    if not E.active then E.Enter() end
    return P.Select(key, at)
end
function P.MoveRow(key)
    return { kind = key, key = "edit", text = "Move in Flow Edit Mode", menuOnly = true,
        tip = "Drag " .. nameOf(key) .. " where you want it; Ctrl + wheel sizes it. Its choices are in the window that opens.", func = function() return P.Open(key) end }
end
-- Flow Edit Mode begins: on the tab you're on when it was open, else on Buttons.
function P.OnEnter()
    local f = P.Window()
    if not f:IsShown() then P.selected = "buttons" end
    f:Show()
    P.Fill()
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

-- /flow hud, and a tab's name after it.
P.WORDS = { { "buttons", "buttons" }, { "cooldowns", "cooldowns" }, { "buffs", "buffs" }, { "castbar", "castbar" }, { "frames", "unitframes" }, { "nameplates", "plates" } }
ns.commands.hud = function(arg)
    arg = (arg or ""):lower():match("^%s*(%S*)") or ""
    for _, w in ipairs(P.WORDS) do if arg == w[1] then P.Show(w[2]) return end end
    P.Toggle()
end
ns:Register("commandWords", "hud", { { "buttons" }, { "cooldowns" }, { "buffs" }, { "castbar" }, { "frames" }, { "nameplates" } })
ns:Register("menuWindow", "hud", { label = "HUD", title = P.TITLE, order = 61,
    tip = "Flow HUD: a tab each for your buttons, cooldowns, buffs, cast bar, unit frames and nameplates, with every choice for them.", open = function() P.Show() end })
