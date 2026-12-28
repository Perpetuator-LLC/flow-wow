-- Self-tests for the threat bar on nameplates (Modules/PlateThreatBar.lua, PlateThreatSample.lua, 26.52.88).
-- Same harness as Modules/Tests.lua. Stands in only for Flow's own functions (B.Ask and its like), never the game's.

local _, ns = ...

-- Puts functions of Flow's in place for one call, and back whatever happens.
local function with(tbl, over, fn)
    local was = {}
    for k in pairs(over) do was[k] = tbl[k] end
    for k, v in pairs(over) do tbl[k] = v end
    local ok, err = pcall(fn)
    for k in pairs(over) do tbl[k] = was[k] end
    if not ok then error(err, 0) end
end
local HID = { "a hidden value" }                          -- stands for a value the game hides
local function hidden(v) return rawequal(v, HID) end
local function no() return false end

ns:Register("test", "threat bar: full always means about to switch, whoever holds it", function(t)
    local P = ns.plateThreat
    local B = P.bar
    t:eq(B.Mode(true, true, false), "hold", "tanking, it's on you")
    t:eq(B.Mode(true, false, false), "lost", "tanking, it isn't")
    t:eq(B.Mode(false, false, false), "pull", "not tanking")
    t:eq(B.Mode(false, true, false), "onyou", "not tanking, it's on you")
    t:eq(B.Mode(false, true, true), "hold", "nobody else is there to take it: simply yours")
    t:eq(B.Fill("hold", 100, 85), 85, "holding: how close the next one is, not your own 100%")
    t:eq(B.Fill("hold", 100, nil), 0, "nobody on its list: empty")
    t:eq(B.Fill("lost", 60, 100), 60, "lost: how close you are to getting it back, not the holder's 100%")
    t:eq(B.Fill("pull", 82, 100), 82, "not tanking: how close you are to pulling it")
    t:eq(B.Fill("onyou", 100, 70), 70, "on you by mistake: how near the tank is to taking it back")
    t:eq(B.Fill("pull", 130, nil), 100, "never past full")
    t:ok(B.Band(74) == "green" and B.Band(75) == "yellow" and B.Band(89) == "yellow" and B.Band(90) == "red" and B.Band(nil) == "green", "green, yellow from 75, red from 90")
    local tone, edge, flash = B.Style("lost")
    t:ok(tone == "blue" and edge == "alarm" and not flash, "lost: blue in a red border")
    tone, edge, flash = B.Style("onyou")
    t:ok(tone == "red" and edge == "alarm" and flash, "on you by mistake: red, flashing")
    tone, edge, flash = B.Style("hold")
    t:ok(tone == "bands" and edge == "line" and not flash, "holding: the colour by the share")
    -- One figure, the bar's own.
    local name, num = B.Words("hold", 85.4, "Ana")
    t:ok(name == "Ana" and num == "85%", "whose it is and the bar's figure")
    name, num = B.Words("hold", nil, nil)
    t:ok(name == "yours" and num == "", "nobody near: yours, no 100%")
    name, num = B.Words("lost", 60)
    t:ok(name == "" and num == "60%", "lost: your figure")
    t:eq((B.Words("onyou", 70, "Ana")), "on you: Ana", "on you: said in words too")
    t:ok(B.Asks(false) == true and B.Asks(true) == false, "a party is asked, a raid isn't")
end)

ns:Register("test", "threat bar: every tank class counts as tanking", function(t)
    local P, E = ns.plateThreat, ns.rotation
    local function holds(class, assigned, power, form, fury) return P.Holds(E.UnitKind(class, assigned, power), class, form, fury) end
    t:ok(holds("DRUID", "NONE", 1), "a bear")
    t:ok(not holds("DRUID", "NONE", 3), "a cat doesn't")
    t:ok(holds("WARRIOR", "NONE", 1, "Defensive Stance"), "a warrior in Defensive Stance, no role chosen")
    t:ok(not holds("WARRIOR", "NONE", 1, "Battle Stance") and not holds("WARRIOR", "NONE", 1, nil), "in another stance: no")
    t:ok(holds("WARRIOR", "TANK", 1, "Battle Stance"), "with the Tank role: in any stance")
    t:ok(holds("PALADIN", "NONE", 0, nil, true), "a paladin with Righteous Fury up")
    t:ok(not holds("PALADIN", "NONE", 0, nil, false), "without it: no")
    t:ok(not holds("PALADIN", "HEALER", 0, nil, true), "a healer never")
    t:ok(holds("SHAMAN", "TANK", 0), "any class with the Tank role")
    t:ok(not holds("MAGE", "NONE", 0), "a mage doesn't")
end)

