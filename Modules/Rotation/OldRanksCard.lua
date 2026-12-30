-------------------------------------------------------------------------------
-- Flow - Rotation/OldRanksCard.lua
-- Flow Spell Ranks: what still casts an old rank, and what to do about each (26.53.71).
--
-- "If they click on the icon in the Flow Improvement, we should take them to a window where they can fix it."
--
--   Flow Spell Ranks                                                   [X]
--   Open Click Casting: Escape, Options, Key Bindings, Click Casting.
--   [icon] Alt + Left click: Mark of the Wild              [Take macro]
--          Rank 4, you know Rank 5. Put 'F Mark of the Wi' there.
--   [icon] Action Bar 1, slot 5: Healing Touch             [Put Rank 7]
--
-- A click's row holds Flow's macro for the spell (cast by name: always the best rank). Take it (the button, or drag the
-- icon), click the line it replaces in the game's Click Casting window, then Save there. That's how the game's own window
-- takes one (Blizzard_ClickBindingUI): a click on a line with a macro on the cursor puts it there and keeps the line's keys.
--
-- Flow can't open that window for you. Opened from an add-on's code its list would carry the add-on's mark, and the game
-- would refuse the Save. There is no button of the game's to press in our place either: the one in Options is only made
-- when that page is shown. So the card says the way, stands beside the window once it's open, and the game's own typed command
-- is named when the client has one.
-------------------------------------------------------------------------------

local _, ns = ...
local O = ns.oldRanks

O.ROWS, O.ROW_H, O.W = 8, 38, 430
O.CLOSE_AFTER = 5     -- seconds the card stays once nothing is left

local card

