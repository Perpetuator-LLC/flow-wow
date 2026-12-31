-- A place whose service changes, and "Not here: use another" (0.35.1012).
--
-- "It keeps telling me to go to Crossroads for the bank. Sometimes the NPC there is the auctioneer,
-- sometimes the bank ... It should know it doesn't have both here: it's one or the other." On WoW: Forever
-- the Crossroads has two NPCs on one spot, Uninspected Shipment (a bank) and Auctioneer Quickcoin (an
-- auction house), and only one of them stands there at a time. Flow had learned both, so it counted a bank
-- there for good, and a bank step sent you there while the auctioneer stood in its place.
--
-- What Flow does now:
--   * A spot where Flow has seen a bank and an auction house (one NPC with both, or two NPCs within
--     SW.RADIUS of each other, from your own places or shared ones) is a "sometimes bank" spot. Its bank
--     counts only if a bank opened there this session within SW.FRESH seconds; otherwise the route plans
--     the next real bank. If the bank is there when you pass, it just works.
--   * Which service opened there, and when, is kept per spot (ns.db.serviceLog), for the diagnostics.
--     A schedule is named only when the times say so (SW.ScheduleHint); Flow doesn't guess one.
--   * At the spot: the auction house opens, or the NPC you target or talk to is the auctioneer: the bank
--     there is marked away for this session and a bank step moves to the next bank at once, with a line
--     saying so.
--   * (26.53.107) Two NPCs side by side aren't two taking turns: Booty Bay's banker and one of its auctioneers stand
--     within SW.RADIUS, so its bank was never planned, and a cook in Stranglethorn was sent to the Undercity's. When
--     both windows opened there on one visit (SW.VISIT), by two NPCs, both stand there: a bank like any other.
--   * A right-click on a bank, trainer or repair step: "Not here: use another" marks that NPC unusable
--     for that service this session and plans the step to the next one. Hiding a step stays as it was.

local _, ns = ...
local SW = {}
ns.serviceSwap = SW

SW.RADIUS = 0.003    -- share of the map: two NPCs this close stand on one spot (about 15-30 yd on a zone map)
SW.FRESH = 30 * 60   -- seconds a bank seen open at a "sometimes bank" spot counts as there
SW.VISIT = 180       -- seconds: a bank and an auction house opened this close together were there at once
SW.LOG_MAX = 30      -- entries kept per spot
SW.NEAR = 0.01       -- share of the map: you're at the spot (for the auctioneer you target)

-- This session only: { [name] = { [role] = true } } (a reload starts over), and when a bank opened per NPC.
SW.away = {}
SW.bankAt = {}

-------------------------------------------------------------------------------
-- Pure parts (tests call them)
-------------------------------------------------------------------------------

local function near(a, b, r)
    return a.map and a.map == b.map and a.x and b.x and math.abs(a.x - b.x) <= r and math.abs(a.y - b.y) <= r
end

