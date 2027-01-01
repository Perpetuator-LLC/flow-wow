-------------------------------------------------------------------------------
-- Flow - Nav/DungeonNotice.lua (26.52.120)
-- Flow Dungeon Reminder: "Before you leave the Library", with each thing of yours still in there. When it comes up and
-- goes is DungeonLeft.lua's; this is only the window. It opens by itself, so it never takes the keyboard, and Escape
-- doesn't close it (a press meant for something else would, for the whole visit): the X or Got it does.
-------------------------------------------------------------------------------

local _, ns = ...
local DN = {}
ns.dungeonNotice = DN

DN.WIDTH = 440
DN.MAX = 6      -- things named

-- Pure: the heading and the lines. place: "the Library"; left: DL.Left's; at: { out, back = the run can still be gone back to }.
function DN.Text(place, left, at)
    at = at or {}
    local head
    if not at.out then head = string.format("Before you leave %s:", place)
    elseif at.back then head = string.format("Something of yours is still in %s: go back in.", place)
    else head = string.format("Something of yours is still in %s:", place) end
    local lines = {}
    for i, l in ipairs(left or {}) do
        if i > DN.MAX then
            lines[#lines + 1] = string.format("and %d more (the Flow Tracker lists them)", #left - DN.MAX)
            break
        end
        lines[#lines + 1] = string.format("|cffffd200%s:|r %s%s", l.title, l.text, l.where and ("\n    |cffbbbbbb" .. l.where .. "|r") or "")
    end
    return head, lines
end

local frame
local function build()
    local f = CreateFrame("Frame", "FlowDungeonReminder", UIParent)
    f:SetSize(DN.WIDTH, 140)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Dungeon Reminder", "Interface\\Icons\\INV_Misc_Book_09")
    ns.notePlaces.Put("dungeonleft", f)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() ns.dungeonLeft.Close() end)
    f.close = close

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 14, -(ns.theme.TITLE_H + 12))
    f.title:SetPoint("RIGHT", -14, 0)
    f.title:SetJustifyH("LEFT")
    local c = ns.theme.arrow
    f.title:SetTextColor(c[1], c[2], c[3])
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
    f.text:SetPoint("RIGHT", -14, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(3)

    f.map = ns.theme.PanelButton(f, "Flow Dungeon Map", 150, 22)
    f.map:SetPoint("BOTTOMLEFT", 12, 12)
    f.map:SetScript("OnClick", function() ns.dungeonTracker.OpenMap(f.dungeon, f.quest) end)
    ns.TipOnHover(f.map, { "Flow Dungeon Map", "Opens on the first of these quests: the wing's map, its bosses and what they drop." })
    -- (26.53.33) Your next step outside and the ways to it, as in the arrow's panel (InsideView.lua).
    f.next = ns.theme.PanelButton(f, "What's next?", 130, 22)
    f.next:SetPoint("LEFT", f.map, "RIGHT", 8, 0)
    f.next:SetScript("OnClick", function() ns.insideView.Ask("reminder") end)
    ns.TipOnHover(f.next, ns.insideView.ASK_TIP)
    f.box = ns.insideView.Box(f)
    f.box:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", -2, -10)
    f.ok = ns.theme.PanelButton(f, "Got it", 90, 22)
    f.ok:SetPoint("BOTTOMRIGHT", -12, 12)
    f.ok:SetScript("OnClick", function() ns.dungeonLeft.Close() end)
    ns.TipOnHover(f.ok, { "Got it", "Closes this for as long as you're in here. The Flow Tracker keeps it marked, and /flow dungeonleft shows it again." })
    f:Hide()
    return f
end

function DN.Save()
    ns.db.tracker = ns.db.tracker or {}
    ns.db.tracker.reminder = ns.db.tracker.reminder or {}
    return ns.db.tracker.reminder
end
ns.notePlaces.Add("dungeonleft", { name = "Flow Dungeon Reminder", says = "what's left before you leave", w = DN.WIDTH, high = 140, at = { "CENTER", 0, 160 },
    tick = "Say what's left before you leave a dungeon", save = DN.Save })
function DN._Frame() return frame end

-- at: DN.Text's, and name: the dungeon's (for the map button).
function DN.Show(place, left, at)
    frame = frame or build()
    local head, lines = DN.Text(place, left, at)
    frame.dungeon, frame.quest = at and at.name, left[1] and left[1].quest
    frame.title:SetText(head)
    frame.text:SetText(table.concat(lines, "\n"))
    -- (Once you're out the arrow says it.)
    local IV = ns.insideView
    frame.next:SetShown(IV.Here() ~= nil)
    frame.next:SetEnabled(IV.job == nil)
    local box = 0
    if IV.asked == "reminder" and IV.Here() then box = IV.Fill(frame.box, DN.WIDTH - 24) else frame.box:Hide() end
    if not frame:IsShown() then frame:Show() end
    -- (As high as its words: a long place takes two lines.)
    local h = (tonumber(ns.api.Safe(frame.title:GetStringHeight())) or 16) + (tonumber(ns.api.Safe(frame.text:GetStringHeight())) or 14 * #lines)
    frame:SetHeight(ns.theme.TITLE_H + 12 + h + 8 + (box > 0 and box + 10 or 0) + 14 + 22 + 12)
end
function DN.Up() return frame ~= nil and frame:IsShown() and true or false end
function DN.Hide() if frame and frame:IsShown() then frame:Hide() end end
