-------------------------------------------------------------------------------
-- Flow - Frames/Corner.lua
-- (26.53.317) "The rectangle becomes the thing that's managing the unit frame ... so the size was off. It said like 184 or something." Width is the
-- bars' alone (26.53.280: a picture stands beside them and never takes from them), and the rectangle in Flow Edit Mode is the whole frame, 240 then.
-- Both are right, so both are said: on the page over the sample, and in the handle's tooltip.
--
-- And the rectangle does manage it: drag its lower right corner and the bars follow, in the numbers the page has. What it comes to is rarely one
-- of the four to click, so the page shows it as your own, to type over.
--
--   CO.Say(L, spec)        words: the bars' size, and the whole frame's. L: a drawing's lay (Draw.lua)
--   CO.To(unit, f, w, h)   the whole frame that large, as near as its choices can be. -> words for the handle
--   CO.Handle(unit, f)     what its move handle needs (ns:MoveHandle's opts.corner)
--
-- One kind has one size: all of your party's frames go along. Its upper left corner stays where it is, unless it's locked to another frame: then
-- it hangs there as it did. Full frames only: a slim one's size is its "Size" (the wheel), and a raid's frames stand in a block. Never in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local C, FW = ns.frameChoices, ns.frameWidths
local CO = {}
ns.frameCorner = CO

CO.SNAP = 6              -- so near to another piece's edge (the screen's units), and it ends there

local function whole(n) return math.floor(n + 0.5) end
function CO.Say(L, spec)
    return string.format("Whole frame %d x %d, bars %d wide, health %d high", whole(L.width), whole(L.high), whole(spec.width), whole(spec.high))
end
-- Pure: the height to choose for a frame that high, all of it. -> it, how it lies then
local out = {}
function CO.High(spec, k, total)
    local f = C.Field("high")
    local own = setmetatable({}, { __index = spec })
    -- (Whole pixels: two heights can come to the same. Then the one it has.)
    local best = spec.high
    local off = math.abs(FW.Lay(spec, k, out).high - total) - 0.01
    for n = f.least, f.most do
        own.high = n
        local d = math.abs(FW.Lay(own, k, out).high - total)
        if d < off then best, off = n, d end
    end
    own.high = best
    return best, FW.Lay(own, k, out)
end
-- The nearest edge of another piece to this one, across (x) or not. Not one of the same kind, nor one that hangs from it: those go along.
function CO.Near(unit, at, across)
    local T = ns.ties
    local mine = { [unit] = true }
    for _, key in ipairs(T.Under(unit)) do mine[key] = true end
    local best, name
    for key, h in pairs(T.pieces) do
        if not mine[key] and C.KindOf(key) ~= C.KindOf(unit) and T.Stands(key) and h.target:IsShown() then
            local d = T.Box(h)
            for _, edge in ipairs(d and { across and d.l or d.b, across and d.r or d.t } or {}) do
                if math.abs(edge - at) <= CO.SNAP and (not best or math.abs(edge - at) < math.abs(best - at)) then best, name = edge, h.opts.tie.name end
            end
        end
    end
    return best, name
end
function CO.To(unit, f, w, h)
    local T, UF, kind = ns.ties, ns.unitFrames, C.KindOf(unit)
    local was, field, d = C.Spec(kind), C.Field("width"), T.Box(T.pieces[unit])
    if not d then return nil end
    local right, name = CO.Near(unit, d.r + (w - f:GetWidth()) * d.s, true)
    local low, name2 = CO.Near(unit, d.b - (h - f:GetHeight()) * d.s, false)
    if right then w = f:GetWidth() + (right - d.r) / d.s end
    if low then h = f:GetHeight() + (d.b - low) / d.s end
    local high, L = CO.High(was, f.draw.k, h)
    local wide = w - L.taken
    wide = math.max(field.least, math.min(field.most, right and math.floor(wide * 100 + 0.5) / 100 or whole(wide)))
    if math.abs(wide - was.width) >= 0.05 or high ~= was.high then
        local x, y = f:GetLeft(), f:GetTop()
        C.Put(kind, "width", wide)
        C.Put(kind, "high", high)
        UF.Shape(kind)
        if not T.Held(unit) then UF.Corner(unit, x, y) end
        T.Apply()
    end
    return string.format("%d wide, %d high%s", whole(wide), high, (name or name2) and " · in line with " .. (name or name2) or "")
end
function CO.Handle(unit, f)
    local kind = C.KindOf(unit)
    return { on = function() return C.Get(kind, "look") == "full" end, tip = "Drag the corner: how wide its bars are, and how high",
        to = function(w, h) return CO.To(unit, f, w, h) end, done = function() C.Changed(kind) end }
end
