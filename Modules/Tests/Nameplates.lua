-- Flow - Tests/Nameplates.lua: Flow's own slim nameplates (Modules/PlateSlim.lua, PlateOwn.lua) and the window where they're
-- tried (PlateThreatSample.lua). Stands in only for Flow's own functions, never the game's.
local _, ns = ...
local S, O, Q = ns.plateSlim, ns.plateOwn, ns.plateSquare
local C, BP = ns.castLine, ns.barParts

local function with(tbl, over, fn)
    local was = {}
    for k in pairs(over) do was[k] = tbl[k] end
    for k, v in pairs(over) do tbl[k] = v end
    local ok, err = pcall(fn)
    for k in pairs(over) do tbl[k] = was[k] end
    if not ok then error(err, 0) end
end
-- What you chose, put back whatever happens. It starts off, with thin bars and no line round them, nothing else chosen and the threat line on.
local function kept(fn)
    local was, threat = ns.db.plateOwn, ns.db.plateThreat.off
    ns.db.plateOwn, ns.db.plateThreat.off = { on = false, words = "above", line = "0" }, nil
    local broken, refused, stuck = O.broken, Q.refused, O.stuck
    O.broken, Q.refused, O.stuck = nil, nil, nil
    local ok, err = pcall(fn, ns.db.plateOwn)
    ns.db.plateOwn, ns.db.plateThreat.off, O.broken, Q.refused, O.stuck = was, threat, broken, refused, stuck
    S.Again()
    O.All()
    if not ok then error(err, 0) end
