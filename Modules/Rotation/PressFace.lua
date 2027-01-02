-------------------------------------------------------------------------------
-- Flow - Rotation/PressFace.lua
-- (0.35.992) One face for every press: each button's own picture (its key) and each small icon beside
-- it (Shift, Ctrl, Alt, Ctrl + Shift), buttons 1 to 4.
--
-- "We have this really cool timer ... it's counting down whatever is the most restrictive thing
-- preventing me from casting; when it gets to 0 I can cast. It works on all the sub-buttons and on
-- button 1, but button 2's key itself does not show it, and I don't think button 3 or 4 show it,
-- though their modifier buttons do. Then we have swing timers, and the cast bar the game shows on its
-- own action bars while you're casting. I'd love all those showing too."
--
-- The parts of a face (PF.PARTS), the same on every one:
--   picture   the spell or item
--   timer     the time left on its cooldown (Flow's number, or the game's own in a fight)
--   sweep     the game's cooldown sweep
--   power     the bar of what it's waiting for: mana, rage or energy against its cost (PowerBar.lua)
--   cast      your cast's progress along its bottom edge (CastEdge.lua), on the faces that hold the
--             spell being cast, as the game draws it on its own action buttons
--   sparks    "press this now, it will cast" (Fuse.lua, placed by FightMark.lua)
--   swing     (0.35.1044) a thin line along its top edge filling until your next swing (SwingEdge.lua)
--   queue     (26.53.62) the small icon of the spell the game casts next, at the cast bar's end (SpellQueue.lua)
-- The faces were built by four files (Display.lua, BuffButton.lua, CareKeys.lua, ExtraButton.lua), each
-- with the parts it happened to have. This file doesn't rebuild them: it names the parts, makes the ones
-- a face lacks ahead of a fight (a secure button's can't be made in one), and records what each shows
-- (frame.faceSpell) so the cast bar knows where to go. A self-test fails on a face without a part.
--
-- (0.35.1044) The swing timer is a part too. 0.35.992 left it out (one weapon, the same line on every face);
-- the maintainer asked for it again, so it's on every face with a tick to turn it off (SwingEdge.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local PF = {}
ns.pressFace = PF

PF.PARTS = { "picture", "timer", "sweep", "power", "cast", "sparks", "swing", "queue" }
PF.EVERY = 2   -- seconds between looks for a face that lacks a part (out of a fight)

-- Every face: { ["2:key"] = frame, ["1:shift"] = frame, ... } (FightMark.lua keeps the list).
function PF.Faces()
    local FM = ns.fightMark
    return FM and FM.Faces and FM.Faces() or {}
end
-- Pure-ish: a face's parts as they are (nil: it lacks it). bars: CastEdge's { [frame] = bar }.
function PF.PartsOf(frame, bars)
    if not frame then return {} end
    return {
        picture = frame.tex or frame.icon,
        timer = frame.timer,
        sweep = frame.cd or frame.sweep,
        power = frame.flowPower,
        cast = bars and bars[frame] or nil,
        sparks = frame.fuse,
        swing = frame.flowSwing,
        queue = frame.flowQueue,
    }
end
-- Pure: the parts a face lacks. -> { "power", ... }
function PF.Missing(parts)
    local out = {}
    for _, name in ipairs(PF.PARTS) do
        if not (parts and parts[name]) then out[#out + 1] = name end
    end
    return out
end
-- Makes the parts a face lacks that can be made here (the bar of what it waits for, the cast bar, the
-- sparks). Out of a fight only. -> what it still lacks
function PF.Ensure(frame)
    local CE, F, SW, SQ = ns.castEdge, ns.fuse, ns.swingEdge, ns.spellQueue
    if not frame then return PF.PARTS end
    if not InCombatLockdown() then
        if ns.EnsurePower and not frame.flowPower then pcall(ns.EnsurePower, frame) end
        if CE and CE.BarFor and not CE._bars[frame] then pcall(CE.BarFor, frame) end
        if F and F.Ensure and not frame.fuse then pcall(F.Ensure, frame) end
        if SW and SW.LineFor and not frame.flowSwing then pcall(SW.LineFor, frame) end
        if SQ and not frame.flowQueue then pcall(SQ.MarkFor, frame) end
    end
    return PF.Missing(PF.PartsOf(frame, CE and CE._bars))
end
-- Every face, made whole. -> how many faces, { [id] = { missing... } } for the ones still lacking something
function PF.EnsureAll()
    local n, lacking = 0, {}
    for id, frame in pairs(PF.Faces()) do
        n = n + 1
        local miss = PF.Ensure(frame)
        if #miss > 0 then lacking[id] = miss end
    end
    PF.count, PF.lacking = n, lacking
    return n, lacking
end

-- What each face shows: every painter ends in ns.PaintPower(host, step) (the small icons through
-- ns.PaintStatus, the keys themselves), so that's where it's noted.
do
    local paint = ns.PaintPower
    if paint then
        function ns.PaintPower(host, s)
            if host then
                local step = type(s) == "table" and s or nil
                host.faceSpell, host.faceId = step and step.spell or nil, step and (step.spell or step.item) or nil   -- (faceId: ShownOnce.lua)
            end
            return paint(host, s)
        end
    end
end

if ns.perf and ns.perf.NewTicker then
    ns.perf.NewTicker(PF.EVERY, function()
        if InCombatLockdown() then return end
        local ok, n, lacking = pcall(PF.EnsureAll)
        if not ok then return end
        -- A face that can't be made whole is a fault of ours: once each, in Flow Problems.
        for id, miss in pairs(n > 0 and lacking or {}) do
            if ns.problems and ns.problems.Note then
                pcall(ns.problems.Note, "press", "face " .. id, "this press's face has no " .. table.concat(miss, ", "))
            end
        end
    end)
end

function PF.Lines()
    local n, lacking = PF.count or 0, PF.lacking or {}
    local parts = {}
    for id, miss in pairs(lacking) do parts[#parts + 1] = id .. " lacks " .. table.concat(miss, "/") end
    table.sort(parts)
    local out = { string.format("press faces: %d (each: %s); %s", n, table.concat(PF.PARTS, ", "),
        #parts > 0 and table.concat(parts, "; ") or "every one whole") }
    -- (0.35.1044) The sparks on a small icon: their size and layer were guessed (0.35.992). Each face's size, the
    -- sparks' scale, and their level against the face's own, so a look at one line says whether they sit on top.
    local sizes = {}
    for id, frame in pairs(PF.Faces()) do
        local fu = frame and frame.fuse
        if fu and frame.GetWidth then
            local okW, w = pcall(frame.GetWidth, frame)
            local okL, lv = pcall(function() return fu:GetFrameLevel() - frame:GetFrameLevel() end)
            local okS, sc = pcall(fu.GetScale, fu)
            sizes[#sizes + 1] = string.format("%s %dpx x%.2f %+d", id, okW and math.floor((w or 0) + 0.5) or -1, okS and sc or -1, okL and lv or 0)
        end
    end
    table.sort(sizes)
    if #sizes > 0 then out[#out + 1] = "  sparks (face size, scale, level over the face): " .. table.concat(sizes, "; ") end
    return out
end
