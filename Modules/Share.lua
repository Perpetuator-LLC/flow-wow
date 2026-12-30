-------------------------------------------------------------------------------
-- Flow - Share.lua
-- Share what Flow learns, if you say yes (0.35.533).
--
-- "They have an opt-in that asks me as soon as I set it up, do I want to send
-- the data? ... we need to stand up an endpoint ... and then we can start to
-- collect the data there." A WoW add-on can't send anything (no network; it
-- writes only its saved data, when the game reloads or logs out), so this is
-- the add-on's half: Flow asks you once whether to share, and when you've
-- said yes it leaves the session's records in its saved data (FlowDB.share)
-- for the uploader (Flow Hub's flowup, run on your PC) to send. Said no, or
-- not asked yet: nothing is left there, and the uploader sends nothing.
--
-- What's shared: Flow's export lines (Export.lua: your quests and their
-- steps, where things are, flight paths, the route), with your character's
-- name taken out; the NPCs and game facts Flow learned; the auction house's
-- prices at your last two whole reads; what vendors sell and for how much;
-- your own trades (0.35.534, below). Never: player names (yours or anyone's:
-- auction sellers aren't even counted here), chat, whispers, guild. NPC
-- names are kept: they're the game's, and they help match NPCs.
-- The install ID is random, made here, and /flow share reset makes a new one.
--   /flow share on | off | reset | (nothing: what's shared)
-------------------------------------------------------------------------------

local _, ns = ...
local S = {}
ns.share = S

S.ASK_AFTER = 30      -- seconds after login before asking (the first time only)

ns:OnLoad(function(saved)
    saved.share = saved.share or {}
    S._saved = saved.share
end)
-- Says it in the diagnostics, about your own answer only: the tests answer on a
-- table of their own, and their lines would read as yours.
local function say(text)
    if ns.db and ns.db.share == S._saved then ns:Log("share", text) end
end
S._say = say   -- (tests)
local function cfg()
    ns.db.share = ns.db.share or {}
    return ns.db.share
end
function S.On() return cfg().optIn == true end

-- Pure: a random install ID: 32 hex characters. rand(n) -> 1..n
function S.NewId(rand)
    rand = rand or math.random
    local out = {}
    for i = 1, 32 do out[i] = string.format("%x", rand(16) - 1) end
    return table.concat(out)
end

-- Pure: the records to share: Flow's export lines without anything that
-- names a player (the "you" line's name).
-- (0.35.549: "making sure that it's anonymized and we're not getting any private data".
-- Party steps are left out too: a party route's steps carry what another player typed,
-- and a "help" step starts with your party members' names. names: anyone else's name
-- that could be in a line, your group's (S.GroupNames), taken out of every line.)
function S.Clean(lines, names)
    local out = {}
    for _, l in ipairs(lines or {}) do
        if type(l) == "string" and l:sub(1, 2) == "E^" and not S.PartyLine(l) then
            if l:find("^E%^you%^") then
                l = l:gsub("%^name=[^%^]*", "")
            end
            for _, n in ipairs(names or {}) do
                if type(n) == "string" and #n >= 2 then l = l:gsub(n:gsub("%p", "%%%0"), "(a player)") end
            end
            out[#out + 1] = l
        end
    end
    return out
end
-- Pure: a step (or its place on the route) from a party route or a party member's quests?
function S.PartyLine(l)
    return (l:find("^E%^goal%^") or l:find("^E%^plan%^")) and (l:find("%^key=party:") or l:find("%^key=help:")) and true or false
end
-- Everyone in your group, and you: the names S.Clean takes out.
function S.GroupNames()
    local out, seen = {}, {}
    local function add(n)
        if type(n) == "string" and n ~= "" and n ~= UNKNOWNOBJECT and not seen[n] then seen[n] = true; out[#out + 1] = n end
    end
    add(UnitName and UnitName("player"))
    for i = 1, 4 do add(UnitName and UnitName("party" .. i)) end
    if IsInRaid and IsInRaid() then for i = 1, 40 do add(UnitName and UnitName("raid" .. i)) end end
    -- (Anyone your Flow heard from this session: PartyHelp keeps their quest lists by name.)
    local H = ns.partyHelp
    if H and H.Names then
        local ok, heard = pcall(H.Names)
        if ok and type(heard) == "table" then for _, n in ipairs(heard) do add(n) end end
    end
    return out
end

-------------------------------------------------------------------------------
-- The other records (0.35.534), in the shapes Flow Hub's design names
-- (flow-hub docs/DESIGN.md, "Standards we follow"): the game's own numbers
-- for things (NPC, item, quest IDs), a place as the game's map number and x, y
-- in percent of that map (two decimals), auction data in the fields Blizzard's
-- API and TradeSkillMaster use (min buyout, quantity, number of auctions).
--   E^npc^id^map^x^y^roles^f^name    an NPC Flow learned (vendor, trainer, ...)
--   E^mailbox^map^x^y
--   E^fact^type^class^spell^rank^level^cost   what a class trainer teaches (type: teaches,
--                                              lacks: not up to that level, first: first level)
--   E^qspot^quest^i^map^x^y           where an objective with no known place was done
--   E^price^item^min^qty^n^at         one whole read of the auction house, per item
--   E^vendor^item^npc^price^stack^limited^map^x^y   what a vendor sells it for, and where
--   E^trade^kind^item^name^qty^each^bid^cut^deposit^vendor^t   your trades since the last upload
--   E^problem^kind^where^what^count^v^first^last   what went wrong in Flow (0.35.549, Problems.lua):
--         a Lua error (its file and line, and the message only when it can't quote a value),
--         a blocked action, a frame off the screen. Scrubbed: no names, links, IDs or folders.
-------------------------------------------------------------------------------
local function line(kind, fields)
    local X = ns.export
    return X and X.Line and X.Line(kind, fields) or nil
end
-- Pure: the region as TradeSkillMaster's paths name it ("us", "eu"): the game says "US".
function S.Region(r)
    return type(r) == "string" and r ~= "" and r:lower() or nil
end

-- Pure: a share of a map (0..1) as the standard's percent, two decimals.
function S.Pct(v)
    v = tonumber(v)
    if not v then return nil end
    return string.format("%.2f", v <= 1 and v * 100 or v)
end

-- Pure: the places list ("P|name|id|map|x|y|roles|factions", "M|map|x|y") as records.
function S.PlaceRecords(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do
        local name, id, map, x, y, roles, f = l:match("^P|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
        if name then
            out[#out + 1] = line("npc", { { "id", tonumber(id) }, { "map", tonumber(map) }, { "x", S.Pct(x) }, { "y", S.Pct(y) },
                { "roles", roles }, { "f", f }, { "name", name } })
        else
            local mmap, mx, my = l:match("^M|([^|]*)|([^|]*)|([^|]*)$")
            if mmap then out[#out + 1] = line("mailbox", { { "map", tonumber(mmap) }, { "x", S.Pct(mx) }, { "y", S.Pct(my) } }) end
        end
    end
    return out
end

-- Pure: the game facts ("S|...", "L|...", "F|...", "Q|...") as records.
function S.FactRecords(lines)
    local out = {}
    local types = { S = "teaches", L = "lacks", F = "first" }
    for _, l in ipairs(lines or {}) do
        local t = l:sub(1, 1)
        if t == "S" then
            local class, spell, rank, level, cost = l:match("^S|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if class then
                out[#out + 1] = line("fact", { { "type", types.S }, { "class", class }, { "spell", spell }, { "rank", rank ~= "" and rank or nil },
                    { "level", tonumber(level) }, { "cost", tonumber(cost) } })
            end
        elseif t == "L" or t == "F" then
            local class, spell, level = l:match("^[LF]|([^|]*)|([^|]*)|([^|]*)$")
            if class then out[#out + 1] = line("fact", { { "type", types[t] }, { "class", class }, { "spell", spell }, { "level", tonumber(level) } }) end
        elseif t == "Q" then
            local quest, i, map, x, y = l:match("^Q|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if quest then
                out[#out + 1] = line("qspot", { { "quest", tonumber(quest) }, { "i", i }, { "map", tonumber(map) }, { "x", S.Pct(x) }, { "y", S.Pct(y) } })
            end
        elseif t == "O" then
            -- (0.35.793) A quest an NPC offers that the quest data doesn't have (NewQuests.lua).
            local quest, npc, level, map, x, y, title = l:match("^O|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if quest then
                out[#out + 1] = line("qoffer", { { "quest", tonumber(quest) }, { "npc", tonumber(npc) }, { "level", tonumber(level) },
                    { "map", tonumber(map) }, { "x", S.Pct(x) }, { "y", S.Pct(y) }, { "title", title } })
            end
        elseif t == "R" then
            -- (0.35.841) What a creature's kill does to a faction's reputation (RepKill.lua).
            local npc, faction, lo, hi, b, name = l:match("^R|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if npc then
                out[#out + 1] = line("fact", { { "type", "repkill" }, { "npc", tonumber(npc) }, { "faction", faction },
                    { "lo", tonumber(lo) }, { "hi", tonumber(hi) }, { "bonus", tonumber(b) }, { "name", name ~= "" and name or nil } })
            end
        elseif t == "N" then
            local npc, kills, name = l:match("^N|([^|]*)|([^|]*)|([^|]*)$")
            if npc then
                out[#out + 1] = line("fact", { { "type", "repnone" }, { "npc", tonumber(npc) }, { "kills", tonumber(kills) },
                    { "name", name ~= "" and name or nil } })
            end
        elseif t == "I" then
            -- (26.52.120) Where a quest's thing lies inside a dungeon (DungeonPickups.lua).
            local quest, i, area, boss, name = l:match("^I|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if quest then
                out[#out + 1] = line("fact", { { "type", "pickup" }, { "quest", tonumber(quest) }, { "i", i }, { "area", area },
                    { "boss", tonumber(boss) ~= 0 and tonumber(boss) or nil }, { "name", name ~= "" and name or nil } })
            end
        elseif t == "A" then
            -- (0.35.869) The strongest enemy that attacked an escort (EscortFoes.lua).
            local quest, lv, name = l:match("^A|([^|]*)|([^|]*)|([^|]*)$")
            if quest then
                out[#out + 1] = line("fact", { { "type", "escortfoe" }, { "quest", tonumber(quest) }, { "level", tonumber(lv) },
                    { "name", name ~= "" and name or nil } })
            end
        elseif t == "B" then
            -- (LeadIns.lua) An NPC offered the quest though the one before it wasn't done.
            local quest, before = l:match("^B|(%d+)|(%d+)$")
            if quest then out[#out + 1] = line("fact", { { "type", "notneeded" }, { "quest", tonumber(quest) }, { "before", tonumber(before) } }) end
        elseif t == "E" then
            -- (StartsNow.lua) A quest that starts something the moment it's accepted.
            local quest = l:match("^E|(%d+)$")
            if quest then out[#out + 1] = line("fact", { { "type", "startsnow" }, { "quest", tonumber(quest) } }) end
        elseif t == "G" then
            -- (0.35.867) Where a giver who walks a path offered a quest (said 1) or had none on offer (WhoGives.lua).
            local quest, npc, said, map, x, y = l:match("^G|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if quest then
                out[#out + 1] = line("fact", { { "type", "giverspot" }, { "quest", tonumber(quest) }, { "npc", tonumber(npc) },
                    { "said", tonumber(said) }, { "map", tonumber(map) }, { "x", S.Pct(x) }, { "y", S.Pct(y) } })
            end
        elseif t == "W" then
            -- (26.51.7) How long a walking group takes to come round, and from one end to the other (GiverEnds.lua).
            -- (26.51.26) Two more when known: how long until they came back by the other way, and the way they offer it.
            local npc, lap, half = l:match("^W|([^|]*)|([^|]*)|([^|]*)$")
            local back, way
            if not npc then npc, lap, half, back, way = l:match("^W|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$") end
            if npc then
                out[#out + 1] = line("fact", { { "type", "walkerlap" }, { "npc", tonumber(npc) }, { "lap", tonumber(lap) }, { "half", tonumber(half) },
                    { "back", tonumber(back) }, { "way", (way and way ~= "") and way or nil } })
            end
        elseif t == "D" then
            -- (0.35.957) A dungeon's levels as the game listed them (Nav/DungeonLevels.lua).
            local area, wing, lo, hi = l:match("^D|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
            if area then
                out[#out + 1] = line("fact", { { "type", "dungeonlevels" }, { "area", tonumber(area) }, { "wing", wing ~= "" and wing or nil },
                    { "lo", tonumber(lo) }, { "hi", tonumber(hi) } })
            end
        end
    end
    return out
end

-- Pure: your trades since `since` (the ledger's entries) as records.
function S.TradeRecords(entries, since)
    local out = {}
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and e.kind and (tonumber(e.t) or 0) > (since or 0) then
            out[#out + 1] = line("trade", { { "kind", e.kind }, { "item", e.id }, { "qty", e.qty }, { "each", e.each }, { "bid", e.bid },
                { "cut", e.cut }, { "deposit", e.deposit }, { "vendor", e.vendor }, { "money", e.money }, { "t", e.t }, { "name", e.name } })
        end
    end
    return out
end

-- Pure: the problems list as records, scrubbed (Problems.lua P.Safe). names: words to take out.
function S.ProblemRecords(list, names)
    local PR = ns.problems
    local out = {}
    if not PR then return out end
    for _, e in ipairs(list or {}) do
        if type(e) == "table" and e.kind then
            out[#out + 1] = line("problem", { { "kind", PR.Safe(e.kind, names) }, { "where", PR.Safe(e.where, names) }, { "what", PR.Safe(e.text, names) },
                { "count", tonumber(e.count) or 1 }, { "v", PR.Safe(e.version, names) }, { "first", tonumber(e.first) }, { "last", tonumber(e.last) } })
        end
    end
    return out
end

-- Pure: one whole read's items ({ [itemID] = { min, q, n } }) as price records.
-- breathe (26.53.36): called between items, by who spreads it over frames.
function S.PriceRecords(items, at, breathe)
    local ids = {}
    for id in pairs(items or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    local out = {}
    for _, id in ipairs(ids) do
        if breathe then breathe() end
        local it = items[id]
        out[#out + 1] = line("price", { { "item", id }, { "min", it.min and math.floor(it.min + 0.5) }, { "qty", it.q }, { "n", it.n }, { "at", at } })
    end
    return out
end

-- Auction reads, while you share: each whole read's items, the last S.READS reads.
S.READS = 2
local reading
ns:Register("auctionRead", "share", {
    start = function() reading = S.On() and {} or nil end,
    listing = function(id, count, buyout)
        if not reading or not (count and buyout) or count <= 0 then return end
        local it = reading[id] or { q = 0, n = 0 }
        reading[id] = it
        local unit = buyout / count
        if not it.min or unit < it.min then it.min = unit end
        it.q, it.n = it.q + count, it.n + 1
    end,
    done = function(at, breathe)
        if not reading then return end
        local c = cfg()
        c.reads = c.reads or {}
        c.reads[#c.reads + 1] = S.PriceRecords(reading, at, breathe)
        c.readsLeft = c.readsLeft or {}
        c.readsLeft[#c.reads] = 0
        while #c.reads > S.READS do table.remove(c.reads, 1); table.remove(c.readsLeft, 1) end
        reading = nil
    end,
})

-- What vendors sell, while you share: the item, its price, and where.
-- (26.53.58) Whose window is open, as the game names it. A function of its own: a self-test can say who.
function S.NpcGuid() return ns.api.Safe(UnitGUID and UnitGUID("npc")) end
function S.ReadVendor()
    if not (S.On() and ns.api.MerchantItem) then return 0 end
    local c = cfg()
    c.vendors = c.vendors or {}
    -- (26.53.58: tonumber(select(6, strsplit("-", guid))) also took the GUID's last part, as the number's base: an
    -- error at every vendor, so none was ever recorded.)
    local npc = ns.whoGives.NpcIdOfGuid(S.NpcGuid())
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    local px, py
    if pos then
        -- (On Forever a map position can be a plain table, not a vector: CLAUDE.md.)
        local okP, x, y = pcall(function() return pos:GetXY() end)
        if okP and x then px, py = x, y else px, py = pos.x, pos.y end
    end
    local n = 0
    for i = 1, ns.api.MerchantCount() do
        local it = ns.api.MerchantItem(i)
        if it and it.price > 0 then
            c.vendors[it.id .. ":" .. tostring(npc)] = line("vendor", { { "item", it.id }, { "npc", npc }, { "price", it.price }, { "stack", it.stack },
                { "limited", it.available and it.available >= 0 and it.available or nil }, { "map", map }, { "x", S.Pct(px) }, { "y", S.Pct(py) } })
            n = n + 1
        end
    end
    return n
end
-- A vendor's window opened. What goes wrong is on the problems list (26.53.58; it was thrown away). -> true when it ran
function S.VendorOpened()
    local ok, err = pcall(S.ReadVendor)
    if not ok and not ns.problems.Caught(err) then ns.problems.Note("share", "Share.lua S.ReadVendor", "what a vendor sells couldn't be read") end
    return ok
end
ns:On("MERCHANT_SHOW", function() C_Timer.After(0.4, S.VendorOpened) end)

-- (0.35.801) Each auction read is left for the uploader READ_LEAVES times, then dropped. It was left at
-- every reload for good, and kept twice (the read and its copy in the records): 13,600 price lines,
-- 1.5 MB of a 3.4 MB saved file written at every reload, for a read the hub had long had (it
-- drops what it has). Three times covers a reload or two with the uploader not running.
S.READ_LEAVES = 3
-- Pure: reads ({ lines... }) and how often each was left -> the reads to leave now, and the reads
-- and counts to keep (a read left READ_LEAVES times goes).
function S.LeaveReads(reads, left, max)
    max = max or S.READ_LEAVES
    local now, keep, keepLeft = {}, {}, {}
    for i, read in ipairs(reads or {}) do
        local n = (left and tonumber(left[i])) or 0
        if n < max then
            now[#now + 1] = read
            keep[#keep + 1], keepLeft[#keep + 1] = read, n + 1
        end
    end
    return now, keep, keepLeft
end

-- Leaves this session's records for the uploader (when you've said yes).
function S.Leave()
    local c = cfg()
    if not S.On() then c.records, c.reads, c.readsLeft, c.vendors = nil, nil, nil, nil return 0 end
    if not (c.install and c.install:match("^%x+$")) then c.install = S.NewId() end
    local X = ns.export
    local ok, lines = pcall(function() return X and X.Lines and X.Lines() or {} end)
    local okN, names = pcall(S.GroupNames)
    local recs = S.Clean(ok and lines or {}, okN and names or { UnitName and UnitName("player") })
    local function addAll(list) for _, l in ipairs(list or {}) do if l then recs[#recs + 1] = l end end end
    local P, F = ns.places, ns.facts
    if P and P.ShareLines then addAll(S.PlaceRecords(P.ShareLines(ns.db.places, ns.db.mailboxes))) end
    if F and F.ShareNow then addAll(S.FactRecords(F.ShareNow())) end
    local leave
    leave, c.reads, c.readsLeft = S.LeaveReads(c.reads, c.readsLeft)
    for _, read in ipairs(leave) do addAll(read) end
    if #c.reads == 0 then c.reads, c.readsLeft = nil, nil end
    for _, l in pairs(c.vendors or {}) do recs[#recs + 1] = l end
    -- (Every trade the ledger keeps, its last 500: a session not uploaded loses nothing;
    -- the hub drops the ones it has, by install, time and kind.)
    addAll(S.TradeRecords(ns.db.ledger and ns.db.ledger.entries, 0))
    -- (0.35.549) What went wrong, scrubbed: Problems.lua.
    if ns.problems then addAll(S.ProblemRecords(ns.db.diag and ns.db.diag.problems, ns.problems.Names())) end
    c.records = recs
    c.savedAt = time()
    c.version = ns.Version and ns.Version() or nil
    local okB, build, _, _, iface = pcall(GetBuildInfo)
    if okB then c.build, c.interface = build, tonumber(iface) end
    c.locale = GetLocale and GetLocale() or nil
    c.region = S.Region(GetCurrentRegionName and select(2, pcall(GetCurrentRegionName)) or nil)
    c.realm = GetRealmName and GetRealmName() or nil
    c.faction = UnitFactionGroup and UnitFactionGroup("player") or nil
    -- (0.35.542) What the uploader will find, in the diagnostics: the combat log answer
    -- went missing once (on, by the player's account) and nothing said when or why.
    say(string.format("left %d record(s) for the uploader; combat logs: %s", #c.records,
        c.combatLogs == true and "shared" or (c.combatLogs == false and "not shared" or "not asked")))
    return #c.records
end
ns:On("PLAYER_LOGOUT", function() pcall(S.Leave) end)

-- Your answer. -> the line to say
function S.Set(on)
    local c = cfg()
    c.optIn, c.askedAt = on and true or false, time()
    if not on then c.records = nil end
    -- (Sharing off: your combat logs aren't shared either.)
    if not on and c.combatLogs then c.combatLogs = false end
    if on and not c.install then c.install = S.NewId() end
    say("sharing " .. (on and "on" or "off") .. (c.combatLogs == false and not on and "; combat logs off with it" or ""))
    return on and "Flow shares what it learns from now on (no names, no chat). /flow share off stops it."
        or "Flow shares nothing. /flow share on if you change your mind."
end

-------------------------------------------------------------------------------
-- Your combat logs: an answer of their own (0.35.538)
-------------------------------------------------------------------------------
-- A combat log names everyone around you, so sharing it is asked apart from the
-- rest (FlowDB.share.combatLogs: true, false, or nil when not asked). Flow Hub's
-- uploader (flowup -logs) sends only while it's yes, and takes every player's and
-- pet's name out of each line before anything leaves your PC. While it's yes,
-- Flow keeps the game's combat log file on at every login (/flow log auto).
-- Advanced combat logging (the game's own setting: it adds health, power and
-- positions, which the healing and positioning reports need) is only suggested;
-- /flow share logs advanced turns it on when you ask.
function S.Logs() return cfg().combatLogs == true end
-- Pure: is the game's advanced combat logging on? value: the setting as the game gives it.
function S.AdvancedOn(value) return value == "1" or value == 1 or value == true end
local function advancedValue()
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, "advancedCombatLogging")
        if ok then return v end
    end
    if GetCVar then
        local ok, v = pcall(GetCVar, "advancedCombatLogging")
        if ok then return v end
    end
    return nil
end
function S.Advanced() return S.AdvancedOn(advancedValue()) end
-- Turns the game's combat log file on now (when it isn't).
function S.StartLogging()
    if LoggingCombat and not (select(2, pcall(LoggingCombat))) then pcall(LoggingCombat, true) end
end
-- Your answer for combat logs. start: what turns the log on now (S.StartLogging;
-- the tests pass their own). -> the line to say
function S.SetLogs(on, start)
    local c = cfg()
    if on and c.optIn ~= true then return "Combat logs are shared only along with the rest: /flow share on first." end
    c.combatLogs = on and true or false
    -- (0.35.542: said in the diagnostics, so a missing answer can be traced.)
    say("combat logs: " .. (on and "shared" or "not shared") .. " (asked)")
    if not on then
        return "Your combat logs aren't shared. (The game still writes them while /flow log auto is on.)"
    end
    ns.db.log = ns.db.log or {}
    if not ns.db.log.auto then ns.db.log.auto = true end
    pcall(start or S.StartLogging)
    return "Your combat logs are shared, with every player's and pet's name taken out; Flow keeps the game's combat log on at every login."
        .. (S.Advanced() and "" or " Advanced combat logging is off: it adds health, power and positions. /flow share logs advanced turns it on.")
end
function S.SetAdvanced()
    -- (26.51.47) A setting of the game's: in a fight it is set as the fight ends.
    if ns.afterCombat.Held("share:advanced", function() ns:Print(S.SetAdvanced()) end) then
        return "Advanced combat logging turns on after this fight (the game's own setting)."
    end
    local ok
    if C_CVar and C_CVar.SetCVar then ok = pcall(C_CVar.SetCVar, "advancedCombatLogging", "1")
    elseif SetCVar then ok = pcall(SetCVar, "advancedCombatLogging", "1") end
    return (ok and S.Advanced()) and "Advanced combat logging is on (the game's own setting: Options, Network)."
        or "The game didn't take it: Options, Network, Advanced Combat Logging."
end

-------------------------------------------------------------------------------
-- Asking, once
-------------------------------------------------------------------------------
local ask
local function buildAsk()
    local f = CreateFrame("Frame", "FlowShareAsk", UIParent)
    f:SetSize(420, 176)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 160)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Setup", "Interface\\Icons\\INV_Misc_Note_01")
    f:EnableMouse(true)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 12, -34); f.text:SetPoint("TOPRIGHT", -12, -34)
    f.text:SetJustifyH("LEFT")
    f.text:SetText("Share what Flow learns to make it better for every player? Quests and where they're done, "
        .. "trainers, flight paths, auction prices. Never your name, anyone's name, or chat. You can change it any time: /flow share.")
    -- (0.35.538) Combat logs: their own answer, unticked unless you tick it.
    f.logs = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.logs:SetSize(22, 22)
    f.logs:SetPoint("BOTTOMLEFT", 10, 38)
    f.logs:SetChecked(false)
    f.logsText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.logsText:SetPoint("LEFT", f.logs, "RIGHT", 4, 0)
    f.logsText:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.logsText:SetJustifyH("LEFT")
    f.logsText:SetText("Also share your combat logs (every player's and pet's name taken out)")
    f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.yes:SetSize(120, 22); f.yes:SetPoint("BOTTOMRIGHT", -12, 10); f.yes:SetText("Yes, share")
    f.yes:SetScript("OnClick", function()
        ns:Print(S.Set(true))
        if f.logs:GetChecked() then ns:Print(S.SetLogs(true)) end
        f:Hide()
    end)
    f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.no:SetSize(100, 22); f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0); f.no:SetText("No thanks")
    f.no:SetScript("OnClick", function() ns:Print(S.Set(false)); f:Hide() end)
    f:Hide()
    return f
end
function S.Ask()
    ask = ask or buildAsk()
    ask:Show()
    return ask
end
S._Frame = function() return ask end
ns:On("PLAYER_LOGIN", function()
    if cfg().optIn ~= nil then return end
    C_Timer.After(S.ASK_AFTER, function()
        if cfg().optIn == nil and not InCombatLockdown() then pcall(S.Ask) end
    end)
end)

-------------------------------------------------------------------------------

function S.Lines()
    local c = cfg()
    return {
        string.format("Flow share: %s%s", c.optIn == true and "on" or (c.optIn == false and "off" or "not asked yet"),
            c.install and (", install " .. c.install:sub(1, 8) .. "...") or ""),
        string.format("  waiting for the uploader: %d record(s)%s", c.records and #c.records or 0,
            c.savedAt and (", left " .. date("%d %b %H:%M", c.savedAt)) or ""),
        string.format("  combat logs: %s; the game writing them now: %s; advanced combat logging: %s",
            c.combatLogs == true and "shared" or (c.combatLogs == false and "not shared" or "not asked"),
            (LoggingCombat and select(2, pcall(LoggingCombat))) and "yes" or "no", S.Advanced() and "on" or "off"),
        "  /flow share on | off | reset (a new install ID) | logs on | logs off | logs advanced. The uploader (Flow Hub's flowup) sends it after a /reload or logout.",
    }
end
ns.commands.share = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "on" or arg == "off" then ns:Print(S.Set(arg == "on")) return end
    if arg == "logs on" or arg == "logs off" then ns:Print(S.SetLogs(arg == "logs on")) return end
    if arg == "logs advanced" then ns:Print(S.SetAdvanced()) return end
    if arg == "reset" then cfg().install = S.NewId(); ns:Print("a new install ID: Flow's uploads start afresh.") return end
    if arg == "ask" then S.Ask() return end
    for i, l in ipairs(S.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "share", { order = 90, title = "Share what Flow learns", lines = {
    "/flow share on | off: share what Flow learns (quests and their places, trainers, flight paths, auction prices) to make it better for everyone. Never names or chat.",
    "WoW add-ons can't send anything themselves: Flow leaves it in its saved data, and the uploader (Flow Hub's flowup, on your PC) sends it after a /reload or logout.",
    "/flow share logs on | off: your combat logs too, asked apart (a log names everyone around you): every player's and pet's name is taken out before anything leaves your PC. /flow share logs advanced turns on the game's advanced combat logging.",
} })