-- Pure: the card's rows, one a place. macroOf(spell) -> its macro's name, and its index when it's there.
-- -> { { kind, entry, place, title, text, button, macro, index } }
function O.Rows(list, macroOf)
    local out = {}
    for _, e in ipairs(list or {}) do
        local bars
        for _, p in ipairs(e.places) do
            local row = { kind = p.kind, entry = e, place = p, icon = e.icon }
            if p.kind == "bar" then
                -- (One row for all its slots: one click puts them all right.)
                if not bars then
                    bars = row
                    row.title = p.words .. ": " .. e.spell
                    row.text = string.format("Rank %d, you know Rank %d.", p.cast, e.best)
                    row.button = "Put Rank " .. e.best
                    out[#out + 1] = row
                else
                    bars.n = (bars.n or 1) + 1
                    bars.title = string.format("%s and %d more: %s", bars.place.words, bars.n - 1, e.spell)
                end
            elseif p.kind == "macro" then
                row.title = "Macro '" .. p.macro .. "'" .. (p.press and (" (" .. p.press .. ")") or "") .. ": " .. e.spell
                row.text = string.format("It asks for Rank %d, you know Rank %d. Type /macro and take the rank out, unless you meant it.", p.cast, e.best)
                out[#out + 1] = row
            else
                row.macro, row.index = macroOf(e.spell)
                row.title = (p.kind == "click" and p.words or "A click or a button") .. ": " .. e.spell
                row.text = string.format("Rank %d, you know Rank %d. ", p.cast, e.best)
                    .. (row.index and string.format("Put '%s' there.", row.macro) or "It needs a macro first.")
                row.button = row.index and "Take macro" or "Make macro"
                out[#out + 1] = row
            end
        end
    end
    return out
end

-- Pure: the line at the top. clicks: is a click among the rows; open: is Click Casting open; cmd: the game's typed command.
function O.Head(clicks, open, cmd)
    if not clicks then return nil end
    if open then return "Take a macro here, click the line it replaces there, then Save." end
    return "Open the game's Click Casting: Escape, Options, Key Bindings, Click Casting"
        .. (type(cmd) == "string" and cmd:find("^/") and (", or type " .. cmd) or "") .. "."
end

-- Pure: where the card stands beside the game's windows: its left and top, or nil where there's no room (it stays where it
-- is). rects: { { left, right, top } } of those open; w: the card's width; screen: the screen's.
function O.Beside(rects, w, screen)
    local right, top
    for _, r in ipairs(rects or {}) do
        if r.right and (not right or r.right > right) then right = r.right end
        if r.top and (not top or r.top > top) then top = r.top end
    end
    if not right or right + 8 + w > screen then return nil end
    return right + 8, top
end

function O.WindowOpen()
    local f = _G.ClickBindingFrame
    if type(f) ~= "table" or not f.IsShown then return false end
    local ok, shown = pcall(f.IsShown, f)
    return ok and shown and true or false
end

local function say(text) if card then card.status:SetText(text or "") end end

local FIGHT = "The game locks macros and clicks in a fight: after it."
-- Puts the row's macro on your cursor (only from a click or a drag of yours). io (tests): { pickup(index) }. -> true
function O.Take(row, io)
    if not row or not row.index then return false end
    if ns.clickCheck.InCombat() then say(FIGHT) return false end
    local ok, err = pcall(io and io.pickup or PickupMacro, row.index)
    if not ok then say("The game didn't give it: " .. tostring(err)) return false end
    if O.WindowOpen() then
        say(string.format("Now click the %s line in Click Casting, then Save.", row.kind == "click" and row.place.words or row.entry.spell))
    else
        say("Open Click Casting first, then take it again.")
    end
    return true
end
-- Makes the macro that's missing (one you deleted too: you asked). sync (tests): CC.Sync's stand-in.
function O.Make(row, sync)
    if ns.clickCheck.InCombat() then say(FIGHT) return false end
    local plan, why = (sync or ns.clickCheck.Sync)({ want = { [row.entry.spell] = true }, extra = { row.entry.spell } })
    O.Paint()
    if not plan then say("No macro made: " .. tostring(why) .. ".") return false end
    for _, e in ipairs(plan.make) do if e.spell == row.entry.spell then say("Made '" .. e.name .. "'.") return true end end
    for _, e in ipairs(plan.full) do
        if e.spell == row.entry.spell then say("No room among this character's macros: delete one you don't use (/macro), then try again.") return false end
    end
    for _, e in ipairs(plan.wait) do
        if e.spell == row.entry.spell then say("Making it would move a macro another click runs. In Click Casting, put the new rank there from the spellbook.") return false end
    end
    return false
end
function O.Press(row)
    if not row then return end
    if row.kind == "bar" then
        local _, words = O.PutOnBars(row.entry)
        O.Paint()
        say(words)
    elseif row.index then O.Take(row)
    elseif row.kind ~= "macro" then O.Make(row) end
end

local function rowTip(self)
    local row = self.row
    if not row then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(row.title, 1, 0.82, 0, true)
    GameTooltip:AddLine(row.text, 1, 1, 1, true)
    if row.index then
        GameTooltip:AddLine("Take it (or drag its icon), click the line it replaces in Click Casting, then Save there. The macro casts "
            .. row.entry.spell .. " by its name, so it stays your best rank as you learn new ones.", 0.6, 0.8, 1, true)
    elseif row.kind == "bar" then
        GameTooltip:AddLine("A click on the button puts it there.", 0.6, 0.8, 1, true)
    end
    GameTooltip:Show()
end

local function build()
    local f = CreateFrame("Frame", "FlowSpellRanks", UIParent)
    f:SetSize(O.W, 120)
    f:SetPoint("CENTER", 260, 60)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Spell Ranks", "Interface\\Icons\\INV_Misc_Book_09")
    local function saved() ns.db.clickMacros.card = ns.db.clickMacros.card or {} return ns.db.clickMacros.card end
    local p = saved().point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(saved, "point"), true)
    tinsert(UISpecialFrames, "FlowSpellRanks")
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", 2, 2)
    x:SetScript("OnClick", function() f:Hide() end)
    f.close = x
    f.top = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.top:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 8)); f.top:SetPoint("RIGHT", -12, 0)
    f.top:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, O.ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(O.ROW_H - 2)
        r.icon = CreateFrame("Button", nil, r)
        r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 0, 0)
        r.icon.tex = r.icon:CreateTexture(nil, "ARTWORK"); r.icon.tex:SetAllPoints(); r.icon.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.icon:RegisterForDrag("LeftButton")
        r.icon:SetScript("OnDragStart", function() O.Take(r.row) end)
        r.icon:SetScript("OnClick", function() O.Press(r.row) end)
        r.icon:SetScript("OnEnter", function(self) self.row = r.row; rowTip(self) end)
        r.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.go = ns.theme.PanelButton(r, "", 100)
        r.go:SetPoint("RIGHT")
        r.go:SetScript("OnClick", function() O.Press(r.row) end)
        r.go:SetScript("OnEnter", function(self) self.row = r.row; rowTip(self) end)
        r.go:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.title = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0); r.title:SetPoint("RIGHT", r.go, "LEFT", -6, 0)
        r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.text:SetPoint("RIGHT", r.go, "LEFT", -6, 0)
        r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
        f.rows[i] = r
    end
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 10); f.status:SetPoint("BOTTOMRIGHT", -12, 10)
    f.status:SetJustifyH("LEFT")
    f:SetScript("OnHide", function() GameTooltip:Hide() end)
    f:Hide()
    return f
