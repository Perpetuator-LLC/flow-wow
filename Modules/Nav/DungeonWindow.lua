-------------------------------------------------------------------------------
-- Flow - Nav/DungeonWindow.lua
-- Flow Dungeon Quests: every dungeon on the left, and on the right
-- every quest Flow knows for the one you pick, grouped by what it is for
-- you — in your log, to pick up before you go, starts inside, later, not
-- for you. "Waypoint to its entrance" does that; a tick puts the run on
-- your route (26.53.7, below).
--
-- The shape is Z-Flow's Dungeon Quests window (the owner's other add-on),
-- on Flow's own data: the states are Dungeons.lua's (D.State), the groups
-- are Z-Flow's five (DungeonStates.lua there), the giver, the chain place
-- and the next step are Flow's own words (DungeonQuests.lua, D.QuestInfo).
-- The key badge stays as it is; this is the standing place it never had.
--
-- It opens only when asked: the Dungeons section of the arrow's menu, the
-- Quests tab of Flow Dungeon Map, or /flow dungeonwindow. Nothing opens itself,
-- and only the ticks and the custom route button change your route.
--
-- (0.35.933) "Blackfathom Deeps: 7 of 8 done ... I'm looking at it: how do I
-- view the dungeon? ... pick dungeons to fold into my journey" (the player,
-- of Questie's My Journey; phase 1 of the Flow Journey proposal).
-- Each dungeon on the left has its whole count ("2 of 4 quests done · 1 in log
-- · 2 to get": DW.WholeCounts, its quests for you). The picked one says its
-- whole count on the top line and this trip's run on a line of its own
-- (DW.RunText, D.Counts). The counts are read a few ms a frame (DW.CatchUp, 26.53.220),
-- never in a fight, each row filled as its own is there, and counted again when the runs were worked out again (D.gen).
--
-- (26.53.7) "Up at the top left of that, we might want 2 different check marks to like show only my quest or the ones I
-- have selected, and then one to show all that are my level ... if those 2 filters are off, then we show everything. I
-- don't want another filter or selector, just those 2. ... I should be able to check the green box and pick which
-- dungeons I'm doing." Over the list: "My dungeons" and "My level" (DW.Listed). On each row: a box, the same tick and the
-- same switch as the Dungeons menu's (DW.SetRoute through D:SetRunMode); the rest of the row picks the dungeon. For the
-- picked one, at the right: that tick with its words, and the menu's custom route entry as a button (D.CustomItem).
-- Until then it had the menu's three choices (Off my route, With my questing, Clear custom route and add this dungeon).
--
-- (26.52.74) Part of Flow Dungeon Map now, one window: the dungeons at its left, the quests at its right, the picked
-- dungeon's picture between them. From 0.35.851 it was a window of its own beside the map ("they share no rows"), each
-- with a button that opened the other, and to see one dungeon you picked it twice: "There's the quest part, there's the
-- map part, and it'd be nice if these things were kind of integrated." DW.Attach puts both parts in the map's window;
-- picking a dungeon goes through DM:Open, which calls DW.Follow, so the picture, the bosses and the quests never differ.
-------------------------------------------------------------------------------

local _, ns = ...
local DW = {}
ns.dungeonWindow = DW

-------------------------------------------------------------------------------
-- Pure parts (tested in Tests.lua)
-------------------------------------------------------------------------------

-- The five groups, in the order they stand in the window. "Not for you"
-- starts folded: it's the longest list and the one you can do least about.
DW.GROUPS = {
    { id = "log", title = "In your log" },
    { id = "pickup", title = "Pick up before you go" },
    { id = "inside", title = "Inside" },
    { id = "unknown", title = "Flow doesn't know who gives it" },
    { id = "later", title = "Later" },
    { id = "notforyou", title = "Not for you", folded = true },
}
-- Which group a quest kind (DungeonQuests.lua's DQ.Kind) stands in. Done
-- quests are in no group: they're counted in the summary, not listed.
DW.GROUP_OF_KIND = {
    complete = "log", on = "log",
    get = "pickup", chain = "pickup",
    inside = "inside",
    unknown = "unknown",
    later = "later",
    cant = "notforyou",
}
-- What you do next with a quest of each state, said in its hover.
DW.NEXT = {
    ready = "Do it on this run.",
    pickup = "Pick it up before you go in.",
    unlock = "Do the quests named first, then pick this one up.",
    inside = "You pick it up inside, during the run.",
    unknown = "Flow doesn't know who gives it.",
    followup = "It opens during the run; pick it up there.",
    nextrun = "Come back for it on a later run.",
    toolong = "Its lead-in is long; leave it for a later run.",
}

-- The rows of the window, grouped: { { id, title, folded, rows } } in
-- DW.GROUPS order, each group's rows by level, then name; those of the wing
-- shown (row.here) before the others (26.52.74).
function DW.GroupRows(rows)
    local groups, at = {}, {}
    for i, g in ipairs(DW.GROUPS) do
        groups[i] = { id = g.id, title = g.title, folded = g.folded == true, rows = {} }
        at[g.id] = groups[i]
    end
    for _, r in ipairs(rows or {}) do
        local gid = DW.GROUP_OF_KIND[r.kind]
        local g = gid and at[gid] or nil
        if g then g.rows[#g.rows + 1] = r end
    end
    for _, g in ipairs(groups) do
        table.sort(g.rows, function(a, b)
            if (a.here or false) ~= (b.here or false) then return a.here == true end
            local la, lb = a.level or 0, b.level or 0
            if la ~= lb then return la < lb end
            return tostring(a.name) < tostring(b.name)
        end)
    end
    return groups
end

-- The note on a quest's row: what comes first for one that opens after
-- other quests, else the state's own words (D.State's info: "from level
-- 25", "a long lead-in (4 quests)", why it isn't for you...).
function DW.NoteOf(e)
    if type(e) ~= "table" then return nil end
    if e.state == "unlock" and type(e.info) == "table" then
        local names = {}
        for _, st in ipairs(e.info) do
            if not st.inLog then names[#names + 1] = tostring(st.name or ("quest " .. tostring(st.id))) end
        end
        if #names > 0 then return "First: " .. table.concat(names, ", ") end
        return nil
    end
    if type(e.info) == "string" then return e.info end
    return nil
end

-- A row's second line, its parts joined: the wing, its place in its chain,
-- its note, and who gives it (or that an item starts it).
function DW.SubLine(p)
    if type(p) ~= "table" then return nil end
    local bits = {}
    if p.wing then bits[#bits + 1] = p.here and ("|cffffd200" .. p.wing .. "|r") or p.wing end
    -- (26.52.74: given in here, done outside: that first, or you'd look for it in here.)
    if p.elsewhere then bits[#bits + 1] = "done outside: " .. p.elsewhere end
    if p.chain then bits[#bits + 1] = p.chain end
    if p.note then bits[#bits + 1] = p.note end
    if p.giver then
        local g = p.giver
        if p.zone then g = g .. ", " .. p.zone end
        bits[#bits + 1] = g
    elseif p.item then
        bits[#bits + 1] = "starts from an item dropped inside"
    end
    if #bits == 0 then return nil end
    return table.concat(bits, " \194\183 ")
end

-- A dungeon's quest levels as the list says them: "13-22", "15", or nil.
function DW.RangeText(d)
    if type(d) ~= "table" then return nil end
    local lo, hi = d.minQ, d.maxQ
    if d.lo then lo, hi = d.lo, d.hi end   -- (0.35.957) the dungeon's levels as the game has them (D:Catalog)
    if not lo then return nil end
    if not hi or hi == lo then return tostring(lo) end
    return lo .. "-" .. hi
end

-- The left list, filtered by what's typed: a part of the name, any case.
function DW.FilterCatalog(catalog, text)
    local want = ""
    if type(text) == "string" then want = text:lower():gsub("^%s+", ""):gsub("%s+$", "") end
    local out = {}
    for _, d in ipairs(catalog or {}) do
        if want == "" or tostring(d.name):lower():find(want, 1, true) then out[#out + 1] = d end
    end
    return out
end

-- (0.35.933) The whole dungeon at a glance: "Blackfathom Deeps: 7 of 8 done" (the player, of Questie's My Journey).
-- Of its quests for you (not those for another class, race or faction, or that a quest you did ruled out): how
-- many you've done, how many are in your log, how many you could get for a run at your level (to pick up, after
-- a short lead-in, or inside). The whole dungeon, not this trip: this run's counts are DW.RunText's.
-- Pure: list is D:QuestList's, fin { [id] = true } your log's finished quests. (26.53.236: counted by D.Counts, as a run is.)
DW.LIST_OF_KIND = { on = "ready", complete = "ready", get = "pickups", chain = "unlocks", inside = "inside", unknown = "unknown" }
function DW.WholeCounts(list, fin, level)
    local DQ, D = ns.dungeonQuests, ns.dungeons
    local run, cant = { done = 0, next = 0 }, 0
    for _, e in ipairs(list or {}) do
        local kind = DQ.Kind(e, fin and fin[e.id], level, D.LEVEL_ABOVE)
        local into = DW.LIST_OF_KIND[kind]
        if into then
            run[into] = run[into] or {}
            table.insert(run[into], kind == "chain" and { id = e.id } or e.id)
        elseif kind == "cant" then cant = cant + 1
        elseif kind == "done" then run.done = run.done + 1
        else run.next = run.next + 1 end
    end
    local c = D.Counts(run)
    return { done = c.done, forYou = c.total, log = c.on, get = c.missing + c.inside, unknown = c.unknown, cant = cant }
end

-- Pure: "2 of 4 quests done", "all 5 quests done", or that none is for you.
-- (26.53.7) "It says it had 5 of 5 done, so I don't know what that means.": the words say what is counted.
function DW.WholeText(c)
    if type(c) ~= "table" then return "no quests for you" end
    local n, done = c.forYou or 0, c.done or 0
    if n == 0 then return c.cant == 0 and "no quests known" or "no quests for you" end
    if done >= n then return n == 1 and "its 1 quest done" or n == 2 and "both quests done" or string.format("all %d quests done", n) end
    return string.format("%d of %d quest%s done", done, n, n == 1 and "" or "s")
end

-- Pure: a dungeon's second line on the left: "2 of 4 quests done · 1 in log · 2 to get". -> it, and a shorter one for
-- where that's too long: "12 of 14 quests done · 2 to do" (its tooltip has them apart).
function DW.LeftLine(c)
    if type(c) ~= "table" then return "", "" end
    local text, dot = DW.WholeText(c), " \194\183 "
    local log, get = c.log or 0, c.get or 0
    local short = text .. (log + get > 0 and (dot .. "|cff66dd66" .. (log + get) .. " to do|r") or "")
    if log > 0 then text = text .. dot .. "|cffffd200" .. log .. " in log|r" end
    if get > 0 then text = text .. dot .. "|cff66dd66" .. get .. " to get|r" end
    return text, short
end

-- (26.53.7) Pure: the list at the left. o: { mine, level (the two filters), on ({ [dungeon key] = true }: ticked for your
-- route), near (the same: at your level; nil: not worked out yet), kept (rows unticked here just now, which stay under
-- "My dungeons" so a slip can be put right), text (the search) }. Neither filter: every dungeon. Both: what passes one or
-- the other. A search looks among those shown; when nothing there has it, among all of them, and a line says so.
-- (26.53.9) With both filters, yours first and then the others at your level, a heading over each: "I'm not sure if there's
-- a way to make it clear on which is showing which."
-- -> the dungeons, the line over them (nil: none), whether they came from outside the filters, { [row] = heading over it }
DW.HEAD_MINE, DW.HEAD_LEVEL = "My dungeons", "At my level"
function DW.Listed(catalog, o)
    local shown, rest, near = {}, {}, o.near or {}
    local both = o.mine and o.level
    for _, d in ipairs(catalog or {}) do
        local mine = o.mine and ((o.on or {})[d.key] or (o.kept or {})[d.key])
        if not (o.mine or o.level) or mine then shown[#shown + 1] = d
        elseif o.level and near[d.key] then table.insert(both and rest or shown, d) end
    end
    local typed = type(o.text) == "string" and o.text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    local out = DW.FilterCatalog(shown, typed)
    local heads = {}
    if both then
        if #out > 0 then heads[1] = DW.HEAD_MINE end
        local others = DW.FilterCatalog(rest, typed)
        if #others > 0 then heads[#out + 1] = DW.HEAD_LEVEL end
        for _, d in ipairs(others) do out[#out + 1] = d end
    end
    if #out > 0 or not catalog then return out, nil, false, heads end
    if typed ~= "" then
        out = (o.mine or o.level) and DW.FilterCatalog(catalog, typed) or {}
        if #out > 0 then return out, "Not among those you show. From every dungeon:", true end
        return out, string.format("No dungeon's name has \"%s\" in it.", typed)
    end
    if o.level and not o.near then return out, "Flow hasn't worked out which are at your level yet. Untick \"My level\" to see them all." end
    if o.mine and o.level then return out, "No dungeon is on your route and none is at your level. Untick both to see them all." end
    if o.mine then return out, "No dungeon is on your route. Untick \"My dungeons\" to see them all, and tick the box of one you want." end
    if o.level then return out, "No dungeon at your level, or you've done all your quests in those. Untick \"My level\" to see them all." end
    return out, "No dungeons yet."
end

-- (26.53.9) Pure: how far a dungeon's levels are from yours: "5 levels below you", in the game's colour for it
-- (QuestLevels.lua); nil when they're about yours (within 2, where the game says full XP). "I want to see the ones that I
-- have selected that are too low or maybe too high ... do I really want to be on this anymore?"
function DW.LevelWords(d, level)
    local lo, hi = d.lo or d.minQ, d.lo and d.hi or d.maxQ
    if not (lo and level) then return nil end
    hi = hi or lo
    local near = hi < level and hi or lo > level and lo or level
    local n = math.abs(near - level)
    if n <= 2 then return nil end
    return string.format("|cff%s%d levels %s you|r", ns.questLevels.TIERS[ns.questLevels.Tier(near, level)].hex, n, near < level and "below" or "above")
end
-- Pure: a row's third line (nil: none, and the row is as short as it was). on: it's on your route, so it says too when
-- nothing is left to do there. c: DW.WholeCounts (nil: not counted yet); after: it waits its turn ("after Gnomeregan",
-- LeanLog.lua). -> it, and a shorter one
function DW.FitLine(words, on, c, after)
    local left
    if on and c and c.forYou > 0 and c.log + c.get + (c.unknown or 0) == 0 then left = c.done >= c.forYou and "nothing left to do" or "nothing to do there now" end
    local short = left and (c.done >= c.forYou and "done" or "later")
    if on and not left and after then left, short = after, after end
    if not (words or left) then return nil end
    local dot = words and left and " \194\183 " or ""
    return (words or "") .. dot .. (left or ""), (words or "") .. dot .. (short or "")
end
-- "after <run>" when every run of yours in a dungeon waits its turn, or nil. on: its runs on your route.
function DW.AfterText(on)
    local after
    for _, r in ipairs(on or {}) do
        local a = ns.leanLog.After(r.key)
        if not a then return nil end
        after = after or a
    end
    return after
end

-- Pure: why a dungeon's box can't be ticked: d: a row of the list (D:Catalog); level: yours; above: how far above you one
-- may start (D.LEVEL_ABOVE).
function DW.WhyNoRun(d, level, above)
    if (d.quests or 0) == 0 then return "Flow knows no quest in there, so there's nothing for it to plan." end
    if d.lo and level and d.lo > level + above then
        return string.format("It starts at level %d. Flow plans it once you're level %d.", d.lo, d.lo - above)
    end
    return "There's nothing Flow can plan there for you now."
end

-- What's to fetch before you go in, for the dungeon's runs on your route: short lines (DungeonFirst.lua).
function DW.FetchLines(key, all)
    local D, fetch, seen = ns.dungeons, {}, {}
    for _, run in ipairs(D:RunsOf(key)) do
        for _, f in ipairs(D:IsPrepared(run.key) and D.ToFetch(run) or {}) do
            if not seen[f.id] then seen[f.id] = true; fetch[#fetch + 1] = f end
        end
    end
    return ns.dungeonFirst.FetchLines(fetch, all)
end

-- The line over the quests: the dungeon, its quest levels, and the whole
-- dungeon's count (c: DW.WholeCounts).
function DW.SummaryText(name, levels, c)
    local head = tostring(name or "Dungeon")
    if levels then head = head .. " \226\128\148 quests level " .. levels end
    return head .. ": " .. DW.WholeText(c)
end

-- (0.35.933) Pure: this trip's runs of the dungeon (D:Run tables, a wing each), on a line of their own so "2 of 4
-- quests done" and "1 to pick up" never read as one count: "This run: 1 in your log, 1 to pick up · about 1.4x your
-- questing XP an hour". The counts are D.Counts', the worth the best run's.
function DW.RunText(runs)
    local D = ns.dungeons
    local on, missing, inside, unknown, before, n, best = 0, 0, 0, 0, 0, 0, nil
    for _, r in ipairs(runs or {}) do
        local c = D.Counts(r)
        on, missing, inside, n = on + c.on, missing + c.missing, inside + c.inside, n + 1
        before, unknown = before + c.before, unknown + c.unknown
        local ratio = r.worth and r.worth.ratio
        if ratio and (not best or ratio > best) then best = ratio end
    end
    if n == 0 then return "This run: none at your level now." end
    local parts = {}
    if on > 0 then parts[#parts + 1] = on .. " in your log" end
    if missing > 0 then parts[#parts + 1] = missing .. " to pick up" .. (before > 0 and (" (" .. D.BeforeText(before) .. ")") or "") end
    if inside > 0 then parts[#parts + 1] = inside .. (inside == 1 and " starts" or " start") .. " inside" end
    if unknown > 0 then parts[#parts + 1] = unknown .. " with a giver Flow doesn't know" end
    local text = (n > 1 and ("This run (" .. n .. " wings): ") or "This run: ")
        .. (#parts > 0 and table.concat(parts, ", ") or "nothing left to do")
    if best then text = text .. string.format(" \194\183 about %.1fx your questing XP an hour", best) end
    return text
end

-------------------------------------------------------------------------------
-- This visit and your runs here (the idea is pull request 70's, from Z-Flow's
-- DungeonTracker): under the tick and the custom route button, the bosses beaten this visit, your
-- last run here and what your runs here take. The visit and the last run are
-- DungeonVisit.lua's (one record of a visit, one watcher of the bosses: V.For);
-- the average is Dungeons.lua's (nav.dungeonTimes, which a run's worth is
-- worked out from). A dungeon you've never run has no lines at all.
-------------------------------------------------------------------------------

-- Pure: the lines, one under the other ("" with nothing to say). kills: the bosses
-- beaten this visit, in order (nil when you aren't in this dungeon); last: the last
-- run here { secs, kills, at }; rec: nav.dungeonTimes' { avg (minutes), n }; now: the
-- time, for "3 days ago".
function DW.VisitText(kills, last, rec, now)
    local V = ns.dungeonVisit
    if not V then return "" end
    local lines = {}
    lines[#lines + 1] = V.KillLine(kills)
    lines[#lines + 1] = V.LastLine(last, now)
    local avg = type(rec) == "table" and tonumber(rec.avg) or nil
    if avg and avg > 0 then
        local n = tonumber(rec.n) or 1
        lines[#lines + 1] = string.format("Your runs here: about %s (%s)", V.TimeText(avg * 60), n == 1 and "1 run" or (n .. " runs"))
    end
    return table.concat(lines, "\n")
end

-- The lines for a dungeon: its key (nav.dungeonTimes) and its name (the visits go by name).
function DW.VisitTextFor(key, name)
    local V = ns.dungeonVisit
    local nav = ns.db and ns.db.nav or {}
    local kills, last
    if V and V.For then kills, last = V.For(name) end
    return DW.VisitText(kills, last, nav.dungeonTimes and nav.dungeonTimes[key], time())
end

-- Shows the lines, and the quests start under them (with none: where they always were).
DW.QUESTS_Y = 100
local function showVisit(f, text)
    f.visit:SetText(text or "")
    local h = 0
    if text and text ~= "" then h = math.ceil((f.visit:GetStringHeight() or 0) + 4) end
    f.questScroll:SetPoint("TOPLEFT", DW.RIGHT_X, -(DW.QUESTS_Y + h))
end

-------------------------------------------------------------------------------
-- The rows, from a dungeon's quest list (D:QuestList)
-------------------------------------------------------------------------------

-- { { id, name, level, state, kind, icon, sub, lines, details, first } }: everything a row shows, and what a click on it
-- opens Flow Quest Line with (26.53.9; it set your waypoint on the giver, which that window's button does now). Done
-- quests aren't rows (see above).
DW.CLICK_LINE = "|cff66dd66Click: its quest line: who gives each part, what to do now and the way there.|r"
-- wing (26.53.220): the one the picture shows: its quests are `here`. breathe: called after each quest (P.Spread's).
function DW.RowsFor(run, wing, breathe)
    local D, DQ = ns.dungeons, ns.dungeonQuests
    if not (D and DQ and run) then return {} end
    local level = UnitLevel("player")
    local fin, had = ns.questHeld.Finished()
    local rows = {}
    for _, e in ipairs(run.list or {}) do
        local kind = DQ.Kind(e, fin[e.id], level, D.LEVEL_ABOVE)
        e.had = had[e.id]
        if kind ~= "done" then
            local who = D.QuestInfo(e.id)
            -- (26.53.9) The quest to do now for it: the first of those it opens after (Flow Quest Line's "Now").
            local first = kind == "chain" and type(e.info) == "table" and e.info[1] and e.info[1].id or nil
            local lines = { tostring(e.name or who.name or ("quest " .. tostring(e.id)))
                .. (e.level and string.format(" (level %d)", e.level) or ""), DQ.WORDS[kind] or "" }
            local asks = D.QuestText and D.QuestText(e.id)
            if asks and asks ~= "" then lines[#lines + 1] = asks end
            local partLines, away, parts = DQ.Parts(e.id)
            for _, l in ipairs(DQ.Next(e, kind, who, D.QuestInfo, level, partLines, away)) do lines[#lines + 1] = l end
            -- (Flow Quest Line has its name and its chain: the rest of these are its details there.)
            local details = {}
            for i = 2, #lines do details[#details + 1] = lines[i] end
            lines[#lines + 1] = DW.CLICK_LINE
            local row = { id = e.id, name = e.name or who.name, level = e.level, state = e.state, kind = kind,
                icon = DQ.ICONS[kind], wing = away and parts.giver and parts.giver.wing or e.wing, elsewhere = away,
                giver = who.giver, zone = who.zone, item = who.item,
                chain = D.ChainOf(e.id), note = DW.NoteOf(e), lines = lines, details = details, first = first }
            for w in tostring(row.wing or ""):gmatch("[^,]+") do if wing and w:match("^%s*(.-)%s*$") == wing then row.here = true end end
            row.sub = DW.SubLine(row)
            rows[#rows + 1] = row
        end
        if breathe then breathe() end
    end
    return rows
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local frame
DW.selected = nil      -- the dungeon key picked on the left
DW.searchText = ""
DW.openGroups = {}     -- folded groups the player has opened, by group id
DW.shownGen = nil      -- what the window last drew, to redraw on a change
-- (0.35.933) The left list is wider for each dungeon's counts, and the right side starts after it.
DW.LEFT_W = 200        -- a dungeon's row on the left
DW.RIGHT_X = 0         -- where the quests start in their part of the window
DW.LEFT_ROW_H = 32     -- name and levels, then the counts
DW.FIT_H = 13          -- a third line, where a dungeon isn't about your level or has nothing left (26.53.9)
DW.HEAD_H = 20         -- "My dungeons", "At my level"
DW.PERF = "Flow Dungeon Map: its quests"   -- what it reads a few ms a frame, in /flow perf (DW.CatchUp)
DW.LIST_Y = 100        -- where the list starts, under the search box and the two filters
DW.BOX = 18            -- a row's tick box
DW.kept = {}           -- [dungeon key] = true: unticked here, and still listed under "My dungeons" for now
DW.counts = {}         -- [dungeon key] = { gen, c }: the left list's counts, as of when the runs were worked out (D.gen)
-- The two filters over the list, this character's (nil: off).
ns:PerCharacter("nav.dungeonListMine")
ns:PerCharacter("nav.dungeonListLevel")
DW.FILTERS = {
    { field = "dungeonListMine", text = "My dungeons", width = 116, tip = { "My dungeons",
        "Only the dungeons on your route: those you ticked, here or in the Dungeons menu.",
        "With \"My level\" ticked too: yours first, then the others at your level. With neither: every dungeon." } },
    { field = "dungeonListLevel", text = "My level", width = 92, tip = { "My level",
        "Only the dungeons at your level: the ones the Dungeons menu of the Flow Tracker and the Flow Router lists. One whose quests you've all done isn't among them.",
        "With \"My dungeons\" ticked too: yours first, then the others at your level. With neither: every dungeon." } },
}

-- The two parts, made in Flow Dungeon Map's window (f, DungeonMap.lua) as it's built: f.left holds the dungeons,
-- f.questPanel the picked one's quests. Their fields are the window's own (f.listRows, f.rows, f.summary...).
function DW.Attach(f)
    frame = f
    local left, right = f.left, f.questPanel
    -- The left: a search box, then the dungeons.
    f.searchLabel = left:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.searchLabel:SetPoint("TOPLEFT", 10, -32)
    f.searchLabel:SetText("Dungeons")
    f.search = ns.ui.TextBox(left, { search = true, width = DW.LEFT_W + 4, onChange = function(_, text)
        DW.searchText = text
        DW:Refresh()
    end })
    f.search:SetPoint("TOPLEFT", 14, -50)
    f.filters = {}
    for i, def in ipairs(DW.FILTERS) do
        local c = ns.ui.Check(left, { onClick = function(self)
            ns.db.nav[def.field] = self:GetChecked() and true or nil
            wipe(DW.kept)
            f.listScroll:SetVerticalScroll(0)
            DW:Refresh()
        end })
        if i == 1 then c:SetPoint("TOPLEFT", 8, -74) else c:SetPoint("LEFT", f.filters[i - 1], "LEFT", DW.FILTERS[i - 1].width, 0) end
        f.filters[i] = c
    end
    f.listScroll = CreateFrame("ScrollFrame", nil, left, "UIPanelScrollFrameTemplate")
    f.listScroll:SetPoint("TOPLEFT", 10, -DW.LIST_Y)
    f.listScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMLEFT", DW.LEFT_W + 30, 10)
    f.listChild = CreateFrame("Frame", nil, f.listScroll)
    f.listChild:SetSize(DW.LEFT_W, 100)
    f.listScroll:SetScrollChild(f.listChild)
    f.listRows, f.listHeads = {}, {}
    -- Why the list is empty and what to untick, or that a search found it outside the filters.
    f.listNote = f.listChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.listNote:SetPoint("TOPLEFT", 4, -4)
    f.listNote:SetWidth(DW.LEFT_W - 8)
    f.listNote:SetJustifyH("LEFT")
    f.listNote:SetWordWrap(true)
    f.left:HookScript("OnHide", function() wipe(DW.kept) end)

    -- The right: the picked dungeon's name and whole count, its tally, this run, its tick, your custom route, its quests.
    local x = DW.RIGHT_X
    f.summary = right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.summary:SetPoint("TOPLEFT", x, -4)
    f.summary:SetPoint("TOPRIGHT", -12, -4)
    f.summary:SetJustifyH("LEFT")
    f.summary:SetWordWrap(false)
    f.tally = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tally:SetPoint("TOPLEFT", x, -22)
    f.tally:SetPoint("TOPRIGHT", -12, -22)
    f.tally:SetJustifyH("LEFT")
    f.tally:SetWordWrap(false)
    -- (0.35.933) This trip's run, on its own line under the whole dungeon's count.
    f.runLine = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.runLine:SetPoint("TOPLEFT", x, -36)
    f.runLine:SetPoint("TOPRIGHT", -12, -36)
    f.runLine:SetJustifyH("LEFT")
    f.runLine:SetWordWrap(false)
    -- (26.53.7) The picked dungeon on your route: the same tick as its row's and its menu's; and the menu's entry for your
    -- custom route, whose words follow Ctrl (D.CustomItem).
    f.routeTick = ns.ui.Check(right, { onClick = function() DW:ToggleRoute(DW.selected) end })
    f.routeTick:SetPoint("TOPLEFT", x - 3, -48)
    f.addRoute = ns.theme.PanelButton(right, ns.nav.CustomAddLabel(false, "dungeon"), 360, 22)
    f.addRoute:SetPoint("TOPLEFT", x, -72)
    if f.addRoute.SetMotionScriptsWhileDisabled then f.addRoute:SetMotionScriptsWhileDisabled(true) end
    f.addRoute:SetScript("OnClick", function(self)
        if self.item then self.item.func() end
        DW:Refresh()
    end)
    ns.TipOnHover(f.addRoute, function()
        local it = f.addRoute.item
        if not it then return { ns.nav.CustomAddLabel(false, "dungeon"), f.addRoute.why } end
        it.refresh(it)
        return { it.text, it.tip }
    end)
    ns.nav.OnCtrl(function()
        if not (f:IsShown() and f.addRoute.item) then return end
        DW.CustomWords(f)
        if GameTooltip:GetOwner() == f.addRoute then f.addRoute:GetScript("OnEnter")(f.addRoute) end
    end)
    f.questScroll = CreateFrame("ScrollFrame", nil, right, "UIPanelScrollFrameTemplate")
    -- This visit and your runs here, under the tick and that button: as many lines as there are, a long list
    -- of bosses wrapped, and the quests start under them (DW.VisitText, showVisit). A width of its own,
    -- so its height is known before the window is first laid out.
    f.visit = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.visit:SetPoint("TOPLEFT", x, -DW.QUESTS_Y)
    f.visit:SetWidth(466 - 12)
    f.visit:SetJustifyH("LEFT")
    f.visit:SetJustifyV("TOP")
    f.visit:SetWordWrap(true)
    f.questScroll:SetPoint("TOPLEFT", x, -DW.QUESTS_Y)
    f.questScroll:SetPoint("BOTTOMRIGHT", -30, 46)
    f.questChild = CreateFrame("Frame", nil, f.questScroll)
    f.questChild:SetSize(424, 100)
    f.questScroll:SetScrollChild(f.questChild)
    f.headers, f.rows = {}, {}

    -- The pathing: the entrance on your arrow.
    f.showMap = ns.theme.PanelButton(right, "Waypoint to its entrance", 180, 22)
    f.showMap:SetPoint("BOTTOMLEFT", x, 14)
    f.showMap:SetScript("OnClick", function() DW:ShowOnMap() end)
    ns.TipOnHover(f.showMap, function() return { "Waypoint to its entrance", "Your arrow points at this dungeon's entrance, out in the world." } end)

    -- Stay current while it's open: a run prepared elsewhere, a quest
    -- handed in, the index finishing.
    local acc = 0
    ns.perf.SetOnUpdate(f.mid, function(_, dt)
        acc = acc + dt
        if acc < 1 then return end
        acc = 0
        DW.Tick()
    end)
end

-- What the window's contents turn on: what's prepared (*: in your custom route), the pick, and how often the runs were
-- worked out. Look again when it moves (DW.CatchUp). (26.53.220: not that your log has changed, D.dirty: nothing shown is
-- different until the runs are worked out again, and the whole window was painted for it each time.)
function DW:Signature()
    local D = ns.dungeons
    if not D then return "" end
    return DW.Switches() .. "|" .. (D.gen or 0) .. "|" .. (D.lowMade or 0)
end
function DW.Switches()
    local D = ns.dungeons
    local keys = ""
    local ok, list = pcall(D.PreparedKeys, D)
    for _, key in ipairs(ok and list or {}) do
        keys = keys .. key .. (ns.focus.HasDungeon(key) and "*" or "") .. ","
    end
    -- (A boss beaten this visit: its line names it at the next look, within a second.)
    local V = ns.dungeonVisit
    local beaten = V and V.Beaten and V.Beaten() or 0
    local nxt = ns.leanLog.Next()   -- (the run that's next: the others say "after" it)
    return tostring(nxt and nxt.key) .. tostring(ns.leanLog.OwnRuns()) .. "|" .. tostring(ns.focus.WaitText()) .. "|" .. UnitLevel("player") .. "|" .. keys .. "|" .. tostring(DW.selected) .. "|" .. beaten
end

local function leftRow(f, i)
    local b = f.listRows[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.listChild)
    b:SetSize(DW.LEFT_W, DW.LEFT_ROW_H)
    b.sel = b:CreateTexture(nil, "BACKGROUND")
    b.sel:SetAllPoints()
    b.sel:SetColorTexture(1, 0.82, 0.1, 0.22)
    b.sel:Hide()
    -- (26.53.7) Its tick: on your route or not. A click on the box is the tick, anywhere else picks the dungeon. (A small
    -- icon said it's on your route, 0.35.933.)
    b.box = ns.ui.Check(b, { onClick = function() DW:ToggleRoute(b.key) end })
    b.box:SetSize(DW.BOX, DW.BOX)
    b.box:SetPoint("TOPLEFT", 1, 0)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", DW.BOX + 4, -3)
    b.name:SetWidth(DW.LEFT_W - DW.BOX - 50)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.range = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.range:SetPoint("TOPRIGHT", -4, -3)
    -- (0.35.933) Its whole count: "2 of 4 quests done · 1 in log · 2 to get".
    b.counts = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.counts:SetPoint("TOPLEFT", 4, -18)
    b.counts:SetWidth(DW.LEFT_W - 8)
    b.counts:SetJustifyH("LEFT")
    b.counts:SetWordWrap(false)
    b.counts:SetTextColor(0.65, 0.65, 0.65)
    b.fit = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.fit:SetPoint("TOPLEFT", 4, -31)
    b.fit:SetWidth(DW.LEFT_W - 8)
    b.fit:SetJustifyH("LEFT")
    b.fit:SetWordWrap(false)
    b.fit:SetTextColor(0.65, 0.65, 0.65)
    -- (26.52.74: a click changes the whole window, picture and bosses too. The map icon each had is gone with that.)
    b:SetScript("OnClick", function(self)
        DW.selected = self.key
        DW:DungeonOnMap(self.dungeonName)
    end)
    b:SetScript("OnEnter", function(self)
        if not self.c then return end
        local c = self.c
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tostring(self.dungeonName), 1, 0.82, 0)
        local whole = DW.WholeText(c)
        GameTooltip:AddLine(whole:sub(1, 1):upper() .. whole:sub(2) .. (c.forYou > 0 and ": those for you, in the whole dungeon" or ""), 1, 1, 1, true)
        if c.log > 0 then GameTooltip:AddLine(c.log .. " in your log", 1, 1, 1) end
        if c.get > 0 then GameTooltip:AddLine(c.get .. " you could get for a run at your level", 1, 1, 1) end
        if (c.unknown or 0) > 0 then GameTooltip:AddLine(c.unknown .. " more: Flow doesn't know who gives " .. (c.unknown == 1 and "it" or "them"), 0.8, 0.8, 0.8) end
        if c.cant > 0 then GameTooltip:AddLine(c.cant .. " not for you", 0.6, 0.6, 0.6) end
        if self.fitText then GameTooltip:AddLine(self.fitText, 0.8, 0.8, 0.8) end
        if self.box:GetChecked() then
            GameTooltip:AddLine("On your route.", 0.4, 0.87, 0.4)
            for _, l in ipairs(DW.FetchLines(self.key, ns.hands.Ctrl())) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.listRows[i] = b
    return b
end

-- A heading in the list at the left (both filters ticked).
local function listHead(f, i)
    local fs = f.listHeads[i]
    if not fs then
        fs = f.listChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetJustifyH("LEFT")
        f.listHeads[i] = fs
    end
    return fs
end
-- A text that has a shorter form for where it's too long for the row.
local function putFit(fs, text, short)
    fs:SetText(text or "")
    if short and (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or 0) > DW.LEFT_W - 8 then fs:SetText(short) end
end

local function headerRow(f, i)
    local b = f.headers[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.questChild)
    b:SetSize(424, 20)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self)
        if self.groupId then
            DW.openGroups[self.groupId] = not DW.openGroups[self.groupId]
            DW:Refresh()
        end
    end)
    f.headers[i] = b
    return b
end

local function questRow(f, i)
    local b = f.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.questChild)
    b:SetSize(424, 34)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")   -- (26.53.9: it can be clicked)
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("TOPLEFT", 4, -3)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", 26, -3)
    b.name:SetWidth(340)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.level = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.level:SetPoint("TOPRIGHT", -4, -4)
    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", 26, -19)
    b.sub:SetWidth(340)
    b.sub:SetJustifyH("LEFT")
    b.sub:SetWordWrap(false)
    b.sub:SetTextColor(0.65, 0.65, 0.65)
    -- (0.35.928) This quest on Flow Dungeon Map: what it needs lit, and the boss where it's done (DungeonFocus.lua).
    b.mapBtn = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
    b.mapBtn:SetSize(46, 16)
    b.mapBtn:SetPoint("BOTTOMRIGHT", -4, 2)
    b.mapBtn:SetText("Boss")
    b.mapBtn:SetScript("OnClick", function(self) DW:QuestOnMap(self:GetParent().row) end)
    b.mapBtn:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("The bosses, on this quest")
        GameTooltip:AddLine("Turns the right side to the bosses, with the one where this quest is done lit when Flow knows it. Works in a fight.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b.mapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (26.52.74: pointing at a quest turns the picture to its floor; a click keeps it there.)
    b:SetScript("OnEnter", function(self)
        if not self.row then return end
        ns.dungeonPoint.Enter(self, ns.dungeonPoint.OfQuest(self.row))
        ns.Tip(self, "ANCHOR_RIGHT")
        for _, l in ipairs(self.row.lines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) GameTooltip:Hide(); ns.dungeonPoint.Leave(self) end)
    b:SetScript("OnClick", function(self)
        DW.QuestClick(self.row)
    end)
    f.rows[i] = b
    return b
end

-- (26.53.9) A quest clicked: Flow Quest Line on it, and the picture stays on its floor. The same one again closes both.
-- -> is it open now?
function DW.QuestClick(r)
    if not r then return nil end
    local QL, DP = ns.questLine, ns.dungeonPoint
    local open = not QL.IsOn(r.id)
    local kept = DP.kept ~= nil and DP.kept.kind == "quest" and DP.kept.id == r.id
    if kept ~= open then DP.Keep(DP.OfQuest(r)) end
    if open then QL:Show(r.id, nil, { lines = r.details, first = r.first, cant = r.kind == "cant" }) else QL:Hide() end
    return open
end

-- The runs Flow can plan, by dungeon: { [dungeon key] = { D:Run tables, this trip's best first } }: its runs with a quest
-- left, the finished ones, and a wing or a dungeon with no quest for you (0.35.929: there for its entrance).
function DW.RunsBy()
    local D = ns.dungeons
    local by, seen = {}, {}
    local main = D:Runs()
    if not main then return by end
    for _, list in ipairs({ main, D:LowRuns() or {}, D:Finished(), D.empty or {}, D.lowEmpty or {} }) do
        for _, r in ipairs(list) do
            if r.key and not seen[r.key] then
                seen[r.key] = true
                by[r.dungeon] = by[r.dungeon] or {}
                table.insert(by[r.dungeon], r)
            end
        end
    end
    return by
end
function DW.RunsOf(key) return DW.RunsBy()[key] or {} end

-- The runs on your route now, by dungeon: { [dungeon key] = { runs } }. One Flow can't work out any more (its quests moved
-- on) is there by its key alone, so its box can still be unticked.
function DW.OnRoute()
    local D, out = ns.dungeons, {}
    local ok, keys = pcall(D.PreparedKeys, D)
    for _, key in ipairs(ok and keys or {}) do
        local top = tostring(key):match("^(.-):") or tostring(key)
        local r = D:Run(key) or { key = key, dungeon = tonumber(top) or top }
        out[r.dungeon] = out[r.dungeon] or {}
        table.insert(out[r.dungeon], r)
    end
    return out
end

-- (26.53.7) A dungeon's tick clicked, on its row or at the right: the menu's own switch (D:SetRunMode) for its runs. Off:
-- every wing of it that's on. On: every wing with something left for you (all of them when none has).
-- -> on now (true or false), or nil when there's nothing to plan
function DW:ToggleRoute(key)
    local D = ns.dungeons
    local change, on = DW.OnRoute()[key], false
    if not change then
        change, on = {}, true
        local runs = DW.RunsOf(key)
        for _, r in ipairs(runs) do if not (r.finished or r.empty) then change[#change + 1] = r end end
        if #change == 0 then change = runs end
    elseif ns.db.nav.dungeonListMine then
        DW.kept[key] = true
    end
    for i, r in ipairs(change) do D:SetRunMode(r, on and "with" or "off", i < #change) end
    DW:Refresh()   -- (nothing to plan: the box goes back)
    if #change == 0 then return nil end
    return on
end

-- The dungeons ticked or unticked elsewhere (the menus, /flow dungeons): the open window shows it, once a frame.
function DW.RouteChanged()
    if DW.redrawPending or not (frame and frame:IsShown()) then return end
    DW.redrawPending = true
    ns.perf.Soon("Flow Dungeon Map: your ticks", function()
        DW.redrawPending = nil
        if frame:IsShown() then DW:Refresh(true) end
    end)
end

-- Pure: which of a dungeon's runs its custom route button is for: the wing shown, else one that's in your custom route
-- already, else the first with something left for you, else the first.
function DW.CustomRun(runs, wing, has)
    for _, r in ipairs(wing and runs or {}) do if r.wing == wing then return r end end
    for _, r in ipairs(runs or {}) do if has(r.key) then return r end end
    for _, r in ipairs(runs or {}) do if not (r.finished or r.empty) then return r end end
    return runs and runs[1] or nil
end
function DW.CustomWords(f)
    local it = f.addRoute.item
    if it then it.refresh(it) end
    f.addRoute:SetText(it and it.text or ns.nav.CustomAddLabel(false, "dungeon"))
end

-- Pure: a box's tooltip. on: its runs on your route (nil: none); runs: those it has; why: why it can't be ticked (nil: it can).
function DW.BoxTip(name, on, runs, why)
    if on then
        local turn = ns.leanLog.RunTip(on[1] and on[1].key)
        local wings = {}
        for _, r in ipairs(on) do if r.wing then wings[#wings + 1] = r.wing end end
        table.sort(wings)
        local tip = { name, "On your route" .. (#wings > 0 and (": " .. table.concat(wings, ", ")) or "") .. "." }
        if turn then tip[#tip + 1] = turn end
        tip[#tip + 1] = "Click: off your route."
        return tip
    end
    if why then return { name, "Not on your route.", why } end
    return { name, "Not on your route.", #(runs or {}) > 1 and "Click: on your route, with your questing: every wing with something left for you."
        or "Click: on your route, with your questing." }
end

-- A dungeon clicked at the left: the whole window on it (the right side stays on the tab it's on).
function DW:DungeonOnMap(name)
    if not name then return false end
    ns.dungeonFocus.asked = nil   -- (on your next quest there, not one picked in another)
    ns.dungeonMap:Open(name)
    return true
end

-- Your log's finished quests: { [id] = true }.
local function finishedInLog() return (ns.questHeld.Finished()) end

-- (0.35.933) A dungeon's whole count for the left list, as last counted (nil: never), and is it one to count (again)?
-- (26.53.220) The last one stands until the new one is there, so the list doesn't go back to "counting..." with every quest.
-- While your log has changed and the runs aren't worked out yet, only one never counted is counted: the rest would be twice.
local function countOf(key)
    local k = DW.counts[key]
    return k and k.c, not k or (k.gen ~= (ns.dungeons.gen or 0) and not ns.dungeons.dirty)
end
local function keepCount(key, gen, list)
    DW.counts[key] = { gen = gen, c = DW.WholeCounts(list, finishedInLog(), UnitLevel("player")) }
end

-- The dungeons at your level: { [dungeon key] = true }, by the Dungeons menu's own list (D:AtLevel); nil: not worked out yet.
local function atLevel()
    local D = ns.dungeons
    if not D:Runs() then return nil end
    local out = {}
    for _, r in ipairs(D:AtLevel()) do out[r.dungeon] = true end
    return out
end

-- (26.53.220) A row's count and its third line (b.left: what the last paint had for it). -> is it as high as it was?
local function fillCount(b)
    local l, was = b.left, b.high
    local c = countOf(l.d.key)
    b.c = c
    local line, short = "counting...", nil
    if c then line, short = DW.LeftLine(c) end
    putFit(b.counts, line, short)
    local fit, shortFit = DW.FitLine(l.words, l.on ~= nil, c, l.after)
    b.fitText = fit
    putFit(b.fit, fit, shortFit)
    b.high = DW.LEFT_ROW_H + (fit and DW.FIT_H or 0)
    b:SetHeight(b.high)
    return b.high == was
end
-- The rows and the headings one under the other.
local function placeRows(f)
    local y, nHeads = f.listTop, 0
    for i = 1, f.listCount do
        local b = f.listRows[i]
        if b.left.head then
            nHeads = nHeads + 1
            local h = listHead(f, nHeads)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 4, -y - 4)
            h:SetText(b.left.head)
            h:Show()
            y = y + DW.HEAD_H
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -y)
        y = y + b.high
    end
    for i = nHeads + 1, #f.listHeads do f.listHeads[i]:Hide() end
    f.listChild:SetSize(DW.LEFT_W, math.max(y, 100))
end
-- The first row still to count, but for those tried already. -> it
local function toCount(f, tried)
    for i = 1, f.listCount or 0 do
        local b = f.listRows[i]
        if not (tried and tried[b.key]) and select(2, countOf(b.key)) then return b end
    end
end

-- (26.53.220) What the open window still has to read, a few ms a frame (P.Spread), one job at a time: the picked dungeon's
-- quests when the runs were worked out again, then the counts at the left, a dungeon at a time and only its own row filled.
-- (It was 6 dungeons a pass and the whole window painted after each: up to 122 ms in one frame.)
function DW.CatchUp()
    if DW.job and not DW.job.over then return DW.job end
    DW.job = ns.perf.Spread(DW.PERF, function(breathe)
        local D, f = ns.dungeons, frame
        if not (f and f:IsShown()) then return end
        if DW:Signature() ~= DW.shownGen then
            local gen = D.gen
            local run = DW.selected and D:QuestList(DW.selected, breathe)
            local rows = run and DW.RowsFor(run, f.wing, breathe)
            if not f:IsShown() or D.gen ~= gen then return end   -- (worked out again meanwhile: the next look reads that)
            DW:Refresh(true, run and { run = run, rows = rows, wing = f.wing } or nil)
            breathe()
        end
        local tried = {}
        while f:IsShown() and not InCombatLockdown() do
            local b = toCount(f, tried)
            if not b then return end
            local key, gen = b.key, D.gen or 0
            tried[key] = true
            local list = D:QuestList(key, breathe)
            if list then
                keepCount(key, gen, list.list)
                -- (The rows may have moved since: a search, a filter.)
                for i = 1, f.listCount do
                    if f.listRows[i].key == key and not fillCount(f.listRows[i]) then placeRows(f) end
                end
            end
            breathe()
        end
    end, function(ok)
        if not ok then DW.shownGen = DW:Signature(); DW.broke = DW.shownGen end   -- (not the same error every second)
    end)
    return DW.job
end
-- Once a second while it's open: is there something to read? In a fight only what moves what it shows (a boss beaten).
function DW.Tick()
    local D = ns.dungeons
    if D and D.dirty and D:Available() then D:Runs() end   -- (your log changed: the runs are worked out again, spread)
    local now = DW:Signature()
    if now ~= DW.shownGen then return DW.CatchUp() end
    if now ~= DW.broke and not InCombatLockdown() and toCount(frame) then return DW.CatchUp() end
end

-- The picked dungeon's tick and its custom route button. on: its runs on your route (nil: none); runs: those it has
-- (nil: no dungeon picked); why: why there's nothing to plan.
local function showRoute(f, on, runs, why)
    local D = ns.dungeons
    local can = on ~= nil or #(runs or {}) > 0
    f.routeTick:Put(D.TICK_TEXT, 440, on ~= nil, { D.TICK_TEXT, D.TICK_TIP, D.UNTICK_TIP, not can and why or nil }, can)
    local run = DW.CustomRun(runs, f.wing, ns.focus.HasDungeon)
    f.addRoute.item, f.addRoute.why = run and D.CustomItem(run) or nil, why or "Pick a dungeon at the left."
    f.addRoute:SetEnabled(f.addRoute.item ~= nil)
    DW.CustomWords(f)
end

-- (26.52.74) The dungeon the map shows, for the list and the quests: DungeonMap.lua calls it after each draw. name: its
-- name (nil: none). A dungeon with no quests isn't in the list: then none is picked, and it says so.
-- (26.53.220) The same dungeon and wing, and nothing moved since: what stands there is right. Pointing at a boss turns the
-- picture to his floor, and each turn read and painted the whole window.
function DW.Follow(name)
    if frame and frame:IsShown() and DW.followed == (name or false) and DW.shownWing == frame.wing and DW:Signature() == DW.shownGen then return end
    DW.follow, DW.followed = name or false, name or false
    DW:Refresh()
end
local function following(catalog)
    local name = DW.follow
    if name == nil then return end
    DW.follow, DW.missing = nil, nil
    if not name then DW.selected, DW.missing = nil, "" return end
    local plain = ns.dungeons.Plain
    for _, d in ipairs(catalog) do if plain(d.name) == plain(name) then DW.selected = d.key return end end
    DW.selected, DW.missing = nil, name
end

-- Pure but for DW.Switches: every word the window shows or says when pointed at, in one text, without the counts at the left.
function DW.Face(lefts, note, rows, right)
    local out = { DW.Switches(), tostring(note), right.summary, right.tally, right.runLine, right.visit, tostring(right.why) }
    local function add(...) for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end end
    for _, l in ipairs(lefts) do
        add(l.d.key, l.d.name, l.range, l.words, l.after, l.head, l.on ~= nil, l.can)
        for _, t in ipairs(l.tip) do add(t) end
    end
    for _, r in ipairs(rows) do
        add(r.id, r.kind, r.name, r.level, r.sub, r.here)
        for _, t in ipairs(r.lines or {}) do add(t) end
    end
    return table.concat(out, "\n")
end

-- Reads what the window shows, and paints it. soft (26.53.220): nothing was clicked, something may have changed: painted only
-- when what it shows is different (f.face: all of its words, as last painted). ready: { run, rows, wing }: the picked dungeon's,
-- read already (DW.CatchUp). The counts at the left come after, a row at a time.
function DW:Refresh(soft, ready)
    local f = frame
    if not f then return end   -- (not opened yet: Flow Dungeon Map builds it)
    local D, DQ = ns.dungeons, ns.dungeonQuests
    local was = f.face
    f.face, DW.shownGen, DW.shownWing = nil, DW:Signature(), f.wing
    local nav = ns.db.nav
    for i, def in ipairs(DW.FILTERS) do f.filters[i]:Put(def.text, def.width, nav[def.field] == true, def.tip) end
    if not (D and D.Available and D:Available()) then
        f.summary:SetText("Dungeon quests need Questie.")
        f.tally:SetText("Install or enable the Questie add-on and the quests will appear here.")
        for _, b in ipairs(f.listRows) do b:Hide() end
        for _, h in ipairs(f.listHeads) do h:Hide() end
        f.listCount = 0
        f.runLine:SetText("")
        for _, b in ipairs(f.headers) do b:Hide() end
        for _, b in ipairs(f.rows) do b:Hide() end
        f.listNote:SetText("")
        f.showMap:Disable()
        showRoute(f, nil, nil)
        return
    end
    local catalog = D:Catalog()
    if not catalog then
        f.runLine:SetText("")
        f.summary:SetText("Reading Questie's dungeons...")
        f.tally:SetText("")
        showVisit(f, "")
        f.showMap:Disable()
        showRoute(f, nil, nil)
        return
    end
    -- The pick: the one asked for or clicked, else the dungeon it's about now (DungeonNow.lua, 26.52.73), else the first.
    following(catalog)
    local picked
    for _, d in ipairs(catalog) do if d.key == DW.selected then picked = d break end end
    local none = not picked and DW.missing
    if not picked and not none then
        local key = ns.dungeonNow.Key()
        for _, d in ipairs(catalog) do if d.key == key then picked = d break end end
    end
    if not picked and not none then picked = catalog[1] end
    if picked then DW.selected = picked.key end

    -- The left list, as filtered (DW.Listed). The picked dungeon stays picked when its row isn't in it.
    -- (0.35.933) Each with its whole count, as last counted ("counting..." until the first: DW.CatchUp).
    local level, routed, by = UnitLevel("player"), DW.OnRoute(), DW.RunsBy()
    local list, note, outside, heads = DW.Listed(catalog, { mine = nav.dungeonListMine, level = nav.dungeonListLevel, on = routed,
        near = nav.dungeonListLevel and atLevel() or nil, kept = DW.kept, text = DW.searchText })
    local lefts = {}
    for i, d in ipairs(list) do
        local on, runs = routed[d.key], by[d.key] or {}
        local why = #runs == 0 and DW.WhyNoRun(d, level, D.LEVEL_ABOVE) or nil
        lefts[i] = { d = d, on = on, can = on ~= nil or not why, tip = DW.BoxTip(d.name, on, runs, why), range = DW.RangeText(d) or "",
            words = DW.LevelWords(d, level), after = DW.AfterText(on), head = heads and heads[i] or nil }
    end
    -- The picked one's quests, and its words.
    local run, rows, runs, right = nil, {}, picked and by[picked.key] or {}, nil
    if picked then
        local gen = D.gen or 0
        run = ready and ready.run.dungeon == picked.key and ready.run or D:QuestList(picked.key)
        if run then
            keepCount(picked.key, gen, run.list)
            rows = ready and ready.run == run and ready.wing == f.wing and ready.rows or DW.RowsFor(run, f.wing)   -- (its quests first, their wing in gold)
            -- (0.35.933) The whole dungeon's count on the top line, this trip's run on its own line under the tally.
            local ok, dqRows = pcall(DQ.Rows, run)
            local after = DW.AfterText(routed[picked.key])
            -- (26.53.9) Your custom route has this dungeon and waits: why, where you clicked it.
            local waits
            for _, r in ipairs(runs) do waits = waits or ns.focus.WaitText(r.key) end
            local visit = DW.VisitTextFor(picked.key, run.name or picked.name)
            if waits then visit = ns.theme:ModeText("custom", waits) .. (visit ~= "" and ("\n" .. visit) or "") end
            right = { summary = DW.SummaryText(run.name, DQ.Levels(run.list), DW.counts[picked.key].c), tally = ok and DQ.Tally(dqRows) or "",
                runLine = DW.RunText(runs) .. (after and (", " .. after) or ""), visit = visit,
                why = #runs == 0 and DW.WhyNoRun(picked, level, D.LEVEL_ABOVE) or nil }
        end
    end
    DW.shownGen = DW:Signature()   -- (as of now: picking one and working out the runs move it)
    DW.run = run or nil
    if right then
        f.face = DW.Face(lefts, note, rows, right)
        showRoute(f, routed[picked.key], runs, right.why)   -- (its button holds the run itself: the newest, painted or not)
        if soft and f.face == was then
            if toCount(f) then DW.CatchUp() end
            return
        end
    end
    DW.paints = (DW.paints or 0) + 1

    f.listNote:SetText(note or "")
    f.listTop = note and outside and math.ceil((f.listNote:GetStringHeight() or 0) + 8) or 0
    f.listCount = #lefts
    for i, l in ipairs(lefts) do
        local b = leftRow(f, i)
        b.key, b.dungeonName, b.left = l.d.key, l.d.name, l
        b.box:Put("", DW.BOX, l.on ~= nil, l.tip, l.can)
        b.name:SetText(l.d.name)
        b.range:SetText(l.range)
        fillCount(b)
        if picked and l.d.key == picked.key then b.sel:Show() else b.sel:Hide() end
        b:Show()
    end
    for i = #lefts + 1, #f.listRows do f.listRows[i]:Hide() end
    placeRows(f)
    if toCount(f) then DW.CatchUp() end
    if not picked then
        f.summary:SetText(none and none ~= "" and none or "No dungeon picked.")
        f.tally:SetText(none and none ~= "" and "Flow knows no quests here." or "Pick a dungeon on the left.")
        f.runLine:SetText("")
        for _, b in ipairs(f.headers) do b:Hide() end
        for _, b in ipairs(f.rows) do b:Hide() end
        f.showMap:Disable()
        showRoute(f, nil, nil)
        showVisit(f, "")
        return
    end
    if not run then
        f.summary:SetText("Reading " .. picked.name .. "...")
        f.tally:SetText("")
        f.runLine:SetText("")
        showVisit(f, "")
        f.showMap:Disable()
        showRoute(f, nil, nil, "Flow is still reading it.")
        return
    end
    f.summary:SetText(right.summary)
    f.tally:SetText(right.tally)
    f.runLine:SetText(right.runLine)
    showVisit(f, right.visit)

    -- The quests, group by group.
    local groups = DW.GroupRows(rows)
    local hy, ry, yy = 0, 0, 0
    for _, g in ipairs(groups) do
        if #g.rows > 0 then
            hy = hy + 1
            local h = headerRow(f, hy)
            h.groupId = nil
            local folded = g.folded and not DW.openGroups[g.id]
            if g.folded then
                h.groupId = g.id
                h.text:SetText(g.title .. " (" .. #g.rows .. ")" .. (folded and "  |cff888888(click to show)|r" or ""))
            else
                h.text:SetText(g.title .. " (" .. #g.rows .. ")")
            end
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 0, -yy)
            h:Show()
            yy = yy + 20
            if not folded then
                for _, r in ipairs(g.rows) do
                    ry = ry + 1
                    local b = questRow(f, ry)
                    b.row = r
                    b.icon:SetTexture(r.icon)
                    b.name:SetText(r.name or "?")
                    if r.level then b.level:SetText(r.level) else b.level:SetText("") end
                    if r.kind == "later" or r.kind == "cant" then
                        b.name:SetTextColor(0.6, 0.6, 0.6)
                    else
                        b.name:SetTextColor(1, 1, 1)
                    end
                    if r.sub then b.sub:SetText(r.sub) else b.sub:SetText("") end
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", 0, -yy)
                    b:Show()
                    yy = yy + 34
                end
            end
        end
    end
    for i = hy + 1, #f.headers do f.headers[i]:Hide() end
    for i = ry + 1, #f.rows do f.rows[i]:Hide() end
    if #rows == 0 then
        hy = hy + 1
        local h = headerRow(f, hy)
        h.groupId = nil
        h.text:SetText("No quests known for this dungeon.")
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, -yy)
        h:Show()
        yy = yy + 20
    end
    f.questChild:SetSize(424, math.max(yy, 100))

    -- The pathing buttons.
    if run.entrance then f.showMap:Enable() else f.showMap:Disable() end
end

-- "Show on map": your waypoint on the entrance — the call D:GoToEntrance
-- makes for a run's menu row, with this dungeon's entrance.
function DW:ShowOnMap()
    local run = DW.run
    if run and run.entrance and ns.waypoint then
        ns.waypoint:Set(run.entrance.map, run.entrance.x, run.entrance.y, run.name)
    end
end


-- (0.35.928) A quest's Map button: Flow Dungeon Map on the picked dungeon, on that quest.
function DW:QuestOnMap(row)
    local run = DW.run
    if not (row and run and run.name) then return false end
    if ns.dungeonFocus then return ns.dungeonFocus.Show(run.name, row.id, row.name) end
    if ns.dungeonMap and ns.dungeonMap.Show then ns.dungeonMap:Show(run.name) end
    return true
end

-- Flow Dungeon Map's window, turned to the quests. arg: a dungeon's name, a part of one, or a wing's.
function DW:Show(arg)
    local D, name = ns.dungeons, nil
    if type(arg) == "string" and arg ~= "" then
        name = ns.dungeonWings.Split(arg) and arg or nil
        for _, d in ipairs(not name and D:Catalog() or {}) do
            if tostring(d.name):lower():find(arg:lower(), 1, true) then name = d.name break end
        end
    elseif frame and frame:IsShown() then
        ns.dungeonMap:SetTab("quests")
        DW:Refresh()
        ns.windows.Refilled(frame)
        return
    end
    -- (26.52.73) None named: the dungeon it's about now, as Flow Dungeon Map (the last one looked at when there's none).
    if not name and not ns.dungeonNow.Key() then
        for _, d in ipairs(D:Catalog() or {}) do if d.key == DW.selected then name = d.name end end
    end
    ns.dungeonMap:Open(name, "quests")
end
DW._Frame = function() return frame end

ns.commands.dungeonwindow = function(arg) DW:Show(arg) end
ns:Register("help", "dungeonwindow", { order = 40, title = "Flow Dungeon Quests", lines = {
    "/flow dungeonwindow [name] - the Quests side of Flow Dungeon Map: a dungeon's quests in your log, to pick up before you "
        .. "go, starting inside, later. At the left, every dungeon, or only My dungeons (on your route) and My level; each "
        .. "with a box that puts it on your route, how many of its quests you've done, and how far below or above you it is. "
        .. "Click a quest: its quest line, with what to do now and the way there. For the dungeon picked: this run's "
        .. "count, the same tick, Do this dungeon first (Ctrl: only this dungeon), and a waypoint to "
        .. "its entrance.",
} })
