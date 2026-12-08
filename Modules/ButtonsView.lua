-------------------------------------------------------------------------------
-- Flow - ButtonsView.lua
-- Flow Buttons: each button's keys, and the first-time guide (0.35.554).
--
-- "Maybe at the start, we even let them pick how many easy buttons they want.
-- And then after they pick the easy buttons that they want, then we let them
-- do the key binding for each of those."
--
-- (0.35.843) What each button does is set on the buttons themselves: right-click
-- one (Buttons.lua J.MenuItems), and its menu's "Set them up" shows every button
-- with its jobs (ButtonPreview.lua). This window is only for pressing a key for a
-- button: a row per button, its key and second key. Opening it turns set-up mode
-- on. Opened from Flow Settings (Easy keys: "Flow Buttons..."), the Flow menu's
-- Buttons, a button's "Key: ... (change)" and /flow jobs keys. Changes wait for
-- the end of a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local V = {}
ns.buttonsView = V

V.ROW = 26
V.WIDTH = 420
local frame

local function J() return ns.buttons end
local function keyText(key)
    local S = ns.settings
    if not key then return "|cff777777none|r" end
    return (S and S.KeyLabel and S.KeyLabel(key)) or key
end
-- (0.35.563) Short, for the key boxes ("MB5", "C-S-E"); the full name is in their tooltip.
local function shortKey(key)
    if not key then return "|cff777777none|r" end
    local C = ns.cast
    return (C and C.ShortKey and C.ShortKey(key)) or keyText(key)
end
V.ShortKey = shortKey
-- Pure: the window's height for n buttons.
function V.Height(n) return 92 + (n or 1) * V.ROW + 40 end
-- Pure: a button's row title. b: 1, 2, ...
function V.Title(b)
    local name = J() and J().ButtonName(b) or ("button " .. b)
    return name:sub(1, 1):upper() .. name:sub(2)
end

local function say(text) if frame then frame.status:SetText(text or "") end end
local function busy()
    if InCombatLockdown() then say("|cffff7070Buttons can't change in a fight: after it.|r") return true end
    return false
end

-------------------------------------------------------------------------------
-- Pressing a key for a button
-------------------------------------------------------------------------------
local function startCapture(b, n)
    if busy() then return end
    frame.capB, frame.capN = b, n
    frame.cap.text:SetText(string.format("Press a key for the %s%s (Escape cancels)", J().ButtonName(b), n == 2 and "'s second key" or ""))
    frame.cap:Show()
end
local function stopCapture(text)
    frame.cap:Hide()
    if text then say(text) end
end
-- Pure: what a key would do if saved, in words. -> text, needsAsking
-- (0.35.563: "Normally we propose it before we save it. This one just seems to save it.")
function V.Proposal(keyName, buttonName, fromButton, gameWhat)
    local text = string.format("%s for the %s?", keyName, buttonName)
    if fromButton then text = text .. string.format("  |cffffd200It's the %s's now: it moves.|r", fromButton) end
    if gameWhat then text = text .. string.format("  |cffffd200The game has it for %s: Flow's comes first while Flow has it.|r", gameWhat) end
    return text, (fromButton ~= nil or gameWhat ~= nil)
end
function V.Choose(key)
    local b, n = frame.capB, frame.capN
    stopCapture()
    if not (b and key) or busy() then return end
    local ob, on = J().KeyOwner(key)
    if ob == b and on == n then ob, on = nil, nil end
    local what, action
    if ns.cast and ns.cast.Conflict then what, action = ns.cast:Conflict(key) end
    if action and tostring(action):find("Flow", 1, true) then what = nil end
    local text, asking = V.Proposal(keyText(key), J().ButtonName(b), ob and J().ButtonName(ob) or nil, what)
    frame.pending = { b = b, n = n, key = key, ob = ob, on = on }
    -- (The first-time guide saves a key nothing else has at once: one less click when starting out.)
    if V.guiding and not asking then return V.Save() end
    say(text)
    frame.save:Show(); frame.cancel:Show()
end
-- The proposed key, saved.
function V.Save()
    local p = frame and frame.pending
    frame.save:Hide(); frame.cancel:Hide()
    frame.pending = nil
    if not p or busy() then return end
    if p.ob then J().SetKey(p.ob, p.on, nil) end
    J().SetKey(p.b, p.n, p.key)
    say(string.format("|cff66ff66%s now presses the %s.|r", keyText(p.key), J().ButtonName(p.b)))
    V:Fill()
    if V.guiding then V.GuideNext() end
end
function V.Cancel()
    frame.pending = nil
    frame.save:Hide(); frame.cancel:Hide()
    say("Nothing changed.")
    if V.guiding then V.GuideNext() end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function small(parent, text, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 60, 20)
    b:SetText(text)
    return b
