-- Built-in advisors. Each returns a list of advice items; see Advisor.lua.

local _, ns = ...

local function classToken() return select(2, UnitClass("player")) end

local function classSpellInfo(name)
    for _, s in ipairs(ns:Get("classSpells", classToken()) or {}) do
        if s.spell == name then return s end
    end
end

-------------------------------------------------------------------------------
-- Training: spells and ranks you could have but don't.
-------------------------------------------------------------------------------

local T = {}
ns.trainerAdvice = T
-- Pure: the route step where you get a spell that another one waits for: its
-- class quest's step, else your class trainer's. nil: Flow can't say (a
-- spell with a note of its own: a talent, a book).
--   spells: your class's list ({ spell, quest, note });
--   questKeyOf(spell) -> the key of that quest's step on your route
function T.PrereqKey(spells, name, questKeyOf)
    for _, s in ipairs(spells or {}) do
        if s.spell == name then
            if s.quest then return questKeyOf and (questKeyOf(name)) or nil end
            if not s.note then return "train:class" end
            return nil
        end
    end
    return nil
end
-- What a spell at the trainer waits for, or nil when you can train it:
--   needs: the spell it needs first (class data, "Bear Form"); known: your spells;
--   category, level: as your last visit showed it; seenAt: your level then.
-- Red at the trainer although its level was within yours then: it needs
-- something Flow has no data for ("something first: it was red").
-- Pure: your class trainer, read at this level, doesn't list this spell at
-- all: then Flow's own class list is wrong about it here, and "Get X (class
-- trainer)" would send you back for nothing ("I hit the trainer in
-- Moonglade and they don't have Cure Poison", 0.35.219). services: what the
-- trainer listed ({ name } each); seenAt: your level at that visit.
function T.TrainerLacks(spell, services, seenAt, level)
    -- (0.35.1049) An empty list counts: a trainer window that listed nothing was read (Trainer.lua
    -- TR.Take keeps it with seenAt); a list never read is nil.
    if not (spell and type(services) == "table" and seenAt and level and seenAt >= level) then return false end
    for _, s in ipairs(services) do
        if s.name == spell then return false end
    end
    return true
end

-- Pure (0.35.766): is this spell one of your talents? nodes: ns.talents.Read() ({ name, rank }). -> "untaken" | "taken" | nil
function T.TalentState(name, nodes)
    for _, n in ipairs(nodes or {}) do
        if n.name == name then return (tonumber(n.rank) or 0) > 0 and "taken" or "untaken" end
    end
    return nil
end
-- (0.35.766) talent: "untaken" when the spell is a talent of yours you haven't taken (T.TalentState):
-- "Insect Swarm: after something first (it was red at the trainer)" said nothing. It's a Balance
-- talent; the trainer shows it red until you take it. (0.35.1032: the advisor asks T.Gated
-- first, so a talent's spell before its talent never reaches this; the words stay for a caller
-- that passes "untaken" on purpose.)
function T.WaitsFor(needs, known, category, level, seenAt, talent)
    if needs and not known[needs] then return needs end
    if needs then return nil end   -- (you have what it needs now)
    if category == "unavailable" and (level or 0) > 0 and seenAt and level <= seenAt then
        if talent == "untaken" then return "you take its talent (the trainer shows it red until then)" end
        return "something Flow can't tell: it was red at the trainer at your level (a talent or a quest)"
    end
    return nil
end

