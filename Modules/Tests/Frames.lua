-- Self-tests for the look, the choices and the areas of Flow Unit Frames (Modules/Frames/, UI/Style.lua).
-- Same harness as Modules/Tests.lua. Nothing here makes or changes a secure frame: the drawings stand on plain frames, UF.Apply is
-- stood in for, and so is the game's aura container (AR.NewBox). Your choices are put aside for every test (testAside in Choices.lua).

local _, ns = ...
local with = ns.tests.With
local C, FD, AR, S, Q, ST, PG = ns.frameChoices, ns.frameDraw, ns.auraArea, ns.plateSlim, ns.plateSquare, ns.style, ns.framePage

local function quiet(fn) with(ns.unitFrames, "Apply", function() end, function() with(ns, "Print", function() end, fn) end) end
-- One drawing of a kind on a plain frame, put away after.
local function drawn(kind, fn)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER")
    local p = ns.unitFrames.Draw(f, kind)
    local ok, err = pcall(fn, p, f)
    S.CastOver(p)
    S.all[p] = nil
    f:Hide()
    if not ok then error(err, 0) end
end

ns:Register("test", "frames: a choice is yours, else the first one for that frame, else the one for all", function(t)
    quiet(function()
        t:ok(C.Get("player", "debuffs") == "top" and C.Get("player", "buffs") == "off" and C.Get("player", "debuffSize") == 30, "you, at first: debuffs big and above, no buffs")
        t:eq(C.Get("pet", "look"), C.FIRST.all.look, "none of its own: the one for all")
        t:ok(C.Set("player", "debuffSize", 40) and C.Get("player", "debuffSize") == 40 and C.Spec("player").debuffSize == 40, "chosen")
        t:eq(C.Get("target", "debuffSize"), 30, "another frame keeps its own")
        t:ok(not C.Set("player", "debuffSize", 41) and C.Get("player", "debuffSize") == 40, "one that isn't offered changes nothing")
        t:ok(not C.Set("nobody", "width", 180) and not C.Set("player", "nothing", 1), "nor for a frame or a choice there isn't")
        ns.db.screen.unitFrameLook.player.width = "damaged"
        C.Forget()
        t:eq(C.Get("player", "width"), C.FIRST.player.width, "a damaged one is as none")
        C.Set("player", "width", C.FIRST.player.width)
        C.Set("player", "debuffSize", 30)
        t:eq(ns.db.screen.unitFrameLook.player, nil, "all as it came: nothing saved")
    end)
    for _, k in ipairs(C.KINDS) do
        for _, f in ipairs(C.FIELDS) do
            t:ok(C.Has(C.Options(k.key, f), C.First(k.key, f.key)), k.key .. " " .. f.key .. ": its first value is one that's offered")
        end
        t:ok(ns.frameSample.Row(k.key) and PG.ICONS[k.key], k.key .. ": a sample and an icon")
    end
end)

ns:Register("test", "frames: only choices that do something are shown", function(t)
    quiet(function()
        t:ok(C.Used("player", C.Field("width")) and not C.Used("player", C.Field("buffSize")), "a full one has a width; no buffs, no size of them")
        t:ok(not C.Used("pet", C.Field("cast")) and not C.Used("player", C.Field("range")), "a pet has no cast bar, you're never out of range")
        t:ok(not C.Used("pet", C.Field("side")) and C.Used("target", C.Field("side")), "no picture: no side for it")
        C.Set("player", "look", "slim")
        t:ok(not C.Used("player", C.Field("high")) and C.Used("player", C.Field("debuffSize")), "a slim one has no height of its own, and its debuffs all the same")
    end)
end)

ns:Register("test", "frames: where everything of the full look stands", function(t)
    local L = FD.Lay({ width = 200, high = 20, picture = "still", side = "left", words = "above", power = true, cast = true }, 1, "clear")
    t:ok(L.nameY == 0 and L.healthY == 14 and L.health == 20 and L.powerY == 35 and L.power == 8 and L.high == 43, "name, health, a gap, power")
    t:ok(L.castY == 44 and L.room == 12 and L.cast == 11, "the cast bar hangs under it")
    t:ok(L.side == 43 and L.pictureX == 0 and L.x == 47 and L.w == 200 and L.width == 247, "a picture as high as the frame, the bars beside it, as wide as chosen")
    L = FD.Lay({ width = 200, high = 20, picture = "still", side = "right", words = "in", power = false, cast = false }, 1, "none", L)
    t:ok(L.nameY == false and L.healthY == 0 and L.high == 20 and L.room == 0 and L.power == false, "the name in the bar, no power, no cast bar")
    t:ok(L.right and L.x == 0 and L.w == 200 and L.pictureX == 204 and L.width == 224, "the picture at the right")
    L = FD.Lay({ width = 90, high = 32, picture = "still", side = "left", words = "above", power = true }, 1, "clear", L)
    t:ok(L.side == L.high and L.w == 90, "a narrow one: its bars are as wide all the same")
    local a, b = FD.Says("full", false, true, true)
    t:ok(a == "ends" and b == "left", "the amount left, the percent right")
    a, b = FD.Says("full", false, false, true)
    t:ok(a == "ends" and b == "power", "the name in the bar: the amount is in the power's")
    a, b = FD.Says("full", false, false, false)
    t:ok(a == "full" and b == "right", "with no power either: all of it at the right, if there's the room")
    a, b = FD.Says("total", false, true, true)
    t:ok(a == "health" and b == "left" and select(2, FD.Says("total", false, false, true)) == "power" and FD.Says("total", false, false, false) == "health", "amount / total: the same places")
    t:ok(FD.Says("pair", false, true, true) == "apart" and FD.Says("pair", false, false, false) == "both" and FD.Says("onlytotal", false, true, true) == "health", "without the total; the total alone is the amount too")
    t:eq((FD.Says("amount", false, false, true)), "amount", "the amount")
    a, b = FD.Says("none", "Dead", false, true)
    t:ok(a == "health" and b == "right", "dead is said whatever you chose")
end)

