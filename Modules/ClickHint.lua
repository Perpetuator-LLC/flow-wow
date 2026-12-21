-------------------------------------------------------------------------------
-- Flow - ClickHint.lua
-- What your clicks cast, beside the cursor, while you hold a modifier over a unit frame (0.35.690).
--
-- "When I hover to heal, like click healing with Control and Shift, when I'm holding Control, can it
-- show me what the left mouse button and the right mouse button will do, like in the spell? So LMB
-- and RMB and then the spell next to it. Like right next to the cursor."
--
-- The clicks are the game's own Click Bindings (the spellbook's Click Casting, read in ClickCheck.lua).
-- With Shift, Ctrl or Alt held and the mouse over a party, player or target frame (the game's or Flow Unit Frames'), a small card by the
-- cursor lists each mouse button that casts something with exactly those keys held:
--     LMB  [icon] Regrowth
--     RMB  [icon] Rejuvenation
-- Nothing is changed and nothing is secure: Flow only reads the bindings and shows a few words.
-- "What your clicks cast, by the cursor" (Flow Settings, In a group) turns it off.
-------------------------------------------------------------------------------

local _, ns = ...
local CH = {}
ns.clickHint = CH

CH.SHORT = { BUTTON1 = "LMB", BUTTON2 = "RMB", BUTTON3 = "MMB", BUTTON4 = "MB4", BUTTON5 = "MB5" }
-- (26.51.22) As the buttons sit on the mouse: left, middle, right, then the side buttons (it was left,
-- right, middle: the game's numbers). CH.Rows sorts by ClickCheck's CC.ButtonBefore, the one order every
-- list of mouse buttons uses; this is the same order, kept for anything that reads it.
CH.ORDER = { "BUTTON1", "BUTTON3", "BUTTON2", "BUTTON4", "BUTTON5" }
CH.TICK = 0.05
CH.OFFSET = 18   -- pixels right of and below the cursor

-- Pure: a button's short name on the card ("BUTTON3" -> "MMB", "BUTTON6" -> "MB6").
function CH.Short(button)
    if CH.SHORT[button] then return CH.SHORT[button] end
    local n = type(button) == "string" and button:match("^BUTTON(%d+)$")
    return n and ("MB" .. n) or tostring(button)
end

function CH.On() return not (ns.db and ns.db.clickHint == false) end

-- Pure: the modifier keys a binding's words name, as a set ("SHIFT-CTRL-" -> { SHIFT, CTRL }).
function CH.ModSet(text)
    local set = {}
    for word in tostring(text or ""):upper():gmatch("%u+") do
        if word == "CONTROL" then word = "CTRL" end
        if word == "SHIFT" or word == "CTRL" or word == "ALT" then set[word] = true end
    end
    return set
end
local function same(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

-- Pure (0.35.762): the spell a macro casts, from its lines: the first /cast (or /use), its conditions
-- ([@mouseover,help]) and a rank left out ("/cast [@mouseover] Healing Touch(Rank 5)" -> "Healing Touch").
function CH.MacroSpell(body)
    for line in tostring(body or ""):gmatch("[^\n]+") do
        local rest = line:match("^%s*/cast%s+(.+)$") or line:match("^%s*/use%s+(.+)$")
        if rest then
            rest = rest:gsub("%b[]", ""):gsub("^%s+", ""):gsub("%s+$", "")
            rest = rest:gsub("%s*%b()$", "")
            rest = rest:match("^([^;]+)") or rest
            rest = rest:gsub("%s+$", "")
            if rest ~= "" then return rest end
        end
    end
    return nil
end
-- A macro by its index in the game's macro list: its name, icon, and the spell it casts (and that spell's icon).
function CH.MacroOf(index)
    if not (GetMacroInfo and index) then return nil end
    local ok, name, icon, body = pcall(GetMacroInfo, index)
    if not ok or not name then return nil end
    local spell = CH.MacroSpell(body)
    local sIcon = spell and select(2, ns.api.SpellInfo(spell)) or nil
    return { name = name, icon = icon, spell = spell, spellIcon = sIcon }
end

-- Pure: what each mouse button casts with exactly these keys held.
--   bindings: ClickCheck's CC.Read() list ({ type, actionID, button, modifiers });
--   held: { SHIFT = true, ... }; modsOf(modifiers) -> a set (CH.ModSet of the game's words);
--   spellName(id) -> name, spellIcon(id) -> texture.
-- -> { { button = "LMB", text, icon } } in button order; spells and macros only.
function CH.Rows(bindings, held, modsOf, spellName, spellIcon, macroOf)
    local by = {}
    for _, b in ipairs(bindings or {}) do
        local button = ns.clickCheck and ns.clickCheck.Button and ns.clickCheck.Button(b.button) or b.button
        if (b.modifiers or 0) ~= 0 and same(modsOf(b.modifiers), held) and (b.type == 1 or b.type == 2) then
            if b.type == 1 then
                by[button] = { text = tostring(spellName and spellName(b.actionID) or b.actionID), icon = spellIcon and spellIcon(b.actionID) or nil }
            else
                -- (0.35.762) What the macro casts, by its own lines ("F Healing Touch" casts Healing Touch):
                -- it read "a macro" with a question mark. macroOf(index) -> { name, icon, spell, spellIcon }.
                local m = macroOf and macroOf(b.actionID)
                by[button] = m and { text = m.spell or m.name or "a macro", icon = m.spellIcon or m.icon } or { text = "a macro" }
            end
        end
    end
    -- (26.51.22) Every button with a row, as they sit on the mouse; one past CH.ORDER (BUTTON6) is kept,
    -- after the others, never dropped.
    local buttons = {}
    for button in pairs(by) do buttons[#buttons + 1] = button end
    local CC = ns.clickCheck
    if CC and CC.SortButtons then
        buttons = CC.SortButtons(buttons)
    else
        table.sort(buttons, function(a, b) return tostring(a) < tostring(b) end)
    end
    local out = {}
    for _, button in ipairs(buttons) do
        local r = by[button]
        out[#out + 1] = { button = CH.Short(button), text = r.text, icon = r.icon }
    end
    return out
end

-- The unit of the frame under the mouse ("party1"), or nil when it isn't a unit frame.
local function unitUnderMouse()
    local f
    if GetMouseFoci then
        local ok, foci = pcall(GetMouseFoci)
        f = ok and type(foci) == "table" and foci[1] or nil
    elseif GetMouseFocus then
        local ok, one = pcall(GetMouseFocus)
        f = ok and one or nil
    end
    if not f then return nil end
    local okN, name = pcall(function() return f.GetName and f:GetName() end)
    local ok, unit = pcall(function() return (f.GetAttribute and f:GetAttribute("unit")) or f.unit end)
    unit = ok and ns.api.Safe(unit) or nil
    return CH.UnitOf(okN and name or nil, unit)
end
-- Pure: the unit a frame under the mouse stands for, or nil. Flow's own buttons are never one (0.35.738:
-- buttons 3 and 4 carry a unit for their heals, so holding Shift over them brought up the click card).
function CH.UnitOf(name, unit)
    if type(unit) ~= "string" or unit == "" then return nil end
    -- (0.35.994) Flow Unit Frames are unit frames like the game's: "the click casting tooltips ... I don't see them
    -- on the Flow unit frames". Every other Flow frame (the buttons, which carry a unit for their heals) still isn't.
    if type(name) == "string" and name:find("^Flow") and not name:find("^FlowUnitFrame_") then return nil end
    return unit
end

local function modsOf(mods)
    if C_ClickBindings and C_ClickBindings.GetStringFromModifiers then
        local ok, s = pcall(C_ClickBindings.GetStringFromModifiers, mods)
        if ok then return CH.ModSet(s) end
    end
    return {}
end
local function spellName(id) return (ns.api.SpellInfo(id or 0)) end
local function spellIcon(id) return select(2, ns.api.SpellInfo(id or 0)) end

-- The card, built the first time it's needed.
local card
local function build()
    card = CreateFrame("Frame", "FlowClickHint", UIParent)
    card:SetFrameStrata("TOOLTIP")
    card:EnableMouse(false)
    card.bg = card:CreateTexture(nil, "BACKGROUND")
    card.bg:SetAllPoints()
    if ns.theme and ns.theme.PaintGround then ns.theme:PaintGround(card.bg, 0.88)   -- (Flow's panel ground, either skin)
    else card.bg:SetColorTexture(0.05, 0.05, 0.08, 0.88) end
    card.rows = {}
    return card
end
local function row(i)
    local r = card.rows[i]
    if r then return r end
    r = {}
    r.key = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.icon = card:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(14, 14)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local y = -5 - (i - 1) * 17
    r.key:SetPoint("TOPLEFT", card, "TOPLEFT", 6, y - 1)
    r.icon:SetPoint("TOPLEFT", card, "TOPLEFT", 38, y)
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    card.rows[i] = r
    return r
end

local shownSig
function CH.Paint(rows)
    if not rows or #rows == 0 then
        if card then card:Hide() end
        shownSig = nil
        return
    end
    if not card then build() end
    local sig = {}
    for _, r in ipairs(rows) do sig[#sig + 1] = r.button .. "=" .. r.text end
    sig = table.concat(sig, ";")
    if sig ~= shownSig then
        shownSig = sig
        local width = 0
        for i, r in ipairs(rows) do
            local w = row(i)
            w.key:SetText(r.button)
            w.icon:SetTexture(r.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            w.text:SetText(r.text)
            w.key:Show(); w.icon:Show(); w.text:Show()
            width = math.max(width, 42 + (w.text:GetStringWidth() or 60) + 8)
        end
        for i = #rows + 1, #card.rows do card.rows[i].key:Hide(); card.rows[i].icon:Hide(); card.rows[i].text:Hide() end
        card:SetSize(width, 10 + #rows * 17)
    end
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + CH.OFFSET, y / s - CH.OFFSET)
    card:Show()
end

-- Bindings are read again only when the game says they changed (or once a while: they're few).
local bindings, readAt = nil, 0
local acc = 0
local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function(_, dt)
    acc = acc + dt
    if acc < CH.TICK then return end
    acc = 0
    if not CH.On() then if card and card:IsShown() then card:Hide() end return end
    local held = {}
    if IsShiftKeyDown() then held.SHIFT = true end
    if IsControlKeyDown() then held.CTRL = true end
    if IsAltKeyDown() then held.ALT = true end
    if not next(held) then if card and card:IsShown() then CH.Paint(nil) end return end
    if not unitUnderMouse() then if card and card:IsShown() then CH.Paint(nil) end return end
    if not bindings or GetTime() - readAt > 30 then
        bindings, readAt = ns.clickCheck and ns.clickCheck.Read and ns.clickCheck.Read() or nil, GetTime()
    end
    local ok, rows = pcall(CH.Rows, bindings, held, modsOf, spellName, spellIcon, CH.MacroOf)
    CH.Paint(ok and rows or nil)
end)
ns:On("CLICKBINDINGS_SET_HIGHLIGHTS_SHOWN", function() bindings = nil end)
ns:On("PLAYER_ENTERING_WORLD", function() bindings = nil end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "group", topic = "party", label = "What your clicks cast, by the cursor", frame = "FlowClickHint",
        note = "(hold Shift, Ctrl or Alt over a party frame)",
        tip = "Holding Shift, Ctrl or Alt over a party, player or target frame, a small card by the cursor says what each mouse button casts with those keys (the game's Click Bindings, in the spellbook): LMB Regrowth, RMB Rejuvenation.",
        get = function() return CH.On() end,
        set = function(on) ns.db.clickHint = on and true or false end }
end
