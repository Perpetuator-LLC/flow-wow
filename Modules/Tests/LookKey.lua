-------------------------------------------------------------------------------
-- Flow - Tests/LookKey.lua
-- Flow Look's key is never a dead end (26.52.99): its macro is played line by line against a small field of mobs, in
-- every state, out of a fight and in one; asking again as you run; why a press cast nothing; and what's kept of it.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end

-------------------------------------------------------------------------------
-- A field of mobs, and the game's macro lines on it (what the game documents: [a,b] all of them, [a][b] either)
-------------------------------------------------------------------------------
-- w: { fight, form, target, ghost, deaf (the game takes no nameplate in /target), mobs = { { name, plate, at (yards), dead, taken, friendly } } }; REACH: the tag spell's.
local REACH = 30
local function holds(w, cond, u)
    local no = cond:sub(1, 2) == "no"
    local c = no and cond:sub(3) or cond
    local yes
    if c:sub(1, 1) == "@" then yes = true
    elseif c == "combat" then yes = w.fight == true
    elseif c == "exists" then yes = u ~= nil
    elseif c == "dead" then yes = u ~= nil and u.dead == true
    elseif c == "harm" then yes = u ~= nil and not u.friendly
    elseif c == "help" then yes = u ~= nil and u.friendly == true
    elseif c:find("^form:") then
        yes = false
        for n in c:sub(6):gmatch("%d+") do if tonumber(n) == w.form then yes = true end end
    else error("a condition the test doesn't know: " .. cond) end
    if no then return not yes end
    return yes
end
-- The first part whose conditions hold: its words, or nil (none does), and whom it's about ([@nameplate3]; your target).
local function choose(w, text)
    for part in (text .. ";"):gmatch("%s*(.-)%s*;") do
        -- (26.53.282) An enemy let go of is still there for a condition that names nobody, and for a cast that does (ghost: nil); with
        -- "deep" even for one that says @target; with "none" it's gone. What the client does isn't proved: every one must be safe.
        local bare = w.target or (w.ghost ~= "none" and w.soft or nil)
        local rest, any, met, whom = part, false, false, bare
        while rest:sub(1, 1) == "[" do
            local group, after = rest:match("^%[(.-)%]%s*(.*)$")
            any, rest = true, after
            local all, u = true, bare
            local plate = group:match("@([^,]+)")
            if plate == "target" then u = w.target or (w.ghost == "deep" and w.soft or nil)
            elseif plate then
                u = nil
                for _, m in ipairs(w.mobs) do if m.plate == plate then u = m end end
            end
            for cond in group:gmatch("[^,]+") do all = all and holds(w, cond, u) end
            if all and not met then met, whom = true, u end
        end
        if not any or met then return rest, whom end
    end
