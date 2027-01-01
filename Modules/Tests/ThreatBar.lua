-- Self-tests for the threat bar on nameplates (Modules/PlateThreatBar.lua, PlateTank.lua, PlateThreatSample.lua) and the
-- combo dots under it (PlateCombo.lua).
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

ns:Register("test", "threat bar: the scale, the colours and what each mode looks like (26.53.87)", function(t)
    local B = ns.plateThreat.bar
    t:eq(B.Top(42), 1950, "a full track at 42")
    t:eq(B.Top(60), 3950, "and at 60")
    t:ok(B.Top(1) == 100 and B.Top(nil) == B.Top(60), "never nothing; a level nobody knows is 60")
    t:ok(B.Band(74) == "green" and B.Band(75) == "orange" and B.Band(89) == "orange" and B.Band(90) == "red" and B.Band(nil) == "green", "green, orange from 75, red-orange from 90")
    local behind, front, edge, blink, along = B.Style("hold")
    t:ok(behind == "blue" and front == "bands" and edge == "line" and not blink and along, "you hold it: your blue, the closest along it")
    behind, front, edge, blink, along = B.Style("pull")
    t:ok(behind == "blue" and front == "bands" and edge == "line" and not blink and along, "the tank holds it: the same picture")
    behind, front, edge, blink = B.Style("lost")
    t:ok(behind == "taken" and front == "blue" and edge == "alarm" and not blink, "lost: red for who has it, your blue in front, a red edge")
    behind, front, edge, blink = B.Style("onyou")
    t:ok(behind == "taken" and front == "blue" and edge == "alarm" and blink, "on you by mistake: red, flashing")
    behind, front, edge, blink, along = B.Style("loose")
    t:ok(behind == "blue" and front == "green" and edge == "line" and not blink and not along, "the tank hasn't got it: both on the one scale")
    t:eq(select(2, B.Style("loose", true)), "red", "past whoever has it: red-orange")
    t:ok(B.LeadShare(0) == 0 and B.LeadShare(1) == 75 and B.LeadShare(2) == 90 and B.LeadShare(3) == 100 and B.LeadShare(nil) == nil, "a raid's tank: the game's four steps")
    t:ok(B.Alpha(1) == 1 and B.Alpha(0.6) == 1 and B.Alpha(nil) == 1, "as bright as the bar needs, whatever the plate")
    t:near(B.Alpha(0.24), 0.4, 0.01, "but one behind a wall stays faint")
    t:ok(B.DIM.blue[3] < B.COLORS.blue[3] and B.DIM.red[1] < B.COLORS.red[1], "other enemies' bars are dimmer than your target's")
    t:ok(B.HEIGHT <= 5 and B.TARGET_HEIGHT <= 5, "slim")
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

-- A made-up group to ask about one mob. says[unit] = { state, share, threat } or nil (not on its list).
local function group(o)
    return { tank = o.tank or false, main = o.main, units = o.units or {}, tanks = o.tanks or {}, raid = o.raid or false, count = o.count or false, top = 1000, holds = {} }
end
local function asking(says, fn, over)
    local B = ns.plateThreat.bar
    local all = {
        Hidden = hidden,
        InFight = function() return true end,
        AskState = function(who) local s = says[who]; return true, s and s[1] end,
        Ask = function(who)
            local s = says[who]
            if not s then return true end
            return true, s.on, s.status or s[1], s[2], s[2], s[3]
        end,
        AskLead = function() return true, says.lead end,
    }
    for k, v in pairs(over or {}) do all[k] = v end
    with(B, all, function()
        with(B, { stateRead = 0, stateHidden = 0, failed = {} }, fn)
    end)
end

ns:Register("test", "threat bar: damage or healing, how it stands on one mob (26.53.87)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1" } }
    asking({ player = { 0, 30, 250 }, party1 = { 3, 100, 900 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull", "the tank has it")
        t:ok(r.back == 900 and r.n == 1 and r.vals[1] == 30 and r.tankOn, "blue: the tank's threat; in front: your share of what turns it")
    end)
    asking({ party1 = { 3, 100, 40 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull" and r.back == 40 and not r.has[1], "the tank just pulled: a bar at once, you not on its list yet")
    end)
    asking({ player = { 1, 80, 400 }, party1 = { 0, 60, 90 }, party2 = { 3, 100, 380 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "loose" and r.back == 90 and r.vals[1] == 400 and r.past, "on another: the tank's blue, your threat on the same scale, past the holder")
    end)
    asking({ party2 = { 3, 100, 380 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "loose" and r.back == nil and not r.has[1] and not r.tankOn, "the tank hasn't touched it: an empty track")
    end)
    asking({ player = { 3, 100, 500 }, party1 = { 0, 70, 350 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "onyou" and r.back == 500 and r.vals[1] == 70, "on you: yours behind, how near the tank is in front")
    end)
    asking({}, function() t:ok(not B.Read(r, "nameplate1", g), "nobody of yours on its list: nothing") end)
    asking({ player = { 3, 100, 5 } }, function() t:ok(not B.Read(r, "nameplate1", g), "not in a fight: nothing, and nobody asked") end, { InFight = function() return false end })
    -- No tank anywhere; a pet that is one; alone.
    asking({ player = { 0, 30, 100 }, party2 = { 3, 100, 300 } }, function()
        local none = group{ units = { "party1", "party2" }, count = true }
        t:ok(B.Read(r, "nameplate1", none) and r.mode == "loose" and r.back == nil and r.vals[1] == 100, "no tank known: only yours")
        t:ok(none.holds.party2 == 1 and none.holds.party1 == nil, "and who it's on is counted")
    end)
    asking({ player = { 0, 50, 100 }, pet = { 3, 100, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", group{ main = "pet", units = { "pet" } }) and r.mode == "pull" and r.back == 300, "your pet holds it: its blue, your share")
    end)
    asking({ player = { 3, 100, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", group{}) and r.mode == "hold" and r.back == 300, "alone: simply yours, no alarm")
    end)
end)

ns:Register("test", "threat bar: tanking, how it stands on one mob (26.53.87)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ tank = true, main = "player", units = { "party1", "party2", "pet" } }
    asking({ player = { 3, 100, 800 }, party1 = { 0, 20, 100 }, pet = { 0, 81, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "hold" and r.back == 800, "yours")
        t:ok(r.n == 3 and r.vals[1] == 20 and not r.has[2] and r.vals[3] == 81, "a bar for each of the others on its list, pets too")
    end)
    asking({ player = { 0, 60, 300 }, party2 = { 3, 100, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.back == 500 and r.vals[1] == 60 and r.tankOn and not r.whole, "lost: who has it behind, yours in front")
    end)
    asking({ party2 = { 3, 100, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.back == 500 and not r.has[1] and not r.tankOn, "you haven't touched it: nothing in front")
    end)
    asking({ player = { 0, 60, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.whole and r.vals[1] == 60, "on someone nobody asked about: the whole track is theirs")
    end)
    -- Two tanks.
    local two = group{ tank = true, main = "player", units = { "party1", "party2" }, tanks = { "party1" } }
    asking({ player = { 0, 40, 200 }, party1 = { 3, 100, 700 } }, function()
        t:ok(B.Read(r, "nameplate1", two) and r.mode == "pull" and r.back == 700 and r.vals[1] == 40, "the other tank has it: theirs, no alarm")
    end)
    local dps = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1", "party2" } }
    asking({ player = { 0, 40, 200 }, party1 = { 0, 10, 50 }, party2 = { 3, 100, 700 } }, function()
        t:ok(B.Read(r, "nameplate1", dps) and r.mode == "pull" and r.back == 700, "two tanks, you're neither: the one it's on")
    end)
    -- A raid: nobody but the tanks is asked.
    asking({ player = { 3, 100, 900 }, lead = 2 }, function()
        t:ok(B.Read(r, "nameplate1", group{ tank = true, main = "player", raid = true }) and r.mode == "hold" and r.n == 1 and r.vals[1] == 90, "a raid's tank: how near the next one is, by the game's own step")
    end)
    asking({ player = { 0, 30, 100 } }, function()
        t:ok(B.Read(r, "nameplate1", group{ raid = true }) and r.mode == "loose" and r.back == nil and r.vals[1] == 100, "a raid with no tank named: your own bar only")
    end)
end)

ns:Register("test", "threat bar: with the numbers hidden it reads the same, and nothing hidden is compared (26.53.87)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1" } }
    local function h(state) return { state, HID, HID, on = HID, status = HID } end
    asking({ player = h(0), party1 = h(3) }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull" and hidden(r.back) and hidden(r.vals[1]) and r.has[1], "a dungeon: who has it is read, the amounts are handed on")
        t:eq(B.stateHidden, 0, "nothing noted as hidden that wasn't")
    end)
    asking({ player = h(HID), party1 = h(HID) }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull", "even that hidden: under the tank")
        t:ok(B.stateHidden > 0, "and it's counted")
        t:ok(B.Read(r, "nameplate1", group{ tank = true, main = "player", units = { "party1" } }) and r.mode == "hold", "a tank: holding")
    end)
    asking({ player = { 0, 30, 10 }, party1 = { 3, 100, 90 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull", "a game without that call: by the other one")
    end, { AskState = function() return false end })
    asking({}, function()
        t:ok(not B.Read(r, "nameplate1", g) and B.failed.UnitDetailedThreatSituation ~= nil, "a call that fails is noted, and nothing shows")
    end, { AskState = function() return false end, Ask = function() return false, "no" end })
end)

ns:Register("test", "threat bar: who the tank is, and it stays put (26.53.87)", function(t)
    local K = ns.plateTank
    local function pick(o)
        o.units, o.role, o.form, o.dead, o.holds = o.units or { "party1", "party2", "pet" }, o.role or {}, o.form or {}, o.dead or {}, o.holds or {}
        local u, why = K.Pick(o)
        return tostring(u) .. " " .. why
    end
    t:eq(pick{ tanking = true, role = { party1 = true } }, "player you", "you, while you tank")
    t:eq(pick{ role = { party2 = true }, form = { party1 = true }, holds = { party1 = 4 } }, "party2 role", "the Tank role first")
    t:eq(pick{ role = { party2 = true }, form = { party1 = true }, dead = { party2 = true } }, "party1 form", "a dead one is no tank")
    t:eq(pick{ form = { party1 = true }, holds = { party2 = 4 } }, "party1 form", "then a bear")
    t:eq(pick{ holds = { party1 = 1, party2 = 3 } }, "party2 holds", "else whoever most of them are on")
    t:eq(pick{ holds = { party1 = 2, party2 = 2 }, prev = "party2" }, "party2 holds", "even: who it was")
    t:eq(pick{ units = { "pet", "party1" }, holds = { pet = 2, party1 = 2 } }, "party1 holds", "even: people before pets")
    t:eq(pick{ holds = { pet = 3, party1 = 1 } }, "pet holds", "a pet that holds them is the tank")
    t:eq(pick{ units = { "pet" } }, "pet pet", "with only your pet: your pet")
    t:eq(pick{}, "nil nobody", "nobody known yet")
    -- Settled.
    local s = {}
    t:eq(K.Settle(s, "party1", "holds", false, 0), "party1", "the first is taken at once")
    t:eq(K.Settle(s, "party2", "holds", false, 1), "party1", "someone else leads for a moment: it stays")
    t:eq(K.Settle(s, "party1", "holds", false, 2), "party1", "and it was only a moment")
    K.Settle(s, "party2", "holds", false, 10)
    t:eq(K.Settle(s, "party2", "holds", false, 10 + K.LEAD), "party2", "for good: theirs")
    t:eq(K.Settle(s, nil, "nobody", false, 20), "party2", "nobody leads: still theirs")
    t:eq(K.Settle(s, "player", "you", false, 21), "player", "you turn bear: at once")
    t:eq(K.Settle(s, "party1", "holds", true, 22), "party1", "you turn back: at once")
    t:eq(K.Settle(s, nil, "nobody", true, 23), nil, "gone and nobody else: nobody")
    t:ok(pcall(K.Look, false, false, GetTime()) and pcall(K.Done) and type(K.Line()) == "string", "a look at the group you're in runs")
    K.Reset()
end)

-- What a bar shows: how long the one behind is, how far the longest in front reaches and in which colour, the tint of
-- the rest of the track.
local function seen(f)
    local B = ns.plateThreat.bar
    local function full(b)
        if not b:IsShown() then return 0 end
        local lo, hi = b:GetMinMaxValues()
        return (math.max(lo, math.min(hi, b:GetValue())) - lo) / (hi - lo)
    end
    local function named(b)
        local r, g, bl = b:GetStatusBarColor()
        for _, name in ipairs({ "green", "blue", "taken", "orange", "red" }) do
            local c = B.COLORS[name]
            if math.abs(c[1] - r) < 0.02 and math.abs(c[2] - g) < 0.02 and math.abs(c[3] - bl) < 0.02 then return name end
        end
    end
    local far, key, rank, tinted = 0, nil, 0, "none"
    local function look(s)
        if not s or not s.base:IsShown() then return end
        local v, k, n = full(s.base), named(s.base), 1
        if full(s.marks[1]) == 1 and tinted == "none" then tinted = "warn" end
        if full(s.marks[2]) == 1 then tinted = "alert" end
        if full(s.marks[3]) == 1 then k, n = "orange", 2 end
        if full(s.marks[4]) == 1 then k, n = "red", 3 end
        far = math.max(far, v)
        if n > rank then key, rank = k, n end
    end
    look(f.own)
    for i = 1, f.most do look(f.sets[i]) end
    return full(f.back), f.back:IsShown() and named(f.back) or "none", far, key or "none", tinted
end

-- One bar of its own to draw on, with nothing known yet about what the game takes; what's noted goes into a list.
local function alone(fn)
    local P = ns.plateThreat
    local f, notes = P.bar.New(UIParent), {}
    f:SetSize(110, P.bar.HEIGHT); f:SetPoint("CENTER")
    with(P.bar, { Hidden = hidden }, function()
        local bars, why = P.secretBars, P.secretBarsWhy
        P.secretBars, P.secretBarsWhy = nil, nil
        local ok, err = pcall(with, ns.problems, { Note = function(kind, where, text)
            notes[#notes + 1] = { kind = kind, where = where, text = text }
            return notes[#notes]
        end }, function() fn(f, notes) end)
        P.secretBars, P.secretBarsWhy = bars, why
        if not ok then error(err, 0) end
    end)
    P.bar.Off(f)
end

-- Each thing it can say. (The window shows a few of them: PlateThreatSample.lua.)
local SAID = {
    { mode = "hold", back = 0.80, vals = { 20, 12 }, says = "yours, well ahead" }, { mode = "hold", back = 0.15, vals = { 30 }, says = "yours, barely hit" },
    { mode = "hold", back = 0.55, vals = { 82, 35 }, says = "someone close" }, { mode = "hold", back = 0.55, vals = { 95, 60 }, says = "about to lose it" },
    { mode = "lost", back = 0.55, vals = { 60 }, says = "on someone else" }, { mode = "lost", back = 0.30, vals = {}, says = "on someone else, not hit by you" },
    { mode = "pull", back = 0.80, vals = { 35 }, says = "the tank has plenty" }, { mode = "pull", back = 0.15, vals = { 40 }, says = "the tank has little" },
    { mode = "pull", back = 0.55, vals = { 82 }, says = "careful" }, { mode = "pull", back = 0.55, vals = { 94 }, says = "about to turn on you" },
    { mode = "loose", vals = {}, says = "the tank hasn't touched it" }, { mode = "onyou", back = 0.55, vals = { 60 }, says = "on you" },
}
ns:Register("test", "threat bar: each thing it can say is drawn so (26.53.87)", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local want = { -- behind, its colour, in front, its colour, the rest of the track
        { 0.80, "blue", 0.20, "green", "none" }, { 0.15, "blue", 0.30, "green", "none" }, { 0.55, "blue", 0.82, "orange", "warn" }, { 0.55, "blue", 0.95, "red", "alert" },
        { 0.55, "taken", 0.60, "blue", "none" }, { 0.30, "taken", 0, "none", "none" },
        { 0.80, "blue", 0.35, "green", "none" }, { 0.15, "blue", 0.40, "green", "none" }, { 0.55, "blue", 0.82, "orange", "warn" }, { 0.55, "blue", 0.94, "red", "alert" },
        { 0, "none", 0, "none", "none" }, { 0.55, "taken", 0.60, "blue", "none" },
    }
    t:eq(#SAID, #want, "one for each thing it can say")
    alone(function(f)
        for i, w in ipairs(want) do
            local row = SAID[i]
            t:eq(B.Paint(f, X.Made(row), true), row.mode, row.says .. " drawn")
            local back, backKey, far, key, tinted = seen(f)
            t:ok(math.abs(back - w[1]) < 0.01 and backKey == w[2], string.format("%s: behind %s at %.2f, wanted %s", row.says, backKey, back, w[2]))
            t:ok(math.abs(far - w[3]) < 0.01 and key == w[4] and tinted == w[5], string.format("%s: in front %s at %.2f, the track %s; wanted %s, %s", row.says, key, far, tinted, w[4], w[5]))
            t:eq(f.flashing, row.mode == "onyou", "flashes only when it's on you by mistake")
        end
        t:eq(P.secretBars, nil, "plain numbers prove nothing about hidden ones: the diagnostics don't claim it")
        -- On the one scale, on the whole track.
        B.Paint(f, { mode = "loose", top = 1000, back = 300, n = 1, vals = { 500 }, has = { true }, past = true }, true)
        local back, _, far, key = seen(f)
        t:ok(math.abs(back - 0.3) < 0.01 and math.abs(far - 0.5) < 0.01 and key == "red" and f.own.base:IsShown() and not f.sets[1].base:IsShown(), "the tank hasn't got it: yours on the tank's own scale")
        B.Paint(f, { mode = "pull", top = 1000, back = 5000, n = 1, vals = { 10 }, has = { true } }, true)
        t:ok(math.abs((seen(f)) - 1) < 0.01 and not f.own.base:IsShown(), "more than a full track is a full one")
        B.Off(f)
        t:ok(not f:IsShown() and not ns.pulse.Has(f.glow), "put away: nothing left flashing")
        t:ok(B.Paint(f, X.Made(X.ROWS[1]), false) == "hold" and f:IsShown(), "and it comes back")
        t:near((f.back:GetStatusBarColor()), B.DIM.blue[1], 0.02, "not your target: dimmer")
    end)
end)

ns:Register("test", "threat bar: some of the group on a mob's list and others not, in any order, draws right (26.53.28)", function(t)
    local P = ns.plateThreat
    local B = P.bar
    alone(function(f, notes)
        local function say(n, ...)
            local r = { mode = "hold", top = 1000, back = 500, n = n, vals = {}, has = {} }
            for i = 1, select("#", ...) do local k = select(i, ...); r.vals[k], r.has[k] = 20 * k, true end
            local ok, mode = pcall(B.Paint, f, r, true)
            t:ok(ok and mode == "hold", string.format("%d in the group, on its list %s: %s", n, table.concat({ ... }, " "), tostring(mode)))
            for k = 1, 4 do
                local s = f.sets[k]
                t:eq(s ~= nil and s.base:IsShown() and true or false, r.has[k] == true, "the bar of number " .. k)
            end
        end
        say(4, 2)          -- (only the second: the first has no bar yet)
        say(1, 1)          -- (fewer in the group than before)
        say(4, 4)
        say(0)             -- (this is what stopped the bars on 28 Dec: bars 1 to 4 with one never made)
        t:ok(P.secretBars ~= false and #notes == 0, "nothing turned off, nothing on the problems list")
    end)
end)

ns:Register("test", "threat bar: only the game's own refusal turns the bars off, never a slip of Flow's (26.53.28)", function(t)
    local P = ns.plateThreat
    local B, X = P.bar, P.sample
    local function no2() error("not allowed", 0) end
    alone(function(f, notes)
        local r = X.Made(X.ROWS[1])
        r.has = nil                      -- (a slip: what the code reads isn't there)
        t:ok(not pcall(B.Paint, f, r, true), "a slip is raised as the error it is")
        t:ok(P.secretBars == nil and #notes == 0, "nothing turned off, not called a refusal")
        t:eq(B.Paint(f, X.Made(X.ROWS[1]), true), "hold", "the next one is drawn")
        -- The game's own call fails on a plain number: not about hidden ones either.
        f.sets[1].base.SetValue = no2
        t:ok(not pcall(B.Paint, f, X.Made(X.ROWS[1]), true) and P.secretBars == nil, "a plain number that fails says nothing about hidden ones")
        r = X.Made(X.ROWS[1])
        r.vals[1] = HID
        t:ok(B.Paint(f, r, true) == nil and P.secretBars == false, "a hidden number the game refuses: remembered")
        t:ok(#notes == 1 and notes[1].where == "fill" and notes[1].text:find("refused a hidden value", 1, true) ~= nil, "and noted as that")
        t:ok(not f:IsShown() and B.Paint(f, r, true) == nil and #notes == 1, "not tried again")
    end)
    -- On a nameplate: the error is on the problems list with its place, once, and the badge stands in for that look.
    local slip = "Interface/AddOns/Flow/Modules/PlateThreatBar.lua:323: attempt to index local 's' (a nil value)"
    with(P, { lastError = false }, function()
        alone(function(_, notes)
            with(B, { Update = function() error(slip, 0) end }, function()
                t:ok(P.DrawBar({}, "nameplate1", {}, false) == nil and P.DrawBar({}, "nameplate1", {}, false) == nil, "no bar this time")
            end)
            t:ok(#notes == 1 and notes[1].kind == "lua error" and notes[1].where == "Modules/PlateThreatBar.lua:323", "a Lua error of Flow's, once")
            t:ok(P.secretBars == nil, "and the bars stay on")
            with(B, { Update = function() return true end }, function() t:eq(P.DrawBar({}, "nameplate1", {}, false), true, "drawn again at the next look") end)
        end)
    end)
end)

ns:Register("test", "threat bar: it steps into the health bar while the mob casts, and nothing grows (26.53.87)", function(t)
    local P, PC = ns.plateThreat, ns.plateCombo
    local B = P.bar
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(110, 40); plate:SetPoint("CENTER")
    local health = CreateFrame("StatusBar", nil, plate)
    health:SetSize(110, 10); health:SetPoint("CENTER")
    plate.UnitFrame = { healthBar = health }
    local f = B.New(plate, 10)
    local casting = false
    with(PC, { Casting = function() return casting end }, function()
        B.Place(f, plate, "nameplate1", false)
        local point, on, to, _, y = f:GetPoint(1)
        t:ok(point == "TOPLEFT" and on == health and to == "BOTTOMLEFT" and y == -B.DROP, "right under the health bar")
        t:near(f:GetHeight(), B.HEIGHT, 0.1, "slim")
        casting = true
        B.Place(f, plate, "nameplate1", true)
        point, on, to, _, y = f:GetPoint(1)
        t:ok(point == "BOTTOMLEFT" and on == health and to == "BOTTOMLEFT" and y == 0, "casting: on the edge inside it, the cast bar left alone")
        t:near(f:GetHeight(), B.TARGET_HEIGHT, 0.1, "your target's a little higher")
        casting = false
        B.Place(f, plate, "nameplate1", true)
        t:eq((f:GetPoint(1)), "TOPLEFT", "and back")
    end)
    t:ok(B.DROP + B.TARGET_HEIGHT + 1 + PC.DROP + PC.HEIGHT + 1 <= 18, "the bar and the dots fit the room the game keeps for a cast bar")
    B.Off(f); plate:Hide()
end)

ns:Register("test", "threat bar: it goes on while the others fight, and stops when nothing shows (26.53.87)", function(t)
    local P = ns.plateThreat
    t:ok(P.Goes(true, 0), "you're fighting")
    t:ok(P.Goes(false, 2), "the tank is, you aren't yet")
    t:ok(not P.Goes(false, 0), "nobody is")
    t:runs("a look now", P.LookNow)
    t:runs("the lines", P.Lines)
end)

ns:Register("test", "combo dots: green when a finisher of the rotation's could be cast now (26.53.87)", function(t)
    local PC = ns.plateCombo
    local list = { { spell = "Claw" }, { spell = "Bite", at = 4 }, { spell = "Rip", at = 4 } }
    local function fin(s) return s == "Bite" or s == "Rip" end
    local energy, points = 100, 0
    local function can(rule) return energy >= 35 and points >= (rule.at or 0) end
    local function ready(p) points = p; return PC.ReadyOf(list, p, fin, can) end
    t:ok(not ready(0) and not ready(3), "too few points for Flow's advice to spend: not yet")
    t:ok(ready(4) and ready(5), "enough, and the energy for it: green")
    energy = 20
    t:ok(not ready(5), "no energy: not now")
    energy = 100
    t:ok(not PC.ReadyOf({ { spell = "Claw" } }, 5, fin, can), "a list without a finisher: never")
    t:ok(not PC.ReadyOf(nil, 5, fin, can), "no rotation: never")
    t:eq(ns.fightKinds.Of("Ferocious Bite"), "finisher", "which spells those are is Flow Buttons' own list")
    t:runs("asked of the rotation as it is now", PC.Ready, 5)
    -- Drawn.
    local f = PC.New(UIParent)
    PC.Draw(f, 3, 5, false)
    local function is(k, c) local r, g, b = f.dots[k].fill:GetVertexColor(); return math.abs(r - c[1]) < 0.02 and math.abs(g - c[2]) < 0.02 and math.abs(b - c[3]) < 0.02 end
    local combo = { PC.BarColor(_G.PowerBarColor) }
    t:ok(#f.dots == 5 and is(3, combo) and is(4, PC.EMPTY), "three filled of five")
    PC.Draw(f, 5, 5, true)
    t:ok(is(1, PC.GREEN) and is(5, PC.GREEN), "all green")
    PC.Draw(f, 2, 5, true)
    t:ok(is(2, PC.GREEN) and is(3, PC.EMPTY), "an empty one stays dark")
    t:near(f:GetWidth(), 5 * PC.HEIGHT + 4 * PC.GAP, 0.1, "small, not as wide as the plate")
end)

ns:Register("test", "click: Flow Unit Frames shows every sample; its X, /flow threat config and Flow Edit Mode", function(t)
    local X, P = ns.plateThreat.sample, ns.editPanes
    local back, off = ns.tests.HudWas(), ns.db.plateThreat.off
    P.Close()
    ns.db.plateThreat.off = nil
    t:ok(pcall(ns.commands.threat, "config"), "/flow threat config runs")
    t:ok(X.Shown() and #X.page.plates == #X.ROWS, "all samples show")
    local dots = 0
    for i, p in ipairs(X.page.plates) do
        t:eq(p.bar:IsShown() and true or false, X.ROWS[i].mode ~= nil, "drawn: " .. tostring(p.says:GetText()))
        if p.dots and p.dots:IsShown() then dots = dots + 1 end
    end
    t:eq(dots, 1, "combo points on your target")
    t:ok(pcall(P.frame.close:GetScript("OnClick"), P.frame.close) and not X.Shown(), "the X closes it")
    local e = ns:Get("editEntry", "threatbars")
    t:ok(e and e.sample and pcall(e.set, true) and e.get() == true, "Flow Edit Mode shows it")
    t:ok(pcall(e.set, false) and e.get() == false, "and puts it away")
    ns.db.plateThreat.off = off
    back()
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
    for _, word in ipairs({ "UnitThreatSituation", "full at", "the tank:", "SetNamePlateSize", "readable" }) do
        t:ok(ok and text:find(word, 1, true) ~= nil, "the diagnostics say about " .. word)
    end
    ns.db.plateThreat.badge = was
end)
