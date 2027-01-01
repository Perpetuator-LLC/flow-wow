-- Self-tests: Fishing's aim (26.53.172: Crafting/CraftAim.lua CA.List, SkillPlan.lua, Nav/OnYourWay.lua; 26.53.206: FishZone.lua). Where a step for it goes is
-- in FishPlan.lua's tests, its menu rows beside the others' in ProfChoice.lua's.
local _, ns = ...
local with = ns.tests.With

-- Fishing `rank` of `max`, in your plan, 240 right for your level by the crafts' curve; nothing saved stays. fn()
local function fisher(rank, max, fn)
    local pr, crafting = ns.db.prof, ns.db.crafting
    local was = { pr.choice, pr.aimAt, pr.sellFrom, crafting.aim, crafting.active }
    pr.choice, pr.aimAt, pr.sellFrom, crafting.aim, crafting.active = {}, {}, nil, {}, {}
    local ok, err = pcall(function()
        with(ns.api, "Skill", function(p) if p == "Fishing" then return rank, max elseif p == "Cooking" then return 100, 150 end end, function()
        with(ns.api, "ProfessionTarget", function() return 240 end, function() with(ns.profFocus, "On", function() return false end, function()
        with(ns, "ProfessionPlan", function() return { { name = "Fishing" } } end, function() with(ns.nav, "Includes", function() return true end, function()
        with(ns.nav, "RequestCollect", function() end, function() with(ns.quests, "LogEntries", function() return {} end, fn)
        end) end) end) end) end) end)
    end)
    pr.choice, pr.aimAt, pr.sellFrom, crafting.aim, crafting.active = was[1], was[2], was[3], was[4], was[5]
    if not ok then error(err, 0) end
end
local function row(id) for _, it in ipairs(ns.profChoice.MenuItems("Fishing")) do if it.tick == id then return it end end end

