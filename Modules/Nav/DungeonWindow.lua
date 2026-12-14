-------------------------------------------------------------------------------
-- Flow - Nav/DungeonWindow.lua
-- Flow Dungeon Quests: every dungeon on the left, and on the right
-- every quest Flow knows for the one you pick, grouped by what it is for
-- you — in your log, to pick up before you go, starts inside, later, not
-- for you. "Show on map" puts your waypoint on the entrance; the three
-- route choices (0.35.933, below) put the run on your route.
--
-- The shape is Z-Flow's Dungeon Quests window (the owner's other add-on),
-- on Flow's own data: the states are Dungeons.lua's (D.State), the groups
-- are Z-Flow's five (DungeonStates.lua there), the giver, the chain place
-- and the next step are Flow's own words (DungeonQuests.lua, D.QuestInfo).
-- The key badge stays as it is; this is the standing place it never had.
--
-- It opens only when asked: the Dungeons section of the arrow's menu, its
-- button on Flow Dungeon Map, or /flow dungeonwindow. Nothing opens itself,
-- and only the route choices change your route.
--
-- (0.35.933) "Blackfathom Deeps: 7 of 8 done ... I'm looking at it: how do I
-- view the dungeon? ... pick dungeons to fold into my journey" (the player,
-- of Questie's My Journey; phase 1 of the Flow Journey proposal).
-- Each dungeon on the left has its whole count ("2 of 4 done · 1 in log · 2
-- to get": DW.WholeCounts, its quests for you), a tick when it's on your
-- route, and a map icon that opens Flow Dungeon Map on it (DungeonFocus.lua's
-- opener, 0.35.928). The picked one says its whole count on the top line and
-- this trip's run on a line of its own (DW.RunText, D.Counts), and has the
-- three choices of its menu (D.MODES through D:SetRunMode): Off my route,
-- With my questing ("Plan the run" until 0.35.933), Clear custom route, add
-- this dungeon. The counts are a few dungeons a pass (DW.COUNT_PASS), never
-- in a fight, kept until the runs are worked out again (D.gen).
--
-- (0.35.851) Beside Flow Dungeon Map, not a tab of it: the map is the inside
-- of one dungeon (its picture, bosses and loot); this is the list of every
-- dungeon's quests and what to do about each. They share no rows, so each
-- has a button that opens the other on the same dungeon (DW:OpenMap here,
-- "Quests..." there).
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
    { id = "later", title = "Later" },
    { id = "notforyou", title = "Not for you", folded = true },
}
-- Which group a quest kind (DungeonQuests.lua's DQ.Kind) stands in. Done
-- quests are in no group: they're counted in the summary, not listed.
DW.GROUP_OF_KIND = {
    complete = "log", on = "log",
    get = "pickup", chain = "pickup",
    inside = "inside",
    later = "later",
    cant = "notforyou",
}
-- What you do next with a quest of each state, said in its hover.
DW.NEXT = {
    ready = "Do it on this run.",
    pickup = "Pick it up before you go in.",
    unlock = "Do the quests named first, then pick this one up.",
    inside = "You pick it up inside, during the run.",
    followup = "It opens during the run; pick it up there.",
    nextrun = "Come back for it on a later run.",
    toolong = "Its lead-in is long; leave it for a later run.",
}

-- The rows of the window, grouped: { { id, title, folded, rows } } in
-- DW.GROUPS order, each group's rows by level, then name.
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
    if p.wing then bits[#bits + 1] = p.wing end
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
-- Pure: list is D:QuestList's, fin { [id] = true } your log's finished quests.
function DW.WholeCounts(list, fin, level)
    local DQ, D = ns.dungeonQuests, ns.dungeons
    local c = { done = 0, forYou = 0, log = 0, get = 0, cant = 0 }
    for _, e in ipairs(list or {}) do
        local kind = DQ.Kind(e, fin and fin[e.id], level, D and D.LEVEL_ABOVE)
        if kind == "cant" then
            c.cant = c.cant + 1
        else
            c.forYou = c.forYou + 1
            if kind == "done" then c.done = c.done + 1
            elseif kind == "on" or kind == "complete" then c.log = c.log + 1
            elseif kind == "get" or kind == "chain" or kind == "inside" then c.get = c.get + 1 end
        end
    end
    return c
end

-- Pure: "2 of 4 done", or that none is for you.
function DW.WholeText(c)
    if type(c) ~= "table" or (c.forYou or 0) == 0 then return "no quests for you" end
    return string.format("%d of %d done", c.done or 0, c.forYou)
end

-- Pure: a dungeon's second line on the left: "2 of 4 done · 1 in log · 2 to get".
function DW.LeftLine(c)
    if type(c) ~= "table" then return "" end
    local text = DW.WholeText(c)
    if (c.log or 0) > 0 then text = text .. " \194\183 |cffffd200" .. c.log .. " in log|r" end
    if (c.get or 0) > 0 then text = text .. " \194\183 |cff66dd66" .. c.get .. " to get|r" end
    return text
end

-- The line over the quests: the dungeon, its quest levels, and the whole
-- dungeon's count (c: DW.WholeCounts).
function DW.SummaryText(name, levels, c)
    local head = tostring(name or "Dungeon")
    if levels then head = head .. " \226\128\148 quests level " .. levels end
    return head .. ": " .. DW.WholeText(c)
end

-- (0.35.933) Pure: this trip's runs of the dungeon (D:Run tables, a wing each), on a line of their own so "2 of 4
-- done" and "1 to pick up" never read as one count: "This run: 1 in your log, 1 to pick up · about 1.4x your
-- questing XP an hour". The counts are D.Counts', the worth the best run's.
function DW.RunText(runs)
    local D = ns.dungeons
    local on, missing, inside, n, best = 0, 0, 0, 0, nil
    for _, r in ipairs(runs or {}) do
        local c = D.Counts(r)
        on, missing, inside, n = on + c.on, missing + c.missing, inside + c.inside, n + 1
        local ratio = r.worth and r.worth.ratio
        if ratio and (not best or ratio > best) then best = ratio end
    end
    if n == 0 then return "This run: none at your level now." end
    local parts = {}
    if on > 0 then parts[#parts + 1] = on .. " in your log" end
    if missing > 0 then parts[#parts + 1] = missing .. " to pick up" end
    if inside > 0 then parts[#parts + 1] = inside .. (inside == 1 and " starts" or " start") .. " inside" end
    local text = (n > 1 and ("This run (" .. n .. " wings): ") or "This run: ")
        .. (#parts > 0 and table.concat(parts, ", ") or "nothing left to do")
    if best then text = text .. string.format(" \194\183 about %.1fx your questing XP an hour", best) end
    return text
end

-- (0.35.933) Pure: which of the three route choices a dungeon is on, from its runs' (D:RunMode): any run that's
-- the whole custom route makes it "only", any run on your route "with", else "off".
function DW.ModeOf(modes)
    local mode = "off"
    for _, m in ipairs(modes or {}) do
        if m == "only" then return "only" end
        if m == "with" then mode = "with" end
    end
    return mode
end

-------------------------------------------------------------------------------
-- Run tracker (Z-Flow port, ZFlow/UI/DungeonTracker.lua): the bosses killed
-- this visit (ENCOUNTER_END, kept with the run in nav.dungeonIn) and your run
-- times here (nav.dungeonTimes, learned by Dungeons.lua). The quests are the
-- list below, as before.
-------------------------------------------------------------------------------

-- Pure: minutes as words ("1 hour 5 minutes", "40 minutes").
function DW.TimeText(minutes)
    if type(minutes) ~= "number" or minutes < 0 then return nil end
    local m = math.floor(minutes + 0.5)
    local h = math.floor(m / 60)
    m = m % 60
    local hours = h == 1 and "1 hour" or (h .. " hours")
    local mins = m == 1 and "1 minute" or (m .. " minutes")
    if h == 0 then return mins end
    if m == 0 then return hours end
    return hours .. " " .. mins
end

-- Pure: the bosses line. kills: names in kill order, or nil (not in this
-- dungeon now: no line).
function DW.KillsText(kills)
    if type(kills) ~= "table" then return nil end
    if #kills == 0 then return "No boss killed yet this visit." end
    return string.format("Bosses killed (%d): %s", #kills, table.concat(kills, ", "))
end

-- Pure: the run-time line from a { avg, n, last } record.
function DW.TimesText(rec)
    if type(rec) ~= "table" or not rec.avg then return "Last run here: time not known yet." end
    local parts = {}
    if rec.last then parts[#parts + 1] = "Last run here: " .. DW.TimeText(rec.last) .. "." end
    local n = rec.n or 1
    parts[#parts + 1] = string.format("Your runs here: about %s (%s).", DW.TimeText(rec.avg),
        n == 1 and "1 run" or (n .. " runs"))
    return table.concat(parts, " ")
end

-- The lines for dungeon `key`: kills only while you're in it.
function DW.RunsText(key)
    local nav = ns.db and ns.db.nav or {}
    local inn = nav.dungeonIn
    local lines = {}
    if inn and inn.key == key and not inn.left then
        lines[#lines + 1] = DW.KillsText(inn.kills or {})
    end
    lines[#lines + 1] = DW.TimesText(nav.dungeonTimes and nav.dungeonTimes[key])
    return table.concat(lines, "  ")
end

local killWatch = CreateFrame("Frame")
pcall(killWatch.RegisterEvent, killWatch, "ENCOUNTER_END")
killWatch:SetScript("OnEvent", function(_, _, _, name, _, _, success)
    name = ns.api.Safe(name)
    if success ~= 1 or type(name) ~= "string" then return end
    local inn = ns.db and ns.db.nav and ns.db.nav.dungeonIn
    if not (inn and inn.key and not inn.left) then return end
    inn.kills = inn.kills or {}
    for _, k in ipairs(inn.kills) do if k == name then return end end
    inn.kills[#inn.kills + 1] = name
    local shown = _G.FlowDungeonWindow
    if shown and shown:IsShown() then pcall(DW.Refresh, DW) end
end)

-------------------------------------------------------------------------------
-- The rows, from a dungeon's quest list (D:QuestList)
-------------------------------------------------------------------------------

-- { { id, name, level, state, kind, icon, sub, lines, point, pointNote } }:
-- everything a row shows, and where a click on it goes (its giver, or the
-- giver of the first quest of its chain you don't have — the menu rows'
-- own click, DungeonQuests.lua). Done quests aren't rows (see above).
function DW.RowsFor(run)
    local D, DQ = ns.dungeons, ns.dungeonQuests
    if not (D and DQ and run) then return {} end
    local level = UnitLevel("player")
    local fin = {}
    for _, q in ipairs(ns.quests and ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        if q.complete then fin[q.id] = true end
    end
    local rows = {}
    for _, e in ipairs(run.list or {}) do
        local kind = DQ.Kind(e, fin[e.id], level, D.LEVEL_ABOVE)
        if kind ~= "done" then
            local who = D.QuestInfo(e.id)
            local goFor
            if kind == "get" then
                goFor = e.id
            elseif kind == "chain" then
                local steps = {}
                if type(e.info) == "table" then steps = e.info end
                for _, st in ipairs(steps) do
                    if not st.inLog then goFor = st.id break end
                end
            end
            local point, pointNote
            if goFor and D.GiverPoint then
                point = D.GiverPoint(goFor)
                if point then
                    local g = D.QuestInfo(goFor)
                    local giver = g.giver
                    if not giver then giver = "Quest giver" end
                    pointNote = giver .. ": " .. tostring(g.name or e.name)
                end
            end
            local lines = { tostring(e.name or who.name or ("quest " .. tostring(e.id)))
                .. (e.level and string.format(" (level %d)", e.level) or ""), DQ.WORDS[kind] or "" }
            local asks = D.QuestText and D.QuestText(e.id)
            if asks and asks ~= "" then lines[#lines + 1] = asks end
            for _, l in ipairs(DQ.Next(e, kind, who, D.QuestInfo, level)) do lines[#lines + 1] = l end
            if point then lines[#lines + 1] = "Click: your waypoint goes to who gives "
                .. (goFor == e.id and "it." or "the first of those.") end
            local row = { id = e.id, name = e.name or who.name, level = e.level, state = e.state, kind = kind,
                icon = DQ.ICONS[kind], wing = e.wing, giver = who.giver, zone = who.zone, item = who.item,
                chain = D.ChainOf(e.id), note = DW.NoteOf(e), lines = lines, point = point, pointNote = pointNote }
            row.sub = DW.SubLine(row)
            rows[#rows + 1] = row
        end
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
DW.RIGHT_X = 256       -- where the right side starts
DW.LEFT_ROW_H = 32     -- name and levels, then the counts
DW.COUNT_PASS = 6      -- dungeons counted a pass (D:QuestList each), so opening the window doesn't hitch
DW.counts = {}         -- [dungeon key] = { gen, c }: the left list's counts, until the runs are worked out again
-- The map icon on each dungeon: the game's own world-map picture.
DW.MAP_ICON = "Interface\\WorldMap\\WorldMap-Icon"
DW.ON_ROUTE_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function build()
    local f = CreateFrame("Frame", "FlowDungeonWindow", UIParent)
    f:SetSize(DW.RIGHT_X + 466, 490)
    f:SetFrameStrata("HIGH")   -- (it was hidden behind the Dungeon Map; clicking either raises it)
    f:SetPoint("CENTER", 0, 20)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)   -- (the panels' ground, either skin)
    f.head = ns.theme:TitleBar(f, "Flow Dungeon Quests", "Interface\\Icons\\INV_Misc_Map_01")
    f:EnableMouse(true)
    ns.db.nav = ns.db.nav or {}
    local p = ns.db.nav.dungeonWindowPoint
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, setmetatable({}, { __newindex = function(_, key, v)
        if key == "point" then ns.db.nav.dungeonWindowPoint = v end end }), true)
    tinsert(UISpecialFrames, "FlowDungeonWindow")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)
    f.closeButton = close

    -- The left: a search box, then the dungeons.
    f.searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.searchLabel:SetPoint("TOPLEFT", 10, -32)
    f.searchLabel:SetText("Dungeons")
    f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search:SetSize(DW.LEFT_W + 4, 20)
    f.search:SetPoint("TOPLEFT", 14, -50)
    f.search:SetAutoFocus(false)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnTextChanged", function(self)
        DW.searchText = self:GetText() or ""
        DW:Refresh()
    end)
    f.listScroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.listScroll:SetPoint("TOPLEFT", 10, -78)
    f.listScroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", DW.LEFT_W + 30, 10)
    f.listChild = CreateFrame("Frame", nil, f.listScroll)
    f.listChild:SetSize(DW.LEFT_W, 100)
    f.listScroll:SetScrollChild(f.listChild)
    f.listRows = {}

    -- The right: the picked dungeon's name and whole count, its tally, this run, the route choices, its quests.
    local x = DW.RIGHT_X
    f.summary = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.summary:SetPoint("TOPLEFT", x, -32)
    f.summary:SetPoint("TOPRIGHT", -12, -32)
    f.summary:SetJustifyH("LEFT")
    f.summary:SetWordWrap(false)
    f.tally = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.tally:SetPoint("TOPLEFT", x, -50)
    f.tally:SetPoint("TOPRIGHT", -12, -50)
    f.tally:SetJustifyH("LEFT")
    f.tally:SetWordWrap(false)
    -- (0.35.933) This trip's run, on its own line under the whole dungeon's count.
    f.runLine = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.runLine:SetPoint("TOPLEFT", x, -64)
    f.runLine:SetPoint("TOPRIGHT", -12, -64)
    f.runLine:SetJustifyH("LEFT")
    f.runLine:SetWordWrap(false)
    -- (0.35.933) The dungeon on your route: the three choices of its menu (D.MODES), one of them ticked.
    f.modes = {}
    for i, m in ipairs(ns.dungeons and ns.dungeons.MODES or {}) do
        local b = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        b:SetSize(20, 20)
        if i == 1 then b:SetPoint("TOPLEFT", x - 3, -76) else b:SetPoint("LEFT", f.modes[i - 1].label, "RIGHT", 10, 0) end
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.label:SetPoint("LEFT", b, "RIGHT", 1, 0)
        b.label:SetText(m.text)
        b.mode = m.key
        b.tip = m.tip
        b:SetScript("OnClick", function(self)
            if not DW:SetMode(self.mode) then DW:Refresh() end   -- (nothing to plan: the tick goes back)
        end)
        b:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.label:GetText(), 1, 0.82, 0)
            GameTooltip:AddLine(self.tip, 1, 1, 1, true)
            if self.mode == "only" then
                GameTooltip:AddLine("A dungeon in wings: the first wing at your level.", 0.7, 0.7, 0.7, true)
            end
            if not self:IsEnabled() then
                GameTooltip:AddLine("Nothing to plan here at your level now.", 1, 0.5, 0.25, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.modes[i] = b
    end
    f.questScroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    -- (Z-Flow port) bosses killed this visit and your run times here, under the route choices.
    f.runs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.runs:SetPoint("TOPLEFT", x, -100)
    f.runs:SetPoint("TOPRIGHT", -12, -100)
    f.runs:SetJustifyH("LEFT")
    f.runs:SetWordWrap(false)
    f.questScroll:SetPoint("TOPLEFT", x, -116)
    f.questScroll:SetPoint("BOTTOMRIGHT", -30, 46)
    f.questChild = CreateFrame("Frame", nil, f.questScroll)
    f.questChild:SetSize(424, 100)
    f.questScroll:SetScrollChild(f.questChild)
    f.headers, f.rows = {}, {}

    -- The pathing: the entrance on your arrow. (0.35.933: "Plan the run" is "With my questing" above now.)
    f.showMap = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.showMap:SetSize(140, 22)
    f.showMap:SetPoint("BOTTOMLEFT", x, 14)
    f.showMap:SetText("Show on map")
    f.showMap:SetScript("OnClick", function() DW:ShowOnMap() end)
    -- The same dungeon's inside: Flow Dungeon Map.
    f.mapButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.mapButton:SetSize(140, 22)
    f.mapButton:SetPoint("LEFT", f.showMap, "RIGHT", 8, 0)
    f.mapButton:SetText("Flow Dungeon Map")
    f.mapButton:SetScript("OnClick", function() DW:OpenMap() end)
    f.mapButton:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Flow Dungeon Map")
        GameTooltip:AddLine("The inside of this dungeon: the game's map of it (or Flow's plan), its bosses and their loot.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.mapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Stay current while it's open: a run prepared elsewhere, a quest
    -- handed in, the index finishing.
    local acc = 0
    ns.perf.SetOnUpdate(f, function(_, dt)
        acc = acc + dt
        if acc < 1 then return end
        acc = 0
        if DW:Signature() ~= DW.shownGen then DW:Refresh() end
    end)
    f:Hide()
    return f
end

-- What the window's contents turn on: the runs' generation, the dirty
-- flag, what's prepared, and the pick. Redraw when it moves.
function DW:Signature()
    local D = ns.dungeons
    if not D then return "" end
    local keys = ""
    local ok, list = pcall(D.PreparedKeys, D)
    if ok then keys = table.concat(list, ",") end
    local dirty = ""
    if D.dirty then dirty = "!" end
    return (D.gen or 0) .. "|" .. dirty .. "|" .. keys .. "|" .. tostring(DW.selected)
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
    -- (0.35.933) A tick when the dungeon is on your route (With my questing, or the custom route).
    b.onRoute = b:CreateTexture(nil, "ARTWORK")
    b.onRoute:SetSize(12, 12)
    b.onRoute:SetPoint("TOPLEFT", 3, -3)
    b.onRoute:SetTexture(DW.ON_ROUTE_ICON)
    b.onRoute:Hide()
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", 4, -3)
    b.name:SetWidth(DW.LEFT_W - 72)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.range = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.range:SetPoint("TOPRIGHT", -24, -3)
    -- (0.35.933) Its whole count: "2 of 4 done · 1 in log · 2 to get".
    b.counts = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.counts:SetPoint("TOPLEFT", 4, -17)
    b.counts:SetWidth(DW.LEFT_W - 8)
    b.counts:SetJustifyH("LEFT")
    b.counts:SetWordWrap(false)
    b.counts:SetTextColor(0.65, 0.65, 0.65)
    -- (0.35.933) The map icon: Flow Dungeon Map on this dungeon, without picking it first (0.35.928's opener).
    b.mapIcon = CreateFrame("Button", nil, b)
    b.mapIcon:SetSize(18, 18)
    b.mapIcon:SetPoint("TOPRIGHT", -3, -1)
    b.mapIcon:SetNormalTexture(DW.MAP_ICON)
    b.mapIcon:SetHighlightTexture(DW.MAP_ICON, "ADD")
    b.mapIcon:SetScript("OnClick", function(self) DW:DungeonOnMap(self:GetParent().dungeonName) end)
    b.mapIcon:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Flow Dungeon Map", 1, 0.82, 0)
        GameTooltip:AddLine("The inside of " .. tostring(self:GetParent().dungeonName or "this dungeon")
            .. ": its map, its bosses and their loot, on the quest you need next there. Works in a fight.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b.mapIcon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        DW.selected = self.key
        DW.picked = self.key   -- (your own pick: the minimap frame's dungeon marker points at it)
        DW:Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        if not self.c then return end
        local c = self.c
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tostring(self.dungeonName), 1, 0.82, 0)
        GameTooltip:AddLine(DW.WholeText(c) .. " (its quests for you, the whole dungeon)", 1, 1, 1, true)
        if c.log > 0 then GameTooltip:AddLine(c.log .. " in your log", 1, 1, 1) end
        if c.get > 0 then GameTooltip:AddLine(c.get .. " you could get for a run at your level", 1, 1, 1) end
        if c.cant > 0 then GameTooltip:AddLine(c.cant .. " not for you", 0.6, 0.6, 0.6) end
        if self.onRoute:IsShown() then GameTooltip:AddLine("On your route.", 0.4, 0.87, 0.4) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.listRows[i] = b
    return b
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
    b.mapBtn:SetText("Map")
    b.mapBtn:SetScript("OnClick", function(self) DW:QuestOnMap(self:GetParent().row) end)
    b.mapBtn:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Flow Dungeon Map, on this quest")
        GameTooltip:AddLine("Its marks lit on the dungeon's plan, and the boss where it's done when Flow knows it. Works in a fight.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b.mapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnEnter", function(self)
        if not self.row then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        for _, l in ipairs(self.row.lines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local r = self.row
        if r and r.point and ns.waypoint then
            local note = r.pointNote
            if not note then note = r.name end
            ns.waypoint:Set(r.point.map, r.point.x, r.point.y, note)
        end
    end)
    f.rows[i] = b
    return b
end

-- (0.35.933) The dungeon's runs Flow can plan: its runs on the usual lists (D:QuestList's runKeys), and a wing at
-- your level with no quest for you (0.35.929: there for its entrance). D:Run tables, this trip's best first.
function DW.RunsOf(run)
    local D = ns.dungeons
    local out, seen = {}, {}
    if not (D and type(run) == "table") then return out end
    local function take(r)
        if r and r.key and not seen[r.key] then seen[r.key] = true; out[#out + 1] = r end
    end
    for _, key in ipairs(run.runKeys or {}) do take(D:Run(key)) end
    for _, list in ipairs({ D.empty or {}, D.lowEmpty or {} }) do
        for _, r in ipairs(list) do if r.dungeon == run.dungeon then take(r) end end
    end
    return out
end

-- Which of the three the picked dungeon is on (DW.ModeOf over its runs).
function DW:Mode(runs)
    local D = ns.dungeons
    local modes = {}
    for _, r in ipairs(runs or DW.RunsOf(DW.run)) do modes[#modes + 1] = D:RunMode(r.key) end
    return DW.ModeOf(modes)
end

-- (0.35.933) A route choice clicked: the menu's own switch (D:SetRunMode) for each of the dungeon's runs; "Clear
-- custom route, add this dungeon" for its first (the best at your level), since the custom route is then that one
-- run. -> false when there's nothing to plan.
function DW:SetMode(mode)
    local D = ns.dungeons
    local runs = DW.RunsOf(DW.run)
    if not (D and #runs > 0) then return false end
    if mode == "only" then
        D:SetRunMode(runs[1], "only")
    else
        for _, r in ipairs(runs) do D:SetRunMode(r, mode) end
    end
    DW:Refresh()
    return true
end

-- (0.35.933) The map icon on a dungeon: Flow Dungeon Map on it, through 0.35.928's opener (on your next quest there).
function DW:DungeonOnMap(name)
    if not name then return false end
    if ns.dungeonFocus and ns.dungeonFocus.Show then return ns.dungeonFocus.Show(name) end
    if ns.dungeonMap and ns.dungeonMap.Show then ns.dungeonMap:Show(name) return true end
    return false
end

-- Your log's finished quests: { [id] = true }.
local function finishedInLog()
    local fin = {}
    for _, q in ipairs(ns.quests and ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        if q.complete then fin[q.id] = true end
    end
    return fin
end

-- (0.35.933) A dungeon's whole count for the left list, kept until the runs are worked out again (D.gen), or nil
-- when it isn't counted yet. count: count it now (D:QuestList) if it isn't.
local function countOf(key, fin, level, count)
    local D = ns.dungeons
    local gen = D.gen or 0
    local k = DW.counts[key]
    if k and k.gen == gen then return k.c end
    if not count then return nil end
    local list = D:QuestList(key)
    if not list then return nil end
    local c = DW.WholeCounts(list.list, fin, level)
    DW.counts[key] = { gen = gen, c = c }
    return c
end

-- The dungeons on your route now: { [dungeon key] = true }, from the runs prepared (the custom route's are too).
local function onRouteSet()
    local D = ns.dungeons
    local out = {}
    local ok, keys = pcall(D.PreparedKeys, D)
    for _, key in ipairs(ok and keys or {}) do
        local r = D:Run(key)
        if r and r.dungeon then out[r.dungeon] = true end
    end
    return out
end

-- More dungeons to count: another pass shortly, while the window is open and you're not in a fight.
local function countLater()
    if DW.countPending or not (C_Timer and C_Timer.After) then return end
    DW.countPending = true
    C_Timer.After(0.1, function()
        DW.countPending = nil
        if frame and frame:IsShown() and not InCombatLockdown() then DW:Refresh() end
    end)
end

-- The three route choices: the one the dungeon is on ticked, all of them off when there's nothing to plan.
local function showModes(f, mode, enabled)
    for _, b in ipairs(f.modes or {}) do
        b:SetChecked(enabled and b.mode == mode)
        if enabled then b:Enable(); b.label:SetTextColor(1, 1, 1) else b:Disable(); b.label:SetTextColor(0.5, 0.5, 0.5) end
    end
end

function DW:Refresh()
    local f = frame or build()
    frame = f
    local D, DQ = ns.dungeons, ns.dungeonQuests
    DW.shownGen = DW:Signature()
    f.runLine:SetText("")
    if not (D and D.Available and D:Available()) then
        f.summary:SetText("Dungeon quests need Questie.")
        f.tally:SetText("Install or enable the Questie add-on and the quests will appear here.")
        for _, b in ipairs(f.listRows) do b:Hide() end
        for _, b in ipairs(f.headers) do b:Hide() end
        for _, b in ipairs(f.rows) do b:Hide() end
        f.showMap:Disable()
        showModes(f, nil, false)
        return
    end
    local catalog = D:Catalog()
    if not catalog then
        f.summary:SetText("Reading Questie's dungeons...")
        f.tally:SetText("")
        f.runs:SetText("")
        f.showMap:Disable()
        showModes(f, nil, false)
        return
    end
    -- The pick: what's prepared first, else the first dungeon.
    local picked
    for _, d in ipairs(catalog) do if d.key == DW.selected then picked = d break end end
    if not picked then
        local key = D:Prepared()
        local run = key and D:Run(key)
        if run then
            for _, d in ipairs(catalog) do if d.key == run.dungeon then picked = d break end end
        end
    end
    if not picked then picked = catalog[1] end
    if picked then DW.selected = picked.key end

    -- The left list, as filtered.
    -- (0.35.933) Each with its whole count, a few dungeons counted a pass (the rest say "counting..." until then),
    -- and a tick when it's on your route.
    local list = DW.FilterCatalog(catalog, DW.searchText)
    local level, fin, routed = UnitLevel("player"), finishedInLog(), onRouteSet()
    local budget = InCombatLockdown() and 0 or DW.COUNT_PASS
    local uncounted = false
    local y = 0
    for i, d in ipairs(list) do
        local b = leftRow(f, i)
        b.key, b.dungeonName = d.key, d.name
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -y)
        local on = routed[d.key] == true
        b.name:SetPoint("TOPLEFT", on and 17 or 4, -3)
        if on then b.onRoute:Show() else b.onRoute:Hide() end
        b.name:SetText(d.name)
        local range = DW.RangeText(d)
        if range then b.range:SetText(range) else b.range:SetText("") end
        local had = DW.counts[d.key] and DW.counts[d.key].gen == (D.gen or 0)
        local c = countOf(d.key, fin, level, budget > 0 or (picked ~= nil and d.key == picked.key))
        if c == nil then uncounted = true elseif not had then budget = budget - 1 end
        b.c = c
        b.counts:SetText(c and DW.LeftLine(c) or "counting...")
        if picked and d.key == picked.key then b.sel:Show() else b.sel:Hide() end
        b:Show()
        y = y + DW.LEFT_ROW_H
    end
    for i = #list + 1, #f.listRows do f.listRows[i]:Hide() end
    f.listChild:SetSize(DW.LEFT_W, math.max(y, 100))
    if uncounted then countLater() end
    if not picked then
        f.summary:SetText("No dungeon picked.")
        f.tally:SetText("Pick a dungeon on the left.")
        showModes(f, nil, false)
        f.runs:SetText("")
        return
    end

    local run = D:QuestList(picked.key)
    if not run then
        f.summary:SetText("Reading " .. picked.name .. "...")
        f.tally:SetText("")
        f.runs:SetText("")
        f.showMap:Disable()
        showModes(f, nil, false)
        return
    end
    DW.run = run
    local rows = DW.RowsFor(run)
    -- (0.35.933) The whole dungeon's count on the top line, this trip's run on its own line under the tally.
    f.summary:SetText(DW.SummaryText(run.name, DQ and DQ.Levels(run.list), DW.WholeCounts(run.list, fin, level)))
    local tally = ""
    local ok, dqRows = pcall(DQ.Rows, run)
    if ok then tally = DQ.Tally(dqRows) end
    f.tally:SetText(tally)
    local runs = DW.RunsOf(run)
    f.runLine:SetText(DW.RunText(runs))
    showModes(f, DW:Mode(runs), #runs > 0)
    f.runs:SetText(DW.RunsText(picked.key))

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

-- "Flow Dungeon Map": the picked dungeon's inside, in the other window.
function DW:OpenMap()
    local run = DW.run
    if ns.dungeonFocus then return ns.dungeonFocus.Show(run and run.name or nil) end   -- (on your next quest there, 0.35.928)
    if ns.dungeonMap and ns.dungeonMap.Show then ns.dungeonMap:Show(run and run.name or nil) end
end

-- (0.35.928) A quest's Map button: Flow Dungeon Map on the picked dungeon, on that quest.
function DW:QuestOnMap(row)
    local run = DW.run
    if not (row and run and run.name) then return false end
    if ns.dungeonFocus then return ns.dungeonFocus.Show(run.name, row.id, row.name) end
    if ns.dungeonMap and ns.dungeonMap.Show then ns.dungeonMap:Show(run.name) end
    return true
end

function DW:Show(arg)
    local f = frame or build()
    frame = f
    if type(arg) == "string" and arg ~= "" then
        local D = ns.dungeons
        local catalog = D and D:Catalog()
        if catalog then
            local want = arg:lower()
            for _, d in ipairs(catalog) do
                if tostring(d.name):lower():find(want, 1, true) then DW.selected = d.key break end
            end
        end
    end
    DW:Refresh()
    -- (Shown, or brought forward when it's open and refilled from another window: Windows.lua.)
    if f:IsShown() and ns.windows then ns.windows.Refilled(f) else f:Show() end
end
DW._Frame = function() return frame end

ns.commands.dungeonwindow = function(arg) DW:Show(arg) end
ns:Register("help", "dungeonwindow", { order = 40, title = "Flow Dungeon Quests", lines = {
    "/flow dungeonwindow [name] - every dungeon's quests: in your log, to pick up before you go, starting inside, later. "
        .. "Each dungeon's whole count (2 of 4 done, in your log, to get) and a map icon for Flow Dungeon Map; for the one "
        .. "picked, this run's count, Off my route / With my questing / Clear custom route, add this dungeon, "
        .. "Show on map, and Flow Dungeon Map for its inside.",
} })
