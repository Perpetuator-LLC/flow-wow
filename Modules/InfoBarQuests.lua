-------------------------------------------------------------------------------
-- Flow - InfoBarQuests.lua (26.53.254)
-- How full your quest log is, on Flow Top Bar.
--
-- "I keep having to open my quest log just to see how many I have out of the total. If it showed me 32 out of 40, that'd be
-- exactly what I need. And if you click it, it opens the quest log."
--
-- The count is ns.quests:LogCount(), the one the route plans by. Amber at the slots where Flow stops taking new quests
-- (LeanLog.lua), red with none left. A click opens Flow Quest Log. Shift-click opens WoW's own, which Flow may not do itself
-- (it would block the map's buttons in a later fight): a secure button over the item passes that click to the game's Quest
-- Log button (Nav/MapOpen.lua), so not in a fight; there your key for it is said.
-- It's read again when the game says your log changed, never on a timer.
-------------------------------------------------------------------------------

local _, ns = ...
local IB = ns.infoBar
local IQ = {}
ns.infoBarQuests = IQ

IQ.ID = "quests"
IQ.NAMED = 6   -- quests named under Ctrl

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------
-- -> n, max, free; nil: not a count
local function count(v)
    local n, max = type(v) == "table" and v.n, type(v) == "table" and v.max
    if type(n) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
    return n, max, math.max(0, max - n)
end
-- "full" | "nearly" | nil
function IQ.State(n, max)
    if n >= max then return "full" end
    return ns.leanLog.Nearly(max - n, max) and "nearly" or nil
end
function IQ.Text(v)
    local n, max = count(v)
    if not n then return nil end
    local s, state = n .. "/" .. max, IQ.State(n, max)
    if state then return IB.Hex(state == "full" and ns.theme.bad or ns.theme.arrow) .. s .. "|r" end
    return s
end
-- The tooltip under the count. c: questReady (how many are ready to hand in; nil: not known), questDrops (the quests Flow Quest Log
-- would drop, as it last read them; nil: it hasn't), ctrl
function IQ.Lines(v, c)
    local n, max, free = count(v)
    if not n then return {} end
    local state, out = IQ.State(n, max), {}
    if c.questReady then out[1] = c.questReady .. " ready to hand in" end
    if state == "full" then out[#out + 1] = "No free slot: hand one in or drop one to take another"
    else out[#out + 1] = free .. " free slot" .. (free == 1 and "" or "s") .. (state and ": nearly full" or "") end
    local drops = c.questDrops or {}
    if #drops > 0 and c.ctrl then
        out[#out + 1] = "Flow would drop:"
        for i = 1, math.min(#drops, IQ.NAMED) do out[#out + 1] = "  " .. drops[i] end
        if #drops > IQ.NAMED then out[#out + 1] = "  and " .. (#drops - IQ.NAMED) .. " more, in Flow Quest Log" end
    elseif #drops > 0 then out[#out + 1] = "Ctrl: the " .. #drops .. " Flow would drop" end
    return out
end
IQ.LOG = "WoW's quest log"
function IQ.Tip(fight, key)
    local own = "Shift-click: " .. IQ.LOG
    if fight then own = key and (IQ.LOG .. " in a fight: press " .. key) or (IQ.LOG .. ": not from here in a fight") end
    return "Click: Flow Quest Log, again to close it. " .. own .. ". Right-click: this item's options"
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- -> { n, max }; false while the game hasn't read your log yet (nothing stands on the bar then)
function IQ.Read()
    if not ns.routeReady.LogIn() then return false end
    local n, max = ns.quests:LogCount()
    return { n = n, max = max }
end
-- What only the tooltip needs, worked out as it opens.
function IQ.Hover(c)
    c.ctrl, c.questReady, c.questDrops = ns.hands.Ctrl(), nil, ns.questReview.WouldDrop()
    local ok, done = pcall(ns.questHeld.Finished)
    if not ok then return end
    c.questReady = 0
    for _ in pairs(done) do c.questReady = c.questReady + 1 end
end
function IQ.SayKey() ns:Print(IB.NAME .. ": " .. IB.MapWords(InCombatLockdown(), ns.mapOpen.LogKey(), IQ.LOG)) end
function IQ.Click()
    -- (Only what the secure button can't do comes here with Shift: in a fight, or in a game without that button.)
    if ns.hands.Shift() then return IQ.SayKey() end
    ns.questReview:Toggle()
end

ns:Register("infoBarItem", IQ.ID, { name = "Quests", icon = { "Interface\\Icons\\INV_Misc_Note_01", "Interface\\Icons\\INV_Misc_Note_05" }, order = 25,
    alias = { "quest", "questlog", "log" },
    events = { "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" },
    read = IQ.Read, value = IQ.Text,
    parts = function(v) if v == false then return {} end end,
    detail = function(v) local n, max = count(v); if n then return "Quests: " .. n .. " of " .. max .. " in your log" end end,
    hover = IQ.Hover, extra = IQ.Lines,
    click = IQ.Click,
    arm = function(btn) return IB.ArmOver(btn, "quests", { shift = true, shown = ns.mapOpen.LogShown, failed = IQ.SayKey }) end,
    clickTip = function() return IQ.Tip(InCombatLockdown(), ns.mapOpen.LogKey()) end,
    lines = function() return { ns.quests.CountLine(), ns.mapOpen.ToggleLine(true) } end })
