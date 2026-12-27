-- Flow Settings in a window of Flow's own, for a fight (26.52.78).
--
-- Flow Settings is a page in the game's Options (Settings.lua). "Let's just allow all flow windows to be open in
-- combat" (26.51.47), and the page was asked for in a fight too, through Settings.OpenToCategory. That runs the
-- game's protected OpenSettingsPanel: on 27 Dec taint.log had it blocked, with Flow blamed. So in a fight the
-- same page opens here instead: a plain Flow window with a page of its own (S.UseBody, S.StandInOwn). The game's
-- Options frame, and the page that hangs on it, are never touched, moved or read. Out of a fight Flow Settings
-- opens in the game's Options as before, and closes this window if it's still up.

local _, ns = ...
local S = ns.settings

S.OWN_SIZE = { 640, 620 }   -- (the page is 580 wide, its scroll bar 28 more)
S.OWN_NOTE = "The game's Options can't be opened by an add-on in a fight, so Flow's settings are here until it's over."

local win
local function build()
    local f = CreateFrame("Frame", "FlowSettingsWindow", UIParent)
    f:SetSize(S.OWN_SIZE[1], S.OWN_SIZE[2])
    f:SetPoint("CENTER", 0, 30)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Settings", "Interface\\Icons\\INV_Misc_Gear_01")
    local p = ns.db.settings and ns.db.settings.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.settings end, "point"), true)
    tinsert(UISpecialFrames, "FlowSettingsWindow")   -- Escape closes it
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's can't close it in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", 12, 8); f.note:SetPoint("BOTTOMRIGHT", -12, 8)
    f.note:SetJustifyH("LEFT"); f.note:SetWordWrap(false)
    f.note:SetText(S.OWN_NOTE)
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 6, -(ns.theme.TITLE_H + 2))
    f.body:SetPoint("BOTTOMRIGHT", -6, 24)
    f:Hide()
    return f
end

-- The window, when it was made (the tests).
function S.OwnWindow() return win end

function S.CloseOwn()
    if win and win:IsShown() then win:Hide() end
end

-- Pure: where on a page a section asked for by name stands ("suggest", "windows", or a topic's key), its y; nil: not on it.
function S.SectionTop(page, section)
    if not (page and section) then return nil end
    if section == "suggest" then return page.suggestTop end
    local top = page.groupTop or {}
    if section == S.COG_PAGE then return top.onwindow end
    return top[section]
end

-- Opens Flow Settings in the window, at `section` when given. -> true
function S.OpenOwn(section)
    if not win then
        win = build()
        S.UseBody(win.body)
        win:SetScript("OnShow", function() S.StandInOwn(true) end)
        win:SetScript("OnHide", function() S.StandInOwn(false) end)
    end
    win:Show()
    local page = S.StandInOwn(true)
    local top = S.SectionTop(page, section)
    if section and not top then   -- (a topic's name, on a page filed by when you use them: the other way has it)
        local other = S.ShowPage("subject")
        top = S.SectionTop(other, section)
        page = top and other or S.ShowPage(S.Filing())
    end
    S.Refresh()
    if top then S.ScrollPageTo(page, top) end
    return true
end
