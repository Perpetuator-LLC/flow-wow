-- Flow - Tests/Nameplates.lua: Flow's own slim nameplates (Modules/PlateSlim.lua, PlateOwn.lua) and the window where they're
-- tried (PlateThreatSample.lua). Stands in only for Flow's own functions, never the game's.
local _, ns = ...
local S, O, Q = ns.plateSlim, ns.plateOwn, ns.plateSquare

local function with(tbl, over, fn)
    local was = {}
    for k in pairs(over) do was[k] = tbl[k] end
    for k, v in pairs(over) do tbl[k] = v end
    local ok, err = pcall(fn)
    for k in pairs(over) do tbl[k] = was[k] end
    if not ok then error(err, 0) end
end
-- What you chose, put back whatever happens. It starts off, with nothing else chosen and the threat line on.
local function kept(fn)
    local was, threat = ns.db.plateOwn, ns.db.plateThreat.off
    ns.db.plateOwn, ns.db.plateThreat.off = { on = false }, nil
    local broken, refused = O.broken, Q.refused
    O.broken, Q.refused = nil, nil
    local ok, err = pcall(fn, ns.db.plateOwn)
    ns.db.plateOwn, ns.db.plateThreat.off, O.broken, Q.refused = was, threat, broken, refused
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
    local function says(casting, numbers, target)
        local line, right, share = S.Words(casting, numbers, target)
        return line .. " " .. right .. (share and " +threat" or "")
    end
    t:eq(says(true, "none", true), "spell secs", "casting: the spell and the seconds, numbers or not")
    t:eq(says(true, "mine", true), "spell secs +threat", "your target's threat has its own place, casting or not")
    t:eq(says(false, "mine", true), "name health +threat", "your target: its health and the threat")
    t:eq(says(false, "mine", false), "name ", "another enemy: nothing")
    t:eq(says(false, "all", false), "name percent", "all: its health in percent")
    t:eq(says(false, "all", true), "name health +threat", "all: your target as before")
    t:eq(says(false, "none", true), "name ", "none: nothing")
end)

