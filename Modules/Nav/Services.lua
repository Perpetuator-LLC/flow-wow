-- Nearest repair / vendor / flight master / innkeeper / banker / auctioneer /
-- mailbox: sets Flow's own waypoint on the closest one. Right-click the
-- arrow ("Nearest repair", "Nearest vendor (sell)"), or /flow way repair |
-- vendor | flight | inn | bank | auction | mail.
--
-- Where they are: the ones you've used before (Places.lua learns each NPC
-- you talk to and what they do, for all your characters), plus Questie's NPC
-- data scanned once in the background for every NPC flagged for it. Only
-- NPCs friendly to your faction (a tauren could be sent to an Alliance vendor).

local _, ns = ...
local S = {}
ns.services = S

-- npcFlags bits. They differ between the game's versions, and until
-- 0.35.216 Flow used the later versions' numbers on WoW: Forever's data,
-- which has the first game's: every "flight master" from the data was a
-- stable master (Xon'cha in Orgrimmar, Seikwa in Bloodhoof Village: "only a
-- stable master, no flight path there"), every "vendor" an innkeeper, every
-- "repairer" an auctioneer. Now read from the quest data's own list
-- (QuestieDB.npcFlags), with the first game's numbers when it has none.
S.CLASSIC_FLAGS = { VENDOR = 4, FLIGHT_MASTER = 8, INNKEEPER = 128, BANKER = 256, AUCTIONEER = 4096, REPAIR = 16384, TRAINER = 16 }
-- Pure: Flow's kinds from a data set's flag names.
function S.FlagsFrom(enum)
    enum = type(enum) == "table" and enum or {}
    local C = S.CLASSIC_FLAGS
    return { vendor = enum.VENDOR or C.VENDOR, repair = enum.REPAIR or C.REPAIR, flight = enum.FLIGHT_MASTER or C.FLIGHT_MASTER,
             inn = enum.INNKEEPER or C.INNKEEPER, bank = enum.BANKER or C.BANKER, auction = enum.AUCTIONEER or C.AUCTIONEER,
             trainer = enum.TRAINER or C.TRAINER }
end
local FLAG = S.FlagsFrom(nil)
local band = bit and bit.band
S.KINDS = { "repair", "vendor", "flight", "inn", "bank", "auction", "mail" }
-- An empty list for each kind that's kept by its flag: all but a mailbox, which is nobody. (A trainer has a flag too, and no
-- list: trainers go by their title.)
function S.NewFound()
    local out = {}
    for _, kind in ipairs(S.KINDS) do if kind ~= "mail" then out[kind] = {} end end
    return out
end
local found = S.NewFound()                         -- { [kind] = { { name, spawns, faction } } }
local scan                                         -- nil, "running", "done"
local trainers = {}   -- [profession or "class:DRUID"] = { names }, from NPC titles

-- An NPC's title as a trainer key: "Cooking Trainer" -> "Cooking", "Druid
-- Trainer" -> "class:DRUID", anything else nil.
local PROFESSIONS = { Mining = true, Herbalism = true, Skinning = true, Blacksmithing = true, Engineering = true,
    Alchemy = true, Leatherworking = true, Tailoring = true, Enchanting = true, ["First Aid"] = true,
    Cooking = true, Fishing = true }
local CLASSES = { Warrior = true, Paladin = true, Hunter = true, Rogue = true, Priest = true, Shaman = true,
    Mage = true, Warlock = true, Druid = true }
function S.TrainerKey(subName)
    local what = type(subName) == "string" and subName:match("^(.-) Trainer$")
    if not what then return nil end
    if PROFESSIONS[what] then return what end
    if CLASSES[what] then return "class:" .. what:upper() end
end

-- Trainer names Questie gives that title (after the background pass).
function S:TrainerNames(key) return trainers[key] or {} end

