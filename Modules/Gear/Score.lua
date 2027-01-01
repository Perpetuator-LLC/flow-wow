-- Gear scores. Every item tooltip gets a score per role:
--   red = DPS, green = Heal, blue = Tank (violet = Balance or Elemental, when it's yours: Roles.lua)
-- plus the difference from what you're wearing in that slot, and a verdict:
-- equip it, keep it for another role, or sell it.

local _, ns = ...
local G = ns.gear
local R = ns.roles

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    -- One-handers compare against the main hand only (paladins can't dual wield).
    -- PLACEHOLDER: dual-wield classes will need { 16, 17 }.
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
    INVTYPE_RELIC = { 18 },
}

local function itemStats(link)
    if C_Item and C_Item.GetItemStats then return C_Item.GetItemStats(link) or {} end
    if GetItemStats then return GetItemStats(link) or {} end
    return {}
end

local function itemInfo(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, _, minLevel, _, _, _, equipLoc, _, sellPrice, classID, subclassID, _, _, setID = get(link)
    return equipLoc, classID, subclassID, minLevel, setID, sellPrice
end

-- Builds the item description analyzers and scoring use.
function G:Describe(link)
    local equipLoc, classID, subclassID, minLevel, setID, sellPrice = itemInfo(link)
    if not equipLoc or not SLOTS[equipLoc] then return nil end
    return {
        link = link, stats = itemStats(link), equipLoc = equipLoc,
        classID = classID, subclassID = subclassID, minLevel = minLevel or 0,
        setID = setID, sellPrice = sellPrice or 0, slots = SLOTS[equipLoc],
    }
end

-- What an item is and what it's worth to each spec, held against nothing (26.53.182: a set's plan holds it against the
-- set itself, and the gains over what you wear were four fifths of its work, thrown away). Returns nil if it isn't gear
-- (or isn't loaded yet), else { item, canUse, scores = {role = n}, notes }
function G:Weigh(link)
    local item = link and self:Describe(link)
    if not item then return nil end
    local ok, why, needs = self:CanUse(item)
    if why == "profession" then return { item = item, canUse = false, needsProf = needs } end
    if not ok and why ~= "train" then return { item = item, canUse = false } end
    local scores, notes = self:Score(item)
    if not ok then
        -- Your class can use it once you train the weapon skill: scored, so
        -- the route can send you to a weapon master if it'd be an upgrade.
        return { item = item, canUse = false, needsTraining = true, skill = G.SKILL_NAME[item.subclassID],
                 subclassID = item.subclassID, scores = scores, notes = notes }
    end
    return { item = item, canUse = true, scores = scores, notes = notes }
end

-- Full comparison of an item against what you wear: as G:Weigh, with diffs = {role = n}.
-- rest: called between two specs, by who judges many over frames (Nav/ZoneRewards.lua: P.Spread's breathe).
function G:Compare(link, rest)
    local g = self:Weigh(link)
    if not (g and g.scores) then return g end
    g.diffs = {}
    for _, role in ipairs(R.Now()) do
        if rest then rest() end
        g.diffs[role] = self:RoleDiff(g.item, role, g.scores)
    end
    return g
end

-- "Simply better": at least as good in every stat (armor included) and
-- better in at least one. Then it's an upgrade for every role, whatever the
-- weights say (e.g. a belt with only more armor).
function G:Dominates(item, otherLink)
    if not otherLink then
        -- Empty slot: anything with stats beats nothing.
        return next(item.stats) ~= nil
    end
    if not otherLink:find("item:") then return false end
    local other = self:Describe(otherLink)
    if not other then return false end
    -- Only like with like (a belt vs a belt). A shield vs a two-hander isn't
    -- comparable this way: plain weapons may report no stats at all, which
    -- made any shield look "better in every stat".
    local same = item.equipLoc == other.equipLoc
        or (item.equipLoc == "INVTYPE_CHEST" and other.equipLoc == "INVTYPE_ROBE")
        or (item.equipLoc == "INVTYPE_ROBE" and other.equipLoc == "INVTYPE_CHEST")
    if not same then return false end
    local better = false
    local keys = {}
    for k in pairs(item.stats) do keys[k] = true end
    for k in pairs(other.stats) do keys[k] = true end
    for k in pairs(keys) do
        if not k:find("^EMPTY_SOCKET_") then
            local a, b = item.stats[k] or 0, other.stats[k] or 0
            if a < b then return false end
            if a > b then better = true end
        end
    end
    return better
end

-- Score difference for one role, against what this item would replace.
-- Returns diff, and what it was compared with.
local OFFHAND = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }

-- One-hander + shield vs a two-hander. While you wear a two-hander, a
-- one-hander alone looks weak against it (and a shield alone even more): it
-- only replaces it together with an off-hand. So it's valued as a pair with
-- the best partner in your bags for that role (a shield / off-hand for a
-- one-hander, a one-hander for a shield). Returns score, link of the partner.
local MAIN_1H = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }
G.MAIN_1H, G.OFF = MAIN_1H, OFF

local partnerCache, partnerAt = {}, 0
function G.ForgetPartners() partnerAt = -10 end   -- (26.52.76: a choice changed what may be worn)
function G:BestPartner(item, role, bagItems)
    -- Bag scan cached for 2 s (bag icons ask once per item and role).
    local group = MAIN_1H[item.equipLoc] and "off" or "main"
    if not bagItems then
        if GetTime() - partnerAt > 2 then wipe(partnerCache); partnerAt = GetTime() end
        local c = partnerCache[role .. group]
        if c then return c[1], c[2] end
    end
    local want = MAIN_1H[item.equipLoc] and OFF or (OFF[item.equipLoc] and MAIN_1H) or nil
    if not want then return nil end
    local best, bestLink
    local SN = ns.sellNotWear
    local function consider(link, bag, slot)
        local other = self:Describe(link)
        if other and want[other.equipLoc] and self:CanUse(other) and (other.minLevel or 0) <= UnitLevel("player")
            and not (bag and SN and SN.NotToWear(bag, slot, link)) then
            local s = (self:Score(other))[role]
            if not best or s > best then best, bestLink = s, link end
        end
    end
    if bagItems then
        for _, link in ipairs(bagItems) do consider(link) end
    elseif ns.disposition and ns.disposition.EachBagItem then
        -- (26.52.76) Not one you're selling, nor one Flow asks you about first: you won't be wearing it.
        ns.disposition:EachBagItem(function(bag, slot, link) consider(link, bag, slot) end)
    end
    if not bagItems then partnerCache[role .. group] = { best, bestLink } end
    return best, bestLink
end

local function wearingTwoHander(self, role, linkOf)
    local mh = linkOf(16)
    local mhItem = mh and self:Describe(mh)
    return mhItem and mhItem.equipLoc == "INVTYPE_2HWEAPON"
end

-- The item's number in a link; nil for no link, whether that's nil or nothing at all (G.WornLink says more).
function G.IdOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) or nil end

