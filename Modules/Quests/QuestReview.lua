-------------------------------------------------------------------------------
-- Flow - Quests/QuestReview.lua
-- Flow Quest Log: every quest in your log, and what to do with it (0.35.790).
--
-- "That analysis you did of the quests and stuff, is there a way for us to get
-- that to be part of Flow so it's doing that in game?" The question at Tarren
-- Mill was "which of these do I really need to do here, and which can I drop
-- before I leave the Eastern Kingdoms?" Flow knows what it took to answer:
-- each quest's steps (on the route, held, hidden), why a step is held and
-- until what level, the continent its steps are on, its chain, and whether
-- it's a dungeon's or a battleground's. So each quest gets one word:
--   Do now    a step of it is on your route
--   Later     held until a level or a group, on another continent, or just not
--             on the route now (outside your zones); the reason says which
--   Run       a dungeon's or a battleground's: it waits for that run
--   Could drop  it stands on its own (no quest follows it in its chain) and is
--             held for your level, or 4+ levels above you: nothing on your
--             route needs it, and its giver can give it again
-- A finished quest is never one to drop: it only wants handing in.
--
-- The window: one row per quest, its word, its badge (D or 2/10, QuestLine.lua),
-- its level, where it is and the reason. Click a row: Flow Quest Line. The
-- Drop button on a "could drop" row asks first, then abandons it. Nothing is
-- ever dropped by itself. It opens from its button on the game's quest log,
-- or /flow questlog.
--
-- (0.35.806) A Zone column, a header over each column that filters it, and a
-- second tab, Zones (ZoneQuests.lua): every quest in a zone, and why each is
-- or isn't on your route. "Am I done here?"
--
-- Leaving a continent (a zeppelin, a boat, the hearthstone): when you come out
-- on another continent, Flow says which quests you left behind could be dropped,
-- and the line opens Flow Quest Log on them. Setting: Quests, "Say which quests
-- you could drop when you change continent".
-------------------------------------------------------------------------------

local _, ns = ...
local QR = {}
ns.questReview = QR

