-------------------------------------------------------------------------------
-- Flow - HalfLoad.lua
-- Was Flow being updated while the game loaded it? (26.53.233)
--
-- On 1 January a new version was put in Flow's folder in the very second of a /reload. The game had read the old Flow.toc and
-- the old Style.lua, and then the new Choices.lua, which calls what only the new Style.lua has: 89 self-tests failed, the unit
-- frames and nameplates broke, and nothing said why. It can happen to anybody whose Flow is updated while the game loads it.
--
-- The game reads Flow.toc, then its files one by one. Git writes what changed file by file too, in the order of their names
-- (capitals first). So two small files at the top of the folder say which version they belong to, and nothing else:
--   Version.lua   read first by the game, written last by git (after Modules). New: everything was there before the game began.
--   AtEnd.lua     read last by the game, written first by git (before Bindings.xml). Old: nothing had changed when it was done.
-- With both the same as the version the game read in Flow.toc, every file is of that version. tools\lint.ps1 writes the two, and
-- refuses a commit where they, their places in Flow.toc or their place among the names are wrong.
--
-- What it can't see: two states of the files with the same version number (edits not yet committed, a branch of a contributor);
-- files written in another order (a zip unpacked over the folder, git with checkout.workers above 1), where one of the two may
-- still be wrong by luck; and pictures, which the game reads when they're first drawn.
--
-- In such a session: one line in chat, the same at the top of the Flow menu and under Flow Top Bar's tooltips; no self-tests;
-- and no error of it is kept on the list of problems, for it says nothing about either version.
-- The same two versions at two loads in a row isn't an update under way: then the files are wrong (a commit that forgot them, a
-- broken copy), a /reload won't help, and only the diagnostics say so.
-------------------------------------------------------------------------------

local _, ns = ...
local H = {
    why = nil,     -- "toc 26.53.222, files 26.53.223": Flow is half loaded
    stuck = nil,   -- the same, at the second load in a row
}
ns.halfLoad = H

H.SAY = "Flow was being updated while the game loaded it. Type /reload once more."

-- Pure. toc: the version the game read in Flow.toc ("?": it doesn't say); first, last: the two files' (nil: it never ran).
-- -> what differs, or nil
function H.Why(toc, first, last)
    if toc == "?" then toc = first end
    if first == toc and last == toc then return nil end
    local files = first == last and tostring(first or "unknown") or string.format("%s to %s", first or "unknown", last or "unknown")
    return string.format("toc %s, files %s", tostring(toc or "unknown"), files)
end
-- Pure. was: what was found at the load before. -> half loaded (or nil), stuck (or nil)
function H.Judge(why, was)
    if why and why == was then return nil, why end
    return why, nil
end

function H.On() return H.why ~= nil end
-- The diagnostics' line, and what /flow test answers with. nil: all of one version
function H.Line()
    if H.why then return "loaded half of two versions: " .. H.why .. ". " .. H.SAY end
    return H.stuck and "the files say another version than Flow.toc, at two loads in a row: " .. H.stuck .. " (Version.lua and AtEnd.lua; tools\\lint.ps1 writes them)" or nil
end

-- (After every file, before anything else of Flow's reads its saved data: this file is high up in Flow.toc.)
ns:OnLoad(function(saved)
    local why = H.Why(ns.Version and ns.Version() or "?", ns.stampFirst, ns.stampLast)
    H.why, H.stuck = H.Judge(why, saved.halfLoad)
    saved.halfLoad = why
end)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if H.why and (isLogin or isReload) then ns:Print(H.SAY) end
end)

ns:Register("testAside", "half loaded", { of = function() return H end, none = { "why", "stuck" } })