-- (26.52.126) Is this one of the pair in the role's own saved set? Seal of Sylvanas, a ring of the Bear set, lay in the
-- bags while the cat gear was on and was held against that set's other ring: "+5, an upgrade for Bear". It's in the set
-- already. -> true when the set has it and you have no second one.
function G:InOwnPair(item, role)
    local S = self.sets
    if not (item and item.link and item.slots and #item.slots > 1 and S and S:Has(role)) then return false end
    local id = G.IdOf(item.link)
    if not id then return false end
    for _, slot in ipairs(item.slots) do
        if G.IdOf(S:Link(role, slot)) == id then return ns.api.Count(id) <= 1 end
    end
    return false
end
-- linkOf(slot) (26.52.121): what it's held against, slot by slot (nil: the role's set, else what you wear).
function G:RoleDiff(item, role, scores, linkOf)
    if not linkOf and self:InOwnPair(item, role) then return 0, item.link end
    linkOf = linkOf or function(slot) return self:CompareLink(role, slot) end
    local base, what = self:EquippedScore(item, role, linkOf)
    local d = ns:ClassData()
    local rules = d and d.roleRules and d.roleRules[role]
    -- Against a two-hander, a one-hander or shield counts as a pair (see
    -- BestPartner); a role that doesn't use off-hands keeps the one-hander alone.
    local pairBonus, cmp = 0, what
    if (MAIN_1H[item.equipLoc] or OFF[item.equipLoc]) and not (rules and rules.noOffhand) and wearingTwoHander(self, role, linkOf) then
        local ps, plink = self:BestPartner(item, role)
        if ps then
            pairBonus = ps
            what = (what or "?") .. " (as a pair with " .. plink .. ")"
        end
    end
    local diff = scores[role] + pairBonus - base
    -- Class data can say a role doesn't use an off-hand (Retribution uses
    -- two-handers): then shields/off-hands are never upgrades for it.
    if rules and rules.noOffhand and OFFHAND[item.equipLoc] then
        return math.min(diff, 0), what
    end
    if diff < ns.UPGRADE_STEP and pairBonus == 0 and (cmp == nil or not cmp:find(" %+ ")) and self:Dominates(item, cmp) then
        diff = ns.UPGRADE_STEP  -- counts as an upgrade
    end
    return diff, what
end

-- Every role there is: for what's looked up by role. A score or a gain goes by ns.roles.Now(), which leaves out a fourth
-- role that isn't yours: its score and gain are then nil.
G.ROLES = R.LIST

-- Weapon skills: item subclass -> the game's weapon-skill spell (you know it
-- once trained) and its name. Your class allowing a weapon type isn't enough:
-- paladins start with maces and learn swords, axes and polearms from a
-- weapon master ("You do not have the required proficiency" otherwise).
local SKILL_SPELL = { [0] = 196, [1] = 197, [2] = 264, [3] = 266, [4] = 198, [5] = 199, [6] = 200,
    [7] = 201, [8] = 202, [10] = 227, [13] = 15590, [15] = 1180, [16] = 2567, [18] = 5011, [19] = 5009 }
G.SKILL_SPELL = SKILL_SPELL
G.SKILL_NAME = { [0] = "Axes", [1] = "Two-Handed Axes", [2] = "Bows", [3] = "Guns", [4] = "Maces",
    [5] = "Two-Handed Maces", [6] = "Polearms", [7] = "Swords", [8] = "Two-Handed Swords", [10] = "Staves",
    [13] = "Fist Weapons", [15] = "Daggers", [16] = "Thrown", [18] = "Crossbows", [19] = "Wands" }

local function knows(id)
    if IsPlayerSpell then return IsPlayerSpell(id) end
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
end

