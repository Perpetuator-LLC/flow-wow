-- Self-tests for the arrow's first seconds after a login or a /reload (Nav/FirstWay.lua, 26.53.151).

local _, ns = ...
local with = ns.tests.With

-- A load of its own: the world there for `since` seconds, nothing gathered yet, the quest data readable.
-- fn(W, set): set.source, set.owed and set.job are what Flow is told of the quest data, the step at logout and a plan being made.
local function load(since, fn)
    local W, N = ns.firstWay, ns.nav
    local set = { source = {} }
    local stands = {
        { W, "over", nil }, { W, "late", nil }, { W, "readyAt", nil }, { W, "firstAt", nil }, { W, "world", GetTime() - since }, { N, "gatheredAt", nil },
        { W, "QuestieInstalled", function() return true end }, { W, "Owed", function() return set.owed end },
        { ns.quests, "Source", function() return set.source end }, { ns.planJob, "Is", function() return set.job end },
        { N, "RequestCollect", function() set.asked = (set.asked or 0) + 1 end }, { N, "Poke", function() end },
    }
    local function nest(i)
        local s = stands[i]
        if not s then return fn(W, set) end
        with(s[1], s[2], s[3], function() nest(i + 1) end)
    end
    nest(1)
end
local function arrow()
    local f = CreateFrame("Frame", nil, UIParent)
    f.text, f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"), f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.arrow, f.prof = CreateFrame("Frame", nil, f), CreateFrame("Frame", nil, f)
    return f
end

ns:Register("test", "first way: what the arrow waits for after a load, and for how long", function(t)
    local W = ns.firstWay
    t:eq(W.Why({ since = 1, starting = true }), "quests", "the quest data can't be read yet")
    t:eq(W.Why({ since = 1 }), "steps", "nothing gathered yet")
    t:eq(W.Why({ since = 3, gathered = 0.2, owed = true }), "last", "the step you were on at logout isn't in yet")
    t:eq(W.Why({ since = 3, gathered = 0.2 }), nil, "the steps are in: nothing to wait for")
    t:eq(W.Why({ since = 6, gathered = W.LATE, owed = true }), nil, "that step doesn't come: done, or gone")
    t:eq(W.Why({ since = W.MOST + 1, starting = true }), nil, "never longer than that, whatever is missing")
    for _, why in ipairs({ "quests", "steps", "last", "order" }) do t:ok(type(W.WORDS[why]) == "string", why .. ": said in words") end
end)

ns:Register("test", "first way: no arrow before the first step is known, and no wait once there's a route", function(t)
    load(1, function(W, set)
        local f = arrow()
        f:Hide()
        t:ok(W.Say(f, nil, W.Waits()), "just loaded: nothing to point at")
        t:ok(f:IsShown() and not f.arrow:IsShown() and not f.prof:IsShown(), "only the text is there, no arrow")
        t:ok(f.text:GetText():find("Flow", 1, true) and f.sub:GetText() == W.WORDS.steps, "it says what it waits for")
        -- Gathered, and the order is being made over a few frames.
        ns.nav.gatheredAt, set.job = GetTime(), true
        t:eq(W.Waits(), nil, "the steps are in: it's asked for a step at once")
        t:ok(W.Say(f, nil, nil) and f.sub:GetText() == W.WORDS.order and not W.over, "the order isn't made yet")
        set.job = nil
        t:ok(not W.Say(f, { goal = {} }, nil), "the first step: the arrow is the route's")
        ns.nav.gatheredAt, set.source, set.owed = nil, nil, true
        t:ok(W.over and W.Waits() == nil and not W.Say(f, nil, nil), "and it's never held again before the next load")
        f:Hide()
    end)
end)

ns:Register("test", "first way: a handful of steps without the quest data isn't a route yet", function(t)
    load(1, function(W, set)
        set.source = nil
        ns.nav.gatheredAt = GetTime() - 0.5
        t:eq(W.Waits(), "quests", "gathered before the quest data could be read")
        set.source = {}
        t:eq(W.Waits(), "steps", "it can be read now: what was gathered without it doesn't count")
        t:eq(set.asked, 1, "and the steps are asked for again")
        W.Waits()
        t:eq(set.asked, 1, "once")
        W.readyAt = GetTime() - 1
        t:eq(W.Waits(), nil, "gathered with it")
        -- The step at logout doesn't come, and the steps are gathered again meanwhile.
        set.owed, W.firstAt = true, GetTime() - 1
        t:eq(W.Waits(), "last", "that step is waited for")
        W.firstAt, ns.nav.gatheredAt = GetTime() - W.LATE, GetTime()
        t:eq(W.Waits(), nil, "from the first gathering on: another one doesn't make it longer")
    end)
end)

ns:Register("test", "first way: your own waypoint is pointed at while the route is still to come", function(t)
    load(1, function(W)
        local f = arrow()
        local wait = W.Waits()
        t:ok(wait and not W.Say(f, { waypoint = true }, wait), "the arrow points at it")
        t:ok(not W.over, "and the route is still waited for")
        f:Hide()
    end)
end)

ns:Register("test", "first way: the step you were on at logout is looked for among the steps", function(t)
    local W, N, LP = ns.firstWay, ns.nav, ns.loginPromise
    local seen
    with(LP, "Pending", function(present) seen = present; return nil, not present.b end, function()
        with(N, "Goals", function() return { { key = "a" }, {} } end, function() t:ok(W.Owed() and seen.a, "not there yet") end)
        with(N, "Goals", function() return { { key = "b" } } end, function() t:ok(not W.Owed(), "there now") end)
    end)
end)

ns:Register("test", "first way: nothing stands over the arrow after a load", function(t)
    local f = ns.nav.arrowFrame
    t:ok(ns.intro == nil and ns.nav.intro == nil and ns.commands.splash == nil and ns.db.splash == nil, "the intro, its command and its setting are gone")
    if not (f and f.arrow) then t:ok(true, "(no arrow)") return end
    t:eq(f.introText, nil, "no FLOW over it, and no dark patch")
    local words = 0
    for _, child in ipairs({ f:GetChildren() }) do
        for _, r in ipairs({ child:GetRegions() }) do
            if r.GetText and r:GetText() == "FLOW" then words = words + 1 end
        end
    end
    t:eq(words, 0, "nor in any frame on it")
end)
