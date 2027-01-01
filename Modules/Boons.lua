-- Lasting bonuses ("boons"): what the game itself says about them (0.35.939).
--
-- "I'd like to get a sleeping bag and a well-fed, because my understanding is
-- that well-fed can give +5% XP and the sleeping bag +3%." Guides say so, and
-- one says the bag gives none; nothing had been read from the game. So before
-- Flow plans anything around a bonus, it gathers what the game says:
--   * each buff on you whose own text speaks of experience (and the buffs the
--     boons below name, whatever their text says): name, spell, time, text;
--   * food and other consumables in your bags whose tooltip does;
--   * a boon's item (in your bags or bank, its tooltip, its cooldown) and the
--     quest chain that gives it, each part done / in your log / still to take;
--   * what a kill paid, by the creature's level and yours, with and without
--     those buffs: the same creature with and without one says what it's worth
--     and whether two add up.
-- It changes nothing you see: /flow boons and the diagnostics print it.
--
-- A boon is a registration, so the next one (a tent, a faster mount, a bigger
-- bag from a chain) is one more line, not this file again:
--   ns:Register("boon", "sleepingBag", { name, item = itemID, quest = the quest
--       that gives it, aura = its buff's name, says = what guides claim })
-- Only game ID numbers and our own words are here; the chain's quests are asked
-- of Questie when it's installed, never copied (CLAUDE.md, "Data rules").

local _, ns = ...
local A = ns.api
local BN = {}
ns.boons = BN

BN.MAX_SEEN = 40     -- buff texts kept
BN.MAX_KILLS = 80    -- kinds of kill kept (creature level, your level, buffs)

ns:Register("boon", "sleepingBag", { name = "Cozy Sleeping Bag", item = 211527, quest = 79976, aura = "Well-Rested",
    says = "guides: +1% XP a minute lying in it, 3% at most, for 2 hours; one guide: no XP at all" })
ns:Register("boon", "wellFed", { name = "Well Fed", aura = "Well Fed",
    says = "guides: +5% XP from kills, 15 minutes; all cooked food, or only some" })

ns:OnLoad(function(saved)
    saved.boons = saved.boons or {}
    saved.boons.seen = saved.boons.seen or {}     -- what a buff's text said: game facts, for every character
    saved.boons.kills = saved.boons.kills or {}   -- what kills paid: this character's
    saved.boons.cd = saved.boons.cd or {}         -- (0.35.1030) a boon item's wait as the game said it: game facts
end)
ns:PerCharacter("boons.kills")
ns:PerCharacter("boons.dish")   -- (26.52.30) the Well Fed dish last picked to buy

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The first line of a tooltip that speaks of experience, or nil.
function BN.SaysXP(lines)
    for _, l in ipairs(lines or {}) do
        if type(l) == "string" and l:lower():find("experience", 1, true) then return l end
    end
    return nil
end

-- A kill's experience line: "Thistle Boar dies, you gain 120 experience. (+60 exp Rested bonus)"
-- -> 120, "+60 exp Rested bonus" (the second nil when the line has no brackets). nil: not such a line.
function BN.ParseXP(msg)
    if type(msg) ~= "string" then return nil end
    local xp = msg:match("(%d[%d,%.]*)%s+experience")
    if not xp then return nil end
    xp = tonumber((xp:gsub("[,%.]", "")))
    if not xp then return nil end
    local extra
    for part in msg:gmatch("%((.-)%)") do extra = extra and (extra .. "; " .. part) or part end
    return xp, extra
end

-- The buffs a kill was made under, as one word for the record: "none", or the names in order.
function BN.BuffWord(names)
    if type(names) ~= "table" or #names == 0 then return "none" end
    local list = {}
    for _, n in ipairs(names) do list[#list + 1] = tostring(n) end
    table.sort(list)
    return table.concat(list, " + ")
end

-- Keep one kill: store[key] = { n, min, max, last, extra, t }. Returns the key (nil: nothing kept).
-- mobLevel may be nil (the game didn't say): kept under "?".
function BN.AddKill(store, mobLevel, myLevel, buffWord, xp, extra, now, max)
    if type(store) ~= "table" or type(xp) ~= "number" or xp <= 0 then return nil end
    local key = string.format("%s|%s|%s", tostring(mobLevel or "?"), tostring(myLevel or "?"), tostring(buffWord or "none"))
    local e = store[key]
    if not e then
        local n, oldest, oldestKey = 0, math.huge, nil
        for k, v in pairs(store) do
            n = n + 1
            if (v.t or 0) < oldest then oldest, oldestKey = v.t or 0, k end
        end
        if n >= (max or BN.MAX_KILLS) and oldestKey then store[oldestKey] = nil end
        e = { n = 0, min = xp, max = xp }
        store[key] = e
    end
    e.n = e.n + 1
    e.min, e.max = math.min(e.min, xp), math.max(e.max, xp)
    e.last, e.extra, e.t = xp, extra, now
    return key
end

-- The kills as lines, the same creature and character level together so the buffs can be compared:
-- "  a level 33 creature at level 34: 212 XP with none (6 kills); 223 XP with Well Fed (3 kills, +5.2%)".
function BN.KillLines(store)
    local groups, order = {}, {}
    for key, e in pairs(store or {}) do
        local mob, me, word = key:match("^(.-)|(.-)|(.*)$")
        if mob then
            local g = mob .. "|" .. me
            if not groups[g] then groups[g] = { mob = mob, me = me, rows = {} }; order[#order + 1] = g end
            table.insert(groups[g].rows, { word = word, e = e })
        end
    end
    table.sort(order)
    local out = {}
    for _, g in ipairs(order) do
        local grp = groups[g]
        table.sort(grp.rows, function(a, b) return a.word == "none" and b.word ~= "none" or (a.word ~= "none") == (b.word ~= "none") and a.word < b.word end)
        local base = grp.rows[1].word == "none" and grp.rows[1].e.max or nil
        local parts = {}
        for _, r in ipairs(grp.rows) do
            local e = r.e
            local xp = e.min == e.max and tostring(e.max) or (e.min .. "-" .. e.max)
            local more = ""
            if base and r.word ~= "none" and base > 0 then more = string.format(", %+.1f%%", (e.max / base - 1) * 100) end
            parts[#parts + 1] = string.format("%s XP with %s (%d kill%s%s%s)", xp, r.word, e.n, e.n == 1 and "" or "s", more,
                e.extra and (", the game's line added: " .. e.extra) or "")
        end
        out[#out + 1] = string.format("  a level %s creature at level %s: %s", grp.mob, grp.me, table.concat(parts, "; "))
    end
    return out
end

-- A boon's quest chain, first part first. get(id) -> { name, level, raw = { preQuestSingle, preQuestGroup } }.
-- Where several quests lead to the next part (one a faction), the one you did or carry is the part;
-- with neither, all of them are named. Returns { { ids = { id, ... }, state = "done" / "log" / "todo" } }.
function BN.Chain(last, get, done, inLog, max)
    local out, at, seen = {}, { last }, {}
    for _ = 1, max or 20 do
        if #at == 0 then break end
        local pick, state
        for _, id in ipairs(at) do
            if done(id) then pick, state = id, "done" break end
            if inLog(id) then pick, state = id, "log" break end
        end
        table.insert(out, 1, { ids = pick and { pick } or at, state = state or "todo" })
        local q = get(pick or at[1])
        local raw = q and q.raw or {}
        local before = {}
        for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
            local list = raw[field]
            if type(list) == "number" then list = { list } end
            for _, id in ipairs(type(list) == "table" and list or {}) do
                if not seen[id] then seen[id] = true; before[#before + 1] = id end
            end
        end
        at = before
    end
    return out
end

BN.STATE = { done = "done", log = "in your log", todo = "to take" }
function BN.ChainLines(chain, nameOf)
    local out = {}
    for i, part in ipairs(chain or {}) do
        local names = {}
        for _, id in ipairs(part.ids) do names[#names + 1] = string.format("%s [%d]", tostring(nameOf(id) or "?"), id) end
        out[#out + 1] = string.format("    %d. %s: %s", i, table.concat(names, " or "), BN.STATE[part.state] or tostring(part.state))
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------

local function watched()
    local names = {}
    for _, b in ns:Each("boon") do if b.aura then names[b.aura] = true end end
    return names
end

local function tipText(data)
    local lines = {}
    if type(data) == "table" and type(data.lines) == "table" then
        for _, l in ipairs(data.lines) do
            local t = A.Safe(l.leftText)
            if type(t) == "string" and t ~= "" then lines[#lines + 1] = t end
        end
    end
    return lines
end
BN.TipText = tipText   -- (26.52.28: Flow Buffs reads a weapon's lines with it)

-- Your buffs that matter here: { { name, spell, left, stacks, lines, xp } }, and false as a second
-- return when the game wouldn't show your buffs (in some fights it won't).
function BN.Auras()
    local out, names = {}, watched()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return out, false end
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return out, false end
        if not a then break end
        local name = A.Safe(a.name)
        if name == nil then return out, false end
        local lines = {}
        if C_TooltipInfo and C_TooltipInfo.GetUnitAura then
            local okT, data = pcall(C_TooltipInfo.GetUnitAura, "player", i, "HELPFUL")
            if okT then lines = tipText(data) end
        end
        local xp = BN.SaysXP(lines)
        if xp or names[name] then
            local expires = A.Safe(a.expirationTime)
            out[#out + 1] = { name = name, spell = A.Safe(a.spellId), stacks = A.Safe(a.applications),
                left = type(expires) == "number" and expires > 0 and expires - GetTime() or nil,
                dur = A.Safe(a.duration), lines = lines, xp = xp }
        end
    end
    return out, true
end

-- Remember what a buff's text said (the game's word, kept between sessions).
function BN.Remember(seen, aura, day)
    if type(seen) ~= "table" or not aura.name then return end
    local key = tostring(aura.spell or aura.name)
    if not seen[key] then
        local n = 0
        for _ in pairs(seen) do n = n + 1 end
        if n >= BN.MAX_SEEN then return end
    end
    local text = table.concat(aura.lines or {}, " | ")
    seen[key] = { name = aura.name, spell = aura.spell, text = text ~= "" and text or (seen[key] and seen[key].text) or nil,
        dur = type(aura.dur) == "number" and aura.dur > 0 and math.floor(aura.dur + 0.5) or (seen[key] and seen[key].dur) or nil,
        stacks = aura.stacks, xp = aura.xp and true or false, day = day }
end

local function itemLines(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return {} end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    return ok and tipText(data) or {}
end

-- Consumables in your bags whose tooltip speaks of experience or of being well fed: { { id, name, n, line, xp, fed } }.
function BN.BagItems()
    local out, seen = {}, {}
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return out end
    for bag = 0, 4 do
        local okN, slots = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, okN and tonumber(slots) or 0 do
            local okI, id = pcall(C.GetContainerItemID, bag, slot)
            if okI and type(id) == "number" and not seen[id] then
                seen[id] = true
                local class
                if C_Item and C_Item.GetItemInfoInstant then
                    local okC, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
                    class = okC and classID or nil
                end
                if class == 0 then
                    local lines = itemLines(id)
                    local line, fed = BN.SaysXP(lines), nil
                    for _, l in ipairs(lines) do if l:lower():find("well fed", 1, true) then fed = l break end end
                    line = line or fed
                    if line then
                        out[#out + 1] = { id = id, name = lines[1], n = A.Count and A.Count(id) or 0, line = line, xp = BN.SaysXP(lines) ~= nil, fed = fed ~= nil }
                    end
                end
            end
        end
    end
    return out
end

local function clock(s)
    if type(s) ~= "number" then return "no end" end
    if s >= 3600 then return string.format("%.1f h", s / 3600) end
    return string.format("%d min", math.floor(s / 60 + 0.5))
end

-- A kill's XP line: kept with the creature's level and the buffs you had.
local lastDead   -- { level, t }: your target as it died
ns:On("UNIT_HEALTH", function(unit)
    if unit ~= "target" then return end
    local S = A.Safe
    if S(UnitExists("target")) and not S(UnitIsPlayer("target")) and S(UnitIsDead("target")) then
        local lv = S(UnitLevel("target"))
        lastDead = { level = type(lv) == "number" and lv > 0 and lv or nil, t = GetTime() }
    end
end)
function BN.OnXP(msg)
    msg = A.Safe(msg)
    if type(msg) ~= "string" or not msg:find(" dies", 1, true) then return end   -- (a kill's line; quests and discoveries say it otherwise)
    local xp, extra = BN.ParseXP(msg)
    if not xp then return end
    local auras, readable = BN.Auras()
    local names = {}
    for _, a in ipairs(auras) do
        names[#names + 1] = a.name .. ((tonumber(a.stacks) or 0) > 1 and (" x" .. a.stacks) or "")
        BN.Remember(ns.db.boons.seen, a, date("%Y-%m-%d"))
    end
    local word = readable and BN.BuffWord(names) or "buffs hidden by the game"
    local level = lastDead and GetTime() - lastDead.t <= 5 and lastDead.level or nil
    BN.AddKill(ns.db.boons.kills, level, A.Safe(UnitLevel("player")), word, xp, extra, time())
end
ns:On("CHAT_MSG_COMBAT_XP_GAIN", function(msg) pcall(BN.OnXP, msg) end)

-------------------------------------------------------------------------------
-- Saying it
-------------------------------------------------------------------------------

function BN.Lines()
    local out = { "lasting bonuses: what the game says (guides' claims are marked)" }
    if ns.xpBonus and ns.xpBonus.Lines then
        local okX, more = pcall(ns.xpBonus.Lines)
        for _, l in ipairs(okX and more or { "  Get my XP bonuses: its lines failed: " .. tostring(more) }) do out[#out + 1] = l end
    end
    local Q = ns.quests
    local function get(id) return Q and Q.QuestieGet and Q:QuestieGet("GetQuest", id) or nil end
    local auras, readable = BN.Auras()
    local up = {}
    for _, a in ipairs(auras) do
        up[a.name] = a
        BN.Remember(ns.db.boons.seen, a, date("%Y-%m-%d"))
    end
    for key, b in ns:Each("boon") do
        out[#out + 1] = string.format("  %s (%s): %s", tostring(b.name), key, tostring(b.says or "nothing claimed"))
        if b.aura then
            local a = up[b.aura]
            if a then
                out[#out + 1] = string.format("    its buff %s is on you: spell %s, %s left%s; its text: %s", b.aura, tostring(a.spell or "?"), clock(a.left),
                    (tonumber(a.stacks) or 0) > 1 and (", " .. a.stacks .. " stacks") or "", #a.lines > 0 and table.concat(a.lines, " | ") or "none readable")
                out[#out + 1] = "    does its text speak of experience: " .. (a.xp and "yes" or (#a.lines > 0 and "NO" or "can't tell"))
            else
                out[#out + 1] = string.format("    its buff %s isn't on you%s", b.aura, readable and "" or " (or the game is hiding your buffs just now)")
            end
        end
        if b.item then
            local bags = A.Count and A.Count(b.item) or 0
            local bank = (ns.skillPlan and ns.skillPlan.BankCount and ns.skillPlan.BankCount(b.item)) or 0   -- (26.51.45: the one reader)
            local line = string.format("    item %d: %d in your bags, %d in your bank", b.item, bags, bank)
            if bags > 0 then
                local lines = itemLines(b.item)
                line = line .. "; its tooltip: " .. (#lines > 0 and table.concat(lines, " | ") or "not readable")
                if C_Container and C_Container.GetItemCooldown then
                    local ok, start, dur = pcall(C_Container.GetItemCooldown, b.item)
                    start, dur = ok and A.Safe(start) or nil, ok and A.Safe(dur) or nil
                    if type(start) == "number" and type(dur) == "number" and dur > 0 then
                        line = line .. string.format("; ready again in %s of %s", clock(start + dur - GetTime()), clock(dur))
                    end
                end
            end
            out[#out + 1] = line
        end
        if b.quest then
            if not get(b.quest) then
                out[#out + 1] = string.format("    its quest %d: the quest data doesn't have it (Questie not installed, or not this quest)", b.quest)
            else
                local chain = BN.Chain(b.quest, get, function(id) return Q:IsCompleted(id) end, function(id) return Q:InLog(id) end)
                local left = 0
                for _, part in ipairs(chain) do if part.state ~= "done" then left = left + 1 end end
                out[#out + 1] = string.format("    its quest chain: %d part(s), %d left", #chain, left)
                for _, l in ipairs(BN.ChainLines(chain, function(id) local q = get(id) return q and string.format("%s (level %s)", tostring(q.name), tostring(q.level)) end)) do
                    out[#out + 1] = l
                end
            end
        end
    end
    local n = 0
    for _, a in ipairs(auras) do
        if a.xp then
            n = n + 1
            out[#out + 1] = string.format("  on you now, its text speaks of experience: %s [spell %s], %s left: %s", a.name, tostring(a.spell or "?"), clock(a.left), table.concat(a.lines, " | "))
        end
    end
    if n == 0 then out[#out + 1] = "  on you now: no buff whose text speaks of experience" .. (readable and "" or " (the game is hiding your buffs just now)") end
    local items = BN.BagItems()
    if #items == 0 then out[#out + 1] = "  in your bags: nothing to eat or use whose tooltip speaks of experience or Well Fed" end
    for _, it in ipairs(items) do
        out[#out + 1] = string.format("  in your bags: %d x %s [%d]: %s%s", it.n, tostring(it.name), it.id, it.line, it.xp and "" or " (no word of experience)")
    end
    local keys = {}
    for k in pairs(ns.db.boons.seen) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local s = ns.db.boons.seen[k]
        out[#out + 1] = string.format("  seen %s: %s [spell %s]%s%s: %s", tostring(s.day), tostring(s.name), tostring(s.spell or "?"),
            s.dur and (", lasts " .. clock(s.dur)) or "", (tonumber(s.stacks) or 0) > 1 and (", " .. s.stacks .. " stacks") or "", tostring(s.text or "no text read"))
    end
    local kills = BN.KillLines(ns.db.boons.kills)
    out[#out + 1] = #kills == 0 and "  kills: none recorded yet" or "  what kills paid (the same creature level with and without a buff says what it's worth):"
    for i = 1, math.min(#kills, 30) do out[#out + 1] = kills[i] end
    return out
end

ns.commands.boons = function()
    for i, l in ipairs(BN.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "boons", { order = 63, title = "Lasting bonuses", lines = {
    "/flow boons: what the game says about the bonuses worth a detour (the Cozy Sleeping Bag, Well Fed): the buff's own text and time, the food in your bags, the bag's quest chain, and what kills paid with and without each buff.",
    "The route choice Get my XP bonuses (route menu, off as it comes) puts the bag's quest chain and Well Fed cooking on your route.",
} })

-------------------------------------------------------------------------------
-- What a boon gives (0.35.1030): the game's word when Flow has read it, else the guides'
-- "Get my XP bonuses" (Nav/XpBonuses.lua) says "about" until the buff's own text has been read on you,
-- by you or by a player who shared it (Facts.lua: "X" lines, Learned/Facts.lua xpBuffs).
-------------------------------------------------------------------------------

-- The guides' numbers (method.gg, warcraft.wiki.gg, Warcraft Tavern, RankedBoost, Nov-Dec 2026):
-- pct of XP, on what ("all", "kills", "quests"), for how long, and the bag's wait before it's ready again.
BN.GUIDE = {
    sleepingBag = { pct = 3, on = "all", secs = 7200, cd = 3600 },
    wellFed = { pct = 5, on = "kills", secs = 900 },
}

-- Pure: a buff's text -> { pct, on, secs } (nil: its text doesn't speak of experience).
-- lines: the tooltip's lines, or one string with them joined by " | " (as BN.Remember keeps them).
-- dur: the buff's whole time in seconds, when the game said.
function BN.ReadEffect(lines, dur)
    if type(lines) == "string" then
        local list = {}
        for part in lines:gmatch("[^|]+") do list[#list + 1] = part end
        lines = list
    end
    local line = BN.SaysXP(lines)
    if not line then return nil end
    local low = line:lower()
    local pct = tonumber(low:match("(%d+%.?%d*)%s*%%"))
    local on = "all"
    if low:find("kill", 1, true) or low:find("monster", 1, true) or low:find("creature", 1, true) then on = "kills"
    elseif low:find("quest", 1, true) then on = "quests" end
    local secs = type(dur) == "number" and dur > 0 and math.floor(dur + 0.5) or nil
    return { pct = pct, on = on, secs = secs }
end

-- Pure: what a boon gives, and whether the game said so.
--   seen: ns.db.boons.seen (what buffs' texts said here); shared: Facts' shared list ({ xpBuffs = { [key] = { pct, on, secs } } }).
-- -> { pct, on, secs, cd, read = true (the game's word) / false (the guides'), from = "game" / "shared" / "guides" }
--   cds: ns.db.boons.cd, the item's wait as the game said it.
function BN.Effect(key, seen, shared, cds)
    local guide = BN.GUIDE[key] or {}
    local def = ns:Get("boon", key)
    local out = { pct = guide.pct, on = guide.on, secs = guide.secs, cd = guide.cd, read = false, from = "guides" }
    local own = type(cds) == "table" and cds[key]
    if type(own) == "number" and own > 0 then out.cd = own end
    for _, s in pairs(type(seen) == "table" and seen or {}) do
        if type(s) == "table" and def and s.name == def.aura and s.text then
            local e = BN.ReadEffect(s.text, s.dur)
            if e and e.pct then
                out.pct, out.on, out.secs, out.read, out.from = e.pct, e.on, e.secs or out.secs, true, "game"
                return out
            end
        end
    end
    local sh = type(shared) == "table" and type(shared.xpBuffs) == "table" and shared.xpBuffs[key]
    if type(sh) == "table" and tonumber(sh.pct) then
        out.pct, out.on, out.secs, out.read, out.from = tonumber(sh.pct), sh.on or out.on, tonumber(sh.secs) or out.secs, true, "shared"
    end
    return out
end
function BN.EffectNow(key)
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared() or nil
    return BN.Effect(key, ns.db.boons and ns.db.boons.seen, sh, ns.db.boons and ns.db.boons.cd)
end

local ON_WORDS = { all = "XP", kills = "XP from kills", quests = "XP from quests" }
-- Pure: "about +3% XP for 2 hours" (guides) / "+3% XP from kills for 15 min" (the game's word).
function BN.EffectText(e)
    if type(e) ~= "table" or not e.pct then return "an XP bonus (how much isn't known)" end
    local pct = (e.pct == math.floor(e.pct)) and string.format("%d", e.pct) or string.format("%.1f", e.pct)
    local s = string.format("%s+%s%% %s", e.read and "" or "about ", pct, ON_WORDS[e.on] or "XP")
    if e.secs then s = s .. " for " .. (e.secs >= 3600 and string.format("%g hours", e.secs / 3600) or string.format("%d min", math.floor(e.secs / 60 + 0.5))) end
    return s
end

-- Pure: what the game's text says, as a share line ("X|key|pct|on|secs"), for each boon read here.
function BN.ShareLines(seen)
    local out = {}
    for key in pairs(BN.GUIDE) do
        local e = BN.Effect(key, seen, nil)
        if e.read and e.from == "game" and e.pct then
            out[#out + 1] = string.format("X|%s|%s|%s|%d", key, tostring(e.pct), e.on or "all", e.secs or 0)
        end
    end
    table.sort(out)
    return out
end
-- Pure: one shared list's xpBuffs into `into.xpBuffs` (Facts.lua F.Shared).
function BN.SharedInto(into, data)
    into.xpBuffs = into.xpBuffs or {}
    for key, e in pairs(type(data) == "table" and type(data.xpBuffs) == "table" and data.xpBuffs or {}) do
        if BN.GUIDE[key] and type(e) == "table" and tonumber(e.pct) then
            into.xpBuffs[key] = { pct = tonumber(e.pct), on = e.on, secs = tonumber(e.secs) }
        end
    end
end

-- The bag's wait before it's ready again, as the game said it (kept when the bag is cooling down).
function BN.NoteCooldown(key, item)
    if not (item and C_Container and C_Container.GetItemCooldown) then return nil end
    local ok, start, dur = pcall(C_Container.GetItemCooldown, item)
    start, dur = ok and A.Safe(start) or nil, ok and A.Safe(dur) or nil
    if type(start) ~= "number" or type(dur) ~= "number" then return nil end
    if dur > 2 then   -- (more than the global cooldown: the item's own wait)
        ns.db.boons.cd[key] = math.floor(dur + 0.5)
        return start + dur - GetTime()
    end
    return 0
end

-- Pure: the quests of every boon's chain still to do -> { [questID] = boonKey }.
-- chains: { [boonKey] = BN.Chain(...) }.
function BN.ChainSet(chains)
    local set = {}
    for key, chain in pairs(chains or {}) do
        for _, part in ipairs(chain) do
            if part.state ~= "done" then
                for _, id in ipairs(part.ids) do set[id] = key end
            end
        end
    end
    return set
end

-- Pure: which Well Fed food to have, and how to get it.
--   ctx = { level, max, foods = { { id, name, n } } Well Fed food in your bags,
--           recipes = { { name, item, can, fed } } Cooking recipes you know (can: how many the materials you hold make;
--                     fed: its dish makes you Well Fed, true / false / nil not known yet), want = how many to have }
--           mail = { { id, name, n } } (26.52.30) Well Fed food in your mailbox or on its way,
--           hold = the dish picked to buy last time, atHouse = an auction house is open }
-- -> { kind = "max" (no XP to gain) / "have" / "mail" (enough once you empty your mailbox) / "cook" / "buy" / "none",
--      food, recipe, buy, count, cost, short }
BN.FOOD_WANT = 5   -- fewer than this many: make more (about 75 minutes of killing, at 15 a dish)
BN.COOK_MAX = 20
BN.BUY_TO = 10    -- (0.35.1036) buying: up to this many in your bags
BN.DISH_SWITCH = 0.7   -- (26.52.30) another dish takes the picked one's place only at this share of its price or less
function BN.FoodChoice(ctx)
    ctx = ctx or {}
    if ctx.max and ctx.level and ctx.level >= ctx.max then return { kind = "max" } end
    local want = ctx.want or BN.FOOD_WANT
    local have, best = 0, nil
    for _, f in ipairs(ctx.foods or {}) do
        have = have + (f.n or 0)
        if not best or (f.n or 0) > (best.n or 0) then best = f end
    end
    if have >= want then return { kind = "have", food = best, count = have } end
    -- (26.52.30) What you bought comes by mail: that's food you have, one mailbox away.
    local mail, letter = 0, nil
    for _, f in ipairs(ctx.mail or {}) do
        mail = mail + (f.n or 0)
        if (f.n or 0) > 0 and (not letter or f.n > letter.n) then letter = f end
    end
    if letter and have + mail >= want then
        return { kind = "mail", buy = { id = letter.id, name = letter.name, from = "ah" }, count = letter.n, short = want - have, food = best, have = have }
    end
    local pick
    for _, r in ipairs(ctx.recipes or {}) do
        if r.fed == true and (r.can or 0) > 0 and (not pick or r.can > pick.can or (r.can == pick.can and tostring(r.name) < tostring(pick.name))) then pick = r end
    end
    if pick then
        return { kind = "cook", recipe = pick, count = math.min(pick.can, BN.COOK_MAX), short = want - have, food = best, have = have }
    end
    -- (0.35.1036) Nothing to cook: buy. ctx.buys = { { id, name, price (copper each), from = "vendor" / "ah", level } }:
    -- only food you can eat at your level, a vendor before the auction house, then the cheapest; enough for BUY_TO.
    local buy, held
    for _, b in ipairs(ctx.buys or {}) do
        local usable = not (b.level and ctx.level and b.level > ctx.level)
        if usable and b.price and b.price > 0 then
            local better = not buy
                or (b.from == "vendor" and buy.from ~= "vendor")
                or (b.from == buy.from and (b.price < buy.price or (b.price == buy.price and (b.id or 0) < (buy.id or 0))))
            if better then buy = b end
            if ctx.hold and b.id == ctx.hold and (not held or b.price < held.price) then held = b end
        end
    end
    -- (26.52.30) The dish the route already sent you for stays: Flow reads new prices as the auction house opens, and
    -- "Buy 9 Rockscale Cod" turned into "Buy 9 Bristle Whisker Catfish" on arrival. Another takes its place only when
    -- it's much cheaper or a vendor has it, and never while you stand at the auction house.
    if buy and held and (ctx.atHouse or (held.from == buy.from and buy.price > held.price * BN.DISH_SWITCH)) then buy = held end
    if buy then
        local other = 0   -- (another dish in the mail counts toward what you'll have; this one's is taken off by BuySteps.lua)
        for _, f in ipairs(ctx.mail or {}) do if f.id ~= buy.id then other = other + (f.n or 0) end end
        local count = math.max((ctx.buyTo or BN.BUY_TO) - have - other, 1)
        return { kind = "buy", buy = buy, count = count, cost = count * buy.price, short = want - have, food = best, have = have }
    end
    return { kind = "none", food = best, have = have, short = want - have }
end

-- Pure: is it a good moment to lie in the sleeping bag? Light: only when it would cost nothing.
--   s = { own (the bag in your bags), left (seconds of Well-Rested left; 0 none), ready (seconds until the bag
--         is ready; 0 ready), fighting, resting (an inn or city), still (on a boat, zeppelin or flight, or
--         waiting), dead }
BN.BAG_REFRESH = 600   -- under 10 minutes left: worth a minute
function BN.BagMoment(s)
    s = s or {}
    if not s.own or s.fighting or s.dead then return false end
    if (s.ready or 0) > 0 then return false end
    if (s.left or 0) >= BN.BAG_REFRESH then return false end
    return (s.resting or s.still) and true or false
end
