-------------------------------------------------------------------------------
-- Flow - Frames/Widths.lua
-- (26.53.280) "As I increase the height, the width of the health bar and things actually gets smaller ... it's because the dimensions include
-- the profile image." A frame's Width is its bars' now: the picture stands beside them, as large as the frame is high, and makes the frame
-- wider, outward. So nothing chosen for the height or the picture makes a bar shorter, or moves it.
--
--   FW.Carry()             once for each character, before the first frame is placed: widths saved while the picture was part of them
--   FW.Lean(p)             how much of a drawing is its picture's: more than 0 at the left, less at the right; nil: a slim one
--   FW.Keep(f, saved)      a frame just placed by its middle: its bars stand where they stood when its place was chosen
--
-- A place belongs to a lean: saved.point[5] (in the frame's own units, as its offsets), or for a frame in its default place the one its
-- default look has (FW.First), unless saved.first says another: that one was there with a look of its own before this version.
-- Ties.lua does the same for what hangs under or over another (T.Skew).
-------------------------------------------------------------------------------

local _, ns = ...
local C, FD = ns.frameChoices, ns.frameDraw
local FW = {}
ns.frameWidths = FW

FW.WAS = { player = 210, target = 210, focus = 180 }      -- what they were at first, picture and all
FW.SHARE = 0.4                                            -- a picture never took more than this of a frame
FW.NEAR = 1                                               -- as good as the default width

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- A frame this wide with its picture, and this high: -> its bars' width, and how large its picture has to stay (nil: as high as the frame)
function FW.Bars(width, high, k)
    local side = math.floor(math.min(high, width * FW.SHARE) * k + 0.001) / k
    return width - side - FD.APART, high > width * FW.SHARE and side or nil
end
-- How far a point of a frame goes for its bars to stand still, as its picture's part goes from `was` to `now`.
function FW.By(point, was, now)
    local left, right = math.max(was, 0) - math.max(now, 0), math.max(-now, 0) - math.max(-was, 0)
    if point:find("LEFT") then return left end
    if point:find("RIGHT") then return right end
    return (left + right) / 2
end

-------------------------------------------------------------------------------
-- The frames
-------------------------------------------------------------------------------
local function lean(L) return L.right and -L.taken or L.taken end
function FW.Lean(p) return p.layout and lean(p.lay) or nil end
local function lay(spec, k, out) return FD.Lay(spec, k, ns.plateSlim.Gap(), out, ns.barParts.Edge(ns.style.Line(), k)) end
FW.Lay = lay
-- The same for a frame with nothing chosen.
function FW.First(kind, k)
    local spec = { kind = kind }
    for _, f in ipairs(C.FIELDS) do spec[f.key] = C.For(kind, f) and C.First(kind, f.key) end
    return spec.picture == "none" and 0 or lean(lay(spec, k))
end
function FW.Keep(f, saved)
    local now = FW.Lean(f.draw)
    if not now then return end
    local at = saved and saved.point
    if at and not at[5] then at[5] = now return end          -- (just put there)
    local was = at and at[5] or saved and saved.first or FW.First(f.kind, f.draw.k)
    if math.abs(now - was) < 0.01 then return end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if not point then return end
    x = x + FW.By(point, was, now)
    f:SetPoint(point, rel, relPoint, x, y)
    if at then saved.point = { point, relPoint, x, y, now } end
end

-- For the diagnostics: each frame's bars, of all of it.
function FW.Line(frames)
    local out = {}
    for _, unit in ipairs(ns.unitFrames.UNITS) do
        local f = frames[unit]
        if f and f.draw.layout then
            local L = f.draw.lay
            out[#out + 1] = string.format("%s %.1f of %.1f%s", unit, L.w, L.width, L.taken > 0 and (L.right and " (picture right)" or " (picture left)") or "")
        end
    end
    return "widths, the bars' of the whole frame's: " .. (#out > 0 and table.concat(out, ", ") or "none")
end

-------------------------------------------------------------------------------
-- Once
-------------------------------------------------------------------------------
-- at(unit, make): where a unit's place and size are kept (UnitFrames.lua).
function FW.Carry(at)
    local d = ns.db and ns.db.screen
    if not d or d.unitFrameWidths then return false end
    d.unitFrameWidths = true
    for _, kind in ipairs(C.KINDS) do
        local key = kind.key
        local spec, first = C.Spec(key), C.First(key, "width")
        local k = ns.barParts.PixelsOf(UIParent) * ns.unitFrames.SizeNow(kind.many and key or kind.units[1])
        local look = type(d.unitFrameLook) == "table" and d.unitFrameLook[key] or nil
        local bars, most = look and C.Fits(C.Field("width"), look.width) and look.width or FW.WAS[key] or first, nil
        if spec.picture ~= "none" then bars, most = FW.Bars(bars, lay(spec, k).high, k) end
        C.Carry(key, math.abs(bars - first) > FW.NEAR and bars or nil, most)
        -- (In its default place with another picture than the default one: it stays where it is.)
        local now = spec.look == "full" and not kind.many and lean(lay(C.Spec(key), k))
        if now and math.abs(now - FW.First(key, k)) > 0.01 then
            for _, unit in ipairs(kind.units) do at(unit, true).first = now end
        end
    end
    return true
end
ns:PerCharacter("screen.unitFrameWidths")
-- (A self-test has nothing to carry over, until it says so.)
ns:Register("testAside", "unit frame widths", {
    take = function()
        local d = ns.db.screen or {}
        local that = { d, d.unitFrameWidths }
        d.unitFrameWidths = true
        return that
    end,
    back = function(that) that[1].unitFrameWidths = that[2] end,
})
