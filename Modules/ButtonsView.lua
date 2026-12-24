-------------------------------------------------------------------------------
-- Flow - ButtonsView.lua
-- Flow Buttons: the one place to set up the buttons (26.52.57), and the first-time guide (0.35.554).
--
-- "Under more for the buttons there's 30 options and they're not organized at all ... where the user gets to
-- select its jobs, I should just have a reset in there ... it should show what are the defaults, what is Flow
-- suggesting for that button, and what does the user currently have selected ... make this all a little more
-- integrated, like the Flow Edit Mode: what each button is doing at the top level, what each button is doing on
-- a very fine-tuned level."
--
-- A tab for each button, and one for all of them:
--   Button 3 (R)   its jobs, Flow's own marked "Flow suggests", each with its options opening under it, and its way
--                  back to Flow's; what its key and presses cast, in any situation (ButtonsSituations.lua); its
--                  keys, Swap with, and when it shows
--   All buttons    what every button does and casts; how many, where they go; how they look; every one back to
--                  Flow's
-- Which options a job has isn't listed here: a setting says it where it's added (AddCheck's part = "heal"), a job
-- says its own rows (buttonJob's options). A row is drawn from what's true now each time the window is filled.
--
-- (0.35.858) It is edit mode's window, "like WoW does", and the two are one switch (ns.buttonEdit): while it's
-- open every button shows (empty ones too) with its number, key and jobs and can be dragged (the mouse wheel over
-- one sizes it; MoveHandle.lua opts.edit), the small icons and the cooldown row show greyed. A click on a button
-- opens its tab. Closing it (Done, its X or Escape) ends edit mode and the empty buttons go. In a fight it opens
-- and saves; what the game locks waits for the end of it.
-- Opened from a button's right-click, Flow Settings, the Flow menu and /flow jobs.
-------------------------------------------------------------------------------

local _, ns = ...
local V = {}
ns.buttonsView = V
local BE = { active = false }
ns.buttonEdit = BE

V.WIDTH = 610
V.EDGE = 12          -- room kept inside the window's sides
V.ROW = 22           -- a row of ticks
V.TOP = -62          -- where a tab's contents start, under the title bar and the tabs
V.FOOT = 60          -- the line that says what happened, and Done
V.MIN_H = 430        -- (Flow Edit Mode's other panes lie over this window: room for theirs)
V.MAX_H = 740        -- the most any tab may take: the screen is 768 high at UI scale 1, more at a smaller one (a self-test opens them all)
V.CELL, V.MINI = 28, 20   -- a press's icon, on the button's tab and in the overview
V.CELL_SLOTS = { "key", "shift", "ctrl", "alt", "more" }
V.CELL_LABELS = { key = "Key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
V.HINT = "Drag a button to move it; Ctrl + wheel sizes it. Click one for its tab. Changes are saved as you make them."
V.tab = "all"        -- the tab shown: a button's number, or "all"
V.optionsOf = nil    -- the job whose options are open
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
-- What the tabs show (worked out apart from drawing it, so a self-test can ask)
-------------------------------------------------------------------------------
-- The tab that can be shown: a button you have, else all of them.
function V.TabNow()
    local b = tonumber(V.tab)
    if b and b >= 1 and b <= J().Count() then return b end
    return "all"
end
local function isMine(it) return it.mine == true end
-- A setting's tick as a row: its short words, the whole ones first in its tooltip.
local function tickOf(def)
    return { text = def.short or def.label, tip = { def.label, def.tip }, checked = def.get() and true or false,
        func = function() def.set(not def.get()) end }
end
-- A job's options for button b, in groups: this button's own first, then what holds for every button with the
-- job, and each group says which it is. -> { { note, items }, ... } (none: no options)
function V.Options(job, b)
    local def = ns:Get("buttonJob", job)
    local mine, all = {}, {}
    if def and def.options then
        local ok, rows = pcall(def.options, b)
        if not ok then ns:Log("buttons", "options of " .. tostring(job) .. ": " .. tostring(rows)); rows = {} end
        for _, it in ipairs(rows) do table.insert(isMine(it) and mine or all, it) end
    end
    for _, d in ipairs(ns.settings.PartChecks("buttons", job)) do all[#all + 1] = tickOf(d) end
    local out = {}
    if #mine > 0 then out[1] = { note = def.mine or "This button only", items = mine } end
    if #all > 0 then out[#out + 1] = { note = string.format("For every button with %s", def and (def.short or def.name) or job), items = all } end
    return out
end
-- The ticks of the whole set: "set" (what the jobs go by) or "looks".
function V.SetTicks(part)
    local out = {}
    for _, d in ipairs(ns.settings.PartChecks("buttons", part)) do out[#out + 1] = tickOf(d) end
    return out
end
-- Pure: the words beside a job's tick: is it Flow's own for this button, who a Heal button's heals go on when that
-- isn't Flow's own, and the other buttons that do it. others: their numbers; mouse / flowMouse: your heals and
-- Flow's go on whoever the mouse is over.
function V.JobSays(has, suggested, others, mouse, flowMouse)
    local out = {}
    if suggested then out[1] = "Flow suggests" .. (flowMouse and " it on your mouse" or "") end
    if mouse and not (suggested and flowMouse) then out[#out + 1] = "on your mouse"
    elseif has and suggested and flowMouse and not mouse then out[#out + 1] = "now on your target, else you" end
    if #others > 0 then
        out[#out + 1] = string.format("%son button%s %s", has and "also " or "", #others > 1 and "s" or "",
            (table.concat(others, ", "):gsub(", (%d+)$", " and %1")))
    end
    return table.concat(out, ", ")
end
-- Button b's jobs: { { item (its tick), job, name, says (words beside it), options = has any } }
function V.JobRows(b)
    local Jm = J()
    local map, role, count = Jm.Map(), Jm.Role(), Jm.Count()
    local flows = Jm.DefaultMap(count, role)
    local out = {}
    for _, j in ipairs(Jm.Jobs()) do
        if Jm.CanTake(b, j.key) then
            local has = Jm.HasOf(map, b, j.key)
            local suggested = Jm.Suggested(count, role, b, j.key)
            local others = {}
            for _, o in ipairs(count > 1 and Jm.ButtonsOfMap(map, j.key) or {}) do if o ~= b then others[#others + 1] = o end end
            local mouse, flowMouse = nil, false
            if j.key == "heal" then mouse, flowMouse = has and Jm.HoverOf(map, b), Jm.HoverOf(flows, b) end
            out[#out + 1] = { item = Jm.JobItem(b, j), job = j.key, name = j.def.short or j.def.name, suggested = suggested,
                says = V.JobSays(has, suggested, others, mouse, flowMouse), options = has and #V.Options(j.key, b) > 0 }
        end
    end
    return out
end
-- Is this button as Flow sets it up? In words.
function V.JobsLine(b)
    local Jm = J()
    if Jm.AsFlow(Jm.Map(), b, Jm.Role()) then return "These are Flow's jobs for it.", true end
    return "Changed from Flow's: " .. Jm.JobWordsOf(Jm.DefaultMap(Jm.Count(), Jm.Role()), b) .. ".", false
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function small(parent, text, w) return ns.theme.PanelButton(parent, text, w or 60, 20) end   -- (26.52.1: words fitted)
local tip = ns.TipOnHover

-- What's drawn on a tab: parts made once and used again, each time from the first (a click fills the window
-- anew, and the part that was clicked is the same one after it).
local pools = {}
local function part(kind, make)
    local p = pools[kind]
    if not p then p = { n = 0 }; pools[kind] = p end
    p.n = p.n + 1
    local c = p[p.n]
    if not c then c = make(); p[p.n] = c end
    c:ClearAllPoints()
    c:Show()
    return c
end
local function startDrawing() for _, p in pairs(pools) do p.n = 0 end end
local function endDrawing() for _, p in pairs(pools) do for i = p.n + 1, #p do p[i]:Hide() end end end

local after
-- Words on one line, w wide (cut with "..." when longer); lines: on so many.
local function words(text, x, y, w, font, lines)
    local t = part(font or "GameFontHighlightSmall", function()
        local s = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
        s:SetJustifyH("LEFT"); s:SetJustifyV("TOP")
        return s
    end)
    t:SetPoint("TOPLEFT", x, y)
    t:SetWidth(w)
    t:SetWordWrap((lines or 1) > 1)
    if t.SetMaxLines then t:SetMaxLines(lines or 1) end
    t:SetText(text)
    return t
end
local function heading(text, y) return words(text, V.EDGE, y, 200, "GameFontNormal") end
-- A button: run on a click (mb: which), on: lit, as the one picked.
local function button(text, x, y, w, run, lines, on, enabled)
    local b = part("button", function()
        local c = small(frame, "", w)
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        c:SetScript("OnClick", function(self, mb) if self.run then self.run(mb, self) end end)
        tip(c, function() return type(c.lines) == "function" and c.lines() or c.lines or {} end)
        return c
    end)
    b:SetPoint("TOPLEFT", x, y)
    b:SetWidth(w)
    b:SetText(text)
    b.run, b.lines = run, lines
    if on then b:LockHighlight() else b:UnlockHighlight() end
    b:SetEnabled(enabled ~= false)
    return b
end
-- One row of a menu's kind (docs above buttonJob in Buttons.lua): a tick, a choice, a pick from a list, a button.
local function row(it, x, y, w, name)
    local function run() if it.func then it.func(it) end after() end
    if it.value ~= nil or it.checked == nil then
        local text = it.value ~= nil and string.format("%s: %s", it.text, it.value) or it.text
        return button(text, x + 2, y, math.min(w, 262), function()
            if not it.items then run() return end
            local items = it.items()
            for _, m in ipairs(items) do
                local func = m.func
                if func then m.func = function(...) func(...); after() end end
            end
            ns.menu:Open(items)
        end, { it.text, it.tip })
    end
    local c = part(it.radio and "radio" or "tick", function()
        return ns.ui.Check(frame, { radio = it.radio, onClick = function(self) if self.run then self.run() end end })
    end)
    c:SetPoint("TOPLEFT", x + (it.radio and 3 or 0), y - (it.radio and 3 or 0))
    c:Put(name or it.text, w, it.checked, it.tip, not it.disabled)
    c.run = run
    return c
end
-- Rows in two columns. -> the next free y
local function columns(items, x, y, w)
    for i, it in ipairs(items) do
        local col = (i - 1) % 2
        row(it, x + col * w, y - math.floor((i - 1) / 2) * V.ROW, w - 6)
    end
    return y - math.ceil(#items / 2) * V.ROW
end

-- A press's icon; an orange edge when it's one you chose. Click: choose.
local function newCell(f, size)
    local c = CreateFrame("Button", nil, f)
    c:SetSize(size, size)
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
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(self, mb) V.CellClick(self.b, self.slot, mb) end)
    tip(c, function() return V.CellTip(c.b, c.slot) end)
    c:Hide()
    return c
end

local function build()
    local f = CreateFrame("Frame", "FlowButtons", UIParent)
    f:SetSize(V.WIDTH, V.MIN_H)
    f:SetPoint("CENTER", 0, 80)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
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

    -- The tabs: a button each, and all of them. The one shown is lit and has a line under it.
    f.tabs = {}
    for i, key in ipairs({ 1, 2, 3, 4, "all" }) do
        local t = small(f, "", 112)
        t:SetPoint("TOPLEFT", V.EDGE + (i - 1) * 117, -33)
        t.line = t:CreateTexture(nil, "OVERLAY")
        t.line:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 2, -1); t.line:SetPoint("TOPRIGHT", t, "BOTTOMRIGHT", -2, -1)
        t.line:SetHeight(2)
        t.line:SetColorTexture(1, 0.82, 0, 1)
        t:SetScript("OnClick", function() V.SetTab(key) end)
        tip(t, function()
            if key == "all" then return { "All buttons", "What every button does, how many, where they go and how they look." } end
            return { J().Title(key), J().JobWords(key) }
        end)
        f.tabs[key] = t
    end

    f.cells, f.minis, f.keyBtns = {}, {}, {}
    for b = 1, 4 do
        f.minis[b] = {}
        for _, slot in ipairs(V.CELL_SLOTS) do
            local c = newCell(f, V.MINI)
            c.b, c.slot = b, slot
            f.minis[b][slot] = c
        end
    end
    for _, slot in ipairs(V.CELL_SLOTS) do
        local c = newCell(f, V.CELL)
        c.slot = slot
        c.name = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -4)
        c.name:SetWidth(110)
        c.name:SetJustifyH("LEFT")
        c.name:SetWordWrap(false)
        c.label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        c.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
        f.cells[slot] = c
    end
    -- The ground under a job's open options: they belong to the tick above them.
    f.optBg = f:CreateTexture(nil, "BORDER")
    f.optBg:SetColorTexture(1, 1, 1, 0.06)

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 36)
    f.status:SetPoint("BOTTOMRIGHT", -12, 36)
    f.status:SetJustifyH("LEFT")
    f.done = small(f, "Done", 80)
    f.done:SetPoint("BOTTOMRIGHT", -12, 8)
    f.done:SetScript("OnClick", function() BE.Leave() end)
    tip(f.done, { "Done", "Edit mode ends: the empty buttons go, and everything stays where you put it." })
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

-------------------------------------------------------------------------------
-- Drawing a tab
-------------------------------------------------------------------------------
local function drawOptions(b, job, y)
    local top = y
    y = y - 3
    for _, g in ipairs(V.Options(job, b)) do
        words("|cff999999" .. g.note .. "|r", 40, y - 2, 540)
        y = columns(g.items, 40, y - 16, 276)
    end
    y = y - 3
    frame.optBg:ClearAllPoints()
    frame.optBg:SetPoint("TOPLEFT", 32, top)
    frame.optBg:SetSize(V.WIDTH - 32 - V.EDGE, top - y)
    frame.optBg:Show()
    return y - 3
end
local function drawJobs(b, y)
    local Jm = J()
    heading("Jobs", y)
    y = y - 17
    for _, r in ipairs(V.JobRows(b)) do
        row(r.item, 10, y, 190, r.name)
        words("|cff999999" .. r.says .. "|r", 204, y - 5, 296)
        if r.options then
            local open = V.optionsOf == r.job
            button(open and "Hide options" or "Options", 506, y - 1, 92, function() V.SetOptions(not open and r.job or nil) end,
                { r.name .. ": options" }, open)
        end
        y = y - V.ROW
        if r.options and V.optionsOf == r.job then y = drawOptions(b, r.job, y) end
    end
    row({ text = "Only these jobs", checked = Jm.Only(b), func = function() Jm.SetOnly(b, not Jm.Only(b)) end,
        tip = "Ticked: this button casts its own jobs and nothing else; a press they don't fill stays empty. "
            .. "Not ticked: an empty press takes the next most useful spell of another job (never a fight spell, unless the button fights)." }, 10, y, 190)
    words("|cff999999" .. (Jm.Only(b) and "a press they don't fill stays empty" or "a press they don't fill takes another job's spell") .. "|r", 204, y - 5, 390)
    y = y - V.ROW
    local line, same = V.JobsLine(b)
    words(line, V.EDGE, y - 6, 462)
    local reset = Jm.ResetItem(b)
    button(reset.text, 482, y - 2, 116, function()
        reset.func()
        say(string.format("%s: Flow's jobs again. Its keys and the spells you chose for its presses stayed.", V.Title(b)))
        after()
    end, { reset.text .. ", this button only", reset.tip }, false, not same)
    return y - 32
end
local function drawPresses(b, y)
    local f = frame
    heading("Presses", y)
    y = V.DrawPick(f, y)
    for i, slot in ipairs(V.CELL_SLOTS) do
        local c = f.cells[slot]
        c.b = b
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", V.EDGE + 2 + (i - 1) * 118, y)
        c.label:SetText(slot == "key" and (J().KeyWord(b) or "Key") or V.CELL_LABELS[slot])
        c:Show()
    end
    return V.DrawStrip(f, y - V.CELL - 22) - 10
end
local function drawButton(b, y)
    local Jm = J()
    local count = Jm.Count()
    y = drawJobs(b, y)
    y = drawPresses(b, y)
    heading("This button", y)
    y = y - 18
    for n = 1, 2 do
        local x = n == 1 and V.EDGE or 208
        words(n == 1 and "Key" or "Second key", x, y - 5, 70)
        frame.keyBtns[n] = button(shortKey(Jm.KeyOf(b, n)), x + (n == 1 and 66 or 70), y, 112, function(mb)
            if mb == "RightButton" then
                Jm.SetKey(b, n, nil)
                say(string.format("The %s's %s cleared; that key does what it did before.", Jm.ButtonName(b), n == 2 and "second key" or "key"))
                V:Fill()
                return
            end
            startCapture(b, n)
        end, function()
            local key = Jm.KeyOf(b, n)
            return { key and keyText(key) or "No key yet", (n == 2 and "Second key. " or "") .. "Click: press a new key (it's proposed, then saved when you click Save). Right-click: clear it.", "Shift, Ctrl and Alt with a key make it a different key." }
        end)
    end
    y = y - 24
    if count >= 2 then
        words("Swap with", V.EDGE, y - 5, 64)
        local x = V.EDGE + 66
        for o = 1, count do
            if o ~= b then
                button(Jm.Title(o), x, y, 112, function() V.DoSwap(b, o) end, { "Swap with " .. Jm.ButtonName(o) .. ": " .. Jm.JobWords(o),
                    "The two buttons swap what they do: their jobs, Only these jobs and who their heals go on. Their keys and places stay."
                        .. ((b == 1 or o == 1) and " Button 1 keeps Fight: it's the Flow key." or "") })
                x = x + 117
            end
        end
        y = y - 24
    end
    if b >= 2 then
        for i, c in ipairs(ns.buttonsStay.CHOICES) do
            row({ text = c.text, tip = c.tip, radio = true, checked = ns.buttonsStay.Show(b) == c.key, func = function() ns.buttonsStay.SetShow(b, c.key) end },
                10 + (i - 1) * 198, y, 192)
        end
        y = y - V.ROW
    end
    return y
end
local function drawAll(y)
    local f, Jm = frame, J()
    local count, layout = Jm.Count(), Jm.Layout()
    heading("What each button does", y)
    y = y - 19
    for b = 1, count do
        button(Jm.Title(b), V.EDGE, y, 112, function() V.SetTab(b) end, { Jm.Title(b), "Click: its tab." })
        words(Jm.JobWords(b), 132, y - 4, 326)
        for i, slot in ipairs(V.CELL_SLOTS) do
            local c = f.minis[b][slot]
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 468 + (i - 1) * 27, y)
            c:Show()
        end
        y = y - 27
    end
    local nobody = Jm.NobodyOf(Jm.Map())
    if nobody then
        words("|cffffa040On no button: " .. nobody .. ".|r", V.EDGE, y - 2, 580)
        y = y - 18
    end
    y = y - 6
    words("How many", V.EDGE, y - 4, 100, "GameFontNormal")
    for n = 1, Jm.MAX do
        button(tostring(n), 132 + (n - 1) * 40, y, 36, function() V.SetCount(n) end,
            { n == 1 and "One button" or (n .. " buttons"), n == 1 and "It does every job." or "Each number keeps its own set-up; the first time, Flow's own." }, n == count)
    end
    y = y - 26
    words("Where they go", V.EDGE, y - 4, 112, "GameFontNormal")
    for i, l in ipairs(Jm.LAYOUTS) do   -- (one button: nowhere to put the others)
        button(l.short, 132 + (i - 1) * 66, y, 62, function() V.SetLayout(l.key) end, { l.name, l.tip }, count >= 2 and l.key == layout, count >= 2)
    end
    y = y - 26
    y = columns(V.SetTicks("set"), 10, y, 296) - 8
    heading("How they look", y)
    y = columns(V.SetTicks("looks"), 10, y - 17, 296) - 8
    local armed = V.Armed()
    f.default = button(armed and "Sure? Click again" or "Reset every button to Flow's", V.EDGE, y - 2, 190, function() V.Default() end,
        { "Reset every button to Flow's", "Every button's jobs as Flow sets them for your class and role, who their heals go on, and Only these jobs off. Keys, places, how many and the spells you chose for presses stay. It asks once more first." })
    words("|cff999999Flow's own: " .. Jm.DefaultWords(count, Jm.Role(), Jm.KeyWord) .. "|r", 212, y, 386, nil, 2)
    return y - 28
end

-- Pure: where the window's top goes when its height changes: where it was, moved up only as far as it takes to
-- keep its foot on the screen.
function V.TopFor(top, height, screenH) return math.min(screenH or top, math.max(top, height)) end
local function setHeight(f, h)
    if math.abs((f:GetHeight() or 0) - h) < 0.5 then return end
    local left, top = f:GetLeft(), f:GetTop()
    f:SetHeight(h)
    if left and top then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, V.TopFor(top, h, UIParent:GetHeight()))
    end
end
-- Puts what's true now into the window.
function V:Fill()
    local f = frame
    if not f then return end
    V.SitForget()
    local at, count = V.TabNow(), J().Count()
    V.tab = at
    for key, t in pairs(f.tabs) do
        t:SetShown(key == "all" or key <= count)
        t:SetText(key == "all" and "All buttons" or J().Title(key))
        if key == at then t:LockHighlight() else t:UnlockHighlight() end
        t.line:SetShown(key == at)
    end
    f.tabs.all:ClearAllPoints()
    f.tabs.all:SetPoint("TOPLEFT", V.EDGE + count * 117, -33)
    startDrawing()
    f.optBg:Hide()
    for _, c in pairs(f.cells) do c:Hide() end
    for _, r in ipairs(f.minis) do for _, c in pairs(r) do c:Hide() end end
    local list = V.allOn and at ~= "all"
    V.HideStrip(f, list)
    local y
    if list then y = V.DrawSits(f, V.TOP)
    elseif at == "all" then y = drawAll(V.TOP)
    else y = drawButton(at, V.TOP) end
    endDrawing()
    setHeight(f, math.max(V.MIN_H, -y + V.FOOT))
    V.FillCells()
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(V.MeasureFit) end) end
end
-- Shows a tab: a button's number, or "all".
function V.SetTab(at)
    if V.tab ~= at then V.optionsOf = nil end
    V.tab, V.allOn = at, false
    V:Fill()
    return V.TabNow()
end
-- Opens a job's options under it (nil: closes them). One at a time.
function V.SetOptions(job)
    V.optionsOf = job
    V:Fill()
end
-- Every control on the tab shown, with its words: { { name, frame, label } } (the fit check, tests).
function V.Shown()
    local out = {}
    local f = frame
    if not f then return out end
    local function add(c, name) if c and c:IsShown() then out[#out + 1] = { frame = c, name = name or (c.label and c.label:GetText()) or (c.GetText and c:GetText()) or "?", label = c.label } end end
    for _, t in pairs(f.tabs) do add(t) end
    for _, p in pairs(pools) do for i = 1, p.n do add(p[i]) end end
    for slot, c in pairs(f.cells) do add(c, slot) end
    for _, r in ipairs(f.minis) do for slot, c in pairs(r) do add(c, slot) end end
    for n, c in pairs(f.sitStrip or {}) do add(c, n) end
    return out
end
-- One of them by its words (tests, and anything that wants to click one).
function V.Find(text)
    for _, c in ipairs(V.Shown()) do if c.name == text then return c.frame end end
    return nil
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
    if not f then return end
    local P = ns.buttonPins
    local T = ns.theme
    local fight = InCombatLockdown()
    for _, cells in ipairs({ f.cells, f.minis[1], f.minis[2], f.minis[3], f.minis[4] }) do
        for slot, c in pairs(cells) do
            if c:IsShown() then
                local b = c.b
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
                if c.name then c.name:SetText(s and (P and P.Name(s) or tostring(s.spell or s.item)) or "|cff777777nothing now|r") end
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
    say(V.HINT)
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
    V.tab, V.optionsOf, V.allOn, V.armedAt = "all", nil, false, nil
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
V.ARM_SECS = 4   -- Reset every button: a second click within this many seconds does it
function V.Armed() return V.armedAt ~= nil and GetTime() - V.armedAt < V.ARM_SECS end
after = function()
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
function V.DoSwap(a, b)
    J().Swap(a, b)
    say(string.format("Button %d and button %d swapped what they do. Click again: back as it was.", a, b))
    after()
    return true
end
function V.Default()
    if not frame then return false end
    if not V.Armed() then
        V.armedAt = GetTime()
        say("Click it again to give every button Flow's own jobs.")
        V:Fill()
        -- (Its own words back when nobody does.)
        if C_Timer and C_Timer.After then C_Timer.After(V.ARM_SECS + 0.1, function() if frame:IsShown() then V:Fill() end end) end
        return false
    end
    V.armedAt = nil
    J().BackToDefault()
    say("|cff66ff66Flow's own set-up is back.|r Keys, places and how many stayed.")
    after()
    return true
end

-- Flow Buttons: edit mode (0.35.858). at: the tab, a button's number or "all" (nil: all of them).
function V:Open(at)
    V.tab, V.optionsOf, V.allOn = at or "all", nil, false
    if not BE.Enter() then return nil end
    return frame
end
function V:Toggle() if frame and frame:IsShown() then BE.Leave() else V:Open() end end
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
    { n = 3, text = "Three buttons", note = "Button 1 fights, button 2 heals you, cures and rests, button 3 buffs and heals whoever your mouse is over." },
    -- (0.35.983) The buttons go to four (J.MAX): the guide offered only three ("no 4").
    { n = 4, text = "Four buttons", note = "Buttons 1 and 2 share your fight spells, best first; button 3 heals you, cures and rests; button 4 buffs and heals whoever your mouse is over." },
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
    V.SetTab(b)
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
        return "|cffffd200Button 1 has nothing to cast for your class yet.|r Give its key a spell: right-click button 1, Set up this button, click its key under Presses and pick one."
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
