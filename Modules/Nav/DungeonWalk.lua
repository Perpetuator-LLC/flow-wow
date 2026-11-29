-------------------------------------------------------------------------------
-- Flow Dungeon Map, drawn from where you walk (0.35.498).
--
-- "All of the dungeons just say that there's no map ... Can we start just
-- building them as I go in them? Taking the images from the minimap and
-- stitching them together or something?"
--
-- An add-on can't read the minimap's picture (the game hands out no pixels).
-- What it may be able to read is where you stand: UnitPosition, in yards.
-- So while you're in a dungeon Flow keeps every 4-yard square you walk
-- through, per dungeon, for all your characters, and Flow Dungeon Map draws
-- those squares when the game has no picture: the corridors you've been
-- down, more of them each run. Bosses you beat are marked where you stood.
--
-- Whether the game says where you are inside a dungeon on this client isn't
-- known from outside it: every look is counted (said, tries) and printed with
-- the diagnostics, and the window says so in words when nothing came back.
-------------------------------------------------------------------------------

local _, ns = ...
local DM = ns.dungeonMap
if not DM then return end
local A = ns.api
local floor, max, min, ceil, sqrt = math.floor, math.max, math.min, math.ceil, math.sqrt

DM.CELL = 4            -- yards a square
DM.MAX_CELLS = 5000    -- squares kept a dungeon
DM.MAX_MARKS = 40
DM.DOT_MIN, DM.DOT_MAX = 1, 8   -- pixels a square is drawn at
DM.JUMP = 40           -- yards between two looks: more is a teleport, not a walk
DM.TICK = 0.2

ns:OnLoad(function(saved) saved.dungeonTrails = saved.dungeonTrails or {} end)
local function trails() ns.db.dungeonTrails = ns.db.dungeonTrails or {}; return ns.db.dungeonTrails end
DM.Trails = trails

-------------------------------------------------------------------------------
-- Pure parts. north, west: yards, as UnitPosition gives them (x grows to the
-- north, y to the west).
-------------------------------------------------------------------------------
function DM.CellOf(north, west) return floor(north / DM.CELL), floor(west / DM.CELL) end

-- Keeps the square you stand in. true: it's new.
function DM.Walk(trail, north, west)
    local cn, cw = DM.CellOf(north, west)
    local key = cn .. ":" .. cw
    trail.cells = trail.cells or {}
    if trail.cells[key] or (trail.n or 0) >= DM.MAX_CELLS then return false end
    trail.cells[key] = true
    trail.n = (trail.n or 0) + 1
    trail.n0, trail.n1 = min(trail.n0 or cn, cn), max(trail.n1 or cn, cn)
    trail.w0, trail.w1 = min(trail.w0 or cw, cw), max(trail.w1 or cw, cw)
    return true
end

-- From the last look to this one: every square on the way (no gaps when you
-- run fast). A jump (a teleport, a fall through a loading screen): only the end.
function DM.WalkLine(trail, n0, w0, n1, w1)
    local d = sqrt((n1 - n0) ^ 2 + (w1 - w0) ^ 2)
    if d > DM.JUMP then return DM.Walk(trail, n1, w1) and 1 or 0 end
    local steps, new = max(1, ceil(d / (DM.CELL / 2))), 0
    for i = 1, steps do
        local k = i / steps
        if DM.Walk(trail, n0 + (n1 - n0) * k, w0 + (w1 - w0) * k) then new = new + 1 end
    end
    return new
end

