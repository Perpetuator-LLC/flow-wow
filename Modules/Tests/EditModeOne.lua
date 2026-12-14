-- Self-tests: one Flow Edit Mode (0.35.1018). Loaded after Tests.lua.
local _, ns = ...

ns:Register("test", "editmode: a handle's 'drag to move' note and size show only under the mouse or in a drag", function(t)
    t:ok(not ns.NoteWanted(false, false), "neither: hidden")
    t:ok(ns.NoteWanted(true, false) and ns.NoteWanted(false, true), "hovered or dragged: shown")
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(40, 40); f:SetPoint("CENTER")
    local h = ns:MoveHandle(f, { name = "a test frame (edit mode)", save = {} })
    h:Label()
    h:Paint(false)
    t:ok(not h.text:IsShown() and not h.size:IsShown(), "not under the mouse: no note, no size")
    h.moving = true
    h:Notes()
    t:ok(h.text:IsShown() and h.size:IsShown(), "while dragged: the note and the size")
    h.moving = nil
    h:Notes()
    t:ok(not h.text:IsShown(), "let go: hidden again")
    t:ok(h.text:GetText():find("Ctrl + wheel", 1, true) ~= nil, "the note says Ctrl + wheel")
    h:Hide(); f:Hide()
end)

ns:Register("test", "editmode: the wheel sizes only with Ctrl held", function(t)
    t:ok(ns.WheelSizes(true) and not ns.WheelSizes(false), "Ctrl: yes; a plain wheel: no")
end)

ns:Register("test", "click: Flow Edit Mode on a button's right-click stands up the tracker, arrow and meters too", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local J, BE, EF = ns.buttons, ns.buttonEdit, ns.editFrames
    local was = BE.active
    if was then BE.Leave() end
    local item = J.MenuItems(1)[2]
    t:eq(item and item.text, "Flow Edit Mode", "the entry is Flow Edit Mode")
    local ok = pcall(item.func)
    t:ok(ok and BE.active, "a click enters it")
    for key, def in ns:Each("editFrame") do
        if EF.FrameOf(def) then t:ok(EF.handles[key] ~= nil, def.name .. ": a handle") end
    end
    t:eq(J.MenuItems(1)[2].text, "Leave Flow Edit Mode", "in it, the entry leaves it")
    if not was then BE.Leave() end
    t:ok(BE.active == was, "back as it was")
end)

-- 0.35.1020: one options window; grow up / down / left / right.
ns:Register("test", "editmode: which way a row or list grows by default, and how each hangs from the one before", function(t)
    t:eq(ns.GrowDefault("list", 0.5, 0.2), "up", "a list in the bottom half grows up")
    t:eq(ns.GrowDefault("list", 0.5, 0.8), "down", "in the top half, down")
    t:eq(ns.GrowDefault("row", 0.8, 0.5), "left", "a row on the right half grows left")
    t:eq(ns.GrowDefault("row", 0.2, 0.5), "right", "on the left half, right")
    local p, rp, x, y = ns.GrowChain("up", 6)
    t:ok(p == "BOTTOM" and rp == "TOP" and x == 0 and y == 6, "up: the next sits on top of the one before")
    p, rp, x = ns.GrowChain("left", 6)
    t:ok(p == "RIGHT" and rp == "LEFT" and x == -6, "left: to its left")
    t:eq(ns.GrowOf("down", nil, "list"), "down", "chosen beats the default")
    local B = ns.buffStrip
    local a, ar, bx, by = B.RowAt("up", 3, 40, 220)
    t:ok(a == "BOTTOMLEFT" and ar == "BOTTOMLEFT" and bx == 0 and by == 40, "buffs growing up: row 3 sits 40 above the strip's bottom")
    a, _, bx = B.RowAt("left", 2, 0, 220)
    t:ok(a == "TOPRIGHT" and bx < -220, "growing left: row 2 beside it on the left")
end)

ns:Register("test", "click: in Flow Edit Mode a click on an element shows its options; the switcher and Grow work", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P, V, CD = ns.buttonEdit, ns.editPanes, ns.buttonsView, ns.cooldowns
    local was = BE.active
    if not was then BE.Enter() end
    local f = V._Frame()
    t:ok(f and f.switch and f.switch.cooldowns and f.switch.buffs and f.switch.unitframes, "the switcher is on the window's title bar")
    t:eq(f.head.text:GetText(), "Flow Buttons", "it opens on Flow Buttons")
    -- A click on an element's handle (a stand-in handle for the cooldowns: a real one would move the row).
    local dummy = CreateFrame("Frame", nil, UIParent)
    dummy:SetSize(30, 30); dummy:SetPoint("CENTER")
    local h = ns:MoveHandle(dummy, { name = "a test element", save = {}, edit = true, pane = "cooldowns" })
    pcall(h:GetScript("OnMouseDown"), h, "LeftButton")
    pcall(h:GetScript("OnMouseUp"), h, "LeftButton")
    t:eq(P.selected, "cooldowns", "clicked: the cooldowns are selected")
    t:eq(f.head.text:GetText(), "Flow Cooldowns", "the window is Flow Cooldowns")
    t:ok(f.pane:IsShown() and f.pane.grows[1]:IsShown(), "with its Grow row")
    local had = ns.db.cooldowns and ns.db.cooldowns.grow
    pcall(f.pane.grows[1]:GetScript("OnClick"), f.pane.grows[1])
    t:eq(CD.Grow(), "up", "Grow: Up turns the cooldowns to grow up")
    CD.SetGrow(had)
    pcall(f.switch.buffs:GetScript("OnClick"), f.switch.buffs)
    t:eq(f.head.text:GetText(), "Flow Buffs", "the switcher: Flow Buffs")
    pcall(f.switch.buttons:GetScript("OnClick"), f.switch.buttons)
    t:ok(not f.pane:IsShown() and f.head.text:GetText() == "Flow Buttons", "and back to Flow Buttons")
    h:Hide(); dummy:Hide()
    if not was then BE.Leave() end
end)

