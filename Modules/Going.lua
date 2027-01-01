-------------------------------------------------------------------------------
-- Flow - Going.lua
-- How you're getting about: on a flight path, flying, riding, swimming, and how fast. The one place that asks the game
-- (26.53.149).
--
-- /flow test runs while you play, and a flight is a good moment for it. On 31 Dec three self-tests failed on the way to
-- Gadgetzan: in the air Flow works out no way to a step and button 1 has nothing to offer, both as they should, so a test
-- of either found nothing. Five more had each asked the game and skipped themselves.
--
-- Everything asks here now (tools\lint.ps1 refuses the game's own calls elsewhere). For a self-test you stand still on the
-- ground, whatever you're doing (the `testAside` below); one that wants something else puts it in G.stand:
-- { flight = true, flying = true, mounted = true, swimming = true, speed = 9.8 }.
-------------------------------------------------------------------------------

local _, ns = ...
local G = {}
ns.going = G

G.STILL = {}
G.stand = nil     -- (self-tests: how you're getting about, in place of the game's answer)

-- -> true, false, or nil when the game won't say
local function ask(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    if not ok then return nil end
    if ns.api and ns.api.Safe then v = ns.api.Safe(v) end
    if v == nil then return nil end
    return v and true or false
end

-- On a flight path: a wind rider or a gryphon takes you, and nothing you do counts until you land.
function G.Flight()
    if G.stand then return G.stand.flight == true end
    return ask(UnitOnTaxi, "player")
end
-- In the air by your own wings or mount.
function G.Flying()
    if G.stand then return G.stand.flying == true end
    return ask(IsFlying)
end
-- Either: you're over the ground, not on it.
function G.Air() return G.Flight() or G.Flying() or false end
function G.Mounted()
    if G.stand then return G.stand.mounted == true end
    return ask(IsMounted)
end
function G.Swimming()
    if G.stand then return G.stand.swimming == true end
    return ask(IsSwimming)
end
-- Yards a second, a flight's too; nil when the game won't say.
function G.Speed()
    if G.stand then return G.stand.speed or 0 end
    if not GetUnitSpeed then return nil end
    local ok, v = pcall(GetUnitSpeed, "player")
    if not ok then return nil end
    if ns.api and ns.api.Safe then v = ns.api.Safe(v) end
    return type(v) == "number" and v or nil
end

ns:Register("testAside", "going", {
    of = function() return G end,
    keep = { "stand" },
    start = function() G.stand = G.STILL end,
})
