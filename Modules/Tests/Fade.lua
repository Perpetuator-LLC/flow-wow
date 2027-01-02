-- Self-tests for an animation of the game's own on a frame Flow keeps out of sight (26.53.301, Fade.lua): "when I break a cast by jumping,
-- WoW's cast bar appears, shakes and fades away". Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With

-- A frame as the game draws it: while a group of its plays, its alpha is the animation's, whatever SetAlpha said, and GetAlpha doesn't tell.
-- fr:Drawn(at): how much of it is seen, `at` seconds into what plays. fr:Group(key, ends, { from, to, secs }, ...): one of its animations;
-- ends(fr): what the game does when it's over. on: a real frame to put it on, for what hangs something from it (the game takes no table for a frame).
local function made(alpha, on)
    local fr = on or {}
    fr.alpha, fr.shown, fr.groups = alpha or 1, true, {}
    function fr:GetAlpha() return self.alpha end
    function fr:SetAlpha(a) self.alpha = a end
    function fr:IsShown() return self.shown end
    function fr:IsVisible() return self.shown end
    function fr:Hide() self.shown = false end
    function fr:GetAnimationGroups() return unpack(self.groups) end
    function fr:Drawn(at)
        if not self.shown then return 0 end
        for _, g in ipairs(self.groups) do
            local t = at or 0
            for _, a in ipairs(g.on and g.list or {}) do
                if a.target == self and a.GetFromAlpha and t <= a.secs then return a.from + (a.to - a.from) * t / a.secs end
                t = t - a.secs
            end
        end
        return self.alpha
    end
    function fr:Group(key, ends, ...)
        local g = { list = {}, on = false, starts = {}, over = {} }
        for i, d in ipairs({ ... }) do
            local a = { from = d[1], to = d[2], secs = d[3], target = d.target or self, order = i }
            function a:GetTarget() return self.target end
            function a:GetOrder() return self.order end
            if not d.moves then                    -- (one that only moves it has no alphas)
                function a:GetFromAlpha() return self.from end
                function a:GetToAlpha() return self.to end
                function a:SetFromAlpha(v) self.from = v end
                function a:SetToAlpha(v) self.to = v end
            end
            g.list[i] = a
        end
        function g:GetAnimations() return unpack(self.list) end
        function g:GetParentKey() return key end
        function g:IsSetToFinalAlpha() return true end
        function g:Play() self.on = true; for _, fn in ipairs(self.starts) do fn(self) end end
        function g:Finish()
            self.on = false
            local last = self.list[#self.list]
            if last.target == fr and last.GetToAlpha then fr.alpha = last.to end
            if ends then ends(fr) end
            for _, fn in ipairs(self.over) do fn(self) end
        end
        self.groups[#self.groups + 1] = g
        return g
    end
    return fr
end
-- As the game's cast bar goes when a cast is broken off: a second in sight, then away, and hidden at the end; it shakes, and a part of it glows.
local function castBar(on)
    local fr, glow = made(nil, on), {}
    fr.hold = fr:Group("HoldFadeOutAnim", fr.Hide, { 1, 1, 1 }, { 1, 0, 0.3 })
    fr.shake = fr:Group("InterruptShakeAnim", nil, { 0, 0, 0.1, moves = true })
    fr.glow = fr:Group("InterruptGlowAnim", nil, { 0, 1, 0, target = glow }, { 1, 0, 1, target = glow })
    function fr:Break() self.hold:Play(); self.shake:Play(); self.glow:Play() end
    return fr
end
local function most(fr) return math.max(fr:Drawn(0), fr:Drawn(0.5), fr:Drawn(1), fr:Drawn(1.1), fr:Drawn(1.3)) end
-- A keeper over them. -> keeper, world (world.inFight)
local function keeper(frames)
    local w = { inFight = false }
    w.get = function(name) return frames[name] end
    w.fight = function() return w.inFight end
    w.hook = function(f, fn) local before = f.SetAlpha; f.SetAlpha = function(self, a) before(self, a); fn(self, a) end end
    w.plays = function(g, starts, ends) g.starts[#g.starts + 1] = starts; g.over[#g.over + 1] = ends end
    return ns.fade.New(w), w
end

ns:Register("test", "fade: an animation of the game's own can't show a frame that's away, not for one moment, and ends as ever", function(t)
    local bar = castBar()
    bar:Break()
    t:eq(most(bar), 1, "left alone: in sight while it plays")
    bar.hold:Finish()
    bar.shown = true
    local K, w = keeper({ Bar = bar })
    K.Set("x", { "Bar" }, true)
    w.inFight = true
    bar:SetAlpha(1)                                   -- (a cast begins: the game gives it its alpha)
    bar:Break()
    t:eq(most(bar), 0, "away, in a fight: nothing of it from the first moment to the last")
    t:ok(bar.hold.on and bar.shake.on and bar.glow.on, "and nothing is stopped")
    t:ok(bar.glow.list[1].to == 1 and bar.shake.list[1].from == 0, "what only moves it, or glows on a part of it, is left as it is")
    bar.hold:Finish()
    t:ok(not bar.shown, "at its end the game hides it, as ever")
    local said = K.Say("Bar")
    t:ok(said:find("2 animation(s) of its own kept at 0, tried to show it 1 time(s), last HoldFadeOutAnim, played to the end 1", 1, true) ~= nil, "the diagnostics say so: " .. said)
    w.inFight = false
    K.Set("x", {}, false)
    bar.shown = true
    bar:SetAlpha(1)
    bar:Break()
    t:eq(bar:Drawn(0.5), 1, "given back: in sight as it was")
    t:near(bar:Drawn(1.15), 0.5, 0.001, "and fading as it did")
    t:eq(bar.hold.list[2].to, 0, "to nothing")
end)

ns:Register("test", "fade: given back in a fight, in the middle of an animation: the rest of it is there", function(t)
    local bar = castBar()
    local K, w = keeper({ Bar = bar })
    K.Set("x", { "Bar" }, true)
    w.inFight = true
    bar:Break()
    K.Give("x")
    t:eq(bar:Drawn(0.5), 1, "in sight at once, in the fight")
    bar.hold:Play()
    t:eq(bar:Drawn(0.5), 1, "and the next time it plays")
    w.inFight = false
    K.Apply(true)
    t:eq(bar:Drawn(0.5), 1, "after it too")
    K.Set("x", { "Bar" }, true)
    t:eq(most(bar), 0, "asked away again: away")
end)

ns:Register("test", "fade: what an animation leaves a frame with is what it's given back with; a new one, or new ends, are kept too", function(t)
    -- The XP bar's container: it begins at nothing and fades in.
    local xp = made(0)
    local fadeIn = xp:Group("FadeInAnimation", nil, { 0, 1, 0.5 })
    local K, w = keeper({ XP = xp })
    K.Set("x", { "XP" }, true)
    fadeIn:Play()
    t:eq(xp:Drawn(0.4), 0, "it fades in: not seen")
    fadeIn:Finish()
    t:eq(xp.alpha, 0, "nor once it's over")
    local late = xp:Group("Late", nil, { 1, 0.5, 1 })
    for _ = 1, ns.fade.DEEP do K.Look() end
    late:Play()
    t:eq(xp:Drawn(0.2), 0, "one made since")
    late:Finish()
    fadeIn.list[1].to = 0.8                            -- (the game sets another end)
    fadeIn:Play()
    t:eq(xp:Drawn(0.5), 0, "one whose end the game has set anew")
    fadeIn:Finish()
    K.Set("x", {}, false)
    t:eq(xp.alpha, 0.8, "given back with what the last one would have left it")
    t:ok(fadeIn.list[1].from == 0 and fadeIn.list[1].to == 0.8 and late.list[1].from == 1 and late.list[1].to == 0.5, "and every end is the game's own")
    -- Given back in a fight while it fades in: it's over before the fight is.
    xp.alpha, fadeIn.list[1].to = 0, 1
    K.Set("x", { "XP" }, true)
    fadeIn:Play()
    w.inFight = true
    K.Give("x")
    fadeIn:Finish()
    t:eq(xp.alpha, 1, "in the fight it's there")
    w.inFight = false
    K.Apply(true)
    t:eq(xp.alpha, 1, "and stays there after it")
end)

ns:Register("test", "fade: animations it can't ask or set are told of, and the frame still goes and comes back", function(t)
    local a, b = castBar(), castBar()
    function a:GetAnimationGroups() error("not asked 301") end
    b.hold.list[1].SetFromAlpha = function() error("not set 301") end
    local K = keeper({ A = a, B = b })
    t:runs("away", K.Set, "x", { "A", "B" }, true)
    t:ok(a.alpha == 0 and b.alpha == 0, "both away")
    t:ok(K.Say("A"):find("not asked 301", 1, true) ~= nil and K.Say("B"):find("not set 301", 1, true) ~= nil, "what was refused is said")
    t:runs("and back", K.Give, "x")
    t:ok(a.alpha == 1 and b.alpha == 1 and b.hold.list[1].to == 1, "as they were")
end)

-- On the game's own kind of frame: that its animations can be asked, kept and given back here.
local real
ns:Register("test", "fade: a real frame's animation is kept at nothing and given back", function(t)
    if not real then
        real = CreateFrame("Frame", nil, UIParent)
        real:SetSize(1, 1)
        real:SetPoint("TOPLEFT")
        real.g = real:CreateAnimationGroup()
        real.g:SetToFinalAlpha(true)
        real.a = real.g:CreateAnimation("Alpha")
        real.a:SetDuration(1)
        real.a:SetOrder(1)
    end
    real:SetAlpha(1)
    real:Show()
    real.a:SetFromAlpha(1)
    real.a:SetToAlpha(0.5)
    local K = ns.fade.New({ get = function() return real end, fight = function() return false end, plays = ns.fade.Plays })
    K.Set("x", { "Real301" }, true)
    t:ok(real.a:GetTarget() == real, "the game says whose animation it is")
    t:ok(real.a:GetFromAlpha() == 0 and real.a:GetToAlpha() == 0, "both ends at nothing")
    real.g:Play()
    t:ok(real.a:GetFromAlpha() == 0 and real.a:GetToAlpha() == 0, "as it plays too")
    real.g:Stop()
    local said = K.Say("Real301")
    t:ok(said:find("1 animation(s) of its own kept at 0", 1, true) ~= nil and not said:find("failed", 1, true), "nothing refused: " .. said)
    K.Set("x", {}, false)
    t:near(real.a:GetFromAlpha(), 1, 0.01, "its start is back")
    t:near(real.a:GetToAlpha(), 0.5, 0.01, "its end too")
    t:near(real:GetAlpha(), 1, 0.01, "and the frame")
    real:Hide()
end)

-- Flow Cast Bar over a stand-in for the game's. fn(FC, g, bar). (A real frame: Flow Crafting Bar, once made, hangs under it.)
local stock
local function play(fn)
    if not stock then
        stock = CreateFrame("Frame", nil, UIParent)
        stock:SetSize(208, 12)
        stock:SetPoint("CENTER", UIParent, "CENTER", 0, -150)
    end
    local bar = castBar(stock)
    local K = keeper({ Bar301 = bar })
    ns.tests.CastPlay(function(FC, g)
        with(ns.fade, "Set", K.Set, function() with(ns.fade, "Give", K.Give, function()
            with(FC, "STOCK", { "Bar301" }, function() with(FC, "StockFrame", function() return bar end, function() fn(FC, g, bar) end) end)
        end) end)
    end)
end
ns:Register("test", "fall back: Flow Cast Bar breaks: the game's is there again, and a broken cast shows on it as ever", function(t)
    play(function(FC, g, bar)
        FC.Refresh()
        g.cast(2, 0)
        bar:Break()
        t:eq(most(bar), 0, "on: a cast broken off shows nothing of the game's")
        ns.fallBack.OnPurpose(function()
            with(FC, "Stretch", function() error("on purpose 301") end, function() ns.fallBack.Must("cast bar", FC.Look, GetTime()) end)
        end)
        t:ok(ns.fallBack.IsDown("cast bar"), "an error")
        t:eq(bar.alpha, 1, "the game's bar for the cast you're at")
        bar:Break()
        t:ok(bar:Drawn(0.5) == 1 and bar.shake.on, "broken off: it shows, and shakes")
    end)
end)

ns:Register("test", "cast bar: off, the game's doesn't stand there from a cast long over", function(t)
    play(function(FC, g, bar)
        FC.Refresh()
        g.stop()
        FC.SetOn(false)
        t:eq(bar:Drawn(), 0, "nobody casts: nothing to see")
        bar:SetAlpha(1)
        t:eq(bar:Drawn(), 1, "the next cast: the game shows it")
        FC.SetOn(true)
        t:eq(bar:Drawn(), 0, "on again: away")
        g.cast(2, 0)
        FC.SetOn(false)
        t:eq(bar:Drawn(), 1, "off in the middle of a cast: it's there for it")
    end)
end)
