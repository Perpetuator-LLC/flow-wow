-------------------------------------------------------------------------------
-- Flow - Inside.lua
-- Are you in a dungeon? The one place that asks the game (26.53.27).
--
-- Some fifteen parts of Flow each asked the game themselves, so a self-test could not say where you stand: standing in
-- for the game's own function taints it. On 28 Dec a druid reloaded inside Razorfen Downs, and eight self-tests of the
-- route failed for being run in there: the Flow Tracker showed the dungeon, the custom route waited until you were out.
--
-- Everything asks I.Where and I.Info now (tools\lint.ps1 refuses the game's own calls anywhere else). Each keeps what it
-- means by "in a dungeon": some count a raid, some a battleground, some anything that isn't the open world.
-- For a self-test you're outside, wherever you really are (the `testAside` below); one that wants a dungeon puts its own
-- in I.stand: { kind = "party", name = "Razorfen Downs", difficulty = 1, id = 129, map = nil }.
-------------------------------------------------------------------------------

local _, ns = ...
local I = {}
ns.inside = I

I.OUTSIDE = { kind = "none" }
I.stand = nil     -- (self-tests: where you are, in place of the game's answer)

local function safe(v)
    if ns.api and ns.api.Safe then return ns.api.Safe(v) end
    return v
end

-- -> inside?, kind: "party" (a dungeon), "raid", "pvp", "arena", "scenario", or "none" in the open world
function I.Where()
    local s = I.stand
    if s then return s.kind ~= "none", s.kind end
    if not IsInInstance then return false, "none" end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok then return false, "none" end
    inside, kind = safe(inside) and true or false, safe(kind)
    return inside, kind or (inside and "unknown" or "none")
end

-- What it is: its name, difficulty and the game's number for it (nil: not told). Outside, the game names the continent:
-- ask I.Where first.
function I.Info()
    local s = I.stand
    if s then return s.name, s.difficulty, s.id end
    if not GetInstanceInfo then return nil end
    local ok, name, _, difficulty, _, _, _, _, id = pcall(GetInstanceInfo)
    if not ok then return nil end
    return safe(name), safe(difficulty), safe(id)
end

ns:Register("testAside", "inside", {
    of = function() return I end,
    keep = { "stand" },
    start = function() I.stand = I.OUTSIDE end,
})
