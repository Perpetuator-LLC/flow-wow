-------------------------------------------------------------------------------
-- Flow - Quests/TakeStep.lua
-- The quest a step has you take, whatever kind of step it is (26.53.191).
--
-- Professions mode led to Dirge Quikcleave for Clamlette Surprise, the quest that teaches Artisan Cooking, with "Accept
-- quests on Flow's route" ticked, and Flow left the quest to the player: "not on Flow's route". Its step is called after the
-- training (train:Cooking), and a quest was looked for only among the steps called pickup:<number>.
--
-- So a step says which quest it has you take: its key does (pickup:<number>), or, for a step called after something else, the
-- field goal.takesQuest (its number) with goal.takesName (its name, where the step's own title is another). Whoever makes
-- such a step sets it. TS.On is the one answer to "is this quest on the route?": the accepting (AutoTurnIn.lua,
-- QuestShare.lua), the words when it's left to you (OffRoute.lua), the quest log's room, its page, and the rest ask here.
-- (Rules about what a step is rather than its quest, such as the cuts by zone, still go by the key: training has no zone.)
-------------------------------------------------------------------------------

local _, ns = ...
local TS = {}
ns.takeStep = TS

local NONE = {}

-- Pure: the number of the quest this step has you take, or nil.
function TS.Of(goal)
    if type(goal) ~= "table" then return nil end
    if goal.takesQuest then return goal.takesQuest end
    return type(goal.key) == "string" and tonumber(goal.key:match("^pickup:(%d+)$")) or nil
end
-- Pure: that quest's name (an NPC's plain list gives nothing else), or nil.
function TS.Name(goal) return goal.takesName or goal.title end
-- Pure: the quest a step is about, to take it or any later part of it, or nil.
function TS.About(goal) return TS.Of(goal) or ns.focus.QuestOf(goal.key) end

-- Pure: the step among these that takes quest `id` (with no id: the one called `title`), or nil, and its place.
-- list: steps, or a plan's entries ({ goal = step }).
function TS.Find(list, id, title)
    local number = type(id) == "number"
    if not number and type(title) ~= "string" then return nil end
    for i, e in ipairs(list or NONE) do
        local g = e.goal or e
        local takes = TS.Of(g)
        if takes and (number and takes == id or not number and TS.Name(g) == title) then return g, i end
    end
    return nil
end

-- Pure: one step a quest. Nat Pagle's quest was a step of Fishing's training and a new quest of its zone: the training's stays
-- (it says what it's for), the plain pickup goes. Not for one that can't be done now.
function TS.Once(list)
    local other
    for _, g in ipairs(list) do
        if g.takesQuest and not g.blockedBy then other = other or {}; other["pickup:" .. g.takesQuest] = g.key end
    end
    if not other then return list end
    local out = {}
    for _, g in ipairs(list) do
        if not other[g.key] then
            out[#out + 1] = g
            -- (What waited for the one left out waits for the one that stands for it, or it would count as done.)
            local deps
            for i, dep in ipairs(g.deps or {}) do
                if other[dep] and other[dep] ~= g.key then
                    if not deps then deps = {} for n, d in ipairs(g.deps) do deps[n] = d end end
                    deps[i] = other[dep]
                end
            end
            g.deps = deps or g.deps
        end
    end
    return out
end

-- Is this quest one the route has you take, as it is now: in its plan (the nearest steps), or any step there is? -> the step
function TS.On(id, title)
    local N = ns.nav
    if not N then return nil end
    return (TS.Find(N.plan, id, title)) or (TS.Find(N:Goals(), id, title))
end