end

-- Stands beside Click Casting (and the spellbook or macros the game opens with it) while that's open.
local function stand()
    if not O.WindowOpen() then return end
    local s, rects = UIParent:GetEffectiveScale(), {}
    for _, name in ipairs({ "ClickBindingFrame", "PlayerSpellsFrame", "MacroFrame" }) do
        local w = _G[name]
        if type(w) == "table" and w.IsShown and w:IsShown() and w:GetRight() then
            local k = w:GetEffectiveScale() / s
            rects[#rects + 1] = { right = w:GetRight() * k, top = w:GetTop() * k }
        end
    end
    local left, top = O.Beside(rects, card:GetWidth(), UIParent:GetWidth())
    if left then card:ClearAllPoints(); card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top) end
end

function O.Paint()
    if not (card and card:IsShown()) then return end
    local rows = O.Rows(O.List(), ns.clickCheck.MacroFor)
    local clicks = false
    for _, r in ipairs(rows) do if r.kind == "click" or r.kind == "seen" then clicks = true end end
    local head = #rows == 0 and "Everything of yours casts your best rank." or O.Head(clicks, O.WindowOpen(), _G.SLASH_CLICKCASTING1)
    card.top:SetText(head or "")
    local y = ns.theme.TITLE_H + 8 + (head and math.max(12, card.top:GetStringHeight() or 12) + 8 or 0)
    for i, r in ipairs(card.rows) do
        local row = rows[i]
        r.row = row
        r:SetShown(row ~= nil)
        if row then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -y); r:SetPoint("RIGHT", card, "RIGHT", -12, 0)
            r.icon.tex:SetTexture(row.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.title:SetText(row.title); r.text:SetText(row.text)
            r.go:SetShown(row.button ~= nil)
            if row.button then r.go:SetText(row.button) end
            y = y + O.ROW_H
        end
    end
    if #rows > O.ROWS then say(string.format("And %d more, as these are done.", #rows - O.ROWS))
    elseif card.wasOpen ~= O.WindowOpen() then say("") end   -- (what was said last stays until the window opens or closes)
    card.wasOpen = O.WindowOpen()
    card:SetHeight(y + 28)
    if #rows == 0 then
        local mine = {}
        card.done = mine
        ns.perf.Later(O.CLOSE_AFTER, function() if card.done == mine then card:Hide() end end)
    else
        card.done = nil
    end
end
-- Something changed, or the game's window opened: once, in a frame with room, however often it's asked.
function O.Repaint()
    if card and card:IsShown() then ns.perf.Soon("Flow Spell Ranks", function() stand(); O.Paint() end) end
end

function O.Open()
    GameTooltip:Hide()
    card = card or build()
    card:Show()
    card.wasOpen = nil
    stand()
    O.Paint()
end
function O.IsOpen() return card ~= nil and card:IsShown() end
function O.Toggle() if O.IsOpen() then card:Hide() else O.Open() end end
O._Card = function() return card end   -- (tests)

ns:Register("gameButton", "spellRanks", {
    order = 60,
    frames = { "ClickBindingFrame" },
    label = "Flow Spell Ranks",
    icon = "Interface\\Icons\\INV_Misc_Book_09",
    tip = "Your clicks and buttons that still cast an old rank, each with a macro to put there instead.",
    click = function() O.Toggle() end,
    isOpen = function() return O.IsOpen() end,
})
ns:Register("menuWindow", "spellRanks", { label = "Spell Ranks", title = "Flow Spell Ranks", order = 85,
    tip = "Flow Spell Ranks: your clicks, buttons and macros that still cast an old rank, and what to do about each.",
    open = function() O.Toggle() end })