-- Can this client tell which weapon skills you have? Only trusted when it
-- says you know at least one, and knows the weapon in your hand (a client
-- that answered "no" to everything would make every weapon look unusable).
local reliable
function G:WeaponSkillsKnown()
    if reliable ~= nil then return reliable end
    reliable = false
    if not (IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown)) then return reliable end
    local any = false
    for _, id in pairs(SKILL_SPELL) do if knows(id) then any = true break end end
    if not any then return reliable end
    local mh = GetInventoryItemID and GetInventoryItemID("player", 16)
    if mh then
        local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        local _, _, _, _, _, cls, sub = get(mh)
        if cls == 2 and SKILL_SPELL[sub] and not knows(SKILL_SPELL[sub]) then return reliable end
    end
    reliable = true
    return reliable
end
ns:On("SPELLS_CHANGED", function() reliable = nil end)
ns:On("PLAYER_EQUIPMENT_CHANGED", function() reliable = nil end)

-- What each class can wear and wield (classic rules), for a class Flow has no
-- class data for yet. Without it every item counted as usable, so a new
-- Druid was told to equip mail, shields and swords, and the game refused.
-- Armor (4): 0 misc, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield,
--   7 libram, 8 idol, 9 totem. Weapons (2): see G.SKILL_NAME; 20 fishing pole.
local function set(...) local t = {} for _, k in ipairs({ ... }) do t[k] = true end return t end
G.CLASS_PROFICIENCY = {
    WARRIOR = { [4] = set(0, 1, 2, 3, 4, 6), [2] = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 20) },
    PALADIN = { [4] = set(0, 1, 2, 3, 4, 6, 7), [2] = set(0, 1, 4, 5, 6, 7, 8, 20) },
    HUNTER  = { [4] = set(0, 1, 2, 3), [2] = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18, 20) },
    ROGUE   = { [4] = set(0, 1, 2), [2] = set(2, 3, 4, 7, 13, 15, 16, 18, 20) },
    PRIEST  = { [4] = set(0, 1), [2] = set(4, 10, 15, 19, 20) },
    SHAMAN  = { [4] = set(0, 1, 2, 3, 6, 9), [2] = set(0, 1, 4, 5, 10, 13, 15, 20) },
    MAGE    = { [4] = set(0, 1), [2] = set(7, 10, 15, 19, 20) },
    WARLOCK = { [4] = set(0, 1), [2] = set(7, 10, 15, 19, 20) },
    DRUID   = { [4] = set(0, 1, 2, 8), [2] = set(4, 5, 6, 10, 13, 15, 20) },
}

