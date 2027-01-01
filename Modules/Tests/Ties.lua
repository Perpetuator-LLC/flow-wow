-- Self-tests for pieces that are locked together (26.53.211): Modules/Ties.lua, and what MoveHandle.lua, MoveGuides.lua and UnitFrames.lua
-- do for it. Same harness as Modules/Tests.lua. Pieces of the tests' own, or Flow's unit frames in Tests/FramesBack.lua's world: a test starts
-- with no piece joined (testAside), so yours never move.

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local T, G, UF, C, B, CD = ns.ties, ns.guides, ns.unitFrames, ns.frameChoices, ns.buffStrip, ns.cooldowns

local function box(l, r, b, t, rl, rr, rb, rt)
    return { l = l, r = r, b = b, t = t, rl = rl or 0, rr = rr or 0, rb = rb or 0, rt = rt or 0, x = (l + r) / 2, y = (b + t) / 2 }
end

ns:Register("test", "ties: where a piece hangs, each side, by the room both take at their fullest (26.53.211)", function(t)
    local P = box(100, 300, 500, 540, 0, 30, 20, 60)
    local function at(tie, ...)
        local d = box(0, 100, 0, 20, ...)
        return T.Shift(d, T.Hang(P, d, tie))
    end
    local d = at({ side = "bottom", at = "l" })
    t:ok(d.l == 100 and d.t == 500 - 20 - G.TOUCH, "under it: clear of what it may show there")
    d = at({ side = "bottom", at = "r" }, 0, 0, 0, 15)
    t:ok(d.r == 300 and d.t == 500 - 20 - G.TOUCH - 15, "and of what the piece itself may show above it")
    d = at({ side = "top", at = "c" }, 0, 0, 7)
    t:ok(d.x == 200 and d.b == 540 + 60 + G.TOUCH + 7, "over it, middle on middle")
    d = at({ side = "right", at = "t" })
    t:ok(d.l == 300 + 30 + G.TOUCH and d.t == 540, "right of it, tops level")
    d = at({ side = "left", at = "b", off = 5 }, 0, 9)
    t:ok(d.r == 100 - G.TOUCH - 9 and d.b == 505, "left of it, 5 over level, as you left it")
    t:eq((T.Align(P, box(100, 200, 0, 20), "bottom")), "l", "level at the left")
    local a, off = T.Align(P, box(203, 303, 0, 20), "bottom")
    t:ok(a == "r" and off == 3, "nearest the right, 3 past it")
    t:eq((T.Align(P, box(0, 50, 510, 530), "left")), "c", "beside it: middles level")
    local dx, dy = T.Into({ box(-20, 50, 10, 40), box(-20, 50, -35, 5) }, 1000, 800)
    t:ok(dx == 20 and dy == 35, "onto the screen, all of them")
    dx, dy = T.Into({ box(10, 50, 10, 40) }, 1000, 800)
    t:ok(dx == 0 and dy == 0, "there already: nothing")
end)

