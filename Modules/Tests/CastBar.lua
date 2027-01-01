-- Self-tests for Flow Cast Bar (Rotation/CastBar.lua, 26.53.272): the blue end in which the next press already counts, what waits, how a cast
-- ends, and the game's own bar going and coming back. Same harness as Modules/Tests.lua. The casts are the tests' own.

local _, ns = ...
local with = ns.tests.With

-- Flow Cast Bar on, with casts of the test's own. fn(FC, g): g.cast(secs, ago, o) begins one `ago` seconds back; g.move(secs) moves its end;
-- g.stop(): nothing is cast any more. g.gone: what was asked of the game's bar. (26.53.284: of that one only. Flow Unit Frames ask for theirs
-- each time your frame's cast bar changes, and with them on the tests took that for the cast bar going: here they always ask.)
local function play(fn)
    local FC, CL, SQ = ns.castBar, ns.castLine, ns.spellQueue
    local g, cast = { gone = {}, others = 0 }, nil
    local changed = ns.frameChoices.Changed
    ns.db.screen.castBar = { on = true }
    SQ.win = 0.4
    local stand = {
        { CL, "Read", function(c)
            if not cast then return false end
            c.unit, c.name, c.start, c.finish, c.channel, c.craft = "player", cast.name, cast.start, cast.finish, cast.channel, cast.craft
            return true
        end },
        { CL, "Hidden", function(v) return v == "hidden" end },
        { CL, "Timer", function(bar) if g.noTimer then error("no") end bar:SetMinMaxValues(0, 1) end },
        { CL, "Eased", function() end },
        { CL, "Duration", function() return { GetTotalDuration = function() if g.noTotal then error("not said") end return 2 end, GetRemainingDuration = function() return 1 end } end },
        { FC, "Icon", function() return 136041 end },
        { FC, "StockFrame", function() return nil end },
        { ns.fade, "Set", function(key, _, on)
            if key == "cast bar" then g.gone[#g.gone + 1] = on and "away" or "back" else g.others = g.others + 1 end
            return true
        end },
        { ns.fade, "Give", function(key) if key == "cast bar" then g.gone[#g.gone + 1] = "back" else g.others = g.others + 1 end return true end },
        { ns.frameChoices, "Changed", function(kind) ns.fade.Set("unitFrames", {}, true) return changed(kind) end },
        { ns.fade, "Again", function() return false end },
    }
    function g.cast(secs, ago, o)
        o = o or {}
        local s = GetTime() - (ago or 0)
        g.guid = o.guid or "g1"
        cast = { name = o.name or "Mend 259", start = s * 1000, finish = (s + secs) * 1000, channel = o.channel or false, craft = o.craft or false }
        SQ.busy = { kind = o.channel and "channel" or "cast", spell = cast.name, guid = g.guid, at = s, s = s, e = s + secs, gs = o.ready and s, ge = o.ready and s + o.ready }
        if o.hidden then cast.start, cast.finish, SQ.busy.s, SQ.busy.e = "hidden", "hidden", nil, nil end
        g.s = s
        FC.Start(g.guid, 1)
        return (FC.Shown())
    end
    function g.move(secs)
        cast.finish = cast.finish + secs * 1000
        SQ.busy.e = SQ.busy.e + secs
        FC.Moved()
        return (FC.Shown())
    end
    function g.stop() cast = nil end
    function g.blue() return select(3, FC.frame.bar:GetStatusBarColor()) > 0.6 end
    -- The blue end: its share of the whole bar.
    function g.share() local _, most = FC.frame.stretch:GetMinMaxValues(); return FC.frame.stretch:GetValue() / most end
    local function nest(i)
        local s = stand[i]
        if not s then return fn(FC, g) end
        with(s[1], s[2], s[3], function() nest(i + 1) end)
    end
    local ok, err = pcall(nest, 1)
    with(CL, "Read", function() return false end, FC.PutAway)
    if not ok then error(err, 0) end
end
ns.tests.CastPlay = play          -- (Tests/CastBatch.lua)

ns:Register("test", "cast bar: how long its blue end is", function(t)
    local L = ns.castBar.Length
    t:near(L("cast", "x", 10, nil, 0.4, 1.5), 0.4, 0.001, "as long as the window")
    t:near(L("cast", "x", 10, 9, 0.4, 2.5), 0.4, 0.001, "the global cooldown over before it: no matter")
    t:near(L("cast", "x", 10, 10.2, 0.4, 1.3), 0.2, 0.001, "a cast 0.2 s shorter than the global cooldown: it begins 0.2 s later")
    t:eq(L("cast", "x", 10, 10.5, 0.4, 1), 0, "half a second shorter: no press counts before it's over")
    t:near(L("cast", "x", 10, nil, 0.4, 0.3), 0.3, 0.001, "a cast shorter than the window: all of it")
    t:near(L("channel", "x", 10, 12, 0.4, 8), 0.4, 0.001, "a channel's own end, whatever the cooldown does")
    t:eq(L("channel", ns.spellQueue.LINE, 10, nil, 0.4, 20), 0, "fishing: none")
    t:eq(L("cast", "x", 10, nil, 0, 2), 0, "no window: none")
    t:near(L("cast", "x", nil, nil, 0.4, nil), 0.4, 0.001, "hidden times: the window")
    -- The same moment as on the buttons.
    for _, b in ipairs({ { kind = "cast", s = 0, e = 2, ge = 1.5 }, { kind = "cast", s = 0, e = 1.3, ge = 1.5 }, { kind = "channel", s = 0, e = 5, ge = 1.5 } }) do
        local long = L(b.kind, "x", b.e, b.ge, 0.4, b.e)
        for _, before in ipairs({ 0.05, 0.19, 0.3, 0.39, 0.41, 0.6 }) do
            t:eq(before <= long + 0.001, ns.spellQueue.Open(b, b.e - before, 0.4), b.kind .. " of " .. b.e .. " s, " .. before .. " s before its end")
        end
    end
end)

ns:Register("test", "cast bar: the blue end stands at its place, and the bar turns blue there", function(t)
    play(function(FC, g)
        g.cast(1.5, 0.5)
        local f = FC.frame
        t:ok(f:IsShown() and f.bar:IsShown(), "it shows")
        t:near(g.share(), 0.4 / 1.5, 0.001, "a cast of 1.5 s: over a quarter of it")
        t:ok(f.stretch:GetReverseFill() and f.line:IsShown() and not g.blue(), "at its right end, with its line, and the bar still amber")
        t:eq(f.name:GetText(), "Mend 259", "the spell's name")
        FC.Look(g.s + 1.05)
        t:ok(not g.blue(), "0.45 s before the end: amber")
        FC.Look(g.s + 1.15)
        t:ok(g.blue(), "0.35 s before the end: blue")
        g.cast(3, 0)
        t:near(g.share(), 0.4 / 3, 0.001, "a cast of 3 s: a smaller share")
        g.cast(0.3, 0)
        t:near(g.share(), 1, 0.001, "shorter than the window: all of it")
        -- (The global cooldown is read a moment after the start.)
        g.cast(1.3, 0)
        ns.spellQueue.busy.ge = g.s + 1.5
        FC.Look(g.s + 0.1)
        t:near(g.share(), 0.2 / 1.3, 0.001, "a cast shorter than the global cooldown: less, once that's known")
        g.cast(8, 0, { channel = true })
        t:ok(not f.stretch:GetReverseFill(), "a channel empties: its end is at the left")
        t:near(g.share(), 0.05, 0.001, "as long as the window there too")
        ns.db.screen.castBar.next = false
        g.cast(1.5, 0)
        FC.Look(g.s + 1.4)
        t:ok(not f.line:IsShown() and g.share() == 0 and not g.blue(), "unticked: none, and no blue")
    end)
end)

ns:Register("test", "cast bar: a hit that sets a cast back moves its blue end and says by how much", function(t)
    play(function(FC, g)
        g.cast(2, 1)
        local c = g.move(0.5)
        t:near(c.moved, 0.5, 0.001, "half a second")
        t:near(g.share(), 0.4 / 2.5, 0.001, "the blue end is a smaller share of a longer cast")
        t:eq(string.format(FC.Form(c.moved), 1.4), "+0.5  1.4s", "said by the seconds")
        t:near(g.move(0.5).moved, 1, 0.001, "twice: both")
        FC.Look(g.s + 2.5)
        t:ok(not g.blue(), "not blue where it would have been before")
        FC.Look(g.s + 2.7)
        t:ok(g.blue(), "but by the new end")
        g.cast(5, 1, { channel = true })
        t:eq(string.format(FC.Form(g.move(-0.5).moved), 2), "-0.5  2.0s", "a channel cut shorter")
        t:eq(FC.Form(0), "%.1fs", "nothing moved: the seconds alone")
    end)
end)

ns:Register("test", "cast bar: hidden times: the blue end is there, and nothing is compared", function(t)
    play(function(FC, g)
        local c = g.cast(2, 0, { hidden = true })
        t:eq(c.way, "game", "the game's timer moves it")
        t:near(g.share(), 0.2, 0.001, "the window of the whole, as the game says that")
        t:ok(FC.frame.line:IsShown(), "with its line")
        FC.Look(GetTime() + 1.9)
        t:ok(not g.blue(), "whether it's reached can't be known: amber")
        t:near(g.share(), 0.2, 0.001, "and it stays")
        g.noTotal = true
        g.cast(2, 0, { hidden = true })
        t:ok(not FC.frame.line:IsShown() and g.share() == 0 and FC.stats.refused ~= nil, "a game that won't say how long: none, and it's noted")
        g.noTotal, g.noTimer = nil, true
        g.cast(2, 0, { hidden = true, channel = true })
        t:ok(FC.frame.stretch:GetReverseFill(), "a hidden channel the game won't time fills up: its end is at the right")
    end)
end)

ns:Register("test", "cast bar: what waits stands at its end, and a press too early in grey", function(t)
    play(function(FC, g)
        local SQ = ns.spellQueue
        g.cast(2, 0)
        local m = FC.frame.mark
        t:ok(not m:IsShown(), "nothing pressed: nothing")
        with(SQ, "Wake", function() end, function()
            SQ.Pressed("Balm 259", g.s + 1, { icon = 136085 })
            t:ok(m:IsShown() and m.state == "early", "a second before the end: too early")
            SQ.Pressed("Balm 259", g.s + 1.8, { icon = 136085, who = "Ann" })
            t:ok(m:IsShown() and m.state == "queued", "in the blue: it waits")
            t:eq(m.name:GetText(), "Balm 259: Ann", "and on whom, when that's someone else")
            SQ.Began("Balm 259", g.s + 2.03, true)
            t:ok(not m:IsShown(), "gone as it goes off")
            g.cast(6, 0, { channel = true })
            SQ.Pressed("Balm 259", g.s + 3, { icon = 136085 })
            t:ok(not m:IsShown(), "a channel: a press cuts it short, nothing waits")
            SQ.Pressed("Balm 259", g.s + 5.8, { icon = 136085 })
            t:eq(m:IsShown() and m.state, "queued", "but in its blue end one does")
            FC.Set("next", false)
            SQ.Paint(g.s + 5.8)
            t:ok(not m:IsShown(), "unticked: none")
        end)
    end)
end)

ns:Register("test", "cast bar: it's looked at for the bar alone, with the buttons' own tick off", function(t)
    play(function(FC)
        local SQ = ns.spellQueue
        with(SQ, "On", function() return false end, function()
            t:ok(SQ.Watched(), "the cast bar wants it")
            FC.Set("next", false)
            t:ok(not SQ.Watched(), "neither: nothing is looked at")
        end)
    end)
end)

ns:Register("test", "cast bar: finished, interrupted and failed", function(t)
    play(function(FC, g)
        local f = FC.frame
        g.cast(2, 2); g.stop(); FC.OnStop(g.guid)
        f = f or FC.frame
        t:ok(f:IsShown() and f.bar:GetValue() > 1.99, "finished: full for a moment")
        FC.Look(GetTime() + FC.HOLD - 0.05)
        t:ok(f:IsShown(), "so a kept spell follows without a blink")
        t:ok(FC.Look(GetTime() + FC.HOLD + 0.01), "the game's bar is watched a little longer")
        t:ok(not f:IsShown() and FC.Shown() == nil, "then it's gone")
        t:ok(not FC.Look(GetTime() + 5), "and nothing runs any more")
        for _, order in ipairs({ { "OnInterrupted", "OnStop" }, { "OnStop", "OnInterrupted" } }) do
            g.cast(2, 1); g.stop()
            FC[order[1]](g.guid); FC[order[2]](g.guid)
            t:eq(f.name:GetText(), "Interrupted", order[1] .. " first: it says so")
            t:near(f.bar:GetValue(), 1, 0.1, "and stays where it was")
            t:ok(not f.line:IsShown(), "without the blue end")
        end
        FC.OnFailed(g.guid)
        t:eq(f.name:GetText(), "Interrupted", "the same told as a failure too: the first word stays")
        g.cast(2, 1)
        FC.OnFailed("another press")
        t:eq(f.name:GetText(), "Mend 259", "a press that came too early fails: not this cast")
        FC.OnFailed(nil)
        t:eq(f.name:GetText(), "Mend 259", "a failure that doesn't say whose: nothing")
        FC.OnFailed(g.guid)
        t:eq(f.name:GetText(), "Failed", "its own")
        g.cast(2, 0, { guid = "g2" })
        t:ok(f.name:GetText() == "Mend 259" and f.line:IsShown() and select(2, FC.Shown()) == nil, "the next cast takes its place")
    end)
end)

ns:Register("test", "cast bar: after an instant spell only when ticked, the whole global cooldown", function(t)
    play(function(FC, g)
        local now = GetTime()
        local b = { kind = "gcd", spell = "Shout 259", guid = "i1", gs = now, ge = now + 1.5 }
        ns.spellQueue.busy = b
        t:ok(not FC.Global(b) and FC.Shown() == nil, "off at first")
        FC.Set("instant", true)
        t:ok(FC.Global(b), "ticked: a bar")
        t:near(g.share(), 0.4 / 1.5, 0.001, "with the same blue end")
        t:eq(FC.frame.name:GetText(), "Shout 259", "and its name")
        FC.Look(now + 1.51)
        t:ok(select(2, FC.Shown()) ~= nil, "over with it")
        g.cast(3, 0)
        t:ok(not FC.Global(b) and FC.Shown().kind == "cast", "never in the place of a cast")
    end)
end)

ns:Register("test", "cast bar: the game's own goes while it's on and comes back", function(t)
    play(function(FC, g)
        FC.Refresh()
        t:eq(g.gone[#g.gone], "away", "on: out of sight")
        FC.SetOn(false)
        t:ok(g.gone[#g.gone] == "back" and g.others > 0, "off: back, whatever the unit frames ask after it")
        t:ok(not FC.frame:IsShown() and not FC.On() and not FC.Wants(), "and Flow's isn't there")
        local n = #g.gone
        FC.Refresh()
        t:eq(#g.gone, n, "off: the game's is left alone")
        FC.SetOn(true)
        t:eq(g.gone[#g.gone], "away", "on again")
    end)
end)

ns:Register("test", "cast bar: an error on purpose, and the game's bar is there", function(t)
    play(function(FC, g)
        ns.db.screen.unitFrameLook = { player = { cast = "under" } }
        ns.frameChoices.Forget()
        t:eq(ns.frameChoices.Spec("player").cast, false, "while it's on your own frame has none")
        FC.Refresh()
        g.cast(2, 0)
        ns.fallBack.OnPurpose(function()
            with(FC, "Stretch", function() error("on purpose 259") end, function()
                ns.fallBack.Must("cast bar", FC.Look, GetTime())
            end)
        end)
        t:ok(ns.fallBack.IsDown("cast bar"), "one error is enough")
        t:eq(g.gone[#g.gone], "back", "the game's own is back")
        t:ok(not FC.frame:IsShown() and not FC.On() and not FC.Wants(), "and Flow's gone")
        t:ok(FC.Ticked(), "your choice stays, for after a /reload")
        t:eq(ns.frameChoices.Spec("player").cast, "under", "your own frame has the cast bar you had chosen for it")
        FC.Refresh()
        t:ok(g.gone[#g.gone] == "back" and not FC.frame:IsShown(), "no choice hides the game's again")
    end)
end)

-- The keeper itself, with frames of the test's own: your frame is away for Flow Unit Frames, and the game's cast bar comes back.
ns:Register("test", "cast bar: the game's own is in sight again though Flow's unit frames keep theirs away, in a fight and locked to your frame too", function(t)
    local function frame(parent)
        local fr = { a = 1, own = false }
        function fr:SetAlpha(a) self.a = a end
        function fr:GetAlpha() return self.a end
        function fr:GetParent() return parent end
        function fr:SetIgnoreParentAlpha(on) self.own = on end
        function fr:IsIgnoringParentAlpha() return self.own end
        function fr:Seen() return self.a > 0 and (not parent or self.own or parent.a > 0) end
        return fr
    end
    for _, locked in ipairs({ false, true }) do
        local fight, you = false, frame()
        local bar = frame(locked and you or nil)
        local K = ns.fade.New({ get = function(n) return n == "You259" and you or n == "Bar259" and bar or nil end, fight = function() return fight end })
        local _, stay = ns.unitFrames.StockPlan({ player = true }, nil, nil, { "Bar259" })
        local words = locked and "locked to your frame: " or "on its own: "
        K.Set("unitFrames", { "You259" }, true, { deep = true, keep = stay })
        t:ok(not you:Seen() and bar:Seen(), words .. "Flow Cast Bar off: the game's is there")
        K.Set("cast bar", { "Bar259" }, true)
        t:ok(not bar:Seen(), words .. "on: away")
        fight = true
        K.Give("cast bar")
        t:ok(bar:Seen() and not you:Seen(), words .. "given back in a fight: in sight at once")
        fight = false
        for _ = 1, ns.fade.DEEP do K.Look() end
        t:ok(bar:Seen() and not you:Seen(), words .. "and it stays so after the fight")
    end
end)

ns:Register("test", "cast bar: off, a frame you took the cast bar out of stays without", function(t)
    play(function(FC)
        local C = ns.frameChoices
        ns.db.screen.unitFrameLook = { player = { cast = false } }
        C.Forget()
        FC.SetOn(false)
        t:ok(C.Get("player", "cast") == false and C.Spec("player").cast == false, "still out")
    end)
end)

ns:Register("test", "cast bar: a game frame that an animation shows is put out of sight again", function(t)
    local alpha, playing, stops, fight = 1, false, 0, false
    local fr = { IsPlaying = nil }
    function fr:SetAlpha(a) if not playing then alpha = a end end
    function fr:GetAlpha() return alpha end
    local group = {}
    function group:IsPlaying() return playing end
    function group:Stop() playing = false; stops = stops + 1 end
    function fr:GetAnimationGroups() return group end
    local K = ns.fade.New({ get = function() return fr end, fight = function() return fight end })
    K.Set("x", { "Made259" }, true)
    t:ok(alpha == 0 and not K.Again("Made259"), "out of sight: nothing to do")
    playing, alpha, fight = true, 0.8, true
    t:ok(K.Again("Made259") and alpha == 0 and stops == 1, "shown by an animation: stopped, in a fight too")
    playing, fight = false, false
    K.Give("x")
    alpha = 1
    t:ok(not K.Again("Made259") and alpha == 1, "given back: left alone")
end)

ns:Register("test", "click: Flow Cast Bar's menu, its lines in Flow HUD, and your frame's own cast bar", function(t)
    play(function(FC, g)
        local function row(key) for _, it in ipairs(FC.MenuRows()) do if it.key == key then return it end end end
        local function click(key) local it = row(key); t:runs(key, it.func, it); return it end
        g.cast(2, 0)
        local f = FC.frame
        click("icon"); t:ok(not f.icon:IsShown(), "no icon")
        click("secs"); t:ok(not f.secs:IsShown(), "no seconds")
        click("next"); t:ok(not f.line:IsShown() and row("instant").disabled, "no blue end, and none after instants")
        click("next"); t:ok(f.line:IsShown(), "and back")
        for _, it in ipairs(FC.MenuRows()) do if it.choice == "Width" and it.text == "300" or it.choice == "Height" and it.text == "26" then t:runs(it.choice, it.func, it) end end
        t:near(f:GetWidth(), 300, 0.1, "300 wide"); t:near(f:GetHeight(), 26, 0.1, "26 high")
        local lines = {}
        for _, r in ipairs(FC.PageRows()) do lines[#lines + 1] = r.label or #r.ticks end
        t:eq(table.concat(lines, ","), "6,Width,Height", "in Flow HUD: six ticks, and two lines")
        local C = ns.frameChoices
        t:ok(C.Get("player", "cast") == "own" and C.Spec("player").cast == false, "your frame has none while this one is on")
        t:eq(C.Spec("target").cast, "in", "your target's stays")
        C.Set("player", "cast", "under")
        t:ok(not FC.Ticked() and C.Spec("player").cast == "under", "picked there: on the frame, and this one is off")
        C.Set("player", "cast", "own")
        t:ok(FC.Ticked() and C.Spec("player").cast == false, "On its own: this one")
        click("shown")
        t:ok(not FC.Ticked() and C.Get("player", "cast") == "under", "off: what you had on the frame is there again")
        local opened
        with(ns.menu, "Open", function(_, rows) opened = #rows end, function() t:runs("right-click", f:GetScript("OnMouseUp"), f, "RightButton") end)
        t:ok(opened and opened > 10, "a right-click opens its menu")
    end)
end)

ns:Register("test", "cast bar: a made-up cast to move it by, only in Flow Edit Mode", function(t)
    play(function(FC, g)
        local on = true
        with(ns, "ButtonsEditing", function() return on end, function()
            FC.Sample()
            t:ok(FC.frame:IsShown() and FC.frame.name:GetText() == FC.NAME and FC.frame.line:IsShown(), "it stands, with its blue end")
            t:eq(ns.castLine.On(FC.frame.bar), false, "and doesn't run")
            g.cast(2, 0)
            t:eq(FC.frame.name:GetText(), "Mend 259", "a cast of yours goes first")
            FC.PutAway()
            on = false
            FC.Sample()
            t:ok(not FC.frame:IsShown(), "gone with Flow Edit Mode")
        end)
    end)
end)
