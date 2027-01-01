-- Flow - Tests/PlateApart.lua: nameplates that keep apart (Modules/PlateApart.lua).
-- AP.stand is in the game's place: your setting is neither read nor changed.
local _, ns = ...
local with = ns.tests.With
local AP, S, O = ns.plateApart, ns.plateSlim, ns.plateOwn

-- What you chose, put back whatever happens: Flow's nameplates on, nothing else chosen.
local function kept(fn)
    local was, broken, slips = ns.db.plateOwn, O.broken, O.slipAt
    ns.db.plateOwn, O.broken, O.slipAt = { on = true }, nil, {}
    local ok, err = pcall(fn, ns.db.plateOwn)
    AP.stand = {}
    ns.db.plateOwn, O.broken, O.slipAt = was, broken, slips
    S.Again()
    O.All()
    if not ok then error(err, 0) end
end
-- Several of Flow's own functions stood in at once.
local function stood(tbl, over, fn)
    local key = next(over)
    if key == nil then return fn() end
    local value = over[key]
    over[key] = nil
    with(tbl, key, value, function() stood(tbl, over, fn) end)
end
-- As on a nameplate in the game: nothing of it, nor of what hangs on it, can be measured. (26.53.249: GetHitTestPoints is one of those, and
-- took all of Flow's nameplates down.)
local MEASURES = { "GetHitTestPoints", "GetPoint", "GetRect", "GetSize", "GetWidth", "GetHeight", "GetCenter", "GetLeft", "GetRight", "GetTop", "GetBottom", "IsMouseOver" }
local function sealed(x)
    for _, key in ipairs(MEASURES) do x[key] = function() error("Can't measure restricted regions: " .. key, 0) end end
end
-- A nameplate that notes what's asked of it.
local function plateOf()
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(140, 50)
    plate.FlowThreatBar, plate.FlowThreat = false, false
    local uf = CreateFrame("Frame", nil, plate)
    plate.UnitFrame = uf
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "AurasFrame", "ClassificationFrame", "RaidTargetFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.AurasFrame = false                       -- (nothing of the game's beside it to move)
    uf.RaidTargetFrame:Hide()
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local said = { bounds = 0, clicks = {}, may = true }
    plate.SetStackingBoundsFrame = function(_, box) said.bounds, said.box = said.bounds + 1, box end
    plate.CanChangeHitTestPoints = function() return said.may end
    plate.SetHitTestPoints = function(_, p) said.clicks[#said.clicks + 1] = p end
    uf.UpdateHitTestArea = function() plate:SetHitTestPoints({ { point = "TOPLEFT", mine = false } }) end
    sealed(plate); sealed(uf)
    for _, part in pairs(uf) do if type(part) == "table" and part.GetPoint then sealed(part) end end
    return plate, said
end
local function on(plate, fn)
    with(O, "PlateOf", function() return plate end, function() with(O, "Facts", function() return { attack = true } end, function()
        with(O, "CastNow", function() return false end, fn)
    end) end)
    plate:Hide()
end

ns:Register("test", "plates apart: when the game's setting is switched, and when it's left alone", function(t)
    local function plan(...)
        local set, was, choice = AP.Plan(...)
        return tostring(set) .. " " .. (was and tostring(was.was) .. ">" .. tostring(was.set) or "-") .. " " .. tostring(choice)
    end
    local flow = { was = false, set = true }
    t:eq(plan(nil, nil, nil, true, nil), "nil - nil", "a client without it: nothing")
    t:eq(plan(false, false, nil, true, nil), "true false>true nil", "off as the game comes: on with Flow's nameplates, and what it was is kept")
    t:eq(plan(true, true, nil, true, nil), "nil - nil", "on already: nothing of Flow's")
    t:eq(plan(false, true, nil, true, nil), "nil - nil", "off by your own hand: left so")
    t:eq(plan(false, true, true, true, nil), "true false>true true", "till you tick it here")
    t:eq(plan(true, false, nil, true, flow), "nil false>true nil", "switched already: nothing more")
    t:eq(plan(true, false, nil, false, flow), "false - nil", "Flow's nameplates off: as it was")
    t:eq(plan(true, false, false, true, flow), "false - false", "the tick off: as it was")
    t:eq(plan(true, true, false, true, nil), "false true>false false", "the tick off where the game comes with it on: off, and given back later")
    t:eq(plan(false, true, false, false, { was = true, set = false }), "true - false", "which is now")
    t:eq(plan(false, false, nil, true, flow, true), "nil - false", "switched off in the game's options while you play: your choice from now on")
    t:eq(plan(false, false, nil, true, flow, false), "true false>true nil", "forgotten by the game between two logins: done again")
    t:ok(AP.Bit("\2", 1) == false, "its letters left out: none of it, as this client has it")
    t:ok(AP.Bit("\1\1", 1) == true and AP.Bit("\1\2", 1) == false and AP.Bit("\1\3", 2) == true and AP.Bit("", 1) == nil and AP.Bit(nil, 1) == nil, "one bit of it, as the game writes it down")
end)

ns:Register("test", "plates apart: on with Flow's nameplates, said once, given back when they go or break", function(t)
    kept(function(db)
        local said = 0
        with(ns, "Print", function() said = said + 1 end, function()
            AP.stand = { on = false, default = false }
            AP.Again()
            t:ok(AP.stand.on and said == 1 and db.stack.was == false and AP.On(), "on, and said")
            O.Set(false)
            t:ok(AP.stand.on == false and db.stack == nil and not AP.On(), "Flow's nameplates off: as it was")
            O.Set(true)
            t:ok(AP.stand.on and said == 1, "on again: not said twice")
            O.Failed("an error, made up by a self-test")
            t:ok(AP.stand.on == false and db.stack == nil, "they broke: as it was")
            O.broken = nil
            AP.stand.fight = true
            AP.Again()
            t:ok(AP.stand.on == false and AP.On(), "in a fight: waits, and the tick says what it will be")
            ns.afterCombat.Flush()
            t:ok(AP.stand.on == true, "done after it")
            AP.stand.fight = nil
            AP.Again()
            AP.stand.on = false
            AP.Again(true)
            t:ok(AP.stand.on == false and db.apart == false and not AP.On(), "switched off in the game's options: it stays off, and the tick shows it")
            AP.stand = { on = false, default = false, each = true }
            AP.Set(true)
            t:ok(AP.stand.on and db.stackMine and db.stack == nil, "a client that keeps it for each character: so is what it was")
            AP.stand.no = true
            AP.Set(false)
            t:ok(AP.stats.no == 1 and db.stackMine ~= nil, "it won't change: counted, and nothing forgotten")
        end)
    end)
end)

ns:Register("test", "plates apart: the room asked for is as large as the drawing ever gets, and the same while it casts", function(t)
    for _, size in ipairs({ S.SIZES[1], S.SIZES[3], S.Inside(10, false), S.Inside(12, true), S.Alone(10, S.SIZES[2]) }) do
        local o = { left = 15, right = 0, threat = true }
        local L = S.Lay(size, 1.8, { threat = true })
        local up, down, left, right = AP.Room(L, o)
        L = S.Lay(size, 1.8, { threat = true, casting = true })
        local up2, down2 = AP.Room(L, o)
        t:ok(up == up2 and down == down2, "no jump as a cast begins or ends")
        t:ok(up >= -L.castY + (L.above > 0 and L.above or 0) - 0.001 and down >= L.threatY + L.threat - 0.001, "words, cast, health and threat are in it")
        t:ok(left == 16 and right == 1, "the level too")
        t:ok(select(2, AP.Room(S.Lay(size, 1.8, {}), o)) == down, "and no jump as a fight begins")
    end
end)

ns:Register("test", "plates apart: each nameplate says its room and where a click counts, and gives both back", function(t)
    kept(function(db)
        local plate, said = plateOf()
        AP.stand = { on = true, default = true }
        on(plate, function()
            O.Take("player")
            local f, box = O.Of(plate), said.box
            t:ok(f ~= nil and said.bounds == 1 and box ~= nil and box:GetParent() == plate, "its room, on a frame of Flow's")
            t:ok(#said.clicks == 1 and said.clicks[1][1].relativeTo == plate.UnitFrame.HealthBarsContainer, "and a click counts from the game's own bar, never a frame of Flow's")
            local p = said.clicks[1]
            t:ok(p[2].offsetX - p[1].offsetX >= f.wide and p[1].offsetY - p[2].offsetY >= f.lay.above + f.lay.health, "all over the drawing")
            local up, left = box.up, box.left
            local right = box.right
            S.Marks(f, { kind = "kill", label = "3/10" }, "route")
            t:ok(box.right > right and box.right >= S.Past(f) and box.left >= S.Side(f), "a quest's count beside it: room for that too, so one at its side doesn't lie on it")
            S.Marks(f, nil, nil)
            t:ok(box.right == right and box.left == left, "gone: as before")
            S.Target(f, true); AP.Fit(O._mine[plate])
            t:ok(box.up == up and box.left >= left, "your target: as high, wider by its picture at most")
            O.Give(plate)
            t:ok(#said.clicks == 2 and said.clicks[2][1].mine == false and box.on == nil, "given back: the game's own, both")
            said.may = false
            O.Take("player")
            t:ok(said.bounds == 1 and #said.clicks == 2 and AP.stats.clickLate == 1, "in a fight, too late for the click: left alone, and the room is there already")
            db.apart = false
            AP.All()
            t:ok(box.on == nil, "the tick off: the game's own")
            db.apart = nil
            plate.SetHitTestPoints = function() error("a refusal, made up by a self-test", 0) end
            said.may = true
            AP.All()
            t:ok(AP.refused.click ~= nil and O.Of(plate) == f, "refused: noted, and the nameplate stays Flow's")
            O.Give(plate)
        end)
    end)
end)

ns:Register("test", "plates apart: a nameplate that won't be measured is drawn all the same, and nothing of it is off", function(t)
    kept(function()
        local plate = plateOf()
        AP.stand = { on = true, default = true }
        on(plate, function()
            O.Take("player")
            local rec = O._mine[plate]
            t:ok(rec ~= nil, "drawn")
            -- (Flow's own lines hang on it, so they can't be measured either.)
            local f = rec.f
            sealed(f)
            for _, x in pairs(f) do if type(x) == "table" and x.GetObjectType and x ~= f then sealed(x) end end
            O.Give(plate)
            O.Take("player")
            S.Target(f, true); S.Place(f); AP.All()
            t:ok(O.Of(plate) == f and O.stats.slips == 0, "and again with Flow's lines on it, as your target too: " .. tostring(O.stats.lastSlip))
            for what in pairs(O.EXTRAS) do t:ok(not O.Down(what), what .. " is still on") end
            O.Give(plate)
            t:eq(O.stats.slips, 0, "given back, no slip")
        end)
    end)
end)

-- What is broken on purpose for each extra: in what, which function, and what of the game's shows again.
local BREAKS = {
    room = { function() return AP, "Fit" end }, click = { function(plate) return plate, "SetHitTestPoints" end, soft = true },
    front = { function() return ns.plateFront, "Put" end }, line = { function() return ns.barParts, "Behind" end },
    signs = { function() return ns.plateSquare, "Put" end, back = "LevelFrame" }, picture = { function() return ns.plateSquare, "Picture" end },
    cast = { function() return S, "CastNow" end, back = "CastBarsContainer" }, heals = { function() return S, "Coming" end }, names = { function() return ns.nameTone, "For" end }, record = { function() return ns.plateMissing, "Count" end, call = true },
    buffs = { function() return ns.plateBuffs, "Take" end }, questie = { function() return ns.plateQuestie, "Look" end, call = true },
}
ns:Register("test", "plates apart: an error in an extra switches off that extra, never Flow's nameplates", function(t)
    for what in pairs(O.EXTRAS) do t:ok(BREAKS[what] ~= nil, what .. ": has its break here") end
    for what, b in pairs(BREAKS) do
        kept(function(db)
            db.picture = "still"
            local plate = plateOf()
            AP.stand = { on = false, default = false }
            with(ns, "Print", function() end, function() AP.Again() end)
            local tbl, key = b[1](plate)
            local kind = (what == "heals" or what == "buffs") and { attack = false, player = true } or { attack = true }
            ns.fallBack.OnPurpose(function()
                with(O, "PlateOf", function() return plate end, function() with(O, "Facts", function() return kind end, function() with(O, "CastNow", function() return what == "cast" end, function() with(O, "Online", function() return true end, function()
                    with(tbl, key, function() error("made up by a self-test", 0) end, function()
                        O.Take("player")
                        if b.call then O.Extra(what, tbl[key], "player") end
                        local f = O.Of(plate)
                        if f then S.Target(f, true); S.Picture(f) end
                        AP.All()
                    end)
                    local f = O.Of(plate)
                    t:ok(f ~= nil and f:IsShown() and O.broken == nil and O.stats.slips == 0, what .. " broke: the nameplate is Flow's still (" .. tostring(O.stats.lastSlip) .. ")")
                    t:ok(b.soft and AP.refused.click ~= nil or O.Down(what), what .. ": off")
                    for other in pairs(O.EXTRAS) do t:ok(other == what or not O.Down(other), what .. " broke, and " .. other .. " goes on") end
                    if b.back then t:near(plate.UnitFrame[b.back]:GetAlpha(), 1, 0.01, what .. ": the game's own shows") end
                    t:near(plate.UnitFrame.name:GetAlpha(), 0, 0.01, what .. ": its name doesn't, Flow's is there")
                    if what == "room" then t:ok(AP.stand.on == false, "the game's setting as it was") end
                    O.Give(plate)
                    O.Take("player")
                    t:ok(O.Of(plate) == f and O.stats.slips == 0, what .. " off: the next mob's is drawn as well")
                    if b.back then t:near(plate.UnitFrame[b.back]:GetAlpha(), 1, 0.01, what .. ": and has the game's own there") end
                    O.Give(plate)
                end) end) end) end)
            end)
            plate:Hide()
            wipe(ns.fallBack.down); wipe(AP.refused)
        end)
    end
end)

ns:Register("test", "click: nameplates, keep apart", function(t)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    kept(function()
        with(ns, "Print", function() end, function()
            AP.stand = { on = false, default = false }
            AP.Again()
            ns.editPanes.Show("plates")
            local lines = X.page.lines
            lines:Find("apart"):GetScript("OnClick")(lines:Find("apart"))
            t:ok(AP.stand.on == false, "unticked: off")
            lines:Find("apart"):GetScript("OnClick")(lines:Find("apart"))
            t:ok(AP.stand.on == true, "and on")
        end)
    end)
    back()
end)

ns:Register("test", "plates in front: your target over a cast, over the one under the mouse, over the rest; a cast isn't faded", function(t)
    local FR = ns.plateFront
    t:ok(FR.Rank(true, true, true) > FR.Rank(false, true, true) and FR.Rank(false, true, true) > FR.Rank(false, false, true) and FR.Rank(false, false, true) > FR.Rank(false, false, false), "the order")
    t:ok(FR.LEVELS[1] + FR.BAND * FR.TURNS <= FR.LEVELS[2] and FR.LEVELS[2] + FR.BAND * FR.TURNS <= FR.LEVELS[3] and FR.LEVELS[3] + FR.BAND * (FR.TURNS + 1) < 10000, "never into the next one's levels, nor past the game's most")
    kept(function()
        local plate = plateOf()
        local other = plateOf()
        local facts = { attack = true }
        with(O, "PlateOf", function(unit) return unit == "player" and plate or other end, function() with(O, "Facts", function() return facts end, function() with(O, "CastNow", function() return false end, function()
            O.Take("player"); O.Take("pet")
            local a, b = O._mine[plate], O._mine[other]
            S.Target(a.f, false); S.Target(b.f, false); FR.Put(a); FR.Put(b)
            local base = a.f:GetFrameLevel()
            FR.Mouse(a)
            t:ok(a.f:GetFrameLevel() > b.f:GetFrameLevel() and a.f.over:GetFrameLevel() > a.f:GetFrameLevel(), "under the mouse: over the other, its words with it")
            local now = GetTime() * 1000
            S.Cast(b.f, { name = "Heal", start = now, finish = now + 2000, locked = false })
            t:ok(b.f:GetFrameLevel() > a.f.over:GetFrameLevel() and b.f.lit, "the other casts: over that, and not faded")
            S.Target(a.f, true); FR.Put(a)
            t:ok(a.f:GetFrameLevel() > b.f.over:GetFrameLevel(), "your target: over all")
            S.CastOver(b.f)
            t:ok(b.f:GetFrameLevel() <= base + 1 and not b.f.lit, "the cast is over: back where the game has it")
            S.Target(a.f, false); FR.Mouse(nil); FR.Put(a)
            t:eq(a.f:GetFrameLevel(), base, "and so is the first")
            FR.Mouse(a)
            O.Give(plate); O.Give(other)
            t:ok(FR.over == nil and a.f:GetFrameLevel() == base, "given back: as it began")
        end) end) end)
        plate:Hide(); other:Hide()
    end)
end)

ns:Register("test", "nameplates: the name has its room first: less of the numbers, then none, then four letters of it", function(t)
    local WIDE = { full = 90, both = 60, health = 55, amount = 30, percent = 20, [""] = 0 }
    local function less(what, percent, need, room) return S.ForName(what, percent, need, room, function(w) return WIDE[w] end) end
    t:eq(less("full", true, 30, 124), "full", "room for both: all of it")
    t:eq(less("full", true, 60, 124), "both", "the total goes first")
    t:eq(less("full", true, 90, 124), "amount", "then the percent")
    t:eq(less("full", true, 100, 124), "percent", "then the percent alone, which is the shortest")
    t:eq(less("health", false, 100, 124), "", "but never one you didn't tick")
    t:eq(less("full", true, 120, 124), "", "no room at all: no numbers")
    t:eq(less("full", true, nil, 10), "full", "a name the game hides can't be measured: as before")
    t:ok(S.Least("Defias Pillager") == "Defi..." and S.Least("Boar") == "Boar", "four letters, and that there's more")
    t:eq(S.Least("\195\137\195\169ab\195\169"), "\195\137\195\169ab...", "a letter with a mark on it is one letter")
    kept(function(db)
        for _, words in ipairs({ "above", "all" }) do
            db.words = words
            local f = S.New(UIParent)
            f.target = true
            f.tell = function(g) S.Health(g, nil, 1249, 2010) end
            S.Name(f, "Boar")
            t:ok(f.what ~= "" and f.nums.health:IsShown(), words .. ": a short one with its numbers")
            S.Name(f, "Shadowforge Ambassador of the Deep")
            local named = ns.plateSquare.Wide(S.Least(f.named), f.font)
            t:ok(f.what == "" and not f.nums.health:IsShown() and f.name:IsShown() and f.name:GetWidth() >= named, words .. ": a long one without, and four letters at the least")
            f:Hide()
            S.all[f] = nil
        end
    end)
end)

ns:Register("test", "nameplates: a player's side as a small crest, once, and none where the game hides it or shows its flag", function(t)
    local Q = ns.plateSquare
    t:ok(Q.SIGNS.Horde == "horde" and Q.SIGNS.Alliance == "alliance" and Q.PICTURES.horde.small and Q.PICTURES.alliance.small, "one each")
    local big, small = {}, {}
    Q.Plan({ sign = true }, 40, true, false, big); Q.Plan({ sign = true, small = true }, 40, true, false, small)
    t:ok(small.sign.size == big.sign.size and small.sign.x + small.sign.size / 2 <= 0, "as large as every sign, and clear of the bars")
    kept(function(db)
        local plate = plateOf()
        local side, flag = "Horde", false
        local facts = { attack = false, player = true }
        stood(O, { PlateOf = function() return plate end, Facts = function() return facts end, CastNow = function() return false end, SideOf = function() return side end, Flagged = function() return flag end,
            Online = function() return true end, Feels = function() return 5 end, ClassOf = function() end, Incoming = function() end }, function()
            local function key()
                O.Give(plate); O.Take("player")
                local rec = O._mine[plate]
                return rec and rec.f.square.key
            end
            db.whose, db.crest = nil, nil
            t:eq(key(), "horde", "a player of the Horde")
            side = "Alliance"; t:eq(key(), "alliance", "of the Alliance")
            side = nil; t:eq(key(), nil, "hidden: none")
            side = "Neutral"; t:eq(key(), nil, "of neither: none")
            side, flag = "Horde", true; t:eq(key(), nil, "the game's own flag is there: not twice")
            flag, db.crest = false, false; t:eq(key(), nil, "unticked: none")
            db.crest, facts.player, facts.attack = nil, false, true
            t:ok(key() ~= "horde", "a mob has none")
            O.Give(plate)
        end)
        plate:Hide()
    end)
end)

ns:Register("test", "nameplates: the level and the dragon stand clear of Questie's icon, on those that have one", function(t)
    local Q = ns.plateSquare
    t:eq(O.PastBars(-17, 16, 7.4), 25, "as Questie has it: so far past the bars")
    t:eq(O.PastBars(20, 16, 7.4), 0, "moved into the bars by you: not in the way")
    t:eq(O.PastBars(-60, 16, 7.4), 0, "moved far out: there's room between")
    t:eq(O.PastBars(nil, 16, 7.4), 0, "no place known: as before")
    for _, named in ipairs({ true, false }) do
        local was, now = {}, {}
        Q.Plan({ sign = true, mark = true }, 30, named, false, was); Q.Plan({ sign = true, mark = true, clear = 25 }, 30, named, false, now)
        for _, what in ipairs({ "level", "sign", "mark" }) do
            if was[what] then
                t:near(now[what].x, was[what].x - 25, 0.01, what .. ": that much further out")
                t:ok(now[what].x + now[what].size / 2 <= -25 + 2, what .. ": nothing of it under the icon")
            end
        end
        t:near(now.wide, was.wide + 25, 0.01, "and the enemy's buffs beyond those")
    end
    for _, what in ipairs({ "mark" }) do
        local was, now = {}, {}
        Q.Plan({ picture = 30, [what] = true }, 30, true, false, was); Q.Plan({ picture = 30, [what] = true, clear = 25 }, 30, true, false, now)
        t:near(was[what].x - now[what].x, 25, 0.01, "the badge goes with its picture: " .. what)
        t:near(was.picture.x - now.picture.x, 25, 0.01, "the picture")
    end
end)

ns:Register("test", "click: nameplates, the crest's tick, and \"Questie's icon too\" only while Questie has its own on", function(t)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    local profile = { nameplateEnabled = true, nameplateX = -17, nameplateScale = 1 }
    kept(function(db)
        stood(ns.questieIcon, { Profile = function() return profile end, Doubled = function() return true end, Clear = function() profile.cleared = true end }, function()
            stood(O, { On = function() return true end, All = function() profile.again = true end }, function()
                ns.editPanes.Show("plates")
                local f = X.page
                X.Fill()
                local c = f.lines:Find("crest")
                t:ok(c and c:GetChecked(), "the crest: ticked at first")
                if c then t:runs("a click", c:GetScript("OnClick"), c) end
                t:ok(db.crest == false and f.plates[10].square.key == nil and f.plates[8].square.key == nil, "off, and gone from the friend's sample")
                c = f.lines:Find("questie")
                t:ok(c and not c:GetChecked(), "Questie's: there, and off at first")
                if c then t:runs("a click on it", c:GetScript("OnClick"), c) end
                t:ok(db.questie == true and ns.plateQuestie.Too(), "both, as you chose")
                t:ok(profile.nameplateEnabled == true and not profile.cleared, "nothing of Questie's is written")
                c = f.lines:Find("questie")
                if c then t:runs("and off again", c:GetScript("OnClick"), c) end
                t:eq(db.questie, nil, "off")
                profile.nameplateEnabled = false
                X.Fill()
                t:ok(not f.lines:Find("questie"), "off in Questie: no tick")
            end)
        end)
    end)
    back()
end)
