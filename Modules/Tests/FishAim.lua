-- Self-tests: Fishing's aim (26.53.172: Crafting/CraftAim.lua CA.List, SkillPlan.lua, Nav/OnYourWay.lua). Where a step for it goes is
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
        t:ok(CA.Get("Fishing") == "water" and row("aim:water").checked, "nothing chosen: with the water, as before")
        t:eq(row("aim:carry"), nil, "no \"Use what I carry\": there's nothing to carry for it")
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
        with(ns, "Print", function() end, function() t:runs("/flow profchoice fishing water", ns.commands.profchoice, "fishing water") end)
        t:eq(CA.Get("Fishing"), "water", "typed: the same")
    end)
end)

ns:Register("test", "fish aim: each aim's number, its step and what Flow Improvements says go together", function(t)
    local SP, CA = ns.skillPlan, ns.craftAim
    local function target() return SP:Targets().Fishing end
    local function advice() return SP.Behind({ name = "Fishing", rank = 130, max = 150 }, 43) end
    fisher(130, 150, function()
        t:eq(SP.Pace("Fishing", 43), 247, "the water where you quest at 43, as before")
        t:eq(target(), nil, "and no step from the skill plan, as before")
        t:eq(advice(), "Fishing is 130; aim for about 247 at level 43", "and its words")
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
