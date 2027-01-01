-- What the game itself told Flow: facts that correct Flow's built-in lists.
--
-- "Can you be collecting these kinds of things? How can we start to gather
-- this data so it keeps getting better?" (0.35.220) Flow's class lists and
-- the quest data are approximate on WoW: Forever: Cure Poison isn't taught
-- at 14 here, some quests have no place at all. Each time the game shows
-- the truth, Flow keeps it:
--
--   spells   what a class trainer lists: the spell, its rank, the level it
--            asks, its price                      (read at every trainer)
--   first    the level a trainer first teaches a spell, seen by a character
--            that didn't know it yet (then the list starts at its first
--            rank). It puts the class list's levels right (0.35.310: "rake
--            is lvl 24": Flow kept advising it at 20, from Classic's list,
--            although the trainer had said 24 since level 16)
--   lacks    a spell of Flow's class list that a trainer, read at a level
--            where the list says it's due, doesn't have at all
--   spots    where a quest's objective was done or the quest handed in,
--            for quests the data can't place      (Quests/LearnedSpots.lua)
--   rep      what a creature's kill gives and costs in reputation, from the
--            game's own messages                  (Quests/RepKill.lua)
--   givers   where a quest giver who walks a path offered a quest, and where
--            their greeting had none of it         (Quests/WhoGives.lua, 0.35.867)
--   escortFoes  the strongest enemy that attacked an escort, by its level
--            (Quests/EscortFoes.lua, 0.35.869)
--   walkers  a group that walks a path (a caravan): when it was at each end, a new spawn of it there,
--            and how long it takes to come round (Quests/GiverEnds.lua, 26.51.7; only the times round are shared)
--   pickups  where a quest's thing was picked up inside a dungeon: the game's name for the place, the boss
--            beaten before it, what it lay in      (Nav/DungeonPickups.lua, 26.52.120)
--   dungeonLevels  a dungeon's levels as the game's group finder lists them
--            (Nav/DungeonLevels.lua, 0.35.957)
--   talentSpells  a spell a class trainer shows red until you take its talent
--            (Trainer.lua TR.TalentGated, 0.35.1032): Flow says nothing of it
--            until the talent is yours
--   profLacks  a recipe a profession trainer's whole list didn't have, by the skill it
--            was read at (Crafting/RecipeSources.lua, 0.35.1049)
--
--   notNeeded  a quest an NPC offered though a quest the data puts before it wasn't done: that one isn't
--            needed first (Quests/LeadIns.lua)
--   startsNow  a quest that starts something the moment it's accepted, though the quest data doesn't say so: the
--            game asked a party to join it (Quests/StartsNow.lua)
--   started  the attackers' waves in such a quest, and how soon the thing it has you use could be used again
--            (Quests/StartedLog.lua, 26.53.232)
--
-- Kept for the whole account (FlowDB.facts): game facts only, a class, a
-- level, a spell name, a price, a quest number, a map spot. Nothing about
-- you or your characters. Flow uses them at once: the advice follows what
-- trainers really teach, whichever of your characters saw it.
--
-- Sharing is the same opt-in as the NPC spots: /flow places share lists
-- them in your saved data, tools\share-facts.ps1 merges that list into
-- Learned\Facts.lua, and a pull request brings it to every Flow player
-- (docs/SHARE-PLACES.md). Nothing leaves your computer by itself.
--
--   /flow facts    what Flow has learned, and what came with Flow

local _, ns = ...
local F = {}
ns.facts = F

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.spells = saved.facts.spells or {}
    saved.facts.lacks = saved.facts.lacks or {}
    saved.facts.first = saved.facts.first or {}
    saved.facts.givers = saved.facts.givers or {}
    saved.facts.talentSpells = saved.facts.talentSpells or {}
end)

-- Pure (0.35.1032): a spell the trainer shows red until you take its talent. -> true when new
function F.NoteTalentSpell(into, class, name)
    if not (type(into) == "table" and type(class) == "string" and type(name) == "string" and name ~= "") then return false end
    into[class] = into[class] or {}
    if into[class][name] then return false end
    into[class][name] = true
    return true
end
-- Is this one of those? Yours first, then what came with Flow.
function F.TalentSpell(class, name, own, sharedFacts)
    own = own or (ns.db and ns.db.facts) or {}
    sharedFacts = sharedFacts or F.Shared()
    for _, src in ipairs({ own, sharedFacts }) do
        local list = src.talentSpells and src.talentSpells[class]
        if list and list[name] then return true end
    end
    return false
end

-- A spell's key: its name, with its rank where the game gives one.
function F.SpellKey(name, rank)
    if type(rank) == "string" and rank ~= "" then return name .. " (" .. rank .. ")" end
    return name
end

