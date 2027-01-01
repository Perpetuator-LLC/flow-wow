-- Self-tests for the letters in a unit frame's bars (26.53.285): one size at any height, whoever is in it (Modules/Frames/Draw.lua, FD.LETTERS).
-- Same harness as Modules/Tests.lua; the frames stand in Tests/FramesBack.lua's world.

local _, ns = ...
local with, world = ns.tests.With, ns.tests.FrameWorld
local C, FD, FX, UF, S, SM, ST = ns.frameChoices, ns.frameDraw, ns.frameExtra, ns.unitFrames, ns.plateSlim, ns.frameSample, ns.style

-- fn(w, size) in the frames' world, as somebody without lines of their own; size[text]: how large its letters were made last.
local function written(fn)
    local size, letters = {}, ST.Letters
    with(FX, "Mana", function() end, function() with(ST, "Letters", function(text, high, ...) size[text] = high; return letters(text, high, ...) end, function()
        world(function(w) fn(w, size) end)
    end) end)
    C.Forget()
end
-- Every text in its bars that shows, with how large it should be: health's always the same, power's and a cast's by their own bar.
local function each(p, fn)
    local power, cast = FD.Letters(p.lay.powerLeast or 0), FD.Letters(p.lay.cast)
    for text, size in pairs({ [p.nums.health] = FD.LETTERS, [p.nums.percent] = FD.LETTERS, [p.pows.health] = power, [p.pows.percent] = power, [p.spell] = cast, [p.right] = cast }) do
        if text:IsShown() then fn(text, size) end
    end
end

