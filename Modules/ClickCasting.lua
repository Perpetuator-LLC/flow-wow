-------------------------------------------------------------------------------
-- Flow - ClickCasting.lua
-- Flow Click Casting: a small panel beside the game's own Click Casting window (26.53.144; a big window of its own in 26.53.116).
--
-- "I'd like the flow click casting to open the wow click casting setup, that is where my macros etc are ... it is not clear and I
-- don't understand what is happening so make it more intuitive."
--
--   Flow Click Casting          [X]         Flow Click Casting            [X]
--   All your clicks cast your               1 click doesn't cast your best rank:
--   best ranks.                             Ctrl + Left click
--                                           (i) Thorns: Rank 3, not 4          [Take]
--                                           On no click: (i) (i)
--                                           Now click the Ctrl + Left click line there, then Save.
--
-- The game's window has the list of your clicks, and its Save. Flow doesn't repeat it: it says which of them don't cast your best
-- rank, each with the one thing to do, and nothing else. A macro Flow keeps that's on no click is an icon to take. It comes and
-- goes with the game's window (ClickCheck.lua CC.Watch). One click on the spellbook's tab opens that window (ClickOpen.lua has
-- how, and why not by a call). Where Flow can't open it (a typed command, a fight), the panel stands by itself with a button, or why not.
--
-- What it knows and does is ClickCheck.lua's: the bindings (CC.Now), what a macro should say and whether it does (CC.Sync with
-- `dry`, kept until your spells, macros or clicks change: C.Dirty, no timer), and the writing (CC.Sync). Flow never writes a click
-- binding, and recommends no click for anything: which click casts what is yours.
-------------------------------------------------------------------------------

local _, ns = ...
local C = {}
ns.clickCasting = C

C.ICON = "Interface\\Cursor\\Point"     -- the game's own pointing hand
C.W, C.ROWS, C.ICONS, C.SIZE = 290, 8, 10, 24
local SPELL, MACRO = 1, 2   -- (Enum.ClickBindingType)

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: where a set of keys comes: none, Shift, Ctrl, Alt, then two together, then three. (The game keeps two bits a key.)
function C.KeyPlace(mods)
    mods = tonumber(mods) or 0
    local keys, sum = 0, 0
    for i, bit in ipairs({ 1, 4, 16 }) do
        if math.floor(mods / bit) % 4 > 0 then keys, sum = keys + 1, sum + 2 ^ (i - 1) end
    end
    return keys * 10 + sum + (mods >= 64 and 100 or 0)
end
-- Pure: the bindings in that order; with the same keys, as the buttons sit on the mouse. A new list.
function C.Sort(bindings)
    local out = {}
    for i, b in ipairs(bindings or {}) do out[i] = { b = b, i = i, k = C.KeyPlace(b.modifiers), p = ns.clickCheck.ButtonPlace(b.button) } end
    table.sort(out, function(x, y)
        if x.k ~= y.k then return x.k < y.k end
        if x.p ~= y.p then return x.p < y.p end
        return x.i < y.i
    end)
    for i, e in ipairs(out) do out[i] = e.b end
    return out
end

-- Pure: how a macro of Flow's stands (one the game keeps a little differently is right as it is).
function C.StateOf(e) return e.refused and "refused" or e.odd and "keep" or e.state end
-- Pure: why a macro can't be handed out, in words (nil: it can: what's missing or wrong is made right as you take it).
function C.Cant(e, plan)
    if not plan then return "Flow can't read your macros now." end
    if not e then return "Flow has no macro for it." end
    local s = C.StateOf(e)
    if s == "full" then return "No macro place left: delete one of this character's you don't use (/macro)." end
    if s == "wait" then return "Flow can't make its macro: it would put another one on one of your clicks." end
end

