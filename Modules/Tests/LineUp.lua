-- Self-tests for 26.52.111: every Flow piece with a move handle is one to line up with, by the box you see of it and
-- whatever its size; where Flow Buffs' icons stand in their room, and Flow Cooldowns centered. What's changed is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "move: edge with the same edge, middle with middle, and a small gap where two pieces meet", function(t)
    local G = ns.guides
    local screen = { w = 3000, h = 3000 }
    local bar = { l = 1100, r = 1320, b = 1100, t = 1160, gap = 4 }
    local function snap(l, b, w, h, more)
        local r = { l = l, r = l + w, b = b, t = b + h }
        for k, v in pairs(more or {}) do r[k] = v end
        return G.Snap(r, screen, { bar })
    end
    -- Under it: 3 short of its left edge, its top 1 too low.
    local s = snap(1097, 1059, 36, 36)
    t:ok(s.dx == 3 and s.x == 1100 and s.xSrc == bar, "under the bar: left edges in line")
    t:ok(s.dy == 1 and s.y == 1096 and s.ySrc == bar, "and its top 4 under the bar's bottom: " .. tostring(s.y))
    s = snap(1190, 1166, 36, 36)
    t:ok(s.dx == 2 and s.dy == -2, "on top of it: middles in line, 4 over it")
    s = snap(1326, 1101, 36, 36)
    t:ok(s.dx == -2 and s.x == 1324 and s.dy == -1, "beside it: 4 away, bottoms in line")
    s = snap(1058, 1121, 36, 36)
    t:ok(s.dx == 2 and s.x == 1096 and s.dy == 3, "at its other side the same, tops in line")
    -- Not near it the other way: edge on edge, with no gap (they'd never touch).
    s = snap(1323, 2000, 36, 36)
    t:ok(s.dx == -3 and s.x == 1320, "far over it: its left edge on the bar's right edge exactly")
    -- An edge doesn't go on the other's middle.
    s = snap(1207, 2000, 100, 36)
    t:eq(s.x, nil, "an edge near the bar's middle: nothing")
    -- Room a box has inside its edge counts toward the gap.
    bar.pad = { b = 3 }
    s = snap(1100, 1060, 36, 36)
    t:ok(s.dy == 3 and s.y == 1099, "3 empty inside its bottom edge: 1 more is left")
    bar.pad = { b = 6 }
    s = snap(1100, 1060, 36, 36)
    t:ok(s.dy == 4 and s.y == 1100, "6 empty: right against it")
    bar.pad = nil
    s = snap(1100, 1166, 36, 36, { pad = { b = 6 } })
    t:eq(s.dy, -6, "the moving one's own empty room counts too")
    -- The nearest piece wins a tie.
    local far = { l = 1100, r = 1140, b = 2600, t = 2640, gap = 4 }
    t:ok(G.Apart(far, bar) == 1440 and G.Apart(bar, { l = 1200, r = 1210, b = 1000, t = 1120 }) == 0, "how far apart: up and down here; nothing when they overlap")
    s = G.Snap({ l = 1097, r = 1133, b = 1059, t = 1095 }, screen, { bar, far })
    t:ok(s.xSrc == bar, "two with the same left edge: the first in the list, and the list is by nearness")
end)

ns:Register("test", "move: what hangs from the piece you drag is no guide", function(t)
    local G = ns.guides
    local function frame(hung, parent) return { GetPoint = function() return "TOP", hung, "BOTTOM", 0, 0 end, GetParent = function() return parent end } end
    local screen = frame(nil, nil)
    local main = frame(screen, screen)
    local docked, free, child = frame(main, screen), frame(screen, screen), frame(nil, main)
    local moving = { [main] = true }
    t:ok(G.MovesWith(main, moving), "itself")
    t:ok(G.MovesWith(docked, moving) and G.MovesWith(frame(docked, screen), moving), "one hung from it, and one hung from that")
    t:ok(G.MovesWith(child, moving), "one that stands in it")
    t:ok(not G.MovesWith(free, moving) and not G.MovesWith(nil, moving), "one of its own: not")
    local a = frame(nil, screen)
    local b = frame(a, screen)
    a.GetPoint = function() return "TOP", b, "BOTTOM", 0, 0 end
    t:ok(not G.MovesWith(a, moving), "two that hang from each other: no end is no trouble")
end)

