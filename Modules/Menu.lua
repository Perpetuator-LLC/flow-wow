-- A small context menu in Flow's own style (dark panel, accent edge).
--   ns.menu:Open(items)   at the cursor
-- items: { text, func, checked = bool|nil, radio = bool, disabled = bool, right = fn (a right-click),
--          title = bool, sep = true, stay = bool, tip = "...", refresh = fn,
--          dim = true (grey as one that's disabled, but it takes a click: something else decides now, and a click changes that; 26.53.307),
--          step = fn(1 or -1), says = fn -> words (a row with - and + at its right and a value between them, Menu.Step; 26.53.227),
--          swatch = fn(texture) (paints the strip at the row's right: a pick by eye, ns.ui.Drop), try = fn(on) (pointed at, and no longer
--          or the menu gone: shown where it counts, nothing saved; 26.53.252),
--          opens = true (it opens a menu of its own), tick = fn (with checked: a box of its own, Menu.Tick),
--          section = true, entry = true, sub = { items } (an entry with a pull-out of its choices, among the first
--          section's entries: "Skip this step", 26.53.112) }
-- The first section (the thing you clicked) is shown open; every later
-- section is one row, and its entries pop out beside the menu when you
-- point at the row or click it (Menu.Fold).
-- Closes on a click outside it, on Escape, or after choosing an entry.

local _, ns = ...
local Menu = {}
ns.menu = Menu
-- (26.53.297) The names other files say too: the rules the route goes by ("How it's planned" until then), what's on your screen
-- ("What Flow shows": Flow Settings' group as well), and how much the world map draws ("On the map").
Menu.PLANNER, Menu.SHOW, Menu.MAP = "Planner", "Show", "Map"
-- (0.35.755) What each of Flow's windows is, for its entry under Windows (pointed at).
Menu.WINDOW_TIPS = {
    Settings = "Flow Settings: what touches all of Flow, and a search that finds every other option on the thing it's about.",
    Improvements = "Flow Improvements: what would help most now, best first: gear, bag room, skills, quests to hand in.",
    Professions = "Flow Professions: what to make next to skill up, what it takes, and where to get it.",
    Banker = "Flow Banker: what goes in and out of your bank, and what's in it. It opens at the bank by itself.",
    Buttons = "Flow Buttons: a tab for each button (its jobs, presses and keys) and one for all of them; every button shows and can be dragged.",
    SellerOverrides = "What you told Flow to sell or to keep, and what you bought back (Flow never sells that again): click a line to flip it, right-click to let Flow decide. The Flow Seller's Overrides button opens it too.",
    Look = "Flow Look: watch for a rare, a boss or a quest NPC by name; a sound when it shows, and one key targets and tags it from range (its macro and key set up in the window).",
}

local ROW_H, PAD, W = 18, 6, 230
local frame, catcher, fly
-- A menu is as wide as its longest line needs, between W and Menu.MAX_W
-- (0.35.303: the dungeon run's details ended in "..." at 230 wide: "You're
-- missing 1 quest (to pick up..."). A line longer than the widest menu still
-- ends in "...", and pointing at it shows all of it.
Menu.MIN_W, Menu.MAX_W = W, 560
Menu.TEXT_PAD = 24 + 18 + 6   -- the tick's room, the arrow's, and a little air
-- Pure: the panel's width for its widest line of text.
function Menu.WidthFor(widest)
    return math.max(Menu.MIN_W, math.min(Menu.MAX_W, math.ceil((widest or 0) + Menu.TEXT_PAD)))
end
local rows, flyRows = {}, {}
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"

-- Pure: the mark before a row. Game fonts lack most symbols, so each is a texture.
-- A tick for a checkbox; (0.35.626) a round radio button for one of a few choices,
-- empty when it isn't the one ("I don't know if we can do radial buttons ... they're
-- an either or, they're not a check mark"), so a group reads as one choice.
Menu.TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"
Menu.RADIO_ON = "|TInterface\\Buttons\\UI-RadioButton:14:14:0:0:64:16:16:32:0:16|t"
Menu.RADIO_OFF = "|TInterface\\Buttons\\UI-RadioButton:14:14:0:0:64:16:0:16:0:16|t"
Menu.RADIO_DIM = "|TInterface\\Buttons\\UI-RadioButton:14:14:0:0:64:16:0:16:0:16:110:110:110|t"
-- (0.35.632) How far a row moves right: indent = true is one step (a choice under the row above), indent = Menu.INDENT_2 two (under
-- a row that has moved itself).
Menu.INDENT = 14
Menu.INDENT_2 = Menu.INDENT * 2
function Menu.Indent(it)
    if type(it) ~= "table" then return 0 end
    if it.indent == true then return Menu.INDENT end
    return tonumber(it.indent) or 0
end
function Menu.Mark(it)
    if not it or it.title or it.sep or it.rule or it.section then return "" end
    if it.radio then
        if it.checked then return Menu.RADIO_ON end
        return it.disabled and Menu.RADIO_DIM or Menu.RADIO_OFF
    end
    if Menu.HasBox(it) then return "" end   -- (a box drawn in its place)
    return it.checked and Menu.TICK or ""
end

-------------------------------------------------------------------------------
-- A row that has a tick and opens a menu (26.52.81). "If you just click on it, then it opens the menu, and
-- it's not intuitive because it looks like it's just going to do a checkbox." One kind of row for every such
-- entry: `checked`, `opens`, `func` (its menu) and `tick` (turns it on or off). Its tick is a real box, drawn
-- empty when it's off, and a click on the box is the tick: the menu stays. A click on its words opens its
-- menu, as its arrow says. Ctrl + click anywhere on the row is the tick too.
-------------------------------------------------------------------------------
Menu.BOX = 18            -- the box
Menu.BOX_ROOM = 30       -- from the row's left edge: a click here is on the box
-- (26.53.7: a row with a box and no menu of its own, "On my route, with my questing", is the tick wherever it's clicked:
-- give it both `tick` and `func`.)
Menu.BOX_TIP = "The box, or Ctrl + click: on or off. Its name: its own menu."
function Menu.HasBox(it) return type(it) == "table" and type(it.tick) == "function" and not it.disabled end
-- The box clicked (or Ctrl + click): its tick, and the menu drawn again where it is.
function Menu.Tick(it)
    if not Menu.HasBox(it) then return false end
    local ok, err = pcall(it.tick, it)
    if not ok then ns:Print("menu: " .. tostring(err)) end
    if frame and frame:IsShown() then Menu:Redraw() end
    return ok
end
function Menu.CtrlHeld() return ns.nav and ns.nav.CtrlHeld and ns.nav.CtrlHeld() or false end

-- One panel in Flow's menu look: the menu itself, or the pop-out beside it.
local function panel(name)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetWidth(W)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.97)
    local o = ns.theme.arrow
    f.accent = f:CreateTexture(nil, "BORDER")
    f.accent:SetPoint("TOPLEFT"); f.accent:SetPoint("BOTTOMLEFT")
    f.accent:SetWidth(3)
    f.accent:SetColorTexture(o[1], o[2], o[3], 1)
    f:SetClampedToScreen(true)
    -- (26.52.73) The wheel, for a panel with more rows than the screen has room for (Menu.Scroll).
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta) Menu.Scroll(self, delta) end)
    f:Hide()
    return f
end

local function build()
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", function() Menu:Close() end)
    -- The catcher covers the whole screen to close the menu on a click
    -- outside it: never leave it up without the menu, or no click would get
    -- through to the game.
    ns.perf.SetOnUpdate(catcher, function(self)
        if not (frame and frame:IsShown()) then self:Hide(); ns:Log("menu", "click catcher was up without a menu: hidden") end
    end)
    catcher:Hide()

    frame = panel("FlowMenu")
    frame:SetFrameLevel(catcher:GetFrameLevel() + 10)
    -- The pop-out for a folded section, beside the menu.
    fly = panel("FlowMenuSection")
    fly:SetFrameLevel(catcher:GetFrameLevel() + 30)
    frame:SetScript("OnHide", function() catcher:Hide(); fly:Hide(); Menu.openSection = nil; Menu.Try(nil) end)
    tinsert(UISpecialFrames, "FlowMenu")  -- Escape closes it
end

local function row(parent, list, i)
    local r = list[i]
    if r then return r end
    r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")   -- (0.35.910: an entry with `right` takes a right-click)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.1)
    -- Lit for as long as this row's section is popped out (Menu.MarkOpen),
    -- in the route's orange: it stays when the mouse moves into the pop-out.
    r.openHl = r:CreateTexture(nil, "BACKGROUND")
    r.openHl:SetAllPoints()
    local o = ns.theme and ns.theme.arrow or { 1, 0.6, 0.2 }
    r.openHl:SetColorTexture(o[1], o[2], o[3], Menu.OPEN_ALPHA)
    r.openHl:Hide()
    r.mark = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.mark:SetPoint("LEFT", 8, 0)
    r.mark:SetWidth(14)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 24, 0)
    r.text:SetPoint("RIGHT", -18, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    -- A folded section's row: an arrow at its right edge.
    r.arrow = r:CreateTexture(nil, "OVERLAY")
    r.arrow:SetSize(12, 12)
    r.arrow:SetPoint("RIGHT", -4, 0)
    r.arrow:SetTexture(ARROW)
    r.arrow:Hide()
    r.line = r:CreateTexture(nil, "ARTWORK")
    r.line:SetPoint("LEFT", 8, 0); r.line:SetPoint("RIGHT", -8, 0)
    r.line:SetHeight(1)
    r.line:SetColorTexture(1, 1, 1, 0.15)
    list[i] = r
    return r
end
-- A row's box, made the first time the row needs one. Clicks and tooltip are the row's own, for its left end.
local function boxOf(r)
    if r.box then return r.box end
    local b = ns.ui.Check(r, { onClick = function() if r.item then Menu.Tick(r.item) end end })
    b:SetSize(Menu.BOX, Menu.BOX)
    b:SetScript("OnEnter", function() r:LockHighlight(); local f = r:GetScript("OnEnter"); if f then f(r) end end)
    b:SetScript("OnLeave", function() r:UnlockHighlight(); GameTooltip:Hide() end)
    r.box = b
    return b
end

-- (26.53.227) A value you step up and down, in one row: "-  110%  +". One kind of row for every such entry.
Menu.STEP_W = 92                                 -- what the three take at the row's right
function Menu.Step(it, by)
    if type(it) ~= "table" or type(it.step) ~= "function" or it.disabled then return false end
    local ok, err = pcall(it.step, by)
    if not ok then ns:Print("menu: " .. tostring(err)) end
    if frame and frame:IsShown() then Menu:Redraw() end
    return ok
end
local function stepsOf(r)
    if r.steps then return r.steps end
    local s = {}
    local function button(words, by, x)
        local b = ns.theme.PanelButton(r, words, 20, ROW_H - 2)
        b:SetPoint("RIGHT", x, 0)
        b:SetScript("OnClick", function() Menu.Step(r.item, by) end)
        b:SetScript("OnEnter", function() local f = r:GetScript("OnEnter"); if f then f(r) end end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    s.more, s.less = button("+", 1, -6), button("-", -1, -70)
    s.says = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.says:SetPoint("LEFT", s.less, "RIGHT", 1, 0)
    s.says:SetPoint("RIGHT", s.more, "LEFT", -1, 0)
    r.steps = s
    return s
end
-- (26.53.252) The strip a row paints to show what it picks (`swatch`): made the first time a row needs one.
Menu.SWATCH_W = 110
local function swatchOf(r)
    if r.swatch then return r.swatch end
    local t = r:CreateTexture(nil, "ARTWORK")
    t:SetSize(Menu.SWATCH_W, ROW_H - 6)
    t:SetPoint("RIGHT", -8, 0)
    r.swatch = t
    return t
end
-- A row that shows what it would do while it's pointed at (`try`). it: that row, or nil: none is, so whatever was tried is put back.
function Menu.Try(it)
    local was = Menu.tried
    if it and type(it.try) ~= "function" then it = nil end
    if was == it then return end
    Menu.tried = it
    for _, step in ipairs({ { was, false }, { it, true } }) do
        local one = step[1]
        if one then
            local ok, err = pcall(one.try, step[2])
            if not ok then ns:Log("menu", "trying " .. tostring(one.text) .. ": " .. tostring(err)) end
        end
    end
end
Menu._StepsOf = function(i) return rows[i] and rows[i].steps end   -- (tests: a row's of the menu that's open)

function Menu:Close() if frame then frame:Hide() end end
function Menu.IsUp() return frame ~= nil and frame:IsShown() and true or false end
-- Pure: an entry's words without colour codes.
function Menu.Plain(text)
    local s = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    return s
end

-- Flow's windows you can switch off (registry "window": { name, order,
-- hidden(), show() }). While one is off, every Flow menu offers to show it
-- again at the bottom (Yang: hide a Flow window, and the other menus bring
-- it back). Flow Settings has a box for each too. (26.53.297: not a menu that has Show in it, where each is a tick.)
function Menu.HiddenWindowItems()
    local list = {}
    for _, w in ns:Each("window") do
        local ok, hidden = pcall(w.hidden)
        if ok and hidden then list[#list + 1] = w end
    end
    table.sort(list, function(a, b) return (a.order or 50) < (b.order or 50) end)
    local out = {}
    if #list == 0 then return out end
    out[1] = { title = true, text = "Hidden" }
    for _, w in ipairs(list) do
        out[#out + 1] = { text = "Show the " .. (w.short or w.name):lower(), func = function() pcall(w.show) end }
    end
    return out
end

-------------------------------------------------------------------------------
-- Folded sections (0.35.177): "collapse each of the sections of the Flow
-- context menu, so that their options pop out if hovered over or clicked".
-- A menu is a flat list: a title, its entries, a separator, the next title...
-- The first section is the thing you clicked (a step, the arrow, the
-- tracker) and stays open: its entries are one click away, as before. Every
-- later section is one row, "Order   Shortest path  >", and its entries pop
-- out beside the menu when you point at the row or click it.
-------------------------------------------------------------------------------

-- What a folded section is set to, for its row: the ticked radio's text
-- ("Shortest path"), how many ticks are on ("4 of 6"), or "on" / "off" for
-- a single tick. nil: nothing to say.
-- (0.35.382: "Route includes, it's like 10 of 13, but there's not even that
-- many options ... all the user cares about are the top-level items." A tick
-- that hangs off another (minor = true: professions' own arrow, the dungeon
-- key, "show only my waypoint") or can't be changed now (greyed) isn't
-- counted.)
-- (26.53.228: leads = true: a tick that, while it's on, says it for the others under it, "Auto" for the zones. Off: not counted.)
function Menu.SectionState(sub)
    local ticks, on = 0, 0
    for _, it in ipairs(Menu.Here(sub)) do
        if (it.radio or it.leads) and it.checked and not it.minor then return it.state or it.text end   -- (state: a shorter word for it; 0.35.597: not a choice hanging off a tick, the professions' arrow)
        if it.checked ~= nil and not it.radio and not it.leads and not it.minor and not it.disabled then
            ticks = ticks + 1
            if it.checked then on = on + 1 end
        end
    end
    if ticks > 1 then return string.format("%d of %d", on, ticks) end
    if ticks == 1 then return on == 1 and "on" or "off" end   -- (a section that is one switch)
    return nil
end

-- Pure: the rows the menu shows, from the flat list.
--   the first section (up to its separator, or the next title): as it is
--   each later title: one row { section = true, text, sub = { its entries } }
--   entries after a separator with no title of their own: under "More"
function Menu.Fold(items)
    local out, i, n = {}, 1, #items
    local titled = false
    while i <= n do
        local it = items[i]
        if it.sep or (it.title and titled) then break end
        if it.title then titled = true end
        out[#out + 1] = it
        i = i + 1
    end
    local rest, section = {}, nil
    while i <= n do
        local it = items[i]
        if it.title then
            section = { section = true, text = it.text, sub = {} }
            rest[#rest + 1] = section
        elseif it.sep then
            section = nil
        else
            if not section then
                section = { section = true, text = "More", sub = {} }
                rest[#rest + 1] = section
            end
            section.sub[#section.sub + 1] = it
        end
        i = i + 1
    end
    local shown = 0
    for _, s in ipairs(rest) do
        if #s.sub > 0 then
            if shown == 0 and #out > 0 then out[#out + 1] = { sep = true } end
            out[#out + 1] = s
            shown = shown + 1
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- A menu taller than the screen (26.52.73). "I have to then click on dungeons, and it shows this huge
-- selection list that I can't scroll, and it goes off the screen." Every panel, the menu and its
-- pop-outs, is at most as tall as the screen has room for: the rest is reached with the wheel, and a
-- strip at its top and bottom says how many more there are that way (a click on it goes a page on).
-------------------------------------------------------------------------------
Menu.EDGE = 8        -- kept free above and under the tallest panel
Menu.MORE_H = 14     -- the strips that say there's more
Menu.WHEEL_ROWS = 3  -- rows a notch of the wheel
-- How tall a panel may be (the tests stand in for it).
function Menu.Room() return math.max(120, (UIParent:GetHeight() or 768) - 2 * Menu.EDGE) end
-- Pure: which rows show. heights: each row's; room: what the panel may take, its padding out; at: the
-- first row asked for. -> first, last, the furthest first row there is (1: everything fits)
function Menu.View(heights, room, at)
    local n, total = #heights, 0
    for i = 1, n do total = total + heights[i] end
    if total <= room then return 1, n, 1 end
    room = room - 2 * Menu.MORE_H
    local most, sum = n, 0
    for i = n, 1, -1 do
        sum = sum + heights[i]
        if sum > room and i < n then break end
        most = i
    end
    local first = math.max(1, math.min(most, math.floor(tonumber(at) or 1)))
    local last, used = first, heights[first]
    while last < n and used + heights[last + 1] <= room do
        last = last + 1
        used = used + heights[last]
    end
    return first, last, most
end
-- Pure: the first row to show so that row i is among those shown.
function Menu.ViewFor(heights, room, at, i)
    local first, last, most = Menu.View(heights, room, at)
    if i < first then return i end
    while i > last and first < most do first, last = Menu.View(heights, room, first + 1) end
    return first
end

local layout   -- (declared here: a section's row opens the pop-out, which is laid out the same way)

-- The row whose section is popped out stays lit (0.35.366). "When we move
-- the mouse over to the submenu, we lose the highlighting of what's on the
-- left, and it can be hard to tell what main menu item we're navigating."
-- The hover highlight belongs to the mouse; this one belongs to the pop-out.
Menu.OPEN_ALPHA = 0.28
-- Pure: is this row's entry the section that's open?
function Menu.IsOpenRow(item, open, flyShown)
    return item ~= nil and open ~= nil and item == open and flyShown == true
end
function Menu.MarkOpen()
    local shown = fly ~= nil and fly:IsShown()
    for _, r in ipairs(rows or {}) do
        if r.openHl then r.openHl:SetShown(r:IsShown() and Menu.IsOpenRow(r.item, Menu.openSection, shown)) end
    end
end

-- Opens a section's pop-out beside its row. (A click never closes it: you
-- point at the row, it opens, and the click that follows would shut it
-- again. Pointing at another row, or a click outside, puts it away.)
function Menu.ShowSection(section, anchor)
    if not (fly and section and section.sub) then return end
    local again = Menu.openSection == section and fly:IsShown()   -- (back on its row from the pop-out: where you'd scrolled to)
    Menu.openSection = section
    layout(fly, flyRows, section.sub, again and fly.at or 1)
    fly:ClearAllPoints()
    -- Beside the menu, level with the row: to the right, or to the left
    -- where the screen ends.
    local right = frame:GetRight() or 0
    local room = (UIParent:GetRight() or 0) - right
    if room >= (fly:GetWidth() or W) + 4 then fly:SetPoint("TOPLEFT", anchor or frame, "TOPRIGHT", 2, PAD)
    else fly:SetPoint("TOPRIGHT", anchor or frame, "TOPLEFT", -2, PAD) end
    fly:Show()
    Menu.MarkOpen()
end
function Menu.HideSection()
    if fly then fly:Hide() end
    Menu.openSection = nil
    Menu.MarkOpen()
end

-- Pure: which side of a row its tooltip asks for: away from the other panel, so it doesn't cover
-- it (a row of the pop-out: outwards; of the menu, while the pop-out is open on its right: left).
-- ns.Tip turns to the other side when the screen ends there.
function Menu.TipWant(inFly, flyOnRight, flyShown)
    if inFly then return flyOnRight == false and "ANCHOR_LEFT" or "ANCHOR_RIGHT" end
    if flyShown and flyOnRight then return "ANCHOR_LEFT" end
    return "ANCHOR_RIGHT"
end

-- A row's tooltip (0.35.814: one helper, ns.TipLines, every line wrapped; it was a line as wide
-- as the screen when a tipLine was a quest's description). `tip`: a sentence or two;
-- `tipLines`: a heading and lines under it. `ctrlTip` (with tipLines): a function(ctrl) -> those lines, for one that says
-- more while Ctrl is held. A row with neither whose words were cut short at
-- the widest menu: all of its words.
function Menu.ShowTip(row, it, inFly)
    local cut = not (it.tip or it.tipLines) and row.text and row.text.IsTruncated and row.text:IsTruncated()
    local box = Menu.HasBox(it)
    if not (cut or box or it.tip or it.tipLines) then return false end
    local flyShown = fly ~= nil and fly:IsShown()
    local flyOnRight = nil
    if fly and frame and fly:GetLeft() and frame:GetLeft() then flyOnRight = fly:GetLeft() > frame:GetLeft() end
    local tt = ns.Tip(row, Menu.TipWant(inFly, flyOnRight, flyShown))
    if cut then ns.TipLine(tt, Menu.Plain(it.text))
    else ns.TipLines(tt, it.ctrlTip and it.ctrlTip(ns.hands.Ctrl()) or it.tipLines, it.tip) end
    if box and it.opens then ns.TipLine(tt, Menu.BOX_TIP, 0.6, 0.6, 0.6) end
    tt:Show()
    return true
end

-- (26.53.297) A tip short enough to read at a glance: its first sentence, and the whole of it while Ctrl is held.
Menu.TIP_SHORT = 120   -- letters that are short enough whole
-- Pure: -> the short of it, and whether that leaves something out.
function Menu.Brief(tip)
    tip = tostring(tip or "")
    if #tip <= Menu.TIP_SHORT then return tip, false end
    local first = tip:match("^(.-[%.!?])%s") or tip
    if #first > Menu.TIP_SHORT then
        local head = first:match("^(.-)[:;] ")
        if head and #head >= 20 then first = head .. "." end
    end
    return first, first ~= tip
end
-- Gives a row that tip, under a heading that says what it is in full (the row itself is a word or two). -> the row
function Menu.ShortTip(it, heading, tip)
    it.tip = nil
    it.ctrlTip = function(ctrl)
        local short, more = Menu.Brief(tip)
        local out = { heading }
        if tip then out[2] = ctrl and tip or short end
        if more and not ctrl then out[3] = "|cff888888" .. Menu.CTRL_HINT .. "|r" end
        return out
    end
    it.tipLines = it.ctrlTip(false)
    return it
end
Menu.CTRL_HINT = "Ctrl: more"

-- One strip of a panel: how many more rows there are that way. up: the one at the top.
local function strip(f, up)
    local key = up and "moreUp" or "moreDown"
    local b = f[key]
    if b then return b end
    b = CreateFrame("Button", nil, f)
    b:SetHeight(Menu.MORE_H)
    b:SetPoint(up and "TOPLEFT" or "BOTTOMLEFT", 3, up and -PAD or PAD)
    b:SetPoint(up and "TOPRIGHT" or "BOTTOMRIGHT", 0, up and -PAD or PAD)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.06)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(10, 10)
    b.icon:SetPoint("LEFT", 8, 0)
    b.icon:SetTexture(ARROW)
    if b.icon.SetRotation then b.icon:SetRotation(up and math.pi / 2 or -math.pi / 2) end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.text:SetPoint("LEFT", 24, 0)
    b:SetScript("OnClick", function() Menu.ScrollBy(f, (up and -1 or 1) * math.max(1, (f.last or 1) - (f.at or 1))) end)
    f[key] = b
    return b
end

-- Pure: the rows without those that aren't shown now (gone = true, set by a row's own refresh): the same table when there
-- are none (26.53.95: the small arrow's rows, only while it's the way in use).
function Menu.Here(items)
    local out
    for i, it in ipairs(items) do
        if it.gone and not out then
            out = {}
            for k = 1, i - 1 do out[k] = items[k] end
        elseif out and not it.gone then out[#out + 1] = it end
    end
    return out or items
end

-- Draws `items` into a panel's rows (no positioning: Open does that once). at: the row to start from
-- when they don't all fit (nil: where it was).
layout = function(f, list, items, at)
    items = Menu.Here(items)
    local n = 0
    local widest = 0
    local heights = {}
    f:SetWidth(Menu.MAX_W)   -- (rows at their widest while their text is measured)
    for i, it in ipairs(items) do
        n = i
        local r = row(f, list, i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 3, -PAD)
        r:SetPoint("TOPRIGHT", 0, -PAD)
        -- A line across: between sections (sep), or inside one (rule: it
        -- doesn't end the section when the menu folds, Menu.Fold).
        local isLine = it.sep == true or it.rule == true
        local h = isLine and 7 or ROW_H
        heights[i] = h
        r:SetHeight(h)
        r.line:SetShown(isLine)
        r.text:SetShown(not isLine)
        r.mark:SetShown(not isLine)
        -- (0.35.632) indent: a choice under another row moves right, its mark beside its words
        -- ("the gap isn't between the radio button and the option, but ... on the left").
        local ind = Menu.Indent(it)
        r.mark:ClearAllPoints(); r.mark:SetPoint("LEFT", 8 + ind, 0)
        r.text:ClearAllPoints(); r.text:SetPoint("LEFT", 24 + ind, 0); r.text:SetPoint("RIGHT", -18, 0)
        r.arrow:SetShown(it.section == true or it.opens == true)   -- (opens: the row opens a menu of its own)
        local boxed = Menu.HasBox(it) and not isLine
        if boxed then
            local b = boxOf(r)
            b:ClearAllPoints(); b:SetPoint("LEFT", 5 + ind, 0)
            b:SetHitRectInsets(-5 - ind, -(Menu.BOX_ROOM - 5 - Menu.BOX), 0, 0)
            b:SetChecked(it.checked and true or false)
            r.text:SetPoint("LEFT", Menu.BOX_ROOM + ind, 0)
        end
        if r.box then r.box:SetShown(boxed) end
        local steps = type(it.step) == "function" and not isLine
        if steps then
            local s = stepsOf(r)
            s.says:SetText(it.says and it.says() or "")
            r.text:SetPoint("RIGHT", -Menu.STEP_W - 4, 0)
        end
        if r.steps then for _, part in pairs(r.steps) do part:SetShown(steps) end end
        local painted = type(it.swatch) == "function" and not isLine
        if painted then
            painted = pcall(it.swatch, swatchOf(r))
            r.text:SetPoint("RIGHT", -Menu.SWATCH_W - 12, 0)
        end
        if r.swatch then r.swatch:SetShown(painted) end
        r.hl:SetShown(not (isLine or it.title or it.disabled or it.label))
        if not isLine then
            if it.section and not it.entry then   -- (entry: words like its neighbours', not a heading's)
                local state = Menu.SectionState(it.sub)
                r.text:SetText("|cffffd200" .. (it.text or "") .. "|r" .. (state and ("  |cff999999" .. state .. "|r") or ""))
            elseif it.title then
                r.text:SetText("|cffffd200" .. (it.text or "") .. "|r")
            elseif it.disabled then
                r.text:SetText("|cff777777" .. (it.text or "") .. "|r")
            elseif it.dim then   -- (all of it: no colour of its own stands out)
                r.text:SetText("|cff777777" .. Menu.Plain(it.text or "") .. "|r")
            else
                r.text:SetText(it.text or "")
            end
            r.mark:SetText(Menu.Mark(it))
            local okW, tw = pcall(r.text.GetUnboundedStringWidth or r.text.GetStringWidth, r.text)
            local pad = Menu.Indent(it) + (boxed and Menu.BOX_ROOM - 24 or 0) + (steps and Menu.STEP_W or 0) + (painted and Menu.SWATCH_W or 0)
            if okW and type(tw) == "number" and tw + pad > widest then widest = tw + pad end
        end
        r.item = it
        r:SetScript("OnClick", function(self, mb)
            if mb == "RightButton" then Menu.RightClick(it) return end
            if it.section then Menu.ShowSection(it, self) else Menu.Click(it) end
        end)
        -- Pointing at a section's row pops it out; pointing at any other row
        -- of the menu itself puts the pop-out away. `tip`: a line or two
        -- about the entry, beside the menu.
        r:SetScript("OnEnter", function(self)
            if f == frame then
                if it.section then Menu.ShowSection(it, self)
                elseif not it.sep and not it.rule then Menu.HideSection() end
            end
            Menu.ShowTip(self, it, f == fly)
            Menu.Try(it)
            if it.arm then it.arm(self) end   -- (26.53.144: one whose press the game has to get, ClickOpen.lua, MapOpen.lua)
        end)
        function r.Tip() Menu.ShowTip(r, r.item, f == fly) end   -- (the secure button over it has the mouse: MapOpen.lua)
        r:SetScript("OnLeave", function() GameTooltip:Hide(); Menu.Try(nil) end)
    end
    for i = n + 1, #list do list[i]:Hide() end
    -- Which of them show: all, or as many as the screen has room for from `at`.
    local room = Menu.Room() - 2 * PAD
    local first, last, most = Menu.View(heights, room, at or f.at)
    f.at, f.last, f.most, f.heights = first, last, most, heights
    local scrolls = most > 1
    local y = -PAD - (scrolls and Menu.MORE_H or 0)
    for i = 1, n do
        local r = list[i]
        local on = i >= first and i <= last
        if on then
            r:SetPoint("TOPLEFT", 3, y)
            r:SetPoint("TOPRIGHT", 0, y)
            y = y - heights[i]
        end
        r:SetShown(on)
    end
    local up, down = strip(f, true), strip(f, false)
    up:SetShown(scrolls); down:SetShown(scrolls)
    if scrolls then
        up.text:SetText(first > 1 and string.format("%d more", first - 1) or "")
        down.text:SetText(last < n and string.format("%d more: the mouse wheel", n - last) or "")
        up.icon:SetShown(first > 1); down.icon:SetShown(last < n)
    end
    f:SetHeight(scrolls and room + 2 * PAD or -y + PAD)
    f:SetWidth(Menu.WidthFor(widest))
    -- (The menu drawn again, a tick set in the pop-out: the open row stays lit.)
    if f == frame then Menu.MarkOpen() end
end

-- Moves a panel's rows on (by > 0) or back. -> true when it moved
function Menu.ScrollBy(f, by)
    if not (f and f:IsShown()) or (f.most or 1) <= 1 then return false end
    local isFly = f == fly
    local items = Menu.shown
    if isFly then items = Menu.openSection and Menu.openSection.sub end
    if not items then return false end
    local was = f.at
    local to = math.max(1, math.min(f.most, was + by))
    if to == was then return false end
    GameTooltip:Hide()
    if not isFly then Menu.HideSection() end   -- (its row moves away from under it)
    layout(f, isFly and flyRows or rows, items, to)
    return true
end
function Menu.Scroll(f, delta) return Menu.ScrollBy(f, -(delta or 0) * Menu.WHEEL_ROWS) end

-- A click on an entry. `stay` entries (ticks you set several of, like what
-- the route includes) keep the menu open: every entry with a `refresh`
-- function brings its own tick, text and disabled up to date, and the menu
-- is drawn again where it is.
-------------------------------------------------------------------------------
-- Back, at every level (0.35.814). "I love the '< All Dungeons' button as I'm going through
-- dungeons. I need it, but I need it at every level, not all the way down to Quests and then
-- back." A row with opens = true opens a menu of its own. That menu remembers the one it came
-- from (Menu.stack), and starts with "< <where you came from>": one level up, back to the same
-- section popped out. Two or more levels down, "<< <the first one>" under it. The pop-outs of
-- its folded sections start with the same rows, so they're never further than the row you're
-- on. A menu opened by itself names where it belongs (Open's opts.home: a dungeon's menu from
-- a quest badge still has "< All dungeons").
-------------------------------------------------------------------------------
Menu.stack = {}
Menu.PENDING_SECS = 1.5   -- (a row's menu opens a moment after its click: Dungeons.lua's C_Timer)

-- Pure: what a level is called on its back row: the section you came from (its title's backText
-- first: "All dungeons" for Dungeons), else the menu's first title, else "Back".
function Menu.LevelName(items, sectionText)
    if sectionText then
        for _, it in ipairs(items or {}) do
            if it.title and it.text == sectionText then return it.backText or Menu.Plain(it.text) end
        end
        return Menu.Plain(sectionText)
    end
    for _, it in ipairs(items or {}) do
        if it.title then return it.backText or Menu.Plain(it.text) end
    end
    return "Back"
end

-- Pure: the rows at the top of a menu with `stack` above it: one level up, and (two or more
-- down) the first level; then a rule. back(n): goes n levels up.
Menu.BACK_COLOUR = "|cffffd200"
function Menu.BackRows(stack, back)
    local out, n = {}, #(stack or {})
    if n == 0 then return out end
    out[#out + 1] = { text = Menu.BACK_COLOUR .. "<|r " .. tostring(stack[n].name), back = 1,
        tip = "Back one level: " .. tostring(stack[n].name) .. ".", func = function() back(1) end }
    if n >= 2 then
        out[#out + 1] = { text = Menu.BACK_COLOUR .. "<<|r " .. tostring(stack[1].name), back = n,
            tip = "Back to the first menu: " .. tostring(stack[1].name) .. ".", func = function() back(n) end }
    end
    out[#out + 1] = { rule = true }
    return out
end

-- The level a row of the menu on screen goes back to, if it opens a menu of its own: this menu,
-- with the folded section the row is in.
function Menu.LevelOf(it)
    local section
    for _, s in ipairs(Menu.shown or {}) do
        if s.section then
            for _, x in ipairs(s.sub or {}) do if x == it then section = s.text end end
        end
    end
    return { items = Menu.raw, again = Menu.again, section = section,
             name = Menu.LevelName(Menu.raw, section), at = GetTime(),
             row = frame and frame.at, flyRow = section and fly and fly.at or nil }   -- (how far down you'd scrolled)
end
-- A row about to open a menu of its own: that menu goes one level under this one.
function Menu.Opening(it)
    local ok, lvl = pcall(Menu.LevelOf, it)
    Menu.pending = ok and lvl or nil
    return Menu.pending
end
-- (26.53.22) That row's menu never came (it opened a window, or nothing), and you press the mouse somewhere else: the
-- next menu is one of its own. Within Menu.PENDING_SECS a right-click on Flow Cooldowns opened its options with a
-- "< back" to a menu you had closed. (Rows are clicked as the button comes up, so a press is always a later one.)
function Menu.ForgetOpening() Menu.pending = nil end
ns:On("GLOBAL_MOUSE_DOWN", Menu.ForgetOpening)

-- Back n levels (1: one up). The menu there, brought up to date (its `again` builds it anew;
-- else each entry's refresh), with the section you came from popped out.
function Menu.Back(n)
    local stack = Menu.stack
    local k = #stack - (n or 1) + 1
    local lvl = stack[k]
    if not lvl or k < 1 then return false end
    for i = #stack, k, -1 do stack[i] = nil end
    local items = lvl.items
    if lvl.again then
        local ok, fresh = pcall(lvl.again)
        if ok and type(fresh) == "table" then items = fresh end
    end
    for _, it in ipairs(items or {}) do
        if it.refresh then pcall(it.refresh, it) end
    end
    return Menu:Open(items or {}, { keep = true, again = lvl.again, section = lvl.section, row = lvl.row, flyRow = lvl.flyRow }) ~= false
end

-- Where the next menu goes: under the one a row just opened it from, else under its own home,
-- else at the top (a fresh right-click starts again).
local function stackFor(opts)
    local pending = Menu.pending
    Menu.pending = nil
    if opts.keep then return end
    if pending and (GetTime() - (pending.at or 0)) <= Menu.PENDING_SECS then
        Menu.stack[#Menu.stack + 1] = pending
        return
    end
    Menu.stack = {}
    local h = opts.home
    if h then
        Menu.stack[1] = { again = h.build, section = h.section, name = h.name or h.section or "Back" }
    end
end

function Menu.Click(it)
    if it.sep or it.rule or it.title or it.disabled or it.section or it.label then return end   -- (label: a heading for the rows under it)
    if Menu.HasBox(it) and Menu.CtrlHeld() then return Menu.Tick(it) end   -- (Ctrl + click anywhere on such a row: its box)
    if it.opens then Menu.Opening(it) end   -- (before the menu closes: which section it's in)
    if not it.stay then Menu:Close() end
    if it.func then
        local ok, err = pcall(it.func)
        if not ok then ns:Print("menu: " .. tostring(err)) end
    end
    if it.stay and frame and frame:IsShown() then Menu:Redraw() end
end
-- (0.35.910) A right-click on an entry with `right` (a function): it runs, and the menu is built again
-- where it is (its `again`), so the entry shows what changed. Any other entry: nothing.
function Menu.RightClick(it)
    if not (it and type(it.right) == "function") or it.disabled then return false end
    local ok, err = pcall(it.right)
    if not ok then ns:Print("menu: " .. tostring(err)) return false end
    if Menu.again and frame and frame:IsShown() then
        local okL, lvl = pcall(Menu.LevelOf, it)   -- (a row of a pop-out: that pop-out stays open)
        local okA, fresh = pcall(Menu.again)
        if okA and type(fresh) == "table" then
            lvl = okL and lvl or {}
            Menu:Open(fresh, { keep = true, again = Menu.again, section = lvl.section, row = lvl.row, flyRow = lvl.flyRow })
        end
    elseif frame and frame:IsShown() then Menu:Redraw() end
    return true
end
function Menu:Redraw()
    for _, it in ipairs(self.items or {}) do
        if it.refresh then pcall(it.refresh, it) end
    end
    if not (frame and self.items) then return end
    -- The same rows again (the fold is kept: the open pop-out shows the same
    -- section's entries, brought up to date).
    layout(frame, rows, self.shown or self.items)
    local open = Menu.openSection
    if open and fly and fly:IsShown() then layout(fly, flyRows, open.sub) end
end
-- (26.51.18) Entries whose words follow Ctrl ("Add to my custom route", with Ctrl "Only this quest": Nav.lua
-- N.CustomAddItem, marked customAdd; "Open it", with Ctrl "Open in WoW's quest log": StepMenu.lua, marked ctrlWords): the
-- menu on screen is drawn again as Ctrl goes down or up, each entry's refresh giving it the words for now. The entry
-- the mouse is on gets its tooltip again, and what its press needs (arm).
function Menu.HasCtrlWords(items)
    for _, it in ipairs(items or {}) do if type(it) == "table" and (it.customAdd or it.ctrlWords) then return true end end
    return false
end
function Menu.CtrlChanged()
    for _, list in ipairs({ rows, flyRows }) do
        for _, r in ipairs(list) do
            if r:IsShown() and r.item and r.item.ctrlTip and r:IsMouseOver() then Menu.ShowTip(r, r.item, list == flyRows) end
        end
    end
    if not (frame and frame:IsShown() and Menu.HasCtrlWords(Menu.items)) then return false end
    Menu:Redraw()
    for _, r in ipairs(rows) do
        local it = r:IsShown() and r:IsMouseOver() and r.item
        if it and (it.customAdd or it.ctrlWords) then
            Menu.ShowTip(r, it)
            if it.arm then it.arm(r) end
        end
    end
    return true
end
-- (26.53.312) A row that says what it's busy with (marked live; "Made clean (roads): working, 40%") has news: the menu on the
-- screen gets it. -> was there one
function Menu.LiveChanged()
    if not (frame and frame:IsShown()) then return false end
    for _, it in ipairs(Menu.items or {}) do
        if it.live then Menu:Redraw() return true end
    end
    return false
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if type(key) == "string" and key:find("CTRL") then pcall(Menu.CtrlChanged) end
end)

-- (0.35.608) "I also don't really think we should be allowing context menu opening during combat ... We
-- never want something to open accidentally in combat." No Flow menu opens in a fight (a right-click
-- on the arrow, a button, the meters, the tracker); after it, they do. -> false when it didn't open.
-- (0.35.916) "In combat, I can't look at the dungeon quest, even though I'm tanking ... it'd be nice if I
-- could have some of that stuff open and interact with it, even while we're in the middle of combat." Both
-- wishes stand: by default no menu opens in a fight (0.35.608's), and "Flow's menus open in a fight" (On your
-- screen) lets the menus of Flow's windows open in one (the Flow Tracker's, Flow Dungeon Map's: callers pass
-- opts.fightOK). The menus of Flow's buttons never do: their entries change the buttons, which the game locks
-- in a fight. allowed: this menu may open in a fight now.
-- (26.51.47) "let's just allow all flow windows to be open in combat. Editing everything in combat." Every
-- Flow menu opens in a fight now, the buttons' too: a choice that changes what a button casts is saved at once
-- and the button takes it as the fight ends (AfterCombat.lua). Untick "Flow's menus open in a fight" for
-- 0.35.608's way (none in a fight, so nothing opens by a stray right-click).
function Menu.CanOpen(inCombat, allowed) return not inCombat or allowed == true end
-- In a fight now (the tests stand in for it).
function Menu.InFight() return InCombatLockdown() and true or false end
function Menu.InFightOn() return not (ns.db and ns.db.settings and ns.db.settings.menusInFight == false) end
Menu.FIGHT_NOTE = "In a fight, Flow's right-click menus wait until it's over (\"Flow's menus open in a fight\" is unticked: "
    .. "Flow Settings, On your screen). Clicks work in a fight either way."
-- Pure: the words a tooltip adds about a right-click menu: nil when it opens now. inCombat: a fight is on;
-- on: the setting.
function Menu.FightNote(inCombat, on)
    if inCombat and not on then return Menu.FIGHT_NOTE end
    return nil
end
-- opts (all optional): under = a region: the menu hangs from it and not at the mouse, up = true: stands on it (a dropdown, ns.ui.Drop:
-- nothing but its own rows, then). again = a function that builds these items anew (going back to them);
-- home = { name, section, build }: where this menu belongs when it's opened by itself (its
-- "< name" row opens build() with that section popped out); section = a folded section to pop
-- out at once; keep = (Back) the levels above stay as they are; row, flyRow = the first row to show of a menu
-- and of its pop-out when they're too tall for the screen (where you'd scrolled to). (fightOK, a Flow window's menu: every menu
-- is one since 26.51.47.)
function Menu:Open(items, opts)
    if not Menu.CanOpen(Menu.InFight(), Menu.InFightOn()) then
        Menu.refused = (Menu.refused or 0) + 1
        Menu.pending = nil
        -- (0.35.916) Not refused in silence: once a fight, the right-click says why nothing opened.
        if not Menu.toldThisFight then
            Menu.toldThisFight = true
            ns:Print(Menu.FIGHT_NOTE)
        end
        return false
    end
    opts = opts or {}
    items = items or {}
    local okS, errS = pcall(stackFor, opts)
    if not okS then Menu.stack = {}; ns:Log("menu", "back: " .. tostring(errS)) end
    self.raw, self.again = items, opts.again   -- (what going back here opens again)
    -- One level down or more: the way back first (never stops the menu opening).
    local okB, back = pcall(Menu.BackRows, Menu.stack, Menu.Back)
    if okB and #back > 0 then
        local all = {}
        for _, it in ipairs(back) do all[#all + 1] = it end
        for _, it in ipairs(items) do all[#all + 1] = it end
        items = all
    elseif not okB then ns:Log("menu", "back rows: " .. tostring(back)) end
    -- Hidden Flow windows: "Show ..." at the end of every menu.
    local hidden = opts.under and {} or Menu.HiddenWindowItems()
    for _, it in ipairs(items) do if it.title and it.text == Menu.SHOW then hidden = {} break end end
    if #hidden > 0 then
        local all = {}
        for _, it in ipairs(items) do all[#all + 1] = it end
        all[#all + 1] = { sep = true }
        for _, it in ipairs(hidden) do all[#all + 1] = it end
        items = all
    end
    self.items = items              -- every entry, flat (tests read them)
    self.shown = Menu.Fold(items)   -- the rows on screen: later sections folded
    -- Each pop-out starts with the way back too.
    if okB and #back > 0 then
        for i, s in ipairs(self.shown) do
            if s.section and s.sub then
                local own = {}   -- (a copy: an entry's pull-out is the caller's own, and may be opened again)
                for k, v in pairs(s) do own[k] = v end
                own.sub = {}
                for _, it in ipairs(back) do own.sub[#own.sub + 1] = it end
                for _, it in ipairs(s.sub) do own.sub[#own.sub + 1] = it end
                self.shown[i] = own
            end
        end
    end
    GameTooltip:Hide()
    if not frame then build() end
    Menu.HideSection()
    layout(frame, rows, self.shown, opts.row or 1)
    local scale = UIParent:GetEffectiveScale()
    local x, cy = GetCursorPosition()
    frame:ClearAllPoints()
    if opts.under then frame:SetPoint(opts.up and "BOTTOMLEFT" or "TOPLEFT", opts.under, opts.up and "TOPLEFT" or "BOTTOMLEFT", 0, opts.up and 2 or -2)
    else frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 4, cy / scale - 4) end
    catcher:Show()
    frame:Show()
    -- Back to a section: popped out again, as it was when you left it.
    if opts.section then
        for i, it in ipairs(Menu.Here(self.shown)) do
            if it.section and it.text == opts.section then
                if not rows[i]:IsShown() then   -- (scrolled out of sight: on to it)
                    layout(frame, rows, self.shown, Menu.ViewFor(frame.heights, Menu.Room() - 2 * PAD, frame.at, i))
                end
                Menu.ShowSection(it, rows[i])
                if opts.flyRow then layout(fly, flyRows, it.sub, opts.flyRow) end
                break
            end
        end
    end
    return true
end
-- (Tests) the rows of the menu and of its pop-out.
function Menu._Rows() return rows, flyRows end

-- (0.35.807) A group of kinds as menu rows (Nav.lua "routeKindGroup"): the group's tick, then a tick for
-- each kind in it, indented. The group's tick off: none of them is on the route (they show unticked);
-- ticking one ticks the group again.
function Menu.GroupItems(group)
    local nav = ns.nav
    local gdef = ns:Get("routeKindGroup", group)
    if not (nav and gdef) then return {} end
    local items = {}
    local short = ns.settings.Shorten
    items[#items + 1] = { text = gdef.label, tip = gdef.tip, kindGroup = group, stay = true,
        checked = nav:GroupOn(group),
        refresh = function(it) it.checked = nav:GroupOn(group) end,
        func = function() nav:SetGroup(group, not nav:GroupOn(group)) end }
    for _, k in ipairs(nav.Kinds()) do
        local key, def = k.key, k.def
        if def.group == group then
            items[#items + 1] = short({ text = def.label, tip = nav.KindTip(def), kind = key, stay = true, minor = true, indent = true,
                checked = nav:Includes(key),
                refresh = function(it) it.checked = nav:Includes(key) end,
                func = function() nav:SetKind(key, not nav:Includes(key)) end }, def.label, nav.KindTip(def))
        end
    end
    return items
end

-- "Planner" (26.53.210): the way into Flow Planner, then the rules the route goes by: the ticks whose home is the route
-- (SettingsHomes.lua), a grey heading for each `under`. Those the menu has elsewhere (rows) stay there.
function Menu.PlanItems(...)
    local have = {}
    for i = 1, select("#", ...) do
        for _, it in ipairs(select(i, ...)) do
            if it.text then have[it.text] = true end
            if it.same then have[it.same] = true end
        end
    end
    local S = ns.settings
    local parts, by = {}, {}
    for _, def in ipairs(S.HomeChecks("route")) do
        if def.get and def.set and not have[def.label] then
            local under = S.Under(def) or "More"
            if not by[under] then by[under] = {}; parts[#parts + 1] = under end
            table.insert(by[under], def)
        end
    end
    local out = { { text = "Open the planner...", planner = true, tip = "Flow Planner: your route as a few stops in order, each with why it comes there.",
        func = function() ns.planView.Show() end } }
    for _, under in ipairs(parts) do
        out[#out + 1] = { rule = true }
        out[#out + 1] = { text = under, disabled = true, caption = true }
        for _, def in ipairs(by[under]) do out[#out + 1] = S.TickRow(def, "route") end
    end
    return out
end

-- The route's ticks that stand in another part of its menu than "Planner": "Party".
function Menu.UnderItems(under)
    local S, out = ns.settings, {}
    for _, def in ipairs(S.HomeChecks("route")) do
        if S.Under(def) == under then out[#out + 1] = S.TickRow(def, "route") end
    end
    return out
end

-- "Route includes": one tick per kind of step (Nav.lua N.Kinds; Goals.lua
-- registers Flow's), all or none in one click, and under Professions whether
-- they ride on the route or on their own faint arrow. The ticks stay open so
-- you can set several.
function Menu.KindItems()
    local nav = ns.nav
    local items = { { title = true, text = "Route" } }   -- (0.35.632: was "Route includes")
    -- On a custom route (0.35.377): your lines stand in for the quest kinds
    -- (ticked and greyed: clear the custom route to leave it), and the other
    -- kinds are the custom route's own ticks (Focus.lua).
    local F = ns.focus
    local custom = F and F.KindsOn and F.KindsOn() or false
    if custom then
        local _, _, titles = F.Sets()
        items[#items + 1] = { text = F.Text(titles), custom = true, checked = true, disabled = true,
            tip = (ns.onlyQuest.One() and "Your custom route is this and nothing else: the ticks below count once there's something more on it."
                or "What you put on your custom route is there in place of the quest kinds below. The other ticks are the errands done on the way; they're kept apart from your usual route's.")
                .. " To leave: the entry at the top." }
    end
    -- (26.52.3) In professions mode (ProfFocus.lua) the quest kinds are off until you stop it; your ticks are kept.
    local PF = ns.profFocus
    local profsOnly = PF and PF.On()
    local groupDone = {}
    for _, k in ipairs(nav.Kinds()) do
        local key, def = k.key, k.def
        local name = ns.settings.ShortOf(def.label) or def.label
        if profsOnly and key ~= "professions" and PF.KindOf(def) ~= nil then
            items[#items + 1] = { text = name .. " (professions mode instead)", kind = key, disabled = true, checked = nav:Includes(key),
                tip = "Professions mode is on: the route is the professions you ticked and their training. Your usual tick here comes back when you stop it." }
        elseif def.group then
            -- (0.35.807) A group of kinds (Flight paths: the ones to learn, flights on the route): its tick,
            -- then its kinds under it, all where the first of them comes.
            if not groupDone[def.group] then
                groupDone[def.group] = true
                for _, it in ipairs(Menu.GroupItems(def.group)) do items[#items + 1] = it end
            end
        elseif custom and F.Replaces(key) then
            items[#items + 1] = { text = name .. " (your custom route instead)", kind = key, disabled = true, checked = false,
                tip = "On a custom route the quest lines you picked are the quests on your route. Your usual tick here comes back when you clear it." }
        elseif key ~= "professions" then   -- (professions: a section of their own, Menu.ProfessionItems)
            items[#items + 1] = ns.settings.Shorten({ text = def.label, tip = nav.KindTip(def), kind = key, stay = true,
                checked = nav:Includes(key),
                refresh = function(it) it.checked = nav:Includes(key) end,
                func = function() nav:SetKind(key, not nav:Includes(key)) end }, def.label, nav.KindTip(def))
        end
    end
    items[#items + 1] = { rule = true }   -- (a line above Select all, 0.35.226)
    items[#items + 1] = { text = "Select all", stay = true, func = function() nav:SetAllKinds(true) end }
    items[#items + 1] = { text = "Clear all", stay = true, func = function() nav:SetAllKinds(false) end }
    return items
end

-- Professions, a section of its own right after Route (26.52.3): professions mode (ProfFocus.lua: which ones
-- take over the route), then how profession steps fit into your usual route: a tick and its ways.
function Menu.ProfessionItems()
    local nav, PF = ns.nav, ns.profFocus
    local items = {}
    if PF then
        local ok, mode = pcall(PF.MenuItems)
        if ok then items = mode else ns:Log("menu", "professions mode's rows failed: " .. tostring(mode)) end
    end
    items[#items + 1] = { rule = true }
    items[#items + 1] = { text = "On your usual route", disabled = true, caption = true }
    -- (0.35.632) A heading with its four ways under it, the same four as the profession arrow's own menu.
    -- It was a tick with three ways, and "On the minimap only" (in the small arrow's menu) unticked it:
    -- "it unchecks profession, so I don't think it'll show it at all." Every way shows them; choosing one
    -- turns Professions on. (0.35.635) And a tick again: "I should be able to completely turn them off ...
    -- if any of those 4 are selected, then it's on." Off: not on the route, the minimap or the map.
    -- (In professions mode they are the route, so these are greyed; your choice is kept.)
    local function off(it) it.disabled = PF and PF.On() or nil end
    local def = ns:Get("routeKind", "professions")
    local function tick(it) it.checked = nav:Includes("professions"); off(it) end
    local head = { text = def.label, tip = (nav.KindTip(def) or "") .. " Untick to turn profession steps off entirely: not on the route, the minimap or the map.",
        kind = "professions", stay = true, refresh = tick,
        func = function() nav:SetKind("professions", not nav:Includes("professions")) end }
    tick(head)
    items[#items + 1] = head
    for _, m in ipairs(nav.PROF_WAYS) do
        local function sub(it) it.checked = nav.ProfShow() == m.mode; off(it) end
        local it = { text = m.text, radio = true, stay = true, minor = true, indent = true, tip = m.tip, profMode = m.mode,
            func = function() nav:SetProfShow(m.mode) end, refresh = sub }
        sub(it)
        items[#items + 1] = it
    end
    return items
end

-- The Flow menu: the entries every Flow menu shares (the arrow, the Flow
-- Tracker, a step on the map, the Flow Router's Route button). One section
-- for each thing you'd come here to do, always in this order (0.35.182:
-- "it needs to be better organized, cleaner sections"):
--
--   Order                 how the route is sorted
--   Route includes        which kinds of steps are on it; clear your skips
--   Planner               Flow Planner, and the rules the route goes by (26.53.210)
--   Professions           professions mode (the route is only them), and how they fit your usual route
--   Go to the nearest...  repair, vendor, flight master, inn, mailbox, bank
--   Waypoint              set one, follow someone, clear it
--   Dungeons              (when a run fits your level)
--   Party                 (in a group)
--   Zones                 which zones to quest in
--   Map                   what Flow draws on the world map, how much of the route, how the path looks, the minimap (the map button's menu)
--   Show                  everything of Flow's on your screen, a tick each, in parts (ShowMenu.lua, 26.53.297)
--   Windows               opens one: Settings, Improvements, Professions, Banker, Buttons, Look (never a tick)
--
-- Every entry is under a title (nothing loose at the bottom), and no entry
-- is in two places. A section with nothing in it is left out. The menu
-- folds each section into one row (Menu.Fold).
-- (26.53.297) A row is the thing itself in a word or two, without "Flow" and without what it's for: that's its tip's.
Menu.SECTIONS = { "Flow is half loaded", "Professions mode", "Custom route", "Order", "Route", Menu.PLANNER, "Professions", "Quests", "Nearest...", "Waypoint", "Dungeons", "Party",
                  "Zones", Menu.MAP, Menu.SHOW, "Windows", "Dev" }   -- (0.35.1013: Dev, on a developer install only)

-- Flow's buttons (0.35.564: "all those options for the buttons should just move to the buttons"):
-- everything about them is in Flow Buttons (26.52.57); here, the way there.
function Menu.ButtonItems()
    return {
        { text = "Flow Edit Mode: move and size the buttons, cooldowns, buffs, frames",
          tip = "Edit mode (also on every button's right-click): every button shows with its jobs and can be dragged, and Flow Buttons opens with a tab for each button and one for how many, where they go and how they look. Click a button for its tab. Close Flow Buttons when you're done. /flow jobs",
          func = function() if ns.buttonsView then ns.buttonsView:Open() end end },
    }
end

-- What left the menu for Flow Settings: each a group there, a small heading
-- and the same entries (a tick stays a tick, an action becomes a button).
function Menu.SettingsSections()
    local out = {}
    -- (26.53.210: the arrow's look and the flight paths stood here; they're in the arrow's menu and the Flow menu, Route.)
    -- (26.52.1) Menu rows that stand on Flow's page too, for what touches many things: ns:Register("settingsSection", key,
    -- { group, topic, title, build }). One thing's own rows are in its own menu, or on its tab of Flow HUD (S.HOMES).
    for _, sec in ns:Each("settingsSection") do
        if type(sec) == "table" and type(sec.build) == "function" then out[#out + 1] = sec end
    end
    return out
end

-- (26.52.1) One choice of a few: a radio row that stays open. `choice` names the group: Flow Settings and Flow Edit
-- Mode's options draw the group as one row of buttons. (26.52.75: here from BuffStrip.lua, for every bar's menu.)
function Menu.Radio(kind, choice, text, isOn, set, tip)
    return { kind = kind, choice = choice, text = text, radio = true, stay = true, tip = tip,
        checked = isOn() and true or false,
        refresh = function(it) it.checked = isOn() and true or false end,
        func = set }
end
-- (26.53.310) A list of ticks that Auto can manage: one tick at its top, "Let Auto manage zones". Ticked: its rows are dimmed and show
-- none of your ticks. A click on one ticks it and takes the top tick off; Auto itself stays on either way. The zones have it (FM.ZONES,
-- FocusMode.lua); any other list is a part of its own, with the same two calls. "The same can happen on the dungeons."
-- part = { what = "zones", shows = fn() -> does Auto lead now (the tick is there)?, on = fn() -> it manages them, set = fn(on),
--   now = fn(id) -> it's on this one now (never dimmed), tip = fn() -> lines }
function Menu.AutoTick(part)
    local it = { text = ns.theme:ModeText("auto", "Let " .. ns.focusMode.NAME .. " manage " .. part.what), stay = true, leads = true, state = ns.focusMode.NAME, autoTick = part.what,
        func = function() part.set(not part.on()) end }
    it.refresh = function(row)
        row.gone = not part.shows() or nil
        row.checked, row.tipLines = part.on() and true or false, part.tip()
    end
    it.refresh(it)
    return it
end
-- For a row's `dim`: true, or nil.
function Menu.AutoDim(part, id) return part.shows() and part.on() and not part.now(id) or nil end
-- (26.52.75) Which way a bar grows, as parts for Menu.SafeRows: its heading, up, down, left, right, by its place.
-- get() -> the way you chose, or nil; set(dir or nil); auto: what "By its place" does, in words.
-- (26.53.248) place() -> the way it grows by its place now, chosen or not, by the same rule as the bar: "By its place (up)".
-- Menu.grows[kind] = { place, said }: what the rows said last, so Flow HUD sees when it's another one (EditPanes.lua, P.Watch).
Menu.grows = {}
function Menu.GrowParts(kind, choice, get, set, auto, place)
    local g = { place = place }
    Menu.grows[kind] = g
    local function words()
        g.said = place and place() or nil
        return ns.ByPlaceText(g.said)
    end
    local parts = { function() return { title = true, text = choice } end }
    for _, d in ipairs(ns.GROWS or {}) do
        parts[#parts + 1] = function()
            return Menu.Radio(kind, choice, d:sub(1, 1):upper() .. d:sub(2), function() return get() == d end, function() set(d) end,
                "The same as Flow Edit Mode's Grow.")
        end
    end
    parts[#parts + 1] = function()
        local row = Menu.Radio(kind, choice, words(), function() return not ns.IsGrow(get()) end, function() set(nil) end, auto)
        local tick = row.refresh
        row.refresh = function(it) tick(it); it.text = words() end
        return row
    end
    return parts
end

-- (26.52.1) Menu rows built one at a time: parts is a list of functions, each returning one row (or nil).
-- One that fails is left out (and logged under `area`), so the menu still opens.
function Menu.SafeRows(parts, area)
    local out = {}
    for _, fn in ipairs(parts or {}) do
        local ok, row = pcall(fn)
        if ok and type(row) == "table" then out[#out + 1] = row
        elseif not ok then ns:Log(area or "menu", "a menu row failed: " .. tostring(row)) end
    end
    return out
end

-- A section with nothing in it: one greyed row that says why (pure).
--   why: "no quest data" | "reading" | nil (just nothing to list)
-- What the game says about the quest add-ons (0.35.491: "something broke, it
-- says Questie's data isn't there, can we fix that?"). Questie itself hadn't
-- been loaded by the game that session, and nothing of Flow's said so: only
-- that its data was missing. Now the game's own word on each is read.
Menu.QUEST_ADDONS = { "Questie", "QuestieDB" }
-- One add-on as the game has it: { name, loaded, loadable, reason, enabled }.
function Menu.AddOnState(name)
    local CA = C_AddOns
    local st = { name = name }
    local isLoaded = (CA and CA.IsAddOnLoaded) or _G.IsAddOnLoaded
    local info = (CA and CA.GetAddOnInfo) or _G.GetAddOnInfo
    local enabled = (CA and CA.GetAddOnEnableState) or nil
    if isLoaded then
        local ok, a, b = pcall(isLoaded, name)
        st.loaded = ok and (b == true or (b == nil and a == true)) or false
    end
    if info then
        local ok, _, _, _, loadable, reason = pcall(info, name)
        if ok then st.loadable, st.reason = loadable and true or false, reason end
    end
    if enabled then
        local who = UnitName and UnitName("player") or nil
        local ok, n = pcall(enabled, name, who)
        if ok and type(n) == "number" then st.enabled = n > 0 end
    end
    return st
end
-- Pure: why there's no quest data, in a few words, from those states (the
-- first add-on that isn't loaded speaks). nil: all loaded.
function Menu.AddOnWhy(states)
    for _, st in ipairs(states or {}) do
        if not st.loaded then
            local r = tostring(st.reason or ""):upper()
            if r:find("MISSING") and not r:find("DEP") then return st.name .. " isn't installed" end
            if r:find("DISABLED") or st.enabled == false then return st.name .. " is switched off for this character (the AddOns list)" end
            if r:find("INTERFACE") then return "the game calls " .. st.name .. " out of date and won't load it" end
            if r:find("DEP") then return st.name .. " is missing an add-on it needs" end
            if r:find("CORRUPT") then return "the game can't read " .. st.name .. "'s files" end
            if r ~= "" then return "the game didn't load " .. st.name .. " (" .. r:lower() .. ")" end
            return "the game didn't load " .. st.name
        end
    end
    return nil
end
function Menu.QuestAddOnWhy()
    local states = {}
    for _, name in ipairs(Menu.QUEST_ADDONS) do
        local ok, st = pcall(Menu.AddOnState, name)
        if ok then states[#states + 1] = st end
    end
    return Menu.AddOnWhy(states), states
end
function Menu.EmptyText(title, why, detail)
    if why == "no quest data" and detail then return "No " .. title:lower() .. " to list: " .. detail end
    if why == "no quest data" then return "No " .. title:lower() .. " to list: Questie is loaded, but its quest data isn't ready" end
    if why == "reading" then return "Reading the quest data: " .. title:lower() .. " show in a moment" end
    return "No " .. title:lower() .. " to list right now"
end
function Menu.EmptyRow(title, why)
    local detail = why == "no quest data" and Menu.QuestAddOnWhy() or nil
    return { text = "|cff888888" .. Menu.EmptyText(title, why, detail) .. "|r", disabled = true,
             tip = "Flow reads dungeons and zones from Questie's quest data. /flow menusections says what each part of this menu found." }
end
function Menu.WhyEmpty()
    local src = ns.Get and ns:Get("questSource", "questie")
    local ok, there = pcall(function() return src ~= nil and src.available() end)
    if not (ok and there) then return "no quest data" end
    if ns.whereNext and ns.whereNext.scanning then return "reading" end
    return nil
end
-- For the diagnostics: what each section of the menu found.
function Menu.Lines()
    local nav = ns.nav
    local out = { "Flow: the Flow menu's sections:" }
    local function count(name, fn, ...)
        if not fn then out[#out + 1] = "  " .. name .. ": no such part" return end
        local ok, res = pcall(fn, ...)
        out[#out + 1] = string.format("  %s: %s", name, ok and (type(res) == "table" and (#res .. " row(s)") or tostring(res)) or ("FAILED: " .. tostring(res)))
    end
    count("Dungeons", ns.dungeons and ns.dungeons.MenuItems, ns.dungeons)
    count("Zones", nav and nav.ZoneMenuItems)
    out[#out + 1] = "  why one would be empty: " .. tostring(Menu.WhyEmpty() or "nothing wrong with the quest data")
    local why, states = Menu.QuestAddOnWhy()
    for _, st in ipairs(states or {}) do
        out[#out + 1] = string.format("  the game on %s: loaded %s, can be loaded %s, its reason %s, ticked for this character %s",
            st.name, tostring(st.loaded), tostring(st.loadable), tostring(st.reason), tostring(st.enabled))
    end
    out[#out + 1] = "  in words: " .. tostring(why or "both are loaded")
    local ok, items = pcall(Menu.RouteItemsRaw, Menu)
    local titles = {}
    for _, it in ipairs(ok and items or {}) do if it.title then titles[#titles + 1] = tostring(it.text) end end
    out[#out + 1] = "  in the menu now: " .. (ok and table.concat(titles, ", ") or ("FAILED: " .. tostring(items)))
    return out
end
ns.commands.menusections = function() for _, l in ipairs(Menu.Lines()) do print(l) end end

-- The Flow menu's Order section: what the route goes by, and what belongs to that.
function Menu.OrderItems()
    local function items(fn)   -- (one that fails is left out, and logged)
        local ok, res = pcall(fn)
        if not ok then ns:Log("menu", "a part of Order failed: " .. tostring(res)) end
        return ok and type(res) == "table" and res or {}
    end
    -- (26.53.228) Three orders, one of them on: Auto (Flow chooses the zones and the quests, FocusMode.lua), Shortest path, and your own
    -- Custom route. (26.53.195) While professions mode leads, that's what's ticked, and an order ends it.
    local RM = ns.routeMode
    local lead, lit = RM.Lead(), RM.Order()
    local ends = lead and (lead.words .. " ends, and your route goes by this.") or nil
    local order = {
        { text = ns.theme:ModeText("distance", "Shortest path"), radio = true, checked = lit == "distance",
            tip = (lit ~= "distance" and ends) or "The nearest steps first, in the zones you ticked. Quests 3 or more levels above you wait.", func = function() RM.Choose("distance") end },
    }
    -- On while you've changed the route yourself (a ^, Add to my custom route, Flow Planner). (26.53.256) It opens Flow Planner, the one way in.
    local entry = ns.planView.Entry()
    order[2] = { text = ns.theme:ModeText("custom", entry.text), radio = true, checked = entry.on or false, plan = true, tip = entry.tip, func = entry.func }
    if lead and not lead.row then
        table.insert(order, 1, { text = RM.LeadText(lead), radio = true, checked = true, func = lead.menu,
            tip = "It leads your route now. Choose another order below to end it, or click here to change it." })
    end
    for i, it in ipairs(items(ns.focusMode.Rows)) do table.insert(order, i, it) end
    order[#order + 1] =
        -- (26.53.154: one setting, the same words as in Flow Settings. Which zones' new quests are on the route is ticked under Zones.)
        { text = "Finish each zone before leaving it", checked = ns.nav.ZonesFirstSet(),
          tip = "On: one zone at a time: the one you're in, then the one you can be done with soonest, on any continent. What you started comes before new quests elsewhere, in a ticked zone or not; what's too hard for now doesn't keep you. "
            .. "Off: the zone you're in comes first, then the shortest trip, and an unticked zone is left out. Either way Flow never offers a quest to pick up in a zone you haven't ticked.",
          func = function() ns.nav.SetZonesFirst(not ns.nav.ZonesFirstSet()) end }
    return order
end

function Menu:RouteItemsRaw()
    local nav = ns.nav
    local sort = ns.xpValue:Mode()
    local items = {}
    -- A section: a line above it (not above the first), its title, its
    -- entries. One with no entries is left out.
    local function section(title, entries, backText)   -- (backText: what a menu opened from it calls it, "< Your zones")
        if not entries or #entries == 0 then return end
        if #items > 0 then items[#items + 1] = { sep = true } end
        items[#items + 1] = { title = true, text = title, backText = backText }
        for _, it in ipairs(entries) do items[#items + 1] = it end
    end
    -- (One failing builder must not stop the menu opening: it's logged.)
    local function safe(fn, ...)
        if not fn then return {} end
        local ok, res = pcall(fn, ...)
        if ok and type(res) == "table" then return res end
        if not ok then ns:Log("menu", "a section failed: " .. tostring(res)) end
        return {}
    end


    -- (26.53.233) Loaded while it was being updated: above everything, for half of what's below may be broken.
    if ns.halfLoad.On() then
        section("Flow is half loaded", { { text = "|cffff8080Reload now|r", tip = ns.halfLoad.SAY, halfLoad = true, func = function() ns.testWindow.Reload() end } })
    end
    -- (26.52.3) In professions mode: the way out first, as a custom route has.
    section("Professions mode", safe(ns.profFocus and ns.profFocus.StopItems))
    -- Order (the default first).
    -- On a custom route: one click out of it, above everything else (0.35.358:
    -- "I just have to go down to it and hover it").
    if sort == "custom" then
        section("Custom route", {
            -- (26.53.214: one that's "only" something has your own waiting behind it: the entry is the way back to it.)
            { text = ns.onlyQuest.On() and ("|cffff8080" .. ns.onlyQuest.BACK .. "|r") or "|cffff8080Clear your custom route|r (back to " .. nav.OrderName() .. ")",
              tip = ns.onlyQuest.Now() or ns.focus.StateText(), func = ns.focus.ClearClick },
        })
    end
    local order = safe(Menu.OrderItems)
    section("Order", order)

    -- Route includes: the kinds of steps, the dungeon run on its own
    -- (Dungeons.lua, pull request 20), and the steps you skipped.
    local includes = {}
    for i, it in ipairs(Menu.KindItems()) do
        if i > 1 then includes[#includes + 1] = it end   -- (its own title: the section's)
    end
    local D = ns.dungeons
    if D and D.RouteItem then
        local ok, it = pcall(D.RouteItem, D)
        if ok and it then includes[#includes + 1] = it end
    end
    -- The dungeon key above the Flow Tracker (Flow's dungeon suggestions): a
    -- tick here too, where you choose what the route has (0.35.226).
    if D and D.Suggest then
        includes[#includes + 1] = D:KeyItem()
    end
    local nHidden = 0
    for _ in pairs(ns.db.nav.hidden or {}) do nHidden = nHidden + 1 end
    -- (0.35.495: "an option to follow paths, on by default ... I can toggle
    -- it off if it's causing problems." The same switch as in Flow Settings.)
    includes[#includes + 1] = { rule = true }
    includes[#includes + 1] = { text = "Follow paths I've walked", stay = true, minor = true, paths = true, same = "Arrow follows paths you've walked",
        checked = ns.db.nav.arrowPaths ~= false,
        tipLines = { "Follow paths I've walked", "On: where you've walked before, the arrow leads along that path (round a cliff, up a ramp, into a cave).",
            "Off: the arrow points straight at the step. Ways in and out of a city (a lift, a gate) are still used." },
        refresh = function(it) it.checked = ns.db.nav.arrowPaths ~= false end,
        func = function() ns.db.nav.arrowPaths = (ns.db.nav.arrowPaths == false) end }
    includes[#includes + 1] = ns.questBuy.MenuItem()   -- (26.53.189: QuestBuy.lua, ShopAhead.lua)
    includes[#includes + 1] = { rule = true }   -- (and above Clear all skips)
    includes[#includes + 1] = { text = string.format("Clear all skips (%d)", nHidden), disabled = nHidden == 0,
        tip = "Every step you skipped is back on the route.", func = function() ns.commands.nav("unskip") end }
    section("Route", includes)
    local asks = safe(Menu.UnderItems, "Party")   -- (below)
    section(Menu.PLANNER, safe(Menu.PlanItems, order, includes, asks))
    section("Professions", safe(Menu.ProfessionItems))
    -- How far above you a quest may be (0.35.379, QuestData.lua).
    -- (0.35.643: "Quests", was "Quest levels"; a grey heading inside says what its choices are.)
    local quests = { { text = "How far above you a quest may be", disabled = true, caption = true } }
    for _, it in ipairs(safe(ns.quests and ns.quests.AboveItems)) do
        it.indent = true
        quests[#quests + 1] = it
    end
    -- (0.35.821) Quests you'll grow into (Projection.lua): a rule, then one check.
    for _, it in ipairs(safe(ns.projection and ns.projection.MenuItems)) do quests[#quests + 1] = it end
    section("Quests", quests)

    -- One click sends the arrow to the nearest of these (your waypoint; the
    -- route carries on after).
    local function nearest(label, kind)
        return { text = label, func = function() if ns.services then ns.services:GoTo(kind) end end }
    end
    section("Nearest...", {
        nearest("Repair", "repair"), nearest("Vendor (sell)", "vendor"), nearest("Flight master", "flight"),
        nearest("Innkeeper", "inn"), nearest("Mailbox", "mail"), nearest("Bank", "bank"),   -- (0.35.594: "Bank": Banker is the Flow Banker window)
    })

    -- Your waypoint; in a group, follow a party member (the arrow keeps
    -- pointing at them) or drop your waypoint where they are.
    local following = ns.follow and ns.follow:Target()
    local way = { { text = "Set a waypoint...",
        tipLines = { "Set a waypoint", "A spot of your own: coordinates, or a party member's name. The arrow goes there first; when you arrive, or clear it, the arrow goes back to your route.", "Your route isn't changed by it." },
        func = function() ns.waypoint:Prompt() end } }
    if ns.follow and ns.party and ns.party:InGroup() then
        for _, it in ipairs(safe(ns.follow.MenuItems, ns.follow)) do way[#way + 1] = it end
    end
    way[#way + 1] = Menu.ShortTip({ text = "Only my waypoint on the map", stay = true, minor = true, same = "On the map, show only my waypoint while one is set",
        checked = ns.db.nav.mapWaypointOnly ~= false,
        refresh = function(it) it.checked = ns.db.nav.mapWaypointOnly ~= false end,
        func = function()
            ns.db.nav.mapWaypointOnly = (ns.db.nav.mapWaypointOnly == false)
            if ns.mapOverlay and ns.mapOverlay.Redraw then pcall(ns.mapOverlay.Redraw, ns.mapOverlay) end
        end }, "On the map, show only my waypoint while one is set",
        "Only about what the world map draws: your route itself stays as it is. While you have a waypoint of your own, the map leaves out Flow's route, steps and areas and shows the waypoint alone. Clear the waypoint and they're back. Pointing at a step in the Flow Router or Flow Tracker still shows that step.")
    way[#way + 1] = { text = following and ("Clear your waypoint (stop following " .. following .. ")") or "Clear your waypoint",
        disabled = ns.waypoint:Get() == nil and not following,
        func = function()
            if following then ns.follow:Stop() end
            if ns.waypoint:Get() then ns.waypoint:Clear(); ns:Print("waypoint cleared") end
        end }
    section("Waypoint", way)

    -- Dungeon runs worth doing at your level (Dungeons.lua; needs Questie).
    -- Its list brings its own line and title.
    if ns.dungeons then
        local list = safe(ns.dungeons.MenuItems, ns.dungeons)
        -- (0.35.490: never just gone. "Dungeons and zones seem to have disappeared
        -- from the menu": with nothing to list, a line says why.)
        if #list == 0 then list = { { sep = true }, { title = true, text = "Dungeons", backText = "All dungeons" }, Menu.EmptyRow("Dungeons", Menu.WhyEmpty()) } end
        if #list > 0 and not list[1].sep and #items > 0 then items[#items + 1] = { sep = true } end
        for _, it in ipairs(list) do items[#items + 1] = it end
    end

    -- In a group: your own route, the party route (one route for everyone's
    -- quests), or just one member's quests. Never switched for you.
    -- (26.53.294: alone, only whether you're asked about one.)
    local P = ns.party
    local party = {}
    if P and P:InGroup() then
        local H = ns.partyHelp
        if H then for _, it in ipairs(safe(H.MenuItems, H)) do party[#party + 1] = it end end
        -- (A hand-made route someone shared with /flow party share.)
        if P:Active() then
            party[#party + 1] = { text = "Shared steps from " .. (P:Editor() or "the party"), radio = true, checked = P:Following(),
                func = function() P:SetFollowing(true) end }
            party[#party + 1] = { text = "Drop the shared steps", func = function() P:Leave() end }
        end
        party[#party + 1] = P:OfferRow()
    end
    if #party > 0 and #asks > 0 then party[#party + 1] = { rule = true } end
    for _, it in ipairs(asks) do party[#party + 1] = it end
    section("Party", party)

    -- (How many zones and steps the map draws: Map, below. OnTheMap.lua)
    -- Your questing zones: a tick a zone, yours first, then the zones with
    -- quests for your level (WhereNext.lua), each with its levels and, in its
    -- tooltip, what it holds and how it levels. You pick; Flow suggests.
    local zones = safe(nav.ZoneMenuItems)
    if #zones == 0 then zones = { Menu.EmptyRow("Zones", Menu.WhyEmpty()) } end
    section("Zones", zones, "Your zones")   -- (26.52.81: only which zones to quest in)

    section(ns.onMap.TITLE, safe(ns.onMap.Items))

    -- Flow's own windows. (The game's options page can't be opened in a fight.)
    -- (0.35.580: "get rid of the buttons menu item, and then under Flow windows, add a Flow
    -- Buttons ... and honestly, get rid of Flow on all those ... it should say improvements,
    -- professions, setup, banker, meters, and buttons." The section is Windows; Buttons is one of them.)
    -- (0.35.987) A registry now: each window registers its row in its own file ("menuWindow", Modules/MenuWindows.lua).
    -- (26.53.297: "Flow windows, have the different windows. Show tells you whether or not to show things": the ticks are in Show.)
    section(Menu.SHOW, safe(Menu.ShowItems))
    section("Windows", safe(Menu.WindowItems))
    -- (0.35.1013) Developer mode only: every developer-only view and switch (DevMode.lua, "devItem").
    if Menu.DevItems and ns.Dev() then section("Dev", safe(Menu.DevItems)) end
    return items
end

-- The route list, never failing: an error in one entry (like the waypoint
-- check in 0.35.53) used to stop the whole menu from opening, with nothing
-- on screen. Now it's logged (diagnostics: "[menu]") and said in chat, and
-- the menu still opens with what it can show.
function Menu:RouteItems()
    local ok, items = pcall(self.RouteItemsRaw, self)
    if ok and type(items) == "table" then return items end
    ns:Log("menu", "route items: " .. tostring(items))
    if not Menu.warned then
        Menu.warned = true
        ns:Debug("|cffff6060a menu entry failed (logged for the diagnostics).|r")
    end
    return { { title = true, text = "Route" },
             { text = "(something went wrong here: it's logged)", disabled = true } }
end

-- (0.35.916) A new fight: a refused window menu may say why again.
ns:On("PLAYER_REGEN_ENABLED", function() Menu.toldThisFight = nil end)
-- The choice (0.35.916). Here, not at file level: this file loads before Flow Settings does.
ns:OnLoad(function()
    if not (ns.settings and ns.settings.AddCheck) then return end
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        label = "Flow's menus open in a fight",
        note = "(every Flow right-click menu; on at first)",
        tip = "On (Flow's usual since 26.51.47): every Flow right-click menu opens in a fight, the windows' and the buttons'. "
            .. "A choice that changes what a button casts or where it sits is saved at once and the button takes it when the "
            .. "fight ends (the game locks buttons in a fight). Off: no Flow menu opens in a fight, so nothing opens by a stray "
            .. "right-click. Clicks on Flow's windows work in a fight either way.",
        synonyms = { "combat", "right-click", "context menu" },
        get = function() return Menu.InFightOn() end,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            if on then ns.db.settings.menusInFight = nil else ns.db.settings.menusInFight = false end
        end,
    })
end)
