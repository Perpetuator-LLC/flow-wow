-------------------------------------------------------------------------------
-- Flow - BarTaint.lua
-- Who touched the game's action buttons (26.53.67).
--
-- "Interface action failed because of an AddOn", 46 times on 29 Dec, all in six changes of form in a fight: the game's
-- buttons take their new icon then, and one of their fields carried an add-on's mark, so the game refused its own change.
-- The game's log names the add-on (Questie), never what it did: the mark was laid some time in the 100 seconds before.
--
-- So this writes down what the next one needs. It only reads: nothing here writes to a button of the game's.
--   * the last calls that make the game's buttons work inside the caller's own code (a macro changed, a spell put on a bar,
--     a key bound, a game setting set), by anyone, with when and from which lines (BT.Called);
--   * the last errors and warnings the game's error window took, and whose file (BT.Erred): it keeps an add-on's mark, and
--     an error in the game's own button code reads it;
--   * whether the buttons' fields are the game's own (BT.Look): every two seconds out of a fight, as one begins and ends,
--     and right after such a call. The first look is only where it stood; a change after it is kept with what ran before;
--   * at a blocked action, all of it as it stood, with Questie's own notes when its debug mode is on (BT.Blocked).
-- The lines stand under "--- problems" in the diagnostics. Kept in ns.db.barTaint: add-ons, files and lines, nothing else.
-------------------------------------------------------------------------------

local _, ns = ...
local BT = {}
ns.barTaint = BT

BT.KEEP = 12        -- calls kept, and errors
BT.EVERY = 2        -- seconds between looks out of a fight
BT.LOOKS = 4        -- looks after calls in one frame, at most
BT.MOMENT = 1       -- blocked actions this close are one moment
BT.ASKERS = 6       -- of one moment, this many blocks are traced
BT.BLOCKS, BT.TURNS = 6, 12   -- moments and changes kept in the saved data
BT.BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
    "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
