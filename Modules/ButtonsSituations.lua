-------------------------------------------------------------------------------
-- Flow - ButtonsSituations.lua
-- (0.35.991) Flow Buttons' editor by situation.
--
-- "The user should be able to right-click, go to edit buttons, click button 1's key, and see what's
-- assigned for each mode, and maybe a toggle to see all of them: 'I'm in cat form and in combat: what
-- all the buttons look like'. Then change any or all of them, copy that to another mode ('I'm in bear
-- form, copy cat form') ... A reset to default."
--
-- On a button's tab in Flow Buttons (ButtonsView.lua), with its presses (26.52.57: a tab a button):
--   View [ Cat Form, in a fight (now) ]        the situation the presses are shown for; a click on a press
--                                              chooses its spell for that situation
--   [ Using my changes ] [ Copy to... ] [ Reset to Flow's ]   yours or Flow's in this situation, its choices
--                                              for another situation too, and back to Flow's default
--   [ All situations ]                         the tab becomes the list: every situation, every button's presses
-- The situation you're in is followed until you pick one; "(now)" marks it. The rule and the tables are
-- Situations.lua's (S.Table, S.Copy, S.Reset); this file only shows them.
-------------------------------------------------------------------------------

local _, ns = ...
local V = ns.buttonsView
if not V then return end

V.ALL_ROW = 20        -- a row of the list of all situations
V.ALL_ICON = 15
V.sit = nil           -- the situation picked (nil: the one you're in, followed)
V.allOn = false       -- the list of all situations shown

local function S() return ns.situations end
local function fighting() return InCombatLockdown() and true or false end
local function frameOf() return V._Frame and V._Frame() or nil end
local function say(text)
    local f = frameOf()
    if f and f.status then f.status:SetText(text or "") end
end

-- The situation the presses are shown for.
function V.SitKey()
    local Sm = S()
    if not Sm then return nil end
    return V.sit or Sm.Now()
end
-- Is a situation other than the one you're in picked?
function V.SitPicked()
    local Sm = S()
    return Sm ~= nil and V.sit ~= nil and V.sit ~= Sm.Now()
end
local tableMemo = { key = nil, at = -1, t = nil }
local function tableFor(key)
    local now = GetTime()
    if tableMemo.key == key and tableMemo.t and now - tableMemo.at < 0.5 then return tableMemo.t end
    local ok, t = pcall(S().Table, key)
    tableMemo.key, tableMemo.at, tableMemo.t = key, now, ok and t or {}
    return tableMemo.t
end
function V.SitForget() tableMemo.t = nil end
-- For ButtonsView's presses: -> picked (false: the cell shows what the buttons hold now), the cell
-- { step, mine } or nil, the situation's key.
function V.SitCell(b, slot)
    if not V.SitPicked() then return false, nil, V.SitKey() end
    local t = tableFor(V.sit)
    return true, t[b] and t[b][slot] or nil, V.sit
end
-- Picks a situation (nil: follow the one you're in).
function V.SetSit(key)
    local Sm = S()
    if key ~= nil and not (Sm and Sm.IsKey(key)) then return false end
    V.sit = key
    V:Fill()
    return true
end

-------------------------------------------------------------------------------
-- The menus
-------------------------------------------------------------------------------
local function countWords(n) return n > 0 and string.format("  |cffffa040%d yours|r", n) or "" end
-- The situations to pick from: "the one I'm in" first, then each.
function V.SitItems()
    local Sm, P = S(), ns.buttonPins
    local now, store = Sm.Now(), P.Store()
    local items = { { title = true, text = "Show the presses for" } }
    items[#items + 1] = { text = "The situation I'm in (" .. Sm.Name(now) .. ")", radio = true, checked = V.sit == nil,
        tip = "The presses shown follow you: change form and they are that form's.",
        func = function() V.SetSit(nil) end }
    for _, key in ipairs(Sm.Keys()) do
        items[#items + 1] = { text = Sm.Name(key) .. (key == now and "  |cff999999(now)|r" or "") .. countWords(Sm.Count(store, key)),
            radio = true, checked = V.sit == key,
            tip = "What each button's key and presses cast in this situation. Click a press to choose its spell for it.",
            func = function() V.SetSit(key) end }
    end
    return items
end
-- (0.35.996) Are your changes in use in the shown mode? And the switch (out of a fight). -> true when it changed
function V.SitUsing()
    local Sm = S()
    return Sm ~= nil and Sm.MineOn(V.SitKey())
end
function V.SitUse(on)
    local Sm, P = S(), ns.buttonPins
    local key = V.SitKey()
    if fighting() or not (Sm and P and key) then return false end
    if not Sm.SetMine(key, on) then return false end
    ns.buttonPlan.Invalidate()
    ns:Log("buttons", string.format("situations: %s uses %s", Sm.Name(key), on and "your changes" or "Flow's choices"))
    say(string.format("%s: %s.", Sm.Name(key), on and "your changes are in use" or "Flow's choices are in use (yours are kept)"))
    V.SitForget()
    P.Changed()
    return true
end
-- Copies the shown situation's choices to another. -> true when done
function V.SitCopy(to)
    local Sm, P = S(), ns.buttonPins
    local from = V.SitKey()
    if fighting() or not (Sm and P and from and Sm.IsKey(to)) or from == to then return false end
    local n = Sm.Copy(P.Store(), from, to, P.Pinnable)
    ns.buttonPlan.Invalidate()
    ns:Log("buttons", string.format("situations: %s copied to %s (%d press(es) of yours)", Sm.Name(from), Sm.Name(to), n))
    say(string.format("%s now has the same choices as %s (%d of yours; the rest is Flow's default there).", Sm.Name(to), Sm.Name(from), n))
    V.SitForget()
    P.Changed()
    return true
end
function V.CopyItems()
    local Sm = S()
    local from = V.SitKey()
    local items = { { title = true, text = "Copy " .. Sm.Name(from) .. " to" } }
    for _, key in ipairs(Sm.Keys()) do
        if key ~= from then
            items[#items + 1] = { text = Sm.Name(key), disabled = fighting(),
                tip = "Every press you chose for " .. Sm.Name(from) .. " becomes " .. Sm.Name(key) .. "'s too, and a press you left to Flow there is Flow's here. "
                    .. "A spell that can't be cast in " .. Sm.Name(key) .. " gives way to Flow's default.",
                func = function() V.SitCopy(key) end }
        end
    end
    return items
end
-- Back to Flow's default: all = every situation, else the one shown. -> true when done
function V.SitReset(all)
    local Sm, P = S(), ns.buttonPins
    if fighting() or not (Sm and P) then return false end
    local key = (not all) and V.SitKey() or nil
    local n = Sm.Reset(P.Store(), key)
    ns.buttonPlan.Invalidate()
    ns:Log("buttons", string.format("situations: %s back to Flow's default (%d choice(s) went)", key and Sm.Name(key) or "every situation", n))
    say(string.format("%s: Flow's default again (%d of yours went).", key and Sm.Name(key) or "Every situation", n))
    V.SitForget()
    P.Changed()
    return true
end
-- Every press of button b back to Flow's default, in every situation. -> true when done
function V.SitResetButton(b)
    local P = ns.buttonPins
    if fighting() or not P then return false end
    for _, slot in ipairs(P.SLOTS) do P.ClearPress(b, slot) end
    ns:Log("buttons", string.format("situations: button %d back to Flow's default", b))
    say(string.format("%s: Flow's default on every press again, in every situation.", V.Title(b)))
    P.Changed()
    return true
end
function V.ResetItems()
    local Sm, P = S(), ns.buttonPins
    local key = V.SitKey()
    local store = P.Store()
    local total = 0
    for _, k in ipairs(Sm.Keys()) do total = total + Sm.Count(store, k) end
    local items = { { title = true, text = "The spells you chose, back to Flow's default" } }
    local b = tonumber(V.tab)
    if b then
        items[2] = { text = V.Title(b) .. ", every situation", disabled = fighting() or type(store[b]) ~= "table" or next(store[b]) == nil,
            tip = "Every press of this button back to Flow's default, in every situation. The other buttons keep your choices.",
            func = function() V.SitResetButton(b) end }
    end
    items[#items + 1] = { text = "Every button, " .. Sm.Name(key) .. countWords(Sm.Count(store, key)), disabled = fighting() or Sm.Count(store, key) == 0,
        tip = "Every press in this situation back to Flow's default. The other situations keep your choices.",
        func = function() V.SitReset(false) end }
    items[#items + 1] = { text = "Every button, every situation" .. countWords(total), disabled = fighting() or next(store) == nil,
        tip = "Every press in every situation back to Flow's default. Keys, places and jobs stay.",
        func = function() V.SitReset(true) end }
    return items
end
local function openMenu(build)
    if not ns.menu then return false end
    local ok, items = pcall(build)
    if not ok then ns:Log("buttons", "situations menu: " .. tostring(items)) return false end
    ns.menu:Open(items, { again = build })
    return true
end

-------------------------------------------------------------------------------
-- The strip and the list
-------------------------------------------------------------------------------
local function small(parent, text, w) return ns.theme.PanelButton(parent, text, w, 20) end
local tip = ns.TipOnHover
local function iconOf(step) return V.IconOf and V.IconOf(step) or nil end

local function buildStrip(f)
    local s = {}
    s.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.label:SetText("View")
    s.pick = small(f, "", V.PICK_MIN)
    s.pick:SetScript("OnClick", function() openMenu(V.SitItems) end)
    tip(s.pick, { "Which situation the presses are shown for", "A situation is your form (or hidden: Prowl, Stealth) and whether you're in a fight. "
        .. "Each press casts your choice for the situation you're in, else Flow's default. Pick one to see and change the presses for it." })
    -- (0.35.996) Per mode: "Use Flow's choices" / "Use my changes". Off keeps your choices and uses none.
    s.use = small(f, "", 146)
    s.use:SetScript("OnClick", function() V.SitUse(not V.SitUsing()) end)
    tip(s.use, function()
        local Sm = S()
        return { "Flow's choices or your changes, for " .. Sm.Name(V.SitKey()) .. ", on every button",
            V.SitUsing() and "Your changes are in use here: a press you chose casts your spell, the rest are Flow's. Click: use Flow's choices (yours are kept)."
                or "Flow's choices are in use here; your changes are kept but not used. Click: use them again." }
    end)
    s.copy = small(f, "Copy to...", 100)
    s.copy:SetPoint("LEFT", s.use, "RIGHT", 6, 0)
    s.copy:SetScript("OnClick", function() openMenu(V.CopyItems) end)
    tip(s.copy, { "Copy to another situation", "This situation's choices, on every button, become another's: \"I'm in Bear Form, copy Cat Form\"." })
    s.reset = small(f, "Reset presses...", 130)
    s.reset:SetPoint("LEFT", s.copy, "RIGHT", 6, 0)
    s.reset:SetScript("OnClick", function() openMenu(V.ResetItems) end)
    tip(s.reset, { "The spells you chose, back to Flow's default", "This button's, this situation's on every button, or all of them." })
    s.all = small(f, "All situations", 120)
    s.all:SetPoint("LEFT", s.reset, "RIGHT", 6, 0)
    s.all:SetScript("OnClick", function() V.SetAll(true) end)
    tip(s.all, { "All situations", "Every situation with what each button's key and presses cast in it. Click a line there to see and change it here." })
    return s
end
-- The strip is on a button's tab only; the list only while it's asked for.
function V.HideStrip(f, list)
    for _, c in pairs(f.sitStrip or {}) do c:Hide() end
    if f.sitAll then f.sitAll:SetShown(list and true or false) end
end

-- The list of every situation, in the tab's place.
local function buildAll(f)
    local a = CreateFrame("Frame", nil, f)
    a:SetPoint("TOPLEFT", 0, V.TOP)
    a:SetPoint("TOPRIGHT", 0, V.TOP)
    a.back = small(a, "Back", 80)
    a.back:SetPoint("TOPLEFT", V.EDGE, 0)
    a.back:SetScript("OnClick", function() V.SetAll(false) end)
    tip(a.back, { "Back to the button" })
    a.note = a:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    a.note:SetPoint("LEFT", a.back, "RIGHT", 10, 0)
    a.note:SetText("Every situation. Click one to see its presses and change them.")
    a.heads = {}
    for b = 1, 4 do
        a.heads[b] = a:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        a.heads[b]:SetPoint("TOPLEFT", 8 + V.ALL_X + (b - 1) * V.ALL_STEP, -26)
        a.heads[b]:SetWidth(V.ALL_STEP - 8)
        a.heads[b]:SetJustifyH("LEFT")
        a.heads[b]:SetWordWrap(false)
    end
    a.rows = {}
    return a
end
V.ALL_X, V.ALL_STEP = 210, 5 * (V.ALL_ICON + 2) + 10   -- where the first button's icons start, and one button's width
V.ALL_TOP = -42
local function allRow(a, i)
    local r = a.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, a)
    r:SetHeight(V.ALL_ROW)
    r:SetPoint("TOPLEFT", 8, V.ALL_TOP - (i - 1) * V.ALL_ROW)
    r:SetPoint("TOPRIGHT", -8, V.ALL_TOP - (i - 1) * V.ALL_ROW)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.12)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(1, 0.55, 0.1, 0.18)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetWidth(V.ALL_X - 10)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.icons = {}
    for b = 1, 4 do
        r.icons[b] = {}
        for n = 1, 5 do
            local tex = r:CreateTexture(nil, "ARTWORK")
            tex:SetSize(V.ALL_ICON, V.ALL_ICON)
            tex:SetPoint("LEFT", V.ALL_X + (b - 1) * V.ALL_STEP + (n - 1) * (V.ALL_ICON + 2), 0)
            tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            r.icons[b][n] = tex
        end
    end
    r:SetScript("OnClick", function(self) if self.key then V.allOn = false; V.SetSit(self.key) end end)
    tip(r, function()
        local Sm, P = S(), ns.buttonPins
        local lines = { Sm.Name(r.key) }
        local t = r.tab or {}
        for b = 1, ns.buttons.Count() do
            local parts = {}
            for _, slot in ipairs(P.SLOTS) do
                local c = t[b] and t[b][slot]
                if c then parts[#parts + 1] = P.NAMES[slot] .. " " .. P.Name(c.step) .. (c.mine and " (yours)" or "") end
            end
            lines[#lines + 1] = V.Title(b) .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing")
        end
        lines[#lines + 1] = "Click: see its presses, and change them."
        return lines
    end)
    a.rows[i] = r
    return r
end
-- Draws the list from y down. -> the next free y
function V.DrawSits(f, y)
    f.sitAll = f.sitAll or buildAll(f)
    local a = f.sitAll
    a:Show()
    local Sm, P = S(), ns.buttonPins
    local keys = Sm.Keys()
    local now, shown, count = Sm.Now(), V.SitKey(), ns.buttons.Count()
    for b = 1, 4 do a.heads[b]:SetShown(b <= count); a.heads[b]:SetText(V.Title(b)) end
    for i, key in ipairs(keys) do
        local r = allRow(a, i)
        local ok, t = pcall(Sm.Table, key)
        t = ok and t or {}
        r.key, r.tab = key, t
        r.name:SetText(Sm.Name(key) .. (key == now and "  |cff999999(now)|r" or ""))
        r.sel:SetShown(key == shown)
        for b = 1, 4 do
            for n, slot in ipairs(P.SLOTS) do
                local tex = r.icons[b][n]
                local c = b <= count and t[b] and t[b][slot] or nil
                tex:SetShown(b <= count)
                tex:SetTexture(c and iconOf(c.step) or "Interface\\Icons\\INV_Misc_QuestionMark")
                tex:SetDesaturated(c == nil)
                tex:SetAlpha(c and 1 or 0.2)
                -- (Yours: Flow's accent, as the presses' edges mark them.)
                if c and c.mine then tex:SetVertexColor(1, 0.75, 0.45) else tex:SetVertexColor(1, 1, 1) end
            end
        end
        r:Show()
    end
    for i = #keys + 1, #a.rows do a.rows[i]:Hide() end
    local h = -V.ALL_TOP + #keys * V.ALL_ROW
    a:SetHeight(h)
    return y - h - 6
end
function V.SetAll(on)
    V.allOn = on and true or false
    V:Fill()
    return V.allOn
end

-------------------------------------------------------------------------------
-- Does everything fit? (0.35.1044; 26.52.57: every control of the tab shown, not only this strip)
-------------------------------------------------------------------------------
-- Pure: lefts and rights of the window and each control. -> how many pixels the furthest one sticks out past the
-- window's right edge (0 or less: it fits), and its name
function V.Overflow(winRight, parts)
    local worst, name = nil, nil
    for n, right in pairs(parts or {}) do
        if type(right) == "number" and (worst == nil or right > worst) then worst, name = right, n end
    end
    if not (worst and type(winRight) == "number") then return nil, nil end
    return worst - winRight, name
end
V.fit = nil   -- the last measure: { over, name, tab, at }
local function wordsWidth(fs)
    if not fs then return nil end
    if fs.GetUnboundedStringWidth then
        local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
        if ok and type(w) == "number" and w > 0 then return w end
    end
    return fs:GetStringWidth()
end
function V.MeasureFit()
    local f = frameOf()
    if not (f and f:IsVisible() and f.GetRight) then return nil end
    local parts, cut = {}, nil
    for _, c in ipairs(V.Shown()) do
        if c.frame.GetRight then parts[c.name] = c.frame:GetRight() end
        -- (Words cut with "..." are whole in their tooltip: only told, not a fault.)
        if c.label and c.label.GetWidth and (wordsWidth(c.label) or 0) > (c.label:GetWidth() or 0) + 1 and c.label:GetWidth() > 0 then cut = c.name end
    end
    local over, name = V.Overflow(f:GetRight(), parts)
    if over == nil then return nil end
    V.fit = { over = over, name = name, tab = V.tab, cut = cut, at = GetTime() }
    -- (A control past the edge is a fault of ours: once, in Flow Problems.)
    if over > 1 and ns.problems and ns.problems.Note then
        pcall(ns.problems.Note, "overlap", "Flow Buttons", string.format("Flow Buttons' %s sticks out %d px past the window", name, math.floor(over + 0.5)))
    end
    return over, name
end
function V.FitLines()
    local v = V.fit
    if not v then return { "Flow Buttons: not measured (not opened since the reload)" } end
    return { string.format("Flow Buttons, tab %s: %s (furthest: %s, %+d px from the right edge)%s", tostring(v.tab),
        v.over > 1 and "sticks out" or "fits", tostring(v.name), math.floor(v.over + 0.5), v.cut and ("; words cut: " .. v.cut) or "") }
end

-- (26.52.1) "The situation select button text goes past the boundaries of the button": "Travel Form, out of a fight
-- (now)" on a 170 px picker ran out of both ends, over "View". The picker is as wide as its words, its right edge
-- at the window's, "View" left of it with a gap. Words still too long for that: drawn smaller or cut, whole on
-- hover (TextFit.lua, as every Flow button).
V.PICK_MIN = 120      -- its narrowest
V.PICK_PAD = 24       -- room around its words
V.PICK_GAP = 8        -- between "View" and the picker
V.PICK_CLEAR = 110    -- kept clear at the left, for "Presses"
-- Pure: the picker's width for words textW wide, with room px at most. -> px
function V.PickWidth(textW, room)
    local w = (type(textW) == "number" and textW or 0) + V.PICK_PAD
    if type(room) == "number" then w = math.min(w, room) end
    return math.floor(math.max(V.PICK_MIN, w) + 0.5)
end
-- The picker, on the row of "Presses". -> the next free y
function V.DrawPick(f, y)
    f.sitStrip = f.sitStrip or buildStrip(f)
    local s, Sm = f.sitStrip, S()
    local key = V.SitKey()
    s.pick:SetText(Sm.Name(key) .. (key == Sm.Now() and " (now)" or ""))
    local room = V.WIDTH - 2 * V.EDGE - V.PICK_CLEAR - (s.label:GetStringWidth() or 30) - V.PICK_GAP
    s.pick:SetWidth(V.PickWidth(wordsWidth(s.pick:GetFontString()), room))
    s.pick:ClearAllPoints()
    s.pick:SetPoint("TOPRIGHT", f, "TOPLEFT", V.WIDTH - V.EDGE, y + 4)
    s.label:ClearAllPoints()
    s.label:SetPoint("RIGHT", s.pick, "LEFT", -V.PICK_GAP, 0)
    s.pick:Show(); s.label:Show()
    return y - 24
end
-- The row under the presses. -> the next free y
function V.DrawStrip(f, y)
    local s = f.sitStrip
    local fight = fighting()
    s.use:ClearAllPoints()
    s.use:SetPoint("TOPLEFT", V.EDGE, y)
    s.use:SetText(V.SitUsing() and "Using my changes" or "Using Flow's choices")
    for _, c in ipairs({ s.use, s.copy, s.reset }) do c:SetEnabled(not fight); c:Show() end
    s.all:Show()
    return y - 24
end

-- A press's menu chose something: the tables are read again.
local P0 = ns.buttonPins
if P0 and P0.Changed then
    local changed = P0.Changed
    function P0.Changed()
        V.SitForget()
        changed()
    end
end