ns:Register("test", "threat bar: how \"is it on you\" is told while the game hides the numbers", function(t)
    local B = ns.plateThreat.bar
    t:eq(B.PickWay(true, true, true, true, true), "read", "readable: read")
    t:eq(B.PickWay(false, true, true, true, true), "state", "then the game's threat state")
    t:eq(B.PickWay(false, false, true, true, true), "alpha", "then a layer the game shows itself")
    t:eq(B.PickWay(false, false, false, true, true), "curve", "or by a curve")
    t:eq(B.PickWay(false, false, false, false, true), "target", "then who it's looking at")
    t:eq(B.PickWay(false, false, false, false, false), "two", "none of them: two thin bars")
    local own, theirs = B.Layout("alpha", true)
    t:ok(own == "whole" and theirs == "whole", "two layers in one place")
    own, theirs = B.Layout("two", true)
    t:ok(own == "top" and theirs == "bottom", "two thin bars: yours above")
    own, theirs = B.Layout("two", false)
    t:ok(own == "whole" and theirs == nil, "not tanking: your own share is enough")
    t:ok(B.Works(1, 0) and not B.Works(1, 1) and not B.Works(0.004, 0) and not B.Works(nil, 0), "a call that does nothing isn't trusted")
    t:ok(pcall(B.Calibrate), "trying them with a plain yes and no runs")
    t:ok(type(B.why.alpha) == "string" and type(B.why.curve) == "string", "and says what it found")
end)

ns:Register("test", "threat bar: what the game says about one mob becomes one bar", function(t)
    local B = ns.plateThreat.bar
    local r, can = {}, B.can
    local says = {}
    local function ask(who) local s = says[who]; if not s then return true end return true, unpack(s, 1, 4) end
    local two = { "party1", "party2" }
    local over = { Ask = ask, AskState = no, AskTarget = no, Hidden = hidden }
    with(B, over, function()
        B.can = {}
        says = { player = { true, 3, 100, 255 }, party1 = { false, 0, 48, 50 }, party2 = { false, 0, 81, 90 } }
        t:ok(B.Read(r, "nameplate1", true, two, false), "tanking, on you: shown")
        t:ok(r.mode == "hold" and r.closest == 81 and r.plain, "the closest of the others")
        says.player = { false, 0, 64, 70 }; says.party1 = { true, 3, 100, 255 }
        B.Read(r, "nameplate1", true, two, false)
        t:ok(r.mode == "lost" and r.mine == 64 and r.plain, "on someone else: your own")
        says.player = nil
        t:ok(B.Read(r, "nameplate1", true, two, false) and r.mode == "lost" and r.mine == 0, "a tank who hasn't touched it: lost, at 0")
        t:ok(not B.Read(r, "nameplate1", false, two, false), "anyone else who hasn't: nothing")
        says = {}
        t:ok(not B.Read(r, "nameplate1", true, two, false), "nobody of yours on its list: nothing")
        says = { player = { true, 3, 100, 255 } }
        t:ok(B.Read(r, "nameplate1", false, {}, false) and r.mode == "hold", "alone: yours, no alarm")
        t:ok(B.Read(r, "nameplate1", false, {}, true) and r.mode == "onyou", "in a raid nobody is asked, but it's not alone")
        -- Hidden.
        says = { player = { HID, HID, HID, HID }, party1 = { HID, HID, HID, HID } }
        t:ok(B.Read(r, "nameplate1", true, two, false), "hidden: shown")
        t:ok(r.mode == nil and r.way == "alpha" and not r.plain and hidden(r.tanking), "how it stands stays hidden: the game shows the layer")
        t:ok(r.has[1] and not r.has[2] and hidden(r.vals[1]) and r.name == nil and r.closest == nil, "a bar for each on its list, no name and no figure")
        B.can = { alpha = false }
        B.Read(r, "nameplate1", true, two, false)
        t:eq(r.way, "curve", "that refused: the curve")
        B.can = { alpha = false, curve = false }
        B.Read(r, "nameplate1", true, two, false)
        t:eq(r.way, "two", "both refused: two thin bars")
        B.AskTarget = function() return true, true end
        B.Read(r, "nameplate1", true, two, false)
        t:ok(r.way == "target" and r.mode == "hold" and not r.plain, "its target can be read: held, by that")
        B.AskState = function() return true, 0 end
        B.Read(r, "nameplate1", true, two, false)
        t:ok(r.way == "state" and r.mode == "lost" and not r.plain, "the game's threat state comes first")
    end)
    B.can = can
end)

