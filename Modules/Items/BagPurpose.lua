-------------------------------------------------------------------------------
-- Flow - Items/BagPurpose.lua
-- What a kept thing is for, said and shown in your bags (0.35.740).
--
-- "There's quite a few items that I have on me that don't have a suggestion. It just says keep ...
-- vendors won't buy it ... I don't see any icons on my consumables, food, bandages ... the apothecary
-- gloves ... +2 herbalism ... we should just show an icon on it ... Maple Seed, maybe we could show
-- that as Rebirth." Each rule here gives a kept thing its purpose in words and a small mark:
--   * a library book (the game's own words: "a fine addition to any library's collection"): WoW:
--     Forever's librarians take them, and every 10, 20 and 25 books earns a reward. Never destroy;
--   * a reagent your own class's spells take (Maple Seed: Rebirth), marked with that spell;
--   * gear that raises a profession you have (+2 Herbalism), marked with that profession;
--   * food, drink, bandages and potions you keep, each marked as what it is; anything else you use
--     says what using it does ("Melt the key at a forge for 3 Bronze Bars").
-- Registrations only (Disposition.lua's "disposition" kind): nothing in the core changes.
-------------------------------------------------------------------------------

local _, ns = ...
local D = ns.disposition
if not D then return end
local BP = {}
ns.bagPurpose = BP

-- (26.52.80: by the thing's own link, the tooltip the other rules read; its bare number's is another one.)
local function lines(i)
    local G = ns.gear
    local ok, out = pcall(function() return G and G.TooltipLines and i.id and G:TooltipLines(i.link or ("item:" .. i.id)) end)
    return ok and out or nil
end
local function textOf(l) return type(l) == "table" and l.left or l end

-------------------------------------------------------------------------------
-- Library books
-------------------------------------------------------------------------------
-- (Where they go, as WoW: Forever has it: each faction's librarian.)
BP.LIBRARIAN = { Horde = "Owen Thadd, in the Magic Quarter of Undercity", Alliance = "Garion Wendell, in the Wizard's Sanctum of Stormwind" }
BP.ICON_BOOK = "Interface\\Icons\\INV_Misc_Book_09"
-- Pure: is it a library book? (Its tooltip's words.)
function BP.IsLibraryBook(tipLines)
    for _, l in ipairs(tipLines or {}) do
        local t = textOf(l)
        if type(t) == "string" and t:lower():find("library's collection", 1, true) then return true end
    end
    return false
end
-- Pure: the reason's words for your faction.
function BP.BookText(faction)
    local who = BP.LIBRARIAN[faction or ""]
    return "a library book: take it to " .. (who or "your faction's librarian")
        .. " (every 10, 20 and 25 books turned in earns a reward). Keep it, never destroy it"
end
ns:Register("disposition", "libraryBook", { order = 1.9, check = function(i)
    if not i.id or i.gear then return nil end
    if not BP.IsLibraryBook(lines(i)) then return nil end
    return { action = "keep", reason = BP.BookText(UnitFactionGroup and UnitFactionGroup("player")), icon = BP.ICON_BOOK }
end })

-------------------------------------------------------------------------------
-- Your class's reagents
-------------------------------------------------------------------------------
-- The spell each reagent is for (by name: Forever's item numbers can differ). The classes come from
-- Disposition.lua's "classReagent" registrations.
BP.REAGENT_SPELL = {
    ["Maple Seed"] = "Rebirth", ["Stranglethorn Seed"] = "Rebirth", ["Ashwood Seed"] = "Rebirth",
    ["Hornbeam Seed"] = "Rebirth", ["Ironwood Seed"] = "Rebirth",
    ["Wild Berries"] = "Gift of the Wild", ["Wild Thornroot"] = "Gift of the Wild",
    ["Ankh"] = "Reincarnation", ["Symbol of Divinity"] = "Divine Intervention",
    ["Light Feather"] = "Slow Fall", ["Holy Candle"] = "Prayer of Fortitude", ["Sacred Candle"] = "Prayer of Fortitude",
    ["Rune of Teleportation"] = "Teleport", ["Rune of Portals"] = "Portal", ["Arcane Powder"] = "Arcane Brilliance",
    ["Flash Powder"] = "Vanish",
}
-- Pure: the reason's words. spell: what it's for (nil: not known); known: you have that spell.
function BP.ReagentText(spell, known)
    if not spell then return "a reagent for one of your spells" end
    return string.format("a reagent for %s%s", spell, known and "" or " (once you learn it)")
end
ns:Register("disposition", "ownClassReagent", { order = 26.5, check = function(i)
    if not (i.name and not i.gear) then return nil end
    -- (26.52.79) What the game's own tooltips say, for the ranks you have (SpellReagents.lua): Maple Seed was kept
    -- for a Rebirth that takes Stranglethorn Seed by now. nil: it doesn't say, and the names below decide as before.
    local SR = ns.spellReagents
    local okR, kind, words, of = pcall(function() if SR and SR.Of then return SR.Of(i.name) end end)
    if okR and kind == "past" then return D.SaleOf(i, words) end
    if okR and kind then return { action = "keep", reason = words, icon = select(2, ns.api.SpellInfo(of)) or D.ICON_QUEST } end
    local classes = ns:Get("classReagent", i.name)
    local _, class = UnitClass("player")
    if not (classes and classes[class or ""]) then return nil end
    local spell = BP.REAGENT_SPELL[i.name]
    local known = spell and ns.rotation and ns.rotation.Knows and ns.rotation:Knows(spell) or false
    local icon = spell and select(2, ns.api.SpellInfo(spell)) or nil
    return { action = "keep", reason = BP.ReagentText(spell, known), icon = icon or D.ICON_QUEST }
end })

-------------------------------------------------------------------------------
-- Gear for a profession
-------------------------------------------------------------------------------
BP.PROF_ICON = {
    Herbalism = "Interface\\Icons\\Trade_Herbalism", Mining = "Interface\\Icons\\Trade_Mining",
    Skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", Fishing = "Interface\\Icons\\Trade_Fishing",
    Cooking = "Interface\\Icons\\INV_Misc_Food_15", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    Alchemy = "Interface\\Icons\\Trade_Alchemy", Enchanting = "Interface\\Icons\\Trade_Engraving",
    Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing", Leatherworking = "Interface\\Icons\\INV_Misc_ArmorKit_17",
    Tailoring = "Interface\\Icons\\Trade_Tailoring", Engineering = "Interface\\Icons\\Trade_Engineering",
}
-- Pure: the profession a gear's tooltip raises, and by how much ("Equip: Increased Herbalism +2.").
function BP.ProfessionBoost(tipLines)
    for _, l in ipairs(tipLines or {}) do
        local t = textOf(l)
        local prof, n
        if type(t) == "string" then prof, n = t:match("Increased ([%a ]-) %+(%d+)") end
        if prof and BP.PROF_ICON[prof] then return prof, tonumber(n) end
    end
    return nil
end
-- Pure: the reason's words.
function BP.BoostText(prof, n)
    return string.format("+%d %s: put it on to gather a little above your skill", n or 0, prof)
end
-- The profession of yours a gear's tooltip raises, and by how much; nil when you don't have it.
-- (Asked by the item tooltip's gear lines too, Gear/Score.lua.)
function BP.YourBoost(tipLines)
    local prof, n = BP.ProfessionBoost(tipLines)
    if not prof then return nil end
    local A = ns.api
    if not A.Skill then return nil end
    local okS, rank, _, has = pcall(A.Skill, prof)
    if not okS or not ((type(rank) == "number" and rank > 0) or has) then return nil end
    return prof, n
end
ns:Register("disposition", "professionGear", { order = 44, check = function(i)
    if not i.gear or i.gear.needsProf then return nil end   -- (26.53.11: not what you can't put on)
    local prof, n = BP.YourBoost(lines(i))
    if not prof then return nil end
    return { action = "keep", reason = BP.BoostText(prof, n), icon = BP.PROF_ICON[prof] }
end })

-------------------------------------------------------------------------------
-- Food, drink, bandages, potions, and things you use
-------------------------------------------------------------------------------
BP.ICON = {
    food = "Interface\\Icons\\INV_Misc_Food_15", drink = "Interface\\Icons\\INV_Drink_07",
    bandage = "Interface\\Icons\\INV_Misc_Bandage_15", potion = "Interface\\Icons\\INV_Potion_51",
}
-- Consumable subclasses (classID 0): potion, elixir, flask, food and drink, bandage, other.
BP.SUB = { [1] = "potion", [2] = "potion", [3] = "potion", [5] = "food", [7] = "bandage" }
-- Pure: what a consumable is. kindOf: food or drink, from its use (Disposition's reading).
function BP.ConsumableKind(subclassID, kindOf)
    local k = BP.SUB[subclassID or -1]
    if k == "food" then return kindOf or "food" end
    return k
end
-- Pure: the "Use:" words of a tooltip, or nil.
function BP.UseText(tipLines)
    for _, l in ipairs(tipLines or {}) do
        local t = textOf(l)
        local use = type(t) == "string" and t:match("^Use: (.+)$")
        if use then return use end
    end
    return nil
end
BP.WORDS = {
    food = "food: eat it to heal between fights",
    drink = "drink: get your mana back between fights",
    bandage = "a bandage: First Aid heals with it",
    potion = "a potion: for when a fight goes wrong",
}
ns:Register("disposition", "consumablePurpose", { order = 29.9, check = function(i)
    if i.classID ~= 0 or not i.id then return nil end
    local kind = BP.ConsumableKind(i.subclassID, D.ConsumableKind and D.ConsumableKind(i.id) or nil)
    if (kind == "food" or kind == "drink") and ns.xpFood.Counts(i.id) then return nil end   -- (26.53.190: not for healing; its own rule says why)
    if kind then return { action = "keep", reason = BP.WORDS[kind], icon = BP.ICON[kind] } end
    local use = BP.UseText(lines(i))
    if use then return { action = "keep", reason = "use it (right-click): " .. use } end
    return nil
end })
