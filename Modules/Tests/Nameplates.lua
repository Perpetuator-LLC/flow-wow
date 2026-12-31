-- Flow - Tests/Nameplates.lua: Flow's own slim nameplates (Modules/PlateSlim.lua, PlateOwn.lua) and the window where they're
-- tried (PlateThreatSample.lua). Stands in only for Flow's own functions, never the game's.
local _, ns = ...
local S, O = ns.plateSlim, ns.plateOwn

local function with(tbl, over, fn)
    local was = {}
    for k in pairs(over) do was[k] = tbl[k] end
    for k, v in pairs(over) do tbl[k] = v end
    local ok, err = pcall(fn)
    for k in pairs(over) do tbl[k] = was[k] end
    if not ok then error(err, 0) end
end
-- What you chose, put back whatever happens.
local function kept(fn)
    local was = ns.db.plateOwn
    ns.db.plateOwn = {}
    local broken = O.broken
    O.broken = nil
    local ok, err = pcall(fn, ns.db.plateOwn)
    ns.db.plateOwn, O.broken = was, broken
    S.Again()
    O.All()
    if not ok then error(err, 0) end
end
local HID = { "a hidden value" }
local function hidden(v) return rawequal(v, HID) end

ns:Register("test", "nameplates: every line is whole pixels, and never less than one (26.53.99)", function(t)
    t:near(S.PerUnit(0.64, 2160), 1.8, 0.001, "a 2160 high screen at that scale: 1.8 pixels a unit")
    t:ok(S.PerUnit(nil, nil) == 1 and S.PerUnit(0, 0) == 1, "nothing known: one to one")
    for _, k in ipairs({ 0.3, 0.53, 0.71, 1, 1.35, 1.8, 2.4 }) do
        for _, size in ipairs(S.SIZES) do
            local L = S.Lay(size, k, { threat = true, combo = true, casting = true })
            for _, what in ipairs({ "health", "threat", "combo", "cast", "gap" }) do
                local px = L[what] * k
                t:ok(math.abs(px - math.floor(px + 0.5)) < 0.001 and px > 0.999, string.format("%s, %s at %.2f: %.2f pixels", size.label, what, k, px))
            end
            t:ok(L.health >= L.threat and L.threat >= L.combo, size.label .. ": health the highest, points the lowest")
        end
    end
    local L = S.Lay(S.SIZES[1], 1.8, {})
    t:ok(math.abs(L.health * 1.8 - 5) < 0.01 and math.abs(L.threat * 1.8 - 4) < 0.01 and math.abs(L.combo * 1.8 - 2) < 0.01, "3, 2, 1 at 1.8: 5, 4 and 2 pixels")
    local w, gap = S.DashWide(124, 5, 1.8)
    t:ok(5 * w + 4 * gap <= 124.001 and math.abs(w * 1.8 - math.floor(w * 1.8 + 0.5)) < 0.001, "five dashes fit the plate, in whole pixels")
end)

ns:Register("test", "nameplates: which line stands where, and a cast moves nothing under the name (26.53.99)", function(t)
    local size = S.SIZES[1]
    local L = S.Lay(size, 1, { threat = true, combo = true })
    t:ok(L.health == 3 and L.threatY == 4 and L.threat == 2 and L.comboY == 7 and L.combo == 1 and L.under == 8, "health 3, threat 2, points 1, one apart: 8 in all")
    t:eq(L.nameY, -1, "the name right over the health bar")
    local C = S.Lay(size, 1, { threat = true, combo = true, casting = true })
    t:ok(C.threatY == L.threatY and C.comboY == L.comboY and C.under == L.under, "casting: nothing under it moves")
    t:ok(C.castY == -3 and C.cast == 2 and C.nameY == -4, "the cast line between the words and the health bar")
    t:eq(S.Lay(size, 1, { combo = true }).comboY, 4, "no threat to show: the points move up")
    t:eq(S.Lay(size, 1, { combo = true, dots = true }).combo, ns.plateCombo.HEIGHT, "the dots are as high as they are")
    local line, right = S.Words(true, true)
    t:ok(line == "spell" and right == "secs", "casting: the spell and the seconds, threat numbers or not")
    line, right = S.Words(false, true)
    t:ok(line == "name" and right == "share", "else its name and the share, when ticked")
    t:eq(select(2, S.Words(false, false)), "", "not ticked: nothing")
end)