end
local function tip(region, lines)
    region:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        for i, l in ipairs(type(lines) == "function" and lines() or lines) do GameTooltip:AddLine(l, 1, i == 1 and 0.82 or 1, i == 1 and 0 or 1, true) end
        GameTooltip:Show()
    end)
    region:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function build()
    local f = CreateFrame("Frame", "FlowButtons", UIParent)
    f:SetPoint("CENTER", 0, 80)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Buttons", "Interface\\Icons\\INV_Misc_Gear_01")
    f:EnableMouse(true)
    ns.db.buttonsView = ns.db.buttonsView or {}
    local p = ns.db.buttonsView.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.db.buttonsView, true)
    tinsert(UISpecialFrames, "FlowButtons")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.closeButton = close

    f.help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.help:SetPoint("TOPLEFT", 12, -34); f.help:SetPoint("TOPRIGHT", -12, -34)
    f.help:SetJustifyH("LEFT")
    f.help:SetText("Each button's keys. What a button does: right-click it on your screen (its jobs, how many buttons, where they go).")

    f.rows = {}
    local top = -72
    for b = 1, 4 do
        local row = {}
        row.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.title:SetPoint("TOPLEFT", 12, top - (b - 1) * V.ROW - 4)
        row.title:SetWidth(150)
        row.title:SetJustifyH("LEFT")
        row.keys = {}
        for n = 1, 2 do
            local k = small(f, "", 110)
            k:SetPoint("TOPLEFT", 170 + (n - 1) * 118, top - (b - 1) * V.ROW)
            k:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            k:SetScript("OnClick", function(_, mb)
                if mb == "RightButton" then
                    if busy() then return end
                    J().SetKey(b, n, nil)
                    say(string.format("The %s's %s cleared; that key does what it did before.", J().ButtonName(b), n == 2 and "second key" or "key"))
                    V:Fill()
                    return
                end
                startCapture(b, n)
            end)
            tip(k, function()
                local key = J().KeyOf(b, n)
                return { key and keyText(key) or "No key yet", (n == 2 and "Second key. " or "") .. "Click: press a new key (it's proposed, then saved when you click Save). Right-click: clear it.", "Shift, Ctrl and Alt with a key make it a different key." }
            end)
            row.keys[n] = k
        end
        f.rows[b] = row
    end

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 36)
    f.status:SetPoint("BOTTOMRIGHT", -12, 36)
    f.status:SetJustifyH("LEFT")
    -- (0.35.563) A proposed key: saved only when you say so.
    f.save = small(f, "Save", 80)
    f.save:SetPoint("BOTTOMLEFT", 12, 8)
    f.save:SetScript("OnClick", function() V.Save() end)
    f.cancel = small(f, "Cancel", 80)
    f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
    f.cancel:SetScript("OnClick", function() V.Cancel() end)
    f.save:Hide(); f.cancel:Hide()

    -- Pressing a key: over the window.
    local cap = CreateFrame("Button", nil, f)
    cap:SetAllPoints(f)
    cap:SetFrameLevel(f:GetFrameLevel() + 40)
    cap.bg = cap:CreateTexture(nil, "BACKGROUND")
    cap.bg:SetAllPoints()
    cap.bg:SetColorTexture(0, 0, 0, 0.88)
    cap.text = cap:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cap.text:SetPoint("CENTER")
    cap:EnableKeyboard(true)
    if cap.SetPropagateKeyboardInput then cap:SetPropagateKeyboardInput(false) end
    cap:SetScript("OnKeyDown", function(_, key)
        local S = ns.settings
        if key == "ESCAPE" then stopCapture("Cancelled."); if V.guiding then V.GuideNext() end return end
        if S and S.MODIFIER_KEYS and S.MODIFIER_KEYS[key] then return end
        V.Choose(S and S.WithModifiers and S.WithModifiers(key) or key)
    end)
    cap:RegisterForClicks("AnyUp")
    cap:SetScript("OnMouseDown", function(_, mb)
        local S = ns.settings
        local m = S and S.MOUSE and S.MOUSE[mb]
        if m then V.Choose(S.WithModifiers(m)) end
    end)
    cap:Hide()
    f.cap = cap
    f:SetScript("OnHide", function() cap:Hide() end)
    f:Hide()
    return f
end

-- Puts what's true now into the window.
function V:Fill()
    local f = frame
    if not f then return end
    local Jm = J()
    local count = Jm.Count()
    f:SetSize(V.WIDTH, V.Height(count))
    for b = 1, 4 do
        local row, on = f.rows[b], b <= count
        row.title:SetShown(on)
        for n = 1, 2 do row.keys[n]:SetShown(on) end
        if on then
            row.title:SetText(Jm.Title(b))
            row.keys[1]:SetText(shortKey(Jm.KeyOf(b, 1)))
            row.keys[2]:SetText(shortKey(Jm.KeyOf(b, 2)))
        end
    end
end

-- Flow Buttons: the keys, and every button shown with its jobs (set-up mode) to right-click.
function V:Open()
    frame = frame or build()
    frame:Show()
    say(InCombatLockdown() and "|cffff7070In a fight: nothing here changes until it ends.|r" or "")
    V:Fill()
    if ns.buttonPreview and ns.buttonPreview.SetSetup and not InCombatLockdown() then pcall(ns.buttonPreview.SetSetup, true) end
    return frame