ns:Register("test", "frames: the full look, drawn: its words, a cast, and slim again", function(t)
    quiet(function()
        drawn("player", function(p)
            t:ok(p.layout == FD.OWN and p.words, "full at first")
            local w, h = ns.unitFrames.Extent(p)
            -- (The picture is as high as the frame in whole pixels, so what both come to goes by the screen: 210 on some.)
            t:near(p.lay.w + 2 * p.lay.edge, C.Get("player", "width"), 0.01, "its bars are as wide as chosen")
            t:near(w, C.Get("player", "width") + p.lay.side + FD.APART, 0.01, "and the picture stands beside them")
            t:near(h, p.lay.high, 0.01, "and as high as its bars")
            S.Name(p, "Somebody")
            S.Square(p, { level = 40, mine = 40, range = 8, class = "normal", friend = true })
            ns.unitFrames.Numbers(p, nil, 1249, 2010)
            t:ok(p.nums.health:GetText() == "1.24K/2.01K" and p.nums.percent:GetText() == "62%" and p.nums.percent:IsShown(), "the amount and the percent")
            t:ok(p.square.level:GetText() == "40" and p.square.look == "name", "its level, before the name")
            ns.unitFrames.Numbers(p, nil, 0, 2010, "Dead")
            t:ok(p.nums.health:GetText() == "Dead" and not p.nums.percent:IsShown(), "dead says so, alone")
            ns.unitFrames.Numbers(p, nil, 1249, 2010)
            t:eq(p.nums.health:GetText(), "1.24K/2.01K", "and its health again")
            local now = GetTime() * 1000
            S.Cast(p, { name = "Healing Wave", start = now, finish = now + 2000, locked = false })
            ns.frameSqueeze.Settle(p)
            t:ok(p.cast:IsShown() and p.spell:IsShown() and p.name:IsShown() and p.nums.health:IsShown(), "a cast has a bar of its own, beside all the rest")
            local _, high = ns.unitFrames.Extent(p)
            t:near(high, h, 0.01, "and its button stays as it is")
            S.CastOver(p)
            ns.frameSqueeze.Settle(p)
            t:ok(not p.cast:IsShown() and not p.spell:IsShown(), "and is gone")
            C.Set("player", "power", false)
            ns.unitFrames.Dress(p, "player", 1)
            t:ok(not p.power:IsShown() and p.lay.high < h, "no power: lower")
            C.Set("player", "look", "slim")
            ns.unitFrames.Dress(p, "player", 1)
            t:ok(p.layout == false and p.power:IsShown() and p.lay.side ~= nil and p.lay.threat ~= nil, "slim: a nameplate's drawing, with its power")
            C.Set("player", "look", "full")
            ns.unitFrames.Dress(p, "player", 1)
            t:ok(p.layout == FD.OWN and not p.power:IsShown(), "and back")
        end)
    end)
end)

ns:Register("test", "frames: the ring round a picture has the level's colour, the level and the mark stand at its corners (26.53.174)", function(t)
    local Q = ns.plateSquare
    quiet(function()
        drawn("target", function(p)
            p.unit = "player"
            S.Square(p, { level = 50, mine = 40, range = 8, class = "normal", mark = 3 })
            S.Picture(p)
            local there = p.picture and p.picture.shows and p.picture.edge:IsShown()
            t:ok(there, "a picture in its thin ring")
            if not there then return end
            local r, g, b = p.picture.edge:GetVertexColor()
            local x, y, z = Q.Color("red")
            t:ok(math.abs(r - x) + math.abs(g - y) + math.abs(b - z) < 0.05, "ten levels over yours: red")
            -- (26.53.264: by the name until then. Every sign has its corner, on nameplates and here alike.)
            local q, plan = p.square, p.square.plan
            t:ok(q.disc:IsShown() and q.level:IsShown() and select(2, q.level:GetPoint(1)) == q, "the level in its bubble on the picture")
            t:ok(plan.level.y < plan.picture.y and (plan.level.x < plan.picture.x) == p.lay.right, "at the lower corner next to the bars")
            t:near(select(4, p.name:GetPoint(1)), p.lay.x, 0.01, "and the name has the whole of its line")
            C.Set("target", "level", false); ns.unitFrames.Dress(p, "target", 1); S.Square(p, { level = 50, mine = 40, range = 8, class = "normal", mark = 3 })
            t:ok(not q.disc:IsShown() and q.text == "", "Level off: no bubble")
            C.Set("target", "level", true); C.Set("target", "picture", "none"); ns.unitFrames.Dress(p, "target", 1); S.Picture(p)
            S.Square(p, { level = 50, mine = 40, range = 8, class = "normal", mark = 3 })
            t:ok(not q.disc:IsShown() and select(2, q.level:GetPoint(1)) == p and select(4, p.name:GetPoint(1)) > p.lay.x, "no picture: before the name")
            C.Set("target", "picture", "still"); ns.unitFrames.Dress(p, "target", 1); S.Picture(p)
            S.Square(p, { level = 50, mine = 40, range = 8, class = "normal", mark = 3 })
            t:ok(p.square.mark:IsShown() and p.square.plan.mark.y > p.square.plan.picture.y, "the raid mark at its picture's upper corner")
        end)
    end)
end)

