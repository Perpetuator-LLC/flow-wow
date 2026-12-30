-------------------------------------------------------------------------------
-- Flow - Items/SpellReagents.lua
-- What each of your spells takes, by the rank you have (26.52.79).
--
-- "My rebirth says that I need a string of thorn seed ... I had bought these a
-- while ago. But it looks like that was maple seed. And so it looks like I can
-- get rid of those because I don't need them anymore. And I need to get [the new
-- one]." Flow knew Maple Seed as "a reagent for Rebirth" by its name, whatever
-- the rank, so it was kept for good and the seed Rebirth asks for now was never
-- mentioned.
--
-- The game says it in the spell's own tooltip ("Reagents: Stranglethorn Seed"),
-- for the rank your spellbook has. So it's read there, for each class spell you
-- know, a few a frame, again when your spells change; no table of ranks. Then:
--   * what a spell takes now is kept (BagPurpose.lua's rule asks SR.Of);
--   * one an earlier rank took goes, and says why ("Rebirth now takes
--     Stranglethorn Seed"). An earlier rank's: Flow saw the spell ask for it
--     before, or the game gives it a lower item level than the one asked now;
--   * one for a rank still to come stays;
--   * you have none of what a spell you use takes, and a vendor sells it: a line
--     in Flow Improvements, and an optional step while a vendor of it is on the
--     way (SR.BUY casts' worth, its price said; never a trip of its own).
-- Where the game doesn't say (no reagent line read yet, another language's words
-- Flow can't find), everything stays as it was.
-- /flow reagents, and "--- spell reagents" in the diagnostics: each spell's line
-- as the game wrote it.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local SR = {}
ns.spellReagents = SR

SR.BUY = 5            -- casts' worth to buy
SR.SLICE = 6          -- tooltips read a frame
SR.DETOUR = 250       -- yards a vendor may be out of your way

-- Item numbers of the reagents Flow has names for (classic's). Only a hint for the price and who sells it: used
-- where the game or the quest data gives that number the same name (SR.IdOf), never on its own.
SR.IDS = {
    ["Maple Seed"] = 17034, ["Stranglethorn Seed"] = 17035, ["Ashwood Seed"] = 17036, ["Hornbeam Seed"] = 17037,
    ["Ironwood Seed"] = 17038, ["Wild Berries"] = 17021, ["Wild Thornroot"] = 17026, ["Ankh"] = 17030,
    ["Symbol of Divinity"] = 17033, ["Light Feather"] = 17056, ["Holy Candle"] = 17028, ["Sacred Candle"] = 17029,
    ["Rune of Teleportation"] = 17031, ["Rune of Portals"] = 17032, ["Arcane Powder"] = 17020, ["Flash Powder"] = 5140,
}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a tooltip's text without its colours and links ("|cffff2020Maple Seed|r": you carry none).
function SR.Plain(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|cn[^:|]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|n", " "):gsub("\n", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Pure: the reagents a spell's tooltip names: { { name, count } }, and the line itself; nil: no such line.
--   lines: { "text", ... }; word: the game's own "Reagents: " (SPELL_REAGENTS), else English
function SR.Parse(lines, word)
    word = SR.Plain(word or "Reagents:"):gsub("%s*%%s.*$", "")
    if word == "" then word = "Reagents:" end
    for i, l in ipairs(lines or {}) do
        local text = SR.Plain(l)
        if text:sub(1, #word) == word then
            local rest = SR.Plain(text:sub(#word + 1))
            local raw = text
            if rest == "" then rest = SR.Plain(lines[i + 1]); raw = text .. " " .. rest end   -- (the names on a line of their own)
            local out = {}
            for part in (rest .. ","):gmatch("%s*(.-)%s*,") do
                local name, n = part:match("^(.-)%s*%((%d+)%)$")
                name = name or part
                if name ~= "" then out[#out + 1] = { name = name, count = tonumber(n) or 1 } end
            end
            return #out > 0 and out or nil, raw
        end
    end
    return nil
end

-- Pure: what a reagent is to you now. reads: { [spell] = { { name, count } } } (what each spell you know takes);
-- family: the spell Flow knows this reagent for by name, or nil; asked: { [spell] = { [reagent] = true } } (what
-- each has asked for before); level(name) -> the game's item level, or nil.
-- -> "now", spell | "past", spell, what it takes now | "later", spell, what it takes now | nil (can't say)
function SR.Judge(name, reads, family, asked, level)
    local spells = {}
    for spell, list in pairs(reads or {}) do
        spells[#spells + 1] = spell
        for _, r in ipairs(list) do if r.name == name then return "now", spell end end
    end
    table.sort(spells)
    local later, laterNow
    for _, spell in ipairs(spells) do
        local now = reads[spell][1] and reads[spell][1].name
        if now and asked and asked[spell] and asked[spell][name] then return "past", spell, now end
        if now and spell == family then
            local mine, its = level and level(name), level and level(now)
            if mine and its and mine < its then return "past", spell, now end
            if mine and its and mine > its then later, laterNow = spell, now end
        end
    end
    if later then return "later", later, laterNow end
    return nil
end
function SR.Words(kind, spell, now)
    if kind == "now" then return "a reagent for " .. spell end
    if kind == "past" then return string.format("%s now takes %s", spell, now) end
    if kind == "later" then return string.format("a reagent for a later rank of %s (yours takes %s)", spell, now) end
    return nil
end

-- Pure: what to buy: { { name, need, spell } }, the spells you use only. used(spell); held(name) -> how many
-- you carry, how many your bank has; sold(name) -> does a vendor Flow knows of sell it
function SR.Lacking(reads, used, held, sold)
    local out, seen, spells = {}, {}, {}
    for spell in pairs(reads or {}) do spells[#spells + 1] = spell end
    table.sort(spells)
    for _, spell in ipairs(spells) do
        for _, r in ipairs(reads[spell]) do
            if not seen[r.name] and used(spell) then
                local bags, bank = held(r.name)
                if (bags or 0) < r.count and ((bank or 0) > 0 or sold(r.name)) then
                    seen[r.name] = true
                    out[#out + 1] = { name = r.name, spell = spell, need = r.count * SR.BUY - (bags or 0), bank = (bank or 0) > 0 and bank or nil }
                end
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
SR.read = {}      -- [spell name] = { id, items = { { name, count } } or false, raw }
local readFor     -- the spellbook read those are for (E:KnownSpells() makes a new one when it changes)
local queue

local function linesOf(id)
    local T, out = C_TooltipInfo, {}
    if T and T.GetSpellByID then
        local ok, data = pcall(T.GetSpellByID, id)
        for _, l in ipairs(ok and type(data) == "table" and data.lines or {}) do out[#out + 1] = A.Safe(l.leftText) or "" end
        if #out > 0 then return out end
    end
    local G = ns.gear
    local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines("spell:" .. id) end)
    for _, l in ipairs(ok and type(lines) == "table" and lines or {}) do out[#out + 1] = A.Safe(l.left) or "" end
    return out
end
-- One spell, the rank you have. -> whether the game had its tooltip ready
function SR.ReadOne(spell)
    local _, _, _, id = A.SpellInfo(spell)
    id = A.Safe(id)
    if type(id) ~= "number" then return true end
    local was = SR.read[spell]
    if was and was.id == id then return true end
    local lines = linesOf(id)
    if #lines == 0 then return false end
    local items, raw = SR.Parse(lines, SPELL_REAGENTS)
    -- (An item the game hasn't loaded yet has no name in it: read again later.)
    for _, r in ipairs(items or {}) do
        if RETRIEVING_ITEM_INFO and r.name:find(RETRIEVING_ITEM_INFO, 1, true) then return false end
    end
    SR.read[spell] = { id = id, items = items or false, raw = raw }
    local store = ns.db and ns.db.spellReagents
    if items and store then
        store.asked[spell] = store.asked[spell] or {}
        for _, r in ipairs(items) do store.asked[spell][r.name] = true end
    end
    return true
end

-- The spells asked about: your class's, that you know (a profession's Basic Campfire isn't one).
function SR.Spells()
    local known = ns.rotation and ns.rotation:KnownSpells() or {}
    local _, class = UnitClass("player")
    local mine = ns:ClassSpellSet(class)
    for _, s in ipairs(ns.db and ns.db.trainer and ns.db.trainer.services or {}) do if s.name then mine[s.name] = true end end
    local BP = ns.bagPurpose
    for _, s in pairs(BP and BP.REAGENT_SPELL or {}) do mine[s] = true end
    local out = {}
    for spell in pairs(known) do
        if mine[spell] or spell:find("^Teleport: ") or spell:find("^Portal: ") then out[#out + 1] = spell end
    end
    table.sort(out)
    return out, known
end

-- What was read, as one string: the bags and the route look again only when it's different (the game says
-- "spells changed" many times over in a session).
function SR.Sig(reads)
    local parts = {}
    for spell, list in pairs(reads or {}) do
        local names = {}
        for _, r in ipairs(list) do names[#names + 1] = r.name .. "*" .. r.count end
        parts[#parts + 1] = spell .. "=" .. table.concat(names, "+")
    end
    table.sort(parts)
    return table.concat(parts, ";")
end
local lastSig
local function changed()
    local sig = SR.Sig(SR.Reads())
    if sig == lastSig then return end
    lastSig = sig
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("spell reagents") end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("what your spells take was read") end
end
-- Reads what isn't read yet, a few a frame; says so to the bags and the route when it's through.
function SR.Scan()
    if queue then return end
    local spells, known = SR.Spells()
    if #spells == 0 then return end
    queue = { spells = spells, known = known, at = 1, again = false }
    local function step()
        if not queue then return end
        if InCombatLockdown() then C_Timer.After(3, step) return end
        for _ = 1, SR.SLICE do
            local spell = queue.spells[queue.at]
            if not spell then
                -- (A spell you no longer know, a talent given back, takes nothing.)
                for name in pairs(SR.read) do if not queue.known[name] then SR.read[name] = nil end end
                readFor = queue.known
                local again = queue.again
                queue = nil
                SR.tries = again and (SR.tries or 0) + 1 or 0
                if again and SR.tries < 5 then C_Timer.After(10, SR.Scan) end
                changed()
                return
            end
            local ok, had = pcall(SR.ReadOne, spell)
            if not (ok and had) then queue.again = true end
            queue.at = queue.at + 1
        end
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end
function SR.Ready() return readFor ~= nil end

-- { [spell] = { { name, count } } }: what's been read, the spells that take something.
function SR.Reads()
    local out = {}
    for spell, r in pairs(SR.read) do if r.items then out[spell] = r.items end end
    return out
end

-- A reagent's item number: its own when you carry one or the game knows the name, else the hint, checked.
function SR.IdOf(name)
    if type(name) ~= "string" then return nil end
    if A.ItemInfo then
        local ok, _, link = pcall(A.ItemInfo, name)
        local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then return id end
    end
    local id = SR.IDS[name]
    if not id then return nil end
    local okI, its = pcall(A.ItemInfo, id)
    if okI and type(its) == "string" then return its == name and id or nil end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local Q = ns.quests
    local okQ, item = pcall(function() return Q and Q.QuestieGet and Q:QuestieGet("GetItem", id) end)
    return okQ and type(item) == "table" and item.name == name and id or nil
end
function SR.LevelOf(name)
    local id = SR.IdOf(name)
    if not id then return nil end
    local ok, _, _, _, level = pcall(A.ItemInfo, id)
    return ok and tonumber(level) or nil
end

-- What a reagent is to you now (SR.Judge): "now" | "past" | "later" | nil, and the words.
function SR.Of(name)
    if not SR.Ready() then return nil end
    local family = ns.bagPurpose and ns.bagPurpose.REAGENT_SPELL[name]
    local kind, spell, now = SR.Judge(name, SR.Reads(), family, ns.db.spellReagents and ns.db.spellReagents.asked, SR.LevelOf)
    return kind, SR.Words(kind, spell, now), spell
end

local function heldOf(name)
    local id = SR.IdOf(name)
    if not id then return 0, 0 end
    local bank = ns.db.bank and type(ns.db.bank.items) == "table" and tonumber(ns.db.bank.items[id]) or 0
    return A.Count(id), bank
end
local function sellersOf(name)
    local id = SR.IdOf(name)
    local SP = ns.skillPlan
    if not (id and SP and SP.VendorPoints) then return id, {}, {} end
    local ok, pts, _, names = pcall(SP.VendorPoints, id)
    return id, ok and pts or {}, ok and names or {}
end
-- What a vendor asks for one: the price you saw there, else four times what one pays for it (the game's usual
-- mark-up), said as "about". -> copper or nil, and whether it's only that guess
function SR.PriceOf(id)
    local seen = id and ns.db.prices and ns.db.prices[id]
    if seen then return seen, false end
    local ok, sell = pcall(function() return (select(11, A.ItemInfo(id))) end)
    sell = ok and tonumber(sell) or nil
    if sell and sell > 0 then return sell * 4, true end
    return nil
end
function SR.ToBuy()
    if not SR.Ready() then return {} end
    return SR.Lacking(SR.Reads(), function(s) return ns.spellUse and ns.spellUse.Of(s) ~= nil end, heldOf,
        function(name)
            local id, _, names = sellersOf(name)
            return id ~= nil and (#names > 0 or (ns.db.prices and ns.db.prices[id] ~= nil))
        end)
end

-------------------------------------------------------------------------------
-- Flow Improvements, and a step where a vendor is on the way
-------------------------------------------------------------------------------
-- Pure: the row's words. price: copper each or nil; about: a guess; who: a vendor's name or nil.
function SR.RowText(b, price, about, who, money)
    if b.bank then
        return string.format("Take %s out of your bank: %s takes it now, and you carry none (%d in the bank)", b.name, b.spell, b.bank)
    end
    return string.format("Buy %d %s for %s: you have none%s%s", b.need, b.name, b.spell,
        price and string.format(" (%s%s each)", about and "about " or "", money(price)) or "",
        who and (". " .. who .. " sells it: a stop when you pass") or "")
end
ns:Register("advisor", "spellReagents", { check = function()
    local out = {}
    local money = ns.auction and ns.auction.Money or ns.Money
    for _, b in ipairs(SR.ToBuy()) do
        local id, _, names = sellersOf(b.name)
        local price, about = SR.PriceOf(id)
        out[#out + 1] = { importance = 45, text = SR.RowText(b, price, about, names[1], money), improves = { b.spell },
            goalKey = not b.bank and ("buy:" .. tostring(id)) or nil, hideAs = "reagent " .. b.name }
    end
    return out
end })

-- Pure: the step. pts: vendors' spots on this continent; names: who; price: copper each or nil.
function SR.Step(b, id, pts, names, price, about, buys)
    if b.bank or not id or #(pts or {}) == 0 then return nil end
    return {
        key = "buy:" .. id, kind = "merchant", optional = true, weight = 1.2, detour = SR.DETOUR, points = pts, npcs = names,
        cost = price and price * b.need or nil, buys = buys,
        title = b.spell, text = string.format("Buy %d %s (for %s)", b.need, b.name, b.spell),
        because = string.format("%s takes %s, and you carry none.", b.spell, b.name),
        details = { string.format("%s's tooltip asks for it at the rank you have.", b.spell),
                    price and string.format("%s%s each, %s in all.", about and "About " or "", ns.Money(price), ns.Money(price * b.need)) or nil,
                    "Only on the route when a vendor of it is on your way." },
    }
end
ns:Register("navGoal", "spellReagents", { collect = function()
    local goals = {}
    for _, b in ipairs(SR.ToBuy()) do
        local id, pts, names = sellersOf(b.name)
        local price, about = SR.PriceOf(id)
        local SP = ns.skillPlan
        local buys = id and SP and SP.VendorBuys and SP.VendorBuys(id, b.name, b.need) or nil
        if buys then buys.price = price end
        goals[#goals + 1] = SR.Step(b, id, pts, names, price, about, buys)
    end
    return goals
end })

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function SR.Lines()
    local api = {}
    for name in pairs(C_Spell or {}) do if type(name) == "string" and name:find("eagent") then api[#api + 1] = name end end
    table.sort(api)
    local n, takes = 0, {}
    for spell, r in pairs(SR.read) do
        n = n + 1
        if r.items then takes[#takes + 1] = spell end
    end
    table.sort(takes)
    local out = { string.format("Flow: spell reagents: %s; %d spell(s) read, %d take something; the game's word \"%s\"; reagent calls in C_Spell: %s",
        SR.Ready() and "read" or "not read yet", n, #takes, tostring(SPELL_REAGENTS), #api > 0 and table.concat(api, ", ") or "none") }
    for _, spell in ipairs(takes) do
        local r = SR.read[spell]
        local names = {}
        for _, it in ipairs(r.items) do
            local bags, bank = heldOf(it.name)
            names[#names + 1] = string.format("%s x%d [%s] (you have %d, bank %d)", it.name, it.count, tostring(SR.IdOf(it.name)), bags, bank)
        end
        out[#out + 1] = string.format("  %s [%d], used: %s: \"%s\" -> %s", spell, r.id, tostring(ns.spellUse and ns.spellUse.Of(spell)), tostring(r.raw),
            table.concat(names, "; "))
    end
    for name in pairs(ns.bagPurpose and ns.bagPurpose.REAGENT_SPELL or {}) do
        local id = SR.IDS[name]
        if id and A.Count(id) > 0 then
            local kind, words = SR.Of(name)
            out[#out + 1] = string.format("  you carry %s (item level %s): %s%s", name, tostring(SR.LevelOf(name)), tostring(kind or "can't say, kept"),
                words and (", " .. words) or "")
        end
    end
    for _, b in ipairs(SR.ToBuy()) do
        local id, pts, names = sellersOf(b.name)
        out[#out + 1] = string.format("  to buy: %d %s for %s; %d vendor(s), %d spot(s) on this continent, price %s", b.need, b.name, b.spell, #names, #pts,
            tostring(SR.PriceOf(id)))
    end
    return out
end
ns.commands.reagents = function()
    for i, l in ipairs(SR.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

ns:OnLoad(function(saved)
    saved.spellReagents = type(saved.spellReagents) == "table" and saved.spellReagents or {}
    saved.spellReagents.asked = type(saved.spellReagents.asked) == "table" and saved.spellReagents.asked or {}
end)
ns:PerCharacter("spellReagents")   -- (what your own ranks have asked for)
ns:On("PLAYER_ENTERING_WORLD", function() ns.startUp.Queue("what your spells use up", "advice", function() SR.Scan() end, 12) end)
for _, ev in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB" }) do
    ns:On(ev, function()
        -- (Several come at once, and at login before the spellbook is in: one read a little after the last.)
        SR.askedAt = GetTime()
        local mine = SR.askedAt
        if SR.Ready() then C_Timer.After(3, function() if SR.askedAt == mine then SR.Scan() end end) end
    end)
end
