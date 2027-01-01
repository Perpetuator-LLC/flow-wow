-------------------------------------------------------------------------------
-- Flow - FallBack.lua
-- When something of Flow's errors, what the game itself would have given you comes back (26.53.171).
--
-- "If we have errors if we can fall back to default game behavior the player can at least keep on when bugs happen." On
-- 31 Dec an error while a nameplate was given back switched Flow's nameplates off and left the game's own hidden: no health
-- bars at all. So whatever takes the place of something of the game's (hides it, moves it, switches it off, takes its key or
-- its job) says here how the game's part comes back, and runs through here:
--
--   ns:Register("fallBack", "loot", {
--     name = "Leaving junk behind",           -- as the player knows it, for the words in chat
--     words = "...",                          -- instead of the usual sentence (FB.Words)
--     back = {                                -- the game's part, step by step, the most needed first
--       { "the game's Auto Loot", fn, fight = true },   -- fight: allowed in a fight; else it waits for the end of it
--     },
--     stands = fn() -> bool,                  -- does it take the game's place now? (nil: yes) No: an error is only noted
--     many = 3, soon = 60,                    -- this many slips within so many seconds are too many (FB.MANY, FB.SOON)
--     goesOn = true,                          -- it's still run after that, beside the game's (nil: it's off)
--   })
--
--   ns.fallBack.Run(key, fn, ...)    fn run protected. A slip is noted and the feature goes on; too many: it falls back.
--   ns.fallBack.Must(key, fn, ...)   for what gets no second try (the pull, a login): one error and it falls back.
--   ns.fallBack.Try(key, fn, ...)    for a part it can do without: an error is noted, never more.
--     -> all three: ok, then fn's results or the error. Once it has fallen back, Run and Must don't run fn: false.
--   ns.fallBack.Slip(key, err), .Fail(key, err)   the same for an error you caught yourself.
--   ns.fallBack.IsDown(key)          has it fallen back? It stays so until a /reload. Ask it where the feature would hide or
--                                    take the game's part again.
--
-- Each step of `back` is run by itself: one that fails is noted and the next ones run all the same. Every error is on the
-- problems list with its file and line, and the chat says it once. What a step does may not touch a protected frame, a key or
-- a secure button in a fight: leave `fight` off and it waits (AfterCombat.lua).
-- Costs one protected call a run, and nothing else, while nothing is wrong. The rule and how to use it: docs/ARCHITECTURE.md,
-- "Falling back to the game"; every place it's used or not needed: docs/proposals/FALL-BACK.md.
-------------------------------------------------------------------------------

local _, ns = ...
local FB = {
    down = {},     -- [key] = { err, at }: fallen back, until a /reload
    slips = {},    -- [key] = { when, when, ... }: the last ones
    told = {},     -- [key] = the words said in chat
    noted = {},    -- [key] = { err, at, n }: the last error, and how many
}
ns.fallBack = FB

FB.MANY, FB.SOON = 3, 60   -- as the nameplates' own (PlateOwn.lua O.MANY, O.SOON)
FB.LONG = 10               -- `many` for what's looked at many times a second: ten seconds of errors, so that a bad moment
                           -- (a loading screen, a spell the game hasn't told of yet) passes by itself
FB.SAME = 1                -- slips within a second are one: ten looks a second would be three slips before you blink

ns:Register("testAside", "fall back", {
    of = function() return FB end,
    empty = { "down", "slips", "told", "noted" },
    keep = { "say", "fight", "strict" },
    -- (Nothing in your chat, and what waits for a fight's end runs, unless a test asks for a fight.)
    start = function(t) t.say, t.fight, t.strict = function() end, false, true end,
})
-- (For the tests.) An error in what runs through here is a test's own failure, as before; one that breaks a thing on purpose does
-- it inside this. (26.53.221: and such an error stays off the player's list of problems.)
function FB.OnPurpose(fn, ...)
    FB.strict, ns.problems.onPurpose = nil, true
    local ok, err = pcall(fn, ...)
    FB.strict, ns.problems.onPurpose = true, nil
    if not ok then error(err, 0) end
end

local function def(key) return ns:Get("fallBack", key) or {} end

function FB.IsDown(key) return FB.down[key] ~= nil end

-- Pure: what the chat says.
function FB.Words(d, key)
    return d.words or string.format("%s had an error, so you're seeing the game's own. /reload tries Flow's again.", d.name or tostring(key))
end
-- Said once a session for each key, in one line.
function FB.Tell(key, words)
    if FB.told[key] then return false end
    FB.told[key] = words
    if FB.say then FB.say(words) else ns:Print(words) end
    return true
end

-- On the problems list, with file and line where the error says them. The same one again within a second is counted here only.
function FB.Note(key, err)
    err = tostring(err)
    local now, e = GetTime(), FB.noted[key]
    if e and e.err == err and now - e.at < FB.SAME then e.n = e.n + 1 return end
    FB.noted[key] = { err = err, at = now, n = (e and e.n or 0) + 1 }
    local PR = ns.problems
    if PR and not PR.Caught(err) then PR.Note("fall back", tostring(key), PR.Safe(err, PR.Names())) end
end

-- Flow's part has failed for good: the game's is back, and stays until a /reload.
function FB.Fail(key, err)
    FB.Note(key, err)
    if FB.down[key] then return false end
    local d = def(key)
    if d.stands then
        local ok, yes = pcall(d.stands)
        if ok and not yes then return false end
    end
    FB.down[key] = { err = tostring(err), at = GetTime() }   -- (first: the steps ask whether it's down)
    for i, step in ipairs(d.back or {}) do
        local function go()
            local ok, e = ns.perf.Guard(step[2])
            if not ok then FB.Note(key .. ": " .. step[1], e) end
        end
        if step.fight then go() else ns.AfterCombat("fallBack:" .. key .. ":" .. i, go, FB.fight) end
    end
    ns:Log("fall back", tostring(key) .. ": the game's own is back: " .. tostring(err))
    FB.Tell(key, FB.Words(d, key))
    return true
end

-- Pure: one more slip at `now`. at: when the ones before were (changed). -> too many?
function FB.TooMany(at, now, many, soon)
    if at[1] and now - at[#at] < FB.SAME then return false end
    at[#at + 1] = now
    while now - at[1] > soon do table.remove(at, 1) end
    return #at >= many
end
-- An error the feature may get over. -> did it fall back?
function FB.Slip(key, err)
    FB.Note(key, err)
    if FB.down[key] then return false end
    local d = def(key)
    local at = FB.slips[key] or {}
    FB.slips[key] = at
    return FB.TooMany(at, GetTime(), d.many or FB.MANY, d.soon or FB.SOON) and FB.Fail(key, err)
end

-- (One function for all three, so a call's results go through without a table.)
local function after(how, key, ok, ...)
    if not ok then
        if FB.strict then error((...), 0) end
        how(key, (...))
    end
    return ok, ...
end
function FB.Run(key, fn, ...)
    if FB.down[key] and not def(key).goesOn then return false end
    return after(FB.Slip, key, ns.perf.Guard(fn, ...))
end
function FB.Must(key, fn, ...)
    if FB.down[key] then return false end
    return after(FB.Fail, key, ns.perf.Guard(fn, ...))
end
function FB.Try(key, fn, ...) return after(FB.Note, key, ns.perf.Guard(fn, ...)) end

-- For the diagnostics.
function FB.Lines()
    local out, keys = {}, {}
    for key in pairs(FB.noted) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local e = FB.noted[key]
        out[#out + 1] = string.format("  %s: %s, %d error(s), the last: %s", key,
            FB.down[key] and "THE GAME'S OWN IS BACK until a /reload" or "goes on", e.n, e.err)
    end
    table.insert(out, 1, "fallen back to the game: " .. (#out == 0 and "nothing, and no errors" or ""))
    return out
end
