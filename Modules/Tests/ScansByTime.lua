-- Self-tests for 26.53.145: what looks through a long list goes by time and not by a number of things a frame, out of a
-- fight, and has the same answer at the end. "after ClassQuests.lua:98: one run took 50 ms or more" was 250 quests in one frame.
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...
local with = ns.tests.With

-- Runs start() with ns.perf.Spread stood in by one whose every rest ends the frame. -> how many frames, the rows' names
local function slowly(start)
    local jobs, frames, names = {}, 0, {}
    with(ns.perf, "Spread", function(name, fn, done)
        names[#names + 1] = name
        local h = { Stop = function() end }
        jobs[#jobs + 1] = { co = coroutine.create(function() return fn(coroutine.yield) end), done = done }
        return h
    end, function()
        start()
        while jobs[1] and frames < 5000 do
            local j = jobs[1]
            local ok, a = coroutine.resume(j.co)
            frames = frames + 1
            if coroutine.status(j.co) == "dead" then
                table.remove(jobs, 1)
                j.done(ok, a)
            end
        end
    end)
    return frames, names
end
local function nothing() end

ns:Register("test", "scans by time: your class's quests, one quest at a time if need be, the same list", function(t)
    local CQ, Q = ns.classQuests, ns.quests
    local ids = {}
    for i = 1, 300 do ids[i] = 990000 + i end
    local src = { allIds = function() return ids end, get = function(id)
        local n = id - 990000
        if n == 7 then error("a quest that can't be read") end
        return { id = id, name = "Q" .. n, level = n, minLevel = n - 1, starter = n == 100 and { name = "Someone" } or nil,
                 raw = { requiredClasses = n % 100 == 0 and 1024 or 0, preQuestSingle = n == 200 and { 5, 6 } or nil } }
    end }
    with(Q, "Source", function() return src end, function() with(Q, "ForMe", function(raw) return raw.requiredClasses == 1024 end, function()
        with(CQ, "list", {}, function() with(CQ, "scanning", false, function() with(CQ, "scanned", false, function() with(CQ, "job", nil, function()
            with(CQ, "Wire", nothing, function()
                local frames = slowly(function() CQ.Scan(); CQ.Scan() end)
                t:ok(frames >= 300 and frames < 310, "a rest after each, looked through once: " .. frames)
                t:ok(CQ.scanned and not CQ.scanning, "through")
                t:eq(#CQ.list, 3, "the class's three")
                t:eq(CQ.list[1] and CQ.list[1].starter, "Someone", "who starts it")
                t:eq(table.concat(CQ.list[2] and CQ.list[2].pre or {}, ","), "5,6", "what comes before it")
            end)
        end) end) end) end)
    end) end)
end)

ns:Register("test", "scans by time: who sells and teaches is kept the same, with a rest after each of them", function(t)
    local S = ns.services
    local people = {
        [1] = { name = "Smith", npcFlags = 4 + 16384, spawns = {}, friendlyToFaction = "H" },
        [2] = { name = "Nobody", npcFlags = 0, spawns = {} },
        [3] = { name = "Gone", npcFlags = 4 },
        [4] = { name = "Cook", npcFlags = 16, subName = "Cooking Trainer", spawns = {} },
    }
    local o = { get = function(id) return people[id] end, flags = { vendor = 4, repair = 16384 }, found = { vendor = {}, repair = {} }, trainers = {} }
    o.band = function(a, b) return math.floor(a / b) % 2 * b end   -- (b: one flag)
    local rests, offered, kept = 0, 0, nil
    o.remember, o.offer = function(npc) kept = npc.name end, function() offered = offered + 1 end
    S.ReadNPCs({ [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }, o, function() rests = rests + 1 end)
    t:eq(rests, 5, "a rest after each, one that can't be read too")
    t:ok(#o.found.vendor == 1 and #o.found.repair == 1 and o.found.repair[1].name == "Smith", "the smith sells and repairs; one with no place doesn't count")
    local key = S.TrainerKey("Cooking Trainer")
    t:ok(key and o.trainers[key] and o.trainers[key][1] == "Cook" and kept == "Cook", "a trainer by title")
    t:eq(offered, 3, "those with a place are offered on")
end)

-- (26.53.159) The flags and the lists of the real thing together: the test above has its own of both, so the trainers' flag, which
-- has no list, went unseen for a hundred versions while the first trainer in the data ended the pass.
local function bits(a, b) return math.floor(a / b) % 2 * b end   -- (b: one flag)
ns:Register("test", "scans by time: a trainer, or one that can't be read, never ends the pass over who sells and teaches", function(t)
    local S = ns.services
    local flags, found = S.FlagsFrom(nil), S.NewFound()
    for _, kind in ipairs(S.KINDS) do t:ok(kind == "mail" or (flags[kind] and found[kind]), kind .. " has a flag and a list") end
    for kind in pairs(found) do t:ok(flags[kind], kind .. "'s list has a flag to fill it") end
    -- One of every flag there is, each after a trainer; number 3 can't be read and 5 has nonsense for a place.
    local people, n = { [3] = true, [5] = { name = "Odd", npcFlags = flags.vendor, spawns = 7 } }, 10
    for kind, flag in pairs(flags) do
        people[n] = { name = "Teacher", npcFlags = flags.trainer, subName = "Cooking Trainer", spawns = {} }
        people[n + 1] = { name = kind, npcFlags = flag + flags.trainer, spawns = {} }
        n = n + 2
    end
    local said, rests, offered = {}, 0, 0
    local o = { flags = flags, found = found, trainers = {}, band = bits, said = said, remember = nothing,
        get = function(id) if id == 3 then error("made up: can't be read") end return people[id] end,
        offer = function() offered = offered + 1 end }
    t:runs("the pass goes to its end", S.ReadNPCs, people, o, function() rests = rests + 1 end)
    local all = n - 10 + 2
    t:ok(said.whole and said.read == all and rests == all, "everyone was read: " .. tostring(said.read) .. " of " .. all)
    for kind, list in pairs(found) do t:ok(#list == 1 and list[1].name == kind, "the one " .. kind .. " is kept") end
    t:ok(said.odd == 1 and said.id == 3 and tostring(said.err):find("made up", 1, true), "the odd one is counted, and what was wrong with it")
    t:eq(offered, all - 2, "everyone with a place is offered on")
    local lines = table.concat(S.Lines(said, { spent = 12, slices = 3, longest = 4.5 }, found, o.trainers), "\n")
    t:ok(lines:find("read to the end: " .. all .. " people read, 12 ms over 3 frames", 1, true), "the diagnostics say how far it came: " .. lines)
    t:ok(lines:find("vendor 1", 1, true) and lines:find(string.format("trainers by title %d, of 1 kinds", (n - 10) / 2), 1, true) and lines:find("couldn't be read: 1", 1, true),
        "how many of each, and how many were odd")
    lines = table.concat(S.Lines({ read = 85, stopped = "Services.lua:67: made up" }, {}, found, {}), "\n")
    t:ok(lines:find("ended by an error: 85", 1, true) and lines:find("the error: Services.lua:67", 1, true), "or that an error ended it, and which")
end)

ns:Register("test", "problems: what ends a background job is on the list, once, in a file of Flow's or not", function(t)
    local P = ns.problems
    with(ns.db.diag, "problems", {}, function()
        local err = "Interface/AddOns/Flow/Modules/Nav/Services.lua:67: attempt to get length of local 'list' (a nil value)"
        P.Job("test: a job", err)
        P.Job("test: a job", err)
        P.Job("test: another", "Interface/AddOns/Other/Thing.lua:5: attempt to call a nil value")
        local l = ns.db.diag.problems
        t:eq(#l, 2, "two problems")
        t:ok(l[1] and l[1].kind == "lua error" and l[1].where == "Modules/Nav/Services.lua:67" and l[1].count == 2, "Flow's own by its file and line, counted")
        t:ok(l[2] and l[2].kind == "background" and l[2].where == "test: another" and l[2].text:find("attempt to call", 1, true), "another's under the job's name")
    end)
end)

ns:Register("test", "scans by time: the dungeons' quests are filed the same, and a thing many mobs drop doesn't hold a frame", function(t)
    local D = ns.dungeons
    local quests = {
        [1] = { zoneOrSort = 50, questLevel = 20 },                            -- filed under the dungeon's own area
        [2] = { zoneOrSort = 9, objectives = { nil, nil, { { 77 } } }, questLevel = 30 },   -- its thing drops only in there
        [3] = { zoneOrSort = 9, objectives = { { { 900 } } }, questLevel = 25 },            -- a mob outside
        [4] = { zoneOrSort = 9, objectives = {}, objectivesText = { "Go to the Made-up Depths." }, questLevel = 22 },
    }
    local drops = {}
    for i = 1, 200 do drops[i] = i end
    local qdb = {
        QueryQuestSingle = function(id, f) return quests[id][f] end,
        QueryNPCSingle = function(id) return id == 900 and { [1] = {} } or { [51] = {} } end,
        QueryObjectSingle = function() return nil end,
        QueryItemSingle = function(id, f) return id == 77 and f == "npcDrops" and drops or nil end,
        IsDungeonQuest = function(id) return id == 4 end,
    }
    local into = { [50] = { key = 50, name = "Made-up Depths", ids = {} } }
    local filed, rests = {}, 0
    D.FileQuests({ 1, 2, 3, 4 }, { dungeons = into, top = { [50] = 50, [51] = 50 }, qdb = qdb,
        file = function(id, key, zone) filed[#filed + 1] = id .. ":" .. key .. ":" .. tostring(zone) end }, function() rests = rests + 1 end)
    t:eq(table.concat(filed, " "), "1:50:50 2:50:nil 4:50:nil", "three of the four, and where each is filed")
    t:eq(table.concat(into[50].ids, ","), "1,2,4", "in the dungeon's list")
    t:ok(into[50].minQ == 20 and into[50].maxQ == 30, "its levels")
    t:ok(rests >= 204, "a rest at each mob and after each quest: " .. rests)
end)

ns:Register("test", "scans by time: what's left in the zones you ticked is counted a quest at a time, the same", function(t)
    local L, Q, W = ns.zonesLeft, ns.quests, ns.whereNext
    local src = { get = function(id) return id ~= 3 and { id = id, name = "Q" .. id, level = 10, raw = {}, starter = { name = "X" } } or nil end }
    local zones = { [991] = { ids = { 1, 2, 3 } }, [992] = { ids = { 4 } } }
    with(Q, "Source", function() return src end, function() with(W, "everyByUi", zones, function()
        with(ns.nav, "ZonesSel", function() return { [991] = true, [992] = true } end, function()
            with(W, "AskNow", function() return {} end, function() with(L, "Kind", function(q) return q.id == 2 and "high" or "take" end, function()
                with(L, "by", {}, function() with(L, "running", nil, function() with(L, "again", nil, function() with(L, "job", nil, function()
                    local twice = true
                    local frames = slowly(function()
                        L.Recount()
                        if twice then twice = false; L.Recount() end   -- (asked again meanwhile: once more after it)
                    end)
                    t:ok(frames >= 10, "a rest after each quest, both times round: " .. frames)
                    t:ok(not L.running and not L.again, "through")
                    t:ok(L.by[991] and L.by[991].total == 2 and L.by[991].take == 1 and L.by[991].high == 1, "the first zone's two")
                    t:ok(L.by[992] and L.by[992].total == 1, "the other's one")
                end) end) end) end)
            end) end)
        end)
    end) end)
end)

ns:Register("test", "scans by time: Flow Quest Log's zones are filed and sorted a quest at a time; a new pick ends the one before", function(t)
    local ZQ, Q = ns.zoneQuests, ns.quests
    local ids = {}
    for i = 1, 60 do ids[i] = i end
    local src = { allIds = function() return ids end, get = function(id) return { id = id, name = "Q" .. id, level = id % 10 == 0 and 0 or id, zoneId = 1 } end }
    with(Q, "Source", function() return src end, function() with(ZQ, "Places", function() return {} end, function()
        with(ZQ, "ZonesFor", function() return { 991 } end, function() with(ZQ, "Context", function() return {} end, function()
            with(ZQ, "Row", function(ent) return { id = ent.id, level = ent.id, title = "Q" .. ent.id, word = "take" } end, function()
                with(ZQ, "index", nil, function() with(ZQ, "indexing", false, function() with(ZQ, "result", nil, function() with(ZQ, "dirty", true, function()
                    with(ZQ, "working", false, function() with(ZQ, "indexJob", nil, function() with(ZQ, "rowsJob", nil, function()
                        local first, second = 0, 0
                        local frames = slowly(function()
                            ZQ.Start({ [991] = true }, function() first = first + 1 end)
                            ZQ.Start({ [991] = true }, function() second = second + 1 end)
                        end)
                        t:ok(frames >= 114, "60 filed and 54 sorted, a rest after each: " .. frames)
                        t:eq(#(ZQ.index and ZQ.index[991] or {}), 54, "one with no level isn't listed")
                        t:eq(ZQ.result and #ZQ.result.rows, 54, "every row")
                        t:ok(first == 0 and second == 1 and not ZQ.working and not ZQ.dirty, "only the last pick is told")
                    end) end) end)
                end) end) end) end)
            end)
        end) end)
    end) end)
end)

ns:Register("test", "scans by time: dungeon pictures are looked for a file at a time, and a name with none is over soon", function(t)
    local DA = ns.dungeonArt
    local rests = 0
    with(DA, "Calibrate", function() return "a rule" end, function() with(DA, "Loaded", function() return false end, function()
        local r = DA.ProbeOne("Made-up Depths", function() rests = rests + 1 end)
        t:ok(r and r.none and rests == r.tried and rests > 0, "a rest before each file: " .. rests)
        t:eq(DA.ProbeOne("Made-up Depths").tried, rests, "the same without")
    end) end)
end)

ns:Register("test", "scans by time: the game's dungeon numbers and your spells' tooltips, one at a time if need be", function(t)
    local DL, SR = ns.dungeonLevels, ns.spellReagents
    local asked, applied = {}, 0
    local function one(kind) return function(i) asked[#asked + 1] = kind .. i; return i % 2 == 1 and { src = kind, id = i } or nil end end
    with(DL, "SCAN_ACTIVITIES", 3, function() with(DL, "SCAN_LFG", 2, function() with(DL, "entries", nil, function() with(DL, "scanning", nil, function()
        with(DL, "counts", nil, function() with(DL, "state", nil, function() with(DL, "job", nil, function() with(DL, "Apply", function() applied = applied + 1 end, function()
            with(DL, "ReadActivity", one("finder"), function() with(DL, "ReadListed", one("list"), function()
                local frames = slowly(DL.Scan)
                local hasA, hasL = C_LFGList and C_LFGList.GetActivityInfoTable, GetLFGDungeonInfo
                local want = {}
                if hasA then for i = 1, 3 do want[#want + 1] = "finder" .. i end end
                if hasL then for i = 1, 2 do want[#want + 1] = "list" .. i end end
                t:eq(table.concat(asked, " "), table.concat(want, " "), "each number once, in turn")
                t:eq(#(DL.entries or {}), (hasA and 2 or 0) + (hasL and 1 or 0), "what the game knows of is kept")
                if hasA or hasL then t:ok(applied == 1 and not DL.scanning and frames == #want + 1, "matched once, a rest after each: " .. frames) end
            end) end)
        end) end) end) end)
    end) end) end) end)
    local read, rests = {}, 0
    with(SR, "ReadOne", function(s) read[#read + 1] = s; if s == "B" then error("no tooltip") end return true end, function()
        t:eq(SR.ReadAll({ "A", "B", "C" }, function() rests = rests + 1 end), true, "one that couldn't be read: asked again later")
        t:eq(SR.ReadAll({ "A" }, nothing), false, "all read")
    end)
    t:ok(table.concat(read) == "ABCA" and rests == 3, "each once, a rest after each")
end)

-- The rule itself: none of them may go back to counting, or to a timer of its own.
ns:Register("test", "scans by time: each has a row of its own in the timings", function(t)
    local seen = {}
    for who, name in pairs({ classQuests = ns.classQuests.PERF, index = ns.zoneQuests.INDEX_PERF, rows = ns.zoneQuests.ROWS_PERF, left = ns.zonesLeft.PERF,
        services = ns.services.PERF, dungeons = ns.dungeons.INDEX_PERF, levels = ns.dungeonLevels.PERF, reagents = ns.spellReagents.PERF, art = ns.dungeonArt.PERF }) do
        t:ok(type(name) == "string" and not seen[name], who .. " has a name of its own")
        seen[name or who] = true
    end
end)
