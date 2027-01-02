-------------------------------------------------------------------------------
-- Flow - EditFrames.lua
-- (0.35.1018) Flow Edit Mode stands up every Flow element that can be placed, not the buttons only.
--
-- "Like WoW's Edit Mode, in Flow Edit Mode we need to edit the cooldown timers, the unit frames, the
-- buttons; everything movable and Ctrl+scroll sizable."
--
-- The buttons, the cooldown row, your buffs and Flow Unit Frames have their own handles (ns:MoveHandle with
-- `edit = true`). The rest move with Ctrl + drag on themselves (ns:MakeMovable and the like), and each keeps
-- its place its own way. Registry "editFrame" gives one of those a handle in Flow Edit Mode too:
--   ns:Register("editFrame", key, { name = "Flow Tracker", frame = "FlowTracker" })
-- A drag on the handle moves the frame and then calls the frame's own OnDragStop, so the place is saved
-- where it always was. One that isn't always on the screen says how a made-up one is put there to move it by:
--   home = fn()      (26.53.293) back to its first place: a button on its page
--   sample = fn()    (26.53.290) called as Flow Edit Mode begins and ends (ns.ButtonsEditing() says which)
-- Ctrl + wheel sizes it; that size is kept here (ns.db.editScale[key]).
-------------------------------------------------------------------------------

local _, ns = ...
local EF = { handles = {} }
ns.editFrames = EF

ns:OnLoad(function(db) db.editScale = db.editScale or {} end)

ns:Register("editFrame", "tracker", { name = "Flow Tracker", frame = "FlowTracker", home = function() ns.routeTracker.Home() end })
ns:Register("editFrame", "arrow", { name = "the arrow", frame = "FlowNavArrow", home = function() ns.nav.ArrowHome() end,
    sample = function() ns.arrowSample.Sample() end })    -- (a made-up step when there is none)
ns:Register("editFrame", "meters", { name = "Flow Meters", frame = "FlowMeters", home = function() ns.meters.Home() end,
    sample = function() ns.meters.Update() end })        -- (they stand while it's on: M.Wanted)
-- (0.35.1037) Flow Top Bar: a handle only while it's free (docked at the top or bottom it spans the screen and
-- has nowhere to go) and not locked. Its own OnDragStop saves only a drag it began (self.moving), so that's set
-- first. No size: its height is its own setting (right-click it).
ns:Register("editFrame", "topbar", { name = "Flow Top Bar", frame = "FlowInfoBar", noSize = true, moving = true,
    wanted = function()
        local s = ns.db and ns.db.screen or {}
        return s.infoBarDock == "free" and not s.infoBarLocked
    end })
-- (0.35.1037) Flow Look has a handle of its own (Ctrl, Nav/Look.lua); it stands in Flow Edit Mode too (editAlso)
-- and is selected like the rest: listed here for its pane, its handle kept.
ns:Register("editFrame", "look", { name = "Flow Look", frame = function() return ns.look.Standing() end, own = true,
    sample = function() ns.look.Sample() end, home = function() ns.look.Home() end })   -- (put away: a picture of it, LookSample.lua)

function EF.Saved(key)
    ns.db.editScale = ns.db.editScale or {}
    ns.db.editScale[key] = ns.db.editScale[key] or {}
    return ns.db.editScale[key]
end

-- The frame an entry is for, or nil while it isn't built.
function EF.FrameOf(def)
    if type(def) ~= "table" then return nil end
    if type(def.frame) == "function" then
        local ok, f = pcall(def.frame)
        return ok and type(f) == "table" and f or nil
    end
    return type(def.frame) == "string" and _G[def.frame] or nil
end

-- A handle for each built frame that hasn't one yet. -> how many handles there are.
function EF.Ensure()
    if not ns.MoveHandle then return 0 end   -- (26.51.47: in a fight too: a handle is a plain frame, and stands only where it may move)
    local n = 0
    for key, def in ns:Each("editFrame") do
        local f = EF.FrameOf(def)
        if f and def.own then
            EF.handles[key] = f.handle   -- (its own: nil until that file made it; that of the one that stands, where there are two)
        elseif f and not EF.handles[key] then
            local wanted = def.wanted
            EF.handles[key] = ns:MoveHandle(f, { name = def.name, edit = true, pane = key,
                off = wanted and function() local ok, w = pcall(wanted); return not (ok and w) end or nil,
                wheel = def.wheel or def.noSize and function() return true end or nil,   -- (wheel: sizes something else, 26.53.33)
                save = function() return EF.Saved(key) end,
                -- (Its own save: the frame's own drag-stop keeps the place where it always did.)
                onDone = function()
                    local stop = f:GetScript("OnDragStop")
                    if def.moving then f.moving = true end
                    if stop then pcall(stop, f) end
                end })
        end
        if EF.handles[key] then n = n + 1 end
    end
    return n
end

-- (26.53.290) The made-up ones come as Flow Edit Mode begins and go as it ends, each by itself: one that fails keeps no other away.
function EF.Samples()
    for key, def in ns:Each("editFrame") do
        if def.sample then
            local ok, err = pcall(def.sample)
            if not ok then ns.problems.Note("edit mode", key, ns.problems.Safe(err, ns.problems.Names())) end
        end
    end
    if ns.ButtonsEditing() then EF.Ensure() end          -- (one that was only made now)
end

-- The size you gave a frame here, put back after login.
function EF.ApplySizes()
    for key, def in ns:Each("editFrame") do
        local s = ns.db.editScale and ns.db.editScale[key]
        local f = EF.FrameOf(def)
        if f and s and s.scale and f.SetScale and not def.own and not def.noSize and ns.MovableNow(f) then   -- (26.51.47: a secure one not in a fight)
            pcall(f.SetScale, f, ns.ClampScale(s.scale))
        end
    end
end
ns:On("PLAYER_LOGIN", function() ns.perf.After(3, function() EF.ApplySizes() end, "see") end)

-- (0.35.1037) For the diagnostics ("flow edit mode"): each element, its handle, the size kept here and the size it
-- has now. A size here that differs from the frame's means something else sizes it too (its own setting): a
-- conflict to fix, not to guess at.
-- Pure: does the size kept here differ from the frame's own now (for one Flow sizes)?
function EF.Clash(kept, now, def)
    if not (kept and now) or (def and (def.own or def.noSize)) then return false end
    return math.abs(kept - now) > 0.01
end
function EF.Lines()
    local out = {}
    for key, def in ns:Each("editFrame") do
        local f = EF.FrameOf(def)
        local s = ns.db and ns.db.editScale and ns.db.editScale[key]
        local now = f and f.GetScale and f:GetScale() or nil
        local kept = s and s.scale or nil
        local clash = EF.Clash(kept, now, def)
        out[#out + 1] = string.format("%s: %s, handle %s, size kept %s, now %s%s", key, f and "built" or "not built",
            EF.handles[key] and "yes" or "no", kept and string.format("%.2f", kept) or "none",
            now and string.format("%.2f", now) or "?", clash and "  SIZE CLASH: something else sizes it" or "")
    end
    local P = ns.editPanes
    out[#out + 1] = "selected: " .. tostring(P and P.selected or "?") .. ", in Flow Edit Mode: " .. tostring(ns.FlowEditing and ns.FlowEditing() or false)
    return out
end
