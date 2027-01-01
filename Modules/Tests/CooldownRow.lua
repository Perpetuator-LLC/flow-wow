-- Self-tests for 26.52.75: Flow Cooldowns' box covers exactly the faces that stand, whichever way they grow; its
-- right-click menu, the same rows in Flow Edit Mode's pane and Flow Settings. The row's saved choices are put back.

local _, ns = ...

local with = ns.tests.With

-- A frame's edges on the screen: left, bottom, right, top, in the screen's own points; nil when they can't be read.
local function edges(f)
    local l, b, w, h = f:GetRect()
    if not (l and w and w > 0) then return nil end
    local s = f:GetEffectiveScale()
    return { l * s, b * s, (l + w) * s, (b + h) * s }
end
-- The box's edges against the faces', for the first n. -> how far off at worst, or nil (can't be read)
local function off(box, faces, n)
    local got = edges(box)
    if not got then return nil end
    local want
    for i = 1, n do
        local e = edges(faces[i])
        if not e then return nil end
        want = want or { e[1], e[2], e[3], e[4] }
        want = { math.min(want[1], e[1]), math.min(want[2], e[2]), math.max(want[3], e[3]), math.max(want[4], e[4]) }
    end
    local worst = 0
    for k = 1, 4 do worst = math.max(worst, math.abs(got[k] - want[k])) end
    return worst
end

-- fn(CD, faces) with the row's saved choices free to change; after: as they were, and the row as they say.
local function keeping(fn)
    local CD = ns.cooldowns
    ns.db.cooldowns = ns.db.cooldowns or {}
    local had = ns.db.cooldowns
    local copy = {}
    for k, v in pairs(had) do copy[k] = v end
    copy.line = nil   -- (from the first, as it comes: Centered has its own tests, LineUp.lua)
    ns.db.cooldowns = copy   -- (the handle and the row read the table each time)
    local ok, err = pcall(fn, CD, CD._Faces())
    ns.db.cooldowns = had
    pcall(ns.RestorePlace, CD.frame, had, 66, -160)
    pcall(CD.Layout)
    pcall(CD.Refresh)
    if not ok then error(err, 0) end
end

ns:Register("test", "cooldowns: the box covers exactly the faces shown: 1, 2, 3 and 7, each way, at every size", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    keeping(function(CD, faces)
        t:ok(ns.BoxOf(CD.frame) == CD.box and CD.box ~= nil, "the move handle and the alignment lines go by the box")
        local read = 0
        for _, scale in ipairs({ 1, 0.5, 1.5 }) do
            CD.frame:SetScale(scale)
            for _, dir in ipairs(ns.GROWS) do
                CD.SetGrow(dir)
                t:eq(CD.dir, dir, "it grows " .. dir)
                CD.FitBox(1)
                local first = edges(faces[1])
                for _, n in ipairs({ 1, 2, 3, 7 }) do
                    CD.FitBox(n)
                    local o = off(CD.box, faces, n)
                    if o then
                        read = read + 1
                        t:ok(o < 0.5, string.format("%d growing %s at %d%%: the box is off by %.1f", n, dir, scale * 100, o))
                    end
                    local now = edges(faces[1])
                    if first and now then
                        t:ok(math.abs(now[1] - first[1]) < 0.01 and math.abs(now[4] - first[4]) < 0.01, n .. " growing " .. dir .. ": the first face stays put")
                    end
                end
            end
        end
        t:ok(read == 0 or read == 48, "every one of them was read, or none could be: " .. read)
        -- By its place: whichever way that is, the box goes the same way as the faces.
        CD.SetGrow(nil)
        CD.FitBox(3)
        t:ok(ns.IsGrow(CD.dir) and CD.dir == CD.Grow(), "by its place: " .. tostring(CD.dir))
        local o = off(CD.box, faces, 3)
        t:ok(o == nil or o < 0.5, "and the box is over them")
    end)
end)

ns:Register("test", "cooldowns: the row's own frame stays one face in size, so its saved place and the first face never move", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    keeping(function(CD, faces)
        for _, n in ipairs({ 1, 3, 7 }) do
            CD.FitBox(n)
            t:near(CD.frame:GetWidth(), CD.SIZE, 0.01, n .. " faces: one face wide")
            t:near(CD.frame:GetHeight(), CD.SIZE, 0.01, n .. " faces: one face high")
        end
        CD.Refresh()
        t:near(CD.frame:GetWidth(), CD.SIZE, 0.01, "and after a look at what's cooling")
        local x, y = CD.frame:GetCenter()
        local fx, fy = faces[1]:GetCenter()
        if x and fx then t:ok(math.abs(x - fx) < 0.5 and math.abs(y - fy) < 0.5, "the first face sits on the saved place") end
    end)
end)

ns:Register("test", "editmode: a box over a chain goes from its first to its last, the right way round", function(t)
    local got
    local box = { ClearAllPoints = function() got = {} end, SetPoint = function(_, p, rel, rp, x, y) got[#got + 1] = p .. " " .. rel .. " " .. rp .. " " .. x .. " " .. y end }
    local want = { right = "a d", down = "a d", left = "d a", up = "d a" }
    for dir, ends in pairs(want) do
        ns.BoxOver(box, "a", "d", dir)
        local from, to = ends:match("(%a) (%a)")
        t:eq(got[1], "TOPLEFT " .. from .. " TOPLEFT 0 0", dir .. ": its top left")
        t:eq(got[2], "BOTTOMRIGHT " .. to .. " BOTTOMRIGHT 0 0", dir .. ": its bottom right")
    end
    local plain = {}
    t:ok(ns.BoxOf(plain) == plain, "a frame with no box of its own is its own box")
end)

local function find(items, choice, text)
    for _, it in ipairs(items or {}) do
        if it.choice == choice and it.text == text then return it end
    end
    return nil
end

ns:Register("test", "click: right-click a cooldown face opens Flow Cooldowns' options, and each entry changes its setting", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    keeping(function(CD, faces)
        local ok, err = pcall(function() faces[2]:GetScript("OnMouseUp")(faces[2], "RightButton") end)
        t:ok(ok, "the right-click runs" .. (ok and "" or (": " .. tostring(err))))
        local items = ns.menu.items or {}
        t:ok(items[1] and items[1].title and items[1].text == "Flow Cooldowns", "its menu opens, named Flow Cooldowns: " .. tostring(items[1] and items[1].text))
        local C = CD.CHOICES
        local function pick(choice, text, check, what)
            local it = find(items, choice, text)
            local okP = it and pcall(it.func)
            t:ok(okP and check(), what)
        end
        for _, d in ipairs(ns.GROWS) do
            pick(C.grow, d:sub(1, 1):upper() .. d:sub(2), function() return ns.db.cooldowns.grow == d and CD.dir == d end, "Grow: " .. d)
        end
        pick(C.grow, "By its place", function() return ns.db.cooldowns.grow == nil end, "Grow: by its place")
        if CD.handle and CD.handle.ScaleTo then
            for _, s in ipairs(CD.SCALES) do
                local asked
                with(CD.handle, "ScaleTo", function(_, v) asked = v return true end, function()
                    pick(C.size, string.format("%d%%", s * 100), function() return asked == s end, "Size: " .. s)
                end)
            end
        end
        local on = CD.On()
        pick(nil, "Show the cooldown row", function() return CD.On() ~= on end, "Show the cooldown row: the other way")
        pick(nil, "Show the cooldown row", function() return CD.On() == on end, "and back")
        local asked
        with(ns.settings, "OpenFor", function(_, w) asked = w return true end, function()
            pick(nil, "Open Flow Settings for Flow Cooldowns", function() return asked == "cooldowns" end, "Flow Settings opens at Flow Cooldowns' part")
        end)
        local entered, selected = false, nil
        with(ns, "buttonEdit", { active = false, Enter = function() entered = true end }, function()
            with(ns.editPanes, "Select", function(k) selected = k end, function()
                pick(nil, "Move in Flow Edit Mode", function() return entered and selected == "cooldowns" end,
                    "Move in Flow Edit Mode: edit mode with Flow Cooldowns' options")
            end)
        end)
        ns.menu:Close()
        -- A left-click on a face is not the menu's.
        local opened = false
        with(CD, "OpenMenu", function() opened = true end, function()
            pcall(faces[1]:GetScript("OnMouseUp"), faces[1], "LeftButton")
            t:ok(not opened, "a left-click opens nothing")
        end)
    end)
end)

ns:Register("test", "click: in Flow Edit Mode a right-click on the cooldowns' or the buffs' move box opens the same menu", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    for name, view in pairs({ ["Flow Cooldowns"] = ns.cooldowns, ["Flow Buffs"] = ns.buffStrip }) do
        local h = view.handle
        if h then   -- (none while Flow Buffs was never on)
            local opened = 0
            with(view, "OpenMenu", function() opened = opened + 1 end, function()
                h.menuPress = nil
                local ok = pcall(h:GetScript("OnMouseDown"), h, "RightButton")
                ok = pcall(h:GetScript("OnMouseUp"), h, "RightButton") and ok
                t:ok(ok and opened == 1, name .. ": its options, once")
            end)
        else
            t:ok(name ~= "Flow Cooldowns", name .. " has a move box")
        end
    end
end)

ns:Register("test", "cooldowns: the menu, Flow Edit Mode's pane and Flow Settings draw one list of rows", function(t)
    local CD, P = ns.cooldowns, ns.editPanes
    local pane, section = ns:Get("editPane", "cooldowns"), ns:Get("settingsSection", "cooldowns")
    t:ok(section and section.home == "cooldowns" and ns.settings.HOMES.cooldowns ~= nil, "Flow Settings has a part for it")
    with(CD, "MenuRows", function() return { { text = "the one list" } } end, function()
        t:eq(pane.rows()[1].text, "the one list", "Flow Edit Mode's pane")
        t:eq(section.build()[1].text, "the one list", "Flow Settings")
    end)
    local runs = P.PaneRows(CD.MenuRows(), pane.name)
    local of = {}
    for _, r in ipairs(runs) do if r.options then of[r.label] = #r.options end end
    t:ok(runs[1].ticks and runs[1].ticks[1].label == "Show the cooldown row", "the page: the tick first")
    t:eq(of[CD.CHOICES.line], 2, "from the first or centered on one line")
    t:eq(of.Size, #CD.SCALES, "the sizes on one line")
    t:eq(#runs, 4, "and where it grows: moving it and the settings are the menu's")
    -- What a pane leaves out, and what it keeps.
    local r = P.PaneRows({ { title = true, text = "A" }, { sep = true }, { text = "tick" }, { text = "go", menuOnly = true },
        { title = true, text = "Look" }, { choice = "Look", text = "1" }, { choice = "Look", text = "2", checked = true }, { title = true, text = "B" } }, "A")
    t:ok(#r == 3 and r[1].ticks[1].label == "tick" and r[2].label == "Look" and #r[2].options == 2 and r[2].get() == 2 and r[3].head == "B", "a heading that isn't its name stays")
end)

ns:Register("test", "click: Flow Edit Mode's pane for Flow Cooldowns: a size's button sets it, the one in use lit", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local BE, P = ns.buttonEdit, ns.editPanes
    keeping(function(CD)
        local was = BE.active
        if not was then BE.Enter() end
        P.Select("cooldowns")
        local lines = P.pages.cooldowns.lines
        local second = lines:Find("Size", 2)
        t:ok(second and second:IsVisible(), "its sizes")
        local lit
        for i, v in ipairs(CD.SCALES) do if math.abs(v - CD.Scale()) < 0.01 then lit = i end end
        if lit then t:ok(lines:Find("Size", lit):GetChecked(), "the one in use lit") end
        local asked
        if second and CD.handle and CD.handle.ScaleTo then
            with(CD.handle, "ScaleTo", function(_, v) asked = v return true end, function()
                pcall(second:GetScript("OnClick"), second)
            end)
            t:eq(asked, CD.SCALES[2], "the second button is the second size")
        end
        P.Select("tracker")
        t:ok(second and not second:IsVisible(), "another element's options: that line goes")
        P.Select("buttons")
        if not was then BE.Leave() end
    end)
end)

ns:Register("test", "hover: a frame that takes the right button alone passes the others on; in a fight it waits", function(t)
    local said
    local f = { EnableMouse = function() end, SetMouseClickEnabled = function(_, v) said.clicks = v end, SetMouseMotionEnabled = function() end,
        SetPassThroughButtons = function(_, ...) said.passed = table.concat({ ... }, " ") end }
    said = {}
    t:eq(ns.RightOnly(f, true), "later", "a fight: later")
    t:eq(said.passed, nil, "the game's call isn't made in a fight")
    ns.RightAfterFight()
    t:eq(said.passed, "LeftButton MiddleButton Button4 Button5", "after it: every button but the right one goes through")
    t:ok(said.clicks == true, "and the right one is heard")
    said = {}
    ns.RightAfterFight()
    t:eq(said.passed, nil, "once")
    t:eq(ns.RightOnly({ EnableMouse = function() end }, false), "all", "a client that can't pass a button on")
end)
