-- Class quests Flow doesn't know by name.
--
-- "It's telling me to train Rake, Prowl, Claw and Shred for Cat Form, but I
-- don't see anything telling me to go get Cat Form. If it could show me
-- where to get started on the Cat Form quest, I'd really like that."
-- (0.35.296)
--
-- Flow's class list said Cat Form is trained at level 20; on WoW: Forever
-- the trainer doesn't have it (Flow noted that at the trainer: Facts.lua),
-- and Flow knew of no quest for it, so the spells that wait for Cat Form
-- pointed nowhere. Flow can't know this game's quest for it by name, but the
-- quest data can be asked a plain question: which quests are only for your
-- class, and which of those haven't you done? Those are looked up once a
-- session (a few ms a frame). When a spell of yours isn't at the
-- trainer and has no quest Flow knows, Flow Improvements says so and names
-- the class quests you haven't done, the lowest first, with a link to its
-- step where the route has one. /flow classquests lists them (also in the
-- diagnostics), so the right quest can be written into the class data.
--
-- A new form is weighted high: forms change how you travel and fight.

local _, ns = ...
local CQ = {}
ns.classQuests = CQ

CQ.PERF = "class quests: looking through the quest data"
CQ.FORM_IMPORTANCE = 85   -- above ordinary training (80) and other class quests (75)
CQ.list, CQ.scanning, CQ.scanned = {}, false, false

-- Pure: is this a spell that changes your shape (worth more than a rank)?
function CQ.IsForm(spell)
    return type(spell) == "string" and (spell:find(" Form$") ~= nil or spell == "Ghost Wolf" or spell == "Stealth")
end