-- Pure: one trainer line into the table. The lowest level and price seen
-- win (a trainer never asks more than another for the same rank).
function F.NoteSpell(spells, class, name, rank, level, cost)
    if not (spells and class and type(name) == "string" and name ~= "") then return false end
    spells[class] = spells[class] or {}
    local key = F.SpellKey(name, rank)
    local old = spells[class][key]
    level, cost = tonumber(level) or 0, tonumber(cost) or 0
    if old and (old.level or 0) > 0 and (level == 0 or old.level <= level) then
        if cost > 0 and ((old.cost or 0) == 0 or cost < old.cost) then old.cost = cost end
        return false
    end
    spells[class][key] = { name = name, rank = (type(rank) == "string" and rank ~= "") and rank or nil, level = level, cost = cost }
    return true
end

-- Pure: the level a trainer first teaches a spell, from a character that
-- didn't know it. The lowest seen wins. (A trainer's lowest line for a spell
-- you know is a later rank, Moonfire at 16 rather than 4: so "spells" alone
-- can't say, and a known spell is never noted here.)
function F.NoteFirst(first, class, name, level)
    level = tonumber(level) or 0
    if not (first and class and type(name) == "string" and name ~= "" and level > 0) then return false end
    first[class] = first[class] or {}
    local old = first[class][name]
    if old and old <= level then return false end
    first[class][name] = level
    return true
end