-- Pieces of our own. -> piece(key, w, h, x, y, opts) -> frame, handle; away()
local function bench()
    local made = {}
    local function piece(key, w, h, x, y, opts)
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(w, h)
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        f:Show()
        local save, tie = {}, { key = key, name = "the " .. key, placed = function() return true end }
        for k, v in pairs(opts or {}) do tie[k] = v end
        local hd = ns:MoveHandle(f, { name = "a test piece", save = save, edit = true, tie = tie })
        hd.saved = save
        made[#made + 1] = hd
        return f, hd
    end
    return piece, function() for _, hd in ipairs(made) do ns.DropMoveHandle(hd); hd.target:Hide() end end
end
-- fn(piece) in Flow Edit Mode as the handles see it, the lines on.
local function editing(fn)
    if InCombatLockdown() then return false end
    local piece, away = bench()
    ns.db.settings, ns.db.screen = ns.db.settings or {}, ns.db.screen or {}
    local was = ns.db.settings.moveGuides
    ns.db.settings.moveGuides = true
    local ok, err = pcall(with, ns, "ButtonsEditing", function() return true end, function()
        with(ns, "MovePieces", function(out)     -- (only the tests' pieces are lined up with)
            for _, h in pairs(T.pieces) do out[#out + 1] = h.target end
            return out
        end, function() fn(piece) end)
    end)
    away()
    ns.db.settings.moveGuides = was
    if not ok then error(err, 0) end
    return true
end
-- What a hand does: takes it, has it there (its middle), lets go.
-- (over: where the mouse goes on the way, { x, y } each. The mouse is a stand-in all through: yours may be on anything.)
local function drag(hd, x, y, over)
    local cx, cy, says
    with(G, "Cursor", function() return cx, cy end, function()
        cx, cy = hd.target:GetCenter()
        hd:BeginDrag()
        for _, p in ipairs({ unpack(over or {}) }) do
            cx, cy = p[1], p[2]
            hd.target:ClearAllPoints()
            hd.target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
            G.Draw(G.Now(hd.target))
        end
        cx, cy = x, y
        hd.target:ClearAllPoints()
        hd.target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        if T.driver then T.Follow(hd) end
        G.Draw(G.Now(hd.target))
        says = hd.says
        hd:Finish()
    end)
    return says
end

-- Flow's unit frames in their world, each with a tie as its handle would have it. fn(w, boxes of them by key)
local function frames(fn, show)
    world(function(w)
        w.edit = false
        ns.db.screen.unitFrameShow = show
        ns.db.screen.buffStripLook = { debuffs = "off" }
        with(UF, "Handle", function(unit, f) if f then T.pieces[unit] = { target = f, opts = { tie = UF.Tie(unit) } } end end, function()
            UF.Apply()
            fn(w)
        end)
    end)
end

-- A frame's box and middle in the screen's own units.
local function at(f) return T.Box({ target = f, opts = { tie = { room = UF.Room } } }) end

ns:Register("test", "click: a piece let go under another locks to it, moves with it, and is free when you drag it away (26.53.211)", function(t)
    editing(function(piece)
        local a, ha = piece("first", 200, 40, 500, 500)
        local b, hb = piece("second", 200, 40, 500, 300)
        local c, hc = piece("third", 100, 40, 800, 300)
        t:eq(drag(hb, 503, 459), "Locks to the first", "said before you let go")
        t:eq(hb.says, nil, "and not after")
        t:near(a:GetBottom() - b:GetTop(), G.TOUCH, 0.1, "under it")
        t:near(b:GetLeft(), a:GetLeft(), 0.1, "its left edge level")
        t:ok(T.Of("second") and T.Of("second").to == "first", "locked")
        drag(hc, 452, 412)
        t:eq(T.Of("third") and T.Of("third").to, "second", "one more under that one")
        drag(ha, 700, 600)
        t:near(b:GetLeft(), 600, 0.5, "the first is moved: the second goes along")
        t:near(a:GetBottom() - b:GetTop(), G.TOUCH, 0.1, "right under it")
        t:near(b:GetBottom() - c:GetTop(), G.TOUCH, 0.1, "and the third under that")
        local tip = table.concat(T.Tip(hb), " ")
        t:ok(tip:find("Locked under the first: drag it away to free it.", 1, true) and tip:find("One more moves with it", 1, true), "the tip: " .. tip)
        t:ok(G.Moving(a)[c], "what hangs from it is no guide for it")
        local x = b:GetCenter()
        hb:BeginDrag(); hb:Finish()
        t:ok(T.Of("second") and math.abs(b:GetCenter() - x) < 0.1, "a click on it: nothing moved, still locked")
        t:eq(drag(hb, 300, 300), T.FREE, "dragged away: free, it says")
        t:eq(T.Of("second"), nil, "free")
        t:near(c:GetTop(), b:GetBottom() - G.TOUCH, 0.1, "with what hangs from it")
        drag(ha, 500, 700)
        t:near(b:GetCenter(), 300, 0.5, "the first moves alone now")
    end)
end)

ns:Register("test", "click: the piece you move over is the one it locks to, whatever it lines up with after (26.53.230)", function(t)
    editing(function(piece)
        local _, ha = piece("pet", 90, 20, 700, 500)
        local b, hb = piece("member", 150, 40, 500, 420)
        local c, hc = piece("second", 90, 20, 900, 200)
        -- Over the pet, then down beside the member: level with the member, locked to the pet.
        t:eq(drag(hc, 702, 423, { { 700, 500 } }), "Locks to the pet", "it says which")
        local tie = T.Of("second")
        t:ok(tie and tie.to == "pet" and tie.side == "bottom", "locked to the one you were over")
        t:ok(math.abs(select(2, c:GetCenter()) - select(2, b:GetCenter())) < 0.2, "level with the other")
        t:ok(tie and tie.more and tie.more > 30, "with the distance you gave it")
        drag(ha, 700, 600)
        t:near(c:GetTop(), 430 + 100, 0.5, "the pet moves: it goes along, at that distance")
        t:near(select(2, hb.target:GetCenter()), 420, 0.1, "the other stays")
        -- Another one takes its place.
        t:eq(drag(hc, 500, 300, { { 700, 600 }, { 500, 420 } }), "Locks to the member", "moved over another: that one")
        t:eq(T.Of("second") and T.Of("second").to, "member", "and it is")
        -- Well away: free.
        t:eq(drag(hc, 1100, 250, { { 500, 420 } }), T.FREE, "picked, then well away from it: free")
        t:eq(T.Of("second"), nil, "and it is")
        -- Let go right on it.
        drag(hc, 720, 590, { { 700, 600 } })
        t:ok(T.Of("second") and not T.Of("second").gap and not T.Of("second").more and not T.Of("second").off, "let go on it: right beside it, edges level")
        t:near(c:GetTop(), 590 - G.TOUCH, 0.3, "under it")
    end)
end)

ns:Register("test", "ties: a picked piece stays picked near it, a moment further off, and never far (26.53.230)", function(t)
    local p = G.Picked(nil, "a", 0, false, 10)
    t:eq(p and p.key, "a", "over it: picked")
    t:ok(G.Picked(p, nil, G.PICK_NEAR - 1, false, 100) == p and p.at == 100, "near it: as long as you like")
    t:eq(G.Picked(p, nil, 150, false, 100.5), p, "further off: for a moment")
    t:eq(G.Picked(p, nil, 150, false, 100 + G.PICK_WAIT + 0.1), nil, "and then not")
    t:eq(G.Picked(p, nil, 150, true, 200), p, "while it's in line with something: still")
    t:eq(G.Picked(p, nil, G.PICK_FAR + 1, true, 200), nil, "well away: not")
    t:eq(G.Picked(p, "b", 0, false, 200).key, "b", "another under the mouse: that one")
    t:eq(G.Picked(nil, nil, 0, false, 200), nil, "none yet: none")
    local big, small = { key = "big", l = 0, r = 400, b = 0, t = 400 }, { key = "small", l = 100, r = 200, b = 100, t = 200 }
    t:ok(G.Over({ big, small }, 150, 150) == "small" and G.Over({ big, small }, 50, 50) == "big" and G.Over({ big, small }, 500, 50) == nil, "two on each other: the smaller")
end)

ns:Register("test", "ties: nothing picked: it locks to what it stands right beside, with the gap you gave it (26.53.230)", function(t)
    editing(function(piece)
        -- (The first may show 120 of icons at its right: one put there was free before, for standing in their room.)
        local a, ha = piece("first", 150, 40, 500, 500, { room = function() return 0, 120, 0, 0 end })
        local b, hb = piece("second", 90, 20, 900, 200)
        local function out() return { { 900, 300 } } end
        t:eq(drag(hb, 629, 503, out()), "Locks to the first", "9 beside it, in the room of its icons")
        local tie = T.Of("second")
        t:ok(tie and tie.side == "right" and tie.gap and tie.gap > 5 and tie.gap < 15, "its own gap: " .. tostring(tie and tie.gap))
        local gap = b:GetLeft() - a:GetRight()
        a:SetWidth(200)
        T.Apply()
        t:near(b:GetLeft() - a:GetRight(), gap, 0.2, "the first is wider: it follows, with that gap")
        ha:ScaleTo(0.8)
        t:near(T.Box(hb).l - T.Box(ha).r, gap, 0.2, "and smaller")
        t:eq(drag(hb, 700, 800, out()), T.FREE, "far off: free")
    end)
end)

ns:Register("test", "ties: only a few to line up with: the picked one, the nearest, a group's outer edges, its twin (26.53.230)", function(t)
    local opts = { twin = {}, a = {}, b = {}, c = {}, d = {}, e = {}, p1 = { group = "party" }, p2 = { group = "party" }, p3 = { group = "party" }, far = {} }
    local list = {}
    for i, k in ipairs({ "p2", "a", "p1", "b", "c", "p3", "d", "e" }) do list[i] = { key = k, far = i * 10, l = i * 100, r = i * 100 + 50, b = i * 10, t = i * 10 + 5 } end
    list[#list + 1] = { far = 200, l = 0, r = 1, b = 0, t = 1, name = "a button" }
    list[#list + 1] = { key = "far", far = 900, l = 0, r = 1, b = 0, t = 1 }
    list[#list + 1] = { key = "twin", far = 950, l = 0, r = 1, b = 0, t = 1 }
    local function few(me, pick)
        local words, group = {}, nil
        for _, r in ipairs(G.Few(list, me, pick, function(k) return opts[k] end)) do
            if r.edges then group = r else words[#words + 1] = r.key or r.name end
        end
        return table.concat(words, " "), group
    end
    local words, group = few({}, nil)
    t:eq(words, "p2 a b c", "the nearest four, one of the party for all of it")
    t:ok(group and group.l == 100 and group.r == 650 and group.b == 10 and group.t == 65, "and the outer edges of the whole party")
    t:eq((few({}, "far")), "far p2 a b c", "the picked one first, wherever it is")
    t:eq((few({ twin = "twin" }, nil)), "p2 a b c twin", "its twin, however far")
    t:ok((few(nil, nil)):find("a button", 1, true), "a button you drag: the other buttons as before")
    local o = { l = 100, r = 200, b = 100, t = 200, edges = true, gap = 4 }
    t:eq(G.Snap({ l = 130, r = 176, b = 500, t = 540 }, { w = 5000, h = 5000 }, { o }).x, nil, "a group's middle is no line")
end)

ns:Register("test", "ties: the party's pets are one group: level with their own beside the party, a stack anywhere else (26.53.230)", function(t)
    frames(function(w)
        local f = w.frames
        local function level(i, what) t:near(at(f["partypet" .. i]).y, at(f["party" .. i]).y, 0.3, what .. ": pet " .. i .. " level with its own") end
        local function under(i, what)
            local P, d = at(f["partypet" .. i - 1]), at(f["partypet" .. i])
            t:near(P.b - P.rb - d.t - d.rt, G.TOUCH, 0.3, what .. ": pet " .. i .. " right under the one before")
            t:near(d.l, P.l, 0.3, what .. ": in one column")
        end
        for i = 1, 4 do level(i, "as they come") end
        for i = 2, 4 do t:eq(T.Of("partypet" .. i).to, "partypet" .. i - 1, "pet " .. i .. " hangs from the one before") end
        -- Pet 1 elsewhere: all four off the party.
        ns.db.screen.ties = { partypet1 = false }
        ns.db.screen.unitFramePlaces = { partypet1 = { point = { "CENTER", "CENTER", 200, 250 } } }
        UF.Apply()
        for i = 2, 4 do under(i, "pet 1 taken elsewhere") end
        t:near(at(f.partypet1).x, UIParent:GetWidth() / 2 + 200, 0.5, "where you put it")
        -- Pet 2 pulled out: 2 to 4 go, 1 stays.
        ns.db.screen.ties = { partypet2 = false }
        ns.db.screen.unitFramePlaces = { partypet2 = { point = { "CENTER", "CENTER", 200, 250 } } }
        UF.Apply()
        level(1, "pet 2 pulled out")
        under(3, "pet 2 pulled out"); under(4, "pet 2 pulled out")
        -- Its default place brings it back.
        UF.Home("partypet2")
        for i = 1, 4 do level(i, "back to its default place") end
        -- Ties of yours from before stay.
        ns.db.screen.ties = { partypet3 = { to = "party3", side = "left", at = "c" } }
        ns.db.screen.unitFramePlaces = { party1 = { point = { "CENTER", "CENTER", -60, 220 } } }     -- (room at both sides)
        UF.Apply()
        t:ok(at(f.partypet3).r < at(f.party3).l and at(f.partypet2).l > at(f.party2).r, "one you had locked at the other side: still there")
        level(4, "and the next one"); t:near(at(f.partypet4).l, at(f.partypet3).l, 0.3, "under that one")
        -- The party taken elsewhere takes them along.
        ns.db.screen.ties = nil
        ns.db.screen.unitFramePlaces = { party1 = { point = { "CENTER", "CENTER", -60, 220 } } }
        UF.Apply()
        for i = 1, 4 do level(i, "the party moved") end
        -- One of the party freed: its pet can't be level with it any more.
        ns.db.screen.ties = { party3 = false }
        ns.db.screen.unitFramePlaces.party3 = { point = { "CENTER", "CENTER", 300, -200 } }
        UF.Apply()
        level(2, "party 3 elsewhere"); under(3, "party 3 elsewhere")
    end, { partypet = true })
end)

ns:Register("test", "click: faint lines over the screen while you drag, both ways, and a tick for them (26.53.230)", function(t)
    local was = ns.db.settings.moveGrid
    ns.db.settings.moveGrid = nil
    editing(function(piece)
        local _, h = piece("first", 100, 20, 300, 300)
        h:BeginDrag()
        local host = G._Host()
        local n, x, y = 0, {}, {}
        for _, e in ipairs(host.grid) do
            if e:IsShown() then n = n + 1 end
            if e.way == "x" then x[#x + 1] = e:GetLeft() else y[#y + 1] = e:GetBottom() end
        end
        t:eq(n, 2 * #G.SCREEN_X, "halves, thirds and quarters, both ways")
        t:ok(#x == #y and math.abs(x[1] - UIParent:GetWidth() / 4) < 2 and math.abs(y[2] - UIParent:GetHeight() / 3) < 2, "where they belong")
        h:Finish()
        t:ok(not host:IsShown(), "let go: gone")
        local tick
        for _, d in ipairs(ns.settings.extraChecks) do if d.label == "Faint lines over the screen while you move something" then tick = d end end
        t:runs("its tick", tick and tick.set, false)
        h:BeginDrag()
        t:ok(not host.grid[1]:IsShown(), "unticked: none")
        h:Finish()
        local s = G.Snap({ l = 10, r = 50, b = 180, t = 223 }, { w = 1000, h = 800 }, {})
        t:ok(s.y == 200 and s.yLabel == "1/4", "a quarter of the height is a line to settle on, named")
    end)
    ns.db.settings.moveGrid = was
end)

ns:Register("test", "ties: in line with the screen, or with an edge far off, is no tie; and no circle (26.53.211)", function(t)
    editing(function(piece)
        piece("first", 200, 40, 300, 500)
        local _, hb = piece("second", 200, 40, 700, 300)
        t:eq(drag(hb, 302, 300), T.FREE, "left edges level, far under it: a line, and no lock")
        t:eq(T.Of("second"), nil, "none")
        t:eq(drag(hb, UIParent:GetWidth() / 2 + 2, 200), T.FREE, "the middle of the screen: none")
        ns.db.screen.ties = { first = { to = "second", side = "bottom", at = "l" }, second = { to = "first", side = "bottom", at = "l" } }
        t:ok(T.Of("first") == nil and T.Of("second") == nil, "a ring, by a hand in the saved file: no tie at all")
        t:runs("and nothing goes round in it", T.Apply)
        ns.db.screen.ties = { first = { to = "nobody", side = "bottom" }, second = { to = "first", side = "askew" } }
        t:ok(T.Of("first") == nil and T.Of("second") == nil, "what isn't there, or no side: none")
    end)
end)

ns:Register("test", "ties: more icons and what hangs there makes room; switched off and it stays where it hung; a fight waits (26.53.211)", function(t)
    editing(function(piece)
        local room, there, fight = 20, true, false
        local a = piece("first", 200, 40, 500, 500, { room = function() return 0, 0, 0, room end, stands = function() return there end })
        local b = piece("second", 200, 40, 900, 300)
        ns.db.screen.ties = { second = { to = "first", side = "bottom", at = "l" } }
        T.Apply()
        t:near(a:GetBottom() - b:GetTop(), 20 + G.TOUCH, 0.1, "clear of what the first may show")
        room = 60
        T.Apply()
        t:near(a:GetBottom() - b:GetTop(), 60 + G.TOUCH, 0.1, "it may show more: room for it")
        local y = b:GetTop()
        there = false
        b:ClearAllPoints()
        b:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        T.Apply()
        t:near(b:GetTop(), y, 0.1, "the first is switched off: the same spot on the screen")
        there = true
        b.IsProtected = function() return true end
        with(T, "Fight", function() return fight end, function()
            fight, room = true, 20
            T.Apply()
            t:near(b:GetTop(), y, 0.1, "a secure one in a fight: not touched")
            t:ok(T.pending, "it waits")
            fight = false
            T.Apply()
            t:near(a:GetBottom() - b:GetTop(), 20 + G.TOUCH, 0.1, "after it: there")
        end)
        local _, hung = b:GetPoint(1)
        t:ok(hung == UIParent, "and it's hung from the screen, never from the other piece")
    end)
end)

ns:Register("test", "ties: broken on purpose, every piece stays where it is and the rest of Flow goes on (26.53.211)", function(t)
    editing(function(piece)
        local noted = 0
        local _, hb = piece("first", 200, 40, 500, 500, { room = function() error("broken on purpose") end })
        with(ns.fallBack, "Note", function() noted = noted + 1 end, function() ns.fallBack.OnPurpose(T.Apply) end)
        t:near(hb.target:GetCenter(), 500, 0.1, "where it was")
        t:ok(noted == 1 and not T.busy, "told of once, and the next time it's tried again")
    end)
end)


ns:Register("test", "ties: locked from the start: the party, its pets, the bosses, the targets' targets, your pet (26.53.211)", function(t)
    frames(function(w)
        local f = w.frames
        for i = 2, 4 do
            t:near(f["party" .. i - 1]:GetBottom() - select(4, UF.Room(f["party" .. i - 1])) - f["party" .. i]:GetTop(), G.TOUCH, 0.2, "party " .. i .. " under the one before")
        end
        for i = 2, 5 do t:near(f["boss" .. i]:GetLeft(), f.boss1:GetLeft(), 0.2, "boss " .. i .. " in line") end
        t:ok(f.targettarget:GetLeft() > f.target:GetRight() and f.focustarget:GetLeft() > f.focus:GetRight() and f.pet:GetLeft() > f.player:GetRight(), "beside them")
        t:near(select(2, f.partypet3:GetCenter()), select(2, f.party3:GetCenter()), 0.5, "each pet by its own")
        t:eq(next(T.swung), nil, "and there's room for each at its own side")
        ns.db.screen.unitFramePlaces = { party1 = { point = { "CENTER", "CENTER", 40, 90 } }, party3 = { point = { "CENTER", "CENTER", -200, -50 } } }
        UF.Apply()
        t:near(f.party2:GetLeft(), f.party1:GetLeft(), 0.2, "the first of the party moved: the second goes along")
        t:near(f.party3:GetCenter(), UIParent:GetWidth() / 2 - 200, 0.5, "the third you had put somewhere: it stays there")
        t:near(f.party4:GetLeft(), f.party3:GetLeft(), 0.2, "with the fourth under it")
        UF.Reset()
        t:ok(T.Of("party3") and math.abs(f.party3:GetLeft() - f.party1:GetLeft()) < 0.2, "Default places: all in line again")
        local gap = f.target:GetTop()
        C.Set("party", "buffs", "bottom"); C.Set("party", "buffWhich", "all"); C.Set("party", "buffSize", 40)
        UF.Apply()
        t:ok(f.party1:GetBottom() - f.party2:GetTop() > 40, "bigger buffs for the party: room for them")
        t:near(f.target:GetTop(), gap, 0.1, "your target's stays")
    end, { focustarget = true, partypet = true })
end)

ns:Register("test", "ties: a new size leaves a frame where it is: a free one round its middle, a locked one as it hangs (26.53.227)", function(t)
    frames(function(w)
        local f = w.frames
        ns.db.screen.unitFramePlaces = { target = { point = { "CENTER", "CENTER", 210, 60 } }, focus = { point = { "CENTER", "BOTTOMLEFT", 500, 300 }, scale = 0.8 } }
        UF.Apply()
        for _, unit in ipairs({ "target", "focus", "player", "party1", "boss1" }) do
            local was = at(f[unit])
            for _, size in ipairs({ unit == "party1" and 1.1 or 1.25, 0.7, 1.1 }) do     -- (any bigger and the first of the party would be off the screen, and is put back on it)
                UF.SizeTo(unit, size)
                local now = at(f[unit])
                t:near(f[unit]:GetScale(), size, 0.001, unit .. ": the size")
                t:ok(math.abs(now.x - was.x) < 0.3 and math.abs(now.y - was.y) < 0.3, string.format("%s at %.2f: its middle stays: %.1f, %.1f, now %.1f, %.1f", unit, size, was.x, was.y, now.x, now.y))
            end
            UF.SizeTo(unit, nil)
            local now = at(f[unit])
            t:ok(math.abs(now.x - was.x) < 0.3 and math.abs(now.y - was.y) < 0.3, unit .. ": its default size again, in the same place")
        end
        local one = at(f.party1)
        for _, size in ipairs({ 1.4, 0.8 }) do
            UF.SizeTo("party2", size)
            local two, three = at(f.party2), at(f.party3)
            t:near(two.t + two.rt, one.b - one.rb - G.TOUCH, 0.3, "the second of the party, bigger or smaller: right under the first")
            t:near(two.l, one.l, 0.3, "its left edge level")
            t:near(three.t + three.rt, two.b - two.rb - G.TOUCH, 0.3, "and the third right under it")
        end
        t:eq(ns.db.screen.ties, nil, "all of it still locked as it comes")
        UF.SetShows("party", false)
        UF.SetShows("party", true)
        local own = ns.db.screen.unitFramePlaces
        t:ok(not (own.party2 and own.party2.point), "and no place of its own written down for it")
        local before = at(f.target)
        t:runs("/flow frames scale", with, ns, "Print", function() end, function() ns.commands.frames("scale 1.2") end)
        local now = at(f.target)
        t:ok(f.target:GetScale() > 1.1 and math.abs(now.x - before.x) < 0.3 and math.abs(now.y - before.y) < 0.3, "one size for all of them: each where it was")
    end, { focustarget = true, partypet = true })
end)

ns:Register("test", "ties: what's locked at a side follows a new width, height, size or more icons, at the left and at the right (26.53.227)", function(t)
    for _, side in ipairs({ "right", "left" }) do
        frames(function(w)
            local f = w.frames
            ns.db.screen.unitFramePlaces = { party1 = { point = { "CENTER", "CENTER", 0, 200 } } }
            ns.db.screen.ties = { partypet1 = { to = "party1", side = side, at = "c" } }
            local function beside(what)
                local P, d = at(f.party1), at(f.partypet1)
                local gap
                if side == "right" then gap = (d.l - d.rl) - (P.r + P.rr) else gap = (P.l - P.rl) - (d.r + d.rr) end
                t:near(gap, G.TOUCH, 0.3, side .. ", " .. what .. ": right beside it")
                t:near(d.y, P.y, 0.3, side .. ", " .. what .. ": middles level")
            end
            UF.Apply()
            beside("as they come")
            C.Set("party", "width", 250); beside("wider")
            C.Set("party", "width", 120); beside("narrower")
            C.Set("party", "high", 40); beside("higher")
            C.Set("party", "debuffs", side); C.Set("party", "debuffCount", 8); beside("more icons between them")
            C.Set("partypet", "width", 150); beside("a wider pet")
            UF.SizeTo("party1", 1.5); beside("a bigger one")
            UF.SizeTo("partypet1", 0.7); beside("a smaller pet")
        end, { partypet = true })
    end
end)

ns:Register("test", "ties: the mouse wheel keeps what's locked locked, and a free piece round its middle (26.53.227)", function(t)
    editing(function(piece)
        local a, ha = piece("first", 200, 40, 500, 500)
        local b, hb = piece("second", 200, 40, 500, 300)
        ns.db.screen.ties = { second = { to = "first", side = "bottom", at = "l" } }
        T.Apply()
        hb:ScaleTo(1.5)
        local A, B2 = T.Box(ha), T.Box(hb)
        t:ok(math.abs(B2.t - (A.b - G.TOUCH)) < 0.2 and math.abs(B2.l - A.l) < 0.2, "the locked one, bigger: still right under it, left edges level")
        t:ok(hb.saved.point == nil and T.Of("second") ~= nil, "and no place of its own")
        ha:ScaleTo(0.75)
        A, B2 = T.Box(ha), T.Box(hb)
        t:ok(math.abs(A.x - 500) < 0.2 and math.abs(A.y - 500) < 0.2, "the free one, smaller: its middle stays")
        t:ok(math.abs(B2.t - (A.b - G.TOUCH)) < 0.2 and math.abs(B2.l - A.l) < 0.2, "and the other goes along")
        t:ok(a and b and ha.saved.point ~= nil, "its place is written down")
    end)
end)

ns:Register("test", "ties: a click on a frame, before they could be locked, isn't a place you chose (26.53.211)", function(t)
    frames(function(w)
        local f = w.frames.party2
        local was = UF.WAS.party2
        f:ClearAllPoints()
        f:SetPoint(was[1], UIParent, was[1], was[2], was[3])
        ns.db.screen.unitFramePlaces = { party2 = { point = ns.PinToScreen(f, "CENTER"), scale = 1 }, party3 = { point = { "CENTER", "TOPLEFT", 400, -300 }, scale = 1 } }
        UF.Apply()
        t:eq(ns.db.screen.unitFramePlaces.party2.point, nil, "where it was at first: not yours")
        t:ok(T.Of("party2") ~= nil and T.Of("party3") == nil, "so it's locked, and the one you moved isn't")
    end)
end)

ns:Register("test", "ties: the first places at every usual size of a 16:9 screen: nothing on anything, all of it on the screen (26.53.211)", function(t)
    frames(function(w)
        -- (What each takes at its fullest: rooms for a class that can take debuffs off and has buffs to give.)
        C.Set("party", "debuffWhich", "all"); C.Set("party", "buffWhich", "mine"); C.Set("raid", "debuffWhich", "all")
        UF.Apply()
        local size = {}
        for unit, f in pairs(w.frames) do
            local l, r, u, d = UF.Room(f)
            size[unit] = { w = f:GetWidth(), h = f:GetHeight(), l = l, r = r, t = u, b = d }
        end
        size.buffs = with(B, "Grow", function() return "up" end, function()
            local l, r, u, d = B.Room()
            return { w = l + r + B.WIDTH, h = u + d + B.ROW }
        end) or { w = B.WIDTH, h = 220 }
        for _, S in ipairs({ { 1365, 768 }, { 1517, 853 }, { 1707, 960 }, { 1920, 1080 }, { 2133, 1200 } }) do
            local W, H = S[1], S[2]
            local at = {}
            local function place(key)
                if at[key] or not size[key] then return at[key] end
                local s, tie = size[key], T.FIRST[key]
                local d = box(0, s.w, 0, s.h, s.l, s.r, s.b, s.t)
                if tie then at[key] = T.Shift(d, T.Hang(place(tie.to), d, tie, tie.level and place(tie.level))) return at[key] end
                local p = UF.DEFAULTS[key]
                local x = p[1] == "CENTER" and W / 2 + p[2] - s.w / 2 or p[1] == "TOPRIGHT" and W + p[2] - s.w or p[2]
                local y = p[1] == "CENTER" and H / 2 + p[3] - s.h / 2 or H + p[3] - s.h
                at[key] = T.Shift(d, x, y)
                return at[key]
            end
            local list = {}
            for key in pairs(size) do local d = place(key); list[#list + 1] = { key, d.l - d.rl, d.r + d.rr, d.b - d.rb, d.t + d.rt } end
            local cx, cy = CD.First()
            list[#list + 1] = { "cooldowns", W / 2 + cx - CD.SIZE / 2, W / 2 + cx - CD.SIZE / 2 + CD.MAX_FACES * (CD.SIZE + CD.GAP), H / 2 + cy - CD.SIZE / 2, H / 2 + cy + CD.SIZE / 2 }
            local wrong = {}
            for i, a in ipairs(list) do
                if a[2] < 0 or a[3] > W or a[4] < 0 or a[5] > H then wrong[#wrong + 1] = a[1] .. " off the screen" end
                for j = i + 1, #list do
                    local b = list[j]
                    if a[2] < b[3] and b[2] < a[3] and a[4] < b[5] and b[4] < a[5] then wrong[#wrong + 1] = a[1] .. " on " .. b[1] end
                end
            end
            t:eq(table.concat(wrong, ", "), "", W .. " x " .. H)
        end
    end, { focustarget = true, partypet = true })
end)

ns:Register("test", "ties: Flow Buffs and Flow Cooldowns take the room of all they may show, and grow away from what they hang from (26.53.211)", function(t)
    editing(function(piece)
        local a = piece("first", 200, 40, 600, 600)
        local b = piece("list", 220, 20, 900, 300)
        ns.db.screen.ties = { list = { to = "first", side = "left", at = "b" } }
        t:ok(a and ns.GrowOf(nil, b, "list") == "up", "beside it, bottoms level: up")
        ns.db.screen.ties.list = { to = "first", side = "bottom", at = "l" }
        t:eq(ns.GrowOf(nil, b, "list"), "down", "under it: down")
        t:eq(ns.GrowOf(nil, b, "row"), "right", "a row, left edges level: right")
        t:eq(ns.GrowOf("left", b, "list"), "left", "what you chose stands")
    end)
    local look = ns.db.screen.buffStripLook
    ns.db.screen.buffStripLook = { count = 4 }
    local _, _, u, d = B.Room()
    ns.db.screen.buffStripLook = { count = 12 }
    local _, _, u2, d2 = B.Room()
    ns.db.screen.buffStripLook = { count = 12, debuffs = "apart", debuffCount = 8 }
    local _, _, u3, d3 = B.Room()
    ns.db.screen.buffStripLook = look
    t:ok(u2 + d2 > u + d and u3 + d3 > u2 + d2, "more buffs, or debuffs too: more room")
    local l, r, up, down = CD.Room()
    t:near(l + r + up + down, (CD.MAX_FACES - 1) * (CD.SIZE + CD.GAP), 0.1, "a full row of cooldowns")
end)

-- No room at its side (26.53.234).
ns:Register("test", "ties: what hangs at a side goes to the other at the edge of the screen, and comes back with the room (26.53.234)", function(t)
    t:ok(T.Swings(-1, 5, false) and not T.Swings(1, 5, false), "over the edge, and room at the other: it goes")
    t:ok(not T.Swings(-1, -1, false) and not T.Swings(-1, -1, true), "room at neither: where you put it")
    t:ok(T.Swings(T.SLACK - 1, 5, true) and not T.Swings(T.SLACK, 5, true), "it comes back with a little to spare")
    editing(function(piece)
        local W = UIParent:GetWidth()
        local a, ha = piece("first", 200, 40, 800, 500)
        local b = piece("pet", 90, 20, 900, 200)
        local c = piece("list", 120, 60, 300, 200)
        local d = piece("under", 90, 20, 300, 100)
        ns.db.screen.ties = { pet = { to = "first", side = "right", at = "c" }, list = { to = "first", side = "left", at = "b" }, under = { to = "pet", side = "bottom", at = "l" } }
        local kept = ns.db.screen.ties.pet
        T.Apply()
        t:ok(b:GetLeft() > a:GetRight() and c:GetRight() < a:GetLeft(), "room for both: each at its own side")
        local function hold(x)        -- (in your hand, there)
            a:ClearAllPoints()
            a:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, 500)
            T.Follow(ha)
        end
        ha:BeginDrag()
        hold(W - 200)
        t:near(b:GetLeft() - a:GetRight(), G.TOUCH, 0.2, "100 left at the right: still there")
        hold(W - 180)
        t:ok(b:GetRight() < a:GetLeft(), "80 left: at the other side, while you drag")
        t:near(c:GetLeft() - b:GetRight(), G.TOUCH, 0.2, "outside of what belongs there")
        t:near(c:GetRight(), a:GetLeft() - G.TOUCH, 0.2, "which stays right beside it")
        t:near(d:GetTop(), b:GetBottom() - G.TOUCH, 0.2, "and what hangs from it goes along")
        hold(W - 195)
        t:ok(b:GetRight() < a:GetLeft(), "a hair more room than it takes: not yet (no flicker)")
        hold(W - 220)
        t:ok(b:GetLeft() > a:GetRight(), "and with the room it's back")
        hold(W - 110)
        ha:Finish()
        t:ok(b:GetRight() < a:GetLeft() and T.swung.pet, "let go at the edge: at the other side")
        t:ok(ns.db.screen.ties.pet == kept and kept.side == "right", "what's saved is the side you chose")
        t:ok(table.concat(T.Tip(T.pieces.pet), " "):find("left of the first", 1, true), "its tip says where it is now")
        -- At the left edge the list goes over, outside the pet.
        drag(ha, 110, 500)
        t:ok(b:GetLeft() > a:GetRight() and c:GetLeft() > b:GetRight(), "the left edge: the list goes to the right, outside the pet")
        t:ok(T.swung.list and not T.swung.pet, "only the list")
        -- Not in a fight.
        with(T, "Fight", function() return true end, function()
            a:ClearAllPoints(); a:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 800, 500)
            T.Apply()
            t:ok(T.swung.list and T.pending, "a fight: it stays at that side, and waits")
        end)
        T.Apply()
        t:ok(not T.swung.list and c:GetRight() < a:GetLeft(), "after it: back at its own")
        -- No room anywhere: as you put it.
        a:SetWidth(W - 20)
        drag(ha, W / 2, 500)
        t:ok(not T.swung.pet and not T.swung.list, "no room at either side: each at its own")
    end)
end)

ns:Register("test", "ties: a frame's own icons at a side go to the other at the edge of the screen, outside those that belong there (26.53.234)", function(t)
    frames(function(w)
        local f = w.frames.target
        C.Set("target", "debuffs", "right"); C.Set("target", "debuffSize", 30); C.Set("target", "debuffCount", 4)
        C.Set("target", "buffs", "left"); C.Set("target", "buffSize", 20); C.Set("target", "buffCount", 4)
        ns.db.screen.ties = { targettarget = false }
        local function to(x)
            ns.db.screen.unitFramePlaces = { target = { point = { "CENTER", "BOTTOMLEFT", x, 500 } } }
            UF.Apply()
            return f.areas[1].plan, f.areas[2].plan
        end
        local W = UIParent:GetWidth()
        local debuffs, buffs = to(W / 2)
        t:ok(debuffs.where == "right" and buffs.where == "left" and not f.swing, "room: as you chose")
        local own = buffs.x
        debuffs, buffs = to(W - f:GetWidth() / 2 - 10)
        t:ok(debuffs.where == "left" and buffs.where == "left" and f.swing == "right", "at the right edge: the debuffs at the left too")
        t:eq(buffs.x, own, "the buffs stay where they were")
        t:ok(debuffs.x <= buffs.x - buffs.deep, "and the debuffs are outside of them: " .. debuffs.x .. ", " .. buffs.x)
        t:eq(C.Get("target", "debuffs"), "right", "what you chose is as it was")
        t:near((UF.Room(f)), -debuffs.x + debuffs.deep, 0.1, "what's locked to it gives them room there")
        w.fight = true
        with(T, "Fight", function() return true end, function()
            f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", W / 2, 500)
            T.Apply()
        end)
        t:ok(f.swing == "right" and T.pending, "nothing changes in a fight")
        w.fight = false
        debuffs = to(W / 2)
        t:ok(debuffs.where == "right" and not f.swing, "room again: back")
        debuffs, buffs = to(f:GetWidth() / 2 + 10)
        t:ok(buffs.where == "right" and debuffs.where == "right" and buffs.x >= debuffs.x + debuffs.deep, "at the left edge the buffs go over, outside the debuffs")
    end)
end)

ns:Register("test", "ties: the party's pets swap sides with the party at the edge, each still level with its own (26.53.234)", function(t)
    frames(function(w)
        local f = w.frames
        C.Set("party", "debuffs", "top")
        ns.db.screen.unitFramePlaces = { party1 = { point = { "CENTER", "BOTTOMRIGHT", -90, 700 } } }
        UF.Apply()
        for i = 1, 4 do
            t:ok(at(f["partypet" .. i]).r < at(f["party" .. i]).l, "pet " .. i .. " at the left")
            t:near(at(f["partypet" .. i]).y, at(f["party" .. i]).y, 0.3, "level with its own")
        end
        t:eq(ns.db.screen.ties, nil, "nothing saved for it")
    end, { partypet = true })
end)
