-------------------------------------------------------------------------------
-- Flow - ClickCasting.lua
-- Flow Click Casting: what each of your clicks casts, the macros Flow keeps for them, and the way to change one (26.53.116).
--
-- "What I really want to see is the click casting ... a flow window that handles the macros and creates them and then
-- checks that they're synced and up to date ... They're gray if everything's up to date. If not, they're red, and the user
-- can click them and it'll update their macros. And then once their macros are created, they can assign those to click casting."
--
--   Flow Click Casting                                                            [X]
--   To change a click, open the game's window: type /clickcasting ...
--   Your clicks
--   Left click                Target                       the game's own
--   Shift + Left click   [i]  Rejuvenation                 up to date            [Take]
--   Nothing on: Middle click
--   Flow's macros
--   F Cure Poison        [i]  Cure Poison                  on no click           [Take]
--                                                                       [ Up to date ]
--
-- Everything it knows and does is Modules/ClickCheck.lua's: the bindings (CC.Now), what a macro should say and whether it does
-- (CC.Sync with `dry`), and the writing (CC.Sync). The button goes grey only when that dry look, done again after the press, finds
-- nothing. The look is kept until your spells, macros or clicks change (C.Dirty): no timer.
--
-- Old ranks are here too. They had a window of their own (Flow Spell Ranks, 26.53.71), with the same macros and the same way to
-- put one on a click: a click that holds an old rank is now red on its own line, and what's on your bars or in your macros comes last.
--
-- Flow neither opens the game's Click Casting window nor writes a click binding: the Save there would be refused, or worse
-- (docs/ARCHITECTURE.md, "Flow Click Casting"). It says the way, stands beside that window once it's open, and hands you the macro.
-------------------------------------------------------------------------------

local _, ns = ...
local C = {}
ns.clickCasting = C

