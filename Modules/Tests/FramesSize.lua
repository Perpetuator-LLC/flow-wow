-- Self-tests for a size of your own and for rows of buffs and debuffs (26.53.317): "Own" and its box (Modules/UI/ChoiceLines.lua), the four sizes and
-- "In a row" (Frames/Choices.lua), AR.Plan's rows (Frames/Auras.lua), the room they have (UF.Rows, Ties.lua) and the corner you drag
-- (Frames/Corner.lua, MoveHandle.lua). Same harness as Modules/Tests.lua; frames that stand are Tests/FramesWidth.lua's.

local _, ns = ...
local with = ns.tests.With
local C, UF, PG, AR, T, U = ns.frameChoices, ns.unitFrames, ns.framePage, ns.auraArea, ns.ties, ns.ui

-- fn(page's lines) with the page open at a kind, no frame of yours touched. The sample is drawn whole once; after that only where its icons go (the words
-- and made-up people in it are what takes the time).
local function light(h)
    local p = h.draw
    UF.Dress(p, p.kind, 1, true)
    local w, high = UF.Extent(p)
    UF.DressAreas(h.areas, p, w, high)
    return w, high
end
local function open(t, kind, fn)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local back, picked, more = ns.tests.HudWas(), PG.picked, PG.more
    PG.more = false
    local ok, err = pcall(with, UF, "Apply", function() end, function()
        PG.Open(kind)
        with(ns.frameSample, "Put", light, function() fn(PG.page.lines) end)
    end)
    PG.picked, PG.more = picked, more
    back()
    if not ok then error(err, 0) end
end
local function click(t, L, key, value)
    local c = L:Find(key, value)
    t:ok(c ~= nil, key .. " " .. tostring(value) .. " is there")
    if c then t:runs("a click on it", c:GetScript("OnClick"), c) end
