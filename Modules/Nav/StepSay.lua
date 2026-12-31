-------------------------------------------------------------------------------
-- Flow - Nav/StepSay.lua
-- What to do at the step you're standing at, and with whom: the arrow's second line (26.53.91).
--
-- "It's telling me to go buy recipe, curiously tasty omelet, and then it just says you're here ... maybe it should say, talk
-- to ... nearest, and whoever it is ... it's flashing on me, you're here, do your thing. What do I do?" Three people stood
-- there, and the one who sells it wasn't named.
--
--   SY.Say(g, first, who, talking)   pure: the words, or nil: "You're here", as it was
--     a person       "Talk to Nerrist"; "Talk to them" when the first line names them; "Talk to the vendor here" when Flow
--                    doesn't know who it is. A vendor's says what to buy when the first line doesn't.
--     their window   open: "Buy it now", "Learn it now", "Take it out now"
--     a thing        "Open the mailbox", "At the forge: make it here", "Click it" (a quest's poster or book)
--   SY.WhoAt(g, point, spots)        pure: who stands at that spot, of those the step could be done with
--   SY.At(g, point, first)           both, for the arrow
-------------------------------------------------------------------------------

local _, ns = ...
local SY = {}
ns.stepSay = SY

SY.NEAR = 15   -- yards from the step's spot: whoever stands there (where you stood to talk to them is a few yards off)

-- What they are, for one Flow has no name for. By the step's key, then by its kind.
local BY_KEY = { merchant = "vendor", repair = "vendor", bank = "banker", auctionhouse = "auctioneer" }
local BY_KIND = { proftrainer = "trainer", classtrainer = "trainer", hearth = "innkeeper", flight = "flight master",
    accept = "giver", turnin = "giver", talk = "giver" }
-- Pure: "vendor", "trainer", "banker", "auctioneer", "innkeeper", "flight master", "giver" (a quest's), or nil: no one to talk to
function SY.Role(g, kind)
    local key = g.key or ""
    if BY_KEY[key] then return BY_KEY[key] end
    -- (A zeppelin, a boat, a flight to take, a friend's quest, a plan to choose in a window.)
    if g.mailbox or g.crossing or g.toCont or g.fly or g.helping or key:find("^skillplan:") then return nil end
    if g.bank or g.fetch then return "banker" end
    if g.buys and g.buys.from then return g.buys.from == "ah" and "auctioneer" or "vendor" end
    if key:find("^qbuy:") then return "auctioneer" end
    if key:find("^buy:") then return "vendor" end
    if key:find("^weaponskill:") then return "weapon master" end
    if kind == "daily" then return (key:find("^pickup:") or key:find(":done$")) and "giver" or nil end
    -- (A quest's thing that somebody gives or sells.)
    if kind == "merchant" then return g.npcs and g.npcs[1] and "giver" or nil end
    return BY_KIND[kind]
end

local STATIONS = { fire = "At the fire: cook it here", forge = "At the forge: make it here", anvil = "At the anvil: make it here" }
local NEXT = { vendor = "Buy it now", auctioneer = "Buy it now", trainer = "Learn it now", ["weapon master"] = "Learn it now", banker = "Take it out now" }
local function says(first, name) return first ~= nil and name ~= nil and first:lower():find(name:lower(), 1, true) ~= nil end

-- Pure. g: the step; kind: N:StopKind's; first: the arrow's first line; who: SY.WhoAt's; talking: whose window is open
function SY.Say(g, kind, first, who, talking)
    if g.mailbox then return "Open the mailbox" end
    if kind == "craft" then
        if g.anywhere then return g.station == "fire" and "Light a fire here and cook it" or "Make it where you stand" end
        return STATIONS[g.station]
    end
    local role = SY.Role(g, kind)
    if not role then return nil end
    if g.thing then return says(first, who) and "Click it" or who and ("Click the " .. who) or nil end
    local buys = g.buys and g.buys.name and g.buys or nil
    if who and who == talking then
        if NEXT[role] and (buys or g.fetch or role == "trainer" or role == "weapon master") then return NEXT[role] end
        return nil
    end
    local to
    if says(first, who) then to = "them" elseif who then to = who
    elseif role == "giver" then return nil
    else to = "the " .. role .. " here" end
    if buys and not says(first, buys.name) then
        return string.format("Talk to %s: buy %s%s", to, (buys.need or 1) > 1 and (buys.need .. " ") or "", buys.name)
    end
    return "Talk to " .. to
end

-- Pure: who stands at the step's spot. spots(name) -> their places { cont, wx, wy }
function SY.WhoAt(g, point, spots)
    if point and point.npc then return point.npc end
    local names = g.npcs
    if not (names and names[1]) then return g.giver end
    if not names[2] then return names[1] end
    if not (point and point.wx) then return nil end
    local best, bestD
    for _, n in ipairs(names) do
        for _, s in ipairs(spots(n)) do
            if s.wx and s.cont == point.cont then
                local d = ns.api.Dist(s.wx, s.wy, point.wx, point.wy)
                if d <= SY.NEAR and (not bestD or d < bestD) then best, bestD = n, d end
            end
        end
    end
    return best
end

local function spotsOf(name)
    local out = {}
    for _, pt in ipairs(ns.places:Points(name)) do
        local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
        out[#out + 1] = { cont = cont, wx = wx, wy = wy }
    end
    return out
end
local last = {}   -- (asked at every look of the arrow, worked out once for a step as it was gathered)
function SY.At(g, point, first)
    if last.g ~= g or last.point ~= point then
        local ok, who = pcall(SY.WhoAt, g, point, spotsOf)
        last.g, last.point, last.who = g, point, ok and who or nil
    end
    -- (26.53.107: "At the fire: cook it here" with the clams still in the bank: the bank first, or nothing.)
    if ns.craftFirst.Now(g) == 0 then
        local words = ns.craftFirst.Text(g)
        return words ~= first and words or nil
    end
    return SY.Say(g, ns.nav:StopKind(g), first, last.who, ns.routeSettle.ui.talking)
end
