-------------------------------------------------------------------------------
-- Flow - Nav/RouteMode.lua
-- When something else decides what's on the route for a while (26.52.51): Auto (FocusMode.lua).
--
-- A route mode lays its own answers over yours. Your zones, dungeon runs, custom route and step ticks are never written
-- by it, so there's nothing to put back when it ends: not after a /reload, a logout or an error either. The places that
-- read those choices ask here first (N.ZonesSel, D.RunRec, F.Active, X:Mode); with no mode on they get yours.
--
--   ns:Register("routeMode", key, {
--     order = 10,                   -- the lowest that's on is the one asked
--     on = fn() -> bool,            -- asked often: keep it cheap
--     zones = fn() -> { [zone] = true },  runs = fn() -> a run record (D.WithRun's); nil: yours count,
--     setRun = fn(key, on),         -- you put a run on your route or took it off, wherever you clicked (on: before yours is changed)
--     -- (26.53.216) A mode with zones of its own to tick: while it's on, every zone tick is one of these and yours aren't touched.
--     picks = fn() -> { [zone] = any },  setZone = fn(zone, on),  setZones = fn({ [zone] = true }),
--     doneZones = fn() -> { [zone] = true },  zoneLine = fn() -> who chooses the zone, in words,
--     flowPicks = fn() -> bool,     -- (26.53.307) it picks them itself now: their rows are dimmed (N.ZoneDim), and a click on one makes them yours to tick
--     zoneTip = fn(zone) -> what its tick means now, or what a click does,
--     choosing = fn() -> bool,      -- it's ticked and about to lead, its zone not chosen yet: the ticks are its own already (RM.Zoned)
--     filter = fn(steps) -> steps,  aside = fn() -> every step before the cut, words,
--     asideBy = fn(words) -> who, how to undo it,         -- for Flow Quest Log, when the words are its own
--     pick = fn(nav, step key or nil, toCustom) -> true: it took the pick (N:Select),
--     word = "Auto",  title = fn() -> "Auto: Arathi Highlands",  short = fn() -> the same for a narrow place,
--     empty = fn() -> words for an empty route,
--     refuses = fn(quest) -> why a quest given here isn't on the route, or nil; and "low": your Low-level quests tick would change it,
--     why = fn(step) -> words, or nil: why the mode has it on the route (WhyHere.lua),
--     choice = fn() -> string,      -- changes when YOU change it (LoginPromise.lua, RouteWatch.lua)
--     idle = fn() -> words, or nil, -- it's waiting: the bar says so
--     menu = fn() -> menu entries,  tip = fn() -> lines (the bar's tooltip),
--     -- (26.52.85, for Auto:)
--     yourTicks = true,             -- your usual ticks say which kinds of step are on the route, not the custom route's
--     yourRuns = true,              -- the dungeon runs are yours: "Why it's here" says so
--     zonesFirst = true,            -- its zones are finished first, other zones' quests aren't cut (N.ZonesFirstOn)
--     area = fn(steps, me, near) -> { here, away, words, note },   -- what holds you where you are (N:Options)
--     stays = fn(step) -> bool,     -- a crossing never leaves this one behind (WholeWay.lua)
--     keeps = fn(step) -> bool,     -- a quest to pick up that stays although its zone isn't one of the mode's
--     parked = fn(quest) -> why it's off your route, true when nothing needs it (Flow Quest Log),
--     took = fn(quest) -> true: far below you, but taken by your Low-level quests tick, so not one to drop for that (QuestReview.lua),
--     lowLast = fn(quest, level) -> true: it waits before all others when your quest log is nearly full (LeanLog.lua, LogRoom.lua),
--     customAdded = fn(),           -- you added to your custom route: the mode lets it lead
--     whyHow = "click ...",         -- what changes the mode's own reason (WhyHere.lua)
--     -- (26.53.125, for "Only this quest":)
--     custom = true,                -- (26.53.214) it is your custom route, with your own waiting behind it: Focus.lua names it and has its
--                                   --   bar, so it's never said to lead in its place (RM.Lead, RM.Said)
--     whole = fn(step) -> bool,     -- it's the whole route: a trip there and back or a party member's quests don't cut it, and what it kept
--                                   --   is your own pick (false for a step that only rides along; no step: is it the whole route?)
--     keys = fn(steps) -> { [key] = any },   -- steps that count as picked by you: no zone, tick or full log takes them off
--     stop = fn(quiet),             -- ends it; quiet: without its line in chat (RM.Choose: you chose an order; 26.53.195)
--     -- (26.53.228) A mode that is one of the three orders itself:
--     objective = "auto",           -- what the route is weighed by while it leads (XpValue.lua), and the order's key: choosing it starts the mode
--     start = fn(),  started = fn() -> bool (ticked, leading or not),  lit = fn() -> bool (ticked, and nothing else leads),
--     ended = "Auto is off...",     -- what the chat says first when you choose another order
--     color = fn() -> { hex = },    -- its own colour where its name stands (the Flow Router, the menu); gold without one
--     row = true,                   -- it has a row of its own under Order in the Flow menu: no second one
--     everyday = true,              -- (26.53.297) what you usually go by, nothing out of the ordinary: its line under the arrow is there
--                                   --   only while the mouse is on the arrow, its words or the line
--     last = fn(shown, held) -> shown,   -- the last word on what's on the route (26.53.130): a step that says why there's none })
--
-- With a mode on, the route's other kinds of step (trainers, repairs, the bank...) go by the custom route's ticks
-- (without yourTicks).
--
-- One leads at a time, the last you asked for: ticking Auto stops professions mode and puts the custom route aside;
-- starting either of those puts Auto aside until they end. (Until 26.53.132 Flow Planner was a mode too: now it's the route itself.)
-------------------------------------------------------------------------------

local _, ns = ...
local RM = {}
ns.routeMode = RM

local modes
-- (Registered as the files load; a test that registers one calls RM.Forget.)
function RM.Forget() modes = nil end
local function list()
    if not modes then
        modes = {}
        for key, def in ns:Each("routeMode") do modes[#modes + 1] = { key = key, def = def } end
        table.sort(modes, function(a, b) return (a.def.order or 50) < (b.def.order or 50) end)
    end
    return modes
end

-- The mode that's on -> its registration, its key; nil: the route is yours.
function RM.On()
    if not ns.db then return nil end
    for _, m in ipairs(list()) do
        if m.def.on() then return m.def, m.key end
    end
    return nil
end
-- Asks the mode that's on -> its answer; nil with none on, no such answer or an error (logged).
local function ask(def, what, ...)
    local fn = def and def[what]
    if fn == nil then return nil end
    if type(fn) ~= "function" then return fn end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    if RM.said ~= tostring(a) then RM.said = tostring(a); ns:Log("nav", "route mode, " .. what .. ": " .. tostring(a)) end
    return nil
end
function RM.Ask(what, ...) return ask(RM.On(), what, ...) end
-- (26.53.265) Is what leads one of the three orders with changes of yours on it? Then it's your custom route, by name and colour, and
-- the order it was made from goes on under it: its steps are the ones you had, and they're back alone when yours are done or undone.
local function changed(def) return def ~= nil and def.objective ~= nil and ns.picks.Any() end
-- The mode whose zones are the ones to tick now, or nil: they're yours. Also one that's about to lead: the ticks are its own from
-- the click on, not from when it has chosen its zone. (Which zones the route goes by is RM.On's: N.ZonesSel.)
function RM.Zoned()
    local def = RM.On()
    if def then return def.picks and def or nil end
    for _, m in ipairs(list()) do
        if m.def.picks and m.def.choosing and m.def.choosing() then return m.def end
    end
    return nil
end
function RM.AskZoned(what, ...) return ask(RM.Zoned(), what, ...) end

-------------------------------------------------------------------------------
-- What leads the route in place of your own order (26.53.195)
--
-- Professions mode was on, and the Flow Router's row of orders had "Most XP" lit: it looked as if nothing had changed, and a
-- click on another order changed nothing you could see. So while something else leads, none of the three is lit, its name stands
-- there in its own colour, and choosing an order ends it and goes there.
-------------------------------------------------------------------------------
-- What leads: a route mode or professions mode -> { key, words ("Professions mode: Cooking"), hex, stop, menu(), tip(), row }, or nil.
-- The one answer for every place that names the order (the Flow Router, the Flow menu, Flow Planner).
function RM.Lead()
    local def, key = RM.On()
    if def and (def.custom or changed(def)) then return nil end
    if def then
        local c = RM.Ask("color")
        return { key = key, words = tostring(RM.Ask("title") or def.word or "?"), hex = c and c.hex or "ffd200", stop = def.stop, row = def.row, ended = def.ended,
            menu = function() if def.menu then ns.menu:Open(def.menu()) end end, tip = def.tip }
    end
    local PF = ns.profFocus
    if PF and PF.On() then
        return { key = "professions", words = PF.Title(), hex = ns.theme.profPointer.hex, stop = PF.Stop, menu = PF.OpenMenu, tip = PF.Tip }
    end
    return nil
end
function RM.LeadText(lead) return "|cff" .. lead.hex .. lead.words .. "|r" end
-- Is there a route of your own to go back to: lines of a custom route that wait, or something you put first?
function RM.CustomWaits() return ns.picks.Any() or ns.focus.Custom() and #ns.focus.Lines() > 0 end

-- The order that's lit wherever they stand side by side (the Flow Router, the Flow menu): "auto", "distance", "custom" or another
-- registered one; nil: something that is none of them leads (professions mode).
function RM.Order()
    local def = RM.On()
    if def and def.objective then return changed(def) and "custom" or def.objective end
    if RM.Lead() then return nil end
    if ns.picks.Any() then return "custom" end
    for _, m in ipairs(list()) do
        if m.def.objective and m.def.lit and m.def.lit() then return m.def.objective end
    end
    return ns.xpValue:Mode()
end

-- You chose an order (order: "auto", "distance", "custom" or another registered one): what leads ends, and the route goes by it.
function RM.Choose(order)
    local first
    local mode = RM.On()
    for _, m in ipairs(list()) do
        if m.def.objective == order then
            if RM.Order() ~= order then
                if ns.picks.Any() and (mode == m.def or m.def.lit and m.def.lit()) then   -- (it goes on under your changes: those go)
                    ns.picks.Undo("you chose " .. order)
                    ns:Print("Back to " .. ns.nav.OrderName() .. ".")
                else m.def.start() end
            end
            return
        end
    end
    if order == RM.Order() then return end   -- (it's lit already: what waits behind it goes on waiting)
    -- (Nothing of yours to go back to, or no such order: it says so, and what leads goes on.)
    if order == "custom" and not (mode and mode.custom) and not RM.CustomWaits() or order ~= "custom" and not ns:Get("routeObjective", order) then
        ns.xpValue:SetMode(order)
        return
    end
    -- (A custom route with your own waiting behind it: choosing "custom" is choosing it; another order ends it, and what waits behind it.)
    if mode and mode.custom then
        if order == "custom" then return end
        first = "Your custom route ended."
        mode.stop()
    end
    local function stopAll()
        local last
        for _ = 1, 5 do   -- (one may wait behind another)
            local lead = RM.Lead()
            if not (lead and lead.stop) or lead.key == last then break end
            first, last = first or lead.ended or (lead.words .. " ended."), lead.key
            lead.stop(true)
        end
        -- (One that's ticked and doesn't lead, still choosing its zone or waiting behind what just ended, would take over again.)
        for _, m in ipairs(list()) do
            if m.def.started and m.def.started() then
                first = first or m.def.ended
                m.def.stop(true)
            end
        end
    end
    stopAll()
    ns.xpValue:SetMode(order)
    stopAll()   -- (Auto waits behind a custom route, and would lead as soon as that one gives way)
    if first then
        ns:Print(first .. " " .. (ns.xpValue:IsCustom() and "You're back on your custom route." or "Your route goes by " .. ns.nav.OrderName() .. " now."))
    end
end

-- What your custom route gives back when it goes: "Auto", "Shortest". nil: you're not on one. (Flow Planner's "Back to ...")
function RM.BackTo()
    if not ns.focus.State() then return nil end
    if ns.onlyQuest.On() then return "my usual route" end
    if ns.profFocus and ns.profFocus.On() then return "professions mode" end
    for _, m in ipairs(list()) do
        if m.def.started and m.def.started() then return tostring(m.def.word) end
    end
    return ns.nav.OrderName()
end

-------------------------------------------------------------------------------
-- What it says under the Flow Tracker and under the arrow
-------------------------------------------------------------------------------
-- The mode with something to say: the one on, else one that waits. -> def, its words, waiting
function RM.Said()
    local def = RM.On()
    if def and (def.custom or changed(def)) then return nil end
    if def then
        local lead = RM.Lead()
        return def, lead and RM.LeadText(lead) or tostring(def.word or "?"), false   -- (26.53.228: in its own colour)
    end
    for _, m in ipairs(list()) do
        local ok, words = pcall(m.def.idle or function() end)
        if ok and words then return m.def, words, true end
    end
    return nil
end
local function openMenu()
    local def = RM.Said()
    if def and def.menu then ns.menu:Open(def.menu()) end
end
local function tipLines()
    local d = RM.Said()
    local ok, lines = pcall(d and d.tip or function() end)
    return ok and lines or { "" }
end

-- A click area over the line of words that names what leads (in the Flow Router): its menu, and its tooltip.
function RM.Cover(parent, words)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", words, "TOPLEFT", -2, 2)
    b:SetPoint("BOTTOMRIGHT", words, "BOTTOMRIGHT", 2, -2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function() local lead = RM.Lead(); if lead then lead.menu() end end)
    ns.TipOnHover(b, function()
        local lead = RM.Lead()
        local ok, lines = pcall(lead and lead.tip or function() end)
        return ok and lines or { lead and lead.words or "" }
    end)
    b:Hide()
    return b
end

function RM.UpdateBar()
    local tracker = _G.FlowTracker
    if not tracker then return end
    local def, words, waiting = RM.Said()
    local bar = RM.bar
    if not bar then
        if not def then return end
        bar = CreateFrame("Button", "FlowRouteModeBar", tracker)
        bar:SetHeight(16)   -- (placed by ns.routeTracker.Hang, where the custom route's bar goes: only one of them shows)
        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
        bar.bg:SetAllPoints()
        local c = ns.theme.BAR
        bar.bg:SetColorTexture(c[1], c[2], c[3], c[4])
        bar.hl = bar:CreateTexture(nil, "HIGHLIGHT")
        bar.hl:SetAllPoints(); bar.hl:SetColorTexture(1, 1, 1, 0.1)
        bar.x = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        bar.x:SetPoint("RIGHT", -5, 0)
        bar.x:SetText("change")
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bar.text:SetPoint("LEFT", 6, 0); bar.text:SetPoint("RIGHT", bar.x, "LEFT", -6, 0)
        bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)
        bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        bar:SetScript("OnClick", openMenu)
        ns.TipOnHover(bar, tipLines)
        RM.bar = bar
        ns.routeTracker.Hang(bar, 8)
    end
    if def then bar.text:SetText(waiting and ("|cff999999" .. words .. "|r") or words) end
    bar:SetShown(def ~= nil)
end

-- The line under the arrow. "We don't need that line on the bottom of the arrow in Auto" (26.53.297): what you go by every day is
-- said only while the mouse is on the arrow, its words or the line itself, and it stays long enough to move onto it and click.
-- Anything out of the ordinary is always said: professions mode, a dungeon run and a custom route have a line of their own.
RM.PEEK_SECS, RM.PEEK_EVERY = 0.7, 0.1
-- -> { text, menu = fn, hover = only while the mouse is there }, or nil: none
function RM.ArrowLine()
    local mode = RM.On()
    if mode then
        if mode.custom or changed(mode) then return nil end
        local c = RM.Ask("color")
        return { text = "|cff" .. (c and c.hex or "ffd200") .. tostring(RM.Ask("short") or RM.Ask("title")) .. "|r", menu = openMenu, hover = mode.everyday or nil }
    end
    local order, D = RM.Order(), ns.dungeons
    if order == nil or ns.focus.State() or D.ToggleShows(D:Prepared() ~= nil, D:RunOnly()) then return nil end
    -- (Ticked, and it hasn't chosen yet or waits: what it says under the Flow Tracker.)
    local def, words = RM.Said()
    if def and def.everyday and def.objective == order then return { text = "|cff999999" .. words .. "|r", menu = openMenu, hover = true } end
    local own = ns:Get("routeObjective", order)
    if not (own and own.everyday) then return nil end
    return { text = ns.theme:ModeText(order, own.name or own.label), hover = true, menu = function()
        local items = ns.menu.OrderItems()
        table.insert(items, 1, { title = true, text = "Order" })
        ns.menu:Open(items)
    end }
end
-- Is the mouse on the arrow, its words or the line?
function RM.OverArrow()
    local arrow = _G.FlowNavArrow
    for _, f in ipairs({ arrow, arrow and arrow.textHit, RM.toggle }) do
        if f:IsVisible() and f:IsMouseOver() then return true end
    end
    return false
end
-- The mouse came onto one of them: the line is up. (Nav.lua, the arrow's OnEnter.)
function RM.Peek()
    RM.peek = 0
    RM.UpdateArrowLine()
    ns.nav.LayoutLines(_G.FlowNavArrow)   -- (in its place at once, not with the next look a fifth of a second on)
end
-- While it's up for the mouse: gone a moment after the mouse is.
function RM.PeekTick(dt)
    if not RM.peek then return end
    RM.peek = RM.OverArrow() and 0 or RM.peek + dt
    if RM.peek >= RM.PEEK_SECS then RM.peek = nil; RM.UpdateArrowLine() end
end
-- The line when it's up only for the mouse: it takes no place from the others (N.LayoutLines). nil: it's one of them, or not there.
function RM.Peeking() return RM.toggle and RM.toggle:IsShown() and RM.toggle.hover and RM.toggle or nil end

function RM.UpdateArrowLine()
    local arrow = _G.FlowNavArrow
    if not arrow then return end
    local line = RM.ArrowLine()
    local on = line ~= nil and (not line.hover or RM.peek ~= nil)
    if not RM.toggle then
        if not on then return end
        local t = CreateFrame("Button", nil, arrow)
        t:SetSize(260, 16)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetAllPoints(); t.text:SetWordWrap(false)
        t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        t:SetScript("OnClick", function() if t.menu then t.menu() end end)
        RM.toggle = t
    end
    local t = RM.toggle
    -- (Where it sits: with the arrow's other lines, by length. Nav.lua N.LayoutLines.)
    if t:GetNumPoints() == 0 then t:SetPoint("TOP", arrow, "BOTTOM", 0, -66) end
    if on then
        t.text:SetText(line.text .. "  |cff888888(click: change)|r")
        t.menu = line.menu
    end
    local hover = on and line.hover or nil
    if hover ~= t.hover then
        t.hover = hover
        ns.perf.SetOnUpdate(t, hover and function(_, dt) RM.PeekTick(dt) end or nil, hover and RM.PEEK_EVERY or nil)   -- (nothing runs while it isn't up)
    end
    t:SetShown(on)
end
function RM.Update()
    ns.orderRow.Paint()
    RM.UpdateBar()
    ns.autoDungeons.Paint()   -- (Auto's question, in a line under it)
    RM.UpdateArrowLine()
end
ns:OnLoad(function()
    ns.perf.Every(2, "route mode: its bar (every 2 s)", function() pcall(RM.Update) end, { calm = true, outside = "last" })
end)
