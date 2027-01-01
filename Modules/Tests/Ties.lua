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
local function drag(hd, x, y)
    hd:BeginDrag()
    hd.target:ClearAllPoints()
    hd.target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    if T.driver then T.Follow(hd) end
    G.Draw(G.Now(hd.target))
    local says = hd.says
    hd:Finish()
    return says
end

ns:Register("test", "click: a piece let go under another locks to it, moves with it, and is free when you drag it away (26.53.211)", function(t)
    editing(function(piece)
        local a, ha = piece("first", 200, 40, 500, 500)
        local b, hb = piece("second", 200, 40, 500, 300)
        local c, hc = piece("third", 100, 40, 800, 300)
        t:eq(drag(hb, 503, 459), "Locks under the first", "said before you let go")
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
        t:eq(drag(hb, 300, 300), nil, "dragged away: no line, nothing said")
        t:eq(T.Of("second"), nil, "free")
        t:near(c:GetTop(), b:GetBottom() - G.TOUCH, 0.1, "with what hangs from it")
        drag(ha, 500, 700)
        t:near(b:GetCenter(), 300, 0.5, "the first moves alone now")
    end)
end)

ns:Register("test", "ties: in line with the screen, or with an edge far off, is no tie; and no circle (26.53.211)", function(t)
    editing(function(piece)
        piece("first", 200, 40, 300, 500)
        local _, hb = piece("second", 200, 40, 700, 300)
        t:eq(drag(hb, 302, 300), nil, "left edges level, far under it: a line, and no lock")
        t:eq(T.Of("second"), nil, "none")
        t:eq(drag(hb, UIParent:GetWidth() / 2 + 2, 200), nil, "the middle of the screen: none")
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

ns:Register("test", "ties: locked from the start: the party, its pets, the bosses, the targets' targets, your pet (26.53.211)", function(t)
    frames(function(w)
        local f = w.frames
        for i = 2, 4 do
            t:near(f["party" .. i - 1]:GetBottom() - select(4, UF.Room(f["party" .. i - 1])) - f["party" .. i]:GetTop(), G.TOUCH, 0.2, "party " .. i .. " under the one before")
        end
        for i = 2, 5 do t:near(f["boss" .. i]:GetLeft(), f.boss1:GetLeft(), 0.2, "boss " .. i .. " in line") end
        t:ok(f.targettarget:GetLeft() > f.target:GetRight() and f.focustarget:GetLeft() > f.focus:GetRight() and f.pet:GetLeft() > f.player:GetRight(), "beside them")
        t:near(select(2, f.partypet3:GetCenter()), select(2, f.party3:GetCenter()), 0.5, "each pet by its own")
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

-- A frame's box and middle in the screen's own units.
local function at(f)
    local d = T.Box({ target = f, opts = { tie = { room = UF.Room } } })
    return d
end
ns:Register("test", "ties: a new size leaves a frame where it is: a free one round its middle, a locked one as it hangs (26.53.227)", function(t)
    frames(function(w)
        local f = w.frames
        ns.db.screen.unitFramePlaces = { target = { point = { "CENTER", "CENTER", 210, 60 } }, focus = { point = { "CENTER", "BOTTOMLEFT", 500, 300 }, scale = 0.8 } }
        UF.Apply()
        for _, unit in ipairs({ "target", "focus", "player", "party1", "boss1" }) do
            local was = at(f[unit])
            for _, size in ipairs({ 1.25, 0.7, 1.15 }) do     -- (any bigger and the first of the party would be off the screen, and is put back on it)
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
                if tie then at[key] = T.Shift(d, T.Hang(place(tie.to), d, tie)) return at[key] end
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
