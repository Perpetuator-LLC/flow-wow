-- What you're short of for the recipes you know (owner, 2026-12-12): "suggest
-- the materials I need to finish a profession item like Hot Spices or Soothing
-- Spices, maybe Flux etc. That way I know I can create them instead of having
-- to look through my bag and recipes."
--
-- Flow Batch already lists what your bags make now. This adds, under it, the
-- recipes you're close to: each one's missing materials with how many, and
-- who sells them when a vendor does. And on a material's tooltip, the recipes
-- you know that use it: how many more you need, or how many you can make.
--
-- From the recipes Flow read in your profession windows (Recipes.lua) and
-- what's in your bags; vendors from Questie's data (ItemSource.lua) or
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

-- The recipes you can't make one of yet but are close to:
-- { { recipe, missing = { { id, need } }, vendorOnly } }. Close = at most
-- S.MAX_MISSING kinds short, or everything short is sold by a vendor.
-- known: recipes:Known(prof); bagsOf(id) -> count; isVendor(id) -> bool.
function S.Short(known, bagsOf, isVendor)
    local out = {}
    for name, r in pairs(known or {}) do
        if type(r) == "table" and type(r.reagents) == "table" and next(r.reagents) and not r.partial then
            local missing, vendorOnly = {}, true
            for _, id in ipairs(sortedIds(r.reagents)) do
                local q = r.reagents[id]
                local have = bagsOf(id) or 0
                if q and q > have then
                    missing[#missing + 1] = { id = id, need = q - have }
                    if not (isVendor and isVendor(id)) then vendorOnly = false end
                end
            end
            if #missing > 0 and (vendorOnly or #missing <= S.MAX_MISSING) then
                out[#out + 1] = { recipe = name, missing = missing, vendorOnly = vendorOnly }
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

-- One line per recipe: "Spiced Wolf Meat: 1 Mild Spices (sold by X, Elwynn Forest)".
-- nameOf(id) -> text; whereOf(id) -> "sold by ..." or nil.
function S.Lines(list, nameOf, whereOf, max)
    local out = {}
    for i, row in ipairs(list or {}) do
        if max and i > max then
            out[#out + 1] = string.format("|cff999999+%d more|r", #list - max)
            break
        end
        local parts = {}
        for _, m in ipairs(row.missing) do
            local where = whereOf and whereOf(m.id)
            parts[#parts + 1] = string.format("%d %s%s", m.need, tostring(nameOf(m.id)),
                where and (" |cff999999(" .. where .. ")|r") or "")
        end
        out[#out + 1] = string.format("|cffffd100%s|r: %s", row.recipe, table.concat(parts, ", "))
    end
    return out
end

-- How many of a recipe your bags make (the material you run out of first).
local function canMake(r, bagsOf)
    local n
    for id, q in pairs(r.reagents) do
        if q and q > 0 then
            local k = math.floor((bagsOf(id) or 0) / q)
            n = n and math.min(n, k) or k
        end
    end
    return math.max(0, n or 0)
end

-- A material's tooltip lines: the recipes you know that use it, short ones
-- first. crafting: { [prof] = { recipes = { [name] = { reagents } } } }
-- (db.crafting; other keys skipped). -> { text }, at most S.MAX_TIP + 1.
function S.TipLines(id, crafting, bagsOf)
    local rows = {}
    for prof, d in pairs(crafting or {}) do
        local recipes = type(d) == "table" and type(d.recipes) == "table" and d.recipes or nil
        for name, r in pairs(recipes or {}) do
            local q = type(r) == "table" and type(r.reagents) == "table" and r.reagents[id] or nil
            if q and q > 0 and not r.partial then
                local have = bagsOf(id) or 0
                local short = q > have and (q - have) or 0
                rows[#rows + 1] = { recipe = name, prof = prof, short = short, make = short == 0 and canMake(r, bagsOf) or 0 }
            end
        end
    end
    table.sort(rows, function(a, b)
        if (a.short > 0) ~= (b.short > 0) then return a.short > 0 end
        return a.recipe < b.recipe
    end)
    local out = {}
    for i, row in ipairs(rows) do
        if i > S.MAX_TIP then
            out[#out + 1] = string.format("  and %d more recipe%s", #rows - S.MAX_TIP, #rows - S.MAX_TIP == 1 and "" or "s")
            break
        end
        local what
        if row.short > 0 then what = string.format("you need %d more", row.short)
        elseif row.make > 0 then what = string.format("you can make %d", row.make)
        else what = "enough of this; short of something else" end
        out[#out + 1] = string.format("Used in %s (%s): %s", row.recipe, row.prof, what)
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

local function nameOf(id)
    local H = ns.craftHint
    return (H and H._itemName and H._itemName(id)) or ("item " .. id)
end

local whereCache = {}
function S.WhereNow(id)
    local w = whereCache[id]
    if w == nil then
        local IS = ns.itemSource
        local ok, info = pcall(function() return IS and IS.Info and IS.Info(id) end)
        w = S.Where(ok and info or nil, ns:Get("itemSource", id)) or false
        whereCache[id] = w
    end
    return w or nil
end

-- Under Flow Batch's Make button: the recipes you're close to. Batch.lua
-- calls this at the end of its refresh; returns the window's new height.
function S.Draw(frame, prof, y, width)
    if not frame.shortHdr then
        frame.shortHdr = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        frame.shortHdr:SetText("Almost: what you're missing")
        frame.shortText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.shortText:SetJustifyH("LEFT")
        frame.shortText:SetSpacing(2)
    end
    local known = ns.recipes and ns.recipes:Known(prof)
    local list = S.Short(known, bags, function(id) return S.WhereNow(id) ~= nil end)
    if #list == 0 then
        frame.shortHdr:Hide(); frame.shortText:Hide()
        return y
    end
    frame.shortHdr:ClearAllPoints()
    frame.shortHdr:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
    frame.shortHdr:Show()
    frame.shortText:ClearAllPoints()
    frame.shortText:SetPoint("TOPLEFT", frame.shortHdr, "BOTTOMLEFT", 0, -3)
    frame.shortText:SetWidth(width - 16)
    frame.shortText:SetText(table.concat(S.Lines(list, nameOf, S.WhereNow, S.MAX_ROWS), "\n"))
    frame.shortText:Show()
    return y + 17 + (frame.shortText:GetStringHeight() or 0) + 8
end

-- A part of Flow's item tooltip (ItemTip.lua): the recipes you know that use it.
ns:Register("itemTipPart", "usedIn", { order = 18, write = function(tt, _, id)
    if not (id and ns.db and ns.db.crafting) then return end
    for _, line in ipairs(S.TipLines(id, ns.db.crafting, bags)) do
        tt:AddLine(line, 0.6, 0.9, 1, true)
    end
end })
