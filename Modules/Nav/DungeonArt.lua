-------------------------------------------------------------------------------
-- Flow - Nav/DungeonArt.lua
-- A dungeon's map picture from the game's own files (0.35.793).
--
-- "I've run several dungeons, so you should have those images ... we don't
-- want to be using other mods. Our goal is to be self-sufficient." The game's
-- map list on Forever has no dungeon maps at all (DungeonMap.lua scans all
-- 3000 map numbers: none), and inside a dungeon it gives no map and no
-- position, so there was nothing to capture. But classic clients carry each
-- dungeon's map picture as files of their own, Interface\WorldMap\<Name>\
-- <Name><floor>_<tile> (twelve 256-pixel tiles, four across and three down),
-- whether or not the map list names them. Whether Forever's do isn't known
-- from outside the game, so Flow asks: it tries each dungeon's likely file
-- names and keeps what loads (ns.db.dungeonArt, shared: it's the game's, not
-- yours). Flow Dungeon Map shows a found picture where the game's map list has
-- none.
--
-- How a file that isn't there looks to an add-on also isn't known on this
-- client, so the probe checks itself first: an icon that is there and a name
-- that can't be, read the same three ways (what SetTexture returns, the file
-- number, the texture read back). The way they differ is the way every other
-- name is read; if they don't differ, Flow says so instead of guessing.
-- /flow dungeonmap print (and the diagnostics) show the result.
-------------------------------------------------------------------------------

local _, ns = ...
local DA = {}
ns.dungeonArt = DA

DA.TILES = 12            -- four across, three down
DA.COLS, DA.TILE = 4, 256
DA.W, DA.H = 1002, 668   -- the part of the 1024 x 768 the game shows
-- (0.35.818) Floors were tried 1 to 6 and counted when their first tile loaded: Shadowfang Keep,
-- Blackrock Spire, Dire Maul, Naxxramas, Karazhan, Black Temple, Icecrown Citadel and Dragon Soul
-- all came out at exactly 6, the cap, not their floors. Now 0 to DA.FLOORS are tried until DA.GAP
-- are missing in a row, and a floor counts only when all its twelve tiles load (DA.Floors).
DA.FLOORS = 20           -- the highest floor tried (Karazhan has 17)
DA.GAP = 3               -- floors missing in a row, after one was found: no more
DA.PERF = "dungeon pictures: looking for them"   -- a few ms a frame, a file at a time (26.53.145; it was two dungeons, some 80
                         -- files, every 0.1 s by a timer nothing measured)
DA.PRESENT = "Interface\\Icons\\INV_Misc_Book_09"
DA.ABSENT = "Interface\\WorldMap\\FlowNoSuchMap\\FlowNoSuchMap1_1"

