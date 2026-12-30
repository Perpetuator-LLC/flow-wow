-- The route's plan, made a few milliseconds a frame (26.53.55).
--
-- "The game just kind of pauses and glitches. Feels like lag, but I know I'm not lagging." Ordering a route of 45
-- steps took 85 to 190 ms, half a second at worst, and it was one piece of work in one frame: the game stood still
-- for it every ten seconds or so. Here the same work is a job: it runs for PJ.MS of a frame, stands still, and goes on the
-- next frame (Perf.lua P.Spread; where it may stop: Planner.lua rest()). What you see stays until the new plan is
-- whole, then changes at once.
--
--   * One job at a time; what you asked for by hand (a pick, a preview on the map) goes before the rest, with a bigger share.
--   * The steps it works on are its own copies: what the planning puts on them for a while (NearFirst.lua, LookAhead.lua,
--     Spread.lua) is never on the real ones between two frames. PJ.Home gives the plan the real ones back.
--   * job.stale(): the world changed under it. It's dropped, and whoever started it starts another (Nav.lua, which lets
--     one finish after a few in a row, so an order always comes out in the end).
--   * In a fight a job nobody asked for by hand waits, PJ.FIGHT_WAIT seconds at most.
--   * A job that ends in an error is done again in one go, the way every plan was made before, and it's on the problems list.
--   * While self-tests run, a plan is made at once: a test reads the answer on its next line.

local _, ns = ...
local PJ = {}
ns.planJob = PJ

PJ.MS, PJ.HAND_MS = 4, 6   -- a frame's share, in ms: 60 frames a second leave 16 for everything
PJ.FIGHT_WAIT = 20         -- as long as a gathering of the steps waits (Nav.lua N.LITE_GATHER)
PJ.last = {}               -- { [key] = { ms, frames, longest, dropped } } the last finished job of each kind (diagnostics)
PJ.dropped = {}            -- { [key] = how many were dropped since the reload }
PJ.stand = nil             -- (self-tests: true = jobs even now; the next frame is theirs to give: PJ.later)

local waiting, running = {}, nil