-- What a layer shows, from its bars: how long the longest is and the colour on top there.
local function seen(l)
    local B = ns.plateThreat.bar
    local far, key, rank = 0, nil, 0
    local function look(b, name, n)
        if not b:IsShown() then return end
        local lo, hi = b:GetMinMaxValues()
        local v = math.max(lo, math.min(hi, b:GetValue()))
        if v > lo then
            if n > rank then rank, key = n, name end
            return v
        end
    end
    for _, s in ipairs(l.sets) do
        local v = look(s.base, "base", 1)
        if v and v > far then far = v end
        for i, b in ipairs(s.bands or {}) do look(b, i <= 2 and "yellow" or "red", i <= 2 and 2 or 3) end
    end
    if key == "base" then
        local r, g, b = l.sets[1].base:GetStatusBarColor()
        for name, c in pairs(B.COLORS) do
            if (name == "green" or name == "blue" or name == "red" or name == "yellow") and math.abs(c[1] - (r or -1)) < 0.02
                and math.abs(c[2] - g) < 0.02 and math.abs(c[3] - b) < 0.02 then key = name end
        end
    end
    return far, key
end

ns:Register("test", "threat bar: each sample is drawn right, readable and hidden", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local bars, why = P.secretBars, P.secretBarsWhy
    P.secretBars = nil
    local f = B.New(UIParent)
    f:SetSize(110, B.HEIGHT); f:SetPoint("CENTER")
    local want = { { 48, "green" }, { 81, "yellow" }, { 95, "red" }, { 64, "blue" }, { 45, "green" }, { 82, "yellow" }, { 94, "red" }, { 70, "red" } }
    t:eq(#X.ROWS, #want, "a sample for each thing it can say")
    for i, row in ipairs(X.ROWS) do
        local theirs = B.OfOthers(B.Mode(row.tank, row.holds, false))
        t:eq(B.Paint(f, X.Made(row, false)), "read", row.says .. " drawn")
        local far, key = seen(f.own)
        t:ok(math.abs(far - want[i][1]) < 0.5 and key == want[i][2], string.format("%s: %s at %s, wanted %s at %d", row.says, tostring(key), tostring(far), want[i][2], want[i][1]))
        t:ok(f.own:IsShown() and not f.others:IsShown(), "one layer")
        t:eq(f.own.flashing == true, i == 8, "flashes only when it's on you by mistake")
        -- The same, numbers hidden: which layer is the game's to say, so plain yes / no here.
        local way = X.HiddenWay()
        t:eq(B.Paint(f, X.Made(row, true, way)), way, "hidden: drawn by " .. way)
        far, key = seen(theirs and f.others or f.own)
        t:ok(math.abs(far - want[i][1]) < 0.5 and key == want[i][2], string.format("hidden, %s: %s at %s", row.says, tostring(key), tostring(far)))
        t:eq(f.others.num:GetText() or "", "", "no figure for the others while it's hidden")
        if way ~= "two" then
            local on, off = ns.api.Safe((theirs and f.others or f.own):GetAlpha()), ns.api.Safe((theirs and f.own or f.others):GetAlpha())
            t:ok(on == nil or off == nil or (on > 0.9 and off < 0.1), "only that layer shows: " .. tostring(on) .. ", " .. tostring(off))
        end
    end
    t:eq(P.secretBars, nil, "plain numbers prove nothing about hidden ones: the diagnostics don't claim it")
    -- Two thin bars.
    t:eq(B.Paint(f, X.Made(X.ROWS[4], true, "two")), "two", "two thin bars drawn")
    t:ok(f.own:IsShown() and f.others:IsShown() and not f.own.top:IsShown(), "both show, no words in half a bar")
    -- A game that won't fill a bar.
    P.secretBars = false
    t:eq(B.Paint(f, X.Made(X.ROWS[1], true, "two")), nil, "bars refused: not drawn, so the badge comes back")
    B.Off(f)
    t:ok(not f:IsShown() and not ns.pulse.Has(f.others.glow), "put away: nothing left flashing")
    P.secretBars, P.secretBarsWhy = bars, why
end)

ns:Register("test", "threat bar: a long name keeps clear of the figure", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local f = B.New(UIParent)
    f:SetSize(110, B.HEIGHT); f:SetPoint("CENTER")
    local r = X.Made(X.ROWS[3], false)
    r.name = "Averyveryverylongname"
    B.Paint(f, r)
    t:eq(f.own.num:GetText(), "95%", "the figure")
    local w = ns.api.Safe(f.own.num:GetStringWidth())
    t:ok(type(w) ~= "number" or w <= 28, "\"95%\" fits the room kept for it: " .. tostring(w))
    B.Off(f)
end)

ns:Register("test", "click: Flow Threat Bars shows every sample; its tick, its X, /flow threat sample and Flow Edit Mode", function(t)
    local X = ns.plateThreat.sample
    local shown, hid = X.Shown(), X.hidden
    local bars, why = ns.plateThreat.secretBars, ns.plateThreat.secretBarsWhy
    X.Show(false)
    t:ok(pcall(ns.commands.threat, "sample"), "/flow threat sample runs")
    t:ok(X.Shown() and #X.frame.plates == #X.ROWS, "all samples show")
    X.frame.tick:SetChecked(true)
    t:ok(pcall(X.frame.tick:GetScript("OnClick"), X.frame.tick), "the tick runs")
    t:eq(X.hidden, true, "as in a dungeon")
    t:ok((X.frame.note:GetText() or "") ~= "Full always means: about to switch.", "and the note says what's different")
    X.frame.tick:SetChecked(false)
    pcall(X.frame.tick:GetScript("OnClick"), X.frame.tick)
    t:eq(X.hidden, false, "and back")
    t:ok(pcall(X.frame.close:GetScript("OnClick"), X.frame.close) and not X.Shown(), "the X closes it")
    local e = ns:Get("editEntry", "threatbars")
    t:ok(e and e.sample and pcall(e.set, true) and e.get() == true, "Flow Edit Mode shows it")
    t:ok(pcall(e.set, false) and e.get() == false, "and puts it away")
    X.hidden = hid
    ns.plateThreat.secretBars, ns.plateThreat.secretBarsWhy = bars, why
    X.Show(shown)
end)

ns:Register("test", "click: a small threat badge instead of the bar, by its settings row and /flow threat bar", function(t)
    local P = ns.plateThreat
    local was = ns.db.plateThreat.badge
    local row
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == "A small threat badge instead of the bar" then row = d end end
    t:ok(row ~= nil, "a row in Flow Settings")
    if row then
        t:ok(pcall(row.set, true) and P.Badge() and row.get() == true, "ticked: the badge")
        t:ok(pcall(ns.commands.threat, "bar") and not P.Badge(), "/flow threat bar: the bar")
        t:ok(pcall(ns.commands.threat, "badge") and P.Badge(), "/flow threat badge")
        t:ok(pcall(row.set, false) and not P.Badge(), "unticked: the bar")
    end
    local ok, lines = pcall(P.bar.Lines)
    local text = ok and table.concat(lines, "\n") or tostring(lines)
    for _, word in ipairs({ "UnitThreatSituation", "SetAlphaFromBoolean", "EvaluateColorValueFromBoolean", "was told this session" }) do
        t:ok(ok and text:find(word, 1, true) ~= nil, "the diagnostics say about " .. word)
    end
    ns.db.plateThreat.badge = was
end)

ns:Register("test", "threat bar: a hidden value the game refuses is remembered and the next way is taken", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local can, why, note, bars, barsWhy = B.can, B.why, ns.problems.Note, P.secretBars, P.secretBarsWhy
    local noted
    B.can, B.why, P.secretBars = {}, {}, nil
    ns.problems.Note = function(_, where) noted = where end
    local f = B.New(UIParent)
    f.others.SetAlphaFromBoolean = function() error("not allowed") end
    local ok, err = pcall(function()
        B.can.curve = false
        t:eq(B.Paint(f, X.Made(X.ROWS[1], true, "alpha")), "two", "refused: two thin bars at once, not a blank")
        t:eq(B.can.alpha, false, "not tried again")
        t:ok(tostring(B.why.alpha):find("not allowed", 1, true) ~= nil and noted == "alpha", "why is kept, and on the problems list")
    end)
    B.can, B.why, ns.problems.Note, P.secretBars, P.secretBarsWhy = can, why, note, bars, barsWhy
    B.Off(f)
    if not ok then error(err, 0) end
end)

-- One bar of its own to draw on, with nothing known yet about what the game takes; what's noted goes into a list.
local function alone(fn)
    local P = ns.plateThreat
    local f, notes = P.bar.New(UIParent), {}
    with(P.bar, { can = {}, why = {}, Hidden = hidden }, function()
        local bars, why = P.secretBars, P.secretBarsWhy
        P.secretBars, P.secretBarsWhy = nil, nil
        local ok, err = pcall(with, ns.problems, { Note = function(kind, where, text)
            notes[#notes + 1] = { kind = kind, where = where, text = text }
            return notes[#notes]
        end },
            function() fn(f, notes) end)
        P.secretBars, P.secretBarsWhy = bars, why
        if not ok then error(err, 0) end
    end)
    P.bar.Off(f)
end

ns:Register("test", "threat bar: some of the group on a mob's list and others not, in any order, draws right (26.53.28)", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    alone(function(f, notes)
        local function say(n, ...)
            local r = X.Made(X.ROWS[1], true, "two")
            r.n, r.vals, r.has, r.listed = n, {}, {}, select("#", ...)
            for i = 1, select("#", ...) do local k = select(i, ...); r.vals[k], r.has[k] = 20 * k, true end
            local ok, way = pcall(B.Paint, f, r)
            t:ok(ok and way == "two", string.format("%d in the group, on its list %s: %s", n, table.concat({ ... }, " "), tostring(way)))
            for k = 1, 4 do
                local s = f.others.sets[k]
                t:eq(s ~= nil and s.base:IsShown() and true or false, r.has[k] == true, "the bar of number " .. k)
            end
        end
        say(4, 2)          -- (only the second: the first has no bar yet)
        say(1, 1)          -- (fewer in the group than before)
        say(4, 4)
        say(0)             -- (this is what stopped the bars on 28 Dec: bars 1 to 4 with one never made)
        t:ok(P.secretBars ~= false and #notes == 0, "nothing turned off, nothing on the problems list")
    end)
    alone(function(f)
        local r = X.Made(X.ROWS[1], true, "two")
        r.vals, r.has = { [3] = 40 }, { [3] = true }; r.n = 3
        B.Paint(f, r)
        t:ok(pcall(B.Paint, f, X.Made(X.ROWS[1], false)) and not f.others:IsShown(), "and a plain bar after it")
    end)
end)

ns:Register("test", "threat bar: only the game's own refusal turns the bars off, never a slip of Flow's (26.53.28)", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local function no2() error("not allowed", 0) end
    alone(function(f, notes)
        local r = X.Made(X.ROWS[1], true, "two")
        r.has = nil                      -- (a slip: what the code reads isn't there)
        t:ok(not pcall(B.Paint, f, r), "a slip is raised as the error it is")
        t:ok(P.secretBars == nil and next(B.can) == nil and #notes == 0, "nothing turned off, not called a refusal")
        t:ok(B.Paint(f, X.Made(X.ROWS[1], true, "two")) == "two", "the next one is drawn")
        -- The game's own call fails on a plain number: not about hidden ones either.
        f.others.sets[1].base.SetValue = no2
        t:ok(not pcall(B.Paint, f, X.Made(X.ROWS[1], true, "two")) and P.secretBars == nil, "a plain number that fails says nothing about hidden ones")
        r = X.Made(X.ROWS[1], true, "two")
        r.vals[1] = HID
        t:ok(B.Paint(f, r) == nil and P.secretBars == false, "a hidden number the game refuses: remembered")
        t:ok(#notes == 1 and notes[1].where == "fill" and notes[1].text:find("refused a hidden value", 1, true) ~= nil, "and noted as that")
        t:ok(not f:IsShown() and B.Paint(f, r) == nil and #notes == 1, "not tried again")
    end)
    -- On a nameplate: the error is on the problems list with its place, once, and the badge stands in for that look.
    local slip = "Interface/AddOns/Flow/Modules/PlateThreatBar.lua:323: attempt to index local 's' (a nil value)"
    with(P, { lastError = false }, function()
        alone(function(_, notes)
            with(B, { Update = function() error(slip, 0) end }, function()
                t:ok(P.DrawBar({}, "nameplate1", true, false) == nil and P.DrawBar({}, "nameplate1", true, false) == nil, "no bar this time")
            end)
            t:ok(#notes == 1 and notes[1].kind == "lua error" and notes[1].where == "Modules/PlateThreatBar.lua:323", "a Lua error of Flow's, once")
            t:ok(P.secretBars == nil, "and the bars stay on")
            with(B, { Update = function() return true end }, function() t:eq(P.DrawBar({}, "nameplate1", true, false), true, "drawn again at the next look") end)
        end)
    end)
end)
