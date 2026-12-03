-------------------------------------------------------------------------------
-- Flow - Nav/MapTiles.lua
-- Can Flow draw the minimap's own pictures of the land? A question asked of
-- the game (0.35.633).
--
-- "Can't we also show richer zone maps, because we have like what the mini
-- map shows, which is a really high quality map?" The minimap is drawn from
-- square tiles of the world, 533 1/3 yards a side, kept in the game's files
-- (World\Minimaps\<continent>\mapX_Y). An add-on can't list the game's
-- files, but it can ask for one by name and see whether a picture came back.
-- If they load, Flow can lay them under the world map (or a zone map of its
-- own). Nothing is drawn yet: this only asks, once a session, for the tile
-- under you, and says what the game answered in the diagnostics.
-------------------------------------------------------------------------------

local _, ns = ...
local MT = {}
ns.mapTiles = MT

MT.TILE = 1600 / 3   -- yards a side
MT.FOLDERS = { [0] = "Azeroth", [1] = "Kalimdor" }

-- Pure: the tile under a world spot. -> column, row (each 0..63)
-- (The world's tiles count from its north-west corner: columns go east as
-- the game's y gets smaller, rows go south as its x gets smaller.)
function MT.TileOf(wx, wy)
    return math.floor(32 - wy / MT.TILE), math.floor(32 - wx / MT.TILE)
end

-- Pure: the names to try for a tile, the usual first.
function MT.Names(folder, col, row)
    return {
        string.format("World\\Minimaps\\%s\\map%d_%d", folder, col, row),
        string.format("World\\Minimaps\\%s\\map%d_%d", folder, row, col),
        string.format("World\\Minimaps\\%s\\map%02d_%02d", folder, col, row),
    }
end

MT.result = nil   -- { tried = { { name, fileID or false } }, at = where }
local probe
function MT.Ask()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    if not p then return nil, "where you are isn't known" end
    local folder = MT.FOLDERS[p.cont]
    if not folder then return nil, "not on Kalimdor or the Eastern Kingdoms (continent " .. tostring(p.cont) .. ")" end
    probe = probe or UIParent:CreateTexture(nil, "BACKGROUND")
    probe:Hide()
    local col, row = MT.TileOf(p.wx, p.wy)
    local tried = {}
    for _, name in ipairs(MT.Names(folder, col, row)) do
        local okS, set = pcall(probe.SetTexture, probe, name)
        local okF, id = pcall(probe.GetTextureFileID, probe)
        tried[#tried + 1] = { name = name, set = okS and set, id = okF and id or nil }
    end
    probe:SetTexture(nil)
    MT.result = { tried = tried, col = col, row = row, folder = folder }
    return MT.result
end

-- Pure: the words for what the game said.
function MT.Line(r, why)
    if not r then return "Flow: minimap tiles: not asked (" .. tostring(why or "not yet") .. ")" end
    local parts, any = {}, false
    for _, t in ipairs(r.tried) do
        if t.id then any = true end
        parts[#parts + 1] = string.format("%s -> %s", t.name, t.id and ("picture " .. tostring(t.id)) or ("none (set said " .. tostring(t.set) .. ")"))
    end
    return string.format("Flow: minimap tiles: %s. The tile under you (%s, %d, %d): %s",
        any and "the game gives them to add-ons: richer maps can be drawn" or "the game gave no picture for any name tried",
        r.folder, r.col, r.row, table.concat(parts, "; "))
end

function MT.Lines()
    local r, why = MT.result, nil
    if not r then
        local ok, res, w = pcall(MT.Ask)
        if ok then r, why = res, w else why = tostring(res) end
    end
    return { MT.Line(r, why) }
end
