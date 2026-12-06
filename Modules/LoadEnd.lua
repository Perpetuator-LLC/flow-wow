-------------------------------------------------------------------------------
-- Flow - LoadEnd.lua
-- The last file in Flow.toc (0.35.771): marks when Flow's files have all run, for the diagnostics'
-- "loading" line (Diag.lua, D.LoadLine). Keep it last.
-------------------------------------------------------------------------------

local _, ns = ...
if ns.loadClock and debugprofilestop then ns.loadClock.files = debugprofilestop() end
ns:On("PLAYER_ENTERING_WORLD", function()
    if ns.loadClock and debugprofilestop and not ns.loadClock.world then ns.loadClock.world = debugprofilestop() end
end)
