-- Flow - Tests/PlateBuffs.lua: your buffs on others, on their nameplates (26.53.283, Modules/PlateBuffs.lua), and the one limit from which on a
-- buff is due, for the sign and the key (Rotation/Engine.lua, E.DueAt). PB.stand is in the game's place: what they have of yours.
local _, ns = ...
local with = ns.tests.With
local PB, O, S, E = ns.plateBuffs, ns.plateOwn, ns.plateSlim, ns.rotation

local MARK = { spell = "Mark of the Wild", aura = { "Mark of the Wild", "Gift of the Wild" }, minutes = 30 }
local THORNS = { spell = "Thorns", minutes = 10 }
local SPOTS = { { spell = MARK.spell, rules = { MARK }, names = {} }, { spell = THORNS.spell, rules = { THORNS }, names = {} } }

-- The game's parts of a nameplate that Flow touches, made up.
local function madeUp()
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(140, 50)
    plate.FlowThreatBar, plate.FlowThreat, plate.FlowQuestMark = false, false, false
    local uf = CreateFrame("Frame", nil, plate)
    plate.UnitFrame = uf
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "AurasFrame", "ClassificationFrame", "RaidTargetFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.ClassificationFrame:SetPoint("RIGHT", uf.RaidTargetFrame, "LEFT", 0, 0)
    local list = CreateFrame("Frame", nil, uf.AurasFrame)
    list:SetPoint("RIGHT", uf.ClassificationFrame, "LEFT", -5, 0)
    local held = CreateFrame("Frame", nil, uf.AurasFrame)
    held:SetPoint("LEFT", uf.HealthBarsContainer, "RIGHT", 5, 0)
    uf.AurasFrame.BuffListFrame, uf.AurasFrame.LossOfControlFrame = list, held
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    return plate, uf, list, held
end
local WHO = {
    friend = { player = true, name = "Priest", token = "PRIEST", feels = 5 }, foe = { attack = true, player = true, name = "Rogue", token = "ROGUE", feels = 2 },
    mob = { attack = true, name = "Ogre", class = "normal", feels = 2 }, calm = { name = "Innkeeper", class = "elite", feels = 5 },
}
-- One nameplate, "player" on it. is.who: who stands there. fn(is, plate, the game's list, what holds them, its frame, db)
local function stage(fn)
    local was = ns.db.plateOwn
    ns.db.plateOwn = { on = true }
    local plate, uf, list, held = madeUp()
    local is = { who = WHO.friend }
    local ok, err = pcall(function()
        with(ns.frameActs, "Gives", function() return SPOTS end, function()
        with(O, "PlateOf", function(unit) return unit == "player" and plate or nil end, function() with(O, "Facts", function() return is.who end, function()
        with(O, "CastNow", function() return false end, function() with(O, "Setting", function() return nil end, function()
        with(O, "Online", function() return true end, function() with(O, "Hurt", function() return false end, function() with(O, "Incoming", function() end, function()
            fn(is, plate, list, held, uf, ns.db.plateOwn)
        end) end) end) end) end) end) end) end)
    end)
    pcall(O.Give, plate)
    plate:Hide()
    ns.db.plateOwn = was
    if not ok then error(err, 0) end
end
local function has(spell, left) PB.stand = { player = { has = { [spell] = GetTime() + left } } } end
local function shown(plate) local f = O.Of(plate); return f and f.gives and f.gives:IsShown() or false end

ns:Register("test", "buffs: one limit for every class: a tenth of its length, half a minute to two minutes, and the key goes by it", function(t)
    t:eq(E.DueAt({ minutes = 30 }), 120, "half an hour: two minutes")
    t:eq(E.DueAt({ minutes = 10 }), 60, "ten minutes: one")
    t:eq(E.DueAt({ minutes = 5 }), 30, "five: half a minute")
    t:eq(E.DueAt({ minutes = 60 }), 120, "an hour: never more than two minutes")
    t:eq(E.DueAt({ minutes = 0.2, rebuff = 2 }), 2, "a heal over time says its own")
    local u = { unit = "party1", name = "Flowtest Tessa", guid = "Flowtest-guid-due" }
    local n = 0
    for class, def in ns:Each("rotation") do
        for _, rule in ipairs(def.groupBuffs or {}) do
            n = n + 1
            local due = E.DueAt(rule)
            t:ok(rule.rebuff == nil and due >= 30 and due <= 120 and rule.minutes >= 5, class .. ", " .. rule.spell .. ": by the one rule")
            local function read(left) return function() return true, left end end
            t:ok(E.GroupCovered(u, rule, 1000, read(due + 1)) and not E.GroupCovered(u, rule, 1000, read(due - 1)), class .. ", " .. rule.spell .. ": the key has it again from there on")
            with(E, "buffMemory", { [u.guid] = { [rule.spell] = 1000 } }, function()
                local function hidden() return nil end
                local ends = 1000 + rule.minutes * 60
                t:ok(E.GroupCovered(u, rule, ends - due - 1, hidden) and not E.GroupCovered(u, rule, ends - due + 1, hidden), class .. ", " .. rule.spell .. ": by your own cast the same")
            end)
        end
    end
    t:ok(n >= 7, "druids, mages, paladins and priests: " .. n)
end)

ns:Register("test", "buffs on others: what's known: the game's word, else what was known, else what you cast, else nothing", function(t)
    local now = 1000
    local known, how = PB.Known(SPOTS, { ["Gift of the Wild"] = 1100, Rejuvenation = 1005 }, false, nil, nil, now)
    t:ok(how == "read" and #known == 1 and known[1].spell == "Mark of the Wild" and known[1].ends == 1100 and known[1].due == 120, "the group's version counts; a heal over time never does")
    known, how = PB.Known(SPOTS, {}, false, { Thorns = 900 }, nil, now)
    t:ok(known == nil and how == "read", "the game says it's gone: it is, whatever you cast")
    known, how = PB.Known(SPOTS, {}, true, { Thorns = 900 }, nil, now)
    t:ok(how == "memory" and known[1].spell == "Thorns" and known[1].ends == 1500, "hidden: by your cast")
    known, how = PB.Known(SPOTS, {}, true, nil, { { spell = "Thorns", ends = 1030, lasts = 600, due = 60 } }, now)
    t:ok(how == "memory" and known[1].ends == 1030, "hidden: by what was read before")
    known, how = PB.Known(SPOTS, {}, true, nil, { { spell = "Thorns", ends = 990, lasts = 600, due = 60 } }, now)
    t:ok(known == nil and how == "unknown", "that's over: nothing")
    known, how = PB.Known(SPOTS, { Thorns = false }, false, nil, nil, now)
    t:ok(known == nil and how == "unknown", "it's there, its end hidden, and you don't know: nothing")
    local a, b = { spell = "A", ends = 1050, due = 120 }, { spell = "B", ends = 1020, due = 30 }
    t:eq(PB.Pick({ a, b }, now), b, "the one that runs out first")
    t:eq(PB.Pick({ a, b }, 1025), a, "then the other")
    local pick, runs = PB.Pick({ { spell = "A", ends = 2000, due = 120 } }, now)
    t:ok(pick == nil and runs, "time left: no sign, but it runs")
    pick, runs = PB.Pick({ a, b }, 1060)
    t:ok(pick == nil and not runs, "all over: nothing to watch")
end)

ns:Register("test", "buffs on others: the game's own list is read, only what's yours", function(t)
    local asked
    PB.stand = nil
    local list = { { "on", "Thorns", 500 }, { "on", "Rejuvenation", nil }, { "over" } }
    with(ns.api, "AuraAt", function(_, i, filter) asked = filter; return unpack(list[i], 1, 3) end, function()
        local out, hid = PB.Mine("player", {})
        t:ok(asked == "HELPFUL|PLAYER" and out.Thorns == 500 and out.Rejuvenation == false and hid == false, "yours only, and an end it hides is said so")
        list = { { "on", nil, nil } }
        t:eq(select(2, PB.Mine("player", {})), true, "a hidden name: hidden")
        list = { { "refused" } }
        t:eq(select(2, PB.Mine("player", {})), true, "refused: hidden")
    end)
end)

ns:Register("test", "buffs on others: running out: one icon at the right, and the game's own out of sight till it's given back", function(t)
    stage(function(is, plate, list, _, _, db)
        t:eq(PB.Mode(), "due", "for everybody, unless they choose")
        has("Mark of the Wild", 900)
        O.Take("player")
        local f = O.Of(plate)
        t:ok(f ~= nil and not shown(plate) and list:GetAlpha() == 0, "a quarter of an hour left: nothing, the game's neither")
        t:ok(PB._clock:IsShown(), "but it's watched")
        has("Mark of the Wild", 100)
        PB.Heard(O._mine[plate])
        PB.Now()
        t:ok(shown(plate), "100 s left: there it is")
        local _, on, to, x = f.gives:GetPoint(1)
        t:ok(on == f and to == "TOPRIGHT" and x > 0, "right of the bars")
        local size = PB.Size(f.lay, f.k)
        t:ok(size >= PB.LEAST - 1 and size <= PB.MOST + 1, "small: " .. size)
        t:ok(f.past >= size and select(4, f.far:GetPoint(1)) >= size, "what stands beyond makes way")
        has("Mark of the Wild", 1800)
        PB.Heard(O._mine[plate]); PB.Now()
        t:ok(not shown(plate) and f.past < size, "cast again: gone, and its room with it")
        has("Rejuvenation", 5)
        PB.Heard(O._mine[plate]); PB.Now()
        t:ok(not shown(plate) and not PB._clock:IsShown(), "a heal over time never; nobody has one of yours: the clock stands")
        has("Thorns", 50)
        O.Give(plate); O.Take("player")
        t:ok(shown(plate), "on another nameplate handed out: at once")
        O.Give(plate)
        t:ok(list:GetAlpha() == 1 and not f.gives:IsShown() and not PB._clock:IsShown(), "given back: the game's list shows, Flow's sign is gone, nothing runs")
        is.who = WHO.mob
        O.Take("player")
        t:ok(list:GetAlpha() == 1 and not shown(plate), "an enemy has its own buffs there, as ever")
        local p = list:GetPoint(1)
        t:eq(p, "RIGHT", "at the left of its bars")
        is.who = WHO.foe
        O.Take("player")
        t:ok(list:GetAlpha() == 1 and not shown(plate), "and so has a player you can fight")
        is.who = WHO.calm
        O.Take("player")
        t:ok(not shown(plate), "one of the town: nothing")
        db.buffs = "off"
        is.who = WHO.friend
        O.Take("player")
        t:ok(list:GetAlpha() == 0 and not shown(plate) and not PB._clock:IsShown(), "Off: neither, and nothing is read")
    end)
end)

ns:Register("test", "buffs on others: always: the game's own list at the right, what holds them beyond it, and both back", function(t)
    stage(function(is, plate, list, held, uf, db)
        db.buffs = "always"
        has("Thorns", 20)
        O.Take("player")
        local f = O.Of(plate)
        local p, on, to, x = list:GetPoint(1)
        t:ok(p == "LEFT" and on == S.Edge(f, "far") and to == "RIGHT" and list:GetNumPoints() == 1 and list:GetAlpha() == 1, "at the right, by one point")
        local hx = select(4, held:GetPoint(1))
        t:ok(hx >= x + 2 * PB.ICON, "a stun's icon clear of two buffs: " .. tostring(hx))
        t:ok(not shown(plate) and not PB._clock:IsShown() and PB.stats.read == 0, "Flow draws and reads nothing")
        O.Give(plate)
        p, on, to, x = list:GetPoint(1)
        t:ok(p == "RIGHT" and on == uf.ClassificationFrame and to == "LEFT" and x == -5 and list:GetNumPoints() == 1, "given back: where the game has it")
        t:eq(select(2, held:GetPoint(1)), uf.HealthBarsContainer, "and so is the other")
        is.who = WHO.foe
        O.Take("player")
        t:eq(select(1, list:GetPoint(1)), "RIGHT", "an enemy's stay at the left")
    end)
end)

ns:Register("test", "buffs on others: hidden in a fight: by what was read, by your cast, or nothing, and it's counted", function(t)
    stage(function(_, plate)
        local guid = UnitGUID("player")
        local mem = {}
        with(E, "buffMemory", mem, function()
            has("Thorns", 50)
            O.Take("player")
            local rec = O._mine[plate]
            PB.stand = { player = { hidden = true } }
            PB.Heard(rec); PB.Now()
            t:ok(shown(plate) and PB.stats.hidden == 1 and PB.stats.memory == 1, "read before: it stays, and is counted")
            O.Give(plate); O.Take("player")
            t:ok(not shown(plate) and PB.stats.unknown == 1, "somebody Flow knows nothing of: nothing, and it's counted")
            mem[guid] = { Thorns = GetTime() - 570 }
            O.Give(plate); O.Take("player")
            t:ok(shown(plate), "you cast it nine and a half minutes ago: running out")
            mem[guid].Thorns = GetTime()
            PB.castAt = GetTime()
            PB.Heard(rec); PB.Now()
            t:ok(not shown(plate), "cast again: gone")
        end)
        t:ok(#PB.Lines() == 2 and PB.Lines()[2]:find("hidden by the game 4", 1, true), "the diagnostics say how often: " .. PB.Lines()[2])
    end)
end)

ns:Register("test", "buffs on others: forty people without a buff of yours cost nothing: none is read again, and no clock runs", function(t)
    stage(function(_, plate)
        PB.stand = {}
        O.Take("player")
        local rec = O._mine[plate]
        local read = PB.stats.read
        t:eq(read, 1, "read once, as the nameplate comes")
        for _ = 1, 400 do PB.Heard(rec) end
        t:ok(next(PB.dirty) == nil and not PB._clock:IsShown() and PB.stats.read == read, "400 changes on them: not one look")
        PB.castAt = GetTime()
        PB.Heard(rec)
        t:ok(next(PB.dirty) == rec, "just after you cast a buff: looked at")
        PB.Now()
        t:ok(PB.stats.read == read + 1 and next(PB.dirty) == nil and not PB._clock:IsShown(), "once")
    end)
end)

ns:Register("test", "buffs on others: an error there gives the game's own list back, and Flow's nameplate stays", function(t)
    for _, mode in ipairs({ "due", "always" }) do
        stage(function(_, plate, list, _, uf, db)
            db.buffs = mode
            has("Thorns", 50)
            O.Take("player")
            ns.fallBack.OnPurpose(function()
                with(PB, "Pick", function() error("made up by a self-test", 0) end, function()
                    with(PB, "Mine", function() error("made up by a self-test", 0) end, function()
                        PB.dirty[O._mine[plate]] = true
                        PB.Now()
                    end)
                end)
                t:ok(O.Down("buffs") and O.broken == nil and O.Of(plate) ~= nil, mode .. ": that alone is off")
                t:ok(list:GetAlpha() == 1 and select(2, list:GetPoint(1)) == uf.ClassificationFrame and not shown(plate), mode .. ": the game's list, where it has it")
                O.Give(plate); O.Take("player")
                t:ok(list:GetAlpha() == 1 and O.Of(plate) ~= nil and O.stats.slips == 0, mode .. ": and on the next one too")
            end)
            wipe(ns.fallBack.down)
        end)
    end
end)

ns:Register("test", "click: nameplates, your buffs on others: running out, always, off; a sample shows it", function(t)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    local was = ns.db.plateOwn
    ns.db.plateOwn = { on = true }
    local ok, err = pcall(function()
        ns.editPanes.Show("plates")
        local sample
        for i, row in ipairs(X.ROWS) do if row.give then sample = X.page.plates[i]; t:eq(row.who, "friend", "on a friend") end end
        t:ok(sample ~= nil and sample.gives and sample.gives:IsShown(), "the sample has one running out")
        for _, c in ipairs(PB.CHOICES) do
            t:ok(select(2, c.label:gsub("%S+", "")) <= 3 and c.tip, c.label .. ": three words at most, and a tip")
            local b = X.page.lines:Find("buffs", c.key)
            t:ok(b ~= nil, "there: " .. c.label)
            t:runs("a click on " .. c.label, b:GetScript("OnClick"), b)
            t:eq(PB.Mode(), c.key, c.label .. ": chosen")
            t:eq(sample.gives:IsShown(), c.key ~= "off", c.label .. ": the sample follows")
        end
        t:ok(PB.CHOICES[2].tip:find("No icon means they need it", 1, true), "Always says what no icon means")
        local menu = 0
        for _, row in ipairs(ns.settings.HOMES.plates.rows()) do if row.choice == PB.LABEL then menu = menu + 1 end end
        t:eq(menu, 3, "and all three are in the nameplates' menu")
    end)
    ns.editPanes.Close()
    ns.db.plateOwn = was
    O.All()
    back()
    if not ok then error(err, 0) end
end)
