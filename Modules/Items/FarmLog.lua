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
-- read again when prices move. F.DAYS days are kept.
--
-- Time is by zone, and since 26.53.16 by what you were doing too (F.Did): one clock runs while you're out,
-- and each thing you finish (a fight, a herb, a vein, a skin, a catch, a chest) takes the time since the
-- last. So a herb's time has the walk to it, a kill's the walk and the fight, a skin's only the skinning.
-- What it can't tell: a herb picked on the way to somewhere else takes that walk too, so its hourly rate
-- comes out low, never high. Loot from before is never set against time that wasn't kept (F.Rows' acts).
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
F.session = {}   -- (26.53.60) this session alone, one cell: since the last login or reload, as the Top Bar's own gold is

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
-- (26.53.16) What an item is, by the game's class and subclass: "leather", "herb", "ore", "loot" (what no skin,
-- herb or vein gives: gear, cloth, food and potions, recipes, bags), "thing" (anything else); nil: not known.
local TRADE = { [5] = "loot", [6] = "leather", [7] = "ore", [9] = "herb" }
local LOOT = { [0] = true, [1] = true, [2] = true, [4] = true, [9] = true }
function F.Is(class, sub)
    if type(class) ~= "number" then return nil end
    if class == 7 then return TRADE[sub] or "thing" end
    return LOOT[class] and "loot" or "thing"
