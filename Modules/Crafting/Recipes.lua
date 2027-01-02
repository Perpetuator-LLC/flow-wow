-- Remembers what your profession windows show: each recipe you know, its
-- colour (difficulty) at your skill then, and its reagents. The planner
-- prefers this over the guide data, because it's this client's real list.
--   ns.db.crafting[<profession>] = { rank, seenAt, reader, recipes = { [name] = {
--       item, diff = "optimal"|"medium"|"easy"|"trivial", reagents = { [itemID] = n },
--       partial = true when Flow doesn't know all its materials } } }
-- reader: which of the game's ways gave the list (R.READERS; nil: read before 0.35.922).

local _, ns = ...
local R = {}
ns.recipes = R

local DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }
R.READERS = {
    classic = "the classic calls",
    modern = "the newer calls, one material at a time",
    schematic = "the newer calls, from the recipe's schematic",
    none = "the newer calls, which gave no materials",
}

local function itemId(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- (0.35.922) An empty list of materials is never "made from nothing": it's a read the game
-- didn't answer. On 2026-12-11 Blacksmithing and Mining, read on 7 Nov by a Flow that had no
-- other way to read them, had six recipes saved with no materials and nothing to say so.
-- So a recipe with none is marked partial, as one missing a material is.
function R.Settle(r)
    if type(r) ~= "table" then return r end
    if type(r.reagents) ~= "table" then r.reagents = {} end
    if next(r.reagents) == nil then r.partial = true end
    return r
end

-- Every saved recipe settled (what was saved before 0.35.922 too), and a list filed under
-- no name dropped (the classic call once said "" for the window: 14 Nov, First Aid's
-- recipes under ""). Returns how many recipes it marked. book: ns.db.recipeBook (0.35.924):
-- a recipe left without materials takes them from there, when the book has it whole, and then
-- from the book that came with Flow (sharedBook: R.Shared() unless given; false: none, tests).
function R.SettleAll(crafting, book, sharedBook)
    local marked = 0
    if type(crafting) ~= "table" then return marked end
    local blank = crafting[""]
    if type(blank) == "table" and type(blank.recipes) == "table" then crafting[""] = nil end
    for _, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then
            for _, r in pairs(d.recipes) do
                local was = type(r) == "table" and r.partial
                R.Settle(r)
                if type(r) == "table" and r.partial and not was then marked = marked + 1 end
            end
        end
    end
    if sharedBook == nil then sharedBook = R.Shared() end
    for prof, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then
            R.FillFromBook(d.recipes, type(book) == "table" and book[prof] or nil, type(sharedBook) == "table" and sharedBook[prof] or nil)
        end
    end
    return marked
end

-- A new read that couldn't give a recipe's materials keeps an earlier read that did
-- (the game hadn't loaded an item yet: the list comes back short, then whole later).
function R.Merge(old, new)
    for name, r in pairs(new or {}) do
        local o = type(old) == "table" and old[name]
        if type(r) == "table" and r.partial and type(o) == "table" and not o.partial
            and type(o.reagents) == "table" and next(o.reagents) then
            local copy = {}
            for id, n in pairs(o.reagents) do copy[id] = n end
            r.reagents, r.partial = copy, nil
        end
    end
    return new
end

-- The profession's name as the game gave it, or nil ("" and "UNKNOWN" are no answer).
local function profName(prof)
    if type(prof) ~= "string" or prof == "" or prof == "UNKNOWN" then return nil end
    return prof
end

-- Classic-style API (GetTradeSkillInfo and friends).
local function readClassic()
    if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo) then return end
    local prof, rank = GetTradeSkillLine()
    prof = profName(prof)
    if not prof then return end
    local recipes = {}
    for i = 1, GetNumTradeSkills() do
        local name, kind = GetTradeSkillInfo(i)
        if name and kind and kind ~= "header" and kind ~= "subheader" then
            local r = { diff = kind, reagents = {} }
            r.item = GetTradeSkillItemLink and itemId(GetTradeSkillItemLink(i))
            for j = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
                local _, _, count = GetTradeSkillReagentInfo(i, j)
                local id = GetTradeSkillReagentItemLink and itemId(GetTradeSkillReagentItemLink(i, j))
                -- The game hadn't loaded that item yet: the list is incomplete,
                -- so Flow doesn't treat the recipe as makeable from the rest.
                if id and count then r.reagents[id] = count else r.partial = true end
            end
            recipes[name] = R.Settle(r)
        end
    end
    return prof, rank, recipes, "classic", recipes
end

-- A recipe's materials from its schematic (newest API), into r.reagents.
-- Only the plain, required ones: optional extras aren't needed to make it.
local function schematicReagents(getSchematic, id, r)
    local ok, s = pcall(getSchematic, id, false)
    if not (ok and type(s) == "table") then r.partial = true return end
    local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
    for _, slot in ipairs(s.reagentSlotSchematics or {}) do
        if (slot.reagentType == nil or slot.reagentType == BASIC) and slot.required ~= false then
            local first = slot.reagents and slot.reagents[1]
            local rid, count = first and first.itemID, slot.quantityRequired
            if rid and count and count > 0 then r.reagents[rid] = count else r.partial = true end
        end
    end
end
R._schematicReagents = schematicReagents  -- (tests)

-- Newer API (C_TradeSkillUI), where the classic one is gone.
local function readModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    local prof, rank = R.OpenOf(GetTradeSkillLine, T.GetTradeSkillLine, T.GetBaseProfessionInfo)   -- (26.51.45: the one rule)
    if not prof then return end
    local recipes, reader, all = {}, "none", {}
    for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
        local info = T.GetRecipeInfo(id)
        -- (0.35.924) Every recipe the window lists goes to the recipe book, the ones not
        -- learned yet too; only the learned ones are yours.
        if info and type(info.name) == "string" then
            local r = { diff = info.difficulty or DIFF[info.relativeDifficulty], reagents = {} }
            if T.GetRecipeItemLink then r.item = itemId(T.GetRecipeItemLink(id)) end
            if T.GetRecipeNumReagents and T.GetRecipeReagentItemLink and T.GetRecipeReagentInfo then
                reader = "modern"
                for j = 1, T.GetRecipeNumReagents(id) or 0 do
                    local _, _, count = T.GetRecipeReagentInfo(id, j)
                    local rid = itemId(T.GetRecipeReagentItemLink(id, j))
                    if rid and count then r.reagents[rid] = count else r.partial = true end
                end
            elseif T.GetRecipeSchematic then
                -- This client has no per-reagent calls: without this, every
                -- recipe was saved with no materials at all.
                reader = "schematic"
                schematicReagents(T.GetRecipeSchematic, id, r)
            end
            -- (Neither: no materials read, and R.Settle says so.)
            all[info.name] = R.Settle(r)
            if info.learned then recipes[info.name] = r end
        end
    end
    return prof, rank, recipes, reader, all
end

-------------------------------------------------------------------------------
-- (0.35.924) Whose window is open. Clicking a profession another player linked in chat
-- opens the same window with their recipes and their skill; Flow read it as yours, so it
-- would have saved their list as your recipes (and their materials as yours to keep).
-------------------------------------------------------------------------------

-- What the game's calls say about the open window: { linked, guild, npc, asked = "..." }.
-- Each is true/false, or nil when this client has no such call (the diagnostics say which).
local function ask(fn)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn)
    if not ok then return nil end
    v = ns.api.Safe(v)
    if v == nil then return nil end
    return v and true or false
end
function R.WindowFlags()
    local T = C_TradeSkillUI or {}
    local f = {
        linked = ask(T.IsTradeSkillLinked), guild = ask(T.IsTradeSkillGuild), npc = ask(T.IsNPCCrafting),
    }
    if f.linked == nil then f.linked = ask(IsTradeSkillLinked) end
    if f.guild == nil then f.guild = ask(IsTradeSkillGuild) end
    local bits = {}
    for _, k in ipairs({ "linked", "guild", "npc" }) do bits[#bits + 1] = k .. "=" .. tostring(f[k]) end
    f.asked = table.concat(bits, " ")
    return f
end

-- Pure: is the window for `prof` at `rank` yours? flags: R.WindowFlags(); mine: the
-- professions you have ({ [name] = true }); skill: your rank in it (nil: unknown).
-- Returns true/false and the reason. The game's own answer first; without one, a
-- profession you don't have isn't yours, and (only then) neither is another skill.
function R.Judge(prof, rank, flags, mine, skill)
    flags = flags or {}
    if flags.linked then return false, "linked" end
    if flags.guild then return false, "guild" end
    if flags.npc then return false, "npc" end
    if type(mine) == "table" and next(mine) ~= nil and not mine[prof] then return false, "not your profession" end
    local said = flags.linked ~= nil or flags.guild ~= nil or flags.npc ~= nil
    if not said and type(rank) == "number" and type(skill) == "number" and skill > 0 and rank ~= skill then
        return false, string.format("skill %d, yours %d", rank, skill)
    end
    return true, said and "the game says yours" or "yours (the game has no call to say)"
end

-- The open window: yours? (and the reason; nil: no window named). For Reagents.lua too.
function R.OpenIsMine(prof, rank)
    prof = prof or R.OpenName()
    if not prof then return nil, "no window" end
    local A = ns.api
    local mine = A and A.ProfessionSet and A.ProfessionSet() or nil
    local skill
    if A and A.Skill then
        local r, _, unsure = A.Skill(prof)
        if not unsure then skill = r end
    end
    return R.Judge(prof, rank, R.WindowFlags(), mine, skill)
end

-------------------------------------------------------------------------------
-- (0.35.924) The recipe book: every recipe Flow has seen whole in any profession window (yours,
-- one linked in chat, the ones you haven't learned), for every character on the account. A
-- recipe's materials are the game's, the same for everyone, so a recipe of yours whose
-- materials weren't read takes them from here.
--   ns.db.recipeBook[<profession>][<recipe>] = { item, reagents = { [itemID] = n }, seenAt }
-------------------------------------------------------------------------------

-- Pure: the whole ones of `all` into book[prof]. Returns how many were new or changed.
function R.Book(book, prof, all, now)
    if type(book) ~= "table" or type(prof) ~= "string" or type(all) ~= "table" then return 0 end
    local n = 0
    for name, r in pairs(all) do
        if type(r) == "table" and not r.partial and type(r.reagents) == "table" and next(r.reagents) then
            book[prof] = book[prof] or {}
            local had = book[prof][name]
            local same = type(had) == "table" and had.item == r.item and type(had.reagents) == "table"
            if same then
                for id, q in pairs(r.reagents) do if had.reagents[id] ~= q then same = false end end
                for id in pairs(had.reagents) do if r.reagents[id] == nil then same = false end end
            end
            local copy = {}
            for id, q in pairs(r.reagents) do copy[id] = q end
            book[prof][name] = { item = r.item, reagents = copy, seenAt = now }
            if not same then n = n + 1 end
        end
    end
    return n
end

-- A book's entry for a recipe, when it has the materials.
local function whole(bookProf, name)
    local b = type(bookProf) == "table" and bookProf[name]
    if type(b) == "table" and type(b.reagents) == "table" and next(b.reagents) then return b end
end

-- Pure: recipes of yours without all their materials take them from book[prof] (your
-- account's), else from sharedProf (the book that came with Flow, 0.35.926). Marked fromBook,
-- and fromShared when it was the shared one. Returns how many it filled.
function R.FillFromBook(recipes, bookProf, sharedProf)
    if type(recipes) ~= "table" or (type(bookProf) ~= "table" and type(sharedProf) ~= "table") then return 0 end
    local n = 0
    for name, r in pairs(recipes) do
        if type(r) == "table" and r.partial then
            local b, fromShared = whole(bookProf, name), nil
            if not b then b = whole(sharedProf, name); fromShared = b and true or nil end
            if b then
                local copy = {}
                for id, q in pairs(b.reagents) do copy[id] = q end
                r.reagents, r.partial, r.fromBook, r.fromShared = copy, nil, true, fromShared
                r.item = r.item or b.item
                n = n + 1
            end
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- (0.35.926) The book that comes with Flow: recipes other Flow players saw whole and shared
-- (Learned\Recipes.lua, written by tools\share-recipes.ps1; docs/SHARE-PLACES.md). The
-- game's materials, the same for everyone; your own book comes first.
--   ns:Register("sharedRecipes", key, { [<profession>] = { [<recipe>] = { item, r = { [itemID] = n } } } })
-------------------------------------------------------------------------------

-- Pure: the registered lists as one book, { [prof] = { [recipe] = { item, reagents } } }.
-- The first list that has a recipe whole wins.
function R.SharedFrom(lists)
    local out = {}
    for _, data in ipairs(lists or {}) do
        if type(data) == "table" then
            for prof, list in pairs(data) do
                if type(prof) == "string" and type(list) == "table" then
                    out[prof] = out[prof] or {}
                    for name, e in pairs(list) do
                        if out[prof][name] == nil and type(e) == "table" and type(e.r) == "table" and next(e.r) then
                            out[prof][name] = { item = e.item, reagents = e.r }
                        end
                    end
                end
            end
        end
    end
    return out
end

local shared
function R.Shared()
    if not shared then
        local lists = {}
        for _, data in ns:Each("sharedRecipes") do lists[#lists + 1] = data end
        shared = R.SharedFrom(lists)
    end
    return shared
end
function R.ResetShared() shared = nil end   -- (tests)

-- (26.53.295) The item a recipe makes, by the recipe's name alone, from the same three in the same order. nil: it makes none (an enchantment),
-- no one has seen it, or two professions have one of that name and make different things by it.
function R.Makes(name, crafting, book, sharedBook)
    if type(name) ~= "string" then return nil end
    for i = 1, 3 do
        local item, two
        local from = i == 1 and (crafting or (ns.db and ns.db.crafting)) or i == 2 and (book or (ns.db and ns.db.recipeBook)) or i == 3 and (sharedBook or R.Shared())
        for _, list in pairs(type(from) == "table" and from or {}) do
            if i == 1 then list = type(list) == "table" and list.recipes end
            local r = type(list) == "table" and list[name]
            local id = type(r) == "table" and r.item or nil
            if id then two, item = two or (item ~= nil and item ~= id), id end
        end
        if item then return not two and item or nil end
    end
    return nil
end

-- What a recipe takes, from your recipes, your account's book, then the shared one (nil:
-- no one has seen it whole). For anything that wants a recipe's materials without the window.
function R.Materials(prof, name, crafting, book, sharedBook)
    crafting = crafting or (ns.db and ns.db.crafting) or {}
    book = book or (ns.db and ns.db.recipeBook) or {}
    sharedBook = sharedBook or R.Shared()
    local own = type(crafting[prof]) == "table" and type(crafting[prof].recipes) == "table" and crafting[prof].recipes[name]
    if type(own) == "table" and not own.partial and type(own.reagents) == "table" and next(own.reagents) then return own.reagents, own.item end
    local b = whole(book[prof], name) or whole(sharedBook[prof], name)
    if b then return b.reagents, b.item end
    return nil
end

-- The last window read this session, for the diagnostics.
R.lastWindow = nil

-- The profession whose window is open, by the name the readers above file
-- recipes under (nil: none, or the game doesn't say). For Reagents.lua.
-- (26.51.45) One rule for every reader of the open profession (this one, the window readers above, Flow's
-- craft panel and Flow Batch, the material memory in Reagents.lua), which each asked in an order of their
-- own. Pure: line, tsLine, base are the game's GetTradeSkillLine, C_TradeSkillUI.GetTradeSkillLine and
-- C_TradeSkillUI.GetBaseProfessionInfo (nil: the client hasn't it). The base profession only when neither
-- line reader exists: with one there and First Aid's window open it answered "Cooking" (0.35.475), and the
-- craft panel took that. -> name, rank (nil: can't tell)
function R.OpenOf(line, tsLine, base)
    local function try(f)
        if not f then return nil end
        local ok, prof, rank = pcall(f)
        if ok and profName(prof) then return prof, tonumber(ns.api.Safe(rank)) end
        return nil
    end
    local prof, rank = try(line)
    if prof then return prof, rank end
    prof, rank = try(tsLine)
    if prof then return prof, rank end
    if base and not line and not tsLine then
        local ok, info = pcall(base)
        if ok and type(info) == "table" and profName(info.professionName) then
            return info.professionName, tonumber(ns.api.Safe(info.skillLevel))
        end
    end
    return nil
end
function R.OpenName()
    local T = C_TradeSkillUI
    return (R.OpenOf(GetTradeSkillLine, T and T.GetTradeSkillLine, T and T.GetBaseProfessionInfo))
end

-- read: a reader in place of the window (tests).
function R:Record(read)
    local ok, prof, rank, recipes, reader, all
    if read then ok, prof, rank, recipes, reader, all = pcall(read)
    else
        ok, prof, rank, recipes, reader, all = pcall(readClassic)
        if not (ok and prof) then ok, prof, rank, recipes, reader, all = pcall(readModern) end
    end
    if not (ok and prof and recipes) then return end
    local now = time()
    local book = ns.db.recipeBook
    local added = R.Book(book, prof, all, now)
    if ns.heldMats and ns.heldMats.Forget then ns.heldMats.Forget() end   -- (0.35.952: its index of recipes by material)
    local okMine, mine, why = pcall(R.OpenIsMine, prof, rank)
    if not okMine then mine, why = false, "couldn't tell: " .. tostring(mine) end
    local nAll = 0
    for _ in pairs(all or {}) do nAll = nAll + 1 end
    R.lastWindow = { prof = prof, rank = rank, mine = mine, why = why, asked = R.WindowFlags().asked,
                     recipes = nAll, added = added, at = now }
    if not mine or not next(recipes) then return end
    local old = ns.db.crafting[prof]
    R.Merge(type(old) == "table" and old.recipes, recipes)
    R.FillFromBook(recipes, book and book[prof], R.Shared()[prof])
    ns.db.crafting[prof] = { rank = rank, seenAt = now, reader = reader, recipes = recipes }
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("profession window read") end
end

-- (0.35.922) The diagnostics' "recipes read": per profession, when and how its window was
-- read, and the recipes whose materials Flow doesn't know (left out of what's made from
-- materials until that window is opened again). crafting: ns.db.crafting unless given (tests).
function R.Lines(crafting, now)
    crafting = crafting or (ns.db and ns.db.crafting) or {}
    local profs = {}
    for prof, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then profs[#profs + 1] = prof end
    end
    table.sort(profs)
    local out = { string.format("Flow: recipes read from profession windows: %d profession%s", #profs, #profs == 1 and "" or "s") }
    for _, prof in ipairs(profs) do
        local d = crafting[prof]
        local n, unread, filled, fromShared = 0, {}, 0, 0
        for name, r in pairs(d.recipes) do
            n = n + 1
            if type(r) ~= "table" or r.partial or type(r.reagents) ~= "table" or next(r.reagents) == nil then unread[#unread + 1] = name end
            if type(r) == "table" and r.fromBook then filled = filled + 1 end
            if type(r) == "table" and r.fromShared then fromShared = fromShared + 1 end
        end
        table.sort(unread)
        local when = type(d.seenAt) == "number" and date and date("%Y-%m-%d %H:%M", d.seenAt) or "?"
        local days = type(d.seenAt) == "number" and now and math.floor((now - d.seenAt) / 86400) or nil
        local how = d.reader and (R.READERS[d.reader] or tostring(d.reader)) or "a Flow before 0.35.922"
        local line = string.format("  %s: skill %s, read %s%s by %s; %d recipe%s", tostring(prof), tostring(d.rank or "?"),
            when, days and string.format(" (%d d ago)", days) or "", how, n, n == 1 and "" or "s")
        if filled > 0 then
            line = line .. string.format(", %d with materials from a recipe book (%d from the one that came with Flow)", filled, fromShared)
        end
        if #unread > 0 then
            line = line .. string.format(", %d without all materials (open the window to read them again): %s", #unread, table.concat(unread, ", "))
        end
        out[#out + 1] = line
    end
    -- (0.35.924) The recipe book, and whose the last window was.
    local book = ns.db and ns.db.recipeBook
    if type(book) == "table" then
        local bits, total = {}, 0
        local names = {}
        for prof in pairs(book) do names[#names + 1] = prof end
        table.sort(names)
        for _, prof in ipairs(names) do
            local k = 0
            for _ in pairs(type(book[prof]) == "table" and book[prof] or {}) do k = k + 1 end
            total = total + k
            bits[#bits + 1] = prof .. " " .. k
        end
        out[#out + 1] = string.format("  recipe book (all your characters, from every window, linked ones too): %d recipes%s", total,
            #bits > 0 and (": " .. table.concat(bits, ", ")) or "")
    end
    local sb, sTotal, sProfs = R.Shared(), 0, 0
    for _, list in pairs(sb) do
        sProfs = sProfs + 1
        for _ in pairs(list) do sTotal = sTotal + 1 end
    end
    out[#out + 1] = string.format("  recipe book that came with Flow (other Flow players shared): %d recipes in %d professions", sTotal, sProfs)
    local w = R.lastWindow
    if w then
        out[#out + 1] = string.format("  last window this session: %s, skill %s, %s (%s); the game's calls: %s; %d recipes, %d new in the book",
            tostring(w.prof), tostring(w.rank or "?"), w.mine and "yours: saved as your recipes" or "not yours: only the book", tostring(w.why),
            tostring(w.asked), w.recipes or 0, w.added or 0)
    else
        out[#out + 1] = "  last window this session: none opened"
    end
    return out
end

-- What Flow knows of a profession's recipes (nil if you haven't opened it yet).
function R:Known(prof)
    local d = ns.db.crafting and ns.db.crafting[prof]
    return d and d.recipes, d and d.rank
end

ns:OnLoad(function(saved)
    saved.crafting = saved.crafting or {}
    saved.recipeBook = saved.recipeBook or {}   -- every character's (game facts)
    R.SettleAll(saved.crafting, saved.recipeBook)
end)
-- (Recipes adopted from the old shared data come at login.)
ns:On("PLAYER_LOGIN", function() if ns.db then R.SettleAll(ns.db.crafting, ns.db.recipeBook) end end)
-- Your recipes are your character's. From the old shared data, a character
-- takes the professions it has (checked at login, when the game knows).
ns:PerCharacter("crafting", { later = true, adopt = function(old, _, current)
    local mine = ns.api.ProfessionSet()
    if next(mine) == nil then return false end   -- no professions seen yet: try next login
    current = current or {}
    for prof, rec in pairs(old) do
        if mine[prof] and current[prof] == nil then current[prof] = rec end
    end
    current.active = current.active or {}
    for prof, want in pairs(type(old.active) == "table" and old.active or {}) do
        if mine[prof] and current.active[prof] == nil then current.active[prof] = want end
    end
    current.drops = current.drops or old.drops   -- where items drop: anyone's
    return current
end })

for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE" }) do
    ns:On(ev, function() ns.perf.Later(0.3, function() R:Record() end) end)
end

-- Learning a recipe at a trainer doesn't open the profession window, so the
-- record above wouldn't know until you next open it, and "Learn X" steps
-- stayed on the route. The game's chat line ("You have learned how to create
-- a new item: Heavy Linen Bandage.") and NEW_RECIPE_LEARNED tell us at once.
-- Pure (0.35.952): the profession whose book has a recipe of that name, among the ones you have
-- (mine: { [profession] = true }; nil: any). nil: none, or two of yours have one of that name.
function R.BookProfession(name, book, sharedBook, mine)
    local found
    for _, b in ipairs({ book or {}, sharedBook or {} }) do
        for prof, list in pairs(type(b) == "table" and b or {}) do
            if type(list) == "table" and list[name] ~= nil and (not mine or mine[prof]) then
                if found and found ~= prof then return nil end
                found = prof
            end
        end
    end
    return found
end
-- Pure (0.35.961): a recipe just learned, into your list. Its materials aren't read yet (partial) unless a
-- recipe book has it whole: then they are the book's (fromBook), since 0.35.952. Only that recipe is
-- filled; an entry already there is left as it is.
function R.Note(recipes, name, bookProf, sharedProf)
    if type(recipes) ~= "table" or type(name) ~= "string" then return nil end
    if recipes[name] == nil then
        local one = { [name] = { reagents = {}, partial = true } }
        R.FillFromBook(one, bookProf, sharedProf)
        recipes[name] = one[name]
    end
    return recipes[name]
end
function R:MarkKnown(name)
    if not name then return false end
    local prof
    for p, g in ns:Each("profGuide") do
        for _, s in ipairs(g.steps or {}) do if s.recipe == name then prof = p end end
    end
    if not prof then
        for p, d in pairs(ns.db.crafting) do
            if type(d) == "table" and d.recipes and d.recipes[name] then prof = p end
        end
    end
    -- (0.35.952) Nor on a guide nor yours yet: a recipe a trainer just taught (HeldMats.lua has you learn the
    -- ones you hold materials for). The recipe book says whose it is, for a profession you have.
    if not prof then prof = R.BookProfession(name, ns.db.recipeBook, R.Shared(), ns.api and ns.api.ProfessionSet and ns.api.ProfessionSet() or nil) end
    if not prof then return false end
    local d = ns.db.crafting[prof]
    if not d then
        d = { rank = nil, seenAt = time(), recipes = {} }
        ns.db.crafting[prof] = d
    end
    d.recipes = d.recipes or {}
    -- Known, materials not read yet (the window says them when it's opened; the book may have them).
    R.Note(d.recipes, name, ns.db.recipeBook and ns.db.recipeBook[prof], R.Shared()[prof])
    if ns.heldMats and ns.heldMats.Forget then ns.heldMats.Forget() end
    if ns.disposition and ns.disposition.Invalidate then pcall(ns.disposition.Invalidate, ns.disposition) end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a recipe noted") end
    return true
end

-- "You have learned how to create a new item: %s." -> a Lua pattern.
local function patternFrom(fmt)
    if type(fmt) ~= "string" then return nil end
    return "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
end
R._patternFrom = patternFrom  -- (tests)

-- The recipe a "You have learned..." line names, or nil. (In a fight in a group
-- the game hides system messages: a hidden one is a string you can't read, and
-- trying is an error, 0.35.243. Nothing learned from that one.)
function R.LearnedName(msg, formats)
    msg = ns.api.Safe(msg)
    if type(msg) ~= "string" then return nil end
    for _, fmt in ipairs(formats) do
        local p = patternFrom(fmt)
        local name = p and msg:match(p)
        if name then return (name:gsub("^|c%x+|H.-|h%[?(.-)%]?|h|r$", "%1")) end
    end
    return nil
end

ns:On("CHAT_MSG_SYSTEM", function(msg)
    local name = R.LearnedName(msg, { ERR_LEARN_RECIPE_S, ERR_LEARN_SPELL_S })
    if name then R:MarkKnown(name) end
end)

ns:On("NEW_RECIPE_LEARNED", function(recipeID)
    local name
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
        local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        name = ok and info and info.name
    end
    if not name and GetSpellInfo then name = GetSpellInfo(recipeID) end
    R:MarkKnown(name)
end)
