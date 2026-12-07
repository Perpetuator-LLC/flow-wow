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
DA.FLOORS = 6            -- floors tried per name
DA.PER_TICK = 3          -- dungeons tried per moment (about 30 files each), so a login never stutters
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
    local m = { name = found.name, w = DA.W, h = DA.H, tileW = DA.TILE, tileH = DA.TILE, textures = {}, bosses = {}, floors = {}, art = true }
    for t = 1, DA.TILES do m.textures[t] = DA.Path(found.base, floor, t) end
    for i, fl in ipairs(found.floors or {}) do m.floors[i] = { map = "art:" .. fl, name = "Floor " .. fl } end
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
        if okI then id = ns.api and ns.api.Safe and ns.api.Safe(v) or v end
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

-- One dungeon: the first name whose picture loads, its floors and tiles.
-- -> { name, base, floors = { n... }, tiles, form } or { name, none = true, tried }
function DA.ProbeOne(name)
    local rule = DA.Calibrate()
    if not rule then return nil end
    local tried = 0
    for _, base in ipairs(DA.Bases(name)) do
        local floors = {}
        for fl = 1, DA.FLOORS do
            tried = tried + 1
            if DA.Loaded(rule, read(DA.Path(base, fl, 1))) then floors[#floors + 1] = fl end
        end
        if #floors > 0 then
            local tiles = 0
            for t = 1, DA.TILES do if DA.Loaded(rule, read(DA.Path(base, floors[1], t))) then tiles = tiles + 1 end end
            return { name = name, base = base, floors = floors, tiles = tiles, form = "floors" }
        end
        tried = tried + 1
        if DA.Loaded(rule, read(DA.Path(base, nil, 1))) then
            local tiles = 0
            for t = 1, DA.TILES do if DA.Loaded(rule, read(DA.Path(base, nil, t))) then tiles = tiles + 1 end end
            return { name = name, base = base, floors = {}, tiles = tiles, form = "flat" }
        end
    end
    return { name = name, none = true, tried = tried }
end

-- Every dungeon Flow knows by name, a few at a time. done(n found, n tried) when finished.
function DA.ProbeAll(done)
    local DM = ns.dungeonMap
    local names = DM and DM.AllNames and DM.AllNames() or {}
    if not DA.Calibrate() then
        store().ver, store().rule = DA.Version(), "can't tell"
        if done then done(0, 0) end
        return
    end
    local i, found = 0, 0
    local function step()
        for _ = 1, DA.PER_TICK do
            i = i + 1
            local name = names[i]
            if not name then
                local s = store()
                s.ver, s.rule, s.at = DA.Version(), DA.rule, time()
                if done then done(found, #names) end
                return
            end
            local ok, r = pcall(DA.ProbeOne, name)
            if ok and r then
                store().found = store().found or {}
                store().found[name] = (not r.none) and r or nil
                if not r.none then found = found + 1 end
            end
        end
        C_Timer.After(0.1, step)
    end
    step()
end

-- The picture found for a dungeon, as Flow Dungeon Map draws one (nil: none).
function DA.ArtFor(name, floor)
    local f = store().found
    return DA.MapOf(f and f[name], floor)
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
        out[#out + 1] = string.format("    %s: %s, %s, %d of %d tiles", n, f.base,
            #(f.floors or {}) > 0 and ("floors " .. table.concat(f.floors, ",")) or "one floor", f.tiles or 0, DA.TILES)
    end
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
    C_Timer.After(20, function()
        if not DA.Due(store().ver, DA.Version()) then return end
        pcall(DA.ProbeAll, function(found, of)
            ns:Log("nav", string.format("dungeon pictures in the game's files: %d of %d dungeons", found, of))
        end)
    end)
end)
