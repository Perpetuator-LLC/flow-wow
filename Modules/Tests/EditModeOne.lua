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
