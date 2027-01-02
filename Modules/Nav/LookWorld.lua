-------------------------------------------------------------------------------
-- Flow - Nav/LookWorld.lua
-- The button with "Out in the world" does Flow Look too (26.52.106).
--
-- "We already have this like out in the world button that does a lot of the things out in the world for us. And so I don't
-- know if we need a special keybind for a look ... if it could show like as the one of the easy buttons is like the fourth
-- button that I have ... then it could do that automatically, that would be pretty sweet ... we should keep it this way.
-- That way, if the user does want a special key button for it, but they don't really have to do that."
--
-- Flow Look is one more Flow Action (Rotation/Actions.lua): while it looks for something, that button shows it and its key
-- runs the macro (StepPress.lua: SP.COMMAND.look). Its own key works beside it, and with none its small button is put away.
--   When   one is in sight: before crafting and things to use, after looting, skinning, a dead friend, your weapon and a line
--          that's out. It's your target: after a quest's item too (which may be for it). None in sight: after all the rest
--          (a herb in front of you), so none of it waits.
--   Up     with none in sight, only where one may be: a press of its key does the same everywhere (LookNear.lua, 26.53.296).
--   Never  on button 1 (its key is your fights'), in a dungeon with what was set outside (L.Rests), in a fight (the game
--          changes no key there: each button is its own again as one starts), or for a person targeted and marked: done.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.look
if not L then return end

local function db() return ns.db and ns.db.look end
function L.WorldOn() local d = db(); return d == nil or d.notWorld ~= true end
-- The button whose key does Flow Look by "Out in the world": 2 to 4, with a key. nil: none, it's off, or another button has
-- the job "Flow Look's key".
function L.WorldButton()
    local SP, J = ns.stepPress, ns.buttons
    if not (L.WorldOn() and SP and J and J.KeyOf) or L.Host() then return nil end
    local ok, b = pcall(SP.Owner, "world", { type = "look" })
    if not ok or not b or b == 1 then return nil end
    return L.HostKeys(b, J.KeyOf)[1] and b or nil
end
-- The key that runs Flow Look, whichever: its own, that of the button with its job, or the world's.
function L.AnyKey()
    local own = L.KeyNow()
    if own then return own end
    local J = ns.buttons
    local b = L.Host() or L.WorldButton()
    return b and L.HostKeys(b, J and J.KeyOf)[1] or nil
end
function L.WorldWords()
    local b = L.WorldButton()
    if b then return "button " .. b .. " does Flow Look too" end
    return L.WorldOn() and "none that can" or "off"
end

-- Pure: is it the world button's now, and how pressing? f: { looking, macro (it's made), rests, pick (L.PickMob's) }
-- -> "seen" (a live free one in sight), "have" (it's your target), "look" (none yet), or nil
function L.WorldNow(f)
    if not (f.looking and f.macro) or f.rests then return nil end
    local p = f.pick or {}
    if p.how == "none" then return "look" end
    if p.how == "keep" then
        if p.friend and p.marked then return nil end   -- (found and marked: nothing left to press)
        return "have"
    end
    if p.how == "plate" or p.first or p.try then return "seen" end
    return "look"
end
local function step(want)
    return function()
        if not L.WorldButton() then return nil end
        local now = L.WorldNow({ looking = L.HasName(), macro = L.macroOk, rests = L.keyRests, pick = L.lastPick })
        if now ~= want then return nil end
        local pic, words = L.Face()
        -- (26.53.296) away: none of them is near (LookNear.lua). Its key does it as ever, but that alone keeps no button up.
        return { type = "look", icon = pic, label = words, urgent = want ~= "look" or nil, away = want == "look" and L.AwayWords() or nil }
    end
end
ns:Register("action", "look:seen", { order = 35, get = step("seen") })
ns:Register("action", "look:have", { order = 43.5, get = step("have") })
ns:Register("action", "look:look", { order = 71, get = step("look") })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        label = "The button with \"Out in the world\" does Flow Look too",
        note = "(buttons 2 to 4)",
        tip = "While Flow Look looks for someone, that button shows it and its key targets them, as Flow Look's own key does. "
            .. "Looting, gathering, fishing and the rest go on as before. Off: only Flow Look's own key. (Not checked in game yet.)",
        get = function() return L.WorldOn() end,
        set = function(on)
            local d = db()
            if d then d.notWorld = (not on) or nil end
            if not InCombatLockdown() then L.SafeApply() end
        end,
    })
end
