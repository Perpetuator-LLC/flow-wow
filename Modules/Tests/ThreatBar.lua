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

ns:Register("test", "threat bar: three colours, one gray, and whose turn it is to warn (26.53.276)", function(t)
    local B = ns.plateThreat.bar
    t:ok(B.Band(74) == "green" and B.Band(75) == "yellow" and B.Band(89) == "yellow" and B.Band(90) == "red" and B.Band(nil) == "green", "green, yellow from 75, red from 90")
    for _, w in ipairs({ { "pull", "mine", false }, { "loose", "mine", false }, { "onyou", "red", false }, { "hold", "theirs", false }, { "lost", "red", true } }) do
        local by, gone = B.Style(w[1])
        t:ok(by == w[2] and gone == w[3], w[1] .. ": your line's colour goes by " .. w[2])
    end
    with(B, { Hidden = hidden }, function()
        local function key(mode, mine, ...) return B.Key({ mode = mode, mine = mine, n = select("#", ...), vals = { ... } }) end
        t:eq(key("pull", 40, 100) .. " " .. key("pull", 80, 100) .. " " .. key("loose", 93, 100) .. " " .. key("onyou", 100, 20), "green yellow red red", "not tanking")
        t:eq(key("hold", 100) .. " " .. key("hold", 100, 20, 60) .. " " .. key("hold", 100, 20, 97) .. " " .. key("lost", 20, 100), "green green yellow red", "tanking: yellow at the most while it's yours")
        t:eq(key("pull", HID, 100) .. " " .. key("hold", 100, HID) .. " " .. key("hold", 100, HID, 80) .. " " .. key("hold", 100, 80, HID) .. " " .. key("lost", HID, 100),
            "plain plain yellow yellow red", "hidden: in no colour where it would have to be compared")
    end)
    local g = B.COLORS.gray
    t:ok(math.max(g[1], g[2], g[3]) - math.min(g[1], g[2], g[3]) < 0.05, "gray is gray")
    for key, c in pairs(B.COLORS) do
        if key ~= "gray" then t:ok(math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3]) > 0.4 and c[3] < 0.3, key .. " is far from it, and from mana's blue") end
    end
    t:ok(B.LeadShare(0) == 0 and B.LeadShare(1) == 75 and B.LeadShare(2) == 90 and B.LeadShare(3) == 100 and B.LeadShare(nil) == nil, "a raid's tank: the game's four steps")
    t:ok(B.Alpha(1) == 1 and B.Alpha(0.6) == 1 and B.Alpha(nil) == 1, "as bright as the bar needs, whatever the plate")
    t:near(B.Alpha(0.24), 0.4, 0.01, "but one behind a wall stays faint")
    t:ok(B.DIM.gray[3] < B.COLORS.gray[3] and B.DIM.red[1] < B.COLORS.red[1], "other enemies' bars are dimmer than your target's")
    t:ok(B.HEIGHT <= 5 and B.TARGET_HEIGHT <= 5, "slim")
end)