end
function V:Toggle() if frame and frame:IsShown() then frame:Hide() else V:Open() end end
-- A button's menu, "Key: ... (change)": the window, waiting for that key.
function V.CaptureKey(b, n)
    frame = frame or build()
    frame:Show()
    V:Fill()
    startCapture(b, n or 1)
end
V._Frame = function() return frame end   -- (tests)

-------------------------------------------------------------------------------
-- The first time (0.35.557): how many, then a key for each
--
-- "Maybe we start with one easy button ... at the start, we even let them pick
-- how many easy buttons they want. And then after they pick ... we let them do
-- the key binding for each of those." A new player starts with one button. When
-- it first appears (their first enemy targeted or fight: Reveal.lua's "icon"),
-- Flow Buttons opens on a short guide: how many, then "press the key for the
-- target button", then the next, each skippable. Once per account.
-------------------------------------------------------------------------------
V.CHOICES = {
    { n = 1, text = "One button", note = "It does everything: your fight, heals, buffs, food. The simplest start." },
    { n = 2, text = "Two buttons", note = "Button 1 for your fight, button 2 for you: heals, potions, food, buffs." },
    { n = 3, text = "Three buttons", note = "Those two, and button 3 that buffs and heals your group (heals on whoever your mouse is over)." },
}
local function buildGuide(f)
    local g = CreateFrame("Frame", nil, f)
    g:SetPoint("TOPLEFT", 0, -26); g:SetPoint("BOTTOMRIGHT", 0, 0)
    g:SetFrameLevel(f:GetFrameLevel() + 30)
    g:EnableMouse(true)
    g.bg = g:CreateTexture(nil, "BACKGROUND")
    g.bg:SetAllPoints()
    g.bg:SetColorTexture(0.05, 0.05, 0.08, 1)
    g.text = g:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    g.text:SetPoint("TOPLEFT", 16, -14); g.text:SetPoint("TOPRIGHT", -16, -14)
    g.text:SetJustifyH("LEFT")
    g.text:SetText("How many buttons would you like?")
    g.sub = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    g.sub:SetPoint("TOPLEFT", g.text, "BOTTOMLEFT", 0, -6)
    g.sub:SetWidth(360)
    g.sub:SetJustifyH("LEFT")
    g.sub:SetText("Each button gets a key. You can change this any time: /flow jobs.")
    g.choices = {}
    for i, c in ipairs(V.CHOICES) do
        local b = small(g, c.text, 120)
        b:SetPoint("TOPLEFT", 16, -64 - (i - 1) * 46)
        local note = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        note:SetPoint("LEFT", b, "RIGHT", 10, 0)
        note:SetWidth(240)
        note:SetJustifyH("LEFT")
        note:SetText(c.note)
        b:SetScript("OnClick", function() V.GuidePick(c.n) end)
        g.choices[i] = b
    end
    local later = small(g, "Not now", 90)
    later:SetPoint("BOTTOMRIGHT", -12, 12)
    later:SetScript("OnClick", function() V.GuideDone("Not now: Flow Buttons (/flow jobs) sets your buttons and keys whenever you like.") end)
    g.later = later
    g:Hide()
    f.guide = g
    return g
end
-- Opens the guide (the window behind it, for the keys after).
function V:Guide()
    if InCombatLockdown() then V.guideWaits = true return false end
    V.guideWaits = nil
    V:Open()
    frame:SetSize(math.max(frame:GetWidth(), 420), math.max(frame:GetHeight(), 260))
    local g = frame.guide or buildGuide(frame)
    g:Show()
    V.guiding = nil
    if ns.db then ns.db.buttonsAsked = true end
    return true
end
-- A count picked: then each button's key, one after another.
function V.GuidePick(n)
    if busy() then return end
    J().SetCount(n)
    if frame.guide then frame.guide:Hide() end
    V:Fill()
    V.guiding = { next = 1, count = J().Count() }
    V.GuideNext()
end
-- The next button's key (or done).
function V.GuideNext()
    local gd = V.guiding
    if not gd then return end
    local b = gd.next
    if b > gd.count then return V.GuideDone("|cff66ff66All set.|r Your buttons and keys are here whenever you want to change them: /flow jobs.") end
    gd.next = b + 1
    startCapture(b, 1)
    frame.cap.text:SetText(string.format("Press the key for the %s\n|cffaaaaaa(Escape: skip it)|r", J().ButtonName(b)))
end
function V.GuideDone(text)
    V.guiding = nil
    if frame and frame.guide then frame.guide:Hide() end
    if frame and frame.cap then frame.cap:Hide() end
    if ns.db then ns.db.buttonsAsked = true end
    say(text)
    V:Fill()
end
-- When the target button first appears on a new install.
do
    local R = ns.reveal
    if R and R.Show then
        local show = R.Show
        function R:Show(stage, ...)
            local was = self:Shown(stage)
            show(self, stage, ...)
            if stage == "icon" and not was and ns.db and not ns.db.buttonsAsked then
                C_Timer.After(1.5, function() pcall(V.Guide, V) end)
            end
        end
    end
end
ns:On("PLAYER_REGEN_ENABLED", function() if V.guideWaits then C_Timer.After(1, function() pcall(V.Guide, V) end) end end)
