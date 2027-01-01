-- Self-tests for combo points, a druid's mana in a form and the numbers of power on Flow's unit frames (Modules/Frames/Extra.lua, Draw.lua,
-- UnitFrames.lua). Same harness as Modules/Tests.lua, in the world of Tests/FramesBack.lua: no secure frame is made and nothing of the
-- game's is touched. Your class, form and points are stood in for.

local _, ns = ...
local with = ns.tests.With
local UF, C, FD, FX = ns.unitFrames, ns.frameChoices, ns.frameDraw, ns.frameExtra
local world = ns.tests.FrameWorld

-- fn(w, me) as somebody of that class. me: { form, hostile, points, ready, mana = { now, most } }: change them as you go.
local function as(class, fn)
    local me = { points = 0, hostile = true }
    local nest = {
        { C, "Class", function() return class end },
        { FX, "Class", function() return class, me.form end },
        { FX, "Hostile", function() return me.hostile end },
        { FX, "Points", function() return me.points, 5, me.ready or false end },
        { FX, "Mana", function() if me.mana then return me.mana[1], me.mana[2] end end },
    }
    local function go(i)
        local s = nest[i]
        if s then with(s[1], s[2], s[3], function() go(i + 1) end) else world(function(w) fn(w, me) end) end
    end
    go(1)
    C.Forget()
end
local function see(f) f.posed = nil; FX.Draw(f) end

ns:Register("test", "frames extra: who has combo points, and where (26.53.245)", function(t)
    t:ok(FX.Wanted("target", "ROGUE", nil, true) and not FX.Wanted("target", "ROGUE", nil, false), "on a target you can fight")
    t:ok(FX.Wanted("player", "ROGUE", nil, false), "on you, always")
    t:ok(FX.Wanted("target", "DRUID", "Cat Form", true) and not FX.Wanted("target", "DRUID", "Bear Form", true) and not FX.Wanted("player", "DRUID", nil, true), "a druid: in Cat Form only")
    t:ok(not FX.Wanted("player", "MAGE", nil, true), "nobody else")
    as("ROGUE", function()
        t:ok(C.Get("target", "combo") == true and C.Get("player", "combo") == false, "on your target at first")
        t:ok(C.Used("target", C.Field("combo")) and not C.Used("player", C.Field("mana")) and not C.Used("party", C.Field("combo")), "a rogue is asked about them, and not about mana in a form")
    end)
    as("MAGE", function()
        t:ok(not C.Used("target", C.Field("combo")) and C.Spec("target").combo == false, "a mage isn't asked, and has no line for them")
    end)
end)

ns:Register("test", "frames extra: the frame stays as high, whatever line comes or goes, in whole pixels (26.53.245)", function(t)
    for _, k in ipairs({ 1, 1.5, 2.13 }) do
        for _, high in ipairs({ 12, 16, 26, 40 }) do
            for _, edge in ipairs({ 0, 1 / k }) do
                local spec = { width = 210, high = high, picture = "none", words = "above", power = true, combo = true, mana = true, powerText = "total" }
                local function lay(now) return FD.Lay(spec, k, "clear", nil, edge, now) end
                local none = lay({})
                local said = string.format("%s high at %s, line %.2f: ", high, k, edge)
                for _, now in ipairs({ { combo = true }, { mana = true }, { combo = true, mana = true }, { combo = true, dots = true } }) do
                    local L = lay(now)
                    if not now.dots then
                        t:near(L.high, none.high, 0.001, said .. "as high as without")
                        t:near(L.letters, none.letters, 0.001, said .. "its words as large")
                    end
                    t:ok(L.health >= FD.LEAST - 1 and L.letters <= L.health + 0.001, said .. "health keeps enough")
                    local foot = L.healthY + L.health
                    for _, line in ipairs({ "power", now.mana and "mana" or false, now.combo and "combo" or false }) do
                        if line then
                            t:near(L[line .. "Y"], foot + L.gap, 0.001, said .. line .. " right under what's over it")
                            foot = L[line .. "Y"] + L[line]
                            t:near(L[line .. "Y"] * k, math.floor(L[line .. "Y"] * k + 0.5), 0.001, said .. line .. " on a whole pixel")
                        end
                    end
                    t:near(foot + edge, L.high, 0.001, said .. "and the last ends it")
                end
            end
        end
    end
    local plain = FD.Lay({ width = 210, high = 26, picture = "none", words = "above", power = true }, 1, "clear")
    t:ok(plain.health == 26 and plain.power == 10 and plain.letters == 26, "no class for them, no numbers: as it was")
    t:eq(FD.Lay({ width = 210, high = 12, picture = "none", words = "above", power = true, powerText = "amount" }, 1, "clear").power, FD.WORDED, "with numbers a power bar is high enough for them")
end)

