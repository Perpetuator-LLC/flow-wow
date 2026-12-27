-------------------------------------------------------------------------------
-- What an hour out in the world brings in, by zone and by where it came from (0.35.932).
--
-- "What other information can we start to gather or discern so that we can really put together a
-- holistic picture of the opportunities in front of us to make some gold on the auction house?"
-- Gathering is what has earned most (docs/TRADING.md), and nothing counted how much comes in an hour, or
-- where. So Flow keeps, per day and per zone, for this character:
--   * what you looted, by where it came from: kills, skinning, herbs, mining, fishing, chests, other
--     (the game's "You receive loot" line says what and how many; the loot window open just before says
--     where from: a corpse, the same corpse a second time, a node, a fishing bobber);
--   * the coin you looted;
--   * the time you were out: not resting in a town or inn, not on a flight, not dead, and doing something
--     (moved, fought or looted in the last F.IDLE seconds), counted every F.TICK seconds.
-- Nothing is priced when it's kept: `/flow farming` and the diagnostics price it at today's prices (the
-- price at 25% of the units listed where the book has it, else the cheapest, less the house's cut; a
-- vendor's price when that's more, and for grey and bind-on-pickup things), so a week's looting can be
-- read again when prices move. Time is by zone, not by source: Flow can't say which minutes were the
-- skinning. F.DAYS days are kept.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local F = {}
ns.farmLog = F

F.DAYS = 30      -- days kept
F.TICK = 30      -- seconds between counts of time
F.IDLE = 300     -- seconds without moving, fighting or looting before time stops counting
F.WINDOW = 10    -- seconds after a loot window in which a "You receive loot" line is that window's
F.SHOW_DAYS = 7
F.MIN_RATE = 600 -- seconds in a zone before an hourly rate is said

ns:OnLoad(function(saved) saved.farm = saved.farm or {} end)
ns:PerCharacter("farm")
local function days()
    ns.db.farm = ns.db.farm or {}
    ns.db.farm.days = ns.db.farm.days or {}
    return ns.db.farm.days
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- A game format ("You receive loot: %sx%d.") as a Lua pattern.
function F.Pattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    p = p:gsub("%%%d?%$?s", "(.+)"):gsub("%%%d?%$?d", "(%%d+)")
    return "^" .. p .. "$"
end
-- "You receive loot: [Medium Hide]x3." -> itemID, count (nil: not your own loot line).
function F.ParseLoot(msg, one, many)
    if type(msg) ~= "string" then return nil end
    local pm, po = F.Pattern(many), F.Pattern(one)
    local link, n
    if pm then link, n = msg:match(pm) end
    if not link and po then link = msg:match(po) end
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    return id, tonumber(n) or 1
end

-- What kind of thing the loot window was opened on: "fish", "corpse", "object", "item" (a clam or box
-- from your bags), "?". guid: the game's source of the first slot.
function F.Kind(guid, fishing)
    if fishing then return "fish" end
    if type(guid) ~= "string" then return "?" end
    local k = guid:match("^(%a+)%-")
    if k == "Creature" or k == "Vehicle" or k == "Pet" then return "corpse" end
    if k == "GameObject" then return "object" end
    if k == "Item" then return "item" end
    return "?"
end
-- Where a looted item came from. kind: F.Kind; gather: the item's own profession if it's a herb or ore
-- (itemSource); again: this corpse was looted before (so this is skinning it, or herbing or mining it);
-- cast: a gathering profession just cast on it. nil: leave it out (out of a box from your bags: the box
-- was counted when you looted it).
function F.Source(kind, gather, again, cast)
    if kind == "item" then return nil end
    if kind == "fish" then return "fishing" end
    if gather == "Herbalism" then return "herbs" end
    if gather == "Mining" then return "mining" end
    if kind == "corpse" then return (cast or again) and "skinning" or "kills" end
    if kind == "object" then return "chests" end
    return "other"
end

-- One zone of one day: { s = seconds, c = coin, i = { [source] = { [itemID] = count } } }
local function cell(d, day, zone)
    d[day] = d[day] or {}
    d[day][zone] = d[day][zone] or { s = 0, c = 0, i = {} }
    return d[day][zone]
end
function F.AddItem(d, day, zone, source, id, n)
    local c = cell(d, day, zone)
    c.i[source] = c.i[source] or {}
    c.i[source][id] = (c.i[source][id] or 0) + (n or 1)