ns:Register("test", "click: Fishing's aim saves what it says, and leaves the tick for its fish alone", function(t)
    local PC, CA = ns.profChoice, ns.craftAim
    fisher(130, 150, function()
        t:ok(CA.Get("Fishing") == "water" and row("aim:water").checked, "nothing chosen: enough for the zone, and the saved word is the old one")
        t:eq(row("aim:carry"), nil, "no \"Use what I carry\": there's nothing to carry for it")
        t:ok(row("aim:water").text == "Enough for the zone I'm in" and PC.Short("Fishing") == "Zone", "its words, in the menu and on the button")
        t:eq(PC.Effect("Fishing"), "Fishing: enough for the zone I'm in. Fish kept for Cooking; the rest is sold.", "and under it")
        t:runs("keep pace", row("aim:pace").func)
        t:ok(CA.Get("Fishing") == "pace" and row("aim:pace").checked and not row("aim:water").checked, "chosen, and ticked alone")
        t:ok(ns.db.crafting.aim.Fishing == "pace" and ns.db.prof.aimAt.Fishing.key == "pace", "saved, with when")
        t:ok(PC.Of("Fishing") == "asgo" and PC.Short("Fishing") == "Pace", "nothing bought for it; its button says so")
        t:eq(PC.Effect("Fishing"), "Fishing: keep pace with my level. Fish kept for Cooking; the rest is sold.", "the line under it says both")
        t:runs("sell the fish", row("keep:Cooking").func)
        t:ok(CA.Get("Fishing") == "pace" and not row("keep:Cooking").checked, "fish sold: the aim stays")
        t:runs("not now", row("aim:notnow").func)
        t:ok(PC.IsNotNow("Fishing") and #ns:ActiveProfessionPlan() == 0 and not row("keep:Cooking").checked, "not now: no steps, and the tick as it was")
        t:runs("the cap", row("aim:cap").func)
        t:ok(CA.Get("Fishing") == "cap" and #ns:ActiveProfessionPlan() == 1, "another aim: its steps are back")
        for _, k in ipairs(CA.List("Fishing")) do t:ok(type(CA.Tip("Fishing", k)) == "string", "a tooltip of its own: " .. k) end
        t:eq(CA.Set("Fishing", "carry"), false, "a craft's aim isn't one of its")
        t:eq(CA.Set("Herbalism", "pace"), false, "and Herbalism has none")
        for _, typed in ipairs({ "water", "zone" }) do
            CA.Store("Fishing", "pace")
            local said
            with(ns, "Print", function(_, s) said = s end, function() t:runs("/flow profchoice fishing " .. typed, ns.commands.profchoice, "fishing " .. typed) end)
            t:ok(CA.Get("Fishing") == "water" and said:find("enough for the zone I'm in", 1, true), "typed, the old word and the new: " .. typed)
        end
    end)
end)

ns:Register("test", "fish aim: each aim's number, its step and what Flow Improvements says go together", function(t)
    local SP, CA = ns.skillPlan, ns.craftAim
    local function target() return SP:Targets().Fishing end
    local function advice() return (SP.Behind({ name = "Fishing", rank = 130, max = 150 }, 43)) end
    fisher(130, 150, function()
        with(ns.fishZone, "Words", function(own) return "the zone's, for " .. own end, function() t:eq(advice(), "the zone's, for 130", "the zone's water: its own words, no number for your level") end)
        with(ns.fishZone, "Target", function(own, max) return { target = own + max } end, function() t:eq(target().target, 280, "its step is the zone's too") end)
        with(ns.fishZone, "Target", function() end, function() t:ok(target() == nil and SP.Errand("Fishing", 43) == nil, "enough there: no step, from the skill plan or the errands") end)
        with(ns.api, "Skill", function() return 100, 150 end, function() t:eq(SP.Errand("Herbalism", 43), 240, "a gathering profession without an aim has the errands' as before") end)
        CA.Store("Fishing", "pace")
        t:eq(SP.Pace("Fishing", 43), 240, "keep pace: the crafts' number")
        local g = target()
        t:ok(g and g.target == 240 and g.optional, "a step to there, optional: never before your quests")
        t:eq(advice(), "Fishing is 130; aim for about 240 at level 43", "and Flow Improvements names it")
        CA.Store("Fishing", "cap")
        g = target()
        t:ok(SP.Pace("Fishing", 43) == 150 and g and g.target == 150 and g.optional, "the cap: 150")
        t:eq(advice(), "Fishing is 130; your training cap is 150", "and said so")
        ns.db.prof.choice.Fishing = "notnow"
        t:ok(target() == nil and advice() == nil, "not now: no step and no word of it")
        t:eq(SP.Behind({ name = "Herbalism", rank = 100 }, 43), "Herbalism is 100; aim for about 240 at level 43", "the others as they were")
        t:runs("Flow Improvements' own look", ns:Get("advisor", "professions").check)
    end)
    -- The crafts' rule: more than 10 behind, and then up to it.
    fisher(230, 300, function()
        CA.Store("Fishing", "pace")
        t:eq(target(), nil, "10 behind: not yet")
        ns.db.crafting.active = { Fishing = 240 }
        t:ok(target() and target().target == 240, "once begun, until you're there")
    end)
    fisher(240, 300, function() CA.Store("Fishing", "pace"); t:eq(target(), nil, "there: no step") end)
end)

ns:Register("test", "fish aim: a step done in passing is on your way while you have others, and a step once you haven't", function(t)
    local OW = ns.onYourWay
    local fish = { key = "skill:Fishing", prof = "Fishing", text = "Fish 130 -> 150, any water in Stranglethorn Vale", optional = true, anywhere = true,
        along = true, inPassing = true, points = { { map = 1434, x = 0.5, y = 0.5 } } }
    local quest, meat, bandage = { key = "900001:1" }, { key = "farm:1", along = true }, { key = "craft:1", optional = true }
    local function no() return false end
    OW.Settle({ fish, quest, meat }, no)
    t:ok(fish.along and meat.along and not quest.along, "with a quest to do: on your way")
    OW.Settle({ fish, quest }, function(key) return key == "skill:Fishing" end)
    t:eq(fish.along, nil, "put first by you: a step")
    OW.Settle({ fish, meat, bandage }, no)
    t:ok(fish.along == nil and meat.along, "nothing but optional steps left: a step; what you loot in passing stays so")
    OW.Settle({ fish, quest }, no)
    with(ns.nav, "alongGoals", { meat, fish }, function() with(ns.rareDrops, "OnWay", function() return {} end, function()
        local list = OW.List({}, OW.Groups())
        t:ok(#list == 1 and list[1].goal == fish, "listed under \"On your way\", in both windows; the meat isn't, as before")
        t:ok(OW.Row(fish):find("any water in Stranglethorn Vale", 1, true) and OW.Plain(fish) == fish.text, "in its own words")
        t:eq(#OW.Placed(fish, 1434).points, 0, "any water: no one place to point at")
        t:runs("its tooltip's lines", OW.MoreWords, { fish }, false)
    end) end)
end)

-------------------------------------------------------------------------------
-- "Enough for the zone I'm in" (26.53.206, Crafting/FishZone.lua)
-------------------------------------------------------------------------------
local ARATHI, HILLSBRAD, WETLANDS, BADLANDS, UNDERCITY, NOWHERE = 1417, 1424, 1437, 1418, 1458, 999917

-- You in `zone` at Fishing `own` (nil: not known), the clock at `at`. o: { level = FP.Now's places, whole, cast = when your last line went out, plan = the route }; fn(go): go(zone, secs) moves you.
local function inZone(zone, own, o, fn)
    local FZ = ns.fishZone
    local at, later, asked = 1000, {}, 0
    with(ns.nav, "PlayerPos", function() return zone and { map = zone } end, function() with(ns.nav, "ZoneOf", function(m) return m end, function()
    with(ns.mapZoneLevels, "OwnSkill", function() return own end, function() with(FZ, "Later", function(s) later[#later + 1] = s end, function()
    with(ns.fishPlan, "Now", function() asked = asked + 1; return { level = o.level or {}, whole = o.whole ~= false } end, function()
        with(FZ, "Clock", function() return at end, function() with(ns.fishCasts, "LastAt", function(z) return z == zone and o.cast or nil end, function()
        with(ns.nav, "plan", {}, function() with(ns.db.prof, "fishZone", {}, function()
            fn(function(to, secs) zone, at = to, at + secs; return at end, function(n) own = n end, later, function() return asked end)
        end) end) end) end)
    end) end) end) end) end)
end
local function at(zone, need) return { p = { zone = zone, name = ns.mapZoneLevels.ZONES[zone][1], need = need } } end

ns:Register("test", "fish zone: short of what the water asks is one line with both numbers; enough, no water or not known is nothing", function(t)
    local FZ, Z = ns.fishZone, ns.mapZoneLevels.ZONES
    t:eq(FZ.Say(Z[ARATHI], 105, "Hillsbrad Foothills"), "The water in Arathi Highlands needs Fishing 130, you have 105: fish in Hillsbrad Foothills first", "short, and where to go")
    t:eq(FZ.Say(Z[ARATHI], 105), "The water in Arathi Highlands needs Fishing 130, you have 105", "no place known: the numbers all the same")
    t:eq(FZ.Say(Z[1425], 130, "The Barrens"), "The water in the Hinterlands needs Fishing 205, you have 130: fish in the Barrens first", "\"the\" inside the line")
    t:eq(FZ.Say(Z[ARATHI], 129), "The water in Arathi Highlands needs Fishing 130, you have 129", "a point short is short")
    t:eq(FZ.Say(Z[ARATHI], 130), nil, "130 of 130 is enough"); t:eq(FZ.Say(Z[ARATHI], 200), nil, "and more")
    t:eq(FZ.Say(Z[BADLANDS], 1), nil, "no water"); t:eq(FZ.Say(nil, 1), nil, "a zone Flow doesn't know"); t:eq(FZ.Say(Z[ARATHI], nil), nil, "a skill the game doesn't say")
    t:eq(FZ.Numbers(Z[ARATHI], 130), "Arathi Highlands: 130, you have 130.", "the tooltip's numbers")
    t:eq(FZ.Numbers(Z[ARATHI]), "Arathi Highlands: 130.", "without yours"); t:eq(FZ.Numbers(nil, 130), nil, "no zone: none")
    t:eq(FZ.Numbers(Z[BADLANDS], 130), "Badlands has no water to fish.", "no water, said")
    local list = { at(ARATHI, 130), at(1434, 130), at(HILLSBRAD, 55) }
    t:eq(FZ.First(list, 105, ARATHI), HILLSBRAD, "never the zone itself, nor one a lure alone would do for")
    t:eq(FZ.First({ list[1] }, 105, ARATHI), nil, "none: none")
end)

ns:Register("test", "fish zone: the line stays as it is while you pass through, in a city, in flight and in a dungeon", function(t)
    local FZ = ns.fishZone
    local SHORT = "The water in Arathi Highlands needs Fishing 130, you have 105: fish in Hillsbrad Foothills first"
    inZone(ARATHI, 105, { level = { at(HILLSBRAD, 55) } }, function(go, skill, _, asked)
        t:eq(FZ.Words(), SHORT, "the first zone counts at once")
        go(HILLSBRAD, 10); t:eq(FZ.Words(), SHORT, "just over the border: as it was")
        go(HILLSBRAD, FZ.STAY - 1); t:eq(FZ.Words(), SHORT, "passing through")
        go(ARATHI, 1); t:eq(FZ.Words(), SHORT, "and back")
        go(HILLSBRAD, 1); t:eq(FZ.Words(), SHORT, "counted from the start again")
        go(UNDERCITY, 1000); t:eq(FZ.Words(), SHORT, "a city")
        go(nil, 1000); t:eq(FZ.Words(), SHORT, "a place the game doesn't name")
        go(HILLSBRAD, 1)
        with(ns.going, "stand", { flight = true }, function() FZ.Words(); go(HILLSBRAD, 1000); t:eq(FZ.Words(), SHORT, "over it, in flight") end)
        with(ns.inside, "stand", { kind = "party", name = "Somewhere" }, function() FZ.Words(); go(HILLSBRAD, 1000); t:eq(FZ.Words(), SHORT, "in a dungeon") end)
        t:eq(asked(), 1, "where to fish was asked for once")
        FZ.Words(); go(HILLSBRAD, FZ.STAY); t:eq(FZ.Words(), nil, "stayed there: its water asks 55, nothing to say")
        go(NOWHERE, 1); FZ.Words(); go(NOWHERE, FZ.STAY); t:eq(FZ.Words(), nil, "a zone Flow doesn't know")
        go(ARATHI, 1); t:eq(FZ.Words(), nil, "not at once"); go(ARATHI, FZ.STAY); t:eq(FZ.Words(), SHORT, "there to stay: said")
        skill(130); t:eq(FZ.Words(), nil, "enough now: gone")
        skill(nil); t:eq(FZ.Words(), nil, "not known: nothing")
        t:runs("the diagnostics' line", FZ.Line)
    end)
    -- The trips aren't worked out yet: the numbers, and it's asked again, not for ever.
    inZone(ARATHI, 105, { level = { at(HILLSBRAD, 55) }, whole = false }, function(go, _, later)
        t:eq(FZ.Words(), "The water in Arathi Highlands needs Fishing 130, you have 105", "no place till it's known")
        t:ok(FZ.Target(105, 150) == nil and #later == 2, "no step without one, and it's asked again")
        go(ARATHI, FZ.GIVE_UP); FZ.Words()
        t:eq(#later, 2, "but not for ever")
    end)
end)

-- "Keep that step optional and only where it's close to the way", by the same rule as the line.
ns:Register("test", "fish zone: short of what the water asks is an optional step too, in the place the line names; enough is neither", function(t)
    local FZ, SP = ns.fishZone, ns.skillPlan
    fisher(105, 150, function() inZone(ARATHI, 105, { level = { at(HILLSBRAD, 55) } }, function()
        local g = SP:Targets().Fishing
        t:ok(g and g.target == 130 and g.optional and g.water.to == HILLSBRAD, "up to what the water asks, in Hillsbrad Foothills, optional")
        t:ok(FZ.Words():find("fish in Hillsbrad Foothills first", 1, true), "the line names the same place")
        t:eq(SP.Because(g, "Fishing", 105), "The water in Arathi Highlands needs Fishing 130, you have 105.", "why: the zone and both numbers")
    end) end)
    fisher(130, 150, function() inZone(ARATHI, 130, { level = { at(HILLSBRAD, 55) } }, function()
        t:ok(SP:Targets().Fishing == nil and FZ.Words() == nil, "enough for the zone: no step, no line")
    end) end)
    fisher(105, 150, function() inZone(ARATHI, 105, {}, function()
        t:ok(SP:Targets().Fishing == nil and FZ.Words() ~= nil, "nowhere your skill can fish: the line alone")
    end) end)
    inZone(ARATHI, 70, { level = { at(HILLSBRAD, 55) } }, function()
        t:eq(FZ.Target(70, 75).target, 75, "no further than your training cap")
        t:eq(FZ.Target(75, 75), nil, "at it: training comes first, no step")
    end)
end)

ns:Register("test", "fish zone: the step stays while you go where it sent you, and while you fish there", function(t)
    local FZ, o = ns.fishZone, { level = { at(HILLSBRAD, 55) } }
    local function step() local g = FZ.Target(105, 150); return g and g.water.to end
    inZone(ARATHI, 105, o, function(go)
        t:ok(step() == HILLSBRAD and not FZ.Led(), "a step, and nobody was led there yet")
        ns.nav.plan = { { goal = { key = "skill:Fishing" } } }
        t:eq(step(), HILLSBRAD, "the arrow leads to it")
        go(WETLANDS, 1); step(); go(WETLANDS, FZ.STAY + 60)
        t:eq(step(), HILLSBRAD, "a long way through another zone, whose water you can fish: still there")
        ns.nav.plan = {}
        go(HILLSBRAD, 1); step(); go(HILLSBRAD, FZ.STAY + 60)
        t:ok(step() == HILLSBRAD and FZ.Led(), "there: still there, and a step, not only something on your way")
        o.cast = go(HILLSBRAD, 100); go(HILLSBRAD, FZ.SENT - 10)
        t:eq(step(), HILLSBRAD, "fishing: it counts from your last cast")
        -- A reload: the clocks are gone, what it came to isn't.
        local s = ns.db.prof.fishZone
        ns.db.prof.fishZone = { held = s.held, to = s.to, led = s.led }
        t:eq(step(), HILLSBRAD, "after a reload there as well")
        o.cast = nil
        go(HILLSBRAD, FZ.SENT)
        t:ok(step() == nil and not FZ.Led(), "done with it, and staying: this zone counts now, and its water is enough")
    end)
    o = { level = { at(HILLSBRAD, 55) } }
    inZone(ARATHI, 105, o, function(go)
        step(); go(HILLSBRAD, 1); step(); go(HILLSBRAD, FZ.STAY)
        t:eq(step(), nil, "there by yourself, to quest: the usual time")
    end)
end)

ns:Register("test", "fish zone: Flow Improvements makes its list again only when the line is another one", function(t)
    local FZ = ns.fishZone
    fisher(105, 150, function() inZone(ARATHI, 105, {}, function(go, _, later)
        local made, routes = 0, 0
        with(ns.advisor, "listed", true, function() with(ns.advisor, "Refresh", function() made = made + 1 end, function()
        with(ns.nav, "RequestCollect", function() routes = routes + 1 end, function()
            FZ.Words(); FZ.Check()
            t:eq(made, 0, "the same line: nothing to do")
            go(BADLANDS, 1); FZ.Check()
            t:ok(made == 0 and later[#later] and later[#later] > FZ.STAY - 5, "in another zone: looked at once more, when it would count")
            go(BADLANDS, FZ.STAY); FZ.Check()
            t:eq(made, 1, "it counts, and has no water: the line goes")
            ns.craftAim.Store("Fishing", "pace"); go(ARATHI, 1); FZ.Check(); go(ARATHI, FZ.STAY); FZ.Check()
            t:ok(made == 1 and routes == 0, "another aim: none of its business; and the route wasn't made again for a line alone")
        end) end) end)
    end) end)
    fisher(105, 150, function() inZone(ARATHI, 105, { level = { at(HILLSBRAD, 55) } }, function()
        local routes = 0
        with(ns.advisor, "listed", nil, function() with(ns.nav, "RequestCollect", function() routes = routes + 1 end, function()
            FZ.Check(); FZ.Check()
            t:eq(routes, 1, "a place to go: the route is made again, once")
        end) end)
    end) end)
end)

ns:Register("test", "click: \"Enough for the zone I'm in\" says when there's fishing to do, the numbers of where you are, and which aim is for more", function(t)
    fisher(130, 150, function() inZone(ARATHI, 130, {}, function(go)
        ns.craftAim.Store("Fishing", "pace")
        local tip = row("aim:water").tip
        for _, part in ipairs({ "Arathi Highlands: 130, you have 130.", "Only when the water in your zone asks more than you have: then Flow says where to fish first.",
            "Want fishing to do all the time? Choose \"Keep pace with my level\"." }) do
            t:ok(tip:find(part, 1, true), part .. ": " .. tip)
        end
        t:runs("chosen", row("aim:water").func)
        t:ok(row("aim:water").checked and ns.skillPlan:Targets().Fishing == nil and ns.fishZone.Words() == nil, "ticked; enough: no step, no line")
        go(NOWHERE, 1)
        t:ok(not row("aim:water").tip:find(", you have ", 1, true), "a zone Flow doesn't know: no numbers")
        t:ok(row("aim:pace").tip:find("The same skill as your crafts: 240 at level", 1, true), "the next one's tooltip has its number")
    end) end)
    local saidAs = select(2, ns.skillPlan.Behind({ name = "Fishing", rank = 1 }, 43))
    t:ok(saidAs == nil or saidAs == ns.fishZone.HIDE, "hidden once in Flow Improvements: hidden in every zone")
end)
