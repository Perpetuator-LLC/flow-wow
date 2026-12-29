-------------------------------------------------------------------------------
-- Flow - Rotation/StepPress.lua
-- Whose step it is, and what a key does for it: one rule and one way for buttons 1 to 4 (26.52.54).
--
-- "I moved my fourth button, F, to cast for fishing ... out in the world. I hit that, and then after it casts,
-- button 1 is what I have to hit to reel it in ... I'd expect all of those to move with the out in the world
-- option that is assigned to button 4. It should be part of wherever that is."
--
-- Until then only a spell or an item went to the button with "Out in the world"; what the key itself does (the
-- game's Interact: reel in, gather, loot; Sit/Stand; a click on one of the game's or Flow's buttons; clearing
-- your target) stayed on button 1, though the game lets any key do it out of a fight. Now:
--
--   whose: every Flow Action (Actions.lua) goes to the button with its job: "Out in the world", or the job its
--     registration names (job = "rest": the campfire). SP.Owner says which: with the job on several buttons the
--     first of them with a key, always the same one; with it on none, button 1.
--   what: SP.Attrs is what the secure button is set to, SP.Command the game command its key runs instead of a
--     click, SP.Bind the binding. Cast.lua, BuffButton.lua and ExtraButton.lua all go through these. A key can't be
--     changed in a fight, so each button goes back to a click as one starts (PLAYER_REGEN_DISABLED).
-------------------------------------------------------------------------------

local _, ns = ...
local SP = {}
ns.stepPress = SP

-- The game command a key runs for a step, instead of clicking its button.
-- (look, 26.52.106: Flow Look's macro. A secure button can't run a macro on Forever; a key bound to one can.)
SP.COMMAND = { interact = "INTERACTTARGET", sit = "SITORSTAND", look = "MACRO Flow Look" }
-- Steps only a key can do: a click of the mouse on the button does nothing. (wait: stay sitting, a press does nothing.)
SP.KEY_ONLY = { interact = true, sit = true, wait = true, look = true }
-- Steps that are no spell and no item. They sit on a button's own key, never on its Shift, Ctrl or Alt.
SP.DEEDS = { look = true, interact = true, sit = true, wait = true, clear = true, target = true, click = true, equip = true }

-- Pure: does a step cast a spell or use an item?
function SP.Plain(s) return type(s) == "table" and (s.spell or s.item) ~= nil end
function SP.KeyOnly(s) return type(s) == "table" and SP.KEY_ONLY[s.type or ""] == true end
function SP.Command(s) return type(s) == "table" and SP.COMMAND[s.type or ""] or nil end
-- Pure: a deed's id for the button plan ("step:interact"), or nil (a spell or an item: BP.Id has its own).
function SP.Id(s)
    if type(s) ~= "table" or SP.Plain(s) or not SP.DEEDS[s.type or ""] then return nil end
    local what = (s.type == "target" and s.unit) or (s.type == "click" and s.label) or (s.type == "equip" and (s.tipItem or s.equipSlot)) or nil
    return "step:" .. s.type .. (what and (":" .. tostring(what)) or "")
end
-- Pure: everything a press is set to, as one text: the same text, nothing to write.
function SP.Text(s)
    if type(s) ~= "table" then return "-" end
    if SP.Plain(s) then
        return tostring(s.spell or s.item) .. "@" .. tostring(s.unit) .. (s.targetSlot and (" on slot " .. tostring(s.targetSlot)) or "")
    end
    local id = SP.Id(s)
    return id and (id .. (s.button and (" " .. tostring(s.button)) or "")) or "-"
end
-- Pure: a step in words, for the log and a button's reason to be on screen.
function SP.Words(s) return type(s) == "table" and tostring(s.spell or s.label or s.item or s.type) or "nothing" end

-- What a secure button is set to for a step, every name given (false: cleared). unit: who a spell goes on, as the
-- game takes it (nil: the game picks). An item that goes on another item (a lure on your pole, a stone on your
-- weapon) says which with target-slot: without it the game waits for you to click one.
SP.NAMES = { "type", "spell", "item", "unit", "target-slot", "clickbutton" }
function SP.Attrs(s, unit)
    local out = {}
    for _, name in ipairs(SP.NAMES) do out[name] = false end
    if type(s) ~= "table" then return out end
    if s.item and (s.type == "item" or not s.spell) then
        out.type, out.item = "item", s.item
        out["target-slot"] = s.targetSlot or false
        out.unit = s.unit and ns.SecureUnit(s.unit) or false   -- (a bandage: on you)
    elseif s.spell then
        out.type, out.spell, out.unit = "spell", s.spell, unit or false
    elseif s.type == "clear" then
        out.type, out.unit = "target", "none"   -- (the game's "target" type with nobody clears your target)
    elseif s.type == "target" and s.unit then
        out.type, out.unit = "target", s.unit   -- (someone Flow can see: a quest NPC's nameplate)
    elseif s.type == "click" and s.button then
        out.type, out.clickbutton = "click", s.button   -- (one of the game's own or Flow's buttons: "Make 4")
    end
    -- (Interact, sit: the key's command. Wait: nothing. Equip: the work is done as you press, s.before.)
    return out
end

-- Binds a button's own key: the game command its step needs, or a click on the button. Out of a fight only. owner: Binds.lua's.
function SP.Bind(owner, key, cmd, frame, click)
    if cmd then ns.binds.Command(owner, true, key, cmd)
    else ns.binds.Click(owner, true, key, frame, click) end
end

-- Pure: which of a job's buttons a step goes to. list: the buttons with the job, in order; keyed(b): has it a key
-- (button 1 always counts); host: the button whose key is Flow Look's (it keeps its Shift, Ctrl and Alt).
function SP.OwnerOf(list, s, keyed, host)
    for _, b in ipairs(list or {}) do
        if b == 1 or (b ~= host and keyed and keyed(b)) then return b end
    end
    local first = list and list[1]
    if not first or SP.KeyOnly(s) then return 1 end   -- (nobody's, or none of them has a key to do it with)
    if first == host and s ~= nil and not SP.Plain(s) then return 1 end
    return first
end
local function keyed(b)
    local J = ns.buttons
    for n = 1, 2 do
        local k = J.KeyOf(b, n)
        if type(k) == "string" and k ~= "" then return true end
    end
    return false
end
-- The button a step of this job goes to now (s nil: the job's button for a spell or an item).
-- Fishing while the self button has "Out in the world" and a key is that button's, also with button 1 having the
-- job too ("Fishing on the self button", Actions.lua X.OnBuffOnly): the target button is your weapon back then.
function SP.Owner(job, s)
    local J = ns.buttons
    if not (J and J.ButtonsOf and J.KeyOf and ns.db) then return 1 end
    if s and s.fish then
        local X, BB = ns.actions, ns.buffButton
        if X and X.OnBuffOnly and X.OnBuffOnly(s, BB ~= nil and BB.Fishes ~= nil and BB.Fishes(), X.FishOnTarget()) then return 2 end
    end
    return SP.OwnerOf(J.ButtonsOf(job), s, keyed, J.LookHost and J.LookHost() or nil)
end