ns:Register("test", "frames letters: power's and a cast's have a pixel over and under, and never shrink in a higher bar (26.53.289)", function(t)
    local k = 1.8                                 -- (as on the picture it was measured on: 4K, the game's scale at 0.64)
    for _, h in ipairs(C.Field("high").options) do
        local L = FD.Lay({ width = 200, high = h[1], picture = "none", words = "above", power = true, powerText = "full", cast = "in" }, k, "clear", nil, 1 / k, { squeeze = 1 })
        for _, bar in ipairs({ "power", "cast" }) do
            local size = FD.Letters(L[bar == "power" and "powerLeast" or "cast"])
            -- (The numbers with their black edge, and how far over the middle they stand.)
            local high, over = size * 0.74 * k + 2, size * 0.06 * k
            t:ok((L[bar] * k - high) / 2 - over >= 1, h[1] .. " high: " .. bar .. ", letters " .. size .. " in " .. L[bar] * k .. " pixels")
        end
    end
    local last = 0
    for bar = 8, 30, 0.5 do t:ok(FD.Letters(bar) >= last and FD.Letters(bar) <= FD.LETTERS, "a bar " .. bar .. " high"); last = FD.Letters(bar) end
end)

ns:Register("test", "frames letters: one size at any height, with power or without, whatever line comes or goes (26.53.285)", function(t)
    written(function(w, size)
        local cur, max = 30, 100
        with(UF, "Power", function() return cur, max end, function()
            C.Set("player", "numbers", "full"); C.Set("player", "powerText", "full"); C.Set("player", "width", 240)
            local low                                          -- (how high the bar of one with power is, at the height before)
            for _, h in ipairs({ { 12 }, { 20 }, { 40 } }) do
                C.Set("player", "high", h[1])
                cur, max = 30, 100
                UF.Apply()
                local f = w.frames.player
                local p, said = f.draw, h[1] .. " high, "
                local function look(how)
                    local n = 0
                    each(p, function(text, want) n = n + 1; t:eq(size[text], want, said .. how) end)
                    t:ok(n >= 2, said .. how .. ": there are words")
                end
                look("with power")
                local health = p.lay.health
                t:ok(not low or health > low, said .. "a higher bar than the one before")
                low = health
                p.has.mana, p.has.combo = true, true
                S.Place(p)
                look("with a druid's mana and combo points")
                p.has.mana, p.has.combo = nil, nil
                S.Place(p)
                local now = GetTime() * 1000
                S.Cast(p, { name = "Shadow Bolt", start = now, finish = now + 2000, locked = false })
                ns.frameSqueeze.Settle(p)
                look("casting")
                S.CastOver(p); ns.frameSqueeze.Settle(p)
                cur, max = 0, 0
                f.listen:GetScript("OnEvent")(f.listen, "UNIT_MAXPOWER", "player")
                t:ok(p.lay.health > health, said .. "without power its bar is higher")
                look("without power")
            end
        end)
    end)
end)

ns:Register("test", "frames letters: in the middle of the bar, both ends on one line, and never in a box too low for them (26.53.285)", function(t)
    written(function(w, size)
        C.Set("player", "numbers", "full"); C.Set("player", "powerText", "full"); C.Set("player", "width", 240)
        for _, h in ipairs({ 12, 20, 40 }) do
            C.Set("player", "high", h)
            UF.Apply()
            local p = w.frames.player.draw
            for _, texts in ipairs({ { p.nums, p.health }, { p.pows, p.power } }) do
                for key, side in pairs({ health = "LEFT", percent = "RIGHT" }) do
                    local text = texts[1][key]
                    local point, on, other, _, y = text:GetPoint(1)
                    t:ok(point == side and on == texts[2] and other == side, h .. " high: " .. key .. " at its end of its own bar")
                    t:near(y or 0, 0, 0.01, h .. " high: " .. key .. " in the middle of it")
                    t:ok(text:GetHeight() >= size[text], h .. " high: " .. key .. " has the room")
                end
            end
        end
    end)
end)

ns:Register("test", "frames letters: a narrow bar has fewer numbers, not smaller ones, and a low power bar none of health's (26.53.285)", function(t)
    written(function(w, size)
        C.Set("player", "numbers", "full"); C.Set("player", "powerText", "full"); C.Set("player", "picture", "none")
        local had
        for _, wide in ipairs({ 240, 120, 70 }) do
            C.Set("player", "width", wide)
            UF.Apply()
            local p = w.frames.player.draw
            each(p, function(text, want) t:eq(size[text], want, wide .. " wide") end)
            t:ok(p.what ~= "", wide .. " wide: a number")
            had = had or p.what
            if wide == 70 then t:ok(p.what ~= had and p.less ~= nil, "the narrowest: some left out, and the page says which") end
        end
        -- The name in the bar: the amount stands in the power bar, where that's high enough for words.
        C.Set("player", "width", 240); C.Set("player", "words", "in"); C.Set("player", "powerText", "none")
        for _, h in ipairs({ { 12, false }, { 32, true } }) do
            C.Set("player", "high", h[1])
            UF.Apply()
            local p = w.frames.player.draw
            t:eq(select(2, p.nums.health:GetPoint(1)) == p.power, h[2], h[1] .. " high: health's amount in the power bar")
        end
    end)
end)

ns:Register("test", "frames letters: a sample says what the real frame says, as large beside its bars (26.53.285)", function(t)
    written(function(w, size)
        C.Set("player", "numbers", "full"); C.Set("player", "powerText", "full")
        for _, h in ipairs({ 12, 26, 40 }) do
            C.Set("player", "high", h)
            UF.Apply()
            local p = w.frames.player.draw
            for _, scale in ipairs({ 1, 0.6 }) do
                local s = SM.New(UIParent, "player", 1)
                SM.Put(s, scale, false)
                t:ok(s.draw.what == p.what and s.draw.powered == p.powered, h .. " high: the same numbers, at " .. scale)
                t:ok(size[s.draw.nums.health] == size[p.nums.health] and size[s.draw.pows.health] == size[p.pows.health], h .. " high: as large")
                t:near(s.draw.lay.side, s.draw.lay.high, 1, h .. " high: its picture as high as all of it")
                SM.Drop(s)
            end
        end
    end)
end)
