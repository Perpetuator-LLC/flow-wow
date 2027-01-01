-- Self-tests for the width of a unit frame, which is its bars' (26.53.280): Modules/Frames/Widths.lua, Draw.lua's layout, Choices.lua and what
-- Ties.lua does for it. Same harness as Modules/Tests.lua; the frames stand in Tests/FramesBack.lua's world.

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local C, FD, FW, T, UF, PG = ns.frameChoices, ns.frameDraw, ns.frameWidths, ns.ties, ns.unitFrames, ns.framePage

-- As FD.Lay had it until then: the width was the whole frame's. -> where the bars begin, how wide they are, all of it, the picture
local function before(spec, width, high, k)
    local side = math.floor(math.min(high, width * 0.4) * k + 0.001) / k
    local taken = spec.picture ~= "none" and side + 4 or 0
    return spec.side == "right" and 0 or taken, width - taken, width, side
end
local function lay(spec, k, edge) return FD.Lay(spec, k, ns.plateSlim.Gap(), nil, edge or 0) end

ns:Register("test", "frames width: the bars are as wide as chosen at any height, whatever the picture (26.53.280)", function(t)
    for _, k in ipairs({ 1, 1.8, 2.25 }) do
        for _, picture in ipairs({ "none", "still", "moving" }) do
            for _, side in ipairs({ "left", "right" }) do
                local said, last = k .. " " .. picture .. " " .. side .. " ", 0
                for _, h in ipairs(C.Field("high").options) do
                    local L = lay({ width = 150, high = h[1], picture = picture, side = side, words = "above", power = true }, k)
                    t:near(L.w, 150, 0.001, said .. h[1] .. ": the bars")
                    if picture == "none" then
                        t:ok(L.width == 150 and L.x == 0 and L.taken == 0, said .. h[1] .. ": nothing beside them")
                    else
                        t:ok(L.side > last and math.abs(L.side - L.high) < 1.01 / k, said .. h[1] .. ": a picture as large as the frame is high")
                        t:near(L.width, 150 + L.side + FD.APART, 0.001, said .. h[1] .. ": and the frame wider by it")
                        t:near(side == "left" and L.x - L.side or L.pictureX - L.w, FD.APART, 0.001, said .. h[1] .. ": beside the bars")
                        last = L.side
                    end
                end
            end
        end
    end
    t:ok(FW.By("CENTER", 40, 60) == -10 and FW.By("LEFT", 40, 60) == -20 and FW.By("TOPRIGHT", 40, 60) == 0, "a larger picture at the left: the frame grows to the left")
    t:ok(FW.By("CENTER", -40, -60) == 10 and FW.By("BOTTOMLEFT", -40, -60) == 0 and FW.By("RIGHT", -40, -60) == 20, "at the right: to the right")
    t:ok(FW.By("CENTER", 50, -50) == 50 and FW.By("CENTER", 0, 50) == -25, "from one side to the other, and one that wasn't there")
end)

