-------------------------------------------------------------------------------
-- Flow - Tests/LookMany.lua
-- Flow Look and a step with many mobs (26.53.63): all of them watched, who goes into the macro first, the word they share
-- (LookWords.lua), one order for the step's words, its tooltip and the key (KillFirst.lua). The Bloody Bone Necklaces' eleven.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local function nop() end
-- Fields of a table (nil among them) as they were after fn.
local function kept(tbl, keys, fn)
    local was = {}
    for _, k in ipairs(keys) do was[k] = tbl[k]; tbl[k] = nil end
    local ok, err = pcall(fn)
    for _, k in ipairs(keys) do tbl[k] = was[k] end
    if not ok then error(err, 0) end
end
local KINDS = { "Warrior", "Scout", "Hunter", "Berserker", "Headhunter", "Axe Thrower", "Shaman", "Witch Doctor", "Beastmaster", "Scavenger", "Mystic" }
local ITEM = -596   -- (no real item: nothing of yours is asked or kept)
local function eleven()
    local out = {}
    for i, k in ipairs(KINDS) do out[i] = { id = -i, name = "Bloodscalp " .. k, rank = 0, spots = 40, rate = 50 } end
    return out
end
local function step() return { key = "596:1", kind = "collect", item = ITEM, droppers = eleven() } end
local function entries(names, eye)
    local out = {}
    for i, n in ipairs(names) do out[i] = { name = n, whole = true, eye = eye ~= false } end
    return out
end
local function namesOf(list) local out = {} for i, m in ipairs(list) do out[i] = m.name end return out end
local FF = { spell = "Faerie Fire" }
local function yes() return true end
local function body(list, o)
    o = o or {}
    return ns.look.KeyBody(o.pick or { how = "look" }, list, FF, { exact = true, words = o.words, show = o.show, far = o.far })
