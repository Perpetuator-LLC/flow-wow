-------------------------------------------------------------------------------
-- Flow - Calm.lua
-- How often what follows you around looks again (26.53.88): often while something goes on, once a second while nothing does.
--
-- "We don't want to constantly recalculate because that is really bad." The spell choice, the buttons' plan, their pictures and
-- the cooldown row looked four or five times a second all evening, standing at the bank or walking a corridor too: about half
-- of what Flow cost in a dungeon (30 Dec). Out of a fight with no enemy targeted nothing on them changes but by something you
-- do, and the game tells of those. So:
--
--   busy   a fight, an enemy targeted, a cast or channel of yours, buttons being set up, and a while after anything in
--          CA.STIRS happened or a button came to show something else: each at its own pace, as ever
--   still  the rest: all of them once a second, on the same beat, so that they share one plan of the buttons (it's kept
--          for a fifth of a second; each on a second of its own would have had it made again)
--
-- What no event tells of (your mana came back, a cooldown ended, a friend is hurt) shows within that second.
--   ns.perf.SetOnUpdate(frame, fn, ns.calm.Gap(0.25))   -- busy: every 0.25 s; still: on the beat
--   ns.calm.Stir(secs)                                  -- something changed: busy for this long (nil: CA.LINGER)
-------------------------------------------------------------------------------

local _, ns = ...
local CA = {}
ns.calm = CA

CA.STILL = 1      -- seconds between two beats
CA.LINGER = 1     -- seconds everything stays at its own pace after something happened
CA.AFTER = 4      -- and after a fight: you heal, loot and drink then
CA.till = 0       -- busy until this moment, at least
CA.casting = false

function CA.Stir(secs)
    CA.till = math.max(CA.till, GetTime() + (secs or CA.LINGER))
    CA.at = nil
end

-- Pure: is something going on? o: { fight, enemy, casting, setup, till, now }
function CA.BusyAt(o)
    return (o.fight or o.enemy or o.casting or o.setup or o.now < o.till) and true or false
end
-- Now. (The game's clock stands still within a frame: asked once a frame, however many ask.)
local o = {}
function CA.Busy()
    local now = GetTime()
    if CA.at == now then return CA.busy end
    CA.at = now
    o.now, o.till, o.casting, o.fight = now, CA.till, CA.casting, ns.InFight()
    o.enemy = ns.fightOrder.Enemy()
    local PV = ns.buttonPreview
    o.setup = PV.active or PV.setup or ns.ButtonsEditing()
    CA.busy = CA.BusyAt(o)
    return CA.busy
end
-- Pure: how long ago a look must have been to be due when still: before the last beat.
function CA.SinceBeat(now) return now % CA.STILL + 0.001 end
-- For ns.perf.SetOnUpdate's `every`. pace: seconds between looks while busy (a function: asked); still: while not (nil: the
-- beat; a function may give nil).
function CA.Gap(pace, still)
    return function()
        if CA.Busy() then
            if type(pace) == "function" then return pace() end
            return pace
        end
        local s = still
        if type(s) == "function" then s = s() end
        return s or CA.SinceBeat(CA.at)
    end
end

-------------------------------------------------------------------------------
-- What stirs
-------------------------------------------------------------------------------
-- Rare things only: what comes many times a second in a group (somebody's health, your mana) would keep it busy all evening.
CA.STIRS = { "PLAYER_TARGET_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED",
    "MODIFIER_STATE_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UPDATE_STEALTH", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING",
    "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "LOOT_OPENED", "LOOT_CLOSED", "GROUP_ROSTER_UPDATE", "PLAYER_UPDATE_RESTING",
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UPDATE_BINDINGS" }
for _, ev in ipairs(CA.STIRS) do ns:On(ev, function() CA.Stir() end) end
-- Yours alone: another's buffs and casts say nothing of what your buttons show.
CA.MINE = { "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_PET" }
for _, ev in ipairs(CA.MINE) do ns:On(ev, function(unit) if unit == "player" then CA.Stir() end end) end
for ev, on in pairs({ UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_STOP = false, UNIT_SPELLCAST_CHANNEL_STOP = false }) do
    ns:On(ev, function(unit)
        if unit ~= "player" then return end
        CA.casting = on
        CA.Stir()
    end)
end
ns:On("PLAYER_ENTERING_WORLD", function() CA.casting = false end)
ns:On("PLAYER_REGEN_ENABLED", function() CA.Stir(CA.AFTER) end)
-- (A click on a window: a tick of Flow's, a bag. On the world it's how you turn.)
-- foci: ns.UnderMouse's.
function CA.Clicked(foci)
    if not foci[1] or foci[1] == WorldFrame then return false end
    CA.Stir()
    return true
end
ns:On("GLOBAL_MOUSE_UP", function() if not ns.InFight() then CA.Clicked(ns.UnderMouse()) end end)

ns:Register("testAside", "calm", { of = function() return CA end, keep = { "till", "casting", "at", "busy" } })
