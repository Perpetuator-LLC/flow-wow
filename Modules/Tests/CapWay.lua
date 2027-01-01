-- Self-tests for a profession at its training cap: how to go on, and "Take me there" (Crafting/CraftCap.lua CC.Way, 26.53.196).
-- "First Aid is at 225 of 225": its window gave no hint how to improve, and "On your way" didn't have it.

local _, ns = ...

-- Stands in for Flow's own functions while fn runs. list: { table, key, value, ... }
local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end

local STEP = { key = "train:First Aid", kind = "accept", title = "Artisan First Aid", text = "Somebody: accept \"A test\" (Artisan First Aid)",
    points = { { map = 1417, x = 73, y = 37, cont = 0, wx = -1018, wy = -3509, npc = "Somebody" } }, npcs = { "Somebody" }, takesQuest = 900001 }
-- First Aid and Fishing at their cap, Cooking not. Nothing is gathered or put on your route: what would be is kept in s.
-- o: { level tier's ready, goal, log = the quest in your log, mine(prof) -> your choice }
local function capped(o, fn)
    local CC = ns.craftCap
    local s = { said = {}, led = {} }
    local mine = { { name = "First Aid", rank = 225, max = 225 }, { name = "Fishing", rank = 225, max = 225 }, { name = "Cooking", rank = 210, max = 225 } }
    local tier = { name = "Artisan", cap = 225, level = o.level or 35, skill = 225, how = "quest", quests = { 900001 }, ready = o.ready ~= false }
    CC.Forget()
    stand({
        CC, "testing", true,
        ns.api, "Professions", function() return mine end,
        ns.api, "Skill", function(name) for _, p in ipairs(mine) do if p.name == name then return p.rank, p.max end end end,
        ns.skillPlan, "Tier", function(_, rank, max) if rank >= max then return tier end end,
        ns.skillPlan, "TierGoal", function(prof)
            if o.goal == false or not tier.ready then return nil, tier end
            local g = {}
            for k, v in pairs(o.goal or STEP) do g[k] = v end
            g.key = "train:" .. prof
            return g, tier
        end,
        ns.craftFirst, "TownAt", function() return "Sometown" end,
        ns.quests, "LogEntries", function() return o.log and { { id = 900001, title = "A test" } } or {} end,
        ns.profChoice, "Mine", o.mine or function() return ns.profChoice.ASGO end,
        ns.picks, "Lead", function(e) s.led[#s.led + 1] = e return e.title end,
        ns.picks, "List", function() return s.led end,
        ns.nav, "RequestCollect", function() end,
        ns, "Print", function(_, text) s.said[#s.said + 1] = text end,
    }, function() fn(CC, s) end)
    CC.Forget()
end

ns:Register("test", "at the cap: what to train, who from and where, or what it waits for", function(t)
    capped({}, function(CC)
        local w = CC.Way("First Aid")
        t:eq(w and w.words, "Artisan First Aid, a quest from Somebody in Sometown", "what, who and where")
        t:ok(w and w.ready and not w.no and w.spot == STEP.points[1], "it can be learned now, and there's a place to go")
        t:eq(CC.Way("Cooking"), nil, "below its cap: nothing")
        t:eq(CC.Way("Tailoring"), nil, "one you don't have: nothing")
    end)
    capped({ ready = false, level = 250 }, function(CC)
        local w = CC.Way("First Aid")
        t:eq(w and w.words, "Artisan First Aid, at level 250", "not yet: the level it waits for")
        t:ok(w and w.no and not CC.Take("First Aid"), "and no click takes you there")
    end)
    local function no(w, money) return ns.craftCap.CantGo(w, money) end
    local READY = { ready = true }
    t:eq(no({ tier = READY, goal = {} }, 0), nil, "free: go")
    t:ok(no({ tier = READY, goal = { cost = 500 } }, 499), "too dear now: it says so")
    t:eq(no({ tier = READY, goal = { cost = 500 } }, 500), nil, "enough")
    t:eq(no({ tier = READY, goal = { blockedBy = "no known Cooking trainer" } }), "no known Cooking trainer.", "nobody known: the reason")
    t:eq(no({ tier = READY, questId = 1 }), nil, "its quest is in your log: that goes on your route")
    t:ok(no({ tier = READY }), "its quest is done: nowhere to go")
end)

ns:Register("test", "at the cap: every profession says how it goes on, at every cap", function(t)
    local CC, level = ns.craftCap, ns.api.Safe(UnitLevel("player")) or 0
    for _, prof in ipairs({ "Alchemy", "Herbalism", "First Aid", "Fishing" }) do   -- (a trainer; one that gathers; a book, then a quest)
        for _, cap in ipairs({ 75, 150, 225 }) do
            CC.Forget()
            stand({ ns.api, "Skill", function() return cap, cap end, ns.skillPlan, "TierSeen", function() end, ns.skillPlan, "TierGoal", function() return {} end }, function()
                local w = CC.Way(prof)
                t:ok(w and w.words:find(prof, 1, true), prof .. " " .. cap .. ": said")
                if w and level < ns.skillPlan.TIER_LEVEL[cap] then t:ok(w.words:find("at level " .. ns.skillPlan.TIER_LEVEL[cap], 1, true), prof .. ": with the level") end
            end)
        end
        CC.Forget()
        stand({ ns.api, "Skill", function() return 300, 300 end }, function() t:eq(CC.Way(prof), nil, prof .. ": nothing after the last") end)
    end
    CC.Forget()
end)

ns:Register("test", "at the cap: a click puts the training first, and it's a step whatever your plan says", function(t)
    capped({}, function(CC, s)
        t:ok(not CC.Asked("First Aid"), "not by itself")
        local plan = { { name = "Cooking" } }
        t:eq(CC.WithAsked(plan, ns.api.Professions()), plan, "nothing asked for: your plan as it is")
        t:eq(CC.Take("First Aid"), true, "clicked")
        t:ok(s.led[1] and s.led[1].key == "train:First Aid", "its step goes first")
        t:ok(CC.Asked("First Aid") and not CC.Asked("Fishing"), "asked for, and only that one")
        local with = CC.WithAsked(plan, ns.api.Professions())
        t:ok(#with == 2 and with[2].name == "First Aid" and #plan == 1, "a step beside your plan's; the plan itself isn't changed")
        t:eq(#CC.WithAsked({ { name = "First Aid" } }, ns.api.Professions()), 1, "in your plan already: once")
        t:ok(CC.Leads(CC.Way("First Aid")), "and it says it's on your route")
    end)
    capped({ goal = false, log = true }, function(CC, s)
        t:eq(CC.Way("First Aid").words, "Artisan First Aid, from your quest A test", "its quest is in your log")
        t:eq(CC.Take("First Aid"), true, "clicked")
        t:eq(s.led[1] and s.led[1].quest, 900001, "that quest goes first, with its own steps")
    end)
end)

ns:Register("test", "click: at the cap: the box on a profession's window has Take me there", function(t)
    if InCombatLockdown() then return end
    local H = ns.craftHint
    local p = H.Panel()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(700, 10)
    local was, wasShown = { p.goal, p.prof, p.makeNow, p.off, p.way }, p:IsShown()
    local function words() return tostring(p.text:GetText()) .. " | " .. tostring(p.sub:GetText()) .. " | " .. tostring(p.mats:GetText()) end
    for _, prof in ipairs({ "First Aid", "Fishing" }) do   -- (one that crafts, one that gathers)
        capped({}, function(_, s)
            -- (A craft the plan of before the cap still waits for, as your own plan may have one: nothing to make here any more.)
            local waits = { [prof] = { { prof = prof, recipe = "A test bandage", makeCount = 5, planned = 5, rank = 220, target = 225, reagents = {} } } }
            stand({ H, "OpenProfession", function() return prof, frame end, H, "CraftStops", function() return {} end, ns.skillPlan, "lastWaiting", waits }, function()
                H:Refresh()
                t:ok(p.goalBox:IsShown() and p.goBtn:IsShown() and p.goBtn:IsEnabled(), prof .. ": the box with its button")
                t:eq(p.goBtn:GetText(), "Take me there", prof .. ": its words")
                t:ok(not p.btn:IsShown(), prof .. ": no dead Make beside it")
                t:ok(words():find("Next: Artisan " .. prof .. ", a quest from Somebody in Sometown.", 1, true), prof .. ": what, who and where: " .. words())
                t:runs("the click", p.goBtn:GetScript("OnClick"), p.goBtn)
                t:ok(s.led[1] and s.led[1].key == "train:" .. prof, prof .. ": it's first on the route")
                t:ok(not p.goBtn:IsEnabled() and p.goBtn:GetText() == "On your route", prof .. ": and the button says so")
            end)
        end)
    end
    capped({ ready = false, level = 250 }, function()
        stand({ H, "OpenProfession", function() return "Fishing", frame end, H, "CraftStops", function() return {} end }, function()
            H:Refresh()
            t:ok(words():find("at level 250", 1, true) and not p.goBtn:IsShown(), "not yet: what it waits for, no button")
        end)
    end)
    capped({}, function()
        stand({ H, "OpenProfession", function() return "Cooking", frame end, H, "CraftStops", function() return {} end }, function()
            H:Refresh()
            t:ok(not p.goBtn:IsShown(), "below the cap: no such button")
        end)
    end)
    p.goal, p.prof, p.makeNow, p.off, p.way = was[1], was[2], was[3], was[4], was[5]
    p.btn:Show(); p.goBtn:Hide()
    if not wasShown then p:Hide(); p.goalBox:Hide() end
    frame:Hide()
    pcall(H.Refresh, H)
end)

ns:Register("test", "click: at the cap: On your way has the profession, with its line and Take me there", function(t)
    local PD = ns.profDrawer
    local gather = { { prof = "Fishing", rank = 225, max = 225, kinds = { { name = "A fish", points = {}, key = "test:fish", prof = "Fishing" } } } }
    local here = { ns.db.nav, "profRows", true, ns.zoneGather, "Now", function() return gather end, PD, "StepTarget", function() end }
    capped({}, function(_, s)
        stand(here, function()
            local mine = PD.Mine()
            t:ok(#mine == 2 and mine[1].prof == "Fishing" and mine[2].prof == "First Aid", "those that gather, then First Aid; Cooking isn't at its cap")
            t:ok(#gather == 1, "the zone's own list isn't changed")
            local tab = PD.Tabs()[2]
            t:ok(tab and tab.key == "First Aid" and tab.number == 225 and not tab.dim and tab.icon ~= nil, "a tab with its icon and level")
            t:ok(PD.HeadWords(mine[2]):find("a quest from Somebody in Sometown", 1, true), "its tooltip says how it goes on")
            local stop = PD.TrainStop(PD.Train(mine[2]))
            t:ok(stop and stop.point == STEP.points[1], "pointing at it shows the place")
            local list = _G.FlowMapRoute
            local _, drawer = PD._Frames()
            if list and drawer then
                local pin = ns.db.nav.profPinned
                for _, m in ipairs(mine) do
                    ns.db.nav.profPinned = m.prof
                    PD.Forget()
                    local tall = PD.FillDrawer(list, 20)
                    local line = drawer.lines[1]
                    t:ok(tall > 0 and drawer.body:IsShown() and tostring(drawer.body:GetText()):find("Next: Artisan " .. m.prof, 1, true), m.prof .. ": the line in its drawer")
                    t:ok(line.train and tostring(line.text:GetText()):find("Take me there", 1, true), m.prof .. ": and under it the click")
                end
                ns.db.nav.profPinned = pin
                PD.Forget()
            end
            t:runs("a click on the line", PD.ClickKind, { train = PD.Train(mine[2]) }, "LeftButton")
            t:eq(s.led[1] and s.led[1].key, "train:First Aid", "it's first on the route")
        end)
    end)
    capped({ ready = false, level = 250 }, function()
        stand(here, function()
            t:eq(#PD.Mine(), 1, "it can't be learned yet: no tab of its own")
            t:ok(PD.Train(gather[1]).words:find("at level 250", 1, true), "one that has a tab says what it waits for")
        end)
    end)
    capped({ mine = function() return ns.profChoice.NOTNOW end }, function()
        stand(here, function() t:eq(#PD.Mine(), 1, "you said Not now: no tab") end)
    end)
    PD.Again()
end)