-- 0.35.1023: "I put Faerie Fire on Alt of button 1; it doesn't show that Ctrl got filled with Dash in exchange."
ns:Register("test", "buttons: the swap's other half remembers why it moved, and says so", function(t)
    local S, P = ns.situations, ns.buttonPins
    local tab = { [1] = { ctrl = { step = { spell = "Faerie Fire" } }, alt = { step = { spell = "Dash" } } } }
    local sets = S.Swap(tab, 1, "alt", { spell = "Faerie Fire" })
    local m = sets[2] and sets[2].pin and sets[2].pin.moved
    t:ok(m and m.spell == "Faerie Fire" and m.b == 1 and m.slot == "alt", "Dash on Ctrl: moved by Faerie Fire on Alt")
    t:eq(sets[1].pin.moved, nil, "the one you chose isn't marked moved")
    t:eq(P.MovedNote(m, 1, P.NAMES), "Moved here when you put Faerie Fire on " .. P.NAMES.alt, "the note")
    t:eq(P.MovedNote({ spell = "Rip", b = 2, slot = "shift" }, 1, P.NAMES, function(b) return "button " .. b end),
        "Moved here when you put Rip on button 2's " .. P.NAMES.shift, "from another button: which one")
    t:eq(P.MovedNote(nil, 1, P.NAMES), nil, "nothing moved: no note")
end)

ns:Register("test", "click: Flow Buttons draws a press a swap filled apart (blue edge) with its note, and the grid fits the window", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, V, P, T = ns.buttonEdit, ns.buttonsView, ns.buttonPins, ns.theme
    local was = BE.active
    if not was then BE.Enter() end
    local f = V._Frame()
    -- The grid fits: every control's right edge inside the window's, measured.
    t:eq(V.FitWidth({ 700 }, 50, 610, 10), 660, "a control 650 in: the window is 660 wide")
    t:eq(V.FitWidth({ 400 }, 50, 610, 10), 610, "all inside: as it was")
    V.Fit(f)
    local over = 0
    for _, r in ipairs(V.Rights(f)) do if r > f:GetRight() + 0.5 then over = over + 1 end end
    t:eq(over, 0, "nothing past the window's right edge")
    -- A press holding a spell, marked moved here by a swap, for the situation shown.
    local saved = ns.db.buttonPins
    ns.db.buttonPins = {}
    local ok, err = pcall(function()
        local key = V.SitKey and V.SitKey()
        V.FillCells()
        local cell
        for b = 1, 4 do
            for slot, c in pairs(f.rows[b].cells or {}) do
                if not cell and c:IsShown() and c.step and c.step.spell and P.Pinnable(b, slot) then cell = c end
            end
        end
        if not (cell and key) then t:ok(true, "(no press with a spell to try)") return end
        P.Set(cell.b, cell.slot, { spell = cell.step.spell, moved = { spell = "Faerie Fire", b = 1, slot = "alt" } }, key)
        t:ok(P.MovedOf(cell.b, cell.slot, key) ~= nil, "the moved mark is saved with the choice")
        V.FillCells()
        if cell.mine then
            t:ok(cell.moved ~= nil, "the cell knows it was moved")
            t:ok(cell.edgeCol == T.GLOW, "its own (blue) edge")
            local lines = V.CellTip(cell.b, cell.slot)
            t:ok(table.concat(lines, " "):find("Moved here when you put Faerie Fire", 1, true) ~= nil, "its tooltip has the note")
        else
            t:ok(true, "(the spell isn't usable here: not drawn as yours)")
        end
        P.Set(cell.b, cell.slot, { spell = cell.step.spell }, key)
        t:eq(P.MovedOf(cell.b, cell.slot, key), nil, "chosen on the press itself: no longer marked moved")
    end)
    ns.db.buttonPins = saved
    if ns.buttonPlan and ns.buttonPlan.Invalidate then ns.buttonPlan.Invalidate() end
    pcall(V.FillCells)
    if not ok then t:ok(false, tostring(err)) end
    if not was then BE.Leave() end
end)
