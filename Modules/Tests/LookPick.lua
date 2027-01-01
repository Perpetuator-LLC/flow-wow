-------------------------------------------------------------------------------
-- Flow - Tests/LookPick.lua
-- Flow Look's pick (0.35.999): never a dead mob or someone else's, never your live target flipped.
-------------------------------------------------------------------------------
local _, ns = ...

ns:Register("test", "Flow Look: the pick skips dead and someone else's, keeps your live free target, never clears it", function(t)
    local L = ns.look
    local function lines(p, tag) return (L.KeyBody(p, { { name = "Silithid Invader", whole = true } }, tag and { spell = tag }, { exact = true })) end
    -- Your target is a live free one: kept, whatever the nameplates say.
    local p = L.PickMob({ { unit = "nameplate1" }, { unit = "target", isTarget = true } })
    t:eq(p.how, "keep", "your live free target is kept")
    local body = lines(p, "Faerie Fire")
    t:eq(body, "/click FlowLookButton\n/stopmacro [combat,harm,nodead]\n/cleartarget [dead][noharm]\n/targetexact [@target,noexists] Silithid Invader\n/cast [@target,harm,nodead] Faerie Fire\n/targetlasttarget [@target,noexists]",
        "kept: the tag; cleared and looked for only once it's dead or gone")
    t:ok(lines(p):find("\n/startattack [@target,harm,nodead]\n", 1, true) ~= nil, "kept, no tag spell at all: your attack on it")
    -- Your target is dead or someone else's: the first live free one in sight instead.
    p = L.PickMob({ { unit = "target", isTarget = true, dead = true }, { unit = "nameplate7", tapped = true },
                    { unit = "nameplate9" }, { unit = "nameplate4", inRange = false }, { unit = "nameplate12" } })
    t:eq(p.how, "plate", "a live free one in sight")
    t:eq(p.unit, "nameplate9", "the first in range by number (nameplate4 out of range)")
    t:ok(p.skipped.dead == 1 and p.skipped.tapped == 1 and p.skipped.range == 1, "skipped: " .. L.PickLine(p))
    body = lines(p, "Faerie Fire")
    t:eq(body, "/click FlowLookButton\n/stopmacro [combat,harm,nodead]\n/cleartarget\n/target [nocombat] nameplate9\n/targetexact [@target,combat,noexists] Silithid Invader\n"
        .. "/cast [@target,harm,nodead] Faerie Fire\n/targetlasttarget [@target,noexists]",
        "targeted by its nameplate; by name only in a fight (one in sight is someone else's)")
    -- All in sight dead or someone else's: nothing happens, and the button says so.
    p = L.PickMob({ { unit = "target", isTarget = true, tapped = true }, { unit = "nameplate2", dead = true } })
    t:eq(p.how, "none", "none live and free in sight")
    for line in lines(p, "Faerie Fire"):gmatch("[^\n]+") do
        t:ok(line == L.CLICK_LINE or line:find("[combat", 1, true) ~= nil or line:find("[@target,combat", 1, true) ~= nil, "out of a fight no target change and no cast: " .. line)
    end
    t:eq(L.PickWords(p, "Silithid Invader"), "No live Silithid Invader in range", "the button's line")
    -- None in sight: the game's search by name, tagged only alive.
    p = L.PickMob({})
    t:eq(p.how, "look", "none in sight: look by name")
    t:ok(lines(p, "Faerie Fire"):find("/targetexact [@target,noexists] Silithid Invader\n/cast [@target,harm,nodead] Faerie Fire", 1, true) ~= nil, "by name, then the tag on a live enemy")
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

ns:Register("test", "Flow Look: targeting by nameplate is opt-in; off, the name search as before", function(t)
    local L = ns.look
    local p = { how = "plate", unit = "nameplate3", skipped = { dead = 1, tapped = 0, range = 0 } }
    t:eq(L.PlateOff(p, false).how, "look", "off: by name")
    t:eq(L.PlateOff(p, false).skipped.dead, 1, "what was skipped is still said")
    t:eq(L.PlateOff(p, false).try, "nameplate3", "its nameplate only when the name finds a corpse or nobody")
    t:eq(L.PlateOff(p, true).unit, "nameplate3", "on: by its nameplate")
    t:eq(L.PlateOff({ how = "keep" }, false).how, "keep", "your target is kept either way")
    t:eq(L.PlateOff({ how = "none" }, false).how, "none", "all taken: nothing either way")
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == "Flow Look targets the mob it picked by its nameplate" then def = d end end
    t:ok(def ~= nil, "a tick in Flow Settings")
    if def then
        local was = def.get()
        local ok = pcall(def.set, not was)
        t:ok(ok and def.get() == not was, "its click turns it")
        pcall(def.set, was)
        t:eq(def.get(), was, "put back")
    end
end)

ns:Register("test", "Flow Look: each press says whether it left you on a dead one or someone else's, and how many in sight had no range", function(t)
    local L = ns.look
    t:eq(L.AfterState(true, true, false), "dead", "a corpse targeted after the press")
    t:eq(L.AfterState(true, false, true), "someone else's", "someone else's targeted after the press")
    t:eq(L.AfterState(true, false, false), nil, "a live free one: nothing to say")
    t:eq(L.AfterState(false, true, true), nil, "no target: nothing to say")
    local p = L.PickMob({ { unit = "nameplate2" }, { unit = "nameplate5", inRange = true }, { unit = "nameplate6", inRange = false } })
    t:eq(p.unit, "nameplate2", "range not known still counts as a pick")
    t:eq(L.PickLine(p), "plate nameplate2; skipped 0 dead, 0 someone else's, 1 out of range; range not known for 1", "said in the press line")
    t:ok(L.PressLine({ at = "1", afterState = "dead" }):find("your target after: dead", 1, true) ~= nil, "in the press's diagnostics line")
end)
