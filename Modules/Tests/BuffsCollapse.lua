-- Self-tests for Flow Buffs' "Collapse always-on buffs" (Modules/BuffStrip.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); anything touched is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "your buffs: always on is what the game says has no time, never a guess", function(t)
    local A, B = ns.api, ns.buffStrip
    t:eq(A.AlwaysOn(0, 0), true, "no length and no end: always on (a form, tracking)")
    t:eq(A.AlwaysOn(1800, 5000), false, "a length and an end: a timer")
    t:eq(A.AlwaysOn(1800, 0), false, "a length but no end said: not called always on")
    t:eq(A.AlwaysOn(0, 5000), false, "an end: a timer")
    t:eq(A.AlwaysOn(nil, 0), false, "a length the game hides: not called always on")
    t:eq(A.AlwaysOn(0, nil), false, "nor with its end hidden")
    local form, mark, unsure = { name = "Form", at = math.huge, always = true }, { name = "Mark", at = 90 }, { name = "Unsure", at = math.huge }
    local curse, track = { name = "Curse", at = math.huge, always = true, harm = true }, { name = "Tracking", at = math.huge, always = true }
    local timed, always = B.Split({ mark, form, unsure, curse, track }, { "old" }, { "old", "older" })
    t:ok(#timed == 3 and timed[1] == mark and timed[2] == unsure and timed[3] == curse,
        "rows for the one with a timer, the one Flow can't tell about, and a debuff with no end")
    t:ok(#always == 2 and always[1] == form and always[2] == track, "the always-on ones apart, in the order given")
    timed, always = B.Split(nil, {}, {})
    t:ok(#timed == 0 and #always == 0, "nothing read: nothing")
    -- What the game says of the buffs on you now (hidden in a fight: nothing to check).
    for _, r in ipairs(A.Buffs("player") or {}) do
        if r.always then t:eq(r.at, math.huge, r.name .. ": always on has no end") end
    end
end)

ns:Register("test", "your buffs: collapsed icons stand under the timed ones, whichever way the bar grows", function(t)
    local B = ns.buffStrip
    local o = { style = "list", dir = "down", perRow = 8, size = 20, width = 220 }
    local row, step = 20 + B.BAR, 20 + B.ICON_GAP
    local a = B.Arrange(2, 0, 3, o)
    t:eq(a.always.point, "TOPLEFT", "growing down: from the top left")
    t:eq(a.always.at[1][2], -(2 * row + B.ALWAYS_GAP), "under both rows")
    t:ok(a.always.at[1][1] == 0 and a.always.at[2][1] == step and a.always.at[3][1] == 2 * step, "side by side from the left edge")
    t:eq(a.always.at[3][2], a.always.at[1][2], "on one line")
    t:eq(a.used, 2 * row + B.ALWAYS_GAP + 20, "the room it takes: two rows and one line of icons")
    t:eq(a.buffs.lineW, 220, "the bar as wide as before")
    -- 220 wide: nine icons of 20 with their gaps (204), a tenth would need 227.
    a = B.Arrange(1, 0, 11, o)
    t:ok(a.always.at[9][2] == a.always.at[1][2] and a.always.at[9][1] + 20 <= 220, "nine fit the bar's width")
    t:ok(a.always.at[10][1] == 0 and a.always.at[10][2] == a.always.at[1][2] - step, "the tenth starts a line under them")
    -- Growing up: the icons at the bar's corner, the rows over them.
    o.dir = "up"
    a = B.Arrange(2, 0, 3, o)
    t:eq(a.always.point, "BOTTOMLEFT", "growing up: from the bottom left")
    t:ok(a.always.at[1][1] == 0 and a.always.at[1][2] == 0, "the icons at the very bottom")
    t:eq(a.buffs.at[1][2], 20 + B.ALWAYS_GAP, "the first row over them")
    t:eq(a.buffs.at[2][2], 20 + B.ALWAYS_GAP + row, "and the next over that")
    a = B.Arrange(2, 0, 11, o)
    t:eq(a.buffs.at[1][2], step + 20 + B.ALWAYS_GAP, "two lines of icons: the rows start over both")
    a = B.Arrange(2, 2, 3, o)
    t:eq(a.debuffs.at[1][2], 20 + B.ALWAYS_GAP + 2 * row + B.APART, "debuffs apart on top, as before")
    o.dir = "down"
    a = B.Arrange(2, 2, 3, o)
    t:eq(a.debuffs.at[1][2], -(2 * row + B.APART), "growing down: debuffs after the buffs, as before")
    t:eq(a.always.at[1][2], -(4 * row + B.APART + B.ALWAYS_GAP), "and the icons under them too")
    -- As icons; and growing left.
    a = B.Arrange(3, 0, 5, { style = "icons", dir = "down", perRow = 4, size = 24, width = 220 })
    t:eq(a.always.at[1][2], -(24 + B.UNDER + B.ALWAYS_GAP), "as icons: under the timed ones and their times")
    t:ok(a.always.at[4][2] == a.always.at[1][2] and a.always.at[5][1] == 0, "as many to a line as the timed ones have")
    a = B.Arrange(1, 0, 2, { style = "icons", dir = "left", perRow = 4, size = 24, width = 220 })
    t:ok(a.always.point == "TOPRIGHT" and a.always.at[1][1] == 0 and a.always.at[2][1] == -(24 + B.ICON_GAP),
        "growing left: from the same corner as the rest")
    -- Only always-on ones, and none.
    a = B.Arrange(0, 0, 2, { style = "list", dir = "down", perRow = 8, size = 20, width = 220 })
    t:ok(a.always.at[1][2] == 0 and a.used == 20, "nothing with a timer: the icons stand at the bar's own place")
    for _, dir in ipairs(ns.GROWS) do
        local d = { style = "list", dir = dir, perRow = 2, size = 20, width = 160 }
        a = B.Arrange(3, 2, 0, d)
        local b = B.Layout(3, d)
        d.from = b.h + B.APART
        local h = B.Layout(2, d)
        t:ok(a.buffs.at[3][1] == b.at[3][1] and a.buffs.at[3][2] == b.at[3][2] and a.debuffs.at[2][2] == h.at[2][2] and a.used == d.from + h.h,
            "none collapsed, growing " .. dir .. ": everything where it always was")
    end
end)

ns:Register("test", "click: \"Collapse always-on buffs\" turns forms and tracking into icons under the timed ones, and back", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local S = ns.db.screen
    local wasOn, wasLook, wasWeapon, wasPlace = S.buffStrip, S.buffStripLook, S.buffStripWeapon, S.buffStripPlace
    local placeCopy = {}
    for k, v in pairs(wasPlace or {}) do placeCopy[k] = v end
    S.buffStripLook, S.buffStripWeapon = nil, nil
    local now, hidden = GetTime(), false
    local function fake()
        if hidden then return nil end
        return { { name = "Test form", at = math.huge, always = true, icon = 1 }, { name = "Test mark", at = now + 600 },
            { name = "Test tracking", at = math.huge, always = true, icon = 2 }, { name = "Test thorns", at = now + 300 },
            { name = "Test unsure", at = math.huge } }
    end
    -- (Every row's face, by the buff it shows.)
    local function faceOf(name)
        for i = 1, 12 do
            local f = B.Face(i)
            if f and f:IsShown() and f.row and f.row.name == name then return f end
        end
        return nil
    end
    -- (The game rounds a size: 20 can read back as 20.00001.)
    local function wide(f, w) return f ~= nil and math.abs(f:GetWidth() - w) < 0.01 end
    local function at(f) local p, _, _, x, y = f:GetPoint(1) return p, x, y end
    -- (26.52.112: a place too. "At the very bottom", 5.5 up, was the one place here that failed in the game and nowhere else.)
    local function placed(f, p, x, y, msg)
        local gp, gx, gy = at(f)
        t:ok(gp == p and math.abs(gx - x) < 0.01 and math.abs(gy - y) < 0.01,
            string.format("%s: %s %.5f, %.5f (should be %s %.5f, %.5f)", msg, tostring(gp), gx, gy, p, x, y))
    end
    local function row()
        for _, it in ipairs(B.MenuRows()) do if it.key == "collapse" then return it end end
        return nil
    end
    local ok, err = pcall(function()
        with(ns.api, "Buffs", fake, function()
        with(ns.api, "Debuffs", function() return { { name = "Test curse", at = math.huge, always = true, harm = true } } end, function()
            t:eq(B.Opt("collapse"), false, "off as it comes")
            B.Set(true)
            B.SetGrow("down")
            local form = faceOf("Test form")
            t:ok(form and form.name:IsShown() and form.right:GetText() == B.ON, "off: a form is a row that says \"on\", as today")
            local strip = _G.FlowBuffStrip
            local w, h = strip:GetWidth(), strip:GetHeight()
            -- The right-click menu's tick, as a click would.
            local f1 = B.Face(1)
            t:runs("the right-click opens the menu", function() f1:GetScript("OnMouseUp")(f1, "RightButton") end)
            local item
            for _, it in ipairs(ns.menu.items or {}) do if it.key == "collapse" then item = it end end
            t:ok(item and item.text == "Collapse always-on buffs" and not item.checked, "its tick is in the menu, off")
            if item then t:runs("a click on it works", item.func, item) end
            ns.menu:Close()
            t:ok(B.Opt("collapse") == true and row().checked == true, "ticked and saved")
            form = faceOf("Test form")
            local track, mark, unsure = faceOf("Test tracking"), faceOf("Test mark"), faceOf("Test unsure")
            t:ok(form and track and mark and unsure, "every buff is still shown")
            local rowH, step = B.ROW + B.BAR, B.ROW + B.ICON_GAP
            local mid = (B.Blank("list") + B.ALWAYS_GAP) / 2   -- (26.52.111: in the middle of their room as they come)
            placed(form, "TOPLEFT", 0, -(3 * rowH + B.ALWAYS_GAP - mid), "the form is under the three rows, at the left")
            placed(track, "TOPLEFT", step, -(3 * rowH + B.ALWAYS_GAP - mid), "tracking beside it")
            t:ok(wide(form, B.ROW), "as wide as an icon: " .. tostring(form:GetWidth()))
            t:ok(not form.name:IsShown() and not form.right:IsShown() and not form.under:IsShown() and not form.bar:IsShown(),
                "plain icons: no name, no \"on\", no bar")
            t:ok(mark.name:IsShown() and mark.bar:IsShown() and mark.right:GetText() == "10 min", "one with a timer keeps its row")
            t:ok(unsure.name:IsShown(), "and so does one the game doesn't say is always on")
            t:ok(strip:GetWidth() == w and strip:GetHeight() == h, "the bar's own size, so its place, is as it was")
            local says = B.AuraOf(form)
            t:ok(says.name == "Test form" and says.unit == "player" and says.hint == B.MENU_HINT, "its tooltip is asked for by its own buff")
            t:runs("a right-click on an icon opens the menu too", function() form:GetScript("OnMouseUp")(form, "RightButton") end)
            ns.menu:Close()
            hidden = true
            B.Refresh()
            t:ok(wide(faceOf("Test form"), B.ROW) and faceOf("Test mark"), "the game hides buffs (a fight): all stay as they were")
            hidden = false
            B.SetGrow("up")
            placed(faceOf("Test form"), "BOTTOMLEFT", 0, mid, "growing up: the icons still at the very bottom")
            placed(faceOf("Test thorns"), "BOTTOMLEFT", 0, B.ROW + B.ALWAYS_GAP, "the soonest to run out right over them")
            B.SetGrow("down")
            for _, mode in ipairs({ "with", "apart" }) do
                B.SetOpt("debuffs", mode)
                local curse = faceOf("Test curse")
                t:ok(curse and curse.name:IsShown() and curse.edge:IsShown(), "debuffs " .. mode .. ": one with no end keeps its row")
                local _, _, cy = at(curse)
                local _, _, fy = at(faceOf("Test form"))
                t:ok(fy < cy, "debuffs " .. mode .. ": the icons under it")
            end
            B.SetOpt("debuffs", "off")
            B.SetOpt("count", 4)
            t:ok(faceOf("Test form") and not faceOf("Test tracking") and strip.more:GetText() == "+1 more", "four at most: rows first, then icons, the rest counted")
            B.SetOpt("count", B.MAX)
            t:ok(table.concat(B.Lines(), " "):find("always on: Test form, Test tracking; no end, but the game doesn't say it lasts for good: Test unsure", 1, true) ~= nil,
                "the diagnostics say which is which: " .. table.concat(B.Lines(), " "))
            local it = row()
            t:runs("a second click works", it.func, it)
            form = faceOf("Test form")
            t:ok(B.Opt("collapse") == false and form and form.name:IsShown() and form.right:GetText() == B.ON and wide(form, B.WIDTH),
                "unticked: the row that says \"on\" is back")
        end)
        end)
    end)
    -- The same tick in Flow Settings' part and in Flow Edit Mode's options.
    local function has(list) for _, it in ipairs(list or {}) do if it.key == "collapse" then return it.func ~= nil and not it.menuOnly end end return false end
    local pane = ns:Get("editPane", "buffs")
    t:ok(pane and has(pane.rows()), "it stands in Flow Edit Mode's Flow Buffs too")
    for _, s in ipairs(ns.menu.SettingsSections()) do
        if s.home == "buffs" then t:ok(has(s.build()), "and in Flow Settings, Flow Buffs") end
    end
    S.buffStripLook, S.buffStripWeapon = wasLook, wasWeapon
    if wasPlace then
        for k in pairs(wasPlace) do wasPlace[k] = nil end
        for k, v in pairs(placeCopy) do wasPlace[k] = v end
    end
    S.buffStripPlace, S.buffStrip = wasPlace, wasOn
    if wasOn == true then pcall(B.Start) else pcall(B.Stop) end
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)
