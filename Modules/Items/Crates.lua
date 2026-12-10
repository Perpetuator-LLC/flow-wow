-------------------------------------------------------------------------------
-- Flow - Items/Crates.lua
-- Waylaid Crates: read, filled with what you have spare, handed in (0.35.654).
--
-- "What are the waylaid crates for? Do I really need them?" (and, in the same
-- breath, 127 Peacebloom and 50 Briarthorn with no plan for them). On WoW:
-- Forever a Waylaid Crate drops anywhere. Read its label (use it) and it
-- becomes a crate of one kind ("Waylaid Crate: Apprentice Herbs"); fill that
-- with a bundle from its list ("20 Peacebloom, 20 Silverleaf, 10 Mageroyal
-- ...", the crate's own words) and it becomes a sealed crate and a Shipping
-- Label, whose quest hands it in for Merchant's Favor, some silver and XP.
-- So a crate is a way to turn spare materials into something.
--
-- Your Flow key, with nothing else to press, out of a fight:
--   * reads an unread crate's label;
--   * fills a crate when one of the bundles on its list is spare: you carry
--     that many over what your professions keep (Disposition: the kept amount);
--   * reads a Shipping Label, which gives you the quest to hand the crate in.
-- Flow Improvements says what each crate takes and what you'd use for it.
-------------------------------------------------------------------------------

local _, ns = ...
local CR = {}
ns.crates = CR

-- Pure: the bundles a crate's words list: "- 20 Peacebloom" -> { { n = 20, name = "Peacebloom" } }.
-- (0.35.766) The game gives the whole list as one tooltip line, its parts joined by line breaks ("Fill the
-- crate with any bundle from the following ... - 10 Stranglekelp - 10 Bruiseweed ...", one break before
-- each "-"), so each line is split first: Flow Improvements said "Journeyman Herbs takes one of: ."
-- with nothing after it.
function CR.Bundles(lines)
    local out, listing = {}, false
    for _, l in ipairs(lines or {}) do
        local whole = type(l.left) == "string" and l.left or (type(l.text) == "string" and l.text or "")
        for text in whole:gmatch("[^\r\n]+") do
            if text:find("Fill the crate", 1, true) then listing = true end
            local n, name = text:match("^%s*%-%s*(%d+)%s+(.-)%s*$")
            if listing and n then out[#out + 1] = { n = tonumber(n), name = name } end
        end
    end
    return out
end

-- Pure: what a bag item is to the crates: "unread" (a Waylaid Crate to read), "fill" (one of a kind
-- to fill), "label" (a Shipping Label to read), or nil.
function CR.Kind(name)
    if type(name) ~= "string" then return nil end
    if name == "Waylaid Crate" then return "unread" end
    if name:find("^Waylaid Crate: ") then return "fill" end
    if name == "Shipping Label" or name:find("Shipping Label", 1, true) then return "label" end
    return nil
end

-- Pure: the bundle to fill with: the first whose material you have spare. bundles: CR.Bundles';
-- spareOf(name) -> how many you carry over what's kept (0 when none). -> bundle, spare (or nil)
function CR.Pick(bundles, spareOf)
    for _, b in ipairs(bundles or {}) do
        local spare = spareOf(b.name) or 0
        if spare >= b.n then return b, spare end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Your bags
-------------------------------------------------------------------------------
local function linesOf(id)
    local G = ns.gear
    local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines("item:" .. id) end)
    return ok and lines or nil
end

-- How many of a material you carry in your bags over what Flow keeps of it (bank not counted: a crate is
-- filled from your bags).
function CR.SpareOf(name)
    local D = ns.disposition
    if not (D and D.EachBagItem) then return 0 end
    local have, id, kept, keepsAll = 0, nil, nil, false
    D:EachBagItem(function(bag, slot, link)
        if (link:match("%[(.-)%]")) == name then
            id = id or tonumber(link:match("item:(%d+)"))
            local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            have = have + ((type(info) == "table" and info.stackCount) or 1)
            local ok, v = pcall(D.Decide, D, bag, slot, link)
            if ok and v then
                if v.keepCount then kept = math.max(kept or 0, v.keepCount)
                elseif v.action == "keep" then keepsAll = true end
            end
        end
    end)
    if keepsAll and not kept then return 0 end
    local bank = (id and ns.skillPlan and ns.skillPlan.BankCount and ns.skillPlan.BankCount(id)) or 0
    -- (What's kept is held in the bank first: K.KeptInBags.)
    local keptInBags = math.max(0, (kept or 0) - bank)
    return math.max(0, have - keptInBags)
end

-- The crate things in your bags: { { id, name, kind, bundles, pick, spare } }.
function CR.Now()
    local out = {}
    local D = ns.disposition
    if not (D and D.EachBagItem) then return out end
    local seen = {}
    D:EachBagItem(function(_, _, link)
        local id = tonumber(link:match("item:(%d+)"))
        local name = link:match("%[(.-)%]")
        local kind = CR.Kind(name)
        if id and kind and not seen[id] then
            seen[id] = true
            local e = { id = id, name = name, kind = kind }
            if kind == "fill" then
                e.bundles = CR.Bundles(linesOf(id))
                e.pick, e.spare = CR.Pick(e.bundles, CR.SpareOf)
            end
            out[#out + 1] = e
        end
    end)
    return out
end

local cache, cacheAt = nil, -10
local function now()
    if cache and GetTime() - cacheAt < 3 then return cache end
    cache, cacheAt = CR.Now(), GetTime()
    return cache
end
ns:On("BAG_UPDATE_DELAYED", function() cacheAt = -10 end)

-- (0.35.863) A label whose quest you've taken (or done) is read: it stays in your bags (its quest asks
-- you to carry it), and the key went on offering to read it. Skipped here, so a crate after it in your
-- bags is still offered (Actions.lua drops any such item too: StarterItems.lua).
function CR.LabelRead(id)
    local SI = ns.starterItems
    return (SI and SI.Gone and SI.Gone(id)) and true or false
end

-- The Flow key: read, fill, or read the label.
ns:Register("action", "crate:use", { order = 2.6, get = function(ctx)
    if ctx.fishing or UnitIsDeadOrGhost("player") then return nil end
    for _, e in ipairs(now()) do
        local icon = ns.api and ns.api.ItemIcon and ns.api.ItemIcon(e.id)
        if e.kind == "unread" then
            return { type = "item", item = "item:" .. e.id, icon = icon, label = "Read the Waylaid Crate's label" }
        elseif e.kind == "label" and not CR.LabelRead(e.id) then
            return { type = "item", item = "item:" .. e.id, icon = icon, label = "Read the Shipping Label (its quest hands the crate in)" }
        elseif e.kind == "fill" and e.pick then
            return { type = "item", item = "item:" .. e.id, icon = icon,
                     label = string.format("Fill %s (%d %s)", e.name, e.pick.n, e.pick.name) }
        end
    end
end })

-- Flow Improvements: what each crate takes.
ns:Register("advisor", "crates", {
    check = function()
        local out = {}
        for _, e in ipairs(now()) do
            if e.kind == "fill" then
                local list = {}
                for i, b in ipairs(e.bundles or {}) do if i <= 5 then list[#list + 1] = b.n .. " " .. b.name end end
                out[#out + 1] = { importance = e.pick and 55 or 30, improves = { "Bags" },
                    text = e.pick and string.format("Fill %s with %d %s (you have %d spare): it becomes a crate to hand in for Merchant's Favor. Your Flow key does it.",
                        e.name, e.pick.n, e.pick.name, e.spare or 0)
                        or (#list > 0 and string.format("%s takes one of: %s. You have none of those spare yet.", e.name, table.concat(list, ", ")))
                        or string.format("%s: Flow couldn't read what it takes from its tooltip (the diagnostics have the words).", e.name) }
            elseif e.kind == "unread" then
                out[#out + 1] = { importance = 45, improves = { "Bags" },
                    text = "Read the Waylaid Crate's label (your Flow key does): it says which materials fill it, for a hand-in that pays Merchant's Favor." }
            end
        end
        return out
    end,
})

function CR.Lines()
    local out = { "Flow: Waylaid Crates in your bags" }
    for _, e in ipairs(CR.Now()) do
        local list = {}
        for _, b in ipairs(e.bundles or {}) do list[#list + 1] = b.n .. " " .. b.name end
        local SI = ns.starterItems
        out[#out + 1] = string.format("  %s [%d]: %s%s%s%s", e.name, e.id, e.kind, #list > 0 and (" (takes one of: " .. table.concat(list, ", ") .. ")") or "",
            e.pick and string.format("; fill with %d %s, %d spare", e.pick.n, e.pick.name, e.spare or 0) or "",
            (e.kind == "label" and SI and SI.Words) and ("; " .. SI.Words(e.id)) or "")
    end
    if #out == 1 then out[#out + 1] = "  none" end
    return out
end