-- A piece of our own with a move handle. -> frame, handle
local function piece(w, h, scale, x, y)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(w, h)
    f:SetScale(scale)
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    f:Show()
    return f, ns:MoveHandle(f, { name = "a test piece", save = {}, edit = true })
end

ns:Register("test", "move: two pieces of different sizes settle exactly in line; what isn't on screen is no guide", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local G = ns.guides
    ns.db.settings = ns.db.settings or {}
    local wasOn = ns.db.settings.moveGuides
    ns.db.settings.moveGuides = true
    -- A bar at 130% whose box hangs under its frame, and a small one at 75% dropped just under that box.
    -- (Where the small one ends up, 15 each way round 5/12 of the screen, none of the screen's own lines is near, whatever its size: on one
    -- 1200 high its third is at 400, nearer to the small one than the bar was, and it settled on that.)
    local ex, ey = UIParent:GetWidth() * 5 / 12, UIParent:GetHeight() * 5 / 12
    local bar, h1 = piece(100, 20, 1.3, ex + 50, ey + 65 + G.TOUCH + 15)
    bar.FlowBox = CreateFrame("Frame", nil, bar)
    bar.FlowBox:SetSize(80, 60)
    bar.FlowBox:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    local box = G.RectOf(bar.FlowBox)
    local small, h2 = piece(40, 40, 0.75, (box and box.l or 0) + 15 + 3, (box and box.b or 0) - 15 - 9)
    local ok, err = pcall(function()
        if not (box and G.RectOf(small)) then t:ok(true, "(places can't be read here)") return end
        t:near(box.r - box.l, 104, 0.01, "the bar's box in the screen's own units")
        local list = G.Others(small, G.RectOf(small))
        local found, itself
        for _, r in ipairs(list) do
            if math.abs(r.l - box.l) < 0.01 and math.abs(r.b - box.b) < 0.01 then found = r end
            if math.abs(r.l - G.RectOf(small).l) < 0.01 and math.abs(r.b - G.RectOf(small).b) < 0.01 then itself = r end
        end
        t:ok(found and found.gap == G.TOUCH, "the bar is one to line up with, by its box, for having a handle")
        t:ok(not itself, "the one you drag is not")
        for _, f in ipairs(G.SCREEN_X) do
            t:ok(math.abs(UIParent:GetWidth() * f[1] - ex) > 15 + G.SNAP + 9 and math.abs(UIParent:GetHeight() * f[1] - ey) > 15 + G.SNAP + 9, "no line of the screen's near: " .. f[2])
        end
        -- (Only those two here: your own bars stand wherever you put them.)
        with(ns, "MovePieces", function(out) out[#out + 1] = bar; out[#out + 1] = small return out end, function()
            G.Start(small)
            G.Drop(small)
        end)
        local r = G.RectOf(small)
        t:near(r.l, box.l, 0.05, "let go: left edges in line")
        t:near(r.t, box.b - G.TOUCH, 0.05, "and the small gap under it")
        bar:Hide()
        local still
        for _, o in ipairs(G.Others(small, r)) do if math.abs(o.l - box.l) < 0.01 and math.abs(o.b - box.b) < 0.01 then still = true end end
        t:ok(not still, "hidden: no guide")
    end)
    ns.db.settings.moveGuides = wasOn
    for _, h in ipairs({ h1, h2 }) do ns.DropMoveHandle(h) end
    bar:Hide(); small:Hide()
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)

ns:Register("test", "move: Flow Buffs, Flow Cooldowns and your buttons are among the pieces to line up with", function(t)
    local all = {}
    for _, f in ipairs(ns.MovePieces()) do all[f] = true end
    t:ok(all[ns.cooldowns.frame], "Flow Cooldowns")
    t:ok(all[_G.FlowCastButton] and all[_G.FlowBuffButton], "the target and self buttons")
    if _G.FlowBuffStrip then t:ok(all[_G.FlowBuffStrip], "Flow Buffs") end
    local moving = ns.guides.Moving(_G.FlowCastButton)
    t:ok(moving[_G.FlowCastButton], "a drag moves the button itself")
    local BB = ns.buffButton
    t:eq(moving[_G.FlowBuffButton] == true, BB.Docked() and true or false, "and the self button only when it's docked to it")
end)

ns:Register("test", "your buffs: a line that isn't full stands left, center or right, whichever way the bar grows", function(t)
    local B = ns.buffStrip
    t:ok(ns.AlignShift("left", 10) == 0 and ns.AlignShift("center", 10) == 5 and ns.AlignShift("right", 10) == 10, "across")
    t:ok(ns.AlignShift("bottom", 10) == 0 and ns.AlignShift("middle", 10) == 5 and ns.AlignShift("top", 10) == 10, "up and down")
    t:ok(ns.AlignShift("right", -3) == 0 and ns.AlignShift(nil, 10) == 0, "no room, or nothing said: from the edge")
    t:ok(B.AcrossOf("auto", "up") == "left" and B.AcrossOf("auto", "left") == "right" and B.AcrossOf("center", "left") == "center",
        "nothing picked: from the side it fills from")
    local step = 20 + B.ICON_GAP
    local line = 4 * step - B.ICON_GAP
    for _, dir in ipairs(ns.GROWS) do
        local o = { style = "icons", dir = dir, perRow = 4, size = 20, width = 220 }
        for _, a in ipairs({ "left", "center", "right" }) do
            o.across = a
            local lay = B.Layout(6, o)
            -- (Each cell's left edge from the bar's.)
            local function left(i) return dir == "left" and line + lay.at[i][1] - 20 or lay.at[i][1] end
            local lo, hi = math.min(left(5), left(6)), math.max(left(5), left(6)) + 20
            local free = line - (2 * step - B.ICON_GAP)
            t:near(lo, ns.AlignShift(a, free), 0.001, "growing " .. dir .. ", " .. a .. ": the short line starts there")
            t:near(hi - lo, 2 * step - B.ICON_GAP, 0.001, "its icons still side by side")
            t:ok(math.min(left(1), left(4)) == 0, "a full line stays where it is")
            t:eq(left(5) < left(6), dir ~= "left", "and Grow still says which comes first")
        end
    end
    -- The collapsed icons go by the whole bar's width.
    local a = B.Arrange(1, 0, 3, { style = "list", dir = "down", perRow = 8, size = 20, width = 220, across = "center" })
    t:near(a.always.at[1][1], (220 - (3 * step - B.ICON_GAP)) / 2, 0.001, "three collapsed icons in the middle of a 220 wide list")
    t:eq(a.buffs.at[1][1], 0, "the rows are as wide as the bar: they don't move")
end)

ns:Register("test", "your buffs: the collapsed icons in the middle of their room, or at its top or bottom; the rows never move", function(t)
    local B = ns.buffStrip
    for _, dir in ipairs({ "up", "down", "right", "left" }) do
        for _, style in ipairs({ "list", "icons" }) do
            local o = { style = style, dir = dir, perRow = 1, size = 20, width = 220 }
            local rows = B.Arrange(2, 0, 3, o)
            for _, u in ipairs({ "top", "middle", "bottom" }) do
                o.updown = u
                local a, what = B.Arrange(2, 0, 3, o), style .. " growing " .. dir .. ", " .. u .. ": "
                t:ok(a.buffs.at[1][2] == rows.buffs.at[1][2] and a.buffs.at[2][2] == rows.buffs.at[2][2] and a.used == rows.used, what .. "the rows and the room taken stay")
                local box = B.Box(a, o)
                -- What's drawn over the icons, and the bar's end under them, on the same scale (up is more).
                local over, icons, last
                if dir == "up" then
                    over, icons, last = a.buffs.from + B.Blank(style), a.always.from, box.lo
                else
                    over, icons, last = -(a.buffs.from + a.buffs.h - B.Blank(style)), -(a.always.from + a.always.h), -box.hi
                end
                local above, under = over - (icons + a.always.h), icons - last
                t:near(under, box.under, 0.001, what .. "the box knows the room under them")
                if u == "middle" then t:near(above, under, 0.001, what .. "as much above as under")
                elseif u == "top" then t:near(above, math.min(B.TIGHT, above + under), 0.001, what .. "close under the rows")
                else t:near(under, 0, 0.001, what .. "at the very end") end
            end
        end
    end
end)

ns:Register("test", "your buffs: the box is over what shows and nothing more", function(t)
    local B = ns.buffStrip
    local o = { style = "list", dir = "down", perRow = 8, size = 20, width = 220, updown = "middle" }
    local row = 20 + B.BAR
    local b = B.Box(B.Arrange(3, 0, 0, o), o)
    t:ok(b.l == 0 and b.r == 220 and b.lo == 0 and b.hi == 3 * row - B.Blank("list") and b.under == 0, "three rows: to the last one's bar, not the empty room under it")
    b = B.Box(B.Arrange(3, 0, 0, o), o, true)
    t:eq(b.hi, 3 * row + B.MORE_H, "with \"+2 more\": that line too")
    b = B.Box(B.Arrange(1, 1, 0, o), o)
    t:eq(b.hi, 2 * row + B.APART - B.Blank("list"), "debuffs apart: down to them")
    b = B.Box(B.Arrange(0, 0, 2, o), o)
    t:ok(b.l == 0 and b.r == 43 and b.lo == 0 and b.hi == 20 and b.under == 0, "only collapsed icons, growing down: just them")
    o.dir = "up"
    b = B.Box(B.Arrange(3, 0, 0, o), o)
    t:ok(b.lo == B.Blank("list") and b.hi == 3 * row, "growing up: from the first one's bar")
    local a = B.Arrange(0, 0, 2, o)
    b = B.Box(a, o)
    t:ok(b.lo == 0 and b.hi == a.always.from + 20 and b.under == a.under and a.always.from == B.Arrange(1, 0, 2, o).always.from,
        "only collapsed icons, growing up: they stand where they do with a row over them")
    o.across = "right"
    b = B.Box(B.Arrange(0, 0, 2, o), o)
    t:ok(b.l == 220 - 43 and b.r == 220, "at the right: over there")
    b = B.Box(B.Arrange(3, 0, 0, { style = "icons", dir = "left", perRow = 8, size = 20, width = 220 }), { style = "icons", dir = "left" })
    t:ok(b.r == 8 * 23 - 3 and b.r - b.l == 3 * 23 - 3, "three icons growing left: at the bar's right end")
    t:eq(B.Box(B.Arrange(0, 0, 0, o), o), nil, "nothing shown: none")
end)

ns:Register("test", "click: \"Icons across\" and \"Icons up and down\" in Flow Buffs' menu move its icons at once, not the bar", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local S = ns.db.screen
    local wasOn, wasLook, wasWeapon, wasPlace = S.buffStrip, S.buffStripLook, S.buffStripWeapon, S.buffStripPlace
    S.buffStripLook, S.buffStripWeapon = { collapse = true }, nil
    S.buffStripPlace = { grow = "up", point = { "CENTER", "BOTTOMLEFT", 400, 320 } }
    local now = GetTime()
    local function fake()
        return { { name = "Test form", at = math.huge, always = true, icon = 1 }, { name = "Test mark", at = now + 600 } }
    end
    local ok, err = pcall(function()
        with(ns.api, "Buffs", fake, function()
            B.Set(true)
            local strip, form = _G.FlowBuffStrip, nil
            B.Place()
            for i = 1, 4 do local f = B.Face(i); if f and f:IsShown() and f.row and f.row.name == "Test form" then form = f end end
            t:ok(form ~= nil, "the form is an icon")
            local slack = B.Blank("list") + B.ALWAYS_GAP
            local function at() local _, _, _, x, y = form:GetPoint(1) return x, y end
            local x, y = at()
            t:near(x, 0, 0.01, "as it comes: at the left"); t:near(y, slack / 2, 0.01, "in the middle of its room")
            local cx, cy = strip:GetCenter()
            local b1 = B.Face(1)
            t:runs("the right-click opens the menu", function() b1:GetScript("OnMouseUp")(b1, "RightButton") end)
            local items, C = ns.menu.items or {}, B.CHOICES
            local function pick(choice, text)
                for _, it in ipairs(items) do
                    if it.choice == choice and it.text == text then t:runs(choice .. ": " .. text, it.func, it); it.refresh(it) return it.checked end
                end
                return nil
            end
            local free = B.WIDTH - B.ROW
            for _, w in ipairs({ { "Center", free / 2 }, { "Right", free }, { "Left", 0 } }) do
                t:ok(pick(C.across, w[1]), w[1] .. " is the one chosen")
                x = at()
                t:near(x, w[2], 0.01, "Icons across, " .. w[1])
            end
            for _, w in ipairs({ { "Top", slack - B.TIGHT }, { "Bottom", 0 }, { "Middle", slack / 2 } }) do
                t:ok(pick(C.updown, w[1]), w[1] .. " is the one chosen")
                y = select(2, at())
                t:near(y, w[2], 0.01, "Icons up and down, " .. w[1])
            end
            ns.menu:Close()
            t:near(strip.FlowBox:GetHeight(), B.ROW + B.ALWAYS_GAP + B.ROW + B.BAR, 0.01, "its box is over the icons and the row")
            t:near(strip.FlowPad.b, slack / 2, 0.01, "and knows the room under the icons")
            local cx2, cy2 = strip:GetCenter()
            t:ok(cx == cx2 and cy == cy2, "the bar's own place never moved")
        end)
    end)
    -- The same rows in Flow Edit Mode's options.
    local shown = {}
    for _, it in ipairs(ns:Get("editPane", "buffs").rows()) do if it.choice then shown[it.choice] = (shown[it.choice] or 0) + 1 end end
    t:ok(shown[B.CHOICES.across] == 3 and shown[B.CHOICES.updown] == 3, "both stand in Flow Edit Mode's Flow Buffs too")
    S.buffStripLook, S.buffStripWeapon, S.buffStripPlace, S.buffStrip = wasLook, wasWeapon, wasPlace, wasOn
    if B.Built() then pcall(B.Place) end
    if wasOn == true then pcall(B.Start) else pcall(B.Stop) end
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)

ns:Register("test", "cooldowns: centered, the row's middle stays on its place however many stand", function(t)
    local CD = ns.cooldowns
    local step = CD.SIZE + CD.GAP
    local x, y = CD.FirstAt("right", 3, false)
    t:ok(x == 0 and y == 0, "from the first: it sits on the place")
    for dir, want in pairs({ right = { -1, 0 }, left = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }) do
        for n = 1, 4 do
            x, y = CD.FirstAt(dir, n, true)
            t:near(x, want[1] * (n - 1) * step / 2, 0.001, n .. " growing " .. dir .. ": half the rest back")
            t:near(y, want[2] * (n - 1) * step / 2, 0.001, n .. " growing " .. dir .. ": and up or down")
        end
    end
end)

ns:Register("test", "click: \"Line up\" in Flow Cooldowns' menu centers the row, and back", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight)") return end
    local CD = ns.cooldowns
    local faces, had, copy = CD._Faces(), ns.db.cooldowns, {}
    for k, v in pairs(had or {}) do copy[k] = v end
    copy.line, copy.grow = nil, "right"
    ns.db.cooldowns = copy
    local wasStanding = CD.standing
    local ok, err = pcall(function()
        CD.standing = 3
        CD.Layout()
        local function pick(text)
            for _, it in ipairs(CD.MenuRows()) do
                if it.choice == CD.CHOICES.line and it.text == text then t:runs(text, it.func, it); it.refresh(it) return it.checked end
            end
            return nil
        end
        local function first() local _, _, _, x = faces[1]:GetPoint(1) return x end
        t:near(first(), 0, 0.01, "as it comes: the first face on the row's place")
        t:ok(pick("Centered") and copy.line == "center", "Centered: chosen and saved")
        t:near(first(), -(CD.SIZE + CD.GAP), 0.01, "three stand: the first is one back")
        local f, b = CD.frame:GetCenter(), CD.box:GetCenter()
        if f and b then t:near(b, f, 0.01, "the box's middle on the row's place") end
        CD.FitBox(1)
        t:near(first(), 0, 0.01, "one stands: it's in the middle itself")
        CD.FitBox(3)
        t:ok(pick("From the first") and copy.line == nil, "and back")
        t:near(first(), 0, 0.01, "the first face on the place again")
    end)
    CD.standing = wasStanding
    ns.db.cooldowns = had
    pcall(CD.Layout)
    pcall(CD.Refresh)
    t:ok(ok, "no error" .. (ok and "" or ": " .. tostring(err)))
end)