ns:Register("test", "frames width: every kind of frame looks as it did, once its width is carried over (26.53.280)", function(t)
    local screen = ns.db.screen
    local ok, err = pcall(function()
        for _, c in ipairs({ { "none", "left" }, { "still", "left", 240 }, { "moving", "right", 90, 40 }, { "still", "right", 150, 12 }, { "still", "left", 70, 40 }, { "still", "right", nil, 32 }, { "moving", "left" } }) do
            local places, look = {}, {}
            for _, kind in ipairs(C.KINDS) do look[kind.key] = { picture = c[1], side = c[2], width = c[3], high = c[4] } end
            ns.db.screen = { unitFrameLook = look }
            C.Forget()
            t:ok(FW.Carry(function(unit) places[unit] = places[unit] or {}; return places[unit] end), "carried over")
            local k = ns.barParts.PixelsOf(UIParent) * UF.SizeNow("player")
            for _, kind in ipairs(C.KINDS) do
                local key = kind.key
                local said = key .. " " .. c[1] .. " " .. c[2] .. " " .. tostring(c[3]) .. " " .. tostring(c[4])
                local spec = C.Spec(key)
                local edge = ns.barParts.Edge(ns.style.Line(), k)         -- (inside of the bars' width)
                local L = lay(spec, k, edge)
                local x, w, width, side = before(spec, c[3] or FW.WAS[key] or C.First(key, "width"), L.high, k)
                -- (As good as the default one: that, and less than a unit beside it.)
                local near = ns.db.screen.unitFrameLook[key].width and 0.01 or FW.NEAR
                t:near(L.w + 2 * edge, w, near, said .. ": its bars")
                t:near(L.width, width, near, said .. ": all of it")
                t:near(L.x - edge, x, 0.01, said .. ": where they begin")
                if c[1] ~= "none" then t:near(L.side, side, 0.01, said .. ": its picture") end
            end
            local now = ns.db.screen.unitFrameLook.party.width
            t:ok(not FW.Carry(error) and ns.db.screen.unitFrameLook.party.width == now, "and only once")
        end
        -- Nothing chosen: nothing written down. (With Flow Cast Bar on your own is lower, and its picture smaller: its bars were longer.)
        for _, on in ipairs({ false, true }) do
            with(ns.castBar, "Ticked", function() return on end, function()
                ns.db.screen = {}
                C.Forget()
                FW.Carry(function() return {} end)
                local own = ns.db.screen.unitFrameLook
                t:eq(next(own), on and "player" or nil, "as they come: the default width, which is the bars' too")
                t:eq(next(own, next(own)), nil, "and no other's")
                t:ok(not on or own.player.width > C.FIRST.player.width, "yours, without a cast bar in it")
            end)
        end
        C.Forget()
        -- A picture that was held small is as high as the frame from your next choice of a height or a picture on.
        ns.db.screen = { unitFrameLook = { target = { width = 90, high = 40 } } }
        C.Forget()
        FW.Carry(function() return {} end)
        t:ok(C.Most("target") and C.Spec("target").most == C.Most("target"), "held to what it was")
        C.Copy("target", "focus")
        t:eq(C.Most("focus"), C.Most("target"), "a copy is as the other")
        C.Set("target", "width", 120)
        t:ok(C.Most("target"), "another width: still")
        C.Set("target", "high", 32)
        t:eq(C.Most("target"), nil, "another height: as high as the frame")
    end)
    ns.db.screen = screen
    C.Forget()
    if not ok then error(err, 0) end
end)

-- A frame's bars on the screen: left, right. And all of it.
local function bars(f)
    local s, L = f:GetEffectiveScale() / UIParent:GetEffectiveScale(), f.draw.lay
    return (f:GetLeft() + L.x) * s, (f:GetLeft() + L.x + L.w) * s
end
local function whole(f)
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return f:GetLeft() * s, f:GetRight() * s
end
-- The frames with these choices and places from before, each joined as its handle would have it: only those of `kinds` (each one made and
-- placed takes its time). fn(frames)
local function standing(kinds, look, places, ties, fn)
    world(function(w)
        local d = ns.db.screen
        d.unitFrameShow = {}
        for _, kind in ipairs(C.KINDS) do d.unitFrameShow[kind.key] = kinds[kind.key] or false end
        d.unitFrameLook, d.unitFramePlaces, d.ties, d.buffStripLook = look, places, ties, { debuffs = "off" }
        C.Forget()
        with(UF, "Handle", function(unit, f) if f then T.pieces[unit] = { target = f, opts = { tie = UF.Tie(unit) } } end end, function()
            UF.Apply()
            fn(w.frames)
        end)
    end)
end
local function still(t, f, said, fn)
    local l, r = bars(f)
    local high = f:GetHeight()
    fn()
    local l2, r2 = bars(f)
    t:ok(math.abs(l - l2) < 0.1 and math.abs(r - r2) < 0.1, string.format("%s: its bars stand still: %.1f to %.1f, now %.1f to %.1f", said, l, r, l2, r2))
    return f:GetHeight() - high
end

-- From the middle of the screen: where it is, as wide as it was.
local function there(t, f, unit, from, to)
    local mid, l, r = (UIParent:GetWidth() or 0) / 2, whole(f[unit])
    t:ok(math.abs(l - mid - from) < 0.1 and math.abs(r - mid - to) < 0.1, string.format("%s: where it was and as wide: %.1f to %.1f, want %.1f to %.1f", unit, l - mid, r - mid, from, to))
    return l, r
end

ns:Register("test", "frames width: your own frame stays where it was, and its bars stand still as it grows (26.53.280)", function(t)
    for _, on in ipairs({ false, true }) do with(ns.castBar, "Ticked", function() return on end, function() standing({ player = true }, { player = { width = 240 } }, { player = { point = { "CENTER", "CENTER", -250, 20 }, looked = true } }, nil, function(f)
        local l = there(t, f, "player", -370, -130)
        t:ok(FW.Line(f):find("player %d+%.%d of 240%.0 %(picture left%)"), "the diagnostics say it: " .. FW.Line(f))
        t:ok(still(t, f.player, "you, higher", function() C.Set("player", "high", 40) end) > 10, "it is higher")
        t:ok(whole(f.player) < l - 10, "the picture at the left grew to the left")
        still(t, f.player, "you, low", function() C.Set("player", "high", 12) end)
        still(t, f.player, "you, no picture", function() C.Set("player", "picture", "none") end)
        still(t, f.player, "you, a picture at the right", function() C.Set("player", "picture", "still"); C.Set("player", "side", "right") end)
        still(t, f.player, "you, as it was", function() C.Set("player", "side", "left"); C.Set("player", "high", 26) end)
        t:near(whole(f.player), l, 0.1, "and exactly where it was")
    end) end) end
end)

ns:Register("test", "frames width: a party's frames stay, each under the one before, as they grow (26.53.280)", function(t)
    standing({ party = true }, { party = { picture = "still" } }, { party1 = { point = { "CENTER", "CENTER", -200, 100 } } }, nil, function(f)
        there(t, f, "party1", -275, -125)
        there(t, f, "party3", -275, -125)
        still(t, f.party1, "the first, higher", function() C.Set("party", "high", 32) end)
        still(t, f.party3, "and what's locked under it", function() C.Set("party", "high", 40) end)
        ns.db.screen.unitFramePlaces.party1 = nil
        C.Set("party", "width", 240)
        t:ok(whole(f.party1) >= 0, "in its default place at the screen's edge: on the screen, whatever grows")
    end)
end)

ns:Register("test", "frames width: your target and your focus the same, picture at the right, moved, made bigger and home again (26.53.280)", function(t)
    standing({ target = true, focus = true }, { target = { high = 40 }, focus = { picture = "none" } }, { focus = { scale = 1.2 } }, nil, function(f)
        local mid = (UIParent:GetWidth() or 0) / 2
        there(t, f, "focus", -408, -192)
        local _, r = there(t, f, "target", 195, 405)
        still(t, f.target, "your target, lower", function() C.Set("target", "high", 20) end)
        t:ok(select(2, whole(f.target)) < r - 10, "the picture at the right came nearer from the right")
        still(t, f.focus, "your focus, with a picture", function() C.Set("focus", "picture", "still") end)
        -- In your hand it gets another place: its bars stand still from there.
        f.target:ClearAllPoints()
        f.target:SetPoint("CENTER", UIParent, "CENTER", 200, 100)
        ns.db.screen.unitFramePlaces.target = { point = ns.PinToScreen(f.target, "CENTER") }
        UF.Sized("target")
        still(t, f.target, "your target, moved", function() C.Set("target", "high", 32) end)
        UF.SizeTo("target", 1.4)
        still(t, f.target, "and made bigger", function() C.Set("target", "high", 12) end)
        UF.Home("target")
        C.Reset("target")
        local a, b = whole(f.target)
        t:ok(math.abs((a + b) / 2 - mid - 300) < 0.1, "home again, as it comes: its default place")
    end)
end)

ns:Register("test", "frames width: what's locked under or over another as one of them grows (26.53.280)", function(t)
    standing({ player = true, pet = true }, { pet = { picture = "still", width = 120 } }, nil, { pet = { to = "player", side = "bottom", at = "l" } }, function(f)
        for _, at in ipairs({ "l", "c", "r" }) do
            local said = at .. ": "
            ns.db.screen.ties.pet = { to = "player", side = at == "c" and "top" or "bottom", at = at }
            UF.Apply()
            local l, r = whole(f.player)
            local pl, pr = whole(f.pet)
            t:ok(math.abs(at == "l" and pl - l or at == "r" and pr - r or pl + pr - l - r) < 0.1, said .. "lined up as before")
            still(t, f.pet, said .. "you grow, the pet", function() C.Set("player", "high", at == "c" and 26 or 40) end)
            still(t, f.pet, said .. "the pet grows", function() C.Set("pet", "high", at == "c" and 16 or 32) end)
        end
        still(t, f.pet, "your picture goes, the pet", function() C.Set("player", "picture", "none") end)
    end)
end)

ns:Register("test", "frames width: what stands at a frame's side makes room for a picture that grows there (26.53.280)", function(t)
    standing({ player = true, pet = true, target = true, targettarget = true }, { targettarget = { picture = "still", width = 120, side = "right" } }, nil, { targettarget = { to = "target", side = "left", at = "b" }, pet = { to = "player", side = "left", at = "c" } }, function(f)
        local G = ns.guides.TOUCH
        still(t, f.targettarget, "left of your target", function() C.Set("target", "high", 40) end)
        C.Set("player", "high", 40)
        local l = whole(f.player)
        local _, r = whole(f.pet)
        t:near(l - r, G, 0.3, "the pet at your left, beside your picture: as near as ever")
    end)
end)

ns:Register("test", "click: a width of your own among the usual ones on the unit frames' page (26.53.280)", function(t)
    local back, picked = ns.tests.HudWas(), PG.picked
    local ok, err = pcall(with, UF, "Apply", function() end, function()
        ns.db.screen.unitFrameLook = { target = { width = 168.67 } }
        C.Forget()
        PG.Open("target")
        local function row()
            local out, lit, hit = {}, nil, nil
            for i = 1, PG.page.radios.n do
                local c = PG.page.radios[i]
                if c.def.key == "width" then
                    out[#out + 1] = c.option[2]
                    if c.option[1] == C.Get("target", "width") then lit = c.option[2] end
                    if c.option[1] == 150 then hit = c end
                end
            end
            return table.concat(out, " "), lit, hit
        end
        local words, lit, hit = row()
        t:eq(words, "70 90 120 139 150 169 180 210 240", "the usual, the default and yours")
        t:eq(lit, "169", "yours is the one chosen")
        t:runs("another", hit:GetScript("OnClick"), hit)
        words = row()
        t:ok(C.Get("target", "width") == 150 and words == "70 90 120 139 150 180 210 240", "another: yours is gone from the row")
        t:ok(C.Field("width").tip:find("bars", 1, true) and C.Field("high").tip:find("picture grows", 1, true), "both say what they are")
        t:ok(not C.Set("target", "width", 5) and not C.Set("target", "width", 4000) and not C.Set("target", "width", "wide"), "no width that isn't one")
    end)
    PG.picked = picked
    back()
    if not ok then error(err, 0) end
end)