-- Pure: what the panel says. src: {
--   bindings (nil: this client has none to read), whole = is that all of them, press(b) -> words, plan = CC.Sync's dry look (nil: none),
--   old = O.List's, macroOf(index) -> { name, icon }, spellName(id), spellIcon(id), rankOf(id) -> rank, bestOf(name) -> rank }
-- -> { head, good = nothing is wrong, rows = { { press, icon, spell, says, want = the spell whose macro Take hands out, name, cant = why there's none } },
--      free = { { spell, name, icon, want } } (Flow's macros on no click), notes = lines for Ctrl }
function C.Say(src)
    local out = { rows = {}, free = {}, notes = {} }
    local plan, bySpell, on = src.plan, {}, {}
    local own = ns.clickCheck.Own(src.bindings or {})
    for _, e in ipairs(plan and plan.all or {}) do bySpell[e.spell] = e end
    for _, b in ipairs(C.Sort(src.bindings)) do
        if b.type == SPELL then
            local spell = src.spellName(b.actionID)
            local cast, best = src.rankOf(b.actionID), spell and src.bestOf(spell)
            if cast and best and cast < best then
                local e = bySpell[spell]
                local cant = C.Cant(e, plan)
                table.insert(out.rows, { press = src.press(b), icon = src.spellIcon(b.actionID), spell = spell, cast = cast, best = best,
                    says = string.format("%s: Rank %d, not %d", spell, cast, best), want = not cant and spell or nil, name = e and e.name, cant = cant })
            end
        elseif b.type == MACRO then
            local m = src.macroOf(b.actionID)
            if m then on[m.name] = true
            else table.insert(out.rows, { press = src.press(b), says = "its macro is gone", cant = "Put another on this line there." }) end
        end
    end
    for _, e in ipairs(plan and plan.all or {}) do
        local s = C.StateOf(e)
        if (s == "keep" or s == "edit" or s == "refused") and not on[e.name] then
            table.insert(out.free, { spell = e.spell, name = e.name, icon = e.icon, want = e.spell })
        elseif s == "gone" then out.notes[#out.notes + 1] = "You deleted '" .. e.name .. "'. /flow clicks macros brings it back."
        elseif s == "full" then out.notes[#out.notes + 1] = "No macro place left for " .. e.spell .. " (/macro)." end
    end
    for _, e in ipairs(src.old or {}) do
        for _, p in ipairs(e.places) do
            if p.kind == "macro" and p.press then out.notes[#out.notes + 1] = string.format("%s runs your macro '%s', which asks for %s Rank %d. Fine if you meant it.", p.press, p.macro, e.spell, p.cast) end
        end
    end
    local n = #out.rows
    if src.bindings == nil then out.head, out.free = "This client has no click casting for Flow to read.", {}
    elseif n > 0 then out.head = n == 1 and "1 click doesn't cast your best rank:" or n .. " clicks don't cast your best rank:"
    elseif own == 0 then out.head = src.whole and "No spell is on a click yet." or "The game hasn't said yet what's on your clicks."
    else out.head, out.good = "All your clicks cast your best ranks.", true end
    return out
end

-- Pure: how many macros a press would make or bring up to date.
function C.ToDo(plan)
    local n = 0
    for _, e in ipairs(plan and plan.edit or {}) do if not e.odd then n = n + 1 end end
    return n + #(plan and plan.make or {})
end
-- Pure: the line about macros that aren't up to date, and its button. now: { fight, busy = the macro window is open }.
-- -> nil when there's nothing to do; else its words, the button's, and can it be pressed
function C.UpdateLook(plan, now)
    local n = C.ToDo(plan)
    if n == 0 then return nil end
    local words = n == 1 and "1 of Flow's macros isn't up to date." or n .. " of Flow's macros aren't up to date."
    if now.fight then return words, "After this fight", false end
    if now.busy then return words .. " Close the macro window first.", "Update", false end
    return words, "Update", true
end

-- Pure: the panel by itself, the game's window closed: -> is there a button, can it be pressed, and the words with it (nil: none).
-- why, by: ns.clickOpen.Ready's (nil: it's ready); cmd: the game's typed command.
function C.Way(why, by, cmd)
    if not why then return true, true, nil end
    return why == "fight", false, ns.clickOpen.WhyNot(why, by, cmd)
end
-- Pure: the window that's open carries an add-on's mark. w: saved by CC.NoteWindow.
function C.MarkWords(w, cmd)
    if not (w and w.by) then return nil end
    if (w.way or "by hand") == "by hand" then return "Don't change anything here yet: " .. w.by .. " has touched this window, and the Save could be refused. /reload, then open it again." end
    return "Don't change anything here yet: opened this way the Save could be refused. Close it and " .. ns.clickOpen.ByHand(cmd) .. "."
end

-- Pure: what was done, in words. spell: the one asked for, when it wasn't all of them.
function C.DoneWords(plan, why, spell)
    if not plan then return "Nothing done: " .. tostring(why) .. "." end
    local bad, names = {}, {}
    for _, e in ipairs(plan.failed or {}) do bad[e] = true; names[#names + 1] = e.name end
    local function good(list) local n = 0 for _, e in ipairs(list) do if not (bad[e] or e.odd) then n = n + 1 end end return n end
    local made, put = good(plan.make), good(plan.edit)
    if #names > 3 then names = { names[1], names[2], ns.tipRows.More(#names - 2) } end
    if #names > 0 then return "The game refused: " .. table.concat(names, ", ") .. "." end
    if made > 0 and put > 0 then return string.format("%d made, %d brought up to date.", made, put) end
    if made > 0 then return made .. " made." end
    if put > 0 then return put .. " brought up to date." end
    for _, list in ipairs({ plan.full or {}, plan.wait or {} }) do
        for _, e in ipairs(list) do if e.spell == spell then return C.Cant(e, plan) end end
    end
    return "Nothing to do."
end

-- Pure: the tooltips, the first line the title. ctrl: held, for the rest.
function C.HeadTip(say, ctrl)
    local out = { "Flow Click Casting", "Flow keeps a macro for each of your heals, cures and buffs. Put one on a click, and it always casts your best rank." }
    if not ctrl then out[3] = ns.tipRows.HINT return out end
    out[3] = "A click that holds the spell itself keeps the rank it had that day."
    for _, l in ipairs(say and say.notes or {}) do out[#out + 1] = l end
    return out
end
function C.FreeTip(e, ctrl)
    local out = { e.spell, "Click to take its macro. Then click the empty line in the game's window, and press the click you want on that line." }
    out[3] = ctrl and ("The macro '" .. e.name .. "': always your best rank, on whoever your mouse is over.") or ns.tipRows.HINT
    return out
end
function C.RowTip(r)
    return { r.press, string.format("This click casts %s Rank %d. You know Rank %d.", r.spell, r.cast, r.best),
        "Take the macro '" .. tostring(r.name) .. "', click this line in the game's window, then Save. It's your best rank from then on." }
end

-- Pure: where the panel stands beside the game's: its left and top, or nil where there's no room (it stays where it is).
-- rects: { { left, right, top } } of those open; w: this panel's width; screen: the screen's.
function C.Beside(rects, w, screen)
    local left, right, top
    for _, r in ipairs(rects or {}) do
        if r.right and (not right or r.right > right) then right = r.right end
        if r.left and (not left or r.left < left) then left = r.left end
        if r.top and (not top or r.top > top) then top = r.top end
    end
    if not right then return nil end
    if right + 8 + w <= screen then return right + 8, top end
    if left and left - 8 - w >= 0 then return left - 8 - w, top end
    return nil
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------

function C.WindowOpen()
    local f = _G.ClickBindingFrame
    if type(f) ~= "table" or not f.IsShown then return false end
    local ok, shown = pcall(f.IsShown, f)
    return ok and shown and true or false
end
-- (Their own functions, so a self-test hands in a made-up macro list: `io` and `store`.)
function C.Sync(opts) return ns.clickCheck.Sync(opts) end
function C.Busy() return ns.clickCheck.GameIO().busy() end
function C.IndexOf(name) return ns.clickCheck.MacroIndex(name) end

local win, plan
-- What a press would do now, worked out once until something it goes by changes. -> plan (nil: none)
function C.Look()
    if not plan then plan = (C.Sync({ dry = true })) end
    return plan
end

-- What the panel's words are made of, as the game has it now.
function C.Source()
    local CC = ns.clickCheck
    local ok, old = pcall(ns.oldRanks.List)
    local list, whole = CC.Now("Flow Click Casting")
    return { bindings = list, whole = whole, press = CC.PressWords, plan = C.Look(), old = ok and old or {},
        macroOf = ns.clickHint.MacroOf, rankOf = CC._rankOf,
        spellName = function(id) return (ns.api.SpellInfo(id or 0)) end, spellIcon = function(id) return (select(2, ns.api.SpellInfo(id or 0))) end,
        bestOf = function(name) local b = ns.ranks and ns.ranks.book[name] return b and b.n or nil end }
end

local function say(text)
    if not win then return end
    win.said = text
    C.Paint()
end
local FIGHT = "The game locks macros and clicks in a fight: after it."

-- Makes and corrects macros: all of them, or one spell's (which also brings back one you deleted). Never in a fight, and never
-- one that's right already. -> CC.Sync's plan, why there's none
function C.Update(spell)
    if ns.clickCheck.InCombat() then say(FIGHT) return nil, "in a fight" end
    local one = spell and { [spell] = true } or nil
    local did, why = C.Sync({ asked = true, only = one, want = one })
    -- (Said here: the chat line about new macros isn't needed as well.)
    local store = ns.db and ns.db.clickMacros
    if did and store then store.told = store.told or {}; ns.clickCheck.MarkTold({ make = did.make }, store.told) end
    C.Dirty()
    say(C.DoneWords(did, why, spell))
    return did, why
end

-- Puts a spell's macro on your cursor, made or put right first when it has to be: only ever from a press or a drag of yours.
-- row: one of C.Say's; pickup: the game's (a self-test's own). -> true
function C.Take(row, pickup)
    if not (row and row.want) then return false end
    if ns.clickCheck.InCombat() then say(FIGHT) return false end
    pickup = pickup or PickupMacro
    if not pickup then return false end
    local function find()
        for _, e in ipairs((C.Look() or {}).all or {}) do
            if e.spell == row.want then return C.StateOf(e) == "keep" and C.IndexOf(e.name) or nil end
        end
    end
    local index = find()
    if not index then
        C.Update(row.want)   -- (it says what went wrong, when something did)
        index = find()
        if not index then return false end
    end
    local ok, err = pcall(pickup, index)
    if not ok then say("The game didn't give it: " .. tostring(err)) return false end
    if row.press then say("Now click the " .. row.press .. " line there, then Save.")
    else say("Now click the empty line there, press the click you want on that line, then Save.") end
    return true
end

-------------------------------------------------------------------------------
-- The panel
-------------------------------------------------------------------------------

local function tip(self, lines)
    ns.Tip(self, "ANCHOR_RIGHT")
    for i, l in ipairs(lines) do
        if i == 1 then GameTooltip:AddLine(l, 1, 0.82, 0, true)
        elseif l == ns.tipRows.HINT then GameTooltip:AddLine(l, 0.5, 0.5, 0.5, true)
        else GameTooltip:AddLine(l, 1, 1, 1, true) end
    end
    if ns.clickCheck.InCombat() then GameTooltip:AddLine(FIGHT, 1, 0.4, 0.4, true) end
    GameTooltip:Show()
end
local hovered
-- region:lines() -> its tooltip's lines now (nil: none). It follows Ctrl.
local function tipped(region, lines)
    region:SetScript("OnEnter", function(self)
        local l = lines(self)
        if l then hovered = self; tip(self, l) end
    end)
    region:SetScript("OnLeave", function() hovered = nil; GameTooltip:Hide() end)
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if hovered and tostring(key):find("CTRL", 1, true) and hovered:IsVisible() then hovered:GetScript("OnEnter")(hovered) end
end)

local function words(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    return fs
end

local function row(f, i)
    local r = f.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f)
    f.rows[i] = r
    r:EnableMouse(true)
    r:RegisterForDrag("LeftButton")
    r:SetScript("OnDragStart", function(self) C.Take(self.row) end)
    r.press = words(r, "GameFontNormalSmall")
    r.press:SetPoint("TOPLEFT")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16); r.icon:SetPoint("TOPLEFT", 0, -15); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.says = words(r)
    r.says:SetPoint("TOPLEFT", 21, -17)
    r.cant = words(r)
    r.cant:SetPoint("TOPLEFT", 21, -32)
    r.cant:SetTextColor(unpack(ns.theme.muted))
    r.go = ns.theme.PanelButton(r, "Take", 58, 20)
    r.go:SetPoint("TOPRIGHT", 0, -11)
    r.go:SetScript("OnClick", function() C.Take(r.row) end)
    for _, part in ipairs({ r, r.go }) do tipped(part, function() return r.row and r.row.want and C.RowTip(r.row) end) end
    return r
end
local function icon(f, i)
    local b = f.icons[i]
    if b then return b end
    b = CreateFrame("Button", nil, f)
    f.icons[i] = b
    b:SetSize(C.SIZE, C.SIZE)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints(); b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.25)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self) C.Take(self.row) end)
    b:SetScript("OnDragStart", function(self) C.Take(self.row) end)
    tipped(b, function(self) return self.row and C.FreeTip(self.row, ns.hands.Ctrl()) end)
    return b
end

local function saved()
    ns.db.clickMacros.card = ns.db.clickMacros.card or {}
    return ns.db.clickMacros.card
end
local function tab() ns.gameButtons.Repaint("clickCasting") end
local function build()
    local f = CreateFrame("Frame", "FlowClickCasting", UIParent)
    f:SetSize(C.W, 80)
    f:SetPoint("CENTER", 260, 60)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.title = ns.theme:TitleBar(f, "Flow Click Casting", C.ICON)
    local p = saved().point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(saved, "point"), true)
    tinsert(UISpecialFrames, "FlowClickCasting")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f.head = CreateFrame("Frame", nil, f)
    f.head:EnableMouse(true)
    f.head.text = words(f.head, "GameFontHighlight")
    f.head.text:SetPoint("TOPLEFT"); f.head.text:SetPoint("RIGHT")
    tipped(f.head, function() return C.HeadTip(f.say, ns.hands.Ctrl()) end)
    f.rows, f.icons = {}, {}
    f.free, f.old, f.status = words(f), words(f), words(f, "GameFontNormalSmall")
    f.update = ns.theme.PanelButton(f, "Update", 110, 20)
    f.update:SetScript("OnClick", function() C.Update() end)
    f.open = ns.theme.PanelButton(f, "Open Click Casting", 160, 22)
    f.open:SetScript("OnEnter", function(self) ns.clickOpen.Arm(self, { from = "by Flow's panel" }) end)
    f.open:SetScript("OnClick", function() C.Paint() end)   -- (only where the secure button isn't over it: the words say why)
    f:SetScript("OnShow", tab)
    f:SetScript("OnHide", function() if hovered then hovered = nil; GameTooltip:Hide() end f.said, f.stood = nil, nil; tab() end)
    f:Hide()
    return f
end

-- Beside the game's Click Casting, and what the game opens with it, when those stand somewhere new.
local function stand()
    if not C.WindowOpen() then return end
    local s, rects, key = UIParent:GetEffectiveScale(), {}, ""
    for _, name in ipairs({ "ClickBindingFrame", "PlayerSpellsFrame", "MacroFrame" }) do
        local w = _G[name]
        if type(w) == "table" and w.IsShown and w:IsShown() and w:GetRight() then
            local k = w:GetEffectiveScale() / s
            local r = { left = w:GetLeft() * k, right = w:GetRight() * k, top = w:GetTop() * k }
            rects[#rects + 1] = r
            key = key .. string.format("%s %d %d %d;", name, r.left, r.right, r.top)
        end
    end
    if win.stood == key then return end   -- (you may have moved the panel since)
    win.stood = key
    local left, top = C.Beside(rects, win:GetWidth(), UIParent:GetWidth())
    if left then win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top) end
end

function C.Paint()
    if not (win and win:IsShown()) then return end
    local open, fight = C.WindowOpen(), ns.clickCheck.InCombat()
    local d = C.Say(C.Source())
    win.say = d
    local y, pad, inner = ns.theme.TITLE_H + 10, 12, C.W - 24
    local function put(region, h, gap) ns.ui.Across(region, -y, pad); y = y + h + (gap or 6) end
    -- A line of words, as many lines as it takes; nil hides it.
    local function line(fs, text, color, gap)
        fs:SetShown(text ~= nil)
        if not text then return end
        fs:SetWidth(inner)
        ns.ui.Say(fs, text)
        fs:SetTextColor(color[1], color[2], color[3])
        put(fs, math.max(12, fs:GetStringHeight() or 12), gap)
    end
    win.head.text:SetWidth(inner)
    ns.ui.Say(win.head.text, d.head)
    win.head.text:SetTextColor(unpack(d.good and ns.theme.good or { 1, 1, 1 }))
    local headH = math.max(14, win.head.text:GetStringHeight() or 14)
    win.head:SetHeight(headH)
    put(win.head, headH, 8)

    for i = 1, math.max(#win.rows, math.min(#d.rows, C.ROWS)) do
        local r, e = row(win, i), i <= C.ROWS and d.rows[i] or nil
        r.row = e
        r:SetShown(e ~= nil)
        if e then
            ns.ui.Say(r.press, e.press)
            r.icon:SetShown(e.icon ~= nil)
            if e.icon then r.icon:SetTexture(e.icon) end
            ns.ui.Say(r.says, e.says)
            r.says:SetTextColor(unpack(ns.theme.bad))
            r.cant:SetShown(e.cant ~= nil)
            r.cant:SetWidth(inner - 21)
            ns.ui.Say(r.cant, e.cant or "")
            r.go:SetShown(e.want ~= nil and open)
            r.go:SetEnabled(not fight)
            local h = 32 + (e.cant and math.max(12, r.cant:GetStringHeight() or 12) or 0)
            r:SetHeight(h)
            put(r, h)
        end
    end

    local free = open and #d.free or 0
    line(win.free, free > 0 and "Flow's macros on no click:" or nil, ns.theme.muted, 4)
    for i = 1, math.max(#win.icons, free) do
        local b, e = icon(win, i), i <= free and d.free[i] or nil
        b.row = e
        b:SetShown(e ~= nil)
        if e then
            b.tex:SetTexture(e.icon or C.ICON)
            b.tex:SetDesaturated(fight)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", pad + (i - 1) % C.ICONS * (C.SIZE + 2), -(y + math.floor((i - 1) / C.ICONS) * (C.SIZE + 2)))
        end
    end
    if free > 0 then y = y + math.ceil(free / C.ICONS) * (C.SIZE + 2) + 6 end

    local text, button, can = C.UpdateLook(C.Look(), { fight = fight, busy = C.Busy() })
    line(win.old, text, ns.theme.muted, 4)
    win.update:SetShown(text ~= nil)
    if text then
        win.update:SetText(button)
        win.update:SetEnabled(can)
        win.update:ClearAllPoints()
        win.update:SetPoint("TOPLEFT", pad, -y)
        y = y + 26
    end

    -- By itself: the button that opens the game's window, or why it can't.
    local has, press, why = false, false, nil
    if not open then
        local ready, how, by = ns.clickOpen.Ready()
        has, press, why = C.Way(not ready and how or nil, by, _G.SLASH_CLICKCASTING1)
    end
    win.open:SetShown(has)
    if has then
        win.open:SetEnabled(press)
        win.open:ClearAllPoints()
        win.open:SetPoint("TOPLEFT", pad, -y)
        y = y + 28
    end
    local mark = open and C.MarkWords(ns.db.clickMacros and ns.db.clickMacros.window, _G.SLASH_CLICKCASTING1) or nil
    line(win.status, mark or win.said or why or nil, mark and ns.theme.bad or (win.said and { 1, 0.82, 0 }) or ns.theme.muted)
    win:SetHeight(y + 6)
end

-- The panel is drawn again, once, in a frame with room, however often it's asked.
function C.Repaint()
    if win and win:IsShown() then ns.perf.Soon("Flow Click Casting", function() if win:IsShown() then stand(); C.Paint() end end) end
end
-- Your spells, macros or clicks changed: what a press would do is worked out again when it's next asked for.
function C.Dirty()
    plan = nil
    C.Repaint()
end
ns.oldRanks.Repaint = C.Repaint   -- (its list changed)
ns:On("SPELLS_CHANGED", C.Dirty)
ns:On("LEARNED_SPELL_IN_TAB", C.Dirty)
ns:On("UPDATE_MACROS", C.Dirty)
ns:On("PLAYER_REGEN_DISABLED", C.Repaint)
ns:On("PLAYER_REGEN_ENABLED", C.Repaint)

function C.Open()
    GameTooltip:Hide()
    win = win or build()
    win:Show()
    stand()
    C.Paint()
end
-- The game's window came up (in its own time: nothing of Flow's runs while the game opens it), and closed.
function C.Opened()
    plan = nil
    ns.perf.Soon("Flow Click Casting, opened", function() if C.WindowOpen() then C.Open() end end)
end
function C.Closed() if win then win:Hide() end end
function C.IsOpen() return win ~= nil and win:IsShown() end
function C.Toggle() if C.IsOpen() then win:Hide() else C.Open() end end
function C._Frame() return win end   -- (tests)
function C._Plan(p) plan = p end     -- (tests: put back after)

local TIP = "Opens the game's Click Casting, with Flow's macros beside it: put one on a click, and it always casts your best rank."
ns:Register("gameButton", "clickCasting", { order = 21, frames = { "PlayerSpellsFrame.SpellBookFrame", "SpellBookFrame" }, beside = "spellbook",
    label = "Flow Click Casting", icon = C.ICON, tip = TIP, click = function() C.Toggle() end, isOpen = function() return C.IsOpen() end,
    arm = function(tabButton) return ns.clickOpen.Arm(tabButton, { from = "by Flow's tab" }) end })
ns:Register("menuWindow", "clickCasting", { label = "Click Casting", title = "Flow Click Casting", order = 85, tip = "Flow Click Casting: " .. TIP,
    open = function() C.Toggle() end,
    arm = function(r) return ns.clickOpen.Arm(r, { from = "from Flow's menu", after = function() ns.menu:Close() end }) end })

-- (A typed command is no press the game could be handed: the panel comes, with its button.)
ns.commands.clicking = function() C.Toggle() end
ns.commands.clickcasting = ns.commands.clicking
