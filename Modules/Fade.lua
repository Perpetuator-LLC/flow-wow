local _, ns = ...

-------------------------------------------------------------------------------
-- Fade (0.35.1002): the one way Flow puts a game frame out of the way while a
-- Flow piece stands in for it (Flow Top Bar's strips for the XP and reputation
-- bars, its bag item for the bag buttons). A faded frame is see-through and
-- not clickable; it is never hidden, moved or reparented, and it changes only
-- out of a fight (a change asked for in one waits for the fight to end). Each
-- is put back exactly as it was (its own alpha and mouse) once nothing asks.
-- (0.35.1009: the file had been committed empty, so nothing ever faded.)
-------------------------------------------------------------------------------
local F = {}
ns.fade = F

local askers = {}   -- key -> { names = { "FrameName", ... }, on = bool }
local changed = {}  -- frame name -> { alpha = n, mouse = bool }
local waiting = false

-- Pure: what to do with one frame. -> "fade", "restore" or nil (leave it).
function F.Step(wanted, faded)
    if wanted and not faded then return "fade" end
    if faded and not wanted then return "restore" end
    return nil
end

-- Pure: does any asker want this frame faded?
function F.Wanted(list, name)
    for _, a in pairs(list) do
        if a.on then
            for _, n in ipairs(a.names or {}) do if n == name then return true end end
        end
    end
    return false
end

-- The frames Flow has faded now (for the tests and the diagnostics).
function F.Changed()
    local out = {}
    for n in pairs(changed) do out[#out + 1] = n end
    table.sort(out)
    return out
end

local function mouseOf(fr)
    local ok, on = pcall(fr.IsMouseEnabled, fr)
    return ok and on and true or false
end

local function apply()
    if InCombatLockdown() then waiting = true; return end
    waiting = false
    local names = {}
    for _, a in pairs(askers) do for _, n in ipairs(a.names or {}) do names[n] = true end end
    for n in pairs(changed) do names[n] = true end
    for n in pairs(names) do
        local fr = _G[n]
        local step = F.Step(F.Wanted(askers, n), changed[n] ~= nil)
        if fr and type(fr) == "table" and fr.SetAlpha then
            if step == "fade" then
                changed[n] = { alpha = fr:GetAlpha(), mouse = mouseOf(fr) }
                fr:SetAlpha(0)
                pcall(fr.EnableMouse, fr, false)
            elseif step == "restore" then
                local was = changed[n]
                changed[n] = nil
                fr:SetAlpha(was.alpha or 1)
                if was.mouse then pcall(fr.EnableMouse, fr, true) end
            end
        elseif step == "restore" then
            changed[n] = nil
        end
    end
    -- An asker that wants nothing faded any more is forgotten.
    for k, a in pairs(askers) do if not a.on then askers[k] = nil end end
end

-- key: who asks (one per feature); names: the game frames' global names; on: fade them or not.
function F.Set(key, names, on)
    askers[key] = { names = names or {}, on = on and true or false }
    apply()
    return not waiting
end

ns:On("PLAYER_REGEN_ENABLED", function() if waiting then apply() end end)
