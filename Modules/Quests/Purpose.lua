-------------------------------------------------------------------------------
-- Flow - Quests/Purpose.lua
-- What a quest is for (26.52.85): one answer for everything that asks.
--
-- "I'm ready to stop doing low-level quests and just clean them up ... the dungeons, the professions, the class quests,
-- all that need to still guide us through doing those even if they are low level. And then in that flow why ... it's
-- because, you need this for this."
--
-- QP.For(id) walks forward from a quest through what can only be taken once it's done, and says what it gets you to:
--   class       a quest for your class
--   run         a quest of a dungeon run you ticked
--   boon        a lasting XP bonus's chain, while "Get my XP bonuses" is on
--   profession  a quest that wants a profession you have
--   xp          a quest at your level, at most QP.XP_AHEAD further on (one far along isn't worth the walk to it)
-- nil: nothing Flow knows of needs it. Asked by Focus (FocusMode.lua), Flow Plan's "as fast as I can" (PlanStops.lua),
-- Flow Quest Log (QuestReview.lua) and "Why it's here" (WhyHere.lua), so all four say the same.
--
-- Which quests follow another isn't in the quest's own data (only its next in line is), so what each quest asks for
-- first is read once a session and turned round: a few milliseconds a frame, from the first question on. Until then
-- only the next in line is known, and QP.ready is false.
-------------------------------------------------------------------------------

local _, ns = ...
local QP = {}
ns.questPurpose = QP

QP.MOST = 40        -- quests walked through, at most
QP.DEEP = 12        -- and quests one after the other
QP.XP_AHEAD = 3     -- a quest at your level this many further on makes the ones before it worth doing
QP.KEEP = 30        -- seconds the runs' quests are kept
QP.SLICE_MS = 3     -- milliseconds a frame the reading may take
QP.LATER = 25       -- seconds after login before it starts by itself
QP.ORDER = { "class", "run", "boon", "profession", "xp" }   -- the strongest reason first
QP.ready = false
QP.gen = 0          -- goes up when the answers may be others

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
local function ids(list)
    if type(list) == "number" then return list ~= 0 and { list } or {} end
    return type(list) == "table" and list or {}
end

-- Pure: notes what a quest asks for first. before: { [quest] = { quests that follow it } }, added to
function QP.Note(before, id, raw)
    if type(raw) ~= "table" then return end
    for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        for _, need in ipairs(ids(raw[field])) do
            need = math.abs(tonumber(need) or 0)
            if need > 0 then
                local list = before[need]
                if not list then list = {}; before[need] = list end
                list[#list + 1] = id
            end
        end
    end
end

-- Pure: what one quest is in itself, or nil. q: the quest data's entry ({ name, level, minLevel, raw }); o: QP.Of's
-- -> code, what (the run's, bonus's or profession's name)
function QP.Itself(id, q, o)
    local raw = type(q.raw) == "table" and q.raw or {}
    if (tonumber(raw.requiredClasses) or 0) ~= 0 then return "class" end
    local run = o.run and o.run(id)
    if run then return "run", run end
    local boon = o.boon and o.boon(id)
    if boon then return "boon", boon end
    local prof = o.prof and o.prof(raw)
    if prof then return "profession", prof end
    return nil
end

-- Pure: what a quest is for. o = {
--   get(id) -> its data or nil, done(id), forMe(raw) -> could you ever take it, follows(id) -> { quests that need it },
--   run(id), boon(id) -> a name or nil, prof(raw) -> a profession you have or nil,
--   worth(id, q) -> its XP when it's a quest at your level, else nil }
-- -> nil, or { code, what, to (the quest that is it, nil: this one), name (that quest's), ahead (how many further on), xp };
--    and { [quest] = true }: the ones it looked at (once one of those is done, the answer may be another)
function QP.Of(id, o)
    local first = o.get(id)
    if type(first) ~= "table" then return nil end
    local code, what = QP.Itself(id, first, o)
    if code then return { code = code, what = what, ahead = 0 }, { [id] = true } end
    local rank = {}
    for i, c in ipairs(QP.ORDER) do rank[c] = i end
    local best
    local queue, seen, at = { { id = id, q = first, n = 0 } }, { [id] = true }, 1
    while queue[at] and at <= QP.MOST do
        local e = queue[at]
        at = at + 1
        if e.n < QP.DEEP then
            local list = {}
            for _, n in ipairs(ids(type(e.q.raw) == "table" and e.q.raw.nextQuestInChain or nil)) do list[#list + 1] = n end
            for _, n in ipairs(o.follows(e.id) or {}) do list[#list + 1] = n end
            for _, n in ipairs(list) do
                local q = not seen[n] and o.get(n) or nil
                seen[n] = true
                if type(q) == "table" and o.forMe(q.raw) then
                    if not o.done(n) then
                        local c, w = QP.Itself(n, q, o)
                        local xp
                        if not c and e.n + 1 <= QP.XP_AHEAD then
                            xp = o.worth(n, q)
                            c = xp and "xp" or nil
                        end
                        if c and (not best or rank[c] < rank[best.code]) then
                            best = { code = c, what = w, to = n, name = q.name, ahead = e.n + 1, xp = xp }
                        end
                    end
                    queue[#queue + 1] = { id = n, q = q, n = e.n + 1 }
                end
            end
        end
    end
    return best, seen
end

-- Pure: in a few words, to stand after a quest's name: "needed for Razorfen Downs".
function QP.Short(p)
    if not p then return nil end
    if p.code == "run" then return "needed for " .. tostring(p.what) end
    if p.code == "boon" then return "for the " .. tostring(p.what) end
    if p.code == "class" then return p.name and ("needed for your class quest " .. tostring(p.name)) or "a quest for your class" end
    if p.code == "profession" then
        return p.name and string.format("needed for %s, a %s quest", tostring(p.name), tostring(p.what)) or ("for your " .. tostring(p.what))
    end
    return string.format("it leads to %s%s", tostring(p.name), p.xp and string.format(", about %s XP", ns.whereNext.Short(p.xp)) or "")
end
-- Pure: the same as a sentence.
function QP.Words(p)
    if not p then return nil end
    if p.code == "class" and not p.name then return "It's a quest for your class." end
    if p.code == "xp" then
        return string.format("It leads to %s, a quest at your level%s.", tostring(p.name), p.xp and string.format(" (about %s XP)", ns.whereNext.Short(p.xp)) or "")
    end
    if p.code == "run" and p.name then return string.format("You need it for %s: it comes before %s.", tostring(p.what), tostring(p.name)) end
    local s = QP.Short(p)
    return "It's " .. s .. "."
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
local before = {}
local kept, looked, keptFor, running = {}, {}, nil, false

function QP.Forget()
    kept, looked, keptFor = {}, {}, nil
    QP.gen = QP.gen + 1
end

-- Reads what every quest asks for first. fn: called when it's done (right away when it is already).
function QP.Start(fn)
    if fn then
        if QP.ready then fn() return true end
        QP.waiting = QP.waiting or {}
        table.insert(QP.waiting, fn)
    end
    if QP.ready or running then return running end
    local src = ns.quests and ns.quests:Source()
    if not (src and src.allIds and src.get) then return false end
    running = true
    local step = ns.nav.Sliced(function(pause)
        local out, n = {}, 0
        for _, id in ipairs(src.allIds()) do
            local ok, q = pcall(ns.quests.QuestieGet, ns.quests, "GetQuest", id)
            if ok and type(q) == "table" then QP.Note(out, id, q); n = n + 1 end
            pause()
        end
        return { out = out, n = n }
    end, QP.SLICE_MS)
    step = ns.perf and ns.perf.Wrap and ns.perf.Wrap("quest purposes: what follows what", step) or step
    local function go()
        if InCombatLockdown and InCombatLockdown() then ns.perf.Later(2, go) return end
        local ok, fin, res = pcall(step)
        if ok and not fin then ns.perf.Later(0, go) return end
        running = false
        if not ok then ns:Log("route", "quest purposes: " .. tostring(fin)) return end
        before, QP.ready, QP.read = res.out, true, res.n
        QP.Forget()
        local list = QP.waiting or {}
        QP.waiting = nil
        for _, f in ipairs(list) do pcall(f) end
    end
    ns.perf.Later(0, go)
    return true
end

-- The quests of the runs you ticked: { [quest] = the run's name }.
local runs, runsAt, runsKey = {}, -999, nil
local function runIds()
    local D = ns.dungeons
    local key = D and table.concat(D:PreparedKeys(), "|") or ""
    if key == runsKey and GetTime() - runsAt < QP.KEEP then return runs end
    local out = {}
    for _, k in ipairs(D and D:PreparedKeys() or {}) do
        local run = D:Run(k)
        for id in pairs(run and D.RunIds(run) or {}) do out[id] = out[id] or tostring(run.name) end
    end
    local same = key == runsKey
    for id, name in pairs(out) do if runs[id] ~= name then same = false end end
    for id in pairs(runs) do if not out[id] then same = false end end
    runs, runsAt, runsKey = out, GetTime(), key
    if not same then QP.Forget() end
    return runs
end

local function lookups(level)
    local Q, X, W, XB = ns.quests, ns.xpValue, ns.whereNext, ns.xpBonus
    local src = Q:Source()
    local bonus = XB.On() and XB.ChainSet() or {}
    local mine = runIds()
    return {
        get = function(id) local ok, q = pcall(src.get, id) return ok and q or nil end,
        done = function(id) return Q:IsCompleted(id) and true or false end,
        forMe = function(raw) return Q.ForMe == nil or (Q.ForMe(raw) and true or false) end,
        follows = function(id) return before[id] end,
        run = function(id) return mine[id] end,
        boon = function(id) local b = bonus[id] and ns:Get("boon", bonus[id]) return b and b.name or nil end,
        prof = function(raw)
            local prof = type(raw.requiredSkill) == "table" and ns.bagSweep.PROFESSION[raw.requiredSkill[1] or 0] or nil
            if not prof then return nil end
            local okS, rank, _, has = pcall(ns.api.Skill, prof)
            return okS and (rank ~= nil or has) and prof or nil
        end,
        worth = function(id, q)
            if not W.InWindow(q.level, q.minLevel, level) or (ns.dungeons and ns.dungeons.Of(id)) then return nil end
            return X.Worth(id, q.level, level)
        end,
    }
end

-- The first question some seconds after login starts the reading.
local function startLater()
    if not QP.ready and not running and GetTime() - (QP.loadedAt or GetTime()) > QP.LATER and not (ns.tests and ns.tests.running) then QP.Start() end
end
-- The quests that ask for this one first: { id }, or nil (none, or not read yet: QP.ready).
function QP.Follows(id)
    startLater()
    return before[id]
end

-- What a quest is for (QP.Of's answer), or nil. Kept until a quest it looked at is done, you level, or a run is ticked.
function QP.For(id)
    local Q = ns.quests
    if type(id) ~= "number" or not (Q and Q:Source()) then return nil end
    startLater()
    local level = UnitLevel("player") or 0
    runIds()
    local key = level .. "|" .. tostring(ns.xpBonus.On())
    if keptFor ~= key then
        if keptFor then QP.gen = QP.gen + 1 end
        kept, looked, keptFor = {}, {}, key
    end
    if kept[id] == nil then
        local ok, p, seen = pcall(function() return QP.Of(id, lookups(level)) end)
        if not ok and QP.said ~= tostring(p) then QP.said = tostring(p); ns:Log("route", "quest purposes: " .. QP.said) end
        kept[id], looked[id] = ok and p or false, ok and seen or nil
    end
    return kept[id] or nil
end
ns:OnLoad(function() QP.loadedAt = GetTime() end)
-- Pure: the answers that may be others now that a quest is done. seen: { [id] = { [quest] = true } } -> { id }
function QP.Touched(seen, done)
    local out = {}
    for id, list in pairs(seen) do if list[done] then out[#out + 1] = id end end
    return out
end
ns:On("QUEST_TURNED_IN", function(id)
    local function drop() for _, k in ipairs(QP.Touched(looked, id)) do kept[k], looked[k] = nil, nil end end
    drop()
    ns.perf.Later(2, drop)   -- (the game's list of done quests may come a moment later)
end)
-- The same as words to show beside the quest. "It leads to a good quest" is only worth saying of one you'd otherwise
-- skip for its level. -> QP.Short's words, or nil
function QP.Say(id, level)
    local p = QP.For(id)
    if not p or (p.code == "xp" and not (type(level) == "number" and ns.xpValue.Share(level, UnitLevel("player") or 0) < 1)) then return nil end
    return QP.Short(p)
end