end
F.OF = { Skinning = "skinning", Herbalism = "herbs", Mining = "mining", Engineering = "salvage" }
F.GATHERED = { skinning = true, herbs = true, mining = true, fishing = true, salvage = true }
-- Where a looted item came from. kind: F.Kind; gather: the item's own profession if it's a herb or ore
-- (itemSource); again: this corpse was looted before (so this is skinning it, or what you left on it);
-- cast: the gathering profession that just cast on it (true: which one isn't known); is: F.Is. nil: leave it
-- out (out of a box from your bags: the box was counted when you looted it).
-- (26.53.16: a corpse opened a second time counted as skinned whatever came out, so pants, a shield and silk did; and a
-- herb Flow has no itemSource for, Fadeleaf, was a chest's.)
function F.Source(kind, gather, again, cast, is)
    if kind == "item" then return nil end
    if kind == "fish" then return "fishing" end
    if gather == "Herbalism" then return "herbs" end
    if gather == "Mining" then return "mining" end
    local by = cast and (F.OF[cast] or "skinning") or nil
    if kind == "corpse" then
        if is == "loot" then return "kills" end
        if by then return by end
        return again and (is == "leather" or is == nil) and "skinning" or "kills"
    end
    if kind == "object" then
        if is == "herb" then return "herbs" end
        if is == "ore" then return "mining" end
        if by and is ~= "loot" and by ~= "skinning" then return by end
        return "chests"
    end
    return "other"
end
-- What was kept under a source before that rule, read again by it. -> its source
function F.Reread(source, is)
    if source == "skinning" and is == "loot" then return "kills" end
    if source == "chests" and is == "herb" then return "herbs" end
    if source == "chests" and is == "ore" then return "mining" end
    return source
end

-- One zone of one day: { s = seconds, c = coin, i = { [source] = { [itemID] = count } },
-- a = { [source] = seconds of it } (nil: from before 26.53.16, when that wasn't kept) }
local function cell(d, day, zone)
    d[day] = d[day] or {}
    d[day][zone] = d[day][zone] or { s = 0, c = 0, i = {}, a = {} }
    return d[day][zone]
end
function F.AddItem(d, day, zone, source, id, n)
    local c = cell(d, day, zone)
    c.i[source] = c.i[source] or {}
    c.i[source][id] = (c.i[source][id] or 0) + (n or 1)
end
function F.AddTime(d, day, zone, secs) local c = cell(d, day, zone); c.s = c.s + secs end
-- (Only where the whole day there has it, so its loot and its time go together.)
function F.AddDoing(d, day, zone, source, secs)
    local c = cell(d, day, zone)
    if c.a and secs > 0 then c.a[source] = (c.a[source] or 0) + secs end
end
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

-- How long the thing you just finished took: since the last one, at most F.IDLE seconds. from: nil (not known).
function F.Took(from, now) return from and math.max(0, math.min(now - from, F.IDLE)) or 0 end

-- The zones from day `first` on, summed and priced. value(id) -> copper each or nil (not known); is(id) -> F.Is
-- (nil: sources as they were kept).
-- -> { { zone, secs, coin, total, perHour (nil under F.MIN_RATE), by = { [source] = copper },
--        items = { { id, n, v, from = { [source] = n } } dearest first }, unpriced,
--        acts = { [source] = { secs, v } } (what you did there and what it brought, where that was timed) } }
--    best an hour first
-- breathe() (nil: none): called between two things priced, for one who does this over frames.
function F.Rows(d, first, value, is, breathe)
    local by = {}
    for day, zones in pairs(d or {}) do
        if day >= first then
            for zone, c in pairs(zones) do
                local r = by[zone]
                if not r then r = { zone = zone, secs = 0, coin = 0, total = 0, by = {}, n = {}, acts = {}, unpriced = 0 }; by[zone] = r end
                r.secs, r.coin = r.secs + (c.s or 0), r.coin + (c.c or 0)
                for source, secs in pairs(c.a or {}) do
                    local act = r.acts[source] or { secs = 0, v = 0, n = {} }
                    r.acts[source], act.secs = act, act.secs + secs
                end
                for kept, items in pairs(c.i or {}) do
                    for id, n in pairs(items) do
                        local source = is and F.Reread(kept, is(id)) or kept
                        local from = r.n[id] or {}
                        r.n[id], from[source] = from, (from[source] or 0) + n
                        local act = c.a and c.a[source] and r.acts[source]
                        if act then act.n[id] = (act.n[id] or 0) + n end
                    end
                end
            end
        end
    end
    local out = {}
    for _, r in pairs(by) do
        r.items = {}
        for id, from in pairs(r.n) do
            if breathe then breathe() end
            local each, n = value(id), 0
            for source, c in pairs(from) do
                n = n + c
                if each then r.by[source] = (r.by[source] or 0) + each * c end
            end
            if each then
                r.total = r.total + each * n
                r.items[#r.items + 1] = { id = id, n = n, v = each * n, from = from }
            else
                r.unpriced = r.unpriced + n
            end
            for _, act in pairs(r.acts) do if each and act.n[id] then act.v = act.v + each * act.n[id] end end
        end
        for _, act in pairs(r.acts) do act.n = nil end
        table.sort(r.items, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.id < b.id end)
        r.total = r.total + r.coin
        r.perHour = r.secs >= F.MIN_RATE and r.total / r.secs * 3600 or nil
        r.n = nil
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
    local timed = F.ActWords(r, coin)
    return string.format("%s: %.1f h, %s%s%s%s%s%s", tostring(r.zone), r.secs / 3600, coin(r.total),
        r.perHour and string.format(" (%s an hour)", coin(r.perHour)) or "",
        #parts > 0 and (": " .. table.concat(parts, ", ")) or "",
        #top > 0 and ("; most from " .. table.concat(top, ", ")) or "",
        timed and ("; timed: " .. timed) or "",
        r.unpriced > 0 and string.format("; %d thing(s) with no price", r.unpriced) or "")
end
-- Pure: a zone's time by what you did, the longest first: "kills 25 min (2.1g an hour), herbs 12 min (3g an hour)", or
-- nil. A rate only where it says something: skinning's own minutes come on top of the kill's, so it gets none.
function F.ActWords(r, coin)
    local list = {}
    for s, act in pairs(r.acts or {}) do if act.secs >= 60 then list[#list + 1] = { s = s, secs = act.secs, v = act.v } end end
    if #list == 0 then return nil end
    table.sort(list, function(a, b) if a.secs ~= b.secs then return a.secs > b.secs end return a.s < b.s end)
    for i, a in ipairs(list) do
        list[i] = string.format("%s %d min%s", a.s, math.floor(a.secs / 60 + 0.5),
            a.secs >= F.MIN_RATE and a.s ~= "skinning" and string.format(" (%s an hour)", coin(a.v / a.secs * 3600)) or "")
    end
    return table.concat(list, ", ")
end

-------------------------------------------------------------------------------
-- Following the game
-------------------------------------------------------------------------------
local function today(t) return tonumber(date("%Y%m%d", t or time())) end
local function zone()
    local z = GetRealZoneText and A.Safe(GetRealZoneText())
    return (type(z) == "string" and z ~= "") and z or "?"
end

local last = { kind = nil, at = 0, again = false, cast = nil }
F.last = last   -- (HowGot.lua)
local looted = {}        -- corpses whose loot window you've had this session (GUIDs)
local lastActive, lastX, lastY
local castAt, castOf, castOn = 0, nil, nil   -- when a gathering profession last finished a cast, which, and the loot window it was for
local kindsSaid = {}
local since              -- when the thing you're doing now began: the end of the last one (nil: not known)

-- You finished something: the time since the last thing is its.
function F.Did(source, now)
    now = now or time()
    F.AddDoing(days(), today(now), zone(), source, F.Took(since, now))
    since = now
end
-- What comes next starts here: that wasn't time spent on anything counted (a shop, a flight, a town, away).
function F.Anew(now) since = now or time() end

local function spellName(spellID)
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        name = ok and A.Safe(n) or nil
    elseif GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, spellID)
        name = ok and A.Safe(n) or nil
    end
    return type(name) == "string" and name or nil
end
-- Is that spell one of your gathering professions' own (Skinning on a corpse)? -> the profession, or false.
local function gatherCast(spellID)
    local name = spellName(spellID)
    if not name then return false end
    for _, p in ipairs(A.Professions and A.Professions() or {}) do
        if type(p) == "table" and p.name == name then return p.name end
    end
    return false
end
F.GatherCast = gatherCast   -- (SkinLog.lua)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local ok, prof = pcall(function() return spellName(spellID) == "Herb Gathering" and "Herbalism" or gatherCast(spellID) end)
    if ok and prof and F.OF[prof] then castAt, castOf, castOn = time(), prof, nil end
end)
ns:On("PLAYER_REGEN_ENABLED", function() pcall(F.Did, "kills") end)
for _, ev in ipairs({ "MERCHANT_CLOSED", "GOSSIP_CLOSED", "QUEST_FINISHED", "TRAINER_CLOSED", "AUCTION_HOUSE_CLOSED",
                      "BANKFRAME_CLOSED", "MAIL_CLOSED", "PLAYER_ENTERING_WORLD", "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do
    ns:On(ev, function() F.Anew() end)
end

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
    -- (A cast is one window's: the next corpse looted within those seconds isn't skinned.)
    last.cast = now - castAt <= 5 and (castOn == nil or castOn == guid) and castOf or nil
    if last.cast then castOn = guid end
    last.did = false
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
    local source = F.Source(kind, type(src) == "table" and src.gather or nil, last.again, last.cast, F.ItemIs(id))
    if not source then return end
    -- (One window is one thing done, however many lines it gives. "other": a quest's reward, or no window seen.)
    if source ~= "other" and not last.did then
        last.did = true
        F.Did(source, now)
    end
    F.AddItem(days(), today(now), zone(), source, id, n)
    F.AddItem(F.session, 1, "", source, id, n)
    lastActive = now
end
-- What an item is by the game's own classes (F.Is), or nil. (No request to the server: always there.)
function F.ItemIs(id)
    local get = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, _, _, class, sub = pcall(get, id)
    if not ok then return nil end
    return F.Is(tonumber(A.Safe(class)), tonumber(A.Safe(sub)))
end
ns:On("CHAT_MSG_LOOT", function(msg) pcall(F.OnLootLine, msg) end)

-- Coin: the game says "You loot 3 Silver" and your money goes up; the two come in either order.
local money, moneyLine, moneyUp = nil, 0, nil
local function creditCoin(copper)
    if copper > 0 then
        F.AddCoin(days(), today(), zone(), copper)
        F.AddCoin(F.session, 1, "", copper)
    end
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
    F.out = F.Counts(now, lastActive, resting, taxi, dead)
    if F.out then
        F.AddTime(days(), today(now), zone(), F.TICK)
        F.AddTime(F.session, 1, "", F.TICK)
    else F.Anew(now) end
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
            local lucky, total = {}, r.total
            if not total then
                total = r.coin or 0
                for _, it in ipairs(r.items or {}) do total = total + it.v end
            end
            for _, it in ipairs(select(2, F.Luck(r.items, total, r.secs))) do lucky[it.id] = true end
            for _, it in ipairs(r.items or {}) do
                local gold = it.v / r.secs * 3600
                if not lucky[it.id] and (not out[it.id] or gold > out[it.id].gold) then
                    out[it.id] = { gold = gold, zone = r.zone, n = it.n, secs = r.secs }
                end
            end
        end
    end
    return out
end
function F.Best(nDays) return F.BestOf(F.Week(nDays)) end
-- Your zones over the last nDays days (7), priced. Kept for F.WEEK seconds: the Market view, your gold an hour and the
-- diagnostics each ask, and pricing a week's loot takes milliseconds. Read them, never change them.
F.WEEK = 60
local week = {}
function F.Week(nDays, breathe)
    nDays = nDays or F.SHOW_DAYS
    local w, now = week[nDays], GetTime()
    if w and now - w.at < F.WEEK then return w.rows end
    local rows = F.Rows(days(), today(time() - (nDays - 1) * 86400), F.Value, F.ItemIs, breathe)
    week[nDays] = { at = now, rows = rows }
    return rows
end
-- (26.53.60) What an hour brings you this session, out in the world, by the same rules: F.MIN_RATE seconds first, and what
-- was luck left out. -> copper an hour, or nil (too little time, or not farming now)
function F.SessionRate(kept, value)
    if not kept and not F.out then return nil end
    local r = F.Rows(kept or F.session, 1, value or F.Value)[1]
    if not (r and r.perHour) then return nil end
    local per = F.Luck(r.items, r.total, r.secs) / r.secs * 3600
    return per > 0 and per or nil
end
-- How many of each thing you've looted in all the days kept. -> { [itemID] = n }
function F.Counted(d)
    local out = {}
    for _, zones in pairs(d or days()) do
        for _, c in pairs(zones) do
            for _, items in pairs(c.i or {}) do for id, n in pairs(items) do out[id] = (out[id] or 0) + n end end
        end
    end
    return out
end

-- What you've fished in all the days kept, by zone (26.53.96, FishPlan.lua). -> { [zone's name] = { [itemID] = n } }
function F.Fished(d)
    local out = {}
    for _, zones in pairs(d or days()) do
        for zone, c in pairs(zones) do
            for id, n in pairs(c.i and c.i.fishing or {}) do
                out[zone] = out[zone] or {}
                out[zone][id] = (out[zone][id] or 0) + n
            end
        end
    end
    return out
end

-- (26.52.65) The zone that pays again: the best an hour with your lucky drops left out. "Hillsbrad Foothills 2.9g
-- an hour" was half an hour and one Searing Blade worth 84.6s: true, and no use to somebody choosing where to farm.
-- (26.53.16) The one rule for luck, everywhere: a thing that came once or twice (F.OFTEN), from a kill or a chest, and is
-- alone worth a tenth of what an hour there makes. It was a quarter of all a zone brought, so the longer you stayed the
-- more passed: a 1.43g necklace counted as Scarlet Monastery's 3.8g an hour. What you gather is never luck.
F.LUCKY = 0.10          -- one of it worth this share of an hour
F.OFTEN = 3             -- as many of it as this isn't luck
F.STEADY_SECS = 1800    -- seconds in a zone before it's named as your best
-- Pure: items: F.Rows'; total: what all came to; secs: in how long. -> what's left without luck, { the lucky items,
-- dearest first }
function F.Luck(items, total, secs)
    local list, lucky = {}, {}
    for _, it in ipairs(items or {}) do
        local gathered = false
        for source in pairs(it.from or {}) do gathered = gathered or F.GATHERED[source] or false end
        if it.n < F.OFTEN and not gathered then list[#list + 1] = it end
    end
    table.sort(list, function(a, b) return a.v / a.n > b.v / b.n end)
    for _, it in ipairs(list) do   -- (dearest first, each against what's left)
        local each = it.v / it.n
        if each <= 0 or each < total / secs * 3600 * F.LUCKY then break end
        total, lucky[#lucky + 1] = total - it.v, it
    end
    return total, lucky
end
-- Pure: every zone with enough time, by what it brings again and again. -> { { zone, secs, perHour, lucky (its lucky
-- things), row (F.Rows') } } best first
function F.Zones(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.secs >= F.STEADY_SECS and r.zone ~= "?" then
            local left, lucky = F.Luck(r.items, r.total, r.secs)
            out[#out + 1] = { zone = r.zone, secs = r.secs, perHour = left / r.secs * 3600, lucky = lucky, row = r }
        end
    end
    table.sort(out, function(a, b) if a.perHour ~= b.perHour then return a.perHour > b.perHour end return a.zone < b.zone end)
    return out
end
-- Pure: the best of them. -> { zone, perHour, secs } or nil
function F.Steady(rows)
    local best = F.Zones(rows)[1]
    return best and best.perHour > 0 and best or nil
end
-- Yours over the last 7 days. Kept for F.KEEP seconds, since pricing a week's loot takes milliseconds and the
-- advice asks after every loot; the session's first answer for only a minute (item prices may not be in yet).
F.KEEP, F.KEEP_FIRST = 600, 60
local bestZone, bestUntil
function F.BestZone()
    local now = GetTime()
    if bestUntil and now < bestUntil then return bestZone end
    bestZone = F.Steady(F.Week())
    bestUntil = now + (bestUntil and F.KEEP or F.KEEP_FIRST)
    return bestZone
end

function F.Lines(nDays)
    nDays = nDays or F.SHOW_DAYS
    local rows = F.Week(nDays)
    local secs, total = 0, 0
    for _, r in ipairs(rows) do secs, total = secs + r.secs, total + r.total end
    local coin = ns.Money
    local out = { string.format("Flow: farming, the last %d day(s): %.1f h out in the world, %s looted at today's prices%s", nDays, secs / 3600, coin(total),
        secs >= F.MIN_RATE and string.format(" (%s an hour)", coin(total / secs * 3600)) or "") }
    local function name(id) return (A.ItemInfo and A.ItemInfo(id)) or ns.itemName.Diag(id) end
    for _, r in ipairs(rows) do out[#out + 1] = "  " .. F.Line(r, coin, name) end
    if #rows == 0 then out[#out + 1] = "  nothing yet: it's counted from now on, as you loot" end
    return out
end
ns.commands.farming = function(arg)
    for _, l in ipairs(F.Lines(tonumber(arg))) do print(l) end
    if ns.goldHour then for _, l in ipairs(ns.goldHour.Lines()) do print(l) end end   -- (26.53.16)
end
