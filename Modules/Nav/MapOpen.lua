-- Opening the world map (or the quest log) from a Flow link, without Flow's
-- code running the map.
--
-- Flow never calls the game's map or quest-log functions (ToggleWorldMap,
-- ShowUIPanel, QuestMapFrame_OpenToQuestDetails...): run from add-on code
-- they taint the map, and in a later fight the map's own buttons are blocked
-- (0.35.47). So "Show on map" on a step card could only say "press M".
--
-- The way round it: the game has its own buttons that open those windows
-- (the zone name over the minimap opens the map; the Quest Log button on the
-- menu bar opens the log). A secure button of Flow's, laid exactly over the
-- link while the mouse is on it, passes your click on to that button
-- (type = "click"), so the game opens its window itself, untainted. Flow's
-- part (select the quest, highlight the step) runs before and after.
--
-- The secure button is never a child of the card nor anchored to it (that
-- would make the card protected, and it couldn't open or close in a fight):
-- it sits on the screen at the link's place, worked out when the mouse
-- comes over the link. In a fight it's hidden and the link does what it
-- always did.
--
-- (26.52.22) The "log" kind is the step card's quest link with Ctrl held: one Ctrl+click opens the
-- game's quest log on the quest's full text (see "The quest log, on a quest's text" below).
--
--   ns.mapOpen.Arm(link, "map" | "log", before, after, questID, stepMap) -> armed?
--   ns.mapOpen.Disarm()
--
-- (26.53.208) Something with clicks, a tooltip and a drag of its own (Flow Top Bar's zone) hands in opts, the eighth argument:
--   closes = true        armed with the map open too: there the same click closes it
--   ctrl = true          the map is Ctrl + the left button (else the left button); shift = true: Shift + the left button
--   shown()              is its window open? (nil: the map)
--   click(button)        every other click
--   failed()             the click went to the game's button and the map stayed as it was
--   enter(), leave()     the mouse on the secure button, and off it
--   drag = { start, stop }   dragging it (nil: it can't be)

local _, ns = ...
local O = {}
ns.mapOpen = O

-- The game's own buttons, by window: the first that exists is used.
O.BUTTONS = {
    map = { "MinimapCluster.ZoneTextButton", "MinimapZoneTextButton", "MiniMapWorldMapButton" },
    log = { "QuestLogMicroButton", "MinimapCluster.ZoneTextButton", "MinimapZoneTextButton", "MiniMapWorldMapButton" },
    quests = { "QuestLogMicroButton" },   -- (26.53.254: the quest log as a whole, opened and closed: Flow Top Bar's Quests)
}

-- The game's button for a window (and its path), or nil. env: the tests' own.
function O.Target(kind, env)
    local GB = ns.gameButtons
    if not GB then return nil end
    return GB.Find({ frames = O.BUTTONS[kind] or {} }, env)
end

-- Pure: can the link be armed now? Not in a fight (a secure button can't be
-- placed then), not when the window is already open (the game's button would
-- close it), and only with a button of the game's to pass the click to.
function O.CanArm(inCombat, windowOpen, target)
    return (not inCombat and not windowOpen and target ~= nil) and true or false
end

-- Is the world map up? Only reads (and the tests stand in for it, never for the map).
function O.MapShown() return WorldMapFrame and WorldMapFrame:IsShown() and true or false end
-- Your key for the world map, and for the quest log, short, or nil.
local function keyFor(what)
    local key = GetBindingKey and GetBindingKey(what)
    return key and ns.keyNames.Short(key) or nil
end
function O.MapKey() return keyFor("TOGGLEWORLDMAP") end
function O.LogKey() return keyFor("TOGGLEQUESTLOG") end
-- Pure: is this click on a link with opts the map's (or whatever window it opens)?
function O.IsMapClick(button, ctrl, opts, shift)
    return button == "LeftButton" and (ctrl or not opts.ctrl) and (shift and not ctrl or not opts.shift) and true or false
end
-- The diagnostics' line for those links: the zone's, or the quest log's.
function O.ToggleLine(quests)
    local t, who, window = O.toggled, "zone", "the map"
    if quests then t, who, window = O.toggledLog, "quests", "WoW's quest log" end
    if not t then return who .. ": no click passed to the game's " .. (quests and "Quest Log" or "zone") .. " button this session" end
    return string.format("%s: %d click(s) passed to %s, %s stayed as it was %d time(s)", who, t.passed, tostring(t.path), window, t.failed)
end

-- Pure: where the button goes, in the screen's own units: the link's place
-- with a pixel to spare all round. left, bottom, width, height: the link's;
-- scale: the link's scale over the screen's.
function O.Rect(left, bottom, width, height, scale)
    if not (left and bottom and width and height) then return nil end
    scale = scale or 1
    return left * scale - 1, bottom * scale - 1, width * scale + 2, height * scale + 2
end

-- "Can 'Show on map' open the zone the step is in?" (0.35.306). Flow can't
-- turn the game's map to another zone itself (0.35.49: the map's own buttons
-- were blocked in a later fight), so it would have to pass your click to one
-- of the map's own controls that does: a zone list at its top, its row of
-- parent maps, or the quest's line beside it (which on newer clients turns
-- the map to the quest's zone). Which of those WoW: Forever has isn't known
-- yet, so /flow buttons (and the diagnostics) say, before any of it is used.
O.ZONE_CONTROLS = {
    "WorldMapZoneDropDown", "WorldMapContinentDropDown", "WorldMapZoomOutButton",
    "WorldMapFrame.ZoneDropDown", "WorldMapFrame.ContinentDropDown", "WorldMapFrame.NavBar",
}

-- The ones this client has, by path. env: the tests' own.
function O.ZoneControls(env)
    local GB, out = ns.gameButtons, {}
    if not GB then return out end
    for _, path in ipairs(O.ZONE_CONTROLS) do
        if GB.Resolve(path, env) then out[#out + 1] = path end
    end
    return out
end

-- What's laid over the map (its overlayFrames: on newer clients the zone list
-- and the row of parent maps are among them). Most have no name, so each
-- also gives a few of its own functions, which say what it is. Only reads.
-- map: the tests' own.
function O.MapOverlays(map)
    if map == nil then map = WorldMapFrame end
    local list = map and type(map.overlayFrames) == "table" and map.overlayFrames or {}
    local out = {}
    for i, f in ipairs(list) do
        local okN, name = pcall(function() return f:GetDebugName() end)
        local okT, kind = pcall(function() return f:GetObjectType() end)
        local fns = {}
        for k, v in pairs(f) do
            if type(k) == "string" and type(v) == "function" then fns[#fns + 1] = k end
        end
        table.sort(fns)
        while #fns > 6 do table.remove(fns) end
        out[#out + 1] = string.format("%s %s [%s]", (okT and kind) or "?", (okN and name) or ("#" .. i), table.concat(fns, " "))
    end
    return out
end

-- Pure: what the map did after a click passed to a quest's line. from, to:
-- the zone names before and after (nil when unknown).
function O.TurnText(questID, from, to)
    if not (from and to) then return string.format("a click passed to quest %s's line: the map's zone wasn't readable", tostring(questID)) end
    if from == to then return string.format("a click passed to quest %s's line: the map stayed on %s", tostring(questID), from) end
    return string.format("a click passed to quest %s's line: the map turned from %s to %s", tostring(questID), from, to)
end

-- The map's own bar of parent maps ("World > Kalimdor > The Barrens"), found
-- on WoW: Forever by the 0.35.306 look (WorldMapFrame.NavBar). Its buttons
-- are the game's: a click passed to one makes the game turn its map there,
-- untainted. So "Show on map" for a step in another zone can do this much
-- (0.35.331, "it needs to open to the right zone"): the first click opens
-- the map, as before, on the zone you're in; a second click on the same link
-- goes to the bar's button for the nearest map both zones are on (the
-- continent), where the step's dot shows. The zone itself is then one click
-- on the map, the game's own. (Straight to the zone would need Flow to turn
-- the map, which is what breaks its buttons in a later fight.)
-- Pure: a map and its parents, nearest first. info(id) -> { parentMapID }.
function O.Ancestors(mapID, info)
    local out, seen = {}, {}
    while mapID and mapID ~= 0 and not seen[mapID] and #out < 8 do
        out[#out + 1] = mapID
        seen[mapID] = true
        local i = info and info(mapID)
        mapID = type(i) == "table" and i.parentMapID or nil
    end
    return out
end
-- Pure: the bar's button to pass a click to, and the map it leads to. nil
-- when the map shown is the step's own or one it lies on (nothing to turn).
--   navList: the bar's buttons ({ id } or { data = { id } }), the first is "home"
function O.NavPick(stepMap, shownMap, navList, info)
    if not (stepMap and shownMap) then return nil end
    local lineage = O.Ancestors(stepMap, info)
    for _, id in ipairs(lineage) do
        if id == shownMap then return nil end
    end
    for _, id in ipairs(lineage) do
        for _, b in ipairs(navList or {}) do
            local bid = b.id or (type(b.data) == "table" and b.data.id) or nil
            if bid == id then return b, id end
        end
    end
    -- (No map in common on the bar: all the way out.)
    local home = navList and navList[1]
    if home then return home, home.id or (type(home.data) == "table" and home.data.id) or nil end
    return nil
end
-- Pure: what a click passed to the bar did.
function O.NavText(name, from, to)
    if not (from and to) then return string.format("a click passed to the map's bar (%s): the map's zone wasn't readable", tostring(name)) end
    if from == to then return string.format("a click passed to the map's bar (%s): the map stayed on %s", tostring(name), from) end
    return string.format("a click passed to the map's bar (%s): the map turned from %s to %s", tostring(name), from, to)
end
-- Pure: the words shown while a second click is ready.
function O.FollowText(kind, navName)
    if kind == "log" then return "Ctrl+click again: this quest's full text" end
    return "Click again: zoom the map out to " .. (navName or "where this step is")
end
local function mapName(id)
    local info = id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    return info and info.name or (id and ("map " .. tostring(id))) or nil
end
-- The bar's button for a step on `stepMap`, with the map open. -> button, name
function O.NavTarget(stepMap)
    local bar = WorldMapFrame and WorldMapFrame.NavBar
    local list = bar and type(bar.navList) == "table" and bar.navList or nil
    if not (stepMap and list) then return nil end
    local okS, shown = pcall(function() return WorldMapFrame:GetMapID() end)
    if not okS then return nil end
    local b, id = O.NavPick(stepMap, shown, list, C_Map and C_Map.GetMapInfo)
    if not b then return nil end
    return b, mapName(id) or "the world"
end

-- The zone the map shows, by name, or nil. Only reads.
local function mapZone()
    local ok, id = pcall(function() return WorldMapFrame:GetMapID() end)
    local info = ok and id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    return info and info.name or (ok and id and tostring(id)) or nil
end


-------------------------------------------------------------------------------
-- The quest's section in the log, opened (0.35.391)
--
-- "I click Select in quest log ... half the time everything's collapsed and
-- I have to click like 4 things to get to it." The link's second click goes
-- to the quest's own line in the game's list, and a quest under a collapsed
-- section has no line: the link gave up and you were left to open the
-- section, find the quest and click it. Flow now opens the section first.
-- That's the game's own quest log call (ExpandQuestHeader), not a map or
-- panel function, so the map stays untainted: the game redraws its list
-- itself when the log changes.
-------------------------------------------------------------------------------
-- Pure: where a quest is in the log.
--   n: entries; info(i) -> { isHeader, isCollapsed, questID } or nil
-- -> its section's index (nil: none), is that section collapsed, is the quest
--    listed at all, the collapsed sections' indexes (last first)
function O.HeaderFor(n, info, questID)
    local header, collapsed, found = nil, false, false
    local shut = {}
    local mine, mineShut
    for i = 1, n or 0 do
        local e = info(i)
        if type(e) == "table" then
            if e.isHeader then
                header, collapsed = i, e.isCollapsed and true or false
                if collapsed then table.insert(shut, 1, i) end
            elseif e.questID == questID and questID ~= nil then
                found, mine, mineShut = true, header, collapsed
            end
        end
    end
    return mine, mineShut or false, found, shut
end
-- Pure: the sections to open, last first (so the earlier indexes still hold).
function O.ToExpand(header, collapsed, found, shut)
    if found then return (header and collapsed) and { header } or {} end
    return shut or {}       -- (not listed: it's under one of the collapsed ones)
end

local function logEntry(i)
    if C_QuestLog and C_QuestLog.GetInfo then
        local ok, e = pcall(C_QuestLog.GetInfo, i)
        if ok and type(e) == "table" then return e end
    end
    if GetQuestLogTitle then
        local ok, _, _, _, isHeader, isCollapsed, _, _, questID = pcall(GetQuestLogTitle, i)
        if ok then return { isHeader = isHeader, isCollapsed = isCollapsed, questID = questID } end
    end
    return nil
end
local function logCount()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local ok, n = pcall(C_QuestLog.GetNumQuestLogEntries)
        if ok and type(n) == "number" then return n end
    end
    if GetNumQuestLogEntries then
        local ok, n = pcall(GetNumQuestLogEntries)
        if ok and type(n) == "number" then return n end
    end
    return 0
end

-- Opens the section a quest is under, when it's collapsed. -> how many it opened
function O.ExpandFor(questID)
    if not questID then return 0 end
    -- (26.52.22) In a fight the game would redraw its open list and map at once: left alone.
    if InCombatLockdown() then O.lastExpand = string.format("quest %s: in a fight, left as it was", tostring(questID)) return 0 end
    local expand = ExpandQuestHeader or (C_QuestLog and C_QuestLog.ExpandQuestHeader) or nil
    local header, collapsed, found, shut = O.HeaderFor(logCount(), logEntry, questID)
    local list = O.ToExpand(header, collapsed, found, shut)
    if #list == 0 then
        O.lastExpand = string.format("quest %s: %s", tostring(questID), found and "its section was open already" or "not in the log's list, and no section is collapsed")
        return 0
    end
    if not expand then
        O.lastExpand = string.format("quest %s: %d section(s) to open, but this client has no call to open one", tostring(questID), #list)
        return 0
    end
    local n = 0
    for _, i in ipairs(list) do
        local ok = pcall(expand, i)
        if ok then n = n + 1 end
    end
    O.lastExpand = string.format("quest %s: opened %d collapsed section(s) (%s)", tostring(questID), n, found and "its own" or "it wasn't listed, so every collapsed one")
    ns:Log("buttons", "quest log link: " .. O.lastExpand)
    return n
end

local overlay

-- keepPress: a Ctrl+click on a quest link is half way (pressed, not let go yet): it's finished first.
-- (The card can close, or Ctrl come up, between the two.)
function O.Disarm(keepPress)
    if keepPress and overlay and overlay.pressed and overlay:IsShown() then return end
    if overlay and overlay:IsShown() and not InCombatLockdown() then overlay:Hide() end
    if overlay then
        overlay.pressed, overlay.wasShown = nil, nil
        overlay.link, overlay.before, overlay.after = nil, nil, nil
        overlay.kind, overlay.questArg, overlay.stepMap, overlay.navName, overlay.follow = nil, nil, nil, nil, nil
        overlay.opts = nil
    end
end

-- (26.53.214) A menu's row (link.menuRow, StepMenu.lua) keeps its colour and stays lit instead, with its own tooltip.
local function look(link, hover)
    if link and link.menuRow then
        if hover then link:LockHighlight() else link:UnlockHighlight() end
        if not hover and GameTooltip:IsOwned(link) then GameTooltip:Hide() end
        return
    end
    if not (link and link.text) then return end
    if hover then link.text:SetTextColor(1, 1, 1) else link.text:SetTextColor(0.35, 0.7, 1) end
    if ns.nav and ns.nav.ClickCursor then ns.nav:ClickCursor(hover) end
end

-------------------------------------------------------------------------------
-- The quest log, on a quest's text (26.52.22)
--
-- "It would be nice to have the same on Open in Flow Quest Log: hold Ctrl and it opens WoW's own quest
-- log, where the quest's full text is." The game has one call for that, and Flow may not make it (it
-- would taint the map). The game's own buttons take two clicks: the Quest Log button opens the list,
-- then the quest's line in the list opens its text. A press and its release are two clicks to a secure
-- button when it's told which of them to act on (its useOnKeyDown attribute), so one Ctrl+click does both:
--   the press     the log closed: the game's Quest Log button. The game folds the sections of other zones
--                 as its log opens, so the quest's is unfolded then (it redraws its list a moment later).
--   the release   the quest's own line, so the game opens its text.
-- A release that finds no line yet (a very quick click) leaves the log open on its list; the next Ctrl+click
-- goes to the line. Which button is right is worked out at each half (O.LogStep), never assumed.
--
-- Its line is clicked only when nothing of an add-on's is in what the game reads from it (O.LineOf):
-- a click passed to a line an add-on has touched would open the text in the add-on's name, and block the
-- map's buttons in a later fight. Then the list stays open and the player clicks the line.
--
-- Only Ctrl + the left button does it: the secure button has "ctrl-type1" and no "type", so a plain
-- click on it does nothing of the game's (and is passed on to the link, if the news that Ctrl came
-- up was missed).
-------------------------------------------------------------------------------
-- Is the game's quest log on the screen? (The map can be open without it.)
function O.LogShown()
    return (WorldMapFrame and WorldMapFrame:IsShown() and QuestMapFrame and QuestMapFrame:IsVisible()) and true or false
end
-- The quest whose text the game's log shows, or nil (its list).
function O.TextShown()
    local d = QuestMapFrame and QuestMapFrame.DetailsFrame
    if not (d and d.IsVisible and d:IsVisible()) then return nil end
    return d.questID
end
-- The game's button that opens its log. With the map open and no log beside it, only the Quest Log
-- button will do (the others open and close the map).
function O.LogButton()
    if WorldMapFrame and WorldMapFrame:IsShown() then
        local GB = ns.gameButtons
        if not GB then return nil end
        return GB.Find({ frames = { "QuestLogMicroButton" } })
    end
    return O.Target("log")
end
-- The quest's line in the game's list, and how it is: "there" | "none" | "touched" (by which add-on).
function O.LineOf(questID)
    local ok, b = pcall(O.QuestButton, questID)
    if not (ok and b) then return nil, "none" end
    local clean, who = true, nil
    if issecurevariable then clean, who = issecurevariable(b, "questID") end
    if not clean then return b, "touched", who end
    return b, "there"
end
-- Pure: what one half of a Ctrl+click passes the click to: "open" (the game's Quest Log button), "line"
-- (the quest's line), or nil (nothing), and why nothing.
--   half: "press" | "release"; shown: the log is on the screen now; was: it was when you pressed;
--   line: "there" | "none" | "touched"
function O.LogStep(half, shown, was, line)
    if half == "press" then
        if shown then return nil, "the log is open: its line on the release" end
        return "open"
    end
    if not shown then
        if was then return nil, "the log closed in between" end
        return "open"      -- (the press didn't open it: the release does)
    end
    if line == "there" then return "line" end
    return nil, line == "touched" and "an add-on has touched its line in the list" or "its line wasn't in the list yet"
end
-- Pure: the diagnostics' words for the last Ctrl+click on a quest link.
--   r: { quest, armed, why, used = { ... }, shown, text }
function O.LogText(r)
    if not r then return "no Ctrl+click on a quest link this session" end
    local s = string.format("last Ctrl+click on a quest link (quest %s): ", tostring(r.quest))
    if not r.armed then
        s = s .. "not armed (" .. tostring(r.why or "?") .. "), quest selected and the way to its log said in chat"
    else
        s = s .. "armed, " .. (#(r.used or {}) > 0 and ("passed to " .. table.concat(r.used, ", then ")) or "passed to nothing")
        if r.why then s = s .. " (" .. r.why .. ")" end
    end
    if r.shown == nil then return s end
    return s .. (r.shown and ("; the log is open on " .. (r.text and ("quest " .. tostring(r.text) .. "'s text"
        .. (r.text ~= r.quest and " (another quest)" or "")) or "its list")) or "; the log isn't open")
end
-- The link did it without the secure button. why: O.whyNot when it couldn't be armed.
function O.NotArmed(questID, why)
    O.lastLog = { quest = questID, armed = false, why = why or O.whyNot or "the mouse wasn't on it when Ctrl went down", shown = O.LogShown(), text = O.TextShown() }
    ns:Log("buttons", O.LogText(O.lastLog))
end
local function ctrlHeld() return ns.nav and ns.nav.CtrlHeld and ns.nav.CtrlHeld() or false end

-- What the secure button answers to. "map": any click, on the game's own choice of press or release.
-- "log": Ctrl + left only, each half pointed as it comes.
-- opts: the left button, with Ctrl or whatever is held, always on the release (a press may be the start of a drag).
local function answerTo(b, kind, opts)
    local log = kind == "log"
    b:SetAttribute("type", not log and not opts and "click" or nil)
    b:SetAttribute("ctrl-type1", (log or opts and opts.ctrl) and "click" or nil)
    b:SetAttribute("shift-type1", opts and opts.shift and "click" or nil)
    b:SetAttribute("*type1", opts and not (opts.ctrl or opts.shift) and "click" or nil)
    b:SetAttribute("type1", nil)
    local onPress
    if opts then onPress = false end
    b:SetAttribute("useOnKeyDown", onPress)
end
local function isOpen(o) return (o.shown or O.MapShown)() end
-- After a click on a link with opts. It stays armed: the next one closes the map again.
local function optsPost(self, button, down)
    local o = self.opts
    if down or self.dragged or not (button == "LeftButton" or button == "RightButton") then return end
    if not O.IsMapClick(button, ns.hands.Ctrl(), o, ns.hands.Shift()) then
        O.Disarm()   -- (first: what its own click opens may lie under it)
        if o.click then pcall(o.click, button) end
        return
    end
    if o.leave then pcall(o.leave) end
    local key = self.kind == "quests" and "toggledLog" or "toggled"
    local t = O[key] or { passed = 0, failed = 0 }
    O[key] = t
    t.passed, t.path = t.passed + 1, self.path
    if isOpen(o) == self.wasOpen then
        t.failed = t.failed + 1
        ns:Log("buttons", "a click on Flow Top Bar passed to " .. tostring(self.path) .. ": its window stayed " .. (self.wasOpen and "open" or "closed"))
        if o.failed then pcall(o.failed) end
    end
end
-- Points one half of a Ctrl+click at the game's button for it. (Out of a fight only.)
local function pointHalf(self, half)
    local line, state, who = O.LineOf(self.questArg)
    local step, why = O.LogStep(half, O.LogShown(), self.wasShown, state)
    local target, name
    if step == "open" then target, name = O.LogButton()
    elseif step == "line" then target, name = line, "the quest's line in the log" end
    if step == "open" and not target then why = "no Quest Log button of the game's found" end
    self:SetAttribute("useOnKeyDown", half == "press")
    self:SetAttribute("clickbutton", target)
    -- (Ctrl let go before the mouse button: this release still finishes what Ctrl+press began.)
    self:SetAttribute("type1", half == "release" and "click" or nil)
    local r = O.lastLog
    if target then r.used[#r.used + 1] = tostring(name) .. " on the " .. half end
    if half == "release" then
        r.why = why and (why .. (who and (": " .. tostring(who)) or "")) or nil
        if step == "line" then self.zoneBefore = mapZone() end
    end
end
local function logPre(self, button, down)
    if button ~= "LeftButton" then return end
    if down then
        if not ctrlHeld() then   -- (Ctrl came up unseen: it's a plain click on the link)
            local link = self.link
            O.Disarm()
            if link and link.Click then link:Click() end
            return
        end
        self.pressed, self.wasShown = true, O.LogShown()
        O.lastLog = { quest = self.questArg, armed = true, used = {} }
        if self.before then pcall(self.before) end
        pointHalf(self, "press")
    elseif self.pressed then
        pointHalf(self, "release")
    else
        self:SetAttribute("clickbutton", nil)
    end
end
-- The mouse still on the link with Ctrl held, and its text not open: the next Ctrl+click is made ready.
local function logAgain(link, before, after, questID)
    if InCombatLockdown() or not ctrlHeld() or O.TextShown() == questID then return end
    if not (link.IsVisible and link:IsVisible() and link:IsMouseOver()) then return end
    local ok, armed = pcall(O.Arm, link, "log", before, after, questID)
    if not (ok and armed and overlay and O.LogShown()) then return end
    look(link, true)
    local _, state = O.LineOf(questID)
    ns.nav.LinkTipAt(link, overlay)
    GameTooltip:AddLine(state == "there" and O.FollowText("log") or "Click the quest's name in WoW's quest log for its full text", 1, 1, 1, true)
    GameTooltip:Show()
end
local function logPost(self, button, down)
    if button ~= "LeftButton" or not self.pressed then return end
    if down then
        -- The game has opened its log and folded other zones' sections: the quest's is unfolded, for its
        -- line to be there on the release.
        if O.LogShown() and not O.LineOf(self.questArg) then pcall(O.ExpandFor, self.questArg) end
        return
    end
    local link, before, after, questID, r = self.link, self.before, self.after, self.questArg, O.lastLog
    if self.zoneBefore then O.lastTurn = O.TurnText(questID, self.zoneBefore, mapZone()); O.navAt = GetTime(); self.zoneBefore = nil end
    r.shown, r.text = O.LogShown(), O.TextShown()
    ns:Log("buttons", O.LogText(r))
    if r.shown then O.used = (O.used or 0) + 1 end
    look(link, false)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    O.Disarm()
    if after then pcall(after, r.text == questID and "text" or (r.shown and "list" or "closed")) end
    if link and r.text ~= questID and C_Timer and C_Timer.After then
        C_Timer.After(0.15, function() logAgain(link, before, after, questID) end)
    end
end

local function build()
    local b = CreateFrame("Button", "FlowMapOpener", UIParent, "SecureActionButtonTemplate")
    b:SetFrameStrata("TOOLTIP")
    -- (The game acts on the press or the release, by its own setting: both.)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:Hide()
    b:SetScript("OnEnter", function(self)
        if self.opts then
            if self.opts.enter and not self.dragging then pcall(self.opts.enter) end
            return
        end
        look(self.link, true)
        if self.link and self.link.Tip and (self.kind == "log" or self.link.menuRow) then pcall(self.link.Tip, self) end
    end)
    b:SetScript("OnLeave", function(self)
        if self.opts then
            if self.opts.leave then pcall(self.opts.leave) end
            if not self.dragging then O.Disarm() end   -- (what's dragged moves from under it; it has to hear the end of the drag)
            return
        end
        look(self.link, false)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        O.Disarm()
    end)
    b:SetScript("OnDragStart", function(self)
        local d = self.opts and self.opts.drag
        if not d or InCombatLockdown() then return end
        self.dragging, self.dragged = d, true
        for _, a in ipairs({ "*type1", "ctrl-type1", "shift-type1" }) do self:SetAttribute(a, nil) end   -- (letting go is no click)
        if self.opts.leave then pcall(self.opts.leave) end
        pcall(d.start)
    end)
    b:SetScript("OnDragStop", function(self) if self.dragging then O.Disarm() end end)
    -- (However the drag ends, a fight starting too: what's dragged is let go.)
    b:SetScript("OnHide", function(self)
        local d = self.dragging
        self.dragging = nil
        if d then pcall(d.stop) end
    end)
    -- Flow's part: before the game opens its window (each click event), and
    -- once after (on the release, when the window has opened either way).
    b:SetScript("PreClick", function(self, button, down)
        if InCombatLockdown() then return end
        if self.opts then self.wasOpen = isOpen(self.opts) return end
        if self.kind == "log" then return logPre(self, button, down) end
        if down and self.navName then self.zoneBefore = mapZone() end
        if down and self.before then pcall(self.before) end
    end)
    b:SetScript("PostClick", function(self, button, down)
        if self.opts then return optsPost(self, button, down) end
        if self.kind == "log" then return logPost(self, button, down) end
        if down then return end
        local after, link = self.after, self.link
        local kind, before, questArg, stepMap, follow = self.kind, self.before, self.questArg, self.stepMap, self.follow
        if self.navName then O.lastNav = O.NavText(self.navName, self.zoneBefore, mapZone()); O.navAt = GetTime(); self.zoneBefore = nil end
        look(link, false)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        O.Disarm()
        if after then pcall(after) end
        O.used = (O.used or 0) + 1
        -- The window is open now: with the mouse still on the link, the next
        -- click is made ready (the map's bar), and said so.
        -- (Once: the click after that is the link's own again.)
        if link and not follow and C_Timer and C_Timer.After then
            C_Timer.After(0.15, function()
                if InCombatLockdown() or not (link.IsVisible and link:IsVisible() and link:IsMouseOver()) then return end
                local ok, armed = pcall(O.Arm, link, kind, before, after, questArg, stepMap, true)
                if ok and armed and overlay then
                    look(link, true)
                    GameTooltip:SetOwner(overlay, "ANCHOR_TOP"); ns.TipOwn(GameTooltip, overlay)
                    GameTooltip:AddLine(O.FollowText(kind, overlay.navName), 1, 1, 1, true)
                    GameTooltip:Show()
                end
            end)
        end
    end)
    return b
end
O._Overlay = function() return overlay end   -- (tests)

-- The quest's own line in the game's quest log (the list beside the map),
-- or nil: a click on it opens the quest's details, the game's way. frame:
-- the tests' own list.
function O.QuestButton(questID, frame)
    if frame == nil then frame = QuestScrollFrame end
    local pool = frame and frame.titleFramePool
    if not (questID and pool and pool.EnumerateActive) then return nil end
    for b in pool:EnumerateActive() do
        if b.questID == questID then return b end
    end
    return nil
end

-- questID (the "log" link): the quest whose text a Ctrl+click opens; the button is laid over the link
-- while Ctrl is held, and each half of the click is pointed as it comes (above).
-- stepMap (the "map" link): with the map already open on a zone the step
-- isn't in, the click goes to the map's own bar (O.NavTarget).
-- follow: this is the second click made ready after the first.
-- opts: a link with clicks of its own (at the top of this file).
function O.Arm(link, kind, before, after, questID, stepMap, follow, opts)
    if overlay and overlay.dragging then return false end
    local fight = InCombatLockdown() and true or false
    local target, path = O.Target(kind)
    local open = (opts and opts.shown or O.MapShown)()
    local navName
    if kind == "log" then
        O.whyNot = nil
        if not questID then O.whyNot = "no quest"
        elseif fight then O.whyNot = "in a fight"
        elseif not (O.LogShown() or O.LogButton()) then O.whyNot = "no Quest Log button of the game's found" end
        if O.whyNot then return false end
        path = "the game's Quest Log button, then the quest's line"
    else
        if open and stepMap and not fight then
            local okN, b, name = pcall(O.NavTarget, stepMap)
            if not (okN and b) then return false end   -- (the map shows the step already, or has no such bar)
            target, path, open, navName = b, "the map's own bar: " .. tostring(name), false, name
        end
        if not O.CanArm(fight, open and not (opts and opts.closes), target) then return false end
    end
    local s = link:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y, w, h = O.Rect(link:GetLeft(), link:GetBottom(), link:GetWidth(), link:GetHeight(), s)
    if not x then O.whyNot = "the link has no place on the screen yet" return false end
    overlay = overlay or build()
    overlay:ClearAllPoints()
    overlay:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    overlay:SetSize(w, h)
    answerTo(overlay, kind, opts)
    if opts and opts.drag then overlay:RegisterForDrag("LeftButton") else overlay:RegisterForDrag() end
    overlay.opts, overlay.path, overlay.dragged = opts, path, nil
    overlay:SetAttribute("clickbutton", kind ~= "log" and target or nil)
    overlay.pressed, overlay.wasShown, overlay.zoneBefore = nil, nil, nil
    overlay.link, overlay.before, overlay.after = link, before, after
    overlay.kind, overlay.questArg, overlay.stepMap, overlay.navName, overlay.follow = kind, questID, stepMap, navName, follow and true or nil
    O.lastPath = path
    overlay:Show()
    return true
end
-- Is the secure button over this link now?
function O.ArmedOn(link) return (overlay and overlay:IsShown() and overlay.link == link) and true or false end

-- A fight starts: the secure button goes (it can't be moved or hidden once
-- the fight is on), and the link is the plain one again.
ns:On("PLAYER_REGEN_DISABLED", function()
    if overlay and overlay:IsShown() then overlay:Hide() end
    O.Disarm()
end)

-- /flow buttons also says which of the game's buttons these links use.
function O.Lines()
    local out = {}
    for _, kind in ipairs({ "map", "log" }) do
        local _, path = O.Target(kind)
        out[#out + 1] = string.format("%s link: %s", kind == "map" and "\"Show on map\"" or "\"Open in WoW's quest log\" (Ctrl)",
            path and ("opens it through " .. path) or "no button of the game's found (it says which key to press)")
    end
    out[#out + 1] = O.LogText(O.lastLog)
    out[#out + 1] = string.format("opened a window through them %d time(s) this session", O.used or 0)
    local zc = O.ZoneControls()
    out[#out + 1] = "the map's own controls for other zones: " .. (#zc > 0 and table.concat(zc, ", ") or "none of the known ones")
    local okO, ov = pcall(O.MapOverlays)
    out[#out + 1] = "laid over the map: " .. ((okO and #ov > 0) and table.concat(ov, "; ") or (okO and "nothing" or ("unreadable: " .. tostring(ov))))
    out[#out + 1] = "the quest log's sections: " .. ((ExpandQuestHeader or (C_QuestLog and C_QuestLog.ExpandQuestHeader)) and "Flow can open a collapsed one" or "this client has no call to open one")
        .. (O.lastExpand and ("; last: " .. O.lastExpand) or "")
    if O.lastTurn then out[#out + 1] = O.lastTurn end
    if O.lastNav then out[#out + 1] = O.lastNav end
    if O.lastOpened then out[#out + 1] = "last opened: " .. O.lastOpened end
    if O.lastTurned then out[#out + 1] = string.format("turned while open %d time(s); last: %s", O.turns or 0, O.lastTurned) end
    if ns.mapTips and ns.mapTips.last then out[#out + 1] = "a tooltip from the map last opened " .. ns.mapTips.last .. " it" end
    local bar = WorldMapFrame and WorldMapFrame.NavBar
    out[#out + 1] = "the map's bar of parent maps: " .. ((bar and type(bar.navList) == "table") and (#bar.navList .. " button(s)") or "no list of buttons")
    return out
end

-------------------------------------------------------------------------------
-- (0.35.695) "Every time I hit map, it's opening the map of the continent, not of the zone." Flow
-- never chooses which map the world map shows (it calls none of the map's own functions: they taint
-- it). The game picks the map you're on; when it doesn't know where you are, it falls back to the
-- continent. Which of those happened isn't known from outside the game, so each time the map opens
-- Flow notes what it opened on, what the game says you're on, and where the game's pin is.
-------------------------------------------------------------------------------
-- Pure: the note. shown, you, pin: map numbers (nil: none); kind(map) -> "continent" | "zone" | ...
function O.OpenedLine(shown, you, pin, kind)
    kind = kind or function() return nil end
    local why
    if shown and you and shown == you then why = "your own map"
    elseif not you then why = "the game didn't say which map you're on, so it fell back"
    elseif pin and shown == pin then why = "the map of the game's pin, not yours"
    else why = "another map than yours" end
    return string.format("the world map opened on %s (%s), you on %s, the pin on %s: %s",
        tostring(shown), tostring(kind(shown) or "?"), tostring(you), tostring(pin), why)
end
local KINDS = { [0] = "cosmic", [1] = "world", [2] = "continent", [3] = "zone", [4] = "dungeon", [5] = "micro", [6] = "orphan" }
local function kindOf(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and KINDS[info.mapType] or nil
end
-- (0.35.697) The note above showed the map opening on your own zone both times, and a look at the
-- screen four seconds later found it on Mulgore (you in Stonetalon). So it turns after it opens, and
-- Flow didn't turn it (its one way, a click passed to the map's bar, is logged as "a click passed").
-- Each turn while the map is open is now noted with what the mouse was over at that moment: the map
-- itself (you clicked or scrolled it), something else (another add-on or the game), or nothing.
-- Pure: the note. from, to: map numbers; mouse: the frame's name under the mouse (nil: none).
function O.TurnedLine(from, to, mouse, kind, recentFlow)
    kind = kind or function() return nil end
    local who
    if recentFlow then who = "Flow passed a click to the map's bar just before"
    elseif not mouse then who = "the mouse was over nothing: not a click of yours"
    elseif mouse:find("WorldMapFrame", 1, true) or mouse:find("Canvas", 1, true) then who = "the mouse was over the map (" .. mouse .. "): a click or a scroll of yours, likely"
    else who = "the mouse was over " .. mouse .. ": not the map itself" end
    return string.format("the world map turned from %s (%s) to %s (%s) while open: %s",
        tostring(from), tostring(kind(from) or "?"), tostring(to), tostring(kind(to) or "?"), who)
end
local function mouseName()
    local f = ns.UnderMouse()[1]
    if not f or f == WorldFrame then return nil end
    local ok, name = pcall(function() return f.GetDebugName and f:GetDebugName() or f:GetName() end)
    return ok and name or "a frame with no name"
end
local wasShown, shownMap = false, nil
local watch = CreateFrame("Frame")
ns.perf.SetOnUpdate(watch, function()
    local shown = WorldMapFrame and WorldMapFrame:IsShown() or false
    local okS, map = false, nil
    if shown then okS, map = pcall(function() return WorldMapFrame:GetMapID() end) end
    map = okS and map or nil
    if shown and not wasShown then
        local you = C_Map and C_Map.GetBestMapForUnit and ns.api.Safe(C_Map.GetBestMapForUnit("player")) or nil
        local pin = ns.gamePin and ns.gamePin.Pin and ns.gamePin.Pin()
        O.lastOpened = O.OpenedLine(map, you, pin and pin.map, kindOf)
        ns:Log("map", O.lastOpened)
    elseif shown and map and shownMap and map ~= shownMap then
        O.lastTurned = O.TurnedLine(shownMap, map, mouseName(), kindOf, O.navAt and GetTime() - O.navAt < 1)
        O.turns = (O.turns or 0) + 1
        if O.turns <= 30 then ns:Log("map", O.lastTurned) end
    end
    shownMap = shown and map or nil
    wasShown = shown
end, 0.2)
