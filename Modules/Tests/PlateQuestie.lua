-- Flow - Tests/PlateQuestie.lua: Questie's icon isn't shown on a nameplate of Flow's that has Flow's own sign (26.53.286, Modules/PlateQuestie.lua). Questie is
-- made up: its frames as its QuestieNameplate.lua makes them, its settings a table that must stay as it is.
local _, ns = ...
local with = ns.tests.With
local PQ, O, S, Q = ns.plateQuestie, ns.plateOwn, ns.plateSlim, ns.plateSquare

local SLAY, LOOT = "Interface\\Addons\\Questie\\Icons\\slay.blp", "Interface\\Addons\\Questie\\Icons\\loot.blp"
local PICTURES = { slay = SLAY, loot = LOOT }
local KILL = { kind = "kill", label = "2/15" }

local function plateOf()
    local plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(140, 50)
    plate.FlowThreatBar, plate.FlowThreat, plate.FlowQuestMark = false, false, false
    local uf = CreateFrame("Frame", nil, plate)
    plate.UnitFrame = uf
    for _, key in ipairs({ "HealthBarsContainer", "CastBarsContainer", "LevelFrame", "ClassificationFrame", "RaidTargetFrame" }) do uf[key] = CreateFrame("Frame", nil, uf) end
    uf.AurasFrame = false
    uf.RaidTargetFrame:Hide()
    uf.name = uf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    return plate
end
-- Questie puts a frame of its own there: a new one, or one it had elsewhere.
local function hang(plate, frame)
    if not frame then
        frame = CreateFrame("Frame")
        frame.Icon = frame:CreateTexture(nil, "ARTWORK")
    end
    frame:SetParent(plate)
    frame.Icon:SetTexture(SLAY); frame.lastIcon = SLAY
    frame:Show()
    return frame
end
-- fn(plate on "player", plate on "pet", is, db, profile). is.icon: Questie has an icon for them; is.facts: who stands there.
local function stage(fn)
    local was = ns.db.plateOwn
    ns.db.plateOwn = { on = true }
    local a, b = plateOf(), plateOf()
    local is, profile = { icon = true, facts = { attack = true }, quests = true }, { nameplateEnabled = true, nameplateX = -17, nameplateScale = 1 }
    local ok, err = pcall(function()
        with(PQ, "Pictures", function() return PICTURES end, function() with(ns.questieIcon, "Profile", function() return profile end, function()
        with(ns.questieIcon, "Doubled", function() return is.quests end, function() with(O, "Questies", function() if is.icon then return -17, 16 end end, function()
        with(O, "PlateOf", function(unit) return unit == "player" and a or unit == "pet" and b or nil end, function() with(O, "Facts", function() return is.facts end, function()
        with(O, "CastNow", function() return false end, function() with(O, "Hurt", function() return true end, function()
            fn(a, b, is, ns.db.plateOwn, profile)
        end) end) end) end) end) end) end) end)
    end)
    pcall(O.Give, a); pcall(O.Give, b)
    a:Hide(); b:Hide()
    ns.db.plateOwn = was
    if not ok then error(err, 0) end
end
local function sign(plate, todo) S.Marks(O.Of(plate), todo, nil) end

ns:Register("test", "Questie's icon: which frame is Questie's: by the picture it notes on it, never another", function(t)
    local plate = plateOf()
    local theirs = hang(plate)
    t:ok(PQ.Is(theirs, PICTURES), "Questie's")
    local other = CreateFrame("Frame", nil, plate)
    other.Icon = other:CreateTexture()
    t:ok(not PQ.Is(other, PICTURES), "somebody else's with an icon: not")
    other.lastIcon = "Interface\\Icons\\Spell_Nature_Regeneration"
    t:ok(not PQ.Is(other, PICTURES), "nor one that notes another picture")
    other.Icon, other.lastIcon = nil, SLAY
    t:ok(not PQ.Is(other, PICTURES) and not PQ.Is(theirs, nil) and not PQ.Is(nil, PICTURES), "no icon, no Questie, no frame: not")
    with(PQ, "Pictures", function() return PICTURES end, function()
        t:eq(PQ.Find(plate), theirs, "found among all there is on a nameplate")
        theirs:Hide()
        t:eq(PQ.Find(plate), nil, "one it has put away: not")
    end)
    plate:Hide()
end)

ns:Register("test", "Questie's icon: out of sight where Flow's sign is, whoever was there first, and back when the nameplate goes", function(t)
    stage(function(a, _, _, _, profile)
        local theirs = hang(a)
        O.Take("player")
        t:eq(theirs:GetAlpha(), 1, "no sign of Flow's yet: it's all there is")
        local far = S.Side(O.Of(a))
        sign(a, KILL)
        t:eq(theirs:GetAlpha(), 0, "Flow's sign: Questie's goes")
        t:ok(theirs:IsShown() and S.Side(O.Of(a)) < far, "only out of sight, and the level is back beside the bars")
        sign(a, nil)
        t:eq(theirs:GetAlpha(), 0, "Flow's count is full a moment before Questie's: it doesn't jump back")
        O.Give(a)
        t:eq(theirs:GetAlpha(), 1, "the nameplate goes: as it was")
        t:ok(profile.nameplateEnabled == true and profile.nameplateX == -17, "nothing of its settings is touched")
        -- Flow first.
        theirs:Hide()
        O.Take("player")
        sign(a, KILL)
        local new = hang(a)
        t:eq(new:GetAlpha(), 1, "Questie a moment later")
        PQ.Again()
        t:ok(new:GetAlpha() == 0 and PQ.stats.later == 1, "a frame later it's out of sight")
    end)
end)

