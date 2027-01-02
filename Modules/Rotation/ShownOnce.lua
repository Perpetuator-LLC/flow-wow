-------------------------------------------------------------------------------
-- Flow - Rotation/ShownOnce.lua
-- (26.53.315) One spell, one picture: what stands on a button's key isn't shown a second time on a press.
--
-- "Now I have War Stomp twice, and then many of the times I will have multiple fairy fires that I can cast here. And I
-- just am a little confused on why." Each spell has one press of its own, and the plan keeps it there (ButtonPlan.lua).
-- But what's wanted now comes to a key for the moment, and its own press keeps casting it, so that your fingers find it
-- where it always is. That's four ways to see one spell twice, all out of a fight:
--   Flow's pick on button 1's key (Faerie Fire) and its press (Ctrl + the same key);
--   a buff that's off, or the one that comes off next, on the Buffs button's key, and its press;
--   a key with nothing of its own, lent its first press's spell (War Stomp, as you leave a form);
--   and one in a fight: the small picture in button 1's corner (what Flow advises and the key can't do), of a spell that
--   stands on another of Flow's buttons.
-- So the key shows it, and its press keeps its place as an empty one does, faint (EmptyPress.lua). The press still casts
-- it: hold the modifier and its picture is back, and its tooltip says why it's faint. A press you gave a spell yourself
-- always shows it. The corner picture is only for what no button of Flow's has; the rest gets the sparks (FightMark.lua).
--
-- Every painter ends in ns.PaintPower(face, step), which notes what each face stands for (PressFace.lua: face.faceId), so
-- the rule is here once, for all four buttons. Pictures only: the same in a fight, and never what a press casts.
-------------------------------------------------------------------------------

local _, ns = ...
local SO = {}
ns.shownOnce = SO

SO.TICK = 0.2
SO.SLOTS = { "key", "shift", "ctrl", "alt", "more" }

-- Pure: the presses whose picture is put away. cells: { { b, slot, id } }, every face on the screen with something on it,
-- by button and press; held: the modifier held; isYours(b, slot): you gave that press its spell (asked only of what stands
-- there twice). -> { ["4:alt"] = the button whose key or press shows it }
function SO.Doubles(cells, held, isYours)
    local out, n, at, mine = {}, {}, {}, {}
    for _, c in ipairs(cells) do n[c.id] = (n[c.id] or 0) + 1 end
    for _, c in ipairs(cells) do if c.slot == "key" and not at[c.id] then at[c.id] = c.b end end
    for _, c in ipairs(cells) do
        if c.slot ~= "key" and n[c.id] > 1 and isYours and isYours(c.b, c.slot) then
            mine[c] = true
            at[c.id] = at[c.id] or c.b
        end
    end
    for _, c in ipairs(cells) do
        if c.slot ~= "key" and not mine[c] then
            if not at[c.id] then at[c.id] = c.b
            elseif c.slot ~= held then out[c.b .. ":" .. c.slot] = at[c.id] end
        end
    end
    return out
end

local function visible(f) return f.IsVisible and f:IsVisible() and true or false end
local function yours(b, slot)
    local P = ns.buttonPins
    local ok, pin = pcall(P.Now, b, slot, InCombatLockdown() and true or false)
    return ok and pin ~= nil
end
-- Every face on the screen and what it stands for. faces: FM.Faces().
function SO.Cells(faces)
    local out = {}
    for b = 1, 4 do
        for _, slot in ipairs(SO.SLOTS) do
            local f = faces[b .. ":" .. slot]
            if f and f.faceId and not f.flowNone and visible(f) then
                out[#out + 1] = { b = b, slot = slot, id = f.faceId }
            end
        end
    end
    return out
end
-- The face that shows a spell or item now: { b, slot, spell }, or nil.
function SO.CellOf(id)
    if id == nil then return nil end
    for _, c in ipairs(SO.Cells(ns.fightMark.Faces())) do
        if c.id == id and not SO.now[c.b .. ":" .. c.slot] then return { b = c.b, slot = c.slot, spell = id } end
    end
    return nil
end

SO.now = {}
function SO.Is(b, slot) return SO.now[tostring(b) .. ":" .. tostring(slot)] ~= nil end
function SO.Paint(held)
    local faces = ns.fightMark.Faces()
    local now = SO.Doubles(SO.Cells(faces), held, yours)
    SO.now = now
    for id, f in pairs(faces) do
        if not id:find(":key", 1, true) then ns.emptyPress.Twice(f, now[id]) end
    end
end

-- A put-away face keeps quiet: no time left, no sweep and no bar over an empty place. What it stands for is still noted.
do
    local paint = ns.PaintStatus
    function ns.PaintStatus(tex, timer, s, now, cd)
        local f = tex and tex.GetParent and tex:GetParent()
        if f and f.flowTwice then
            f.faceSpell, f.faceId = nil, type(s) == "table" and (s.spell or s.item) or nil
            return
        end
        return paint(tex, timer, s, now, cd)
    end
end

-- Pure: the line under a put-away press's tooltip. on: the button that shows it.
function SO.Words(on) return string.format("It's on button %d now, so this icon is faint: one spell, one picture. Pressing it still casts it.", on) end

local function look() SO.Paint(ns.heldRing.Mod()) end
ns.perf.SetOnUpdate(CreateFrame("Frame"), function()
    local ok, err = pcall(look)
    if not ok and ns.problems then ns.problems.Note("lua", "ShownOnce.lua", tostring(err)) end
end, ns.calm.Gap(SO.TICK))
ns:On("MODIFIER_STATE_CHANGED", function() pcall(look) end)
ns:Register("testAside", "shown once", { of = function() return SO end, empty = { "now" } })

function SO.Lines()
    local parts = {}
    for id, b in pairs(SO.now) do
        local f = ns.fightMark.Faces()[id]
        parts[#parts + 1] = string.format("%s (%s, shown on button %d)", id, tostring(f and f.faceId), b)
    end
    table.sort(parts)
    return { "presses whose picture is put away, as a key shows the same: " .. (#parts > 0 and table.concat(parts, ", ") or "none now") }
end
