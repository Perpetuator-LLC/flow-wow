-------------------------------------------------------------------------------
-- Flow - Quests/ForNowWindow.lua
-- Flow Drop for Now: the quests that could wait, a tick each, and one button for all that are ticked (ForNow.lua decides).
--
-- A row says why the quest can wait, what dropping it loses and who gives it again. One with something to lose starts
-- unticked. Those that stay are listed under them, grey, with the reason. It opens from the line in chat, from Flow Quest
-- Log and with /flow fornow; nothing opens it by itself.
-------------------------------------------------------------------------------

local _, ns = ...
local FN = ns.forNow
local W = {}
ns.forNowWindow = W

W.ROWS, W.ROW_H, W.WIDTH = 9, 34, 520
W.TOP = 62           -- under the title bar: the two lines on top
W.NOTE = "Flow drops the ticked ones and puts each back on your route when it's time. A dropped quest can't be put back: you take it again from who gives it."
W.EMPTY = "No quest in your log can wait now: each is finished, or there's something of it to do."
W.NO_TIP = { "No thanks", "Keeps them all. Flow won't offer these again by itself." }
W.FIGHT = "After the fight: then press it again."

local frame, drawn
W.list, W.ticked, W.offset = {}, {}, 0

-- Pure: a row's second line.
function W.Under(c)
    if c.no then return "Stays: " .. c.no end
    return (c.lost and ("|cffff8040You lose " .. c.lost .. ".|r ") or "Nothing to lose. ")
        .. string.format("Again from %s%s.", tostring(c.giver or "its giver"), c.giverZone and (", " .. c.giverZone) or "")
end
-- Pure: the ticked ones of a list.
function W.Picked(list, ticked)
    local out = {}
    for _, c in ipairs(list) do if c.ok and ticked[c.id] then out[#out + 1] = c end end
    return out
end

local function build()
    local f = CreateFrame("Frame", "FlowDropForNow", UIParent)
    f:SetSize(W.WIDTH, ns.theme.TITLE_H + W.TOP + W.ROWS * W.ROW_H + 46)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Drop for Now", "Interface\\Icons\\INV_Misc_Note_02")
    local p = ns.db.questReview.forNowPoint
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.questReview end, "forNowPoint"), true)
    tinsert(UISpecialFrames, "FlowDropForNow")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 8)); f.note:SetPoint("RIGHT", -12, 0)
    f.note:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, W.ROWS do
        local c = ns.ui.Check(f, { onClick = function(self) W.Tick(self.quest) end })
        c:SetPoint("TOPLEFT", 10, -(ns.theme.TITLE_H + W.TOP + (i - 1) * W.ROW_H))
        c.under = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        c.under:SetPoint("TOPLEFT", c, "BOTTOMLEFT", ns.ui.CHECK + ns.ui.CHECK_GAP, 3)
        c.under:SetWidth(W.WIDTH - 60); c.under:SetJustifyH("LEFT"); c.under:SetWordWrap(false)
        f.rows[i] = c
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) W.offset = W.offset - delta; W.Paint() end)
    f.go = ns.theme.PanelButton(f, "Drop for now", 150, 22)
    f.go:SetPoint("BOTTOMLEFT", 12, 12)
    f.go:SetScript("OnClick", function() W.Go() end)
    f.no = ns.theme.PanelButton(f, "No thanks", 100, 22)
    f.no:SetPoint("LEFT", f.go, "RIGHT", 6, 0)
    f.no:SetScript("OnClick", function() FN.No(W.list); f:Hide() end)
    ns.TipOnHover(f.no, W.NO_TIP)
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:SetPoint("BOTTOMRIGHT", -12, 17)
    f:Hide()
    return f
end

function W.Paint()
    local f, list = frame, W.list
    drawn = list
    W.offset = math.max(0, math.min(W.offset, #list - W.ROWS))
    f.note:SetText(#list > 0 and W.NOTE or W.EMPTY)
    for i, row in ipairs(f.rows) do
        local c = list[i + W.offset]
        row.quest = c
        row:SetShown(c ~= nil)
        if c then
            local words = string.format("%s%s  |cff999999%s|r", tostring(c.title), c.level and string.format(" (%d)", c.level) or "", c.words)
            row:Put(words, W.WIDTH - 24, c.ok and W.ticked[c.id], { tostring(c.title), c.words, W.Under(c) }, c.ok)
            row.under:SetText(W.Under(c))
        end
    end
    local n = #W.Picked(list, W.ticked)
    f.go:SetText(n > 0 and string.format("Drop for now (%d)", n) or "Drop for now")
    f.go:SetEnabled(n > 0)
    f.no:SetShown(FN.Count(list) > 0)
    f.more:SetText(#list > W.ROWS and string.format("%d-%d of %d: scroll", W.offset + 1, math.min(#list, W.offset + W.ROWS), #list) or "")
end
function W.Tick(c)
    if not (c and c.ok) then return end
    W.ticked[c.id] = not W.ticked[c.id] or nil
    W.Paint()
end
-- Drop for now: the ticked ones, in this one click.
function W.Go()
    if InCombatLockdown() then ns:Print(W.FIGHT) return 0 end
    local n = FN.Drop(W.Picked(W.list, W.ticked))
    frame:Hide()
    return n
end

-- Opens it on the quests that could wait now. only: one quest's number: that one ticked and no other.
function W.Show(only)
    frame = frame or build()
    local ok, list = pcall(FN.Now)
    if not ok then ns:Log("quests", "drop for now: " .. tostring(list)); list = {} end
    W.list, W.ticked, W.offset = list, {}, 0
    for i, c in ipairs(list) do
        if c.ok and (only == c.id or only == nil and c.tick) then W.ticked[c.id] = true end
        if only == c.id then W.offset = i - 1 end
    end
    frame:Show()
    W.Paint()
    return frame
end
function W._Frame() return frame end   -- (tests)
-- (A self-test that opens it has quests of its own in it: open with yours before, it's open with yours after.)
ns:Register("testAside", "Flow Drop for Now's list", { of = function() return W end, keep = { "list", "ticked", "offset" } })
ns:Register("testAside", "Flow Drop for Now", {
    take = function() return frame ~= nil and frame:IsShown() end,
    back = function(was)
        if not frame then return end
        if frame:IsShown() ~= was then frame:SetShown(was) end
        if was and drawn ~= W.list then W.Paint() end
    end,
})

ns:Register("menuWindow", "fornow", { label = "Drop for Now", title = "Flow Drop for Now", order = 36,
    tip = "Flow Drop for Now: the quests in your log that can wait. Flow remembers what you drop here and brings each back when it's time.",
    open = function() W.Show() end })
ns:Register("help", "fornow", { order = 9.5, title = "Flow Drop for Now", lines = {
    "/flow fornow - the quests in your log that can wait: too high, for a group, for a dungeon or a zone you haven't ticked",
    "Flow remembers each one you drop there, and puts it back on your route when you've the level, or tick its dungeon or zone",
    "Flow Quest Log lists them under Dropped for now: right-click one to take it again now, or to forget it",
} })
