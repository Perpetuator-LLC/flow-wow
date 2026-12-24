-------------------------------------------------------------------------------
-- Flow - Quests/Rivals.lua
-- Rival quests: quests that can't all be finished, because each one's work
-- undoes another's standing (0.35.844).
--
-- "Gelkis Alliance and Magram Alliance were both in my log. I finished
-- Gelkis and handed it in; Magram is still there and Flow never said a word.
-- Shouldn't it tell me that before?" Gelkis Alliance asks you to kill Magram
-- centaur to be Friendly with the Gelkis; Magram Alliance asks the opposite.
-- Every kill for one lowers your standing with the other, so only one can be
-- finished. Flow planned both, the second one's kills straight after the
-- first one's turn-in.
--
-- Two quests are rivals when one's work undoes the other's standing. Flow
-- finds that out from the quest data at runtime and from the game, never
-- from a list of quest IDs:
--   exclusive  the quest data says only one of them can be taken
--              (exclusiveTo, disabledByQuest)
--   reward     handing one in lowers the faction the other asks you to raise
--              (the quest data's reputationReward)
--   kill       the game said so: killing a creature the one asks for lowered
--              the faction the other asks you to raise (the reputation lines
--              Flow learns from the game's faction messages: ns.facts.RepOfKill)
--   people     the creatures the one asks you to kill are the other's own
--              people: the same faction as the one who gives or takes in
--              the other (the quest data's NPC factionID)
-- Two quests that both raise a reputation but don't touch each other's are
-- not rivals.
--
-- What Flow does with a pair:
--   * offered the second one: not taken for you, and Flow says why ("Magram
--     Alliance: you're working for the Gelkis Clan Centaur; this one undoes it").
--   * both in your log: the route plans one side, the one you're furthest
--     along (finished, then nearer its standing, then more quests after it).
--     The other's steps stay off the route with the reason, and Flow Quest
--     Log and Flow Improvements say "Drop Magram Alliance: rivals with
--     Gelkis Alliance", with the Drop button.
--   * one side finished or handed in: the other "can't finish", and Flow
--     Improvements says to abandon it.
-- A pair once seen is remembered (ns.db.quests.rivals), so after the hand-in
-- the one left still knows its rival.
-------------------------------------------------------------------------------

local _, ns = ...
local RV = {}
ns.rivals = RV

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.rivals = saved.quests.rivals or {}   -- [questID] = { [questID] = code }: a game fact, every character's
end)

-------------------------------------------------------------------------------
-- Pure: what a quest asks of you, from the quest data's record of it
-------------------------------------------------------------------------------

local function idOf(q) return type(q) == "table" and tonumber(q.Id or q.id) or nil end
RV.IdOf = idOf

-- The faction a quest asks you to raise, and how far (the quest data's
-- reputation objective): fid, target; or nil.
function RV.RepOf(q)
    if type(q) ~= "table" then return nil end
    for _, od in ipairs(type(q.ObjectiveData) == "table" and q.ObjectiveData or {}) do
        if type(od) == "table" and od.Type == "reputation" and tonumber(od.Id) then
            local target = tonumber(od.RequiredRepValue or od.Value)
            if not target and type(q.objectives) == "table" and type(q.objectives[4]) == "table" then
                target = tonumber(q.objectives[4][2])
            end
            return tonumber(od.Id), target
        end
    end
    local raw = type(q.objectives) == "table" and q.objectives[4] or nil
    if type(raw) == "table" and tonumber(raw[1]) then return tonumber(raw[1]), tonumber(raw[2]) end
    return nil
end

-- The creatures a quest asks you to kill: { [npcID] = true }.
function RV.KillsOf(q)
    local out = {}
    if type(q) ~= "table" then return out end
    for _, od in ipairs(type(q.ObjectiveData) == "table" and q.ObjectiveData or {}) do
        if type(od) == "table" then
            if od.Type == "monster" and tonumber(od.Id) then out[tonumber(od.Id)] = true end
            if od.Type == "killcredit" and type(od.IdList) == "table" then
                for _, id in ipairs(od.IdList) do if tonumber(id) then out[tonumber(id)] = true end end
            end
        end
    end
    for _, so in pairs(type(q.SpecialObjectives) == "table" and q.SpecialObjectives or {}) do
        if type(so) == "table" and so.Type == "monster" then
            for id, entry in pairs(type(so.spawnList) == "table" and so.spawnList or {}) do
                local n = tonumber(type(entry) == "table" and entry.Id or id)
                if n then out[n] = true end
            end
        end
    end
    local raw = type(q.objectives) == "table" and q.objectives or nil
    for _, c in ipairs(raw and type(raw[1]) == "table" and raw[1] or {}) do
        if type(c) == "table" and tonumber(c[1]) then out[tonumber(c[1])] = true end
    end
    local kc = raw and raw[5]
    if type(kc) == "table" and type(kc[1]) == "table" then
        for _, id in ipairs(kc[1]) do if tonumber(id) then out[tonumber(id)] = true end end
    end
    return out
end

-- The people who give and take in a quest: { [npcID] = true }.
function RV.PeopleOf(q)
    local out = {}
    if type(q) ~= "table" then return out end
    local s = q.Starts
    for _, id in ipairs(type(s) == "table" and type(s.NPC) == "table" and s.NPC or {}) do out[id] = true end
    local Q = ns.quests
    local f = Q and Q.FinisherOf and Q.FinisherOf(q) or {}
    for _, id in ipairs(type(f.NPC) == "table" and f.NPC or {}) do out[id] = true end
    local sb = q.startedBy
    for _, id in ipairs(type(sb) == "table" and type(sb[1]) == "table" and sb[1] or {}) do out[id] = true end
    return out
end

local function lists(q, field, id)
    for _, x in ipairs(type(q[field]) == "table" and q[field] or {}) do if tonumber(x) == id then return true end end
    return false
end

-- Does working on (or handing in) quest a undo quest b? -> code, or nil.
-- ctx: { template(npcID) -> the creature's faction in the quest data,
--        repOfKill(npcID) -> { [fid] = change a kill } (learned from the game) }
function RV.Undoes(a, b, ctx)
    if type(a) ~= "table" or type(b) ~= "table" then return nil end
    local ida, idb = idOf(a), idOf(b)
    if not (ida and idb) or ida == idb then return nil end
    if lists(a, "exclusiveTo", idb) or lists(b, "exclusiveTo", ida) then return "exclusive" end
    if tonumber(b.disabledByQuest) == ida or tonumber(a.disabledByQuest) == idb then return "exclusive" end
    local fb = RV.RepOf(b)
    if not fb then return nil end
    local fa = RV.RepOf(a)
    if fa == fb then return nil end   -- (both for the same side: they help each other)
    for _, r in ipairs(type(a.reputationReward) == "table" and a.reputationReward or {}) do
        if type(r) == "table" and tonumber(r[1]) == fb and (tonumber(r[2]) or 0) < 0 then return "reward" end
    end
    ctx = ctx or {}
    local kills = RV.KillsOf(a)
    if ctx.repOfKill then
        for npc in pairs(kills) do
            local seen = ctx.repOfKill(npc)
            local change = type(seen) == "table" and (tonumber(seen[fb]) or (ctx.nameOf and tonumber(seen[ctx.nameOf(fb) or false]))) or nil
            if change and change < 0 then return "kill" end
        end
    end
    if fa and ctx.template then
        local theirs = {}
        for npc in pairs(RV.PeopleOf(b)) do
            local f = ctx.template(npc)
            if f and f ~= 0 then theirs[f] = true end
        end
        if next(theirs) then
            for npc in pairs(kills) do
                local f = ctx.template(npc)
                if f and theirs[f] then return "people" end
            end
        end
    end
    return nil
end

-- Are a and b rivals? -> code, or nil.
function RV.Rivals(a, b, ctx)
    return RV.Undoes(a, b, ctx) or RV.Undoes(b, a, ctx)
end

-- Might a quest have a rival at all? (Only these are compared: the rest cost nothing.)
function RV.Candidate(q)
    if type(q) ~= "table" then return false end
    if RV.RepOf(q) then return true end
    if type(q.exclusiveTo) == "table" and #q.exclusiveTo > 0 then return true end
    return tonumber(q.disabledByQuest) ~= nil and tonumber(q.disabledByQuest) > 0
end

-------------------------------------------------------------------------------
-- Pure: which side Flow plans
-------------------------------------------------------------------------------

-- Does side x rank over side y? -> true/false, and the reason x wins.
-- A side: { id, title, done (handed in), complete, progress (0..1 of the way to its standing, nil: unknown), after (quests after it) }
function RV.Better(x, y)
    if (x.done and true) ~= (y.done and true) then return x.done and true or false, "done" end
    if (x.complete and true) ~= (y.complete and true) then return x.complete and true or false, "complete" end
    local px, py = x.progress or 0, y.progress or 0
    if math.abs(px - py) > 0.005 then return px > py, "progress" end
    if (x.after or 0) ~= (y.after or 0) then return (x.after or 0) > (y.after or 0), "after" end
    return (x.id or 0) < (y.id or 0), "either"
end

local function pct(p) return math.floor(math.max(0, math.min(1, p or 0)) * 100 + 0.5) end

-- Why side w is the one Flow plans over l, in a few words.
function RV.ReasonText(code, w, l)
    if code == "done" then return "you handed it in" end
    if code == "complete" then return "it's finished: it only wants handing in" end
    if code == "progress" then
        return string.format("you're further along with it (%d%% of the way to its standing, against %d%%)", pct(w.progress), pct(l.progress))
    end
    if code == "after" then return string.format("more quests follow it (%d, against %d)", w.after or 0, l.after or 0) end
    return "neither is further along, so Flow picked it: drop either one"
end

-- Judge every side. sides: { side, ... } (the quests in your log, and their rivals you've done, with inLog / done);
-- rivals(a, b) -> code or nil. -> { [id] = verdict }, for each side in your log with a rival:
--   { status = "keep" | "drop" | "lost", rival = side, why = words, code = the rivalry's kind }
--   keep: the side Flow plans; drop: both in your log, Flow plans the other; lost: the other is finished or handed in.
function RV.Judge(sides, rivals)
    local n = #sides
    local link = {}
    for i = 1, n do
        for j = i + 1, n do
            local a, b = sides[i], sides[j]
            local code = rivals(a, b)
            if code then
                link[a] = link[a] or {}; link[b] = link[b] or {}
                link[a][b], link[b][a] = code, code
            end
        end
    end
    local ranked = {}
    for _, s in ipairs(sides) do if link[s] then ranked[#ranked + 1] = s end end
    table.sort(ranked, function(x, y) return (RV.Better(x, y)) end)
    local out, kept = {}, {}
    for _, s in ipairs(ranked) do
        local over
        for _, k in ipairs(kept) do if link[s][k] then over = k break end end
        if over then
            -- (26.52.13: a finished one is handed in like any other, never the one to drop.)
            if s.inLog and not s.complete then
                local _, why = RV.Better(over, s)
                local lost = over.done or over.complete
                out[s.id] = { status = lost and "lost" or "drop", rival = over, code = link[s][over],
                    why = lost and (over.done and ("you handed in " .. tostring(over.title)) or (tostring(over.title) .. " is finished"))
                        or RV.ReasonText(why, over, s) }
            end
        else
            kept[#kept + 1] = s
        end
    end
    -- The sides Flow plans: what they won over.
    for _, s in ipairs(kept) do
        if s.inLog then
            for _, o in ipairs(ranked) do
                if link[s][o] and out[o.id] and out[o.id].rival == s then
                    local _, why = RV.Better(s, o)
                    out[s.id] = { status = "keep", rival = o, code = link[s][o], why = RV.ReasonText(why, s, o) }
                    break
                end
            end
        end
    end
    return out
end

-- Words for a verdict. kind: "block" (the route's reason), "log" (Flow Quest Log's reason), "advice" (Flow Improvements).
function RV.Words(v, title, kind)
    if type(v) ~= "table" then return nil end
    local other = tostring(v.rival and v.rival.title or "another quest")
    if v.status == "keep" then
        return string.format("rivals with %s: Flow plans this side, %s", other, v.why)
    end
    if v.status == "lost" then
        if kind == "block" then return string.format("Can't finish: rivals with %s (%s). Drop it in Flow Quest Log.", other, v.why) end
        if kind == "advice" then return string.format("Abandon %s: it can't be finished (rivals with %s; %s)", tostring(title), other, v.why) end
        return string.format("can't finish: rivals with %s (%s)", other, v.why)
    end
    if kind == "block" then
        return string.format("Rivals with %s, the side Flow plans: %s. Drop this one in Flow Quest Log.", other, v.why)
    end
    if kind == "advice" then return string.format("Drop %s: rivals with %s", tostring(title), other) end
    return string.format("rivals with %s, the side Flow plans: %s", other, v.why)
end

-- The offer's words: quest `title` undoes `other` (a side you're on, with its faction's name when it has one).
function RV.OfferText(title, other, factionName)
    if factionName then
        return string.format("%s: you're working for the %s (%s); this one undoes it", tostring(title), factionName, tostring(other.title))
    end
    return string.format("%s: you took %s, and only one of them can be done", tostring(title), tostring(other.title))
end

-------------------------------------------------------------------------------
-- From the game and the quest data
-------------------------------------------------------------------------------

local rawCache, npcCache = {}, {}
function RV.Quest(id)
    if not id then return nil end
    local v = rawCache[id]
    if v == nil then
        local Q = ns.quests
        local ok, q = false, nil
        if Q and Q.QuestieGet then ok, q = pcall(Q.QuestieGet, Q, "GetQuest", id) end
        v = (ok and type(q) == "table") and q or false
        rawCache[id] = v
    end
    return v or nil
end
local function template(npc)
    local v = npcCache[npc]
    if v == nil then
        local Q = ns.quests
        local ok, n = false, nil
        if Q and Q.QuestieGet then ok, n = pcall(Q.QuestieGet, Q, "GetNPC", npc) end
        v = ok and type(n) == "table" and tonumber(n.factionID) or false
        npcCache[npc] = v
    end
    return v or nil
end
local function repOfKill(npc)
    local F = ns.facts
    if not (F and F.RepOfKill) then return nil end
    local ok, t = pcall(F.RepOfKill, npc)
    return ok and type(t) == "table" and t or nil
end
RV.ctx = { template = template, repOfKill = repOfKill, nameOf = function(fid) return (RV.Faction(fid)) end }
function RV.ResetCache() rawCache, npcCache = {}, {} end   -- (tests)

-- A faction's name and your standing with it (nil when the game doesn't say).
function RV.Faction(fid)
    if not fid then return nil end
    local safe = ns.api and ns.api.Safe or function(x) return x end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, fid)
        if ok and type(d) == "table" and d.name then return d.name, tonumber(safe(d.currentStanding)) end
    end
    if GetFactionInfoByID then
        local ok, name, _, _, _, _, value = pcall(GetFactionInfoByID, fid)
        if ok and name then return name, tonumber(safe(value)) end
    end
    return nil
end

function RV.After(id)
    local QL = ns.questLine
    if not (QL and QL.ChainOf) then return 0 end
    local ok, ids, at = pcall(QL.ChainOf, id)
    if ok and type(ids) == "table" and tonumber(at) then return math.max(0, #ids - at) end
    return 0
end

local function remembered() return ns.db and ns.db.quests and ns.db.quests.rivals or {} end
function RV.Remember(a, b, code)
    local t = remembered()
    if not (ns.db and ns.db.quests and ns.db.quests.rivals) then return end
    t[a] = t[a] or {}; t[b] = t[b] or {}
    t[a][b], t[b][a] = code, code
end

local function sideOf(id, title, raw, inLog, done, complete)
    local fid, target = RV.RepOf(raw)
    local name, standing
    if fid then name, standing = RV.Faction(fid) end
    local progress = (standing and target and target > 0) and (standing / target) or nil
    return { id = id, title = title or (raw and raw.name) or ("quest " .. tostring(id)), raw = raw, inLog = inLog, done = done,
        complete = complete, faction = fid, factionName = name, progress = progress, after = RV.After(id) }
end

-- Your quests now: { sides, verdicts }. log: ns.quests.LogEntries()'s list (read live when not given).
function RV.Now(log)
    local Q = ns.quests
    log = log or (Q and Q.LogEntries and Q.LogEntries()) or {}
    local sides, have = {}, {}
    for _, q in ipairs(log) do
        local raw = RV.Quest(q.id)
        if raw and RV.Candidate(raw) then
            local s = sideOf(q.id, q.title, raw, true, false, q.complete and true or false)
            sides[#sides + 1] = s; have[q.id] = true
        end
    end
    -- The rivals of your quests that you've done: remembered pairs, and the quest data's exclusive ones.
    local isDone = function(id) return Q and Q.IsCompleted and Q:IsCompleted(id) or false end
    local mem = remembered()
    local more = {}
    for _, s in ipairs(sides) do
        for other in pairs(mem[s.id] or {}) do more[other] = true end
        for _, x in ipairs(type(s.raw.exclusiveTo) == "table" and s.raw.exclusiveTo or {}) do more[tonumber(x) or -1] = true end
    end
    for id in pairs(more) do
        if not have[id] and isDone(id) then
            local raw = RV.Quest(id)
            if raw then sides[#sides + 1] = sideOf(id, nil, raw, false, true, true); have[id] = true end
        end
    end
    local function rivals(a, b)
        local code = (mem[a.id] and mem[a.id][b.id]) or RV.Rivals(a.raw, b.raw, RV.ctx)
        if code and a.inLog and b.inLog then RV.Remember(a.id, b.id, code) end
        return code
    end
    local verdicts = RV.Judge(sides, rivals)
    RV.last = { sides = sides, verdicts = verdicts }
    return RV.last
end

-- The verdict for quest id (Flow Quest Log, Flow Improvements), from the last look or a new one.
function RV.For(id, now)
    now = now or RV.last or RV.Now()
    return now.verdicts[id]
end

-- A quest on offer (not in your log): the words when it's a rival of one you're on or have done, else nil.
function RV.OfferWords(id, title, now)
    local raw = RV.Quest(id)
    if not (raw and RV.Candidate(raw)) then return nil end
    now = now or RV.Now()
    for _, s in ipairs(now.sides) do
        if s.id ~= id then
            local v = now.verdicts[s.id]
            local on = s.done or (v == nil) or v.status == "keep"   -- (not one you're told to drop)
            if on and (s.inLog or s.done) then
                local code = RV.Rivals(raw, s.raw, RV.ctx)
                if code then
                    if s.inLog then RV.Remember(id, s.id, code) end
                    return RV.OfferText(title or raw.name, s, s.factionName), s, code
                end
            end
        end
    end
    return nil
end

-- Off the route: the losing side's steps and a rival's pickup; the side Flow plans says why.
-- list: the route's steps (Nav.lua's Collect, before blocked steps are set apart).
function RV.Apply(list, now)
    now = now or RV.Now()
    local pickups = 0
    for _, g in ipairs(list or {}) do
        local key = type(g) == "table" and g.key
        if type(key) == "string" and not g.blockedBy then
            local pid = tonumber(key:match("^pickup:(%d+)$"))
            local qid = pid or tonumber(key:match("^(%d+):"))
            local v = qid and not pid and now.verdicts[qid]
            if v and v.status ~= "keep" then
                g.blockedBy = RV.Words(v, nil, "block")
                g.blockedShort = v.status == "lost" and "can't finish: rival quest" or "rival quest"
                g.rival = v.status
            elseif v and v.status == "keep" then
                g.details = g.details or {}
                local line = "Rivals with " .. tostring(v.rival.title) .. ": Flow plans this side, " .. v.why .. "."
                if g.details[1] ~= line then table.insert(g.details, 1, line) end
            elseif pid and pickups < 400 then
                pickups = pickups + 1
                local words = RV.OfferWords(pid, g.title, now)
                if words then
                    g.blockedBy = "Rivals with a quest you're on: " .. words .. ". Not on your route."
                    g.blockedShort = "rival quest"
                    g.rival = "offer"
                end
            end
        end
    end
    return list
end

-------------------------------------------------------------------------------
-- Said once a quest, when it's offered
-------------------------------------------------------------------------------
RV.told = {}
function RV.Say(id, title)
    if not id or RV.told[id] then return end
    local ok, words = pcall(RV.OfferWords, id, title)
    if ok and words then
        RV.told[id] = true
        ns:Print(words .. ". Flow won't take it for you.")
        ns:Log("quests", "rival offered: " .. words)
    end
end
ns:On("QUEST_DETAIL", function()
    if UnitExists("npc") and UnitIsPlayer("npc") then return end
    local id = GetQuestID and GetQuestID()
    if id and id ~= 0 then RV.Say(id, GetTitleText and GetTitleText()) end
end)
ns:On("GOSSIP_SHOW", function()
    if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return end
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
        if q.questID then RV.Say(q.questID, q.title) end
    end
end)

-------------------------------------------------------------------------------
-- Flow Improvements
-------------------------------------------------------------------------------
-- Pure: the advice for the verdicts ({ [id] = verdict }) of the quests titled by titleOf(id).
function RV.Advice(verdicts, titleOf)
    local out = {}
    for id, v in pairs(verdicts or {}) do
        if v.status == "drop" or v.status == "lost" then
            local title = titleOf(id)
            out[#out + 1] = { importance = v.status == "lost" and 65 or 55, text = RV.Words(v, title, "advice"),
                improves = { "Quests" }, quest = id, openLabel = "Flow Quest Log, with its Drop button",
                onClick = function() if ns.questReview and ns.questReview.Show then ns.questReview:Show({ [id] = true }) end end }
        end
    end
    table.sort(out, function(a, b) return a.quest < b.quest end)
    return out
end
ns:Register("advisor", "rivalQuests", {
    check = function()
        local now = RV.Now()
        local titles = {}
        for _, s in ipairs(now.sides) do titles[s.id] = s.title end
        return RV.Advice(now.verdicts, function(id) return titles[id] end)
    end,
})

-------------------------------------------------------------------------------
-- Diagnostics ("--- rival quests"): what the quest data and the game say of each quest that could have a rival.
-------------------------------------------------------------------------------
local function setText(t)
    local list = {}
    for k in pairs(t or {}) do list[#list + 1] = tostring(k) end
    table.sort(list)
    return #list > 0 and table.concat(list, ",") or "none"
end
local function pairsText(t)
    local list = {}
    for _, r in ipairs(type(t) == "table" and t or {}) do
        if type(r) == "table" then list[#list + 1] = tostring(r[1]) .. " " .. tostring(r[2]) end
    end
    return #list > 0 and table.concat(list, "; ") or "none"
end
function RV.Lines()
    local out = {}
    local ok, now = pcall(RV.Now)
    if not ok then return { "rival quests: " .. tostring(now) } end
    if #now.sides == 0 then return { "no quest in your log raises a reputation or is exclusive to another" } end
    for _, s in ipairs(now.sides) do
        local r = s.raw
        local fid, target = RV.RepOf(r)
        local kills, people, templates, theirs = RV.KillsOf(r), RV.PeopleOf(r), {}, {}
        for npc in pairs(kills) do local f = template(npc); if f then templates[f] = true end end
        for npc in pairs(people) do local f = template(npc); if f then theirs[f] = true end end
        local learned = {}
        for npc in pairs(kills) do
            for f, d in pairs(repOfKill(npc) or {}) do learned[#learned + 1] = string.format("%s:%s %s", npc, f, d) end
        end
        out[#out + 1] = string.format("quest %d %s (%s): raises %s (%s) to %s, standing %s; reward %s; exclusive %s; disabled by %s",
            s.id, tostring(s.title), s.done and "done" or (s.complete and "finished" or "in log"), tostring(fid), tostring(s.factionName),
            tostring(target), s.progress and (pct(s.progress) .. "%") or "?", pairsText(r.reputationReward), setText((function()
                local t = {} for _, x in ipairs(type(r.exclusiveTo) == "table" and r.exclusiveTo or {}) do t[x] = true end return t end)()),
            tostring(r.disabledByQuest))
        out[#out + 1] = string.format("  kills %d kind(s), their factions %s; giver/taker factions %s; the game's word on a kill: %s",
            (function() local n = 0 for _ in pairs(kills) do n = n + 1 end return n end)(), setText(templates), setText(theirs),
            #learned > 0 and table.concat(learned, "; ") or "nothing learned yet")
    end
    local any = false
    for id, v in pairs(now.verdicts) do
        any = true
        out[#out + 1] = string.format("  %d: %s (%s, by %s)", id, v.status, RV.Words(v, nil, "log"), tostring(v.code))
    end
    if not any then out[#out + 1] = "  no rivals among them" end
    local n = 0
    for _ in pairs(remembered()) do n = n + 1 end
    out[#out + 1] = string.format("  rival pairs remembered: %d quest(s)", n)
    return out
end