end
-- Every size there is: the thin ones, and for words in the bars.
local EVERY = {}
for i, d in ipairs(S.SIZES) do EVERY[i] = d end
for _, l in ipairs(S.LETTERS) do
    for _, all in ipairs({ false, true }) do
        local d = { label = l.label .. (all and ", all in the bars" or ", numbers in the bars"), mode = all and "all" or "numbers", letters = l.key }
        for k, v in pairs(S.Inside(l.size, all)) do d[k] = v end
        EVERY[#EVERY + 1] = d
    end
end
local HID = { "a hidden value" }
local function hidden(v) return rawequal(v, HID) end

ns:Register("test", "nameplates: every line is whole pixels, and never less than one (26.53.99)", function(t)
    t:near(S.PerUnit(0.64, 2160), 1.8, 0.001, "a 2160 high screen at that scale: 1.8 pixels a unit")
    t:ok(S.PerUnit(nil, nil) == 1 and S.PerUnit(0, 0) == 1, "nothing known: one to one")
    local B3 = ns.plateThreat.bar.LEAST
    for _, k in ipairs({ 0.3, 0.53, 0.71, 1, 1.35, 1.8, 2.4 }) do
        for _, size in ipairs(EVERY) do
            local L = S.Lay(size, k, { threat = true, combo = true, casting = true })
            for _, what in ipairs({ "health", "threat", "combo", "cast", "gap" }) do
                local px = L[what] * k
                t:ok(math.abs(px - math.floor(px + 0.5)) < 0.001 and px > 0.999, string.format("%s, %s at %.2f: %.2f pixels", size.label, what, k, px))
            end
            t:ok((L.health >= L.threat or L.threat * k < B3 + 0.001) and L.threat >= L.combo, size.label .. ": health the highest, points the lowest")
            t:ok(L.threat * k > B3 - 0.001, size.label .. ": the threat at least three pixels: gray, yours, gray")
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
    t:ok(L.health == 3 and L.threatY == 4 and L.threat == 3 and L.comboY == 8 and L.combo == 1 and L.under == 9, "health 3, threat 3 (two can't show a line in a band), points 1, one apart: 9 in all")
    t:eq(L.nameY, -1, "the name right over the health bar")
    local C = S.Lay(size, 1, { threat = true, combo = true, casting = true })
    t:ok(C.threatY == L.threatY and C.comboY == L.comboY and C.under == L.under, "casting: nothing under it moves")
    t:ok(C.castY == -(S.BAR + 1) and C.cast == S.BAR and C.nameY == C.castY - 1, "the cast bar between the words and the health bar, high enough for its words")
    t:eq(S.Lay(size, 1, { threat = true, power = true, casting = true }).cast, S.CAST, "a low unit frame's: a thin line")
    t:eq(S.Lay(size, 1, { combo = true }).comboY, 4, "no threat to show: the points move up")
    t:eq(S.Lay(size, 1, { combo = true, dots = true }).combo, ns.plateCombo.HEIGHT, "the dots are as high as they are")
    local function says(numbers, target) local health, share = S.Words(numbers, target, "above", "total") return health .. (share and " +threat" or "") end
    t:eq(says("mine", true), "health +threat", "your target: its health and the threat")
    t:eq(says("mine", false), "", "another enemy: nothing")
    t:eq(says("all", false), "health", "all: what you ticked, as far as there's room")
    t:eq(says("all", true), "health +threat", "all: your target as before")
    t:eq(says("none", true), "", "none: nothing")
end)

ns:Register("test", "nameplates: the colour, and whose stays the game's (26.53.99)", function(t)
    t:ok(S.Tone(2) == S.HOSTILE and S.Tone(4) == S.NEUTRAL and S.Tone(2, true) == S.TAPPED and S.Tone(nil) == S.HOSTILE, "red, yellow, grey when it's someone else's")
    local function whose(k) k.attack = k.attack ~= false; return (O.Whose(k)) end
    t:ok(whose({}), "enemies: Flow's, the special bosses too (26.53.147)")
    t:ok(not whose({ attack = false }) and not whose({ player = true }) and not whose({ pet = true }) and not whose({ widget = true }), "with Enemies only, friends, players, their pets and widgets: the game's")
end)

ns:Register("test", "nameplates: which share is written, and a hidden one is never compared (26.53.99)", function(t)
    local B = ns.plateThreat.bar
    with(B, { Hidden = hidden }, function()
        local function share(mode, mine, ...) return S.Share({ mode = mode, mine = mine, n = select("#", ...), vals = { ... } }) end
        local v, key = share("pull", 82, 100)
        t:ok(v == 82 and key == "yellow" and B.COLORS[key], "not tanking: yours, in your line's colour")
        v, key = share("loose", 40, 100)
        t:ok(v == 40 and key == "green", "on a third: yours too")
        v, key = share("hold", 100, 20, 93, 12)
        t:ok(v == 100 and key == "yellow", "tanking: yours, not the closest of theirs; its colour says somebody is close")
        t:ok(select(2, share("onyou", 100, 60)) == "red" and select(2, share("lost", 60, 100)) == "red", "red when it's on the wrong one")
        v, key = share("pull", HID, 100)
        t:ok(rawequal(v, HID) and key == "plain", "hidden: handed on, in no colour")
        v, key = share("hold", 100, HID, HID)
        t:ok(v == 100 and key == "plain", "everybody else's hidden: yours can still be written")
        t:ok(share("pull", nil, 100) == nil and S.Share(nil) == nil, "not on its list: none")
    end)
end)

ns:Register("test", "nameplates: nothing chosen is on, its health in its bar, everyone's; what you chose stays (26.53.147, 26.53.260)", function(t)
    kept(function(db)
        db.words = nil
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
        t:ok(O.On() and S.Mode() == "health" and S.Letters().key == "medium" and S.Written() == "full" and S.Look() == "dashes" and S.Numbers() == "all" and S.PictureKind() == "none" and S.Level() == "name" and S.Gap() == "clear", "nothing chosen: on, health in its bar, medium letters, all of the health, dashes, numbers on all, no picture, the level before the name, clear gaps")
        db.words = "above"
        t:ok(S.Size().key == "432" and S.Level() == "plain" and S.Written() == "total", "above: 4 3 2, the level at the left, as it was before there was a choice")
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

-- (The test below failed in the game on 1 January: something else was casting, and one look ended only one of them.)
ns:Register("test", "nameplates: casts that are over at the same time all end at once, and a test has none of yours (26.53.279)", function(t)
    local now, ended = GetTime() * 1000, 0
    local all = {}
    for i = 1, 6 do
        all[i] = CreateFrame("StatusBar", nil, UIParent)
        C.Run(all[i], { name = "A spell", start = now - 1000, finish = now + (i == 6 and 60000 or 500), after = function(bar)
            ended = ended + 1
            if bar == all[1] then C.Run(bar, { name = "The next", start = now, finish = now + 60000 }) end
        end })
    end
    C.Look(GetTime() + 2)
    t:eq(ended, 5, "all that are over, in one look")
    t:ok(C.On(all[1]) and not C.On(all[2]) and not C.On(all[5]) and C.On(all[6]), "the one begun meanwhile runs, and the one that isn't over")
    -- A test inside this one: what runs here is to it what yours is to this.
    ns.testAside.Take()
    local none = next(C.running) == nil
    C.Run(all[2], { name = "The test's", start = now, finish = now + 500 })
    C.Look(GetTime() + 99)
    local off = not C._look:IsShown()
    ns.testAside.Back()
    t:ok(none and off, "a test starts with no cast under way, and ends only its own")
    t:ok(C.On(all[1]) and C.On(all[6]) and not C.On(all[2]) and C._look:IsShown(), "after it yours go on, and are looked at")
    for i = 1, 6 do C.Stop(all[i]) end
end)

-- "I really like how the name switches to the spell they're casting. That helps us keep the cast bar really small."
ns:Register("test", "nameplates: a cast over thin bars is a thin line, and the spell with its seconds stands in the name's place, whole (26.53.269)", function(t)
    kept(function(db)
        db.words, db.numbers, db.written = "above", "all", "full"
        t:eq(S.CastBar(), "thin", "the first choice")
        local f = S.New(UIParent)
        local told = 0
        f.tell = function() told = told + 1 end
        S.Name(f, "Sample enemy")
        S.Square(f, { level = 45, mine = 40, range = 8, class = "elite" })
        local what, above, now = f.what, f.lay.above, GetTime() * 1000
        S.Cast(f, { name = "Shadow Bolt", start = now - 500, finish = now + 1500, locked = false })
        t:ok(f.cast:IsShown() and f.lay.cast == f.lay.threat and f.lay.cast < 6, "a line as thin as the threat's")
        t:ok(f.spell:IsShown() and f.right:IsShown() and f.spell:GetText() == "Shadow Bolt" and not f.name:IsShown(), "the spell and its seconds, and no name")
        t:ok(select(2, f.spell:GetPoint(1)) ~= f.cast, "not in the bar: in the name's line")
        t:ok(f.spell:GetWidth() >= ns.plateSquare.Wide("Shadow Bolt", S.FONT), "the spell is whole: the numbers make way first")
        t:near((f.spell:GetTextColor()), S.AMBER[1], 0.02, "amber: you can interrupt it")
        t:ok(told > 0 or f.what == what, "what's left of the numbers is written again")
        S.Cast(f, { name = ("A spell with a very long name "):rep(4), start = now, finish = now + 1000, locked = true })
        t:eq(f.what, "", "a very long one: no number at all")
        C.Look(GetTime() + 5)
        t:ok(f.name:IsShown() and not f.spell:IsShown(), "over: the name again")
        t:eq(f.what, what, "over: the numbers again")
        t:eq(f.lay.above, above, "over: as high as before")
        S.all[f] = nil
        f:Hide()
        db.words = "health"
        local g = S.New(UIParent)
        S.Cast(g, { name = "Shadow Bolt", start = now, finish = now + 9000 })
        t:ok(g.lay.cast == g.lay.threat and not g.name:IsShown(), "the same with health in its bar")
        S.Choose("castbar", "words")
        t:ok(g.lay.cast > g.lay.threat and g.lay.cast >= g.font and g.name:IsShown() and select(2, g.spell:GetPoint(1)) == g.cast, "With words in it: a higher bar, the spell in it, and the name stays")
        S.all[g] = nil
        g:Hide()
        db.words = "numbers"
        local h = S.New(UIParent)
        local high = h.lay.cast
        S.Choose("castbar", "thin")
        t:eq(h.lay.cast, high, "where all words stand in the bars it says nothing")
        S.all[h] = nil
        h:Hide()
    end)
end)

ns:Register("test", "nameplates: a cast over thin bars may have a bar with the spell and its seconds in it, and the name stays", function(t)
    kept(function(db)
        db.castbar = "words"
        local f = S.New(UIParent)
        S.Name(f, "Sample enemy")
        S.Square(f, { level = 45, mine = 40, range = 8, class = "elite" })
        t:ok(f.name:GetText() == "Sample enemy" and f.square.level:GetText() == "45" and not f.cast:IsShown(), "its name and level")
        local now = GetTime() * 1000
        S.Cast(f, { name = "Shadow Bolt", start = now - 500, finish = now + 1500, locked = false })
        t:ok(f.spell:GetText() == "Shadow Bolt" and f.spell:IsShown() and f.name:IsShown() and f.square.level:GetText() == "45" and f.cast:IsShown() and f.right:IsShown(), "the spell, and the name and level over it")
        local p, on = f.right:GetPoint(1)
        t:ok(p == "RIGHT" and on == f.cast and select(2, f.spell:GetPoint(1)) == f.cast and f.cast:GetHeight() >= S.FONT, "both in its bar")
        t:eq(f.right:GetText(), "1.5s", "how long it still takes")
        t:near((f.cast:GetStatusBarColor()), S.AMBER[1], 0.02, "amber: you can interrupt it")
        t:near((f.cast.ground:GetVertexColor()), S.AMBER[1] * C.DARK, 0.02, "and a dark shade of it behind: seen as a cast from its first moment")
        S.Name(f, "Another name")
        t:ok(f.spell:GetText() == "Shadow Bolt" and f.name:GetText() == "Another name", "a new name, and the same cast")
        S.Cast(f, { name = "Mind Blast", start = now, finish = now + 1000, locked = true })
        t:near((f.cast:GetStatusBarColor()), S.GREY[1], 0.02, "grey: you can't")
        local short = f.spell:GetWidth()
        S.Cast(f, { name = ("A spell with a very long name "):rep(4), start = now, finish = now + 1000, locked = true })
        t:ok(f.spell:GetWidth() >= short and f.spell:GetWidth() + S.Column("secsIn") <= f.wide, "a long one is cut: the seconds still have their place")
        C.Look(GetTime() + 5)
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
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "AurasFrame", "ClassificationFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.RaidTargetFrame = CreateFrame("Frame", nil, uf)
    uf.RaidTargetFrame:Hide()
    local list = CreateFrame("Frame", nil, uf.AurasFrame)
    list:SetPoint("RIGHT", uf.ClassificationFrame, "LEFT", -5, 0)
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
            facts.attack, db.whose = false, "enemies"
            O.Take("player")
            t:ok(O.Of(plate) == nil and not f:IsShown(), "a friend now, and you chose Enemies only: the game's own")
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
            with(B, { Read = function(r) r.mode, r.mine, r.n, r.vals = "pull", 82, 1, { 100 } return true end, Sample = function() end }, function()
                S.Target(f, true)
                t:eq(P.DrawBar(plate, "player", { units = {} }, true), true, "drawn")
                t:ok(f.has.threat and f.bar:IsShown() and f.bar.edge == nil and not plate.FlowThreatBar, "a line of the plate's own, without an edge; no second bar")
                t:ok(f.bar.tall == f.lay.threat and f.bar.mine:GetHeight() < f.lay.threat * 0.72, "yours through the middle of it, as high as this size has it")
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

ns:Register("test", "click: every choice on the nameplates' page, and the nameplates on and off (26.53.99)", function(t)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    kept(function(db)
        ns.editPanes.Show("plates")
        X.at = X.SECS; X.Race()                      -- (as their race ends)
        local f = X.page
        local function click(key, option)
            local c = f.lines:Find(key, option)
            t:ok(c ~= nil, "there: " .. key .. " " .. tostring(option or ""))
            if c then t:runs("a click on " .. key .. " " .. tostring(option or ""), c:GetScript("OnClick"), c) end
            return c
        end
        for _, d in ipairs(S.SIZES) do
            local c = click("size", d.key)
            t:ok(S.Size() == d and c and c:GetChecked(), d.label .. ": chosen and lit")
            t:near(f.plates[1].health:GetHeight(), f.plates[1].lay.health, 0.05, "the samples are drawn in it")
        end
        for _, d in ipairs(S.LOOKS) do
            click("combo", d.key)
            t:ok(S.Look() == d.key and f.plates[5].look == d.key and f.plates[5].dots:IsShown(), d.label .. ": on the samples")
        end
        click("size", "432")
        local mine, other = f.plates[5], f.plates[7]
        S.Name(mine, "Boar"); S.Name(other, "Boar")                 -- (room for its numbers in any letters)
        click("numbers", "mine")
        t:ok(mine.nums.health:GetText() == "1.24K/2.01K" and mine.nums.health:IsShown() and mine.share:GetText() == "35%", "your target: its health and the threat")
        t:ok(not other.nums.percent:IsShown() and not other.nums.health:IsShown() and not other.share:IsShown(), "nothing on another")
        click("numbers", "all")
        t:ok(other.nums.health:GetText() == "95" and other.nums.health:IsShown() and not other.nums.percent:IsShown() and mine.nums.health:IsShown(), "all: the others too, over thin bars without the total")
        click("casting")
        t:ok(ns.frameSample.casting and S.Casting(f.plates[1]) and S.Casting(f.plates[7]), "every sample casts")
        t:ok(mine.right:IsShown() and mine.spell:IsShown() and not mine.name:IsShown() and mine.share:IsShown(), "the spell and its seconds in the name's place, and the share of threat where it was")
        click("castbar", "words")
        t:ok(mine.name:IsShown() and mine.nums.health:IsShown() and other.nums.health:IsShown(), "With words in it: the name and the health stay")
        click("castbar", "thin")
        click("casting")
        t:ok(mine.nums.health:IsShown() and mine.nums.health:GetText() == "1.24K/2.01K", "its health again")
        click("numbers", "none")
        t:ok(not mine.nums.health:IsShown() and (mine.share:GetText() or "") == "", "none: none")
        t:ok(pcall(ns.commands.plates, "numbers all") and S.Numbers() == "all", "/flow plates numbers all")
        t:ok(not ns.frameSample.casting and not S.Casting(f.plates[1]) and f.plates[1].name:GetText() == "Sample enemy", "and stops")
        click("use")
        t:ok(db.on == true and O.On(), "Use these nameplates: on")
        click("use")
        t:ok(db.on == false and not O.On(), "and off again, kept as your choice")
        click("threat")
        t:ok(not ns.plateThreat.On() and not f.plates[1].bar:IsShown() and not f.plates[1].has.threat, "Threat line: off, on the samples too")
        click("threat")
        t:ok(ns.plateThreat.On() and f.plates[1].bar:IsShown(), "and on")
        local row
        for _, d in ipairs(ns.settings.extraChecks) do if d.label == O.LABEL then row = d end end
        t:ok(row and pcall(row.set, true) and row.get() == true and O.On(), "the row in Flow Settings")
        t:ok(pcall(ns.commands.plates, "off") and not O.On(), "/flow plates off")
        t:ok(pcall(ns.commands.plates, ""), "/flow plates says how it stands")
        click("casting")
        ns.editPanes.Close()
        t:ok(not ns.frameSample.casting and not S.Casting(f.plates[1]), "closed: nothing goes on running")
    end)
    back()
end)

ns:Register("test", "nameplates: what stands at the left says how strong and what kind (26.53.153)", function(t)
    local function tones(mine, ...) local o = {} for _, l in ipairs({ ... }) do o[#o + 1] = Q.Tone(l, mine, 8) end return table.concat(o, " ") end
    t:eq(tones(40, 31, 32, 37, 38, 40, 42, 43, 44, 45, 60), "grey green green yellow yellow yellow orange orange red red", "the game's own steps for a level beside yours")
    t:ok(Q.Tone(-1, 40, 8) == "red" and Q.Tone(nil, 40) == "plain" and Q.Tone(40, nil) == "plain", "one it won't say, and one that's hidden")
    local r, g, b = Q.Color("green", { EASY_DIFFICULTY_COLOR = { r = 0.1, g = 0.2, b = 0.3 } })
    t:ok(r == 0.1 and g == 0.2 and b == 0.3, "the game's own colour")
    t:eq((Q.Color("green", {})), 0.25, "Flow's copy of it where there's none")
    local function what(...) local text, sign = Q.What(...); return text .. " " .. (sign or "-") end
    t:eq(what(42, "normal"), "42 -", "a level")
    t:eq(what(42, "elite"), "42 dragon", "an elite: the gold dragon")
    t:eq(what(42, "rare"), "42 star", "a rare one: the star")
    t:eq(what(42, "rareelite"), "42 silver", "both: the silver dragon")
    t:eq(what(-1, "worldboss"), "skull dragon", "a boss")
    t:eq(what(42, "elite", true), "42 -", "in a dragon frame: that says it")
    t:eq(what(nil, "elite"), " dragon", "a hidden level: the sign alone")
    t:eq(what(nil, nil), " -", "nothing known: nothing")
    local w, h = Q.Fit(40, 20, 10)
    t:ok(w == 10 and h == 5 and Q.Fit(nil, nil, 7) == 7, "a picture keeps its shape")
end)

ns:Register("test", "nameplates: each sign has a corner of its own, and only the level's room is always kept (26.53.253)", function(t)
    local function plan(has, high, named, low) return Q.Plan(has, high or 22, named, low, {}) end
    local one = plan({})
    t:ok(one.level and not (one.sign or one.mark or one.todo or one.now) and one.wide == one.room, "a level alone: its own room")
    local all = { sign = true, mark = true, todo = true, count = 20, now = true }
    for _, high in ipairs({ 21, 22, 27, 45 }) do
        for _, named in ipairs({ false, true }) do
            local msg = high .. (named and ", the level in the name: " or ": ")
            local P = plan(all, high, named)
            t:eq(P.room, plan({}, high, named).room, msg .. "the same room kept, whatever there is")
            -- One column beside the bars, the level over the sign (26.53.274); outward of it the mark.
            t:ok(P.mark.x < P.sign.x, msg .. "the mark outward of the sign")
            if named then t:ok(not P.level and P.room == 0, msg .. "no level there")
            else t:ok(P.level.y > P.sign.y and P.level.x > P.mark.x, msg .. "the level over the sign") end
            -- At the other end of the bars what to do with it, and the (o) right under that, their left edges in line (26.53.286).
            t:ok(P.beyond and P.now.y + P.now.size / 2 < P.todo.y - P.todo.size / 2, msg .. "the (o) under what to do with it")
            t:near(P.now.x - P.now.size / 2, P.todo.x - P.todo.size / 2, 0.01, msg .. "one column")
            t:near(P.sign.x + P.sign.size / 2, 0, 0.01, msg .. "the sign right beside the bars")
            local on = {}
            for _, what in ipairs({ "sign", "mark" }) do on[#on + 1] = { what, P[what].x, P[what].y, P[what].size } end
            for i, one1 in ipairs(on) do
                t:ok(one1[2] + one1[4] / 2 <= 0.01, msg .. one1[1] .. ": not on the bars")
                for j = i + 1, #on do
                    local two = on[j]
                    t:ok(math.max(math.abs(one1[2] - two[2]), math.abs(one1[3] - two[3])) >= (one1[4] + two[4]) / 2 - 0.01, msg .. one1[1] .. " and " .. two[1] .. ": none on another")
                end
            end
            t:near(P.wide, -(P.mark.x - P.mark.size / 2), 0.01, msg .. "and nothing beyond that")
            -- Nothing moves because another comes or goes.
            for _, what in ipairs({ "sign", "mark", "now" }) do
                local alone = plan({ [what] = true }, high, named)
                t:ok(alone[what].x == P[what].x and alone[what].y == P[what].y and (named or alone.level.x == P.level.x and alone.level.y == P.level.y), msg .. what .. ": in the same place alone")
            end
            t:near(P.todo.x - P.todo.size / 2, 0, 0.01, msg .. "what to do with it begins at the other side")
            t:ok(P.count.x - P.count.size / 2 > P.todo.x + P.todo.size / 2 and P.todo.y == P.count.y, msg .. "then its count, in one line")
            t:near(P.far, P.count.x + P.count.size / 2, 0.01, msg .. "and nothing after it")
            t:ok(P.todo.y + P.todo.size / 2 <= high + 0.01 and P.todo.y - P.todo.size / 2 >= 0, msg .. "within the plate's height")
            t:ok(plan({ sign = true, mark = true }, high, named).wide == P.wide and plan({ todo = true, count = 20, now = true }, high, named).far == P.far, msg .. "neither side knows of the other")
        end
    end
    t:ok(plan({}).far == 0 and plan({ now = true }).far > 0 and plan({ now = true }).wide == plan({}).wide, "an (o) alone: at the right, and nothing for it at the left")
    t:eq(plan({ todo = true, line = 9 }).todo.y, 9, "a line of its own, where it's given one")
    -- As the plates say it: the level on the name's line, up against the bars' start, however wide it is; the sign flush with the health bar's top.
    for _, high in ipairs({ 25, 38 }) do
        local tall = high - 11
        local E = plan({ sign = true, mark = true, now = true, big = true, tall = tall, middle = high - 5, letters = 9, number = 7 }, high)
        t:ok(E.level.y == high - 5 and E.level.size == 9, high .. ": the level on the name's line, in its letters")
        t:near(E.level.x + 3.5, 0, 0.01, high .. ": right beside the name")
        t:near(E.sign.y + E.sign.size / 2, tall, 0.01, high .. ": the sign begins where the bars do")
        t:ok(E.sign.size >= Q.BOX_LEAST and E.sign.size <= math.max(Q.BOX_LEAST, math.min(Q.BOX_MOST, tall)), high .. ": and is as high as they allow")
        t:ok(E.mark.size > E.now.size and E.mark.x + E.mark.size / 2 <= E.sign.x - E.sign.size / 2, high .. ": a larger mark, not on the sign")
        t:ok(E.now.y + E.now.size / 2 <= tall + 0.01, high .. ": the (o) no higher than the health bar's top: beside the bars")
        local C2 = plan({ sign = true, mark = true, now = true, big = true, tall = tall, middle = high + 1, letters = 9, number = 7 }, high)
        t:ok(C2.level.y == high + 1 and C2.sign.y == E.sign.y and C2.now.y == E.now.y and C2.mark.y == E.mark.y, high .. ": a cast moves the level up with the name, and nothing else")
        local A2 = plan({ sign = true, mark = true, now = true, big = true, tall = tall }, high, true)
        t:ok(A2.mark.x + A2.mark.size / 2 < A2.sign.x - A2.sign.size / 2, high .. ": the name in the bar: one beside the other")
        for _, pic in ipairs({ false, high }) do
            local R = plan({ todo = true, count = 20, now = true, tall = tall, picture = pic or nil }, high)
            t:ok(R.now.x == E.now.x and R.todo.x - R.todo.size / 2 == 0 and R.now.y == plan({ now = true, tall = tall, picture = pic or nil }, high).now.y, high .. ": with a picture or without, with a count or without: the (o) in one place")
        end
    end
    local flat = plan(all, 12, true)
    t:ok(flat.now.y == flat.todo.y and flat.sign.y == 6 and flat.mark.y == 6 and flat.now.x > flat.count.x and flat.todo.x < flat.count.x and flat.mark.x < flat.sign.x, "a name alone: in one row with it, the (o) behind the count")
    local low, x = plan(all, 22, false, true), -1
    for _, what in ipairs({ "level", "sign", "mark", "now", "todo", "count" }) do
        t:ok(low[what].y == 0 and low[what].x > x, "under the plate, in one row: " .. what)
        x = low[what].x
    end
    t:ok(low.room == 0 and low.wide == 0 and low.far == 0, "and nothing at either side")
end)

ns:Register("test", "signs: eight places round a picture, none on another, the same at its other side (26.53.253)", function(t)
    for _, side in ipairs({ 24, 30, 40, 52 }) do
        local size, at = Q.Box(side), {}
        for what in pairs(Q.CORNERS) do at[#at + 1] = { what, Q.Spot(what, side, size) } end
        for i in ipairs(Q.MIDDLES) do at[#at + 1] = { i, Q.Spot(i, side, size) } end
        t:eq(#at, 8, "four corners, four between them")
        for i, a in ipairs(at) do
            for j = i + 1, #at do
                local b = at[j]
                t:ok(math.max(math.abs(a[2] - b[2]), math.abs(a[3] - b[3])) >= size - 3, side .. ": " .. a[1] .. " and " .. b[1] .. " lie beside each other")
            end
            local x, y = Q.Spot(a[1], side, size, true)
            t:ok(x == -a[2] and y == a[3], side .. ": " .. a[1] .. ", with the picture at the right of the bars: mirrored")
        end
        local x, y = Q.Spot("now", side, size)
        t:ok(x > 0 and y > 0, side .. ": the (o) at the upper corner next to the bars")
        -- How much of it lies on the picture: the same share at every corner and size (26.53.268).
        for _, more in ipairs({ 1, Q.MARK_MORE }) do
            local s = size * more
            local cx, cy = Q.Spot("level", side, s)
            t:near(Q.Share(math.sqrt(cx * cx + cy * cy), side / 2, s / 2), Q.COVER, 0.005, side .. ": its share on a round picture")
            cx = Q.Spot("level", side, s, false, nil, true)
            t:near(((side / 2 - cx + s / 2) / s) ^ 2, Q.COVER, 0.005, side .. ": on a square one")
        end
        t:ok(select(1, Q.Spot("now", side, size, false, nil, true, Q.OUT)) + size / 2 <= side / 2 + Q.OUT + 0.01, side .. ": on a unit frame not over the bars")
        t:eq(select(2, Q.Spot("now", side, size, false, nil, true, Q.OUT)), select(2, Q.Spot("now", side, size, false, nil, true)), "but as far up")
        t:ok(select(1, Q.Spot("mark", side, size, false, 8)) + size / 2 <= -side / 2 - 6, side .. ": in a dragon the mark is clear of its head")
    end
    t:ok(Q.Share(30, 15, 6) == 0 and Q.Share(5, 15, 6) == 1 and Q.Share(15, 15, 0.01) > 0.49 and Q.Share(15, 15, 0.01) < 0.51, "the share: none, all, half")
    t:ok(Q.MIDDLES[1][1] == -1 and Q.MIDDLES[2][2] == 1 and Q.MIDDLES[3][2] == -1 and Q.MIDDLES[4][1] == 1, "left, top, bottom, right")
end)

ns:Register("test", "nameplates: a picture and its level's bubble stand on whole pixels (26.53.213)", function(t)
    for _, k in ipairs({ 0.64, 0.9, 1.35, 1.8 }) do
        for _, low in ipairs({ false, true }) do
            local side = math.floor(26 * k + 0.5) / k
            local P = Q.Plan({ picture = side, k = k, mark = true }, 26, false, low)
            local pic, lv, b = P.picture, P.level, P.bubble
            for what, v in pairs({ left = pic.x - side / 2, foot = pic.y - side / 2, size = b, ["bubble's left"] = lv.x - b / 2, ["bubble's foot"] = lv.y - b / 2 }) do
                t:near(v * k, math.floor(v * k + 0.5), 0.001, string.format("%s at %.2f%s", what, k, low and ", in a row" or ""))
            end
        end
    end
end)

ns:Register("test", "nameplates: a picture has the level in a bubble on its corner, and nothing lies on anything (26.53.161)", function(t)
    local function plan(has, high, named, low) return Q.Plan(has, high, named, low, {}) end
    for _, high in ipairs({ 18, 22, 25, 37, 45 }) do
        local bare = plan({}, high)
        local P = plan({ picture = high, over = 5, crowned = true, mark = true, todo = true, now = true }, high)
        local pic, lv, b = P.picture, P.level, P.bubble
        t:ok(pic.x + high / 2 <= 0 and math.abs(pic.y - high / 2) < 0.01, high .. ": beside the bars, as high as the plate")
        t:ok(b and b > lv.size and lv.x > pic.x and lv.y < pic.y, high .. ": the level at its lower right corner, in a bubble")
        t:ok(lv.x + b / 2 <= 0.01 and lv.y - b / 2 >= -P.out - 0.01 and b < 0.75 * high, high .. ": the bubble not on the bars, and most of the picture is seen")
        t:ok(P.beyond and P.now.x > 0 and P.now.y < P.todo.y and P.mark.x < pic.x and P.mark.y > pic.y and P.mark.size == b, high .. ": the (o) at the other end under what to do, the raid mark at the upper left, as large as the bubble")
        t:near(P.wide, -(P.mark.x - P.mark.size / 2), 0.01, high .. ": all of it counted")
        local right = plan({ todo = true, count = 20 }, high)
        for _, has in ipairs({ { now = true }, { mark = true }, { now = true, mark = true }, { now = true, sign = true, small = true } }) do
            has.picture, has.todo, has.count = high, true, 20
            local O1 = plan(has, high)
            for what in pairs(has) do
                local alone = (what == "now" or what == "mark") and plan({ picture = high, [what] = true }, high)
                if alone then t:ok(alone[what].x == O1[what].x and alone[what].y == O1[what].y, high .. ": " .. what .. " stays as others come") end
            end
            t:ok(O1.level.x == lv.x and O1.level.y == lv.y and O1.todo.x == right.todo.x and O1.count.x == right.count.x and O1.far == right.far, high .. ": the level and the right side too")
            if has.small then t:ok(O1.sign.x < pic.x and O1.sign.y == lv.y, high .. ": a player's side at the lower left") end
        end
        t:ok(P.room == bare.room, high .. ": the room kept is the same with it")
        local U = plan({ picture = high, square = true, sign = true, now = true, mark = true, todo = true }, high)
        t:ok(U.picture.x <= pic.x and U.level.x + U.bubble / 2 <= 0.01 and U.level.y < lv.y, high .. ", a square one: its signs further out, and so the picture, for they never lie on the bars")
        local B = plan({ picture = high, big = true, mark = true, now = true }, high)
        t:ok(B.mark.size > B.now.size and B.mark.size <= Q.MARK_MOST and B.now.x == plan({ picture = high, now = true }, high).now.x and B.picture.x == pic.x, high .. ": a larger raid mark moves nothing else")
        t:near(B.wide, B.mark.size / 2 - B.mark.x, 0.01, high .. ": and is counted")
        local BL = plan({ picture = high, big = true, mark = true, over = 5, crowned = true }, high, false, true)
        t:ok(BL.mark.x - BL.mark.size / 2 >= -0.01, high .. ": under the plate not left of the row's beginning, past a dragon too")
        t:ok(U.sign.x < U.picture.x and math.abs(U.sign.y - U.picture.y) < 0.01, high .. ": an elite's sign in the middle of its left side")
        t:ok(-(U.sign.x - U.sign.size / 2) <= U.wide + 0.01, high .. ": counted too")
        local UL = plan({ picture = high, square = true, sign = true, mark = true }, high, false, true)
        t:ok(UL.sign.x - UL.sign.size / 2 >= -0.01, high .. ": under the plate nothing left of the row's beginning")
        local N = plan({ picture = high }, high, true)

        t:ok(N.picture and not N.level and not N.bubble, high .. ": the level in the name: no bubble")
        local L = plan({ picture = high, over = 5, mark = true, todo = true }, high, false, true)
        t:ok(L.picture.x - high / 2 - 5 >= 0 and L.picture.y + high / 2 <= Q.DO / 2 + 0.01, high .. ": under the plate: whole, and its top where the row's is")
        t:ok(L.mark.x < L.picture.x and L.mark.x - L.mark.size / 2 >= -0.01 and L.todo.x - L.todo.size / 2 > L.level.x + L.bubble / 2, high .. ": its signs round it, the rest of the row past it")
    end
end)

ns:Register("test", "nameplates: the quest signs stand clear of the share of threat, in every size (26.53.161)", function(t)
    kept(function(db)
        for _, size in ipairs(EVERY) do
            db.size, db.words, db.letters = size.key, size.mode or "above", size.letters
            local f = S.New(UIParent)
            S.Square(f, { level = 40, mine = 40, range = 8, class = "normal" })
            S.Target(f, true)
            S.Marks(f, { kind = "kill", label = "3/10" }, "route")
            local L, P = f.lay, f.square.plan
            if f.words then
                if f.all then t:near(P.todo.y, L.foot - L.health / 2, 0.01, size.label .. ": in line with the health bar, where the name is")
                else t:ok(P.todo.y - P.todo.size / 2 > L.foot - L.health / 2, size.label .. ": in line with the name") end
                t:eq(f.share:GetPoint(1), "RIGHT", size.label .. ": the share in its own bar")
                t:near(S.Past(f), S.PAST + P.far, 0.01, size.label .. ": nothing else there")
            else
                -- (Its letters are 9 high with the room over them; the digits themselves about 7.)
                local top = L.foot - (L.health + L.gap + L.threat / 2) + 3.5
                t:ok(P.todo.y - P.todo.size / 2 >= top - 0.01, size.label .. ": over the share")
                t:ok(S.Past(f) >= 3 + S.Column("share") and S.Past(f) >= S.PAST + P.far, size.label .. ": past both")
                t:near(f.shareAt, S.PAST + L.edge + P.now.x + P.now.size / 2 + 2, 0.01, size.label .. ": the share behind the (o)")
                S.Marks(f, { kind = "kill", label = "3/10" }, nil)
                t:eq(f.shareAt, 3, size.label .. ": no (o): at the end of its line")
            end
            S.Marks(f, nil, nil)
            t:ok(f.words == (size.words or false), size.label .. ": as chosen")
            t:near(S.Past(f), f.words and 0 or 3 + S.Column("share"), 0.01, size.label .. ": nothing wanted: the share alone")
            S.Target(f, false)
            t:eq(S.Past(f), 0, size.label .. ": not your target: nothing")
            S.all[f] = nil
            f:Hide()
        end
    end)
end)

ns:Register("test", "nameplates: the level in its three looks, and never a dark square (26.53.153)", function(t)
    kept(function()
        for _, size in ipairs(EVERY) do
            local L = S.Lay(size, 1, { threat = true, combo = true })
            t:near(L.side, L.above + L.under, 0.01, size.label .. ": as tall as the whole plate")
            local bare = S.Lay(size, 1, {})
            if size.words then t:near(bare.foot, bare.health, 0.01, "its level stands at the foot of what shows: its lines are high")
            else t:eq(bare.side, L.side, "with no threat and no points too: nothing jumps") end
            t:eq(S.Lay(size, 1, { casting = true }).side, bare.side, "nor while it casts")
        end
        with(Q, { Info = function() return 32, 32 end }, function()
            Q.Forget()
            local f = S.New(UIParent)
            local q = f.square
            local wide = f.name:GetWidth()
            local function put(level, class, mark) S.Square(f, { level = level, mine = 40, range = 8, class = class, mark = mark }) end
            put(42, "normal")
            t:ok(q.level:GetText() == "42" and not q.sign.pic:IsShown() and not q.mark:IsShown(), "a level alone")
            t:near((q.level:GetTextColor()), (Q.Color("yellow")), 0.01, "in its colour")
            t:ok(q.behind.level:IsShown() and not (q.behind.sign and q.behind.sign:IsShown()), "a shadow close behind it, and nothing else dark")
            local side = S.Side(f)
            put(46, "elite", 8)
            t:ok(q.sign.pic:IsShown() and q.mark:IsShown() and q.level:GetText() == "46" and S.Side(f) > side, "an elite with a mark: both, and it reaches further")
            t:near(f.name:GetWidth(), wide, 0.01, "the name has kept its room")
            S.Choose("level", "soft")
            t:ok(q.behind.level:IsShown() and q.behind.sign:IsShown() and q.behind.mark:IsShown(), "Soft circle: behind each, at once")
            S.Choose("level", "name")
            t:ok(not q.behind.level:IsShown() and not q.behind.sign:IsShown() and q.level:GetText() == "46" and q.sign.pic:IsShown(), "In the name: no patch, the sign still there")
            t:ok(f.name:GetWidth() < wide, "the name makes room for it")
            S.Choose("level", "plain")
            t:near(f.name:GetWidth(), wide, 0.01, "and back")
            put(-1, "worldboss")
            t:ok(q.skull:IsShown() and (q.level:GetText() or "") == "" and not q.mark:IsShown(), "a boss: the skull")
            S.Square(f, {})
            t:ok(not q.skull:IsShown() and (q.level:GetText() or "") == "" and not q.behind.level:IsShown(), "nothing known: nothing")
            S.all[f] = nil
            f:Hide()
        end)
        with(Q, { Info = function() end }, function()
            Q.Forget()
            local q = Q.New(UIParent)
            Q.Put(q, { level = 42, mine = 40, range = 8, class = "rareelite" })
            t:ok(q.sign.word:GetText() == "R+" and not q.sign.pic:IsShown(), "a client without the pictures: letters")
            q:Hide()
        end)
        Q.Forget()
    end)
end)

ns:Register("test", "nameplates: what to do with a mob stands at its right, and (o) only for your step (26.53.153)", function(t)
    kept(function()
        local f = S.New(UIParent)
        local q = f.square
        S.Square(f, { level = 40, mine = 40, range = 8, class = "normal" })
        S.Marks(f, { kind = "kill", label = "3/10" }, "route")
        t:ok(q.todo:IsShown() and q.count:GetText() == "3/10" and q.now.ring:IsShown(), "for your step: the sign, its count and the (o)")
        local bright = q.count:GetTextColor()
        S.Marks(f, { kind = "item", label = "2/6" }, nil)
        t:ok(q.todo:IsShown() and q.count:GetText() == "2/6" and not q.now.ring:IsShown(), "on your way: no (o)")
        t:ok((q.count:GetTextColor()) < bright, "and quieter")
        S.Marks(f, nil, "route")
        t:ok(not q.todo:IsShown() and (q.count:GetText() or "") == "" and q.now.ring:IsShown(), "somebody to talk to, with nothing counted: the (o)")
        S.Marks(f, nil, nil)
        t:ok(not q.todo:IsShown() and not q.now.ring:IsShown() and S.Past(f) == 0, "done: gone")
        t:eq(S.Side(f), S.Room(f), "and the left never knew of it")
        for kind in pairs(Q.TODO) do S.Marks(f, { kind = kind, label = "" }, nil); t:ok(q.todo:IsShown(), kind .. ": has a sign") end
        S.all[f] = nil
        f:Hide()
    end)
end)

ns:Register("test", "nameplates: the gap between the bars: clear, black or none; combo points stay apart (26.53.153)", function(t)
    local has = { threat = true, combo = true }
    for _, size in ipairs(EVERY) do
        for _, k in ipairs({ 0.53, 1, 1.8 }) do
            local L = S.Lay(size, k, has, nil, "none")
            t:ok(math.abs(L.threatY - L.health) < 0.001 and math.abs(L.comboY - L.threatY - L.threat) < 0.001, size.label .. ": none: bar on bar")
            local B, C = S.Lay(size, k, has, nil, "black"), S.Lay(size, k, has)
            t:ok(B.threatY == C.threatY and B.under == C.under and B.threatY > L.threatY, "black stands as clear does")
            t:near(S.Lay(size, k, { casting = true }, nil, "none").castY, -L.cast, 0.001, "the cast bar right on it too")
        end
    end
    kept(function()
        local f = S.New(UIParent)
        S.Combo(f, 2, 5, false)
        t:ok(not f.black:IsShown(), "Clear: nothing behind")
        S.Choose("gap", "black")
        t:ok(f.black:IsShown(), "Black: seen between them")
        S.Choose("gap", "none")
        t:ok(f.black:IsShown() and f.lay.gap == 0, "None: no gap, the points divided by black")
        local _, gap = S.DashWide(f.wide, 5, f.k)
        t:ok(gap > 0, "so you can count them")
        S.Choose("gap", "clear")
        t:ok(not f.black:IsShown() and f.lay.gap > 0, "and clear again")
        S.all[f] = nil
        f:Hide()
    end)
end)

ns:Register("test", "nameplates: a thin line where your finishing blow starts, on your target only (26.53.153)", function(t)
    t:eq(S.NotchShare(function(s) return s == "Execute" end), 0.20, "Execute")
    t:eq(S.NotchShare(function(s) return s == "Hammer of Wrath" end), 0.20, "Hammer of Wrath")
    t:eq(S.NotchShare(function() return false end), nil, "neither known: none")
    kept(function()
        with(S, { NotchShare = function() return 0.20 end }, function()
            local f = S.New(UIParent)
            t:ok(not f.notch:IsShown(), "not your target: none")
            S.Target(f, true)
            t:ok(f.notch:IsShown(), "your target: there")
            local _, _, _, x = f.notch:GetPoint(1)
            t:near(x, f.wide * 0.20, 1 / f.k + 0.01, "a fifth of the way, whatever its health is")
            S.Wide(f, 80)
            _, _, _, x = f.notch:GetPoint(1)
            t:near(x, 16, 1 / f.k + 0.01, "on a narrower plate too")
            S.Target(f, false)
            t:ok(not f.notch:IsShown(), "another target: gone")
            S.all[f] = nil
            f:Hide()
        end)
    end)
end)

-- (26.53.223) Words in the bars, in the place of the big size.
ns:Register("test", "nameplates: choices of before keep what they meant (26.53.223)", function(t)
    local function carried(own) S.Carry(own) return tostring(own.words) .. " " .. tostring(own.size) .. " " .. tostring(own.written) .. " " .. tostring(own.bigger) end
    t:eq(carried({}), "nil nil nil nil", "nothing chosen: Flow's first choice")
    t:eq(carried({ size = "big", written = "split" }), "numbers nil full nil", "the big size: numbers in the bars, split as amount, total and percent")
    t:eq(carried({ size = "321", written = "auto" }), "above 321 nil nil", "a thin size picked by hand: the words stay above")
    t:eq(carried({ bigger = true, written = "percent" }), "nil nil percent nil", "one size for everybody")
    t:eq(carried({ size = "432", words = "all", written = "amount" }), "all 432 amount nil", "chosen since: left alone")
    t:eq(carried(S.Carry({ size = "big", written = "both" })), "numbers nil full nil", "twice is as once")
end)

ns:Register("test", "nameplates: which numbers, by where the words stand (26.53.223)", function(t)
    local function says(...) local health, share = S.Words(...) return health .. (share and " +threat" or "") end
    t:eq(says("all", false, "numbers", "full"), "full +threat", "in the bars: everybody's threat too")
    t:eq(says("all", true, "numbers", "total"), "health +threat", "amount and total")
    t:ok(says("mine", false, "numbers", "full") == "" and says("none", true, "all", "full") == "", "whose is another choice")
    t:ok(says("all", true, "all", "full") == "full +threat" and says("all", false, "above", "full") == "full" and says("all", true, "above", "pair") == "both +threat", "what you ticked, wherever it stands")
    local WIDE = { full = 100, health = 80, both = 70, amount = 30, percent = 25, ends = 110, apart = 60 }
    local function room(what, wide) return BP.Shorter(what, wide, function(w) return WIDE[w] end) end
    t:ok(room("full", 100) == "full" and room("full", 99) == "both" and room("full", 69) == "amount" and room("full", 5) == "amount", "no room: the total goes first, then the percent")
    t:ok(room("health", 79) == "amount" and room("percent", 5) == "percent" and room("ends", 100) == "apart" and room("ends", 50) == "amount", "never another thing than was ticked")
    t:ok(BP.Without("full", "both") == "the total" and BP.Without("full", "amount") == "the total and the percent" and BP.Without("both", "amount") == "the percent"
        and BP.Without("health", "amount") == "the total" and BP.Without("percent", "percent") == nil and BP.Without("ends", "apart") == "the total", "and what went, in words")
    for _, l in ipairs({ "full", "health" }) do
        t:ok(S.Fitting(l, 1000, "above", nil, true) ~= l and S.Fitting(l, 1000, "above", nil, false) == l, "over thin bars the others' without the total: their names need the room")
    end
    for _, l in ipairs(S.LETTERS) do
        local d = S.Inside(l.size, false)
        t:ok(d.health == l.size + 3 and d.cast == l.size + 1 and d.threat == l.size and S.Inside(l.size, false) == d, l.label .. ": the bars as high as the letters need")
        local wide = S.WIDTH - 2 * S.INSET
        t:ok(S.Column(S.Fitting("full", wide, "numbers", l.size), l.size) <= wide, l.label .. ": the longest there can be fits a nameplate, 188K/188K (100%) or less of it")
    end
end)

ns:Register("test", "nameplates: numbers in the bars: health, threat and the spell each in its own (26.53.223)", function(t)
    kept(function(db)
        db.words = "numbers"
        local f = S.New(UIParent)
        local function at(text) local _, on = text:GetPoint(1); return on end
        f.tell = function(g) S.Health(g, nil, 1249, 2010) end
        S.Name(f, "Sample enemy")
        S.Square(f, { level = 42, mine = 40, range = 8, class = "normal" })
        S.Wide(f, 200)
        S.Threat(f, { mode = "pull", mine = 82, n = 1, vals = { 100 } }); f.tell(f)
        t:ok(f.words and f.what == "full" and f.nums.health:GetText() == "1.24K/2.01K (62%)" and at(f.nums.health) == f.health and not f.nums.percent:IsShown(), "all of its health in the health bar")
        t:ok(f.share:GetText() == "Threat 82%" and f.share:IsShown() and at(f.share) == f.bar, "its threat in the threat bar, your target or not")
        local r, g, b = f.share:GetTextColor()
        t:ok(r > 0.99 and g > 0.99 and b > 0.99, "in white, whatever the bar's colour is")
        t:ok(at(f.name) == f and at(f.square.level) == f and f.square.look == "name", "the level and the name over them")
        S.Threat(f, { mode = "hold", mine = 100, n = 2, vals = { 20, 82 } })
        t:eq(f.share:GetText(), "Threat 100%", "while you tank: yours, as your line is long")
        local now = GetTime() * 1000
        S.Cast(f, { name = ("A spell with a very long name "):rep(3), start = now, finish = now + 1800, locked = false })
        t:ok(f.name:IsShown() and at(f.spell) == f.cast and at(f.right) == f.cast and f.right:GetText() == "1.8s", "casting: the spell at the left of its bar, the seconds at the right; the name stays")
        t:ok(f.spell:GetWidth() + f.right:GetWidth() + 2 * S.INSET <= f.wide + 0.01 and f.right:GetWidth() >= S.Column("secsIn", f.font) - 0.01, "a long one is cut, never its seconds")
        S.CastOver(f)
        S.Wide(f, 60); f.tell(f)
        t:ok(f.what ~= "full" and S.Column(f.what, f.font) <= 60 - 2 * S.INSET or f.what == "percent", "a narrow plate: less of it, never cut")
        S.Wide(f, S.WIDTH)
        db.letters = "large"; S.Again()
        t:ok(f.font == 12 and f.lay.health > f.lay.threat and math.abs(f.lay.health - 15) <= 1 / f.k, "large letters: higher bars")
        db.numbers = "none"; S.Again(); S.Threat(f, { mode = "pull", mine = 82, n = 1, vals = { 100 } })
        t:ok(not f.nums.health:IsShown(), "no numbers: no health")
        t:eq(f.share:GetText() or "", "", "no numbers: no threat")
        S.all[f] = nil
        f:Hide()
    end)
end)

ns:Register("test", "nameplates: health in its bar: the name has its line to itself, the spell stands in its place, the rest are thin lines (26.53.260)", function(t)
    kept(function(db)
        db.words, db.numbers, db.written = "health", "all", "full"
        local f = S.New(UIParent)
        local function at(text) local point, on, _, x = text:GetPoint(1); return on, x, point end
        f.tell = function(g) S.Health(g, nil, 1249, 2010) end
        S.Wide(f, 200)
        S.Square(f, { level = 42, mine = 40, range = 8, class = "normal" })
        S.Name(f, "Syndicate Shadow Mage")
        S.Threat(f, { mode = "pull", mine = 82, n = 1, vals = { 100 } }); f.tell(f)
        t:ok(at(f.nums.health) == f.health and f.nums.health:GetText() == "1.24K/2.01K (62%)", "all of its health, in the health bar")
        t:ok(at(f.name) == f and at(f.square.level) == f and math.abs(f.name:GetWidth() + Q.Wide("42", f.font) + 2 - f.wide) < 0.1, "the level and the name over it, with all of that line")
        for _, l in ipairs(S.LETTERS) do
            db.letters = l.key; S.Again()
            t:ok(f.lay.health >= l.size + 2 and f.lay.threat < 6 and f.lay.cast < 6 and f.font == l.size, l.label .. ": the health bar as high as its letters need, the others thin")
        end
        db.letters = nil; S.Again()
        S.Target(f, false)
        t:ok(not f.share:IsShown(), "no threat in numbers on the others'")
        S.Target(f, true)
        t:ok(f.share:IsShown() and at(f.share) == f.bar and select(3, at(f.share)) == "LEFT" and select(2, at(f.share)) > 0, "your target's beside its line, nothing taken from the name")
        local now = GetTime() * 1000
        S.Cast(f, { name = "Frostbolt", start = now, finish = now + 1800, locked = false })
        t:ok(f.cast:IsShown() and not f.name:IsShown() and f.spell:IsShown() and at(f.spell) == f, "casting: the spell in the name's place")
        t:ok(at(f.right) == f and select(3, at(f.right)) == "BOTTOMRIGHT" and f.spell:GetWidth() + f.right:GetWidth() <= f.name:GetWidth(), "its seconds at the line's end, neither on the other")
        t:ok(f.nums.health:IsShown() and at(f.nums.health) == f.health, "its health stays")
        S.CastOver(f)
        t:ok(f.name:IsShown() and not f.spell:IsShown(), "over: the name again")
        db.words = "above"; S.Again(); f.tell(f)
        t:ok(at(f.nums.health) == f and not f.solo, "above again: over the bars")
        S.all[f] = nil
        f:Hide()
    end)
end)

ns:Register("test", "nameplates: everything in the bars: the level and name at the left of the health bar, a short number at its right (26.53.223)", function(t)
    kept(function(db)
        db.words, db.level = "all", "soft"
        local f = S.New(UIParent)
        local function at(text) local _, on, _, x = text:GetPoint(1); return on, x end
        f.tell = function(g) S.Health(g, nil, 1249, 2010) end
        S.Name(f, ("A long name "):rep(5))
        S.Square(f, { level = 42, mine = 40, range = 8, class = "normal" })
        f.tell(f)
        t:ok(f.what == "" and not f.nums.health:IsShown() and f.name:GetWidth() <= f.wide - S.INSET and f.less, "a name that long: no number, all the room is its own, and the page says so")
        S.Name(f, "Boar")
        local on, x = at(f.name)
        t:ok(on == f.health and at(f.square.level) == f.health and f.square.look == "name" and f.square.level:GetText() == "42", "both in the health bar, whatever you chose for the level")
        t:near((f.square.level:GetTextColor()), (Q.Color("yellow")), 0.01, "the level still coloured by how hard it is")
        t:ok(f.nums.health:GetText() == "1.24K" and x + f.name:GetWidth() + S.Column("amount", f.font) <= f.wide - S.INSET + 0.01, "a short one: the amount, clear of it")
        t:near(f.lay.above, 0, 0.01, "nothing kept over the bars")
        db.written = "percent"; S.Again()
        t:ok(f.nums.percent:GetText() == "62%" and f.nums.percent:IsShown() and not f.nums.health:IsShown(), "or the percent")
        db.words = "above"; S.Again()
        t:ok(at(f.name) == f and not f.words and not f.all, "above again: over the bars")
        S.all[f] = nil
        f:Hide()
    end)
end)

ns:Register("test", "nameplates: a hidden share or health goes into the bar untouched, or is left out (26.53.223)", function(t)
    local TB, NU = ns.plateThreat.bar, ns.numbers
    local got = {}
    kept(function(db)
        db.words = "numbers"
        local f = S.New(UIParent)
        with(TB, { Hidden = hidden, Give = function(_, v, _, form) got.v, got.form = v, form return true end }, function()
            S.Threat(f, { mode = "pull", mine = HID, n = 1, vals = { 100 } })
            t:ok(rawequal(got.v, HID) and got.form == "Threat %d%%", "yours: handed on, with its word")
            got.v, got.form = nil, nil
            S.Threat(f, { mode = "hold", mine = 100, n = 2, vals = { HID, HID } })
            t:ok(got.v == nil and f.share:GetText() == "Threat 100%", "while you tank: yours is no secret, and theirs is only drawn")
        end)
        S.all[f] = nil
        f:Hide()
    end)
    local text = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local stats, why = NU.stats, NU.why
    NU.stats = { written = 0, refused = 0 }
    local ok, err = pcall(function()
        t:ok(NU.Both(text, nil, 1249, 2010, true) and text:GetText() == "1.24K/2.01K (62%)", "all of it")
        NU.Forget()
        with(NU, { Hidden = hidden, Game = function(n) if hidden(n) then return "7.77K" end return NU.Short(n) end, GameConfig = function() return {} end, GamePercent = function() error("not allowed") end }, function()
            t:ok(NU.Both(text, "target", HID, HID, true) and text:GetText() == "7.77K/7.77K", "no percent given: the amount and the total")
        end)
    end)
    NU.Forget()
    NU.stats, NU.why = stats, why
    text:Hide()
    if not ok then error(err, 0) end
end)

ns:Register("test", "nameplates: the raid mark is drawn once, by Flow or by the game, hidden or not (26.53.147)", function(t)
    kept(function(db)
        db.on = true
        local plate, uf = madeUp()
        local its, list = uf.RaidTargetFrame, uf.AurasFrame.BuffListFrame
        local wears, refuse
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            MarkOf = function() return wears end, Kind = function() return 20, "normal" end }, function()
            with(Q, { Hidden = hidden, Cell = function() if refuse then error("not allowed") end end }, function()
                O.Take("player")
                local f = O.Of(plate)
                local q, rec = f.square, O._mine[plate]
                local heard = rec.ev:GetScript("OnEvent")
                t:ok(its:GetAlpha() == 0 and not q.mark:IsShown() and not f.low, "no mark: the level alone")
                local p, on, to = list:GetPoint(1)
                t:ok(p == "RIGHT" and on == f.left and to == "LEFT", "the enemy's own buffs hang on the end of Flow's signs")
                local _, _, _, short = f.left:GetPoint(1)
                wears = 8; its:Show(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(q.mark:IsShown() and its:GetAlpha() == 0, "a mark: Flow's, the game's can't be seen")
                local _, _, _, far = f.left:GetPoint(1)
                t:ok(far < short, "and the buffs go on by its room, with nothing of the game's measured")
                wears = HID; heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(q.cell:IsShown() and not q.mark:IsShown() and its:GetAlpha() == 0, "one whose number is hidden: handed on")
                its:Hide(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(not q.cell:IsShown(), "hidden, and the game shows none: none")
                its:Show(); refuse = true; heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(Q.refused and not q.cell:IsShown() and its:GetAlpha() == 1 and f.low, "refused: the game's own mark, and Flow's signs under the plate")
                O.Look(plate)
                t:eq(its:GetAlpha(), 1, "and it stays seen")
                wears = nil; its:Hide(); heard(rec.ev, "RAID_TARGET_UPDATE")
                t:ok(not f.low and its:GetAlpha() == 0, "gone: at the left again")
                O.Give(plate)
                local _, was, _, back = list:GetPoint(1)
                t:ok(its:GetAlpha() == 1 and was == uf.ClassificationFrame and math.abs(back + 5) < 0.01, "given back: the game's mark and its buffs as they were")
            end)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: your target's picture, still, moving, or the still one where the game won't (26.53.147)", function(t)
    kept(function(db)
        local drew, may = {}, true
        with(Q, { Portrait = function(_, unit) drew[#drew + 1] = "still " .. unit end, Seen = function() return true end, Info = function() return 80, 80, "file", 0, 1, 0, 1 end,
            Model = function(_, unit) if may == nil then error("not allowed") end drew[#drew + 1] = "moving " .. unit return may end }, function()
            Q.Forget()
            local f = S.New(UIParent)
            f.unit = "player"
            S.Square(f, { level = 42, mine = 40, range = 8, class = "elite" })
            local room = S.Side(f)
            S.Target(f, true)
            t:ok(not f.picture and #drew == 0, "None: nothing made")
            db.picture = "still"
            S.Picture(f)
            t:ok(f.picture.shows == "still" and drew[1] == "still player" and f.picture:IsShown(), "still")
            t:ok(f.picture.ring:IsShown() and not f.square.sign.pic:IsShown(), "in the gold dragon frame, which says elite: no sign for it")
            t:near(f.picture:GetWidth(), f.lay.side, 0.01, "as tall as the plate")
            t:ok(S.Side(f) > f.lay.side, "the left reaches past it")
            local q = f.square
            t:ok(q.disc:IsShown() and q.rim:IsShown() and q.rim:GetWidth() > q.disc:GetWidth() and q.level:GetText() == "42" and not q.behind.level:IsShown(), "its level in a round bubble with a thin edge")
            t:near((q.level:GetTextColor()), (Q.Color("yellow")), 0.01, "in the colour it always has")
            S.Square(f, { level = -1, mine = 40, range = 8, class = "normal" })
            t:ok(q.disc:IsShown() and q.skull:IsShown() and not f.picture.ring:IsShown() and f.picture.edge:IsShown(), "a skull stands in it too; no dragon: a thin ring round the picture")
            S.Square(f, { level = 42, mine = 40, range = 8, class = "elite" })
            t:ok(f.picture.ring:IsShown() and not f.picture.edge:IsShown(), "and the dragon instead of it again")
            db.level = "name"; S.Place(f)
            t:ok(not q.disc:IsShown() and not q.rim:IsShown(), "Level in the name: no bubble")
            db.level = nil; S.Place(f)
            db.picture = "moving"
            S.Picture(f)
            t:ok(f.picture.shows == "moving" and drew[2] == "moving player" and not f.picture.still:IsShown(), "moving")
            local p = f.picture
            local function filled(region, msg)
                local _, on = region:GetPoint(1)
                local _, to, _, x, y = p.ground:GetPoint(1)
                t:ok(on == p.ground and to == p, msg)
                t:near(x, p.line, 0.001, msg .. ": but for its line"); t:near(y, -p.line, 0.001, msg .. ", above too")
            end
            local function square(msg)
                t:ok(p.square and p.ground:IsShown() and p.edge:IsShown() and p.edge:GetTexture() ~= nil and not p.ring:IsShown() and not f.framed, msg .. ": a square with its thin line, no dragon round it")
                t:near(p:GetWidth(), f.lay.side, 0.01, msg .. ": as large as the round one"); t:near(p:GetHeight(), f.lay.side, 0.01, msg .. ": and as high")
                t:near((p.edge:GetVertexColor()), (Q.Color("yellow")), 0.02, msg .. ": the line in its level's colour")
                t:ok(q.sign.pic:IsShown() and q.plan.sign.x < q.plan.picture.x and q.plan.level.x > q.plan.picture.x, msg .. ": an elite's small sign at the left, the level at the right")
            end
            square("moving")
            filled(p.model, "the model fills it")
            t:ok(q.disc:IsShown() and q.top:GetFrameLevel() > p.model:GetFrameLevel(), "the same bubble and the sign in front of it")
            may = nil
            S.Picture(f)
            t:ok(f.picture.shows == "still" and f.picture.still:IsShown() and not f.picture.model:IsShown(), "the game won't: the still one")
            square("the still one in its place")
            filled(p.still, "the still one fills it")
            may = false
            S.Picture(f)
            t:eq(f.picture.shows, "still", "or says it can't: the same")
            db.picture = "still"; S.Picture(f)
            t:ok(not p.square and not p.ground:IsShown() and p.ring:IsShown() and not p.edge:IsShown() and not q.sign.pic:IsShown() and select(2, p.still:GetPoint(1)) == p, "Still chosen again: round, in the dragon")
            db.picture = "moving"; S.Picture(f)
            S.Target(f, false)
            t:ok(not f.picture:IsShown() and f.picture.shows == nil and S.Side(f) == room, "not your target any more: none")
            t:ok(not q.disc:IsShown() and q.behind.level:IsShown() and q.sign.pic:IsShown(), "and the level stands as on every other")
            S.all[f] = nil
            f:Hide()
        end)
    end)
end)

ns:Register("test", "nameplates: the ring round your target's picture has its level's colour, whatever changes (26.53.164)", function(t)
    for _, kind in ipairs({ "still", "moving" }) do kept(function(db)
        db.picture = kind
        with(Q, { Portrait = function() end, Seen = function() return true end, Model = function() return true end, Info = function() return 80, 80, "file", 0, 1, 0, 1 end }, function()
            Q.Forget()
            local f = S.New(UIParent)
            local q = f.square
            f.unit = "player"
            local function is(tone, msg)
                msg = kind .. ", " .. msg
                local r, g, b = f.picture.edge:GetVertexColor()
                local r2, g2, b2 = Q.Color(tone)
                t:ok(f.picture.edge:IsShown() and math.abs(r - r2) + math.abs(g - g2) + math.abs(b - b2) < 0.02, msg .. ": " .. tone)
                if q.text ~= "skull" and q.text ~= "" then t:near((select(2, q.level:GetTextColor())), g, 0.01, msg .. ": as its number") end
            end
            local function put(level, mine, class) S.Square(f, { level = level, mine = mine, range = 8, class = class or "normal" }) end
            put(36, 40); S.Target(f, true)
            is("green", "targeted, with its signs put before there was a picture")
            put(43, 40); is("orange", "its level changed")
            put(43, 41); is("yellow", "you went up a level")
            put(43, 52); is("grey", "and many")
            put(-1, 40); is("red", "a skull")
            put(nil, 40); is("plain", "a level the game hides")
            put(47, 40, "elite")
            if kind == "still" then t:ok(f.picture.ring:IsShown() and not f.picture.edge:IsShown(), "an elite: the dragon, and no ring in it")
            else t:ok(not f.picture.ring:IsShown() and q.sign.pic:IsShown(), "an elite, moving: its small sign, no dragon"); is("red", "and the line still has the colour") end
            put(47, 40); is("red", "the next target is none")
            t:eq(f.picture.shows, kind, "the picture that was asked for")
            S.Target(f, false); put(36, 40); S.Target(f, true)
            is("green", "another target on the same nameplate")
            S.all[f] = nil
            f:Hide()
        end)
        Q.Forget()
    end) end
end)

ns:Register("test", "nameplates: on your target's picture the (o) and the raid mark each keep their place, and nothing else moves (26.53.253)", function(t)
    kept(function(db)
        db.picture, db.level, db.words, db.numbers, db.written = "still", "name", "numbers", "all", "full"
        with(Q, { Portrait = function() end, Seen = function() return true end, Model = function() return true end, Info = function() return 80, 79, "file", 0, 1, 0, 1 end, Hidden = hidden, Cell = function() end }, function()
            Q.Forget()
            for _, class in ipairs({ "normal", "elite" }) do
                local f = S.New(UIParent)
                local q = f.square
                f.unit = "player"
                S.Edge(f, "far")
                local function put(mark) S.Square(f, { level = 42, mine = 40, range = 8, class = class, mark = mark }) end
                local function spot(r) local _, _, _, x, y = r:GetPoint(1); return string.format("%.2f %.2f", x, y) end
                local function rest() return table.concat({ spot(q.todo), spot(q.count), spot(f.name), spot(f.far), f.lay.side, S.Past(f) }, "|") end
                put(); S.Marks(f, { kind = "kill", label = "3/10" }, "route")
                local was, at = rest(), spot(q.now.ring)
                put(8)
                t:ok(q.now.ring:IsShown() and q.mark:IsShown() and spot(q.now.ring) == at and rest() == was, class .. ", not your target: a raid mark comes, the (o) stays")
                put()
                S.Target(f, true)
                t:ok(q.now.ring:IsShown() and spot(q.now.ring) == at and select(2, q.now.ring:GetPoint(1)) == q.right, class .. ", targeted: the (o) where it was, under what to do")
                t:eq(rest(), was, class .. ": nothing else moved")
                local side = f.picture:GetWidth()
                local still = spot(q.now.ring) .. spot(f.picture) .. f.picture:GetWidth()
                db.picture = "moving"; S.Picture(f)
                t:ok(f.picture.shows == "moving" and f.picture:GetWidth() .. rest() == side .. was, class .. ": Moving, as large, and the bars and words as with Still")
                db.picture = "still"; S.Picture(f)
                put(8)
                t:ok(q.mark:IsShown() and q.now.ring:IsShown() and spot(q.now.ring) .. spot(f.picture) .. f.picture:GetWidth() == still and rest() == was, class .. ", a raid mark comes: at the other corner, and the (o) stays")
                t:ok(q.plan.mark.x < q.plan.picture.x and q.plan.mark.y > q.plan.picture.y and q.plan.mark.size > q.plan.now.size, class .. ": the upper left, larger than the rest")
                put(HID)
                t:ok(q.cell:IsShown() and not q.mark:IsShown() and q.now.ring:IsShown(), class .. ": one whose number is hidden too")
                put(); S.Marks(f, { kind = "item", label = "2/6" }, nil)
                t:ok(not q.now.ring:IsShown() and not q.mark:IsShown(), class .. ": not for your step, no mark: neither")
                S.Marks(f, nil, "route"); S.Target(f, false)
                t:ok(q.now.ring:IsShown() and spot(q.now.ring) == at, class .. ", not your target any more: where it was")
                S.all[f] = nil

                f:Hide()
            end
        end)
        Q.Forget()
    end)
end)

ns:Register("test", "nameplates: an elite's sign beside the bars turns into the dragon round its picture, and nothing else moves (26.53.164)", function(t)
    kept(function(db)
        db.picture, db.level, db.words, db.numbers, db.written = "still", "name", "numbers", "all", "full"
        with(Q, { Portrait = function() end, Info = function() return 80, 79, "file", 0, 1, 0, 1 end }, function()
            Q.Forget()
            for _, class in ipairs({ "elite", "rare", "rareelite" }) do
                local f = S.New(UIParent)
                local q = f.square
                f.unit = "player"
                S.Name(f, "Sample enemy")
                S.Square(f, { level = 42, mine = 40, range = 8, class = class })
                S.Marks(f, { kind = "kill", label = "3/10" }, "route")
                local function where(region) local _, _, _, x, y = region:GetPoint(1); return string.format("%.2f %.2f", x, y) end
                local function rest() return table.concat({ where(q), where(q.right), where(q.todo), where(f.name), where(q.level), f.lay.side, f.lay.foot, f:GetHeight(), f.what, S.Past(f) }, "|") end
                local sign, was = q.plan.sign, rest()
                t:ok(q.sign.pic:IsShown() and sign and math.abs(sign.x + sign.size / 2) < 0.01 and sign.y - sign.size / 2 > -1.01, class .. ": its sign right beside the bars, on their foot")
                t:ok(not q.disc:IsShown() and q.level:GetText() == "42", class .. ": no bubble, the level before the name")
                S.Target(f, true)
                t:ok(f.picture.ring:IsShown() and not q.sign.pic:IsShown() and not f.picture.edge:IsShown() and not q.disc:IsShown(), class .. ", targeted: the dragon round the picture in its place")
                t:eq(rest(), was, class .. ": the rest stands where it did")
                S.Target(f, false)
                t:ok(q.sign.pic:IsShown() and not f.picture:IsShown() and rest() == was, class .. ", not any more: the sign again")
                S.all[f] = nil
                f:Hide()
            end
        end)
        Q.Forget()
    end)
end)

ns:Register("test", "nameplates: buffs the game won't have moved: the signs make way, and nothing else is lost (26.53.153)", function(t)
    kept(function(db)
        db.on = true
        local plate, uf = madeUp()
        local list = uf.AurasFrame.BuffListFrame
        list.GetPoint = function() error("Can't measure restricted regions") end
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            MarkOf = function() return nil end, Kind = function() return 20, "elite" end }, function()
            O.Take("player")
            local f = O.Of(plate)
            t:ok(f and not O.stuck and O._mine[plate].beside == list, "one that can't be measured is placed all the same: Flow never asks where it is")
            O.Give(plate)
            list.SetPoint = function() error("not allowed") end
            O.Take("player")
            f = O.Of(plate)
            t:ok(f and O.stuck and f.low and f.square.level:GetText() == "20", "placing refused too: Flow's plate is drawn, its signs under it")
            t:eq(S.Side(f), 0, "so nothing of Flow's is where the buffs are")
            t:ok(table.concat(O.Lines(), " "):find("not allowed", 1, true), "and the diagnostics say why")
            O.Give(plate)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: what holds an enemy stands past the quest signs, and goes back as it was (26.53.161)", function(t)
    kept(function(db)
        db.on = true
        local plate, uf = madeUp()
        local a = uf.AurasFrame
        for _, key in ipairs(O.HELD) do
            a[key] = CreateFrame("Frame", nil, a)
            a[key]:SetPoint("LEFT", uf.HealthBarsContainer, "RIGHT", 5, 0)
        end
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            MarkOf = function() return nil end, Kind = function() return 20, "normal" end }, function()
            O.Take("player")
            local f = O.Of(plate)
            local held = a.CrowdControlListFrame
            local p, on, to = held:GetPoint(1)
            t:ok(p == "LEFT" and on == f.far and to == "RIGHT" and not f.low, "it hangs on the end of Flow's right side")
            local function ends() return select(4, f.left:GetPoint(1)), (select(4, f.far:GetPoint(1))) end
            local l1, r1 = ends()
            S.Marks(f, { kind = "item", label = "1/5" }, nil)
            local l2, r2 = ends()
            t:ok(r2 > r1 and l2 == l1, "a quest sign comes: it goes outwards, and the left stays")
            S.Square(f, { level = 20, mine = 40, range = 8, class = "normal", mark = 8 })
            local l3, r3 = ends()
            t:ok(l3 < l2 and r3 == r2, "a raid mark comes: the left alone")
            local badge = CreateFrame("Frame", nil, plate)
            ns.plateThreat.PlaceBadge(badge, plate)
            t:eq(select(2, badge:GetPoint(1)), f.far, "the threat as a number at the side, if you chose that: past them too")
            O.Give(plate)
            for _, key in ipairs(O.HELD) do
                local q1, was, q2, x = a[key]:GetPoint(1)
                t:ok(q1 == "LEFT" and was == uf.HealthBarsContainer and q2 == "RIGHT" and math.abs(x - 5) < 0.01, key .. ": back as the game has it")
            end
            ns.plateThreat.PlaceBadge(badge, plate)
            t:eq(select(2, badge:GetPoint(1)), plate, "and the number beside the game's plate again")
            badge:Hide()
            held.SetPoint = function() error("not allowed") end
            O.Take("player")
            f = O.Of(plate)
            t:ok(f and f.low and O.stuck, "the game won't have it moved: Flow's make way, and the plate is still drawn")
            O.Give(plate)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: one left to the game says what it was and why (26.53.153)", function(t)
    kept(function(db)
        db.on = true
        local plate, uf = madeUp()
        with(O, { PlateOf = function() return plate end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            Kind = function() return -1, "worldboss" end }, function()
            uf.name.IsProtected = function() return true end
            O.Take("player")
            t:eq(O.stats.left["its name is protected (worldboss, a skull for its level)"], 1, "protected")
            uf.HealthBarsContainer = false
            O.Take("player")
            t:eq(O.stats.left["its health bar isn't where Flow looks (worldboss, a skull for its level)"], 1, "not there")
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: a self-test starts with none of your counts, and leaves them as they were (26.53.153)", function(t)
    local A, NU = ns.testAside, ns.numbers
    local o, q, n, w = O.stats, Q.stats, NU.stats, S.wrote
    A.Take()
    local ok, err = pcall(function()
        t:ok(O.stats ~= o and O.stats.drawn == 0 and next(O.stats.left) == nil, "nameplates drawn, and left to the game: none at the start")
        t:ok(Q.stats ~= q and Q.stats.still == 0 and Q.stats.moving == 0, "pictures")
        t:ok(NU.stats ~= n and NU.stats.written == 0 and S.wrote == 0, "hidden numbers")
        O.stats.left["made up"], O.stuck, Q.refused, S.wrote = 1, "made up", "made up", 7
    end)
    A.Back()
    t:ok(ok, tostring(err))
    t:ok(O.stats == o and Q.stats == q and NU.stats == n and S.wrote == w and O.stuck ~= "made up" and Q.refused ~= "made up", "and back as they were")
end)

-- The window open with your choices put aside, the game's pictures stood in for. fn(f, db, click): click(key, option) is a click on a choice.
local function samples(t, fn)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    kept(function(db)
        with(Q, { Portrait = function() end, Model = function() return true end, Seen = function() return true end, Info = function() return 32, 32 end }, function()
            Q.Forget()
            ns.editPanes.Show("plates")
            X.at = X.SECS; X.Race()                  -- (as their race ends)
            fn(X.page, db, function(key, option)
                local c = X.page.lines:Find(key, option)
                t:ok(c ~= nil, "there: " .. key .. " " .. tostring(option or ""))
                if c then t:runs("a click on " .. key .. " " .. tostring(option or ""), c:GetScript("OnClick"), c) end
            end)
            ns.editPanes.Close()
        end)
    end)
    Q.Forget()
    back()
end
local function yours(f) for _, p in ipairs(f.plates) do if p.unit then return p end end end

ns:Register("test", "nameplates: the samples: threat fine, close and lost, your target with its picture, an elite, one casting beside a neutral one, and players of both sides", function(t)
    local cast
    samples(t, function(f)
        local X = ns.plateThreat.sample
        t:eq(#f.plates, 13, "no more than thirteen")
        local modes = {}
        for i, p in ipairs(f.plates) do
            local row = X.ROWS[i]
            local mode = row.race and row.race.turn and row.race.turn.mode or row.mode or row.who or "none"        -- (how it ends)
            modes[mode] = (modes[mode] or 0) + 1
            t:ok((select(3, X.At(i)) ~= nil) == (X.HEADS[i] ~= nil), "a heading where there's room for one: sample " .. i)
            local _, on, _, x = p.says:GetPoint(1)
            t:ok(on == p and x > S.Past(p), "its words past all that stands beside it: sample " .. i)
        end
        local function at(i) return (X.At(i)) end
        for i, before in pairs({ [9] = 4, [10] = 8, [11] = 10 }) do
            local gap = at(i) - at(before) - f.plates[before].wide
            t:ok(gap > f.plates[i].square.room and gap < 34 and select(2, X.At(i)) == select(2, X.At(4)) and not S.Casting(f.plates[i]), "close beside the one before, and its level clear of it: sample " .. i)
        end
        t:ok(at(9) + f.plates[9].wide < at(8) - S.Side(f.plates[8]) and at(11) + X.ROOM + f.plates[11].wide < X.W, "clear of the players and their crests, and inside the window")
        t:ok(select(2, X.At(12)) > select(2, X.At(11)) and at(13) + X.ROOM - S.Side(f.plates[13]) > at(12) + X.ROOM + f.plates[12].wide and at(13) + X.ROOM + f.plates[13].wide < X.W,
            "two players as your target under them, each picture clear of the other, and inside the window")
        t:ok(f.plates[12].picture.shows == "still" and f.plates[13].picture.shows == "still" and f.plates[13].square.index == 7, "both with a picture, one with a raid mark")
        t:ok(select(2, X.At(13)) + 20 < f:GetHeight() - f.note:GetStringHeight() - 14, "and over the line of words at the foot")
        t:ok(modes.hold == 2 and modes.lost == 1 and modes.pull == 2 and modes.onyou == 1 and modes.friend == 3 and modes.foe == 2, "tanking and not: fine, close, lost; and players")
        local function named(i) local r, g, b = f.plates[i].name:GetTextColor(); return r > b + 0.2 and g > b + 0.2 and "yellow" or r > g + 0.2 and "red" or b > r + 0.2 and "blue" or "another" end
        t:ok(named(1) == "red" and named(9) == "yellow" and named(8) == "blue" and named(10) == "red" and named(11) == "blue", "each name says whose side: an enemy, a neutral one, your side, the other flagged, and not")
        local target = yours(f)
        t:ok(target.target and target.picture and target.picture.shows == "still" and target.notch:IsShown() and target.dots:IsShown(), "your target: its picture, a finisher ready, where a finishing blow starts")
        cast = f.plates[4]
        local first = f.plates[1]
        t:ok(S.Casting(cast) and cast.square.text == "42", "one of the two casts all the time")
        t:ok(first.square.index == 8 and first.todo.kind == "kill" and first.now, "one with a raid mark and a quest's sign")
        t:ok(not S.Casting(target), "nobody else does")
    end)
    t:ok(not S.Casting(cast), "closed: nothing goes on running")
end)

ns:Register("test", "nameplates: without a picture the level stands on the name's line and its sign right under it, in every arrangement (26.53.274)", function(t)
    kept(function(db)
        db.level, db.numbers = "plain", "all"
        for _, mode in ipairs(S.MODES) do
            db.words = mode.key
            local f = S.New(UIParent)
            S.Name(f, "Sample enemy")
            S.Square(f, { level = 42, mine = 40, range = 8, class = "elite", mark = 8 }); S.Marks(f, nil, "route")
            local q, L = f.square, f.lay
            local P = q.plan
            if q.look ~= "name" then
                -- (q hangs at the bars' foot.)
                local half = S.Px((f.sized.line or S.NAME), f.k) / 2
                t:near(P.level.y, L.foot - L.nameY + half, 0.01, mode.label .. ": the level in line with the name")
                t:near(-(P.level.x) - ns.plateSquare.Wide("42", f.font) / 2, 0, 0.01, mode.label .. ": right beside it")
                t:ok(P.level.y > P.sign.y and P.mark.x < P.sign.x and P.beyond, mode.label .. ": the sign under it, the mark outward, the (o) at the other end")
                local sign, now = P.sign.y, P.now.y
                S.Cast(f, { name = "Shadow Bolt", start = GetTime() * 1000, finish = GetTime() * 1000 + 9000 })
                t:near(q.plan.level.y, f.lay.foot - f.lay.nameY + half, 0.01, mode.label .. ", casting: still in line with the name or the spell")
                t:ok(q.plan.sign.y == sign and q.plan.now.y == now, mode.label .. ": and the signs where they were")
                S.CastOver(f)
            end
            t:near(P.sign.y + P.sign.size / 2, L.foot, 1, mode.label .. ": the sign beside the bars, from their top")
            S.all[f] = nil
            f:Hide()
        end
    end)
end)

ns:Register("test", "nameplates: a raid mark stays as strong as ever on one that's faded, and it's larger than the other signs (26.53.268)", function(t)
    kept(function()
        local f = S.New(UIParent)
        local q = f.square
        S.Square(f, { level = 42, mine = 40, range = 8, class = "normal", mark = 8 }); S.Marks(f, nil, "route")
        f:SetAlpha(0.4)
        t:near(q.marked:GetEffectiveAlpha(), UIParent:GetEffectiveAlpha() > 0 and 1 or 0, 0.01, "the mark")
        t:near(q.top:GetEffectiveAlpha(), 0.4 * UIParent:GetEffectiveAlpha(), 0.01, "the rest of it fades as ever")
        t:ok(q.mark:GetParent() == q.marked and q.cell:GetParent() == q.marked, "one whose number is hidden too")
        t:ok(q.mark:GetWidth() > q.now.ring:GetWidth(), "larger than the rest")
        f:Hide()
        t:ok(not q.mark:IsVisible(), "gone with the nameplate")
        S.all[f] = nil
        local u = S.New(UIParent, 1, { power = true })
        t:ok(not u.square.marked:IsIgnoringParentAlpha(), "a unit frame's fades with it")
        S.all[u] = nil
        u:Hide()
    end)
end)

ns:Register("test", "click: Level and Gap show on every sample at once (26.53.153)", function(t)
    samples(t, function(f, _, click)
        for _, d in ipairs(S.LEVELS) do
            click("level", d.key)
            t:ok(f.plates[1].square.look == d.key and f.plates[6].square.look == d.key, d.label .. ": on every one")
        end
        for _, d in ipairs(S.GAPS) do
            click("gap", d.key)
            t:ok(f.plates[1].black:IsShown() == (d.key ~= "clear"), d.label .. ": on every one")
        end
    end)
end)

ns:Register("test", "click: Health as shows on every sample that has numbers, its words where they fit (26.53.156)", function(t)
    samples(t, function(f, db, click)
        local mine, other = f.plates[5], f.plates[7]
        local function says(p) return (p.nums.health:IsShown() and p.nums.health:GetText() or "") .. "|" .. (p.nums.percent:IsShown() and p.nums.percent:GetText() or "") end
        -- (The three ticks, one click at a time. In words by what there's room for: letters are as wide as the client's.)
        local SAYS = { full = { "1.24K/2.01K (62%)|", "95/1.88K (5%)|" }, health = { "1.24K/2.01K|", "95/1.88K|" }, both = { "1.24K (62%)|", "95 (5%)|" }, amount = { "1.24K|", "95|" },
            percent = { "|62%", "|5%" }, [""] = { "|", "|" } }
        S.Name(mine, "Boar"); S.Name(other, "Boar")                 -- (room for its numbers in any letters)
        local LESS = { full = { full = true, both = true, amount = true }, health = { health = true, amount = true }, both = { both = true, amount = true }, amount = { amount = true },
            percent = { percent = true }, [""] = { [""] = true } }
        local CLICKS = { { "percent", "pair" }, { "amount", "percent" }, { "total", "totalpercent" }, { "percent", "onlytotal" }, { "amount", "total" }, { "percent", "full" }, { "total", "pair" },
            { "percent", "amount" }, { "amount", "none" }, { "amount", "amount" } }
        for _, words in ipairs({ "above", "numbers", "all" }) do
            click("words", words)
            db.written = "amount"; S.Again()
            for _, d in ipairs(CLICKS) do
                click(d[1])
                local asked = BP.Mix(d[2]).says
                t:eq(db.written, d[2], words .. ", a click on " .. d[1] .. ": kept")
                t:ok(LESS[asked][mine.what] and LESS[asked][other.what], words .. ", " .. d[2] .. ": that, or less of it: " .. tostring(mine.what) .. ", " .. tostring(other.what))
                t:ok(says(mine) == SAYS[mine.what][1] and says(other) == SAYS[other.what][2], words .. ", " .. d[2] .. ": " .. says(mine) .. " " .. says(other))
                t:ok((mine.less ~= nil) == (mine.what ~= asked) and (f.note:GetText():find("Too narrow here for", 1, true) ~= nil) == (mine.less ~= nil), words .. ", " .. d[2] .. ": the page says what there's no room for")
            end
        end
    end)
end)

ns:Register("test", "click: Line round bars: one pixel at first; none, and then whole pixels of the screen round every sample's bars (26.53.237)", function(t)
    samples(t, function(f, db, click)
        db.line = nil
        t:eq(S.Line(), "1", "one pixel to begin with")
        for _, words in ipairs({ "above", "numbers", "all" }) do
            click("words", words)
            local p = f.plates[5]
            click("line", "0")
            local foot, above, side = p.lay.foot, p.lay.above, p.lay.side
            t:ok(p.lay.edge == 0 and not p.black:IsShown(), words .. ": as it was")
            for n = 1, 2 do
                click("line", tostring(n))
                local e = n / p.k
                t:ok(db.line == tostring(n) and p.black:IsShown(), words .. ": " .. n .. " chosen, and there")
                t:near(p.lay.edge, e, 0.001, n .. " of the screen's pixels")
                t:near(p.lay.gap, e, 0.001, "the same between two bars")
                t:near(p.black:GetWidth(), p.wide + 2 * e, 0.01, "round both ends")
                t:near(p.black:GetHeight(), (p.has.casting and p.lay.cast + e or 0) + p.lay.bars + 2 * e, 0.01, "over the first and under the last")
                t:near(p.lay.above - above, e, 0.001, "the words make room for it")
                t:ok(p.lay.foot >= foot + e - 0.001 or n == 1, "and so does what hangs at its foot")
                t:near(p.lay.side, p.lay.above + p.lay.foot, 0.001, "its picture as high as all of that: " .. side)
            end
        end
        local bare = f.plates[5]
        bare.bare = true; S.Place(bare)
        t:ok(not bare.black:IsShown() and bare.lay.edge == 0, "a name alone has no bars, and no line")
        bare.bare = nil; S.Place(bare)
    end)
end)

ns:Register("test", "click: Words and Letters show on every sample, and only the choice that applies is there (26.53.223)", function(t)
    samples(t, function(f, db, click)
        t:ok(f.lines:Find("size", "432") and not f.lines:Find("letters", "small"), "above: the lines' heights")
        click("words", "health")
        t:ok(f.plates[1].solo and f.lines:Find("letters", "small") and f.lines:Find("size", "432"), "health in its bar: the letters, and how high the thin lines are")
        click("words", "numbers")
        t:ok(db.words == "numbers" and f.lines:Find("letters", "small") and not f.lines:Find("size", "432") and f.lines:Find("level", "plain"), "in the bars: the letters instead")
        for _, l in ipairs(S.LETTERS) do
            click("letters", l.key)
            t:ok(f.plates[1].words and f.plates[1].font == l.size and f.plates[8].font == l.size, l.label .. ": on every one")
        end
        t:ok(f.plates[1].share:GetText() == "Threat 100%" and f.plates[3].share:GetText() == "Threat 60%" and f.plates[5].share:GetText() == "Threat 35%", "your threat, on each")
        click("words", "all")
        t:ok(f.plates[1].all and f.plates[8].all and not f.lines:Find("level", "plain"), "everything: the level stands before the name, so that isn't asked")
        click("words", "above")
        t:ok(not f.plates[1].words and f.lines:Find("size", "432"), "and above again")
    end)
end)

ns:Register("test", "click: Picture shows on the sample of your target (26.53.153)", function(t)
    samples(t, function(f, db, click)
        local target = yours(f)
        for _, kind in ipairs({ "still", "moving", "none" }) do
            click("picture", kind)
            t:ok(db.picture == kind and target.picture and target.picture.shows == (kind == "none" and "still" or kind), kind .. ": on the sample of your target, which always has one")
            t:ok(target.picture.square == (kind == "moving") and target.picture.ring:IsShown() == (kind ~= "moving") and target.square.sign.pic:IsShown() == (kind == "moving"), kind .. ": square with the small sign, or round in the dragon")
        end
    end)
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

ns:Register("test", "numbers: an amount with its percent, and the amount alone where the game gives no percent (26.53.156)", function(t)
    local NU = ns.numbers
    local texts = { health = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"), percent = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") }
    local stats, why = NU.stats, NU.why
    NU.stats = { written = 0, refused = 0 }
    local function game(n) if hidden(n) then return "7.77K" end return NU.Short(n) end
    local ok, err = pcall(function()
        t:ok(NU.Both(texts.health, nil, 820, 3500) and texts.health:GetText() == "820 (23%)", "both in one")
        NU.Forget()
        with(NU, { Hidden = hidden, Game = game, GameConfig = function() return {} end, GamePercent = function() error("not allowed") end }, function()
            t:ok(NU.Both(texts.health, "target", HID, HID) and texts.health:GetText() == "7.77K", "no percent given: the amount")
            t:ok(BP.Health(texts, "percent", "target", HID, HID) and texts.percent:GetText() == "7.77K", "the same where only a percent was asked for, and it says so")
            t:ok(not BP.Health(texts, "ends", "target", HID, HID) and (texts.percent:GetText() or "") == "" and texts.health:GetText() == "7.77K/7.77K", "one at each end: the amount is there once")
            t:eq(NU.stats.noPercent, 3, "counted for the diagnostics")
        end)
    end)
    NU.Forget()
    NU.stats, NU.why = stats, why
    texts.health:Hide(); texts.percent:Hide()
    if not ok then error(err, 0) end
end)

-- Cast lines with nothing else running.
local function alone(fn)
    local ok, err = pcall(with, C, { running = {}, refused = {}, stats = C.NewStats() }, fn)
    C.Wake()
    if not ok then error(err, 0) end
end
ns:Register("test", "cast line: it grows from its own start, a little in every frame, and only while it is seen (26.53.156)", function(t)
    alone(function()
        local bar = ns.ui.Bar(UIParent)
        bar:SetPoint("CENTER"); bar:SetSize(50, 2)
        local now = GetTime()
        C.Run(bar, { name = "Shadow Bolt", start = now * 1000 - 500, finish = now * 1000 + 1500 })
        local lo, hi = bar:GetMinMaxValues()
        t:ok(lo == 0 and math.abs(hi - 2) < 0.01, "0 to its length, not the time since the computer started")
        t:near(bar:GetValue(), 0.5, 0.01, "where it is now")
        t:ok(C._every:IsShown() and C._look:IsShown(), "it runs")
        for i = 1, 3 do
            C.Move(now + i * 0.016)
            t:near(bar:GetValue(), 0.5 + i * 0.016, 0.002, "a frame on: a little further")
        end
        bar:Hide()
        C.Move(now + 1)
        t:near(bar:GetValue(), 0.548, 0.002, "not seen: left alone")
        C.Run(bar, { name = "Drain Life", start = now * 1000 - 500, finish = now * 1000 + 1500, channel = true })
        t:near(bar:GetValue(), 1.5, 0.01, "a channel runs down")
        C.Look(now + 5)
        t:ok(not C.On(bar) and not bar:IsShown() and not C._every:IsShown() and not C._look:IsShown(), "over: nothing runs when nobody casts")
    end)
end)
ns:Register("test", "cast line: one whose times are hidden goes by the game's timer, or glides where that is refused (26.53.156)", function(t)
    alone(function()
        local bar = ns.ui.Bar(UIParent)
        bar:SetPoint("CENTER"); bar:SetSize(50, 2)
        local asked, allowed, glides, over = 0, true, 0, false
        local function one(channel) C.Run(bar, { unit = "target", start = HID, finish = HID, channel = channel, over = function() return over end }) end
        with(C, { Hidden = hidden, Duration = function() return {} end, Eased = function() glides = glides + 1 end,
            Timer = function() asked = asked + 1; if not allowed then error("secret values are not allowed") end end }, function()
            one(false)
            t:ok(asked == 1 and C.On(bar) and not C._every:IsShown() and C._look:IsShown(), "the game runs it: nothing of Flow's in every frame")
            allowed = false
            one(true)
            C.Move(GetTime())
            t:ok(asked == 2 and glides == 1 and C._every:IsShown(), "refused: the hidden times as they are, smoothed")
            one(true)
            t:ok(asked == 2, "and it isn't asked again")
            one(false)
            t:ok(asked == 3, "a cast that isn't a channel is another matter")
            t:ok((C.Lines()[1] or ""):find("not allowed", 1, true), "the diagnostics say what the game said")
            over = true
            C.Look(GetTime())
            t:ok(not C.On(bar), "the game says it's over")
        end)
    end)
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
            -- (Only this one's: in the game your real nameplates may be waiting too. That's why it failed for a player, 26.53.230.)
            with(S, { Health = function(g) if g == f then said = said + 1 end end }, function()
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

-- (26.53.160) What the game does with its frames (Blizzard_NamePlates.lua): a nameplate that goes loses its UnitFrame, hidden and
-- without a place but otherwise as it was, before Flow hears of it; the next nameplate gets the one put away last.
local function putAway(plate)
    local uf = plate.UnitFrame
    uf:Hide(); uf:ClearAllPoints()
    plate.UnitFrame = nil
    return uf
end
local function handOn(uf, plate)
    plate.UnitFrame = uf
    uf:SetParent(plate); uf:SetAllPoints(plate); uf:Show()
end
-- Two nameplates, "player" on the first and "pet" on the second, and nothing gone wrong yet. fn(first, its frame, second, its frame, where)
local function two(fn)
    kept(function(db)
        db.on = true
        local a, ua = madeUp()
        local b, ub = madeUp()
        local where = { player = a, pet = b }
        with(O, { PlateOf = function(unit) return where[unit] end, Facts = function() return { attack = true } end, CastNow = function() return false end,
            MarkOf = function() return nil end, Kind = function() return 20, "normal" end, stats = O.NewStats(), slipAt = {} }, function() fn(a, ua, b, ub, where) end)
        for _, plate in ipairs({ a, b }) do O.Give(plate); plate:Hide() end
    end)
end
local function seen(uf) return uf.HealthBarsContainer:GetAlpha() == 1 and uf.name:GetAlpha() == 1 and uf.LevelFrame:GetAlpha() == 1 and math.abs(uf.selectionHighlight:GetAlpha() - 0.25) < 0.01 end
local function through(uf) return uf.HealthBarsContainer:GetAlpha() == 0 and uf.name:GetAlpha() == 0 and uf.LevelFrame:GetAlpha() == 0 and uf.selectionHighlight:GetAlpha() == 0 end
local function said(words) return table.concat(O.Lines(), "\n"):find(words, 1, true) ~= nil end

ns:Register("test", "nameplates: one whose frame the game has taken already is given back whole, and the next mob has its bars (26.53.160)", function(t)
    two(function(a, ua, b, _, where)
        O.Take("player")
        t:ok(O.Of(a) and through(ua), "the first mob: Flow's")
        S.Combo(O.Of(a), 3, 5, false)
        putAway(a)
        t:runs("its points are put away first, which hangs the drawing anew", S.Combo, O.Of(a), nil)
        t:runs("it leaves the screen, its frame gone from the plate", O.Give, a)
        t:ok(seen(ua), "every part of the game's as it was")
        local p, on, to, x = ua.AurasFrame.BuffListFrame:GetPoint(1)
        t:ok(p == "RIGHT" and on == ua.ClassificationFrame and to == "LEFT" and x == -5, "the enemy's buffs hang where the game has them")
        where.player = b
        handOn(ua, b)
        O.Take("player")
        local f = O.Of(b)
        local _, bars = nil, nil
        if f then _, bars = f:GetPoint(1) end
        t:ok(f and f:IsShown() and bars == ua.HealthBarsContainer and through(ua), "the next mob, on another plate with the same frame: Flow's, where its health bar is")
        putAway(b)
        t:runs("and that one goes", O.Give, b)
        t:ok(seen(ua) and O.On() and O.stats.slips == 0, "as it was again, and nothing went wrong")
        t:ok(said("given back 2, the game's frame gone from the plate by then 2"), "the diagnostics count them")
    end)
end)

ns:Register("test", "nameplates: what's remembered of a part is never the 0 Flow left on it (26.53.160)", function(t)
    two(function(a, ua, b, ub)
        O.Take("player")
        handOn(putAway(a), b)                               -- (and Flow isn't told)
        O.Take("pet")
        t:ok(O.Of(a) == nil and O.Of(b) and through(ua), "the frame is on another nameplate: drawn there, and there only")
        handOn(ub, b)                                       -- (the same mob, another frame)
        O.Take("pet")
        local f = O.Of(b)
        local _, bars = nil, nil
        if f then _, bars = f:GetPoint(1) end
        t:ok(seen(ua) and through(ub) and bars == ub.HealthBarsContainer, "a new frame on the same nameplate: that one see-through, the old one as it was")
        O.Give(b)
        t:ok(seen(ua) and seen(ub), "both as the game had them")
        handOn(ua, a)
        O.Take("player")
        ua.name.SetAlpha = function() error("made up by a self-test", 0) end
        t:runs("one part that won't come back", O.Give, a)
        ua.name.SetAlpha = nil
        t:ok(ua.HealthBarsContainer:GetAlpha() == 1 and ua.LevelFrame:GetAlpha() == 1 and ua.name:GetAlpha() == 0, "the others do")
        O.Take("player")
        O.Give(a)
        t:ok(seen(ua) and O.stats.dim == 1, "and the next time it does too, as it was before")
    end)
end)

ns:Register("test", "nameplates: a slip costs that one nameplate, and the game's bars and name are seen (26.53.160)", function(t)
    two(function(a, ua, b, ub)
        local real = ua.LevelFrame.SetAlpha
        ua.LevelFrame.SetAlpha = function(self, v) if v == 0 then error("made up by a self-test", 0) end; real(self, v) end
        t:runs("an error while it's taken", O.Take, "player")
        t:ok(O.Of(a) == nil and seen(ua), "the game's own, whole")
        ua.LevelFrame.SetAlpha = nil
        t:ok(O.On() and O.stats.slips == 1, "counted, and Flow's stay on")
        O.Take("player"); O.Take("pet")
        t:ok(O.Of(a) and O.Of(b), "the next mob there is drawn again")
        local rec = O._mine[a]
        with(O, { MarkOf = function() error("made up by a self-test", 0) end }, function()
            t:runs("an error at an event", rec.ev:GetScript("OnEvent"), rec.ev, "RAID_TARGET_UPDATE")
        end)
        t:ok(O.Of(a) == nil and not rec.f:IsShown() and seen(ua) and O.Of(b) and through(ub), "that one is the game's, the other still Flow's")
        t:ok(O.On() and said("slips of Flow's 2, the last: made up by a self-test"), "the diagnostics say how many, and the last")
    end)
end)

ns:Register("test", "nameplates: an error while one is given back hides nothing, and only slip after slip switches them off (26.53.160)", function(t)
    two(function(a, ua, b, ub)
        local now = GetTime()
        O.slipAt = { now - 2 * (O.SOON or 60), now - 2 * (O.SOON or 60) }
        O.Take("player"); O.Take("pet")
        local f = O.Of(a)
        putAway(a)
        with(S, { CastOver = function() error("made up by a self-test", 0) end }, function() t:runs("an error while it's given back", O.Give, a) end)
        t:ok(seen(ua) and not f:IsShown() and f:GetNumPoints() == 0, "the game's parts are back and Flow's drawing is away all the same")
        t:ok(O.On() and O.Of(b), "slips of long ago don't count: the others stay")
        for _ = 2, O.MANY or 3 do
            t:ok(O.On(), "not yet")
            O.Slip("made up by a self-test")
        end
        t:ok(not O.On() and O.Chosen() and O.Of(b) == nil and seen(ub), "the third within a minute: off until a reload, and the game's are all back")
        t:eq(next(O._hid), nil, "nothing is left see-through")
    end)
end)
