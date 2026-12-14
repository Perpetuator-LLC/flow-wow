-------------------------------------------------------------------------------
-- Flow - Tests/LookPick.lua
-- Flow Look's pick (0.35.999): never a dead mob or someone else's, never your live target flipped.
-------------------------------------------------------------------------------
local _, ns = ...

ns:Register("test", "Flow Look: the pick skips dead and someone else's, keeps your live free target, never clears it", function(t)
    local L = ns.look
    -- Your target is a live free one: kept, whatever the nameplates say.
    local p = L.PickMob({ { unit = "nameplate1" }, { unit = "target", isTarget = true } })
    t:eq(p.how, "keep", "your live free target is kept")
    local body = L.PickBody(p, { "Silithid Invader" }, true, "Faerie Fire")
    t:eq(body, "/click FlowLookButton\n/cast [@target,harm,nodead] Faerie Fire", "kept: only the tag, no /cleartarget")
    t:ok(not body:find("cleartarget", 1, true), "never cleared")
    t:eq(L.PickBody(p, { "Silithid Invader" }, true, nil), "/click FlowLookButton", "kept, no tag spell: the press changes nothing")
    -- Your target is dead or someone else's: the first live free one in sight instead.
    p = L.PickMob({ { unit = "target", isTarget = true, dead = true }, { unit = "nameplate7", tapped = true },
                    { unit = "nameplate9" }, { unit = "nameplate4", inRange = false }, { unit = "nameplate12" } })
    t:eq(p.how, "plate", "a live free one in sight")
    t:eq(p.unit, "nameplate9", "the first in range by number (nameplate4 out of range)")
    t:ok(p.skipped.dead == 1 and p.skipped.tapped == 1 and p.skipped.range == 1, "skipped: " .. L.PickLine(p))
    body = L.PickBody(p, { "Silithid Invader" }, true, "Faerie Fire")
    t:eq(body, "/click FlowLookButton\n/cleartarget\n/target nameplate9\n/cast [@target,harm,nodead] Faerie Fire\n/targetlasttarget [noexists]",
        "targeted by its nameplate, tagged only if found, old target back if not")
    -- All in sight dead or someone else's: nothing happens, and the button says so.
    p = L.PickMob({ { unit = "target", isTarget = true, tapped = true }, { unit = "nameplate2", dead = true } })
    t:eq(p.how, "none", "none live and free in sight")
    t:eq(L.PickBody(p, { "Silithid Invader" }, true, "Faerie Fire"), "/click FlowLookButton", "no target change, no cast")
    t:eq(L.PickWords(p, "Silithid Invader"), "No live Silithid Invader in range", "the button's line")
    -- None in sight: the game's search by name, tagged only alive.
    p = L.PickMob({})
    t:eq(p.how, "look", "none in sight: look by name")
    t:ok(L.PickBody(p, { "Silithid Invader" }, true, "Faerie Fire"):find("/targetexact Silithid Invader\n/cast [@target,harm,nodead] Faerie Fire", 1, true) ~= nil, "by name, then the tag on a live enemy")
    t:eq(L.PickLine(L.PickMob({ { unit = "nameplate3", dead = true } })), "none; skipped 1 dead, 0 someone else's, 0 out of range", "in words for the diagnostics")
    t:eq(L.PickMob(nil).how, "look", "no list: no error")
end)

ns:Register("test", "click: Flow Look's press records what it picked and skipped", function(t)
    local L = ns.look
    local b = _G.FlowLookButton
    if not b then t:ok(true, "Flow Look's button not built yet: nothing to press"); return end
    local pre = b:GetScript("PreClick")
    t:ok(type(pre) == "function", "a press is counted before the click")
    local keepPick, keepSeen, keepCur, keepDown = L.lastPick, L.seen.presses, L.current, L.lastDown
    L.lastPick = { how = "none", skipped = { dead = 2, tapped = 1, range = 0 } }
    L.lastDown = nil
    local ok, err = pcall(pre, b, "LeftButton", true)
    t:ok(ok, "the press runs" .. (ok and "" or (": " .. tostring(err))))
    local c = L.current
    t:ok(c and c.pick == "none; skipped 2 dead, 1 someone else's, 0 out of range", "the pick is kept with the press: " .. tostring(c and c.pick))
    t:ok(c and L.PressLine(c):find("picked none", 1, true) ~= nil, "and said in its diagnostics line")
    L.lastPick, L.seen.presses, L.current, L.lastDown = keepPick, keepSeen, keepCur, keepDown
end)