-- One of them. (26.53.159) A flag nothing is kept by is passed over: since 26.53.17 the trainers' flag had no list here, and the
-- first trainer ended the pass (tried on the real data out of the game: 85 of 15679 people read).
local function readOne(id, o)
    local both, npc = o.band or band, o.get(id)
    if not npc then return end
    local placed = type(npc.spawns) == "table"
    local flags = tonumber(npc.npcFlags)
    if flags and placed and npc.name then
        for kind, bitv in pairs(o.flags) do
            local list = o.found[kind]
            if list and both(flags, bitv) ~= 0 then
                list[#list + 1] = { name = npc.name, spawns = npc.spawns, faction = npc.friendlyToFaction }
            end
        end
    end
    -- Trainers by their title ("Cooking Trainer", "Druid Trainer"):
    -- WoW: Forever adds its own (Pyall Silentstride, Bloodhoof's cook).
    local key = placed and npc.name and S.TrainerKey(npc.subName)
    if key then
        o.trainers[key] = o.trainers[key] or {}
        table.insert(o.trainers[key], npc.name)
        o.remember(npc, id)
    end
    if placed then o.offer(id, npc) end
end
-- Everyone in the quest data once: who offers a service is kept. o: { get(id) -> npc, flags, found = S.NewFound(),
-- trainers = { [key] = { name } }, remember(npc, id), offer(id, npc), band (the tests'), said = { read, odd, err, id } (how far it
-- is, for the diagnostics) }; rest(): called after each (26.53.145: it stopped after 300 of them, whatever those took).
-- (26.53.159) One that can't be read is counted and passed over, never the end for all after it. (rest() stands outside the
-- pcall: Lua 5.1 can't stop inside one.)
function S.ReadNPCs(ids, o, rest)
    local said = o.said or {}
    said.read, said.odd = said.read or 0, said.odd or 0
    for id in pairs(ids) do
        local ok, err = pcall(readOne, id, o)
        said.read = said.read + 1
        if not ok then
            said.odd = said.odd + 1
            if not said.err then said.err, said.id = tostring(err), id end
        end
        rest()
    end
    said.whole = true
end
S.PERF = "places: everyone in the quest data"
-- One background pass over Questie's NPCs (a few ms a frame, never
-- in combat), keeping the ones that offer a service.
function S:Scan()
    if scan then return scan end
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    if not (db and db.NPCPointers and band) then scan = "done" return scan end
    scan = "running"
    FLAG = S.FlagsFrom(db.npcFlags)
    ns:Log("places", string.format("NPC roles from the quest data: flight master = %s, vendor = %s, repair = %s (%s)", tostring(FLAG.flight),
        tostring(FLAG.vendor), tostring(FLAG.repair), db.npcFlags and "its own list" or "the first game's numbers"))
    local said = {}
    S.said = said
    local o = { said = said,
        get = function(id) return ns.quests:QuestieGet("GetNPC", id) end, flags = FLAG, found = found, trainers = trainers,
        remember = function(npc, id) ns.quests:RememberNPC(npc.name, id, npc.spawns, npc.friendlyToFaction) end,
        offer = function(id, npc)
            if ns.zoneGather then ns.zoneGather.Offer(id, npc.name) end   -- (26.52.108: a beast you've skinned)
            if ns.eliteAreas then ns.eliteAreas.Offer(id, npc) end   -- (26.52.127: who lives where, for steps among elites)
        end,
    }
    S.job = ns.perf.Spread(S.PERF, function(breathe) S.ReadNPCs(db.NPCPointers, o, breathe) end, function(ok, err)
        if not ok then
            said.stopped = tostring(err)
            ns:Log("error", S.PERF .. ": " .. said.stopped)
        elseif said.err then ns.problems.Job(S.PERF, said.err) end   -- (once, however many were odd)
        scan = "done"
        for _, line in ipairs(S.Lines()) do ns:Log("places", (line:gsub("^%s+", ""))) end
    end, ns.perf.OutOfFights(1))
    return scan
end

-- (26.53.159) The diagnostics' "places: the quest data": how far the pass came, what it cost and who it found. Until then an error in it
-- was a line in the log at most, and nothing said that most vendors were missing.
function S.Lines(said, job, have, names)
    said, job, have, names = said or S.said, job or S.job, have or found, names or trainers
    if not said then return { "  not begun" .. (scan and " (no quest data)" or "") } end
    local out = { string.format("  %s: %d people read%s", said.stopped and "ended by an error" or said.whole and "read to the end" or "under way",
        said.read or 0, job and job.spent and string.format(", %.0f ms over %d frames, the longest %.1f", job.spent, job.slices or 0, job.longest or 0) or "") }
    local kept, n, kinds = {}, 0, 0
    for _, kind in ipairs(S.KINDS) do if have[kind] then kept[#kept + 1] = kind .. " " .. #have[kind] end end
    for _, list in pairs(names) do n, kinds = n + #list, kinds + 1 end
    out[2] = string.format("  kept: %s; trainers by title %d, of %d kinds", table.concat(kept, ", "), n, kinds)
    if said.stopped then out[#out + 1] = "  the error: " .. said.stopped end
    if (said.odd or 0) > 0 then out[#out + 1] = string.format("  passed over, couldn't be read: %d; the first, number %s: %s", said.odd, tostring(said.id), tostring(said.err)) end
    return out
end

-- (0.35.1012) Not one that's away now: a bank where an auctioneer sometimes stands, or one you said
-- isn't there (Nav/ServiceSwap.lua).
local function usable(name, kind)
    return not (ns.places.CanUse and not ns.places.CanUse(name, kind))
end

-- Nearest one of `kind` (S.KINDS) on your continent:
-- { name, map, x, y, yards, learned = "you" (you've used it) | "shared" (another
-- Flow player found it) | nil (Questie) } or nil.
function S:Nearest(kind)
    local nav = ns.nav
    local p = nav and nav:PlayerPos()
    if not p then return nil end
    local best
    local function consider(name, map, x, y, learned)
        local cont, wx, wy = nav:ToWorld(map, x, y)
        if cont == p.cont and wx then
            local d = math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2)
            if not best or d < best.yards then best = { name = name, map = map, x = x, y = y, yards = d, learned = learned } end
        end
    end
    -- What you've learned yourself.
    for name, spot in pairs(ns.db.places or {}) do
        if spot.map and ns.places.HasRole(spot, kind) and usable(name, kind) then pcall(consider, name, spot.map, spot.x, spot.y, "you") end
    end
    if kind == "mail" then
        for _, m in ipairs(ns.db.mailboxes or {}) do pcall(consider, "Mailbox", m.map, m.x, m.y, "you") end
    end
    -- What other Flow players shared (only NPCs your faction can use).
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local sh = ns.places.Shared()
    for name, s in pairs(sh.npcs) do
        if s.roles[kind] and not (ns.db.places or {})[name] and ns.places.FriendlyTo(s.f, faction) and usable(name, kind) then
            pcall(consider, name, s.map, s.x, s.y, "shared")
        end
    end
    if kind == "mail" then
        for _, m in ipairs(sh.mailboxes) do pcall(consider, "Mailbox", m.map, m.x, m.y, "shared") end
    end
    -- Questie's data: only your own faction's NPCs.
    for _, npc in ipairs(found[kind] or {}) do
        if ns.places.FriendlyTo(npc.faction, faction) and not (ns.places.NotRole and ns.places.NotRole(npc.name, kind)) and usable(npc.name, kind) then
            for areaId, list in pairs(npc.spawns) do
                local map = ns.quests:UiMapForArea(areaId)
                if map then
                    for _, c in ipairs(list) do
                        if c[1] and c[1] >= 0 then pcall(consider, npc.name, map, c[1] / 100, c[2] / 100) end
                    end
                end
            end
        end
    end
    return best
end

-- Every one of `kind` Flow can find on your continent, nearest first, at
-- most `max`: { name, map, x, y, cont, wx, wy, yards, learned } (Export.lua:
-- the flight masters on your way). The same three sources as S:Nearest.
-- Does the quest data list this NPC with that role? (For "talked to them,
-- and they aren't one": Places.lua.)
function S.DataHas(name, kind)
    for _, npc in ipairs(found[kind] or {}) do
        if npc.name == name then return true end
    end
    return false
end

-- everywhere: on the other continents too (26.53.198), those last
function S:All(kind, max, everywhere)
    local nav = ns.nav
    local p = nav and nav:PlayerPos()
    if not p then return {} end
    local out, seen = {}, {}
    local function consider(name, map, x, y, learned)
        local cont, wx, wy = nav:ToWorld(map, x, y)
        if not wx or cont ~= p.cont and not everywhere then return end
        local key = name .. ":" .. math.floor(wx / 20) .. ":" .. math.floor(wy / 20)
        if seen[key] then return end
        seen[key] = true
        out[#out + 1] = { name = name, map = map, x = x, y = y, cont = cont, wx = wx, wy = wy, learned = learned,
                          yards = math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2) + (cont ~= p.cont and 1e6 or 0) }
    end
    for name, spot in pairs(ns.db.places or {}) do
        if spot.map and ns.places.HasRole(spot, kind) and usable(name, kind) then pcall(consider, name, spot.map, spot.x, spot.y, "you") end
    end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local sh = ns.places.Shared()
    for name, s in pairs(sh.npcs) do
        if s.roles[kind] and not (ns.db.places or {})[name] and ns.places.FriendlyTo(s.f, faction) and usable(name, kind) then
            pcall(consider, name, s.map, s.x, s.y, "shared")
        end
    end
    for _, npc in ipairs(found[kind] or {}) do
        if ns.places.FriendlyTo(npc.faction, faction) and not (ns.places.NotRole and ns.places.NotRole(npc.name, kind)) and usable(npc.name, kind) then
            for areaId, list in pairs(npc.spawns) do
                local map = ns.quests:UiMapForArea(areaId)
                if map then
                    for _, c in ipairs(list) do
                        if c[1] and c[1] >= 0 then pcall(consider, npc.name, map, c[1] / 100, c[2] / 100) end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.yards < b.yards end)
    for i = #out, (max or #out) + 1, -1 do out[i] = nil end
    return out
end

local LABEL = { repair = "repair", vendor = "vendor", flight = "flight master", inn = "innkeeper",
                bank = "banker", auction = "auctioneer", mail = "mailbox" }
S.LABEL = LABEL
-- (0.35.610) Nearest by the way you'd go: "I'd literally not be able to get to where it's pointing ...
-- if it follows the path back, it would know that going back to Splintertree Post, there's a repair
-- person there. Or along that path, it would find the closest one." The closest few in a straight line
-- are measured along the paths you've walked (Nav.lua N.PathYards); one your paths don't reach counts
-- S.UNKNOWN_WAY times its straight line, so a reachable one wins unless the other is far closer.
S.PATH_CANDIDATES = 8
S.UNKNOWN_WAY = 3
-- Pure: the one to go to, and how far along your paths (nil: no path to it). list: { yards, ... };
-- pathOf(c) -> yards along your paths, or nil.
function S.PickByPath(list, pathOf, penalty)
    local best, bestCost, bestPath
    for _, c in ipairs(list or {}) do
        local py = pathOf(c)
        local cost = py or ((c.yards or 0) * (penalty or S.UNKNOWN_WAY))
        if not bestCost or cost < bestCost then best, bestCost, bestPath = c, cost, py end
    end
    return best, bestPath
end
-- (0.35.624) The nearest by the paths you've walked (S.PickByPath), for Nearest... and for the route's
-- own Repair step. -> the place, yards along your paths (nil: no path of yours), the scan's state, and the yards for weighing
-- it (a swim counts for more than its length: Water.lua).
function S:NearestWay(kind)
    local state = self:Scan()
    local n = self:Nearest(kind)
    if not n then return nil, nil, state end
    local nav = ns.nav
    local p = nav and nav:PlayerPos()
    local along, weighed
    if p and nav.PathYards and kind ~= "mail" then
        local okA, list = pcall(self.All, self, kind, S.PATH_CANDIDATES)
        if okA and #list > 0 then
            local plain = {}
            local best, py = S.PickByPath(list, function(c)
                local okP, y, yards = pcall(nav.PathYards, p, c)
                if not okP then return nil end
                plain[c] = yards
                return y
            end)
            if best then n, along, weighed = best, py and plain[best], py end
        end
    end
    return n, along, state, weighed
end
function S:GoTo(kind)
    if not LABEL[kind] then return end
    local n, along, state, weighed = self:NearestWay(kind)
    if not n then
        ns:Print(state == "running" and ("looking up " .. LABEL[kind] .. "s... try again in a few seconds.")
            or ("Flow doesn't know a " .. LABEL[kind] .. " on this continent yet (it learns each one you use)."))
        return
    end
    ns.waypoint:Set(n.map, n.x, n.y, n.name .. " (" .. LABEL[kind] .. ")")
    -- The hearthstone only when Flow's estimate says it's clearly quicker (Hearth.lua).
    local hearth = ns.hearth and ns.hearth.Advice and ns.hearth:Advice(n.map, n.x, n.y, weighed or n.yards)
    ns:Print(string.format("nearest %s: %s, %s%s.%s", LABEL[kind], n.name,
        along and string.format("%d yd along the paths you've walked", along) or string.format("%d yd (no path of yours goes there yet)", n.yards),
        (n.learned == "you" and " (you've been there)") or (n.learned == "shared" and " (found by another Flow player)") or "",
        hearth and (" " .. hearth) or ""))
    ns:Log("nav", string.format("nearest %s: %s, %s", LABEL[kind], n.name, along and ("path " .. math.floor(along)) or ("straight " .. math.floor(n.yards or 0))))
end

ns:On("PLAYER_LOGIN", function() ns.startUp.Queue("vendors and trainers", "route", function() pcall(S.Scan, S) end, 20) end)
