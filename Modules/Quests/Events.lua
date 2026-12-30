-------------------------------------------------------------------------------
-- Flow - Quests/Events.lua
-- Holiday quests that come and go by the date, without a reload (0.35.793).
--
-- "When they remove all the Christmas quests, it needs to adapt quickly and
-- appropriately and cleanly." Questie's event calendar says which quests
-- belong to an event (Winter Veil, Hallow's End...) and their dates, but it
-- works out which are on once, when the game loads: an event that ends while
-- you play (Winter Veil ends on 2 January at 10:00) stayed "on" until the next
-- reload, and its quests stayed on your route after their people had gone.
-- Flow reads the same dates itself, at every look and every five minutes:
--   * an event quest whose event is over is never a step to pick up;
--   * one in your log leaves the route ("event over"), and Flow Quest Log says
--     you could drop it (unless the quest data says it's handed in any time);
--   * the moment an event starts or ends Flow says so once and looks again.
-- Forever's own holiday quests, which Questie doesn't know, are learned from
-- what NPCs offer (NewQuests.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local EV = {}
ns.events = EV

EV.TICK = 300   -- seconds between looks at the date

-- Pure: a calendar moment as one number, MMDDHHMM (Questie's own way).
function EV.Stamp(month, day, hour, minute)
    return (month or 0) * 1000000 + (day or 0) * 10000 + (hour or 0) * 100 + (minute or 0)
end

-- Pure: is `now` in the window? (A window across New Year wraps.)
function EV.Within(now, start, finish)
    if not (now and start and finish) then return nil end
    if start <= finish then return now >= start and now <= finish end
    return now >= start or now <= finish
end

-- Pure: an event's window from Questie's dates ({ startDate = "DD/MM",
-- startHour, startMinute, endDate, endHour, endMinute }) -> start, finish.
function EV.Window(d)
    if type(d) ~= "table" or type(d.startDate) ~= "string" or type(d.endDate) ~= "string" then return nil end
    local sd, sm = d.startDate:match("^(%d+)/(%d+)$")
    local ed, em = d.endDate:match("^(%d+)/(%d+)$")
    if not (sd and ed) then return nil end
    return EV.Stamp(tonumber(sm), tonumber(sd), d.startHour or 0, d.startMinute or 0),
        EV.Stamp(tonumber(em), tonumber(ed), d.endHour or 23, d.endMinute or 59)
end

-- Now, as the game's calendar has it (the realm's time), else the computer's.
function EV.Now()
    local c = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    if type(c) == "table" and c.month and c.monthDay then return EV.Stamp(c.month, c.monthDay, c.hour, c.minute) end
    local t = date("*t")
    return EV.Stamp(t.month, t.day, t.hour, t.min)
end

local function questie()
    if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
    local ok, QE = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieEvent")
    return ok and type(QE) == "table" and QE or nil
end
EV._questie = questie   -- (tests stand in for it)

-- The event a quest belongs to (its name), or nil. Before Questie has read
-- its calendar, its own list still says.
function EV.NameOf(id, QE)
    QE = QE or EV._questie()
    if not (QE and id) then return nil end
    if QE.GetEventNameFor then
        local ok, name = pcall(QE.GetEventNameFor, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    for _, e in ipairs(QE.eventQuests or {}) do
        if type(e) == "table" and e[2] == id and not e[7] then return e[1] end
    end
    return nil
end

-- Is this event on at `now`? nil: Flow doesn't know its dates (the Darkmoon
-- Faire moves about: Questie's own answer stands for those).
function EV.IsOn(name, now, dates)
    local d = dates and dates[name]
    if not d then return nil end
    return EV.Within(now, EV.Window(d))
end

EV.loadedAt = nil   -- (the moment Questie worked out what's on: the first look)

-- A quest and its event: isEvent, on, name, anyTime. `on` follows Questie's
-- answer from when the game loaded unless the event began or ended since.
-- q: Flow's quest (its zoneOrSort says a holiday's); QE, now: tests.
function EV.State(id, q, QE, now)
    QE = QE or EV._questie()
    local name = EV.NameOf(id, QE)
    local sorts = ns.quests and ns.quests.HOLIDAY_SORTS or {}
    local holiday = q and sorts[q.zoneOrSort or 0] or false
    if not name and not holiday then return false end
    local active = QE and QE.activeQuests
    local on = type(active) == "table" and active[id] == true or false
    if name and QE then
        now = now or EV.Now()
        EV.loadedAt = EV.loadedAt or now
        local nowOn, thenOn = EV.IsOn(name, now, QE.eventDates), EV.IsOn(name, EV.loadedAt, QE.eventDates)
        if nowOn ~= nil and thenOn ~= nil and nowOn ~= thenOn then on = nowOn end
        -- (Questie hasn't read its calendar yet: it still has its own list. The date says.)
        if QE.eventQuests and nowOn ~= nil then on = nowOn end
    end
    local anyTime = QE and QE.CanQuestBeTurnedInOutsideOfEvent and QE.CanQuestBeTurnedInOutsideOfEvent(id) == true or false
    return true, on, name or "a holiday", anyTime
end

-- Is this quest one of an event that's over? -> name, or nil.
function EV.Over(id, q)
    local ok, isEvent, on, name, anyTime = pcall(EV.State, id, q)
    if ok and isEvent and not on and not anyTime then return name end
    return nil
end

EV.OVER_SHORT = "event over"
-- Pure: a quest in your log whose event is over leaves the route: every
-- step of it from goals[from] on is held, with the reason.
function EV.Hold(goals, from, name)
    local n = 0
    for k = from or 1, #(goals or {}) do
        local g = goals[k]
        g.blockedBy = string.format(g.finished and "%s is over: who takes it in is gone until it's on again. Keep it: it's finished."
            or "%s is over: its people are gone, so this isn't on your route. Flow Quest Log: you could drop it.", tostring(name))
        g.blockedShort = EV.OVER_SHORT
        g.eventOver = name
        n = n + 1
    end
    return n
end

-------------------------------------------------------------------------------
-- Watching the date
-------------------------------------------------------------------------------
EV.last = {}
-- Pure: the events that began or ended between two looks. -> { { name, on } }
function EV.Changes(last, dates, now)
    local out = {}
    for name in pairs(dates or {}) do
        local on = EV.IsOn(name, now, dates)
        if on ~= nil then
            if last[name] ~= nil and last[name] ~= on then out[#out + 1] = { name = name, on = on } end
            last[name] = on
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function EV.Look()
    local QE = EV._questie()
    if not QE then return {} end
    local now = EV.Now()
    EV.loadedAt = EV.loadedAt or now
    local changes = EV.Changes(EV.last, QE.eventDates, now)
    for _, c in ipairs(changes) do
        local text = c.on and string.format("%s has begun: its quests can be on your route.", c.name)
            or string.format("%s is over: its quests leave your route. Flow Quest Log shows the ones you could drop.", c.name)
        ns:Log("quests", text)
        ns:Print(text)
    end
    if #changes > 0 then
        if ns.quests and ns.quests.MarkDirty then pcall(ns.quests.MarkDirty, ns.quests) end
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("an event began or ended") end
        if ns.questReview and ns.questReview.Refresh then pcall(ns.questReview.Refresh) end
    end
    return changes
end

-- Every event Flow knows the dates of, and whether it's on (diagnostics).
-- QE, now: tests.
function EV.Lines(QE, now)
    QE = QE or EV._questie()
    if not QE then return { "Events: no event calendar (Questie isn't loaded)" } end
    now = now or EV.Now()
    local on = {}
    for name in pairs(QE.eventDates or {}) do if EV.IsOn(name, now, QE.eventDates) then on[#on + 1] = name end end
    table.sort(on)
    local n, by = 0, {}
    for id in pairs(QE.activeQuests or {}) do
        n = n + 1
        local name = EV.NameOf(id, QE) or "no event named"
        by[name] = (by[name] or 0) + 1
    end
    local out = { string.format("Events: on now by the date: %s; %d event quest(s) on since the game loaded; looked at %s",
        #on > 0 and table.concat(on, ", ") or "none", n, tostring(EV.loadedAt)) }
    -- (0.35.803) Which events those quests are of (an event without dates, the Darkmoon Faire, is
    -- Questie's word only), and when each dated one starts: "122 on" alone couldn't be checked.
    local names = {}
    for name, c in pairs(by) do names[#names + 1] = string.format("%s %d", name, c) end
    table.sort(names)
    if #names > 0 then out[#out + 1] = "  the quests on, by event: " .. table.concat(names, ", ") end
    local dated = {}
    for name, d in pairs(QE.eventDates or {}) do
        if type(d) == "table" and d.startDate then
            dated[#dated + 1] = string.format("%s %s-%s%s", name, tostring(d.startDate), tostring(d.endDate), EV.IsOn(name, now, QE.eventDates) and " (on)" or "")
        end
    end
    table.sort(dated)
    if #dated > 0 then out[#out + 1] = "  dated events (day/month): " .. table.concat(dated, ", ") end
    return out
end

ns:On("PLAYER_LOGIN", function()
    ns.startUp.Queue("the game's calendar", "rest", function()
        pcall(EV.Look)
        ns.perf.NewTicker(EV.TICK, function() pcall(EV.Look) end)
    end, 30)
end)