-- Pure: trainer lines read before "first" existed (0.35.310). A spell this
-- character still doesn't know was listed from its first rank whenever it
-- was read, so its lowest level is where it starts. (Lines with a later rank
-- named are left out. On an account with two characters of a class, a line
-- may be the other's; the next trainer visit corrects it.) known: { [name] = true }.
function F.FirstFromSeen(spells, first, class, known)
    local n = 0
    for _, s in pairs(spells and spells[class] or {}) do
        if s.name and not known[s.name] and (s.rank == nil or s.rank == "" or s.rank == "Rank 1")
            and F.NoteFirst(first, class, s.name, s.level) then
            n = n + 1
        end
    end
    return n
end

-- The level a trainer first teaches a spell: the lowest of yours and what
-- came with Flow. nil: no trainer was seen with it.
function F.FirstLevel(class, name, own, sharedFacts)
    own = own or (ns.db and ns.db.facts) or {}
    sharedFacts = sharedFacts or F.Shared()
    local best
    for _, src in ipairs({ own, sharedFacts }) do
        local lv = src.first and src.first[class] and src.first[class][name]
        if lv and (not best or lv < best) then best = lv end
    end
    return best
end

-- Pure: the class list's levels put right by what trainers teach, in place
-- (the list is Flow's guess from Classic; the trainer is the truth). The
-- list's own level is kept as listLevel. Spells from a quest or with a note
-- of their own aren't a trainer's. firstOf(name) -> level or nil.
-- -> what changed: { { spell, from, to } }.
function F.FixLevels(list, firstOf)
    local changed = {}
    for _, s in ipairs(list or {}) do
        if s.spell and not s.quest and not s.note then
            local lv = firstOf(s.spell)
            if lv and lv ~= s.level then
                s.listLevel = s.listLevel or s.level
                changed[#changed + 1] = { spell = s.spell, from = s.level, to = lv }
                s.level = lv
            end
        end
    end
    return changed
end

-- Your class's list, put right now. Said once a spell in the log.
F.fixed = {}
function F.Apply(class)
    local list = class and ns:Get("classSpells", class)
    if not list then return 0 end
    local changed = F.FixLevels(list, function(name) return F.FirstLevel(class, name) end)
    for _, c in ipairs(changed) do
        F.fixed[c.spell] = c
        ns:Log("facts", string.format("%s: trainers teach it at level %d (Flow's list said %d)", c.spell, c.to, c.from))
    end
    return #changed
end

-- Pure: a class-list spell a trainer doesn't have, read at `level`. Kept at
-- the highest level it was seen missing: "not taught up to level N".
function F.NoteLack(lacks, class, name, level)
    if not (lacks and class and name and level) then return false end
    lacks[class] = lacks[class] or {}
    if (lacks[class][name] or 0) >= level then return false end
    lacks[class][name] = level
    return true
end

-- (26.53.50) Has a class trainer ever listed it? Then "no trainer has it" isn't so. "No trainer had Dire Bear Form up to
-- level 40" was noted the moment it was bought: the trainer's list no longer had it, and the spellbook didn't have it yet.
function F.Listed(spells, class, name)
    for _, s in pairs(spells and spells[class] or {}) do
        if s.name == name then return true end
    end
    return false
end
-- Pure: takes back the "no trainer has it" of every spell a trainer did list (all noted before that was asked). -> the lines taken
function F.TakeBack(facts)
    local out = {}
    for class, list in pairs(facts and facts.lacks or {}) do
        for name in pairs(list) do
            if F.Listed(facts.spells, class, name) then
                out[#out + 1] = class .. ": " .. name
                list[name] = nil
            end
        end
    end
    table.sort(out)
    return out
end

-- Pure: which of a class list's spells a trainer's list lacks. list: the
-- class's spells ({ spell, level, quest, note }); names: { [name] = true }
-- the trainer listed; known: your spells; level: yours. Only spells the
-- list says a trainer teaches (no quest, no note) and that are due.
function F.Lacking(list, names, known, level)
    local out = {}
    for _, s in ipairs(list or {}) do
        if s.spell and (s.level or 0) <= level and not s.quest and not s.note
            and not (known and known[s.spell]) and not names[s.spell] then
            out[#out + 1] = s.spell
        end
    end
    return out
end

-- What came with Flow (Learned\Facts.lua, from players who shared).
-- (0.35.841) Pure: one shared list's reputation a kill (RepKill.lua) added to `into`: what a creature's
-- kill gives and costs ({ [npc] = { name, f = { [faction] = { lo, hi, b } } } }), and creatures seen to
-- give none ({ [npc] = kills }).
function F.SharedRep(into, data)
    into.rep, into.none = into.rep or {}, into.none or {}
    for npc, r in pairs(data and data.rep or {}) do
        if type(npc) == "number" and type(r) == "table" then
            local o = into.rep[npc] or { name = r.name, f = {} }
            into.rep[npc] = o
            for faction, f in pairs(r.f or {}) do
                if type(f) == "table" and tonumber(f.lo) and tonumber(f.hi) then
                    o.f[faction] = { lo = tonumber(f.lo), hi = tonumber(f.hi), b = f.b and true or nil }
                end
            end
        end
    end
    for npc, k in pairs(data and data.none or {}) do
        if type(npc) == "number" and tonumber(k) then into.none[npc] = math.max(into.none[npc] or 0, tonumber(k)) end
    end
    return into
end

-- (0.35.842) What one kill of a creature does to each faction, for other parts of Flow (choosing between
-- rival factions' quests): { [faction name] = signed amount } (a loss below 0; the middle of what was seen
-- when it varied). {} when it's known to give none; nil when no kill of it has been seen. Yours and what
-- came with Flow (RepKill.lua RK.Of). of: stands in for RK.Of (tests).
function F.RepOfKill(npcId, of)
    of = of or (ns.repKill and ns.repKill.Of)
    local r = of and of(npcId)
    if not r then return nil end
    local out = {}
    for faction, f in pairs(r.f or {}) do
        local mid = (f.lo + f.hi) / 2
        out[faction] = mid >= 0 and math.floor(mid + 0.5) or -math.floor(-mid + 0.5)
    end
    return out
end

-- (0.35.867) Pure: one shared list's giver spots added to `into.givers`:
-- { [quest] = { n = npc, yes = { { map, x, y } }, no = { ... } } } (data's spots as { map, x, y } or { m, x, y }).
function F.SharedGivers(into, data)
    into.givers = into.givers or {}
    for quest, g in pairs(data and data.givers or {}) do
        if type(quest) == "number" and type(g) == "table" then
            local o = into.givers[quest] or { n = g.n, yes = {}, no = {} }
            into.givers[quest] = o
            for _, kind in ipairs({ "yes", "no" }) do
                for _, p in ipairs(type(g[kind]) == "table" and g[kind] or {}) do
                    local map, x, y = tonumber(p.map or p[1]), tonumber(p.x or p[2]), tonumber(p.y or p[3])
                    if map and x and y then o[kind][#o[kind] + 1] = { map = map, x = x, y = y } end
                end
            end
        end
    end
    return into
end

local shared
function F.Shared()
    if shared then return shared end
    shared = { spells = {}, lacks = {}, spots = {}, first = {}, offers = {}, rep = {}, none = {}, givers = {}, escortFoes = {}, dungeonLevels = {}, talentSpells = {},
               profLacks = {}, walkers = {}, notNeeded = {}, sells = {}, startsNow = {}, started = {} }
    for _, data in ns:Each("sharedFacts") do
        for class, list in pairs(data.talentSpells or {}) do   -- (0.35.1032)
            for name in pairs(list) do F.NoteTalentSpell(shared.talentSpells, class, name) end
        end
        for class, list in pairs(data.first or {}) do
            shared.first[class] = shared.first[class] or {}
            for name, lv in pairs(list) do
                if not shared.first[class][name] or lv < shared.first[class][name] then shared.first[class][name] = lv end
            end
        end
        for class, list in pairs(data.spells or {}) do
            shared.spells[class] = shared.spells[class] or {}
            for key, s in pairs(list) do shared.spells[class][key] = s end
        end
        for class, list in pairs(data.lacks or {}) do
            shared.lacks[class] = shared.lacks[class] or {}
            for name, lv in pairs(list) do shared.lacks[class][name] = math.max(shared.lacks[class][name] or 0, lv) end
        end
        -- (0.35.1049) Recipes a profession trainer's whole list didn't have, by the skill it was read at.
        for prof, list in pairs(type(data.profLacks) == "table" and data.profLacks or {}) do
            shared.profLacks[prof] = shared.profLacks[prof] or {}
            for name, lv in pairs(list) do
                if type(lv) == "number" then shared.profLacks[prof][name] = math.max(shared.profLacks[prof][name] or 0, lv) end
            end
        end
        -- (0.35.793) Quests NPCs offer that the quest data doesn't have (NewQuests.lua).
        for quest, o in pairs(data.offers or {}) do
            if type(o) == "table" then shared.offers[quest] = { n = o.npcId, npc = o.npc, lv = o.level, m = o.map, x = o.x, y = o.y, t = o.title } end
        end
        for quest, by in pairs(data.spots or {}) do
            shared.spots[quest] = shared.spots[quest] or {}
            for index, pts in pairs(by) do shared.spots[quest][index] = pts end
        end
        F.SharedRep(shared, data)
        for quest, list in pairs(type(data.notNeeded) == "table" and data.notNeeded or {}) do   -- (LeadIns.lua)
            shared.notNeeded[quest] = shared.notNeeded[quest] or {}
            for _, before in ipairs(type(list) == "table" and list or {}) do shared.notNeeded[quest][before] = true end
        end
        for quest in pairs(type(data.startsNow) == "table" and data.startsNow or {}) do shared.startsNow[quest] = true end   -- (StartsNow.lua)
        ns.startedLog.SharedInto(shared, data)   -- (26.53.232: the waves of a quest that starts at once, StartedLog.lua)
        ns.sellers.SharedInto(shared, data)   -- (26.53.11: who sells a recipe, Crafting/Sellers.lua)
        -- (0.35.867) Where a giver who walks a path offered a quest, and where they had none (WhoGives.lua).
        F.SharedGivers(shared, data)
        -- (26.51.7) How long a walking group takes to come round (GiverEnds.lua).
        if ns.giverEnds then ns.giverEnds.SharedInto(shared, data) end
        -- (0.35.957) A dungeon's levels as the game listed them (Nav/DungeonLevels.lua).
        if ns.dungeonLevels then ns.dungeonLevels.SharedInto(shared, data) end
        if ns.boons and ns.boons.SharedInto then ns.boons.SharedInto(shared, data) end   -- (0.35.1030)
        ns.dungeonPickups.SharedInto(shared, data)   -- (26.52.120: where things lie in dungeons)
        -- (0.35.869) The strongest enemy that attacked an escort (EscortFoes.lua): the highest level wins.
        for quest, e in pairs(data.escortFoes or {}) do
            if type(quest) == "number" and type(e) == "table" and tonumber(e.hi) then
                local o = shared.escortFoes[quest]
                if not o or o.hi < tonumber(e.hi) then shared.escortFoes[quest] = { hi = tonumber(e.hi), name = e.name } end
            end
        end
    end
    return shared
end
function F.ResetShared() shared = nil end   -- (tests)

-- Is this class-list spell known not to be taught up to `level`? Yours
-- first, then what came with Flow. (A spell seen at a trainer since beats
-- an older "lacks".)
function F.NotTaught(class, name, level, own, sharedFacts)
    own = own or (ns.db and ns.db.facts) or {}
    sharedFacts = sharedFacts or F.Shared()
    for _, src in ipairs({ own, sharedFacts }) do
        if F.Listed(src.spells, class, name) then return false end   -- a trainer does list it
    end
    for _, src in ipairs({ own, sharedFacts }) do
        local lv = src.lacks and src.lacks[class] and src.lacks[class][name]
        if lv and lv >= level then return true end
    end
    return false
end

-- A learned spot for a quest that came with Flow (yours are in LearnedSpots).
function F.SharedSpots(questID, index)
    local by = F.Shared().spots[questID]
    local pts = by and by[index]
    if type(pts) ~= "table" or #pts == 0 then return nil end
    local out = {}
    for _, p in ipairs(pts) do out[#out + 1] = { map = p[1] or p.map, x = p[2] or p.x, y = p[3] or p.y } end
    return out
end

-- A class trainer was read (Trainer.lua): its lines, and what it lacks.
--   services: { { name, sub, level, cost } }
function F.TrainerRead(class, services, level, known)
    if not (ns.db and ns.db.facts and class) then return 0 end
    local n, names = 0, {}
    ns.db.facts.first = ns.db.facts.first or {}
    local firsts = 0
    for _, s in ipairs(services or {}) do
        names[s.name] = true
        if F.NoteSpell(ns.db.facts.spells, class, s.name, s.sub, s.level, s.cost) then n = n + 1 end
        if known and not known[s.name] and (s.sub == nil or s.sub == "" or s.sub == "Rank 1")
            and F.NoteFirst(ns.db.facts.first, class, s.name, s.level) then
            n, firsts = n + 1, firsts + 1
        end
    end
    if firsts > 0 and class == select(2, UnitClass("player")) then F.Apply(class) end
    F.TakeBack(ns.db.facts)
    -- (One that another took the place of isn't missing: the trainer has no more of it for you.)
    local list = ns:Get("classSpells", class)
    for _, name in ipairs(F.Lacking(list, names, known and ns.replaced.With(known, list), level)) do
        if not F.Listed(ns.db.facts.spells, class, name) and F.NoteLack(ns.db.facts.lacks, class, name, level) then
            n = n + 1
            ns:Log("facts", string.format("%s: a level %d trainer has no %s (Flow's list said it would)", class, level, name))
        end
    end
    if n > 0 then ns:Log("facts", string.format("%s trainer read at level %d: %d new fact(s)", class, level, n)) end
    return n
end

-- (0.35.1049) A profession trainer's whole list (RecipeSources.lua: every lesson, the ones you can't
-- learn yet too, or nothing at all) and the recipes of that profession it didn't have. "Flow is
-- telling me to stop at the first aid trainer ... you hold materials for 3 recipes you don't know.
-- I got to the first aid trainer and there's nothing there for me." Kept as
--   profLacks[profession][recipe] = the highest skill a whole list was read at without it,
-- so no character (and, shared, no player) is sent to a trainer to ask about it again until their
-- skill passes that by RecipeSources' RS.RECHECK. A list that has it again takes the fact back.
-- Pure: rows: the list's rows ({ name }); recipes: { [name] = recipe } the profession's recipes
-- Flow has seen whole; known: yours ({ [name] = ... }). -> how many facts are new.
function F.NoteProfLacks(lacks, prof, rows, rank, recipes, known)
    -- (Without your recipes read, a lesson you know and the window doesn't show would read as missing.)
    if not (type(lacks) == "table" and type(prof) == "string" and type(rank) == "number" and type(known) == "table") then return 0 end
    local listed, n = {}, 0
    for _, r in ipairs(type(rows) == "table" and rows or {}) do
        if type(r) == "table" and type(r.name) == "string" then listed[r.name] = true end
    end
    local mine = lacks[prof]
    for name in pairs(listed) do
        if mine and mine[name] then mine[name] = nil; n = n + 1 end
    end
    for name in pairs(type(recipes) == "table" and recipes or {}) do
        if not listed[name] and not known[name] then
            lacks[prof] = lacks[prof] or {}
            if (lacks[prof][name] or -1) < rank then
                lacks[prof][name] = rank
                n = n + 1
            end
        end
    end
    return n
end

function F.ProfTrainerRead(prof, rows, rank, recipes, known)
    if not (ns.db and ns.db.facts) then return 0 end
    ns.db.facts.profLacks = ns.db.facts.profLacks or {}
    local n = F.NoteProfLacks(ns.db.facts.profLacks, prof, rows, rank, recipes, known)
    if n > 0 then ns:Log("facts", string.format("%s trainer read at skill %d: %d recipe fact(s) changed", prof, rank, n)) end
    return n
end

-- (26.53.221) What your own trainers didn't teach isn't a test's: one that made up a cook of 212 asked about two real recipes, and
-- failed from the day the player's own cook had been asked about them.
ns:Register("testAside", "what trainers don't teach", { of = function() return ns.db and ns.db.facts end, empty = { "profLacks" } })

-- Is a recipe known not to be taught by a profession trainer, for your skill? Yours first, then
-- what came with Flow. A trainer's list this character saved that has it says it is taught.
--   lists: ns.db.recipeSources (yours)
function F.ProfNotTaught(prof, recipe, rank, own, sharedFacts, lists)
    if not (prof and recipe) then return false end
    lists = lists or (ns.db and ns.db.recipeSources)
    local l = type(lists) == "table" and lists[prof]
    for _, r in ipairs(type(l) == "table" and type(l.rows) == "table" and l.rows or {}) do
        if type(r) == "table" and r.name == recipe then return false end
    end
    own = own or (ns.db and ns.db.facts) or {}
    sharedFacts = sharedFacts or F.Shared()
    local again = ns.recipeSources and ns.recipeSources.RECHECK or 25
    for _, src in ipairs({ own, sharedFacts }) do
        local lv = src.profLacks and src.profLacks[prof] and src.profLacks[prof][recipe]
        if type(lv) == "number" and (type(rank) ~= "number" or rank < lv + again) then return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- Sharing (with /flow places share; tools\share-facts.ps1)
-------------------------------------------------------------------------------
--   "S|CLASS|spell|rank|level|cost"   a trainer's line (rank may be empty)
--   "L|CLASS|spell|level"             a class-list spell no trainer had up to that level
--   "F|CLASS|spell|level"             the level a trainer first teaches a spell
--   "T|CLASS|spell"                   a spell red at the trainer until you take its talent (0.35.1032)
--   "P|profession|recipe|skill"       a profession trainer's whole list, read at that skill, didn't have it (0.35.1049)
--   "Q|questID|index|map|x|y"         where an objective was done (index: a number, or "done")
--   "O|questID|npcID|level|map|x|y|title"  a quest an NPC offers that the quest data doesn't have
--                                     (NewQuests.lua; not one that's gone from its NPC)
--   "R|npcID|faction|lo|hi|bonus|name"  what a kill of it does to a faction (lo..hi, a loss below 0;
--                                     bonus 1: seen with a reputation bonus) (RepKill.lua, 0.35.841)
--   "N|npcID|kills|name"              a creature seen to give no reputation in that many kills
--   "G|questID|npcID|said|map|x|y"   where a giver who walks a path offered the quest (said 1) or had
--                                     none of it on offer (said 0) (WhoGives.lua, 0.35.867)
--   "A|questID|level|name"           the strongest enemy that attacked an escort (EscortFoes.lua, 0.35.869)
--   "W|npcID|lap|half"               how long a walking group (known by its lowest NPC id) takes to come round to an end,
--                                     and from one end to the other, in seconds, 0 = not known (GiverEnds.lua, 26.51.7);
--                                     "W|npcID|lap|half|back|way" when Flow saw them come back by the other way (back,
--                                     seconds) or the way they offered their quest heading (WalkerLog.lua, 26.51.26)
--   "D|areaID|wing|lo|hi"            a dungeon's levels as the game's group finder listed them (the wing may be
--                                     empty, hi 0 when the game gave no top) (Nav/DungeonLevels.lua, 0.35.957)
--   "I|questID|objective|area|bossID|object"  a quest's thing picked up inside a dungeon: the game's name for the place,
--                                     the boss beaten before it (0: none) and what it lay in (may be empty)
--                                     (Nav/DungeonPickups.lua, 26.52.120)
--   "E|questID"                       a quest that starts at once: the game asked a party to join it (StartsNow.lua, 26.53.31)
--   "X|boon|pct|on|secs"              what an XP buff's own text said (Boons.lua, 0.35.1030)
-- Pure: only what it's given. (26.52.84: the XP buffs were read from the saved data in here, so "nothing learned"
-- listed one, four self-tests counted a line too many, and nobody saw it in a game with none.)
--   boons: ns.db.boons.seen
function F.ShareLines(facts, spots, boons)
    local lines = {}
    local function clean(s) return type(s) == "string" and not s:find("[|\n\"\\]") and #s <= 64 end
    for class, list in pairs(facts and facts.spells or {}) do
        for _, s in pairs(list) do
            if clean(class) and clean(s.name) and (s.rank == nil or clean(s.rank)) then
                lines[#lines + 1] = string.format("S|%s|%s|%s|%d|%d", class, s.name, s.rank or "", s.level or 0, s.cost or 0)
            end
        end
    end
    for class, list in pairs(facts and facts.lacks or {}) do
        for name, lv in pairs(list) do
            if clean(class) and clean(name) then lines[#lines + 1] = string.format("L|%s|%s|%d", class, name, lv) end
        end
    end
    for class, list in pairs(facts and facts.first or {}) do
        for name, lv in pairs(list) do
            if clean(class) and clean(name) then lines[#lines + 1] = string.format("F|%s|%s|%d", class, name, lv) end
        end
    end
    for class, list in pairs(facts and facts.talentSpells or {}) do   -- (0.35.1032)
        for name in pairs(list) do
            if clean(class) and clean(name) then lines[#lines + 1] = string.format("T|%s|%s", class, name) end
        end
    end
    -- (0.35.1049) "P|profession|recipe|skill": a profession trainer's whole list, read at that skill, didn't have it.
    for prof, list in pairs(facts and facts.profLacks or {}) do
        for name, lv in pairs(list) do
            if clean(prof) and clean(name) and type(lv) == "number" then lines[#lines + 1] = string.format("P|%s|%s|%d", prof, name, lv) end
        end
    end
    for quest, by in pairs(spots or {}) do
        for index, pts in pairs(by) do
            for _, p in ipairs(pts) do
                if type(quest) == "number" and p.map and p.x and p.y then
                    lines[#lines + 1] = string.format("Q|%d|%s|%d|%.4f|%.4f", quest, tostring(index), p.map, p.x, p.y)
                end
            end
        end
    end
    for quest, e in pairs(facts and facts.offers or {}) do
        if type(quest) == "number" and type(e) == "table" and not e.gone and not e.rep and type(e.n) == "number"
            and e.m and e.x and e.y and clean(e.t) and not e.t:find("[%c]") then
            lines[#lines + 1] = string.format("O|%d|%d|%d|%d|%.4f|%.4f|%s", quest, e.n, tonumber(e.lv) or 0, e.m, e.x, e.y, e.t)
        end
    end
    -- (0.35.841) Reputation a kill (RepKill.lua): one line a creature and faction; a creature seen to give
    -- none only after a few kills (a standing at its cap gives none for a while).
    for npc, r in pairs(facts and facts.rep or {}) do
        if type(npc) == "number" and type(r) == "table" and (r.name == nil or clean(r.name)) then
            local any = false
            for faction, f in pairs(r.f or {}) do
                if clean(faction) and type(f) == "table" and tonumber(f.lo) and tonumber(f.hi) then
                    any = true
                    lines[#lines + 1] = string.format("R|%d|%s|%d|%d|%d|%s", npc, faction, f.lo, f.hi, f.b and 1 or 0, r.name or "")
                end
            end
            local none = ns.repKill and ns.repKill.SHARE_NONE or 3
            if not any and next(r.f or {}) == nil and (tonumber(r.k) or 0) >= none then
                lines[#lines + 1] = string.format("N|%d|%d|%s", npc, r.k, r.name or "")
            end
        end
    end
    for quest, e in pairs(facts and facts.escortFoes or {}) do
        if type(quest) == "number" and type(e) == "table" and tonumber(e.hi) and (e.name == nil or clean(e.name)) then
            lines[#lines + 1] = string.format("A|%d|%d|%s", quest, tonumber(e.hi), e.name or "")
        end
    end
    -- "B|quest|before": an NPC offered the quest without the one before it (LeadIns.lua).
    for quest, list in pairs(facts and facts.notNeeded or {}) do
        for before in pairs(type(list) == "table" and list or {}) do
            if type(quest) == "number" and type(before) == "number" then lines[#lines + 1] = string.format("B|%d|%d", quest, before) end
        end
    end
    for quest in pairs(facts and facts.startsNow or {}) do   -- (StartsNow.lua)
        if type(quest) == "number" then lines[#lines + 1] = string.format("E|%d", quest) end
    end
    -- (26.53.232) Its waves, and how soon its thing can be used again: "U|quest|first|3,4|41|lo|hi|attacker|thing|again" (StartedLog.lua).
    for _, l in ipairs(ns.startedLog.ShareLines(facts and facts.started)) do lines[#lines + 1] = l end
    for quest, g in pairs(facts and facts.givers or {}) do
        if type(quest) == "number" and type(g) == "table" and type(g.n) == "number" then
            for kind, said in pairs({ yes = 1, no = 0 }) do
                for _, p in ipairs(type(g[kind]) == "table" and g[kind] or {}) do
                    if tonumber(p.map) and tonumber(p.x) and tonumber(p.y) then
                        lines[#lines + 1] = string.format("G|%d|%d|%d|%d|%.4f|%.4f", quest, g.n, said, p.map, p.x, p.y)
                    end
                end
            end
        end
    end
    -- (0.35.957) A dungeon's levels as the game listed them: "D|area|wing|lo|hi" (Nav/DungeonLevels.lua).
    if ns.dungeonLevels then
        for _, l in ipairs(ns.dungeonLevels.ShareLines(facts and facts.dungeonLevels)) do lines[#lines + 1] = l end
    end
    -- (26.51.7) A walking group's times round: "W|npc|lap|half" (GiverEnds.lua).
    if ns.giverEnds then
        for _, l in ipairs(ns.giverEnds.ShareLines(facts and facts.walkers)) do lines[#lines + 1] = l end
    end
    -- (26.52.120) Where a quest's thing lies inside a dungeon: "I|quest|objective|area|boss|object" (Nav/DungeonPickups.lua).
    for _, l in ipairs(ns.dungeonPickups.ShareLines(facts and facts.pickups)) do lines[#lines + 1] = l end
    -- (26.53.11) Who sells a recipe: "V|item|npc|map|x|y|price|side|name" (Crafting/Sellers.lua).
    for _, l in ipairs(ns.sellers.ShareLines(facts and facts.sells, clean)) do lines[#lines + 1] = l end
    -- (0.35.1030) What an XP buff's own text said: "X|boon|pct|on|secs" (Boons.lua BN.ShareLines).
    if boons and ns.boons and ns.boons.ShareLines then
        for _, l in ipairs(ns.boons.ShareLines(boons)) do lines[#lines + 1] = l end
    end
    table.sort(lines)
    return lines
end
-- Everything Flow has learned here, for /flow places share and the uploader.
function F.ShareNow() return F.ShareLines(ns.db.facts, ns.db.learnedSpots, ns.db.boons and ns.db.boons.seen) end

-------------------------------------------------------------------------------
-- /flow facts
-------------------------------------------------------------------------------
local function count(t)
    local n = 0
    for _, list in pairs(t or {}) do for _ in pairs(list) do n = n + 1 end end
    return n
end
function F.Lines()
    local own, sh = ns.db.facts or {}, F.Shared()
    local spots = 0
    for _, by in pairs(ns.db.learnedSpots or {}) do for _, pts in pairs(by) do spots = spots + #pts end end
    local out = { string.format("Flow has learned from the game: %d trainer line(s), %d spell(s) trainers don't have, %d quest spot(s)",
        count(own.spells), count(own.lacks), spots) }
    out[#out + 1] = string.format("  came with Flow (shared by players): %d trainer line(s), %d missing spell(s), %d quest(s) with spots",
        count(sh.spells), count(sh.lacks), (function() local n = 0; for _ in pairs(sh.spots) do n = n + 1 end; return n end)())
    out[#out + 1] = string.format("  first levels: %d of yours, %d came with Flow", count(own.first), count(sh.first))
    out[#out + 1] = string.format("  recipes a profession trainer doesn't teach: %d of yours, %d came with Flow", count(own.profLacks), count(sh.profLacks))
    local function n(t) local c = 0; for _ in pairs(t or {}) do c = c + 1 end; return c end
    out[#out + 1] = string.format("  reputation a kill: %d creature(s) of yours, %d came with Flow (/flow rep)", n(own.rep), n(sh.rep))
    out[#out + 1] = string.format("  where givers who walk a path offer their quests: %d quest(s) of yours, %d came with Flow", n(own.givers), n(sh.givers))
    out[#out + 1] = string.format("  walking groups' times round: %d of yours, %d came with Flow", n(own.walkers), n(sh.walkers))
    out[#out + 1] = string.format("  things picked up in dungeons, and where: %d quest(s) of yours, %d came with Flow", n(own.pickups), n(sh.pickups))
    out[#out + 1] = string.format("  quests offered without the one before them: %d of yours, %d came with Flow", n(own.notNeeded), n(sh.notNeeded))
    out[#out + 1] = string.format("  quests that start the moment they're accepted, learned from a party: %d of yours, %d came with Flow", n(own.startsNow), n(sh.startsNow))
    out[#out + 1] = string.format("  the waves of quests that start at once: %d of yours, %d came with Flow", n(own.started), n(sh.started))
    for class, list in pairs(own.lacks or {}) do
        for name, lv in pairs(list) do
            out[#out + 1] = string.format("  %s: no trainer had %s up to level %d", class, name, lv)
        end
    end
    local fixed = {}
    for _, c in pairs(F.fixed) do fixed[#fixed + 1] = string.format("%s %d -> %d", c.spell, c.from, c.to) end
    table.sort(fixed)
    if #fixed > 0 then out[#out + 1] = "  your class list put right by trainers: " .. table.concat(fixed, ", ") end
    out[#out + 1] = "  share them with every Flow player: /flow places share (game facts only, nothing about you)"
    return out
end
-- At login: "first" filled from trainer lines read before it existed (once
-- the spellbook is in, to know which spells you have), then your class's
-- list put right. (Again after each trainer visit: TrainerRead.)
ns:On("PLAYER_LOGIN", function()
    ns.perf.After(3, function()
        local _, class = UnitClass("player")
        local back = F.TakeBack(ns.db.facts)
        if #back > 0 then ns:Log("facts", "a trainer does teach these, so \"no trainer has it\" is taken back: " .. table.concat(back, ", ")) end
        local ok, known = pcall(function() return ns.rotation and ns.rotation:KnownSpells() end)
        if ok and type(known) == "table" and next(known) and ns.db.facts then
            ns.db.facts.first = ns.db.facts.first or {}
            local n = F.FirstFromSeen(ns.db.facts.spells, ns.db.facts.first, class, known)
            if n > 0 then ns:Log("facts", string.format("%d first level(s) taken from trainer lines read before", n)) end
        end
        F.Apply(class)
    end)
end)

ns.commands.facts = function()
    for i, l in ipairs(F.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "facts", { order = 61, title = "What Flow learns from the game", lines = {
    "What trainers really teach, which listed spells they don't have, and where unplaced quests were done: kept and used at once.",
    "/flow facts: the count. /flow places share lists them for sharing (docs/SHARE-PLACES.md).",
} })