ns:Register("test", "threat bar: your line is about half as high as the band, in its middle, gray over and under it at every size (26.53.276)", function(t)
    local B, S, was = ns.plateThreat.bar, ns.plateSlim, {}
    for px = B.LEAST, 24 do
        local inset = B.Inset(px)
        local mine = px - 2 * inset
        t:ok(inset >= 1 and mine >= 1 and mine <= px * 0.72 and mine >= px * 0.28, string.format("%d pixels: %d of yours, %d of gray over and under", px, mine, inset))
    end
    for _, w in ipairs({ { 3, 1 }, { 4, 2 }, { 5, 3 }, { 7, 3 }, { 8, 4 }, { 18, 8 } }) do t:eq(w[1] - 2 * B.Inset(w[1]), w[2], w[1] .. " pixels") end
    local f = B.New(UIParent, 1, true)
    f:SetSize(110, 4); f:SetPoint("CENTER")
    for _, k in ipairs({ 0.71, 1, 1.35, 1.8, 2.4 }) do
        local sizes = {}
        for _, d in ipairs(S.SIZES) do sizes[#sizes + 1] = d; sizes[#sizes + 1] = S.Alone(10, d) end
        for _, l in ipairs(S.LETTERS) do sizes[#sizes + 1] = S.Inside(l.size, false) end
        for _, d in ipairs(sizes) do
            local L = S.Lay(d, k, { threat = true, combo = true }, was)
            t:ok(L.threat * k > B.LEAST - 0.001, "the band is never under three pixels")
            t:eq(S.Lay(d, k, { threat = true, thin = true, casting = true }).cast, L.threat, string.format("%d at %.2f: a thin cast is as high as the threat (26.53.277)", d.threat, k))
            B.Shape(f, L.threat, k)
            local top = select(5, f.mine:GetPoint(1))
            local foot = L.threat * k + top * k - f.mine:GetHeight() * k
            t:ok(-top * k > 0.9 and math.abs(-top * k - foot) < 0.1, string.format("%d at %.2f: as much gray over it as under", d.threat, k))
            t:near(f.mine:GetHeight() * k, math.floor(f.mine:GetHeight() * k + 0.5), 0.05, "whole pixels")
        end
    end
    t:near(S.Lay(S.SIZES[1], 1, { threat = true, power = true }).threat, S.SIZES[1].threat, 0.001, "a unit frame's second line is its power: as it was")
    t:near(S.Lay(S.SIZES[1], 1, { threat = true, power = true, thin = true }).cast, S.SIZES[1].threat, 0.001, "and so is a thin cast there")
    B.Off(f)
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
    return { tank = o.tank or false, main = o.main, units = o.units or {}, tanks = o.tanks or {}, raid = o.raid or false, count = o.count or false, holds = {} }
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

ns:Register("test", "threat bar: damage or healing, how it stands on one mob (26.53.276)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1" } }
    local function is(mode, mine, ...)
        if r.mode ~= mode or r.mine ~= mine or r.n ~= select("#", ...) then return false end
        for i = 1, r.n do if r.vals[i] ~= select(i, ...) then return false end end
        return true
    end
    asking({ player = { 0, 30, 250 }, party1 = { 3, 100, 900 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("pull", 30, 100) and r.tankOn, "the tank has it: the full width; yours: your share of what turns it")
    end)
    asking({ party1 = { 3, 100, 40 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("pull", nil, 100), "the tank just pulled: a bar at once, you not on its list yet")
    end)
    asking({ player = { 1, 80, 400 }, party1 = { 0, 60, 90 }, party2 = { 3, 100, 380 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("loose", 80, 100), "on another: theirs the full width, yours your share of it")
    end)
    asking({ party2 = { 3, 100, 380 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("loose", nil, 100) and not r.tankOn, "neither you nor the tank touched it")
    end)
    asking({ player = { 3, 100, 500 }, party1 = { 0, 70, 350 }, party2 = { 0, 90, 450 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("onyou", 100, 70), "on you: yours the full width, the tank coming up behind")
    end)
    asking({ player = { 3, 100, 500 }, party2 = { 0, 20, 100 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("onyou", 100, 20), "on you, the tank never touched it: whoever else is there")
    end)
    asking({ player = { 3, 100, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and is("onyou", 100), "on you, nobody else near it: only yours")
    end)
    asking({}, function() t:ok(not B.Read(r, "nameplate1", g), "nobody of yours on its list: nothing") end)
    asking({ player = { 3, 100, 5 } }, function() t:ok(not B.Read(r, "nameplate1", g), "not in a fight: nothing, and nobody asked") end, { InFight = function() return false end })
    -- No tank anywhere; a pet that is one; alone.
    asking({ player = { 0, 30, 100 }, party2 = { 3, 100, 300 } }, function()
        local none = group{ units = { "party1", "party2" }, count = true }
        t:ok(B.Read(r, "nameplate1", none) and is("loose", 30, 100), "no tank known: whoever has it, and you")
        t:ok(none.holds.party2 == 1 and none.holds.party1 == nil, "and who it's on is counted")
    end)
    asking({ player = { 0, 50, 100 }, pet = { 3, 100, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", group{ main = "pet", units = { "pet" } }) and is("pull", 50, 100), "your pet holds it: your share")
    end)
    asking({ player = { 3, 100, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", group{}) and is("hold", 100), "alone: simply yours, no alarm")
    end)
end)

ns:Register("test", "threat bar: tanking, how it stands on one mob (26.53.276)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ tank = true, main = "player", units = { "party1", "party2", "pet" } }
    asking({ player = { 3, 100, 800 }, party1 = { 0, 20, 100 }, pet = { 0, 81, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "hold" and r.mine == 100, "yours: the full width")
        t:ok(r.n == 2 and r.vals[1] == 20 and r.vals[2] == 81, "a gray one for each of the others on its list, pets too")
    end)
    asking({ player = { 0, 60, 300 }, party2 = { 3, 100, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.n == 1 and r.vals[1] == 100 and r.mine == 60 and r.tankOn, "lost: theirs the full width, yours your share")
    end)
    asking({ party2 = { 3, 100, 500 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.vals[1] == 100 and r.mine == nil and not r.tankOn, "you haven't touched it")
    end)
    asking({ player = { 0, 60, 300 } }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "lost" and r.vals[1] == 100 and r.mine == 60, "on someone nobody asked about: the full width all the same")
    end)
    -- Two tanks.
    local two = group{ tank = true, main = "player", units = { "party1", "party2" }, tanks = { "party1" } }
    asking({ player = { 0, 40, 200 }, party1 = { 3, 100, 700 } }, function()
        t:ok(B.Read(r, "nameplate1", two) and r.mode == "pull" and r.mine == 40, "the other tank has it: theirs to hold, no alarm")
    end)
    local dps = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1", "party2" } }
    asking({ player = { 0, 40, 200 }, party1 = { 0, 10, 50 }, party2 = { 3, 100, 700 } }, function()
        t:ok(B.Read(r, "nameplate1", dps) and r.mode == "pull" and r.mine == 40, "two tanks, you're neither: the one it's on")
    end)
    -- A raid: nobody but the tanks is asked.
    asking({ player = { 3, 100, 900 }, lead = 2 }, function()
        t:ok(B.Read(r, "nameplate1", group{ tank = true, main = "player", raid = true }) and r.mode == "hold" and r.n == 1 and r.vals[1] == 90, "a raid's tank: how near the next one is, by the game's own step")
    end)
    asking({ player = { 0, 30, 100 } }, function()
        t:ok(B.Read(r, "nameplate1", group{ raid = true }) and r.mode == "loose" and r.mine == 30 and r.vals[1] == 100, "a raid with no tank named: you under whoever has it")
    end)
end)

ns:Register("test", "threat bar: with the numbers hidden it reads the same, and nothing hidden is compared (26.53.87)", function(t)
    local B = ns.plateThreat.bar
    local r = {}
    local g = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1" } }
    local function h(state) return { state, HID, HID, on = HID, status = HID } end
    asking({ player = h(0), party1 = h(3) }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull" and hidden(r.mine) and r.vals[1] == 100, "a dungeon: who has it is read, and has the full width; your share is handed on")
        t:eq(B.stateHidden, 0, "nothing noted as hidden that wasn't")
    end)
    asking({ player = h(0), party2 = h(3) }, function() t:ok(B.Read(r, "nameplate1", g) and r.mode == "loose" and hidden(r.mine) and r.vals[1] == 100, "on a third") end)
    asking({ player = h(3), party1 = h(0), party2 = h(0) }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "onyou" and r.mine == 100 and r.n == 1 and hidden(r.vals[1]), "on you: the tank's share is handed on")
    end)
    local bear = group{ tank = true, main = "player", units = { "party1", "party2" } }
    asking({ player = h(3), party1 = h(0), party2 = h(0) }, function()
        t:ok(B.Read(r, "nameplate1", bear) and r.mode == "hold" and r.mine == 100 and r.n == 2 and hidden(r.vals[1]) and hidden(r.vals[2]), "tanking: everybody's, one over the other")
    end)
    asking({ player = h(0), party2 = h(3) }, function() t:ok(B.Read(r, "nameplate1", bear) and r.mode == "lost" and hidden(r.mine) and r.vals[1] == 100, "and lost") end)
    asking({ player = h(HID), party1 = h(HID) }, function()
        t:ok(B.Read(r, "nameplate1", g) and r.mode == "pull", "even who has it hidden: under the tank")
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

-- What a bar shows: how long the gray is, how long your line is and in which colour, and whether the rest of it is dark red.
local function seen(f, colors)
    colors = colors or ns.plateThreat.bar.COLORS
    local function full(b)
        if not (b and b:IsShown()) then return 0 end
        local lo, hi = b:GetMinMaxValues()
        return (math.max(lo, math.min(hi, b:GetValue())) - lo) / (hi - lo)
    end
    local function named(b)
        local r, g, bl = b:GetStatusBarColor()
        for name, c in pairs(colors) do
            if math.abs(c[1] - r) < 0.02 and math.abs(c[2] - g) < 0.02 and math.abs(c[3] - bl) < 0.02 then return name end
        end
        return "another"
    end
    local gray, key = 0, "none"
    for _, b in ipairs(f.gray) do
        gray = math.max(gray, full(b))
        if b:IsShown() and named(b) ~= "gray" then gray = -1 end
    end
    if f.mine:IsShown() then
        key = named(f.mine)
        for _, b in ipairs(f.near) do if full(b) == 1 then key = named(b) end end
        if full(f.warn) == 1 then key = named(f.warn) end
        if full(f.high) == 1 then key = named(f.high) end
    end
    return gray, full(f.mine), key, f.gone:IsShown()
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

-- Each thing it can say: mode, yours (nil: not on its list), the others'; then the gray's length, yours, its colour, dark red behind it.
local SAID = {
    { "far from pulling", "pull", 35, { 100 }, 1, 0.35, "green" }, { "getting close", "pull", 82, { 100 }, 1, 0.82, "yellow" }, { "about to pull", "pull", 94, { 100 }, 1, 0.94, "red" },
    { "you never hit it", "pull", nil, { 100 }, 1, 0, "none" }, { "on a third, far", "loose", 40, { 100 }, 1, 0.40, "green" }, { "on a third, close", "loose", 95, { 100 }, 1, 0.95, "red" },
    { "on you", "onyou", 100, { 60 }, 0.60, 1, "red" }, { "on you, nobody near", "onyou", 100, {}, 0, 1, "red" },
    { "yours, safe", "hold", 100, { 20, 12 }, 0.20, 1, "green" }, { "alone", "hold", 100, {}, 0, 1, "green" }, { "somebody close", "hold", 100, { 35, 82 }, 0.82, 1, "yellow" },
    { "somebody very close", "hold", 100, { 97, 20 }, 0.97, 1, "yellow" }, { "lost", "lost", 60, { 100 }, 1, 0.60, "red", true }, { "lost, never hit", "lost", nil, { 100 }, 1, 0, "none", true },
}
local function said(row) return { mode = row[2], mine = row[3], n = #row[4], vals = row[4] } end
ns:Register("test", "threat bar: each thing it can say is drawn so, and so is every change from one to another (26.53.276)", function(t)
    local P = ns.plateThreat
    local B = P.bar
    alone(function(f)
        local function shows(row, after)
            local mode = B.Paint(f, said(row), true)
            local gray, mine, key, gone = seen(f)
            return mode == row[2] and math.abs(gray - row[5]) < 0.01 and math.abs(mine - row[6]) < 0.01 and key == row[7] and gone == (row[8] or false),
                string.format("%s%s: gray %.2f, yours %.2f %s%s", row[1], after and " after " .. after[1] or "", gray, mine, key, gone and ", dark red behind it" or "")
        end
        for _, row in ipairs(SAID) do t:ok(shows(row)) end
        local wrong
        for _, a in ipairs(SAID) do
            for _, b in ipairs(SAID) do
                B.Paint(f, said(a), true)
                local ok, words = shows(b, a)
                if not ok then wrong = wrong or words end
            end
        end
        t:eq(wrong, nil, "nothing of one is left in another")
        t:eq(P.secretBars, nil, "plain numbers prove nothing about hidden ones: the diagnostics don't claim it")
        B.Off(f)
        t:ok(not f:IsShown(), "put away")
        t:ok(B.Paint(f, said(SAID[1]), false) == "pull" and f:IsShown(), "and it comes back")
        t:eq(select(3, seen(f, B.DIM)), "green", "not your target: the same, dimmer")
    end)
end)

ns:Register("test", "threat bar: a hidden share reaches every bar that goes by it, and only those (26.53.276)", function(t)
    local P = ns.plateThreat
    local B = P.bar
    alone(function(f)
        local got
        with(B, { Give = function(_, v, b) if hidden(v) then got[b] = true end return true end }, function()
            got = {}
            t:ok(B.Paint(f, { mode = "pull", mine = HID, n = 1, vals = { 100 } }, true) == "pull" and got[f.mine] and got[f.warn] and got[f.high] and not got[f.gray[1]], "yours: your line and its two colours; the gray's full width is no secret")
            got = {}
            B.Paint(f, { mode = "hold", mine = 100, n = 2, vals = { HID, HID } }, true)
            t:ok(got[f.gray[1]] and got[f.gray[2]] and got[f.near[1]] and got[f.near[2]] and not got[f.mine], "everybody's while you tank: a gray one each, and each can turn your line yellow")
            got = {}
            B.Paint(f, { mode = "onyou", mine = 100, n = 1, vals = { HID } }, true)
            t:ok(got[f.gray[1]] and not got[f.near[1]] and not f.near[1]:IsShown(), "on you: gray behind, and red whatever it is")
            got = {}
            B.Paint(f, { mode = "lost", mine = HID, n = 1, vals = { 100 } }, true)
            t:ok(got[f.mine] and not got[f.warn] and f.gone:IsShown(), "lost: your line, red whatever it is")
        end)
        t:eq(P.secretBars, true, "the game took them")
    end)
end)

ns:Register("test", "threat bar: more and fewer of the group on a mob's list draws right (26.53.28)", function(t)
    local P = ns.plateThreat
    local B = P.bar
    alone(function(f, notes)
        for _, n in ipairs({ 1, 4, 0, 9, 2 }) do
            local r = { mode = "hold", mine = 100, n = n, vals = {} }
            for i = 1, n do r.vals[i] = 10 * i end
            r.vals[n + 1] = 99                     -- (left from a look before)
            local ok, mode = pcall(B.Paint, f, r, true)
            t:ok(ok and mode == "hold", n .. " on its list: " .. tostring(mode))
            local shown = 0
            for _, b in ipairs(f.gray) do if b:IsShown() then shown = shown + 1 end end
            t:eq(shown, n, "a gray one for each")
        end
        t:ok(P.secretBars ~= false and #notes == 0, "nothing turned off, nothing on the problems list")
    end)
end)

ns:Register("test", "threat bar: only the game's own refusal turns the bars off, never a slip of Flow's (26.53.28)", function(t)
    local P = ns.plateThreat
    local B = P.bar
    local function no2() error("not allowed", 0) end
    alone(function(f, notes)
        local r = said(SAID[9])
        r.vals = nil                      -- (a slip: what the code reads isn't there)
        t:ok(not pcall(B.Paint, f, r, true), "a slip is raised as the error it is")
        t:ok(P.secretBars == nil and #notes == 0, "nothing turned off, not called a refusal")
        t:eq(B.Paint(f, said(SAID[9]), true), "hold", "the next one is drawn")
        -- The game's own call fails on a plain number: not about hidden ones either.
        f.gray[1].SetValue = no2
        t:ok(not pcall(B.Paint, f, said(SAID[9]), true) and P.secretBars == nil, "a plain number that fails says nothing about hidden ones")
        r = { mode = "hold", mine = 100, n = 1, vals = { HID } }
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
    local casting, k = false, 1
    -- As high as it's meant to be, in whole pixels of any screen: 4 is 7 of them, 3.89, at 1.8 pixels a unit. (Exactly 4 was asked for until 26.53.311.)
    local function high(want, words)
        local px = f:GetHeight() * k
        t:near(px, math.floor(px + 0.5), 0.01, string.format("%s, whole pixels at %.2f", words, k))
        t:ok(math.abs(px - want * k) <= 0.51 or math.abs(px - B.LEAST) < 0.01, string.format("%s: %.2f pixels at %.2f", words, px, k))
    end
    with(PC, { Casting = function() return casting end }, function() with(ns.barParts, { PixelsOf = function() return k end }, function()
        for _, one in ipairs({ 0.71, 1.35, 1.8, 2.4, 1 }) do
            k = one
            B.Place(f, plate, "nameplate1", false); high(B.HEIGHT, "slim")
            B.Place(f, plate, "nameplate1", true); high(B.TARGET_HEIGHT, "your target's a little higher")
        end
        B.Place(f, plate, "nameplate1", false)
        local point, on, to, _, y = f:GetPoint(1)
        t:ok(point == "TOPLEFT" and on == health and to == "BOTTOMLEFT" and y == -B.DROP, "right under the health bar")
        casting = true
        B.Place(f, plate, "nameplate1", true)
        point, on, to, _, y = f:GetPoint(1)
        t:ok(point == "BOTTOMLEFT" and on == health and to == "BOTTOMLEFT" and y == 0, "casting: on the edge inside it, the cast bar left alone")
        high(B.TARGET_HEIGHT, "as high as before")
        casting = false
        B.Place(f, plate, "nameplate1", true)
        t:eq((f:GetPoint(1)), "TOPLEFT", "and back")
    end) end)
    t:ok(B.DROP + B.TARGET_HEIGHT + 1 + PC.DROP + PC.HEIGHT + 1 <= 18, "the bar and the dots fit the room the game keeps for a cast bar")
    B.Off(f); plate:Hide()
end)

ns:Register("test", "threat bar: a cat who turns bear in a fight turns it round at once, and back (26.53.276)", function(t)
    local P, B = ns.plateThreat, ns.plateThreat.bar
    local r, looks, bear = {}, 0, false
    local says = { player = { 3, 100, 500 }, party1 = { 0, 60, 300 } }
    local function look()
        looks = looks + 1
        P.drawnAs = bear
        B.Read(r, "nameplate1", group{ tank = bear, main = bear and "player" or "party1", units = { "party1" } })
    end
    local was = P.drawnAs
    local ok, err = pcall(asking, says, function()
        alone(function(f)
            with(P, { Looking = function() return true end, Tanking = function() return bear end, UpdateAll = look }, function()
                look(); B.Paint(f, r, true)
                t:ok(r.mode == "onyou" and select(3, seen(f)) == "red", "a cat: it's on you, red")
                P.FormChanged()
                t:eq(looks, 1, "an event that changes nothing: no look")
                bear = true
                P.FormChanged(); B.Paint(f, r, true)
                t:ok(looks == 2 and r.mode == "hold" and select(3, seen(f)) == "green", "a bear: the same mob, green, without waiting for the next look")
                says.player, says.party1 = { 0, 60, 300 }, { 3, 100, 500 }
                look(); B.Paint(f, r, true)
                t:ok(r.mode == "lost" and select(3, seen(f)) == "red", "lost: red")
                bear = false
                P.FormChanged(); B.Paint(f, r, true)
                t:ok(r.mode == "pull" and select(3, seen(f)) == "green" and not f.gone:IsShown(), "a cat again: it's where it should be, green")
            end)
            with(P, { Looking = function() return false end, UpdateAll = look }, function()
                local n = looks
                P.FormChanged()
                t:eq(looks, n, "nothing to be seen: no look")
            end)
        end)
    end)
    P.drawnAs = was
    if not ok then error(err, 0) end
end)

-------------------------------------------------------------------------------
-- (26.53.300) The race: whoever has the mob sets the length, by how much threat they have
-------------------------------------------------------------------------------
-- How long a bar is, of all its room, as its ruler has it.
local function long(f)
    local at, all = 0, 0
    for _, b in ipairs(f.ruler) do
        if b:IsShown() then
            local lo, hi = b:GetMinMaxValues()
            local wide = f.laidWide and b:GetWidth() or 1
            at, all = at + wide * (math.max(lo, math.min(hi, b:GetValue())) - lo) / (hi - lo), all + wide
        end
    end
    return at / all
end

ns:Register("test", "threat bar: one scale for every mob, in two parts that meet, and three mobs stay apart on it (26.53.300)", function(t)
    local B = ns.plateThreat.bar
    for _, level in ipairs({ 10, 25, 43, 60 }) do
        local s, was = B.Scale(level), 0
        t:near(B.Length(s, 0), B.SHORT, 0.001, level .. ": nothing yet is the least length")
        for i = 1, 40 do
            local x = B.Length(s, s.ends[2] * i / 40)
            t:ok(x > was and x <= 1.0001, level .. ": more threat is always longer")
            was = x
        end
        t:near(B.Length(s, s.ends[2] * 5), 1, 0.001, level .. ": past the end it's full")
        t:near(B.Length(s, s.ends[1] * 1.001) - B.Length(s, s.ends[1] * 0.999), 0, 0.002, level .. ": no jump where the parts meet")
        for _, x in ipairs({ 0.2, 0.5, 0.7, 0.95 }) do t:near(B.Length(s, B.Amount(s, x)), x, 0.001, level .. ": and back") end
    end
    -- What tanks had (the heading), three mobs of one pull, in level x level; on a bar of 196 pixels.
    local s = B.Scale(43)
    for name, row in pairs({ ["5 s, a bear"] = { 0.8, 0.6, 0.4 }, ["5 s, others"] = { 0.45, 0.3, 0.2 }, ["30 s, a bear"] = { 2.7, 1.8, 1.1 }, ["30 s, others"] = { 1.3, 0.9, 0.6 }, ["a boss and two more"] = { 7, 3, 1.5 } }) do
        for i = 1, 2 do
            local gap = (B.Length(s, row[i] * 43 * 43) - B.Length(s, row[i + 1] * 43 * 43)) * 196
            t:ok(gap >= 6, string.format("%s: number %d is %.0f pixels longer than the next", name, i, gap))
        end
    end
    t:eq(B.Scale(nil).level, 60, "a level the game doesn't say")
end)

ns:Register("test", "threat bar: the ruler draws that length, in one part too, and at least enough to be seen (26.53.300)", function(t)
    local B = ns.plateThreat.bar
    with(B, { chains = true }, function()
        alone(function(f)
            local s = B.Now()
            f.wide = 110
            local function at(amount, mode) B.Paint(f, { mode = mode or "pull", amount = amount, mine = 40, n = 1, vals = { 100 } }, true); return long(f) end
            for _, x in ipairs({ 0, 0.2, 0.9, 0.999, 1, 1.001, 2, 7.9, 8, 30 }) do
                local amount = s.level * s.level * x
                t:near(at(amount), B.Length(s, amount), 0.012, x .. " x level x level")
            end
            local _, mine = seen(f)
            t:near(mine, 0.4, 0.01, "your line is out of that length, not of the bar's room")
            t:ok(f.ruler[2]:GetPoint(1) == "TOPLEFT" and select(2, f.ruler[2]:GetPoint(1)) == f.ruler[1]:GetStatusBarTexture(), "the second part begins where the first one's fill ends")
            t:ok(select(2, f.reach:GetPoint(2)) == f.ruler[2]:GetStatusBarTexture() and select(2, f.gray[1]:GetPoint(1)) == f.reach, "and all that's seen ends with them")
            t:near(at(nil, "loose"), B.UNKNOWN, 0.012, "nobody can say how much: half")
            for _, mode in ipairs({ "onyou", "lost" }) do t:near(at(0, mode), B.SHORT, 0.012, mode .. " with next to nothing: still seen") end
            t:ok(B.SHORT * 110 >= 12, "that's a dozen units at least")
            -- One part.
            f.wide = false
            t:near(at(s.straight), 1, 0.01, "a width nobody knows: one straight part, full at its end")
            t:near(at(0), B.SHORT, 0.01, "as short at nothing")
            t:near(at(nil), B.UNKNOWN, 0.01, "and half for what nobody can say")
            t:ok(not f.ruler[2]:IsShown() and select(2, f.reach:GetPoint(2)) == f.ruler[1]:GetStatusBarTexture(), "the second part is out of it")
            f.wide = 110
            t:near(at(s.ends[1]), B.Length(s, s.ends[1]), 0.012, "and two again")
        end)
    end)
    with(B, { chains = false }, function()
        alone(function(f)
            f.wide = 110
            B.Paint(f, { mode = "pull", amount = B.Now().straight / 2, mine = 40, n = 1, vals = { 100 } }, true)
            t:ok(not f.ruler[2]:IsShown() and long(f) > 0.5 and long(f) < 0.6, "a game whose empty bars don't end where they begin: one part")
        end)
    end)
end)

ns:Register("test", "threat bar: whoever has the mob sets the length, in every case (26.53.300)", function(t)
    local B, r = ns.plateThreat.bar, {}
    local cat = group{ main = "party1", units = { "party1", "party2" }, tanks = { "party1" } }
    local bear = group{ tank = true, main = "player", units = { "party1", "party2" } }
    local raid = group{ raid = true }
    for _, c in ipairs({
        { "the tank has it", cat, { player = { 0, 30, 250 }, party1 = { 3, 100, 900 } }, "pull", "party1", 900 },
        { "the tank has it, you not on its list", cat, { party1 = { 3, 100, 40 } }, "pull", "party1", 40 },
        { "on a third", cat, { player = { 1, 80, 400 }, party1 = { 0, 60, 90 }, party2 = { 3, 100, 380 } }, "loose", "party2", 380 },
        { "on you", cat, { player = { 3, 100, 500 }, party1 = { 0, 70, 350 } }, "onyou", "player", 500 },
        { "tanking, yours", bear, { player = { 3, 100, 800 }, party1 = { 0, 20, 100 } }, "hold", "player", 800 },
        { "tanking, lost", bear, { player = { 0, 60, 300 }, party2 = { 3, 100, 520 } }, "lost", "party2", 520 },
        { "on somebody nobody asked about: whoever it has for a target", raid, { player = { 0, 30, 100 }, nameplate1target = { 3, 100, 700 } }, "loose", "nameplate1target", 700 },
        { "the same, and the game says nothing of them", raid, { player = { 0, 30, 100 } }, "loose", "nameplate1target", nil },
        { "alone", group{}, { player = { 3, 100, 300 } }, "hold", "player", 300 },
        { "hidden", cat, { player = { 0, HID, HID, on = HID, status = HID }, party1 = { 3, HID, HID, on = HID, status = HID } }, "pull", "party1", HID },
        { "hidden, tanking", bear, { player = { 3, HID, HID, on = HID, status = HID } }, "hold", "player", HID },
    }) do
        asking(c[3], function()
            t:ok(B.Read(r, "nameplate1", c[2]) and r.mode == c[4] and r.who == c[5] and rawequal(r.amount, c[6]), string.format("%s: %s by %s's %s", c[1], tostring(r.mode), tostring(r.who), tostring(r.amount)))
        end)
    end
end)

ns:Register("test", "threat bar: three mobs pulled: the longest is the one the tank has most on, and your line meets its end as it turns (26.53.300)", function(t)
    local B = ns.plateThreat.bar
    local r, lengths = {}, {}
    local cat = group{ main = "party1", units = { "party1" }, tanks = { "party1" } }
    local bear = group{ tank = true, main = "player", units = { "party1" } }
    local function look(f, g, says)
        asking(says, function() B.Read(r, "nameplate1", g); B.Paint(f, r, false) end)
        return long(f)
    end
    with(B, { chains = true }, function()
        alone(function(f)
            f.wide = 196
            local function gray() return (seen(f, B.DIM)) end
            local function mine() return (select(2, seen(f, B.DIM))) end
            for i, has in ipairs({ 1500, 900, 400 }) do
                lengths[i] = look(f, cat, { player = { 0, 300 / (has * 1.1) * 100, 300 }, party1 = { 3, 100, has } })
                t:near(gray(), 1, 0.01, "the gray is all of it")
            end
            t:ok(lengths[1] > lengths[2] + 0.05 and lengths[2] > lengths[3] + 0.05, string.format("the same damage on each, the tank's: %.2f, %.2f, %.2f", lengths[1], lengths[2], lengths[3]))
            -- It grows with the tank's, and your line comes to its end.
            local was = 0
            for _, share in ipairs({ 20, 50, 80, 99, 100 }) do
                local now = look(f, cat, { player = { 0, share, share * 11 }, party1 = { 3, 100, 800 + share * 2 } })
                t:ok(now > was and math.abs(mine() - share / 100) < 0.01, share .. "%: longer than before, your line that far along")
                was = now
            end
            local turned = look(f, cat, { player = { 3, 100, 1100 }, party1 = { 0, 91, 1000 } })
            t:ok(turned >= was - 0.001 and math.abs(mine() - 1) < 0.01 and math.abs(gray() - 0.91) < 0.01, "it turns: your line is all of it, no shorter, and the tank right behind")
            -- The tank's side: the shortest is the one to hit next.
            for i, has in ipairs({ 1500, 900, 400 }) do
                lengths[i] = look(f, bear, { player = { 3, 100, has }, party1 = { 0, 30, 100 } })
                t:ok(math.abs(mine() - 1) < 0.01 and math.abs(gray() - 0.3) < 0.01, "yours is all of it, the closest of the others as far along as they've come")
            end
            t:ok(lengths[1] > lengths[2] and lengths[2] > lengths[3], "the one you have least on is the shortest")
            -- A change of form turns it round; who has the mob hasn't changed, and so hasn't the length.
            local says = { player = { 3, 100, 700 }, party1 = { 0, 60, 420 } }
            local asCat = look(f, cat, says)
            local first = select(3, seen(f, B.DIM))
            t:near(look(f, bear, says), asCat, 0.001, "on you, a cat and then a bear: as long")
            t:ok(first == "red" and select(3, seen(f, B.DIM)) == "green" and math.abs(gray() - 0.6) < 0.01, "red, then green")
        end)
    end)
end)

ns:Register("test", "threat bar: a hidden amount goes to the ruler and to nothing else; it glides, but never from one picture to another (26.53.300)", function(t)
    local B = ns.plateThreat.bar
    with(B, { chains = true }, function()
        alone(function(f)
            local got, glided = {}, {}
            f.wide = 110
            with(B, { Give = function(call, v, b) if hidden(v) then got[b] = true end glided[b] = call == ns.castLine.Eased return true end }, function()
                local r = { mode = "pull", amount = HID, mine = 40, n = 1, vals = { 100 } }
                B.Paint(f, r, true)
                t:ok(got[f.ruler[1]] and got[f.ruler[2]] and not got[f.mine] and not got[f.gray[1]] and r.hidden, "both its parts, and only those")
                t:ok(not glided[f.ruler[1]] and not glided[f.mine], "the first look: there at once")
                B.Paint(f, r, true)
                t:ok(glided[f.ruler[1]] and glided[f.ruler[2]] and glided[f.mine], "the next: it moves there")
                r.mode, r.mine, r.vals[1] = "onyou", 100, 90
                B.Paint(f, r, true)
                t:ok(not glided[f.ruler[1]] and not glided[f.mine], "turned: at once")
                B.Paint(f, r, true)
                t:ok(glided[f.ruler[1]], "and on from there")
                B.Off(f)
                B.Paint(f, r, true)
                t:ok(not glided[f.ruler[1]], "put away between: at once again")
            end)
        end)
    end)
end)

ns:Register("test", "threat bar: the scale learns from numbers it may read, and only between fights (26.53.300)", function(t)
    local B, db = ns.plateThreat.bar, ns.db.plateThreat
    local base = B.Scale(40)
    local function with1(level, i, much) return B.Scale(40, { [level] = { [i] = { much * level * level, "DRUID", 3 } } }) end
    t:ok(not base.learned and not with1(40, 2, 3).learned and not with1(40, 4, 7.5).learned, "what fits changes nothing")
    local late = with1(38, 4, 12)
    t:ok(late.learned and math.abs(late.ends[2] - 12 * 1600) < 1 and late.ends[1] == base.ends[1], "past the end late in a fight: a longer last part")
    local hundred = with1(40, 1, 60)
    t:ok(hundred.learned and hundred.ends[1] > 10 * base.ends[1] and hundred.ends[2] >= 60 * 1600, "far past it in the first seconds: the game counts in something else, all of it is larger")
    t:ok(not with1(20, 1, 60).learned, "another level, long ago: not yours")
    -- In a fight.
    with(B, { began = GetTime() - 3, readable = 0, taken = 0, sampled = {}, Probe = function() end }, function()
        local s = B.Now()
        local level = s.level
        B.Keep(level * level * 20, "player")
        B.Keep(level * level * 2, "player")
        local x = db.read and db.read[level] and db.read[level][1]
        t:ok(x and x[1] == level * level * 20 and x[3] == 3 and B.readable == 2, "the most is kept, with its seconds")
        t:ok(B.Now() == s, "no bar gets shorter in the middle of a fight")
        t:ok(table.concat(B.ScaleLines(), "\n"):find("most threat read at level " .. level, 1, true) ~= nil, "the diagnostics say it")
        B.FightStarts()
        t:ok(B.Now() ~= s and B.Now().learned and B.Now().ends[2] >= level * level * 20, "the next one goes by it")
    end)
end)

ns:Register("test", "threat bar: the samples race: both lengths grow, the order holds, and one of each pull turns once (26.53.300)", function(t)
    local X, B = ns.plateThreat.sample, ns.plateThreat.bar
    local turned = {}
    local was = {}
    for secs = 0, X.SECS do
        local row3 = {}
        for i, row in ipairs(X.ROWS) do
            if row.mode then
                local r = X.Made(row, secs)
                local now = B.Length(B.Now(), r.amount)
                row3[#row3 + 1] = now
                t:ok(not was[i] or now > was[i].length, "longer every second")
                if was[i] and was[i].mode ~= r.mode then turned[i] = (turned[i] or 0) + 1 end
                t:ok(r.mine <= 100 and r.vals[1] <= 100 and X.SAYS[r.mode .. " " .. B.Key(r)] ~= nil, "nobody past the end, and words for it")
                was[i] = { length = now, mode = r.mode }
            end
        end
        if secs > 0 then t:ok(row3[1] > row3[2] and row3[2] > row3[3] and row3[4] > row3[5] and row3[5] > row3[6], "the safest is the longest, all the way") end
    end
    t:ok(turned[3] == 1 and turned[7] == 1 and not (turned[1] or turned[2] or turned[5] or turned[6]), "one of each three turns, once")
    local _, stops = X.NOTE:match("^(.-%.) "):gsub("%.", "")
    t:eq(stops, 1, "one sentence says how to read it")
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
    local X, P, P2 = ns.plateThreat.sample, ns.editPanes, ns.plateThreat.bar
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
    -- (26.53.276: three of a tank's, three of anybody else's, each in two or three words; 26.53.300: as their race ends)
    X.at = X.SECS
    t:runs("to the end of the race", X.Race)
    local says = {}
    for i, p in ipairs(X.page.plates) do
        local row = X.ROWS[i]
        if row.mode then
            local gray, mine, key = seen(p.bar, row.target and P2.COLORS or P2.DIM)
            local r = X.Made(row, X.SECS)
            says[#says + 1] = r.mode .. " " .. key
            local word = X.SAYS[r.mode .. " " .. key] or "no words"
            t:near(mine, r.mine / 100, 0.01, word .. " your line")
            t:near(gray, math.max(unpack(r.vals, 1, r.n)) / 100, 0.01, word .. " the gray")
            local _, spaces = word:gsub(" ", "")
            t:ok(spaces <= 2 and p.says:GetText():find(word, 1, true) == 1, "in two or three words: " .. word)
            t:near(p.bar.tall, p.lay.threat, 0.01, "as high as its size has it")
        end
    end
    t:eq(table.concat(says, ", "), "hold green, hold yellow, lost red, pull green, pull yellow, onyou red", "fine, close and wrong, tanking and not")
    X.Step(X.page, X.STAY + 0.1)
    t:ok(X.at == 0 and X.page.plates[7].race.mode == "pull" and X.page.plates[7].bar:IsShown(), "then from the start again")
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
    for _, word in ipairs({ "UnitThreatSituation", "the tank:", "SetNamePlateSize", "readable" }) do
        t:ok(ok and text:find(word, 1, true) ~= nil, "the diagnostics say about " .. word)
    end
    ns.db.plateThreat.badge = was
end)
