-- What you're short of for the recipes you know (owner, 2026-12-12): "suggest
-- the materials I need to finish a profession item like Hot Spices or Soothing
-- Spices, maybe Flux etc. That way I know I can create them instead of having
-- to look through my bag and recipes."
--
-- Flow Batch already lists what your bags make now. This adds, under it, the
-- recipes you're close to: each one's missing materials with how many, and
-- who sells them when a vendor does. And, when you tick it, on a material's
-- tooltip the recipes you know that use it: how many more you need, or how
-- many you can make.
--
-- From the recipes Flow read in your profession windows (Recipes.lua) and
-- ONE count of what you have, the skill plan's (SkillPlan.lua SP.Stock: your
-- bags, then your bank, then bars smelted from the ore in either, nothing
-- counted twice), so this list, Flow Crafting Plan and the plan's steps agree:
-- a material in your bank or smeltable from your ore isn't called missing, it
-- is worded the plan's way ("Copper Bar x8: 2 in your bags, 6 from your bank",
-- SP.SourceLine). How many your bags make now is Flow Batch's own count
-- (Batch.lua B.CanMake). Vendors from Questie's data (ItemSource.lua) or
-- Flow's own list of vendor-bought materials (Guides.lua). Nothing is bought
-- or made: it only says.

local _, ns = ...
local A = ns.api
local S = {}
ns.craftShort = S

S.MAX_MISSING = 2   -- kinds of material missing, at most, unless a vendor sells them all
S.MAX_ROWS = 8      -- recipes shown under Flow Batch
S.MAX_TIP = 3       -- recipes on a material's tooltip

-------------------------------------------------------------------------------
-- Pure parts (the tests pass their own tables in)
-------------------------------------------------------------------------------

local function sortedIds(reagents)
    local ids = {}
    for id in pairs(reagents) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

local function none() return 0 end
local function noSmelt() return nil end