end
local function find(w, name, exact)
    local best
    for _, m in ipairs(w.mobs) do
        local hit = (exact and m.name == name) or (not exact and (m.name:sub(1, #name) == name or (m.plate == name and not w.deaf)))
        if hit and (not best or m.at < best.at) then best = m end
    end
    return best
end
local function aim(w, m)
    if m then w.soft = nil end
    if m and m ~= w.target then w.last, w.target = w.target or w.last, m end
end
-- One press. -> what it cast ("name of the spell" or "attack"), and on whom; nil: nothing
local function press(w, body)
    local cast, on
    w.soft = nil
    for line in body:gmatch("[^\n]+") do
        local cmd, rest = line:match("^(%S+)%s*(.*)$")
        local text, whom = choose(w, rest)
        if text then
            if cmd == "/stopmacro" then break
            elseif cmd == "/cleartarget" then
                if w.target and not w.target.friendly and not w.target.dead then w.soft = w.target end
                w.last, w.target = w.target or w.last, nil
            elseif cmd == "/targetlasttarget" then w.target = w.last or w.target; w.soft = nil
            elseif cmd == "/targetexact" then aim(w, find(w, text, true))
            elseif cmd == "/target" then aim(w, find(w, text, false))
            elseif cmd == "/tm" then
                -- (The same mark again takes it off.)
                if whom then
                    local n = tonumber(text)
                    if whom.mark == n then whom.mark = nil else whom.mark = n end
                    w.marks = (w.marks or 0) + 1
                end
            elseif cmd == "/startattack" then cast, on = "attack", whom
            elseif cmd == "/cast" and not cast and whom and whom.at <= REACH then cast, on = text, whom
            end
        end
    end
    return cast, on
end
-- What Flow writes for the field as it is: the same steps as L.Apply. begins: a fight is about to start.
local function pickNow(w, plates, begins)
    local L = ns.look
    local cands, other = {}, false
    for _, m in ipairs(w.mobs) do
        local named = m.name == "Plains Creeper"
        local isTarget = m == w.target
        if named and (isTarget or m.plate) then
            cands[#cands + 1] = { unit = isTarget and "target" or m.plate, isTarget = isTarget, dead = m.dead == true, tapped = m.taken == true, inRange = m.at <= REACH,
                near = m.at <= 10 and 1 or m.at <= 28 and 2 or nil }
        elseif isTarget and not named and not m.friendly and not m.dead then other = true end
    end
    local seen = false
    for _, m in ipairs(w.mobs) do seen = seen or (m.name == "Plains Creeper" and m.plate ~= nil) end
    cands.blind = #cands == 1 and not seen or nil
    return L.PlateOff(L.PickMob(cands, begins and other), plates == true)
end
local CREEPER = { { name = "Plains Creeper", whole = true } }
local function write(w, info, plates, begins)
    return (ns.look.KeyBody(pickNow(w, plates, begins), CREEPER, info, { exact = true, fight = w.lines }))
end
local FF = { spell = "Faerie Fire" }
local function mob(at, o)
    local m = { name = "Plains Creeper", at = at }
    for k, v in pairs(o or {}) do m[k] = v end
    return m
end

-- (Tests/LookOnly.lua plays the key that only marks on the same field.)
ns.tests.lookField = { press = press, mob = mob, pickNow = pickNow }

ns:Register("test", "look key: the report: a taken mob targeted, a free one you run up to, a fight that starts anywhere on the way", function(t)
    for _, plates in ipairs({ false, true }) do
        local how = plates and "by nameplate" or "by name"
        for startsAt = 45, 0, -5 do
            local taken, free = mob(12, { taken = true, plate = "nameplate1" }), mob(45, { plate = "nameplate2" })
            local w = { mobs = { taken, free }, target = taken, lines = "clear" }   -- (26.53.282: once the clear is known to hold)
            local body, onTaken, tagged = write(w, FF, plates), 0, nil
            t:eq(press(w, body), nil, how .. ": standing by the taken one, nothing is cast")
            t:ok(w.target == taken, how .. ": and it isn't let go of")
            for at = 45, 0, -5 do
                free.at, taken.at = at, 12 + (45 - at)   -- (you run from one to the other)
                if at == startsAt then body = write(w, FF, plates, true); w.fight = true end
                if not w.fight then body = write(w, FF, plates) end   -- (L.Watch, L.Ask; never in a fight)
                for _ = 1, 2 do
                    local cast, on = press(w, body)
                    if cast and on == taken then onTaken = onTaken + 1 end
                    if cast and on == free then tagged = tagged or at end
                    if not w.fight then body = write(w, FF, plates) end
                end
            end
            t:ok(tagged ~= nil, string.format("%s, the fight starts at %d yd: the free one is tagged", how, startsAt))
            t:ok(tagged and tagged >= math.min(20, startsAt), string.format("%s, the fight starts at %d yd: by %s yd", how, startsAt, tostring(tagged)))
            if startsAt == 0 then t:eq(onTaken, 0, how .. ": out of a fight, never on the taken one") end
        end
    end
end)

ns:Register("test", "look key: a word many share finds one that doesn't count: that press tags nothing, and one that counts is tagged by the next", function(t)
    local L = ns.look
    local names = {}
    for i, n in ipairs({ "Warrior", "Scout", "Hunter", "Berserker", "Headhunter", "Shaman", "Mystic" }) do names[i] = { name = "Bloodscalp " .. n, whole = true, eye = true } end
    local function body(pick) return (L.KeyBody(pick, names, FF, { exact = true, words = function() return true end })) end
    local tiger, mystic = mob(5, { name = "Bloodscalp Tiger" }), mob(20, { name = "Bloodscalp Mystic" })
    local w = { mobs = { tiger, mystic } }
    t:eq(press(w, body({ how = "look" })), nil, "the Tiger is nearer: nothing is cast")
    t:ok(w.target == tiger, "though the word found it")
    t:eq(press(w, body({ how = "look" })), nil, "pressed again at once: still nothing")
    w = { mobs = { mystic } }
    t:eq(press(w, body({ how = "look" })), nil, "a Mystic: targeted")
    local cast, on = press(w, body({ how = "keep", unit = "target", kind = mystic.name }))
    t:ok(cast == FF.spell and on == mystic, "and tagged by the next press")
    -- In a fight the word finds nobody.
    w = { fight = true, mobs = { tiger } }
    press(w, body({ how = "look" }))
    t:eq(w.target, nil, "in a fight: not by the word")
end)

ns:Register("test", "look key: a fight starting in any state: the one looked for is found and tagged, another live enemy never", function(t)
    local L = ns.look
    local states = {
        nothing = { mobs = {} },
        taken = { mobs = { mob(10, { taken = true, plate = "nameplate1" }) } },
        far = { mobs = { mob(40, { plate = "nameplate1" }) } },
        corpse = { mobs = { mob(3, { dead = true, plate = "nameplate1" }) } },
        free = { mobs = { mob(10, { plate = "nameplate1" }) } },
    }
    for name, w in pairs(states) do
        for _, targeted in ipairs({ true, false }) do
            for _, plates in ipairs({ true, false }) do
                for _, info in ipairs({ FF, false }) do
                    w.fight, w.last, w.target = false, nil, targeted and w.mobs[1] or nil
                    local body = write(w, info or nil, plates)   -- (written before the fight, never after)
                    local what = string.format("%s%s, %s, %s", name, targeted and " targeted" or "", plates and "plates" or "names", info and "a tag spell" or "none")
                    -- A free one comes at you, and you have it targeted by hand: kept; once the clear is known to hold, tagged.
                    local came = mob(4)
                    local f = { fight = true, target = came, mobs = { came } }
                    t:ok(press(f, body) == nil and f.target == came, what .. ": the live one you have: kept, nothing cast")
                    w.lines = "clear"
                    local cast, on = press(f, write(w, info or nil, plates))
                    w.lines = nil
                    t:ok(cast == (info and "Faerie Fire" or "attack") and on == came, what .. ": the one you target is tagged, " .. tostring(cast))
                    -- You have nobody, or a corpse: it's found.
                    for _, had in ipairs({ false, mob(1, { dead = true, name = "Something Else" }) }) do
                        f = { fight = true, target = had or nil, mobs = { came } }
                        cast, on = press(f, body)
                        t:ok(cast ~= nil and on == came, what .. ": found and tagged with " .. (had and "a corpse" or "nobody") .. " targeted")
                    end
                end
            end
        end
    end
    -- Another mob's fight as it begins: the one you look for comes first, and with none about what you have gets nothing.
    local wolf, came = { name = "Highland Strider", at = 3 }, mob(20)
    local w = { mobs = { wolf }, target = wolf, lines = "clear" }
    local body = write(w, FF, false, true)
    local cast, on = press({ fight = true, target = wolf, mobs = { wolf, came } }, body)
    t:ok(cast and on == came, "fighting another mob: the one you look for is tagged")
    cast, on = press({ fight = true, target = wolf, mobs = { wolf } }, body)
    t:ok(cast == nil and on == nil, "and with none about, nothing on the one you have")
    -- Out of a fight another mob is left alone.
    w.fight, w.target, w.lines = false, wolf, nil
    t:eq(press(w, write(w, FF)), nil, "out of a fight: never cast on another mob")
    t:ok(w.target == wolf, "and it's your target again")
    t:ok(L.KeyBody({ how = "none" }, CREEPER, FF):find("startattack", 1, true) == nil, "a spell: no attack line")
end)

ns:Register("test", "look key: out of a fight: free ones are tagged, taken and dead ones never", function(t)
    local free = mob(10, { plate = "nameplate2" })
    local w = { mobs = { free } }
    local cast, on = press(w, write(w, FF))
    t:ok(cast == "Faerie Fire" and on == free, "one free: one press finds and tags it")
    -- The free one nearer than the taken one: two presses, and nothing on the taken one.
    w = { mobs = { mob(20, { taken = true, plate = "nameplate1" }), free } }
    t:eq(press(w, write(w, FF)), nil, "a taken one in sight: the first press only targets")
    t:ok(w.target == free, "the free one")
    cast, on = press(w, write(w, FF))
    t:ok(cast and on == free, "the next tags it")
    -- The taken one nearer: the name would find that one, so the free one's nameplate is asked for first.
    for _, plates in ipairs({ false, true }) do
        w = { mobs = { mob(5, { taken = true, plate = "nameplate1" }), free } }
        w.target = w.mobs[1]
        local presses = 0
        repeat presses = presses + 1; cast, on = press(w, write(w, FF, plates)) until cast or presses == 5
        t:ok(cast and on == free, "a taken one at your feet and targeted: the free one is tagged" .. (plates and ", by nameplate" or ""))
        t:eq(presses, plates and 1 or 2, "in so many presses")
    end
    -- A game that takes no nameplate there: the taken one is found, and never cast on.
    w = { deaf = true, mobs = { mob(5, { taken = true, plate = "nameplate1" }), free } }
    for _ = 1, 4 do t:eq(press(w, write(w, FF)), nil, "no nameplates in macros: no cast on the taken one") end
    w.mobs[1].at = 25
    press(w, write(w, FF))
    cast, on = press(w, write(w, FF))
    t:ok(cast and on == free, "walk up to the free one: it's tagged")
    -- Enemy nameplates off, a taken one targeted: the key isn't stuck on it.
    w = { mobs = { mob(20, { taken = true }), mob(6) } }
    w.target = w.mobs[1]
    t:eq(press(w, write(w, FF)), nil, "Flow sees no nameplates: the first press only targets")
    cast, on = press(w, write(w, FF))
    t:ok(cast and on == w.mobs[2], "the next tags the free one")
    w = { mobs = { mob(5, { taken = true }) } }
    w.target = w.mobs[1]
    t:ok(press(w, write(w, FF)) == nil and w.target == w.mobs[1], "only the taken one about: it stays your target, nothing cast")
    -- A corpse nearer than the free one: the name finds the corpse, the nameplate Flow sees gets it.
    w = { mobs = { mob(1, { dead = true, plate = "nameplate1" }), free } }
    cast, on = press(w, write(w, FF))
    t:ok(cast and on == free, "a corpse at your feet: the live one is tagged")
    -- Only a free one too far: targeted, and tagged by the press that reaches it, with nothing written in between.
    local far = mob(38, { plate = "nameplate3" })
    w = { mobs = { far } }
    t:eq(press(w, write(w, FF)), nil, "too far: no cast yet")
    t:ok(w.target == far, "but it's your target")
    local body = write(w, FF)
    far.at = 29
    t:ok(press(w, body) ~= nil, "in reach: the same macro tags it")
    -- Your own live target is never flipped to another as near as it.
    local near = mob(6, { plate = "nameplate4" })
    local yours = mob(9, { plate = "nameplate5" })
    w = { mobs = { near, yours }, target = yours }
    cast, on = press(w, write(w, FF))
    t:ok(cast and on == yours, "the one you have, not another about as near")
end)

ns:Register("test", "look key: a spell of some forms only brings another for the rest; one that can't go on the mob is passed over", function(t)
    local L = ns.look
    local forms = { { name = "Bear Form", index = 1 }, { name = "Cat Form", index = 2 }, { name = "Travel Form", index = 3 } }
    t:eq(L.FormCond("Faerie Fire (Feral)", forms), "form:1/2", "the forms' numbers as you have them")
    t:eq(L.FormCond("Moonfire", forms), nil, "a spell of every form")
    local function knows(s) return s == "Faerie Fire (Feral)" or s == "Moonfire" end
    for _, now in ipairs({ "Faerie Fire (Feral)", "Moonfire" }) do
        local info = L.TagInfo(now, knows, forms)
        local w = { fight = true, mobs = {}, target = mob(5) }
        local body = L.KeyBody({ how = "keep" }, CREEPER, info, { exact = true, fight = "none" })
        t:eq(press(w, body), nil, "no /stopmacro on the client: nothing in a fight")
        w.fight = false
        for form, want in pairs({ [0] = "Moonfire", [1] = "Faerie Fire (Feral)()", [2] = "Faerie Fire (Feral)()", [3] = "Moonfire" }) do
            w.form = form
            t:eq(press(w, body), want, "written with " .. now .. ", then form " .. form)
        end
    end
    t:eq(L.TagInfo("Shred", knows, forms).inForm, nil, "a spell you chose: that one alone")
    t:eq(L.TagInfo(nil, knows, forms), nil, "none")
    t:eq(L.TagInfo("Faerie Fire", function(s) return s == "Faerie Fire" or s == "Moonfire" end, forms).inForm, nil, "one Faerie Fire for every form: alone")
    -- Every class's list: the first that can go on this mob.
    local function yes() return true end
    local function paladin(s) return s == "Exorcism" or s == "Judgement" end
    t:eq(L.PickTag(paladin, yes, function(s) if s == "Judgement" then return false end end), "Judgement", "Exorcism can't go on a beast: Judgement, though it's out of range")
    t:eq(L.PickTag(paladin, yes, function() return nil end), "Exorcism", "the game says nothing of either: the first")
    t:eq(L.PickTag(paladin, yes, function() return false end), "Exorcism", "out of range isn't can't")
    for _, s in ipairs(L.TAG) do
        t:ok(#L.KeyBody({ how = "none", leave = true }, { { name = "Hatefury Shadowstalker", whole = true } }, { spell = s }, { exact = true, show = true }) <= L.MACRO_MAX, s .. ": fits")
    end
end)

ns:Register("test", "look key: Flow looks again as you move, writes only when the pick changes, and never during a press", function(t)
    local L = ns.look
    if InCombatLockdown() then return end
    local asked, cands = 0, { { unit = "nameplate1", isTarget = false, dead = false, tapped = true, inRange = true }, { unit = "nameplate2", isTarget = false, dead = false, tapped = false, inRange = false } }
    local was = {}
    local keys = { "watch", "macrosChanged", "macroMissed", "tagDirty", "pressing", "applyDue" }
    for _, k in ipairs(keys) do was[k] = L[k] end
    local ok, err = pcall(withAll, {
        { L, "SafeApply", function() asked = asked + 1; if L.watch then L.watch.pick = L.PickMob(cands) end return true end },
        { L, "Candidates", function() return cands, false end },
        { L, "TagNow", function() return "Faerie Fire", "tag" end },
        { L, "MarksOn", function() return false end },
        { L, "plates", { nameplate1 = "Plains Creeper", nameplate2 = "Plains Creeper" } },
    }, function()
        for _, k in ipairs(keys) do L[k] = nil end
        t:ok(not L.Watch(), "looking for nothing: nothing to do")
        L.watch = { names = { "Plains Creeper" }, exact = true, tag = "Faerie Fire", tagHow = "tag", spell = "Faerie Fire", pick = L.PickMob(cands) }
        t:eq(L.watch.pick.how, "none", "one taken, one too far: none")
        t:ok(not L.Watch() and not L.Watch() and asked == 0, "nothing changed: nothing written")
        cands[2].inRange = true
        t:ok(L.Watch() and asked == 1, "in range: asked at once, no nameplate and no target needed")
        t:eq(L.watch.pick.how, "plate", "and it's the pick")
        t:ok(not L.Watch() and asked == 1, "once")
        cands[2].tapped = true
        t:ok(L.Watch() and asked == 2 and L.watch.pick.how == "none", "someone tagged it: asked again")
        L.tagDirty = true
        t:ok(not L.Watch() and asked == 2, "the spells looked at again, the same one: nothing written")
        L.watch.tag = "Moonfire"; L.tagDirty = true
        t:ok(L.Watch() and asked == 3, "another spell: written")
        L.watch.tag = "Faerie Fire"
        L.macrosChanged = true
        t:ok(L.Watch() and asked == 4, "the macro changed somewhere else: looked at")
        L.pressing = true
        L.Ask()
        t:ok(asked == 4 and L.applyDue == true, "during a press: not written, only asked for")
        L.pressing, L.applyDue = nil, nil
    end)
    for _, k in ipairs(keys) do L[k] = was[k] end
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
    -- The look four times a second makes no new tables: the same list and pick are filled again.
    local pool, into = { spare = {} }, { skipped = {} }
    t:ok(L.Candidates({ "Nobody Of This Name" }, true, nil, pool) == pool, "the list is filled again")
    t:ok(L.PickMob(pool, false, into) == into, "and so is the pick")
end)

ns:Register("test", "look key: a press that cast nothing says why", function(t)
    local L = ns.look
    local function why(o, base)
        local f = { has = true, match = true, enemy = true, power = true, spell = "Faerie Fire", tagHow = "tag", range = true, how = "keep" }
        for k, v in pairs(base or {}) do f[k] = v end
        for k, v in pairs(o) do if v == "nil" then f[k] = nil else f[k] = v end end
        return L.WhyNot(f)
    end
    t:eq(why({ cast = "Faerie Fire" }), nil, "it cast: nothing to say")
    t:eq((why({ cast = "Faerie Fire", failed = true, err = "Target not in line of sight" })), "game", "sent and refused: the game's own words")
    t:eq(select(2, why({ err = "You are stunned" })), "You are stunned", "as it said them")
    t:eq(select(2, why({ range = false, err = "Out of range." })), "out of range", "too far")
    t:eq(select(2, why({ cooldown = 3.2 })), "not ready (4 s)", "its cooldown")
    t:eq((why({ range = false, cooldown = 3 })), "range", "both: the one you can do something about")
    t:eq((why({ power = false })), "power", "no mana")
    t:eq(select(2, why({ taken = true })), "someone else's", "someone else's")
    t:eq((why({ taken = true, fight = true, range = false })), "range", "in a fight it would have been cast: too far")
    t:eq((why({ dead = true })), "dead", "a corpse")
    t:eq(select(2, why({ tagHow = "later", inForm = true })), "no tag spell in this form", "a form that casts none of them")
    t:eq(select(2, why({ tagHow = "later" })), "Faerie Fire can't be cast now", "no form")
    t:eq((why({ spell = "nil" })), "nospell", "a class with none")
    t:eq((why({ enemy = false })), nil, "someone you came to talk to: nothing to say")
    t:eq((why({ new = true })), "again", "this press only targeted it")
    t:eq((why({ range = "nil" })), "unknown", "nothing known: said so, never guessed")
    t:eq((why({ sinceCast = 0.8 })), nil, "pressed on right after a cast: nothing to say")
    -- Nobody targeted.
    t:eq((why({ has = false, match = false, how = "look" })), "nobody", "none in reach")
    t:eq((why({ has = false, match = false, how = "none", skipped = { range = 1, tapped = 2 } })), "range", "a free one too far, two taken: the free one")
    t:eq((why({ has = false, match = false, how = "none", skipped = { tapped = 2 } })), "taken", "all taken")
    t:eq((why({ has = false, match = false, how = "none", skipped = { dead = 1 } })), "dead", "only a corpse")
    -- The names changed in a fight: the macro can't follow until it ends.
    t:eq(select(2, why({ fight = true, stale = true, has = false, match = false })), "waiting for the fight to end", "new names in a fight")
    t:eq((why({ fight = true, stale = true, range = false })), "range", "but the one you have would be tagged")
    t:eq((why({ fight = true, match = false, held = true })), "other", "another live enemy in a fight: it's left alone")
    t:eq((why({ fight = true, held = true })), "has", "one you look for, in a fight: you have it")
    t:ok(why({ fight = true, held = true, dead = true }) == "dead", "but not a corpse")
    t:eq((why({ match = false })), "nobody", "out of a fight it's no business of the key's")
end)

ns:Register("test", "look key: the presses that cast nothing are kept, the same one counted, and nobody is named", function(t)
    local L = ns.look
    local list = {}
    local function e(o)
        local m = { at = "27 Dec 16:00:00", v = "1", why = "range", words = "out of range", fight = false, form = "Cat Form", state = "free",
            range = false, pick = "keep target", macro = "/click FlowLookButton", spell = "Faerie Fire" }
        for k, v in pairs(o or {}) do m[k] = v end
        return m
    end
    L.AddMiss(list, e())
    L.AddMiss(list, e({ why = "taken", state = "taken" }))
    local again = L.AddMiss(list, e({ at = "27 Dec 16:00:09" }))
    t:ok(#list == 2 and again.n == 2 and list[2] == again, "the same thing again: one entry, counted, the newest")
    t:ok(L.MissLine(again):find("27 Dec 16:00:00 to 27 Dec 16:00:09, 2 times", 1, true) ~= nil, "from when to when: " .. L.MissLine(again))
    for i = 1, 20 do L.AddMiss(list, e({ err = "Error " .. i })) end
    t:ok(#list == L.KEEP_MISSES and list[#list].err == "Error 20", "the last few are kept")
    -- A press as it's kept: what was so, in this character's own data, and never the target's name.
    local d, kept = {}, nil
    with(ns.db, "look", d, function()
        kept = L.NoteMiss({ combat = true, pick = "none; skipped 0 dead, 1 someone else's, 1 out of range", lines = "a\nb", before = "Somebody", after = "Somebody" },
            "range", "out of range", { has = true, match = false, enemy = true, form = "Cat Form", range = false, spell = "Faerie Fire" })
        t:ok(d.misses and d.misses[1] == kept, "kept with Flow Look's own settings")
        t:eq(L.NoteMiss({}, nil, nil, {}), nil, "a press that cast: not kept")
        t:ok(L.MissLines()[2]:find("in a fight, Cat Form", 1, true) ~= nil, "in the diagnostics")
    end)
    t:eq(kept.state, "free, not one looked for", "your target in a word")
    t:eq(kept.macro, "a / b", "the macro's lines as they stood")
    for k, v in pairs(kept) do t:ok(not tostring(v):find("Somebody", 1, true), k .. ": no name") end
    t:eq(L.StateWord({ has = true, match = true, taken = true, enemy = true }), "taken", "someone else's")
    t:eq(L.StateWord({}), "none", "nobody")
end)

ns:Register("test", "look key: several kinds: the nearest free one's goes first, and the macro never loses the one in sight", function(t)
    local L = ns.look
    local axe, doc, head = "Witherbark Axe Thrower", "Witherbark Witch Doctor", "Witherbark Headhunter"
    local kinds = { { name = axe, whole = true }, { name = doc, whole = true }, { name = head, whole = true } }
    local function first(p, info) local body, out = L.KeyBody(L.PlateOff(p, false), kinds, info or FF, { exact = true, show = true }); return body:match("/targetexact[^\n]- (Wither[^\n]+)"), body, out end
    local p = L.PickMob({ { unit = "nameplate1", name = axe, near = 2, inRange = true }, { unit = "nameplate2", name = head, near = 1, inRange = true },
        { unit = "nameplate3", name = doc, inRange = true } })
    t:ok(p.kind == head and p.unit == "nameplate2", "within 10 yards beats within 28, whatever its nameplate's number")
    t:eq((first(p)), head, "and it's the first the macro looks for")
    p = L.PickMob({ { unit = "nameplate1", name = axe, near = 1, tapped = true }, { unit = "nameplate3", name = doc, inRange = true } })
    t:eq((first(p)), doc, "someone else's never counts, however near")
    t:eq((first(L.PickMob({ { unit = "nameplate3", name = doc, inRange = false } }))), doc, "only one too far: that kind first all the same")
    t:eq((first(L.PickMob({}))), axe, "none in sight: the order they were turned on")
    -- As near as each other: the one picked before stays, or the macro would be written again and again.
    local two = { { unit = "nameplate1", name = axe, inRange = true }, { unit = "nameplate2", name = doc, inRange = true } }
    t:eq(L.PickMob(two).kind, axe, "the first nameplate")
    t:eq(L.PickMob(two, nil, nil, "nameplate2").kind, doc, "unless the other was picked before")
    t:ok(not L.SamePick({ how = "look", kind = axe }, { how = "look", kind = doc }), "another kind: other lines")
    -- Too many for one macro: those left out are named, and one of them goes in when it's in sight.
    local cat = { spell = "Faerie Fire", inForm = "Faerie Fire (Feral)", cond = "form:1/3" }
    local _, body, out = first(L.PickMob({}), cat)
    t:ok(#body <= L.MACRO_MAX and #out > 0, "left out: " .. table.concat(out, ", "))
    local gone = out[#out]
    t:eq(table.concat(L.NoRoom({ gone }, out)), gone, "its eye says so")
    t:eq(#L.NoRoom({ axe }, out), 0, "the first one's doesn't")
    local got
    got, body = first(L.PickMob({ { unit = "nameplate3", name = gone, inRange = true } }), cat)
    t:ok(got == gone and #body <= L.MACRO_MAX, "in sight: it goes in, first")
    -- One press: the mob found is the near free one, of any kind.
    local w = { mobs = { { name = axe, at = 28, plate = "nameplate1" }, { name = head, at = 8, plate = "nameplate2" } } }
    local _, on = press(w, select(2, first(L.PickMob({ { unit = "nameplate1", name = axe, near = 2, inRange = true }, { unit = "nameplate2", name = head, near = 1, inRange = true } }))))
    t:ok(on == w.mobs[2], "the nearest is tagged")
    t:eq(L.Who({ axe, doc, head }), axe .. " +2", "several in few words")
end)

ns:Register("test", "look key: a free one closer than your target takes the press (the far Headhunter report)", function(t)
    local L = ns.look
    for _, plates in ipairs({ false, true }) do
        for _, deaf in ipairs({ false, true }) do
            local how = (plates and "by nameplate" or "by name") .. (deaf and ", nameplates not taken" or "")
            -- A far one targeted; you run round, and pass another.
            local far, near = mob(45, { plate = "nameplate1" }), mob(40, { plate = "nameplate2" })
            local w = { mobs = { far, near }, target = far, deaf = deaf }
            t:eq(press(w, write(w, FF, plates)), nil, how .. ": both too far: nothing cast")
            t:ok(w.target == far, how .. ": and yours stays")
            near.at = 6
            local cast, on = press(w, write(w, FF, plates))
            t:ok(cast and on == near and w.target == near, how .. ": passing the other: it's targeted and tagged in one press")
            cast, on = press(w, write(w, FF, plates))
            t:ok(cast and on == near, how .. ": and it stays the one")
            -- Taken or dead ones never count, however near.
            w = { mobs = { mob(25, { plate = "nameplate1" }), mob(3, { taken = true, plate = "nameplate2" }), mob(2, { dead = true, plate = "nameplate3" }) }, deaf = deaf }
            w.target = w.mobs[1]
            cast, on = press(w, write(w, FF, plates))
            t:ok(cast and on == w.mobs[1], how .. ": a taken one and a corpse nearer: yours")
        end
    end
    -- In a fight the one you have just tagged is never let go of.
    local far, near = mob(25, { plate = "nameplate1" }), mob(5, { plate = "nameplate2" })
    local w = { mobs = { far, near }, target = far, lines = L.FightHow(true, true, true) }
    local body = write(w, FF, false, true)
    w.fight = true
    local cast = press(w, body)
    t:ok(w.target == far and cast == nil, "a fight began: the one you have")
    -- What counts as closer.
    local function pick(a, b, stay)
        a.unit, a.isTarget, b.unit = "target", true, "nameplate7"
        return L.PickMob({ a, b, stay = stay })
    end
    local p = pick({ inRange = false }, { inRange = true })
    t:ok(p.closer and p.unit == "nameplate7", "in the spell's range against out of it")
    t:ok(pick({ inRange = true }, { inRange = true, near = 2 }).closer, "within 28 yards against further")
    t:ok(pick({ inRange = true, near = 2 }, { inRange = true, near = 1 }).closer, "within 10 against within 28")
    t:eq(pick({ inRange = true, near = 2 }, { inRange = true, near = 2 }).how, "keep", "the same: yours")
    t:eq(pick({ inRange = true }, {}).how, "keep", "the game doesn't say: yours")
    t:eq(pick({ inRange = false }, {}).how, "keep", "nor then")
    t:eq(pick({ inRange = false }, { inRange = true }, true).how, "keep", "the last switch ended on another: yours, for a moment")
    t:ok(L.PickLine(p):find("closer than your target", 1, true) ~= nil and L.PickWords(L.PlateOff(p, false), "Witherbark Headhunter"):find("^Closer: ") ~= nil, "said")
    t:ok(not L.SamePick({ how = "look", kind = "A" }, { how = "look", kind = "A", closer = true }), "other lines")
    local was = L.stayUntil
    L.SwitchDone(false, 100)
    t:eq(L.stayUntil, 100 + L.STAY_SECS, "not the closer one: yours is kept a while")
    L.SwitchDone(true, 101)
    t:eq(L.stayUntil, nil, "there: nothing to wait for")
    L.stayUntil = was
end)

ns:Register("test", "look key: someone to talk to is targeted and marked, nothing cast (Land Ho!)", function(t)
    local L = ns.look
    local lolo, spider = "Lolo the Lookout", "Plains Creeper"
    -- One press with this looked for and that seen. seen: the candidates; list: the names.
    local function go(w, seen, list, plates)
        local pick = L.PlateOff(L.PickMob(seen), plates)
        local body = L.KeyBody(pick, list, FF, { exact = true, show = true })
        local cast, on = press(w, body)
        return cast, on, pick, body
    end
    local person = { name = lolo, whole = true, friend = true }
    for _, plates in ipairs({ false, true }) do
        local w = { mobs = { { name = lolo, at = 20, friendly = true, plate = "nameplate2" } } }
        -- No nameplate seen: by name.
        local cast, _, _, body = go(w, {}, { person }, plates)
        t:ok(w.target == w.mobs[1] and w.mobs[1].mark == L.STAR and cast == nil, "targeted, a star, nothing cast")
        t:ok(not body:find("/cast", 1, true) and not body:find("/startattack", 1, true), "no spell in the macro")
        -- Again: kept, and not marked twice (a second time could take it off).
        local seen = { { unit = "target", name = lolo, isTarget = true, friend = true, marked = true } }
        local _, _, pick = go(w, seen, { person }, plates)
        t:ok(pick.how == "keep" and w.target == w.mobs[1] and w.marks == 1, "pressed again: still them, still marked")
        -- Targeted by hand, no mark yet.
        w.mobs[1].mark = nil
        go(w, { { unit = "target", name = lolo, isTarget = true, friend = true } }, { person }, plates)
        t:eq(w.mobs[1].mark, L.STAR, "your target already: marked")
        -- With an eye on a mob too: once they're marked the mob's next, and it's never marked.
        local both = { person, { name = spider, whole = true } }
        w.mobs[2] = { name = spider, at = 25, plate = "nameplate5" }
        seen[2] = { unit = "nameplate5", name = spider, inRange = true, near = 2 }
        local cast2, on = go(w, seen, both, plates)
        t:ok(cast2 == "Faerie Fire" and on == w.mobs[2] and not w.mobs[2].mark, "then the mob: tagged, no star")
        local p = L.PickMob({ { unit = "target", name = spider, isTarget = true, inRange = true }, { unit = "nameplate2", name = lolo, friend = true, marked = true, near = 1 } })
        t:eq(p.how, "keep", "and it doesn't go back to the one that's marked")
    end
    -- A stranger you have targeted is never marked while none can be had.
    local w = { mobs = { { name = "Someone Else", at = 3, friendly = true } } }
    w.target = w.mobs[1]
    local body = L.KeyBody(L.PickMob({ { unit = "nameplate1", name = spider, tapped = true } }), { person, { name = spider, whole = true } }, FF, { exact = true })
    press(w, body)
    t:ok(w.mobs[1].mark == nil, "nobody else gets a star")
    -- Who the eyes say is a person.
    local E = ns.lookEye
    with(ns.db, "look", { names = { lolo, spider }, track = { wrote = lolo .. ", " .. spider, list = { { key = "pickup:663", names = { lolo }, friendly = true }, { key = "9:1", names = { spider } } } } }, function()
        t:ok(E.IsFriend(lolo) and not E.IsFriend(spider) and not E.IsFriend(nil), "the giver, not the spider")
    end)
end)

ns:Register("test", "look key: one that's too far away gets a mark, and the mark costs the macro nothing", function(t)
    local L = ns.look
    local function body(w, far, names, plates)
        return L.KeyBody(pickNow(w, plates), names or CREEPER, FF, { exact = true, show = true, far = far })
    end
    -- Your target, too far (found by name, or picked by you): kept, marked, nothing cast; never in a fight.
    local far = mob(60)
    local w = { mobs = { far }, target = far }
    local mine = { unit = "target", target = true, mark = 2 }
    t:ok(not (body(w)):find("/tm", 1, true), "nothing to mark: no such line")
    local text, _, _, marks = body(w, mine)
    t:eq(press(w, text), nil, "too far: nothing cast")
    t:ok(marks and w.target == far and far.mark == 2, "kept, and the orange circle over it")
    far.mark, w.fight = nil, true
    press(w, text)
    t:eq(far.mark, nil, "the same lines in a fight: no mark")
    -- The only one in sight, not targeted: the press that finds it marks it.
    local other = mob(55, { plate = "nameplate3" })
    w = { mobs = { other } }
    press(w, (body(w, { unit = "nameplate3", mark = 7 })))
    t:ok(w.target == other and other.mark == 7, "in sight: targeted and marked with one press")
    -- Many names: as many of them, and the spell, with the mark as without it.
    local names = {}
    for i, n in ipairs({ "Plains Creeper", "Stranglethorn Raptor", "Bloodscalp Warrior", "Bloodscalp Scout", "Bloodscalp Hunter", "Lashtail Raptor" }) do names[i] = { name = n, whole = true } end
    w = { mobs = { far }, target = far }
    local plain, out = body(w, nil, names)
    local with2, out2, fits, marks2 = body(w, mine, names)
    t:ok(#out > 0 and fits and #with2 <= L.MACRO_MAX, "too many for one macro")
    t:eq(table.concat(out2, ","), table.concat(out, ","), "the mark pushes no name out")
    t:ok(with2:find("Faerie Fire", 1, true) and marks2, "nor the spell, and has its room: " .. with2)
    far.mark, far.at = nil, 20
    t:eq(press(w, with2), "Faerie Fire", "and the lines still do what they did")
    for _, cmd in ipairs({ "/click", "#showtooltip", "/targetlasttarget" }) do
        t:eq(with2:find(cmd, 1, true) ~= nil, plain:find(cmd, 1, true) ~= nil, "nor " .. cmd)
    end
    -- No room at all: the mark is what's left out.
    local long = { { name = "Plains Creeper", whole = true }, { name = string.rep("Longname ", 14) .. "End", whole = true } }
    local a, _, _, none = body(w, mine, long)
    local before = body(w, nil, long)
    if #before > L.MACRO_MAX - 20 then t:ok(not none and a == before, "no room: written as without it") end
    local lots = {}
    for i = 1, 60 do lots[i] = { name = "Some Mob " .. i, whole = true } end
    local b3, out3 = L.KeyBody({ how = "look" }, lots, FF, { exact = true })
    t:ok(#b3 <= L.MACRO_MAX and #out3 > 50 and out3[#out3] == "Some Mob 60", "a whole area's names: those left out in their order")
end)

ns:Register("test", "look key: the button with Out in the world does Flow Look too", function(t)
    local L, SP, J = ns.look, ns.stepPress, ns.buttons
    -- When.
    local function now(o) local f = { looking = true, macro = true, pick = { how = "look" } }; for k, v in pairs(o or {}) do f[k] = v end return L.WorldNow(f) end
    t:eq(now(), "look", "nobody in sight yet")
    t:eq(now({ looking = false }), nil, "nothing to look for: the button's own again")
    t:eq(now({ rests = true }), nil, "left to you in a dungeon")
    t:eq(now({ macro = false }), nil, "no macro: nothing to run")
    t:eq(now({ pick = { how = "look", try = "nameplate3" } }), "seen", "one in sight")
    t:eq(now({ pick = { how = "keep" } }), "have", "your target")
    t:eq(now({ pick = { how = "none" } }), "look", "only someone else's")
    t:eq(now({ pick = { how = "keep", friend = true, marked = true } }), nil, "found and marked: done")
    local function order(k) return ns:Get("action", k).order end
    t:ok(order("look:seen") > order("fish:reel") and order("look:seen") > order("loot:corpse") and order("look:seen") < order("bag:use"), "in sight: after your line and your loot, before a clam")
    t:ok(order("look:have") > order("quest:item") and order("look:look") > order("gather:interact") and order("look:look") > order("fish:restore"), "a quest's item, a herb, your weapon first")
    -- How: the key runs the macro.
    local s = { type = "look", label = "Target X" }
    t:eq(SP.Command(s), "MACRO " .. L.MACRO, "its key runs Flow Look's macro")
    t:ok(SP.Id(s) ~= nil and SP.KeyOnly(s), "a deed of a key, never of Shift or a click")
    t:eq(SP.OwnerOf({ 4 }, s, function() return true end, nil), 4, "the world button's")
    -- Which button, and the small one.
    local owner, host, own = 4, nil, nil
    withAll({ { SP, "Owner", function() return owner end }, { L, "Host", function() return host end }, { J, "KeyOf", function(b, n) return b == 4 and n == 1 and "F" or nil end },
        { L, "KeyNow", function() return own end }, { ns.db, "look", { names = { "A" } } } }, function()
        t:eq(L.WorldButton(), 4, "button 4")
        t:eq(L.AnyKey(), "F", "its key is the one shown")
        t:ok(ns.lookEye.HasKey(), "so no key has to be set up")
        own = "BUTTON5"
        t:eq(L.AnyKey(), "BUTTON5", "a key of its own comes first")
        owner = 1
        t:eq(L.WorldButton(), nil, "never button 1")
        owner, host = 4, 3
        t:eq(L.WorldButton(), nil, "another button has its job")
        host = nil
        ns.db.look.notWorld = true
        t:eq(L.WorldButton(), nil, "switched off")
        t:ok(L.WorldWords() == "off", "said")
    end)
end)

ns:Register("test", "look key: out of range is an answer (every far press was kept as \"range not known\")", function(t)
    local L = ns.look
    t:eq(L.RangeSays(false), false, "false: out of range")
    t:eq(L.RangeSays(0), false, "0 too")
    t:eq(L.RangeSays(true), true, "true")
    t:eq(L.RangeSays(1), true, "1")
    t:eq(L.RangeSays(nil), nil, "nothing: not known")
end)

ns:Register("test", "look key: its key is lent while it looks for something, and yours again after (the mouse button 5 report)", function(t)
    local L = ns.look
    local shown, bound, clears = nil, {}, 0
    local b = { keyText = { SetText = function(_, s) shown = s end }, GetName = function() return "FlowLookButton" end }
    local game = { clear = function() bound, clears = {}, clears + 1 end, macro = function(_, key) bound[#bound + 1] = key end, click = function(_, key) bound[#bound + 1] = key end }
    local function grey(key) return "|cff808080" .. L.KeyText(key) .. "|r" end
    local owner
    local d = { names = { "Plains Creeper" }, key = "BUTTON5", macro = true, lent = true }
    withAll({ { ns.db, "look", d }, { L, "KeyAction", function() return "ACTIONBUTTON3" end }, { L, "KeyOwner", function() return owner, false end }, { L, "keyRests", nil } }, function()
        t:ok(L.BindKeys(b, nil, true, true, game), "a mob to look for")
        t:ok(bound[1] == "BUTTON5" and shown == L.KeyText("BUTTON5"), "the key is Flow Look's, though the action bar has it, set up in the window or not")
        t:ok(not L.BindKeys(b, nil, true, true, game), "nothing changed: nothing bound again")
        t:ok(L.BindKeys(b, nil, false, true, game), "nothing to look for")
        t:ok(#bound == 0 and shown == grey("BUTTON5"), "it's the action bar's again, its text grey")
        L.BindKeys(b, nil, true, true, game)
        t:eq(bound[1], "BUTTON5", "looking again: taken again")
        -- Another key shows at once (the F12 report).
        d.key = "F9"
        t:ok(L.BindKeys(b, nil, true, true, game) and bound[1] == "F9" and #bound == 1 and shown == L.KeyText("F9"), "another key: both change")
        -- In a dungeon, with what was set outside.
        L.keyRests = true
        t:ok(L.BindKeys(b, nil, true, true, game) and #bound == 0 and shown == grey("F9"), "yours in here")
        L.keyRests = nil
        L.BindKeys(b, nil, true, true, game)
        t:eq(bound[1], "F9", "one in sight: Flow Look's")
        owner = "button 2"
        L.BindKeys(b, nil, true, true, game)
        t:eq(#bound, 0, "a key of another Flow button stays that button's")
        owner = nil
        L.BindKeys(b, nil, false, true, game)
        d.key = "F8"
        L.BindKeys(b, nil, false, true, game)
        t:eq(shown, grey("F8"), "nothing to look for: still the new key")
        t:ok(L.MenuItems(d) ~= nil and L.BarState().key == "F8", "Flow Top Bar's too")
    end)
    t:eq(L.KeyShown({ key = "F12" }, "SHIFT-F"), "F12", "the one you chose")
    t:eq(L.KeyShown({}, "SHIFT-F"), "SHIFT-F", "none chosen: one you put on the macro in the game's own Key Bindings")
end)

ns:Register("test", "look key: in a dungeon the key is yours, unless you set it in there or one is in sight", function(t)
    local L = ns.look
    t:ok(not L.Rests("", "", false), "outside: Flow Look's")
    t:ok(L.Rests("", "189", false), "set outside, now in a dungeon: yours")
    t:ok(not L.Rests("", "189", true), "one in sight: Flow Look's")
    t:ok(not L.Rests("189", "189", false), "set in there: Flow Look's")
    t:ok(L.Rests("189", "30", false), "set in another one: yours")
    t:ok(not L.Rests("189", "", false), "back outside: Flow Look's")
    t:ok(L.InSight({ { dead = true }, { tapped = true } }) and not L.InSight({ { dead = true } }) and not L.InSight(nil), "a corpse isn't one in sight")
    t:eq(L.BegunAt(nil, nil, { "A" }, false, "189"), "189", "set in there")
    t:eq(L.BegunAt("A,B", "", { "B" }, false, "189"), "", "one done with in there: still set outside")
    t:eq(L.BegunAt("A", "", { "A", "B" }, false, "189"), "189", "one added in there: set there")
    t:eq(L.BegunAt("A", "", { "A" }, false, "189"), "", "the same: as it was")
    t:eq(L.BegunAt(nil, nil, { "A" }, true, "189"), "", "your step's own mob: never set in there, so the key is yours until one shows")
    t:eq(L.BegunAt("A:step", "", { "A" }, false, "189"), "189", "the step's mob, then chosen by you in there")
    t:eq(type(L.Place()), "string", "the place is read")
    t:ok(L.KeyHow(true, nil):find("Flow Look", 1, true) and L.KeyHow(false):find("yours", 1, true) and L.KeyHow(true, true):find("yours", 1, true), "whose it is, in words")
end)

ns:Register("test", "look key: one an older version put in the game's key bindings is looked at once", function(t)
    local L = ns.look
    if InCombatLockdown() then return end
    local said = 0
    -- (A key the game has on something else: nothing of the game's is touched, so this runs in the game too.)
    local d = { key = "BUTTON5", macro = true, boundKey = "BUTTON5" }
    withAll({ { ns.db, "look", d }, { L, "KeyAction", function() return "ACTIONBUTTON3" end }, { ns, "Print", function() said = said + 1 end } }, function()
        t:eq(L.GiveBack(), nil, "you put something else on it since: left alone")
        t:ok(d.lent == true and d.boundKey == nil and said == 0, "done with, and nothing said")
        d.boundKey = "BUTTON5"
        t:eq(L.GiveBack(), nil, "only once")
        t:eq(d.boundKey, "BUTTON5", "not looked at again")
    end)
end)

ns:Register("test", "look key: /flow look key sets the new key up, after a fight", function(t)
    local L, AC = ns.look, ns.afterCombat
    if InCombatLockdown() or AC.Waiting(L.KEY_JOB) then return end
    local set, d = {}, { names = { "Plains Creeper" }, exact = true, key = "F12", macro = true }
    withAll({ { ns.db, "look", d }, { L, "SafeApply", function() set[#set + 1] = d.key; return true end }, { L, "KeyAction", function() return "" end },
        { L, "KeyOwner", function() return nil, false end }, { L, "WriteMacro", function() return true end }, { ns, "Print", function() end },
        { L, "GiveBack", function() end } }, function()
        L.SetKey("F9", false)
        t:ok(d.key == "F9" and set[1] == "F9", "at once")
        L.SetKey("F8", true)
        t:ok(d.key == "F8" and #set == 1 and AC.Waiting(L.KEY_JOB), "in a fight: as it ends")
        AC.RunOne(L.KEY_JOB)
        t:eq(set[2], "F8", "then")
    end)
end)