-- Jobs now, or everything at once? (Self-tests, and a client that can't call back next frame.)
function PJ.On()
    if PJ.stand ~= nil then return PJ.stand end
    return not (ns.tests and ns.tests.running) and C_Timer ~= nil and C_Timer.After ~= nil and debugprofilestop ~= nil
end
function PJ.Is(key)
    if running and running.key == key then return running end
    for _, j in ipairs(waiting) do if j.key == key then return j end end
    return nil
end
-- You're looking at it now (the Flow Router opened): the bigger share.
function PJ.Hurry(key)
    local j = PJ.Is(key)
    if j then j.hand = true; if j.handle then j.handle.ms, j.handle.hand = PJ.HAND_MS, true end end
end

-- Pure: does a job stand still for this fight? since: seconds it has stood still for it
function PJ.Waits(fight, hand, since) return fight and not hand and since < PJ.FIGHT_WAIT end

local nextJob
local function over(job)
    if running == job then running = nil end
    ns.planner.JobOver()
end
-- Stops a job where it is: nothing of it is left but what undo() can't know of.
local function halt(job)
    if not job.handle then return end
    job.handle.Stop()
    job.handle = nil
    over(job)
    if job.undo then job.undo(job) end
end
local function drop(job)
    halt(job)
    PJ.dropped[job.key] = (PJ.dropped[job.key] or 0) + 1
    if job.drop then job.drop(job) end
end
-- Drops a job, running or waiting. quiet: its owner needn't hear of it (it starts another at once).
function PJ.Drop(key, quiet)
    local j = PJ.Is(key)
    if not j then return false end
    for i = #waiting, 1, -1 do if waiting[i] == j then table.remove(waiting, i) end end
    if quiet then j.drop = nil end
    drop(j)
    nextJob()
    return true
end

local function begin(job)
    running = job
    local held = 0
    local after = PJ.later or ns.turns.After   -- (26.53.66: in Flow's one line)
    -- Between two frames: is it still wanted, and is this the moment?
    local function later(_, go, h)
        local function look()
            if running ~= job then return end
            if job.stale and job.stale(job) then drop(job); nextJob() return end
            if PJ.Waits(ns.InFight(), job.hand, held) then held = held + 0.5; after(0.5, look, h) return end
            go()
        end
        after(0, look, h)
    end
    local function done(ok, res)
        local h = job.handle
        job.handle = nil
        PJ.last[job.key] = { ms = h.spent, frames = h.slices, longest = h.longest, held = held }
        over(job)
        if not ok then
            ns:Log("nav", string.format("%s: made again in one go: %s", job.key, tostring(res)))
            if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "perf", ns.planner.PERF, "a plan made over frames ended in an error and was made again in one go") end
            ok, res = pcall(job.run, nil)
        end
        local okD, err = pcall(job.done, ok, res, job)
        if not okD then ns:Log("nav", job.key .. ": " .. tostring(err)) end
        nextJob()
    end
    job.handle = ns.perf.Spread(ns.planner.PERF, function(breathe, due)
        ns.planner.JobBegins()
        return job.run({ due = due, breathe = breathe })
    end, done, later)
    job.handle.ms, job.handle.hand = job.hand and PJ.HAND_MS or PJ.MS, job.hand and true or nil
end
function nextJob()
    if running then return end
    local j = table.remove(waiting, 1)
    if j then begin(j) end
end

-- Starts a job. job = { key (one of a kind: a new one takes the old one's place), hand, run(rests) -> the answer (rests:
-- { due, breathe } for the planner's options, nil = all at once), done(ok, answer, job), stale(job) -> drop it?, drop(job),
-- undo(job): it was stopped halfway (dropped, or to start over later) }
function PJ.Start(job)
    local was = PJ.Is(job.key)
    if was then PJ.Drop(job.key, true) end
    if job.hand and running and not running.hand then
        -- (What nobody asked for makes room, and starts over after.)
        local r = running
        halt(r)
        table.insert(waiting, 1, r)
    end
    if job.hand then table.insert(waiting, 1, job) else waiting[#waiting + 1] = job end
    nextJob()
    return job
end

-- One plan inside a job somebody else spreads (Nav.lua N.Sliced: "What's next?" in a dungeon): stops when `ms` of the frame are
-- gone, by yielding to them. run: as a job's. -> ok, the answer
function PJ.Inline(run, ms)
    if running then
        local r = running
        halt(r)
        table.insert(waiting, 1, r)
    end
    local now = debugprofilestop or function() return 0 end
    local t0, share = now(), 0
    local rests = { due = function() return now() - t0 >= share end, breathe = function() coroutine.yield() end }
    local co = coroutine.create(function() ns.planner.JobBegins(); return run(rests) end)
    while true do
        t0, share = now(), ns.turns.Share(ms or PJ.MS)
        local ok, res = coroutine.resume(co)
        if not ok then
            ns.planner.JobOver()
            ns:Log("nav", "made again in one go: " .. tostring(res))
            ok, res = pcall(run, nil)
            nextJob()
            return ok, res
        end
        if coroutine.status(co) == "dead" then ns.planner.JobOver(); nextJob() return true, res end
        coroutine.yield()
    end
end

-- A self-test starts with no job; one under way begins again after it.
ns:Register("testAside", "plans made over frames", {
    take = function()
        if running then
            local r = running
            halt(r)
            table.insert(waiting, 1, r)
        end
        local was = waiting
        waiting = {}
        return was
    end,
    back = function(was)
        if running then halt(running) end
        waiting, PJ.stand, PJ.later = was, nil, nil
        nextJob()
    end,
})
ns:Register("testAside", "the plan being made", { of = function() return ns.nav end, none = { "planHand", "planTries", "planHeld", "gatherQuiet", "gatherLoud" },
    keep = { "planDirty", "planNone", "profNone", "profDirty", "profPos" } })

-- The job's own steps: each a copy, its spots and lists shared. -> { step }, { [copy] = the real one }
function PJ.Copies(goals)
    local out, back = {}, {}
    for i, g in ipairs(goals or {}) do
        local c = {}
        for k, v in pairs(g) do c[k] = v end
        out[i], back[c] = c, g
    end
    return out, back
end
-- The plan with the real steps in it again. (Steps only it knows, if there are any, stay as they are.)
function PJ.Home(plan, back)
    if type(plan) ~= "table" then return plan end
    for _, e in ipairs(plan) do e.goal = back[e.goal] or e.goal end
    for _, r in pairs(plan.along or {}) do
        r.goal, r.last, r.next = back[r.goal] or r.goal, r.last and (back[r.last] or r.last), r.next and (back[r.next] or r.next)
    end
    for _, a in pairs(plan.spreads or {}) do if a.goal then a.goal = back[a.goal] or a.goal end end
    return plan
end
-- A plan made from steps that have been gathered again since: the same plan with the new ones, without those that are gone.
-- -> the plan, how many are gone
function PJ.Rekey(plan, goals)
    if type(plan) ~= "table" then return plan, 0 end
    local byKey, gone = {}, 0
    for _, g in ipairs(goals or {}) do byKey[g.key] = g end
    for i = #plan, 1, -1 do
        local g = byKey[plan[i].goal.key]
        if g then plan[i].goal = g else table.remove(plan, i); gone = gone + 1 end
    end
    return plan, gone
end

-- The diagnostics' line.
function PJ.Lines()
    local out = {}
    for _, key in ipairs({ "route", "professions", "quicker way", "preview" }) do
        local r = PJ.last[key]
        if r then
            out[#out + 1] = string.format("  the last %s: %.0f ms in %d frame(s), the longest %.1f ms%s; dropped and started again since the reload: %d",
                key, r.ms, r.frames, r.longest, r.held > 0 and string.format(", waited %.1f s for a fight", r.held) or "", PJ.dropped[key] or 0)
        end
    end
    if #out > 0 then table.insert(out, 1, string.format("  made over frames, %d ms of each (%d when you asked for it):", PJ.MS, PJ.HAND_MS)) end
    local same = ns.sameSteps.Line()
    if same then out[#out + 1] = same end
    local cut = ns.nav.cutSlow
    if cut then out[#out + 1] = string.format("  putting the gathered steps in order for the route: the longest piece took %.1f ms (%s)", cut.ms, tostring(cut.what)) end
    local slow = {}
    for key, ms in pairs(ns.advisor.slow) do slow[#slow + 1] = { key = key, ms = ms } end
    table.sort(slow, function(a, b) return a.ms > b.ms end)
    for i = 1, math.min(5, #slow) do slow[i] = string.format("%s %.1f ms", slow[i].key, slow[i].ms) end
    if #slow > 0 then out[#out + 1] = "  Flow Improvements, the longest piece of a frame each: " .. table.concat(slow, ", ", 1, math.min(5, #slow)) end
    return out
end
