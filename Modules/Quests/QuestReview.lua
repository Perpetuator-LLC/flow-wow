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
            gone = ns.newQuests and ns.newQuests.Gone and ns.newQuests.Gone(q.id) or nil }
    end
    local planned = {}
    for _, s in ipairs(N and N.plan or {}) do planned[s.goal.key] = true end
    local function look(list, isBlocked)
        for _, g in ipairs(list or {}) do
            local f = facts[questOf(g.key) or -1]
            if f then
                if planned[g.key] then f.onRoute = true end
                f.cont = f.cont or contOf(g)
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

-- One row per quest: { id, title, word, why, level, cont, badge, ... }, sorted.
function QR.Rows()
    local rows = {}
    for _, f in pairs(QR.Facts()) do
        local word, why = QR.Verdict(f)
        local badge = f.dungeon and "D" or ((f.chainN or 1) > 1 and string.format("%d/%d", f.chainAt, f.chainN)) or nil
        rows[#rows + 1] = { id = f.id, title = f.title, word = word, why = why, level = f.level, cont = f.cont,
            badge = badge, complete = f.complete }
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
-------------------------------------------------------------------------------
local frame
QR.offset = 0
QR.only = nil   -- { [questID] = true }: just these (the quests left on a continent), or nil for all

local function rowTip(self)
    local r = self.row
    if not r then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(tostring(r.title) .. (r.level and string.format(" (level %d)", r.level) or ""), 1, 1, 1)
    GameTooltip:AddLine(QR.WORDS[r.word] .. ": " .. tostring(r.why), 0.85, 0.85, 0.85, true)
    if r.badge then
        GameTooltip:AddLine(r.badge == "D" and "A dungeon's quest." or ("Quest " .. r.badge:gsub("/", " of ") .. " in its quest line."), 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine("On its own: no quest comes before or after it.", 0.7, 0.7, 0.7, true)
    end
    GameTooltip:AddLine("Click: Flow Quest Line.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function build()
    local f = CreateFrame("Frame", "FlowQuestLog", UIParent)
    f:SetSize(560, 90 + QR.ROWS * QR.ROW_H)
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
    f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", 10, -32); f.sum:SetPoint("TOPRIGHT", -10, -32)
    f.sum:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, QR.ROWS do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(QR.ROW_H - 1)
        b:SetPoint("TOPLEFT", 8, -50 - (i - 1) * QR.ROW_H)
        b:SetPoint("TOPRIGHT", -8, -50 - (i - 1) * QR.ROW_H)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
        b.word = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.word:SetPoint("LEFT", 2, 0); b.word:SetWidth(72); b.word:SetJustifyH("LEFT")
        b.drop = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
        b.drop:SetSize(48, QR.ROW_H - 2)
        b.drop:SetPoint("RIGHT", 0, 0)
        b.drop:SetText("Drop")
        b.drop:SetScript("OnClick", function(self) QR.AskDrop(self:GetParent().row) end)
        b.lv = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.lv:SetPoint("RIGHT", b.drop, "LEFT", -6, 0); b.lv:SetWidth(24); b.lv:SetJustifyH("RIGHT")
        b.badge = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.badge:SetPoint("RIGHT", b.lv, "LEFT", -4, 0); b.badge:SetWidth(36); b.badge:SetJustifyH("RIGHT")
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("LEFT", b.word, "RIGHT", 4, 0); b.text:SetPoint("RIGHT", b.badge, "LEFT", -6, 0)
        b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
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
    f:Hide()
    return f
end

function QR.Paint()
    local f = frame
    if not f then return end
    local rows = {}
    for _, r in ipairs(f.list or {}) do
        if not QR.only or QR.only[r.id] then rows[#rows + 1] = r end
    end
    local n = {}
    for _, r in ipairs(f.list or {}) do n[r.word] = (n[r.word] or 0) + 1 end
    f.sum:SetText(QR.only and string.format("The quests you left behind that could be dropped: %d.", #rows)
        or string.format("%d quests: %d to do now, %d could drop, %d later, %d for a run.", #(f.list or {}),
            n.now or 0, n.drop or 0, n.later or 0, n.run or 0))
    f.all:SetShown(QR.only ~= nil)
    QR.offset = math.max(0, math.min(QR.offset or 0, #rows - QR.ROWS))
    for i = 1, QR.ROWS do
        local b, r = f.rows[i], rows[i + QR.offset]
        b.row = r
        if r then
            b.word:SetText("|c" .. (QR.COLORS[r.word] or "ffffffff") .. (QR.WORDS[r.word] or r.word) .. "|r")
            b.text:SetText(tostring(r.title) .. "  |cff888888" .. tostring(r.why) .. "|r")
            b.badge:SetText(r.badge or "")
            b.lv:SetText(r.level and tostring(r.level) or "")
            b.drop:SetShown(r.word == "drop")
            b:Show()
        else
            b:Hide()
        end
    end
end
function QR.Refresh()
    if not (frame and frame:IsShown()) then return end
    local ok, rows = pcall(QR.Rows)
    frame.list = ok and rows or {}
    if not ok then ns:Log("quests", "quest log review failed: " .. tostring(rows)) end
    QR.Paint()
end
function QR:Show(only)
    frame = frame or build()
    QR.only, QR.offset = only, 0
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
        if C_Timer.NewTicker then C_Timer.NewTicker(5, function() pcall(QR.CheckCrossed) end) end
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
    tip = "Every quest in your log with what to do with it: do now, later, for a run, or could drop (it stands on its own and is above your level).",
    isOpen = function() return frame ~= nil and frame:IsShown() end,
    click = function() QR:Toggle() end,
})

ns.commands = ns.commands or {}
ns.commands.questlog = function(arg)
    if (arg or ""):lower() == "left" then QR:Show(QR.leftOnly or {}) return end
    QR:Toggle()
end
ns:Register("help", "questlog", { order = 9, title = "Flow Quest Log", lines = {
    "/flow questlog - every quest in your log: do now, later, for a run, or could drop (the Flow Quest Log tab on the game's quest log too)",
    "/flow questlog left - the quests you left on the last continent that you could drop",
} })
