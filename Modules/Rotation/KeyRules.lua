-------------------------------------------------------------------------------
-- Flow - Rotation/KeyRules.lua
-- (26.53.219) The rules for what your keys cast, whichever button they press: the tab Key rules on Flow HUD's page Buttons
-- (ButtonsView.lua). They stood only on Flow's page in the game's Options.
--
-- Most are ticks added with ns.settings:AddCheck in the file that does the work, and come here by themselves: those whose reason to be
-- general says so (SettingsHomes.lua: "what your keys cast"), or that say window = "buttons", part = "keys". The rest, which Flow Settings
-- drew itself, are R.OWN below, each with the same saved choice.
-------------------------------------------------------------------------------

local _, ns = ...
local R = {}
ns.keyRules = R

R.WHY = "what your keys cast"
-- The headings: a tick goes by the group it was added to, and what's in none of these under the last.
R.PARTS = { { key = "key", head = "In and around fights" }, { key = "group", head = "In a group" }, { key = "world", head = "Out in the world" } }
function R.PartOf(def) return (def.group == "key" or def.group == "group") and def.group or "world" end

-- { group, key, label, tip, get, set }, or with options = { { value, words } } a line of choices; class: for that one only.
R.OWN = {
    { group = "key", key = "selfcast", label = "Heal yourself: hold",
      tip = "Hold this while casting a heal to put it on yourself even with someone else targeted. With nobody friendly targeted, heals land on you with no key at all (Auto Self Cast).",
      options = { { "ALT", "Alt" }, { "CTRL", "Ctrl" }, { "SHIFT", "Shift" }, { "NONE", "None" } },
      get = function() return GetModifiedClick and GetModifiedClick("SELFCAST") or "ALT" end,
      set = function(v)
          -- (A binding of the game's: in a fight it's set as the fight ends.)
          ns.AfterCombat("settings:selfcast", function()
              if SetModifiedClick then SetModifiedClick("SELFCAST", v) end
              if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
          end)
      end },
    { group = "key", key = "seal", class = "PALADIN", label = "Seal",
      tip = "Auto: by your role. Tanking: Fury; DPS: Command once you have it; healing in a group: Wisdom; otherwise Righteousness. Pick one and Flow suggests that instead. Also /flow seal. This character only.",
      options = { { "auto", "Auto" }, { "Seal of Righteousness", "Righteousness" }, { "Seal of Command", "Command" }, { "Seal of Wisdom", "Wisdom" }, { "Seal of Light", "Light" },
          { "Seal of Justice", "Justice" }, { "Seal of the Crusader", "Crusader" }, { "Seal of Fury", "Fury" } },
      get = function() return ns.db.paladinSeal or "auto" end,
      set = function(v) ns:Get("rotation", "PALADIN").SetSeal(v ~= "auto" and v or nil) end },
    { group = "key", key = "blessing", class = "PALADIN", label = "Blessing on you",
      tip = "Auto: by your role. Healing: Wisdom; tanking: Kings once you have it; otherwise Might. Pick one and it stays, whatever you cast. Blessings on your group are separate. Also /flow blessing. This character only.",
      options = { { "auto", "Auto" }, { "Blessing of Might", "Might" }, { "Blessing of Wisdom", "Wisdom" }, { "Blessing of Kings", "Kings" } },
      get = function() return ns.db.paladinBlessing or "auto" end,
      set = function(v) ns:Get("rotation", "PALADIN").SetBlessing(v ~= "auto" and v or nil) end },
    { group = "key", key = "shiftHeal", label = "Shift + easy key heals you",
      tip = "The target button's key can't change what it casts during a fight (WoW's rule), so a heal Flow shows mid-fight can't be cast with it. Shift + your key always casts your fastest heal on you, fights included.",
      get = function() return ns.db.cast.shiftHeal ~= false end, set = function(on) ns.db.cast.shiftHeal = on end },
    { group = "key", key = "altItem", label = "Alt + easy key: healthstone or potion",
      tip = "Alt + your easy key uses your healthstone, or your best healing potion when you carry no healthstone, even when it's on none of your bars. It's set before the fight and can't switch during one.",
      get = function() return ns.db.cast.altItem ~= false end,
      set = function(on) ns.db.cast.altItem = on; if ns.cast and ns.cast._setEmergency then ns.cast._setEmergency() end end },
    { group = "world", key = "actions", label = "Flow key does fishing and gathering steps",
      tip = "Out of combat at a fishing or gathering step, the key equips your pole, puts on a lure, casts and reels in; at veins and herbs it gathers. It's the key of the button with \"Out in the world\".",
      get = function() return ns.db.actions.enabled ~= false end, set = function(on) ns.db.actions.enabled = on end },
    { group = "group", key = "ctrlTarget", label = "Ctrl + easy key: on a friend you target",
      tip = "Your buffs and heals always go on you, even with a friend targeted. Ticked: with a friendly player targeted, Ctrl + your easy key casts the shown heal or buff on them. Otherwise (and with this off) Ctrl + key casts your second attack, or the next way to heal up between fights.",
      get = function() return ns.db.cast.ctrlTarget ~= false end,
      set = function(on) ns.db.cast.ctrlTarget = on; if ns.cast then ns.cast:ApplyKey() end end },
    { group = "group", key = "groupBuffs", label = "Target button buffs your group",
      tip = "Out of combat, with nothing else to press, the target button casts your buffs on the people in your group who are missing them, the right one for each.",
      get = function() return ns.db.rotation.groupBuffs ~= false end,
      set = function(on)
          ns.db.rotation.groupBuffs = on
          if ns.buttons then ns.buttons.Noted("groupBuffs", on) end   -- (the group job: Buttons.lua)
      end },
}

-- The ticks added elsewhere that are rules for the keys, in the order they were added.
function R.Checks()
    local S, out = ns.settings, {}
    local own = {}
    for _, d in ipairs(S.PartChecks("buttons", "keys")) do own[d] = true end
    for _, d in ipairs(S.extraChecks) do
        local why = S.General(d)
        if own[d] or d.get and d.set and type(why) == "string" and why:sub(1, #R.WHY) == R.WHY then out[#out + 1] = d end
    end
    return out
end
-- All of them as lines of choices (ns.ui.ChoiceLines).
function R.Rows()
    local class = select(2, UnitClass("player"))
    local parts, out = {}, {}
    for _, p in ipairs(R.PARTS) do parts[p.key] = { { head = p.head } } end
    local function tick(part, t)
        local rows = parts[part]
        if not rows.ticks then rows.ticks = { ticks = {}, cols = 2 }; rows[#rows + 1] = rows.ticks end
        rows.ticks.ticks[#rows.ticks.ticks + 1] = t
    end
    for _, d in ipairs(R.OWN) do
        if d.options and (not d.class or d.class == class) then table.insert(parts[d.group], d)
        elseif not d.options then tick(d.group, d) end
    end
    for _, d in ipairs(R.Checks()) do tick(R.PartOf(d), { key = d.label, label = d.short or d.label, tip = d.tip, get = d.get, set = function(on) d.set(on) end }) end
    for _, p in ipairs(R.PARTS) do for _, row in ipairs(parts[p.key]) do out[#out + 1] = row end end
    return out
end
