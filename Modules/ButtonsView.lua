-------------------------------------------------------------------------------
-- Flow - ButtonsView.lua
-- Flow Buttons: each button's keys, and the first-time guide (0.35.554).
--
-- "Maybe at the start, we even let them pick how many easy buttons they want.
-- And then after they pick the easy buttons that they want, then we let them
-- do the key binding for each of those."
--
-- (0.35.843) What each button does is set on the buttons themselves: right-click
-- one (Buttons.lua J.MenuItems). This window was only for pressing a key for a
-- button: a row per button, its key and second key. Opened from Flow Settings (Easy keys: "Flow Buttons..."), the Flow menu's
-- Buttons, a button's "Key: ... (change)" and /flow jobs keys. Changes wait for
-- the end of a fight.
--
-- (0.35.858) Edit mode, "like WoW does": right-click any Flow button, Edit buttons.
-- This window is edit mode's dialog, and the two are one switch (ns.buttonEdit):
-- while it's open every button shows (empty ones too) with its number, key and
-- jobs, the small icons and the cooldown row show greyed, and all of them can be
-- dragged (the mouse wheel over one sizes it; MoveHandle.lua opts.edit). The window
-- holds how many buttons, where they go, the small icons' tick, each button's keys,
-- Swap, Back to the default and Done. Closing it (Done, its X or Escape) ends edit
-- mode and the empty buttons go. It won't open in a fight (the buttons can't move,
-- show or hide then) and a fight starting closes it, finishing any drag first. This
-- folds in 0.35.843's set-up mode and the old Ctrl + drag: one way, not three.
-------------------------------------------------------------------------------

local _, ns = ...
local V = {}
ns.buttonsView = V
local BE = { active = false }
ns.buttonEdit = BE