-- list: { { name, map, x, y, roles = { bank = true, auction = true, ... } }, ... }
-- -> { [bankName] = { partner = auctionName (or itself), map, x, y } } for every bank that shares its spot
-- with an auction house.
function SW.Mixed(list, radius)
    radius = radius or SW.RADIUS
    local out, banks, houses = {}, {}, {}
    for _, p in ipairs(list or {}) do
        local r = p.roles or {}
        if r.bank and r.auction then out[p.name] = { partner = p.name, map = p.map, x = p.x, y = p.y } end
        if r.bank then banks[#banks + 1] = p end
        if r.auction then houses[#houses + 1] = p end
    end
    for _, b in ipairs(banks) do
        if not out[b.name] then
            for _, h in ipairs(houses) do
                if h.name ~= b.name and near(b, h, radius) then
                    out[b.name] = { partner = h.name, map = b.map, x = b.x, y = b.y }
                    break
                end
            end
        end
    end
    return out
end

-- Can Flow send you to `name` for `role` now? mixed: SW.Mixed's answer; away, bankAt: this session's.
-- -> true, or false and why.
function SW.Usable(name, role, now, mixed, away, bankAt, fresh)
    if away and away[name] and away[name][role] then return false, "marked not here this session" end
    if role == "bank" and mixed and mixed[name] then
        local at = bankAt and bankAt[name]
        if at and now - at <= (fresh or SW.FRESH) then return true end
        return false, "sometimes " .. (mixed[name].partner == name and "an auctioneer" or mixed[name].partner) .. " stands there instead, and no bank opened there lately"
    end
    return true
end

-- (26.53.107) Pure: does an auctioneer stand beside this bank, not in its place? log: what opened round there; bank: its
-- name. Its window and another NPC's auction house opened on one visit.
function SW.Together(log, bank)
    for _, a in ipairs(log or {}) do
        if a.s == "bank" and a.n == bank then
            for _, b in ipairs(log) do
                if b.s == "auction" and b.n ~= bank and math.abs((b.t or 0) - (a.t or 0)) <= SW.VISIT then return true end
            end
        end
    end
    return false
end
-- Pure: what opened round a spot (its own key and the ones beside it: two NPCs' may differ by a hair). store: ns.db.serviceLog
function SW.LogNear(store, map, x, y)
    local out = {}
    local function parts(key)
        local m, a, b = key:match("^(%d+):(%-?%d+):(%-?%d+)$")
        return tonumber(m), tonumber(a), tonumber(b)
    end
    local km, kx, ky = parts(SW.SpotKey(map, x, y))
    for key, log in pairs(store or {}) do
        local m, a, b = parts(key)
        if m and m == km and math.abs(a - kx) <= 1 and math.abs(b - ky) <= 1 then
            for _, e in ipairs(log) do out[#out + 1] = e end
        end
    end
    return out
end

-- log: { { t = time(), s = "bank" | "auction" }, ... }. A schedule only when the times say so: at least 6
-- seen, both services, and the hours of the day each was seen at don't overlap. -> text or nil.
function SW.ScheduleHint(log)
    if type(log) ~= "table" or #log < 6 then return nil end
    local hours = { bank = {}, auction = {} }
    for _, e in ipairs(log) do
        if hours[e.s] and e.t then hours[e.s][tonumber(date("%H", e.t))] = true end
    end
    local function list(h)
        local l = {}
        for k in pairs(h) do l[#l + 1] = k end
        table.sort(l)
        return l
    end
    local b, a = list(hours.bank), list(hours.auction)
    if #b == 0 or #a == 0 then return nil end
    for _, h in ipairs(b) do if hours.auction[h] then return nil end end
    return string.format("bank seen only at hours %s, auctioneer only at %s (your clock)", table.concat(b, ","), table.concat(a, ","))
end

-- Add one sighting to a spot's log (oldest dropped past SW.LOG_MAX).
function SW.Note(store, key, service, name, t)
    store[key] = store[key] or {}
    local log = store[key]
    local last = log[#log]
    if last and last.s == service and last.n == name and t - (last.t or 0) < 60 then return false end   -- (the same visit)
    log[#log + 1] = { t = t, s = service, n = name }
    while #log > SW.LOG_MAX do table.remove(log, 1) end
    return true
end
function SW.SpotKey(map, x, y)
    return string.format("%d:%d:%d", map or 0, math.floor((x or 0) * 200 + 0.5), math.floor((y or 0) * 200 + 0.5))
end

-- The service a step is for: "bank", "trainer", "repair", or nil (not one this offers "Not here" for).
function SW.ServiceOf(g)
    if type(g) ~= "table" then return nil end
    local key = tostring(g.key or "")
    if g.fetch or key:find("bank", 1, true) then return "bank" end
    if key:find("^train:") then return "trainer" end
    if key:find("repair", 1, true) then return "repair" end
    return nil
end

-- Which of `names` the step sends you to: the one standing nearest its point. places: { [name] = spot }.
function SW.PlaceAt(names, point, places, shared)
    local best, bestD
    for _, name in ipairs(names or {}) do
        local s = (places and places[name]) or (shared and shared[name])
        if s and point and s.map == point.map and s.x and point.x then
            local d = math.abs(s.x - point.x) + math.abs(s.y - point.y)
            if not bestD or d < bestD then best, bestD = name, d end
        end
    end
    return best
end

-- "The Crossroads' banker is an auctioneer now: next bank Thunder Bluff, 2200 yd"
function SW.MovedLine(here, nextTown, yards)
    local town = (here and here ~= "") and here:gsub("^The ", "") or nil
    local place = town and ("The " .. town .. (town:sub(-1) == "s" and "'" or "'s") .. " banker") or "The banker here"
    local tail = nextTown and string.format("next bank %s, %d yd", nextTown, math.floor((yards or 0) + 0.5))
        or "Flow knows no other bank on this continent yet"
    return place .. " is an auctioneer now: " .. tail
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

local mixedCache
function SW.Invalidate() mixedCache = nil end
function SW.MixedNow()
    if mixedCache then return mixedCache end
    local list, seen = {}, {}
    for name, s in pairs(ns.db and ns.db.places or {}) do
        if s.map then
            seen[name] = true
            list[#list + 1] = { name = name, map = s.map, x = s.x, y = s.y,
                                roles = { bank = ns.places.HasRole(s, "bank"), auction = ns.places.HasRole(s, "auction") } }
        end
    end
    local okS, sh = pcall(ns.places.Shared)
    for name, s in pairs(okS and sh and sh.npcs or {}) do
        if not seen[name] and s.map then list[#list + 1] = { name = name, map = s.map, x = s.x, y = s.y, roles = s.roles } end
    end
    mixedCache = SW.Mixed(list)
    -- (Two seen there at once aren't one or the other.)
    SW.both = {}
    for bank, m in pairs(mixedCache) do
        if SW.Together(SW.LogNear(ns.db and ns.db.serviceLog, m.map, m.x, m.y), bank) then SW.both[bank] = m end
    end
    for bank in pairs(SW.both) do mixedCache[bank] = nil end
    return mixedCache
end

local function now() return GetTime and GetTime() or 0 end

-- ns.places.CanUse(name, role): the planner's question (BankerPoints, Services, TrainersFor).
function ns.places.CanUse(name, role)
    local okM, mixed = pcall(SW.MixedNow)
    return (SW.Usable(name, role, now(), okM and mixed or nil, SW.away, SW.bankAt))
end

local function planHasService(role)
    local N = ns.nav
    for _, s in ipairs(N and N.plan or {}) do
        if s.goal and SW.ServiceOf(s.goal) == role then return s.goal end
    end
end

local function mapName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name
end

-- Mark `name` away for `role` this session; re-plan. -> the next one { name, town, yards } or nil.
function SW.MarkAway(name, role)
    SW.away[name] = SW.away[name] or {}
    SW.away[name][role] = true
    if role == "bank" then SW.bankAt[name] = nil end
    local nextOne
    if ns.services and ns.services.NearestWay and ns.services.LABEL[role] then
        local okN, n, along = pcall(ns.services.NearestWay, ns.services, role)
        if okN and n then nextOne = { name = n.name, town = mapName(n.map) or n.name, yards = along or n.yards } end
    end
    if ns.nav then
        ns.nav.planDirty = true
        if ns.nav.RequestCollect then ns.nav.RequestCollect("a " .. role .. " that isn't there") end
    end
    ns:Log("places", string.format("%s: not a %s here this session; next: %s", name, role, nextOne and nextOne.name or "none known"))
    return nextOne
end

-- The bank(s) on the spot of the auctioneer `name` (or `name` itself, when it was both).
local function banksOf(name)
    local out = {}
    for bank, m in pairs(SW.MixedNow()) do
        if m.partner == name then out[#out + 1] = bank end
    end
    return out
end

-- An auctioneer is standing where a bank sometimes is: its bank is away for now.
local function auctioneerHere(name, why)
    local banks = banksOf(name)
    if #banks == 0 then return false end
    local fresh = false
    for _, b in ipairs(banks) do
        if SW.bankAt[b] and now() - SW.bankAt[b] < 60 then fresh = true end   -- (a bank just opened here: that wins)
    end
    if fresh then return false end
    local already = true
    for _, b in ipairs(banks) do if not (SW.away[b] and SW.away[b].bank) then already = false end end
    if already then return false end
    local nextOne
    for _, b in ipairs(banks) do nextOne = SW.MarkAway(b, "bank") or nextOne end
    if planHasService("bank") then
        ns:Print(SW.MovedLine(GetSubZoneText and GetSubZoneText() or nil, nextOne and nextOne.town, nextOne and nextOne.yards))
    end
    ns:Log("places", name .. " stands where a bank sometimes is (" .. why .. "): bank away this session")
    return true
end
SW._auctioneerHere = auctioneerHere   -- (tests)

local function npcName(unit)
    local okN, n = pcall(UnitName, unit)
    n = okN and ns.api.Safe(n)
    if type(n) ~= "string" then return nil end
    local okP, isPlayer = pcall(UnitIsPlayer, unit)
    if okP and ns.api.Safe(isPlayer) then return nil end
    return n
end

local function record(service)
    local name = npcName("npc")
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if not (name and p) then return end
    ns.db.serviceLog = ns.db.serviceLog or {}
    local spot = ns.db.places[name]
    local m, x, y = (spot and spot.map) or p.map, (spot and spot.x) or p.x, (spot and spot.y) or p.y
    SW.Note(ns.db.serviceLog, SW.SpotKey(m, x, y), service, name, time())
    SW.Invalidate()
    return name
end

ns:OnLoad(function(saved) saved.serviceLog = saved.serviceLog or {} end)

ns:On("BANKFRAME_OPENED", function()
    local okR, name = pcall(record, "bank")
    if okR and name then
        SW.bankAt[name] = now()
        if SW.away[name] then SW.away[name].bank = nil end
    end
end)
ns:On("AUCTION_HOUSE_SHOW", function()
    local okR, name = pcall(record, "auction")
    if not (okR and name) then return end
    pcall(auctioneerHere, name, "the auction house opened")
    -- (26.53.107: a bank beside it, not in its place, though it was called away as you looked at the auctioneer.)
    SW.MixedNow()
    for bank, m in pairs(SW.both) do if near(m, ns.db.places[name] or {}, SW.RADIUS) and SW.away[bank] then SW.away[bank].bank = nil end end
end)
-- You look at it: the auctioneer you target or talk to, standing on the spot.
local function looked(unit)
    local name = npcName(unit)
    local spot = name and ns.db.places[name]
    if not (spot and ns.places.HasRole(spot, "auction")) then return end
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if not (p and near(p, spot, SW.NEAR)) then return end
    auctioneerHere(name, unit == "target" and "you targeted it" or "you talked to it")
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(looked, "target") end)
ns:On("GOSSIP_SHOW", function() pcall(looked, "npc") end)

-------------------------------------------------------------------------------
-- "Not here: use another" on a step's right-click menu
-------------------------------------------------------------------------------
local LABEL = { bank = "bank", trainer = "trainer", repair = "repair" }

-- The step's NPC: the one at the route's point for it (or its first point).
function SW.StepPlace(g)
    local point
    for _, s in ipairs(ns.nav and ns.nav.plan or {}) do
        if s.goal and s.goal.key == g.key then point = s.point break end
    end
    point = point or (g.points and g.points[1])
    local names = g.npcs
    if not names and SW.ServiceOf(g) == "bank" and ns.skillPlan and ns.skillPlan.BankerPoints then
        local okB, _, nm = pcall(ns.skillPlan.BankerPoints)
        names = okB and nm or nil
    end
    local okS, sh = pcall(ns.places.Shared)
    return SW.PlaceAt(names, point, ns.db.places, okS and sh and sh.npcs or nil)
end

function SW.NotHere(g)
    local role = SW.ServiceOf(g)
    if not role then return false end
    local name = SW.StepPlace(g)
    if not name then
        ns:Print("Flow can't tell which " .. LABEL[role] .. " this step is for.")
        return false
    end
    local nextOne = SW.MarkAway(name, role)
    ns:Print(string.format("%s isn't here: Flow won't send you there for the %s this session. %s", name, LABEL[role],
        nextOne and string.format("Next %s: %s (%s), %d yd.", LABEL[role], nextOne.name, nextOne.town, math.floor((nextOne.yards or 0) + 0.5))
            or ("Flow knows no other " .. LABEL[role] .. " on this continent yet.")))
    return true
end

-- Put "Not here: use another" after "Hide this step" in a step's menu (only for a step it can re-plan).
function SW.AddNotHere(items, g)
    if not SW.ServiceOf(g) then return items end
    local at = #items + 1
    for i, it in ipairs(items) do
        if type(it) == "table" and it.text == "Hide this step" then at = i + 1 break end
    end
    table.insert(items, at, { text = "Not here: use another", func = function() SW.NotHere(g) end,
        tooltip = "Nobody here does this right now (a bank that's an auctioneer, a trainer who's away): the step goes to the next one. For this session." })
    return items
end
ns.nav.AddNotHere = function(items, g)
    local ok, out = pcall(SW.AddNotHere, items, g)
    return ok and out or items
end

-------------------------------------------------------------------------------
-- Diagnostics: places seen with more than one service, and where the bank steps go
-------------------------------------------------------------------------------
function SW.Lines()
    local lines = {}
    local okM, mixed = pcall(SW.MixedNow)
    local any = false
    for bank, m in pairs(okM and mixed or {}) do
        any = true
        local ok, why = SW.Usable(bank, "bank", now(), mixed, SW.away, SW.bankAt)
        lines[#lines + 1] = string.format("  %s (bank) / %s (auction) at map %s %.1f,%.1f: %s", bank, m.partner, tostring(m.map),
            (m.x or 0) * 100, (m.y or 0) * 100, ok and "a bank opened there lately: used" or ("not planned: " .. tostring(why)))
        local log = ns.db.serviceLog and ns.db.serviceLog[SW.SpotKey(m.map, m.x, m.y)]
        if log and #log > 0 then
            local seen = {}
            for i = math.max(1, #log - 9), #log do
                seen[#seen + 1] = date("%d %b %H:%M", log[i].t) .. " " .. log[i].s
            end
            lines[#lines + 1] = "    seen: " .. table.concat(seen, "; ")
            lines[#lines + 1] = "    schedule: " .. (SW.ScheduleHint(log) or "none the times show (not guessed)")
        else
            lines[#lines + 1] = "    seen: no window opened there since 0.35.1012 (learned from your places and shared ones)"
        end
    end
    for bank, m in pairs(SW.both or {}) do
        any = true
        lines[#lines + 1] = string.format("  %s (bank) and %s (auction) at map %s %.1f,%.1f: both opened on one visit, so both stand there: used", bank, m.partner,
            tostring(m.map), (m.x or 0) * 100, (m.y or 0) * 100)
    end
    if not any then lines[#lines + 1] = "  none: no spot with a bank and an auction house known" end
    for name, roles in pairs(SW.away) do
        for role in pairs(roles) do lines[#lines + 1] = string.format("  this session: %s isn't a %s (Not here, or the auctioneer stood there)", name, role) end
    end
    for _, s in ipairs(ns.nav and ns.nav.plan or {}) do
        if s.goal and SW.ServiceOf(s.goal) == "bank" then
            local name = SW.StepPlace(s.goal)
            lines[#lines + 1] = string.format("  bank step \"%s\": goes to %s (the nearest usable bank Flow knows)", tostring(s.goal.text), tostring(name or "no known banker"))
        end
    end
    return lines
end
