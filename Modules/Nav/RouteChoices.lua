-------------------------------------------------------------------------------
-- Flow - Nav/RouteChoices.lua (26.53.240)
-- What you chose for the route, and when; and which of your filters left next to nothing of it.
--
-- On 1 January 36 of 37 steps were gone from one minute to the next, and nothing in the record said what had been clicked just
-- before. So every choice is looked at where a change by hand comes by (N.Ticked, N.ByHand), as the steps are gathered and as the first
-- step changes: your kinds of step, your zones, your dungeon runs, and the order or mode (LoginPromise.lua's words). What changed since
-- the last look is noted with its time. A look at the choices themselves, not a line in each setter: a menu, a slash command, Undo and
-- what Flow changes for you all come by. Read by "--- route changes" (RouteWatch.lua: each change of first step names what came before).
--
-- RC.Judge: after the cuts, when one filter of yours left RC.FEW steps or fewer, the Flow Tracker and the map say which, in one line.
-------------------------------------------------------------------------------

local _, ns = ...
local RC = { KEEP = 40, JUST = 20, FEW = 2, MOST = 10 }
ns.routeChoices = RC
RC.list = {}

-------------------------------------------------------------------------------
-- The record
-------------------------------------------------------------------------------

-- What's chosen now: { kinds = { [name] = ticked }, zones = { [zone] = true } or nil (not chosen yet), runs = { [key] = name }, choice }
function RC.Now()
    local N, nav = ns.nav, ns.db.nav
    local s = { kinds = {}, runs = {}, choice = ns.loginPromise.Choice() }
    for _, k in ipairs(N.Kinds()) do
        local on
        if k.def.get then on = k.def.get() and true or false else on = N:YourTick(k.key) end
        s.kinds[k.def.short or k.def.label or k.key] = on
    end
    for key, def in ns:Each("routeKindGroup") do s.kinds[def.short or def.label or key] = N:GroupOn(key) and true or false end
    for key, on in pairs(nav.focusKinds or {}) do s.kinds["custom route: " .. key] = on and true or false end
    if nav.zonesOn then
        s.zones = {}
        for zone, on in pairs(nav.zonesOn) do if on then s.zones[zone] = true end end
    end
    local rec = nav.dungeonRun
    for _, key in ipairs(ns.dungeons.KeysOf(rec)) do
        s.runs[key] = rec.key == key and rec.name or type(rec.also) == "table" and type(rec.also[key]) == "table" and rec.also[key].name or key
    end
    return s
end

-- Pure: names by what was done with them -> "ticked A, B and 9 more", sorted
local function said(verb, names)
    if #names == 0 then return nil end
    table.sort(names)
    local first = #names > 3 and table.concat(names, ", ", 1, 2) .. string.format(" and %d more", #names - 2) or table.concat(names, ", ")
    return verb .. " " .. first
end
-- Pure but for the words of a choice: what changed between two looks, a line each. name(zone) -> the zone's name
function RC.Words(was, now, name)
    local out = {}
    local function add(what, a, b, nameOf)
        local on, off = {}, {}
        for k, v in pairs(b) do if v and not a[k] then on[#on + 1] = tostring(nameOf(k, v)) end end
        for k, v in pairs(a) do if v and not b[k] then off[#off + 1] = tostring(nameOf(k, v)) end end
        out[#out + 1] = said(what .. " ticked:", on)
        out[#out + 1] = said(what .. " unticked:", off)
    end
    add("Route includes", was.kinds, now.kinds, function(k) return k end)
    if was.zones and now.zones then add("zone", was.zones, now.zones, name)
    elseif now.zones then out[#out + 1] = "your zones were chosen for the first time" end
    add("dungeon run", was.runs, now.runs, function(_, n) return n end)
    out[#out + 1] = ns.loginPromise.ChoiceWords(was.choice, now.choice)
    return out
end

-- Looks, and notes what changed since the last look.
function RC.Look()
    if not (ns.db and ns.db.nav and ns.routeWatch.Mine()) then return end
    local now = RC.Now()
    local was = RC.was
    RC.was = now
    if not was then return end
    for _, words in ipairs(RC.Words(was, now, ns.nav.ZoneNameOf)) do
        RC.list[#RC.list + 1] = { t = time(), words = words }
        ns:Log("nav", "you chose: " .. words)
    end
    while #RC.list > RC.KEEP do table.remove(RC.list, 1) end
end
-- From Nav.lua: never in the way of the click or the plan it's asked from.
function RC.Mark()
    local ok, err = pcall(RC.Look)
    if not ok and not RC.failed then
        RC.failed = true
        ns:Log("nav", "what you chose: " .. tostring(err))
        ns.problems.Note("route", "choices", tostring(err))
    end
end

local function clock(t) return date and date("%H:%M:%S", t) or tostring(t) end
-- What was chosen in the last RC.JUST seconds before t, the latest first, three at most: words, or nil
function RC.Before(t)
    local out = {}
    for i = #RC.list, 1, -1 do
        local c = RC.list[i]
        if t - c.t > RC.JUST or #out == 3 then break end
        if c.t <= t then out[#out + 1] = clock(c.t) .. " " .. c.words end
    end
    return #out > 0 and table.concat(out, "; ") or nil
end
function RC.Lines()
    local out = { string.format("  what was chosen for the route this session (the last %d):%s", RC.KEEP, #RC.list == 0 and " nothing changed" or "") }
    for _, c in ipairs(RC.list) do out[#out + 1] = "    " .. clock(c.t) .. "  " .. c.words end
    if RC.cut then out[#out + 1] = string.format("  ONE FILTER LEFT %d STEP(S): %s", RC.cut.left, RC.cut.words) end
    return out
end

-------------------------------------------------------------------------------
-- One filter took nearly all of it
-------------------------------------------------------------------------------

-- The filters that are ticks of yours; a mode, a custom route or a party member's quests has its name over the route already.
RC.FILTERS = {
    kinds = { words = "%d steps are off: their kinds are unticked", tip = "Under Route in the Flow menu you choose which kinds of step are on your route. Click: tick them here.",
        open = function() ns.menu:Open(ns.menu.KindItems()) end },
    zones = { words = "%d steps are off: their zones are unticked", tip = "Under Zones in the Flow menu you choose where your route goes. Click: tick them here.",
        open = function() ns.menu:Open(ns.nav.ZoneMenuItems()) end },
    run = { words = "%d steps are off: your route is only the dungeon run", tip = "You chose only the dungeon run. Its menu, in the Flow menu's dungeons, gives you the rest of your route back." },
}
-- Pure: left: how many steps are on the route; off: { [step] = { stage } } what each cut took (WhyOff.lua).
-- -> { stage, n = how many that one took, left, words }, or nil
function RC.Judge(left, off)
    if left > RC.FEW then return nil end
    local by, top = {}, nil
    for _, e in pairs(off or {}) do by[e.stage] = (by[e.stage] or 0) + 1 end
    for stage in pairs(RC.FILTERS) do
        local n = by[stage]
        if n and n >= RC.MOST and (not top or n > by[top]) then top = stage end
    end
    if not top then return nil end
    for _, n in pairs(by) do if n > by[top] then return nil end end   -- (something else took more: it's that one's doing)
    return { stage = top, n = by[top], left = left, words = string.format(RC.FILTERS[top].words, by[top]) }
end
-- After the last cut (Nav.lua, N:Collect).
function RC.Cut(shown)
    local was = RC.cut
    RC.cut = not ns.profFocus.On() and RC.Judge(#shown, ns.whyOff.cut) or nil
    if RC.cut and not (was and was.words == RC.cut.words and was.left == RC.cut.left) then
        ns:Log("nav", string.format("one filter left %d step(s) on the route: %s", RC.cut.left, RC.cut.words))
    end
end
-- The line for the Flow Tracker and the map, or nil.
function RC.Line() return RC.cut and RC.cut.words end
-- The same as a row of the Flow Tracker (RT's entry: text, tip, click).
function RC.Row()
    local c = RC.cut
    if not c then return nil end
    local f = RC.FILTERS[c.stage]
    return { key = "cut", text = "|cffffb060" .. c.words .. "|r", tip = { c.words, f.tip }, click = f.open }
end

ns:Register("testAside", "route choices", { of = function() return RC end, none = { "was", "cut", "failed" }, empty = { "list" } })
