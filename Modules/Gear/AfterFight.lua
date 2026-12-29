-------------------------------------------------------------------------------
-- Flow - Gear/AfterFight.lua
-- Gear you asked for in a fight goes on as soon as it ends (26.53.40).
--
-- "I was trying to switch my gear set, but I was in combat ... can we have it queue it so that as soon as they're out of
-- combat, we switch to that gear set? Because that's what the user would expect, right?"
--
-- The game swaps armour only out of a fight. A click on a set's icon in one said so and did nothing, and between two
-- pulls there are a few seconds to find the icon again. Now what one click means one clear thing for waits here: a set
-- (SetIcons.lua), a piece you chose to wear (KeepSets.lua), a bag dropped on a bag slot of Flow Top Bar (InfoBar.lua).
-- Not here: what takes a while or puts gear on and off to save it (building, changing or restoring a set).
--
-- The waiting itself is AfterCombat.lua's, the one queue for the end of a fight. This file adds what gear needs:
--   * the end of a fight isn't always the end: a new pull can come before the pieces are on. A look W.LOOK s later says
--     whether it went on; if a fight started first, it waits for the end of that one;
--   * dead, casting, a loading screen, or Flow in the middle of swapping gear: it waits for that to pass;
--   * the game refused, with no fight to blame: tried again after the next fight, W.TRIES times in all, never in a loop.
-- One thing a key: the last one asked for wins. Nothing is saved: after a /reload nothing waits.
--
--   W.Want(key, { what = "Bear", act, on, look, blocked, hurry, settle, changed })  -> the job
--     act(job)      does it. -> nil: asked of the game; or how it ended without that, and what to say
--     on(job)       is it on? -> true, or false and the name of what isn't
--     look(job)     while it waits: -> how it ended, what to say (the set is gone, or on already), or nil
--     blocked(job)  something of its own to wait for: a key of W.UNTIL, or nil
--     hurry(job)    Flow is swapping gear while this waits: what can be cut short, is
--     settle(job)   after a try, whatever came of it
--     changed(job)  it began, waits for something else, or is over: redraw
--   W.End(key, how, say)   over.   W.Until(job) -> "when the fight ends"
-------------------------------------------------------------------------------

local _, ns = ...
local W = { jobs = {}, log = {} }
ns.gearWait = W

W.LOOK = 1      -- seconds a piece has to land (before KeepSets.lua brings a set up to date: K.SETTLE)
W.TRIES = 3     -- times the game may refuse it
W.KEEP = 8      -- of the last ones, for the diagnostics
W.SETTLED = 1.5 -- seconds after a loading screen before your gear and sets can be read
W.UNTIL = { fight = "when the fight ends", dead = "when you're alive again", cast = "when your cast is over", load = "after the loading screen",
    swap = "when Flow is done swapping your gear", hand = "when nothing is on your pointer", again = "after your next fight", now = "now" }

-- What it may have to wait for (the tests stand in for these).
function W.InFight() return ns.setEdit.InFight() end
function W.Dead() return UnitIsDeadOrGhost("player") and true or false end
function W.Casting() return ns.castEdge.Now() ~= nil end
function W.After(secs, fn) ns.keepSets.After(secs, fn) end

