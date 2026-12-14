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