QR.HIGH = 4          -- levels above you that make a quest on its own one to drop
QR.ROWS = 16
QR.ROW_H = 18
QR.WORDS = { now = "Do now", later = "Later", run = "Run", drop = "Could drop" }
QR.COLORS = { now = "ff66dd66", later = "ffcccccc", run = "ffffd200", drop = "ffff8040" }
QR.ORDER = { now = 1, drop = 2, later = 3, run = 4 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function contName(c)
    local D = ns.dungeons
    return (D and D.CONTINENTS and D.CONTINENTS[c]) or ("continent " .. tostring(c))
end

-- Pure: one quest's word and reason. i = {
--   onRoute, complete, dungeon (its name), battleground, heldAt (level), held (a reason),
--   level, myLevel, chainAfter (a quest follows it), cont, myCont, giver, giverZone }
function QR.Verdict(i)
    if type(i) ~= "table" then return "later", "Flow knows nothing of it" end
    -- (0.35.793) Its event is over (Events.lua), or (a quest the data doesn't know) its giver
    -- stopped offering it (NewQuests.lua): its people are gone, so it can't be finished.
    if i.eventOver then return "drop", tostring(i.eventOver) .. " is over: its people are gone" end
    if i.gone then return "drop", "its giver doesn't offer it any more (an event that's over?)" end
    if i.dungeon then return "run", "inside " .. tostring(i.dungeon) .. ": for a dungeon run" end
    if i.battleground then return "run", "a battleground's quest" end
    if i.onRoute then return "now", i.complete and "ready to hand in: on your route" or "on your route" end
    local away = i.cont ~= nil and i.myCont ~= nil and i.cont ~= i.myCont
    if i.complete then
        return "later", away and ("ready to hand in, in " .. contName(i.cont)) or "ready to hand in"
    end
    local high = i.level and i.myLevel and (i.level - i.myLevel) >= QR.HIGH
    if not i.chainAfter and (i.heldAt or high) then
        local from = i.giver and (" from " .. i.giver .. (i.giverZone and (", " .. i.giverZone) or "")) or ""
        return "drop", string.format("on its own, level %s%s: you can take it again%s",
            tostring(i.level or "?"), i.myLevel and string.format(" (you're %d)", i.myLevel) or "", from)
    end
    if i.heldAt then return "later", string.format("until level %d (or in a group)", i.heldAt) end
    if away then return "later", "in " .. contName(i.cont) end
    if i.held then return "later", tostring(i.held) end
    return "later", "not on your route now (outside your zones?)"
end

-- Pure: rows sorted: Do now, Could drop, Later, Run; then by level.
function QR.Sort(rows)
    table.sort(rows, function(a, b)
        local oa, ob = QR.ORDER[a.word] or 9, QR.ORDER[b.word] or 9
        if oa ~= ob then return oa < ob end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return tostring(a.title) < tostring(b.title)
    end)
    return rows
end

-- Pure: the quests to name when you change continent: those left on `left` that could be dropped.
function QR.LeftBehind(rows, left)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.word == "drop" and r.cont == left then out[#out + 1] = r end
    end
    return out
end

-- Pure: has your continent changed? -> the one you left, or nil.
function QR.Crossed(was, now)
    if was == nil or now == nil or was == now then return nil end
    return was
end

-------------------------------------------------------------------------------
-- What Flow knows of each quest in your log
-------------------------------------------------------------------------------
local function questOf(key)
    if type(key) ~= "string" then return nil end
    return tonumber(key:match("^pickup:(%d+)$") or key:match("^(%d+):"))
end
local function contOf(g)
    local N = ns.nav
    local pt = g and g.points and g.points[1]
    if not (N and pt and pt.map and pt.x) then return nil end
    if pt.cont then return pt.cont end
    local ok, cont = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont or nil
end

-- The facts about each quest in your log: { [id] = info } (see QR.Verdict).
function QR.Facts()
    local N, Q = ns.nav, ns.quests
    local log = Q and Q.LogEntries and Q.LogEntries() or {}
    local facts = {}
    local pos = N and N.PlayerPos and N:PlayerPos()
    local myLevel = UnitLevel("player")
    local src = Q and Q.Source and Q:Source()
    for _, q in ipairs(log) do
        local raw = src and src.get and select(2, pcall(src.get, q.id)) or nil
        if type(raw) ~= "table" then raw = nil end
        local giverZone = raw and raw.starter and raw.starter.zoneId and Q.ZoneName and Q:ZoneName(raw.starter.zoneId) or nil
        facts[q.id] = { id = q.id, title = q.title, complete = q.complete and true or false,
            level = raw and raw.level, myLevel = myLevel, myCont = pos and pos.cont,
            giver = raw and raw.starter and raw.starter.name, giverZone = giverZone,
            dungeon = ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(q.id) or nil,
            eventOver = ns.events and ns.events.Over and ns.events.Over(q.id, raw and raw.raw) or nil,
            gone = ns.newQuests and ns.newQuests.Gone and ns.newQuests.Gone(q.id) or nil,
            zoneId = raw and raw.zoneId }
    end
    local planned = {}
    for _, s in ipairs(N and N.plan or {}) do planned[s.goal.key] = true end
    local function look(list, isBlocked)
        for _, g in ipairs(list or {}) do
            local f = facts[questOf(g.key) or -1]
            if f then
                if planned[g.key] then f.onRoute = true end
                f.cont = f.cont or contOf(g)
                local pt = g.points and g.points[1]
                f.stepMap = f.stepMap or (pt and pt.map)
                if isBlocked then
                    if g.heldAt and (not f.heldAt or g.heldAt > f.heldAt) then f.heldAt = g.heldAt end
                    f.held = f.held or (N.ShortBlocked and N.ShortBlocked(g, 60)) or g.blockedShort
                end
                if ns.quests.GoalIsBattleground and ns.quests.GoalIsBattleground(g) then f.battleground = true end
            end
        end
    end
    if N then
        look(N:Goals(), false)
        look(N.blockedGoals, true)
        look(N.hiddenGoals, false)
    end
    -- Its chain: does a quest follow it?
    local QL = ns.questLine
    for id, f in pairs(facts) do
        if QL and QL.ChainOf then
            local ok, ids, at = pcall(QL.ChainOf, id)
            if ok and ids then f.chainAfter = at < #ids; f.chainN, f.chainAt = #ids, at end
        end
    end
    return facts
end

-- (0.35.806) Pure: the zone column's key and words for a quest: the dungeon it's for, else the zone the
-- quest data files it under (as the route's zone map), else the zone of its first step.
--   f: QR.Facts' { dungeon, zoneId, stepMap }; uiOf(area) -> zone; zoneOfMap(map) -> zone; nameOf(zone);
--   areaName(area) -> the quest data zone's name (one with no zone map: a city's sub-zone, say)
function QR.ZoneOf(f, uiOf, zoneOfMap, nameOf, areaName)
    if f.dungeon then return "d:" .. tostring(f.dungeon), tostring(f.dungeon) end
    local zone = f.zoneId and uiOf(f.zoneId) or nil
    if not zone and f.stepMap then zone = zoneOfMap(f.stepMap) end
    if zone then return zone, nameOf(zone) end
    if f.zoneId then return "a:" .. tostring(f.zoneId), areaName(f.zoneId) end
    return nil, nil
end

-- One row per quest: { id, title, word, why, level, cont, badge, zone, ... }, sorted.
function QR.Rows()
    local rows = {}
    local ZQ, N, Q = ns.zoneQuests, ns.nav, ns.quests
    local function zoneOfMap(map) return N and N.ZoneOf and N.ZoneOf(map) or nil end
    local function areaName(area) return Q and Q.ZoneName and Q:ZoneName(area) or nil end
    for _, f in pairs(QR.Facts()) do
        local word, why = QR.Verdict(f)
        local badge = f.dungeon and "D" or ((f.chainN or 1) > 1 and string.format("%d/%d", f.chainAt, f.chainN)) or nil
        local okZ, zone, zoneName = pcall(QR.ZoneOf, f, ZQ.UiOf, zoneOfMap, ZQ.NameOf, areaName)
        rows[#rows + 1] = { id = f.id, title = f.title, word = word, why = why, level = f.level, cont = f.cont,
            badge = badge, complete = f.complete, inLog = true, zone = okZ and zone or nil, zoneName = okZ and zoneName or nil }
    end
    return QR.Sort(rows)
end

-------------------------------------------------------------------------------
-- Dropping a quest (only when you press Drop, and say yes)
-------------------------------------------------------------------------------
-- (Stands in the tests for the game's calls, so a test never abandons anything.)
function QR.GameAbandon(id)
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
        C_QuestLog.SetSelectedQuest(id)
        C_QuestLog.SetAbandonQuest()
        C_QuestLog.AbandonQuest()
        return true
    end
    local idx = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
    if idx and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
        SelectQuestLogEntry(idx); SetAbandonQuest(); AbandonQuest()
        return true
    end
    return false
end
function QR.Abandon(id, title)
    if InCombatLockdown() then ns:Print("Not in a fight: drop it after.") return false end
    local ok, done = pcall(QR.GameAbandon, id)
    if ok and done then
        ns:Print("Dropped " .. tostring(title or id) .. ".")
        ns:Log("quests", "quest log review: dropped " .. tostring(title) .. " [" .. tostring(id) .. "]")
        return true
    end
    ns:Print("Flow couldn't drop " .. tostring(title or id) .. ": drop it from the quest log.")
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "quests", "drop", "abandoning a quest failed") end
    return false
end
-- The question first (Flow's own menu: never the game's popup list, which add-on code taints).
function QR.DropItems(row)
    return {
        { title = true, text = "Drop " .. tostring(row.title) .. "?" },
        { text = "|cff999999" .. tostring(row.why) .. "|r", disabled = true },
        { text = "Yes, drop it", func = function() if QR.Abandon(row.id, row.title) then C_Timer.After(0.5, function() pcall(QR.Refresh) end) end end },
        { text = "No, keep it", func = function() end },
    }
end
function QR.AskDrop(row)
    if not row then return end
    ns.menu:Open(QR.DropItems(row))
end

-------------------------------------------------------------------------------
-- Flow Quest Log (the window)
--
-- (0.35.806) Two views, a tab each: Your quests (the quests in your log, as
-- before) and Zones (every quest Flow knows of in the zones picked, and why
-- each is or isn't on your route: ZoneQuests.lua). A header over each column
-- (What, Quest, Zone, Line, Lv): click one to show only some of its values.
-- In Zones, the Zone header picks the zones to look at (the zone you're in,
-- unless you pick others). The filters last until a reload.
-------------------------------------------------------------------------------
local frame
QR.offset = 0
QR.only = nil   -- { [questID] = true }: just these (the quests left on a continent), or nil for all
QR.view = "log"                          -- "log": Your quests; "zones": Zones
QR.filters = { log = {}, zones = {} }    -- [view][column] = { [value] = true }, or nil: all
QR.zones = nil                           -- the Zones view's zones ({ [zone] = true }); nil: the one you're in
QR.WIDTH = 690
QR.COLS = { "word", "title", "zone", "badge", "level" }
QR.HEADS = { word = "What", title = "Quest", zone = "Zone", badge = "Line", level = "Lv" }
QR.HEAD_TIPS = {
    word = "What to do with each quest. Click: show only some.",
    title = "Click: only the quests ready to hand in, still to finish, or not in your log.",
    zone = "The zone a quest is in, or the dungeon it's for. Click: show only some zones.",
    badge = "D: a dungeon's quest. 2/10: its place in its quest line. Click: only quest lines, or quests on their own.",
    level = "The quest's level. Click: only those below, at or above yours.",
}
QR.BANDS = { below = "Below your level", at = "Your level (2 either side)", above = "Above your level", none = "No level" }
QR.BAND_ORDER = { "below", "at", "above", "none" }
QR.LINES = { line = "In a quest line", alone = "On its own", dungeon = "A dungeon's" }
QR.LINE_ORDER = { "line", "alone", "dungeon" }
QR.TITLES = { ready = "Ready to hand in", log = "In your log, not finished", other = "Not in your log" }
QR.TITLE_ORDER = { "ready", "log", "other" }

-- Pure: a word's text and colour, either view's.
function QR.WordText(w)
    local ZQ = ns.zoneQuests
    return QR.WORDS[w] or (ZQ and ZQ.WORDS[w]) or tostring(w)
end
function QR.WordColor(w)
    local ZQ = ns.zoneQuests
    return QR.COLORS[w] or (ZQ and ZQ.COLORS[w]) or "ffffffff"
end
-- Pure: a level next to yours: below, at (2 either side), above, or none.
function QR.Band(level, my)
    if not (level and my) then return "none" end
    if level < my - 2 then return "below" end
    if level > my + 2 then return "above" end
    return "at"
end
-- Pure: a row's value in a column, for its filter.
function QR.ValueOf(row, col, my)
    if col == "word" then return row.word end
    if col == "zone" then return row.zone or "?" end
    if col == "badge" then return row.badge == "D" and "dungeon" or (row.badge and "line" or "alone") end
    if col == "level" then return QR.Band(row.level, my) end
    if col == "title" then return row.complete and "ready" or ((row.inLog or QR.view ~= "zones") and "log" or "other") end
end
-- Is a value shown? No filter: all (in Zones, What shows all but the quests that will never be yours).
function QR.IsShown(view, col, v)
    local set = QR.filters[view] and QR.filters[view][col]
    if set then return set[v] == true end
    if view == "zones" and col == "word" then return not ns.zoneQuests.HIDDEN[v] end
    return true
end
-- Does a row pass every column's filter? (In Zones, the Zone header picks the zones instead.)
function QR.Passes(row, view, my)
    for _, col in ipairs(QR.COLS) do
        if not (view == "zones" and col == "zone") and not QR.IsShown(view, col, QR.ValueOf(row, col, my)) then
            return false
        end
    end
    return true
end
-- The values a column offers: { value, text, n }, from every row (not only those shown).
function QR.Values(rows, col, my)
    local n, names = {}, {}
    for _, r in ipairs(rows or {}) do
        local v = QR.ValueOf(r, col, my)
        if v ~= nil then
            n[v] = (n[v] or 0) + 1
            if col == "zone" then names[v] = names[v] or r.zoneName end
        end
    end
    local order
    if col == "word" then order = (QR.view == "zones" and ns.zoneQuests.ORDER) or { "now", "drop", "later", "run" }
    elseif col == "level" then order = QR.BAND_ORDER
    elseif col == "badge" then order = QR.LINE_ORDER
    elseif col == "title" then order = QR.TITLE_ORDER end
    local out = {}
    local function add(v)
        local text = (col == "word" and QR.WordText(v)) or (col == "level" and QR.BANDS[v]) or (col == "badge" and QR.LINES[v])
            or (col == "title" and QR.TITLES[v]) or names[v] or tostring(v)
        out[#out + 1] = { value = v, text = text, n = n[v] or 0 }
    end
    if order then
        for _, v in ipairs(order) do if n[v] then add(v) end end
    else
        for v in pairs(n) do add(v) end
        table.sort(out, function(a, b) return tostring(a.text) < tostring(b.text) end)
    end
    return out
end
-- Ticks or unticks a value; the first untick of "all" keeps every other value.
function QR.Toggle(view, col, v, values)
    local set = QR.filters[view][col]
    if not set then
        set = {}
        for _, e in ipairs(values or {}) do if QR.IsShown(view, col, e.value) then set[e.value] = true end end
        QR.filters[view][col] = set
    end
    if set[v] then set[v] = nil else set[v] = true end
    QR.offset = 0
end
function QR.ClearFilter(view, col)
    QR.filters[view][col] = nil
    QR.offset = 0
end

-- The Zones view's zones: those picked, or the one you're in.
function QR.ZonesNow()
    if QR.zones and next(QR.zones) then return QR.zones end
    local here = ns.zoneQuests.Here()
    return here and { [here] = true } or {}
end
function QR.PickZone(zone)
    local set = {}
    for z in pairs(QR.ZonesNow()) do set[z] = true end
    if set[zone] then set[zone] = nil else set[zone] = true end
    QR.zones = next(set) and set or nil
    QR.offset = 0
    pcall(QR.Refresh)
end
-- Pure: the same zones?
function QR.SameZones(a, b)
    for z in pairs(a or {}) do if not (b and b[z]) then return false end end
    for z in pairs(b or {}) do if not (a and a[z]) then return false end end
    return true
end
local function byName(set)
    local ZQ, out = ns.zoneQuests, {}
    for z in pairs(set or {}) do out[#out + 1] = z end
    table.sort(out, function(a, b) return tostring(ZQ.NameOf(a)) < tostring(ZQ.NameOf(b)) end)
    return out
end

-- The Zone header's menu in Zones: the zone you're in, those picked, your questing zones, then every zone
-- with quests, by continent (each continent a row that opens beside the menu).
function QR.ZoneItems()
    local ZQ, N = ns.zoneQuests, ns.nav
    local here, picked = ZQ.Here(), QR.ZonesNow()
    local mine = N and N.SelectedZones and N.SelectedZones() or {}
    local items = { { title = true, text = "Zones to look at",
        tipLines = { "Zones to look at", "Every quest Flow knows of in the zones you tick: in your log, to pick up, done, and why the others aren't on your route." } } }
    local seen = {}
    local function entry(list, zone)
        if not zone or seen[zone] then return end
        seen[zone] = true
        local note = (zone == here and " (you're here)") or ""
        if mine[zone] then note = note .. " (one of your zones)" end
        list[#list + 1] = { text = ZQ.NameOf(zone) .. note, stay = true, checked = picked[zone] == true, zone = zone,
            tip = "Ticked: its quests are listed. With none ticked, the zone you're in." .. (mine[zone] and "" or " Not one of your questing zones: Flow plans none of its quests (/flow zones)."),
            func = function() QR.PickZone(zone) end,
            refresh = function(it) it.checked = QR.ZonesNow()[zone] == true end }
    end
    entry(items, here)
    for _, z in ipairs(byName(picked)) do entry(items, z) end
    for _, z in ipairs(byName(mine)) do entry(items, z) end
    if QR.zones then
        items[#items + 1] = { text = "Only the zone you're in", func = function() QR.zones = nil; QR.offset = 0; pcall(QR.Refresh) end }
    end
    if not ZQ.index then
        items[#items + 1] = { text = "|cff888888Looking through the quest data: open this again in a moment|r", disabled = true }
        ZQ.BuildIndex()
        return items
    end
    local p = N and N.PlayerPos and N:PlayerPos()
    local myCont = p and p.cont
    local conts, order = {}, {}
    for _, zone in ipairs(ZQ.Zones()) do
        if not seen[zone] then
            local c = ZQ.ContOf(zone)
            local key = c == nil and "?" or c
            if not conts[key] then conts[key] = {}; order[#order + 1] = key end
            entry(conts[key], zone)
        end
    end
    local W = ns.whereNext
    table.sort(order, function(a, b)
        if (a == myCont) ~= (b == myCont) then return a == myCont end
        return tostring(a) < tostring(b)
    end)
    for _, key in ipairs(order) do
        items[#items + 1] = { title = true, text = (W and W.CONTINENTS and W.CONTINENTS[key]) or "Elsewhere" }
        for _, e in ipairs(conts[key]) do items[#items + 1] = e end
    end
    return items
end

-- A header's menu: tick the values to show.
function QR.HeaderItems(col)
    if QR.view == "zones" and col == "zone" then return QR.ZoneItems() end
    local view = QR.view
    local values = QR.Values(frame and frame.list or {}, col, UnitLevel("player"))
    local items = { { title = true, text = QR.HEADS[col] .. ": show", tipLines = { QR.HEADS[col], QR.HEAD_TIPS[col] } } }
    for _, e in ipairs(values) do
        local v = e.value
        items[#items + 1] = { text = string.format("%s (%d)", e.text, e.n), stay = true, checked = QR.IsShown(view, col, v), value = v,
            func = function() QR.Toggle(view, col, v, values); QR.Paint() end,
            refresh = function(it) it.checked = QR.IsShown(view, col, v) end }
    end
    if #values == 0 then items[#items + 1] = { text = "|cff888888No quests to filter yet|r", disabled = true } end
    items[#items + 1] = { text = "Show all", func = function() QR.ClearFilter(view, col); QR.Paint() end }
    return items
end
function QR.HeaderClick(col)
    ns.menu:Open(QR.HeaderItems(col))
end
-- Is a column filtered now? (Its header is lit.)
function QR.Filtered(view, col)
    if view == "zones" and col == "zone" then return QR.zones ~= nil end
    return QR.filters[view][col] ~= nil
end

local function rowTip(self)
    local r = self.row
    if not r then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(tostring(r.title) .. (r.level and string.format(" (level %d)", r.level) or ""), 1, 1, 1)
    GameTooltip:AddLine(QR.WordText(r.word) .. ": " .. tostring(r.why), 0.85, 0.85, 0.85, true)
    if r.long then GameTooltip:AddLine(r.long, 0.75, 0.75, 0.75, true) end
    if r.zoneName then GameTooltip:AddLine("In " .. tostring(r.zoneName) .. (r.giver and (", from " .. tostring(r.giver)) or "") .. ".", 0.7, 0.7, 0.7, true) end
    if r.minLevel and r.minLevel > 0 and not r.inLog then GameTooltip:AddLine(string.format("You can take it from level %d.", r.minLevel), 0.7, 0.7, 0.7) end
    if r.badge then
        GameTooltip:AddLine(r.badge == "D" and "A dungeon's quest." or ("Quest " .. r.badge:gsub("/", " of ") .. " in its quest line."), 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine("On its own: no quest comes before or after it.", 0.7, 0.7, 0.7, true)
    end
    GameTooltip:AddLine("Click: Flow Quest Line.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- The columns of a row (or of the header row), from the right: drop, level, line, zone; then what and the quest.
local function columns(b, make)
    b.word = make("word", 72, "LEFT", b, "LEFT", 2)
    b.dropCol = make("drop", 48, "RIGHT", b, "RIGHT", 0)
    b.lv = make("level", 24, "RIGHT", b.dropCol, "LEFT", -6)
    b.badge = make("badge", 36, "RIGHT", b.lv, "LEFT", -4)
    b.zone = make("zone", 130, "RIGHT", b.badge, "LEFT", -6)
    b.text = make("title", nil, "LEFT", b.word, "RIGHT", 4)
    b.text:SetPoint("RIGHT", b.zone, "LEFT", -6, 0)
end

local function paintTab(t, on)
    local bar, o = ns.theme.BAR, ns.theme.arrow
    if on then t.bg:SetColorTexture(o[1] * 0.45, o[2] * 0.45, o[3] * 0.45, 0.95)
    else t.bg:SetColorTexture(bar[1], bar[2], bar[3], bar[4]) end
    t.text:SetTextColor(on and 1 or 0.75, on and 0.82 or 0.75, on and 0 or 0.75)
end

local VIEWS = {
    { "log", "Your quests", "The quests in your log, and what to do with each." },
    { "zones", "Zones", "Every quest Flow knows of in a zone (the one you're in, or those you pick in the Zone header): "
        .. "in your log, to pick up, done, and why each of the others isn't on your route. Am I done here?" },
}

local function build()
    local f = CreateFrame("Frame", "FlowQuestLog", UIParent)
    f:SetSize(QR.WIDTH, 108 + QR.ROWS * QR.ROW_H + 40)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Quest Log", "Interface\\Icons\\INV_Misc_Note_01")
    f:EnableMouse(true)
    local p = ns.db.questReview.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, setmetatable({}, { __newindex = function(_, key, v)
        if key == "point" then ns.db.questReview.point = v end end }), true)
    tinsert(UISpecialFrames, "FlowQuestLog")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    -- The two views, a tab each.
    f.tabs = {}
    for i, e in ipairs(VIEWS) do
        local t = CreateFrame("Button", nil, f)
        t:SetSize(110, 20)
        t:SetPoint("TOPLEFT", 10 + (i - 1) * 116, -30)
        t.bg = t:CreateTexture(nil, "BACKGROUND"); t.bg:SetAllPoints()
        t.hl = t:CreateTexture(nil, "HIGHLIGHT"); t.hl:SetAllPoints(); t.hl:SetColorTexture(1, 1, 1, 0.1)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetPoint("CENTER"); t.text:SetText(e[2])
        t.view, t.label, t.tip = e[1], e[2], e[3]
        t:SetScript("OnClick", function(self) QR.SetView(self.view) end)
        t:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:AddLine(self.label); GameTooltip:AddLine(self.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.tabs[e[1]] = t
    end
    f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", 10, -56); f.sum:SetPoint("TOPRIGHT", -10, -56)
    f.sum:SetHeight(30)
    f.sum:SetJustifyH("LEFT"); f.sum:SetJustifyV("TOP")
    -- The headers: click one to show only some of its values.
    local hr = CreateFrame("Frame", nil, f)
    hr:SetHeight(QR.ROW_H)
    hr:SetPoint("TOPLEFT", 8, -88); hr:SetPoint("TOPRIGHT", -8, -88)
    hr.bg = hr:CreateTexture(nil, "BACKGROUND"); hr.bg:SetAllPoints(); hr.bg:SetColorTexture(1, 1, 1, 0.06)
    f.heads = {}
    columns(hr, function(col, w, point, rel, relPoint, x)
        if col == "drop" then
            local s = CreateFrame("Frame", nil, hr)
            s:SetSize(w, QR.ROW_H - 2); s:SetPoint(point, rel, relPoint, x, 0)
            return s
        end
        local h = CreateFrame("Button", nil, hr)
        h:SetHeight(QR.ROW_H - 2)
        if w then h:SetWidth(w) end
        h:SetPoint(point, rel, relPoint, x, 0)
        h.col = col
        h.hl = h:CreateTexture(nil, "HIGHLIGHT"); h.hl:SetAllPoints(); h.hl:SetColorTexture(1, 1, 1, 0.1)
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.text:SetAllPoints()
        h.text:SetJustifyH((col == "level" or col == "badge") and "RIGHT" or "LEFT")
        h.text:SetText(QR.HEADS[col])
        h:SetScript("OnClick", function(self) QR.HeaderClick(self.col) end)
        h:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine(QR.HEADS[self.col])
            local tip = QR.HEAD_TIPS[self.col]
            if QR.view == "zones" and self.col == "zone" then tip = "Click: the zones to look at (the zone you're in, unless you pick others)." end
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            if QR.Filtered(QR.view, self.col) then GameTooltip:AddLine("Showing only some now.", 1, 0.5, 0.25) end
            GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.heads[col] = h
        return h
    end)
    f.rows = {}
    for i = 1, QR.ROWS do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(QR.ROW_H - 1)
        b:SetPoint("TOPLEFT", 8, -108 - (i - 1) * QR.ROW_H)
        b:SetPoint("TOPRIGHT", -8, -108 - (i - 1) * QR.ROW_H)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
        columns(b, function(col, w, point, rel, relPoint, x)
            if col == "drop" then
                local d = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
                d:SetSize(w, QR.ROW_H - 2)
                d:SetPoint(point, rel, relPoint, x, 0)
                d:SetText("Drop")
                d:SetScript("OnClick", function(self) QR.AskDrop(self:GetParent().row) end)
                b.drop = d
                return d
            end
            local font = (col == "word" or col == "badge") and "GameFontNormalSmall" or (col == "title" and "GameFontHighlightSmall") or "GameFontDisableSmall"
            local s = b:CreateFontString(nil, "OVERLAY", font)
            if w then s:SetWidth(w) end
            s:SetPoint(point, rel, relPoint, x, 0)
            s:SetJustifyH((col == "level" or col == "badge") and "RIGHT" or "LEFT")
            s:SetWordWrap(false)
            return s
        end)
        b:SetScript("OnClick", function(self)
            if self.row and ns.questLine then ns.questLine:Show(self.row.id) end
        end)
        b:SetScript("OnEnter", rowTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        f.rows[i] = b
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) QR.offset = (QR.offset or 0) - (delta or 0); QR.Paint() end)
    f.all = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.all:SetSize(140, 22)
    f.all:SetPoint("BOTTOMLEFT", 10, 10)
    f.all:SetText("Show every quest")
    f.all:SetScript("OnClick", function() QR.only = nil; QR.Refresh() end)
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:SetPoint("BOTTOMRIGHT", -12, 16)
    f:Hide()
    return f
end

-- The Zones view's top lines: a line a zone ("Thousand Needles: 3 left for you, ..."), at most three.
function QR.ZonesSummary(shown)
    local ZQ, N = ns.zoneQuests, ns.nav
    local zones = byName(QR.ZonesNow())
    if #zones == 0 then return "Flow can't tell which zone you're in: pick one in the Zone header." end
    local r = ZQ.result
    if ZQ.noData then return "Flow reads each zone's quests from Questie's quest data: with Questie on, this view fills in." end
    if not (r and QR.SameZones(r.zones, QR.ZonesNow())) then
        local names = {}
        for _, z in ipairs(zones) do names[#names + 1] = ZQ.NameOf(z) end
        return "Looking through the quests in " .. table.concat(names, ", ") .. "..."
    end
    local lines = {}
    for i, z in ipairs(zones) do
        if i > 3 then lines[#lines] = lines[#lines] .. string.format(" And %d more zones.", #zones - 3) break end
        lines[#lines + 1] = ZQ.Summary(ZQ.NameOf(z), r.counts[z], not (N and N.ZoneOn) or N.ZoneOn(z))
    end
    if frame and frame.list and #(shown or {}) < #frame.list and #lines < 3 then
        lines[#lines + 1] = string.format("|cff888888Showing %d of %d (the headers choose).|r", #shown, #frame.list)
    end
    return table.concat(lines, "\n")
end

function QR.Paint()
    local f = frame
    if not f then return end
    local view, my = QR.view, UnitLevel("player")
    local rows = {}
    for _, r in ipairs(f.list or {}) do
        if (view ~= "log" or not QR.only or QR.only[r.id]) and QR.Passes(r, view, my) then rows[#rows + 1] = r end
    end
    f.shown = rows
    for v, t in pairs(f.tabs) do paintTab(t, v == view) end
    for col, h in pairs(f.heads) do
        local on = QR.Filtered(view, col)
        h.text:SetText((on and "|cffff8040" or "") .. QR.HEADS[col] .. (on and "|r" or ""))
    end
    if view == "zones" then
        f.sum:SetText(QR.ZonesSummary(rows))
    else
        local n = {}
        for _, r in ipairs(f.list or {}) do n[r.word] = (n[r.word] or 0) + 1 end
        f.sum:SetText(QR.only and string.format("The quests you left behind that could be dropped: %d.", #rows)
            or (string.format("%d quests: %d to do now, %d could drop, %d later, %d for a run.", #(f.list or {}),
                n.now or 0, n.drop or 0, n.later or 0, n.run or 0)
                .. (#rows < #(f.list or {}) and string.format("\n|cff888888Showing %d (the headers choose).|r", #rows) or "")))
    end
    f.all:SetShown(view == "log" and QR.only ~= nil)
    QR.offset = math.max(0, math.min(QR.offset or 0, #rows - QR.ROWS))
    f.more:SetText(#rows > QR.ROWS and string.format("%d-%d of %d: scroll for more", QR.offset + 1, math.min(#rows, QR.offset + QR.ROWS), #rows) or "")
    for i = 1, QR.ROWS do
        local b, r = f.rows[i], rows[i + QR.offset]
        b.row = r
        if r then
            b.word:SetText("|c" .. QR.WordColor(r.word) .. QR.WordText(r.word) .. "|r")
            b.text:SetText(tostring(r.title) .. "  |cff888888" .. tostring(r.why) .. "|r")
            b.zone:SetText(r.zoneName or "")
            b.badge:SetText(r.badge or "")
            b.lv:SetText(r.level and tostring(r.level) or "")
            b.drop:SetShown(r.word == "drop" and (r.inLog or view == "log") and true or false)
            b:Show()
        else
            b:Hide()
        end
    end
end
function QR.Refresh()
    if not (frame and frame:IsShown()) then return end
    if QR.view == "zones" then
        local ZQ = ns.zoneQuests
        local zones = QR.ZonesNow()
        local r = ZQ.result
        -- The last rows stay on screen while the new ones are worked out (no blank flash).
        frame.list = (r and QR.SameZones(r.zones, zones)) and r.rows or {}
        QR.Paint()
        if next(zones) then
            ZQ.Start(zones, function()
                if frame:IsShown() and QR.view == "zones" and ZQ.result and QR.SameZones(ZQ.result.zones, QR.ZonesNow()) then
                    frame.list = ZQ.result.rows
                    QR.Paint()
                end
            end)
        end
        return
    end
    local ok, rows = pcall(QR.Rows)
    frame.list = ok and rows or {}
    if not ok then ns:Log("quests", "quest log review failed: " .. tostring(rows)) end
    QR.Paint()
end
function QR.SetView(view)
    QR.view = (view == "zones") and "zones" or "log"
    QR.offset = 0
    if QR.view == "zones" then QR.only = nil end
    pcall(QR.Refresh)
end
function QR:Show(only, view)
    frame = frame or build()
    QR.only, QR.offset = only, 0
    QR.view = (view == "zones") and "zones" or "log"
    frame:Show()
    QR.Refresh()
    return frame
end
function QR:Toggle()
    if frame and frame:IsShown() then frame:Hide() else QR:Show() end
end
function QR._Frame() return frame end   -- (tests)

ns:On("QUEST_REMOVED", function() C_Timer.After(0.3, function() pcall(QR.Refresh) end) end)
ns:On("QUEST_ACCEPTED", function() C_Timer.After(0.3, function() pcall(QR.Refresh) end) end)

-------------------------------------------------------------------------------
-- Changing continent: the quests left behind you could drop
-------------------------------------------------------------------------------
function QR.SayOn() return not (ns.db and ns.db.questReview and ns.db.questReview.sayLeft == false) end
QR.lastCont = nil
function QR.CheckCrossed()
    local N = ns.nav
    local pos = N and N.PlayerPos and N:PlayerPos()
    local now = pos and pos.cont
    if now == nil then return nil end
    local left = QR.Crossed(QR.lastCont, now)
    QR.lastCont = now
    if not (left and QR.SayOn()) or InCombatLockdown() then return nil end
    local ok, rows = pcall(QR.Rows)
    local behind = QR.LeftBehind(ok and rows or {}, left)
    if #behind == 0 then return nil end
    local names, only = {}, {}
    for i, r in ipairs(behind) do
        only[r.id] = true
        if i <= 4 then names[#names + 1] = tostring(r.title) end
    end
    ns:Print(string.format("you left %s. %d quest%s there you could drop: %s%s. /flow questlog left shows them, with a Drop button.",
        contName(left), #behind, #behind == 1 and "" or "s", table.concat(names, ", "), #behind > 4 and ", ..." or ""))
    QR.leftOnly = only
    return behind
end

ns:OnLoad(function(saved) saved.questReview = saved.questReview or {} end)
ns:On("PLAYER_LOGIN", function()
    C_Timer.After(5, function()
        local N = ns.nav
        local pos = N and N.PlayerPos and N:PlayerPos()
        QR.lastCont = pos and pos.cont   -- (where you logged in: no "you left" for that)
        if C_Timer.NewTicker then ns.perf.NewTicker(5, function() pcall(QR.CheckCrossed) end) end
    end)
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "quests", label = "Say which quests you could drop when you change continent",
        tip = "When you come out on another continent (a zeppelin, a boat, the hearthstone), a line in chat names the quests you left behind "
            .. "that stand on their own and are above your level. /flow questlog left shows them with a Drop button. Nothing is dropped by itself.",
        get = QR.SayOn,
        set = function(on) ns.db.questReview.sayLeft = on and true or false end }
end

ns:Register("gameButton", "questlog", {
    order = 40,
    -- (0.35.794) On the map window itself, not its quest list: "The Flow Quest Log tab that was on top of
    -- the map is now missing." It stood on the quest list (QuestMapFrame), which is closed whenever the Flow
    -- Router sits beside the map, so the tab went with it. QuestLogFrame: a client with a quest log of its own.
    frames = { "WorldMapFrame", "QuestLogFrame" },
    label = "Flow Quest Log",
    x = -160,
    -- (0.35.806) "It's still behind the map ... It needs to be just on the front": the map's own pieces cover
    -- anything in its strata, so this tab stands one strata above it (only Flow's tab: the map is untouched).
    above = true,
    tip = "Every quest in your log with what to do with it: do now, later, for a run, or could drop (it stands on its own and is above your level). Its Zones tab: every quest in a zone, and why each is or isn't on your route.",
    isOpen = function() return frame ~= nil and frame:IsShown() end,
    click = function() QR:Toggle() end,
})

ns.commands = ns.commands or {}
ns.commands.questlog = function(arg)
    arg = (arg or ""):lower()
    if arg == "left" then QR:Show(QR.leftOnly or {}) return end
    if arg == "zones" or arg == "zone" then QR:Show(nil, "zones") return end
    QR:Toggle()
end
ns:Register("help", "questlog", { order = 9, title = "Flow Quest Log", lines = {
    "/flow questlog - every quest in your log: do now, later, for a run, or could drop (the Flow Quest Log tab on the game's quest log too)",
    "/flow questlog left - the quests you left on the last continent that you could drop",
    "/flow questlog zones - every quest in the zone you're in (or the zones you pick): am I done here? Each with why it is or isn't on your route",
} })