ns:Register("test", "nameplates: the level when it says something, the colour, and whose stays the game's (26.53.99)", function(t)
    t:eq(S.Level(42, 42, "normal"), "", "your level: not said")
    t:eq(S.Level(38, 42, "normal"), "", "below you: not said")
    t:eq(S.Level(45, 42, "normal"), "45", "three above you")
    t:eq(S.Level(41, 42, "elite"), "41+", "an elite")
    t:eq(S.Level(41, 42, "rare"), "41 rare", "a rare one")
    t:eq(S.Level(-1, 42, "elite"), "??+", "one the game won't say")
    t:eq(S.Level(nil, 42), "", "a hidden one: nothing")
    t:ok(S.Tone(2) == S.HOSTILE and S.Tone(4) == S.NEUTRAL and S.Tone(2, true) == S.TAPPED and S.Tone(nil) == S.HOSTILE, "red, yellow, grey when it's someone else's")
    local function whose(k) k.attack = k.attack ~= false; return (O.Whose(k)) end
    t:ok(whose({ class = "elite", level = 43 }) and whose({}), "enemies: Flow's")
    t:ok(not whose({ attack = false }) and not whose({ player = true }) and not whose({ widget = true }), "friends, players and widgets: the game's")
    t:ok(not whose({ class = "worldboss" }) and not whose({ class = "elite", level = -1 }), "special bosses: the game's")
end)