ns:Register("test", "frames: the ring round a picture is whole pixels, two at least, as wide on every side, and measured again (26.53.213)", function(t)
    t:ok(Q.Line(30, 2) == 2 and Q.Line(66, 2) == 2 and Q.Line(97, 2) == 3 and Q.Line(12) == 1 and Q.Line(25) == 2, "two, three round a large one; a small bubble one")
    t:ok(Q.Disc(12) == 16 and Q.Disc(40) == 64 and Q.Disc(64) == 64 and Q.Disc(97) == 128 and Q.Disc(900) == 256, "the shape nearest to its size, never stretched while there's a larger")
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER")
    local p = Q.NewPicture(f)
    local function whole(v, k, msg) t:near(v * k, math.floor(v * k + 0.5), 0.001, msg) end
    for _, k in ipairs({ 0.64, 0.9, 1, 1.35, 1.8, 2.4 }) do
        for _, spec in ipairs({ { width = 200, high = 20, words = "above" }, { width = 220, high = 32, words = "in" }, { width = 90, high = 32, words = "above" } }) do
            spec.picture, spec.side, spec.power, spec.buffs = "still", "left", true, "off"
            local L = FD.Lay(spec, k, "clear")
            local msg = string.format("%d high at %.2f", spec.high, k)
            whole(L.side, k, msg .. ": the picture is whole pixels"); whole(L.pictureY, k, msg .. ": and stands on one")
            for _, square in ipairs({ false, true }) do
                Q.PictureSize(p, L.side, k); Q.Shape(p, square)
                local _, _, _, x, y = p.ground:GetPoint(1)
                local _, _, _, x2, y2 = p.ground:GetPoint(2)
                whole(x, k, msg .. ": so is the line")
                t:ok(x * k > 1.999 and x == -y and x == -x2 and x == y2, msg .. ": two or more, the same on every side")
            end
        end
    end
    Q.Shape(p, false)
    Q.PictureSize(p, 40, 1)
    local was = p.line
    Q.PictureSize(p, 40, 1.8)
    t:ok(was == 2 and math.abs(p.line * 1.8 - 2) < 0.001, "another scale: two pixels still, fewer units")
    Q.PictureSize(p, 100, 1)
    t:ok(p.line == 3 and p.edge.disc == 128 and (not p.cut or p.cut.disc == 128), "larger: three, and ring and picture by the same, larger shape")
    p.shows = "still"
    Q.Ring(p, "normal")
    t:ok(p.edge:IsShown() and select(2, p.still:GetPoint(1)) == p.ground and select(2, p.edge:GetPoint(1)) == p, "the ring within its size, the picture within the ring")
    f:Hide()
end)

ns:Register("test", "frames: your target's has the (o) and the raid mark at its picture's corners, and what to do with it in the name's line (26.53.253)", function(t)
    local UF, S, Q, FD = ns.unitFrames, ns.plateSlim, ns.plateSquare, ns.frameDraw
    local with = ns.tests.With
    with(Q, "Portrait", function() end, function() with(Q, "Seen", function() return true end, function()
        local p = UF.Draw(UIParent, "target", 1)
        local q = p.square
        local function use(side, picture, width, words)
            FD.Use(p, { look = "full", width = width or 180, high = 20, picture = picture, side = side, words = words or "above", power = true, cast = false })
            p.unit = "player"
            S.Place(p); S.Picture(p)
        end
        local function put(mark, todo, now)
            S.Square(p, { level = 50, mine = 40, range = 8, class = "normal", mark = mark })
            S.Marks(p, todo, now)
        end
        local KILL = { kind = "kill", label = "3/10" }
        local function spot(r) local _, on, _, x, y = r:GetPoint(1); return on, x, y end
        for _, side in ipairs({ "left", "right" }) do
            use(side, "still")
            put(3, KILL, "route")
            local middle = p.lay.pictureX + p.lay.side / 2
            local _, x, y = spot(q.now.ring)
            local _, mx, my = spot(q.mark)
            local bars = side == "left" and 1 or -1
            t:ok(q.now.ring:IsShown() and (x - middle) * bars > 0 and y > -p.lay.side / 2, side .. ": the (o) at the upper corner next to the bars")
            t:ok(q.mark:IsShown() and (mx - middle) * bars < 0 and math.abs(my - y) < 0.01, side .. ": the raid mark at the other")
            put(nil, KILL, "route")
            t:ok(select(2, spot(q.now.ring)) == x, side .. ": no mark: the (o) stays")
            t:ok(q.todo:IsShown() and q.count:GetText() == "3/10", side .. ": what to do with it, and how many")
            local _, rx = spot(q.right)
            t:near(rx + q.plan.far, p.lay.x + p.lay.w, 0.01, side .. ": at the end of the name's line")
            t:ok(p.name:GetWidth() <= p.lay.w - q.plan.far, side .. ": the name makes room for that")
            put(nil, nil, nil)
            t:ok(not q.now.ring:IsShown() and not q.todo:IsShown() and not q.mark:IsShown(), side .. ": nothing wanted: none")
        end
        use("left", "none")
        put(3, KILL, "route")
        local _, x = spot(q.now.ring)
        local _, mx = spot(q.mark)
        t:ok(x > mx and x < p.lay.x + p.lay.w and q.todo:IsShown(), "no picture: in the name's line, the (o) at its end")
        use("left", "none", 90)
        put(nil, KILL, "route")
        t:ok(q.now.ring:IsShown() and not q.todo:IsShown(), "a narrow one: the (o) alone")
        S.all[p] = nil
        p:Hide()
    end) end)
end)