-- What makes the game's buttons work before the call comes back. { the table it stands in (nil: a global), its name }
BT.CALLS = {
    { nil, "EditMacro" }, { nil, "CreateMacro" }, { nil, "DeleteMacro" }, { nil, "PlaceAction" }, { nil, "PickupAction" },
    { nil, "SetBinding" }, { nil, "SetBindingClick" }, { nil, "SetBindingSpell" }, { nil, "SetBindingMacro" }, { nil, "SetBindingItem" },
    { nil, "SetOverrideBinding" }, { nil, "SetOverrideBindingClick" }, { nil, "SetOverrideBindingSpell" }, { nil, "ClearOverrideBindings" },
    { nil, "SaveBindings" }, { nil, "LoadBindings" }, { nil, "ChangeActionBarPage" }, { "C_ActionBar", "SetActionBarPage" },
    { nil, "SetCVar" }, { "C_CVar", "SetCVar" },
}
-- What the game's buttons change at: when each came last.
BT.EVENTS = { "SPELL_UPDATE_ICON", "UPDATE_SHAPESHIFT_FORM", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PET_BAR_UPDATE" }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a debugstack text -> the add-ons' lines it came through, the nearest first ("Flow/Look.lua:888 < Questie/X.lua:12"),
-- or "the game". (The game's own files are add-ons called Blizzard_...; this file's lines are left out.)
function BT.From(stack)
    local out = {}
    for line in tostring(stack or ""):gmatch("[^\n]+") do
        local addon, file, n = line:match("AddOns[/\\]([^/\\]+)[/\\].-([^/\\]+%.lua)\"?%]?:(%d+)")
        if addon and not addon:find("^Blizzard_") and file ~= "BarTaint.lua" then
            local at = addon .. "/" .. file .. ":" .. n
            if at ~= out[#out] then out[#out + 1] = at end
            if #out >= 4 then break end
        end
    end
    return #out > 0 and table.concat(out, " < ") or "the game"
end

-- Pure (26.53.281): who was running when the game said it refused something, from the stack of Flow's own handler of that: the game tells of it in
-- the middle of the call, so below the lines that brought the word here (the event's, Core.lua and Perf.lua) stands the one that asked.
-- "UNKNOWN()" alone, four times in a fight, was a day's search. -> "CheckInteractDistance, Flow/PlateMissing.lua:42 < ...", or "the game"
BT.BUS = { ["BarTaint.lua"] = true, ["Core.lua"] = true, ["Perf.lua"] = true }
function BT.Blame(stack)
    local rest, name, past = {}, nil, false
    for line in tostring(stack or ""):gmatch("[^\n]+") do
        local file = line:match("([^/\\]+%.lua)\"?%]?:%d+")
        if not past and file and not BT.BUS[file] then past = true end
        -- (The game's function stands right above who called it. Through a pcall it has no name.)
        if not past then
            local fn = line:match("%[C%].-in function [`'\"<]*([%w_:%.]+)")
            if fn and fn ~= "pcall" and fn ~= "xpcall" and not fn:find("^0x") then name = fn elseif file then name = nil end
        else rest[#rest + 1] = line end
    end
    if not past then return "nobody the stack names (the word of it came by itself)" end
    local from = BT.From(table.concat(rest, "\n"))
    return name and name .. ", " .. from or from
end

-- Pure: puts e at the end of a list that keeps `keep`; the same thing from the same lines again only counts.
function BT.Push(list, e, keep)
    local last = list[#list]
    if last and last.what == e.what and last.from == e.from then
        last.at, last.n = e.at, (last.n or 1) + 1
        return last
    end
    list[#list + 1] = e
    while #list > keep do table.remove(list, 1) end
    return e
end

-- Pure: the state of the fields. places: { { t = table, field =, name = } }; ask(t, field) -> secure, whose (issecurevariable's).
-- -> { [field] = { who =, name = the first one, n = how many } }, only of the ones that carry a mark
function BT.State(places, ask)
    local out = {}
    for _, p in ipairs(places) do
        local ok, who = ask(p.t, p.field)
        if not ok then
            local s = out[p.field]
            if s then s.n = s.n + 1 else out[p.field] = { who = tostring(who or "?"), name = p.name, n = 1 } end
        end
    end
    return out
end
-- Pure: what changed between two looks. -> list of { field, who, name, n } (who nil: the game's own again)
function BT.Changes(was, now)
    local out = {}
    for field, s in pairs(now) do
        if not was[field] or was[field].who ~= s.who then out[#out + 1] = { field = field, who = s.who, name = s.name, n = s.n } end
    end
    for field in pairs(was) do if not now[field] then out[#out + 1] = { field = field } end end
    table.sort(out, function(a, b) return a.field < b.field end)
    return out
end

-- Pure: the last few of a list as words, the newest first, with how long before `now` each was.
function BT.Recent(list, now, most)
    local out = {}
    for i = #list, math.max(1, #list - (most or 3) + 1), -1 do
        local e = list[i]
        out[#out + 1] = string.format("%s from %s, %.1f s before%s", e.what, e.from, now - e.at, (e.n or 1) > 1 and (" (x" .. e.n .. ")") or "")
    end
    return out
end

-- Pure: the state in words.
function BT.StateWords(state)
    local out = {}
    for field, s in pairs(state or {}) do out[#out + 1] = string.format("%s: %s (%s%s)", field, s.who, s.name, s.n > 1 and (" and " .. s.n - 1 .. " more") or "") end
    table.sort(out)
    return #out > 0 and table.concat(out, "; ") or "all the game's own"
end

-- Pure: Questie's own notes (its TaintWatch) as words, the newest first. p: its private table; on: whether it takes notes.
function BT.QuestieWords(p, on, now)
    if type(p) ~= "table" then return nil end
    if not on then return { "its own watch is off (it needs Questie's debug mode)" } end
    local out, notes = {}, type(p.notes) == "table" and p.notes or {}
    for i = #notes, math.max(1, #notes - 5), -1 do
        local e = notes[i]
        out[#out + 1] = string.format("%s, %.1f s before%s", tostring(e.label), now - (tonumber(e.time) or now), e.combat and ", in the fight" or "")
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------

-- One of these for the game, and one for each test. o: { now, ask, places, fight, note, saved, stamp }
function BT.New(o)
    local W = { calls = {}, errors = {}, events = {}, state = nil, looks = 0, looksAt = nil, fought = false }

    -- A call that makes the buttons work came back. what: its name; stack: where from.
    function W.Called(what, stack)
        local now = o.now()
        BT.Push(W.calls, { what = what, from = BT.From(stack), at = now }, BT.KEEP)
        if o.fight() or not W.state then return end
        if W.looksAt ~= now then W.looksAt, W.looks = now, 0 end
        W.looks = W.looks + 1
        if W.looks <= BT.LOOKS then W.Look("right after " .. what) end
    end
    -- The game's error window took one. Only whose file it was: an error's words may quote a value.
    function W.Erred(message, stack)
        local from = BT.From(message)
        if from == "the game" then from = BT.From(stack) end
        BT.Push(W.errors, { what = "an error or warning", from = from, at = o.now() }, BT.KEEP)
    end

    -- when: what the look follows, in words. -> the changes
    function W.Look(when)
        local now = o.now()
        local state = BT.State(o.places(), o.ask)
        if not W.state then
            W.state, W.first = state, state
            return {}
        end
        local changes = BT.Changes(W.state, state)
        W.state = state
        -- (Laid in a fight, it's seen as the fight ends: said, and not put down to what stood last before the look.)
        local inFight = W.fought
        W.fought = false
        for _, c in ipairs(changes) do
            local e = { at = o.stamp(), field = c.field, who = c.who, name = c.name, n = c.n, when = when, fight = inFight or nil,
                calls = BT.Recent(W.calls, now), errors = BT.Recent(W.errors, now, 2) }
            local kept = o.saved().turns
            kept[#kept + 1] = e
            while #kept > BT.TURNS do table.remove(kept, 1) end
            if c.who and not inFight then
                o.note("bar taint", "the game's action buttons", string.format("%s left its mark on their %s out of a fight: "
                    .. "a change of form in a fight may be blocked. What ran before it is under \"action buttons\"", c.who, c.field))
            end
        end
        return changes
    end

    -- A blocked action. -> the moment it belongs to
    function W.Blocked(addon, func, questie, by)
        local now, kept = o.now(), o.saved().blocks
        local m = W.moment
        if m and now - W.momentAt <= BT.MOMENT then
            m.n = m.n + 1
            -- (Another line asked in the same moment: that one too.)
            if by and m.by and not m.by:find(by, 1, true) and m.n <= BT.ASKERS then m.by = m.by .. "; and " .. by end
            return m
        end
        local events = {}
        for ev, at in pairs(W.events) do events[#events + 1] = { what = ev, at = at } end
        table.sort(events, function(a, b) return a.at < b.at end)
        local words = {}
        for i = #events, math.max(1, #events - 2), -1 do words[#words + 1] = string.format("%s %.1f s before", events[i].what, now - events[i].at) end
        m = { at = o.stamp(), addon = tostring(addon), func = tostring(func), by = by, n = 1, events = words, state = BT.StateWords(BT.State(o.places(), o.ask)),
            before = W.state and BT.StateWords(W.state) or "not looked at yet", calls = BT.Recent(W.calls, now, 6),
            errors = BT.Recent(W.errors, now, 4), questie = questie and questie(now) or nil }
        W.moment, W.momentAt = m, now
        kept[#kept + 1] = m
        while #kept > BT.BLOCKS do table.remove(kept, 1) end
        return m
    end
    return W
end

-- Every field looked at, found once (the buttons are there from the start).
local places
local function find()
    if places then return places end
    local list = {}
    for _, bar in ipairs(BT.BARS) do
        for i = 1, 12 do
            local b = _G[bar .. i]
            if type(b) == "table" then
                list[#list + 1] = { t = b, field = "action", name = bar .. i }
                if type(b.AutoCastOverlay) == "table" then list[#list + 1] = { t = b.AutoCastOverlay, field = "autoCastEnabled", name = bar .. i } end
            end
        end
    end
    local all = _G.ActionBarActionEventsFrame
    if type(all) == "table" then list[#list + 1] = { t = all, field = "frames", name = "the list of all buttons" } end
    if #list > 0 then places = list end
    return list
end

local function saved()
    local s = ns.db.barTaint
    if type(s) ~= "table" then s = {}; ns.db.barTaint = s end
    s.blocks, s.turns = s.blocks or {}, s.turns or {}
    return s
end
BT.Saved = saved

local W = BT.New({
    now = GetTime, ask = issecurevariable, places = find, saved = saved,
    fight = function() return InCombatLockdown() and true or false end,
    stamp = function() return date("%Y-%m-%d %H:%M:%S") end,
    note = function(...) if ns.problems then pcall(ns.problems.Note, ...) end end,
})
BT.watch = W

local function questie(name)
    local L = _G.QuestieLoader
    if type(L) ~= "table" or not L.ImportModule then return nil end
    local ok, m = pcall(L.ImportModule, L, name)
    return ok and type(m) == "table" and m or nil
end
local function questieNotes(now)
    local T = questie("TaintWatch")
    local p = T and T.private
    local ok, on = pcall(function() return p and p.IsEnabled and p.IsEnabled() end)
    return BT.QuestieWords(p, ok and on, now)
end

-- How this client lays a mark, found out on a table of Flow's own: does code that has read another add-on's value write in
-- that add-on's name, or its own? And what of Flow's that runs inside another's call? What a mark on the buttons can mean
-- hangs on it (docs/ARCHITECTURE.md, "Who touched the action buttons").
BT.rule = {}
local function writes(field)
    local box = {}
    box[field] = true
    local _, who = issecurevariable(box, field)
    return tostring(who or "nobody")
end
function BT.Measure()
    BT.rule.plain = writes("plain")
    if _G.QuestieLoader then BT.rule.read = writes("read") end
end

local function hook(where, name)
    local t = where and _G[where] or _G
    if type(t) ~= "table" or type(t[name]) ~= "function" then return end
    local function after()
        local stack = debugstack(2, 12, 0)
        -- (Once: a call of another add-on's.)
        if not BT.rule.inside then
            local from = BT.From(stack)
            if from ~= "the game" and not from:find("^Flow/") then BT.rule.inside = writes("inside") .. " (in " .. from:match("^[^/]+") .. "'s call)" end
        end
        W.Called(name, stack)
    end
    if where then hooksecurefunc(t, name, after) else hooksecurefunc(name, after) end
end

function BT.Start()
    if BT.started or not (issecurevariable and hooksecurefunc and debugstack) then return end
    BT.started = true
    for _, c in ipairs(BT.CALLS) do pcall(hook, c[1], c[2]) end
    local win = _G.ScriptErrorsFrame
    if win and win.DisplayMessageInternal then
        pcall(hooksecurefunc, win, "DisplayMessageInternal", function(_, message, _, stack)
            W.Erred(ns.api.Safe(message), ns.api.Safe(stack))
        end)
    end
    BT.Measure()
end
ns:On("PLAYER_LOGIN", BT.Start)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) or not issecurevariable then return end
    ns.startUp.Queue("the action buttons' first look", "rest", function() if not InCombatLockdown() then W.Look("the first look") end end, 3)
end)
ns.perf.NewTicker(BT.EVERY, function()
    if W.state and not InCombatLockdown() then W.Look("a look round") end
end)
ns:On("PLAYER_REGEN_DISABLED", function() if W.state then W.Look("as a fight began"); W.fought = true end end)
ns:On("PLAYER_REGEN_ENABLED", function() if W.state then W.Look("as a fight ended") end end)
for _, ev in ipairs(BT.EVENTS) do ns:On(ev, function() W.events[ev] = GetTime() end) end
local function blocked(addon, func) if issecurevariable then W.Blocked(addon, func, questieNotes, debugstack and BT.Blame(debugstack(1, 30, 0)) or nil) end end
ns:On("ADDON_ACTION_BLOCKED", blocked)
ns:On("ADDON_ACTION_FORBIDDEN", blocked)

-------------------------------------------------------------------------------
-- The diagnostics' lines (Problems.lua puts them under its own)
-------------------------------------------------------------------------------

-- Pure. w: the watch; s: the saved part; rule: BT.rule.
function BT.LinesOf(w, s, rule)
    local out = {}
    out[1] = "  action buttons: " .. (w.state and BT.StateWords(w.state) or "not looked at yet")
        .. (w.first and " (at the first look: " .. BT.StateWords(w.first) .. ")" or "")
    out[2] = string.format("    a mark is laid in the name of: %s; after reading Questie's: %s; Flow's own inside another's call: %s",
        rule.plain or "?", rule.read or "not tried", rule.inside or "not seen yet")
    local function add(head, list) for _, l in ipairs(list or {}) do out[#out + 1] = "      " .. head .. l end end
    for i = #s.turns, math.max(1, #s.turns - 4), -1 do
        local e = s.turns[i]
        out[#out + 1] = string.format("    %s  %s: %s, %s%s", e.at, e.field, e.who and string.format("%s's mark on %s%s", e.who, tostring(e.name),
            (e.n or 1) > 1 and (" and " .. e.n - 1 .. " more") or "") or "the game's own again", tostring(e.when), e.fight and " (it came during the fight)" or "")
        if e.who then add("", e.calls) add("", e.errors) end
    end
    for i = #s.blocks, 1, -1 do
        local m = s.blocks[i]
        out[#out + 1] = string.format("    %s  blocked x%d, first %s, %s blamed; marks then: %s; at the last look before: %s", m.at, m.n, m.func, m.addon, m.state, m.before)
        if m.by then add("asked for by: ", { m.by }) end
        add("", m.events) add("", m.calls) add("", m.errors) add("Questie: ", m.questie)
    end
    return out
end
function BT.Lines() return BT.LinesOf(W, saved(), BT.rule) end
