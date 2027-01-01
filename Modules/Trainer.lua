-- Training nudges. The rotation helper ignores spells you haven't learned and
-- picks each one up as soon as you learn it. This module tells you when
-- there's something new to learn.

local _, ns = ...
local TR = {}
ns.trainer = TR

-- Is this your class trainer? Not a profession trainer, and not a riding (or
-- other) trainer: one of your class's trainers by name, or what it teaches
-- includes your class's spells. (Kar Stormsinger, the tauren riding trainer,
-- was taken for a druid's class trainer: every trainer that wasn't a
-- profession trainer counted, and his riding lessons replaced the spell list.)
--   services: names it teaches; classSet: { [spell] = true }; classTrainers: names
function TR.IsClassTrainer(name, services, classSet, classTrainers, isTrade)
    if isTrade then return false end
    for _, n in ipairs(classTrainers or {}) do if n == name then return true end end
    for _, s in ipairs(services or {}) do if classSet[s] then return true end end
    return false
end

local function classTrainerCheck(name, services, isTrade)
    local _, class = UnitClass("player")
    return TR.IsClassTrainer(name, services, ns:ClassSpellSet(class),
        ns.places and ns.places:TrainersFor("class:" .. class) or {}, isTrade)
end

local CATEGORIES = { available = true, unavailable = true, used = true, header = true }

-- Classic clients return (name, rankText, category); newer ones, Forever
-- included, return (name, category, icon). Returns name, category, rankText, modern.
local function serviceInfo(i)
    local name, a, b = GetTrainerServiceInfo(i)
    if CATEGORIES[a] then return name, a, nil, true end
    return name, b, a, false
end

-- (26.52.65) What the open trainer lists: { { name, sub, category, level, cost } }, or nil with no such window.
-- Mounts.lua reads the riding lesson's price from it.
function TR.Services()
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return nil end
    local Safe, out = ns.api.Safe, {}
    for i = 1, tonumber(Safe(GetNumTrainerServices())) or 0 do
        local name, category, sub = serviceInfo(i)
        out[i] = { name = Safe(name), sub = Safe(sub) or "", category = Safe(category),
                   level = GetTrainerServiceLevelReq and tonumber(Safe(GetTrainerServiceLevelReq(i))) or 0,
                   cost = GetTrainerServiceCost and tonumber(Safe(GetTrainerServiceCost(i))) or 0 }
    end
    return out
end

local function listAvailable()
    if not GetNumTrainerServices then return end
    local money = GetMoney()
    local any = false
    for i = 1, GetNumTrainerServices() do
        local name, category, sub = serviceInfo(i)
        if category == "available" then
            local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
            local afford = cost <= money
            if not any then ns:Print("you can learn here:") end
            any = true
            print(string.format("  %s%s%s - %s%s|r",
                afford and "|cff66ff66" or "|cffff6666", name,
                (sub and sub ~= "") and (" (" .. sub .. ")") or "",
                ns.Money(cost),
                afford and "" or " (can't afford)"))
        end
    end
    if not any then ns:Print("nothing new to learn here right now.") end
end

