-- Self-tests for the quest a step has you take, whatever kind of step it is (Quests/TakeStep.lua, 26.53.191).
-- "Accept quests on Flow's route" was ticked, professions mode led to Dirge Quikcleave, and Flow left Clamlette Surprise alone.

local _, ns = ...
local with = ns.tests.With

-- Stands several of Flow's own in at once: { { table, name, value }, ... }
local function all(list, fn, i)
    local e = list[i or 1]
    if not e then return fn() end
    return with(e[1], e[2], e[3], function() return all(list, fn, (i or 1) + 1) end)
end

-- The quest data has every quest asked for, named after its number, with one giver; nothing is done or in the log.
local function data(more)
    local Q = ns.quests
    local list = {
        { Q, "QuestieGet", function(_, what, id)
            if what == "GetQuest" then return { name = "Test Quest " .. id, Starts = { NPC = { 1 } } } end
            if what == "GetNPC" then return { name = "Test Giver", spawns = { [1] = { { 50, 50 } } } } end
        end },
        { Q, "IsCompleted", function() return false end }, { Q, "InLog", function() return false end },
        { ns.dungeons, "Eligible", function() return true end },
        { ns.api, "Skill", function() return 225, 225, true end },
    }
    for _, e in ipairs(more or {}) do list[#list + 1] = e end
    return list
end
local PROFS = { "Cooking", "First Aid", "Fishing" }
local OTHER = { key = "pickup:900001", title = "Going Guano", text = "Accept Going Guano", points = {} }
local function stop(list)
    local out = {}
    for i, g in ipairs(list) do out[i] = { goal = g } end
    return out
end

ns:Register("test", "quest steps: every step that has you take a quest says which", function(t)
    local TS, SP = ns.takeStep, ns.skillPlan
    t:eq(TS.Of(OTHER), 900001, "a pickup step: its key says it")
    t:eq(TS.Of({ key = "900001:done" }), nil, "a hand-in takes none")
    t:ok(TS.Of({ key = "train:class" }) == nil and TS.Of(nil) == nil, "nor does a trainer's lesson")
    all(data(), function()
        for _, prof in ipairs(PROFS) do
            local g = SP.TierGoal(prof, 43)
            local id = SP.Tier(prof, 225, 225, 43).quests[1]
            t:eq(TS.Of(g), id, prof .. ": the quest that teaches its next rank")
            t:eq(TS.Name(g), "Test Quest " .. id, prof .. ": by its own name, not the training's")
            t:ok(g.key == "train:" .. prof and g.title ~= TS.Name(g), prof .. ": the step is still the training's")
        end
    end)
    -- A recipe that's a quest's reward.
    local found
    for id in pairs(ns.profFocus.QuestsOf("Blacksmithing")) do found = found or id end
    t:ok(found ~= nil, "the smiths' quests are known by their guide")
end)

ns:Register("test", "quest steps: the quest a training step is for is accepted, by its number and by its name", function(t)
    local AT, N = ns.autoTurnIn, ns.nav
    all(data(), function()
        for _, prof in ipairs(PROFS) do
            local g = ns.skillPlan.TierGoal(prof, 43)
            local id, name = g.takesQuest, g.takesName
            t:ok(AT.PickupOnRoute(stop({ g }), id, nil), prof .. ": on the route")
            t:ok(AT.PickupOnRoute(stop({ g }), nil, name), prof .. ": in a list that gives only names")
            t:ok(not AT.PickupOnRoute(stop({ g }), id + 1, name) and not AT.PickupOnRoute(stop({ g }), nil, g.title), prof .. ": no other quest, and not the training's name")
            all({ { N, "plan", {} }, { N, "Goals", function() return { OTHER, g } end } }, function()
                t:ok(AT.Routed(id) and not AT.Routed(id + 1), prof .. ": a step further on counts too")
                t:eq(ns.offRoute.Facts(id).step, true, prof .. ": one of your steps, so nothing says it's left to you")
            end)
            t:eq(AT.StepWords(id, stop({ g })), nil, prof .. ": the step you're at isn't called another quest's")
            t:eq(AT.StepWords(900002, stop({ g })), "Flow's step is " .. g.text .. ".", prof .. ": at another quest it's named")
        end
    end)
end)

ns:Register("test", "quest steps: at the giver, in professions mode, Flow takes it; what starts a fight or has no room stays yours", function(t)
    local AT, N = ns.autoTurnIn, ns.nav
    all(data(), function()
        local g = ns.skillPlan.TierGoal("Cooking", 43)
        local took, starts = 0, nil
        all({ { N, "plan", stop({ g }) }, { N, "Goals", function() return { g } end }, { N, "blockedGoals", {} }, { N, "hiddenGoals", {} },
              { ns.profFocus, "On", function() return true end }, { AT, "trail", {} }, { AT, "Take", function() took = took + 1 end },
              { AT, "Paused", function() return false end }, { AT, "RouteOn", function() return true end }, { AT, "AllOn", function() return false end },
              { AT, "OfferedBy", function() return "npc" end }, { AT, "StillUp", function() return true end }, { ns.acceptBar, "On", function() return true end },
              { ns.leadIns, "OfferedHere", function() end }, { ns.rivals, "OfferWords", function() return nil end }, { ns.forNow, "WaitWords", function() return nil end },
              { ns.startsNow, "Now", function() return starts end }, { ns.startsNow, "Hold", function() end }, { ns, "Print", function() end },
              { ns.quests, "FreeSlots", function() return 10 end } }, function()
            local page = { title = g.takesName, text = "Bring them to me." }
            AT._detailOffer(g.takesQuest, nil, page)
            t:eq(took, 1, "taken")
            starts = "event"
            AT._detailOffer(g.takesQuest, nil, page)
            t:eq(took, 1, "one that starts a fight at once: yours")
            starts, g.roomAfter = nil, { "900003:done" }
            t:eq(ns.logRoom.Waits(g.takesQuest), ns.logRoom.LAST_SLOTS, "its slot is for after a hand-in")
            AT._detailOffer(g.takesQuest, nil, page)
            t:eq(took, 1, "so not before it")
        end)
        AT.byFlow[g.takesQuest], AT.byRule[g.takesQuest] = nil, nil
    end)
end)

ns:Register("test", "quest steps: a training quest counts in the quest log's room, its page and a skip, and is one step", function(t)
    local TS, N = ns.takeStep, ns.nav
    all(data(), function()
        local g = ns.skillPlan.TierGoal("Fishing", 43)
        local id = g.takesQuest
        local got, what = ns.logRoom.IdOf(g)
        t:ok(got == id and what == "take", "it takes a slot")
        t:eq(ns.questSteps.Find(ns.questSteps.Key(id, "pickup"), { { "route", { OTHER, g } } }).n, 2, "the quest's page names the step that takes it")
        all({ { N, "plan", {} }, { N, "Goals", function() return {} end }, { N, "hiddenGoals", { g } }, { N, "alongGoals", {} }, { N, "blockedGoals", {} } }, function()
            local f = ns.offRoute.Facts(id)
            t:ok(f.hidden and f.key == "train:Fishing", "you skipped its step: that one comes back with a click")
        end)
        local plain = { key = "pickup:" .. id, title = g.takesName }
        g.blockedBy = nil
        local list = TS.Once({ plain, OTHER, g })
        t:ok(#list == 2 and list[1] == OTHER and list[2] == g, "offered in its zone as well: the training's step stands for both")
        g.blockedBy = "Flow doesn't know where Test Giver stands"
        t:eq(#TS.Once({ plain, g }), 2, "not while that one can't be done")
    end)
end)
