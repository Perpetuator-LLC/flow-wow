-- The places to fish Flow knows (26.52.3). Which of them to go to is FishPlan.lua's (26.53.96).
--
-- "I went to fish and can't do it in the area I'm in" and "go get my fishing up right now, where is the
-- closest to get my next level". Flow knew one fishing spot in the whole game (Elwynn's lake). Where the
-- water is comes from:
--   learned   where you stood each time you caught something, kept for every character on the account;
--   a guess   where fishing trainers stand (ns.places): mostly by water, and said to be a guess;
--   the zone  no spot known: a zone whose water you can fish, by its middle.
-- What skill a zone's water asks for is the world map's zone card's (MapZoneLevels.lua, ZL.ZONES[zone][4]).
--
-- Registered as the "profSpots" source for Fishing: SkillPlan.lua asks it where the Fishing step goes.
--   ns:Register("profSpots", profession, fn(rank, optional, to) -> { points, where, details, anywhere, blockedBy, zone,
--               buy, buyN, lure (what to buy first, how many, why), train (the key of the training step that comes first),
--               passing (optional, and it's where you are: done on your way, never led to) } or nil)
--               to: the zone the target names (t.water.to, FishZone.lua), and no other

local _, ns = ...
local FS = {}
ns.fishSpots = FS

FS.NEAR = 40          -- yards: a catch this close to a spot kept is the same spot
FS.MAX = 400          -- spots kept (the oldest go)

ns:OnLoad(function(saved) saved.fishSpots = saved.fishSpots or {} end)
local function db() return ns.db and ns.db.fishSpots or {} end

-- Pure: the skill a zone's water asks for; nil: no water there, or a zone Flow doesn't know.
function FS.Need(zone, zones)
    local z = zone and zones[zone]
    return z and z[4] or nil
end

-- Keep where you're standing as a fishing spot. -> true when it's new.
function FS.Note(p)
    if not (ns.db and p and p.map and p.wx) then return false end
    local list = db()
    local GS = ns.gatherSpots
    if GS.Known(list, p.cont, p.wx, p.wy, FS.NEAR, function(s) return ns.nav:ToWorld(s.map, s.x, s.y) end) then return false end
    list[#list + 1] = { map = p.map, x = math.floor(p.x * 10000 + 0.5) / 10000, y = math.floor(p.y * 10000 + 0.5) / 10000 }
    while #list > FS.MAX do table.remove(list, 1) end
    ns.fishPlan.Stale()
    return true
end
ns:On("LOOT_OPENED", function()
    if not IsFishingLoot then return end
    local ok, fishing = pcall(IsFishingLoot)
    if not (ok and ns.api.Safe(fishing) == true) then return end
    local okP, p = pcall(ns.nav.PlayerPos, ns.nav)
    if okP and p and FS.Note(p) then
        ns:Log("gather", string.format("learned a fishing spot at %.1f, %.1f (map %d)", p.x * 100, p.y * 100, p.map))
    end
end)

-- Every spot Flow knows on your continent, nearest first in a straight line: { { key, learned, zone, need, yd, pt } }
function FS.Known(me)
    local N, zones, out = ns.nav, ns.mapZoneLevels.ZONES, {}
    local function add(s, learned)
        local cont, wx, wy = N:ToWorld(s.map, s.x, s.y)
        if not wx or cont ~= me.cont then return end
        local zone = N.ZoneOf(s.map)
        local yd = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
        out[#out + 1] = { key = string.format("%d:%.3f:%.3f", s.map, s.x, s.y), learned = learned, zone = zone, need = FS.Need(zone, zones),
            yd = yd, pt = { map = s.map, x = s.x, y = s.y, cont = cont, wx = wx, wy = wy } }
    end
    for _, s in ipairs(db()) do add(s, true) end
    for _, name in ipairs(ns.places:TrainersFor("Fishing")) do
        for _, s in ipairs(ns.places:Points(name)) do add(s, false) end
    end
    table.sort(out, function(a, b) return a.yd < b.yd end)
    return out
end

function FS.Forget() ns.fishPlan.Forget() end
function FS.Spots(rank, optional, to)
    local _, max = ns.api.Skill("Fishing")
    return ns.fishPlan.Spots(rank, max, optional, to)
end
ns:Register("profSpots", "Fishing", function(rank, optional, to) return FS.Spots(rank, optional, to) end)

-- For the diagnostics.
function FS.Lines()
    local out = { string.format("fishing spots learned from your catches: %d%s", #db(), IsFishingLoot and "" or " (this game has no IsFishingLoot: none can be learned)") }
    for _, m in ipairs({ ns.fishPlan, ns.fishCasts }) do
        for _, l in ipairs(m.Lines()) do out[#out + 1] = l end
    end
    for _, l in ipairs(ns.fishSkill.Diag()) do out[#out + 1] = l end
    return out
end
