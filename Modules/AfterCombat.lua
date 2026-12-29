-------------------------------------------------------------------------------
-- Flow - AfterCombat.lua
-- One "after this fight" queue for the part of a change the game won't take in a fight (26.51.47).
--
-- "I'm ... trying to open these different flow windows while I'm just running, but I'm being attacked
-- and I can't open them because I'm in combat ... let's just allow all flow windows to be open in
-- combat. Editing everything in combat." Flow's windows are plain frames: they open, move, refill and
-- take clicks in a fight. What the game locks in a fight is only its secure side: what a secure button
-- casts (SetAttribute), a key binding, a macro, a secure frame moved, shown or hidden, a protected
-- setting. So a window keeps working in a fight and only that part waits here, keyed (the last ask for
-- a key wins), and runs, in the order first asked, as the fight ends.
--
-- ns.AfterCombat(key, fn[, fight])  now out of a fight; in one, queued. -> true when queued.
-- ns.afterCombat.Held(key, fn[, fight])  in a fight, queues fn and -> true (the caller stops: fn calls
--     it again after the fight); out of one -> false and nothing is queued (the caller goes on).
-- ns.afterCombat.Put(key, fn, ready)  (26.53.40) for what has more to wait for than the fight (you're dead, casting):
--     ready() -> nil when it may run, else why not. Asked as the fight ends and every AC.AGAIN s from then on, out of
--     a fight only. What a click on a gear set in a fight waits with (Gear/AfterFight.lua).
-- fight: stands in for the game's lockdown (the self-tests pass it in; never stand in for the game's).
-------------------------------------------------------------------------------

local _, ns = ...
local AC = { queue = {}, order = {}, ready = {}, ran = 0, asked = 0 }
ns.afterCombat = AC

-- What a window says when part of a change waits (one short line, not an error).
AC.NOTE = "Saved. Key and button changes apply after this fight."
AC.AGAIN = 0.5   -- seconds between two looks at what isn't ready yet, out of a fight

-- In the game's lockdown now (what makes secure frames refuse changes).
function AC.Locked() return (InCombatLockdown and InCombatLockdown()) and true or false end

local function fightOr(fight)
    if fight == nil then return AC.Locked() end
    return fight and true or false
end

local function put(key, fn)
    key = tostring(key)
    if not AC.queue[key] then AC.order[#AC.order + 1] = key end
    AC.queue[key], AC.ready[key] = fn, nil
    AC.asked = AC.asked + 1
    AC.lastKey = key
end

-- Why one can't run yet (nil: it can). One whose question errors runs: it's never stuck here.
local function notYet(ready)
    if not ready then return nil end
    local ok, why = pcall(ready)
    if not ok then ns:Log("afterCombat", "ready: " .. tostring(why)) return nil end
    return why
end
local soon
local function wake()
    if soon or AC.Locked() or not (C_Timer and C_Timer.After) then return end   -- (in a fight its end wakes it)
    soon = true
    C_Timer.After(AC.AGAIN, function()
        soon = nil
        if not AC.Locked() then AC.Flush(true) end
    end)
end
function AC.Put(key, fn, ready)
    put(key, fn)
    AC.ready[tostring(key)] = ready
    wake()
end

function AC.Held(key, fn, fight)
    if not fightOr(fight) then return false end
    put(key, fn)
    return true
end

-- Is something waiting under key? -> true/false
function AC.Waiting(key) return AC.queue[tostring(key)] ~= nil end

-- How many wait now.
function AC.Count() return #AC.order end

-- Drops what waits under key (a test cleaning up, or a change taken back). -> true when there was one.
function AC.Drop(key)
    key = tostring(key)
    if not AC.queue[key] then return false end
    AC.queue[key], AC.ready[key] = nil, nil
    for i, k in ipairs(AC.order) do if k == key then table.remove(AC.order, i) break end end
    return true
end

-- Runs what waits under key alone, and drops it (the self-tests: never the rest of the queue). -> true when it ran.
function AC.RunOne(key)
    local fn = AC.queue[tostring(key)]
    if not fn or notYet(AC.ready[tostring(key)]) then return false end
    AC.Drop(key)
    local ok, err = pcall(fn)
    if not ok then ns:Log("afterCombat", tostring(key) .. ": " .. tostring(err)) end
    return true
end

-- Runs everything waiting, in the order first asked. A job that asks again while it runs (still locked:
-- the tests) is kept for next time, and so is one that isn't ready. waiters: only those put with a `ready`. -> how many ran.
function AC.Flush(waiters)
    local order, queue, ready = AC.order, AC.queue, AC.ready
    AC.order, AC.queue, AC.ready = {}, {}, {}
    local n, kept = 0, false
    for _, key in ipairs(order) do
        local fn = queue[key]
        if fn and ((waiters and not ready[key]) or notYet(ready[key])) then
            AC.order[#AC.order + 1], AC.queue[key], AC.ready[key] = key, fn, ready[key]
            kept = kept or ready[key] ~= nil
        elseif fn then
            local ok, err = pcall(fn)
            n = n + 1
            if not ok then ns:Log("afterCombat", key .. ": " .. tostring(err)) end
        end
    end
    AC.ran = AC.ran + n
    if kept then wake() end
    return n
end

-- One line for the diagnostics.
function AC.Line()
    return string.format("after this fight: %d waiting (%s); %d asked, %d ran this session",
        #AC.order, #AC.order > 0 and table.concat(AC.order, ", ") or "none", AC.asked, AC.ran)
end

-- (26.51.47) May a frame be moved now? Always, but a secure (protected) one in a fight. fight: as above.
function AC.CanMove(f, fight)
    if not fightOr(fight) then return true end
    if type(f) ~= "table" or not f.IsProtected then return true end
    local ok, p = pcall(f.IsProtected, f)
    return not (ok and p)
end
ns.MovableNow = AC.CanMove

function ns.AfterCombat(key, fn, fight)
    if AC.Held(key, fn, fight) then return true end
    local ok, err = pcall(fn)
    if not ok then ns:Log("afterCombat", tostring(key) .. ": " .. tostring(err)) end
    return false
end

-- (A moment after the lockdown lifts: the game's own handlers of the same event go first.)
ns:On("PLAYER_REGEN_ENABLED", function()
    if #AC.order == 0 then return end
    if C_Timer and C_Timer.After then C_Timer.After(0, function() if not AC.Locked() then AC.Flush() end end) else AC.Flush() end
end)