-- Pure: the class quests to name for a player of `level`: not done, not in
-- the log, for a level you've reached (or within `ahead` of it), lowest first.
--   quests: { { id, name, level, minLevel, done, inLog } }
function CQ.Open(quests, level, ahead, max)
    local out = {}
    for _, q in ipairs(quests or {}) do
        if not q.done and not q.inLog and (q.minLevel or 0) <= (level or 0) + (ahead or 0) then out[#out + 1] = q end
    end
    table.sort(out, function(a, b)
        local la, lb = a.minLevel or a.level or 0, b.minLevel or b.level or 0
        if la ~= lb then return la > lb end   -- the newest for your level first: the one you're likely missing
        return tostring(a.name) < tostring(b.name)
    end)
    for i = #out, (max or #out) + 1, -1 do out[i] = nil end
    return out
end

-- Pure: the words for a spell your trainer doesn't have and Flow has no quest for.
function CQ.Text(spell, open)
    if #open == 0 then
        return string.format("%s isn't at your class trainer on this game, and the quest data has no quest for your class that you haven't done. Ask your trainer where it's learned.", spell)
    end
    local names = {}
    for i, q in ipairs(open) do
        if i > 3 then break end
        names[#names + 1] = string.format("%s (level %d)", tostring(q.name), q.minLevel or q.level or 0)
    end
    return string.format("%s isn't at your class trainer on this game: a class quest may teach it. Class quests you haven't done: %s.",
        spell, table.concat(names, ", "))
end

-- Is the quest only for some classes (yours among them)?
local function classOnly(raw)
    return type(raw) == "table" and type(raw.requiredClasses) == "number" and raw.requiredClasses ~= 0
end

-- Looks through every quest once, a few ms a frame, out of a fight. (26.53.145: it was 250 quests a frame whatever they took,
-- and with none of them read yet that was over 50 ms.)
function CQ.Scan()
    if CQ.scanning or CQ.scanned then return end
    local Q = ns.quests
    local src = Q and Q.Source and Q:Source()
    if not (src and src.allIds and src.get) then return end
    local ok, ids = pcall(src.allIds)
    if not ok or type(ids) ~= "table" then return end
    CQ.scanning = true
    local function look(breathe)
        local found = {}
        for _, id in ipairs(ids) do
            local okQ, q = pcall(src.get, id)
            if okQ and q and classOnly(q.raw) then
                local okM, mine = pcall(function() return Q.ForMe == nil or Q.ForMe(q.raw) end)
                if okM and mine then
                    local pre = {}
                    for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
                        for _, before in ipairs(type(q.raw[field]) == "table" and q.raw[field] or {}) do pre[#pre + 1] = before end
                    end
                    found[#found + 1] = { id = q.id, name = q.name, level = q.level, minLevel = q.minLevel, pre = pre,
                                          starter = q.starter and q.starter.name or nil }
                end
            end
            breathe()
        end
        return found
    end
    CQ.job = ns.perf.Spread(CQ.PERF, look, function(okL, found)
        -- (An error in it: none found, and not looked for again, or each look at Flow Improvements would start it over.)
        if not okL then ns:Log("error", CQ.PERF .. ": " .. tostring(found)) end
        CQ.list, CQ.scanning, CQ.scanned = okL and found or {}, false, true
        pcall(CQ.Wire)
    end, ns.perf.OutOfFights(2))
end

-- The list with what you've done and what's in your log, now.
-- rest (26.53.127; nil: in one go): called between two quests, by who asks over frames.
function CQ.Now(rest)
    local Q = ns.quests
    local log = Q and Q.LogIds and Q:LogIds() or {}
    local out = {}
    for _, q in ipairs(CQ.list) do
        if rest then rest() end
        out[#out + 1] = { id = q.id, name = q.name, level = q.level, minLevel = q.minLevel, starter = q.starter, pre = q.pre,
                          done = Q.IsCompleted and Q:IsCompleted(q.id) and true or false, inLog = log[q.id] == true,
                          teaches = CQ.Teaches(q.id) }
    end
    return out
end

-- The spells of yours that aren't at the trainer and have no quest Flow knows.
function CQ.Orphans()
    local out = {}
    local _, token = UnitClass("player")
    local level = UnitLevel("player")
    local known = ns.replaced.Have()
    local F = ns.facts
    for _, s in ipairs(ns:Get("classSpells", token) or {}) do
        if (s.level or 0) <= level and not known[s.spell] and not s.quest
            and F and F.NotTaught and F.NotTaught(token, s.spell, s.level) then
            out[#out + 1] = s
        end
    end
    return out
end

-- The quest that teaches it, from the quest data (0.35.297). The list for a
-- druid showed it plainly: at level 20 there is a chain "The Great Cat
-- Spirit" ... "Blessings of the Great Cat Spirit", and at 14 one that ends in
-- "Power over Poison". Flow doesn't need their names: for a spell the
-- trainer lacks, the class quests that start at that spell's level are its
-- chain, and the ones no other of them comes before are where it ends. Those
-- are written onto the spell as its class quest (for this session), so
-- everything Flow already does for a class quest applies: the step is always
-- on your route, the spells that wait for it link to it, and Flow
-- Improvements says where you are in the chain.
-- Pure: the ends of the chain(s) at `level`: ids, the ones in your log
-- first, then not done, then done.
function CQ.Leaves(quests, level)
    local at, isPre = {}, {}
    for _, q in ipairs(quests or {}) do
        if (q.minLevel or q.level or 0) == level then at[#at + 1] = q end
    end
    for _, q in ipairs(at) do
        for _, id in ipairs(q.pre or {}) do isPre[id] = true end
    end
    local leaves = {}
    for _, q in ipairs(at) do
        if not isPre[q.id] then leaves[#leaves + 1] = q end
    end
    local function rank(q) return q.inLog and 0 or (q.done and 2 or 1) end
    table.sort(leaves, function(a, b)
        if rank(a) ~= rank(b) then return rank(a) < rank(b) end
        return a.id > b.id
    end)
    local ids = {}
    for _, q in ipairs(leaves) do ids[#ids + 1] = q.id end
    return ids
end
-- Writes the chain's ends onto each spell the trainer lacks. -> how many.
function CQ.Wire(rest)
    if not CQ.scanned then return 0 end
    local okO, orphans = pcall(CQ.Orphans)
    if not okO or #orphans == 0 then return 0 end
    local now = CQ.Now(rest)
    local n = 0
    for _, s in ipairs(orphans) do
        local ids = CQ.Leaves(now, s.level)
        if #ids > 0 then
            s.quest, s.note, s.questFromData = ids, "class quest", true
            n = n + 1
            ns:Log("quests", string.format("%s: not at the trainer; its class quest is taken from the quest data (%s)", s.spell, table.concat(ids, ", ")))
        end
    end
    if n > 0 and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a class quest found in the quest data") end
    return n
end

-------------------------------------------------------------------------------
-- Where else a spell may come from (0.35.530). "Where can I get Tiger's Fury?
-- Can you look it up and then set up the game so that it can figure this out
-- on its own?" Flow Improvements said, with two exclamation marks: "Tiger's
-- Fury isn't at your class trainer on this game: a class quest may teach it.
-- Class quests you haven't done: A Student of Nature (level 2), Vile
-- Familiars (level 2) ..." Those are level 1 and 2 quests, nothing to do
-- with a level 24 spell. The guides for this game don't list Tiger's Fury at
-- all (not at the trainer, not a class quest, not a talent): it may be gone.
-- So Flow asks the game, in order:
--   * is it in your talent trees? Then it's a talent: Flow Talents.
--   * is there a class quest of yours you haven't done near the SPELL's
--     level (CQ.NEAR_BELOW under it up to CQ.NEAR_ABOVE over it)? Then
--     that's likely it, and Improvements names those. (26.52.79: it ran up to
--     2 over the PLAYER's level, so at 38 the level 40 Wisdom of the
--     Guardians was named for level 24 Tiger's Fury. A form's quest starts at
--     the form's own level: every one of the druid's did, 10, 14, 16, 20.)
--     Where the game says which spell a quest teaches (CQ.Teaches), that
--     decides instead of the level, both ways.
--   * neither: Flow doesn't advise it (nothing nags about a spell this game
--     may not have); /flow classquests says so, and the diagnostics carry it.
-------------------------------------------------------------------------------
CQ.NEAR_BELOW, CQ.NEAR_ABOVE = 4, 2
-- The spells a quest teaches, when the game says: { [spell name] = true }, or nil (it doesn't say: the quest isn't
-- loaded, it teaches nothing, or this client has no such call). The quest data has no such field (looked 26.52.79).
function CQ.Teaches(id)
    local QI = C_QuestInfoSystem
    if not (QI and QI.GetQuestRewardSpells and QI.GetQuestRewardSpellInfo) then return nil end
    local ok, ids = pcall(QI.GetQuestRewardSpells, id)
    local out
    for _, spell in ipairs(ok and type(ids) == "table" and ids or {}) do
        local okI, info = pcall(QI.GetQuestRewardSpellInfo, id, spell)
        local name = okI and type(info) == "table" and ns.api.Safe(info.name) or nil
        if type(name) == "string" then
            out = out or {}
            out[name] = true
        end
    end
    return out
end
-- Pure: can this class quest teach that spell? What the game says it teaches decides; when it says nothing, the
-- quest must start round the spell's own level, and at one you've (nearly) reached.
function CQ.CanTeach(q, spell, spellLevel, level)
    if q.teaches and next(q.teaches) then return q.teaches[spell] == true end
    local at = q.minLevel or q.level or 0
    spellLevel = spellLevel or 0
    return at >= spellLevel - CQ.NEAR_BELOW and at <= spellLevel + CQ.NEAR_ABOVE and at <= (level or 0) + CQ.NEAR_ABOVE
end
-- Pure: the class quests that may teach a spell, not done, not in your log.
function CQ.Near(quests, spellLevel, level, spell)
    local out = {}
    for _, q in ipairs(quests or {}) do
        if not q.done and not q.inLog and CQ.CanTeach(q, spell, spellLevel, level) then out[#out + 1] = q end
    end
    table.sort(out, function(a, b)
        local la, lb = a.minLevel or a.level or 0, b.minLevel or b.level or 0
        if la ~= lb then return la < lb end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- Pure: where it may come from: "talent", "quest" or "unknown".
--   talents: { [name] = true } (the game's talent trees)
function CQ.Where(spell, near, talents)
    if talents and talents[spell] then return "talent" end
    if near and #near > 0 then return "quest" end
    return "unknown"
end
-- The names in your talent trees (empty when the game shows none).
function CQ.TalentNames()
    local out = {}
    local T = ns.talents
    if not (T and T.Read) then return out end
    local ok, nodes = pcall(T.Read)
    for _, n in ipairs(ok and type(nodes) == "table" and nodes or {}) do
        if n.name then out[n.name] = true end
    end
    return out
end
function CQ.TalentText(spell)
    return string.format("%s isn't at your class trainer on this game: it's a talent. Flow Talents (/flow talents) shows where it sits.", spell)
end

ns:Register("advisor", "classQuests", {
    check = function(rest)
        local out = {}
        if rest then ns.perf.Try(CQ.Wire, rest); rest() else pcall(CQ.Wire) end
        local ok, orphans = pcall(CQ.Orphans)
        if not ok or #orphans == 0 then return out end
        if not CQ.scanned then pcall(CQ.Scan) return out end
        local now, level = CQ.Now(rest), UnitLevel("player")
        if rest then rest() end
        local talents = CQ.TalentNames()
        for _, s in ipairs(orphans) do
            if rest then rest() end
            local near = CQ.Near(now, s.level, level, s.spell)
            local where = CQ.Where(s.spell, near, talents)
            if where == "talent" then
                out[#out + 1] = { importance = 40, text = CQ.TalentText(s.spell), improves = s.improves }
            elseif where == "quest" then
                out[#out + 1] = {
                    importance = CQ.IsForm(s.spell) and CQ.FORM_IMPORTANCE or 75,
                    text = CQ.Text(s.spell, near),
                    improves = s.improves,
                    goalKey = near[1] and ("pickup:" .. near[1].id) or nil,   -- (its link, when the route has that step)
                }
            end
        end
        return out
    end,
})

local function names(set)
    local out = {}
    for name in pairs(set) do out[#out + 1] = name end
    table.sort(out)
    return table.concat(out, ", ")
end
function CQ.Lines()
    if not CQ.scanned then
        pcall(CQ.Scan)
        return { "class quests: looking through the quest data; ask again in a moment" }
    end
    local now = CQ.Now()
    local out = { string.format("class quests in the quest data for your class: %d", #now) }
    table.sort(now, function(a, b) return (a.minLevel or a.level or 0) < (b.minLevel or b.level or 0) end)
    for _, q in ipairs(now) do
        out[#out + 1] = string.format("  [%d] %s (level %s, from %s)%s: %s%s", q.id, tostring(q.name), tostring(q.level or "?"),
            tostring(q.minLevel or "?"), q.starter and (", " .. q.starter) or "", q.done and "done" or (q.inLog and "in your log" or "not done"),
            ((q.pre and #q.pre > 0) and (" (after " .. table.concat(q.pre, ", ") .. ")") or "") .. (q.teaches and ("; the game says it teaches " .. names(q.teaches)) or ""))
    end
    local ok, orphans = pcall(CQ.Orphans)
    local talents = CQ.TalentNames()
    for _, s in ipairs(ok and orphans or {}) do
        local near = CQ.Near(now, s.level, UnitLevel("player"), s.spell)
        local where = CQ.Where(s.spell, near, talents)
        out[#out + 1] = string.format("  not at the trainer, no quest known to Flow: %s (level %d in Flow's list): %s", s.spell, s.level or 0,
            where == "talent" and "it's in your talent trees"
            or where == "quest" and ("class quests near its level: " .. #near .. ", the first " .. tostring(near[1].name))
            or "not in your talent trees, no class quest near its level: this game may not have it, so Flow doesn't advise it")
    end
    local _, token = UnitClass("player")
    for _, s in ipairs(ns:Get("classSpells", token) or {}) do
        if s.questFromData then
            out[#out + 1] = string.format("  %s: class quest taken from the quest data: %s", s.spell, table.concat(s.quest or {}, ", "))
        end
    end
    return out
end
ns.commands.classquests = function()
    for i, l in ipairs(CQ.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-- A first look a little after login, so the diagnostics have the list.
ns:On("PLAYER_ENTERING_WORLD", function()
    if not CQ.scanned then ns.startUp.Queue("class quests", "rest", function() pcall(CQ.Scan) end, 20) end
end)
