-- Flow - Tests/NameplatesAll.lua: Flow's look on everybody's nameplate (26.53.188): a friend's, another player's, one of the town's, and
-- the choice whose (Modules/PlateOwn.lua, PlateSlim.lua S.Who). Stands in only for Flow's own functions, never the game's.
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
local HID = { "a hidden value" }
local function hidden(v) return rawequal(v, HID) end

-- A nameplate of the game's, made up: the parts Flow touches, where the game has them.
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
    uf.AurasFrame.BuffListFrame = list
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    return plate, uf
end
-- Who stands there: what Flow is told of them.
local WHO = {
    mob = { attack = true, name = "Ogre", class = "normal", feels = 2 },
    foe = { attack = true, player = true, name = "Rogue", token = "ROGUE", feels = 2 },
    friend = { player = true, name = "Priest", token = "PRIEST", feels = 5 },
    calm = { name = "Innkeeper", class = "elite", feels = 5 },
}
-- Two nameplates, "player" on the first and "pet" on the second. is: { player = one of WHO, pet = one }: change it, then O.Take.
-- fn(is, first, its frame, second, its frame, db)
local function stage(fn)
    local was = ns.db.plateOwn
    local colour = ns.db.bars and ns.db.bars.colour
    ns.db.plateOwn = { on = true, words = "above", line = "0", size = "432", level = "plain", numbers = "all" }
    if ns.db.bars then ns.db.bars.colour = nil end
    local a, ua = madeUp()
    local b, ub = madeUp()
    local is, where = { player = WHO.mob, pet = WHO.mob }, { player = a, pet = b }
    local function of(unit) return is[unit] or WHO.mob end
    local ok, err = pcall(with, O, { broken = false, stats = O.NewStats(), slipAt = {}, PlateOf = function(unit) return where[unit] end, Facts = of, CastNow = function() return false end,
        MarkOf = function(unit) return of(unit).mark end, Kind = function(unit) return 20, of(unit).class or "normal" end, NameOf = function(unit) return of(unit).name end,
        ClassOf = function(unit) return of(unit).token end, Feels = function(unit) return of(unit).feels end, Online = function(unit) return not of(unit).away end,
        Hurt = function(unit) return of(unit).hurt or false end, Incoming = function(unit) return of(unit).heal, of(unit).shield end,
        Setting = function(cvar) return of("player")[cvar] end }, function()
        -- (The name's colour by these too: "player" is you, whom the game would paint blue.)
        with(ns.nameTone, { Game = function() end, Facts = function(unit)
            local k = of(unit)
            return { player = k.player or false, feels = k.feels, attack = k.attack or false, attacks = k.attack or false, pvp = k.pvp, tapped = k.tapped, angry = k.angry }
        end }, function() with(Q, { refused = false }, function()
            Q.refused, O.stuck = nil, nil
            fn(is, a, ua, b, ub, ns.db.plateOwn)
        end) end)
        for _, plate in ipairs({ a, b }) do O.Give(plate) end
    end)
    ns.db.plateOwn = was
    if ns.db.bars then ns.db.bars.colour = colour end
    a:Hide(); b:Hide()
    O.All()
    if not ok then error(err, 0) end
end
local function but(who, over)
    local out = {}
    for k, v in pairs(WHO[who]) do out[k] = v end
    for k, v in pairs(over) do out[k] = v end
    return out
end
local function seen(uf) return uf.HealthBarsContainer:GetAlpha() == 1 and uf.name:GetAlpha() == 1 and uf.LevelFrame:GetAlpha() == 1 end
local function through(uf) return uf.HealthBarsContainer:GetAlpha() == 0 and uf.name:GetAlpha() == 0 and uf.LevelFrame:GetAlpha() == 0 end
local function red(f) local r, g = f.name:GetTextColor(); return r > g + 0.2 end

ns:Register("test", "nameplates: whose Flow draws, with Everyone and with Enemies only (26.53.188)", function(t)
    local function both(k)
        local all, why = O.Whose(k, true)
        local few, other = O.Whose(k, false)
        return all, few, why, other
    end
    for who, k in pairs(WHO) do
        local all, few, _, why = both(k)
        t:eq(all, who, "everyone: " .. who)
        t:ok(few == (who == "mob" and "mob"), "enemies only: " .. who)
        t:ok(who == "mob" or why, "and the diagnostics say why")
    end
    local all, few = both({ attack = true, pet = true })
    t:ok(all == "mob" and few == false, "an enemy's pet: drawn as an enemy, or the game's as it was")
    for _, k in ipairs({ { widget = true }, { widget = true, attack = true }, { me = true, player = true }, { thing = true } }) do
        local is, _, why = both(k)
        t:ok(is == false and type(why) == "string", "the game's in any case: " .. tostring(why))
    end
end)

ns:Register("test", "nameplates: the colours of a friend, another player and one of the town (26.53.188)", function(t)
    local class = S.ClassTone("PRIEST")
    t:ok(class == nil or O.Tone("friend", "PRIEST", 5, false) == class, "health by class: the class's own")
    t:eq(O.Tone("friend", nil, 5, false), S.FRIENDLY, "green, if you chose that for the unit frames")
    t:eq(O.Tone("friend", "PRIEST", 5, true), S.TAPPED, "not online: grey")
    t:eq(O.Tone("friend", nil, 2, false), S.NEUTRAL, "the other side, and you can't fight: yellow, never red")
    t:eq(O.Tone("foe", nil, 2, false), S.HOSTILE, "one you can fight: red")
    t:eq(O.Tone("calm", nil, 5, false), S.FRIENDLY, "one of the town: green")
    local r, g, b = ns.unitFrames.ReactionColor(5)
    t:ok(r == S.FRIENDLY[1] and g == S.FRIENDLY[2] and b == S.FRIENDLY[3], "the unit frames' green is the same one")
end)

ns:Register("test", "names: the colour says whose side, by the game's own word, else by Flow's rule (26.53.260)", function(t)
    local NT = ns.nameTone
    local RED, YELLOW, GREEN, BLUE = NT.RED, NT.YELLOW, NT.GREEN, NT.BLUE
    for _, d in ipairs({
        { { feels = 2 }, RED, "a hostile mob" }, { { feels = 4 }, YELLOW, "a neutral one" }, { { feels = 4, angry = true }, RED, "a neutral one that fights you" }, { { feels = 5 }, GREEN, "somebody of the town" },
        { { attack = true }, RED, "one whose reaction is hidden and you can attack" }, { {}, YELLOW, "nothing known" },
        { { player = true }, BLUE, "a player, not flagged" }, { { player = true, pvp = true }, GREEN, "flagged, and you can't fight" },
        { { player = true, attack = true, attacks = true, pvp = true }, RED, "one you can fight" }, { { player = true, attack = true, attacks = false }, YELLOW, "one you can fight who can't fight you: you aren't flagged" },
    }) do t:eq(NT.Guess(d[1]), d[2], d[3]) end
    local facts, r, g, b = { feels = 2 }, 1, 0, 0
    with(NT, { Facts = function() return facts end, Game = function() return r, g, b end, seen = {}, guessed = 0 }, function()
        local red = NT.Side("x")
        t:ok(red[1] > 0.95 and red[2] > 0.4 and red[2] < 0.6 and NT.Side("x") == red, "softened, so that it can be read; the same table each time")
        facts, r, b = { player = true }, 0, 1
        local blue = NT.Side("x")
        t:ok(blue[3] > 0.95 and blue[1] > 0.4, "pure blue too")
        facts = { player = true, feels = 2 }; r, g, b = 0, 1, 0
        t:ok(NT.Side("x")[2] > 0.95, "the game's word goes before Flow's rule")
        facts, r, g, b = { feels = 4, angry = true }, 1, 1, 0
        t:eq(NT.Side("x"), red, "a neutral one that turns on you: red")
        facts = { feels = 2, tapped = true }
        local grey = NT.Side("x")
        t:ok(grey[1] == grey[2] and grey[2] == grey[3], "somebody else's: grey")
        r, g, b = nil, nil, nil
        facts = { feels = 2 }
        t:eq(NT.Side("x"), red, "the game says nothing: by Flow's rule")
        t:eq(NT.guessed, 1, "counted")
        t:ok(table.concat(NT.Lines(), "\n"):find("creature, reaction 2: 1.00 0.00 0.00", 1, true), "what the game gave is in the diagnostics")
        local was = ns.db.bars.names
        ns.db.bars.names = "white"
        t:eq(NT.For("x", "PRIEST"), nil, "White: none")
        ns.db.bars.names = "class"
        t:ok(NT.For("x", "PRIEST") == (S.ClassTone("PRIEST") or red) and NT.For("x") == red, "Class: a player's class, everybody else as before")
        ns.db.bars.names = was
    end)
    t:runs("the game's own calls", NT.Side, "player")
end)

ns:Register("test", "nameplates: a name's colour changes as somebody does: flagged, or a neutral one that turns on you (26.53.260)", function(t)
    stage(function(is, a)
        local function hear(event) local rec = O._mine[a]; rec.ev:GetScript("OnEvent")(rec.ev, event, "player") end
        local function named() local r, g, b = O.Of(a).name:GetTextColor(); return r > b + 0.2 and g > b + 0.2 and "yellow" or r > g + 0.2 and "red" or b > r + 0.2 and "blue" or g > r + 0.2 and "green" or "grey" end
        is.player = but("friend", {}); O.Take("player")
        t:eq(named(), "blue", "a player, not flagged")
        is.player = but("friend", { pvp = true }); hear("UNIT_FACTION")
        t:eq(named(), "green", "flagged, and you can't fight")
        is.player = WHO.foe; hear("UNIT_FACTION")
        t:eq(named(), "red", "and now you can")
        is.player = but("mob", { feels = 4 }); O.Take("player")
        t:eq(named(), "yellow", "a neutral mob")
        is.player = but("mob", { feels = 4, angry = true }); hear("UNIT_FLAGS")
        t:eq(named(), "red", "it turns on you")
        is.player = but("mob", { tapped = true }); hear("UNIT_FLAGS")
        t:eq(named(), "grey", "somebody else's")
    end)
end)

ns:Register("test", "nameplates: a friend's has no threat, no points, no line and no colours for how hard (26.53.188)", function(t)
    stage(function(is, a, ua)
        is.player = but("friend", { mark = 3 })
        O.Take("player")
        local f = O.Of(a)
        t:ok(f and f.who == "friend" and through(ua) and f.health:IsShown(), "Flow's, with a health bar")
        t:ok(f.square.tone == "plain" and f.square.index == 3, "its level in the plain colour, its raid mark there")
        S.Target(f, false)
        t:eq(f.what, "", "numbers only as your target")
        S.Target(f, true)
        t:ok(f.what == "health" and not f.share:IsShown(), "as your target its health, and no share of threat")
        S.Notch(f, true, 0.2)
        t:ok(not f.notch:IsShown(), "no line for a finishing blow")
        S.Threat(f, { mode = "pull", mine = 50, n = 1, vals = { 100 } })
        t:ok(not f.has.threat, "no threat line")
        is.player = but("friend", { class = "worldboss" })
        O._mine[a].ev:GetScript("OnEvent")(O._mine[a].ev, "UNIT_CLASSIFICATION_CHANGED")
        t:ok(f.square.key == nil, "no dragon")
    end)
end)

ns:Register("test", "nameplates: a player you can fight: the name red, no raid mark as in the game's (26.53.188)", function(t)
    stage(function(is, a)
        is.player = but("foe", { mark = 8 })
        O.Take("player")
        local f = O.Of(a)
        t:ok(f.who == "foe" and not f.ally and red(f), "the name in red")
        t:ok(f.square.index == nil and f.square.tone ~= "plain", "no raid mark; its level says how hard")
        S.Target(f, true)
        t:ok(red(f) and f.what == "health", "your target: still red, and with its numbers")
        S.Notch(f, true, 0.2)
        t:ok(f.notch:IsShown(), "and the line for a finishing blow")
    end)
end)

ns:Register("test", "nameplates: one of the town is a level and a name in the middle, and has a bar once it's hurt (26.53.188)", function(t)
    stage(function(is, a)
        is.player = but("calm", {})
        O.Take("player")
        local f, rec = O.Of(a), O._mine[a]
        local function hear(event) rec.ev:GetScript("OnEvent")(rec.ev, event) end
        t:ok(f.has.bare and not f.health:IsShown() and not f.black:IsShown(), "no bar")
        t:ok(f.square.look == "name" and f.square.text == "20" and f.square.key == nil, "its level before the name, and no dragon")
        local _, _, _, x = f.name:GetPoint(1)
        local left = Q.Wide("20", S.FONT) + 2
        t:near(x - left, f.wide - (x + f.name:GetWidth()), 1.1, "as much room at the left as at the right")
        S.Marks(f, { kind = "talk" }, "route")
        local _, _, _, at = f.square.right:GetPoint(1)
        t:ok(at < 0, "a quest's sign stands beside the name, not where a bar would end")
        is.player = but("calm", { hurt = true })
        hear("UNIT_HEALTH")
        t:ok(not f.has.bare and f.health:IsShown() and f.inset == 0, "hurt: a bar")
        _, _, _, x = f.name:GetPoint(1)
        t:near(x, left, 0.01, "and its name at the left, as everybody's")
        _, _, _, at = f.square.right:GetPoint(1)
        t:near(at, S.PAST, 0.01, "the sign past the bar")
        is.player = WHO.calm
        hear("UNIT_HEALTH")
        t:ok(f.has.bare and not f.health:IsShown(), "whole again: the name alone")
        S.Cast(f, { name = "Heal", start = GetTime() * 1000, finish = GetTime() * 1000 + 2000 })
        t:ok(f.health:IsShown() and f.spell:IsShown() and not f.has.bare, "it casts: drawn whole, for as long as that")
        S.CastOver(f)
        t:ok(f.has.bare and not f.spell:IsShown() and f.name:IsShown(), "and the name again")
        f.named = HID
        t:runs("a name the game hides", S.Place, f)
        t:ok(f.inset == 0 and math.abs(f.name:GetWidth() - f.wide) < 0.1, "can't be measured: in the middle of all the room")
    end)
end)

ns:Register("test", "nameplates: a friend by name alone, where that's your setting of the game's (26.53.188)", function(t)
    stage(function(is, a)
        is.player = but("friend", { [O.NAME_ONLY] = "1", hurt = true })
        O.Take("player")
        local f = O.Of(a)
        t:ok(f.has.bare and not f.health:IsShown() and f.square.text == "", "no bar and no level, hurt or not")
        O.Give(a)
        is.player = WHO.friend
        O.Take("player")
        t:ok(not f.has.bare and f.health:IsShown() and f.square.text == "20" and f.own == false, "the setting off: both are back")
    end)
end)

ns:Register("test", "nameplates: healing on its way to a friend, and a shield, after its health; hidden ones only handed on (26.53.188)", function(t)
    stage(function(is, a)
        is.player = but("friend", { heal = 0 })
        O.Take("player")
        local f, rec = O.Of(a), O._mine[a]
        t:eq(f.coming, nil, "none on its way: nothing is made")
        is.player = but("friend", { heal = 30, shield = 12 })
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_HEAL_PREDICTION")
        t:ok(f.clip:IsShown() and f.coming:GetValue() > 0 and f.shield:GetValue() > 0, "both there")
        local got
        f.coming.SetMinMaxValues, f.shield.SetMinMaxValues = function() end, function() end
        f.coming.SetValue = function(_, v) got = v end
        with(Q, { Hidden = hidden }, function() t:runs("a hidden one", S.Coming, f, HID, HID) end)
        t:ok(hidden(got) and f.clip:IsShown(), "goes to the bar as it is")
        f.coming.SetValue, f.coming.SetMinMaxValues, f.shield.SetMinMaxValues = nil, nil, nil
        O.Give(a)
        is.player = WHO.mob
        O.Take("player")
        t:ok(not f.clip:IsShown(), "an enemy on the same nameplate has none")
    end)
end)

ns:Register("test", "nameplates: one drawing goes from a friend to an enemy to one of the town and back, right each time (26.53.188)", function(t)
    stage(function(is, a, ua, _, _, db)
        db.level = "soft"
        local f
        for _, who in ipairs({ "friend", "mob", "calm", "mob", "foe", "calm", "friend", "mob" }) do
            is.player = WHO[who]
            O.Take("player")
            f = O.Of(a)
            if f then S.Target(f, false) end                 -- (you may have yourself as your target now)
            local mob, calm = who == "mob", who == "calm"
            t:ok(f and through(ua) and (f.who or "mob") == who, who .. ": drawn as one")
            t:ok(f.health:IsShown() == not calm and (f.has.bare or false) == calm, who .. ": its bar")
            t:eq(f.square.look, calm and "name" or "soft", who .. ": its level where it belongs")
            t:ok(red(f) == (who == "foe" or mob) and f.tint, who .. ": its name's colour")
            t:ok(f.ally == (who == "friend" or calm) and (mob or calm or f.inset == 0), who .. ": what it may have")
            local _, _, _, x = f.square:GetPoint(1)
            t:ok(calm or math.abs(x + S.BESIDE) < 0.01, who .. ": what stands beside it")
            -- (26.53.192: one check for all three failed in the game and didn't say which. It was the colour: whoever plays is their own friend.)
            if mob then
                t:eq(f.what, "amount", "an enemy: as ever, its health")
                t:eq(f.own, false, "an enemy: with your own choices")
                t:eq(table.concat(f.tone or {}, " "), table.concat(S.HOSTILE, " "), "an enemy: a red bar")
            end
        end
    end)
end)

ns:Register("test", "nameplates: somebody changes sides while the nameplate is up (26.53.188)", function(t)
    stage(function(is, a, ua, _, _, db)
        is.player = WHO.friend
        O.Take("player")
        local rec = O._mine[a]
        is.player = WHO.foe
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_FACTION")
        t:ok(O.Of(a) and O.Of(a).who == "foe", "a duel: an enemy")
        is.player = WHO.friend
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_FLAGS")
        t:ok(O.Of(a) and O.Of(a).who == "friend", "over: a friend again")
        db.whose = "enemies"
        is.player = WHO.mob
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_FACTION")
        t:ok(O.Of(a) and not O.Of(a).who, "one of a quest turns on you")
        is.player = WHO.calm
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_FACTION")
        t:ok(O.Of(a) == nil and seen(ua), "and back, with Enemies only: the game's own, whole")
    end)
end)

ns:Register("test", "nameplates: on a player's the game's flag sign stays, beyond Flow's, and goes back (26.53.188)", function(t)
    stage(function(is, a, ua)
        local flag, buffs = ua.ClassificationFrame, ua.AurasFrame.BuffListFrame
        for _, who in ipairs({ "friend", "foe" }) do
            is.player = WHO[who]
            O.Take("player")
            t:ok(flag:GetAlpha() == 1 and select(2, flag:GetPoint(1)) == O.Of(a).left, who .. ": who carries the flag is still told, clear of the level")
            t:eq(select(2, buffs:GetPoint(1)), flag, who .. ": the buffs hang on it as ever")
            O.Give(a)
            local p, on, to, x = flag:GetPoint(1)
            t:ok(p == "RIGHT" and on == ua.RaidTargetFrame and to == "LEFT" and math.abs(x) < 0.01, who .. ": back where the game has it")
        end
        flag.SetPoint = function() error("not allowed") end
        is.player = WHO.friend
        O.Take("player")
        t:ok(O.Of(a) and O.Of(a).low and O.stuck == nil, "it won't be moved: that one's signs make way, no enemy's")
        is.player = WHO.mob
        O.Take("player")
        t:ok(O.Of(a) and not O.Of(a).low, "the next enemy there has them at its sides")
        flag.SetPoint = nil
    end)
end)

ns:Register("test", "nameplates: something breaks on a friend's, a player's or one of the town's: that one is the game's, whole (26.53.188)", function(t)
    local function no() error("made up by a self-test", 0) end
    for _, d in ipairs({ { "friend", "ClassOf" }, { "foe", "Feels" }, { "calm", "Hurt" }, { "friend", "Incoming" } }) do
        stage(function(is, a, ua, b, ub)
            is.player, is.pet = WHO[d[1]], WHO.mob
            O.Take("pet")
            with(O, { [d[2]] = no }, function() t:runs(d[1] .. ", while it's drawn", O.Take, "player") end)
            t:ok(O.Of(a) == nil and seen(ua) and ua.ClassificationFrame:GetAlpha() == 1, d[1] .. ": the game's own, whole")
            t:ok(O.On() and O.Of(b) and through(ub) and O.stats.slips == 1, "counted, and the enemy's stays Flow's")
            O.Take("player")
            t:ok(O.Of(a) and through(ua), "the next time it's drawn again")
            with(O, { NameOf = no }, function() local ev = O._mine[a].ev; t:runs("at an event", ev:GetScript("OnEvent"), ev, "UNIT_NAME_UPDATE") end)
            t:ok(O.Of(a) == nil and seen(ua), "at an event: the same")
        end)
    end
end)

ns:Register("test", "nameplates: an enemy that sneaks is never taken for one of the town (26.53.253)", function(t)
    local function whose(k) return (O.Whose(k, true)) end
    t:eq(whose({ attack = false, feels = 2 }), "mob", "hostile, though the game says you can't attack it now")
    t:eq(whose({ attack = false, feels = 4, wanted = true }), "mob", "neutral, and a quest of yours wants it killed")
    t:eq(whose({ feels = 2 }), "mob", "hostile, whether you can attack it hidden")
    t:eq(whose({}), "mob", "all of it hidden: an enemy")
    t:eq(whose({ feels = 5 }), "calm", "friendly, the rest hidden: one of the town")
    t:eq(whose({ attack = false, feels = 4 }), "calm", "neutral and not to be attacked, as the goblins of Booty Bay: one of the town")
    t:eq(whose({ attack = false, feels = 5, wanted = true }), "calm", "friendly, whatever a quest counts: one of the town")
    t:eq(whose({ attack = false, feels = 2, owned = true }), "calm", "a pet of the other side you can't attack: as before")
    t:eq(whose({ attack = false, feels = 2, player = true }), "friend", "a player of the other side you can't attack: as before")
    t:eq(whose({ feels = 2, player = true }), "foe", "one of whom the game hides that: a foe")
    t:ok(O.Whose({ attack = false, feels = 2 }, false) == "mob", "under Enemies only too")
    stage(function(is, a)
        is.player = { attack = false, feels = 4 }
        O.Take("player")
        local rec = O._mine[a]
        t:eq(rec.kind, "calm", "taken for one of the town")
        is.player = { attack = true, feels = 2 }
        rec.ev:GetScript("OnEvent")(rec.ev, "UNIT_AURA", "player")
        t:eq(O._mine[a] and O._mine[a].kind, "mob", "what's on it changed: asked again, and an enemy")
        is.player = { attack = false, feels = 4 }
        O.Give(a); O.Take("player")
        is.player = { attack = false, feels = 4, wanted = true }
        rec = O._mine[a]
        rec.f.target = true; rec.kind = "calm"
        with(S, { Target = function() end }, function() rec.ev:GetScript("OnEvent")(rec.ev, "PLAYER_TARGET_CHANGED") end)
        t:eq(O._mine[a] and O._mine[a].kind, "mob", "targeted: asked again")
    end)
end)

ns:Register("test", "nameplates: who has none, and why, is kept: your target, and players you point at, never a name (26.53.263)", function(t)
    local M = ns.plateMissing
    stage(function(is, a)
        ns.db.plateOwn.noBar = nil
        local list = function() return ns.db.plateOwn.noBar or {} end
        local who, has, id, of = {}, false, 0, O.PlateOf
        with(M, { Alive = function() return true end, Id = function() return id end, Settings = function() return "made up" end,
            Facts = function() local e = {}; for k, v in pairs(who) do e[k] = v end return e end }, function()
            with(O, { NameOf = function() return "Syndicate Prowler" end, PlateOf = function(unit) if unit == "target" or unit == "mouseover" then return has and a or nil end return of(unit) end }, function()
                local function first() return list()[1] and M.Words(list()[1]) or "" end
                who = { attack = true, feels = 2, wanted = true }
                M.Look("target")
                t:ok(#list() == 1 and first():find("Syndicate Prowler: the game gives it no nameplate", 1, true) and first():find("wants it killed", 1, true), "a mob with no nameplate")
                M.Count("nameplate1", "mob")
                t:ok(list()[1].came, "and one came later")
                who = { feels = 2 }
                M.Look("target")
                t:ok(first():find("attack it: hidden", 1, true), "what the game hides: said so")
                who = { attack = false, feels = 6 }
                M.Look("target")
                t:eq(#list(), 2, "somebody of the town: as it should be")
                who = { attack = false, feels = 2, player = true, side = "other", pvp = false }
                M.Look("target")
                t:ok(first():find("a player of the other side, not flagged: the game gives it no nameplate", 1, true) and not first():find("Prowler", 1, true) and list()[1].name == nil, "a player of the other side: said so, without a name")
                id = 1; M.Look("mouseover", true); M.Look("mouseover", true)
                t:ok(#list() == 4 and first():find("pointed at a player", 1, true), "pointed at: noted, and the same one not again at once")
                who = { attack = false, feels = 5, player = true, side = "own", pvp = false }
                id = 2; has = true; is.player = but("friend", {}); O.Take("player")
                M.Look("mouseover", true)
                t:eq(#list(), 4, "one of your side with a nameplate that shows: nothing to say")
                who.side = "other"; id = 3
                M.Look("mouseover", true)
                t:ok(#list() == 5 and first():find("Flow's, taken for friend", 1, true), "of the other side: noted all the same, and what Flow took them for")
                who = { attack = true, feels = 2 }
                is.player = WHO.mob; O.Take("player"); M.Look("target")
                t:eq(#list(), 5, "a mob with its health bar: nothing")
                M.Look("mouseover", true)
                t:eq(#list(), 5, "a mob pointed at: never")
                has = false
                for _ = 1, 15 do M.Look("target") end
                t:eq(#list(), M.KEEP, "the last ten")
                t:ok(table.concat(O.Lines(), "\n"):find("Syndicate Prowler", 1, true), "in the diagnostics")
            end)
            M.sides = {}
            who = { player = true, side = "other", pvp = true }; M.Count("x", "foe"); M.Count("x", "foe")
            who = { player = true, side = "other", pvp = false }; M.Count("x", "friend")
            who = { player = true, side = "own", pvp = false }; M.Count("x", nil)
            who = { attack = true }; M.Count("x", "mob")
            t:ok(O.TIP:find("the other side who isn't flagged for PvP has no nameplate", 1, true), "the tick says who gets none from the game (26.53.288)")
            t:ok(M.sides["a player of the other side, flagged for PvP, taken for foe"] == 2 and M.sides["a player of the other side, not flagged, taken for friend"] == 1
                and M.sides["a player of your side, not flagged, left to the game"] == 1, "counted by side and by what Flow took them for")
            t:ok(M.Lines()[1]:find("taken for foe 2", 1, true), "and said")
        end)
        ns.db.plateOwn.noBar = nil
    end)
    t:runs("the game's own calls", M.Facts, "player")
    t:runs("its settings", M.Settings)
end)

ns:Register("test", "nameplates: whoever there is, either Flow's nameplate or the game's can be seen (26.53.263)", function(t)
    stage(function(is, a, ua)
        for _, attack in ipairs({ "yes", "no", "hidden" }) do
            for _, player in ipairs({ true, false }) do
                for feels = 0, 8 do
                    for _, all in ipairs({ true, false }) do
                        is.player = { player = player, feels = feels > 0 and feels or nil, name = "Somebody", token = player and "ROGUE" or nil }
                        if attack ~= "hidden" then is.player.attack = attack == "yes" end
                        ns.db.plateOwn.whose = not all and "enemies" or nil
                        O.Take("player")
                        local f = O.Of(a)
                        local ours = f and f:IsShown() and (f.health:IsShown() or f.name:IsShown()) or false
                        t:ok(ours ~= seen(ua) and (ours or seen(ua)), string.format("attack %s, player %s, reaction %d, everyone %s", attack, tostring(player), feels, tostring(all)))
                        O.Give(a)
                        t:ok(seen(ua), "given back: the game's")
                    end
                end
            end
        end
    end)
end)

ns:Register("test", "nameplates: a step after the next has a smaller, fainter (o) on a name too (26.53.188)", function(t)
    stage(function(is, a)
        is.player = WHO.calm
        O.Take("player")
        local f = O.Of(a)
        S.Marks(f, nil, "route")
        local ring = f.square.now.ring
        local wide, strong = ring:GetWidth(), select(4, ring:GetVertexColor())
        S.Marks(f, nil, "next")
        t:ok(ring:IsShown() and ring:GetWidth() < wide and (select(4, ring:GetVertexColor()) or 1) <= (strong or 1), "there, and less than the one for now")
    end)
end)

ns:Register("test", "nameplates: Everyone says when the game shows friends none (26.53.188)", function(t)
    local F = ns.friendPlates
    F.stand = { [F.EACH.players] = "0", [F.EACH.people] = "1" }
    t:ok(O.WhoseTip("all"):find("Friendly players have no nameplates now", 1, true) and not O.WhoseTip("enemies"):find("no nameplates now", 1, true), "under Everyone, not under Enemies only")
    t:ok(table.concat(O.Lines(), "\n"):find("Friendly players have no nameplates now", 1, true), "and in the diagnostics")
    F.stand[F.EACH.players] = "1"
    t:ok(not O.WhoseTip("all"):find("no nameplates now", 1, true), "both on: nothing to say")
end)

ns:Register("test", "click: Everyone or Enemies only changes the nameplates at once, and /flow plates the same (26.53.188)", function(t)
    local X, back = ns.plateThreat.sample, ns.tests.HudWas()
    stage(function(is, a, ua, _, _, db)
        is.player = WHO.friend
        local units, had = O._units, O._units.player
        units.player = true
        local ok, err = pcall(function()
            ns.editPanes.Show("plates")
            local function click(key)
                local lines = X.page.lines
                local c = lines:Find("whose", key)
                t:runs("a click on " .. key, c:GetScript("OnClick"), c)
                t:ok(lines:Find("whose", key):GetChecked() and not lines:Find("whose", key == "all" and "enemies" or "all"):GetChecked(), key .. ": that one is lit, the other isn't")
            end
            O.Take("player")
            t:ok(O.Everyone() and O.Of(a), "nothing chosen: everyone")
            click("enemies")
            t:ok(db.whose == "enemies" and O.Of(a) == nil and seen(ua), "Enemies only: a friend's is the game's at once")
            click("all")
            t:ok(db.whose == nil and O.Of(a) and through(ua), "Everyone: Flow's again")
            local say = ns.Print
            ns.Print = function() end
            t:runs("/flow plates enemies", ns.commands.plates, "enemies")
            local few = db.whose
            t:runs("/flow plates everyone", ns.commands.plates, "everyone")
            ns.Print = say
            t:ok(few == "enemies" and db.whose == nil, "typed: the same choice")
            local has = {}
            for i, row in ipairs(X.ROWS) do if row.who then has[row.who] = X.page.plates[i] end end
            t:ok(has.friend and has.friend.who == "friend" and has.friend.ally, "a sample of a friend")
        end)
        units.player = had
        back()
        if not ok then error(err, 0) end
    end)
end)