local function each(fn)   -- (what's waiting now: fn may end one)
    local keys = {}
    for key in pairs(W.jobs) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do if W.jobs[key] then fn(key, W.jobs[key]) end end
end
local function queueKey(key) return "gear:" .. key end
local function redraw(j) if j.changed then pcall(j.changed, j) end end

-- Why it can't go on now: a key of W.UNTIL, or nil.
function W.Blocked(j)
    if W.loading then return "load" end
    if W.InFight() then return "fight" end
    if W.Dead() then return "dead" end
    if W.Casting() then return "cast" end
    if ns.setEdit.Busy() then
        if j.hurry then pcall(j.hurry, j) end
        return "swap"
    end
    for _, o in pairs(W.jobs) do if o ~= j and o.state == "trying" then return "swap" end end
    return j.blocked and j.blocked(j) or nil
end
-- What it waits for, for its tooltip: a key of W.UNTIL.
function W.Why(j)
    if j.state == "trying" then return "now" elseif j.state == "refused" then return "again" end
    return W.Blocked({ blocked = j.blocked }) or "now"
end
function W.Until(j) return W.UNTIL[W.Why(j)] end

local function wait(key, j)
    j.state = "waiting"
    ns.afterCombat.Put(queueKey(key), function() W.Try(key, j) end, function() if W.jobs[key] == j then return W.Blocked(j) end end)
end

function W.Want(key, j)
    if W.jobs[key] then W.End(key, "you chose " .. tostring(j.what) .. " instead") end
    j.key, j.refused, j.no = key, 0, 0
    j.rec = { at = time(), what = j.what, pulls = 0 }
    table.insert(W.log, j.rec)
    while #W.log > W.KEEP do table.remove(W.log, 1) end
    W.jobs[key] = j
    wait(key, j)
    ns:Log("gear", string.format("%s: goes on %s", tostring(j.what), W.Until(j)))
    redraw(j)
    return j
end

-- -> true when there was one
function W.End(key, how, say)
    local j = W.jobs[key]
    if not j then return false end
    W.jobs[key] = nil
    ns.afterCombat.Drop(queueKey(key))
    if j.state == "trying" and j.settle then pcall(j.settle, j) end
    j.state = "over"
    j.rec.ended, j.rec.endedAt = how, time()
    ns:Log("gear", W.Text(j.rec, "after the fight:"))
    if say then ns:Print(say) end
    redraw(j)
    return true
end

-- Its moment: asked of the game, then looked at.
function W.Try(key, j)
    if W.jobs[key] ~= j then return end
    j.state, j.no = "trying", j.no + 1
    local no = j.no
    local how, say
    local ok, err = ns.problems.Call(function() how, say = j.act(j) end)
    if not ok then ns:Log("gear", tostring(j.what) .. ": " .. tostring(err)); ns.problems.Caught(err)
    elseif how then W.End(key, how, say) return end
    W.After(W.LOOK, function() if W.jobs[key] == j and j.state == "trying" and j.no == no then W.Judge(key, j) end end)
end
-- A fight (or the like) came between: back to waiting.
local function back(key, j)
    if j.settle then pcall(j.settle, j) end
    j.rec.pulls = j.rec.pulls + 1
    wait(key, j)
    redraw(j)
end
function W.Judge(key, j)
    local ok, on, what = pcall(j.on, j)
    if ok and on then return W.End(key, "on") end
    if W.InFight() or W.loading or W.Dead() then return back(key, j) end
    if j.settle then pcall(j.settle, j) end
    j.refused = j.refused + 1
    j.rec.refused = j.refused
    what = tostring(what or j.what)
    local said = what == j.what and "The game didn't put " .. what .. " on" or string.format("%s: the game didn't put %s on", tostring(j.what), what)
    if j.refused >= W.TRIES then
        return W.End(key, "the game didn't put " .. what .. " on", string.format("%s, %d times. Flow leaves it.", said, W.TRIES))
    end
    j.state = "refused"   -- (out of the queue until a fight starts: PLAYER_REGEN_DISABLED, below)
    if j.refused == 1 then ns:Print(said .. ". Flow tries again after your next fight.") end
    redraw(j)
end

-- Your gear or your sets changed: is one of them on, or gone?
function W.Look()
    if W.loading then return end
    each(function(key, j)
        if j.look then
            local ok, how, say = pcall(j.look, j)
            if ok and how then W.End(key, how, say) end
        end
        if W.jobs[key] == j and j.state == "trying" then
            local ok, on = pcall(j.on, j)
            if ok and on then W.End(key, "on") end
        end
    end)
end
-- A fight starts: what hasn't gone on yet waits for the end of it.
function W.Pulled()
    W.Look()
    each(function(key, j)
        if j.state == "trying" then back(key, j)
        elseif j.state == "refused" then wait(key, j); redraw(j) end
    end)
end

for _, ev in ipairs({ "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED" }) do
    ns:On(ev, function() if next(W.jobs) then W.Look() end end)
end
ns:On("PLAYER_REGEN_DISABLED", function() if next(W.jobs) then W.Pulled() end end)
ns:On("PLAYER_LEAVING_WORLD", function() W.loading = true end)
ns:On("PLAYER_ENTERING_WORLD", function()
    if W.loading then C_Timer.After(W.SETTLED, function() W.loading = nil end) end
end)

-- (A self-test starts with nothing waiting and can't end or run what you have waiting.)
ns:Register("testAside", "gear after the fight", { of = function() return W end, none = { "loading" }, empty = { "jobs", "log" } })
ns:Register("testAside", "after this fight", { of = function() return ns.afterCombat end, empty = { "queue", "order", "ready" } })

-- Pure: one of them in a line, for the diagnostics.
function W.Text(r, when)
    local extra = {}
    if (r.pulls or 0) > 0 then extra[#extra + 1] = string.format("a fight, death or loading screen came between %d time%s", r.pulls, r.pulls == 1 and "" or "s") end
    if r.refused then extra[#extra + 1] = string.format("the game refused %d time%s", r.refused, r.refused == 1 and "" or "s") end
    return string.format("%s %s: %s%s", tostring(when), tostring(r.what), r.ended and (r.ended .. (r.endedAt and " after " .. (r.endedAt - r.at) .. " s" or "")) or "still waiting",
        #extra > 0 and " (" .. table.concat(extra, "; ") .. ")" or "")
end
function W.Lines()
    local out = {}
    for _, r in ipairs(W.log) do out[#out + 1] = "  asked for in a fight, " .. W.Text(r, date("%H:%M:%S", r.at)) end
    for _, j in pairs(W.jobs) do out[#out + 1] = string.format("  waiting now: %s, goes on %s", tostring(j.what), W.Until(j)) end
    if #out == 0 then out[1] = "  no gear asked for in a fight this session" end
    return out
end
