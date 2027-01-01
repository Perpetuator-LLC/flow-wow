-- The steps gathered again, and nothing about them has changed (26.53.55).
--
-- The route's steps are gathered whenever something might have changed them: a thing looted that a craft may use, a skill
-- point, a minute with nothing at all. Most of those find what was there before, and each still had the whole route put in
-- order again, the most costly thing Flow does. Here the steps are set against the last ones:
--   * SS.Snap(goals): what each one says, before the planning puts anything on it.
--   * SS.Same(snap, goals): the same steps in the same order, saying the same? Words for people (text, details) don't count:
--     an order isn't made from them.
--   * SS.Carry(snap, old, new): what the plan has put on the old steps since goes onto the new ones.
-- Only for a gathering that asks nothing of the route itself (SS.QUIET): a tick, a pick, a new zone or a flight path
-- learned has it ordered again whatever the steps say. When in doubt they differ, and it's ordered again.

local _, ns = ...
local SS = {}
ns.sameSteps = SS

-- Why a gathering began (Nav.lua's causes) that says nothing but "the steps may differ".
SS.QUIET = {
    ["a minute with no event"] = true, ["held back in a fight or lite mode"] = true, ["SKILL_LINES_CHANGED"] = true,
    ["QUEST_LOG_UPDATE"] = true, ["crates or their materials in your bags"] = true, ["bag count of a planned item"] = true,
    ["bank changed"] = true, ["quests to pick up worked out"] = true, ["an item's info loaded (skill plan)"] = true,
    ["what lives round your steps"] = true, ["an escort's attackers"] = true, ["Flow Banker looked at your bags"] = true,
    ["the trip to your class trainer was weighed"] = true, ["a change while gathering"] = true,
    ["writs or what they ask for in your bags"] = true,
}
-- What's only said to you.
SS.WORDS = { text = true, details = true, because = true, more = true, trainText = true, trainAsk = true, awayZone = true, icon = true,
    bankWas = true, things = true, dos = true, town = true }   -- (26.53.107: CraftBank.lua's, what it's said by)
SS.DEEP = 3   -- (lists in lists: a need with its choices)

-- What a value says, as text that's equal for equal values. Spots: how many, and where all of them together are.
local function sum(points)
    local n, a, b = 0, 0, 0
    for i, pt in ipairs(points) do
        n = n + 1
        a = a + (tonumber(pt.x) or 0) * i + (tonumber(pt.map) or 0)
        b = b + (tonumber(pt.y) or 0) * i
    end
    return string.format("%d:%.6f:%.6f", n, a, b)
end
local function say(v, deep)
    local t = type(v)
    if t ~= "table" then return t == "function" and "f" or tostring(v) end
    if deep <= 0 then return "{" .. #v .. "}" end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) .. "=" .. say(v[k], deep - 1) end
    table.sort(keys)
    return "{" .. table.concat(keys, ",") .. "}"
end
local function word(k, v)
    if k == "points" and type(v) == "table" then return sum(v) end
    return say(v, SS.DEEP)
end

-- -> { [i] = { key, was = { [field] = the value }, says = { [field] = its text } } }
function SS.Snap(goals)
    local out = {}
    for i, g in ipairs(goals or {}) do
        local e = { key = g.key, was = {}, says = {} }
        for k, v in pairs(g) do e.was[k], e.says[k] = v, word(k, v) end
        out[i] = e
    end
    return out
end
-- -> true, or false and the first thing that differs ("[bank] weight")
function SS.Same(snap, goals)
    if not (snap and goals) or #snap ~= #goals then return false, "how many steps" end
    for i, e in ipairs(snap) do
        local g = goals[i]
        if g.key ~= e.key then return false, "[" .. tostring(g.key) .. "]" end
        for k, v in pairs(g) do
            if not SS.WORDS[k] and e.says[k] ~= word(k, v) then return false, "[" .. tostring(g.key) .. "] " .. tostring(k) end
        end
        for k in pairs(e.says) do
            if g[k] == nil and not SS.WORDS[k] then return false, "[" .. tostring(g.key) .. "] " .. tostring(k) end
        end
    end
    return true
end
-- old: the steps the snap was taken of, as they are now. Words that changed in the gathering stay the new ones.
function SS.Carry(snap, old, new)
    for i, e in ipairs(snap or {}) do
        local o, n = old and old[i], new and new[i]
        if o and n and o ~= n and o.key == e.key and n.key == e.key then
            for k, v in pairs(o) do
                local put = e.was[k] == nil or v ~= e.was[k] or (type(v) == "table" and word(k, v) ~= e.says[k])
                if put and (n[k] == nil or word(k, n[k]) == e.says[k]) then n[k] = v end
            end
        end
    end
end

SS.stats = { same = 0, new = 0 }   -- (since the reload; why: the last difference)
function SS.Line()
    local s = SS.stats
    if s.same + s.new == 0 then return nil end
    return string.format("  steps gathered with nothing else asked: %d time(s) the same as before (not ordered again), %d time(s) not%s",
        s.same, s.new, s.why and (", last for " .. s.why) or "")
end
