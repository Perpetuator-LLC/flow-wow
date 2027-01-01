-------------------------------------------------------------------------------
-- Flow - Frames/Squeeze.lua
-- (26.53.250) A cast bar inside a unit frame. The frame has one height, always: while nobody casts, health and power fill all of it; as a cast
-- begins they shrink and the bar comes in under them; a little after it's over they grow again. Nothing outside of the frame moves, and no
-- room is kept empty under it.
--
-- Where all of it stands is Draw.lua's (FD.Lay, by `squeeze`: 0 at rest, 1 with the whole cast bar). Here is how it goes from one to the
-- other. Only Flow's own bars change size, never the button they lie on, so it works in a fight.
--
--   ns.frameSqueeze.Now(f)      how far it is now, for the layout; a cast that began or ended sets it going
--   ns.frameSqueeze.Settle(f)   there at once (somebody else stands there now)
-------------------------------------------------------------------------------

local _, ns = ...
local SQ = { going = {} }
ns.frameSqueeze = SQ

SQ.SECS = 0.12          -- from one to the other
SQ.HOLD = 0.5           -- so long after a cast it stays: several short ones in a row don't make it twitch

-- Pure: one step. s: as it is; casting; rest: seconds since the cast ended; dt. -> as it is then
function SQ.Step(s, casting, rest, dt)
    if casting then return math.min(1, s + dt / SQ.SECS) end
    if rest < SQ.HOLD then return s end
    return math.max(0, s - dt / SQ.SECS)
end
local function inside(f) return f.layout and f.spec and f.spec.cast == "in" or false end
local function goal(f) return f.has.casting and 1 or 0 end

local driver
-- Every one that isn't where it should be. One whose drawing errors is left where it belongs, and the others go on.
function SQ.Run(dt)
    for f, rest in pairs(SQ.going) do
        local casting = f.has.casting or false
        rest = casting and 0 or rest + dt
        SQ.going[f] = rest
        local was = f.has.squeeze or 0
        local s = f:IsVisible() and inside(f) and SQ.Step(was, casting, rest, dt) or goal(f)
        f.has.squeeze = s
        if s == goal(f) then SQ.going[f] = nil end
        if s ~= was then
            local ok, err = pcall(ns.plateSlim.Place, f)
            if not ok then
                -- (No more gliding, for any: there at once. One that can't be drawn so either is broken itself.)
                SQ.going[f] = nil
                f.has.squeeze = goal(f)
                ns.frameBack.ExtraFailed("glide", err)
                ok, err = pcall(ns.plateSlim.Place, f)
                if not ok then if f.slip then f.slip(err) else error(err, 0) end end
            end
        end
    end
    if driver and next(SQ.going) == nil then driver:Hide() end
end
function SQ.Now(f)
    local has = f.has
    if not inside(f) then has.squeeze, SQ.going[f] = nil, nil return 0 end
    if has.squeeze == nil or ns.frameBack.Down("glide") then has.squeeze = goal(f) end
    if has.squeeze ~= goal(f) and not SQ.going[f] then
        SQ.going[f] = 0
        if not driver then
            driver = CreateFrame("Frame")
            driver:Hide()
            ns.perf.SetOnUpdate(driver, function(_, dt) SQ.Run(dt) end)
        end
        driver:Show()
    end
    return has.squeeze
end
function SQ.Settle(f)
    if not inside(f) or f.has.squeeze == goal(f) then return end
    f.has.squeeze, SQ.going[f] = goal(f), nil
    ns.plateSlim.Place(f)
end