ns:Register("test", "frames: only your target's and your focus' say what your quests want of them (26.53.253)", function(t)
    local UF, S, QM = ns.unitFrames, ns.plateSlim, ns.questMarks
    local with = ns.tests.With
    t:ok(UF.MARKED.target and UF.MARKED.focus and not UF.MARKED.party1 and not UF.MARKED.player, "those two")
    local said
    with(S, "Marks", function(_, todo, now) said = { todo, now } end, function() with(QM, "For", function() return "a mark", "route" end, function()
        UF.Marks({ unit = "party1", draw = {} })
        t:eq(said, nil, "one of your party: never asked")
        with(UF.MARKED, "nobody", true, function() UF.Marks({ unit = "nobody", draw = {} }) end)
        t:ok(said and said[1] == nil and said[2] == nil, "nobody there: none")
    end) end)
    t:ok(#QM.heard > 0, "and again when your quests or the route change")
end)

ns:Register("test", "frames: a moving picture is square, an elite's sign on its corner, and the bars stay (26.53.202)", function(t)
    local may = true
    local function stood(fn)
        with(Q, "Portrait", function() end, function() with(Q, "Seen", function() return true end, function() with(Q, "Model", function() return may end, function()
            with(Q, "Info", function() return 80, 79, "file", 0, 1, 0, 1 end, fn)
        end) end) end)
    end
    quiet(function() stood(function()
        Q.Forget()
        drawn("target", function(p)
            p.unit = "player"
            local function choose(kind) C.Set("target", "picture", kind); ns.unitFrames.Dress(p, "target", 1); S.Picture(p) end
            local function rest() return table.concat({ p.lay.x, p.lay.w, p.lay.high, p.lay.pictureX, p.lay.pictureY, p.picture:GetWidth() }, "|") end
            S.Square(p, { level = 50, mine = 40, range = 8, class = "elite" })
            choose("still")
            local pic, q = p.picture, p.square
            t:ok(not pic.square and pic.ring:IsShown() and not pic.edge:IsShown() and not pic.ground:IsShown() and not q.sign.pic:IsShown(), "Still: round, in the dragon")
            local was = rest()
            for _, gives in ipairs({ true, false }) do
                may = gives
                choose("moving")
                local msg = gives and "Moving" or "the game won't give the model"
                t:eq(pic.shows, gives and "moving" or "still", msg)
                t:ok(pic.square and pic.ground:IsShown() and pic.edge:IsShown() and not pic.ring:IsShown(), msg .. ": a square with a thin line, no dragon")
                t:near(pic:GetWidth(), p.lay.side, 0.01, msg .. ": as large as the round one")
                t:near((pic.edge:GetVertexColor()), (Q.Color("red")), 0.02, msg .. ": the line has the level's colour")
                local _, on, _, x = q.sign.pic:GetPoint(1)
                t:ok(q.sign.pic:IsShown() and on == q and x > q.plan.picture.x, msg .. ": an elite's small sign on the side away from the bars")
                t:ok(q.sign.pic:GetWidth() < 0.5 * pic:GetWidth(), msg .. ": small")
                t:ok(select(2, q.level:GetPoint(1)) == q and q.disc:IsShown(), msg .. ": the level at its corner of the picture")
                t:eq(rest(), was, msg .. ": bars and picture stand where they did")
            end
            C.Set("target", "side", "left"); choose("moving")
            t:ok(select(4, q.sign.pic:GetPoint(1)) < q.plan.picture.x, "the picture at the left: the other side")
            choose("none")
            t:ok(not pic:IsShown() and q.sign.pic:IsShown() and select(2, q.sign.pic:GetPoint(1)) == p, "no picture: the sign in the name's line")
            t:near(q.sign.pic:GetWidth(), (Q.Fit(80, 79, q.plan.sign.size)), 0.01, "in the size it has there")
            choose("still")
            t:ok(not pic.square and pic.ring:IsShown() and not pic.ground:IsShown() and not q.sign.pic:IsShown(), "Still again: round, in the dragon")
        end)
    end) end)
    Q.Forget()
end)

ns:Register("test", "frames: hidden health is handed on, never looked into", function(t)
    local HID = setmetatable({}, { __lt = function() error("compared") end, __le = function() error("compared") end, __add = function() error("added") end, __div = function() error("divided") end })
    local got = {}
    drawn("target", function(p)
        with(ns.plateThreat.bar, "Hidden", function(v) return rawequal(v, HID) end, function()
            with(ns.numbers, "Health", function(_, cur, max) got.cur, got.max = cur, max end, function()
                with(ns.numbers, "Percent", function(_, unit, cur) got.unit, got.share = unit, cur return true end, function()
                    t:runs("full", ns.unitFrames.Numbers, p, "target", HID, HID)
                    t:ok(rawequal(got.cur, HID) and rawequal(got.max, HID) and rawequal(got.share, HID) and got.unit == "target", "both to whoever writes them")
                    p.what, p.told = "amount", nil
                    t:runs("only what's left", ns.unitFrames.Numbers, p, "target", HID, HID)
                    t:ok(rawequal(got.cur, HID) and got.max == nil, "without the most")
                end)
            end)
        end)
    end)
end)

ns:Register("test", "frames: where an area of auras stands, and how it grows", function(t)
    local P = AR.Plan({ where = "top", size = 30, count = 8 }, 210, 50, 0, 12)
    t:ok(P.point == "BOTTOMLEFT" and P.rel == "TOPLEFT" and P.y == AR.GAP and P.right and not P.down, "above: from the left, upward")
    t:ok(P.line == 6 and P.deep == 62, "as many side by side as the frame is wide, in two lines")
    local Q2 = AR.Plan({ where = "top", size = 22, count = 8 }, 210, 50, 0, 12, P)
    t:eq(Q2.y, AR.GAP + 62 + AR.GAP, "a second area above goes over the first, however many that has")
    P = AR.Plan({ where = "bottom", size = 22, count = 16 }, 210, 50, 0, 12)
    t:ok(P.point == "TOPLEFT" and P.y == -(AR.GAP + 12) and P.down, "below: clear of the cast bar, downward")
    P = AR.Plan({ where = "right", size = 22, count = 8 }, 150, 46, 0, 0)
    t:ok(P.point == "TOPLEFT" and P.rel == "TOPRIGHT" and P.line == 4 and P.right, "at the right: two lines fit beside it")
    P = AR.Plan({ where = "left", size = 30, count = 4 }, 150, 42, 0, 0)
    t:ok(P.point == "TOPRIGHT" and not P.right and P.line == 4 and P.y == -6, "at the left: one line, in the middle, outward")
end)

ns:Register("test", "frames: which auras are asked for", function(t)
    local f, others = AR.Ask(true, "all")
    t:ok(f == "HARMFUL" and others == nil, "all debuffs")
    t:eq((AR.Ask(false, "mine")), "HELPFUL|PLAYER", "my buffs")
    local removes = { Curse = true, Poison = true }
    f, others = AR.Ask(true, "remove", removes, 2)
    t:ok(f == "HARMFUL" and others.includeDispelTypes == removes, "the kinds I take off")
    t:eq(AR.Ask(true, "remove", {}, 0), nil, "I take off none: none, never all of them")
    local list = { { icon = 1, kind = "Curse" }, { icon = 2, kind = "Magic", mine = true }, { icon = 3 } }
    local picked = AR.Pick(list, 5, "remove", removes)
    t:ok(#picked == 1 and picked[1].icon == 1, "drawn by Flow itself: the same rule")
    t:eq(#AR.Pick(list, 5, "mine"), 1, "and mine only")
end)

ns:Register("test", "frames: the kinds of debuff you remove are your class's, by the spells you know", function(t)
    local AC = ns.frameActs
    local druid = AC.Of("DRUID").dispels
    local function knows(...) local has = {}; for _, s in ipairs({ ... }) do has[s] = true end; return function(s) return has[s] == true end end
    local kinds, n = AC.Kinds(druid, knows("Remove Curse"))
    t:ok(n == 1 and kinds.Curse, "a druid with Remove Curse: curses")
    kinds, n = AC.Kinds(druid, knows("Remove Curse", "Cure Poison", "Abolish Poison"))
    t:ok(n == 2 and kinds.Poison, "and poison, counted once")
    kinds, n = AC.Kinds(druid, knows())
    t:ok(n == 0 and next(kinds) == nil, "none known: none")
    t:eq(select(2, AC.Kinds(nil, knows())), 0, "a class with no list: none")
end)

-- The game's container, stood in for: it notes what it's told.
local function box(told, refuse)
    return setmetatable({}, { __index = function(_, method)
        if method == refuse then return function() error("refused") end end
        return function(_, ...) told[#told + 1] = method; told[method] = { ... } end
    end })
end
ns:Register("test", "frames: the game fills an area; what it refuses is noted and Flow draws instead", function(t)
    local was, stats = AR.can, AR.stats
    AR.can, AR.stats = nil, { made = 0, refused = 0 }
    local told = {}
    local f = CreateFrame("Frame", nil, UIParent)
    f.unit = "target"
    local ok, err = pcall(function()
        with(AR, "NewBox", function() return box(told) end, function()
            local a = AR.New(f, true)
            AR.Dress(a, { debuffs = "top", debuffSize = 30, debuffCount = 4, debuffWhich = "mine" }, 210, 50, 0, 12)
            local opts = told.AddAuraGroup[3]
            t:ok(told.AddAuraGroup[2] == "HARMFUL|PLAYER" and opts.maxFrameCount == 4 and type(opts.initializeFrame) == "function", "told which, how many and how one looks")
            t:near(told.SetScale[1], 30 / AR.BASE, 0.001, "the size is the container's scale")
            t:eq(told.SetUnit[1], "target", "and whose")
            t:ok(AR.can and AR.stats.made == 1 and AR.stats.refused == 0, "one made, nothing refused. " .. tostring(AR.stats.why))
            AR.Dress(a, { debuffs = "bottom", debuffSize = 30, debuffCount = 8, debuffWhich = "all" }, 210, 50, 0, 12)
            t:ok(AR.stats.made == 1 and told.SetAuraGroupFilterString[2] == "HARMFUL" and told.SetAuraGroupMaxFrameCount[2] == 8, "changed: the same one, told again")
            AR.Again(a)
            t:ok(told.UpdateAllAuras ~= nil, "somebody else: the game looks again")
            AR.Dress(a, { debuffs = "off" }, 210, 50, 0, 12)
            t:ok(told.SetAuraGroupEnabled[2] == false and told.Hide and not a.on, "off: nothing of it is filled")
        end)
        with(AR, "NewBox", function() return box({}, "AddAuraGroup") end, function()
            local a = AR.New(f, false)
            AR.Dress(a, { buffs = "top", buffSize = 22, buffCount = 4, buffWhich = "all" }, 210, 50, 0, 0)
            t:ok(AR.can == false and a.box == nil and a.on and AR.stats.why:find("AddAuraGroup", 1, true), "refused: noted, and Flow draws that one")
            t:ok(table.concat(AR.Lines(), " "):find("filled by the game: no", 1, true), "the diagnostics say so")
        end)
    end)
    AR.can, AR.stats = was, stats
    f:Hide()
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: letters and colours are one choice for every bar", function(t)
    local heard = 0
    with(ST, "heard", { function() heard = heard + 1 end }, function()
        t:ok(ST.FontKey() == "game" and ST.Colour() == "class" and not ST.LeftOnly(), "Flow's own at first")
        t:ok(ST.Set("font", "narrow") and ST.FontKey() == "narrow" and heard == 1, "other letters, and everybody hears")
        ns.db.bars.font = "gone"
        t:eq(ST.FontKey(), "game", "letters there aren't any more: the game's")
        ST.Set("font", "game")
        t:eq(ns.db.bars.font, nil, "the first ones are saved as none")
        t:ok(not ST.Set("nothing", "x"), "there's no such choice")
        ST.Set("colour", "green")
        t:eq(ST.Colour(), "green", "chosen")
        -- (26.53.223: "Amounts" was one of these until "Health as"; whoever chose only what's left keeps it.)
        ns.db.bars.amount = "left"
        t:ok(ns.frameChoices.Renamed("both") == "amount" and ns.frameChoices.Renamed("full") == "full", "only what's left, chosen before: still that")
        ns.db.bars.amount = nil
        t:eq(ns.frameChoices.Renamed("both"), "full", "not chosen: all of it")
    end)
    for _, d in ipairs(ST.CHOICES) do
        local now, has = d.get(), false
        for _, o in ipairs(d.options()) do has = has or o[1] == now end
        t:ok(has and #d.options() >= 2, d.key .. ": what's chosen is among what's offered")
    end
end)

ns:Register("test", "click: every choice on the unit frames' page does what it says", function(t)
    local UF, P, back = ns.unitFrames, ns.editPanes, ns.tests.HudWas()
    local picked, more = PG.picked, PG.more
    local screen = ns.db.screen or {}
    ns.db.screen = screen
    local KEPT, saved = { "unitFrames", "unitFrameHideGame", "unitFrameShow", "unitFrameText", "unitFrameLocked", "unitFramePlaces" }, {}
    for _, k in ipairs(KEPT) do saved[k], screen[k] = screen[k], nil end
    local own = { Q.Portrait, Q.Model }
    Q.Portrait, Q.Model = function() end, function() return true end
    local ok, err = pcall(quiet, function()
        PG.Open("target")
        t:ok(P.Shown("unitframes") and PG.Shown() and not ns.plateThreat.sample.Shown(), "opened at the unit frames, the nameplates away")
        local function click(pool, match, what)
            for i = 1, pool.n do
                if match(pool[i]) then t:runs("a click on " .. what, pool[i]:GetScript("OnClick"), pool[i]) return end
            end
            t:ok(false, "not there: " .. what)
        end
        local function tick(key) click(PG.page.ticks, function(c) return c.def.key == key end, key) end
        local function choose(key, v) click(PG.page.radios, function(c) return c.def.key == key and c.option[1] == v end, key .. " " .. tostring(v)) end
        tick("frames")
        t:ok(UF.Enabled(), "Use these unit frames")
        tick("show")
        t:ok(not UF.Shows("target"), "this frame: off")
        choose("width", 120)
        local L = PG.page.samples.target.draw.lay
        t:near(L.width - L.taken, 120, 0.01, "Width: its bars', on the sample at once")
        t:ok(L.taken > 40 and math.abs(PG.page.samples.target:GetWidth() - L.width) < 0.01, "and the picture beside them")
        choose("picture", "moving")
        local pic = PG.page.samples.target.draw.picture
        t:ok(pic and pic.shows == "moving" and pic.square and pic.ground:IsShown() and not pic.ring:IsShown(), "Picture, Moving: square on the sample")
        choose("picture", "still")
        t:ok(pic.shows == "still" and not pic.square and not pic.ground:IsShown(), "Still: round")
        choose("debuffs", "off")
        t:ok(not PG.page.samples.target.areas[1].on, "no debuffs")
        choose("debuffs", "left")
        t:ok(PG.page.samples.target.areas[1].on and PG.page.samples.target.areas[1].icons[1]:IsShown(), "debuffs at the left, made-up ones")
        choose("words", "in")
        t:eq(PG.page.samples.target.draw.lay.nameY, false, "the name in the bar")
        local few = #PG.Rows()
        t:runs("More", PG.page.moreButton:GetScript("OnClick"), PG.page.moreButton)
        t:ok(#PG.Rows() > few, "More: the rest of them")
        tick("power")
        t:eq(C.Get("target", "power"), false, "Power: off")
        tick("casting")
        t:ok(S.Casting(PG.page.samples.target.draw), "the sample casts")
        screen.unitFramePlaces = { target = { scale = 1.5 } }
        t:ok(not PG.page.undo:IsShown(), "nothing to undo yet")
        local asked
        ns.tests.With(ns.menu, "Open", function(_, list) asked = list end, function() t:runs("Reset to default", PG.page.reset:GetScript("OnClick"), PG.page.reset) end)
        t:ok(asked and asked[1].text == "Reset Target?" and asked[3].text:find("place stays", 1, true) and C.Get("target", "width") == 120, "it asks, and says what goes")
        if asked then t:runs("yes", asked[4].func) end
        t:ok(C.Get("target", "width") == C.FIRST.target.width and C.Get("target", "power") == true and UF.Sizes("target").target == false, "all of it is Flow's default, its size too")
        t:ok(PG.page.undo:IsShown(), "and there's an Undo")
        t:runs("Undo", PG.page.undo:GetScript("OnClick"), PG.page.undo)
        t:ok(C.Get("target", "width") == 120 and C.Get("target", "power") == false and C.Get("target", "debuffs") == "left" and UF.Sizes("target").target == 1.5, "every bit of it is back")
        t:ok(not PG.page.undo:IsShown(), "once")
        local _, copy = nil, PG.CopyRows()[2]
        t:runs("Copy from", copy.func)
        t:ok(PG.page.undo:IsShown() and C.Get("target", "width") ~= 120, "a copy can be undone too")
        PG.Closed(); PG.Fill()
        t:ok(not PG.page.undo:IsShown(), "until the window is closed")
        screen.unitFramePlaces = nil
        local tabs = PG.page.tabs.tabs
        t:ok(tabs.all and tabs.focus and tabs.party, "a tab for each, and one for all")
        t:runs("the tab You", tabs.player:GetScript("OnClick"), tabs.player, "LeftButton")
        t:ok(PG.picked == "player" and PG.page.samples.player:IsShown() and not PG.page.samples.target:IsShown(), "your own")
        PG.Pick("all")
        t:ok(PG.page.samples.player:IsShown() and PG.page.samples.target:IsShown() and not PG.page.reset:IsShown(), "All: you and your target")
        choose("colour", "green")
        t:eq(ST.Colour(), "green", "what every bar shares")
        tick("hide", "units")
        t:ok(not UF.StockHidden(), "Hide the game's own: off")
        tick("amount")
        t:ok(C.Get("player", "numbers") == "totalpercent" and C.Get("party", "numbers") == "totalpercent", "Health as: a tick off, for every frame")
        t:eq(PG.page.samples.player.draw.what, "ends", "the total is never alone: the amount is before it")
        tick("total")
        t:ok(C.Get("player", "numbers") == "percent" and PG.page.samples.player.draw.what == "percent", "the percent alone")
        tick("percent")
        t:ok(C.Get("player", "numbers") == "none" and PG.page.samples.player.draw.what == "", "none")
        tick("amount"); tick("percent")
        t:ok(C.Get("player", "numbers") == "pair" and PG.page.samples.player.draw.what == "apart", "the amount and the percent")
        choose("line", "0")
        local p = PG.page.samples.player.draw
        t:eq(p.lay.edge, 0, "no line round the bars")
        choose("line", "2")
        t:near(p.lay.edge, 2 / p.k, 0.001, "two pixels of the screen, on the sample at once")
        -- (As high as it would be without: at the size the sample has now, which goes by the room the page has for it.)
        local high = FD.Lay(C.Spec("player"), p.k, S.Gap(), nil, 0).high
        t:near(p.lay.high - high, 2 * (p.lay.gap - S.Px(1, p.k)), 0.01, "within the frame's height: only what's between the bars changes it, twice: power and cast")
        t:ok(p.black:IsShown() and math.abs(p.black:GetWidth() - p.lay.w - 4 / p.k) < 0.01, "black, round all of them")
        choose("line", "1")
        t:eq(ns.db.bars.line, nil, "the first choice is saved as none")
        click(PG.page.ticks, function(c) return c.def.of == "party" end, "Your party")
        t:ok(not UF.Shows("party") and UF.Shows("pet") and PG.page.tabs.tabs.party.item.dim, "which frames stand: a tick each, and the tab of one that doesn't is grey")
        tick("lock")
        t:ok(UF.Locked(), "Lock them")
        local rows
        ns.tests.With(ns.menu, "Open", function(_, list) rows = list end, function() t:runs("Default places", PG.page.first:GetScript("OnClick"), PG.page.first) end)
        screen.unitFramePlaces = { player = { scale = 1.3 } }
        t:ok(rows and #rows == 2 and screen.unitFramePlaces, "it asks first")
        if rows then rows[2].func() end
        t:eq(screen.unitFramePlaces, nil, "and then all are back")
        local tab = P.frame.tabs.tabs.plates
        t:runs("the tab Nameplates", tab:GetScript("OnClick"), tab, "LeftButton")
        t:ok(P.Shown("plates") and ns.plateThreat.sample.page:IsShown() and not PG.Shown(), "the other page")
        t:ok(not S.Casting(PG.page.samples.target.draw) and not S.Casting(PG.page.samples.player.draw), "nothing goes on running")
    end)
    Q.Portrait, Q.Model = own[1], own[2]
    for _, k in ipairs(KEPT) do screen[k] = saved[k] end
    C.Forget()
    PG.picked, PG.more = picked, more
    back()
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: the diagnostics say what the frames cost and what add-ons are told", function(t)
    local told = AR.told
    AR.told = {}
    t:runs("asking", AR.Tell, false)
    local ok, lines = pcall(ns.unitFrames.Lines)
    AR.told = told
    local all = ok and table.concat(lines, "\n") or ""
    t:ok(ok and all:find("Flow's frames drawn", 1, true) and all:find("filled by the game", 1, true) and all:find("told in a fight", 1, true), "the lines are there: " .. tostring(ok or lines))
end)

-- A cooldown that keeps what it's told. without: calls it hasn't got.
local function cooldown(without)
    local cd, text = { told = {} }, { told = {} }
    for _, name in ipairs({ "SetCountdownFont", "SetHideCountdownNumbers", "SetCountdownFormatter" }) do
        if name ~= without then cd[name] = function(_, v) cd.told[name] = v == nil and "nil" or v end end
    end
    cd.GetCountdownFontString = function() return text end
    text.ClearAllPoints = function() end
    text.SetPoint = function(_, point, to) text.told = { point, to } end
    return cd, text
end
-- The client's rule for numbers, as its documentation has it. empty: what it makes of a rule with no number in it.
local function ruler(empty)
    return function()
        local r = {}
        function r:SetBreakpoints(list) self.list = list end
        function r:FormatNumber(v)
            local rule
            for _, b in ipairs(self.list) do if v >= b.threshold then rule = b end end
            if rule.format == "" then return empty or "" end
            local c = rule.components and rule.components[1]
            return string.format(rule.format, math.floor(v / (c and c.div or 1) + 0.5))
        end
        return r
    end
end

ns:Register("test", "frames: a time on an icon fits in it, and there's none where it couldn't be read (26.53.241)", function(t)
    local IT = ns.iconTime
    t:eq(IT.Size(function(size) return size * 1.6 end), 11, "as large as they get")
    t:eq(IT.Size(function(size) return size * 2.5 end), 8, "a client's wider letters: smaller")
    t:eq(IT.Size(function() return 99 end), IT.LEAST, "never nothing")
    t:eq(IT.Size(function() return nil end), 11, "not measured yet")
    for _, s in ipairs(C.SIZES) do t:ok(IT.Shows("all", s[1], 2, 11), s[2] .. ": read on a large screen") end
    t:ok(not IT.Shows("all", 12, 0.9, 11) and not IT.Shows("short", 16, 0.9, 11), "tiny and small on a small one: none")
    t:ok(IT.Shows("short", 22, 0.9, 11) and not IT.Shows("none", 40, 2, 11), "medium is read; none is none")
    -- (In the client's own letters: what may stand there is never wider than the icon's picture.)
    local b = CreateFrame("Frame", nil, UIParent)
    AR.Parts(b)
    local text = b:CreateFontString(nil, "OVERLAY", IT.FONT)
    for _, words in ipairs({ "46", "89", "3m", "59m", "23h" }) do
        text:SetText(words)
        local wide = ns.api.Safe(text:GetStringWidth())
        t:ok(wide == nil or wide <= AR.BASE - 2, words .. " in an icon: " .. tostring(wide))
    end
    t:ok(b.count:GetPoint(1) == "TOPRIGHT", "how many: up there, clear of the time")
    b:Hide()
end)

ns:Register("test", "frames: the client is told how to write a time, and where it can't its own words stay (26.53.241)", function(t)
    local IT = ns.iconTime
    local with = ns.tests.With
    with(IT, "Maker", function() return ruler() end, function()
        local cd, text = cooldown()
        IT.Put(cd)
        t:ok(cd.told.SetCountdownFont == IT.FONT and text.told[1] == "BOTTOM" and text.told[2] == cd, "its own letters, at the lower edge")
        IT.Show(cd, 30, 2)
        local rule = cd.told.SetCountdownFormatter
        t:ok(cd.told.SetHideCountdownNumbers == false and type(rule) == "table", "written by Flow's rule")
        t:ok(rule:FormatNumber(46) == "46" and rule:FormatNumber(175) == "3m" and rule:FormatNumber(2340) == "", "short ones; the long ones aren't there")
        IT.Set("all")
        IT.Show(cd, 30, 2)
        rule = cd.told.SetCountdownFormatter
        t:ok(rule:FormatNumber(2340) == "39m" and rule:FormatNumber(7200) == "2h", "all of them")
        IT.Set("none")
        IT.Show(cd, 30, 2)
        t:ok(cd.told.SetHideCountdownNumbers == true, "none")
        IT.Set("short")
        t:ok(ns.db.bars.times == nil, "the first choice is saved as none")
    end)
    wipe(IT.made)
    with(IT, "Maker", function() return ruler("0") end, function()
        local cd = cooldown()
        IT.Show(cd, 30, 2)
        t:ok(cd.told.SetCountdownFormatter == "nil" and cd.told.SetHideCountdownNumbers == false and IT.why.short ~= nil, "it writes something else than meant: the game's own words, and it's noted")
    end)
    wipe(IT.made)
    local refused, last = IT.refused, IT.last
    with(IT, "Maker", function() return nil end, function()
        t:runs("a client without the rule", IT.Show, cooldown(), 30, 2)
        t:runs("or without the call", IT.Show, cooldown("SetHideCountdownNumbers"), 30, 2)
        t:runs("or without letters", IT.Put, cooldown("SetCountdownFont"))
    end)
    IT.refused, IT.last = refused, last
end)

ns:Register("test", "frames: every icon of an area follows the choice and the size, the game's own too (26.53.241)", function(t)
    local IT, with = ns.iconTime, ns.tests.With
    local seen = {}
    with(IT, "Show", function(cd, size) seen[cd] = size end, function()
        quiet(function()
            drawn("target", function(p)
                local a = AR.New(p, true, true)
                AR.Dress(a, { debuffs = "top", debuffSize = 30, debuffCount = 8 }, 210, 50, 0, 0)
                AR.Sample(a, 3)
                t:ok(#a.times == 3 and seen[a.icons[3].cd] == 30, "each as it's made")
                local b = CreateFrame("Frame", nil, p)
                AR.GameIcon(true, p, a)(b)
                t:eq(seen[b.cd], 30, "one the game asked for")
                wipe(seen)
                AR.Dress(a, { debuffs = "top", debuffSize = 16, debuffCount = 8 }, 210, 50, 0, 0)
                t:ok(seen[a.icons[1].cd] == 16 and seen[b.cd] == 16, "another size: all of them told")
                AR.Sample(a, 0)
                b:Hide()
            end)
        end)
    end)
end)