ns:Register("test", "frames extra: 0 to 5 points on your target's frame, green when a finisher is ready, and gone with Cat Form (26.53.245)", function(t)
    as("DRUID", function(w, me)
        me.form = "Cat Form"
        UF.Apply()
        local f = w.frames.target
        local p = f.draw
        local high = select(2, UF.Extent(p))
        for n = 0, 5 do
            me.points, me.ready = n, n >= 4
            see(f)
            t:ok(p.points == n and p.max == 5 and p.ready == (n >= 4) and p.has.combo and p.dots:IsShown(), n .. " points")
        end
        t:near(select(2, UF.Extent(p)), high, 0.01, "the frame as high as before")
        t:ok(p.lay.comboY > p.lay.powerY, "under its power")
        me.hostile = false
        see(f)
        t:ok(p.points == nil and not p.has.combo, "a friend: none")
        me.hostile, me.form = true, "Bear Form"
        see(f)
        t:ok(p.points == nil, "a bear: none")
        me.form = "Cat Form"
        see(f)
        t:ok(p.points == 5, "and back")
        t:ok(w.frames.player.draw.points == nil, "not on you, until you tick it")
        C.Set("player", "combo", true)
        UF.Apply()
        see(w.frames.player)
        t:eq(w.frames.player.draw.points, 5, "ticked: on you too")
        FX.Away("combo")
    end)
end)

ns:Register("test", "frames extra: a druid's mana in a form, hidden or not (26.53.245)", function(t)
    as("DRUID", function(w, me)
        UF.Apply()
        local f = w.frames.player
        local p = f.draw
        see(f)
        t:ok(not p.has.mana, "no form: the power bar is the mana")
        me.mana = { 900, 1900 }
        see(f)
        t:ok(p.has.mana and p.mana:IsShown() and p.mana:GetValue() == 900 and select(2, p.mana:GetMinMaxValues()) == 1900, "in a form: a line of its own")
        local given = {}
        with(UF, "FillBar", function(_, cur, most) given = { cur, most } end, function()
            me.mana = { "hidden", "hidden too" }
            see(f)
        end)
        t:ok(given[1] == "hidden" and given[2] == "hidden too", "handed on as it came, never looked at")
        me.mana = nil
        see(f)
        t:ok(not p.has.mana and not p.mana:IsShown(), "out of it: gone")
        C.Set("player", "look", "slim")
        t:ok(not FX.Has("player", "mana") and not FX.Takes({ player = true }).AlternatePowerBar, "a slim one has no line for it: the game's stays")
    end)
end)

ns:Register("test", "frames extra: the game's combo points go only while Flow's stand in for them (26.53.245)", function(t)
    as("ROGUE", function(w)
        UF.Apply()
        t:ok(w.away.ComboFrame and w.away.TargetFrame, "Flow's on your target: the game's go")
        t:ok(not w.away.AlternatePowerBar and not w.away.TotemFrame, "what Flow hasn't got stays")
        C.Set("target", "combo", false)
        UF.Apply()
        t:ok(not w.away.ComboFrame and w.away.TargetFrame, "unticked: the game's are back")
        C.Set("target", "combo", true)
        UF.SetShows("target", false)
        t:ok(not w.away.ComboFrame and not w.away.TargetFrame, "no frame of Flow's for your target: the game's, whole")
        UF.SetShows("target", true)
        t:ok(w.away.ComboFrame, "and again")
        with(ns.frameHide, "On", function(key) return key ~= "units" end, UF.Apply)
        t:ok(not w.away.ComboFrame, "the game's unit frames not hidden: nor these")
    end)
    as("DRUID", function(w)
        UF.Apply()
        t:ok(w.away.ComboFrame and w.away.AlternatePowerBar, "a druid: both")
    end)
    as("MAGE", function(w)
        UF.Apply()
        t:ok(not w.away.ComboFrame and not w.away.AlternatePowerBar, "a mage: neither is ever touched")
    end)
end)

ns:Register("test", "frames extra: an error in the combo points brings the game's back, in a fight too, and the frame stays (26.53.245)", function(t)
    as("ROGUE", function(w, me)
        UF.Apply()
        local f = w.frames.target
        me.points = 3
        see(f)
        t:ok(w.away.ComboFrame and f.draw.points == 3, "Flow's stand")
        w.fight = true
        ns.fallBack.OnPurpose(function() ns.fallBack.Fail("combo points", "broken on purpose") end)
        t:ok(not w.away.ComboFrame and w.away.TargetFrame, "the game's points in sight, its frame not")
        t:ok(f.draw.points == nil and not f.plain and ns.frameBack.off.target == nil, "Flow's are off, and the frame goes on")
        t:eq(w.later, 1, "the rest of it after")
        see(f)
        t:eq(f.draw.points, nil, "and they don't come again")
        w.fight = false
        UF.Apply()
        t:ok(not w.away.ComboFrame and w.away.TargetFrame, "the same after the fight")
    end)
    as("ROGUE", function(w)
        UF.Apply()
        UF.GiveBack("target")
        t:ok(not w.away.ComboFrame and not w.away.TargetFrame, "the whole frame broke: its combo points come back with it")
    end)
end)