end
local function offered(L, key)
    local out, lit = {}, {}
    for i = 1, L.radios.n do
        local c = L.radios[i]
        if c.def.key == key then
            out[#out + 1] = c.option[2]
            if c:GetChecked() then lit[#lit + 1] = c.option[2] end
        end
    end
    return table.concat(out, " "), table.concat(lit, " ")
end
-- The box has the keyboard, something is typed, and it's left: by Enter, or by Escape. (With the whole interface hidden no box takes the keyboard: then
-- its scripts are called as the game would.)
local function typed(t, box, words, key)
    box:SetFocus()
    if box:HasFocus() then
        box:SetText(words)
        if key == "escape" then t:runs("Escape", box:GetScript("OnEscapePressed"), box) else t:runs("Enter", box:GetScript("OnEnterPressed"), box) end
        t:ok(not box:HasFocus(), "the keyboard is the game's again")
        return
    end
    box:GetScript("OnEditFocusGained")(box)
    box:SetText(words)
    if key == "escape" then box.flowRevert = true end
    t:runs("leaving the box", box:GetScript("OnEditFocusLost"), box)
end

ns:Register("test", "frames size: four to click, the default one always among them, and any between the bounds (26.53.317)", function(t)
    for _, kind in ipairs(C.KINDS) do
        for _, key in ipairs({ "width", "high" }) do
            local f = C.Field(key)
            local list, first = C.Options(kind.key, f), C.First(kind.key, key)
            t:eq(#list, 4, kind.key .. " " .. key .. ": four")
            t:ok(C.Has(list, first), kind.key .. " " .. key .. ": the default one is there, " .. first)
            for i = 2, 4 do t:ok(list[i][1] > list[i - 1][1], kind.key .. " " .. key .. ": from small to large") end
            local own = C.Own(kind.key, f)
            t:ok(own.least <= first and own.most >= first and own.id == kind.key .. "." .. key, "and a number of your own")
        end
    end
    for _, n in ipairs({ 70, 90, 120, 150, 180, 184.4, 210, 240 }) do t:ok(C.Fits(C.Field("width"), n), "a width from before stays: " .. n) end
    for _, n in ipairs({ 12, 16, 20, 26, 32, 40 }) do t:ok(C.Fits(C.Field("high"), n), "a height from before stays: " .. n) end
    t:ok(not C.Set("target", "width", 5) and not C.Set("target", "width", 4000) and not C.Set("target", "width", "wide") and not C.Set("target", "high", 300), "none that isn't one")
    local own = { least = 30, most = 400 }
    t:eq(U.OwnNumber(own, "184"), 184, "a number")
    t:eq(U.OwnNumber(own, ""), nil, "nothing typed")
    local n, why = U.OwnNumber(own, "4000")
    t:ok(n == 400 and why == "400 is the most", "too large: " .. tostring(why))
    n, why = U.OwnNumber(own, "7")
    t:ok(n == 30 and why == "30 is the least", "too small: " .. tostring(why))
end)

ns:Register("test", "click: a size of your own: clicked, typed, put back, out of bounds, and one from before (26.53.317)", function(t)
    ns.db.screen.unitFrameLook = { target = { width = 184.4 } }
    C.Forget()
    open(t, "target", function(L)
        local words, lit = offered(L, "width")
        t:ok(words == "90 120 139 180 Own" and lit == "Own", "one saved before is Own: " .. words .. ", lit " .. lit)
        local box = L:Box("width")
        t:ok(box:IsShown() and box:GetText() == "184", "with its number: " .. tostring(box:GetText()))
        t:ok(not L:Box("high"):IsShown(), "the height is one of the four: no box")
        t:ok(PG.page.size:GetText():find("^Whole frame %d+ x %d+, bars 184 wide, health 26 high$"), "over the sample what the number is: " .. PG.page.size:GetText())
        typed(t, box, "184")
        t:eq(C.Get("target", "width"), 184.4, "left as it was: nobody's frame changes size")
        typed(t, box, "205")
        t:ok(C.Get("target", "width") == 205 and box:GetText() == "205", "typed: that")
        typed(t, box, "99", "escape")
        t:ok(C.Get("target", "width") == 205 and box:GetText() == "205", "Escape: what was there")
        typed(t, box, "")
        t:ok(C.Get("target", "width") == 205 and box:GetText() == "205", "nothing typed: the same")
        typed(t, box, "999")
        t:ok(C.Get("target", "width") == 400 and box:GetText() == "400" and L.said["target.width"] == "400 is the most", "too wide: put right, and said")
        local said
        for i = 1, L.labels.n do if L.labels[i]:GetText() == "400 is the most" then said = L.labels[i]:IsShown() end end
        t:ok(said, "in sight beside the box")
    end)
end)

ns:Register("test", "click: a size of your own: another one clicked, Own clicked, and another frame's page (26.53.317)", function(t)
    ns.db.screen.unitFrameLook = { target = { width = 205 } }
    C.Forget()
    open(t, "target", function(L)
        local box = L:Box("width")
        L.said["target.width"] = "400 is the most"
        click(t, L, "width", 120)
        local words, lit = offered(L, "width")
        t:ok(C.Get("target", "width") == 120 and lit == "120" and not box:IsShown() and not next(L.said), "one of the four: that, and no box: " .. words)
        click(t, L, "width", U.OWN)
        lit = select(2, offered(L, "width"))
        t:ok(lit == "Own" and box:IsShown() and box:GetText() == "120" and C.Get("target", "width") == 120, "Own clicked: the box, with the number there is")
        typed(t, box, "120")
        lit = select(2, offered(L, "width"))
        t:ok(lit == "120" and not box:IsShown(), "left with one of the four in it: that one is lit")
        -- The tab of another frame: the box is for that one's.
        click(t, L, "width", U.OWN)
        if box:HasFocus() then box:SetText("133") else typed(t, box, "133") end          -- (half typed: kept, for the one it was typed for)
        PG.Pick("focus")
        t:ok(box.def.own.id == "focus.width" and C.Get("target", "width") == 133 and C.Get("focus", "width") == C.First("focus", "width"), "another frame's page: its own number")
    end)
end)

ns:Register("test", "click: In a row: what fits, all, a number (26.53.317)", function(t)
    open(t, "target", function(L)
        local function sample() return PG.page.samples.target.areas[1] end
        local words, lit = offered(L, "debuffRow")
        t:ok(words == "What fits All Own" and lit == "What fits", "as it comes: what fits: " .. words .. ", lit " .. lit)
        t:eq(sample().plan.line, 6, "so many over the frame")
        click(t, L, "debuffRow", "all")
        t:ok(sample().plan.line == 8 and sample().plan.past > 0, "All: one row, past the frame's end")
        click(t, L, "debuffRow", U.OWN)
        local box = L:Box("debuffRow")
        t:ok(box:IsShown() and box:GetText() == "8", "Own begins with as many as there may be")
        typed(t, box, "3")
        t:ok(C.Get("target", "debuffRow") == 3 and sample().plan.line == 3 and sample().plan.deep == 3 * (30 + AR.GAP) - AR.GAP, "three in a row: three rows")
        typed(t, box, "99")
        t:eq(C.Get("target", "debuffRow"), 16, "no more than there can be")
    end)
end)

ns:Register("test", "click: How high, beside the frame; no such question on it, nor for a raid's (26.53.317)", function(t)
    open(t, "target", function(L)
        t:eq(C.Say("target", C.Field("debuffRow")), "In a row", "over the frame")
        click(t, L, "debuffs", "right")
        t:eq(C.Say("target", C.Field("debuffRow")), "How high", "beside it")
        click(t, L, "debuffs", "on")
        t:eq(L:Find("debuffRow", "fit"), nil, "on the frame: no question")
        PG.Pick("raid")
        t:eq(L:Find("debuffRow", "fit") or L:Find("buffRow", "fit"), nil, "nor for a raid's")
    end)
end)

ns:Register("test", "frames rows: each kind of row at each side of the frame (26.53.317)", function(t)
    local function plan(where, row, free, count, size) return AR.Plan({ where = where, size = size or 22, count = count or 8, row = row, free = free }, 100, 46, 0, 12) end
    local step = 22 + AR.GAP
    for _, where in ipairs({ "top", "bottom" }) do
        t:eq(plan(where, "fit").line, 4, where .. ": what fits")
        local P = plan(where, "all")
        t:ok(P.line == 8 and P.deep == 22 and P.right and P.x == 0 and P.past == 8 * step - AR.GAP - 100, where .. ": all in one row, to the right")
        t:ok(P.y == (where == "top" and AR.GAP or -(AR.GAP + 12)) and P.down == (where == "bottom"), where .. ": clear of the cast bar, as ever")
        P = plan(where, 3)
        t:ok(P.line == 3 and P.deep == 3 * step - AR.GAP, where .. ": three in a row, further rows further out")
        -- The screen ends at the right: from the frame's right end to the left.
        P = plan(where, "all", { l = -500, r = 110, b = -500, t = 500 })
        t:ok(P.line == 8 and not P.right and P.point == (where == "top" and "BOTTOMRIGHT" or "TOPRIGHT") and P.rel == (where == "top" and "TOPRIGHT" or "BOTTOMRIGHT") and P.flow == P.point, where .. ": the other way")
        -- At both ends: as many as the roomier one takes.
        P = plan(where, "all", { l = -50, r = 110, b = -500, t = 500 })
        t:ok(not P.right and P.line == 6 and P.past <= 50 and P.deep == 2 * step - AR.GAP, where .. ": no room for all: six, and a second row: " .. P.line)
        -- One locked to it stands there, in that row's way; or beside the frame only, out of it.
        local y = where == "top" and 50 or -40
        P = plan(where, "all", { l = -30, r = 900, b = -500, t = 500, { l = 130, r = 200, b = y, t = y + 20 } })
        t:ok(P.line == 5 and P.past <= 30 - ns.guides.TOUCH, where .. ": keeps off a frame locked there: " .. P.line)
        P = plan(where, "all", { l = -30, r = 900, b = -500, t = 500, { l = 104, r = 200, b = 10, t = 36 } })
        t:eq(P.line, 8, where .. ": one beside the frame isn't in the way")
    end
    for _, where in ipairs({ "left", "right" }) do
        t:ok(plan(where, "fit").line == 4, where .. ": two high fit")
        local P = plan(where, "all")
        t:ok(P.line == 1 and P.deep == 22 and P.down and P.past == 8 * step - AR.GAP - 46, where .. ": all under each other")
        t:eq(plan(where, 4).line, 2, where .. ": four high")
        t:eq(plan(where, 1).line, 8, where .. ": one high")
        P = plan(where, "all", { l = -500, r = 500, b = -20, t = 500 })
        t:ok(P.line == 1 and not P.down and P.point == (where == "right" and "BOTTOMLEFT" or "BOTTOMRIGHT"), where .. ": the screen ends below: upward")
        local r = AR.Rect(P, 100, 46)
        t:ok(r.b == 0 and r.t == 8 * step - AR.GAP and (where == "right" and r.l == 100 + AR.BESIDE or r.r == -AR.BESIDE), where .. ": and that's the box it takes")
    end
    local P = plan("top", "all")
    local Q2 = AR.Plan({ where = "top", size = 22, count = 8, row = 2 }, 100, 46, 0, 0, P)
    t:eq(Q2.y, AR.GAP + P.deep + AR.GAP, "two at the same side: the second over the first")
    local l, r = AR.Room({ { on = true, plan = P } })
    t:ok(l == 0 and r == 0 and select(2, AR.Past({ { on = true, plan = P } })) == P.past, "what's locked to the frame isn't pushed away by it")
end)

ns:Register("test", "frames rows: a row past the frame keeps on the screen and off what's locked to it, and waits for a fight's end (26.53.317)", function(t)
    local look = { target = { debuffs = "top", debuffRow = "all", debuffCount = 16, buffs = "off", picture = "none" } }
    ns.tests.FramesStanding({ target = true, targettarget = true }, look, { target = { point = { "CENTER", "CENTER", 0, 0 }, looked = true } }, { targettarget = { to = "target", side = "right", at = "c" } }, function(f)
        local wide = UIParent:GetWidth()
        local function at(x)
            ns.db.screen.unitFramePlaces.target = { point = { "CENTER", "CENTER", x, 0 }, looked = true }
            UF.Apply()
            return f.target.areas[1].plan
        end
        local function inside(said)
            local P, d = f.target.areas[1].plan, T.Box(T.pieces.target)
            local r = AR.Rect(P, f.target:GetWidth(), f.target:GetHeight())
            t:ok(d.l + r.l * d.s >= -0.1 and d.l + r.r * d.s <= wide + 0.1, said .. ": all of it on the screen")
        end
        local P = at(0)
        t:ok(P.line == 16 and P.right, "in the middle: one row, over the head of its target's frame: " .. P.line)
        P = at(wide / 2 - 220); inside("at the right edge")
        t:ok(P.line == 16 and not P.right, "near the right edge: to the left")
        P = at(-wide / 2 + 120); inside("at the left edge")
        t:ok(P.line == 16 and P.right, "near the left edge: to the right")
        -- Its target's frame is as high as that row now: nothing lies over it.
        C.Set("targettarget", "debuffs", "top")
        P = at(-wide / 2 + 120); inside("with a frame in the way")
        t:ok(P.line < 16, "with its debuffs in the way: fewer in a row: " .. P.line)
        local d, o = T.Box(T.pieces.target), T.Box(T.pieces.targettarget)
        t:ok(d.l + AR.Rect(P, f.target:GetWidth(), f.target:GetHeight()).r * d.s <= o.l + 0.1, "none over it")
        C.Set("targettarget", "debuffs", "off")
        t:eq(f.target.areas[1].plan.line, 16, "gone: one row again")
        with(UF, "Fight", function() return true end, function()
            local was, box = f.target.areas[1].plan.line, T.Box(T.pieces.target)
            box.r, box.l = wide, wide - (box.r - box.l)
            t:ok(not UF.Rows(f.target, box, {}) and f.target.areas[1].plan.line == was and T.pending, "in a fight: nothing moves, it waits")
        end)
        T.pending = false
        C.Set("target", "debuffRow", "fit")
        t:ok(f.target.free == nil and f.target.areas[1].plan.past == 0, "what fits: as ever")
    end)
end)

ns:Register("test", "frames rows: a row and a column higher than the frame don't lie over each other (26.53.317)", function(t)
    local areas = { { f = {}, harm = true, made = true, spec = {}, icons = {} }, { f = {}, harm = false, made = true, spec = {}, icons = {} } }
    local p = { kind = "target", GetScale = function() return 1 end }
    with(C, "Spec", function() return { debuffs = "right", debuffSize = 22, debuffCount = 8, debuffRow = "all", buffs = "bottom", buffSize = 22, buffCount = 8, buffRow = "all" } end, function()
        UF.DressAreas(areas, p, 100, 46)
    end)
    local D, B = areas[1].plan, areas[2].plan
    t:ok(D.line == 1 and D.past > 0, "the debuffs in one column past the frame's lower end")
    t:ok(B.line == 8 and not B.right, "so the buffs under it go the other way")
end)

ns:Register("test", "click: a frame's corner dragged in Flow Edit Mode: a size of your own, its upper left corner where it was (26.53.317)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local CO = ns.frameCorner
    ns.tests.FramesStanding({ target = true, focus = true }, {}, { target = { point = { "CENTER", "CENTER", 0, 0 }, looked = true }, focus = { point = { "CENTER", "CENTER", 200, -200 }, looked = true } }, nil, function(f)
        local done = 0
        local o = CO.Handle("target", f.target)
        local over = o.done
        o.done = function() done = done + 1; over() end
        local h = ns:MoveHandle(f.target, { name = "test", title = "test", light = true, editAlso = function() return true end, tie = UF.Tie("target"), corner = o,
            about = function() return CO.Say(f.target.draw.lay, C.Spec("target")) end, save = function() return {} end })
        local x, y
        local ok, err = pcall(with, ns, "CursorAt", function() return x, y end, function()
            h:Refresh()
            t:ok(h.grip and h.grip:IsShown(), "the corner is there")
            local e = f.target:GetEffectiveScale()
            local l, top = f.target:GetLeft(), f.target:GetTop()
            local function to(w, high) x, y = (l + w) * e, (top - high) * e; for _ = 1, 4 do h:SizeNow() end end
            x, y = f.target:GetRight() * e, f.target:GetBottom() * e
            t:runs("pressed", h.grip:GetScript("OnMouseDown"), h.grip, "LeftButton")
            h:SizeNow()
            t:ok(h.sizing and C.Get("target", "width") == 139 and C.Get("target", "high") == 26, "a click alone changes nothing: " .. C.Get("target", "width") .. " " .. C.Get("target", "high"))
            to(300, 90)
            local L = f.target.draw.lay
            t:near(f.target:GetWidth(), 300, 0.6, "dragged: as wide as the mouse says, picture and all")
            t:near(f.target:GetHeight(), 90, 1.5, "and as high")
            t:near(C.Get("target", "width"), 300 - L.taken, 0.6, "the bars have what the picture leaves")
            t:ok(h.says and h.says:find("^%d+ wide, %d+ high"), "the handle says the numbers: " .. tostring(h.says))
            t:ok(math.abs(f.target:GetLeft() - l) < 0.2 and math.abs(f.target:GetTop() - top) < 0.2, "its upper left corner stands still")
            to(5000, 5000)
            t:ok(C.Get("target", "width") == 400 and C.Get("target", "high") == 60, "no larger than it may be")
            to(1, 1)
            t:ok(C.Get("target", "width") == 30 and C.Get("target", "high") == 10, "nor smaller")
            -- To the edge of another frame, a little off: it ends there.
            local edge = f.focus:GetRight() * f.focus:GetEffectiveScale() / e - l
            to(edge + 3, 70)
            t:near(f.target:GetRight() * e, f.focus:GetRight() * f.focus:GetEffectiveScale(), 0.3, "in line with your focus")
            t:ok(h.says:find("in line with your focus", 1, true), "and it says so: " .. h.says)
            t:eq(done, 0, "the page waits for the end")
            t:runs("let go", h.grip:GetScript("OnMouseUp"), h.grip, "LeftButton")
            t:ok(done == 1 and not h.sizing and h.says == nil, "let go: done")
            local at = ns.db.screen.unitFramePlaces.target
            t:ok(at.point and at.point[5], "its place is kept")
            t:ok(math.abs(f.target:GetLeft() - l) < 0.2 and math.abs(f.target:GetTop() - top) < 0.2, "and it stands there")
            C.Set("target", "look", "slim"); h:Refresh()
            t:ok(not h.grip:IsShown() and not h:BeginSize(), "a slim one has no corner")
        end)
        ns.DropMoveHandle(h)
        if not ok then error(err, 0) end
    end)
end)

ns:Register("test", "click: Flow Cast Bar's size has the same box, and its menu says the number (26.53.317)", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local FC, P, back = ns.castBar, ns.editPanes, ns.tests.HudWas()
    local function own(choice) for _, it in ipairs(FC.MenuRows()) do if it.choice == choice and it.menuOnly then return it end end end
    local ok, err = pcall(with, FC, "Stock", function() end, function()
        FC.Set("width", 360); FC.Set("high", 32)
        P.Show("castbar")
        local L = P.pages.castbar.lines
        local words, lit = offered(L, "Width")
        t:ok(words == "160 200 240 300 Own" and lit == "Own" and L:Box("Width"):GetText() == "360", "one from before is Own: " .. words .. ", lit " .. lit)
        t:ok(own("Width").text == "Own: 360" and own("Width").checked and own("Height").text == "Own: 32", "the menu says it too")
        typed(t, L:Box("Width"), "275")
        t:eq(FC.Size(), 275, "typed")
        typed(t, L:Box("Width"), "5")
        t:eq(FC.Size(), FC.BOUNDS.width[1], "no less than it can be")
        click(t, L, "Height", 20)
        t:ok(select(2, FC.Size()) == 20 and not L:Box("Height"):IsShown(), "one of the four")
        t:ok(own("Height").text == "Own..." and not own("Height").checked, "and the menu's row is the way to the box")
    end)
    back()
    if not ok then error(err, 0) end
end)