ns:Register("test", "nameplates: which share is written, and a hidden one is never compared (26.53.99)", function(t)
    local B = ns.plateThreat.bar
    local function share(mode, vals, n)
        local r = { mode = mode, n = n or #vals, vals = vals, has = {} }
        for i = 1, r.n do r.has[i] = vals[i] ~= nil end
        return S.Share(r, hidden)
    end
    local v, key = share("pull", { 82 })
    t:ok(v == 82 and key == "orange" and B.COLORS[key], "not tanking: yours, in its bar's colour")
    v, key = share("hold", { 20, 93, 12 })
    t:ok(v == 93 and key == "red", "tanking: the closest of theirs")
    t:ok(select(2, share("onyou", { 60 })) == "blue" and select(2, share("lost", { 60 })) == "blue", "in the blue bar's blue when it's on the wrong one")
    v, key = share("pull", { HID })
    t:ok(rawequal(v, HID) and key == "plain", "hidden: handed on, in no colour")
    t:eq(share("hold", { HID, HID }), nil, "several hidden: which is closest can't be told, so none")
    t:ok(share("hold", { HID, 40 }) == nil and share("hold", { 40, HID }) == nil, "one hidden among others: the same")
    t:ok(share("loose", { 500 }) == nil and share("pull", {}) == nil and S.Share(nil, hidden) == nil, "an amount, or nothing: no share")
end)

ns:Register("test", "nameplates: nothing chosen is the slimmest, off; a choice is kept and an unknown one isn't followed (26.53.99)", function(t)
    kept(function(db)
        t:ok(not O.On() and S.Size().key == "321" and S.Look() == "dashes" and not S.Numbers(), "off, 3 2 1, dashes, no numbers")
        S.Choose("size", "642"); S.Choose("combo", "dots"); S.Choose("numbers", true)
        t:ok(db.size == "642" and S.Look() == "dots" and S.Numbers(), "kept")
        S.Choose("size", "321"); S.Choose("combo", "dashes"); S.Choose("numbers", false)
        t:ok(next(db) == nil, "Flow's own choice again: nothing saved")
        db.size = "a size that's gone"
        t:eq(S.Size().key, "321", "a size there isn't any more")
    end)
end)

ns:Register("test", "nameplates: a cast takes the name's line and gives it back (26.53.99)", function(t)
    kept(function()
        local f = S.New(UIParent)
        S.Name(f, "Sample enemy", "45+")
        t:ok(f.name:GetText() == "Sample enemy" and f.level:IsShown() and not f.cast:IsShown(), "its name and level")
        local now = GetTime() * 1000
        S.Cast(f, { name = "Shadow Bolt", start = now - 500, finish = now + 1500, locked = false })
        t:ok(f.name:GetText() == "Shadow Bolt" and not f.level:IsShown() and f.cast:IsShown() and f.right:IsShown(), "the spell, with the seconds at the right")
        t:eq(f.right:GetText(), "1.5", "how long it still takes")
        t:near((f.name:GetTextColor()), S.AMBER[1], 0.02, "amber: you can interrupt it")
        S.Name(f, "Another name", "45+")
        t:eq(f.name:GetText(), "Shadow Bolt", "a new name doesn't take the line from it")
        S.Cast(f, { name = "Mind Blast", start = now, finish = now + 1000, locked = true })
        t:near((f.name:GetTextColor()), S.GREY[1], 0.02, "grey: you can't")
        S.CastLook(GetTime() + 5)
        t:ok(not S.Casting(f) and not f.cast:IsShown() and f.name:GetText() == "Another name" and f.level:IsShown(), "over: the name again")
        S.Combo(f, 3, 5, false)
        t:ok(f.dots:IsShown() and #f.dots.lines == 5, "five dashes")
        S.Choose("combo", "dots")
        t:ok(f.look == "dots" and f.dots:IsShown() and #f.dots.dots == 5, "dots, the same three")
        S.Combo(f, nil)
        t:ok(not f.dots:IsShown(), "put away")
        S.all[f] = nil
        f:Hide()
    end)
end)

-- A nameplate made of Flow's own frames, with the parts the game's has.
local function madeUp()
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(140, 50)
    plate.FlowThreatBar, plate.FlowThreat = false, false      -- (none yet; said, for the tests outside the game)
    local uf = CreateFrame("Frame", nil, plate)
    plate.UnitFrame = uf
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "AurasFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    uf.selectionHighlight = uf:CreateTexture()
    uf.selectionHighlight:SetAlpha(0.25)
    return plate, uf
end

ns:Register("test", "nameplates: the game's own goes see-through and comes back as it was (26.53.99)", function(t)
    kept(function(db)
        local plate, uf = madeUp()
        local facts = { attack = true, class = "normal", level = 20 }
        local casting = false
        with(O, { PlateOf = function() return plate end, Facts = function() return facts end, CastNow = function() return casting end }, function()
            O.Take("player")
            t:ok(O.Of(plate) == nil and uf.HealthBarsContainer:GetAlpha() == 1, "off: the game's")
            db.on = true
            O.Take("player")
            local f = O.Of(plate)
            t:ok(f ~= nil and f:IsShown() and f:GetParent() == plate, "on: Flow's, on the same nameplate")
            t:ok(uf.HealthBarsContainer:GetAlpha() == 0 and uf.CastBarsContainer:GetAlpha() == 0 and uf.name:GetAlpha() == 0 and uf.LevelFrame:GetAlpha() == 0 and uf.selectionHighlight:GetAlpha() == 0, "the game's bars, name and level can't be seen")
            t:ok(uf:GetAlpha() == 1 and uf.AurasFrame:GetAlpha() == 1 and uf:IsShown() and uf.HealthBarsContainer:IsShown(), "its debuffs can, and nothing is hidden")
            uf.name:SetAlpha(1)
            local back = O.stats.nameBack
            O.Look(plate)
            t:ok(uf.name:GetAlpha() == 0 and O.stats.nameBack == back + 1, "a name the game shows again goes again, and is counted")
            facts.level = -1
            O.Take("player")
            t:ok(O.Of(plate) == nil and not f:IsShown(), "a boss now: the game's own")
            t:ok(uf.HealthBarsContainer:GetAlpha() == 1 and uf.name:GetAlpha() == 1, "seen again")
            t:near(uf.selectionHighlight:GetAlpha(), 0.25, 0.01, "each as visible as it was")
            facts.level = 20
            O.Take("player")
            t:eq(O.Of(plate), f, "the same drawing, used again")
            O.Failed("a slip, made up by a self-test")
            t:ok(O.Of(plate) == nil and uf.name:GetAlpha() == 1 and not O.On(), "an error of Flow's: the game's are back, and Flow's stay off")
            O.broken = nil
            uf.name.IsProtected = function() return true end
            O.Take("player")
            t:ok(O.Of(plate) == nil and uf.HealthBarsContainer:GetAlpha() == 1, "a protected part: not touched at all")
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: threat and combo points go on Flow's own, and nowhere twice (26.53.99)", function(t)
    kept(function(db)
        db.on = true
        local P, B = ns.plateThreat, ns.plateThreat.bar
        local plate = madeUp()
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end }, function()
            O.Take("player")
            local f = O.Of(plate)
            with(B, { Read = function(r) r.mode, r.top, r.back, r.whole, r.n, r.vals, r.has, r.past = "pull", 1000, 600, false, 1, { 82 }, { true }, false return true end, Sample = function() end }, function()
                S.Choose("numbers", true)
                t:eq(P.DrawBar(plate, "player", { units = {} }, true), true, "drawn")
                t:ok(f.has.threat and f.bar:IsShown() and f.bar.edge == nil and not plate.FlowThreatBar, "a line of the plate's own, without an edge; no second bar")
                t:eq(f.right:GetText(), "82%", "and in numbers")
            end)
            B.Away(plate)
            t:ok(not f.has.threat and not f.bar:IsShown() and (f.right:GetText() or "") == "", "over: gone, numbers and all")
            ns.plateCombo.OnOwn(f, 4, 5, true)
            t:ok(f.has.combo and f.points == 4 and f.ready, "the points")
            ns.plateCombo.OnOwn(nil)
            t:ok(not f.has.combo, "another target: gone")
            O.Give(plate)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "click: every choice on Flow Threat Bars, and the nameplates on and off (26.53.99)", function(t)
    local X = ns.plateThreat.sample
    local shown = X.Shown()
    kept(function(db)
        X.Show(true)
        local f = X.frame
        local function click(list, key, option)
            for _, c in ipairs(list) do
                local d = c.choice or c.tick
                if d.key == key and (option == nil or c.option[1] == option) then
                    t:runs("a click on " .. key .. " " .. tostring(option or ""), c:GetScript("OnClick"), c)
                    return c
                end
            end
            t:ok(false, "no such choice: " .. key .. " " .. tostring(option))
        end
        for _, d in ipairs(S.SIZES) do
            local c = click(f.choices, "size", d.key)
            t:ok(S.Size() == d and c and c:GetChecked(), d.label .. ": chosen and lit")
            t:near(f.plates[1].health:GetHeight(), f.plates[1].lay.health, 0.05, "the samples are drawn in it")
        end
        for _, d in ipairs(S.LOOKS) do
            click(f.choices, "combo", d.key)
            t:ok(S.Look() == d.key and f.plates[8].look == d.key and f.plates[8].dots:IsShown(), d.label .. ": on the samples")
        end
        click(f.ticks, "numbers")
        t:ok(S.Numbers() and f.plates[3].right:GetText() == "82%", "the threat in numbers")
        click(f.ticks, "casting")
        t:ok(X.casting and S.Casting(f.plates[1]) and S.Casting(f.plates[12]), "every sample casts")
        click(f.ticks, "casting")
        t:ok(not X.casting and not S.Casting(f.plates[1]) and f.plates[1].name:GetText() == "Sample enemy", "and stops")
        click(f.ticks, "use")
        t:ok(db.on == true, "Use these nameplates: on")
        click(f.ticks, "use")
        t:ok(db.on == nil, "and off again")
        local row
        for _, d in ipairs(ns.settings.extraChecks) do if d.label == O.LABEL then row = d end end
        t:ok(row and pcall(row.set, true) and row.get() == true and O.On(), "the row in Flow Settings")
        t:ok(pcall(ns.commands.plates, "off") and not O.On(), "/flow plates off")
        t:ok(pcall(ns.commands.plates, ""), "/flow plates says how it stands")
        click(f.ticks, "casting")
        X.Show(false)
        t:ok(not X.casting and next(S._casts) == nil or not S.Casting(f.plates[1]), "closed: nothing goes on running")
    end)
    X.Show(shown)
end)
