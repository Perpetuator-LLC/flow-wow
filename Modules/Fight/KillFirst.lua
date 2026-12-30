-------------------------------------------------------------------------------
-- Flow - Fight/KillFirst.lua
-- Which of the mobs that drop a step's thing to kill first (26.53.63): one order for everything that names them.
--
-- "Bloodybone Necklace I click the flow look icon and it only adds warriors not scavengers and others that can be killed
-- for the necklaces." Eleven kinds drop it. The step's words and Flow Look took the quest data's likeliest, while the
-- step's tooltip already knew better: the Scavenger, about 85 s each. Now the step's words, "from ..." in the tooltips
-- and Flow Look's key all go by the tooltip's numbers (K.ListFor, KillCost.lua): the quickest for you first.
--
-- The numbers move with every corpse, the order doesn't: one goes ahead of another only when it's better by K.REAL
-- (a fifth), so a step isn't called something else after each kill. It's looked at once in KF.SECS, never in a fight, and
-- kept with the character, so a reload doesn't shuffle it either.
-------------------------------------------------------------------------------

local _, ns = ...
local KF = {}
ns.killFirst = KF

KF.SECS = 60    -- seconds an order stands before the numbers are read again
KF.KEEP = 40    -- things whose order is kept over a reload

ns:OnLoad(function(saved) saved.killFirst = saved.killFirst or {} end)
ns:PerCharacter("killFirst")

-- Pure: is a surely better than b, not only by a little? a, b: K.Rank's.
function KF.Clearly(a, b)
    local real = ns.killCost.REAL
    if (a.each ~= nil) ~= (b.each ~= nil) then return a.each ~= nil end
    if a.each then return a.each * real <= b.each end
    if not (a.chance and b.chance) then return a.chance ~= nil and b.chance == nil end
    return a.chance >= b.chance * real
end
-- Pure: the order now. was: the names in the order before (nil: none); list: K.Rank's. -> { names }
function KF.Settle(was, list)
    local by, seq, out = {}, {}, {}
    for _, r in ipairs(list) do by[r.name] = r end
    for _, n in ipairs(was or {}) do
        if by[n] then seq[#seq + 1] = by[n]; by[n] = nil end
    end
    local known = #seq
    for _, r in ipairs(list) do if by[r.name] then seq[#seq + 1] = r end end
    if known == 0 then
        for i, r in ipairs(seq) do out[i] = r.name end   -- (the first time: as ranked)
        return out
    end
    for i = 2, #seq do
        local r, at = seq[i], i
        while at > 1 and KF.Clearly(r, seq[at - 1]) do seq[at] = seq[at - 1]; at = at - 1 end
        seq[at] = r
    end
    for i, r in ipairs(seq) do out[i] = r.name end
    return out
end
-- Pure: the droppers in the order of these names, each name once; one that isn't among them comes after.
function KF.Sort(droppers, names)
    local by, out = {}, {}
    for _, m in ipairs(droppers) do if m.name and not by[m.name] then by[m.name] = m end end
    for _, n in ipairs(names or {}) do if by[n] then out[#out + 1] = by[n]; by[n] = nil end end
    for _, m in ipairs(droppers) do if m.name and by[m.name] == m then out[#out + 1] = m; by[m.name] = nil end end
    return out
end

local cache = {}   -- [item] = { at, n = how many drop it, names }
KF._cache = cache   -- (tests)
local function keep(item, names)
    local d = ns.db.killFirst
    local n = 0
    for _ in pairs(d) do n = n + 1 end
    if not d[item] and n >= KF.KEEP then
        for id in pairs(d) do if not cache[id] then d[id] = nil end end   -- (nothing of now)
    end
    d[item] = names
end
-- The mobs that drop an item, who to kill first at the front. droppers: { { name, id, min, max, rate, rank, spots } }
-- (Goals.lua). item nil (a kill step: each counts one): the likeliest first, else as the quest data has them.
function KF.Order(item, droppers)
    droppers = droppers or {}
    if not item or #droppers < 2 then return KF.Sort(ns.quests.ByRate(droppers)) end
    local K, c, now = ns.killCost, cache[item], GetTime()
    local busy = K.Busy()
    if c and c.n == #droppers and (busy or now - c.at < KF.SECS) then return KF.Sort(droppers, c.names) end
    local was = c and c.names or ns.db.killFirst[item]
    if busy then return KF.Sort(was and droppers or ns.quests.ByRate(droppers), was) end
    local ok, list = pcall(K.ListFor, { item = item, droppers = droppers })
    if not (ok and list) then return KF.Sort(ns.quests.ByRate(droppers), was) end
    local names = KF.Settle(was, list)
    cache[item] = { at = now, n = #droppers, names = names }
    keep(item, names)
    return KF.Sort(droppers, names)
end
-- The same for a route's step.
function KF.Of(goal) return KF.Order(goal.item, goal.droppers) end