V.ROW = 26
V.WIDTH = 610      -- (0.35.879: 460, and a column for what each press casts)
V.KEYS_TOP = -222   -- where the first key row starts, under how many, where they go, the two ticks and the presses' names (0.35.864: -184; 0.35.879: -208)
-- (0.35.879) What each button's key and presses cast, a cell each: "add a column for what each button and press
-- does, so I see the whole layout in one place and can change any slot's assignment" (ButtonPins.lua).
V.CELL_X, V.CELL, V.CELL_GAP = 384, 22, 38   -- (0.35.1023: 412; the key boxes are narrower, so the View picker fits)
V.KEY_W, V.KEY_GAP = 96, 104                -- (0.35.1023: 110 and 118)
V.EDGE = 10                                 -- room kept inside the window's right edge
V.CELL_SLOTS = { "key", "shift", "ctrl", "alt", "more" }
V.CELL_LABELS = { key = "Key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "C+S" }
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
function V.Height(n) return -V.KEYS_TOP + (n or 1) * V.ROW + 104 end
-- Pure: a button's row title. b: 1, 2, ...
function V.Title(b)
    local name = J() and J().ButtonName(b) or ("button " .. b)
    return name:sub(1, 1):upper() .. name:sub(2)
end

-- (26.51.47) In a fight every change is saved at once; what the game locks (a key, a button moved or shown)
-- waits for the end of it (AfterCombat.lua), and the line says so.
function V.SayText(text, fight)
    text = text or ""
    if fight and text ~= "" then text = text .. "  |cffffd200" .. ns.afterCombat.NOTE .. "|r" end
    return text
end
local function say(text) if frame then frame.status:SetText(V.SayText(text, ns.afterCombat.Locked())) end end
V.Say = say   -- (0.35.1023: ButtonPins.lua says what a swap moved)

-------------------------------------------------------------------------------
-- Pressing a key for a button
-------------------------------------------------------------------------------
local function startCapture(b, n)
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
    if not (b and key) then return end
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
    if not p then return end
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
local function small(parent, text, w) return ns.theme.PanelButton(parent, text, w or 60, 20) end   -- (26.52.1: words fitted)
local tip = ns.TipOnHover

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
    -- (26.52.1) On as many lines as it takes (two, at the window's width), never cut with "...".
    f.help:SetJustifyV("TOP")
    f.help:SetWordWrap(true)
    f.help:SetHeight(40)
    if f.help.SetMaxLines then f.help:SetMaxLines(3) end
    f.help:SetText("Flow Edit Mode: every button shows. Drag one to move it (the cooldowns, buffs and frames too); Ctrl + wheel sizes it. Click one for its options. "
        .. "Right-click a button to set its jobs and Only these jobs. Done (or Escape) when you're finished.")

    -- (0.35.858) How many, where they go, the small icons: as on every button's right-click.
    local function heading(text, y)
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 12, y)
        h:SetText(text)
        return h
    end
    f.countLabel = heading("How many", -82)
    f.counts = {}
    for n = 1, 4 do
        local c = small(f, tostring(n), 36)
        c:SetPoint("TOPLEFT", 120 + (n - 1) * 40, -78)
        c:SetScript("OnClick", function() V.SetCount(n) end)
        tip(c, { n == 1 and "One button" or (n .. " buttons"), n == 1 and "It does every job." or "Each number keeps its own set-up; the first time, Flow's own." })
        f.counts[n] = c
    end
    f.layoutLabel = heading("Where they go", -110)
    f.layouts = {}
    for i, l in ipairs(J().LAYOUTS) do
        local c = small(f, l.short, 62)
        c:SetPoint("TOPLEFT", 120 + (i - 1) * 64, -106)
        c:SetScript("OnClick", function() V.SetLayout(l.key) end)
        tip(c, { l.name, l.tip })
        c.layout = l.key
        f.layouts[i] = c
    end
    f.deck = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.deck:SetSize(24, 24)
    f.deck:SetPoint("TOPLEFT", 8, -132)
    f.deck.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.deck.label:SetPoint("LEFT", f.deck, "RIGHT", 2, 0)
    f.deck.label:SetText("Show what Shift, Ctrl, Alt do beside each button")
    f.deck:SetScript("OnClick", function(self) V.SetShowDeck(self:GetChecked() and true or false) end)
    tip(f.deck, { "The small icons beside every button", "What Shift, Ctrl, Alt and Ctrl + Shift with its key cast. Off: hidden, and the SHIFT + over a key while you hold one too." })
    -- (0.35.864) Whether the big icon follows a held modifier (HeldRing.lua; off by default: the small
    -- icon you'd cast is ringed green instead).
    f.bigMod = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.bigMod:SetSize(24, 24)
    f.bigMod:SetPoint("TOPLEFT", 8, -156)
    f.bigMod.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.bigMod.label:SetPoint("LEFT", f.bigMod, "RIGHT", 2, 0)
    f.bigMod.label:SetText("Show the modifier's spell on the big button")
    f.bigMod:SetScript("OnClick", function(self) V.SetBigMod(self:GetChecked() and true or false) end)
    tip(f.bigMod, { "Show the modifier's spell on the big button", "Ticked: while you hold Shift, Ctrl, Alt or Ctrl + Shift, each button's big icon becomes what that press casts. "
        .. "Not ticked: the big icon stays on its key's own spell, and the small icon you'd cast is ringed green on every button." })
    f.keysLabel = heading("Keys", -186)
    f.castsLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.castsLabel:SetPoint("TOPLEFT", V.CELL_X, -186)
    f.castsLabel:SetText("Casts (click to choose)")
    for i, slot in ipairs(V.CELL_SLOTS) do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOP", f, "TOPLEFT", V.CELL_X + (i - 1) * V.CELL_GAP + V.CELL / 2, -205)
        l:SetText(V.CELL_LABELS[slot])
    end

    f.rows = {}
    local top = V.KEYS_TOP
    for b = 1, 4 do
        local row = {}
        row.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.title:SetPoint("TOPLEFT", 12, top - (b - 1) * V.ROW - 4)
        row.title:SetWidth(150)
        row.title:SetJustifyH("LEFT")
        row.keys = {}
        for n = 1, 2 do
            local k = small(f, "", V.KEY_W)
            k:SetPoint("TOPLEFT", 170 + (n - 1) * V.KEY_GAP, top - (b - 1) * V.ROW)
            k:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            k:SetScript("OnClick", function(_, mb)
                if mb == "RightButton" then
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
        -- (0.35.879) A cell for each press: its icon; an orange edge when it's one you chose. Click: choose.
        row.cells = {}
        for i, slot in ipairs(V.CELL_SLOTS) do
            local c = CreateFrame("Button", nil, f)
            c:SetSize(V.CELL, V.CELL)
            c:SetPoint("TOPLEFT", V.CELL_X + (i - 1) * V.CELL_GAP, top - (b - 1) * V.ROW)
            c.edge = c:CreateTexture(nil, "BACKGROUND")
            c.edge:SetPoint("TOPLEFT", -2, 2); c.edge:SetPoint("BOTTOMRIGHT", 2, -2)
            c.edge:SetColorTexture(0.25, 0.25, 0.3, 1)
            c.icon = c:CreateTexture(nil, "ARTWORK")
            c.icon:SetAllPoints()
            c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            c.hl = c:CreateTexture(nil, "HIGHLIGHT")
            c.hl:SetAllPoints()
            c.hl:SetColorTexture(1, 1, 1, 0.25)
            -- (0.35.910) "+n": other forms or situations have a spell of yours on this press too.
            c.more = c:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            c.more:SetPoint("BOTTOMRIGHT", 3, -3)
            c.more:SetTextColor(1, 0.82, 0)
            c.more:Hide()
            c.b, c.slot = b, slot
            c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            c:SetScript("OnClick", function(self, mb) V.CellClick(self.b, self.slot, mb) end)
            tip(c, function() return V.CellTip(b, slot) end)
            row.cells[slot] = c
        end
        f.rows[b] = row
    end

    -- (0.35.858) Swap: everything one button does with another's (as "Swap with" on a button's menu).
    f.swapLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.swapLabel:SetText("Swap button")
    f.swapA = small(f, "1", 36)
    f.swapA:SetPoint("LEFT", f.swapLabel, "RIGHT", 8, 0)
    f.swapA:SetScript("OnClick", function() V.SwapPick("a") end)
    f.swapWith = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.swapWith:SetPoint("LEFT", f.swapA, "RIGHT", 8, 0)
    f.swapWith:SetText("with")
    f.swapB = small(f, "2", 36)
    f.swapB:SetPoint("LEFT", f.swapWith, "RIGHT", 8, 0)
    f.swapB:SetScript("OnClick", function() V.SwapPick("b") end)
    f.swapGo = small(f, "Swap", 70)
    f.swapGo:SetPoint("LEFT", f.swapB, "RIGHT", 12, 0)
    f.swapGo:SetScript("OnClick", function() V.DoSwap() end)
    tip(f.swapA, { "Click: the next button" })
    tip(f.swapB, { "Click: the next button" })
    tip(f.swapGo, { "Swap them", "The two buttons swap what they do: their jobs, Only these jobs and hover. Their keys and places stay. Button 1 keeps Fight: it's the Flow key." })
    f.swapPick = { a = 1, b = 2 }

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 36)
    f.status:SetPoint("BOTTOMRIGHT", -12, 36)
    f.status:SetJustifyH("LEFT")
    -- (0.35.858) Back to the default (asks once more first: never one stray click), and Done.
    f.done = small(f, "Done", 80)
    f.done:SetPoint("BOTTOMRIGHT", -12, 8)
    f.done:SetScript("OnClick", function() BE.Leave() end)
    tip(f.done, { "Done", "Edit mode ends: the empty buttons go, and everything stays where you put it." })
    f.default = small(f, "Back to the default", 150)
    f.default:SetPoint("RIGHT", f.done, "LEFT", -8, 0)
    f.default:SetScript("OnClick", function() V.Default() end)
    tip(f.default, function()
        return { "Back to Flow's own set-up", "Every button's jobs as Flow sets them for your class and role (Only these jobs and hover off). Keys, places and how many stay.",
                 J().DefaultWords(J().Count(), J().Role(), J().KeyWord) }
    end)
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
    -- (A new frame keeps the keys it takes already; the game refuses this call in a fight, when the window may be built now.)
    if cap.SetPropagateKeyboardInput and not InCombatLockdown() then cap:SetPropagateKeyboardInput(false) end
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
    f:SetScript("OnHide", function() cap:Hide(); BE.Off() end)   -- (0.35.858: closed any way, edit mode ends)
    -- (0.35.879) The presses' cells follow what the buttons cast (a change of form, a buff gone), once a second.
    local cellsAcc = 0
    ns.perf.SetOnUpdate(f, function(_, dt)
        cellsAcc = cellsAcc + dt
        if cellsAcc < 1 then return end
        cellsAcc = 0
        pcall(V.FillCells)
    end)
    f:Hide()
    return f
end

-- Pure (0.35.1023): "the buttons in the Flow Buttons window run off its right edge: move them left / fit them."
-- The width that holds every control: lefts and rights in the window's own units (so any UI scale), the window's
-- left, the least width and the room kept inside the edge.
function V.FitWidth(rights, left, minW, edge)
    local w = minW or V.WIDTH
    for _, r in ipairs(rights or {}) do
        if r and left then w = math.max(w, math.ceil(r - left + (edge or V.EDGE))) end
    end
    return w
end
-- The right edges of the controls that sit at fixed places (not those hung from the window's own edges).
function V.Rights(f)
    local out = {}
    local function add(r) if r and r.IsShown and r:IsShown() and r.GetRight then out[#out + 1] = r:GetRight() end end
    for _, row in ipairs(f.rows or {}) do
        for _, k in ipairs(row.keys or {}) do add(k) end
        for _, c in pairs(row.cells or {}) do add(c) end
    end
    for _, c in ipairs(f.counts or {}) do add(c) end
    for _, c in ipairs(f.layouts or {}) do add(c) end
    add(f.deck and f.deck.label); add(f.bigMod and f.bigMod.label); add(f.swapGo)
    local s = f.sitStrip
    if s then add(s.pick); add(s.use); add(s.copy); add(s.reset); add(s.all) end
    return out
end
-- Measure and widen: nothing past the right edge.
function V.Fit(f)
    f = f or frame
    if not (f and f:GetLeft()) then return end
    local w = V.FitWidth(V.Rights(f), f:GetLeft(), V.WIDTH, V.EDGE)
    if math.abs((f:GetWidth() or 0) - w) > 0.5 then f:SetWidth(w) end
    return w
end
-- Puts what's true now into the window.
function V:Fill()
    local f = frame
    if not f then return end
    local Jm = J()
    local count = Jm.Count()
    f:SetSize(V.WIDTH, V.Height(count))
    local fight = InCombatLockdown()
    for n, c in ipairs(f.counts) do
        if n == count then c:LockHighlight() else c:UnlockHighlight() end
        c:SetEnabled(not fight)
    end
    local layout = Jm.Layout()
    for _, c in ipairs(f.layouts) do
        if count >= 2 and c.layout == layout then c:LockHighlight() else c:UnlockHighlight() end
        c:SetEnabled(count >= 2 and not fight)   -- (one button: nowhere to put the others)
    end
    f.deck:SetChecked(ns.ShowDeck())
    f.bigMod:SetChecked(ns.heldRing.BigOn())
    for b = 1, 4 do
        local row, on = f.rows[b], b <= count
        row.title:SetShown(on)
        for n = 1, 2 do row.keys[n]:SetShown(on) end
        if on then
            row.title:SetText(Jm.Title(b))
            row.keys[1]:SetText(shortKey(Jm.KeyOf(b, 1)))
            row.keys[2]:SetText(shortKey(Jm.KeyOf(b, 2)))
        end
        for _, c in pairs(row.cells or {}) do c:SetShown(on) end
    end
    V.FillCells()
    -- Swap: under the last key row; only with two buttons or more.
    local sp = f.swapPick
    sp.a, sp.b = V.SwapFix(sp.a, sp.b, count)
    f.swapLabel:ClearAllPoints()
    f.swapLabel:SetPoint("TOPLEFT", 12, V.KEYS_TOP - count * V.ROW - 10)
    local swaps = count >= 2
    for _, w in ipairs({ f.swapLabel, f.swapA, f.swapWith, f.swapB, f.swapGo }) do w:SetShown(swaps) end
    f.swapA:SetText(tostring(sp.a)); f.swapB:SetText(tostring(sp.b))
    if not (f.defaultArmed and GetTime() - f.defaultArmed < V.ARM_SECS) then
        f.defaultArmed = nil
        f.default:SetText("Back to the default")
    end
end

-------------------------------------------------------------------------------
-- (0.35.879) The presses' cells
-------------------------------------------------------------------------------
-- What button b's press casts now (the plan, out of a fight), and whether it's one you chose.
function V.CellStep(b, slot)
    -- (0.35.991) Another situation picked in the editor: its table (ButtonsSituations.lua).
    if V.SitCell then
        local picked, c = V.SitCell(b, slot)
        if picked then return c and c.step or nil end
    end
    local BP = ns.buttonPlan
    if not BP then return nil end
    local okP, plan = pcall(BP.Plan, InCombatLockdown(), nil)
    local row = okP and type(plan) == "table" and plan[b] or nil
    return row and row[slot] or nil
end
local function iconOf(s)
    if type(s) ~= "table" then return nil end
    if s.icon then return s.icon end
    if s.spell then
        local ok, t = pcall(function() return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(s.spell) end)
        if ok and t then return t end
        return nil
    end
    local id = s.item and tonumber(tostring(s.item):match("(%d+)"))
    local ok, t = pcall(function() return id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) end)
    return ok and t or nil
end
V.IconOf = iconOf
function V.FillCells()
    local f = frame
    if not (f and f.rows) then return end
    local P = ns.buttonPins
    local T = ns.theme
    local fight = InCombatLockdown()
    for b = 1, 4 do
        for slot, c in pairs(f.rows[b].cells or {}) do
            if c:IsShown() then
                local s = V.CellStep(b, slot)
                local pic = iconOf(s)
                c.icon:SetTexture(pic or "Interface\\Icons\\INV_Misc_QuestionMark")
                c.icon:SetDesaturated(s == nil)
                c.icon:SetAlpha(s and 1 or 0.35)
                -- (0.35.910) Yours for the form you're in now (and out of a fight); +n: other conditions have one.
                local pin, key
                if P and P.Now then pin, key = P.Now(b, slot, fight) end
                local mine = pin ~= nil
                if V.SitCell then
                    local picked, sc, pk = V.SitCell(b, slot)
                    if picked then mine, key = (sc and sc.mine) or false, pk end
                end
                local others = P and P.Others and P.Others(b, slot, key) or 0
                local col = mine and (T and T.arrow) or nil   -- (Flow's accent: one you chose)
                -- (0.35.1023) Moved here by your change (the swap's other half): its own colour, and a note in its tooltip.
                local moved = mine and P and P.MovedOf and P.MovedOf(b, slot, key) or nil
                if moved then col = T and T.GLOW or col end
                if col then c.edge:SetColorTexture(col[1], col[2], col[3], 1) else c.edge:SetColorTexture(0.25, 0.25, 0.3, 1) end
                if c.more then
                    c.more:SetText(others > 0 and ("+" .. others) or "")
                    c.more:SetShown(others > 0)
                end
                c.moved = moved
                c.edgeCol = col
                c.step, c.mine, c.others = s, mine, others
            end
        end
    end
end
-- Its tooltip: the press, what it casts, whose choice, every condition you gave it a spell for, what a
-- click does.
function V.CellTip(b, slot)
    local P = ns.buttonPins
    local s = V.CellStep(b, slot)
    local name = P and P.Name(s) or tostring(s and (s.spell or s.item))
    local lines = { string.format("%s, %s: %s", V.Title(b), P and P.NAMES[slot] or slot, s and name or "nothing now") }
    -- (0.35.996) No special button: button 1's key follows Flow's pick unless you give it a spell, as any press can.
    local byDefault = P and P.PickByDefault and P.PickByDefault(b, slot)
    local pin, nowKey, heldFrom
    if P and P.Now then pin, nowKey, heldFrom = P.Now(b, slot, InCombatLockdown()) end
    if V.SitCell then
        local picked, sc, pk = V.SitCell(b, slot)
        if picked then pin, nowKey, heldFrom = (sc and sc.mine and sc.step) or nil, pk, sc and sc.from or nil end
    end
    if pin then
        lines[#lines + 1] = string.format("Yours (%s): %s.", P.CondName(nowKey), P.Name(pin))
        -- (26.51.17) Held from another situation of the form: where you chose it.
        if heldFrom then lines[#lines + 1] = "Chosen for " .. P.CondName(heldFrom) .. ": it holds in every situation of that form unless you choose otherwise here." end
        local note = P.MovedNote and P.MovedNote(P.MovedOf(b, slot, nowKey), b, P.NAMES, function(n) return V.Title(n) end)
        if note then lines[#lines + 1] = "|cff66ccff" .. note .. ".|r" end
    else
        lines[#lines + 1] = byDefault and "Follows Flow's pick (your rotation, your route, resting after a kill). Click to give it a spell of your own."
            or ("Flow's default for " .. P.CondName(nowKey) .. ".")
    end
    local conds = P and P.Conds and P.Conds(b, slot)
    if conds then
        lines[#lines + 1] = "Your spells for this press:"
        local keys = {}
        for key in pairs(conds) do keys[#keys + 1] = key end
        table.sort(keys, function(x, y) return P.CondName(x) < P.CondName(y) end)
        local formPin = false
        for _, key in ipairs(keys) do
            lines[#lines + 1] = string.format("  %s: %s%s", P.CondName(key), P.Name(conds[key]), key == nowKey and " (now)" or "")
            local kf = P.Split(key)
            if kf and kf ~= "none" then formPin = true end
        end
        if formPin then
            lines[#lines + 1] = b == 1 and "A change of form in a fight swaps it (a spell; an item stays as it was at the pull)."
                or "In a fight a change of form doesn't change buttons 2 to 4: the game lets them keep only what they had at the pull."
        end
    end
    lines[#lines + 1] = "Click: choose its spell for " .. (P and P.CondName(nowKey) or "now") .. ". Right-click: Flow's default again."
    return lines
end
-- A click on a cell: the spells for that press in the situation you're in (ButtonPins.lua P.MenuItems;
-- 0.35.990: it was a menu of every condition first). A right-click: that situation's back to Flow's default.
function V.CellClick(b, slot, mb)
    local P = ns.buttonPins
    if not P then return false end
    if mb == "RightButton" then
        local pin, key
        if P.Now then pin, key = P.Now(b, slot, InCombatLockdown()) end
        if V.SitCell then
            local picked, _, pk = V.SitCell(b, slot)
            -- (26.51.17: a choice held from another situation of the form too: the right-click makes it Flow's here)
            if picked then pin, key = (P.Held and P.Held(b, slot, pk) or P.Of(b, slot, pk)), pk end
        end
        if pin and P.Set(b, slot, nil, key) then
            say(string.format("%s's %s (%s): Flow's choice again.", V.Title(b), P.NAMES[slot], P.CondName(key)))
            P.Changed()
        end
        return true
    end
    if not ns.menu then return false end
    local function build() return P.MenuItems(b, slot, V.CellStep(b, slot), V.SitKey and V.SitKey() or nil) end
    local ok, items = pcall(build)
    if not ok then ns:Log("buttons", "press menu: " .. tostring(items)) return false end
    ns.menu:Open(items, { again = build })
    return true
end

-------------------------------------------------------------------------------
-- (0.35.858) Edit mode: the one switch. On: this window open, every button shown and draggable. Off: the
-- window closed (Done, its X, Escape, a fight), the empty buttons gone.
-------------------------------------------------------------------------------
-- (26.51.47) "let's just allow all flow windows to be open in combat. Editing everything in combat." In a
-- fight Flow Buttons opens and every change in it is saved; only showing and dragging the buttons themselves
-- (secure frames: the game won't move, show or hide them in a fight) waits for the end of it.
BE.FIGHT_NOTE = "In a fight: changes here are saved now; your buttons show and move after it."
-- In a fight? (Its own function, so a self-test can stand in for the game's.)
function BE.InFight() return InCombatLockdown() end
-- The buttons' part of edit mode: every button up with its words and handles (out of a fight only).
function BE.ShowButtons()
    if not BE.active then return false end
    local PV = ns.buttonPreview
    if PV and PV.ShowAll then pcall(PV.ShowAll, true) end
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    if ns.PaintMoveLit then pcall(ns.PaintMoveLit) end
    if ns.cooldowns and ns.cooldowns.Refresh then pcall(ns.cooldowns.Refresh) end
    return true
end
-- -> true when edit mode is on. fight: stands in for the game's lockdown (tests).
function BE.Enter(fight)
    if fight == nil then fight = BE.InFight() end
    frame = frame or build()
    if ns.editFrames then pcall(ns.editFrames.Ensure) end   -- (0.35.1018: the tracker, arrow and meters stand up too)
    BE.active = true
    frame:Show()
    if ns.editPanes then pcall(ns.editPanes.OnEnter) end   -- (0.35.1020: the switcher; Buttons first)
    say("")
    V:Fill()
    if ns.afterCombat.Held("buttonEdit:show", BE.ShowButtons, fight) then
        BE.waited = (BE.waited or 0) + 1
        frame.status:SetText(BE.FIGHT_NOTE)
    else
        BE.ShowButtons()
    end
    return true
end
-- Close the window; edit mode ends with it (BE.Off, from its OnHide).
function BE.Leave()
    if frame and frame:IsShown() then frame:Hide() else BE.Off() end
end
-- Edit mode's end, however the window closed. atFight: a fight is starting.
function BE.Off(atFight)
    if not BE.active then return end
    BE.active = false
    ns.afterCombat.Drop("buttonEdit:show")
    if ns.cast and ns.cast.EndMove then pcall(ns.cast.EndMove, ns.cast) end   -- (a drag of button 1 itself)
    if ns.FinishMoves then pcall(ns.FinishMoves, atFight and true or false, true) end   -- (a drag going: finished where it is)
    local PV = ns.buttonPreview
    if PV and PV.ShowAll then pcall(PV.ShowAll, false) end
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    if ns.cooldowns and ns.cooldowns.Refresh then pcall(ns.cooldowns.Refresh) end
end
-- A fight starting: the last moment a secure button may still move or hide. Every drag is finished and the
-- empty buttons go, as ns.cast:EndMove does for a drag of button 1 itself; the window stays open and working,
-- and the buttons come back up for editing when the fight ends (26.51.47; it closed before).
function BE.OnFight()
    if not BE.active then return false end
    if ns.cast and ns.cast.EndMove then pcall(ns.cast.EndMove, ns.cast) end
    if ns.FinishMoves then pcall(ns.FinishMoves, true, true) end
    local PV = ns.buttonPreview
    if PV and PV.ShowAll then pcall(PV.ShowAll, false) end
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    ns.afterCombat.Held("buttonEdit:show", BE.ShowButtons, true)
    if frame then frame.status:SetText(BE.FIGHT_NOTE) end
    return true
end
ns:On("PLAYER_REGEN_DISABLED", function() BE.OnFight() end)

-- The window's own controls (each also a test's way in).
V.ARM_SECS = 4   -- Back to the default: a second click within this many seconds puts it back
local function after()
    V:Fill()
    local PV = ns.buttonPreview
    if BE.active and PV and PV.ShowAll then pcall(PV.ShowAll, true) end   -- (a new button shows, its words are written)
end
function V.SetCount(n)
    J().SetCount(n)
    say(string.format("%d button%s.", J().Count(), J().Count() == 1 and "" or "s"))
    after()
    return true
end
function V.SetLayout(key)
    J().SetLayout(key)
    after()
    return true
end
function V.SetShowDeck(on)
    J().SetShowDeck(on)
    after()
    return true
end
function V.SetBigMod(on)
    ns.heldRing.SetBig(on)
    after()
    return true
end
-- Pure: the two buttons to swap, each kept within 1..count and apart. -> a, b
function V.SwapFix(a, b, count)
    count = math.max(2, count or 2)
    a = math.max(1, math.min(count, tonumber(a) or 1))
    b = math.max(1, math.min(count, tonumber(b) or 2))
    if a == b then b = (a % count) + 1 end
    return a, b
end
-- Click on one of the two numbers: the next button (skipping the other one).
function V.SwapPick(which)
    local f = frame
    if not f then return end
    local sp, count = f.swapPick, J().Count()
    local other = which == "a" and sp.b or sp.a
    local nxt = (sp[which] % count) + 1
    if nxt == other then nxt = (nxt % count) + 1 end
    sp[which] = nxt
    V:Fill()
end
function V.DoSwap()
    local f = frame
    if not f then return false end
    local sp = f.swapPick
    sp.a, sp.b = V.SwapFix(sp.a, sp.b, J().Count())
    J().Swap(sp.a, sp.b)
    say(string.format("Button %d and button %d swapped what they do.", sp.a, sp.b))
    after()
    return true
end
function V.Default()
    local f = frame
    if not f then return false end
    if not (f.defaultArmed and GetTime() - f.defaultArmed < V.ARM_SECS) then
        f.defaultArmed = GetTime()
        f.default:SetText("Sure? Click again")
        say("Back to the default: " .. J().DefaultWords(J().Count(), J().Role(), J().KeyWord))
        return false
    end
    f.defaultArmed = nil
    J().BackToDefault()
    say("|cff66ff66Flow's own set-up is back.|r Keys, places and how many stayed.")
    after()
    return true
end

-- Flow Buttons: edit mode (0.35.858). nil in a fight (it won't open then).
function V:Open()
    if not BE.Enter() then return nil end
    return frame
end
function V:Toggle() if frame and frame:IsShown() then BE.Leave() else V:Open() end end
-- A button's menu, "Key: ... (change)": the window, waiting for that key.
function V.CaptureKey(b, n)
    if not BE.Enter() then return end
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
    { n = 2, text = "Two buttons", note = "Button 1 for your fight, button 2 for you: heals, cures, food, buffs." },
    { n = 3, text = "Three buttons", note = "Button 1 fights, button 2 heals you, cures and rests, button 3 buffs and heals your group." },
    -- (0.35.983) The buttons go to four (J.MAX): the guide offered only three ("no 4").
    { n = 4, text = "Four buttons", note = "Buttons 1 and 2 share your fight spells, best first; button 3 heals you, cures and rests; button 4 buffs and heals your group." },
}
-- (0.35.983) Pure: the guide offers every count the buttons can have, each with its note.
function V.ChoicesFit(max, choices)
    choices = choices or V.CHOICES
    if #choices ~= max then return false end
    for i, c in ipairs(choices) do if c.n ~= i or type(c.note) ~= "string" or c.note == "" then return false end end
    return true
end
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
    frame:SetSize(math.max(frame:GetWidth(), 420), math.max(frame:GetHeight(), 310))
    local g = frame.guide or buildGuide(frame)
    g:Show()
    V.guiding = nil
    if ns.db then ns.db.buttonsAsked = true end
    return true
end
-- A count picked: then each button's key, one after another.
function V.GuidePick(n)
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
-- (0.35.983) Pure: what to say about button 1 once the buttons are set up. first: the spell its key
-- casts at your first enemy (FightOrder.lua's first; nil: none known); key: its key (nil: none).
function V.FirstKeyWords(first, key)
    if not key or key == "" then
        return "|cffffd200Button 1 has no key yet.|r Flow Buttons (/flow jobs): click its key and press one."
    end
    if not first then
        return "|cffffd200Button 1 has nothing to cast for your class yet.|r Give its key a spell: right-click button 1, Flow Buttons, click a press and pick one."
    end
    return string.format("Target an enemy and press %s: button 1 casts %s.", key, first)
end
function V.FirstKeyNow()
    local FO = ns.fightOrder
    local first
    if FO and FO.Now then
        local ok, _, lock = pcall(FO.Now)
        first = ok and lock or nil
    end
    return V.FirstKeyWords(first, J().KeyOf(1, 1))
end
function V.GuideDone(text)
    local finished = V.guiding ~= nil
    V.guiding = nil
    if frame and frame.guide then frame.guide:Hide() end
    if frame and frame.cap then frame.cap:Hide() end
    if ns.db then ns.db.buttonsAsked = true end
    -- (0.35.983) "I picked one, bound Q, pressing Q cast nothing and the button never appeared." Every
    -- button you picked shows now, out of a fight, until your first fight is over (ButtonPreview.lua
    -- PV.Fresh), whether or not anything is due; and button 1's key is said in one line: what it casts,
    -- or what to do when it has nothing (never a silent key).
    local okW, words = false, nil
    if finished then
        local PV = ns.buttonPreview
        if PV and PV.SetFresh then pcall(PV.SetFresh, true) end
        if ns.reveal and ns.reveal.Show then pcall(ns.reveal.Show, ns.reveal, "icon", true) end
        okW, words = pcall(V.FirstKeyNow)
        if okW and words then ns:Print(words) end
    end
    say(text .. ((okW and words) and ("  " .. words) or ""))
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

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "buttons", { label = "Buttons", title = "Flow Buttons", order = 60,   -- (26.51.47: opens in a fight too)
    tip = ns.menu.WINDOW_TIPS.Buttons, open = function() V:Open() end })