ns:Register("test", "Questie's icon: a frame it uses again elsewhere is never invisible there, and goes again where Flow's sign is", function(t)
    stage(function(a, b, is)
        local theirs = hang(a)
        O.Take("player")
        sign(a, KILL)
        t:eq(theirs:GetAlpha(), 0, "out of sight")
        theirs:Hide()
        t:eq(theirs:GetAlpha(), 1, "Questie puts it away: as it was")
        hang(b, theirs)
        t:eq(theirs:GetAlpha(), 1, "on a nameplate that isn't Flow's: seen")
        theirs:Hide()
        O.Take("pet")
        sign(b, KILL)
        hang(b, theirs)
        t:eq(theirs:GetAlpha(), 0, "on one with Flow's sign: gone at once, without a search")
        is.quests = false
        sign(b, nil)
        t:eq(theirs:GetAlpha(), 1, "Flow's quest signs off: Questie's again")
    end)
end)

ns:Register("test", "Questie's icon: both, if you want both, and the level makes way; an error gives it back", function(t)
    stage(function(a, _, _, db)
        local theirs = hang(a)
        O.Take("player")
        sign(a, KILL)
        local near = S.Side(O.Of(a))
        PQ.SetToo(true)
        t:ok(theirs:GetAlpha() == 1 and db.questie == true and S.Side(O.Of(a)) > near, "ticked: both, at once")
        PQ.SetToo(false)
        t:ok(theirs:GetAlpha() == 0 and db.questie == nil and S.Side(O.Of(a)) == near, "unticked: Flow's alone")
        ns.fallBack.OnPurpose(function()
            with(PQ, "Look", function() error("made up by a self-test", 0) end, function() sign(a, KILL) end)
            t:ok(O.Down("questie") and O.broken == nil and O.Of(a) ~= nil, "an error: that alone is off")
            t:ok(theirs:GetAlpha() == 1 and S.Side(O.Of(a)) > near, "Questie's icon is back, and the level clear of it")
        end)
        wipe(ns.fallBack.down)
    end)
end)

ns:Register("test", "Questie's icon: looked for twice at most, and not at all without a sign of Flow's", function(t)
    stage(function(a, _, is)
        local looks = 0
        local find = PQ.Find
        with(PQ, "Find", function(...) looks = looks + 1; return find(...) end, function()
            O.Take("player")
            for _ = 1, 50 do sign(a, nil) end
            t:eq(looks, 0, "no sign: no look")
            for i = 1, 50 do sign(a, { kind = "kill", label = i .. "/50" }) end
            t:eq(looks, 1, "fifty counts: one look")
            PQ.Again(); PQ.Again()
            t:ok(looks == 2 and PQ.stats.none == 1, "one more a frame later, and then it's known: none there")
            O.Give(a)
            is.icon = false
            O.Take("player")
            sign(a, KILL)
            PQ.Again()
            t:eq(looks, 3, "Questie says it has none for this one: once")
        end)
        t:ok(PQ.Line():find("not shown where Flow's sign is", 1, true), "the diagnostics say how it is: " .. PQ.Line())
    end)
end)

ns:Register("test", "nameplates: a buff running out on a friend you're sent to stands outward of the count and the (o) (26.53.286)", function(t)
    local f = S.New(UIParent)
    S.Who(f, "friend")
    S.Place(f)
    S.Marks(f, { kind = "talk", label = "1/2" }, "route")
    local past, P, q = S.Past(f), f.square.plan, f.square
    t:ok(P.beyond and select(2, q.now.ring:GetPoint(1)) == q.right, "the (o) at the right")
    ns.plateBuffs.Sign(f, { spell = "Thorns", ends = GetTime() + 50, lasts = 600 })
    local size = ns.plateBuffs.Size(f.lay, f.k)
    t:near(S.Past(f), past + ns.plateBuffs.APART + size, 0.01, "the buff past both, nothing of it on them")
    S.all[f] = nil
    f:Hide()
end)

ns:Register("test", "nameplates: a unit frame's (o) keeps its corner of the picture, a nameplate's never goes there (26.53.286)", function(t)
    local P = Q.Plan({ picture = 40, now = true, at = { x = 0, y = 0 } }, 40, false, false, {})
    t:ok(not P.beyond and P.now.x > P.picture.x and P.now.y > P.picture.y and P.far == 0, "a unit frame's: the upper corner next to the bars")
    P = Q.Plan({ picture = 40, now = true }, 40, false, false, {})
    t:ok(P.beyond and P.now.x > 0 and P.far > 0, "a nameplate's: at the other end of the bars")
end)
