-------------------------------------------------------------------------------
-- Flow - Nav/DungeonTracker.lua (0.35.916)
-- Inside a dungeon, the Flow Tracker is one group headed by the dungeon's name:
-- your quests done there with their objectives, the next boss, and the drops of
-- the bosses still ahead that are better for you or that a quest of yours needs.
--
-- "While I was in Razorfen Kraul, I realized that there's no way to view my Flow
-- [steps] ... The Flow Tracker, I would expect to show me all of my quests while
-- I'm in that dungeon ... I was about to leave, and then I realized that I still
-- had the Blueleaf Tubers quest, and so I had to go back in."
--
-- Why it showed nothing: inside a dungeon the game gives no position, and every
-- objective of a quest done there is held off the route ("Inside Razorfen Kraul:
-- a dungeon, so it isn't on your route", Goals.lua ns.quests.Unplaced). The
-- tracker lists route steps, so it had none to show. This group doesn't go by the
-- route: it reads your quest log (ns.quests.Log), Flow's dungeon quest data
-- (ns.dungeons.Of: the quests Questie files under the dungeon) and the log's own
-- heading for the quest, and the boss list of Flow Dungeon Map (DungeonBosses.lua).
--
-- Everything here works in a fight: the rows are plain Flow frames, and a click
-- opens Flow Dungeon Quests or Flow Dungeon Map (no menu, no protected call).
--
-- Leaving: inside, the game says nothing of where you stand (the diagnostics'
-- "said where you were in 0 of 18021 look(s)"), so heading for the way out can't
-- be told. When you come out alive with a quest of the dungeon not done, Flow says
-- so once: "Blueleaf Tubers isn't done: 3/6 Blueleaf Tuber". (26.52.120: while you're still inside, DungeonLeft.lua.)
-------------------------------------------------------------------------------

local _, ns = ...
local DT = {}
ns.dungeonTracker = DT

DT.MAX_LOOT = 3   -- drop rows at most
DT.READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
DT.LEFT = "Interface\\RaidFrame\\ReadyCheck-NotReady"   -- (26.52.120) still to do with the last boss dead
DT.BOSS = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
DT.REBUILD = 30   -- seconds before the boss list is read again (sooner after a kill, never in a fight unless there's none)

function DT.On() return not (ns.db and ns.db.tracker and ns.db.tracker.dungeonGroup == false) end

local plain = ns.dungeons.Plain
DT.Plain = plain

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: is a quest of your log done in this dungeon? q: an entry of ns.quests.Log; name: the dungeon's;
-- dungeonOf(id) -> the dungeon it's done in, nil (not known), or false (given in one, done outside: D.DoneIn).
-- Flow's data first, else the log's heading.
function DT.Belongs(q, name, dungeonOf)
    local want = plain(name)
    if want == "" or type(q) ~= "table" then return false end
    local d = dungeonOf and q.id and dungeonOf(q.id)
    if d == false then return false end
    if d and plain(d) == want then return true end
    return q.header ~= nil and plain(q.header) == want
end

-- Pure: an objective's words the way a count reads best: "Blueleaf Tuber: 3/6" -> "3/6 Blueleaf Tuber".
function DT.Short(text)
    if type(text) ~= "string" then return "?" end
    local what, count = text:match("^(.-):%s*(%d+%s*/%s*%d+)%s*$")
    if what and what ~= "" then return count:gsub("%s", "") .. " " .. what end
    return text
end

-- Pure: what's left of a quest, its objectives not done, in short words. -> list
-- (26.52.120: only what's done in the wing you're in, when the log was read for it: DungeonLeft.lua DL.Adjust. A thing
-- that lies there says so: "pick up Beginnings of the Undead Threat (0/1)".)
function DT.Left(q)
    local out = {}
    for _, o in ipairs(q and q.objectives or {}) do
        if not o.finished and not o.elsewhere then out[#out + 1] = ns.dungeonLeft.Words(o) end
    end
    return out
end

-- Pure: a quest's state: "failed", "done" (finished: hand it in), "todo", or "else" (the rest of it is in another wing).
function DT.State(q)
    if q.failed then return "failed" end
    if q.complete then return "done" end
    if #(q.objectives or {}) > 0 and #DT.Left(q) == 0 then return ns.dungeonLeft.Rest(q) and "else" or "done" end
    return "todo"
end

-- Pure: a quest's row. name: the dungeon's; over: the wing's last boss is dead, so what's left stands out (26.52.120).
function DT.QuestRow(q, name, over)
    local state = DT.State(q)
    local title = tostring(q.title or ("quest " .. tostring(q.id)))
    local tip = { title .. (q.level and string.format(" (level %d)", q.level) or "") }
    for _, o in ipairs(q.objectives or {}) do
        tip[#tip + 1] = (o.finished and string.format("|T%s:12:12|t |cff66ff66", DT.READY) or "|cffffffff- ")
            .. DT.Short(o.text) .. "|r" .. (o.had and ("  |cff888888(" .. ns.questHeld.WORDS[o.had] .. ")|r") or "") .. (o.elsewhere and not o.finished and ("  |cff888888(in " .. o.elsewhere .. ")|r") or "")
        if o.where and not o.finished then tip[#tip + 1] = "    " .. o.where end
    end
    local text
    if state == "failed" then
        text = string.format("|cffff6060%s: failed|r", title)
        tip[#tip + 1] = "Failed: abandon it in your quest log and take it again."
    elseif state == "done" then
        text = string.format("|T%s:12:12|t |cff66ff66%s: done%s|r", DT.READY, title, q.had and (", " .. ns.questHeld.WORDS[q.had]) or "")
        tip[#tip + 1] = q.had and ns.questHeld.Line(q.had)
            or "Done: hand it in (the route takes you there once you're out)."
    elseif state == "else" then
        text = string.format("|cff888888%s: the rest is in %s|r", title, ns.dungeonLeft.Rest(q))
        tip[#tip + 1] = "Nothing left for it here: the rest is in " .. ns.dungeonLeft.Rest(q) .. "."
    else
        text = string.format("|cffffd200%s|r  %s", title, table.concat(DT.Left(q), ", "))
        if over then
            local hex = ns.theme.arrow.hex or "ff9040"
            text = string.format("|T%s:12:12|t |cff%sStill here: %s|r  %s", DT.LEFT, hex, title, table.concat(DT.Left(q), ", "))
        end
        tip[#tip + 1] = "Done in " .. tostring(name) .. ": finish it before you leave."
        tip[#tip + 1] = "Shift-click: Flow Dungeon Map on this quest (its marks and its boss lit)."
    end
    return { kind = "quest", text = text, tip = tip, quest = q.id, key = q.id and (q.id .. ":1") or nil, state = state, open = "quests" }
end

-- Pure: is a boss of the list beaten this run? entry: DB.Build's boss; killed: { [npc] = true };
-- killedNames: { [plain name] = true } (the game's own encounter ends, DungeonVisit.lua).
function DT.Beaten(entry, killed, killedNames)
    for _, npc in ipairs(entry and entry.boss and entry.boss.npcs or {}) do
        if killed and killed[npc] then return true end
    end
    return killedNames ~= nil and entry ~= nil and entry.name ~= nil and killedNames[plain(entry.name)] == true
end

-- Pure: the bosses still ahead, in the list's order (the order you beat them, once learned), and how many in all.
function DT.Ahead(built, killed, killedNames)
    local out, all = {}, 0
    for _, b in ipairs(built and built.bosses or {}) do
        all = all + 1
        if not DT.Beaten(b, killed, killedNames) then out[#out + 1] = b end
    end
    return out, all
end

-- (26.52.120) Pure: the boss list of one wing. "Next boss: Interrogator Vishas, 8 of 12" stood there in the Library: he's in
-- the Graveyard, and the 12 were all four wings'. A wing none of the list is filed under: the whole list.
function DT.OfWing(built, wing)
    if not (built and wing) then return built end
    local out = {}
    for _, b in ipairs(built.bosses or {}) do if b.wing == wing then out[#out + 1] = b end end
    return #out > 0 and { bosses = out } or built
end

-- Pure: the drops of the bosses ahead worth a look: an upgrade for the spec judged, or a quest of your log's.
-- -> { { row, boss = entry } }, at most max, the next boss's first.
function DT.Loot(ahead, max)
    local out = {}
    for _, b in ipairs(ahead or {}) do
        for _, r in ipairs(b.rows or {}) do
            if #out >= (max or DT.MAX_LOOT) then return out end
            if r.gain or (r.quest and r.inLog) then out[#out + 1] = { row = r, boss = b } end
        end
    end
    return out
end

-- Pure: the group's rows. name: the dungeon; log: ns.quests.Log's list; opts (all optional): dungeonOf(id),
-- built (DB.Build), killed, killedNames, role (the spec drops are judged for), max (rows at most),
-- rowText(r, role) (a drop's words), over (the wing's last boss is dead), wing (only its bosses).
-- -> rows, title words ("in Razorfen Kraul, 2 to do")
-- Each row: { kind = "head"|"quest"|"more"|"boss"|"loot", text, tip = { lines }, key, quest, open = "quests"|"map" }.
function DT.Rows(name, log, opts)
    opts = opts or {}
    local max = opts.max or 10
    local quests, todo = {}, 0
    for _, q in ipairs(log or {}) do
        if DT.Belongs(q, name, opts.dungeonOf) then quests[#quests + 1] = DT.QuestRow(q, name, opts.over) end
    end
    -- What's left to do first, then what's done (it ticks off to the bottom), each in your log's order.
    local ordered = {}
    for _, r in ipairs(quests) do if r.state ~= "done" and r.state ~= "else" then ordered[#ordered + 1] = r; todo = todo + 1 end end
    for _, r in ipairs(quests) do if r.state == "else" then ordered[#ordered + 1] = r end end
    for _, r in ipairs(quests) do if r.state == "done" then ordered[#ordered + 1] = r end end
    local ahead, all = DT.Ahead(DT.OfWing(opts.built, opts.wing), opts.killed, opts.killedNames)
    local loot = DT.Loot(ahead, DT.MAX_LOOT)
    local bossRows = all > 0 and 1 or 0
    -- Room: the head, the boss line, at least one drop when there is one; the quests take the rest.
    local room = max - 1 - bossRows - math.min(#loot, 1)
    local headTip = { tostring(name),
        #ordered == 0 and "None of your quests is done in here." or string.format("Your quests done in here: %d, %d still to do.", #ordered, todo),
        "Click: Flow Dungeon Quests (every quest of this dungeon). Map, or Shift-click: Flow Dungeon Map, on your next quest here.",
        "Works in a fight." }
    local head = string.format("|cffffd200%s|r", tostring(name))
    if todo > 0 then head = head .. string.format("  |cffff9040%d to do|r", todo)
    elseif #ordered > 0 then head = head .. "  |cff66ff66quests done|r" end
    local rows = { { kind = "head", text = head, tip = headTip, open = "quests" } }
    if #ordered == 0 then
        rows[#rows + 1] = { kind = "more", text = "|cff888888No quest of yours for this dungeon.|r",
            tip = { "No quest in your log is done here.", "Click: Flow Dungeon Quests, to see what this dungeon has." }, open = "quests" }
        room = room - 1
    end
    for i, r in ipairs(ordered) do
        if i > room or (i == room and #ordered > room) then
            local rest = #ordered - i + 1
            rows[#rows + 1] = { kind = "more", text = string.format("|cff888888and %d more quest%s|r", rest, rest == 1 and "" or "s"),
                tip = { "More of your quests are done here.", "Click: Flow Dungeon Quests lists them all." }, open = "quests" }
            break
        end
        rows[#rows + 1] = r
    end
    if all > 0 then
        local nxt = ahead[1]
        if nxt then
            local tip = { "Next boss: " .. tostring(nxt.name) }
            if nxt.note then tip[#tip + 1] = nxt.note end
            tip[#tip + 1] = string.format("%d of %d beaten this run.", all - #ahead, all)
            if not nxt.place then tip[#tip + 1] = "In the loot list's order: Flow learns the order you beat them in as you go." end
            tip[#tip + 1] = "Click: Flow Dungeon Map (every boss, its note and drops). Works in a fight."
            rows[#rows + 1] = { kind = "boss", open = "map", tip = tip,
                text = string.format("|T%s:12:12|t |cffff8040Next boss:|r %s  |cff888888%d of %d|r", DT.BOSS, tostring(nxt.name), all - #ahead + 1, all) }
        else
            rows[#rows + 1] = { kind = "boss", open = "map", text = string.format("|cff66ff66All %d bosses beaten|r", all),
                tip = { "Every boss of the list is beaten this run.", "Click: Flow Dungeon Map." } }
        end
    end
    for _, l in ipairs(loot) do
        if #rows >= max then break end
        local r = l.row
        local words = opts.rowText and opts.rowText(r, opts.role) or tostring(r.name or "?")
        local tip = { tostring(r.name or "a drop"), "From " .. tostring(l.boss.name) .. (l.boss == ahead[1] and " (the next boss)" or "") }
        for _, t in ipairs(opts.tipLines and opts.tipLines(r) or {}) do tip[#tip + 1] = t end
        tip[#tip + 1] = "Click: Flow Dungeon Map."
        rows[#rows + 1] = { kind = "loot", open = "map", tip = tip, text = "   " .. words .. "  |cff888888" .. tostring(l.boss.name) .. "|r" }
    end
    local title = "in " .. tostring(name) .. (todo > 0 and string.format(", %d to do", todo) or "")
    return rows, title
end

-- Pure: what to say when you leave a dungeon with its quests not done. -> lines ("X isn't done: 3/6 Y")
function DT.LeftLines(name, log, dungeonOf)
    local out = {}
    for _, q in ipairs(log or {}) do
        if DT.Belongs(q, name, dungeonOf) and DT.State(q) == "todo" then
            out[#out + 1] = string.format("%s isn't done: %s", tostring(q.title or q.id), table.concat(DT.Left(q), ", "))
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

-- The dungeon you're in (Flow Dungeon Map's reading: a party or raid instance), or nil.
function DT.Inside()
    local DM = ns.dungeonMap
    if not (DM and DM.Inside) then return nil end
    local ok, name = pcall(DM.Inside)
    return ok and name or nil
end

-- This run's beaten bosses: by creature (DungeonBosses.lua) and by the game's encounter names (DungeonVisit.lua).
function DT.Killed(name)
    local killed, names = {}, {}
    local DB = ns.dungeonBosses
    local cur = ns.db and ns.db.bossRun and ns.db.bossRun.cur
    if DB and DB.RunFor and type(cur) == "table" then
        local run, new = DB.RunFor(cur, name, time())
        if not new then for _, npc in ipairs(run.kills or {}) do killed[npc] = true end end
    end
    local v = ns.db and ns.db.dungeonVisits and ns.db.dungeonVisits.cur
    if type(v) == "table" and plain(v.name) == plain(name) then
        for _, k in ipairs(v.kills or {}) do names[plain(k)] = true end
    end
    return killed, names
end

-- The boss list, read again now and then: not every refresh (it reads each drop and compares it with your gear).
local cache = {}
function DT.Built(name, killedCount)
    local DB = ns.dungeonBosses
    if not (DB and DB.Build) then return nil end
    local now = GetTime()
    local fresh = cache.name == name and cache.at and (now - cache.at) < DT.REBUILD and cache.kills == killedCount
        and not ((cache.loading or 0) > 0 and now - cache.at > 3)
    if fresh or (cache.name == name and cache.built and ns.InFight and ns.InFight()) then return cache.built end
    local ok, built = pcall(DB.Build, name)
    if not ok then ns:Log("dungeon", "tracker: boss list failed: " .. tostring(built)) built = nil end
    cache = { name = name, at = now, kills = killedCount, built = built, loading = built and built.loading or 0 }
    return built
end

-- This visit's own kills (26.52.120), else the run's. -> killed, their names, how many, the visit (DungeonLeft.lua) or nil
local function killsNow(name)
    local visit = ns.dungeonLeft.VisitFor(name)
    local killed, names
    if visit then killed, names = ns.dungeonLeft.KillsOf(visit) else killed, names = DT.Killed(name) end
    local n = 0
    for _ in pairs(killed) do n = n + 1 end
    for _ in pairs(names) do n = n + 1 end
    return killed, names, n, visit
end
-- (26.53.33) The bosses still ahead where you are, and how many in all: the group's own list, for the arrow's panel.
function DT.BossesAhead(name)
    local killed, names, n, visit = killsNow(name)
    return DT.Ahead(DT.OfWing(DT.Built(name, n), visit and visit.wing), killed, names)
end

-- The group's rows now, or nil (not in a dungeon, or the group is turned off).
function DT.Collect(max)
    if not DT.On() then return nil end
    local name = DT.Inside()
    if not name then return nil end
    local okL, log = pcall(ns.quests and ns.quests.Log or function() return {} end)
    if not okL then ns:Log("dungeon", "tracker: quest log: " .. tostring(log)) log = {} end
    -- (26.52.120) Your log read for the wing you're in (DungeonLeft.lua).
    log = ns.dungeonLeft.Log(name, log)
    local killed, names, n, visit = killsNow(name)
    local DB, F = ns.dungeonBosses, ns.bossFight
    local role = DB and DB.ViewRole and DB.ViewRole() or "dps"
    local rows, title = DT.Rows(name, log, {
        dungeonOf = ns.dungeons and ns.dungeons.DoneIn,   -- (26.52.74: not one given in here and done outside)
        built = DT.Built(name, n), killed = killed, killedNames = names, role = role, max = max,
        over = visit and visit.over ~= nil, wing = visit and visit.wing,
        rowText = F and F.RowText,
        tipLines = DB and DB.TipLines and function(r) return DB.TipLines(r, DB.TipName and DB.TipName() or nil) end,   -- (0.35.962: several specs ticked: each named)
    })
    for _, r in ipairs(rows) do
        r.dungeon = name; r.click = DT.Click
        -- (0.35.928) The dungeon's line carries the map button (DungeonFocus.lua): one click, in a fight too.
        if r.kind == "head" and ns.dungeonFocus then r.button = ns.dungeonFocus.ROW_BUTTON end
    end
    return rows, title
end

-- Flow Dungeon Quests on this dungeon. (Its list matches on part of the name: "The" left off.)
function DT.OpenQuests(name)
    local DW = ns.dungeonWindow
    if not (DW and DW.Show) then return false end
    local want = tostring(name or ""):gsub("^[Tt]he ", "")
    local ok, err = pcall(DW.Show, DW, want)
    if not ok then ns:Log("dungeon", "tracker: Flow Dungeon Quests: " .. tostring(err)) end
    return ok
end
-- Flow Dungeon Map on this dungeon, on a quest of it (quest: its id) or your next (0.35.928, DungeonFocus.lua).
function DT.OpenMap(name, quest)
    if ns.dungeonFocus then return ns.dungeonFocus.Show(name, quest) end
    local DM = ns.dungeonMap
    if not (DM and DM.Show) then return false end
    local ok, err = pcall(DM.Show, DM, name)
    if not ok then ns:Log("dungeon", "tracker: Flow Dungeon Map: " .. tostring(err)) end
    return ok
end

-- A click on one of the group's rows (the Flow Tracker calls it). Shift: Flow Dungeon Map whatever the row.
function DT.Click(row, _, shift)
    if shift == nil then shift = IsShiftKeyDown and IsShiftKeyDown() and true or false end
    if row.open == "map" or shift then return DT.OpenMap(row.dungeon, row.quest) end
    return DT.OpenQuests(row.dungeon)
end

-- (0.35.928) The map button on the Flow Tracker's title bar while you're inside (RouteTracker.lua RT.SetButton).
ns:Register("trackerGroup", "dungeon", { order = 10, rows = function(max) return DT.Collect(max) end,
    button = ns.dungeonFocus and ns.dungeonFocus.BUTTON or nil })

-- Leaving with a quest of the dungeon not done: said once, as you come out alive. (A release after a death
-- isn't leaving: you'll be back.)
DT.wasIn = nil
function DT.Moved(now, ghost, log, dungeonOf)
    if now then DT.wasIn = now return nil end
    local was = DT.wasIn
    if not was or ghost then return nil end
    DT.wasIn = nil
    local lines = DT.LeftLines(was, log, dungeonOf)
    if #lines == 0 then return nil end
    return was, lines
end
local function moved()
    local ghost = UnitIsDeadOrGhost and ns.api and ns.api.Safe and ns.api.Safe(UnitIsDeadOrGhost("player")) == true or false
    local okL, log = pcall(ns.quests and ns.quests.Log or function() return {} end)
    -- (26.52.120) What's left in the wing you were in, not the whole dungeon; and to go back in while that can be done.
    log = ns.dungeonLeft.Log(DT.wasIn, okL and log or {})
    local was, lines = DT.Moved(DT.Inside(), ghost, log, ns.dungeons and ns.dungeons.DoneIn)
    if not was then return end
    local v = ns.dungeonLeft.cur
    if v and v.name ~= was then v = nil end
    ns:Print(string.format("you left %s with %s of its quests not done:", v and ns.dungeonLeft.Place(v) or was, #lines == 1 and "one" or tostring(#lines)))
    for _, l in ipairs(lines) do print("  " .. l) end
    if not (v and v.reset) then
        print("  Go back in while the run is still there." .. (v and ns.dungeonLeft.OnRoute(v.key) and " Your route keeps the way in." or ""))
    end
    if UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, lines[1], 1, 0.82, 0) end
    ns:Log("dungeon", "tracker: left " .. tostring(was) .. " with " .. #lines .. " quest(s) not done")
    DT.lastLeft = { name = was, n = #lines, at = time() }
end
local function soon() if C_Timer and C_Timer.After then ns.perf.Later(2, function() pcall(moved) end) end end
ns:On("PLAYER_ENTERING_WORLD", soon)
ns:On("ZONE_CHANGED_NEW_AREA", soon)
ns:On("PLAYER_UNGHOST", soon)   -- (26.52.120: brought back outside is leaving too)
-- A count that moves shows at once, not at the tracker's next look (every 2 s in a dungeon). The game sends
-- this many times a kill: one refresh for a burst of them.
local queued = false
ns:On("QUEST_LOG_UPDATE", function()
    if not DT.wasIn or queued or not (C_Timer and C_Timer.After) then return end
    queued = true
    ns.perf.Later(0.25, function()
        queued = false
        if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
    end)
end)

-- /flow dungeontracker: what the group would show, for the diagnostics.
function DT.Lines()
    local name = DT.Inside()
    local M = ns.menu
    local out = { string.format("Flow Tracker's dungeon group: %s; %s; menus in a fight: %s (refused %d this session)",
        DT.On() and "on" or "off", name and ("inside " .. name) or "not in a dungeon",
        M and M.InFightOn and M.InFightOn() and "the windows' open" or "wait", M and M.refused or 0) }
    if DT.lastLeft then
        out[#out + 1] = string.format("  last left with quests not done: %s, %d quest(s), %s", tostring(DT.lastLeft.name), DT.lastLeft.n or 0,
            date and date("%d %b %H:%M", DT.lastLeft.at) or tostring(DT.lastLeft.at))
    end
    if name then
        local ok, rows = pcall(DT.Collect, 10)
        for _, r in ipairs(ok and rows or {}) do out[#out + 1] = "  " .. tostring(r.kind) .. ": " .. tostring(r.text) end
        if not ok then out[#out + 1] = "  failed: " .. tostring(rows) end
    end
    return out
end
ns.commands.dungeontracker = function() for _, l in ipairs(DT.Lines()) do print(l) end end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "group", topic = "party", window = "tracker",
        label = "In a dungeon, the Flow Tracker shows its quests and bosses",
        note = "(your quests done there, the next boss, drops for you)",
        tip = "Inside a dungeon the Flow Tracker is one group under the dungeon's name: every quest in your log done there with its "
            .. "objectives (they tick off as you do them), the next boss, and drops of the bosses ahead that are better for you or "
            .. "that a quest of yours needs. Click it for Flow Dungeon Quests, Shift-click or the boss for Flow Dungeon Map: in a fight too. "
            .. "Leaving with one of its quests not done, Flow says so. Off: the Flow Tracker shows your route as anywhere else.",
        get = function() return DT.On() end,
        set = function(on)
            ns.db.tracker = ns.db.tracker or {}
            if on then ns.db.tracker.dungeonGroup = nil else ns.db.tracker.dungeonGroup = false end
            if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
        end,
    })
end

ns:Register("help", "dungeontracker", { order = 41, title = "Flow Tracker in a dungeon", lines = {
    "Inside a dungeon the Flow Tracker lists your quests done there (counts tick off), the next boss and drops for you. "
        .. "Click it for Flow Dungeon Quests, Shift-click or the boss for Flow Dungeon Map, in a fight too. /flow dungeontracker shows what it lists.",
} })