-- The file names a dungeon's picture may have that its own name doesn't give.
-- (A guess list: the probe keeps only what loads.)
DA.EXTRA = {
    ["Ragefire Chasm"] = { "Ragefire" },
    ["Zul'Farrak"] = { "ZulFarrak" },
    ["The Temple of Atal'Hakkar"] = { "TheTempleofAtalHakkar", "SunkenTemple" },
    ["Sunken Temple"] = { "TheTempleofAtalHakkar", "TheTempleOfAtalHakkar" },
    ["Scarlet Monastery"] = { "ScarletMonastery" },
    ["Blackrock Spire"] = { "BlackrockSpire" },
    ["Dire Maul"] = { "DireMaul" },
    ["Stormwind Stockade"] = { "TheStockade" },
    ["The Stockade"] = { "TheStockade" },
    ["Deadmines"] = { "TheDeadmines" },
    -- (0.35.818) Pictures filed under another name in the classic clients' folders.
    ["The Culling of Stratholme"] = { "CoTStratholme" },
    ["The Black Morass"] = { "CoTTheBlackMorass" },
    ["Old Hillsbrad Foothills"] = { "CoTHillsbrad" },
    ["Hyjal Summit"] = { "CoTMountHyjal" },
    ["Serpentshrine Cavern"] = { "CoilfangReservoir" },
    ["Serpentshire Cavern"] = { "CoilfangReservoir" },
    ["Halls of Stone"] = { "Ulduar77" },
    ["Shado-Pan Monastery"] = { "ShadowpanHideout" },
    ["Siege of Orgrimmar"] = { "OrgrimmarRaid" },
    -- (26.53.7) WoW: Forever's own dungeons: the game's Map table names each one's folder by its map number. Read in the
    -- game's files (1.60.1.71619) there is no picture under any of these, nor under the dungeon's name, so today Flow
    -- finds none; they're tried again with each version (DA.ProbeAll), so one a patch adds is found. The Hall of Thanes'
    -- second is a guess: that picture exists, but nothing ties the two together.
    ["Excavation Site: Wetlands"] = { "2998" },
    ["Ruins of Lordaeron"] = { "2999" },
    ["The Hall of Thanes"] = { "3065", "OldIronforge" },
    ["Demon Fall Canyon"] = { "2784" },
    ["The Tainted Scar"] = { "2789" },
    ["The Burning of Andorhal"] = { "2807" },
}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the file names to try for a dungeon ("Blackfathom Deeps" ->
-- "BlackfathomDeeps"; "The Deadmines" -> "TheDeadmines", "Deadmines").
function DA.Bases(name)
    if type(name) ~= "string" or name == "" then return {} end
    local out, seen = {}, {}
    local function add(b) if b ~= "" and not seen[b] then seen[b] = true; out[#out + 1] = b end end
    local squashed = name:gsub("[^%w]", "")
    add(squashed)
    add((squashed:gsub("^The", "")))
    -- (0.35.818) "Ahn'kahet: The Old Kingdom": the part before the colon names the folder.
    local head = name:match("^([^:]+):")
    if head then add((head:gsub("[^%w]", ""))) end
    for _, b in ipairs(DA.EXTRA[name] or {}) do add(b) end
    return out
end

-- Pure: a tile's file. floor nil: the outdoor form, <Name><tile>.
function DA.Path(base, floor, tile)
    if floor then return string.format("Interface\\WorldMap\\%s\\%s%d_%d", base, base, floor, tile) end
    return string.format("Interface\\WorldMap\\%s\\%s%d", base, base, tile)
end

-- Pure: how a loaded file differs from a missing one, from the two checks
-- ({ set, id, got } each). -> "id" | "set" | "got" | nil (can't tell)
function DA.Rule(present, absent)
    if type(present) ~= "table" or type(absent) ~= "table" then return nil end
    if type(present.id) == "number" and present.id > 0 and not (type(absent.id) == "number" and absent.id > 0) then return "id" end
    if present.set == true and absent.set == false then return "set" end
    if present.got ~= nil and absent.got == nil then return "got" end
    return nil
end

-- Pure: did this one load, read by the rule?
function DA.Loaded(rule, r)
    if type(r) ~= "table" then return false end
    if rule == "id" then return type(r.id) == "number" and r.id > 0 end
    if rule == "set" then return r.set == true end
    if rule == "got" then return r.got ~= nil end
    return false
end

-- Pure: a found picture as Flow Dungeon Map draws one (DM.Read's shape).
function DA.MapOf(found, floor)
    if type(found) ~= "table" or not found.base then return nil end
    floor = floor or found.floors and found.floors[1] or nil
    local m = { name = found.name, w = DA.W, h = DA.H, tileW = DA.TILE, tileH = DA.TILE, textures = {}, bosses = {}, floors = {}, art = true, base = found.base }
    for t = 1, DA.TILES do m.textures[t] = DA.Path(found.base, floor, t) end
    -- (26.52.74: by the name the game's map table gives the floor, "Library", where Flow knows it.)
    local DG = ns.dungeonWings
    for i, fl in ipairs(found.floors or {}) do
        m.floors[i] = { map = "art:" .. fl, name = DG and DG.FloorName(found.base, fl) or ("Floor " .. fl) }
    end
    return m
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
local probe
local function read(path)
    probe = probe or UIParent:CreateTexture(nil, "BACKGROUND")
    probe:Hide()
    local okS, set = pcall(probe.SetTexture, probe, path)
    local id
    if probe.GetTextureFileID then
        local okI, v = pcall(probe.GetTextureFileID, probe)
        if okI then id = ns.api.Safe(v) end
    end
    local okG, got = pcall(probe.GetTexture, probe)
    pcall(probe.SetTexture, probe, nil)
    return { set = okS and set or nil, id = type(id) == "number" and id or nil, got = okG and got or nil }
end
DA._read = read   -- (tests)

-- How this client tells a missing file: worked out once a session.
function DA.Calibrate()
    if DA.rule ~= nil then return DA.rule end
    DA.present, DA.absent = read(DA.PRESENT), read(DA.ABSENT)
    DA.rule = DA.Rule(DA.present, DA.absent) or false
    return DA.rule
end

local function store() ns.db.dungeonArt = ns.db.dungeonArt or {}; return ns.db.dungeonArt end

-- Pure: the floors that count, from tilesOf(floor) -> how many of its tiles load (0: not there).
-- Floors 0 to DA.FLOORS, until DA.GAP are missing in a row after one was found (or 0, 1 and 2 all
-- are). A floor counts only when all DA.TILES load; one with fewer is "a file loaded", kept apart
-- as "<floor>:<tiles>" for the diagnostics.  -> floors { n... }, partial { "n:t"... }
function DA.Floors(tilesOf, maxFloor, gap)
    maxFloor, gap = maxFloor or DA.FLOORS, gap or DA.GAP
    local floors, partial, misses, seen = {}, {}, 0, false
    for fl = 0, maxFloor do
        local n = tilesOf(fl) or 0
        if n > 0 then
            seen, misses = true, 0
            if n >= DA.TILES then floors[#floors + 1] = fl else partial[#partial + 1] = fl .. ":" .. n end
        else
            misses = misses + 1
            if (seen and misses >= gap) or (not seen and fl >= 2) then break end
        end
    end
    return floors, partial
end

-- One dungeon: the first name whose picture loads in full, and its floors.
-- -> { name, base, floors = { n... }, tiles, form, partial } or { name, none = true, tried, partial }
-- rest (may be nil): called before each file.
function DA.ProbeOne(name, rest)
    local rule = DA.Calibrate()
    if not rule then return nil end
    local tried, partial = 0, nil
    for _, base in ipairs(DA.Bases(name)) do
        -- How many of a floor's tiles load (only the first is read when it isn't there).
        local function tilesOf(fl)
            tried = tried + 1
            if rest then rest() end
            if not DA.Loaded(rule, read(DA.Path(base, fl, 1))) then return 0 end
            local n = 1
            for t = 2, DA.TILES do
                tried = tried + 1
                if rest then rest() end
                if DA.Loaded(rule, read(DA.Path(base, fl, t))) then n = n + 1 end
            end
            return n
        end
        local floors, part = DA.Floors(tilesOf)
        local partText = #part > 0 and (base .. " floor:tiles " .. table.concat(part, ",")) or nil
        if #floors > 0 then
            return { name = name, base = base, floors = floors, tiles = DA.TILES, form = "floors", partial = partText }
        end
        partial = partial or partText
        local flat = tilesOf(nil)
        if flat >= DA.TILES then return { name = name, base = base, floors = {}, tiles = flat, form = "flat" } end
        if flat > 0 then partial = partial or (base .. " " .. flat .. " tiles") end
    end
    return { name = name, none = true, tried = tried, partial = partial }
end

-- Every dungeon Flow knows by name, a few ms a frame, out of a fight. done(n found, n tried) when finished.
function DA.ProbeAll(done)
    local DM = ns.dungeonMap
    local names = DM and DM.AllNames and DM.AllNames() or {}
    if not DA.Calibrate() then
        store().ver, store().rule = DA.Version(), "can't tell"
        if done then done(0, 0) end
        return
    end
    DA.job = ns.perf.Spread(DA.PERF, function(breathe)
        local found = 0
        for _, name in ipairs(names) do
            local ok, r = ns.perf.Try(DA.ProbeOne, name, breathe)
            if ok and r then
                store().found = store().found or {}
                store().found[name] = (not r.none) and r or nil
                -- (0.35.818) Some tiles there, not all: said in the diagnostics, not drawn.
                store().partial = store().partial or {}
                store().partial[name] = r.none and r.partial or nil
                if not r.none then found = found + 1 end
            end
            breathe()
        end
        return found
    end, function(ok, found)
        if not ok then ns:Log("error", DA.PERF .. ": " .. tostring(found)) end
        local s = store()
        s.ver, s.rule, s.at = DA.Version(), DA.rule, time()
        if done then done(ok and found or 0, #names) end
    end, ns.perf.OutOfFights(2))
end

-- The picture found for a dungeon, as Flow Dungeon Map draws one (nil: none).
-- (0.35.818) A wing ("Scarlet Monastery Graveyard") draws its dungeon's picture (DA.Within).
function DA.ArtFor(name, floor)
    local f = store().found
    return DA.MapOf(f and (f[name] or f[DA.Within(name, f)]), floor)
end
-- Pure: the longest found name a wing's name starts with, as whole words ("Scarlet Monastery"
-- for "Scarlet Monastery Graveyard"; nothing for "Scarlet Monastery2").
function DA.Within(name, found)
    if type(name) ~= "string" or type(found) ~= "table" then return nil end
    local best
    for n in pairs(found) do
        if type(n) == "string" and #n < #name and name:sub(1, #n) == n and name:sub(#n + 1, #n + 1):match("[%s:]")
            and (not best or #n > #best) then best = n end
    end
    return best
end

function DA.Lines()
    local s = store()
    local out = {}
    local rule = DA.rule
    if rule == nil then rule = s.rule end
    local p, a = DA.present, DA.absent
    out[#out + 1] = string.format("  the game's own picture files: read by %s%s", tostring(rule or "nothing yet"),
        (p and a) and string.format(" (a file that's there: set %s, number %s; one that isn't: set %s, number %s)",
            tostring(p.set), tostring(p.id), tostring(a.set), tostring(a.id)) or "")
    local names = {}
    for n in pairs(s.found or {}) do names[#names + 1] = n end
    table.sort(names)
    out[#out + 1] = string.format("  dungeon pictures found in the game's files: %d%s", #names, s.ver and (" (looked with " .. tostring(s.ver) .. ")") or " (not looked yet)")
    for _, n in ipairs(names) do
        local f = s.found[n]
        out[#out + 1] = string.format("    %s: %s, %s, %d of %d tiles%s", n, f.base,
            #(f.floors or {}) > 0 and ("floors " .. table.concat(f.floors, ",")) or "one floor", f.tiles or 0, DA.TILES,
            f.partial and ("; not counted, tiles missing: " .. f.partial) or "")
    end
    local part = {}
    for n, why in pairs(s.partial or {}) do part[#part + 1] = n .. " (" .. tostring(why) .. ")" end
    table.sort(part)
    if #part > 0 then out[#out + 1] = "  a first tile loaded, not the rest (not drawn): " .. table.concat(part, ", ") end
    return out
end

-- Flow's version, and whether it's time to look (once a version). (0.35.798: it was
-- compared with ns.version, which doesn't exist: nil == nil, so it never looked.)
function DA.Version() return ns.Version and ns.Version() or nil end
function DA.Due(looked, now)
    if now == nil or now == "?" then return looked == nil end
    return looked ~= now
end

ns:OnLoad(function(saved) saved.dungeonArt = saved.dungeonArt or {} end)
-- Once a version, after login: look through the game's files.
ns:On("PLAYER_LOGIN", function()
    ns.startUp.Queue("dungeon pictures", "rest", function()
        if not DA.Due(store().ver, DA.Version()) then return end
        pcall(DA.ProbeAll, function(found, of)
            ns:Log("nav", string.format("dungeon pictures in the game's files: %d of %d dungeons", found, of))
        end)
    end, 20)
end)
