-- Buff items on the Flow key: elixirs, scrolls and flasks you carry, a
-- sharpening stone / weightstone / oil for your weapon, and food that makes
-- you Well Fed. All of them only when you're about to kill a lot: at a kill
-- or loot step (quest mobs, farming meat or cloth), or right after a fight,
-- and only when that buff isn't on you already (a stone or oil: when your
-- weapon has none). Always out of combat and not in inns or cities.
-- Also WoW: Forever's campfires: near one without its buffs, sit (below),
-- and place the camp objects you carry. And the healing items: a healthstone
-- or potion at low health in a fight, bandages and food after one (the
-- rotation asks for those: Engine.lua, E:Emergency and E:Recover).
-- One press uses it (a Flow Action: Rotation/Actions.lua).

local _, ns = ...
local A = ns.api
local BI = {}
ns.buffItems = BI

local RECENT_FIGHT = 45   -- seconds after a fight that still count as "killing here"
local lastFight = -999
ns:On("PLAYER_REGEN_ENABLED", function() lastFight = GetTime() end)

-- Consumable (class 0) kinds that are buffs: 2 elixir, 3 flask, 4 scroll,
-- 5 food and drink (only the kinds that make you Well Fed), 6 item
-- enhancement (stones and oils, on your weapon).
local BUFF_SUB = { [2] = true, [3] = true, [4] = true }
local FOOD_SUB = 5
local ENHANCE_SUB = 6
local WELL_FED = "Well Fed"
BI.WELL_FED = WELL_FED

