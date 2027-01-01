-------------------------------------------------------------------------------
-- Flow - Tests/LookRight.lua
-- Flow Look's key never casts on one nobody looks for (26.53.282, Nav/LookKey.lua, "Never on another one"): its lines played on the
-- field of Tests/LookKey.lua with every target you could have, out of a fight and in one, whatever the game makes of a cleared enemy.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local field = ns.tests.lookField
local COWL, PROWLER = "Marez Cowl", "Syndicate Prowler"
local NAMES = { { name = COWL, whole = true, eye = true } }
local FF = { spell = "Faerie Fire" }
local GHOSTS = { "soft", "deep", "none" }

-- Every state: whom you have, where the one looked for is. fn(w, the lines' pick and options, in words)
local function each(fn)
    for _, ghost in ipairs(GHOSTS) do
        for _, has in ipairs({ "another", "right", "corpse", "person", "nobody" }) do
            for _, there in ipairs({ "in sight", "far", "dead", "none" }) do
                for _, fight in ipairs({ false, true }) do
                    local cowl = there ~= "none" and { name = COWL, at = there == "far" and 60 or 12, dead = there == "dead" or nil } or nil
                    local other = { name = has == "person" and "Somebody" or PROWLER, at = 5, dead = has == "corpse" or nil, friendly = has == "person" or nil }
                    local w = { ghost = ghost, fight = fight, mobs = { other, cowl } }
                    if has == "right" then w.target = cowl elseif has ~= "nobody" then w.target = other end
                    fn(w, { has = has, there = there, cowl = cowl, other = other, live = has == "another", kept = has == "right" and there ~= "none" and there ~= "dead" },
                        string.format("%s targeted, she's %s, %s, ghost %s", has, there, fight and "in a fight" or "out of a fight", ghost))
                end
            end
        end
    end
end

ns:Register("test", "look right: wrong enemy, right one, a corpse, nobody, in a fight or not: cast on a right name or not at all", function(t)
    local L = ns.look
    each(function(w, s, what)
        -- What Flow writes before it knows that a clear holds, for every way the lines can be: the macro written for this moment,
        -- and for a fight the ones written before it for another (you changed your target in it).
        for _, how in ipairs({ "look", "keep", "none" }) do
            if w.fight or how == "none" or how == (s.kept and "keep" or "look") then
                for _, stop in ipairs({ "stop", "none" }) do
                    local was, soft = w.target, w.last
                    local cast, on = field.press(w, (L.KeyBody({ how = how }, NAMES, FF, { exact = true, fight = stop, wrong = not w.fight and s.live or nil })))
                    t:ok(cast == nil or on == s.cowl and not on.dead, string.format("%s, lines %s/%s: cast on %s", what, how, stop, on and on.name or "nobody"))
                    if s.live and w.fight then t:ok(w.target == was, what .. ": the enemy you fight stays your target") end
                    w.target, w.last = was, soft
                end
            end
        end
    end)
end)

ns:Register("test", "look right: and once a clear is known to hold, one press finds and tags her, in a fight too, and gives the other back", function(t)
    local L = ns.look
    each(function(w, s, what)
        if w.ghost == "deep" then return end   -- (then it's never known to hold: L.ClearSays below)
        for _, how in ipairs(w.fight and { "look", "keep", "none" } or { s.kept and "keep" or "look" }) do
            local was = w.target
            local cast, on = field.press(w, (L.KeyBody({ how = how }, NAMES, FF, { exact = true, fight = "clear" })))
            t:ok(cast == nil or on == s.cowl and not on.dead, what .. ", lines " .. how .. ": never on another")
            if s.there == "in sight" then t:ok(cast == "Faerie Fire" and w.target == s.cowl, what .. ", lines " .. how .. ": found and tagged with one press") end
            if s.live and s.there == "none" then t:ok(w.target == was, what .. ", lines " .. how .. ": the old one given back") end
            w.target, w.last = was, nil
        end
    end)
end)

ns:Register("test", "look right: the report: a Prowler targeted, Marez Cowl nowhere: what the old lines did, and what these do", function(t)
    local L = ns.look
    local prowler = { name = PROWLER, at = 20 }
    local w = { mobs = { prowler }, target = prowler }
    local cast, on = field.press(w, "/click FlowLookButton\n/cleartarget [nocombat][dead][noharm]\n/targetexact [noexists] Marez Cowl\n/cast [harm,nodead] Faerie Fire\n/targetlasttarget [noexists]")
    t:ok(cast and on == prowler and w.target == nil, "the old ones, with a cleared enemy still there for them: cast on it, and it's gone, as the record has it")
    w = { mobs = { prowler }, target = prowler }
    cast = field.press(w, (L.KeyBody({ how = "look" }, NAMES, FF, { exact = true, wrong = true })))
    t:ok(cast == nil and w.target == prowler, "these: nothing cast, and it's your target again")
    -- The mark of the key that only marks goes by the same rule.
    each(function(w2, s, what)
        if s.kept then return end
        local mark = 2
        if s.live and w2.ghost == "deep" then mark = nil end   -- (L.Apply: none until a clear is known to hold)
        field.press(w2, (L.KeyBody({ how = "look" }, NAMES, nil, { exact = true, only = { mark = mark } })))
        t:ok(not s.other.mark, what .. ": no mark on another")
    end)
end)

ns:Register("test", "look right: a word several share finds one that doesn't count: never tagged, whoever you had", function(t)
    local L = ns.look
    local names = {}
    for i, n in ipairs({ "Warrior", "Scout", "Hunter", "Berserker", "Headhunter", "Shaman", "Mystic" }) do names[i] = { name = "Bloodscalp " .. n, whole = true, eye = true } end
    for _, ghost in ipairs(GHOSTS) do
        for _, fight in ipairs({ false, true }) do
            local tiger, boar = { name = "Bloodscalp Tiger", at = 5 }, { name = "Boar", at = 4 }
            for _, had in ipairs({ boar, tiger, false }) do
                local w = { ghost = ghost, fight = fight, mobs = { tiger, boar }, target = had or nil }
                for _ = 1, 3 do
                    local body = L.KeyBody({ how = "look" }, names, FF, { exact = true, words = function() return true end, wrong = not fight and w.target ~= nil or nil })
                    t:eq(field.press(w, body), nil, ghost .. (fight and ", in a fight" or "") .. ": nothing cast")
                end
            end
        end
    end
end)

ns:Register("test", "look right: which lines a fight gets, and what a press says of the clear", function(t)
    local L = ns.look
    t:eq(L.FightHow(nil, true, false), "stop", "not known yet: what you have stays, and gets nothing")
    t:eq(L.FightHow(false, true, false), "stop", "known not to")
    t:eq(L.FightHow(true, true, false), "clear", "known to: looked for in a fight too")
    t:eq(L.FightHow(true, true, true), "stop", "one you've just tagged is kept")
    t:eq(L.FightHow(nil, false, false), "none", "no /stopmacro: nothing in a fight")
    local lines = L.KeyBody({ how = "look" }, NAMES, FF, { exact = true, wrong = true })
    local function says(o, found, has)
        local c = { another0 = true, lines = lines, before = PROWLER, moved = true }
        for k, v in pairs(o or {}) do c[k] = v end
        return L.ClearSays(c, found, has)
    end
    t:eq(says(nil, false, true), true, "let go of and given back: it holds")
    t:eq(says({ moved = false }, false, true), nil, "your target never changed: says nothing")
    t:eq(says(nil, true, true), true, "found in the same press: it holds")
    t:eq(says(nil, false, false), false, "not given back, as on 1 January: it doesn't")
    t:eq(says({ combat = true }, false, false), nil, "a fight says nothing")
    t:eq(says({ another0 = false }, false, false), nil, "nor a press with nobody")
    t:eq(says({ byWord = "Syndicate" }, false, true), nil, "nor one found by a word")
    t:eq(says({ wrongCast = true }, true, true), false, "one cast on another: the safe lines again")
    t:eq(says({ lines = "/click FlowLookButton\n/cleartarget [dead][noharm]\n" }, false, false), nil, "a macro that lets go of nobody")
end)

ns:Register("test", "look right: a cast on another is known, kept with its lines, and turns the safe lines on", function(t)
    local L = ns.look
    local function isOne(n) return n == COWL end
    local function c(o)
        local x = { cast = "Faerie Fire", castIn = 0, before = PROWLER, beforeSafe = PROWLER, another0 = true, lines = "/click X\n/cast [@target,harm,nodead] Faerie Fire" }
        for k, v in pairs(o or {}) do x[k] = v end
        return x
    end
    t:ok(L.WrongCast(c({ on = PROWLER }), nil, isOne), "the game says whom: another")
    t:ok(not L.WrongCast(c({ on = COWL }), COWL, isOne), "the right one")
    t:ok(L.WrongCast(c(), nil, isOne), "it doesn't say: your old target gone, none found, as the record had it")
    t:ok(not L.WrongCast(c(), COWL, isOne), "she's your target now")
    t:ok(not L.WrongCast(c({ on = PROWLER, castIn = 0.4 }), PROWLER, isOne), "later: another key of yours")
    t:ok(not L.WrongCast(c({ on = PROWLER, cast = "Rip" }), PROWLER, isOne), "a spell its macro doesn't have")
    t:ok(not L.WrongCast(c({ on = PROWLER, failed = true }), PROWLER, isOne), "refused: it went to nobody")
    local d, noted, asked = { clears = true }, 0, 0
    with(ns.db, "look", d, function() with(ns.problems, "Note", function() noted = noted + 1 end, function() with(L, "Ask", function() asked = asked + 1 end, function()
        local p = c({ on = PROWLER, onSafe = PROWLER, pick = "look" })
        L.ReadPress(p, nil, isOne)
        L.KeepPress(p)
        t:ok(p.wrongCast and d.clears == false and d.wrongCasts == 1 and noted == 1 and asked == 1, "counted, on the problems' list, and the lines written again")
        for _ = 1, L.KEEP_LAST + 3 do L.KeepPress(c({ on = COWL, onSafe = COWL })) end
        t:eq(#d.last, L.KEEP_LAST, "the last ones kept")
        L.KeepPress(p)
        local said = L.LastLines()
        t:ok(said[1]:find("NO; casts on one not looked for: 1", 1, true), "said: " .. said[1])
        t:ok(said[3]:find("WRONG ONE", 1, true) and said[3]:find("Syndicate Prowler -> none; cast Faerie Fire on Syndicate Prowler; picked look; /click X / /cast", 1, true), "with its lines: " .. said[3])
    end) end) end)
end)

ns:Register("test", "look right: another enemy targeted, as the macro is set: nothing cast until the clear is known to hold", function(t)
    local L = ns.look
    if InCombatLockdown() or ns.firstUp.loading or ns.firstUp.Holds() then return end
    local function nop() end
    local function withAll(list, fn, i)
        i = i or 1
        if i > #list then return fn() end
        with(list[i][1], list[i][2], list[i][3], function() withAll(list, fn, i + 1) end)
    end
    local d = { names = { COWL }, exact = true, key = "BUTTON5" }
    local body, other, marking = nil, true, nil
    local keep, fields = {}, { "onlyUse", "peopleOnly", "onlyPrev", "tail", "heldLine", "macroBody", "macroMark", "macroNames", "macroSpell", "macroDropped", "macroWords", "macroWhole", "watch", "lastPick", "watched", "keyRests", "wordsOut" }
    for i, k in ipairs(fields) do keep[i] = L[k] end
    local ok, err = pcall(withAll, { { ns.db, "look", d }, { L, "EnsureMacro", function(b) body, L.macroBody = b, b; return true end }, { L, "EnsureOnly", function(b) marking = b; return true end },
        { L, "BindKeys", nop }, { L, "Candidates", function() return {}, other end }, { L, "KeyAction", function() return "" end }, { L, "NowAction", function() return "" end }, { L, "KeyOwner", function() return nil, false end },
        { L, "Host", nop }, { L, "TagNow", function() return "Faerie Fire", "tag" end }, { L, "MayMark", function() return true end }, { L, "people", {} }, { L, "markedAt", {} }, { L, "HasStop", function() return true end },
        { L, "JustTagged", function() return false end }, { L, "HasTargetExact", function() return true end } }, function()
        L.Apply()
        t:ok(body:find("/cast [@target,combat,harm,nodead] Faerie Fire", 1, true) and not marking:find("/tm", 1, true), "another enemy: no cast and no mark out of a fight: " .. body)
        t:ok(body:find("/stopmacro [combat,harm,nodead]", 1, true), "and in one it stops there")
        d.clears = true
        L.Apply()
        t:ok(body:find("/cast [@target,harm,nodead] Faerie Fire", 1, true) and not body:find("/stopmacro", 1, true) and marking:find("/tm [@target,nocombat,harm]2", 1, true), "known to hold: one press does all")
        d.clears, other = nil, false
        L.Apply()
        t:ok(body:find("/cast [@target,harm,nodead] Faerie Fire", 1, true), "nobody, or a person, targeted: one press does all")
    end)
    for i, k in ipairs(fields) do L[k] = keep[i] end
    L.SafeApply()
    t:ok(ok, "it ran: " .. tostring(err))
end)