-- (0.35.1032) The spell a red line asks for first, as the trainer names it (the classic
-- calls GetTrainerServiceNumAbilityReq / GetTrainerServiceAbilityReq: Insect Swarm's second
-- rank asks for its first, which only the talent gives). nil when this client has no such
-- call or names nothing missing.
local function abilityNeed(i)
    if not (GetTrainerServiceNumAbilityReq and GetTrainerServiceAbilityReq) then return nil end
    local okN, n = pcall(GetTrainerServiceNumAbilityReq, i)
    if not (okN and type(n) == "number") then return nil end
    for j = 1, n do
        local ok, name, has = pcall(GetTrainerServiceAbilityReq, i, j)
        if ok and type(name) == "string" and name ~= "" and not has then
            return (name:gsub("%s*%(.-%)$", ""))   -- ("Insect Swarm (Rank 1)": the spell's name)
        end
    end
    return nil
end

-- Pure (0.35.1032): the red lines a talent you haven't taken stands behind, read at the
-- trainer: red at your level, a spell you don't know, and either the spell itself or what
-- the trainer says it needs first is one of your talents. Those are kept as game facts
-- (Facts.lua NoteTalentSpell) so every character, and every Flow player who shares, knows
-- to say nothing of them until the talent is taken, even where the talent sheet can't be read.
--   services: the read lines ({ name, category, level, needs }); nodes: ns.talents.Read();
--   level: yours now; known: your spells. -> { names }
function TR.TalentGated(services, nodes, level, known)
    local isTalent, out = {}, {}
    for _, n in ipairs(nodes or {}) do if n.name then isTalent[n.name] = true end end
    for _, s in ipairs(services or {}) do
        if s.category == "unavailable" and (s.level or 0) <= (level or 0) and not (known and known[s.name])
            and (isTalent[s.name] or (s.needs and isTalent[s.needs])) then
            out[#out + 1] = s.name
        end
    end
    return out
end

-- (0.35.1049) Pure: is a trainer whose window lists nothing your class trainer? Nothing listed
-- leaves no spell to tell it by, so by its title ("Druid Trainer", Places' TrainerProfession:
-- "class:DRUID") or its name among your class's trainers. Not a profession trainer, and not a
-- window that hides what you can learn now (then "nothing" isn't the trainer's answer).
function TR.EmptyIsClass(name, titleKey, class, classTrainers, isTrade, availHidden)
    if isTrade or availHidden or not class then return false end
    if titleKey == "class:" .. class then return true end
    for _, n in ipairs(classTrainers or {}) do if n == name then return true end end
    return false
end

-- (0.35.1049) Keep what your class trainer listed, an empty list too: "nothing here for you" is
-- its answer, so the route and the advice stop sending you to it for spells it doesn't teach
-- (Builtins' T.TrainerLacks, Facts' lacks) until your next level.
-- -> the line said in the log
function TR.Take(npc, list, level, class, known)
    ns.db.trainer.npc = npc
    ns.db.trainer.services = list
    ns.db.trainer.seenAt = level
    -- What this trainer really teaches (and doesn't), kept for good: Facts.lua.
    local n = 0
    if ns.facts and ns.facts.TrainerRead then
        local ok, facts = pcall(ns.facts.TrainerRead, class, list, level, known)
        if ok and type(facts) == "number" then n = facts end
    end
    local line = string.format("opened class trainer %s at level %s: %d lesson(s) listed%s", tostring(npc), tostring(level), #list,
        n > 0 and string.format("; %d game fact(s) kept", n) or "")
    ns:Log("trainer", line)
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a class trainer's list read") end
    return line
end

-- Remember what the trainer offers, so the advisor can say "you can train X
-- now" later, using the real list for this game version.
--   settled: the read a moment after the window opened; an empty list is taken only from it
--   (a TRAINER_UPDATE can come while the list is still filling).
local function record(settled)
    if not GetNumTrainerServices then return end
    local list, names = {}, {}
    for i = 1, GetNumTrainerServices() do
        local name, category, sub, modern = serviceInfo(i)
        if name and category ~= "header" then
            names[#names + 1] = name
            list[#list + 1] = {
                name = name, sub = sub or "", category = category, modern = modern,
                level = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i) or 0,
                cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0,
                needs = category == "unavailable" and abilityNeed(i) or nil,
            }
        end
    end
    -- Class trainers only (where "go train" errands send you).
    local npc = ns.api.Safe(UnitName("npc"))
    local isTrade = IsTradeskillTrainer and ns.api.Safe(IsTradeskillTrainer()) or ns.recipeSources.Open() ~= nil
    local _, class = UnitClass("player")
    if #list == 0 then
        if not settled then return end
        local availHidden
        if GetTrainerServiceTypeFilter then
            local ok, shown = pcall(GetTrainerServiceTypeFilter, "available")
            availHidden = ok and shown == false
        end
        local okT, title = pcall(function() return ns.places and ns.places.TrainerProfession and ns.places.TrainerProfession() end)
        if not TR.EmptyIsClass(npc, okT and title or nil, class, ns.places and ns.places:TrainersFor("class:" .. tostring(class)) or {},
            isTrade, availHidden) then return end
    elseif not classTrainerCheck(npc, names, isTrade) then
        return
    end
    TR.Take(npc, list, UnitLevel("player"), class, ns.rotation and ns.rotation:KnownSpells() or nil)
    -- (0.35.1032) Red for a talent you haven't taken: kept as a fact, and said once in the log.
    if ns.facts and ns.facts.NoteTalentSpell then
        local okT, nodes = pcall(function() return ns.talents and ns.talents.Read and (ns.talents.Read()) end)
        local known = ns.rotation and ns.rotation:KnownSpells() or {}
        for _, name in ipairs(TR.TalentGated(list, okT and nodes or nil, UnitLevel("player"), known)) do
            if ns.facts.NoteTalentSpell(ns.db.facts and ns.db.facts.talentSpells, class, name) then
                ns:Log("facts", string.format("%s: %s is red at the trainer until you take its talent: not advised until then", class, name))
            end
        end
    end
end

-- A riding (or other) trainer saved as your class trainer before 0.35.90:
-- forgotten, so the errands use your class's trainers again.
ns:On("PLAYER_LOGIN", function()
    local t = ns.db.trainer
    if not (t and t.npc) then return end
    local names = {}
    for _, s in ipairs(t.services or {}) do names[#names + 1] = s.name end
    if not classTrainerCheck(t.npc, names, false) then
        ns:Log("trainer", "forgot " .. tostring(t.npc) .. " as your class trainer (not a trainer for your class)")
        t.npc, t.services = nil, nil
    end
end)

ns:OnLoad(function(saved) saved.trainer = saved.trainer or {} end)
-- What your class trainer offers is your character's. The old shared copy
-- goes to the class it lists spells of.
ns:PerCharacter("trainer", { adopt = function(old, ctx)
    local mine = ns:ClassSpellSet(ctx.class)
    for _, s in ipairs(old.services or {}) do
        if mine[s.name] then return old end
    end
    return nil
end })

-------------------------------------------------------------------------------
-- What a profession trainer asks for the next tier (Journeyman, Expert,
-- Artisan). Flow's own numbers are classic's (skill 50 and level 10 for
-- Journeyman); WoW: Forever's differ, and the only place that says what they
-- are is the trainer's own list. So each time you open a profession trainer
-- the next tier's line is read: the level and skill it asks for, its price,
-- and whether you can learn it now. The route goes by that from then on
-- (SkillPlan SP.Tier): no more trips to a trainer who'll only say "not yet".
-------------------------------------------------------------------------------

-- Pure: the tier's line among a trainer's services ({ name, sub, category }).
function TR.TierService(services, tierName)
    if not tierName then return nil end
    for _, s in ipairs(services or {}) do
        if s.category ~= "used" and s.category ~= "header"
            and ((s.name or ""):find(tierName, 1, true) or (s.sub or ""):find(tierName, 1, true)) then
            return s
        end
    end
end

-- Pure: "level 50 and Skinning 125" from what a tier asks for.
function TR.TierAsks(prof, level, skill)
    local bits = {}
    if (level or 0) > 0 then bits[#bits + 1] = "level " .. level end
    if (skill or 0) > 0 then bits[#bits + 1] = prof .. " " .. skill end
    return #bits > 0 and table.concat(bits, " and ") or nil
end

-- Does the window's filter hide some of the list?
function TR.Hides()
    for _, kind in ipairs(GetTrainerServiceTypeFilter and { "available", "unavailable" } or {}) do
        local ok, shown = pcall(GetTrainerServiceTypeFilter, kind)
        if not ok or not ns.rotation.Yes(shown, true) then return true end
    end
    return false
end
function TR.ReadTier()
    if not GetNumTrainerServices then return end
    -- (26.53.204: one whose title says nothing is a profession's by its lessons, or because Flow knows it: RS.Judge.)
    local prof = ns.places.TrainerProfession() or ns.recipeSources.Open()
    if not prof then return end
    local rank, max = ns.api.Skill(prof)
    local SP = ns.skillPlan
    local tierName = SP and SP.TierName and SP.TierName(max)
    if not (rank and tierName) then return end
    local list = {}
    for i = 1, GetNumTrainerServices() do
        local name, category, sub = serviceInfo(i)
        local skill = 0
        if GetTrainerServiceSkillReq then
            -- (26.51.45) Either shape the call answers in: (the skill's name, the rank) or the rank alone, read by
            -- the one reader of a service (RecipeSources.lua RS.Service). This took only the second answer, so
            -- a trainer that gave the rank alone read as asking for nothing.
            local ok, a, b = pcall(GetTrainerServiceSkillReq, i)
            local RS = ns.recipeSources
            if ok and RS and RS.Service then
                skill = RS.Service(nil, nil, nil, ns.api.Safe(a), ns.api.Safe(b)).skill or 0
            end
        end
        list[#list + 1] = { name = name, sub = sub, category = category, skill = skill,
                            level = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i) or 0,
                            cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0 }
    end
    local s = TR.TierService(list, tierName)
    -- (26.53.42) No line for it though you're ready for it: this trainer doesn't teach it, so the route names another.
    -- Only a whole list says so: read, with nothing hidden by the window's filter.
    local npc = ns.api.Safe(UnitName("npc"))
    if s or (#list > 0 and not TR.Hides() and (SP.Tier(prof, rank, max, UnitLevel("player")) or {}).ready) then
        SP.NoteTeaches(npc, prof, max, not s)
    end
    if not s then return end
    ns.db.prof.tierSeen = ns.db.prof.tierSeen or {}
    local was = ns.db.prof.tierSeen[prof]
    ns.db.prof.tierSeen[prof] = { cap = max, name = s.name, category = s.category, level = s.level or 0, skill = s.skill or 0,
                                  cost = s.cost or 0, atLevel = UnitLevel("player"), atRank = rank }
    if was and was.cap == max and was.category == s.category and was.level == (s.level or 0) and was.skill == (s.skill or 0) then return end
    local asks = TR.TierAsks(prof, s.level, s.skill)
    ns:Log("trainer", string.format("%s %s: %s at the trainer; asks for %s; costs %s", tierName, prof, tostring(s.category),
        asks or "nothing Flow can read", tostring(s.cost)))
    if s.category == "unavailable" then
        ns:Print(string.format("%s %s isn't yours to learn yet%s. Flow takes it off your route until it is.", tierName, prof,
            asks and (": the trainer asks for " .. asks) or ""))
    end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a profession trainer read") end
end

ns:On("TRAINER_SHOW", function()
    -- Trainer list fills in a moment after the window opens.
    -- (26.53.204: each guarded, so an error in one is on Flow's problems list and the rest is still read.)
    local run = ns.recipeSources.Run
    ns.perf.Later(0.2, function() run(listAvailable); run(record, true); run(TR.ReadTier) end)
end)

ns:On("TRAINER_UPDATE", function() ns.recipeSources.Run(record, false); ns.recipeSources.Run(TR.ReadTier) end)

ns:On("PLAYER_LEVEL_UP", function(level)
    -- (26.52.82) Not "visit your trainer" after every level: how many there are, when Flow has read the trainer's list.
    local n = ns.trainTrip.NewAt(level, ns.db.trainer.services)
    if n > 0 then
        ns:Print(string.format("level %d! %d new spell%s or rank%s at your class trainer. Flow Improvements says when it's worth the trip.", level, n, n == 1 and "" or "s", n == 1 and "" or "s"))
    elseif not ns.db.trainer.seenAt then
        ns:Print(string.format("level %d! Your class trainer may have new spells or ranks for you.", level))
    end
end)
