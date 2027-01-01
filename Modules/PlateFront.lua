-------------------------------------------------------------------------------
-- Flow - PlateFront.lua
-- Which nameplate lies on top: "sometimes I need to see that one is casting and click that one quickly to interrupt."
--
--   your target, over whoever casts, over the one under your mouse, over all the others as the game has them (the nearest on top)
--
-- Only Flow's own drawing is raised: its level within the game's nameplates, never above the game's windows. Which of two that overlap a click
-- picks is the game's to say; kept apart (PlateApart.lua) they don't.
--
-- One that casts isn't faded either. The game draws every nameplate but your target's at about half; Flow fades nobody by itself.
--
-- WORK: when the target changes, a cast begins or ends, or the mouse meets another one. Nothing in between, and nothing for the rest.
-------------------------------------------------------------------------------

local _, ns = ...
local O = ns.plateOwn
local FR = { over = nil, turn = 0 }
ns.plateFront = FR

FR.LEVELS = { 2000, 4000, 6000 }      -- under the mouse, casting, your target
FR.BAND, FR.TURNS = 30, 60             -- how many levels one drawing takes; each raised later lies over the ones before, none between another's lines
FR.UP = 6                              -- a drawing's own, over its nameplate (PlateOwn.lua, record)

-- Pure. -> 0: where the game has it, else one of FR.LEVELS' places
function FR.Rank(target, casts, mouse) return target and 3 or casts and 2 or mouse and 1 or 0 end
-- Pure: may a cast of this kind bring it forward? (Enemies' only.)
function FR.Counts(kind) return kind == "mob" or kind == "foe" end

local function low(rec) return (tonumber(ns.api.Safe(rec.plate:GetFrameLevel())) or 0) + FR.UP end
local function bright(rec, on)
    if (rec.f.lit or false) == on then return end
    rec.f.lit = on
    if rec.f.SetIgnoreParentAlpha then rec.f:SetIgnoreParentAlpha(on) end
    if on and rec.f.bar then rec.f.bar:SetAlpha(1) end          -- (its threat line sets its own, PlateThreatBar.lua: with the next look at the threat)
end
function FR.Put(rec)
    local f = rec.f
    local casts = f.has.casting and FR.Counts(rec.kind) or false
    bright(rec, casts)
    local rank = FR.Rank(f.target, casts, FR.over == rec)
    if (rec.rank or 0) == rank then return end
    rec.rank = rank
    if rank == 0 then ns.windows.SetBase(f, low(rec)) return end
    FR.turn = (FR.turn + 1) % FR.TURNS
    ns.windows.SetBase(f, FR.LEVELS[rank] + FR.turn * FR.BAND)         -- (its bars and words with it)
end
-- Given back to the game: as it began.
function FR.Back(rec)
    if FR.over == rec then FR.over = nil end
    bright(rec, false)
    if (rec.rank or 0) ~= 0 then rec.rank = 0; ns.windows.SetBase(rec.f, low(rec)) end
end
-- The mouse is on this one now (nil: on nobody Flow draws).
function FR.Mouse(rec)
    local was = FR.over
    if was == rec then return end
    FR.over = rec
    if was and O._mine[was.plate] == was then FR.Put(was) end
    if rec then FR.Put(rec) end
end
ns:On("UPDATE_MOUSEOVER_UNIT", function()
    if next(O._mine) == nil then return end
    local plate = O.PlateOf("mouseover")
    O.Extra("front", FR.Mouse, plate and O._mine[plate] or nil)
end)
ns:Register("testAside", "nameplates in front", { of = function() return FR end, keep = { "over", "turn" }, start = function(t) t.over, t.turn = nil, 0 end })