-- A named spot (a boss you beat): one each name, moved when it's beaten again.
function DM.Mark(trail, north, west, name)
    trail.marks = trail.marks or {}
    for _, m in ipairs(trail.marks) do
        if m.name == name then m.n, m.w = north, west return false end
    end
    if #trail.marks >= DM.MAX_MARKS then return false end
    trail.marks[#trail.marks + 1] = { n = north, w = west, name = name }
    return true
end

-- How the squares fit the window: { scale (pixels a square), w, h, cols, rows }, nil with none.
function DM.WalkLayout(trail, maxW, maxH)
    if not (trail and (trail.n or 0) > 0 and trail.n0) then return nil end
    local cols, rows = trail.w1 - trail.w0 + 1, trail.n1 - trail.n0 + 1
    local scale = max(DM.DOT_MIN, min(DM.DOT_MAX, min(maxW / cols, maxH / rows)))
    return { scale = scale, w = cols * scale, h = rows * scale, cols = cols, rows = rows }
end

-- Where a square is drawn: pixels from the picture's left and top. North is
-- up, west is left.
function DM.WalkSpot(trail, lay, cn, cw)
    return (trail.w1 - cw) * lay.scale, (trail.n1 - cn) * lay.scale
end

-- The words under the title when the picture is Flow's own.
--   n: squares drawn; tries, said: looks, and how many the game answered
function DM.WalkNote(name, n, tries, said)
    if (n or 0) > 0 then
        return string.format("The game has no map of %s. This is drawn from where you've walked in it (%d squares so far): it fills in as you explore. Skulls: bosses you beat.", tostring(name), n)
    end
    if (tries or 0) > 0 and (said or 0) == 0 then
        return string.format("The game has no map of %s, and inside it the game didn't say where you were, so Flow couldn't draw one.", tostring(name))
    end
    return string.format("The game has no map of %s. Walk into it: Flow draws one from where you walk.", tostring(name))
end

-- Pure: added to the game's own words while Flow has no picture yet.
function DM.WalkHint(tries, said)
    if (tries or 0) > 0 and (said or 0) == 0 then return "Inside it the game didn't say where you were, so Flow couldn't draw it." end
    return "Flow draws it from where you walk in it."
end

-------------------------------------------------------------------------------
-- Where you are, as the game says it
-------------------------------------------------------------------------------
-- north, west (yards), the instance's number; nil when the game doesn't say.
function DM.Where()
    if not UnitPosition then return nil end
    local ok, west, north, _, inst = pcall(UnitPosition, "player")
    if not ok then return nil end
    west, north = A.Safe(west), A.Safe(north)
    if type(west) ~= "number" or type(north) ~= "number" then return nil end
    inst = A.Safe(inst)
    return north, west, type(inst) == "number" and inst or nil
end

local lastName, lastN, lastW
function DM.WalkTick()
    local name = DM.Inside()
    if not name then lastName = nil return end
    local trail = trails()[name]
    if not trail then trail = { n = 0, cells = {}, tries = 0, said = 0 }; trails()[name] = trail end
    if (trail.tries or 0) < 1000000 then trail.tries = (trail.tries or 0) + 1 end
    -- (For a rougher map should the game not say where you are: does it say which way you face?)
    if GetPlayerFacing then
        local okF, face = pcall(GetPlayerFacing)
        if okF and type(A.Safe(face)) == "number" and (trail.faced or 0) < 1000000 then trail.faced = (trail.faced or 0) + 1 end
    end
    local north, west, inst = DM.Where()
    if not north then lastName = nil return end
    if (trail.said or 0) < 1000000 then trail.said = (trail.said or 0) + 1 end
    trail.inst = inst or trail.inst
    if lastName == name and lastN then
        DM.WalkLine(trail, lastN, lastW, north, west)
    else
        DM.Walk(trail, north, west)
        if not trail.marks or #trail.marks == 0 then DM.Mark(trail, north, west, "Where you came in") end
    end
    lastName, lastN, lastW = name, north, west
end

local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < DM.TICK then return end
    acc = 0
    pcall(DM.WalkTick)
end)
-- A boss beaten: marked where you stand. (The event may not exist here.)
pcall(ticker.RegisterEvent, ticker, "ENCOUNTER_END")
function DM.OnEncounterEnd(encName, success)
    if not (success == 1 or success == true) then return false end
    local name = DM.Inside()
    local trail = name and trails()[name]
    local north, west = DM.Where()
    if not (trail and north) then return false end
    DM.Mark(trail, north, west, tostring(encName or "A boss"))
    return true
end
ticker:SetScript("OnEvent", function(_, _, _, encName, _, _, success) pcall(DM.OnEncounterEnd, encName, success) end)

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------
-- Draws a dungeon's walked squares into the window. -> drew, squares
function DM.DrawWalked(f, name)
    f.dots = f.dots or {}
    for _, d in ipairs(f.dots) do d:Hide() end
    f.walk = nil
    local trail = name and trails()[name]
    local lay = DM.WalkLayout(trail, DM.MAX_W, DM.MAX_H)
    if not lay then return false, 0 end
    f.canvas:SetSize(max(lay.w, 1), max(lay.h, 1))
    local size, i = max(lay.scale, 2), 0
    for key in pairs(trail.cells or {}) do
        local cn, cw = key:match("^(-?%d+):(-?%d+)$")
        if cn then
            i = i + 1
            local d = f.dots[i]
            if not d then
                d = f.canvas:CreateTexture(nil, "ARTWORK")
                d:SetColorTexture(0.80, 0.74, 0.56, 1)
                f.dots[i] = d
            end
            local x, y = DM.WalkSpot(trail, lay, tonumber(cn), tonumber(cw))
            d:ClearAllPoints()
            d:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", x, -y)
            d:SetSize(size, size)
            d:Show()
        end
    end
    for j, m in ipairs(trail.marks or {}) do
        local p = DM._Pin and DM._Pin(f, j)
        if p then
            local cn, cw = DM.CellOf(m.n, m.w)
            local x, y = DM.WalkSpot(trail, lay, cn, cw)
            p:ClearAllPoints()
            p:SetPoint("CENTER", f.canvas, "TOPLEFT", x, -y)
            p.boss = m.name
            p:Show()
        end
    end
    f.walk = { name = name, trail = trail, lay = lay, drawn = trail.n }
    return true, i
end

-- You, on Flow's own picture; and the picture again when you've walked more of it.
function DM.PlaceMeWalked(f)
    local w = f.walk
    if not w then return false end
    local inName = DM.Inside()
    if inName ~= w.name then f.me:Hide() return false end
    if (w.trail.n or 0) ~= w.drawn then
        local ok, drew = pcall(DM.DrawWalked, f, w.name)
        if not (ok and drew) then return false end
        w = f.walk
    end
    local north, west = DM.Where()
    if not north then f.me:Hide() return false end
    local cn, cw = DM.CellOf(north, west)
    local x, y = DM.WalkSpot(w.trail, w.lay, cn, cw)
    f.me:ClearAllPoints()
    f.me:SetPoint("CENTER", f.canvas, "TOPLEFT", x, -y)
    f.me:Show()
    return true
end

-- /flow dungeonmap forget <name>: start a dungeon's picture again.
function DM.ForgetWalked(name)
    if not (name and trails()[name]) then return false end
    trails()[name] = nil
    return true
end

function DM.WalkLines()
    local out, names = {}, {}
    for n in pairs(trails()) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do
        local t = trails()[n]
        out[#out + 1] = string.format("  walked: %s: %d square(s), %d mark(s); the game said where you were in %d of %d look(s), which way you faced in %d; instance %s",
            n, t.n or 0, #(t.marks or {}), t.said or 0, t.tries or 0, t.faced or 0, tostring(t.inst))
    end
    if #names == 0 then out[#out + 1] = "  walked: no dungeon yet (Flow keeps where you walk inside one, to draw it)" end
    return out
end