end
-- "Quickest first" as this says: { [name's last part] = seconds a drop }
local function ranked(secs)
    return function(goal)
        local out = {}
        for i, m in ipairs(goal.droppers) do out[i] = { name = m.name, each = secs[m.name:gsub("^Bloodscalp ", "")], chance = 0.5 } end
        table.sort(out, function(a, b) return (a.each or 1e9) < (b.each or 1e9) end)
        return out
    end
end
-- KillFirst.lua with nothing of yours: its orders, its numbers, no fight.
local function order(fn, secs, busy)
    local KF = ns.killFirst
    KF._cache[ITEM] = nil
    withAll({ { ns.db, "killFirst", {} }, { ns.killCost, "ListFor", ranked(secs or { Scavenger = 85, Mystic = 90 }) },
        { ns.killCost, "Busy", function() return busy == true end } }, function()
        local ok, err = pcall(fn)
        KF._cache[ITEM] = nil
        if not ok then error(err, 0) end
    end)
end
-- Flow Look with these saved settings and nothing of the game touched.
local function look(d, fn)
    local L, E = ns.look, ns.lookEye
    d.names = d.names or {}
    withAll({ { ns.db, "look", d }, { L, "SafeApply", nop }, { L, "Rescan", nop }, { L, "RefillNames", nop }, { L, "Host", nop }, { L, "WorldButton", nop },
        { L, "Names", function() return d.names, d.exact, false end }, { E, "All", function() return {} end }, { E, "events", {} }, { E, "saidKey", true },
        { E, "near", false }, { ns.routeTracker, "Refresh", nop }, { ns.infoBar, "Tick", nop }, { ns, "Print", nop } }, fn)
end

ns:Register("test", "look many: the report: a click on the eye watches all eleven kinds that drop the necklaces", function(t)
    local E, L = ns.lookEye, ns.look
    order(function()
        look({}, function()
            local d = ns.db.look
            local rows = E.RowSpecs(step())
            t:eq(rows and #rows[1].names, 11, "eleven names, none left out")
            t:eq(rows[1].names[1], "Bloodscalp Scavenger", "the quickest first")
            t:ok(rows[1].common, "common ones: no sound")
            t:eq(E.Click(rows), "watch", "clicked")
            t:eq(#d.names, 11, "all of them watched")
            for _, k in ipairs(KINDS) do t:ok(L.Match("Bloodscalp " .. k, d.names, d.exact), k .. ": its nameplate counts") end
            t:ok(not L.Match("Bloodscalp Tiger", d.names, d.exact), "a Bloodscalp Tiger doesn't")
            t:ok(E.IsOn(rows[1]), "its eye is lit")
            t:eq(E.Click(rows), "stop", "a click again")
            t:eq(#d.names, 0, "all off")
        end)
    end)
end)

ns:Register("test", "look many: the macro stays within what one holds, and finds all eleven by the word they share", function(t)
    local L = ns.look
    local list = entries(namesOf(eleven()))
    local plain, out = body(list)
    t:ok(#plain <= L.MACRO_MAX and #out >= 7, "whole names only: " .. #out .. " left out")
    for _, o in ipairs({ {}, { show = true }, { pick = { how = "keep", unit = "target", kind = "Bloodscalp Mystic" } }, { pick = { how = "look", try = "nameplate12", kind = "Bloodscalp Mystic" } } }) do
        o.words = yes
        local text, left, fits, _, words, whole = body(list, o)
        local how = (o.pick or {}).how or "look"
        t:ok(fits and #text <= L.MACRO_MAX, how .. ": " .. #text .. " characters")
        t:ok(#left == 0 and words[1] == "Bloodscalp" and #words == 1, how .. ": none left out, by one word")
        t:ok(#whole >= 1 and text:find("/targetexact [@target,noexists] " .. whole[1], 1, true), how .. ": the first by its whole name")
        local cast, word = text:find("/cast", 1, true), text:find("/target [@target,nocombat,dead][@target,nocombat,noexists] Bloodscalp", 1, true)
        t:ok(cast and word and word > cast, how .. ": the word after the cast, so nothing found by it is tagged by that press")
        if o.pick and o.pick.kind then t:eq(whole[1], "Bloodscalp Mystic", how .. ": the one Flow picked first") end
    end
    -- No word: in a fight's last lines, for a target that isn't one to tag, for names of your own, and where all fit.
    t:eq(#select(5, body(list, { words = yes, pick = { how = "none" } })), 0, "none of those in sight will do: no word")
    t:eq(#select(5, body(list, { words = yes, pick = { how = "look", careful = true } })), 0, "someone else's in sight: no word")
    t:eq(#select(5, body(entries(namesOf(eleven()), false), { words = yes })), 0, "names of your own: as you typed them")
    t:eq(#select(5, body(entries({ "Bloodscalp Mystic", "Bloodscalp Scout" }), { words = yes })), 0, "two that fit: no word")
end)

ns:Register("test", "look many: which word several names share", function(t)
    local L = ns.look
    local function words(...)
        local out = {}
        for i, w in ipairs(L.FirstWords(entries({ ... }))) do out[i] = w.word .. " " .. w.n end
        return table.concat(out, ", ")
    end
    t:eq(words("Bloodscalp Scout", "Panther", "Bloodscalp Mystic", "Skullsplitter Scout"), "Bloodscalp 2", "the one two share")
    t:eq(words("Venture Co. Miner", "Venture Co. Workboss"), "Venture Co. 2", "more words than one")
    t:eq(words("Raptor", "Raptor Elder"), "Raptor 2", "one is the beginning of the other")
    t:eq(words("Old Crab", "Old Bear"), "", "too short: it would find anybody")
    t:eq(words("Panther", "Tiger"), "", "none")
    t:eq(words("Aaaa X", "Bbbb X", "Bbbb Y", "Bbbb Z", "Aaaa Y"), "Bbbb 3, Aaaa 2", "the one for most first")
    t:eq(#L.FirstWords({ { name = "Guard Tom", eye = true, friend = true }, { name = "Guard Ann", eye = true, friend = true } }), 0, "people to talk to: never by a word")
end)

ns:Register("test", "look many: one that doesn't count keeps the word out: in sight, or found by it", function(t)
    local L = ns.look
    kept(L, { "macroWords", "wordsOut", "others", "wordRest", "macroDropped" }, function()
        L.others, L.wordRest, L.macroWords = {}, {}, { "Bloodscalp" }
        withAll({ { ns.db, "look", {} }, { L, "SafeApply", nop } }, function()
            t:ok(L.WordsNow("Bloodscalp"), "nobody else about: in")
            t:ok(not L.NoteOther("nameplate3", "Panther") and L.WordsNow("Bloodscalp"), "a Panther: nothing to do with it")
            t:ok(L.NoteOther("nameplate4", "Bloodscalp Tiger"), "a Bloodscalp Tiger comes in sight: the macro is asked for")
            t:ok(not L.WordsNow("Bloodscalp") and L.wordsOut, "and the word is left out")
            t:ok(L.NoteOther("nameplate4", nil) and L.WordsNow("Bloodscalp"), "gone: in again")
            -- What a press found.
            local names = namesOf(eleven())
            local c = { words = { "Bloodscalp" }, whole = { "Bloodscalp Scavenger" }, before = "Panther", bguid = "a" }
            t:eq(L.ByWord(c, "Bloodscalp Mystic", "b"), "Bloodscalp", "found by the word")
            t:eq(L.ByWord(c, "Bloodscalp Scavenger", "b"), nil, "by its whole name")
            t:eq(L.ByWord(c, "Panther", "a"), nil, "your target from before")
            t:eq(L.ByWord({ combat = true, words = c.words }, "Bloodscalp Mystic", "b"), nil, "in a fight: never")
            L.WordFound(c, "Bloodscalp", "Bloodscalp Mystic", "Creature-1", L.Match("Bloodscalp Mystic", names, true) ~= nil)
            t:ok(c.byWord and not c.wrong and L.WordsNow("Bloodscalp"), "one that counts: the word stays")
            L.WordFound(c, "Bloodscalp", "Bloodscalp Tiger", "Creature-1", false)
            t:ok(c.wrong == "Bloodscalp Tiger" and not L.WordsNow("Bloodscalp"), "a Tiger: said, and the word rests")
            t:eq(L.wordRest.Bloodscalp.secs, L.WORD_REST, "a while")
            t:ok(L.RestOver(GetTime() + L.WORD_REST + 1) and not L.RestOver(GetTime() + L.WORD_REST + 1), "then the macro is asked for once")
            L.WordFound(c, "Bloodscalp", "Bloodscalp Tiger", "Player-1", false)
            t:eq(L.wordRest.Bloodscalp.secs, 2 * L.WORD_REST, "again: longer")
            local s = ns.db.look.words.Bloodscalp
            t:ok(s.found == 1 and s.wrong == 2 and s.who["Bloodscalp Tiger"] == 1, "counted for the diagnostics; a player's name never kept")
            t:eq(select(2, L.WhyNot({ wrong = "Bloodscalp Tiger", has = true })), "not one you need", "the words under the button")
            t:runs("the diagnostics", L.WordLines)
        end)
    end)
end)

ns:Register("test", "look many: in sight first, then the nearest, then the quickest", function(t)
    local E = ns.lookEye
    local function said(...) return table.concat(namesOf(E.Order(...)), " ") end
    local list = entries({ "Warrior", "Scout", "Mystic", "Scavenger", "Princess" })
    local yards = { warrior = 30, scout = 30, mystic = 30, scavenger = 30 }
    local mine, quick = { warrior = true, scout = true, mystic = true, scavenger = true }, { scavenger = 1, mystic = 2, scout = 3, warrior = 4 }
    t:eq(said(list, yards, mine, {}, quick), "Princess Scavenger Mystic Scout Warrior", "yours, then the quickest")
    t:eq(said(list, yards, mine, {}, quick, { warrior = true }), "Princess Warrior Scavenger Mystic Scout", "one in sight goes before them")
    t:eq(said(list, yards, mine, { warrior = 20, scout = 80, mystic = 420, scavenger = 350 }, quick), "Princess Scout Warrior Scavenger Mystic", "those around you before those further off")
    t:eq(said(list, yards, mine, { scavenger = 10 }, quick), "Princess Scavenger Mystic Scout Warrior", "only one's places known")
    -- A mob's own nearest place.
    local function toWorld(zone, x, y) if zone == 9 then return 2, x, y end return 1, x * 10, y * 10 end
    local p = { cont = 1, wx = 100, wy = 100 }
    t:near(E.NearestSpawn({ [33] = { { 40, 10 }, { 13, 14 } }, [9] = { { 100, 100 } } }, toWorld, p), 50, 0.01, "the nearest, on your continent")
    t:eq(E.NearestSpawn({ [33] = { { -1, -1 } } }, toWorld, p), nil, "inside a dungeon: not known")
    t:ok(E.NearestSpawn(nil, toWorld, p) == nil and E.NearestSpawn({ [33] = { { 1, 1 } } }, toWorld, nil) == nil, "no places, or yours not known")
end)

ns:Register("test", "look many: a nameplate seen puts its name first in the macro", function(t)
    local E, L = ns.lookEye, ns.look
    local g = step()
    g.points = { { cont = 1, wx = 0, wy = 0 } }
    kept(L, { "plates" }, function()
        L.plates = {}
        order(function()
            withAll({ { E, "Track", function() return { wrote = "x", list = { { key = g.key, names = namesOf(g.droppers) } } } end }, { E, "near", false },
                { ns.nav, "Goals", function() return { g } end }, { ns.nav, "PlayerPos", function() return { cont = 1, wx = 0, wy = 0 } end },
                { ns.quests, "QuestieGet", nop }, { L, "Tapped", function(unit) return unit == "nameplate2" end } }, function()
                local first = E.NearFirst(entries(namesOf(g.droppers)))
                t:eq(first[1].name, "Bloodscalp Scavenger", "nobody in sight: the quickest")
                t:ok(first[1].eye, "one of the eyes'")
                L.plates = { nameplate1 = "Bloodscalp Shaman", nameplate2 = "Bloodscalp Hunter" }
                first = E.NearFirst(entries(namesOf(g.droppers)))
                t:eq(first[1].name, "Bloodscalp Shaman", "a Shaman's nameplate: the Shaman")
                t:eq(first[2].name, "Bloodscalp Scavenger", "someone else's Hunter isn't put forward")
                t:ok(body(first, { words = yes }):find("/targetexact [@target,noexists] Bloodscalp Shaman", 1, true), "by its whole name")
            end)
        end)
    end)
end)

ns:Register("test", "look many: one order for the step's words, its tooltip and the key, and it doesn't flicker", function(t)
    local KF, K = ns.killFirst, ns.killCost
    order(function()
        local g = step()
        local list = KF.Of(g)
        t:ok(#list == 11 and list[1].name == "Bloodscalp Scavenger" and list[2].name == "Bloodscalp Mystic", "the quickest two first")
        local text = ns.quests.DropperText("Bloody Bone Necklace", 3, 25, g.droppers, list)
        t:ok(text:find("Kill Bloodscalp Scavenger, Bloodscalp Mystic or", 1, true), "the step's words: " .. tostring(text))
        t:eq(table.concat(ns.lookEye.Spec(g, { order = KF.Of }).names, ","), table.concat(namesOf(list), ","), "the eye's names")
        -- A corpse later the Mystic is a little quicker: the same order. Much quicker: ahead.
        K.ListFor = ranked({ Scavenger = 85, Mystic = 80 })
        KF._cache[ITEM].at = GetTime() - KF.SECS - 1
        t:eq(KF.Of(g)[1].name, "Bloodscalp Scavenger", "a little quicker: nothing changes")
        K.ListFor = ranked({ Scavenger = 85, Mystic = 50 })
        t:eq(KF.Of(g)[1].name, "Bloodscalp Scavenger", "looked at once a minute")
        KF._cache[ITEM].at = GetTime() - KF.SECS - 1
        K.Busy = yes
        t:eq(KF.Of(g)[1].name, "Bloodscalp Scavenger", "never in a fight")
        K.Busy = function() return false end
        t:eq(KF.Of(g)[1].name, "Bloodscalp Mystic", "clearly quicker: first")
        KF._cache[ITEM] = nil
        K.ListFor = ranked({ Scavenger = 48, Mystic = 50 })
        t:eq(KF.Of(g)[1].name, "Bloodscalp Mystic", "kept over a reload")
    end)
    t:ok(KF.Clearly({ each = 50 }, { each = 85 }) and not KF.Clearly({ each = 80 }, { each = 85 }) and KF.Clearly({ each = 80 }, { chance = 1 }), "a fifth better, or known at all")
    t:eq(table.concat(KF.Settle({ "C", "Gone", "A" }, { { name = "A", each = 10 }, { name = "B", each = 11 }, { name = "C", each = 11 } }), ""), "CAB", "a new one goes in where it belongs, one that's gone drops out")
    t:eq(#KF.Sort({ { name = "A" }, { name = "A" }, { name = "B" } }, { "B" }), 2, "two of one name: once")
end)

ns:Register("test", "look many: an eye set before with the first four gets the rest", function(t)
    local E = ns.lookEye
    order(function()
        look({}, function()
            local d, g = ns.db.look, step()
            local four = { "Bloodscalp Warrior", "Bloodscalp Scout", "Bloodscalp Hunter", "Bloodscalp Mystic" }
            E.Write(d, { { key = "596:1", step = E.StepOf("596:1"), names = four, common = true } }, { names = { "Princess" } }, nil)
            d.exact = true
            kept(E, { "renewedFor", "renewedAs" }, function()
                local goals = { g }
                t:eq(E.Renew(goals), 1, "one step had others")
                t:eq(#d.names, 11, "all eleven now")
                t:eq(E.Join(d.track.own.names), "Princess", "your own still put aside")
                t:ok(E.EyedOf(d.eyed, "Bloodscalp Berserker"), "the new ones known as an eye's")
                t:eq(E.Renew(goals), 0, "not again")
                t:eq(E.Renew({ step() }), 0, "the same mobs: nothing changes")
            end)
            -- Some taken out by you in the Flow Look window: they stay out.
            local was = d.names
            E.TakeNames({ was[1], was[2] }, true, was)
            t:ok(d.track and d.track.list[1].cut, "your choice is remembered")
            t:eq(#select(2, E.Renewed(E.Kept(d.track.list), function() return E.For(g) end)), 0, "and left alone")
        end)
    end)
end)

ns:Register("test", "look many: the tooltip says once what the key can't find", function(t)
    local E = ns.lookEye
    local names = namesOf(eleven())
    local s = E.FindLine(names, { noRoom = { names[4], names[5], names[6], names[7] }, whole = names })
    t:ok(s:find("Watches 11; the key finds 7 of them, the others once you see their nameplate, out of a fight", 1, true), "some left out: " .. s)
    s = E.FindLine(names, { noRoom = {}, words = { "Bloodscalp" }, whole = { names[1] } })
    t:ok(s:find("Watches 11 and the key finds them all. Some by \"Bloodscalp\" alone, out of a fight: that press only targets, the next one tags.", 1, true), "by the word: " .. s)
    t:eq(E.FindLine({ names[1], names[2] }, { noRoom = { "Panther" }, words = { "Bloodscalp" }, whole = names }), nil, "all by their whole names: nothing to say")
    t:eq(E.FindLine(names, {}), nil, "no macro yet: nothing")
    s = E.FindLine({ names[1] }, { noRoom = { names[1] } })
    t:ok(s:find("The key can't find it now", 1, true), "its only mob: " .. s)
    local tip = table.concat(E.TipLines({ who = ns.look.Few(names, 12), state = "eye", common = true, find = "Watches 11." }), "\n")
    local _, times = tip:gsub("Watches", "")
    t:eq(times, 1, "once in the tooltip")
end)