C.ICON = "Interface\\Cursor\\Point"     -- the game's own pointing hand
C.W, C.LINE_H, C.LINES = 560, 22, 26
C.FREE = 4                              -- clicks with nothing on them that are named
local SPELL, MACRO, INTERACTION, PET = 1, 2, 3, 4   -- (Enum.ClickBindingType)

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
-- Pure: the clicks with nothing on them, in one line, or nil. Only the three buttons every mouse has, with one key at most.
function C.Free(used, press)
    local out = {}
    for _, mods in ipairs({ 0, 3, 12, 48 }) do
        for _, button in ipairs({ "BUTTON1", "BUTTON3", "BUTTON2" }) do
            local words = press({ button = button, modifiers = mods })
            if not used[words] then out[#out + 1] = words end
        end
    end
    if #out == 0 then return nil end
    local shown = {}
    for i = 1, math.min(#out, C.FREE) do shown[i] = out[i] end
    return "Nothing on: " .. table.concat(shown, ", ") .. (#out > C.FREE and string.format(" and %d more", #out - C.FREE) or "")
end

-- How each of Flow's macros stands: its words, their colour, and its line's button. `why` is the tooltip's.
C.STATE = {
    keep = { note = "up to date", tone = "muted", button = "Take", act = "take" },
    edit = { note = "needs an update", tone = "bad", button = "Update", act = "sync", why = "Its words or icon aren't what Flow would write now." },
    refused = { note = "the game refused it", tone = "bad", button = "Update", act = "sync", why = "Flow wrote it and the game kept the old words. Press to try again." },
    make = { note = "not made yet", tone = "bad", button = "Make", act = "sync" },
    gone = { note = "you deleted it", tone = "muted", button = "Bring back", act = "sync", why = "Flow leaves a macro you deleted alone until you ask for it." },
    full = { note = "no macro place left", tone = "even", why = "Delete a macro of this character's you don't use (/macro): Flow makes this one then." },
    wait = { note = "can't be made", tone = "even", why = "Making it would put another macro on one of your clicks." },
}
function C.StateOf(e) return C.STATE[e.refused and "refused" or e.odd and "keep" or e.state] or C.STATE.keep end

-- Pure: every line of the window. src: {
--   bindings (nil: this client has none to read), press(b) -> words, plan = CC.Sync's dry look (nil: none), old = O.List's,
--   macroOf(index) -> { name, icon, spell, spellIcon }, indexOf(name) -> index, spellName(id), spellIcon(id or name),
--   rankOf(id) -> rank, bestOf(name) -> rank }
-- -> { { kind = "head" | "say" | "click" | "macro" | "old", left, icon, spell, note, tone, button, act, index = the macro Take gives, want = the spell
--        whose macro the button makes or updates, entry = O.List's (Put Rank), old = true, press, macro, why } }
function C.Rows(src)
    local rows = {}
    local function add(r) rows[#rows + 1] = r return r end
    local byName, bySpell = {}, {}
    for _, e in ipairs(src.plan and src.plan.all or {}) do byName[e.name], bySpell[e.spell] = e, e end
    -- What a line can do about a macro of Flow's: take it when it's right, else put it right.
    local function mend(r, e)
        local s = C.StateOf(e)
        r.macro, r.want, r.button, r.act, r.why = e.name, e.spell, s.button, s.act, s.why
        if s.act == "take" then
            r.index = src.indexOf(e.name)
            if not r.index then r.button, r.act = nil, nil end
        end
        return s
    end
    -- One that casts an old rank: its macro is what goes there instead.
    local function old(r, cast, best)
        r.old, r.note, r.tone = true, string.format("Rank %d, you know Rank %d", cast, best), "bad"
        local e = bySpell[r.spell]
        if e then mend(r, e) end
    end

    local on, used = {}, {}
    add({ kind = "head", left = "Your clicks" })
    if src.bindings == nil then
        add({ kind = "say", left = "This client has no click casting for Flow to read." })
    else
        for _, b in ipairs(C.Sort(src.bindings)) do
            local r = add({ kind = "click", press = src.press(b), tone = "muted" })
            r.left = r.press
            used[r.press] = true
            if b.type == INTERACTION then
                r.spell, r.note = ns.clickCheck.What(b), "the game's own"
            elseif b.type == SPELL then
                r.spell, r.icon = src.spellName(b.actionID) or ("spell " .. tostring(b.actionID)), src.spellIcon(b.actionID)
                local cast, best = src.rankOf(b.actionID), src.bestOf(r.spell)
                if cast and best and cast < best then old(r, cast, best)
                else
                    r.note = "the spell itself" .. (cast and (", Rank " .. cast) or "")
                    local e = bySpell[r.spell]
                    if e then mend(r, e) end
                    if cast then r.why = "A click keeps the rank it was given. The macro casts your best rank as you learn new ones." end
                end
            elseif b.type == MACRO then
                local m = src.macroOf(b.actionID)
                local e = m and byName[m.name]
                if not m then r.spell, r.note, r.tone = "a macro", "it isn't there any more", "bad"
                else
                    r.macro, r.index = m.name, b.actionID
                    on[m.name] = on[m.name] or {}
                    table.insert(on[m.name], r.press)
                    r.spell, r.icon = e and e.spell or m.spell or m.name, e and e.icon or m.spellIcon or m.icon
                    if e then
                        local s = mend(r, e)
                        r.note, r.tone = s.note, s.tone
                        if s.act == "take" then r.index, r.button, r.act = b.actionID, s.button, s.act end
                    else r.note, r.button, r.act = "your own macro", "Take", "take" end
                end
            elseif b.type == PET then r.spell, r.note = "a pet's action", "the game's own"
            else r.spell, r.note = "nothing", "" end
        end
        local free = C.Free(used, src.press)
        if free then add({ kind = "say", left = free, free = true }) end
    end

    add({ kind = "head", left = "Flow's macros" })
    local all = src.plan and src.plan.all or {}
    if #all == 0 then add({ kind = "say", left = src.plan and "No heal, cure or buff for others yet: Flow makes a macro for each as you learn it." or "Flow can't read your macros now." }) end
    for _, e in ipairs(all) do
        local r = add({ kind = "macro", left = e.name, spell = e.spell, icon = e.icon })
        local s = mend(r, e)
        r.note, r.tone = s.note, s.tone
        r.press = on[e.name] and table.concat(on[e.name], ", ") or nil
        if s.act == "take" then r.note, r.tone = r.press and ("on " .. r.press) or "on no click", r.press and "muted" or "gold" end
    end

    local bars = {}
    for _, e in ipairs(src.old or {}) do
        for _, p in ipairs(e.places) do
            if p.kind ~= "click" then
                if p.kind == "bar" and bars[e] then   -- (one line for all its slots: one press puts them all right)
                    bars[e].n = bars[e].n + 1
                    bars[e].left = string.format("%s and %d more", bars[e].first, bars[e].n)
                else
                    if not rows.old then rows.old = true; add({ kind = "head", left = "Still an old rank" }) end
                    local r = add({ kind = "old", entry = e, spell = e.spell, icon = e.icon, left = p.words })
                    old(r, p.cast, e.best)
                    if p.kind == "bar" then
                        bars[e], r.first, r.n = r, p.words, 0
                        r.button, r.act, r.why = "Put Rank " .. e.best, "bars", "One press puts your best rank there."
                        r.index, r.macro, r.want = nil, nil, nil
                    elseif p.kind == "macro" then
                        r.left, r.tone = "Macro '" .. p.macro .. "'", "even"
                        r.button, r.act, r.index, r.macro, r.want, r.press = nil, nil, nil, nil, nil, p.press
                        r.why = "This macro of yours asks for that rank. Take the rank out of it in /macro, unless you meant it."
                    else r.left = "A click or a button" end
                end
            end
        end
    end
    return rows
end

-- Pure: how many macros a press would make or bring up to date (one the game keeps a little differently is right as it is).
function C.ToDo(plan)
    local n = 0
    for _, e in ipairs(plan and plan.edit or {}) do if not e.odd then n = n + 1 end end
    return n + #(plan and plan.make or {})
end
-- Pure: the update button. now: { fight, busy = the macro window is open, why = why there's no plan }.
-- -> its words, can it be pressed (red) or not (grey), and the tooltip's line
function C.UpdateLook(plan, now)
    if not plan then return "Can't update", false, "Flow can't: " .. tostring(now.why or "your macros can't be read now") .. "." end
    local n = C.ToDo(plan)
    if n == 0 then
        if #plan.full > 0 then return "No macro place left", false, #plan.full .. " not made: delete a macro of this character's you don't use (/macro)." end
        if #plan.wait > 0 then return "The rest are up to date", false, #plan.wait .. " can't be made: it would put another macro on one of your clicks." end
        return "Up to date", false, #plan.all == 0 and "There is no macro to make yet." or "Every macro says what it should."
    end
    if now.fight then return "After this fight", false, "The game locks macros in a fight." end
    if now.busy then return "Close the macro window", false, "Flow doesn't change the list while you have it open." end
    return n == 1 and "Update 1 macro" or string.format("Update %d macros", n), true, "Makes the missing ones and corrects the others. One that's right isn't touched."
end

-- Pure: the line at the top. open: is the game's Click Casting open; cmd: its typed command, when this client has one.
function C.Head(open, cmd)
    if open then return "Take a macro here and click the line it goes on there. To move a line: point at it there and press the new click. Then Save." end
    local way = "Escape, Options, Key Bindings, Click Casting"
    if type(cmd) == "string" and cmd:find("^/") then return "To change a click, open the game's window: type " .. cmd .. " (or " .. way .. ")." end
    return "To change a click, open the game's window: " .. way .. "."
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
    for _, e in ipairs(plan.full or {}) do
        if e.spell == spell then return "No macro place left: delete one of this character's you don't use (/macro)." end
    end
    for _, e in ipairs(plan.wait or {}) do
        if e.spell == spell or not spell then return "Not made: it would put another macro on one of your clicks." end
    end
    return "Nothing to do."
end

-- Pure: a line's tooltip, its first line the title. ctrl: held, for the rest.
function C.TipLines(row, ctrl)
    if row.free then
        return { "Clicks with nothing on them", "In the game's window, drop a macro on the empty line at the end, then press the click you want on it." }
    end
    if row.kind == "head" or row.kind == "say" then return nil end
    local out = { row.left .. (row.spell and row.spell ~= row.left and (": " .. row.spell) or "") }
    out[2] = row.why or row.act == "take" and "Take it (or drag this line), then click its new line in the game's window." or row.note
    if row.act == "sync" and not row.why then out[2] = "Press to make it." end
    if not (row.macro or row.index) then return out end
    if not ctrl then
        out[3] = ns.tipRows.HINT
        return out
    end
    if row.macro and row.macro ~= row.left then out[#out + 1] = "Its macro: " .. row.macro end
    if row.kind == "macro" then out[#out + 1] = row.press and ("On " .. row.press) or "On no click" end
    if row.want then out[#out + 1] = "It casts " .. row.want .. " by its name, always your best rank, on whoever your mouse is over." end
    if row.old and row.index then out[#out + 1] = "Put it on this click in the game's window, in place of the spell." end
    return out
end

-- Pure: where the window stands beside the game's: its left and top, or nil where there's no room (it stays where it is).
-- rects: { { left, right, top } } of those open; w: this window's width; screen: the screen's.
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
-- (Its own function, so a self-test hands in a made-up macro list: `io` and `store`.)
function C.Sync(opts) return ns.clickCheck.Sync(opts) end
function C.Busy() return ns.clickCheck.GameIO().busy() end

local win, plan, planWhy
-- What a press would do now, worked out once until something it goes by changes. -> plan (nil: none), why
function C.Look()
    if not plan then plan, planWhy = C.Sync({ dry = true }) end
    return plan, planWhy
end

-- What the lines are made of, as the game has it now.
function C.Source()
    local CC, CH = ns.clickCheck, ns.clickHint
    local ok, old = pcall(ns.oldRanks.List)
    return { bindings = (CC.Now("Flow Click Casting")), press = CC.PressWords, plan = (C.Look()), old = ok and old or {},
        macroOf = CH.MacroOf, indexOf = CC.MacroIndex, rankOf = CC._rankOf,
        spellName = function(id) return (ns.api.SpellInfo(id or 0)) end, spellIcon = function(id) return (select(2, ns.api.SpellInfo(id or 0))) end,
        bestOf = function(name) local b = ns.ranks and ns.ranks.book[name] return b and b.n or nil end }
end

local function say(text) if win then ns.ui.Say(win.status, text or "") end end
local FIGHT = "The game locks macros and clicks in a fight: after it."

-- Puts a line's macro on your cursor: only ever from a press or a drag of yours. pickup: the game's (a self-test's own). -> true
function C.Take(row, pickup)
    if not (row and row.index) then return false end
    if ns.clickCheck.InCombat() then say(FIGHT) return false end
    if not (pickup or PickupMacro) then return false end
    local ok, err = pcall(pickup or PickupMacro, row.index)
    if not ok then say("The game didn't give it: " .. tostring(err)) return false end
    if not C.WindowOpen() then say("Open the game's Click Casting first, then take it again.")
    elseif row.old then say("Now click the " .. row.left .. " line there, then Save.")
    else say("Now click the line it goes on there, then Save.") end
    return true
end

-- Makes and corrects macros: all of them, or one spell's (which also brings back one you deleted). Never in a fight, and never
-- one that's right already. Then looks again: what isn't right after it is still red. -> CC.Sync's plan
function C.Update(spell)
    if ns.clickCheck.InCombat() then say(FIGHT) return nil end
    local one = spell and { [spell] = true } or nil
    local did, why = C.Sync({ asked = true, only = one, want = one })
    -- (Said here: the chat line about new macros isn't needed as well.)
    local store = ns.db and ns.db.clickMacros
    if did and store then store.told = store.told or {}; ns.clickCheck.MarkTold({ make = did.make }, store.told) end
    C.Dirty()
    C.Paint()
    say(C.DoneWords(did, why, spell))
    return did
end

function C.Press(row)
    if not row then return end
    if row.act == "take" then C.Take(row)
    elseif row.act == "sync" then C.Update(row.want)
    elseif row.act == "bars" then
        local _, words = ns.oldRanks.PutOnBars(row.entry)
        C.Paint()
        say(words)
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local function tone(name)
    if name == "gold" then return 1, 0.82, 0 end
    local c = ns.theme[name or "muted"]
    return c[1], c[2], c[3]
end
-- A button in one plain colour: red when a press puts something right, grey when it can't be pressed, dark for the rest. The
-- shared button is red whatever it does, and here red has to mean "this isn't right yet".
local function plate(b, enabled, red)
    if not b.plate then
        b.plate = b:CreateTexture(nil, "BORDER")
        b.plate:SetPoint("TOPLEFT", 1, -1); b.plate:SetPoint("BOTTOMRIGHT", -1, 1)
        if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
    end
    b:SetEnabled(enabled)
    b.look = not enabled and "grey" or red and "red" or "plain"
    local bad, bar, g = ns.theme.bad, ns.theme.BAR, ns.theme.OFF_GREY
    if b.look == "red" then b.plate:SetColorTexture(bad[1] * 0.7, bad[2] * 0.35, bad[3] * 0.35, 1)
    elseif b.look == "grey" then b.plate:SetColorTexture(g * 0.5, g * 0.5, g * 0.5, 1)
    else b.plate:SetColorTexture(bar[1] * 2, bar[2] * 2, bar[3] * 2, 1) end
end

local hovered
local function rowTip(self)
    local r = self.line or self
    local lines = r.row and C.TipLines(r.row, ns.hands.Ctrl())
    if not lines then return end
    hovered = self
    ns.Tip(self, "ANCHOR_RIGHT")
    for i, l in ipairs(lines) do
        if i == 1 then GameTooltip:AddLine(l, 1, 0.82, 0, true)
        elseif l == ns.tipRows.HINT then GameTooltip:AddLine(l, 0.5, 0.5, 0.5, true)
        else GameTooltip:AddLine(l, 1, 1, 1, true) end
    end
    if self.line and r.row.button and ns.clickCheck.InCombat() then GameTooltip:AddLine("After this fight.", tone("bad")) end
    GameTooltip:Show()
end
local function leave() hovered = nil; GameTooltip:Hide() end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if hovered and tostring(key):find("CTRL", 1, true) and hovered:IsVisible() then rowTip(hovered) end
end)

local function line(f, i)
    local r = f.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f)
    f.rows[i] = r
    r:SetHeight(C.LINE_H)
    r:EnableMouse(true)
    r:RegisterForDrag("LeftButton")
    r:SetScript("OnDragStart", function(self) if self.row and self.row.act == "take" then C.Take(self.row) end end)
    r:SetScript("OnEnter", rowTip)
    r:SetScript("OnLeave", leave)
    r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.left:SetPoint("LEFT", 0, 0); r.left:SetJustifyH("LEFT"); r.left:SetWordWrap(false)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 156, 0); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.spell = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.spell:SetPoint("LEFT", 180, 0); r.spell:SetWidth(126); r.spell:SetJustifyH("LEFT"); r.spell:SetWordWrap(false)
    r.go = ns.theme.PanelButton(r, "", 78, C.LINE_H - 3)
    r.go:SetPoint("RIGHT")
    r.go.line = r
    r.go:SetScript("OnClick", function() C.Press(r.row) end)
    r.go:SetScript("OnEnter", rowTip)
    r.go:SetScript("OnLeave", leave)
    r.note = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.note:SetPoint("LEFT", 310, 0); r.note:SetPoint("RIGHT", r.go, "LEFT", -6, 0); r.note:SetJustifyH("LEFT"); r.note:SetWordWrap(false)
    return r
end

local function saved()
    ns.db.clickMacros.card = ns.db.clickMacros.card or {}
    return ns.db.clickMacros.card
end
local function tabs() for _, key in ipairs({ "clickCasting", "clickCastingGame" }) do ns.gameButtons.Repaint(key) end end
local function build()
    local f = CreateFrame("Frame", "FlowClickCasting", UIParent)
    f:SetSize(C.W, 300)
    f:SetPoint("CENTER", 260, 60)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Click Casting", C.ICON)
    local p = saved().point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(saved, "point"), true)
    tinsert(UISpecialFrames, "FlowClickCasting")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f.top = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.top:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 8)); f.top:SetPoint("RIGHT", -12, 0)
    f.top:SetJustifyH("LEFT")
    f.rows = {}
    f.go = ns.theme.PanelButton(f, "", 180, 22)
    f.go:SetPoint("BOTTOMRIGHT", -12, 10)
    f.go:SetScript("OnClick", function() C.Update() end)
    ns.TipOnHover(f.go, function() return { f.go.words or "", f.go.tip or "" } end)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 14); f.status:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
    f.status:SetJustifyH("LEFT")
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) C.Scroll(-delta * 3) end)
    f:SetScript("OnShow", tabs)
    f:SetScript("OnHide", function() leave(); tabs() end)
    f:Hide()
    return f
end

-- Beside the game's Click Casting, and what the game opens with it, while that's open.
local function stand()
    if not C.WindowOpen() then return end
    local s, rects = UIParent:GetEffectiveScale(), {}
    for _, name in ipairs({ "ClickBindingFrame", "PlayerSpellsFrame", "MacroFrame" }) do
        local w = _G[name]
        if type(w) == "table" and w.IsShown and w:IsShown() and w:GetRight() then
            local k = w:GetEffectiveScale() / s
            rects[#rects + 1] = { left = w:GetLeft() * k, right = w:GetRight() * k, top = w:GetTop() * k }
        end
    end
    local left, top = C.Beside(rects, win:GetWidth(), UIParent:GetWidth())
    if left then win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top) end
end

C.at = 0
-- As many lines as the screen has room for; the wheel goes through the rest.
local function room() return math.max(8, math.min(C.LINES, math.floor((UIParent:GetHeight() - 160) / C.LINE_H))) end
function C.Scroll(by)
    C.at = C.at + by
    C.Paint()
    if win and win:IsShown() then ns.TipAgain(win.rows) end
end

function C.Paint()
    if not (win and win:IsShown()) then return end
    local rows, fight = C.Rows(C.Source()), ns.clickCheck.InCombat()
    win.all = rows
    ns.ui.Say(win.top, C.Head(C.WindowOpen(), _G.SLASH_CLICKCASTING1))
    local y = ns.theme.TITLE_H + 8 + math.max(12, win.top:GetStringHeight() or 12) + 6
    local n = math.min(#rows, room())
    C.at = math.max(0, math.min(C.at, #rows - n))
    for i = 1, math.max(n, #win.rows) do
        local r, row = line(win, i), i <= n and rows[C.at + i] or nil
        r.row = row
        r:SetShown(row ~= nil)
        if row then
            ns.ui.Across(r, -(y + (i - 1) * C.LINE_H), 12)
            local whole = row.kind == "head" or row.kind == "say"
            r.left:SetWidth(whole and C.W - 24 or 150)
            ns.ui.Say(r.left, row.left)
            r.left:SetTextColor(tone(row.kind == "head" and "arrow" or row.kind == "say" and "muted" or "gold"))
            r.icon:SetShown(row.icon ~= nil)
            if row.icon then r.icon:SetTexture(row.icon) end
            ns.ui.Say(r.spell, row.spell or "")
            r.spell:SetTextColor(1, 1, 1)
            ns.ui.Say(r.note, row.note or "")
            r.note:SetTextColor(tone(row.tone))
            r.go:SetShown(row.button ~= nil)
            if row.button then
                r.go:SetText(row.button)
                plate(r.go, not fight, row.act ~= "take" and row.tone == "bad")
            end
        end
    end
    local p, why = C.Look()
    local words, can, tip = C.UpdateLook(p, { fight = fight, busy = C.Busy(), why = why })
    win.go.words, win.go.tip = words, tip
    win.go:SetText(words)
    plate(win.go, can, true)
    if win.wasOpen ~= C.WindowOpen() then   -- (what was said last stays until the game's window opens or closes)
        win.wasOpen = C.WindowOpen()
        say(#rows > n and "The mouse wheel shows the rest." or "")
    end
    win:SetHeight(y + n * C.LINE_H + 40)
end

-- The window is drawn again, once, in a frame with room, however often it's asked.
function C.Repaint()
    if win and win:IsShown() then ns.perf.Soon("Flow Click Casting", function() if win:IsShown() then stand(); C.Paint() end end) end
end
-- Your spells, macros or clicks changed: what a press would do is worked out again when it's next asked for.
function C.Dirty()
    plan, planWhy = nil, nil
    C.Repaint()
end
ns.oldRanks.Repaint = C.Repaint   -- (its list changed: a bar slot, most often)
ns:On("SPELLS_CHANGED", C.Dirty)
ns:On("LEARNED_SPELL_IN_TAB", C.Dirty)
ns:On("UPDATE_MACROS", C.Dirty)
ns:On("PLAYER_REGEN_DISABLED", C.Repaint)
ns:On("PLAYER_REGEN_ENABLED", C.Repaint)

-- what: "old" goes to the first line that still casts an old rank (Flow Improvements, /flow ranks fix).
function C.Open(what)
    GameTooltip:Hide()
    win = win or build()
    win:Show()
    win.wasOpen, C.at = nil, 0
    stand()
    C.Paint()
    if what == "old" then
        for i, row in ipairs(win.all) do
            if row.old then C.Scroll(i - 2) break end   -- (with the line above it)
        end
    end
end
ns.oldRanks.Open = function() C.Open("old") end
function C.IsOpen() return win ~= nil and win:IsShown() end
function C.Toggle() if C.IsOpen() then win:Hide() else C.Open() end end
function C._Frame() return win end   -- (tests)
function C._Plan(p) plan = p end     -- (tests: put back after)

local TIP = "What each click on a unit frame casts, and the macros Flow keeps so it's always your best rank. Take one from here to put it on a click."
local function tab(key, order, frames, beside)
    ns:Register("gameButton", key, { order = order, frames = frames, beside = beside, label = "Flow Click Casting", icon = C.ICON, tip = TIP,
        click = function() C.Toggle() end, isOpen = function() return C.IsOpen() end })
end
tab("clickCasting", 21, { "PlayerSpellsFrame.SpellBookFrame", "SpellBookFrame" }, "spellbook")
tab("clickCastingGame", 60, { "ClickBindingFrame" })
ns:Register("menuWindow", "clickCasting", { label = "Click Casting", title = "Flow Click Casting", order = 85, tip = "Flow Click Casting: " .. TIP,
    open = function() C.Toggle() end })

ns.commands.clicking = function() C.Toggle() end
ns.commands.clickcasting = ns.commands.clicking
