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
-- A nameplate that notes what's asked of it.
local function plateOf()
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(140, 50)
    plate.FlowThreatBar, plate.FlowThreat = false, false
    local uf = CreateFrame("Frame", nil, plate)
    plate.UnitFrame = uf
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "AurasFrame", "ClassificationFrame", "RaidTargetFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.RaidTargetFrame:Hide()
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local said = { bounds = 0, clicks = {}, may = true }
    plate.SetStackingBoundsFrame = function(_, box) said.bounds, said.box = said.bounds + 1, box end
    plate.CanChangeHitTestPoints = function() return said.may end
    plate.GetHitTestPoints = function() return { { point = "TOPLEFT", mine = false } } end
    plate.SetHitTestPoints = function(_, p) said.clicks[#said.clicks + 1] = p end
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
    for _, size in ipairs({ S.SIZES[1], S.SIZES[3], S.Inside(10, false), S.Inside(12, true) }) do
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