-- Food that makes you Well Fed says so on its tooltip ("...you will become
-- well fed..."); plain food and drink only heal. lines = the tooltip's text.
function BI.IsBuffFood(lines)
    for _, l in ipairs(lines or {}) do
        if type(l) == "string" and l:lower():find("well fed", 1, true) then return true end
    end
    return false
end

-- Higher rank = a bigger heal: item level, then the level it needs.
local function rankOf(id)
    if not A.ItemInfo then return 0 end
    local ok, _, _, _, ilvl, req = pcall(A.ItemInfo, id)
    if not ok then return 0 end
    return (tonumber(ilvl) or 0) + (tonumber(req) or 0) / 1000
end

-- What a Well Fed food gives, from its tooltip: { Stamina = 6, Spirit = 6 },
-- { mp5 = 3 } (mana every 5 seconds), { hp5 = 4 }, { AttackPower = 40,
-- Spirit = 20 }; {} when it says no more than "well fed" (or only things
-- Flow doesn't weigh). Reads both ways the game words it: "gain 6 Stamina
-- and Spirit" (the number first, for every stat after it) and "increase
-- your Spell Damage by up to 23 and your Spirit by 20" (each stat's own
-- "by N"). Only the text after "well fed" counts, so "10 seconds eating"
-- and the meal's own health are never read as the buff.
local STATS = { stamina = "Stamina", strength = "Strength", agility = "Agility", intellect = "Intellect",
                spirit = "Spirit", attackpower = "AttackPower", spelldamage = "SpellDamage", healing = "Healing" }
-- (Two-word stats are joined first, so they read as one word.)
local PHRASES = { { "attack power", "attackpower" }, { "spell damage", "spelldamage" }, { "healing done by spells", "healing" },
                  { "spell power", "spelldamage" }, { "healing spells", "healing" } }
-- Words that can stand between stats sharing one "by N": "your Stamina and Spirit by 12".
local LINK = { ["and"] = true, your = true }
local function byAmount(words, i)
    local j = i + 1
    while words[j] and (LINK[words[j]] or STATS[words[j]]) do j = j + 1 end
    if words[j] ~= "by" then return nil end
    j = j + 1
    if words[j] == "up" and words[j + 1] == "to" then j = j + 2 end
    return tonumber(words[j])
end
function BI.WellFedGain(lines)
    local gain = {}
    for _, l in ipairs(lines or {}) do
        local low = type(l) == "string" and l:lower() or ""
        local at = low:find("well fed", 1, true)
        if at then
            local rest = low:sub(at + 8):gsub(" for %d+ %a+.*$", "")
            for _, p in ipairs(PHRASES) do rest = rest:gsub(p[1], p[2]) end
            local words = {}
            for w in rest:gmatch("[%a%d]+") do words[#words + 1] = w end
            local amount
            for i, w in ipairs(words) do
                local n = tonumber(w)
                if n then
                    amount = n
                elseif STATS[w] then
                    local v = byAmount(words, i) or amount
                    if v then gain[STATS[w]] = v end
                elseif (w == "mana" or w == "health") and amount
                    and (words[i + 1] == "every" or words[i + 1] == "per") and words[i + 2] == "5" then
                    gain[w == "mana" and "mp5" or "hp5"] = amount
                end
            end
        end
    end
    return gain
end

-- What a Well Fed buff is worth to you in a fight, by your class and the
-- spec Flow plays you as (BI.FoodFor). Two parts:
--   * which stats your class and spec use at all: your class's own data
--     (Classes/<Class>/Data.lua, the stat weights gear advice uses: a stat
--     it weighs is one you use), else, for a class without data yet, the
--     usual ones (Strength for those who hit with it, Agility for those who
--     hit or shoot with it, mana and Intellect only for a class with mana).
--     Stamina, Spirit and health every 5 seconds help everyone.
--   * how much a point of each is worth from food, by spec (not the gear
--     weights: a meal is for the fights ahead, so staying up counts most):
--       tank: Stamina most, then Strength/Agility;
--       heal: mana every 5 seconds most, Intellect, Spirit (priests, druids);
--       dps:  Stamina, Strength/Agility for those who hit, Intellect, mana
--             and spell damage for casters.
-- 0: nothing for you (Smoked Sagefish's mana on a warrior); nil: the
-- tooltip doesn't say what it gives.
-- "Why is Flow suggesting I eat my fish buff food instead of combat food?"
-- It ate the first Well Fed food in your bags, Smoked Sagefish before
-- Dry Pork Ribs. "Why isn't it spec specific?": it is now.
local NO_MANA = { WARRIOR = true, ROGUE = true }
local STRENGTH = { WARRIOR = true, PALADIN = true, SHAMAN = true, DRUID = true }
local AGILITY = { ROGUE = true, HUNTER = true, WARRIOR = true, DRUID = true, SHAMAN = true }
local CASTER = { MAGE = true, PRIEST = true, WARLOCK = true }
local SPIRIT_HEALER = { PRIEST = true, DRUID = true }
local GEAR_KEY = {
    Strength = "ITEM_MOD_STRENGTH_SHORT", Agility = "ITEM_MOD_AGILITY_SHORT",
    Intellect = "ITEM_MOD_INTELLECT_SHORT", mp5 = "ITEM_MOD_MANA_REGENERATION_SHORT",
    AttackPower = "ITEM_MOD_ATTACK_POWER_SHORT", SpellDamage = "ITEM_MOD_SPELL_POWER_SHORT",
    Healing = "ITEM_MOD_SPELL_HEALING_DONE_SHORT",
}
local EVERYONE = { Stamina = true, Spirit = true, hp5 = true }

-- Pure (class data is Flow's own): { stat = true } for the stats `class`
-- uses as `role`, and whether it's a caster in that role.
function BI.FoodUses(class, role)
    local d = class and ns:Get("class", class)
    local gw = d and d.weights and d.weights[role or "dps"]
    local uses = {}
    for stat in pairs(EVERYONE) do uses[stat] = true end
    if gw then
        local function w(stat) return gw[GEAR_KEY[stat]] or 0 end
        for stat in pairs(GEAR_KEY) do uses[stat] = w(stat) > 0 end
        -- (A role that weighs Intellect spends mana: mana back counts too.)
        uses.mp5 = uses.mp5 or uses.Intellect
        return uses, w("SpellDamage") > math.max(w("Strength"), w("Agility"))
    end
    local mana = not NO_MANA[class]
    uses.Strength, uses.Agility = STRENGTH[class] or false, AGILITY[class] or false
    uses.AttackPower = uses.Strength or uses.Agility
    uses.Intellect, uses.mp5 = mana, mana
    uses.SpellDamage, uses.Healing = mana, mana
    return uses, CASTER[class] or false
end

function BI.FoodScore(gain, class, role)
    if type(gain) ~= "table" or next(gain) == nil then return nil end
    local uses, caster = BI.FoodUses(class, role)
    local w
    if role == "tank" then
        w = { Stamina = 2, Spirit = 0.25, hp5 = 2, Strength = 1, Agility = 1, Intellect = 0.25, mp5 = 0.5,
              AttackPower = 0.25, SpellDamage = 0, Healing = 0 }
    elseif role == "heal" then
        w = { Stamina = 1, Spirit = SPIRIT_HEALER[class] and 1 or 0.25, hp5 = 1, Strength = 0, Agility = 0,
              Intellect = 1, mp5 = 3, AttackPower = 0, SpellDamage = 0.25, Healing = 0.5 }
    else
        w = { Stamina = 1.5, Spirit = 0.5, hp5 = 2, Strength = 1, Agility = 1,
              Intellect = caster and 1 or 0.5, mp5 = caster and 2 or 1,
              AttackPower = 0.5, SpellDamage = caster and 1 or 0.25, Healing = 0 }
    end
    local score = 0
    for stat, n in pairs(gain) do
        if uses[stat] then score = score + n * (w[stat] or 0) end
    end
    return score
end

-- Pure: which of two Well Fed foods goes first: one that gives XP while you level
-- (it.xp, 26.53.190: BI.Rescore sets it), then the higher score (one whose
-- tooltip doesn't say counts a little, below any known one), then the higher
-- rank, then the lower item ID, so the same bags always give the same pick
-- (on the self button, the Flow key and in /flow rot why alike).
local UNKNOWN_SCORE = 0.1
local function valueOf(it)
    if it.score == nil then return UNKNOWN_SCORE end
    return it.score
end
function BI.FoodBefore(a, b)
    if (a.xp ~= nil) ~= (b.xp ~= nil) then return a.xp ~= nil end
    local sa, sb = valueOf(a), valueOf(b)
    if sa ~= sb then return sa > sb end
    local ra, rb = a.rank or 0, b.rank or 0
    if ra ~= rb then return ra > rb end
    return (a.id or 0) < (b.id or 0)
end

-- Pure: the best Well Fed food of `foods` for a fight (BI.FoodBefore); one
-- worth nothing to you is never picked (XP is worth something). ready(id) -> bool (nil: all count).
function BI.BestBuffFood(foods, ready)
    local best
    for _, it in ipairs(foods or {}) do
        if (it.xp or valueOf(it) > 0) and (not ready or ready(it.id)) and (not best or BI.FoodBefore(it, best)) then
            best = it
        end
    end
    return best
end

-- The class and spec Well Fed food is scored for: your class, and the role
-- Flow levels you as (ns:LevelingRole(): "/flow spec dps|heal|tank", else
-- your class's usual one; the same one gear advice uses). The one place the
-- food asks for your role.
function BI.FoodFor()
    local class
    if UnitClass then class = select(2, UnitClass("player")) end
    return class, (ns.LevelingRole and ns:LevelingRole() or nil)
end

-- (26.53.11) Only the Well Fed food the bags keep is offered (OneFood.lua): the button had its own favourite, and the
-- bags sold it, or kept a second one for it. Everything else in the list passes. goes(id) -> bool (tests; nil: OF.Goes)
function BI.Agreed(items, goes)
    goes = goes or ns.oneFood.Goes
    local out = {}
    for _, it in ipairs(items or {}) do
        if not (it.sub == FOOD_SUB or it.kind == "food" and it.buff) or not goes(it.id) then out[#out + 1] = it end
    end
    return out
end

local carriedForWhy   -- (carried(), set below: for BI.FoodWhy)

-- Score each Well Fed food for the spec Flow plays you as NOW, at every ask
-- (a handful of sums: no bags or buffs read). It used to be scored once, when
-- your bags were read, so changing your spec kept the old pick until your
-- bags changed: "still giving me the wrong food".
function BI.Rescore(items)
    local class, role = BI.FoodFor()
    local levelling = ns.xpFood.Levelling()
    for _, it in ipairs(items or {}) do
        if it.gain then it.score = BI.FoodScore(it.gain, class, role) end
        it.xp = levelling and it.gives or nil
    end
    return items or {}
end

-- Pure: does the buff item step go before the rotation's own out-of-combat
-- suggestion (aura, seal, blessing...)? A stone or elixir: when weaponFirst
-- says so. Food: never; it waits until your buff spells are up. "It's
-- overriding everything I need to use."
function BI.ItemUrgent(food, weaponFirst)
    if food then return false end
    return weaponFirst and true or false
end

-- For /flow rot why: the Well Fed foods you carry, best first, with what
-- each gives, its score for your spec and why one isn't picked.
local function gainText(g)
    local parts = {}
    for stat, n in pairs(g or {}) do parts[#parts + 1] = n .. " " .. stat end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ", ") or "tooltip says no stats Flow weighs"
end
function BI.FoodWhyText(foods, class, role, fed)
    if #foods == 0 then return "Well Fed food: none in your bags" end
    local sorted = {}
    for i, it in ipairs(foods) do sorted[i] = it end
    table.sort(sorted, BI.FoodBefore)
    local best = BI.BestBuffFood(sorted)
    local out = {}
    for _, it in ipairs(sorted) do
        local note = it == best and "" or (it.score == 0 and not it.xp and "; does nothing for you: never suggested" or "")
        if it.xp then note = "; " .. ns.xpFood.Words(it.xp) .. ": before food that only gives stats" .. note end
        out[#out + 1] = string.format("%s%s (%s; score %s%s)", it == best and "*" or "", it.name or ns.itemName.Diag(it.id),
            gainText(it.gain), it.score and string.format("%.1f", it.score) or "unknown, counts a little", note)
    end
    return string.format("Well Fed food for %s %s (* = Flow's pick, after your buff spells and any healing up%s): %s",
        tostring(role), tostring(class), fed and "; you're Well Fed, so none is suggested now" or "",
        table.concat(out, "; "))
end
function BI.FoodWhy()
    local foods = {}
    for _, it in ipairs(BI.Rescore(carriedForWhy and carriedForWhy() or {})) do
        if it.sub == FOOD_SUB then foods[#foods + 1] = it end
    end
    local class, role = BI.FoodFor()
    return BI.FoodWhyText(foods, class, role, A.Buff and (A.Buff("player", WELL_FED)) and true or false)
end

-- Stones and oils by name too, in case the client files one as something
-- other than an item enhancement (item data on Forever can differ from
-- classic). Only real weapon oils: "Oily Blackmouth", "Fire Oil" and "Oil of
-- Immolation" are not.
local OILS = { "Wizard Oil", "Mana Oil", "^Frost Oil$", "^Shadow Oil$" }
function BI.IsWeaponBuff(name)
    if type(name) ~= "string" then return false end
    if name:find("Sharpening Stone") or name:find("Weightstone") then return true end
    for _, o in ipairs(OILS) do
        if name:find(o) then return true end
    end
    return false
end

-- What a weapon enhancement goes on: sharpening stones on edged weapons,
-- weightstones on blunt ones, oils on anything but a fishing pole.
local EDGED = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [13] = true, [15] = true }
local BLUNT = { [4] = true, [5] = true, [10] = true }
local FISHING_POLE = 20
function BI.FitsWeapon(itemName, weaponSub)
    if not weaponSub or weaponSub == FISHING_POLE then return false end
    itemName = itemName or ""
    if itemName:find("Sharpening Stone") then return EDGED[weaponSub] == true end
    if itemName:find("Weightstone") then return BLUNT[weaponSub] == true end
    return itemName:find("Oil") ~= nil
end

-- (26.52.25) What sits you down, or stops the moment you walk (food, a drink, a bandage: First Aid is a channel, the
-- campfire), isn't on a button while you move: "I was running and it ate my Brilliant Smallfish, four of them": a
-- press on the move uses it up for nothing. Gone the moment you move; back once you've stood still BI.STILL seconds,
-- so a step or two between mobs doesn't make the key flicker. The same in every form: what Flow has seen of food in a
-- form disagrees with itself (it kept one druid in Travel Form and took them out of it), and standing still is what
-- it needs either way. The game not saying how fast you go: as before, offered.
BI.STILL = 1
-- Pure: speed: yards a second (nil: hidden); movedAt: when you last moved (nil: not seen moving). -> moving, movedAt
function BI.MovingAt(speed, movedAt, now)
    if type(speed) ~= "number" then return false, nil end
    if speed > 0 then return true, now end
    if movedAt and now - movedAt < BI.STILL and now >= movedAt then return true, movedAt end
    return false, nil
end
-- How fast you go now, in yards a second (nil: the game doesn't say).
function BI.Speed() return ns.going.Speed() end
BI.movedAt = nil   -- (26.53.149: a self-test hasn't just stopped either)
ns:Register("testAside", "just moved", { of = function() return BI end, none = { "movedAt" } })
function BI.Moving()
    local moving
    moving, BI.movedAt = BI.MovingAt(BI.Speed(), BI.movedAt, GetTime())
    return moving
end
-- A step to offer now: nil for one that needs you still while you move (s.still).
function BI.Offer(s)
    if s and s.still and BI.Moving() then return nil end
    return s
end

-- (0.35.588) "If the Well Fed is within 1 minute of expiring and we have another, then we can suggest
-- that as the main option." Pure: is a buff this close to running out? left: seconds (math.huge: never).
BI.REFRESH = 60
function BI.RefreshSoon(left) return type(left) == "number" and left < BI.REFRESH end
-- The item to use now, or nil. items = { { id, sub, name, spell } },
-- active(spell, item) -> bool, weaponSub (main-hand subclass), enchanted (it has one),
-- killing (about to kill a lot: nothing otherwise). Well Fed food first (it
-- lasts longest and you sit to eat, so do it before the quick ones), then
-- the elixir, then the stone.
function BI.Pick(items, active, weaponSub, enchanted, killing)
    if not killing then return nil end
    if not active(WELL_FED) then
        local foods = {}
        for _, it in ipairs(items) do
            if it.sub == FOOD_SUB then foods[#foods + 1] = it end
        end
        local food = BI.BestBuffFood(foods)
        if food then return food end
    end
    for _, it in ipairs(items) do
        if BUFF_SUB[it.sub] and it.spell and not active(it.spell, it) then return it end
    end
    if not enchanted then
        for _, it in ipairs(items) do
            if it.sub == ENHANCE_SUB and BI.FitsWeapon(it.name, weaponSub) then return it end
        end
    end
end

local function instant(id)
    if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(id) end
    if GetItemInfoInstant then return GetItemInfoInstant(id) end
end

local function itemSpell(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return nil end
    local ok, name = pcall(get, id)
    return ok and name or nil
end

-- An item's tooltip text, read once per item: nil until the game has the
-- tooltip, {} on a client that can't read tooltips.
local tips = {}
local function tipLines(id)
    if tips[id] then return tips[id] end
    local T = C_TooltipInfo
    if not (T and T.GetItemByID) then return {} end
    local ok, data = pcall(T.GetItemByID, id)
    if not (ok and data and data.lines and #data.lines > 0) then return nil end
    local lines = {}
    for _, l in ipairs(data.lines) do lines[#lines + 1] = l.leftText end
    tips[id] = lines
    return lines
end

-- (26.52.113) A buff item the game files as something else is told by its own words: "Use: Increases your Agility by 12
-- for 30 min." Call of the Raptor is "Consumable: Other", so nothing ever offered it ("I have a bunch of other buff
-- foods and scrolls in my bag. It's just not saying to use any of this stuff").
-- Pure: a tooltip's lines -> how many minutes its Use raises something you fight or level with, or nil. Under
-- BI.BUFF_MINUTES it's for one fight (a potion's 15 s), not a buff to keep up; a skill (Fishing) isn't one either.
BI.BUFF_MINUTES = 5
local RAISES = { "strength", "agility", "stamina", "intellect", "spirit", "armor", "attack power", "spell power", "spell damage", "healing done",
                 "critical", "chance to hit", "resistance", "maximum health", "maximum mana", "mana every", "mana per", "health every",
                 "all stats", "attributes", "damage", "experience" }
function BI.BuffUse(lines)
    for _, l in ipairs(lines or {}) do
        local low = type(l) == "string" and l:lower():gsub("|4([^:;]+):[^;]*;", "%1") or ""
        local use = low:match("use:%s*(.*)$")
        local at = use and use:find("increase", 1, true)
        if at then
            local n, unit = use:match("for (%d+)%s*(%a+)", at)
            local mins = n and ((unit:find("^min") and tonumber(n)) or (unit:find("^h") and tonumber(n) * 60)) or nil
            if mins and mins >= BI.BUFF_MINUTES then
                for _, w in ipairs(RAISES) do if use:find(w, 1, true) then return mins end end
            end
        end
    end
    return nil
end

-- Is this food the Well Fed kind? (nil until the game has the tooltip)
local function isBuffFood(id)
    local lines = tipLines(id)
    if lines == nil then return nil end
    return BI.IsBuffFood(lines)
end

-- Item names never change: look each one up once (nil until the game has it).
local names = {}
local function nameOf(id)
    local n = names[id]
    if n == nil and A.ItemInfo then
        n = A.ItemInfo(id)
        if n then names[id] = n end
    end
    return n
end

-- Buff items in your bags (usable now). A stone or oil found by its name counts
-- as an item enhancement, whatever the game files it as. Food only when it
-- makes you Well Fed. Kept until your bags change (or an item's details
-- arrive, or you level): the buff steps ask several times a second.
local carriedCache
-- (26.53.194) A food a step of the route hands in isn't offered to eat: 20 Alterac Swiss, bought for the cook (Nav/ShopAhead.lua).
-- Only what you have over that. The lists below are made again when it changes.
local spokenGen
local function spokenMoved()
    ns.shopAhead.Spoken()
    if spokenGen == ns.shopAhead.spokenGen then return false end
    spokenGen = ns.shopAhead.spokenGen
    return true
end
local function carried()
    if spokenMoved() then carriedCache = nil; BI.healAgain = true end
    if carriedCache then return carriedCache end
    local out, seen = {}, {}
    local C = C_Container
    local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
    local itemAt = (C and C.GetContainerItemID) or GetContainerItemID
    if not (slots and itemAt) then return out end
    carriedCache = out
    for bag = 0, 4 do
        for slot = 1, (slots(bag) or 0) do
            local id = itemAt(bag, slot)
            if id and not seen[id] and ns.shopAhead.Bags(id) > 0 then
                seen[id] = true
                local _, _, _, _, _, classID, subID = instant(id)
                local name = nameOf(id)
                local sub = (classID == 0 and (BUFF_SUB[subID] or subID == ENHANCE_SUB)) and subID
                    or (BI.IsWeaponBuff(name) and ENHANCE_SUB)
                    or (classID == 0 and subID == FOOD_SUB and isBuffFood(id) and FOOD_SUB) or nil
                -- (26.52.113: by its own words, whatever the game files it as; it goes on as an elixir does.)
                local minutes = classID == 0 and sub ~= FOOD_SUB and sub ~= ENHANCE_SUB and BI.BuffUse(tipLines(id)) or nil
                if not sub and minutes then sub = 2 end
                if sub and (not A.IsUsableItem or A.IsUsableItem(id)) then
                    local gain = sub == FOOD_SUB and BI.WellFedGain(tipLines(id)) or nil
                    out[#out + 1] = { id = id, sub = sub, name = name, spell = itemSpell(id), gain = gain, minutes = minutes,
                                      gives = gain and ns.xpFood.Read(tipLines(id)) or nil,
                                      rank = gain and rankOf(id) or nil }
                end
            end
        end
    end
    return out
end
carriedForWhy = carried

-- (26.52.4) The Well Fed food Flow's buttons would offer you to eat (the best for your spec, BI.BestBuffFood)
-- is kept (Items/RouteKeep.lua): Flow offered "Eat: Brilliant Smallfish" and Flow Seller sold it.
function BI.FoodPick()
    local foods = {}
    for _, it in ipairs(BI.Agreed(BI.Rescore(carried()))) do
        if it.sub == FOOD_SUB then foods[#foods + 1] = it end
    end
    return BI.BestBuffFood(foods)
end
ns:Register("routeKeep", "eatButton", { wants = function()
    local best = BI.FoodPick()
    if not (best and best.id) or best.xp then return nil end   -- (26.53.190: food that gives XP is kept by its own rule, all of it)
    local RK = ns.routeKeep
    return { { id = best.id, count = RK and RK.FOOD or 20, reason = "the Well Fed food Flow's buttons offer you to eat" } }
end })

-- (26.53.4) In a dungeon or a raid: there's always a fight ahead.
function BI.InDungeon()
    local _, kind = ns.inside.Where()
    return kind == "party" or kind == "raid"
end
-- About to kill a lot: at a kill / loot step, in a dungeon, or just after a fight.
function BI.Killing(ctx, now)
    if IsResting and IsResting() then return false end
    local g = ctx and ctx.goal
    local kind = g and (g.kind or (ns.nav and ns.nav:StopKind(g)))
    if ctx and ctx.at and (kind == "kill" or kind == "collect") then return true end
    if BI.InDungeon() then return true end
    return (now or GetTime()) - lastFight < RECENT_FIGHT
end

local function mainHand()
    local id = GetInventoryItemID and GetInventoryItemID("player", 16)
    if not id then return nil end
    local _, _, _, _, _, classID, subID = instant(id)
    return classID == 2 and subID or nil
end

-- A buff item (stone, oil, elixir, Well Fed food) goes before the rotation's
-- out-of-combat suggestion (a paladin's seal, an aura), or it would only show
-- when the rotation has nothing at all, which for most classes is almost
-- never. Not when an enemy is targeted (the opener first) or you're hurt (the
-- heal first). WoW: Forever hides your health, and testing the hidden value
-- errors (the step then never showed): it goes through ns.api.Safe, and
-- unknown health goes by Flow's own estimate of how hurt you are (hurtHigh).
-- Order 2.5: before bag:learn (3), which isn't urgent and, coming first,
-- would keep this step off the icon.
function BI.WeaponFirst(enemy, health, maxHealth, hurtHigh)
    if enemy then return false end
    health, maxHealth = A.Safe(health), A.Safe(maxHealth)
    if health and maxHealth and maxHealth > 0 then return health > 0.5 * maxHealth end
    return not hurtHigh
end

local function enemyTargeted()
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") or false
end

-- A fight is near: you're about to kill a lot (BI.Killing) or an enemy is
-- targeted. The self button lights up its buff only then.
function BI.FightNear(ctx, now)
    return BI.Killing(ctx, now) or enemyTargeted()
end

-- Does your main hand have a stone or oil on it now? WoW: Forever can hand this back hidden (a secret
-- value): testing one errors, and the step, always run under a pcall, then never showed: no weightstone
-- suggested. Hidden counts as "none known", so the stone is still suggested. has: the game's answer (tests).
function BI.WeaponEnchanted(has)
    if has == nil then
        if not GetWeaponEnchantInfo then return false end
        local ok, h = pcall(GetWeaponEnchantInfo)
        if not ok then return false end
        has = h
    end
    return A.Safe(has) and true or false
end

-- (26.52.113) Is a buff item's buff on you? By the name of what it casts, as before; but the game may call the buff
-- something else, and then the item would be asked for again the moment you used it. So once used it counts as on for as
-- long as its tooltip says, unless its buff has been seen by that name (then the game's own list is the answer).
-- Pure but for `store`: { used = { [spell] = when }, seen = { [spell] = true } }.
BI.itemBuffs = { used = {}, seen = {} }
function BI.ItemBuffOn(it, on, now, store)
    if not it.spell then return true end
    if on then store.seen[it.spell] = true; return true end
    local at = store.used[it.spell]
    return at ~= nil and it.minutes ~= nil and not store.seen[it.spell] and now - at < it.minutes * 60
end
local function itemBuffOn(it)
    local on = A.Buff("player", it.spell)
    return BI.ItemBuffOn(it, on, GetTime(), BI.itemBuffs)
end
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if name then for _, it in ipairs(carriedCache or {}) do if it.minutes and it.spell == name then BI.itemBuffs.used[name] = GetTime() end end end
end)
ns:On("PLAYER_DEAD", function() BI.itemBuffs.used = {} end)   -- (dying takes them off)

-- (26.53.4) One suggestion only. "You can have many different food buffs for different situations ... maybe we only suggest
-- the most recent one that they used ... it's getting a little more complicated than I really wanted it to be."
-- The buff item you used last, if you still carry one and its buff is off; what you used within BI.TOGETHER seconds of it
-- goes with it, one after the other, in the order you used them. What you used longest ago is no guide while the newest
-- may still be on you (BI.STILL_ON). Never used any: the best you carry for your spec (BI.Pick).
-- Pure. items: BI.Pick's; used: { [item id] = time() of its last use }; active(spell, item) -> on?; now: time().
-- -> the item or nil, why in words
BI.TOGETHER = 180
BI.STILL_ON = 1800
-- (26.53.190) Food that gives XP comes first while you level, whatever you used last: an elixir still on, or the last
-- bite of another dish, kept it from being offered for up to half an hour after Well Fed was gone.
function BI.Suggest(items, used, now, active, weaponSub, enchanted)
    if not active(WELL_FED) then
        local foods = {}
        for _, it in ipairs(items) do if it.sub == FOOD_SUB and it.xp then foods[#foods + 1] = it end end
        local food = BI.BestBuffFood(foods)
        if food then return food, "it gives XP, and you aren't Well Fed" end
    end
    local newest
    for _, at in pairs(used or {}) do if not newest or at > newest then newest = at end end
    -- (No use of yours to go by. One on already is enough: never through the elixirs, scrolls and stones in a row.)
    local function best(why)
        local it = BI.Pick(items, active, weaponSub, enchanted, true)
        local one = active(WELL_FED) or enchanted
        for _, o in ipairs(items) do one = one or (BUFF_SUB[o.sub] and o.spell and active(o.spell, o)) end
        if it and one then return nil, why .. ", and one is on" end
        return it, why .. ": the best you carry"
    end
    if not newest then return best("you've used none yet") end
    local have, top = {}, nil
    for _, it in ipairs(items) do
        local at = used[it.id]
        if at then
            have[#have + 1] = it
            if not top or at > top then top = at end
        end
    end
    if top ~= newest and now - newest < BI.STILL_ON then return nil, "the one you used last is gone from your bags, and may be on you still" end
    if not top then return best("none of those you've used is in your bags") end
    table.sort(have, function(a, b) if used[a.id] ~= used[b.id] then return used[a.id] < used[b.id] end return a.id < b.id end)
    for _, it in ipairs(have) do
        if top - used[it.id] <= BI.TOGETHER then
            local on
            if it.sub == FOOD_SUB then on = active(WELL_FED)
            elseif it.sub == ENHANCE_SUB then on = enchanted or not BI.FitsWeapon(it.name, weaponSub)
            else on = not it.spell or active(it.spell, it) end
            if not on then return it, used[it.id] == top and "the one you used last" or "you used it with the one you used last" end
        end
    end
    return nil, "what you used last is on"
end
-- Which one you used, from your bags: an item's own spell went off and one fewer of it is there. ({ [id] = time() },
-- this character's.) Pure but for used: was / is: { [id] = { n, spell } }; cast: { [spell] = when }; at: now.
BI.USE_SECS = 6
function BI.NoteUsed(used, was, is, cast, at, now)
    local id
    for i, w in pairs(was or {}) do
        local n = is[i] and is[i].n or 0
        local c = w.spell and cast[w.spell]
        if n < w.n and c and now - c < BI.USE_SECS then used[i] = at; id = i end
    end
    return id
end
ns:PerCharacter("buffItems")
function BI.UsedNow()
    if not ns.db then return {} end
    ns.db.buffItems = ns.db.buffItems or {}
    ns.db.buffItems.used = ns.db.buffItems.used or {}
    return ns.db.buffItems.used
end
local countsWas, castAt = nil, {}
local function countNow()
    local out = {}
    for _, it in ipairs(carried()) do out[it.id] = { n = A.Count(it.id) or 0, spell = it.spell } end
    return out
end
-- (After the bags' own handler has dropped its list: a frame later.)
ns:On("BAG_UPDATE_DELAYED", function()
    if not ns.perf.After then return end
    ns.perf.After(0.1, function()
        local is = countNow()
        BI.NoteUsed(BI.UsedNow(), countsWas, is, castAt, time(), GetTime())
        countsWas = is
    end)
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not name then return end
    for _, w in pairs(countsWas or {}) do if w.spell == name then castAt[name] = GetTime() return end end
end)
-- For the diagnostics.
function BI.UsedLines()
    local out = {}
    for id, at in pairs(BI.UsedNow()) do out[#out + 1] = { id = id, at = at } end
    table.sort(out, function(a, b) return a.at > b.at end)
    local words = {}
    for i = 1, math.min(4, #out) do words[i] = string.format("%s (%d min ago)", tostring(nameOf(out[i].id) or out[i].id), (time() - out[i].at) / 60) end
    return { "  buff items you used last: " .. (#words > 0 and table.concat(words, ", ") or "none seen yet") .. "; now: " .. tostring(BI.suggestWhy or "not asked yet") }
end

-- (26.52.113) What you carry a buff item for and don't have on: one of each kind, so six scrolls aren't six reminders:
-- the Well Fed food, the first elixir, scroll or other buff item (more: how many others wait), a stone for the weapon.
-- For the diagnostics (BuffWatch.lua); what the button offers is one of them, BI.Suggest's.
-- Pure: items as BI.Pick's; on(it) -> bool; fed, enchanted: those two are on. -> { { kind, it, more } }
function BI.MissingOf(items, on, fed, weaponSub, enchanted)
    local out, foods, first, more, stone = {}, {}, nil, 0, nil
    for _, it in ipairs(items or {}) do
        if it.sub == FOOD_SUB then foods[#foods + 1] = it
        elseif it.sub == ENHANCE_SUB then
            if not (stone or enchanted) and BI.FitsWeapon(it.name, weaponSub) then stone = it end
        elseif BUFF_SUB[it.sub] and it.spell and not on(it) then
            if first then more = more + 1 else first = it end
        end
    end
    local food = not fed and BI.BestBuffFood(foods) or nil
    if food then out[#out + 1] = { kind = "food", it = food, more = 0 } end
    if first then out[#out + 1] = { kind = "item", it = first, more = more } end
    if stone then out[#out + 1] = { kind = "weapon", it = stone, more = 0 } end
    return out
end
function BI.Missing()
    local items = BI.Agreed(BI.Rescore(carried()))
    if #items == 0 then return {} end
    local on, left = A.Buff("player", WELL_FED)
    return BI.MissingOf(items, itemBuffOn, on and not BI.RefreshSoon(left), mainHand(), BI.WeaponEnchanted()), on and left or nil
end

-- The buff item step. preview: also when no fight is near (the self button
-- shows the next one, faded, so you can pick your moment); the step then has
-- soon = true. Without preview, nothing until you're about to fight, so the
-- bags aren't read ten times a second for nothing.
-- (26.53.4) Which one: BI.Suggest, one at a time by what you used last.
function BI.ItemStep(ctx, preview)
    if UnitIsDeadOrGhost("player") or (not preview and IsResting and IsResting()) then return nil end
    if ctx and ctx.fishing then return nil end
    -- (26.53.315) You're eating: none of it (Well Fed comes after ten seconds, and another bite eats another one; an elixir
    -- stands you up). Only drinking: the food goes with it.
    local eating, drinking = ns.meal.Now()
    if eating then return nil end
    local killing = BI.Killing(ctx)
    if not killing and not preview then return nil end
    local items = BI.Agreed(BI.Rescore(carried()))
    if BI.Moving() then   -- (26.52.25: a stone or an elixir can go on as you run; food can't)
        local quick = {}
        for _, it in ipairs(items) do if it.sub ~= FOOD_SUB then quick[#quick + 1] = it end end
        items = quick
    end
    if drinking then
        local foods = {}
        for _, it in ipairs(items) do if it.sub == FOOD_SUB then foods[#foods + 1] = it end end
        items = foods
    end
    if #items == 0 then return nil end
    local enchanted = BI.WeaponEnchanted()
    -- (0.35.588: Well Fed with under a minute left counts as gone, so its food comes up before it runs out.)
    local function active(spell, item)
        if item then return itemBuffOn(item) end
        local on, left = A.Buff("player", spell)
        if spell == WELL_FED and on and BI.RefreshSoon(left) then return false end
        return on
    end
    local it
    it, BI.suggestWhy = BI.Suggest(items, BI.UsedNow(), time(), active, mainHand(), enchanted)
    if not it then return nil end
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.id)) or (GetItemIcon and GetItemIcon(it.id))
    local weapon, food = it.sub == ENHANCE_SUB, it.sub == FOOD_SUB
    local why = killing and "You're killing here" or "Next time you fight"
    return { type = "item", item = "item:" .. it.id, icon = icon,
             targetSlot = weapon and 16 or nil, soon = not killing or nil, wellFed = food or nil, still = food or nil,
             withMeal = drinking or nil,
             urgent = BI.ItemUrgent(food, BI.WeaponFirst(enemyTargeted(), UnitHealth("player"), UnitHealthMax("player"),
                 ns.rotation and (ns.rotation.hurt or 0) >= ns.rotation.HURT.outStart)),
             label = (weapon and "Put on your weapon: " or food and "Eat: " or "Use: ") .. (it.name or "buff item"),
             reason = weapon and (why .. ": your weapon has no stone or oil on it")
                 or food and (why .. ": you aren't Well Fed" .. (it.xp and " (" .. ns.xpFood.Words(it.xp) .. ")" or ""))
                 or (why .. ": that buff isn't on") }
end

ns:Register("action", "buff:item", { order = 2.5, job = "buffs", get = function(ctx) return BI.ItemStep(ctx, false) end })

-- The buff items you carry whose buff is on now, each with its time left:
-- { { step, left } }. A stone or oil: the time left on your weapon; food:
-- Well Fed; an elixir, scroll or flask: its buff. The self button shows the
-- one running out first when nothing is due.
function BI.UpcomingItems()
    if UnitIsDeadOrGhost("player") then return {} end
    local out = {}
    local has, mhExp
    if GetWeaponEnchantInfo then has, mhExp = GetWeaponEnchantInfo() end
    has, mhExp = A.Safe(has), A.Safe(mhExp)
    local sub = mainHand()
    for _, it in ipairs(carried()) do
        local left, weapon, food
        if it.sub == ENHANCE_SUB then
            weapon = true
            if has and mhExp and BI.FitsWeapon(it.name, sub) then left = mhExp / 1000 end
        elseif it.sub == FOOD_SUB then
            food = true
            local on, l = A.Buff("player", WELL_FED)
            if on then left = l end
        elseif it.spell then
            local on, l = A.Buff("player", it.spell)
            if on then left = l end
        end
        if left then
            local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.id)) or (GetItemIcon and GetItemIcon(it.id))
            out[#out + 1] = { left = left, step = { type = "item", item = "item:" .. it.id, icon = icon,
                targetSlot = weapon and 16 or nil, still = food or nil,
                label = (weapon and "Put on your weapon: " or food and "Eat: " or "Use: ") .. (it.name or "buff item"),
                reason = weapon and "Your weapon's stone or oil is still on: renew it when you choose"
                    or food and "Still Well Fed: eat again when you choose"
                    or "That buff is still on: renew it when you choose" } }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Bag helpers (camp objects and healing items)
-------------------------------------------------------------------------------

local function eachBagItem(fn)
    local C = C_Container
    local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
    local itemAt = (C and C.GetContainerItemID) or GetContainerItemID
    if not (slots and itemAt) then return end
    local seen = {}
    for bag = 0, 4 do
        for slot = 1, (slots(bag) or 0) do
            local id = itemAt(bag, slot)
            if id and not seen[id] then seen[id] = true; fn(id) end
        end
    end
end

-- Usable now and off its cooldown.
local function itemReady(id)
    if A.IsUsableItem and not A.IsUsableItem(id) then return false end
    local cd = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if cd then
        local ok, start, dur = pcall(cd, id)
        start, dur = ok and A.Safe(start), ok and A.Safe(dur)
        if start and dur and start > 0 and dur > 1.5 then return false end
    end
    return true
end

local function itemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
end

-- Your bag items by name (cleared when your bags change).
local bagNames
local function bagByName()
    if bagNames then return bagNames end
    local out, complete = {}, true
    eachBagItem(function(id)
        local n = nameOf(id)
        if n then out[n] = id else complete = false end
    end)
    if complete then bagNames = out end
    return out
end

-------------------------------------------------------------------------------
-- Campfires
-------------------------------------------------------------------------------

-- WoW: Forever's camps. Near a lit campfire (yours or another player's) you
-- get "Campfire Nearby"; sit there for a minute ("Welcoming Campfire" counts
-- it down) and the camp's buffs land as "Camp Benefits". Camp objects (a
-- tent, a lute, a mana well...) placed by the fire add to those buffs.
-- So, near a fire: while the minute runs, wait (a press would stand you
-- up); else place a camp object you carry that's ready; then, without the
-- buffs (or right after placing one, so the buffs include it), sit.
-- nearby, benefits, timer: are those auras on you; kit: an object to place;
-- fresh: you just placed one.
local CAMP_NEARBY, CAMP_BENEFITS, CAMP_TIMER = "Campfire Nearby", "Camp Benefits", "Welcoming Campfire"
local CAMP_ICON = "Interface\\Icons\\Spell_Fire_Fire"
function BI.CampStep(nearby, benefits, timer, kit, fresh)
    if not nearby then return nil end
    if timer then return "wait" end
    if kit then return "place" end
    if benefits and not fresh then return nil end
    return "sit"
end

-- WoW: Forever's camp objects, by name: a spell you know or an item you carry.
BI.CAMP_KITS = { "Camp Tent", "Mana Well", "Sharpening Wheel", "Enchanted Lute", "First Aid Kit",
                 "Fish Bowl", "Incense Candle", "Lodestone", "Camp Chair", "Faction Banner", "Cookie's Feast" }
-- (These names are the ones the camp objects had when this was written; the
-- game gives addons no list of them. /flow log shows what Flow saw by a fire.)
local CAMP_SAME = 60       -- away from the fire this long: the next fire is another camp
local PARTY_FRESH = 120    -- a party member's list counts for 2 minutes
local placed = {}          -- kit name -> the camp visit you placed it in
local visit, lastNear = 0, nil   -- which camp visit this is; GetTime() last by a fire

-- The game doesn't say which camp a fire is, or how long an object stays
-- up. So "placed" means only: you placed it during this visit to a fire.
-- Leave for a minute and it's a new visit; from then on the object's own
-- cooldown (as the game reports it) decides whether it's offered again.
function BI.CampVisit(n, lastNearAt, now)
    if not lastNearAt or now - lastNearAt > CAMP_SAME then return n + 1 end
    return n
end

-- One camp object, for you: "placed" (by you, this visit), "ready" (you
-- have it and can place it now), "notready" (you have it: cooldown or not
-- usable), nil (you don't have it).
function BI.KitState(placedHere, have, ready)
    if not have then return nil end
    if placedHere then return "placed" end
    return ready and "ready" or "notready"
end
local KIT_WORD = { placed = "placed", ready = "ready", notready = "not ready" }
function BI.KitStateText(states)
    local parts = {}
    for _, s in ipairs(states or {}) do parts[#parts + 1] = s.name .. " (" .. (KIT_WORD[s.state] or "?") .. ")" end
    return #parts > 0 and table.concat(parts, ", ") or nil
end
local castNames = {}       -- the spell an item casts -> its kit name
local fresh, freshTimer    -- GetTime() you last placed one; its minute seen
local isKit = {}
for _, k in ipairs(BI.CAMP_KITS) do isKit[k] = true end

-- The camp objects you could place now: { name, spell } or { name, item, id }.
-- Second return: every camp object you have, with its state (KitState).
function BI.CampKits()
    local out, states, bag = {}, {}, nil
    local E = ns.rotation
    for _, kit in ipairs(BI.CAMP_KITS) do
        local here = placed[kit] == visit
        local known = E and E.Knows and E:Knows(kit)
        local ready, entry
        if E and E:Ready(kit) then
            ready, entry = true, { name = kit, spell = kit }
        elseif not known then
            bag = bag or bagByName()
            local id = bag[kit]
            if id then
                known = true
                castNames[itemSpell(id) or kit] = kit
                if itemReady(id) then ready, entry = true, { name = kit, item = "item:" .. id, id = id } end
            end
        end
        local state = BI.KitState(here, known or ready, ready)
        if state then states[#states + 1] = { name = kit, state = state } end
        if state == "ready" then out[#out + 1] = entry end
    end
    return out, states
end

-- What your party can add, from the lists their Flow sends:
-- entries = { [sender] = { kits = {names}, at = time } }. "Mia: Camp Tent; ..."
-- roster (optional) = your party now: { { name, near } }, near = true (in
-- range of you), false (not), nil (the game won't say). With it: people who
-- left are dropped, someone out of range isn't counted for this camp, and
-- the second return lists the rest: "Bob: elsewhere; Cid: unknown" (no fresh
-- list means unknown, not "has nothing").
local function short(name) return (tostring(name):gsub("%-.*$", "")) end
function BI.PartyKitText(entries, now, roster)
    local near, inParty
    if roster then
        near, inParty = {}, {}
        for _, m in ipairs(roster) do inParty[short(m.name)] = true; near[short(m.name)] = m.near end
    end
    local who, far, seen = {}, {}, {}
    for name, e in pairs(entries or {}) do
        local s = short(name)
        if e.at and now - e.at < PARTY_FRESH and e.kits and (not roster or inParty[s]) then
            seen[s] = true
            if roster and near[s] == false then far[#far + 1] = s .. ": elsewhere"
            elseif #e.kits > 0 then who[#who + 1] = name end
        end
    end
    for _, m in ipairs(roster or {}) do
        local s = short(m.name)
        if not seen[s] then far[#far + 1] = s .. ": unknown" end
    end
    table.sort(who); table.sort(far)
    local parts = {}
    for _, name in ipairs(who) do
        local s = short(name)
        parts[#parts + 1] = s .. (roster and near[s] == nil and " (place unknown)" or "") .. ": " .. table.concat(entries[name].kits, ", ")
    end
    return #parts > 0 and table.concat(parts, "; ") or nil, #far > 0 and table.concat(far, "; ") or nil
end

-- Your group now (not you): { { name, near } }. near: the game's own range
-- check on a group member (about 40 yards), nil when it gives no answer. In
-- a raid, every raid member (party1-4 is only your own subgroup), so the
-- camp lists of the others aren't dropped. Values the game hides count as
-- unknown (ns.api.Safe).
function BI.PartyRoster()
    local out = {}
    local raid = IsInRaid and IsInRaid()
    local n = raid and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
    for i = 1, n do
        local unit = (raid and "raid" or "party") .. i
        local me = A.Safe(UnitIsUnit and UnitIsUnit(unit, "player"))
        local name = not me and A.Safe(UnitExists and UnitExists(unit)) and A.Safe(UnitName(unit))
        if name then
            local near
            if UnitInRange then
                local ok, inRange, checked = pcall(UnitInRange, unit)
                inRange, checked = ok and A.Safe(inRange), ok and A.Safe(checked)
                if checked then near = inRange and true or false end
            end
            out[#out + 1] = { name = name, near = near }
        end
    end
    return out
end

-- Lists from people no longer in your party are dropped.
function BI.PruneParty(entries, roster)
    local keep = {}
    for _, m in ipairs(roster or {}) do keep[short(m.name)] = true end
    for name in pairs(entries) do
        if not keep[short(name)] then entries[name] = nil end
    end
    return entries
end

-- Party members running Flow: each tells the group which camp objects it
-- could place (only while by a fire, at most every 30 s unless it changed).
local partyKits = {}
local lastShare, lastShareText = -999, nil
local function shareKits(kits, now)
    local P = ns.party
    if not (P and P.Send and P.InGroup and P:InGroup()) then return end
    local names = {}
    for _, k in ipairs(kits) do names[#names + 1] = k.name end
    local text = table.concat(names, ",")
    if text == lastShareText and now - lastShare < 30 then return end
    lastShare, lastShareText = now, text
    P.Send("K|" .. text)
end

ns:On("BAG_UPDATE_DELAYED", function() bagNames, carriedCache = nil, nil end)
ns:On("PLAYER_LEVEL_UP", function() carriedCache = nil end)

ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not name then return end
    local kit = castNames[name] or (isKit[name] and name)
    if kit then
        placed[kit], fresh, freshTimer = visit, GetTime(), nil
        lastShareText = nil   -- tell the group at once
        ns:Log("camp", string.format("placed %s (spell %s, id %s), camp visit %d", kit, name, tostring(A.Safe(spellID)), visit))
    end
end)
ns:On("GROUP_ROSTER_UPDATE", function() BI.PruneParty(partyKits, BI.PartyRoster()) end)

-- A bandage is a channel named "First Aid". The First Aid profession window
-- is opened by a spell of the same name, but that's no channel, so it no
-- longer counts as bandaging (it used to skip the bandage step for a minute).
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
    if unit ~= "player" then return end
    if ns.rotation.IsBandage(A.SpellInfo(A.Safe(spellID) or 0)) then BI.bandagedAt = GetTime() end
end)

-- A party member's "K|Camp Tent,Enchanted Lute": only camp object names
-- Flow knows are kept (it's shown in your tooltip), each once.
function BI.ParseKits(rest)
    local kits, seen = {}, {}
    for n in tostring(rest or ""):gmatch("[^,]+") do
        n = n:match("^%s*(.-)%s*$")
        if isKit[n] and not seen[n] then seen[n] = true; kits[#kits + 1] = n end
    end
    return kits
end
ns:OnLoad(function()
    local P = ns.party
    if not (P and P.handlers) then return end
    P.handlers.K = function(sender, rest)
        local short = (Ambiguate and Ambiguate(sender, "short")) or sender
        if short == UnitName("player") then return end
        local kits = BI.ParseKits(rest)
        partyKits[short] = { kits = kits, at = GetTime(), text = table.concat(kits, ", ") }
    end
end)

-- By a fire: a status icon above Flow's key when your group could add camp
-- objects (hover: who has what).
-- mine (optional) = your own objects' states (CampKits' second return).
function BI.PartyKitStatus(entries, now, roster, mine)
    local text, rest = BI.PartyKitText(entries, now, roster)
    if not text then return nil end
    local n = 0
    for _ in text:gmatch("[^;,]+") do n = n + 1 end
    local tip = "Near you, your group says it can place: " .. text
    if rest then tip = tip .. "\nNot counted: " .. rest end
    local own = BI.KitStateText(mine)
    if own then tip = tip .. "\nYours: " .. own end
    return { icon = CAMP_ICON, text = tostring(n), color = { 0.35, 0.75, 1.0 }, tip = tip }
end
ns:Register("status", "camp", { order = 30, get = function()
    if not A.Buff("player", CAMP_NEARBY) then return nil end
    local _, mine = BI.CampKits()
    return BI.PartyKitStatus(partyKits, GetTime(), BI.PartyRoster(), mine)
end })

-- At a campfire: place your camp objects, then sit for the buffs (after the
-- buff items: eating sits you down too, and an elixir would stand you up).
-- The key is bound to the game's Sit/Stand while sitting is the step.
ns:Register("action", "buff:camp", { order = 2.6, job = "rest", get = function(ctx)
    -- Off unless ticked (0.35.201): "it is kind of annoying constantly being
    -- told to sit next to a fire, the buff isn't worth it".
    if ns.db.rotation.campSit ~= true then return nil end
    if UnitIsDeadOrGhost("player") or UnitAffectingCombat("player") then return nil end
    if (ctx and ctx.fishing) or ns.going.Mounted() then return nil end
    if not A.Buff("player", CAMP_NEARBY) then return nil end
    local now = GetTime()
    local v = BI.CampVisit(visit, lastNear, now)
    lastNear = now
    local timer = A.Buff("player", CAMP_TIMER)
    if v ~= visit then
        visit = v
        local _, st = BI.CampKits()
        ns:Log("camp", string.format("by a fire (visit %d): benefits %s, minute running %s; yours: %s", visit,
            tostring(A.Buff("player", CAMP_BENEFITS) and true or false), tostring(timer and true or false),
            BI.KitStateText(st) or "no camp objects found by name"))
    end
    -- Just placed one: sit again for its buffs, until that minute is over.
    if fresh then
        if timer then freshTimer = true
        elseif freshTimer or now - fresh > PARTY_FRESH then fresh, freshTimer = nil, nil end
    end
    local kits = ns.db.rotation.campKits ~= false and BI.CampKits() or {}
    shareKits(kits, now)
    local step = BI.CampStep(true, A.Buff("player", CAMP_BENEFITS), timer, kits[1], fresh)
    if not step then return nil end
    if step ~= "wait" and ns.meal.Any() then return nil end   -- (26.53.315: you sit already, and placing one stands you up)
    if step ~= "place" and BI.Moving() then return nil end   -- (26.52.25: nobody sits on the run)
    local others = BI.PartyKitText(partyKits, now, BI.PartyRoster())
    local group = others and (". Near you, your group says it can place: " .. others) or ""
    -- Sitting and waiting are urgent: otherwise the rotation's own
    -- suggestion (a seal, a bandage) takes the key, and pressing it stands
    -- you up and loses the minute.
    if step == "wait" then
        return { type = "wait", urgent = true, icon = CAMP_ICON, label = "Stay sitting: the camp buffs come after a minute",
                 reason = "You're by a campfire and its minute is counting down" .. group }
    end
    if step == "place" then
        local k = kits[1]
        local a = { label = "Place your " .. k.name .. " at the camp",
                    reason = "You're by a campfire: your " .. k.name .. " adds to its buffs" .. group }
        if k.spell then
            a.type, a.spell, a.unit = "spell", k.spell, "player"
            a.icon = select(2, A.SpellInfo(k.spell)) or CAMP_ICON
        else
            a.type, a.item, a.icon = "item", k.item, itemIcon(k.id) or CAMP_ICON
        end
        return a
    end
    return { type = "sit", urgent = true, icon = CAMP_ICON, label = "Sit by the campfire (1 min) for the camp buffs",
             reason = (fresh and "You placed a camp object: sit again so the buffs include it"
                 or "You're by a campfire and don't have its buffs") .. group }
end })

-------------------------------------------------------------------------------
-- Healing items: healthstones, healing potions, bandages, food
-------------------------------------------------------------------------------

local POTION_SUB, BANDAGE_SUB = 1, 7
BI.RECENTLY_BANDAGED = "Recently Bandaged"
local BANDAGE_DEBUFF = 60

-- What a bag item is for healing: "healthstone", "potion", "bandage",
-- "food" or nil. lines = its tooltip text (food: only the kind that heals).
-- Healing and Well Fed are separate things a food can do: the second return
-- is true for food that also makes you Well Fed (eaten to heal only when
-- there's no plain food, and only if you allow it).
function BI.HealKind(name, classID, subID, lines, spell)
    name = name or ""
    if name:find("Healthstone") then return "healthstone" end
    if name:find("Healing Potion") or (classID == 0 and subID == POTION_SUB and name:find("Healing")) then return "potion" end
    if name:find("Bandage") or (classID == 0 and subID == BANDAGE_SUB) then return "bandage" end
    if classID == 0 and subID == FOOD_SUB and lines then
        local mana = false
        for _, l in ipairs(lines) do
            local low = type(l) == "string" and l:lower() or ""
            if low:find("health", 1, true) then return "food", BI.IsBuffFood(lines) and true or false end
            -- ("Restores 151 mana over 21 sec.", "Restores 4% of your mana per second": any wording.)
            if low:find("mana", 1, true) and (low:find("restore", 1, true) or low:find("regenerat", 1, true)) then mana = true end
        end
        -- Water and the like: drink. (spell: what using it casts; "Drink" says so too,
        -- where the tooltip is worded some other way.)
        if mana or spell == "Drink" then return "drink", false end
    end
    return nil
end

-- The healing items in your bags: { id, kind, name, rank } (cleared when
-- your bags change; not kept while the game is still loading a name).
local healCache
local function healItems()
    carried()   -- (it asks whether what's spoken for has changed)
    if BI.healAgain then healCache, BI.healAgain = nil, nil end
    if healCache then return healCache end
    local out, complete = {}, true
    eachBagItem(function(id)
        local _, _, _, _, _, classID, subID = instant(id)
        if classID ~= 0 or ns.shopAhead.Bags(id) <= 0 then return end
        local name = nameOf(id)
        if not name then complete = false return end
        local lines
        if subID == FOOD_SUB then
            lines = tipLines(id)
            if lines == nil then complete = false end
        end
        local spell
        if subID == FOOD_SUB then
            local okS, s = pcall((C_Item and C_Item.GetItemSpell) or GetItemSpell or function() end, id)
            spell = okS and type(s) == "string" and s or nil
        end
        local kind, buff = BI.HealKind(name, classID, subID, lines, spell)
        if kind then
            out[#out + 1] = { id = id, kind = kind, name = name, rank = rankOf(id), buff = buff or nil, spell = spell,
                              gain = buff and BI.WellFedGain(lines) or nil, gives = buff and ns.xpFood.Read(lines) or nil }
        end
    end)
    if complete then healCache = out end
    return out
end
-- (26.53.315) What the food and drink you carry cast when used, in your game's language: { [spell] = "food" | "drink" }
-- (Meal.lua). Kept a while after the last of one is gone from your bags: the cast is told of after it.
local mealSpells, mealOf = {}, nil
function BI.MealSpells()
    local items = healItems()
    if mealOf ~= items then
        mealOf = items
        for _, it in ipairs(items) do if it.spell and (it.kind == "food" or it.kind == "drink") then mealSpells[it.spell] = it.kind end end
        for _, it in ipairs(carried()) do if it.sub == FOOD_SUB and it.spell then mealSpells[it.spell] = "food" end end
    end
    return mealSpells
end
ns:On("BAG_UPDATE_DELAYED", function() healCache = nil end)
ns:On("GET_ITEM_INFO_RECEIVED", function() healCache, bagNames, carriedCache = nil, nil, nil end)

-- The item of this kind to use: the highest rank, or the lowest with
-- lowFirst. ready(id, kind) -> bool (nil: all count).
function BI.PickKind(items, kind, lowFirst, ready)
    local best
    for _, it in ipairs(items or {}) do
        if it.kind == kind and (not ready or ready(it.id, kind)) then
            if not best or (lowFirst and it.rank < best.rank) or (not lowFirst and it.rank > best.rank) then best = it end
        end
    end
    return best
end

-- In a fight: a healthstone first (it costs nothing), then a potion.
function BI.PickEmergency(items, ready)
    return BI.PickKind(items, "healthstone", false, ready) or BI.PickKind(items, "potion", false, ready)
end

-- After a fight: your order of recovery steps. str = "bandage,food,heal"
-- (Saved in ns.db.rotation.recoverOrder); unknown words dropped, missing
-- steps added at the end.
BI.RECOVER_STEPS = { "bandage", "food", "heal" }
BI.RECOVER_NAMES = { bandage = "Bandage", food = "Food", heal = "Heal spell" }
function BI.Order(str)
    local out, seen = {}, {}
    for w in tostring(str or ""):gmatch("[^,%s]+") do
        if BI.RECOVER_NAMES[w] and not seen[w] then seen[w] = true; out[#out + 1] = w end
    end
    for _, w in ipairs(BI.RECOVER_STEPS) do
        if not seen[w] then out[#out + 1] = w end
    end
    return out
end

-- "Recently Bandaged" on you: no bandage for a minute.
local function bandaged()
    if BI.bandagedAt and GetTime() - BI.bandagedAt < BANDAGE_DEBUFF then return true end
    local U = C_UnitAuras
    if not (U and U.GetAuraDataByIndex) then return false end
    for i = 1, 40 do
        local ok, a = pcall(U.GetAuraDataByIndex, "player", i, "HARMFUL")
        if not (ok and a) then break end
        if A.Safe(a.name) == BI.RECENTLY_BANDAGED then return true end
    end
    return false
end

BI.HealItems, BI.BagByName, BI.ItemReady, BI.Bandaged = healItems, bagByName, itemReady, bandaged   -- (PotionNow.lua)

local function useStep(it, kind, label, reason, unit)
    return { type = "item", item = "item:" .. it.id, icon = itemIcon(it.id), kind = kind,
             unit = unit, label = label, reason = reason }
end

-- Only one you can press in a fight: on your bars, or the one Alt + your key
-- is set to. (The key itself is locked to its spell, so a healthstone you
-- can't press anywhere is advice you can't act on.)
local function readyToPress(id, kind)
    if not itemReady(id) or ns.potionNow.Cooling(kind) then return false end   -- (one you just drank: PotionNow.lua)
    if not ns.ItemOnBar or ns.ItemOnBar(id) then return true end
    local C = ns.cast
    if C ~= nil and C.EmergencyItem ~= nil and C:EmergencyItem() == "item:" .. id then return true end
    -- (Or Alt + your second key: CareKeys.lua; or a press of your Heal button: EmergencyHeals.lua.)
    local K = ns.careKeys
    return (K ~= nil and K.Holds ~= nil and K.Holds("item:" .. id)) or ns.emergencyHeals.PressOf("item:" .. id) ~= nil
end

-- The healthstone (else healing potion) you carry, usable right now or not:
-- what Alt + your key is set to before a fight.
function BI.EmergencyCarry() return BI.PickEmergency(healItems()) end
function BI.Carry(kind) return BI.PickKind(healItems(), kind) end   -- (26.52.117: "healthstone", "potion" or "bandage", the best)

-- How to press it: Alt + your key when that's the item set on it, else from
-- your bar or bag (the key itself can't change in a fight).
function BI.EmergencyHow(item, altItem, altKey)
    if altItem and altKey and item == altItem then return "press " .. altKey end
    return "press it on your bar or in your bag: the key is locked in a fight"
end

-- why: "several" (PotionNow.lua: several on you, and the heal shown wasn't cast), else low health.
function BI.EmergencyStep(why)
    local it = BI.PickEmergency(healItems(), readyToPress)
    if not it then return nil end
    local C = ns.cast
    local first = C and C.Keys and C:Keys()[1]
    local altKey = first and C.ItemKeyFor and C.ItemKeyFor(first) or nil
    local how = BI.EmergencyHow("item:" .. it.id, C and C.EmergencyItem and C:EmergencyItem(), altKey and ns.keyNames.Short(altKey))
    local K = ns.careKeys
    if K and K.Holds and K.Holds("item:" .. it.id) and K.PressFor then
        how = "press " .. (K.PressFor({ item = "item:" .. it.id }, true) or "Alt + your second key")
    end
    local press = ns.emergencyHeals.PressOf("item:" .. it.id)
    if press then how = "press " .. press end
    return useStep(it, "emergency", it.kind == "healthstone" and "Healthstone!" or "Healing potion!",
        (why == "several" and "Several on you: " or "Low health: ") .. "use your " .. it.name .. " now (" .. how .. "). It goes off at once"
        .. (ns.emergencyHeals.HasForms() and A.Form() and " and you stay in " .. A.Form() or ""))
end

-- How much a bandage heals: its tooltip ("Heals 66 damage over 6 sec."),
-- else the usual amount for its name. nil when Flow can't tell.
BI.BANDAGE_HEALS = {
    ["Linen Bandage"] = 66, ["Heavy Linen Bandage"] = 114, ["Wool Bandage"] = 161,
    ["Heavy Wool Bandage"] = 301, ["Silk Bandage"] = 400, ["Heavy Silk Bandage"] = 640,
    ["Mageweave Bandage"] = 800, ["Heavy Mageweave Bandage"] = 1104,
    ["Runecloth Bandage"] = 1360, ["Heavy Runecloth Bandage"] = 2000,
}
function BI.BandageHeal(name, lines)
    for _, l in ipairs(lines or {}) do
        local n = tostring(l):match("[Hh]eals (%d+) damage")
        if n then return tonumber(n) end
    end
    return name and BI.BANDAGE_HEALS[name] or nil
end

-- The bandage to use. You missing `missing` health (nil: Flow can't tell):
-- the smallest that fills you (a big one on a scratch wastes most of it),
-- else the biggest. lowFirst (your choice, right-click the key): lowest.
function BI.PickBandage(items, missing, lowFirst, ready, healOf)
    if lowFirst or not missing then return BI.PickKind(items, "bandage", lowFirst, ready) end
    local fills, biggest, fillsHeal, bigHeal
    for _, it in ipairs(items or {}) do
        if it.kind == "bandage" and (not ready or ready(it.id)) then
            local h = healOf(it) or 0
            if h >= missing and (not fills or h < fillsHeal) then fills, fillsHeal = it, h end
            if not biggest or h > bigHeal then biggest, bigHeal = it, h end
        end
    end
    return fills or biggest
end

-- Health you're missing: exact when the game shows it; else Flow's estimate
-- of how hurt you are (E.hurt, out of E.HURT.max) of your maximum health;
-- nil when the maximum is hidden too.
function BI.MissingHealth(hp, maxHp, hurt, hurtMax)
    hp, maxHp = A.Safe(hp), A.Safe(maxHp)
    if not (maxHp and maxHp > 0) then return nil end
    if hp then return math.max(0, maxHp - hp) end
    if not (hurt and hurtMax and hurtMax > 0) then return nil end
    return maxHp * math.min(1, math.max(0, hurt) / hurtMax)
end

-- The most one of your bandages heals right now (nil: none you can use, or
-- you've bandaged too recently).
function BI.BestBandage()
    if bandaged() then return nil end
    local best
    for _, it in ipairs(healItems()) do
        if it.kind == "bandage" and itemReady(it.id) then
            local h = BI.BandageHeal(it.name, tipLines(it.id)) or 0
            if not best or h > best then best = h end
        end
    end
    return best
end

function BI.BandageStep(lowFirst)
    if bandaged() then return nil end
    local E = ns.rotation
    local missing = BI.MissingHealth(UnitHealth("player"), UnitHealthMax("player"), E and E.hurt, E and E.HURT.max)
    local it = BI.PickBandage(healItems(), missing, lowFirst, itemReady,
        function(x) return BI.BandageHeal(x.name, tipLines(x.id)) end)
    if not it then return nil end
    local s = useStep(it, "heal", "Bandage: " .. it.name,
        "Hurt after your fight: bandage up (stand still while it heals)"
            .. (missing and not lowFirst and string.format("; the smallest that fills about %d missing health", math.floor(missing + 0.5)) or ""),
        "player")
    s.bandage = true   -- (the self button eats Well Fed food before it: BB.Pick)
    s.still = true     -- (not while you move: BI.Offer)
    return s
end

-- The food to heal with: plain food first (best rank); food that also makes
-- you Well Fed only when there's no plain food and buffFood allows it.
-- preferBuff: you're about to fight a lot and aren't Well Fed, so food that
-- heals AND makes you Well Fed comes first: one meal does both.
-- (26.53.190) Food that gives XP (it.xp) is the last eaten only to heal.
function BI.PickFood(items, buffFood, ready, preferBuff)
    local plain, buff, stats = {}, {}, {}
    for _, it in ipairs(items or {}) do
        if it.kind == "food" then
            local t = it.buff and buff or plain; t[#t + 1] = it
            if it.buff and not it.xp then stats[#stats + 1] = it end
        end
    end
    if buffFood and preferBuff then
        local b = BI.BestBuffFood(buff, ready)
        if b then return b end
    end
    return BI.PickKind(plain, "food", false, ready)
        or (buffFood and (BI.PickKind(stats, "food", false, ready) or BI.PickKind(buff, "food", false, ready))) or nil
end

function BI.FoodStep(buffFood, preferBuff)
    local it = BI.PickFood(BI.Agreed(BI.Rescore(healItems())), buffFood, itemReady, preferBuff)
    if not it then return nil end
    local s = useStep(it, "heal", "Eat: " .. it.name, "Hurt after your fight: eat to heal up"
        .. (it.buff and preferBuff and " (and Well Fed for the fights ahead)" or ""))
    s.wellFed = it.buff and true or nil   -- (the button counts down to Well Fed: Engine.lua)
    s.food = true   -- (0.35.837: the drink goes right after it, BB.WithDrink)
    s.still = true  -- (not while you move: BI.Offer)
    return s
end

-- The drink Flow would use (its name), or nil: for /flow rot why.
function BI.DrinkItem()
    local it = BI.PickKind(healItems(), "drink", false, nil)
    return it and it.name or nil
end

-- Out of mana after a fight: your best drink (water and the like).
function BI.DrinkStep()
    local it = BI.PickKind(healItems(), "drink", false, itemReady)
    if not it then return nil end
    local s = useStep(it, "heal", "Drink: " .. it.name, "Low on mana: drink before the next pull (you can eat at the same time)")
    s.still, s.drink = true, true
    return s
end

-- (26.52.57: the Rest job's options in Flow Buttons; it was the first part of a right-click on the Flow key.)
-- What a Rest button does after a fight, and when to use items. Saved in ns.db.rotation; everything on unless
-- turned off.
local ORDERS = {
    { "bandage", "food", "heal" }, { "bandage", "heal", "food" }, { "food", "bandage", "heal" },
    { "food", "heal", "bandage" }, { "heal", "bandage", "food" }, { "heal", "food", "bandage" },
}
-- A tick for one of ns.db.rotation's switches that are on unless turned off.
function BI.Toggle(text, key, tip)
    local r = ns.db.rotation
    return { text = text, tip = tip, checked = r[key] ~= false, func = function() r[key] = (r[key] == false) end }
end
-- Pure: an order in words: "Food, Bandage, Heal spell".
function BI.OrderWords(order)
    local names = {}
    for i, w in ipairs(order) do names[i] = BI.RECOVER_NAMES[w] or w end
    return table.concat(names, ", ")
end
function BI.OrderItems()
    local r = ns.db.rotation
    local cur = table.concat(BI.Order(r.recoverOrder), ",")
    local items = { { title = true, text = "After a fight, first to last" } }
    for _, o in ipairs(ORDERS) do
        local key = table.concat(o, ",")
        items[#items + 1] = { text = BI.OrderWords(o), radio = true, checked = key == cur, func = function() r.recoverOrder = key end }
    end
    return items
end
function BI.BandageItems()
    local r = ns.db.rotation
    return { { title = true, text = "Which bandage" },
        { text = "Best first", radio = true, checked = r.bandageRank ~= "low", func = function() r.bandageRank = "high" end },
        { text = "Lowest first", radio = true, checked = r.bandageRank == "low", func = function() r.bandageRank = "low" end } }
end
function BI.RestOptions()
    local r = ns.db.rotation
    return {
        { text = "Order", value = BI.OrderWords(BI.Order(r.recoverOrder)), items = BI.OrderItems,
          tip = "What comes first after a fight when more than one would help." },
        { text = "Bandage", value = r.bandageRank == "low" and "lowest first" or "best first", items = BI.BandageItems,
          tip = "Which of the bandages you carry is used first." },
        BI.Toggle("Use bandages", "recoverBandage"),
        BI.Toggle("Eat food", "recoverFood"),
        BI.Toggle("Eat Well Fed food too", "recoverBuffFood", "Food that leaves a buff: first when fights are ahead."),
        BI.Toggle("Drink when low on mana", "recoverDrink"),
        BI.Toggle("Cast heals", "recoverHeal", "A heal of yours is one of the ways to get your health back after a fight."),
        BI.Toggle("Cannibalize a fresh corpse first (Undead)", "recoverCannibalize"),
        BI.Toggle("Place my camp objects at campfires", "campKits"),
    }
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "general.windows", window = "buttons", part = "looks",
        label = "Status icons above the key",
        tip = "The small icons over button 1 out of a fight that say what's on or missing.",
        get = function() return ns.db.rotation.statusIcons ~= false end,
        set = function(on) ns.db.rotation.statusIcons = on and true or false end }
end