-- (26.53.11) Gear that asks for a profession: "Servomechanic Sledgehammer requires engineering", and Flow kept it for
-- an effect it couldn't score, and would have offered it as an upgrade. The game's tooltip says so ("Requires
-- Engineering", "Requires Engineering (200)"), and only that is gone by.
-- Pure: the profession those needs ask for that you can't meet, or nil. needs: ns.api.SkillNeeds'; skill(name) ->
-- rank, max, unsure (ns.api.Skill); any: you have some profession Flow can read (none: just after a login the game
-- may not have said yet).
-- -> { name, need, have (your skill; nil: you don't have it), unsure (true: Flow can't say) }
function G.ProfShort(needs, skill, any)
    local names = {}
    for _, n in ipairs(ns.api.PROFESSION_NAMES) do names[n] = true end
    for _, n in ipairs(needs or {}) do
        if names[n.name] then
            local rank, _, unsure = skill(n.name)
            if rank == nil then return { name = n.name, need = n.need, unsure = (not any) or nil } end
            if unsure and n.need > 1 then return { name = n.name, need = n.need, have = 0, unsure = true } end
            if not unsure and rank < n.need then return { name = n.name, need = n.need, have = rank } end
        end
    end
    return nil
end
local needsOf = setmetatable({}, { __mode = "k" })   -- [a tooltip's lines] = what it asks for (the lines are kept while whole)
function G:ProfNeeds(link)
    if not link then return nil end
    local ok, lines = pcall(self.TooltipLines, self, link)
    if not (ok and type(lines) == "table") then return nil end
    local needs = needsOf[lines]
    if not needs then needs = ns.api.SkillNeeds(lines); needsOf[lines] = needs end
    if #needs == 0 then return nil end
    return G.ProfShort(needs, ns.api.Skill, #(ns.api.Professions() or {}) > 0)
end
-- Pure: is it one you don't have and don't mean to learn? (Then it's of no use to you.) needs: G.ProfShort's;
-- planned: you mean to learn it.
function G.ProfMissing(needs, planned)
    return type(needs) == "table" and needs.have == nil and not needs.unsure and not planned
end
-- Pure: "needs Engineering, which you don't have" / "needs Engineering 200 (yours is 150)".
function G.ProfText(needs)
    if needs.have == nil and not needs.unsure then return "needs " .. needs.name .. ", which you don't have" end
    return string.format("needs %s%s%s", needs.name, (needs.need or 1) > 1 and (" " .. needs.need) or "",
        needs.unsure and " (Flow can't read yours)" or string.format(" (yours is %d)", needs.have or 0))
end
-- Do you mean to learn it? (In your plan, or its choice in Flow Professions keeps its materials.)
function G.ProfPlanned(name)
    for _, p in ipairs(ns.ActiveProfessionPlan and ns:ActiveProfessionPlan() or {}) do if p.name == name then return true end end
    local PR = ns.professions
    return PR and PR.KeptFor and PR.KeptFor(name) and true or false
end

-- true, or false plus why: "class" (your class never can), "train" (learn
-- the weapon skill from a weapon master first) or "profession" (and which: G.ProfShort's).
function G:CanUse(item)
    local ok, why = self:CanWear(item)
    if why == "class" then return ok, why end
    local needs = self:ProfNeeds(item.link)
    if needs then return false, "profession", needs end
    return ok, why
end
function G:CanWear(item)
    local d = ns:ClassData()
    local _, class = UnitClass("player")
    local prof = (d and d.proficiency) or G.CLASS_PROFICIENCY[class]
    if not prof then return true end
    local allowed = prof[item.classID]
    if allowed and not allowed[item.subclassID] then return false, "class" end
    if item.classID == 2 and SKILL_SPELL[item.subclassID] and self:WeaponSkillsKnown()
        and not knows(SKILL_SPELL[item.subclassID]) then
        return false, "train"
    end
    return true
end

-- Returns { dps = n, heal = n, tank = n } (and caster, when it's yours), notes
function G:Score(item)
    local d = ns:ClassData()
    local scores, notes = {}, {}
    local roles = R.Now()
    for _, role in ipairs(roles) do
        local s = 0
        local w = d and d.weights[role] or {}
        for stat, value in pairs(item.stats) do
            s = s + (w[stat] or 0) * value
        end
        scores[role] = s
    end
    for _, fn in ns:Each("gearAnalyzer") do
        local ok, bonus, extra = pcall(fn, item)
        if ok then
            if bonus then
                for _, role in ipairs(roles) do scores[role] = scores[role] + (bonus[role] or 0) end
            end
            for _, n in ipairs(extra or {}) do notes[#notes + 1] = n end
        end
    end
    return scores, notes
end

-- The item a role is compared against in a slot: that role's gear set if
-- you have one (see Sets.lua), otherwise what you're wearing.
function G:CompareLink(role, slot)
    if self.sets and self.sets:Has(role) then return self.sets:Link(role, slot) end
    return (GetInventoryItemLink("player", slot))
end

-- Score of what you'd be replacing: the weaker of two ring/trinket slots;
-- main + off hand when looking at a two-hander. Empty slots score 0.
-- Returns score, and what it was compared with (a link, or text such as
-- "an empty slot"), for the tooltip.
-- (0.35.642) The slot an item would replace: the weaker of its slots (an empty one first), the same
-- one EquippedScore compares with. "It's telling me that 2 items are an upgrade, so I keep equipping it
-- and it keeps upgrading it. But it's a ring": using a ring puts it in the first ring slot, which held
-- the better ring; that one went to the bags and was the upgrade next. -> slot, or nil (one slot only)
-- linkOf(slot): as RoleDiff's.
function G:WeakerSlot(item, role, linkOf)
    if not (item and item.slots and #item.slots > 1) then return nil end
    return (G.PickSlot(item.slots, linkOf or function(slot) return self:CompareLink(role, slot) end, function(link)
        local eq = self:Describe(link)
        return eq and (self:Score(eq))[role] or 0
    end))
end
-- Pure (26.52.121): which of an item's slots it goes in: one with nothing in it, always, else the one with the lowest
-- score. "Flow suggested putting back Dog Whistle, which it had just had you take off for Transformative Cocoon":
-- the worn trinket scored 0, as an empty slot does, and the tie went to the first slot, so the one you wore came off
-- and the empty one stayed empty. The comparison (EquippedScore) and the press (Actions.lua X.SlotFor) both ask here.
--   linkOf(slot) -> what's there (nil: nothing); scoreOf(link) -> its score
--   -> slot, its score, what's in it (nil: nothing)
function G.PickSlot(slots, linkOf, scoreOf)
    local best, bestScore, bestLink
    for _, slot in ipairs(slots or {}) do
        local link = linkOf(slot)
        if not link then return slot, 0, nil end
        local s = scoreOf(link) or 0
        if not best or s < bestScore then best, bestScore, bestLink = slot, s, link end
    end
    return best, bestScore or 0, bestLink
end
-- What you have on in a slot, whatever set is saved: its link, or nil.
-- (26.53.3) Always one value: the brackets make a nil of it where the game gives none at all. That isn't the same to Lua's
-- own functions: tostring(nil) is "nil", tostring() is an error, and a set stopped following your upgrades at the first
-- slot with nothing in it. tools\lint.ps1 refuses both halves of it.
function G.WornLink(slot) return (GetInventoryItemLink("player", slot)) end
-- (26.52.121) Would putting it on now be better than what you have on? Scores are held against the role's saved set,
-- which can be behind what you wear: a vest better than the set's but not than the one on you was "equip it", then
-- the one you took off was. g: G:Compare's answer. (No set for the role: that's what it was compared with already.)
function G:BeatsWorn(g, role)
    if not (g and g.item and g.scores) or not (self.sets and self.sets:Has(role)) then return true end
    return (ns.SpecTrend((self:RoleDiff(g.item, role, g.scores, G.WornLink))) == "up")
end

function G:EquippedScore(item, role, linkOf)
    linkOf = linkOf or function(slot) return self:CompareLink(role, slot) end
    local function slotScore(slot)
        local link = linkOf(slot)
        if not link then return 0, nil end
        local eq = self:Describe(link)
        if not eq then return 0, link end
        return (self:Score(eq))[role], link
    end
    if item.equipLoc == "INVTYPE_2HWEAPON" then
        local a, la = slotScore(16)
        local b, lb = slotScore(17)
        local what = la and lb and (la .. " + " .. lb) or la or lb
        return a + b, what
    end
    -- Wearing a two-hander: a one-hander or shield would replace it (on its
    -- own), so compare against the two-hander rather than an empty slot.
    -- PLACEHOLDER (combos): value one-hander + shield as a pair.
    local mh = linkOf(16)
    local mhItem = mh and self:Describe(mh)
    if mhItem and mhItem.equipLoc == "INVTYPE_2HWEAPON" and (item.slots[1] == 16 or item.slots[1] == 17) then
        return slotScore(16)
    end
    local _, worst, worstLink = G.PickSlot(item.slots, linkOf, function(link)
        local eq = self:Describe(link)
        return eq and (self:Score(eq))[role] or 0
    end)
    return worst, worstLink
end

-------------------------------------------------------------------------------
-- Tooltip
-------------------------------------------------------------------------------

local function isEquipped(link)
    for slot = 1, 19 do
        if G.WornLink(slot) == link then return true end
    end
end
-- The specs a tooltip speaks of (26.53.181): those you ticked, the first to be picked first. Your class's others are for Ctrl.
-- Pure. counts: K.CountRoles'; judged: the roles scored (ns.roles.Now); specs: your class's -> the ticked ones, the others
function G.TipRoles(counts, judged, specs)
    local on, rest = {}, {}
    for _, role in ipairs(counts) do on[role] = true end
    for _, role in ipairs(judged) do if not on[role] and specs and specs[role] then rest[#rest + 1] = role end end
    return counts, rest
end
-- Pure (26.52.124): the tooltip's first line. "I thought we were showing the delta, right? Like versus what you have
-- equipped ... I don't want this colored to spec, right? We have the icon for the spec." It was the item's own score, each
-- number in its spec's colour. The change for each spec; for a piece you have on there's none, so its score, in plain white.
--   roles, scores, diffs: per spec; worn: you have it on; icon(role) -> its picture
function G.TipScore(roles, scores, icon)
    local parts = {}
    for _, role in ipairs(roles) do parts[#parts + 1] = string.format("%s |cffffffff%d|r", icon(role), math.floor((scores[role] or 0) + 0.5)) end
    return table.concat(parts, "   ")
end
function G.TipChanges(roles, diffs, icon)
    local parts = {}
    for _, role in ipairs(roles) do parts[#parts + 1] = string.format("%s %s", icon(role), ns.ChangeText(diffs[role])) end
    return table.concat(parts, "   ")
end
function G.TipHead(roles, scores, diffs, worn, icon)
    if worn then return "Flow score  " .. G.TipScore(roles, scores, icon) end
    return "Flow: vs your gear  " .. G.TipChanges(roles, diffs, icon)
end

-- (26.52.121) Better than a spec's saved set, not than what you have on (G:BeatsWorn).
function G.SetBehindText(label) return string.format("better than your %s set has, but not than what you wear", tostring(label)) end

-- The tooltip's word on gear that's better for none of your roles. (26.52.89) Gear for a profession you have is
-- kept: it said "Sell: not better than what you wear" of Apothecary Gloves, over the bag's "Keep: +2 Herbalism".
-- diffs (26.52.121): Compare's, when known: a piece of a set you don't keep says so.
function G.NoBetterText(link, diffs)
    local BP = ns.bagPurpose
    local prof, n
    if BP then prof, n = BP.YourBoost((G:TooltipLines(link))) end
    if prof then return string.format("|cffffd200Keep|r: +%d %s while you wear it", n or 0, prof) end
    local why = ns.keepSets and ns.keepSets.NotKept(link, diffs)
    return "|cffaaaaaaSell|r: " .. (why or "not better than what you wear")
end

local function addToTooltip(tooltip, link)
    if not link or not ns.db or not ns.db.gear.enabled then return end
    local item = G:Describe(link)
    if not item then return end

    local usable, why, needs = G:CanUse(item)
    if not usable then
        if why == "train" then
            tooltip:AddLine(string.format("Flow: you haven't trained %s yet (a weapon master teaches it)",
                G.SKILL_NAME[item.subclassID] or "this weapon type"), 1, 0.75, 0.3, true)
        elseif why == "profession" then
            tooltip:AddLine("Flow: " .. G.ProfText(needs), 1, 0.4, 0.4, true)
        else
            tooltip:AddLine("Flow: your class can't use this (sell it)", 1, 0.4, 0.4)
        end
        tooltip:Show()
        return
    end

    local scores, notes = G:Score(item)
    local worn = isEquipped(link)
    local sets = G.sets
    local inSets = sets and sets:RolesContaining(link) or {}
    -- (Only sets you keep: "Keep set for" on your bags.)
    if ns.keepSets then inSets = ns.keepSets.KeptOf(inSets, ns.keepSets.Keeps) end

    local better, diffs, against = {}, {}, {}
    local d = ns:ClassData()
    local roles, rest = G.TipRoles(ns.keepSets.CountRoles(), R.Now(), d and d.specs)
    for _, role in ipairs(R.Now()) do
        diffs[role], against[role] = G:RoleDiff(item, role, scores)
        better[role] = ns.SpecTrend(diffs[role]) == "up"
    end
    -- Line 1: what it changes for each spec (its score, when you have it on).
    local function icon(role) return ns:RoleIcon(role) end
    tooltip:AddLine(G.TipHead(roles, scores, diffs, worn, icon))
    if worn then tooltip:AddLine("  You're wearing this.", 0.6, 0.6, 0.6) end

    -- Then, with Ctrl held (ItemTip.lua keeps the first line and the verdict): one line per thing it's compared
    -- with, e.g.
    --   vs [Worn Sword]: DPS +5  Heal -3  Tank +1
    --   vs Tank set [Old Shield]: Tank +12
    -- Roles compared with the same item share a line. Then the item's whole score per spec.
    local groups, order = {}, {}
    for _, role in ipairs(roles) do
        local hasSet = sets and sets:Has(role)
        local diff, what = diffs[role], against[role]
        if not worn or hasSet then
            local label = (hasSet and (sets:SetFor(role) .. " set ") or "")
                .. (what or "an empty slot")
            if not groups[label] then groups[label] = {}; order[#order + 1] = label end
            table.insert(groups[label], string.format("%s %s", ns:RoleIcon(role, 12), ns.ChangeText(diff)))
        end
    end
    for _, label in ipairs(order) do
        tooltip:AddLine("  vs " .. label .. ":  " .. table.concat(groups[label], "  "), 0.85, 0.85, 0.85)
    end
    if not worn then tooltip:AddLine("  Its score:  " .. G.TipScore(roles, scores, icon), 0.85, 0.85, 0.85) end
    if #rest > 0 and not worn then tooltip:AddLine("  Not ticked:  " .. G.TipChanges(rest, diffs, icon), 0.6, 0.6, 0.6) end

    if #inSets > 0 then
        local names = {}
        for _, role in ipairs(inSets) do names[#names + 1] = ns:RoleIcon(role, 12) .. " " .. ns:RoleName(role) end
        tooltip:AddLine("  |cffffd200Keep|r: part of your " .. table.concat(names, " / ") .. " set")
    elseif not worn then
        local main = ns:LevelingRole()
        local tooLow = item.minLevel > UnitLevel("player")
        local verdict
        if better[main] and not tooLow and not G:BeatsWorn({ item = item, scores = scores }, main) then
            verdict = "|cffffd200Keep|r: " .. G.SetBehindText(ns:RoleName(main))
        elseif better[main] then
            verdict = tooLow
                and string.format("|cff66ff66Upgrade at level %d|r: keep it", item.minLevel)
                or string.format("|cff66ff66Upgrade|r for %s: equip it", ns:RoleIcon(main, 12) .. " " .. ns:RoleName(main))
        else
            local others = {}
            for _, role in ipairs(roles) do
                if role ~= main and better[role] then others[#others + 1] = ns:RoleIcon(role, 12) .. " " .. ns:RoleName(role) end
            end
            if #others > 0 then
                verdict = "|cffffd200Keep|r: better for " .. table.concat(others, " / ")
            else
                verdict = G.NoBetterText(link, diffs)
            end
        end
        -- (26.52.126) Better, but a click on the set leaves it in your bags: that, not "equip it".
        tooltip:AddLine("  " .. (ns.keepSets and ns.keepSets.WaitText(tonumber(link:match("item:(%d+)")), diffs) or verdict))
    end
    for _, n in ipairs(notes) do tooltip:AddLine("  " .. n, 0.6, 0.6, 0.6) end
    tooltip:Show()
end
G.AddToTooltip = addToTooltip   -- (tests)

-- Gear scores on item tooltips: a part of Flow's tooltip (Items/ItemTip.lua, 0.35.598: short, the
-- score and what to do with it; hold Ctrl for every comparison). The other registered item tips
--   ns:Register("itemTip", key, function(tooltip, link) ... end)
-- are parts there too.
ns:Register("itemTipPart", "gear", { order = 20, anyTooltip = true,
    write = function(tooltip, link) addToTooltip(tooltip, link) end,
    brief = function(lines) return ns.itemTip and ns.itemTip.GearBrief(lines) or { 1 } end })

ns:OnLoad(function(saved)
    saved.gear = saved.gear or {}
    if saved.gear.enabled == nil then saved.gear.enabled = true end
    if saved.gear.keepOffspec == nil then saved.gear.keepOffspec = true end
end)

ns.commands.gear = function(raw)
    raw = raw or ""
    local arg = raw:lower()
    local g = ns.db.gear
    if arg == "why" then
        -- Every gear item in your bags: its stats, Flow score per role, and the
        -- difference against what it's compared with (also in diagnostics).
        ns:Print("gear check (bags):")
        local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
        local linkOf = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
        for bag = 0, 4 do
            for slot = 1, (numSlots and numSlots(bag) or 0) do
                local link = linkOf(bag, slot)
                local item = link and G:Describe(link)
                if item then
                    local scores = G:Score(item)
                    local stats = {}
                    for k, v in pairs(item.stats) do
                        stats[#stats + 1] = k:gsub("ITEM_MOD_", ""):gsub("_SHORT", ""):gsub("RESISTANCE0_NAME", "ARMOR") .. "=" .. v
                    end
                    print(string.format("  %s (%s) stats: %s", link, item.equipLoc, table.concat(stats, " ")))
                    for _, role in ipairs(R.Now()) do
                        local diff, what = G:RoleDiff(item, role, scores)
                        print(string.format("    %s: score %.1f, diff %+.1f vs %s", role, scores[role], diff, tostring(what or "empty")))
                    end
                end
            end
        end
        return
    elseif arg == "on" or arg == "off" then
        g.enabled = (arg == "on")
        ns:Print("gear scores " .. arg)
    elseif arg:find("^sets") or arg:find("^set ") or arg:find("^save") or arg:find("^forget") then
        -- Pass the original text: set names are case-sensitive.
        G.sets:Command((raw:gsub("^%s*[Ss][Ee][Tt][Ss]", "")))
    elseif arg == "offspec" then
        g.keepOffspec = not g.keepOffspec
        -- (Every other spec at once: the ticks on your bags follow.)
        g.keepSet = {}
        R.Forget()
        if ns.disposition then ns.disposition:Invalidate() end
        if ns.keepSets then ns.keepSets:Refresh() end
        ns:Print("keep gear for other roles: " .. (g.keepOffspec and "yes" or "no, sell it"))
    else
        ns:Print("/flow gear on|off|offspec. Hover any item to see its scores.")
    end
end

-------------------------------------------------------------------------------
-- What the score can't see (0.35.388)
--
-- "Flow just sold a relic, and I don't have one equipped ... it says because
-- it was equivalent, so it's not considering the special things these items
-- have: the relic reduces the mana cost of shapeshifting by 40." An idol has
-- no plain stats, so it scored 0 against an empty slot's 0: "not better than
-- your gear for any role", sold. Two things the score doesn't see, for every
-- class (Disposition.lua has the rules, KeepSets.lua the sets):
--   * an empty slot: something you can wear there beats nothing;
--   * an effect ("Equip:", "Use:", "Chance on hit:"): Flow can't put a number
--     on it, so it's never Flow's to sell. Your call.
-------------------------------------------------------------------------------
-- Pure: would this item fill a slot that's empty? -> true and the slot.
--   linkOf(slot) -> what's worn there (nil: nothing); describe(link) -> its item
-- (An off hand under a two-hander isn't empty; a two-hander fills the main hand.)
function G.EmptySlot(item, linkOf, describe)
    if type(item) ~= "table" or type(item.slots) ~= "table" then return false end
    local main = linkOf(16)
    local mainItem = main and describe and describe(main) or nil
    local twoHand = mainItem ~= nil and mainItem.equipLoc == "INVTYPE_2HWEAPON"
    for _, slot in ipairs(item.slots) do
        local skip = (slot == 17 and twoHand) or (item.equipLoc == "INVTYPE_2HWEAPON" and slot ~= 16)
        if not skip and not linkOf(slot) then return true, slot end
    end
    return false
end
-- An "Equip:" line that is only a number the score already counts (0.35.490).
-- "Flow seems to be holding on to like 5 pieces of gear ... the only spec I
-- have selected is feral cat, so everything else should sell." Four of them
-- were kept as "has an effect Flow can't score (Equip: Increases damage and
-- healing done by magical spells...)": but that line IS the item's spell
-- power, which the game gives as a stat and the score had counted.
--   { words in the line (lower case), parts of the stat names it stands for }
G.STAT_LINES = {
    { { "damage and healing done by magical", "healing done by", "damage done by" }, { "SPELL_POWER", "SPELL_DAMAGE", "SPELL_HEALING", "DAMAGE_DONE", "HEALING_DONE" } },
    { { "attack power" }, { "ATTACK_POWER" } },
    { { "mana per 5", "health per 5", "every 5 sec" }, { "REGEN" } },
    { { "critical strike", "to get a critical" }, { "CRIT" } },
    { { "chance to hit" }, { "HIT" } },
    { { "defense" }, { "DEFENSE" } },
    { { "dodge" }, { "DODGE" } },
    { { "parry" }, { "PARRY" } },
    { { "block" }, { "BLOCK" } },
}
-- Pure: is this Equip line one of the item's own stats? stats: { [name] = n }
-- as the game gives them (nil: not known, so no).
function G.StatLine(text, stats)
    -- (Hit written only as a line is counted by the score: G.HitBonus.)
    if G.HitOf and G.HitOf(text) then return true end
    if G.SpellOf(text) and R.Judged("caster") then return true end   -- (G.SpellBonus)
    if type(text) ~= "string" or type(stats) ~= "table" or not text:find("^Equip:") then return false end
    local low = text:lower()
    for _, row in ipairs(G.STAT_LINES) do
        local said = false
        for _, w in ipairs(row[1]) do if low:find(w, 1, true) then said = true end end
        if said then
            for name in pairs(stats) do
                for _, part in ipairs(row[2]) do
                    if tostring(name):find(part, 1, true) then return true end
                end
            end
        end
    end
    return false
end
-------------------------------------------------------------------------------
-- Hit (0.35.508: "is hit being accounted for in gear comparisons?"). Each
-- class's weights have one for hit as a stat the game hands over. Where the
-- game writes hit only as a line ("Equip: Improves your chance to hit by
-- 1%.") and hands over no number, it counted for nothing. That line is read
-- now: so many points a percent, by role (a class's data can say its own in
-- `hitPercent`). Hit "with spells" is left out: these are the melee roles'.
-- (26.53.179) Hit and critical strikes with spells, written as a line too ("Improves your chance to hit with spells by
-- 1%"), count for the caster role alone: G.SPELL_PERCENT, points a percent. What the other roles get is as it was.
-------------------------------------------------------------------------------
G.HIT_PERCENT = { dps = 8, tank = 4, heal = 0 }
-- Pure: the percent of hit an Equip line gives, or nil.
function G.HitOf(text)
    if type(text) ~= "string" or not text:find("^Equip:") then return nil end
    local low = text:lower()
    if not low:find("chance to hit", 1, true) or low:find("spell", 1, true) then return nil end
    return tonumber(low:match("by (%d+%.?%d*)%%"))
end
G.SPELL_PERCENT = { hit = 8, crit = 7 }
-- Pure: the percent an Equip line gives of hit or critical strikes with spells -> "hit" or "crit", percent; or nil
function G.SpellOf(text)
    if type(text) ~= "string" or not text:find("^Equip:") then return nil end
    local low = text:lower()
    if not low:find("spell", 1, true) then return nil end
    local pct = tonumber(low:match("by (%d+%.?%d*)%%"))
    if not pct then return nil end
    if low:find("chance to hit", 1, true) then return "hit", pct end
    if low:find("critical strike", 1, true) then return "crit", pct end
    return nil
end
-- Pure: the points those lines add for a caster, 0 with none. lines: as G.HitBonus'; stats: the item's own (one the game
-- hands over as a stat isn't counted twice)
function G.SpellBonus(lines, stats, per)
    per = per or G.SPELL_PERCENT
    local n = 0
    for _, l in ipairs(lines or {}) do
        local what, pct = G.SpellOf(type(l) == "table" and l.left or nil)
        local given = false
        for name in pairs(what and stats or {}) do if tostring(name):find(what:upper(), 1, true) then given = true end end
        if what and not given then n = n + pct * (per[what] or 0) end
    end
    return n
end
-- Pure: has the game handed over hit as a stat? stats: { [name] = n }
function G.HasHitStat(stats)
    for name in pairs(stats or {}) do
        if tostring(name):find("HIT", 1, true) then return true end
    end
    return false
end
-- Pure: the points hit adds a role, from an item's tooltip lines; nil: none.
--   lines: { { left = text } }; stats: the item's own; per: { dps, tank, heal } points a percent
function G.HitBonus(lines, stats, per)
    if G.HasHitStat(stats) then return nil end
    local pct = 0
    for _, l in ipairs(lines or {}) do
        pct = pct + (G.HitOf(type(l) == "table" and l.left or nil) or 0)
    end
    if pct <= 0 then return nil end
    per = per or G.HIT_PERCENT
    return { dps = pct * (per.dps or 0), tank = pct * (per.tank or 0), heal = pct * (per.heal or 0) }, pct
end
local hitCache = {}
ns:Register("tipReadAgain", "hitLine", function() wipe(hitCache) end)
ns:Register("gearAnalyzer", "hit line", function(item)
    if not (item and item.link and G.TooltipLines) then return nil end
    local hit = hitCache[item.link]
    if hit == nil then
        local ok, lines = pcall(G.TooltipLines, G, item.link)
        if not (ok and type(lines) == "table" and #lines > 0) then return nil end   -- (not read yet: ask again)
        local d = ns:ClassData()
        local bonus, pct = G.HitBonus(lines, item.stats, d and d.hitPercent)
        local spell = G.SpellBonus(lines, item.stats)
        if spell > 0 then bonus = bonus or {}; bonus.caster = spell end   -- (only the caster role reads it)
        hit = bonus and { bonus = bonus, pct = pct } or false
        hitCache[item.link] = hit
    end
    if not hit then return nil end
    local notes = {}
    if hit.bonus.caster and R.Shown("caster") then
        notes[1] = string.format("hit or critical strikes with spells (counted: %.1f for %s)", hit.bonus.caster, ns:RoleName("caster"))
    end
    if hit.pct then notes[#notes + 1] = string.format("hit +%s%% (counted: %.1f for damage, %.1f for tanking)", tostring(hit.pct), hit.bonus.dps, hit.bonus.tank) end
    return hit.bonus, notes
end)

-- Pure: the first effect among an item's tooltip lines ({ { left = text } }), or nil.
-- stats: the item's own (then a line that only says one of them isn't an effect).
function G.Effect(lines, stats)
    for _, l in ipairs(lines or {}) do
        local text = type(l) == "table" and l.left or nil
        if type(text) == "string" and (text:find("^Equip:") or text:find("^Use:") or text:find("^Chance on hit:"))
            and not G.StatLine(text, stats) then return text end
    end
    return nil
end
-- Pure: an effect in a few words, for a reason line.
function G.EffectShort(text, max)
    text = tostring(text or "")
    max = max or 60
    if #text <= max then return text end
    return text:sub(1, max - 3) .. "..."
end
-- The slot's name as the game has it ("Relic", "Trinket").
function G.SlotName(item)
    local name = item and item.equipLoc and _G[item.equipLoc]
    return type(name) == "string" and name ~= "" and name:lower() or "slot"
end