ns:Register("test", "frames extra: mana, rage and energy in numbers, as chosen, beside health's (26.53.245)", function(t)
    as("WARRIOR", function(w)
        UF.Apply()
        t:ok(C.Get("player", "powerText") == "total" and C.Get("target", "powerText") == "percent" and C.Get("pet", "powerText") == "none", "at first: amount and total on you, percent on your target")
        local p = w.frames.player.draw
        local function says(cur, most)
            UF.PowerText(p, "player", cur, most)
            return (p.pows.health:IsShown() and p.pows.health:GetText() or "") .. "|" .. (p.pows.percent:IsShown() and p.pows.percent:GetText() or "")
        end
        t:eq(says(1450, 1900), "1.45K/1.9K|", "mana")
        t:eq(says(30, 100), "30/100|", "rage")
        t:eq(says(0, 0), "|", "nobody's power: nothing")
        t:ok(p.lay.power >= FD.WORDED - 0.5, "its bar has the height for them")
        for mode, want in pairs({ full = "80/100|80%", amount = "80|", percent = "|80%", pair = "80|80%", none = "" }) do
            C.Set("player", "powerText", mode)
            UF.Apply()
            if mode == "none" then t:ok(p.powered == "" and not p.pows.health:IsShown() and not p.pows.percent:IsShown(), "none")
            else t:eq(says(80, 100), want, mode) end
        end
        UF.SetPower("amount")
        t:ok(C.Get("player", "powerText") == "amount" and C.Get("target", "powerText") == "amount" and C.Get("party", "powerText") == "amount", "said on the page All: every frame")
        C.Set("target", "powerText", "percent")
        t:ok(C.Get("target", "powerText") == "percent" and C.Get("player", "powerText") == "amount", "and one of them by itself")
        -- (Name in the bar: health's numbers went into the power bar where there were two. Never both there.)
        C.Set("player", "words", "in"); C.Set("player", "numbers", "full")
        UF.Apply()
        t:ok(select(2, FD.Says("full", false, false, false)) == "right" and p.nums.health:GetPoint(1) == "RIGHT" and select(2, p.nums.health:GetPoint(1)) == p.health, "power has its own numbers: health's stay in health")
        C.Set("player", "look", "slim")
        UF.Apply()
        t:ok(not p.pows.health:IsShown() and p.power:IsShown(), "slim: the line alone")
    end)
end)

ns:Register("test", "frames extra: power the game hides is written by the game (26.53.245)", function(t)
    local NU, secret = ns.numbers, {}
    local text = { SetText = function(self, v) self.got = v end, SetFormattedText = function(self, form, v) self.got = form:format(v) end }
    local asked
    with(NU, "Hidden", function(v) return v == secret end, function()
        with(NU, "GamePercent", function() asked = "health" return 1 end, function()
            with(NU, "GamePower", function() asked = "power" return 64 end, function()
                if not NU.Percent(text, "target", secret, secret, true) then t:eq(text.got, "", "a client without curves: nothing") return end
                t:ok(asked == "power" and text.got == "64%", "its power's percent, not its health's")
                NU.Percent(text, "target", secret, secret)
                t:eq(asked, "health", "and health's as before")
            end)
        end)
    end)
end)

ns:Register("test", "click: Power as and Combo points, on your page of Flow Unit Frames (26.53.245)", function(t)
    local back = ns.tests.HudWas()
    local PG = ns.framePage
    as("ROGUE", function()
        local ok, err = pcall(function()
            PG.Open("player")
            local L = PG.page.lines
            local function click(key)
                local c = L:Find(key)
                t:ok(c ~= nil, key .. " is there")
                if c then t:runs(key, c:GetScript("OnClick"), c, "LeftButton") end
            end
            click("combo")
            t:eq(C.Get("player", "combo"), true, "combo points on you")
            t:eq(PG.page.samples.player.draw.points, 3, "and on the sample")
            click("combo")
            t:ok(C.Get("player", "combo") == false and PG.page.samples.player.draw.points == nil, "off again")
            local behind
            for _, row in ipairs(PG.Rows()) do if row.key == "numbers" or row.key == "powerText" then behind = (behind or "") .. row.key .. " " end end
            t:eq(behind, "numbers powerText ", "health's and power's ticks, one under the other, without More")
        end)
        PG.Open("player")
        if not ok then error(err, 0) end
    end)
    ns.editPanes.Close()
    back()
end)

-- (26.53.250) One height, always: the cast bar inside.
local SQ = ns.frameSqueeze
ns:Register("test", "frames cast: one height whether they cast or not, in whole pixels, nothing under it (26.53.250)", function(t)
    for _, k in ipairs({ 1, 1.5, 2.13 }) do
        for _, edge in ipairs({ 0, 1 / k, 2 / k }) do
            for _, high in ipairs({ 12, 20, 26, 40 }) do
                for _, gap in ipairs({ "clear", "none" }) do
                    local spec = { width = 210, high = high, picture = "still", side = "left", words = "above", power = true, powerText = "total", cast = "in" }
                    local said = string.format("%d high at %.2f, line %.2f, gap %s: ", high, k, edge, gap)
                    local rest = FD.Lay(spec, k, gap, nil, edge, { squeeze = 0 })
                    spec.cast = "under"
                    local under = FD.Lay(spec, k, gap, nil, edge)
                    spec.cast = "in"
                    t:near(rest.high, under.high + under.room, 0.001, said .. "as high as it was with the room under it")
                    t:eq(rest.room, 0, said .. "no room kept under it")
                    t:near(rest.powerY + rest.power + edge, rest.high, 0.001, said .. "health and power fill it at rest")
                    for _, s in ipairs({ 0.3, 0.7, 1 }) do
                        local L = FD.Lay(spec, k, gap, nil, edge, { squeeze = s })
                        t:ok(math.abs(L.high - rest.high) < 0.001 and math.abs(L.side - rest.side) < 0.001 and math.abs(L.pictureY - rest.pictureY) < 0.001, said .. "the same height and picture on the way, " .. s)
                        t:ok(math.abs(L.letters - rest.letters) < 0.001 and math.abs(L.lettersPower - rest.lettersPower) < 0.001, said .. "the same letters")
                        for _, v in ipairs({ L.health, L.power, L.powerY, L.castY, L.high }) do t:near(v * k, math.floor(v * k + 0.5), 0.002, said .. "whole pixels at " .. s) end
                        if s == 1 then
                            t:near(L.castHigh, L.cast, 0.001, said .. "all of the cast bar")
                            t:near(L.castY + L.castHigh + edge, L.high, 0.001, said .. "and it ends the frame")
                            t:ok(math.abs(L.health - under.health) < 0.001 and math.abs(L.power - under.power) < 0.001, said .. "health and power as high as they were")
                        end
                    end
                end
            end
        end
    end
end)

ns:Register("test", "frames cast: it glides there, waits after the end, and short casts in a row don't make it twitch (26.53.250)", function(t)
    local s = SQ.Step(0, true, 0, SQ.SECS / 2)
    t:near(s, 0.5, 0.001, "half of the time, half of the way")
    t:eq(SQ.Step(s, true, 0, 1), 1, "there")
    t:eq(SQ.Step(1, false, SQ.HOLD / 2, 0.1), 1, "over: it waits")
    t:near(SQ.Step(1, false, SQ.HOLD, SQ.SECS / 2), 0.5, 0.001, "and then goes back")
    local going = SQ.going
    SQ.going = {}
    local ok, err = pcall(world, function(w)
        UF.Apply()
        local f = w.frames.target
        local p = f.draw
        f:Show()
        local S = ns.plateSlim
        local function cast() local now = GetTime() * 1000; S.Cast(p, { name = "Fireball", start = now, finish = now + 3000, locked = false }) end
        local high, wide, calls = f:GetHeight(), f:GetWidth(), 0
        local areas = f.areas[1].plan.y
        w.fight = true
        -- (In a fight the button may not be sized, moved, shown or hidden.)
        local real = {}
        for _, m in ipairs({ "SetSize", "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "Show", "Hide", "SetShown" }) do
            real[m] = f[m]
            f[m] = function(...) calls = calls + 1 return real[m](...) end
        end
        cast()
        local tall = p.lay.health
        t:ok(p.has.squeeze == 0 and SQ.going[p] and not p.spell:IsShown(), "it begins: on its way")
        SQ.Run(SQ.SECS / 2)
        t:ok(p.lay.health < tall and p.lay.castHigh > 0 and p.lay.castHigh < p.lay.cast, "half: both share the room")
        SQ.Run(SQ.SECS)
        t:ok(p.has.squeeze == 1 and not SQ.going[p] and p.spell:IsShown() and p.cast:IsShown(), "all of the bar, and its words")
        S.CastOver(p)
        SQ.Run(0.1)
        t:ok(p.has.squeeze == 1 and p.cast:IsShown() and p.cast:GetValue() == 0 and not p.spell:IsShown(), "over: an empty bar for a moment")
        cast()
        SQ.Run(0.1)
        t:ok(p.has.squeeze == 1 and p.spell:IsShown(), "another one: nothing moved")
        S.CastOver(p)
        SQ.Run(SQ.HOLD); SQ.Run(SQ.SECS); SQ.Run(SQ.SECS)
        t:ok(p.has.squeeze == 0 and not p.cast:IsShown() and not SQ.going[p], "then health has its room again")
        t:near(p.lay.health, tall, 0.001, "all of it")
        for m in pairs(real) do f[m] = nil end
        t:eq(calls, 0, "the secure button was never touched")
        t:ok(f:GetHeight() == high and f:GetWidth() == wide and f.areas[1].plan.y == areas, "and nothing round it moved")
        cast()
        SQ.Settle(p)
        t:eq(p.has.squeeze, 1, "another target that casts: as it is, at once")
        S.CastOver(p)
        SQ.Settle(p)
    end)
    SQ.going = going
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames cast: an error while it glides is that frame's own, and the others go on (26.53.250)", function(t)
    local going, S = SQ.going, ns.plateSlim
    local function one() return { layout = {}, spec = { cast = "in" }, has = { casting = true, squeeze = 0 }, IsVisible = function() return true end } end
    local a, b, slip = one(), one(), nil
    a.slip = function(err) slip = err end
    SQ.going = { [a] = 0, [b] = 0 }
    local ok, err = pcall(with, S, "Place", function(f) if f == a then error("broken on purpose") end end, function() SQ.Run(SQ.SECS / 2) end)
    t:ok(ok and slip ~= nil and tostring(slip):find("broken on purpose", 1, true) ~= nil, "told to its own frame " .. tostring(err))
    t:ok(SQ.going[a] == nil and SQ.going[b] ~= nil, "it stops, the other goes on")
    SQ.going = going
end)

ns:Register("test", "frames cast: what you chose before stays chosen, and icons on the frame keep off the bar (26.53.250)", function(t)
    world(function()
        t:eq(C.Get("target", "cast"), "in", "inside at first")
        ns.db.screen.unitFrameLook = { target = { cast = false } }
        C.Forget()
        t:ok(C.Get("target", "cast") == false and not C.Spec("target").cast and C.Get("player", "cast") == "in", "off stays off")
        t:eq(#C.Options("target", C.Field("cast")), 3, "inside, under, off")
        t:eq(#C.Options("player", C.Field("cast")), 4, "yours: on its own too (Flow Cast Bar, 26.53.272)")
        C.Set("target", "look", "slim"); C.Set("player", "look", "slim")
        t:eq(#C.Options("target", C.Field("cast")), 2, "a slim one: on or off")
        t:eq(#C.Options("player", C.Field("cast")), 3, "yours: on its own too")
        local lower = ns.auraArea.Plan({ where = "on", size = 12, count = 2, lift = 14 }, 210, 60)
        t:eq(lower.y, ns.auraArea.ON + 14, "buffs on the frame stand over the cast bar's room")
    end)
end)

ns:Register("test", "frames crest: Horde or Alliance by a player's name, on at first, on what you target only (26.53.251)", function(t)
    local Q = ns.plateSquare
    world(function(w)
        local side, player = "Horde", true
        for kind in pairs({ player = 1, party = 1, raid = 1, pet = 1, boss = 1, partypet = 1 }) do t:ok(not C.Used(kind, C.Field("crest")), kind .. ": not asked") end
        for kind in pairs({ target = 1, targettarget = 1, focus = 1, focustarget = 1 }) do t:ok(C.Used(kind, C.Field("crest")) and C.Get(kind, "crest") == true, kind .. ": on at first") end
        with(ns.plateOwn, "SideOf", function() return side end, function()
            with(ns.rotation, "Yes", function() return player end, function()
                t:eq(UF.SideOf("target"), "Horde", "a player of the Horde")
                side = "Alliance"; t:eq(UF.SideOf("target"), "Alliance", "of the Alliance")
                side = "Neutral"; t:eq(UF.SideOf("target"), nil, "of neither")
                side = nil; t:eq(UF.SideOf("target"), nil, "the game doesn't say")
                side, player = "Horde", false; t:eq(UF.SideOf("target"), nil, "one of the town: no crest")
            end)
        end)
        UF.Apply()
        local p = w.frames.target.draw
        ns.plateSlim.Name(p, "Somebody")
        local function put(class) ns.plateSlim.Square(p, { level = 40, mine = 40, range = 8, class = class }) end
        put("normal")
        local room, numbers = p.name:GetWidth(), p.nums.health:GetWidth()
        t:ok(not p.square.has.sign, "nothing at first")
        put("Alliance")
        t:ok(p.square.has.sign and p.name:GetWidth() < room, "a crest: the name makes room for it")
        t:near(p.nums.health:GetWidth(), numbers, 0.01, "the numbers don't")
        t:ok(Q.SIGNS.Horde and Q.SIGNS.Alliance and not Q.RINGS.Horde, "the nameplates' own crests, and no dragon round the picture")
    end)
end)

ns:Register("test", "click: Horde or Alliance, on your target's page of Flow Unit Frames: one of each side beside each other (26.53.251)", function(t)
    local back, PG = ns.tests.HudWas(), ns.framePage
    world(function()
        PG.Open("target")
        local tick = PG.page.lines:Find("crest")
        t:ok(tick ~= nil and tick:GetChecked(), "the tick is there, without More, and on")
        local a, b = PG.page.samples.target, PG.page.samples.target2
        t:ok(C.Get("target", "crest") == true and a:IsShown() and b:IsShown(), "two samples")
        t:ok(a.draw.put.class == "Horde" and b.draw.put.class == "Alliance" and a.draw.square.has.sign, "one of each side")
        t:runs("a click on it", tick:GetScript("OnClick"), tick, "LeftButton")
        t:ok(C.Get("target", "crest") == false and a.draw.put.class == "elite", "off: the ogre again")
    end)
    ns.editPanes.Close()
    back()
end)

-- (26.53.255) "An extra that fails must go off alone and leave your frame standing."
ns:Register("test", "frames extras: each one that breaks goes off alone, in a fight too, and the frame stands (26.53.255)", function(t)
    local S, FB, Q, BP, AR = ns.plateSlim, ns.frameBack, ns.plateSquare, ns.barParts, ns.auraArea
    local function boom() error("broken on purpose") end
    local ways = {
        line = { BP, "Behind" }, picture = { Q, "PictureSize" }, signs = { Q, "Put" }, power = { FD.OWN, "Power" }, auras = { AR, "Update" }, cast = { S, "CastNow" }, names = { ns.nameTone, "For" },
    }
    for what in pairs(FB.EXTRAS) do t:ok(ways[what] or what == "glide", what .. " is tried here") end
    for what, way in pairs(ways) do
        world(function(w)
            UF.Apply()
            local f = w.frames.target
            local p, d = f.draw, FB.EXTRAS[what]
            w.fight = true
            -- (Nobody is targeted here: each is called as the frame calls it.)
            f.posed = nil
            if what == "picture" then p.picture = p.picture or Q.NewPicture(p); p.picture.shows = "still" end
            ns.fallBack.OnPurpose(function()
                with(way[1], way[2], boom, function()
                    if what == "auras" or what == "cast" or what == "names" then
                        FB.Extra(what, way[1][way[2]], what == "auras" and f.areas[1] or what == "cast" and p or "target")
                    else
                        S.Place(p)
                        S.Square(p, { level = 40, mine = 40, range = 8, class = "normal" })
                    end
                end)
            end)
            t:ok(FB.Down(what), what .. ": it's off")
            for other in pairs(FB.EXTRAS) do if other ~= what then t:ok(not FB.Down(other), what .. ": " .. other .. " goes on") end end
            t:ok(FB.off.target == nil and not f.plain and w.away.TargetFrame and #w.back == 0, what .. ": the frame stands, and the game's isn't back")
            t:runs(what .. ": drawn again without it", S.Place, p)
            S.Name(p, "Somebody")
            UF.Numbers(p, nil, 50, 100)
            t:ok(p.name:GetText() == "Somebody" and p.health:IsShown() and (p.nums.health:GetText() or "") ~= "", what .. ": name and health")
            t:ok(type(d.name) == "string" and ns.fallBack.told[d.key] ~= nil, what .. ": said by its name")
            w.fight = false
            t:runs(what .. ": and chosen again", UF.Apply)
            t:ok(FB.off.target == nil and w.away.TargetFrame, what .. ": still standing after the fight")
        end)
        ns.fallBack.down, ns.fallBack.told, ns.fallBack.noted = {}, {}, {}
    end
end)

ns:Register("test", "frames extras: a cast that breaks on its way is taken away, one that can't glide is there at once (26.53.255)", function(t)
    local S, FB = ns.plateSlim, ns.frameBack
    local going = SQ.going
    SQ.going = {}
    local ok, err = pcall(world, function(w)
        UF.Apply()
        local f = w.frames.target
        local p = f.draw
        f:Show()
        local function cast() local now = GetTime() * 1000; S.Cast(p, { name = "Fireball", start = now, finish = now + 3000, locked = false }) end
        cast()
        t:ok(SQ.going[p], "on its way")
        local place, n = S.Place, 0
        ns.fallBack.OnPurpose(function()
            with(S, "Place", function(...) n = n + 1; if n == 1 then error("broken on purpose") end return place(...) end, function() SQ.Run(0.05) end)
        end)
        t:ok(FB.Down("glide") and p.has.squeeze == 1 and p.cast:IsShown() and FB.off.target == nil, "the whole bar at once, and the frame stands")
        S.CastOver(p)
        t:ok(p.has.squeeze == 0 and not p.cast:IsShown(), "and gone at once")
        cast()
        ns.fallBack.OnPurpose(function() f.reading.slip("broken on purpose") end)
        t:ok(FB.Down("cast") and not p.cast:IsShown() and not p.has.casting and p.has.squeeze == 0 and not f.casts, "an error while it runs: no cast bar")
        t:ok(FB.off.target == nil and w.away.TargetFrame, "the frame stands")
        UF.Apply()
        t:ok(not f.casts, "and it stays off")
    end)
    SQ.going = going
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames extras: the frame's own drawing is still what brings the game's back (26.53.255)", function(t)
    world(function(w)
        UF.Apply()
        local f = w.frames.player
        with(UF, "Numbers", function() error("broken on purpose") end, function() f.listen:GetScript("OnEvent")(f.listen, "UNIT_HEALTH", "player") end)
        t:ok(ns.frameBack.off.player ~= nil and not w.away.PlayerFrame and w.away.TargetFrame, "health: the game's frame of you, and only that")
    end)
end)

-- (26.53.261) "I need to see that on the targets, and I want to see that for my party members."
ns:Register("test", "frames cast: your party casts in its frames, yours stays as you chose it, and below the frame its room is kept (26.53.261)", function(t)
    local S = ns.plateSlim
    world(function(w)
        C.Set("player", "cast", false)                         -- (taken out of your own)
        UF.Apply()
        t:eq(C.Get("party", "cast"), "in", "on at first, in the frame")
        t:ok(C.Spec("player").cast == false and not w.frames.player.casts, "yours has none, as you chose")
        for _, kind in ipairs({ "pet", "partypet", "raid" }) do t:ok(not C.Spec(kind).cast, kind .. ": none") end
        local f = w.frames.party2
        t:ok(f.listen.parts.UNIT_SPELLCAST_START == "cast" and f.listen.units.UNIT_SPELLCAST_START == "party2", "it hears that one's casts")
        t:ok(w.frames.player.listen.parts.UNIT_SPELLCAST_START == nil, "and nobody asks for yours")
        local p = f.draw
        local high, now = p:GetHeight(), GetTime() * 1000
        S.Cast(p, { name = "Healing Wave", start = now, finish = now + 2000, locked = false })
        SQ.Settle(p)
        t:ok(p.cast:IsShown() and p.spell:GetText() == "Healing Wave" and p.spell:GetWidth() > 60, "what they cast, with room for its name: " .. math.floor(p.spell:GetWidth()))
        t:near(p:GetHeight(), high, 0.01, "as high as ever")
        t:near(p.lay.cast, FD.CAST_LEAST, 0.5, "and no thicker than its words need")
        S.CastOver(p)
        local _, _, _, before = UF.Room(f)
        C.Set("party", "cast", "under")
        UF.Apply()
        local _, _, _, after = UF.Room(f)
        t:ok(p.lay.room > 0 and after >= p.lay.room * p:GetScale() - 0.01 and after > before, "below it: the room for what's locked under it grows by the bar: " .. before .. ", " .. after)
        C.Set("party", "cast", false)
        UF.Apply()
        t:ok(f.listen.parts.UNIT_SPELLCAST_START == nil and not f.casts, "off: not even asked for")
    end)
end)

ns:Register("test", "click: Cast bar on the party's page of Flow Unit Frames (26.53.261)", function(t)
    local back = ns.tests.HudWas()
    local PG = ns.framePage
    world(function()
        local ok, err = pcall(function()
            PG.Open("party")
            local row
            for _, r in ipairs(PG.Rows()) do if r.key == "cast" then row = r end end
            t:ok(row ~= nil and row.more == nil, "the choice is there, without More")
            local casting = 0
            for _, h in pairs(PG.page.samples) do if h.kind == "party" and h:IsShown() and ns.plateSlim.Casting(h.draw) then casting = casting + 1 end end
            t:ok(casting <= 1, "one of the samples casts at most")
        end)
        PG.Open("player")
        if not ok then error(err, 0) end
    end)
    ns.editPanes.Close()
    back()
end)

-- (26.53.264) "Horde or Alliance should show by the colour of the name, the game's own."
ns:Register("test", "frames names: whose side somebody is on, in the name's colour, as chosen with the nameplates; white in the health bar (26.53.264)", function(t)
    local NT, bars = ns.nameTone, ns.db.bars
    ns.db.bars = {}
    local ok, err = pcall(world, function(w)
        local red, blue = NT.Soft(1, 0, 0), NT.Soft(0, 0, 1)
        local is = red
        w.side = function() return is end
        UF.Apply()
        local f = w.frames.player                                 -- (the one who is surely there)
        local p = f.draw
        t:eq(p.tint, red, "as the game's, at first")
        is = blue
        f:Show()
        f.listen:GetScript("OnEvent")(f.listen, "UNIT_FLAGS", "player")
        t:eq(p.tint, blue, "flagged or not any more: at once")
        ns.style.Set("names", "white")
        UF.Apply()
        t:eq(p.tint, false, "White")
        ns.style.Set("names", "class")
        UF.Apply()
        t:eq(p.tint, ns.plateSlim.ClassTone((select(2, UnitClass("player")))) or blue, "Class")
        ns.style.Set("names", "game")
        C.Set("player", "words", "in")
        UF.Apply()
        t:eq(p.tint, false, "in the health bar, which has a colour of its own: white")
    end)
    ns.db.bars = bars
    C.Forget()
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: Name's colour on the page All of Flow Unit Frames colours the samples (26.53.264)", function(t)
    local back, bars = ns.tests.HudWas(), ns.db.bars
    local PG = ns.framePage
    ns.db.bars = {}
    world(function()
        local ok, err = pcall(function()
            PG.Open("all")
            local row
            for _, r in ipairs(PG.Rows()) do if r.key == "names" then row = r end end
            t:ok(row ~= nil and #row.options == 3, "the choice is there, without More")
            PG.Open("boss")
            local p = PG.page.samples.boss.draw
            t:eq(p.tint, ns.nameTone.Soft(1, 0, 0), "an enemy's sample: red")
            PG.Open("all")
            t:runs("White", row.set, "white")
            t:eq(row.get(), "white", "chosen")
            PG.Open("boss")
            t:eq(PG.page.samples.boss.draw.tint, false, "and the sample's is white")
        end)
        PG.Open("player")
        if not ok then error(err, 0) end
    end)
    ns.db.bars = bars
    ns.editPanes.Close()
    back()
end)

-- (26.53.270) A Voidwalker Minion had an empty bar with "0/0" and "0%" on it.
ns:Register("test", "frames power: who has no power at all has no bar for it, and health has its room (26.53.270)", function(t)
    local S = ns.plateSlim
    with(UF, "NeverHidden", function(ptype) return ptype == 99 end, function()
        -- (What the game hides can't be made here: nil is what Flow has of it.)
        t:ok(UF.Powerless(0, 0, 0) and not UF.Powerless(0, 0, 100) and not UF.Powerless(0, 50, 100), "told: by the most it can have; an empty one keeps its bar")
        t:ok(UF.Powerless(0, 0, nil), "the most hidden and a 0 that can be read: none")
        t:ok(not UF.Powerless(0, nil, nil), "both hidden: it has some")
        t:ok(not UF.Powerless(99, 0, nil), "a kind that's never hidden: a 0 may be an empty bar")
        -- (26.53.275) A Syndicate Prowler: rage, and both hidden.
        t:ok(UF.Powerless(1, nil, nil, true), "a creature's rage, both hidden: none, as every creature's in the combat logs")
        t:ok(not UF.Powerless(1, nil, nil, false) and not UF.Powerless(1, 0, 100, true), "a player's may be anything, and what can be read decides")
        t:ok(not UF.Powerless(0, nil, nil, true) and not UF.Powerless(3, nil, nil, true) and not UF.Powerless(nil, nil, nil, true), "a creature with mana, energy, or a kind the game hides: it may have some")
    end)
    -- (Nobody of a class with lines of its own: a druid in a form has their mana between health and the combo points.)
    as("MAGE", function(w)
        local cur, max = 30, 100
        with(UF, "Power", function() return cur, max end, function()
            for _, kind in ipairs({ "player", "target", "focus", "party", "pet" }) do C.Set(kind, "power", true) end
            UF.Apply()
            local f = w.frames.player                             -- (the one who is surely there)
            local p = f.draw
            f:Show()
            local function heard() f.listen:GetScript("OnEvent")(f.listen, "UNIT_MAXPOWER", "player") end
            heard()
            local L = p.lay
            local high, health, power, width, fh = L.high, L.health, L.power, L.width, f:GetHeight()
            t:ok(p.power:IsShown() and power and p.pows.health:IsShown(), "with power: its bar and numbers")
            cur, max = 0, 0
            heard()
            L = p.lay
            t:ok(not p.power:IsShown() and not p.pows.health:IsShown() and not p.pows.percent:IsShown(), "without: no bar, no numbers")
            t:near(L.health, health + L.gap + power, 0.01, "health has its room")
            t:ok(L.high == high and L.width == width and f:GetHeight() == fh, "the frame is as large as ever")
            -- Casting, and combo points, without it.
            p.has.combo = true
            S.Place(p)
            t:near(p.lay.comboY, p.lay.healthY + p.lay.health + p.lay.gap, 0.01, "combo points right under health")
            t:near(p.lay.high, high, 0.01, "in the same frame")
            -- A druid's mana in a form between the two.
            p.has.mana = true
            S.Place(p)
            t:near(p.lay.manaY, p.lay.healthY + p.lay.health + p.lay.gap, 0.01, "their mana right under health")
            t:near(p.lay.comboY, p.lay.manaY + p.lay.mana + p.lay.gap, 0.01, "and the combo points under that")
            p.has.mana, p.has.combo = nil, nil
            S.Place(p)
            local now = GetTime() * 1000
            S.Cast(p, { name = "Shadow Bolt", start = now, finish = now + 2000, locked = false })
            SQ.Settle(p)
            t:ok(p.cast:IsShown() and math.abs(p.lay.castY - (p.lay.healthY + p.lay.health + p.lay.gap)) < 0.01 and math.abs(p.lay.high - high) < 0.01, "a cast comes in under health")
            S.CastOver(p); SQ.Settle(p)
            cur, max = 30, 100
            heard()
            t:ok(p.power:IsShown() and p.pows.health:IsShown() and math.abs(p.lay.health - health) < 0.01, "somebody with power again: as before")
            -- The name in the bar: health's amount stood in the power bar.
            C.Set("player", "words", "in"); C.Set("player", "numbers", "full"); C.Set("player", "powerText", "none")
            UF.Apply()
            cur, max = 0, 0
            heard()
            t:ok(select(2, p.nums.health:GetPoint(1)) == p.health, "then it stands in health")
            C.Set("player", "look", "slim")
            UF.Apply()
            t:eq(p.power:GetAlpha(), 0, "slim: no bar either")
            cur, max = 30, 100
            heard()
            t:eq(p.power:GetAlpha(), 1, "and back")
        end)
    end)
    t:ok(UF.PowersSaid():find("as the game told it", 1, true) ~= nil, "the diagnostics say what the game told")
end)

ns:Register("test", "frames power: a creature with rage has no bar, and the words of a power that's hidden go with the last of it (26.53.275)", function(t)
    local NU, Safe = ns.numbers, ns.api.Safe
    as("MAGE", function(w)
        local HID, HIDMAX = { "hidden" }, { "hidden most" }          -- (a table in a hidden number's place: comparing it is an error, as in the game)
        local cur, max, kind, creature = 30, 100, 0, false
        local share
        with(UF, "Power", function() return cur, max end, function() with(UF, "PowerKind", function() return kind, creature end, function()
            with(ns.api, "Safe", function(v) if rawequal(v, HID) or rawequal(v, HIDMAX) then return nil end return Safe(v) end, function()       -- (what the game hides stays hidden: yours, while you're tested)
                with(NU, "Hidden", function(v) return rawequal(v, HID) or rawequal(v, HIDMAX) end, function() with(NU, "WhileAny", function(text) text:SetAlpha(share) return true end, function()
                    C.Set("player", "powerText", "full")
                    UF.Apply()
                    local f = w.frames.player                         -- (the one who is surely there)
                    local p = f.draw
                    f:Show()
                    local function heard() f.listen:GetScript("OnEvent")(f.listen, "UNIT_MAXPOWER", "player") end
                    heard()
                    local high = p.lay.high
                    t:eq(p.pows.health:GetAlpha(), 1, "one that can be read: its words")
                    cur, max, kind, creature, share = HID, HIDMAX, 1, true, 0
                    heard()
                    t:ok(not p.power:IsShown() and not p.pows.health:IsShown() and not p.pows.percent:IsShown(), "a creature with rage: no bar, no words")
                    t:eq(p.lay.high, high, "the frame is as high")
                    kind = 0
                    heard()
                    t:ok(p.power:IsShown(), "with mana: its bar")
                    t:ok(p.pows.health:GetAlpha() == 0 and p.pows.percent:GetAlpha() == 0, "nothing of it left, or none at all: no words")
                    share = 1
                    heard()
                    t:ok(p.pows.health:GetAlpha() == 1 and p.pows.percent:GetAlpha() == 1, "some: its words")
                    share, cur, max, creature = 0, 30, 100, false
                    heard()
                    t:ok(p.pows.health:GetAlpha() == 1 and p.pows.percent:GetAlpha() == 1, "somebody who can be read after that: as ever")
                end) end)
            end)
        end) end)
    end)
    local said = UF.PowersSaid()
    t:ok(said:find("a creature, class", 1, true) and said:find("rage: most hidden, amount hidden: no bar", 1, true), "the diagnostics say whose, which kind and what was hidden")
end)