end
function F.AddTime(d, day, zone, secs) local c = cell(d, day, zone); c.s = c.s + secs end
function F.AddCoin(d, day, zone, copper) local c = cell(d, day, zone); c.c = c.c + copper end
-- Days before `first` go.
function F.Trim(d, first)
    for day in pairs(d) do if day < first then d[day] = nil end end
end
-- Does this count of time count? now - lastActive within idle, out of town, not flying, alive.
function F.Counts(now, lastActive, resting, taxi, dead, idle)
    if resting or taxi or dead then return false end
    return lastActive ~= nil and now - lastActive <= (idle or F.IDLE)
end

-- The zones from day `first` on, summed and priced. value(id) -> copper each or nil (not known).
-- -> { { zone, secs, coin, total, perHour (nil under F.MIN_RATE), by = { [source] = copper },
--        items = { { id, n, v } dearest first }, unpriced } } best an hour first
function F.Rows(d, first, value)
    local by = {}
    for day, zones in pairs(d or {}) do
        if day >= first then
            for zone, c in pairs(zones) do
                local r = by[zone]
                if not r then r = { zone = zone, secs = 0, coin = 0, total = 0, by = {}, n = {}, src = {}, unpriced = 0 }; by[zone] = r end
                r.secs, r.coin = r.secs + (c.s or 0), r.coin + (c.c or 0)
                for source, items in pairs(c.i or {}) do
                    for id, n in pairs(items) do
                        r.n[id] = (r.n[id] or 0) + n
                        r.src[id] = source
                    end
                end
            end
        end
    end
    local out = {}
    for _, r in pairs(by) do
        r.items = {}
        for id, n in pairs(r.n) do
            local each = value(id)
            if each then
                local v = each * n
                r.by[r.src[id]] = (r.by[r.src[id]] or 0) + v
                r.total = r.total + v
                r.items[#r.items + 1] = { id = id, n = n, v = v }
            else
                r.unpriced = r.unpriced + n
            end
        end
        table.sort(r.items, function(a, b) return a.v > b.v end)
        r.total = r.total + r.coin
        r.perHour = r.secs >= F.MIN_RATE and r.total / r.secs * 3600 or nil
        r.n, r.src = nil, nil
        out[#out + 1] = r
    end
    table.sort(out, function(a, b)
        if (a.perHour or -1) ~= (b.perHour or -1) then return (a.perHour or -1) > (b.perHour or -1) end
        return a.total > b.total
    end)
    return out
end

-- Pure: a zone in one line. coin(copper) -> text; name(id) -> text.
function F.Line(r, coin, name)
    local src = {}
    for s, v in pairs(r.by) do src[#src + 1] = { s = s, v = v } end
    table.sort(src, function(a, b) return a.v > b.v end)
    local parts = {}
    for _, s in ipairs(src) do parts[#parts + 1] = string.format("%s %s", s.s, coin(s.v)) end
    if r.coin > 0 then parts[#parts + 1] = "coin " .. coin(r.coin) end
    local top = {}
    for i = 1, math.min(3, #r.items) do top[#top + 1] = string.format("%s x%d %s", tostring(name(r.items[i].id)), r.items[i].n, coin(r.items[i].v)) end
    return string.format("%s: %.1f h, %s%s%s%s%s", tostring(r.zone), r.secs / 3600, coin(r.total),
        r.perHour and string.format(" (%s an hour)", coin(r.perHour)) or "",
        #parts > 0 and (": " .. table.concat(parts, ", ")) or "",
        #top > 0 and ("; most from " .. table.concat(top, ", ")) or "",
        r.unpriced > 0 and string.format("; %d thing(s) with no price", r.unpriced) or "")
end

-------------------------------------------------------------------------------
-- Following the game
-------------------------------------------------------------------------------
local function today(t) return tonumber(date("%Y%m%d", t or time())) end
local function zone()
    local z = GetRealZoneText and A.Safe(GetRealZoneText())
    return (type(z) == "string" and z ~= "") and z or "?"
end

local last = { kind = nil, at = 0, again = false, cast = false }
local looted = {}        -- corpses whose loot window you've had this session (GUIDs)
local lastActive, lastX, lastY
local castAt = 0         -- when a gathering profession last finished a cast
local kindsSaid = {}

-- Is that spell one of your gathering professions' own (Skinning on a corpse)? -> the profession, or false.
local function gatherCast(spellID)
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        name = ok and A.Safe(n) or nil
    elseif GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, spellID)
        name = ok and A.Safe(n) or nil
    end
    if type(name) ~= "string" then return false end
    for _, p in ipairs(A.Professions and A.Professions() or {}) do
        if type(p) == "table" and p.name == name then return p.name end
    end
    return false
end
F.GatherCast = gatherCast   -- (SkinLog.lua)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local ok, is = pcall(gatherCast, spellID)
    if ok and is then castAt = time() end
end)

function F.OnLootOpened()
    local guid
    if GetLootSourceInfo then
        local ok, g = pcall(GetLootSourceInfo, 1)
        guid = ok and A.Safe(g) or nil
    end
    local fishing = false
    if IsFishingLoot then
        local ok, f = pcall(IsFishingLoot)
        fishing = ok and A.Safe(f) == true
    end
    local kind = F.Kind(guid, fishing)
    local now = time()
    -- (The same window can open twice with full bags: "again" only once a few seconds have passed.)
    local seen = type(guid) == "string" and looted[guid] or nil
    last.kind, last.at = kind, now
    last.again = seen ~= nil and now - seen > 2
    last.cast = now - castAt <= 5
    if kind == "corpse" and type(guid) == "string" and not seen then looted[guid] = now end
    lastActive = now
    if not kindsSaid[kind] then
        kindsSaid[kind] = true
        ns:Log("farm", string.format("loot window on a %s (the game's source: %s; fishing %s)", kind, tostring(type(guid) == "string" and guid:match("^(%a+)%-") or guid), tostring(fishing)))
    end
end
ns:On("LOOT_OPENED", function() pcall(F.OnLootOpened) end)

function F.OnLootLine(msg)
    local id, n = F.ParseLoot(A.Safe(msg), _G.LOOT_ITEM_SELF, _G.LOOT_ITEM_SELF_MULTIPLE)
    if not id then return end
    local now = time()
    local kind = (now - last.at <= F.WINDOW) and last.kind or "?"
    local src = ns:Get("itemSource", id)
    local source = F.Source(kind, type(src) == "table" and src.gather or nil, last.again, last.cast)
    if not source then return end
    F.AddItem(days(), today(now), zone(), source, id, n)
    lastActive = now
end
ns:On("CHAT_MSG_LOOT", function(msg) pcall(F.OnLootLine, msg) end)

-- Coin: the game says "You loot 3 Silver" and your money goes up; the two come in either order.
local money, moneyLine, moneyUp = nil, 0, nil
local function creditCoin(copper)
    if copper > 0 then F.AddCoin(days(), today(), zone(), copper) end
end
ns:On("CHAT_MSG_MONEY", function()
    local now = time()
    if moneyUp and now - moneyUp.at <= 2 then creditCoin(moneyUp.d); moneyUp = nil
    else moneyLine = now end
end)
ns:On("PLAYER_MONEY", function()
    local m = GetMoney and tonumber(A.Safe(GetMoney()))
    if not m then return end
    local d = money and (m - money) or 0
    money = m
    if d <= 0 then return end
    local now = time()
    if now - moneyLine <= 2 then creditCoin(d); moneyLine = 0
    else moneyUp = { d = d, at = now } end
end)

function F.Tick()
    local now = time()
    if money == nil and GetMoney then money = tonumber(A.Safe(GetMoney())) end
    local x, y
    if UnitPosition then
        local ok, px, py = pcall(UnitPosition, "player")
        if ok then x, y = tonumber(A.Safe(px)), tonumber(A.Safe(py)) end
    end
    local Y = ns.rotation and ns.rotation.Yes
    local function yes(v) if Y then return Y(v, false) end return A.Safe(v) == true end
    if (x and (x ~= lastX or y ~= lastY)) or (UnitAffectingCombat and yes(UnitAffectingCombat("player"))) then lastActive = now end
    lastX, lastY = x, y
    local resting = IsResting and yes(IsResting()) or false
    local taxi = UnitOnTaxi and yes(UnitOnTaxi("player")) or false
    local dead = UnitIsDeadOrGhost and yes(UnitIsDeadOrGhost("player")) or false
    if F.Counts(now, lastActive, resting, taxi, dead) then F.AddTime(days(), today(now), zone(), F.TICK) end
end
ns:On("PLAYER_ENTERING_WORLD", function()
    if F.ticker or not (ns.perf and C_Timer) then return end
    F.ticker = ns.perf.NewTicker(F.TICK, function() pcall(F.Tick) end)
    pcall(F.Trim, days(), today(time() - F.DAYS * 86400))
end)

-------------------------------------------------------------------------------
-- Showing it
-------------------------------------------------------------------------------
-- What one of an item is worth today: copper, or nil when Flow can't say.
function F.Value(id)
    local AH, P = ns.auction, ns.posting
    local vendor, quality, bind
    if A.ItemInfo then
        local ok, _, _, q, _, _, _, _, _, _, _, sell, _, _, b = pcall(A.ItemInfo, id)
        if ok then vendor, quality, bind = tonumber(sell), tonumber(q), tonumber(b) end
    end
    local ah
    if quality ~= 0 and bind ~= 1 and AH then
        local e = AH.Entry and AH.Entry(id) or nil
        local book = e and e.b and e.b[#e.b] or nil
        local each = (book and book.p25) or (e and e.price) or nil
        if each then ah = each * (1 - (P and P.Cut and P.Cut() or 0.05)) end
    end
    if ah and vendor then return math.max(ah, vendor) end
    return ah or vendor
end

-- Pure: each item's best zone. rows: F.Rows'. -> { [itemID] = { gold (an hour in that zone, from this
-- item alone), zone, n, secs } }; only zones with enough time for a rate. (0.35.940, for Flow Auctions' Market view)
function F.BestOf(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.secs >= F.MIN_RATE then
            for _, it in ipairs(r.items or {}) do
                local gold = it.v / r.secs * 3600
                if not out[it.id] or gold > out[it.id].gold then out[it.id] = { gold = gold, zone = r.zone, n = it.n, secs = r.secs } end
            end
        end
    end
    return out
end
function F.Best(nDays, now)
    now = now or time()
    return F.BestOf(F.Rows(days(), today(now - ((nDays or F.SHOW_DAYS) - 1) * 86400), F.Value))
end

-- (26.52.65) The zone that pays again: the best an hour with your lucky drops left out. "Hillsbrad Foothills 2.9g
-- an hour" was half an hour and one Searing Blade worth 84.6s: true, and no use to somebody choosing where to farm.
F.LUCKY = 0.25          -- one single thing worth this share of all a zone brought is luck
F.STEADY_SECS = 1800    -- seconds in a zone before it's named as your best
-- Pure: rows: F.Rows'. -> { zone, perHour, secs } or nil
function F.Steady(rows)
    local best
    for _, r in ipairs(rows or {}) do
        if r.secs >= F.STEADY_SECS and r.zone ~= "?" then
            local items, total = {}, r.total
            for i, it in ipairs(r.items or {}) do items[i] = { each = it.v / it.n, v = it.v } end
            table.sort(items, function(a, b) return a.each > b.each end)
            for _, it in ipairs(items) do   -- (dearest first, each against what's left)
                if it.each <= 0 or it.each < total * F.LUCKY then break end
                total = total - it.v
            end
            local perHour = total / r.secs * 3600
            if perHour > 0 and (not best or perHour > best.perHour) then best = { zone = r.zone, perHour = perHour, secs = r.secs } end
        end
    end
    return best
end
-- Yours over the last 7 days. Kept for F.KEEP seconds, since pricing a week's loot takes milliseconds and the
-- advice asks after every loot; the session's first answer for only a minute (item prices may not be in yet).
F.KEEP, F.KEEP_FIRST = 600, 60
local bestZone, bestUntil
function F.BestZone()
    local now = GetTime()
    if bestUntil and now < bestUntil then return bestZone end
    bestZone = F.Steady(F.Rows(days(), today(time() - 6 * 86400), F.Value))
    bestUntil = now + (bestUntil and F.KEEP or F.KEEP_FIRST)
    return bestZone
end

function F.Lines(nDays, now)
    now = now or time()
    nDays = nDays or F.SHOW_DAYS
    local rows = F.Rows(days(), today(now - (nDays - 1) * 86400), F.Value)
    local secs, total = 0, 0
    for _, r in ipairs(rows) do secs, total = secs + r.secs, total + r.total end
    local coin = ns.Money
    local out = { string.format("Flow: farming, the last %d day(s): %.1f h out in the world, %s looted at today's prices%s", nDays, secs / 3600, coin(total),
        secs >= F.MIN_RATE and string.format(" (%s an hour)", coin(total / secs * 3600)) or "") }
    local function name(id) return (A.ItemInfo and A.ItemInfo(id)) or ("item " .. id) end
    for _, r in ipairs(rows) do out[#out + 1] = "  " .. F.Line(r, coin, name) end
    if #rows == 0 then out[#out + 1] = "  nothing yet: it's counted from now on, as you loot" end
    return out
end
ns.commands.farming = function(arg)
    for _, l in ipairs(F.Lines(tonumber(arg))) do print(l) end
end
