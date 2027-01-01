-------------------------------------------------------------------------------
-- Flow - Crafting/FishCasts.lua (26.53.96)
-- What became of each cast: how much gets away, how long a cast takes, how many catches a skill point.
--
-- "I don't want to have a bunch of missed catches too, right? And only if I am missing things." So the misses are
-- counted, by zone and by the skill you had there, and FishPlan.lua goes by them before it goes by a rule.
--
-- A cast ends in one of five ways:
--   caught      the loot window of a fishing bobber
--   got away    the game's own words for it (ERR_FISH_ESCAPED): your skill was too low for that fish
--   too early   you clicked before a fish was on (ERR_FISH_NOT_HOOKED): yours, not your skill's
--   let go      nobody clicked, and the line ran out
--   broken off  it ended before its time and the game said nothing (you moved, or a word Flow doesn't know)
-- NOT KNOWN on this client: whether it says "got away" as an error or as news, so both are listened to (FK.Refusal reads
-- them). When a good part of the casts are broken off with nothing said, a count of no misses isn't trusted (FC.Rate).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FC = {}
ns.fishCasts = FC

FC.BAND = 5          -- skill points a row is wide
FC.PAUSE = 60        -- seconds between two casts at most, for the time a cast takes
FC.ENOUGH = 20       -- fish on the hook before what got away is a share
FC.POINT_CATCHES, FC.POINT_GAINS = 15, 3   -- ... and catches and points before there's so many a point
FC.TIMED = 10        -- ... and casts before one has a length
FC.NEAR = 10         -- skill points a row may be from yours to tell of the misses
FC.NEAR_POINTS = 25  -- ... and of the points
FC.SILENT = 0.15     -- this share of the casts broken off with nothing said: "none got away" isn't trusted

-- rows[zone][own skill's band .. "+" .. bonus] = { c = casts, k = caught, a = got away, e = too early, g = let go, x = broken off,
--   p = catches counted for points, u = points gained, s = seconds, t = casts timed }
-- (For every character: how the game counts, not something about one of them. As fishLog.)
ns:OnLoad(function(saved)
    saved.fishCasts = saved.fishCasts or {}
    saved.fishCasts.rows = saved.fishCasts.rows or {}
    if not saved.fishCasts.seeded then
        saved.fishCasts.seeded = true
        FC.Seed(saved.fishCasts.rows, saved.fishLog or {})
    end
end)

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- The row of a zone at a skill, made when there's none.
function FC.Row(rows, zone, own, bonus)
    rows[zone] = rows[zone] or {}
    local key = string.format("%d+%d", math.floor(own / FC.BAND) * FC.BAND, bonus or 0)
    rows[zone][key] = rows[zone][key] or { c = 0, k = 0, a = 0, e = 0, g = 0, x = 0, p = 0, u = 0, s = 0, t = 0 }
    return rows[zone][key]
end
-- What was kept before there were casts (FishSkill.lua's log): the catches, and the points between two of them. Nothing
-- about misses: "got away" was only listened for as an error then.
function FC.Seed(rows, log)
    for i, e in ipairs(log) do
        if e.what == "catch" and e.zone and e.own then
            local r, after = FC.Row(rows, e.zone, e.own, e.bonus), log[i + 1]
            r.p = r.p + (e.n or 1)
            local up = after and after.zone == e.zone and after.own and after.own - e.own or 0
            if up >= 1 and up <= 2 then r.u = r.u + up end   -- (more: somebody else's skill)
        end
    end
    return rows
end
-- Each row of a zone (nil: of every zone): fn(row, own band, bonus)
local function each(rows, zone, fn)
    for z, list in pairs(rows) do
        if zone == nil or z == zone then
            for key, r in pairs(list) do
                local own, bonus = key:match("^(%d+)%+(%d+)$")
                if own then fn(r, tonumber(own), tonumber(bonus)) end
            end
        end
    end
end
-- What gets away in a zone at a skill (with its bonus). -> share landed 0 to 1, fish on the hook, got away; nil when
-- there's too little to say, or it can't be trusted.
function FC.Rate(rows, zone, skill)
    local k, a, c, x = 0, 0, 0, 0
    each(rows, zone, function(r, own, bonus)
        if math.abs(own + bonus + FC.BAND / 2 - skill) <= FC.NEAR then k, a, c, x = k + r.k, a + r.a, c + r.c, x + r.x end
    end)
    if k + a < FC.ENOUGH then return nil, k + a, a end
    if x > a and x >= c * FC.SILENT then return nil, k + a, a end
    return k / (k + a), k + a, a
end
-- Catches a point at your own skill, all zones together (nobody has seen the water matter for it). -> n or nil, of how many
function FC.PerPoint(rows, own)
    local p, u = 0, 0
    each(rows, nil, function(r, at) if math.abs(at + FC.BAND / 2 - own) <= FC.NEAR_POINTS then p, u = p + r.p, u + r.u end end)
    if p < FC.POINT_CATCHES or u < FC.POINT_GAINS then return nil, p, u end
    return p / u, p, u
end
-- Seconds from one cast to the next, or nil.
function FC.CastSecs(rows)
    local s, t = 0, 0
    each(rows, nil, function(r) s, t = s + r.s, t + r.t end)
    return t >= FC.TIMED and s / t or nil, t
end
-- How an unanswered cast ended. now, ends: seconds
function FC.Ended(now, ends) return ends and now >= ends - 0.5 and "g" or "x" end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local cast, last   -- the line that's out; the one before it ({ row, own, at, zone })
function FC.Rows() return ns.db.fishCasts.rows end

local function finish(what)
    if not cast then return end
    local r = cast.row
    r.c, r[what] = r.c + 1, r[what] + 1
    if what == "k" then r.p = r.p + 1 end
    cast = nil
end
-- Your line went out. o: { zone, own, bonus, at, ends }
function FC.Out(o)
    if cast then finish(FC.Ended(cast.broke or o.at, cast.ends)) end
    local row = FC.Row(FC.Rows(), o.zone, o.own, o.bonus)
    if last and o.at - last.at <= FC.PAUSE then
        last.row.s, last.row.t = last.row.s + (o.at - last.at), last.row.t + 1
        local up = o.own - last.own
        if up >= 1 and up <= 2 then last.row.u = last.row.u + up end
    end
    cast = { row = row, ends = o.ends, at = o.at }
    last = { row = row, own = o.own, at = o.at, zone = o.zone }
end
-- When your last line went out, if that was in this zone. (GetTime)
function FC.LastAt(zone) return last and last.zone == zone and last.at or nil end
function FC.Got(what) finish(what) end
function FC.Forget() cast, last = nil, nil end

ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, id)
    if unit ~= "player" or ns.InFight() or (A.SpellInfo(A.Safe(id) or 0)) ~= "Fishing" then return end
    local own = ns.mapZoneLevels.OwnSkill()
    local me = own and ns.nav:PlayerPos()
    local zone = me and me.map and (ns.nav.ZoneOf(me.map) or me.map)
    if not (zone and ns.fishSpots.Need(zone, ns.mapZoneLevels.ZONES)) then FC.Forget() return end
    local ends = UnitChannelInfo and tonumber(A.Safe((select(5, UnitChannelInfo("player")))))
    FC.Out({ zone = zone, own = own, bonus = ns.fishSkill.On().bonus, at = GetTime(), ends = ends and ends / 1000 or nil })
end)
ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit) if unit == "player" and cast then cast.broke = cast.broke or GetTime() end end)
ns:On("LOOT_OPENED", function()
    if not (cast and IsFishingLoot) then return end
    local ok, fishing = pcall(IsFishingLoot)
    if ok and A.Safe(fishing) == true then finish("k") end
end)
local function said(_, msg)
    if not cast then return end
    msg = A.Safe(msg)
    local what = ns.fishSkill.Refusal(msg, _G)
    if what == "away" then finish("a")
    elseif what == "early" then finish("e")
    elseif type(msg) == "string" and msg == _G.SPELL_FAILED_NOT_FISHABLE then cast = nil end   -- (not in the water: no cast)
end
ns:On("UI_ERROR_MESSAGE", said)
ns:On("UI_INFO_MESSAGE", said)

-- For the diagnostics.
function FC.Lines()
    local out, zones = {}, {}
    for zone in pairs(FC.Rows()) do zones[#zones + 1] = zone end
    table.sort(zones)
    for _, zone in ipairs(zones) do
        local keys = {}
        for key in pairs(FC.Rows()[zone]) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            local r = FC.Rows()[zone][key]
            out[#out + 1] = string.format("  casts in zone %d at %s: %d (caught %d, got away %d, too early %d, let go %d, broken off %d); %d points in %d catches; %s s a cast",
                zone, key, r.c, r.k, r.a, r.e, r.g, r.x, r.u, r.p, r.t > 0 and string.format("%.0f", r.s / r.t) or "?")
        end
    end
    return out
end