-- Pure (0.35.1032): does a talent you haven't taken stand between you and this spell?
-- "It says Insect Swarm after you take its talent. If I'm not ready to spec into it, it
-- shouldn't be sitting there warning me the whole time." A spell a talent teaches (the trainer
-- shows its ranks red until you take it) is nobody's errand until the talent is yours: no
-- advice, no line in the trainer step, nothing.
--   nodes: ns.talents.Read() (the game's talent sheet); known: your spells;
--   factTalent: a trainer showed it red for its talent (Facts.lua, yours or shared);
--   needs: the spell the trainer said it asks for first (Trainer.lua, s.needs).
-- -> "untaken" | "taken" | nil (not a talent's spell, as far as Flow can tell)
function T.TalentGate(name, nodes, known, factTalent, needs)
    local st = T.TalentState(name, nodes)
    if not st and needs and needs ~= name then st = T.TalentState(needs, nodes) end
    if st then return st end
    -- (The sheet can't be read, or doesn't name it: a talent teaches the spell itself, so
    -- once it's in your spellbook the talent is yours.)
    if factTalent then return (known and known[name]) and "taken" or "untaken" end
    return nil
end
-- Pure: does that keep the spell off every list? Not once you know it (a talent of the same
-- name as a spell you already have isn't what stands in its way).
function T.Gated(name, nodes, known, factTalent, needs)
    return not (known and known[name]) and T.TalentGate(name, nodes, known, factTalent, needs) == "untaken"
end
-- The spells kept quiet by the last check, for the diagnostics and Flow Talents' tooltips.
T.quiet = {}

local function factTalent(name)
    return ns.facts and ns.facts.TalentSpell and ns.facts.TalentSpell(classToken(), name) or false
end

-- Pure: the words Flow Talents' tooltip adds for a talent whose spell your class trainer
-- teaches more of (said there, where you choose to look, and nowhere else).
--   trainerHas: the trainer listed it, or a trainer showed it red for this talent. -> text or nil
function T.TalentTip(rank, trainerHas)
    if not trainerHas then return nil end
    if (rank or 0) > 0 then return "Your class trainer teaches its higher ranks: Flow tells you when one is yours to train." end
    return "Take it, and your class trainer teaches its higher ranks (red there until then). Flow mentions them only after you take it."
end
function T.TrainerHas(name)
    for _, s in ipairs(ns.db.trainer and ns.db.trainer.services or {}) do
        if s.name == name then return true end
    end
    return factTalent(name)
end

-- "--- trainer" in the diagnostics: what the trainer read said, and why each red line is or
-- isn't advised (a talent you haven't taken, one you have, or nothing Flow knows of).
function T.Lines()
    local tr = ns.db.trainer or {}
    local okT, nodes = pcall(function() return ns.talents and ns.talents.Read and (ns.talents.Read()) end)
    nodes = okT and type(nodes) == "table" and nodes or {}
    local known = ns.rotation and ns.rotation:KnownSpells() or {}
    local out = { string.format("Flow: class trainer %s read at level %s: %d line(s); talents read now: %d", tostring(tr.npc),
        tostring(tr.seenAt), #(tr.services or {}), #nodes) }
    for _, s in ipairs(tr.services or {}) do
        if s.category == "unavailable" then
            local fact = factTalent(s.name)
            local gate = T.TalentGate(s.name, nodes, known, fact, s.needs)
            out[#out + 1] = string.format("  red: %s%s (asks level %s%s): talent %s%s; %s", s.name,
                (s.sub and s.sub ~= "") and (" " .. s.sub) or "", tostring(s.level),
                s.needs and (", needs " .. s.needs) or "", tostring(gate or "none known"),
                fact and " (a fact)" or "", known[s.name] and "you know it" or "you don't know it")
        end
    end
    -- (Replaced.lua) What counts as yours though your spellbook doesn't have it, and why.
    local have, past = ns.replaced.Have()
    local also = {}
    for name in pairs(have) do
        if not known[name] then
            also[#also + 1] = string.format("%s (%s)", name, past[name] and past[name] .. " took its place" or "a quest you've done or the game's base spell")
        end
    end
    table.sort(also)
    out[#out + 1] = "  yours though not in your spellbook: " .. (#also > 0 and table.concat(also, ", ") or "none")
    out[#out + 1] = "  kept quiet (a talent you haven't taken): " .. (#T.quiet > 0 and table.concat(T.quiet, ", ") or "none")
    return out
end

local CATEGORY_WORDS = { available = true, unavailable = true, used = true }

ns:Register("advisor", "trainer", {
    -- (26.52.82) Shown as one row that opens to the spells, with where the trainer is and whether it's worth a trip.
    rows = function(list, hidden) return ns.trainTrip.Rows(list, hidden) end,
    check = function(rest)
        local out, listed = {}, {}
        local level = UnitLevel("player")
        -- What you have, one that took another's place counted (Replaced.lua): Dire Bear Form is Bear Form too.
        local known, past = ns.replaced.Have()
        local okT, talentNodes = pcall(function() return ns.talents and ns.talents.Read and (ns.talents.Read()) end)
        talentNodes = okT and talentNodes or nil
        local quiet = {}

        -- 1. The real list from your last class-trainer visit.
        for _, s in ipairs(ns.db.trainer.services or {}) do
            if rest then rest() end
            -- Data saved by older Flow versions on newer clients had the
            -- category in the rank field; repair it.
            if CATEGORY_WORDS[s.sub] then
                s.category, s.sub, s.modern = s.sub, "", true
            end
            local learnable = s.category == "available"
                or (s.category == "unavailable" and s.level > 0 and s.level <= level)
            -- Learned since that visit (e.g. from a class quest)? Only checkable
            -- for first ranks; higher ranks clear at your next trainer visit.
            -- Newer clients give no rank text: a known spell listed again is a new rank.
            local firstRank = not s.modern and (s.sub == "" or s.sub == "Rank 1")
            if known[s.name] and (firstRank or past[s.name]) then learnable = false end   -- (no more ranks of one that was replaced)
            if s.category == "used" then learnable = false end
            local info = classSpellInfo(s.name)
            -- (0.35.1032) A talent's spell before you take the talent: not a word (T.TalentGate).
            local gated = T.Gated(s.name, talentNodes, known, factTalent(s.name), s.needs)
            if gated then
                learnable, listed[s.name] = false, true
                quiet[#quiet + 1] = s.name
            end
            -- Waits for another spell first (Demoralizing Roar: Bear Form, from
            -- a class quest), or was red at the trainer for something other
            -- than your level: listed as waiting, not "go train" (0.35.142).
            local waitFor = not gated and T.WaitsFor(info and info.needs, known, s.category, s.level, ns.db.trainer.seenAt, T.TalentState(s.name, talentNodes)) or nil
            if learnable and waitFor and not known[s.name] then
                out[#out + 1] = {
                    importance = 40,
                    text = string.format("%s: after %s", s.name, waitFor),
                    improves = info and info.improves or { "Stronger rank" },
                    waitsFor = waitFor,
                }
                listed[s.name] = true
                learnable = false
            end
            if learnable and s.level <= level then
                out[#out + 1] = {
                    importance = 80,
                    text = string.format("Train %s%s at your class trainer", s.name,
                        s.sub ~= "" and (" (" .. s.sub .. ")") or ""),
                    improves = info and info.improves or { "Stronger rank" },
                    goalKey = "train:class", name = s.name,
                    cost = s.cost,  -- copper, from your last visit (route skips it until you can pay)
                }
                listed[s.name] = true
            end
        end

        -- 2. Guide data for spells you've never seen at a trainer yet.
        for _, s in ipairs(ns:Get("classSpells", classToken()) or {}) do
            if rest then rest() end
            local waitFor = s.needs and not known[s.needs] and s.needs or nil
            -- (By the spell's own level, not yours: a trainer read at 17 that
            -- had no Cure Poison (a level 14 spell in Flow's list) still has
            -- none when you turn 18. 0.35.279: it was advised again at
            -- every level until the next visit. 26.52.79: nor "after Cat Form" for one no trainer has.)
            local lacks = not s.quest and not s.note
                and (T.TrainerLacks(s.spell, ns.db.trainer.services, ns.db.trainer.seenAt, s.level)
                     -- (or any trainer, on any of your characters or a player who shared: Facts.lua)
                     or (ns.facts and ns.facts.NotTaught and ns.facts.NotTaught(classToken(), s.spell, s.level)))
            if s.level <= level and not known[s.spell] and not listed[s.spell]
                and T.Gated(s.spell, talentNodes, known, factTalent(s.spell)) then
                -- (0.35.1032) A talent's spell: quiet until the talent is yours.
                listed[s.spell] = true
                quiet[#quiet + 1] = s.spell
            elseif s.level <= level and not known[s.spell] and not listed[s.spell] and waitFor and not lacks then
                out[#out + 1] = {
                    importance = 40,
                    text = string.format("%s: after %s", s.spell, waitFor),
                    improves = s.improves,
                    waitsFor = waitFor,
                    -- Its link: where you get what it waits for (Maul waits for
                    -- Bear Form: the Bear Form quest's step).
                    goalKey = T.PrereqKey(ns:Get("classSpells", classToken()), waitFor,
                        ns.quests and ns.quests.ClassQuestKey),
                }
            elseif s.level <= level and not known[s.spell] and not listed[s.spell] and lacks then
                -- (Said once in the log, so the class list can be put right.)
                T.lacksLogged = T.lacksLogged or {}
                if not T.lacksLogged[s.spell] then
                    T.lacksLogged[s.spell] = true
                    ns:Log("trainer", string.format("Flow's class list has %s at level %d, but %s (read at level %s) doesn't list it: not advised",
                        s.spell, s.level, tostring(ns.db.trainer.npc), tostring(ns.db.trainer.seenAt)))
                end
            elseif s.level <= level and not known[s.spell] and not listed[s.spell] then
                -- A class quest teaches it: its link is the quest's step on your route
                -- ("Accept: Heeding the Call"), and the text says which quest.
                local questKey, questText
                if s.quest and ns.quests and ns.quests.ClassQuestKey then questKey, questText = ns.quests.ClassQuestKey(s.spell) end
                out[#out + 1] = {
                    importance = (ns.classQuests and ns.classQuests.IsForm(s.spell)) and ns.classQuests.FORM_IMPORTANCE or 75,
                    text = string.format("Get %s (level %d%s)", s.spell, s.level,
                        questText and (", class quest: " .. questText) or (s.note and (", " .. s.note) or ", class trainer")),
                    improves = s.improves,
                    name = s.spell,
                    goalKey = (not s.note and "train:class") or questKey,   -- (its link: the step on your route)
                }
            end
        end
        T.quiet = quiet
        return out
    end,
})

-------------------------------------------------------------------------------
-- Action bars: rotation spells you know but can't press.
-------------------------------------------------------------------------------

local function spellsOnBars()
    local on = {}
    for slot = 1, 120 do
        if HasAction(slot) then
            local kind, id = GetActionInfo(slot)
            if kind == "spell" and id then
                local name = ns.api.SpellInfo(id)
                if name then on[name] = true end
            end
        end
    end
    -- The stance bar counts too (auras live there).
    for _, s in ipairs(ns.api.StanceSpells()) do on[s.name] = true end
    return on
end

ns:Register("advisor", "bars", {
    check = function()
        local def = ns.rotation:Definition()
        if not def then return end
        local known, on, seen, out = ns.rotation:KnownSpells(), spellsOnBars(), {}, {}
        local function consider(spell, why)
            -- (Not one you said no to, or one a key casts directly: NewSpell.lua.)
            local covered = ns.newSpell and ns.newSpell.Covered(spell)
            if known[spell] and not on[spell] and not seen[spell] and not covered then
                seen[spell] = true
                out[#out + 1] = { importance = 70,
                    text = "Put " .. spell .. " on your action bars: Flow will suggest it",
                    improves = why, spell = spell }   -- (its link: the place-or-bind card)
            end
        end
        for _, rule in ipairs(def.priority or {}) do consider(rule.spell, { "Rotation" }) end
        for _, list in pairs(def.priorities or {}) do
            for _, rule in ipairs(list) do consider(rule.spell, { "Rotation" }) end
        end
        for _, spell in ipairs(def.heals or {}) do consider(spell, { "Survival" }) end
        return out
    end,
})

-------------------------------------------------------------------------------
-- Gear: upgrades sitting in your bags.
-------------------------------------------------------------------------------

-- (26.52.76) Not what you chose to sell, nor what Flow asks you about first (SellNotWear.lua has its own row for those).
local function bagLinks()
    local out, SN = {}, ns.sellNotWear
    ns.disposition:EachBagItem(function(bag, slot, link)
        if not SN.NotToWear(bag, slot, link) then out[#out + 1] = { link = link, bag = bag, slot = slot } end
    end)
    return out
end

ns:Register("advisor", "gear", {
    check = function(rest)
        local out = {}
        local level = UnitLevel("player")
        local role = ns:LevelingRole()
        -- Only advise about items you actually have. (An empty slot with
        -- nothing to put in it isn't actionable; an item in your bags for an
        -- empty slot shows up below as an upgrade.)
        local XA = ns.actions
        for _, b in ipairs(bagLinks()) do
            if rest then rest() end
            local link = b.link
            local c = ns.gear:Compare(link)
            -- (0.35.721) Not what Flow just had you take off for an upgrade (a swap loop, Actions.lua).
            local id = tonumber(link:match("item:(%d+)"))
            local looped = XA and XA.IsLoop and XA.IsLoop(id, c and c.item)
            if c and c.canUse and not looped and c.item.minLevel <= level and c.diffs[role] >= ns.UPGRADE_STEP
                and ns.gear:BeatsWorn(c, role) then   -- (26.52.121: and than what you have on)
                local SN = ns.sellNotWear
                local choose = ns.disposition:IsBound(b.bag, b.slot) == false and function() SN.OpenMenu(id, link:match("%[(.-)%]")) end or nil
                out[#out + 1] = { importance = 90,
                    text = string.format("Equip %s from your bags (+%d %s score)", link,
                        c.diffs[role] + 0.5, ns.ROLE_LABEL[role]),
                    menu = choose, tips = choose and { SN.MENU_HINT } or nil,   -- (not bound yet: you may rather sell it)
                    improves = { ns.ROLE_LABEL[role] } }
            end
        end
        return out
    end,
})

-------------------------------------------------------------------------------
-- Talents.
-------------------------------------------------------------------------------

ns:Register("advisor", "talents", {
    check = function()
        -- (Flow Talents reads the count from whichever talent system the client has.)
        local points = (ns.talents and ns.talents.Unspent and ns.talents.Unspent())
            or (UnitCharacterPoints and UnitCharacterPoints("player")) or 0
        if points and points > 0 then
            return { { importance = 85,
                text = string.format("Spend %d talent point(s): Flow Talents says which", points),
                improves = { "DPS", "Survival" },
                open = function() if ns.talents then ns.talents:Show() else ns.commands.spec("") end end,
                openLabel = "Flow Talents (/flow talents)" } }
        end
    end,
})

-------------------------------------------------------------------------------
-- Professions: keep them "on par" with your level (about 5 skill per level),
-- and raise the cap at the trainer when you hit it.
-------------------------------------------------------------------------------

-- English client header names. Riding isn't a profession to level.
local SECTIONS = { ["Professions"] = true, ["Secondary Skills"] = true }
local NOT_PROFESSIONS = { ["Riding"] = true }

-- Returns list, and whether a profession section was collapsed (unreadable).
local function professionSkills()
    local out, collapsed = {}, false
    -- Newer clients (Forever): the profession API.
    if GetProfessions and GetProfessionInfo then
        for _, p in ipairs(ns.api.Professions()) do
            if not p.other and not NOT_PROFESSIONS[p.name] then out[#out + 1] = p end
        end
        return out, false
    end
    if not GetNumSkillLines then return out, true end
    local section
    for i = 1, GetNumSkillLines() do
        local name, isHeader, isExpanded, rank, _, _, maxRank = GetSkillLineInfo(i)
        if isHeader then
            section = name
            if SECTIONS[name] and not isExpanded then collapsed = true end
        elseif SECTIONS[section] and not NOT_PROFESSIONS[name] then
            out[#out + 1] = { name = name, rank = rank or 0, max = maxRank or 0,
                              primary = section == "Professions" }
        end
    end
    return out, collapsed
end

ns:Register("advisor", "professions", {
    check = function()
        local out = {}
        local level = UnitLevel("player")
        -- Where the levelling guide has a profession at your level (26.51.37: Compat.lua's, not a copy).
        local target = ns.api.ProfessionTarget(level)
        local primaries = 0
        local skills, collapsed = professionSkills()
        for _, p in ipairs(skills) do
            if p.primary then primaries = primaries + 1 end
            local tier = ns.skillPlan and ns.skillPlan.Tier and ns.skillPlan.Tier(p.name, p.rank, p.max, level, ns.skillPlan.TierSeen(p.name, p.max))
            if tier and tier.ready then
                out[#out + 1] = { importance = p.rank >= p.max and 60 or 45,
                    -- (Capped: every skill-up since is lost. Red. Close to it: yellow.)
                    urgency = ns.advisor.CapUrgency(p.rank, p.max),
                    text = (function()
                        local SP = ns.skillPlan
                        local book, sellers
                        if tier.how == "book" and SP.TierBook then
                            local ok, n, who = pcall(SP.TierBook, tier)
                            if ok then book, sellers = n, who end
                        end
                        return SP.TierAdvice(p.name, p.rank, p.max, tier, book, sellers)
                    end)(),
                    improves = { "Professions" }, goalKey = "train:" .. p.name }
            elseif not p.unsure and p.rank + 15 < (ns.skillPlan and ns.skillPlan.Pace(p.name, level) or target) then
                out[#out + 1] = { importance = 30,
                    text = string.format("%s is %d; aim for about %d at level %d", p.name, p.rank, ns.skillPlan and ns.skillPlan.Pace(p.name, level) or target, level),
                    improves = { "Professions" }, goalKey = "skill:" .. p.name }
            end
        end
        -- Planned professions (class data) you haven't learned yet.
        local _ = ns:ClassData()
        for _, p in ipairs(ns:ProfessionPlan()) do
            if not collapsed and not ns.api.Skill(p.name) then
                local who = ns.places and ns.places:NearestFirst(ns.places:TrainersFor(p.name)) or {}
                out[#out + 1] = { importance = p.optional and 25 or 50,
                    text = string.format("Learn %s%s%s", p.name,
                        who[1] and (" from " .. who[1]) or "",   -- (26.53.42: the nearest, not all nine)
                        p.optional and " (optional)" or ""),
                    improves = { "Professions" }, goalKey = "train:" .. p.name }
                primaries = primaries + 1  -- don't also say "no professions yet"
            end
        end
        if primaries == 0 and level >= 5 and not collapsed then
            out[#out + 1] = { importance = 40,
                text = "No professions yet: see the professions page in your leveling guide",
                improves = { "Gold", "Gear" } }
        end
        return out
    end,
})

-------------------------------------------------------------------------------
-- Rotation habits learned from your best fights.
-------------------------------------------------------------------------------

ns:Register("advisor", "fightInsights", {
    check = function()
        local out = {}
        for key in ns:Each("fightType") do
            for _, text in ipairs((ns.profiler:Insights(key))) do
                out[#out + 1] = { importance = 35, text = text, improves = { "Rotation" } }
            end
        end
        return out
    end,
})

-------------------------------------------------------------------------------
-- Missed quests (see Modules/Quests/QuestData.lua). Needs Questie + QuestieDB.
-- Only the "install Questie" hint: the quests themselves are route steps.
-------------------------------------------------------------------------------

ns:Register("advisor", "missedQuests", {
    check = function()
        if not ns.quests:Source() then
            return { { importance = 25,
                text = "Install Questie + QuestieDB so Flow can spot quests you skipped",
                improves = { "XP", "Quests" } } }
        end
        -- Quests to accept are on the route, the Flow Tracker and the map list;
        -- "Ways to improve" sticks to your character: spells, training, gear,
        -- talents, professions. (/flow missed still lists skipped quests.)
        return {}
    end,
})