-- One recipe against a stock of its own (a fork: recipes don't take from each other).
-- -> every material not wholly in your bags { id, need = still short, take = SP.Stock's answer },
--    and of those the ones still short.
local function takes(r, base)
    local st, mats, missing = base:Fork(), {}, {}
    for _, id in ipairs(sortedIds(r.reagents)) do
        local q = r.reagents[id]
        if type(q) == "number" and q > 0 then
            local tk = st:Take(id, q)
            if tk.short > 0 or tk.bank > 0 or tk.smelt > 0 then
                local m = { id = id, need = tk.short, take = tk }
                mats[#mats + 1] = m
                if tk.short > 0 then missing[#missing + 1] = m end
            end
        end
    end
    return mats, missing
end

-- The recipes your bags can't make one of yet but you're close to:
-- { { recipe, missing = { { id, need, take } }, mats = { the same, and what comes from your
-- bank or from smelting }, vendorOnly } }. Close = at most S.MAX_MISSING kinds short, or
-- everything short is sold by a vendor (so also: nothing short, only a trip to the bank).
-- known: recipes:Known(prof); bagsOf / bankOf(id) -> count; isVendor(id) -> bool;
-- smeltOf(id) -> { from, n } or nil. No bankOf / smeltOf: bags only.
function S.Short(known, bagsOf, isVendor, bankOf, smeltOf)
    local out = {}
    local SP = ns.skillPlan
    if not (SP and SP.Stock) then return out end
    local base = SP.Stock(bagsOf, bankOf or none, smeltOf or noSmelt)
    for name, r in pairs(known or {}) do
        if type(r) == "table" and type(r.reagents) == "table" and next(r.reagents) and not r.partial then
            local mats, missing = takes(r, base)
            local vendorOnly = true
            for _, m in ipairs(missing) do
                if not (isVendor and isVendor(m.id)) then vendorOnly = false end
            end
            if #mats > 0 and (vendorOnly or #missing <= S.MAX_MISSING) then
                out[#out + 1] = { recipe = name, missing = missing, mats = mats, vendorOnly = vendorOnly }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.vendorOnly ~= b.vendorOnly then return a.vendorOnly end
        if #a.missing ~= #b.missing then return #a.missing < #b.missing end
        return a.recipe < b.recipe
    end)
    return out
end

-- One line per recipe: "Spiced Wolf Meat: 1 Mild Spices (sold by X, Elwynn Forest)"; a
-- material your bank holds or your ore smelts, in the skill plan's words:
-- "Copper Bar x8: 2 in your bags, 6 from your bank".
-- nameOf(id) -> text; whereOf(id) -> "sold by ..." or nil.
function S.Lines(list, nameOf, whereOf, max)
    local out = {}
    local SP = ns.skillPlan
    for i, row in ipairs(list or {}) do
        if max and i > max then
            out[#out + 1] = string.format("|cff999999+%d more|r", #list - max)
            break
        end
        local parts = {}
        for _, m in ipairs(row.mats or row.missing) do
            local tk = m.take
            local text
            if tk and (tk.bank > 0 or tk.smelt > 0) and SP and SP.SourceLine then
                text = SP.SourceLine(tostring(nameOf(m.id)), tk, tk.from and tostring(nameOf(tk.from)) or nil)
            else
                text = string.format("%d %s", m.need, tostring(nameOf(m.id)))
            end
            local where = (m.need or 0) > 0 and whereOf and whereOf(m.id)
            parts[#parts + 1] = text .. (where and (" |cff999999(" .. where .. ")|r") or "")
        end
        out[#out + 1] = string.format("|cffffd100%s|r: %s", row.recipe, table.concat(parts, "; "))
    end
    return out
end

-- A material's tooltip lines: the recipes you know that use it, short ones
-- first. crafting: { [prof] = { recipes = { [name] = { reagents } } } }
-- (db.crafting; other keys skipped). bagsOf / bankOf / smeltOf as S.Short.
-- One recipe: its line. More: a line that sums them up first (the one Flow's
-- short item tooltip shows; the rest while Ctrl is held, ItemTip.lua), then
-- at most S.MAX_TIP recipes and a count of the rest.
function S.TipLines(id, crafting, bagsOf, bankOf, smeltOf)
    local SP, B = ns.skillPlan, ns.craftBatch
    if not (SP and SP.Stock and B and B.CanMake) then return {} end
    local base = SP.Stock(bagsOf, bankOf or none, smeltOf or noSmelt)
    local rows, needMore = {}, 0
    for prof, d in pairs(crafting or {}) do
        local recipes = type(d) == "table" and type(d.recipes) == "table" and d.recipes or nil
        for name, r in pairs(recipes or {}) do
            local q = type(r) == "table" and type(r.reagents) == "table" and r.reagents[id] or nil
            if type(q) == "number" and q > 0 and not r.partial then
                local mats, missing = takes(r, base)
                local short, smelt, bank = 0, false, false
                for _, m in ipairs(mats) do
                    if m.id == id then short = m.need end
                    if m.take.smelt > 0 then smelt = true end
                    if m.take.bank > 0 then bank = true end
                end
                local what
                if short > 0 then
                    what = string.format("you need %d more", short)
                    needMore = needMore + 1
                else
                    local make = B.CanMake(r, bagsOf)
                    if make > 0 then what = string.format("you can make %d", make)
                    elseif #missing > 0 then what = "enough of this; short of something else"
                    elseif bank then what = "enough, with what's in your bank"
                    elseif smelt then what = "enough, once you smelt your ore"
                    else what = "enough of this" end
                end
                rows[#rows + 1] = { recipe = name, prof = prof, short = short, what = what }
            end
        end
    end
    table.sort(rows, function(a, b)
        if (a.short > 0) ~= (b.short > 0) then return a.short > 0 end
        if a.recipe ~= b.recipe then return a.recipe < b.recipe end
        return tostring(a.prof) < tostring(b.prof)
    end)
    local out = {}
    if #rows > 1 then
        out[1] = needMore > 0 and string.format("Used in %d recipes you know: %d need more of it", #rows, needMore)
            or string.format("Used in %d recipes you know: you have enough for each", #rows)
    end
    for i, row in ipairs(rows) do
        if i > S.MAX_TIP then
            out[#out + 1] = string.format("  and %d more recipe%s", #rows - S.MAX_TIP, #rows - S.MAX_TIP == 1 and "" or "s")
            break
        end
        out[#out + 1] = string.format("%sUsed in %s (%s): %s", #rows > 1 and "  " or "", row.recipe, tostring(row.prof), row.what)
    end
    return out
end

-- "sold by Name (Zone)" from item-source info ({ vendors = { { name, zone } } })
-- or a registered vendor item; nil: Flow doesn't know a vendor sells it.
function S.Where(info, registered)
    local v = info and info.vendors and info.vendors[1]
    if v and v.name then
        return "sold by " .. tostring(v.name) .. (v.zone and (", " .. v.zone) or "")
    end
    if type(registered) == "table" and registered.vendor then return "sold by vendors" end
    return nil
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

local function bags(id) return A.Count and A.Count(id) or 0 end
local function bank(id)
    local SP = ns.skillPlan
    if not (SP and SP.BankCount) then return 0 end
    local ok, n = pcall(SP.BankCount, id)
    return ok and type(n) == "number" and n or 0
end
local function smelt(id)
    local s = ns:Get("itemSource", id)
    return s and s.smelt or nil
end

local function nameOf(id)
    local H = ns.craftHint
    return (H and H._itemName and H._itemName(id)) or ns.itemName.Say(id, true)
end

-- Who sells it. A "nobody" isn't kept: Questie's data may not have been ready when Flow
-- asked, and the answer would stay wrong until the next /reload.
local whereCache = {}
function S.WhereNow(id)
    local w = whereCache[id]
    if w == nil then
        local IS = ns.itemSource
        local ok, info = pcall(function() return IS and IS.Info and IS.Info(id) end)
        w = S.Where(ok and info or nil, ns:Get("itemSource", id))
        if w then whereCache[id] = w end
    end
    return w
end

-- The recipes of one profession you're close to, from what you have now.
function S.Now(prof)
    local known = ns.recipes and ns.recipes:Known(prof)
    local asked = {}   -- (one question an item for this list, the "nobody" answers too)
    local function where(id)
        if asked[id] == nil then asked[id] = S.WhereNow(id) or false end
        return asked[id] or nil
    end
    return S.Short(known, bags, function(id) return where(id) ~= nil end, bank, smelt), where
end

-- Under Flow Batch's Make button: the recipes you're close to. Batch.lua
-- calls this at the end of its refresh; returns the window's new height
-- (y as it came when there is nothing to say, and the two texts hidden).
function S.Draw(frame, prof, y, width)
    if not frame.shortHdr then
        frame.shortHdr = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        frame.shortHdr:SetText("Almost: what you're missing")
        frame.shortText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.shortText:SetJustifyH("LEFT")
        frame.shortText:SetSpacing(2)
    end
    local list, where = S.Now(prof)
    if #(list or {}) == 0 then
        frame.shortHdr:Hide(); frame.shortText:Hide()
        return y
    end
    frame.shortHdr:ClearAllPoints()
    frame.shortHdr:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
    frame.shortHdr:Show()
    frame.shortText:ClearAllPoints()
    frame.shortText:SetPoint("TOPLEFT", frame.shortHdr, "BOTTOMLEFT", 0, -3)
    frame.shortText:SetWidth(width - 16)
    frame.shortText:SetText(table.concat(S.Lines(list, nameOf, where or S.WhereNow, S.MAX_ROWS), "\n"))
    frame.shortText:Show()
    return y + 17 + (frame.shortText:GetStringHeight() or 0) + 8
end

-------------------------------------------------------------------------------
-- On a material's tooltip: off unless you tick it (it reads every recipe you
-- know for the item under the mouse; nobody has run it in the game yet).
-------------------------------------------------------------------------------

function S.TipOn() return (ns.db and ns.db.settings and ns.db.settings.usedInTip == true) or false end

-- An item's lines are worked out once and kept until your bags or your recipes change.
local tipCache = {}
function S.Forget() tipCache = {} end
function S.TipNow(id)
    local lines = tipCache[id]
    if not lines then
        lines = S.TipLines(id, ns.db and ns.db.crafting, bags, bank, smelt)
        tipCache[id] = lines
    end
    return lines
end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "TRADE_SKILL_LIST_UPDATE", "BANKFRAME_CLOSED" }) do
    ns:On(ev, function() if next(tipCache) then tipCache = {} end end)
end

-- A part of Flow's item tooltip (ItemTip.lua): its first line shows; the rest while Ctrl is held.
ns:Register("itemTipPart", "usedIn", { order = 18, write = function(tt, _, id)
    if not (id and S.TipOn() and ns.db and ns.db.crafting) then return end
    for _, line in ipairs(S.TipNow(id)) do
        tt:AddLine(line, 0.6, 0.9, 1, true)
    end
end })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "professions",
        label = "Recipes that use it, on a material's tooltip (not checked in game yet)",
        note = "(hold Ctrl for each recipe)",
        tip = "On a material's tooltip: the recipes you know that use it, and whether you need more (\"Used in Spiced Wolf Meat (Cooking): you need 1 more\"). "
            .. "With several recipes one line sums them up, and holding Ctrl lists them. It counts your bags, your bank and bars you could smelt. Off unless you tick it: nobody has run it in the game yet.",
        synonyms = { "used in", "reagent", "material", "tooltip", "recipes" },
        get = function() return S.TipOn() end,
        set = function(on)
            if not ns.db then return end
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.usedInTip = on and true or false
            S.Forget()
        end,
    })
end
