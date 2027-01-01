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
    ns.DropMoveHandle(h); f:Hide()
end)

ns:Register("test", "editmode: the wheel sizes only with Ctrl held", function(t)
    t:ok(ns.WheelSizes(true) and not ns.WheelSizes(false), "Ctrl: yes; a plain wheel: no")
end)

ns:Register("test", "click: Flow Edit Mode on a button's right-click stands up the tracker, arrow and meters too", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local J, BE, EF = ns.buttons, ns.buttonEdit, ns.editFrames
    local was = BE.active
    if was then BE.Leave() end
    local item = J.MenuItems(1)[#J.MenuItems(1)]
    t:eq(item and item.text, "Flow Edit Mode", "the entry is Flow Edit Mode")
    local ok = pcall(item.func)
    t:ok(ok and BE.active, "a click enters it")
    for key, def in ns:Each("editFrame") do
        if EF.FrameOf(def) then t:ok(EF.handles[key] ~= nil, def.name .. ": a handle") end
    end
    t:eq(J.MenuItems(1)[#J.MenuItems(1)].text, "Leave Flow Edit Mode", "in it, the entry leaves it")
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
    -- (26.52.1: B.Layout, one way for every look; a list row is 26 high at the usual size.)
    local lay = B.Layout(3, { style = "list", dir = "up", perRow = 8, size = 20, width = 220 })
    t:ok(lay.point == "BOTTOMLEFT" and lay.at[3][1] == 0 and lay.at[3][2] == 52, "buffs growing up: row 3 sits 52 above the strip's bottom")
    lay = B.Layout(2, { style = "list", dir = "left", perRow = 8, size = 20, width = 220 })
    t:ok(lay.point == "TOPRIGHT" and lay.at[2][1] < -220, "growing left: row 2 beside it on the left")
end)

ns:Register("test", "click: in Flow Edit Mode a click on an element shows its tab; the tabs and Grow work", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P, V, CD = ns.buttonEdit, ns.editPanes, ns.buttonsView, ns.cooldowns
    local was = BE.active
    if not was then BE.Enter() end
    P.Select("buttons")
    local f, tabs = P.frame, P.frame.tabs.tabs
    t:ok(tabs.buttons and tabs.cooldowns and tabs.buffs and tabs.unitframes and tabs.plates, "a tab for each")
    t:ok(V._Frame():IsVisible() and f.corner:GetText() == "Done", "on Buttons, with Done in the corner")
    -- A click on an element's handle (a stand-in handle for the cooldowns: a real one would move the row).
    local dummy = CreateFrame("Frame", nil, UIParent)
    dummy:SetSize(30, 30); dummy:SetPoint("CENTER")
    local h = ns:MoveHandle(dummy, { name = "a test element", save = {}, edit = true, pane = "cooldowns" })
    pcall(h:GetScript("OnMouseDown"), h, "LeftButton")
    pcall(h:GetScript("OnMouseUp"), h, "LeftButton")
    t:eq(P.selected, "cooldowns", "clicked: the cooldowns are selected")
    local page = P.pages.cooldowns
    t:ok(page:IsVisible() and not V._Frame():IsVisible(), "their page, the buttons' away")
    local had = ns.db.cooldowns and ns.db.cooldowns.grow
    for i, want in ipairs({ "up", "down" }) do
        local c
        for k = 1, page.lines.radios.n do
            local r = page.lines.radios[k]
            if r.option[2]:lower() == want then c = r end
        end
        t:ok(c ~= nil, "Grow has " .. want)
        if c then t:runs("Grow: " .. want, c:GetScript("OnClick"), c) end
        t:eq(CD.Grow(), want, "the row grows " .. want .. (i == 1 and "" or ", and back"))
    end
    CD.SetGrow(had)
    t:runs("the tab Buffs", tabs.buffs:GetScript("OnClick"), tabs.buffs, "LeftButton")
    t:ok(P.Shown("buffs") and P.pages.buffs:IsVisible() and not page:IsVisible(), "the tab: the buffs' page")
    t:runs("the tab Buttons", tabs.buttons:GetScript("OnClick"), tabs.buttons, "LeftButton")
    t:ok(V._Frame():IsVisible() and not P.pages.buffs:IsVisible(), "and back to the buttons")
    ns.DropMoveHandle(h); dummy:Hide()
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

ns:Register("test", "click: Flow Buttons draws a press a swap filled apart (blue edge) with its note", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, V, P, T = ns.buttonEdit, ns.buttonsView, ns.buttonPins, ns.theme
    local was = BE.active
    if not was then BE.Enter() end
    local f = V._Frame()
    V.SetTab(1)
    -- A press holding a spell, marked moved here by a swap, for the situation shown.
    local saved = ns.db.buttonPins
    ns.db.buttonPins = {}
    local ok, err = pcall(function()
        local key = V.SitKey and V.SitKey()
        V.FillCells()
        local cell
        for slot, c in pairs(f.cells) do
            if not cell and c:IsShown() and c.step and c.step.spell and P.Pinnable(1, slot) then cell = c end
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

-- 0.35.1037: the rest of what Flow Edit Mode was asked for: Flow Top Bar (when it's free) and Flow Look stand in it,
-- the diagnostics say each element's size, and a test's own handles leave the list.
ns:Register("test", "editmode: Flow Top Bar stands only when free and unlocked; Flow Look keeps its own handle", function(t)
    local top, look = ns:Get("editFrame", "topbar"), ns:Get("editFrame", "look")
    t:ok(top and top.noSize and top.moving and look and look.own, "both listed: the bar without a size, Look with its own handle")
    local was = ns.db.screen
    ns.db.screen = { infoBarDock = "top" }
    t:ok(not top.wanted(), "docked at the top: no handle (it spans the screen)")
    ns.db.screen = { infoBarDock = "free" }
    t:ok(top.wanted(), "free: it stands")
    ns.db.screen = { infoBarDock = "free", infoBarLocked = true }
    t:ok(not top.wanted(), "free but locked: no")
    ns.db.screen = was
    local h = _G.FlowLookButton and _G.FlowLookButton.handle
    if h then
        t:eq(ns.MoveKeyFor(h.opts), ns.MoveKeyDown() or ns.FlowEditing(), "Flow Look's handle stands in Flow Edit Mode (or with Ctrl)")
        t:eq(h.opts.pane, "look", "and a click on it selects it")
    end
end)

ns:Register("test", "editmode: the diagnostics name each element's size, and a size something else changed", function(t)
    local EF = ns.editFrames
    t:ok(EF.Clash(1.2, 1, {}), "kept 1.2, now 1.0: a clash")
    t:ok(not EF.Clash(1.2, 1.2, {}), "the same: none")
    t:ok(not EF.Clash(1.2, 1, { own = true }) and not EF.Clash(1.2, 1, { noSize = true }), "not one Flow Edit Mode sizes: none")
    local lines = EF.Lines()
    local text = table.concat(lines, "\n")
    t:ok(text:find("tracker:", 1, true) and text:find("topbar:", 1, true) and text:find("selected:", 1, true), "a line each, and what's selected")
end)

ns:Register("test", "click: selecting Flow Top Bar shows no size row (its height is its own setting)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P, V = ns.buttonEdit, ns.editPanes, ns.buttonsView
    local was = BE.active
    if not was then BE.Enter() end
    t:ok(P.Select("topbar"), "selected")
    local o = P.pages[P.PLAIN]
    t:eq(o.name:GetText(), "Flow Top Bar", "the page is named for it")
    t:ok(o:IsVisible() and not V._Frame():IsVisible() and not o.size:IsShown() and not o.reset:IsShown(), "no size, no Reset size")
    t:ok(P.Select("tracker") and o.size:IsShown() and o.reset:IsShown(), "the Flow Tracker: its size")
    P.Select("buttons")
    t:ok(not o:IsVisible(), "and away")
    if not was then BE.Leave() end
end)

ns:Register("test", "editmode: a handle a test made can leave the handle list", function(t)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(10, 10); f:SetPoint("CENTER")
    local h = ns:MoveHandle(f, { name = "a test frame (dropped)", save = {} })
    t:ok(ns.DropMoveHandle(h), "dropped")
    t:ok(not ns.DropMoveHandle(h), "once")
    f:Hide()
end)