ns:Register("test", "nameplates: the colour, and whose stays the game's (26.53.99)", function(t)
    t:ok(S.Tone(2) == S.HOSTILE and S.Tone(4) == S.NEUTRAL and S.Tone(2, true) == S.TAPPED and S.Tone(nil) == S.HOSTILE, "red, yellow, grey when it's someone else's")
    local function whose(k) k.attack = k.attack ~= false; return (O.Whose(k)) end
    t:ok(whose({}), "enemies: Flow's, the special bosses too (26.53.147)")
    t:ok(not whose({ attack = false }) and not whose({ player = true }) and not whose({ widget = true }), "friends, players and widgets: the game's")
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

ns:Register("test", "nameplates: nothing chosen is on, in 4 3 2 with everyone's numbers; what you chose stays (26.53.147)", function(t)
    kept(function(db)
        t:ok(not O.On() and not O.Chosen(), "switched off: off")
        db.on = nil
        with(O, { Loaded = function(a) return a == "Plater" end }, function()
            O.AskAgain()
            t:ok(not O.On() and O.Other() == "Plater", "another add-on draws nameplates: off, until you say")
            db.on = true
            t:ok(O.On(), "said: on")
            db.on = nil
        end)
        with(O, { Loaded = function() return false end }, function() O.AskAgain(); O.On() end)
        t:ok(O.On() and S.Size().key == "432" and S.Look() == "dashes" and S.Numbers() == "all" and S.PictureKind() == "none", "nothing chosen: on, 4 3 2, dashes, numbers on all, no picture")
        t:ok(ns.plateThreat.On(), "and the threat line")
        O.broken = "made up"
        t:ok(not O.On() and O.Chosen(), "an error keeps them off, and isn't your choice")
        O.broken = nil
        O.AskAgain()
        S.Choose("size", "642"); S.Choose("combo", "dots"); S.Choose("numbers", "all")
        t:ok(db.size == "642" and S.Look() == "dots" and S.Numbers() == "all", "kept")
        S.Choose("size", "432")
        t:eq(db.size, "432", "Flow's own first choice, chosen: kept as yours too")
        db.numbers = true
        t:eq(S.Numbers(), "mine", "the tick of 26.53.98: your target's")
        db.size = "a size that's gone"
        t:eq(S.Size().key, "432", "a size there isn't any more")
    end)
end)

ns:Register("test", "nameplates: a cast takes the name's line and gives it back (26.53.99)", function(t)
    kept(function()
        local f = S.New(UIParent)
        S.Name(f, "Sample enemy")
        S.Square(f, { level = 45, mine = 40, range = 8, class = "elite" })
        t:ok(f.name:GetText() == "Sample enemy" and f.square.level:GetText() == "45" and not f.cast:IsShown(), "its name and level")
        local now = GetTime() * 1000
        S.Cast(f, { name = "Shadow Bolt", start = now - 500, finish = now + 1500, locked = false })
        t:ok(f.name:GetText() == "Shadow Bolt" and f.square.level:GetText() == "45" and f.cast:IsShown() and f.right:IsShown(), "the spell, with the seconds at the right; the level stays")
        t:eq(f.right:GetText(), "1.5", "how long it still takes")
        t:near((f.name:GetTextColor()), S.AMBER[1], 0.02, "amber: you can interrupt it")
        S.Name(f, "Another name")
        t:eq(f.name:GetText(), "Shadow Bolt", "a new name doesn't take the line from it")
        S.Cast(f, { name = "Mind Blast", start = now, finish = now + 1000, locked = true })
        t:near((f.name:GetTextColor()), S.GREY[1], 0.02, "grey: you can't")
        S.CastLook(GetTime() + 5)
        t:ok(not S.Casting(f) and not f.cast:IsShown() and f.name:GetText() == "Another name", "over: the name again")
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
    uf.RaidTargetFrame = CreateFrame("Frame", nil, uf)
    uf.RaidTargetFrame:Hide()
    local list = CreateFrame("Frame", nil, uf.AurasFrame)
    list:SetPoint("RIGHT", uf.HealthBarsContainer, "LEFT", -5, 0)
    uf.AurasFrame.BuffListFrame = list
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    uf.selectionHighlight = uf:CreateTexture()
    uf.selectionHighlight:SetAlpha(0.25)
    return plate, uf
end

ns:Register("test", "nameplates: the game's own goes see-through and comes back as it was (26.53.99)", function(t)
    kept(function(db)
        local plate, uf = madeUp()
        local facts = { attack = true }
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
            facts.attack = false
            O.Take("player")
            t:ok(O.Of(plate) == nil and not f:IsShown(), "a friend now: the game's own")
            t:ok(uf.HealthBarsContainer:GetAlpha() == 1 and uf.name:GetAlpha() == 1, "seen again")
            t:near(uf.selectionHighlight:GetAlpha(), 0.25, 0.01, "each as visible as it was")
            facts.attack = true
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
                S.Target(f, true)
                t:eq(P.DrawBar(plate, "player", { units = {} }, true), true, "drawn")
                t:ok(f.has.threat and f.bar:IsShown() and f.bar.edge == nil and not plate.FlowThreatBar, "a line of the plate's own, without an edge; no second bar")
                t:ok(f.share:GetText() == "82%" and f.share:IsShown(), "and in numbers, beside it")
                S.Target(f, false)
                t:eq(f.share:GetText() or "", "", "not your target any more: no number")
                S.Target(f, true)
                P.DrawBar(plate, "player", { units = {} }, true)
            end)
            B.Away(plate)
            t:ok(not f.has.threat and not f.bar:IsShown() and (f.share:GetText() or "") == "", "over: gone, numbers and all")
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
        local mine, other = f.plates[3], f.plates[12]
        click(f.choices, "numbers", "mine")
        t:ok(mine.nums.health:GetText() == "1.24K/2.01K" and mine.nums.health:IsShown() and mine.share:GetText() == "82%", "your target: its health and the threat")
        t:ok(not other.nums.percent:IsShown() and not other.nums.health:IsShown() and not other.share:IsShown(), "nothing on another")
        click(f.choices, "numbers", "all")
        t:ok(other.nums.percent:GetText() == "5%" and other.nums.percent:IsShown() and mine.nums.health:IsShown(), "all: the others in percent")
        click(f.ticks, "casting")
        t:ok(X.casting and S.Casting(f.plates[1]) and S.Casting(f.plates[12]), "every sample casts")
        t:ok(mine.right:IsShown() and not mine.nums.health:IsShown() and mine.share:IsShown() and not other.nums.percent:IsShown(), "the seconds in the number's place")
        click(f.ticks, "casting")
        t:ok(mine.nums.health:IsShown() and mine.nums.health:GetText() == "1.24K/2.01K", "its health again")
        click(f.choices, "numbers", "none")
        t:ok(not mine.nums.health:IsShown() and (mine.share:GetText() or "") == "", "none: none")
        local rows = ns:Get("settingsSection", "plateNumbers").build()
        t:ok(#rows == 3 and pcall(ns.commands.plates, "numbers all") and S.Numbers() == "all", "three in Flow Settings, and /flow plates numbers all")
        t:ok(not X.casting and not S.Casting(f.plates[1]) and f.plates[1].name:GetText() == "Sample enemy", "and stops")
        click(f.ticks, "use")
        t:ok(db.on == true and O.On(), "Use these nameplates: on")
        click(f.ticks, "use")
        t:ok(db.on == false and not O.On(), "and off again, kept as your choice")
        click(f.ticks, "threat")
        t:ok(not ns.plateThreat.On() and not f.plates[1].bar:IsShown() and not f.plates[1].has.threat, "Threat line: off, on the samples too")
        click(f.ticks, "threat")
        t:ok(ns.plateThreat.On() and f.plates[1].bar:IsShown(), "and on")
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

ns:Register("test", "nameplates: the square says how strong, what kind and which mark (26.53.147)", function(t)
    local function tones(mine, ...) local o = {} for _, l in ipairs({ ... }) do o[#o + 1] = Q.Tone(l, mine, 8) end return table.concat(o, " ") end
    t:eq(tones(40, 31, 32, 37, 38, 40, 42, 43, 44, 45, 60), "grey green green yellow yellow yellow orange orange red red", "the game's own steps for a level beside yours")
    t:ok(Q.Tone(-1, 40, 8) == "red" and Q.Tone(nil, 40) == "plain" and Q.Tone(40, nil) == "plain", "one it won't say, and one that's hidden")
    local r, g, b = Q.Color("green", { EASY_DIFFICULTY_COLOR = { r = 0.1, g = 0.2, b = 0.3 } })
    t:ok(r == 0.1 and g == 0.2 and b == 0.3, "the game's own colour")
    t:eq((Q.Color("green", {})), 0.25, "Flow's copy of it where there's none")
    local function what(...) local fills, text, signs = Q.What(...); return tostring(fills) .. " " .. text .. " " .. (signs and table.concat(signs, "+") or "-") end
    t:eq(what(42, "normal"), "level 42 -", "a level")
    t:eq(what(42, "elite"), "level 42 dragon", "an elite")
    t:eq(what(42, "rare"), "level 42 star", "a rare one")
    t:eq(what(42, "rareelite"), "level 42 star+silver", "both")
    t:eq(what(-1, "worldboss"), "skull skull -", "a boss")
    t:eq(what(42, "elite", true), "mark 42 dragon", "a raid mark fills it, the rest stays")
    t:eq(what(nil, "elite"), "sign  dragon", "a hidden level: the sign alone")
    t:eq(what(nil, nil), "nil  -", "nothing known: nothing")
    local w, h = Q.Fit(40, 20, 10)
    t:ok(w == 10 and h == 5 and Q.Fit(nil, nil, 7) == 7, "a picture keeps its shape")
end)

ns:Register("test", "nameplates: the square is drawn in its place, and its room is the same whatever it says (26.53.147)", function(t)
    kept(function()
        local L = S.Lay(S.SIZES[2], 1, { threat = true, combo = true })
        t:eq(L.side, L.above + L.under, "as tall as the whole plate")
        t:eq(S.Lay(S.SIZES[2], 1, {}).side, L.side, "with no threat and no points too")
        t:eq(S.Lay(S.SIZES[2], 1, { casting = true }).side, L.side, "and while it casts")
        with(Q, { Info = function() return 32, 32 end }, function()
            Q.Forget()
            local f = S.New(UIParent)
            local q = f.square
            local function at(region) local _, _, _, x, y = region:GetPoint(1); return x, y end
            local wide = f.name:GetWidth()
            S.Square(f, { level = 42, mine = 40, range = 8, class = "normal" })
            t:ok(q.level:GetText() == "42" and not q.signs[1].pic:IsShown() and not q.mark:IsShown(), "a level alone")
            t:near((q.level:GetTextColor()), (Q.Color("yellow")), 0.01, "in its colour")
            S.Square(f, { level = 46, mine = 40, range = 8, class = "elite" })
            t:ok(q.signs[1].pic:IsShown() and not q.signs[2].pic:IsShown(), "an elite: the dragon with it")
            S.Square(f, { level = 46, mine = 40, range = 8, class = "rareelite" })
            t:ok(q.signs[1].pic:IsShown() and q.signs[2].pic:IsShown(), "a rare elite: two signs")
            S.Square(f, { level = 46, mine = 40, range = 8, class = "elite", mark = 8 })
            local x, y = at(q.level)
            t:ok(q.mark:IsShown() and q.signs[1].pic:IsShown() and q.level:GetText() == "46" and x > 0 and y < 0, "a mark over all of it, the level small in the corner")
            S.Square(f, { level = 30, mine = 40, range = 8, class = "normal", mark = 1 })
            local x2, y2 = at(q.level)
            t:ok(x2 == x and y2 == y and not q.signs[1].pic:IsShown(), "the same corner for the next")
            S.Square(f, { level = -1, mine = 40, range = 8, class = "worldboss" })
            t:ok(q.skull:IsShown() and (q.level:GetText() or "") == "" and not q.mark:IsShown(), "a boss: the skull")
            S.Square(f, {})
            t:ok(not q.skull:IsShown() and (q.level:GetText() or "") == "" and q:IsShown(), "nothing known: empty, and still there")
            t:near(f.name:GetWidth(), wide, 0.01, "the name has kept its room all along")
            S.all[f] = nil
            f:Hide()
        end)
        with(Q, { Info = function() end }, function()
            Q.Forget()
            local q = Q.New(UIParent)
            Q.Put(q, { level = 42, mine = 40, range = 8, class = "rareelite" })
            t:ok(q.signs[1].word:GetText() == "R" and q.signs[2].word:GetText() == "+" and not q.signs[1].pic:IsShown(), "a client without the pictures: letters")
            q:Hide()
        end)
        Q.Forget()
    end)
end)

ns:Register("test", "nameplates: the raid mark is drawn once, by Flow or by the game, hidden or not (26.53.147)", function(t)
    kept(function(db)
        db.on = true
        local plate, uf = madeUp()
        local its, list = uf.RaidTargetFrame, uf.AurasFrame.BuffListFrame
        local wears, refuse
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            MarkOf = function() return wears end, Kind = function() return 20, "elite" end }, function()
            with(Q, { Hidden = hidden, Cell = function() if refuse then error("not allowed") end end }, function()
                O.Take("player")
                local f = O.Of(plate)
                local q, rec = f.square, O._mine[plate]
                local heard = rec.ev:GetScript("OnEvent")
                t:ok(its:GetAlpha() == 0 and not q.mark:IsShown() and q.fills == "level", "no mark: the level")
                local _, _, _, x = list:GetPoint(1)
                t:near(x, -5 - S.Side(f) * f:GetEffectiveScale() / list:GetEffectiveScale(), 0.6, "the enemy's own buffs stand beside the square")
                wears = 8; its:Show(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(q.mark:IsShown() and q.fills == "mark" and its:GetAlpha() == 0, "a mark: Flow's, the game's can't be seen")
                wears = HID; heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(q.cell:IsShown() and not q.mark:IsShown() and q.fills == "mark" and its:GetAlpha() == 0, "one whose number is hidden: handed on")
                its:Hide(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(not q.cell:IsShown() and q.fills == "level", "hidden, and the game shows none: none")
                its:Show(); refuse = true; heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(Q.refused and not q.cell:IsShown() and q.fills == "mark" and its:GetAlpha() == 1, "refused: the game's own mark, and the room for it")
                O.Look(plate)
                t:eq(its:GetAlpha(), 1, "and it stays seen")
                wears = nil; its:Hide(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(q.fills == "level" and its:GetAlpha() == 0, "gone: the level again")
                O.Give(plate)
                local _, _, _, back = list:GetPoint(1)
                t:ok(its:GetAlpha() == 1 and math.abs(back + 5) < 0.01, "given back: the game's mark and its buffs as they were")
            end)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: your target's picture, still, moving, or the still one where the game won't (26.53.147)", function(t)
    kept(function(db)
        local drew, may = {}, true
        with(Q, { Portrait = function(_, unit) drew[#drew + 1] = "still " .. unit end, Seen = function() return true end,
            Model = function(_, unit) if may == nil then error("not allowed") end drew[#drew + 1] = "moving " .. unit return may end }, function()
            local f = S.New(UIParent)
            f.unit = "player"
            local room = S.Side(f)
            S.Target(f, true)
            t:ok(not f.picture and #drew == 0, "None: nothing made")
            db.picture = "still"
            S.Picture(f)
            t:ok(f.picture.shows == "still" and drew[1] == "still player" and f.picture:IsShown(), "still")
            t:near(S.Side(f), 2 * room, 0.01, "in a square of its own, the same size")
            db.picture = "moving"
            S.Picture(f)
            t:ok(f.picture.shows == "moving" and drew[2] == "moving player" and not f.picture.still:IsShown(), "moving")
            may = nil
            S.Picture(f)
            t:ok(f.picture.shows == "still" and f.picture.still:IsShown() and not f.picture.model:IsShown(), "the game won't: the still one")
            may = false
            S.Picture(f)
            t:eq(f.picture.shows, "still", "or says it can't: the same")
            S.Target(f, false)
            t:ok(not f.picture:IsShown() and f.picture.shows == nil and S.Side(f) == room, "not your target any more: none")
            S.all[f] = nil
            f:Hide()
        end)
    end)
end)

ns:Register("test", "click: a target's picture on the samples, and a sample for each thing in the square (26.53.147)", function(t)
    local X = ns.plateThreat.sample
    local shown = X.Shown()
    kept(function(db)
        with(Q, { Portrait = function() end, Model = function() return true end, Seen = function() return true end }, function()
            X.Show(true)
            local f = X.frame
            local has = {}
            for i, row in ipairs(X.ROWS) do
                if row.square then
                    local q = f.plates[i].square
                    has[(q.fills or "none") .. " " .. (q.class or "") .. " " .. q.tone] = true
                end
            end
            for _, want in ipairs({ "level normal yellow", "level normal red", "level normal grey", "level elite yellow", "level rare yellow", "level rareelite orange", "skull worldboss red", "mark normal yellow", "mark elite yellow" }) do
                t:ok(has[want], "a sample: " .. want)
            end
            local last = f.plates[#X.ROWS]
            for _, kind in ipairs({ "still", "moving", "none" }) do
                for _, c in ipairs(f.choices) do
                    if c.choice.key == "picture" and c.option[1] == kind then t:runs("a click on " .. kind, c:GetScript("OnClick"), c) end
                end
                t:ok(db.picture == kind and (last.picture and last.picture.shows or "none") == kind, kind .. ": on the sample of your target")
            end
            X.Show(false)
        end)
    end)
    X.Show(shown)
end)

ns:Register("test", "numbers: three digits and a letter, rounded down, never 0 for what's alive (26.53.101)", function(t)
    local NU = ns.numbers
    for _, c in ipairs({ { 0, "0" }, { 1, "1" }, { 0.4, "1" }, { 100, "100" }, { 999, "999" }, { 999.9, "999" }, { 1000, "1K" }, { 1249, "1.24K" }, { 1250, "1.25K" }, { 1205, "1.2K" }, { 1050, "1.05K" },
        { 9999, "9.99K" }, { 10000, "10K" }, { 12345, "12.3K" }, { 99999, "99.9K" }, { 123456, "123K" }, { 999999, "999K" }, { 1250000, "1.25M" }, { 12345678, "12.3M" }, { 2147483647, "2.14B" }, { -1500, "-1.5K" } }) do
        t:eq(NU.Short(c[1]), c[2], tostring(c[1]))
    end
    t:ok(NU.Short(nil) == nil and NU.Short("x") == nil and NU.Short(math.huge) == nil, "not a number: nothing")
    t:ok(NU.Share(1, 2010) == 1 and NU.Share(2009, 2010) == 99 and NU.Share(2010, 2010) == 100 and NU.Share(0, 2010) == 0, "percent: 1 while it lives, 100 only when full")
    t:ok(NU.Share(5, 0) == nil and NU.Share(nil, 5) == nil, "nothing to divide by: nothing")
    for _, p in ipairs(NU.Points()) do
        local n = p.breakpoint * 1.2345
        t:near(math.floor(n / p.significandDivisor) / p.fractionDivisor, tonumber((NU.Short(n):gsub("%a", ""))), 0.0001, "the game is told the same cut, from " .. p.breakpoint)
    end
end)

ns:Register("test", "numbers: a hidden one is only handed on, and nothing is written where the game won't (26.53.101)", function(t)
    local NU = ns.numbers
    local text = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local stats, why = NU.stats, NU.why
    NU.stats = { written = 0, refused = 0 }
    local function game(n) if hidden(n) then return "7.77K" end return NU.Short(n) end
    local ok, err = pcall(function()
        NU.Forget()
        with(NU, { Hidden = hidden, Game = game, GameConfig = function() return {} end }, function()
            t:ok(NU.Health(text, HID, 2010) and text:GetText() == "7.77K/2.01K", "hidden health, a known most")
            t:ok(NU.Health(text, HID, HID, " / ") and text:GetText() == "7.77K / 7.77K", "both hidden")
            t:ok(NU.Health(text, HID) and text:GetText() == "7.77K", "only what's left")
        end)
        NU.Forget()
        with(NU, { Hidden = hidden, Game = function() error("not allowed") end, GameConfig = function() error("not allowed") end }, function()
            t:ok(not NU.Health(text, HID, HID) and (text:GetText() or "") == "", "the game won't shorten it: empty, not wrong")
            t:ok(NU.Health(text, 1249, 2010) and text:GetText() == "1.24K/2.01K", "one Flow can read needs no help")
        end)
        with(NU, { Hidden = hidden, GamePercent = function() error("not allowed") end }, function()
            t:ok(not NU.Percent(text, "target", HID, HID) and (text:GetText() or "") == "", "nor a percent")
            t:ok(NU.Percent(text, "target", 95, 1880) and text:GetText() == "5%", "a known one is worked out")
        end)
    end)
    NU.Forget()
    NU.stats, NU.why = stats, why
    text:Hide()
    if not ok then error(err, 0) end
end)

ns:Register("test", "nameplates: health in numbers four times a second at most, and the last one always lands (26.53.101)", function(t)
    kept(function(db)
        db.on, db.numbers = true, "all"
        local plate = madeUp()
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end }, function()
            O.Take("player")
            local f = O.Of(plate)
            local rec = O._mine[plate]
            local said = 0
            with(S, { Health = function() said = said + 1 end }, function()
                S.Target(f, not f.target)
                said, rec.toldAt = 0, GetTime()
                local heard = rec.ev:GetScript("OnEvent")
                for _ = 1, 10 do heard(rec.ev, "UNIT_HEALTH", "player") end
                t:ok(said == 0 and O._waiting[rec], "ten changes right after one: none written yet, one waits")
                O.TellWaiting(GetTime() + O.EVERY)
                t:ok(said == 1 and not O._waiting[rec], "then the last, once")
                rec.toldAt = GetTime() - O.EVERY
                heard(rec.ev, "UNIT_HEALTH", "player")
                t:eq(said, 2, "a change after a quiet moment: at once")
                S.Choose("numbers", "none")
                said, rec.toldAt = 0, 0
                heard(rec.ev, "UNIT_HEALTH", "player")
                t:ok(said == 0 and not O._waiting[rec], "none: no work")
            end)
            O.Give(plate)
        end)
        plate:Hide()
    end)
end)
