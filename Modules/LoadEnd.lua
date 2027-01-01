-------------------------------------------------------------------------------
-- Flow - LoadEnd.lua
-- The last file in Flow.toc (0.35.771): marks when Flow's files have all run, for the diagnostics'
-- "loading" line (Diag.lua, D.LoadLine). Keep it last: after it only AtEnd.lua, which does nothing (HalfLoad.lua).
-------------------------------------------------------------------------------

local _, ns = ...
ns.firstUp.Listen()   -- (what works from the first moment: after every other file's own events)
if ns.loadClock and debugprofilestop then ns.loadClock.files = debugprofilestop() end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if ns.loadClock and debugprofilestop and not ns.loadClock.world then ns.loadClock.world = debugprofilestop() end
    if ns.reloadTime then ns.reloadTime.World(isLogin, isReload) end   -- (26.52.104)
end)
