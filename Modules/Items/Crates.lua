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
-- (0.35.908) "Flow couldn't read what it takes from its tooltip" for both of a player's herb crates, with no
-- words in the diagnostics to say why. The reading now copes with what the game may wrap the list in: colour
-- codes ("|cffffffff- 10 Kingsblood|r"), "|n" line breaks, a bullet instead of the dash, "10x Kingsblood", and
-- "fill" in any case. What it still can't read is printed word for word in the diagnostics (CR.Lines).
function CR.Clean(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n"))
end

function CR.Bundles(lines)
    local out, listing = {}, false
    for _, l in ipairs(lines or {}) do
        local whole = CR.Clean(type(l.left) == "string" and l.left or (type(l.text) == "string" and l.text or ""))
        for text in whole:gmatch("[^\r\n]+") do
            if text:lower():find("fill", 1, true) then listing = true end
            local item = text:gsub("^%s*\226\128\162", "-")   -- (a bullet, as the dash)
            local n, name = item:match("^%s*[%-%*]%s*(%d+)%s*[xX]?%s+(.-)%s*$")
            if not n and listing then n, name = item:match("^%s*(%d+)%s*[xX]%s+(.-)%s*$") end
            if listing and n and name ~= "" then out[#out + 1] = { n = tonumber(n), name = name } end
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
-- The crate's own tooltip, read from its bag slot (the very item you carry, read fresh each time), else from its
-- link: the item-number tooltip is cached for the session at its first read, which may come before the game has
-- the item's words (0.35.908).
local function linesOf(id, bag, slot, link)
    if bag and C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and type(data) == "table" and type(data.lines) == "table" and #data.lines > 0 then
            local lines = {}
            for _, l in ipairs(data.lines) do lines[#lines + 1] = { left = l.leftText or "", right = l.rightText or "" } end
            if #CR.Bundles(lines) > 0 then return lines end
        end
    end
    local G = ns.gear
    local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines(link or ("item:" .. id)) end)
    if ok and type(lines) == "table" and #CR.Bundles(lines) > 0 then return lines end
    local ok2, lines2 = pcall(function() return G and G.TooltipLines and G:TooltipLines("item:" .. id) end)
    return ok2 and lines2 or (ok and lines) or nil
end

-- Pure: a tooltip's words on one line, for the diagnostics ("|" between lines, "/" for a break inside one,
-- "!" for the game's own "|" codes so they show as written).
function CR.Words(lines)
    local parts = {}
    for _, l in ipairs(lines or {}) do
        local t = type(l.left) == "string" and l.left or ""
        if type(l.right) == "string" and l.right ~= "" then t = t .. " [" .. l.right .. "]" end
        parts[#parts + 1] = (t:gsub("|", "!"):gsub("[\r\n]+", " / "))
    end
    return table.concat(parts, " | ")
end

-- How many of an item you carry in your bags, by name (all of them: a quest's crate may use what a profession
-- keeps, CR.Now), and its item number when one is in your bags.
function CR.HaveOf(name)
    local D = ns.disposition
    if not (D and D.EachBagItem) then return 0 end
    local have, id = 0, nil
    D:EachBagItem(function(bag, slot, link)
        if (link:match("%[(.-)%]")) == name then
            id = id or tonumber(link:match("item:(%d+)"))
            local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            have = have + ((type(info) == "table" and info.stackCount) or 1)
        end
    end)
    return have, id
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

-- Pure: a crate's family, the words its quest objectives use: "Waylaid Crate: Journeyman Herbs" -> "Waylaid Crate".
function CR.Family(name)
    if type(name) ~= "string" then return nil end
    return name:match("^(.-):%s") or name
end

-- Families a quest of your log asks you to deliver (CrateSteps.lua sets it at each plan): { [family:lower()] = quest title }.
CR.wanted = {}

-- The crate things in your bags: { { id, name, kind, count, family, bundles, pick, spare, forQuest, words } }.
-- (0.35.908) A crate a quest asks for is filled from everything in your bags (forQuest), not only what's spare
-- over your professions' keep: the quest is what it's for.
-- breathe (26.53.89): called between two steps, for work spread over frames (nil: in one go).
function CR.Now(breathe)
    local out = {}
    breathe = breathe or function() end
    local D = ns.disposition
    if not (D and D.EachBagItem) then return out end
    local seen = {}
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        local name = link:match("%[(.-)%]")
        local kind = CR.Kind(name)
        if not (id and kind) then return end
        local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
        local n = (type(info) == "table" and info.stackCount) or 1
        if seen[id] then seen[id].count = seen[id].count + n return end
        local e = { id = id, name = name, kind = kind, count = n, family = CR.Family(name), link = link }
        seen[id] = e
        if kind == "fill" then
            local lines = linesOf(id, bag, slot, link)
            e.bundles = CR.Bundles(lines)
            if #e.bundles == 0 then e.words = CR.Words(lines) end
        end
        out[#out + 1] = e
        breathe()
    end)
    -- (26.51.10) Which crates to fill at all: sold empty, or filled for a quest or for Favor you'd spend
    -- (CrateValue.lua). Without it (or with the setting "Fill every Waylaid Crate ..."), the old way.
    local CV = ns.crateValue
    if CV and CV.Apply then pcall(CV.Apply, out) end
    for _, e in ipairs(out) do
        breathe()
        if e.kind == "fill" then CR.PickFor(e, breathe) end
    end
    return out
end

-- The bundle a crate is filled with now, by its plan (CrateValue.lua's e.value.act): a quest's crate from
-- everything in your bags but what your crafting plan counts on (CrateShare.lua), a crate for Favor or for the setting from
-- what's spare, a crate to sell not at all.
function CR.PickFor(e, breathe)
    local act = e.value and e.value.act
    local function spare(name)
        if breathe then breathe() end
        return CR.SpareOf(name)
    end
    if act == nil or act == "spare" then
        e.pick, e.spare = CR.Pick(e.bundles, spare)
        if not e.pick and CR.wanted[(e.family or ""):lower()] then
            e.pick, e.spare = CR.Pick(e.bundles, ns.crateShare.Stock)
            e.forQuest = e.pick and true or nil
        end
    elseif act == "quest" then
        e.pick, e.spare = CR.Pick(e.bundles, ns.crateShare.Stock)
        e.forQuest = e.pick and true or nil
    elseif act == "favor" then
        e.pick, e.spare = CR.Pick(e.bundles, spare)
    else
        e.pick, e.spare = nil, nil
    end
end

-- (26.53.89) Kept until your bags or what Flow decides of them change, CR.KEEP s at most (prices, your bank). It was read
-- again every 3 s with nothing changed: all your bags, a verdict for each stack of what a crate takes, up to 23 ms in one
-- frame, and after a fight in the frame everything else begins in.
CR.KEEP = 20
local cache, cacheAt, cacheGen, moves = nil, -1000, nil, 0
local function fresh()
    local age = GetTime() - cacheAt
    -- (Verdicts can be forgotten several times in a row: never read again for that within 3 s, as before.)
    return cache ~= nil and (age < 3 or age < CR.KEEP and cacheGen == ns.disposition.gen)
end
local function now()
    -- (In a dungeon the crates of before stand: which to fill or sell waits until you're out.)
    if not fresh() and not (cache and ns.Paused()) then cache, cacheAt, cacheGen = CR.Now(), GetTime(), ns.disposition.gen end
    return cache
end
CR.Cached = now   -- (CrateSteps.lua: the route's crate steps)
function CR.Forget() cacheAt, moves = -1000, moves + 1 end
ns:On("BAG_UPDATE_DELAYED", CR.Forget)

-- The same for the Flow key, which asks all the time: never worked out while it waits. A few ms a frame, not in a fight, and
-- the list of before stands meanwhile. In a dungeon nothing is filled or read: it waits until you're out.
CR.ROW = "crates: what to fill"
local job
local NONE = {}
function CR.ForKey()
    if ns.Paused() then return NONE end
    if not (fresh() or job or ns.InFight()) then
        local at, gen, was = GetTime(), ns.disposition.gen, moves
        job = ns.perf.Spread(CR.ROW, CR.Now, function(ok, list)
            job = nil
            if ok then cache = list
            elseif ns.problems then ns.problems.Note("lua", "Crates.lua", tostring(list)) end
            -- (Your bags changed meanwhile: it serves until the next one is made.)
            cache, cacheAt, cacheGen = cache or {}, was == moves and at or -1000, gen
        end)
    end
    return cache or NONE
end
CR._Job = function() return job end   -- (tests)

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
    for _, e in ipairs(CR.ForKey()) do
        local icon = ns.api and ns.api.ItemIcon and ns.api.ItemIcon(e.id)
        local have = ns.api.Count(e.id) ~= 0   -- (0: gone since the list was made)
        if have and e.kind == "unread" then
            return { type = "item", item = "item:" .. e.id, icon = icon, label = "Read the Waylaid Crate's label" }
        elseif have and e.kind == "label" and not CR.LabelRead(e.id) then
            return { type = "item", item = "item:" .. e.id, icon = icon, label = "Read the Shipping Label (its quest hands the crate in)" }
        elseif have and e.kind == "fill" and e.pick then
            return { type = "item", item = "item:" .. e.id, icon = icon, questUse = e.forQuest,
                     label = string.format("Fill %s: %d %s", e.name, e.pick.n, e.pick.name) }
        end
    end
end })

-- Flow Improvements: what each crate takes.
ns:Register("advisor", "crates", {
    check = function()
        local out = {}
        for _, e in ipairs(now()) do
            local act = e.value and e.value.act
            if e.kind == "fill" and (act == "sell" or act == "lookup" or act == "keep") then
                -- (26.51.10) Not filled: what it fetches empty against what filling it would cost, in numbers.
                out[#out + 1] = { importance = act == "sell" and 40 or 20, improves = { "Bags" },
                    text = string.format("%s: %s", e.name, tostring(e.reason)) }
            elseif e.kind == "fill" then
                local list = {}
                for i, b in ipairs(e.bundles or {}) do if i <= 5 then list[#list + 1] = b.n .. " " .. b.name end end
                out[#out + 1] = { importance = e.pick and 55 or 30, improves = { "Bags" },
                    text = e.pick and string.format("Fill %s with %d %s (you have %d spare): it becomes a crate to hand in for Merchant's Favor. Your Flow key does it.",
                        e.name, e.pick.n, e.pick.name, e.spare or 0)
                        or (#list > 0 and string.format("%s takes one of: %s. You have none of those spare yet.", e.name, table.concat(list, ", ")))
                        or string.format("%s: Flow couldn't read what it takes from its tooltip (the diagnostics have its words).", e.name) }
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
        out[#out + 1] = string.format("  %s [%d] x%d: %s%s%s%s", e.name, e.id, e.count or 1, e.kind, #list > 0 and (" (takes one of: " .. table.concat(list, ", ") .. ")") or "",
            e.pick and string.format("; fill with %d %s, %d %s", e.pick.n, e.pick.name, e.spare or 0, e.forQuest and "free in your bags (for a quest)" or "spare") or "",
            (e.kind == "label" and SI and SI.Words) and ("; " .. SI.Words(e.id)) or "")
        -- (0.35.908) What the game's tooltip says, word for word, when Flow can't read the list from it.
        if e.kind == "fill" and #list == 0 then
            out[#out + 1] = "    its tooltip: " .. ((e.words and e.words ~= "") and e.words or "(no words: the game hasn't sent them yet)")
        end
    end
    if #out == 1 then out[#out + 1] = "  none" end
    -- (26.51.10) Merchant's Favor, the supply faction, and each crate's numbers (CrateValue.lua).
    local CV = ns.crateValue
    if CV and CV.Lines then
        local ok, lines = pcall(CV.Lines)
        for _, l in ipairs(ok and lines or { "  crate values: " .. tostring(lines) }) do out[#out + 1] = l end
    end
    local CS = ns.crateSteps
    if CS and CS.Lines then for _, l in ipairs(CS.Lines()) do out[#out + 1] = l end end
    return out
end
