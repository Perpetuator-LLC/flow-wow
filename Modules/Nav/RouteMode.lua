-------------------------------------------------------------------------------
-- Flow - Nav/RouteMode.lua
-- When something else decides what's on the route for a while (26.52.51): Flow Plan is the first (PlanRoute.lua).
--
-- A route mode lays its own answers over yours. Your zones, dungeon runs, custom route and step ticks are never written
-- by it, so there's nothing to put back when it ends: not after a /reload, a logout or an error either. The places that
-- read those choices ask here first (N.ZonesSel, D.RunRec, F.Active, X:Mode); with no mode on they get yours.
--
--   ns:Register("routeMode", key, {
--     order = 10,                   -- the lowest that's on is the one asked
--     on = fn() -> bool,            -- asked often: keep it cheap
--     zones = fn() -> { [zone] = true },  runs = fn() -> a run record (D.WithRun's),
--     setZone = fn(zone, on),  setRun = fn(key, on),     -- you ticked one by hand: yours is changed already
--     filter = fn(steps) -> steps,  aside = fn() -> every step before the cut, words,
--     asideBy = fn(words) -> who, how to undo it,         -- for Flow Quest Log, when the words are its own
--     pick = fn(nav, step key or nil, toCustom) -> true: it took the pick (N:Select),
--     word = "your plan",  title = fn() -> "Stop 2 of 4: Undercity",  short = fn() -> the same for a narrow place,
--     empty = fn() -> words for an empty route,
--     refuses = fn(quest) -> why a quest given here isn't on the route, or nil,
--     why = fn(step) -> words, or nil: why the mode has it on the route (WhyHere.lua),
--     choice = fn() -> string,      -- changes when YOU change it (LoginPromise.lua, RouteWatch.lua)
--     idle = fn() -> words, or nil, -- it's waiting: the bar says so
--     menu = fn() -> menu entries,  tip = fn() -> lines (the bar's tooltip),
--     -- (26.52.85, for Focus:)
--     yourTicks = true,             -- your usual ticks say which kinds of step are on the route, not the custom route's
--     yourRuns = true,              -- the dungeon runs are yours: "Why it's here" says so
--     zonesFirst = true,            -- its zones are finished first, other zones' quests aren't cut (N.ZonesFirstOn)
--     area = fn(steps, me, near) -> { here, away, words, note },   -- what holds you where you are (N:Options)
--     stays = fn(step) -> bool,     -- a crossing never leaves this one behind (Crossings.lua C.Holds)
--     keeps = fn(step) -> bool,     -- a quest to pick up that stays although its zone isn't one of the mode's
--     parked = fn(quest) -> why it's off your route, true when nothing needs it (Flow Quest Log),
--     customAdded = fn(),           -- you added to your custom route: the mode lets it lead
--     whyHow = "click ...",         -- what changes the mode's own reason (WhyHere.lua)
--     -- (26.53.125, for "Only this quest":)
--     whole = true,                 -- it's the whole route: a trip there and back or a party member's quests don't cut it
--     keys = fn(steps) -> { [key] = any },   -- steps that count as picked by you: no zone, tick or full log takes them off
--     back = { words, func },       -- a click on the bar ends it at once; its menu is the right button
--     last = fn(shown, held) -> shown,   -- the last word on what's on the route (26.53.130): a step that says why there's none })
--
-- With a mode on, the route's other kinds of step (trainers, repairs, the bank...) go by the custom route's ticks
-- (without yourTicks).
--
-- One leads at a time, the last you asked for. Starting a plan stops professions mode; ticking Focus stops professions
-- mode, pauses the plan and puts the custom route aside; starting any of those puts Focus aside until they end.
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
function RM.Ask(what, ...)
    local def = RM.On()
    local fn = def and def[what]
    if fn == nil then return nil end
    if type(fn) ~= "function" then return fn end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    if RM.said ~= tostring(a) then RM.said = tostring(a); ns:Log("nav", "route mode, " .. what .. ": " .. tostring(a)) end
    return nil
end

-------------------------------------------------------------------------------
-- What it says under the Flow Tracker and under the arrow
-------------------------------------------------------------------------------
-- The mode with something to say: the one on, else one that waits. -> def, its words, waiting
function RM.Said()
    local def = RM.On()
    if def then return def, tostring(RM.Ask("title") or def.word or "?"), false end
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
-- The bar: one press ends a mode that says how (back).
local function pressBar(_, button)
    local def = RM.Said()
    if def and def.back and button ~= "RightButton" then return def.back.func() end
    openMenu()
end
local function tipLines()
    local d = RM.Said()
    local ok, lines = pcall(d and d.tip or function() end)
    return ok and lines or { "" }
end

-- A click area over the line of words that names the mode (the Flow Router's title): its menu, and its tooltip.
function RM.Cover(parent, words)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", words, "TOPLEFT", -2, 2)
    b:SetPoint("BOTTOMRIGHT", words, "BOTTOMRIGHT", 2, -2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", openMenu)
    ns.TipOnHover(b, tipLines)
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
        bar:SetScript("OnClick", pressBar)
        ns.TipOnHover(bar, tipLines)
        RM.bar = bar
        ns.routeTracker.Hang(bar, 8)
    end
    if def then
        bar.text:SetText(waiting and ("|cff999999" .. words .. "|r") or words)
        bar.x:SetText(def.back and def.back.words or "change")
    end
    bar:SetShown(def ~= nil)
end

function RM.UpdateArrowLine()
    local arrow = _G.FlowNavArrow
    if not arrow then return end
    local on = RM.On() ~= nil
    if not RM.toggle then
        if not on then return end
        local t = CreateFrame("Button", nil, arrow)
        t:SetSize(260, 16)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetAllPoints(); t.text:SetWordWrap(false)
        t:SetScript("OnClick", openMenu)
        RM.toggle = t
    end
    -- (Where it sits: with the arrow's other lines, by length. Nav.lua N.LayoutLines.)
    if RM.toggle:GetNumPoints() == 0 then RM.toggle:SetPoint("TOP", arrow, "BOTTOM", 0, -66) end
    if on then RM.toggle.text:SetText(tostring(RM.Ask("short") or RM.Ask("title")) .. "  |cff888888(click: change)|r") end
    RM.toggle:SetShown(on)
end
function RM.Update()
    RM.UpdateBar()
    RM.UpdateArrowLine()
end
ns:OnLoad(function()
    ns.perf.Every(2, "route mode: its bar (every 2 s)", function() pcall(RM.Update) end, { calm = true, outside = "last" })
end)
