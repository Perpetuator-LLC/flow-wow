-- Self button: a second button, left of Flow's icon, for your buffs and weapon
-- enhancements, so the main icon and key are only ever your fight (damage,
-- heals, dispels, Flow Actions) and the two never get mixed up.
--
--   Out of combat it shows a stone, weightstone, oil or buff item first
--   (BuffItems.lua's "buff:item": a 3 s use that can't go on in a fight), then
--   the rotation's "buff" suggestions (auras, aspects, blessings on you).
--   Seals, shouts, shields, Hunter's Mark and fight forms stay on Flow's icon
--   with the fight (BB.OnAction). Before all of those, hurt after a fight:
--   your bandage or food; after them, by a campfire: place your camp objects
--   and sit. So Flow's key keeps to the fight, loot and gathering. It always
--   shows the next buff: the one due, else the one of yours (spell, stone,
--   Well Fed, elixir) that runs out first, with its time left. All of it,
--   bandage and campfire included, stays faded until a fight is near (an
--   enemy targeted, a kill step, just after a fight), so you use it when you
--   choose; "no buffs due" only when you have no buffs at all (hover: why).
--   In a fight: WoW won't let addons change what a button casts, so it holds
--   the buff spell due at the pull, else the one you last cast from it (press
--   it again when that buff runs out). Bright = needed now, dim = still on.
--
--   /flow buffbutton on|off     (off by default: buffs stay on Flow's key until you turn it on)
--   /flow buffkey <KEY>         its own key, e.g. /flow buffkey Q  (off: clear)
-- It sits left of Flow's icon. With the move handle (Modules/MoveHandle.lua,
-- ns:MoveHandle) Ctrl + drag moves it and Ctrl + mouse wheel resizes it.
local _, ns = ...
local A, E = ns.api, ns.rotation
if not (A and E and E.Choose) then return end

local BB = {}
ns.buffButton = BB

local function cfg()
    ns.db.buffButton = ns.db.buffButton or {}
    return ns.db.buffButton
end
-- Off unless you turn it on: on, the Flow key stops casting your buffs
-- (blessings, auras, Mark of the Wild) and stones, which surprised players
-- who never asked for a second button.
function BB.On() return ns.db ~= nil and cfg().enabled == true end
-- Does this button do your fishing by itself? On, with a key (reeling in
-- needs a key: a click can't reach the bobber). Then the Flow key leaves
-- fishing to it (Actions.lua).
function BB.Fishes() return BB.On() and (cfg().key ~= nil or cfg().key2 ~= nil) end

-- Buffs that stay on Flow's icon and key because they're part of the fight,
-- pressed with the rest of it: a paladin's seal (Judgement needs one up),
-- shouts, shields (Lightning Shield, Power Word: Shield), Hunter's Mark, and
-- a druid's fight form (Bear, Cat, Moonkin) when the rotation asks you to
-- shift for the fight. Auras, aspects, blessings, Mark of the Wild and Travel
-- Form go on the self button.
local ON_ACTION = { "^Seal of ", " Shout$", " Shield$", "^Hunter's Mark$",
                    "^Bear Form$", "^Dire Bear Form$", "^Cat Form$", "^Moonkin Form$" }
function BB.OnAction(rule)
    local name = type(rule) == "table" and rule.spell
    if type(name) ~= "string" then return false end
    for _, pat in ipairs(ON_ACTION) do
        if name:find(pat) then return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- Pure parts (tested)
-------------------------------------------------------------------------------

-- A priority list without the "buff" rules that move to this button (cached
-- per list).
local stripped = setmetatable({}, { __mode = "k" })
function BB.Strip(list)
    if not list then return nil end
    local out = stripped[list]
    if out then return out end
    out = {}
    for _, r in ipairs(list) do
        if r.kind ~= "buff" or BB.OnAction(r) then out[#out + 1] = r end
    end
    stripped[list] = out
    return out
end

local strippedSets = setmetatable({}, { __mode = "k" })
local function stripSet(set)
    if not set then return nil end
    local out = strippedSets[set]
    if out then return out end
    out = {}
    for k, v in pairs(set) do out[k] = BB.Strip(v) end
    strippedSets[set] = out
    return out
end

-- What the button shows out of combat: the item first (do it while you can),
-- then a buff spell. Before them, hurt after a fight: your bandage or food.
-- After them, by a campfire: place your camp objects, sit for the camp buffs.
-- An item that's only a preview (soon: no fight near yet) goes last.
-- Not Well Fed and carrying the food for it: your buff spells (aura, seal,
-- blessing, Righteous Fury) first, then that food. "The food buff is always
-- first... it's overriding everything I need to use." Hurt or out of mana
-- after a fight, healing up still comes first (a cure, a drink, a heal
-- spell, the food that heals you), except a bandage: then the Well Fed food
-- (one meal heals you and buffs you; bandaging first would waste the bandage).
-- Fishing (at a fishing step without your pole on, or your pole on with no
-- lure): equip the pole / put on the lure, right after healing up.
-- What an item pushed off the button (0.35.394). "Heavy wool bandage, or
-- pots, or water and food come up as an item for self, and it just takes
-- over that icon ... sometimes I want to cast that other thing, not just
-- what's being recommended." When the button shows an item, the spell it
-- would have shown instead is kept (BB.displaced), and the small icons
-- beside it make room for it (CareKeys.lua, K.Shift).
-- Pure: shown: what the button shows; then the spells it could have shown.
function BB.Displaced(shown, spellBuff, camp)
    if not (type(shown) == "table" and shown.item) then return nil end
    for _, s in ipairs({ spellBuff or false, camp or false }) do
        if type(s) == "table" and s.spell and s ~= shown then return s end
    end
    return nil
end
-- Your buffs before you heal up (0.35.444). "Buffing should be suggested before
-- the user drinks and eats ... right now it keeps telling me to bandage, and
-- I'd really like it to make sure that my buffs are on. Then we'll go into
-- eating and drinking. So that way I'm ready, and any mana that was consumed
-- gets refilled." A buff spell that's due now comes before the bandage, the
-- food, the drink and the heal spell. Not before a cure (a poison or a curse
-- is hurting you now), and not a buff that's still on (the faded "next" one).
-- Pure. cure: the recovery step is a cure.
function BB.BuffFirst(spellBuff, recover, cure)
    if not (type(spellBuff) == "table" and spellBuff.spell) or spellBuff.idle or spellBuff.later then return false end
    return recover ~= nil and not cure
end
function BB.Pick(spellBuff, itemBuff, recover, camp, fish, cure)
    if fish then return recover or fish end
    if BB.BuffFirst(spellBuff, recover, cure) then return spellBuff end
    if itemBuff and itemBuff.wellFed then
        if recover then return recover.bandage and itemBuff or recover end
        return spellBuff or itemBuff
    end
    if itemBuff and itemBuff.soon then return recover or spellBuff or camp or itemBuff end
    return recover or itemBuff or spellBuff or camp
end

-- (0.35.837) After a kill, button 1's key rests you. "With no target after combat, Q still shows
-- Claw ... the key and the top buttons switch to what you'd use now: drink, food, heal, rebuff ...
-- Fill from button 1 and 2 first, with no gaps at the top." With nothing to fight (out of a fight, no
-- enemy targeted, nothing from your rotation or Flow Actions), button 1's key takes the first of what's
-- due about you and button 2 the next: the drink on one and the food on the other, one sit for both.
-- Every class alike: the list is what Flow already works out for button 2 (a cure, your recovery
-- order, a drink, your buff, a buff item), never a class's spells. "Button 1 rests you after a fight"
-- (Flow Settings, Your easy key) turns it off.
-- Pure: something to do now (a spell or an item), not the faded next buff, a standby or an idle picture?
function BB.Due(s)
    return type(s) == "table" and (s.spell ~= nil or s.item ~= nil) and not (s.idle or s.later or s.dim or s.standby)
end
function BB.StepId(s)
    if type(s) ~= "table" then return nil end
    if s.spell then return "spell:" .. s.spell end
    if s.item then return "item:" .. (tostring(s.item):match("(%d+)") or tostring(s.item)) end
    return nil
end
-- Pure: the drink among your recovery steps: right after the food (one sit does both), else before a
-- heal spell (it costs the mana you're short of), else last.
function BB.WithDrink(steps, drink)
    local out, placed = {}, drink == nil
    for _, s in ipairs(steps or {}) do
        if not placed and s.spell and s.kind == "heal" then out[#out + 1] = drink; placed = true end
        out[#out + 1] = s
        if not placed and s.food then out[#out + 1] = drink; placed = true end
    end
    if not placed then out[#out + 1] = drink end
    return out
end
-- Pure: everything due about you now, in order, nothing twice: what button 2 picks first (o.pick),
-- then a cure, your recovery steps with the drink (o.rest), your buff, a buff item.
function BB.RestList(o)
    o = o or {}
    local out, seen = {}, {}
    local function add(s)
        if not BB.Due(s) then return end
        local id = BB.StepId(s)
        if seen[id] then return end
        seen[id] = true
        out[#out + 1] = s
    end
    add(o.pick); add(o.cure)
    for _, s in ipairs(o.rest or {}) do add(s) end
    add(o.buff); add(o.item)
    return out
end
-- Pure (0.35.845): what BB.RestList is made of for button 1's key after a kill. has1(job): button 1 has
-- that job (the plan; nil: no plan, as 0.35.837 had it). With the plan, only what button 1's jobs take
-- and never button 2's pick: button 1 took button 2's pick, the plan moved button 2 on to its next,
-- button 1's list began with that one, and round again ("the buttons are freaking out").
-- o = { pick, cure, rest, buff, item } -> the same, some left out.
function BB.RestOptions(has1, o)
    o = o or {}
    if not has1 then return { pick = o.pick, cure = (not BB.JobHere or BB.JobHere("cure")) and o.cure or nil, rest = o.rest, buff = o.buff, item = o.item } end
    return { cure = has1("cures") and o.cure or nil, rest = has1("rest") and o.rest or nil,
        buff = has1("buffs") and o.buff or nil, item = has1("buffs") and o.item or nil }
end
-- Pure: button 1's key from the list: its first, as a step the target button can set (an item gets its
-- type), marked restKey. nil: turned off, in a fight, an enemy targeted, or button 1 in the plan
-- (a theme of its own or Best first: the plan fills it).
function BB.RestKeyOf(list, on, inCombat, hostile, planned1)
    if not on or inCombat or hostile or planned1 then return nil end
    local s = type(list) == "table" and list[1] or nil
    if not s then return nil end
    local copy = {}
    for k, v in pairs(s) do copy[k] = v end
    if copy.item and not copy.type then copy.type = "item" end
    copy.restKey = true
    -- (0.35.839) A buff item (a stone, an elixir) has no kind: the key's picture needs one (Display.lua).
    copy.kind = copy.kind or "buff"
    return copy
end
-- Pure: what button 2 shows while button 1's key holds `keyStep`: the next of the list when button 1
-- took its pick (nil: nothing else due); else its own pick.
function BB.AfterKey(list, s, keyStep)
    if not (type(keyStep) == "table" and keyStep.restKey) or BB.StepId(s) ~= BB.StepId(keyStep) then return s end
    for _, x in ipairs(list or {}) do
        if BB.StepId(x) ~= BB.StepId(keyStep) then return x end
    end
    return nil
end
function BB.RestKeyOn() return not (ns.db and ns.db.rotation and ns.db.rotation.restKey == false) end

-- Bright (do it now) or faded (the next buff, use it when you choose).
-- Everything is faded until a fight is near (about to kill a lot, just after
-- a fight, or an enemy targeted): the bandage, the food and the campfire
-- too. A buff that's still on (later) lights up then only if it runs out
-- within RUNNING_OUT seconds. The faded one still works when pressed.
-- The pole or its lure is bright always: you're fishing now.
local RUNNING_OUT = 120
-- Pure: do the sparks run round the self button? has: it shows something;
-- bright: not faded; on: the setting.
function BB.Sparks(has, bright, on)
    return has == true and bright == true and on ~= false
end
function BB.Bright(s, fightNear)
    if s and s.fish then return true end
    if not s or s.idle or s.dim or fightNear ~= true then return false end   -- (dim: shown while nothing is due, 0.35.808)
    if s.later then return (s.left or math.huge) < RUNNING_OUT end
    return true
end

-- Nothing due: the buff that runs out first. cands = { { step, left } },
-- left in seconds (math.huge: never runs out, only when nothing else does).
-- The step comes back marked later, with its time left.
function BB.Soonest(cands)
    local best
    for _, c in ipairs(cands or {}) do
        if c.step and c.left and (not best or c.left < best.left) then best = c end
    end
    if not best then return nil end
    best.step.later, best.step.left = true, best.left
    return best.step
end

-- "12m", "40s", or "on" (never runs out).
function BB.Left(sec)
    if not sec or sec == math.huge then return "on" end
    if sec >= 60 then return math.floor(sec / 60 + 0.5) .. "m" end
    return math.max(0, math.floor(sec)) .. "s"
end

-- What the button holds for a fight: the live buff spell, else the buff spell
-- you last cast, else nothing (an item takes too long mid-fight).
function BB.FightSpell(live, lastCast)
    if live and live.spell then return live.spell end
    return lastCast
end

-- Pure: nothing is due; what then? always: "always show my next buff" is
-- ticked; fight: an enemy is targeted and this key heals. -> "next" (the
-- buff that runs out first, as before 0.35.208), "heal" (your heal, ready)
-- or "hide".
function BB.WhenIdle(always, fight)
    if always then return "next" end
    return fight and "heal" or "hide"
end

-- (0.35.808) The key is filled before its presses: "I thought our rule was that all the top-level
-- buttons are filled first. Here I don't even have some of the top-level buttons, and as a cat it
-- doesn't show me this at all." With nothing due the button went away (0.35.208) while its Shift,
-- Ctrl and Ctrl + Shift icons stayed beside the empty spot, and its key still cast your heal
-- (0.35.686). Now, with button 2 set to always show (ButtonsStay.lua), nothing due shows
-- what the key casts, dim: your form's ready spell first (a cat's Prowl, the next thing you'd do to
-- approach, its cooldown counting down on it), else your heal. Not set to: it goes away, as before.
-- Pure: on? saved: your choice (true: ticked).
-- (0.35.935) Off unless you tick it: "Button 2 and button 4 seem to never disappear." It was on unless
-- unticked, so button 2 stood, dim, for the whole session (the diagnostics: "its key: nothing due: heal;
-- always shows its key: on; shows now: Wrath"). A button with nothing to offer goes away; its key still
-- casts what it would have shown. Tick it to have it back.
function BB.FillKeyOf(saved) return saved == true end
function BB.FillKey() return BB.FillKeyOf(cfg().fillKey) end

-- (26.52.25) "Always shows my next buff" is about your buffs, so it counts only while Buffs is one of button 2's
-- jobs. "Button 2 shows a faded Thorns for good, though its only job is Fight": the tick was from when button 2 was
-- the buff button; Buffs had since gone to button 4, and the tick still kept button 2 up with a buff that wasn't its
-- job, while its right-click menu said "Hide when there's nothing to do". Your tick is kept: give button 2 Buffs
-- again and it's back. Whether the button stays up is one answer, for the menu, Flow Settings, the diagnostics and
-- the button itself: ButtonsStay.lua BS.Always.
-- Pure: saved: the tick; hasBuffs: is Buffs one of button 2's jobs?
function BB.NextOf(saved, hasBuffs) return saved == true and hasBuffs == true end
function BB.NextBuff() return BB.NextOf(cfg().always, BB.JobHere("buffs") and true or false) end

-- Pure: nothing is due; what the key shows. o = { fill, always, standby (a step or nil), heal (a step
-- or nil), hostile } -> "standby" (the form's ready spell), "next" (the buff that runs out first),
-- "heal" (your heal, ready) or "hide".
function BB.IdleWhat(o)
    if o.fill and o.standby then return "standby" end
    local what = BB.WhenIdle(o.always, o.heal ~= nil and o.hostile)
    if what == "hide" and o.fill and o.heal then return "heal" end
    -- (0.35.948) "Always show" with no heal on this button (it fights, or buffs): what its key casts by the
    -- one plan (o.key), so the choice works whatever the button's jobs are.
    if what == "hide" and o.fill and o.key then return "key" end
    return what
end

-- Pure (0.35.809: every class's, by the spell's role, SpellRoles.lua): the spell you go in hidden
-- with (a rogue's Stealth; a druid's Prowl, in Cat Form only), known, cast in the form or stance
-- you're in, out of a fight and not hidden already, as a dim step for the key. Shown whether or not
-- it's cooling: its cooldown is drawn on it.
--   roles: { { spell, role, needs } } (ns.spellRoles.All()); o = { inCombat, form, stealthed, knows = fn(spell) }
function BB.Standby(roles, o)
    o = o or {}
    if o.inCombat or o.stealthed or type(o.knows) ~= "function" then return nil end
    local SR = ns.spellRoles
    for _, r in ipairs(roles or {}) do
        if r.role == "stealth" and o.knows(r.spell) and (not SR or SR.FormOK(r.needs, o.form)) then
            return { spell = r.spell, kind = "buff", unit = "player", standby = true, dim = true,
                reason = r.spell .. " when you're ready to go in: your key then holds your opener" }
        end
    end
    return nil
end
-- Are you hidden now (stealth, Prowl, Shadowmeld)? The game may hide the answer: then "no".
function BB.Stealthed()
    if not IsStealthed then return false end
    local ok, hidden = pcall(IsStealthed)
    return ok and A.Safe(hidden) == true
end

-- Pure (0.35.808): hidden, is its picture painted again? heldShown: a press was showing; painted:
-- what the hidden picture was last painted with; want: what its key casts now ("idle": nothing).
function BB.HiddenRepaint(heldShown, painted, want)
    return (heldShown and true or false) or painted ~= want
end

-- Pure (0.35.686): what the key casts while the button is hidden: your heal (heal: the care keys'
-- plain-key step, { spell }), on unit. nil: this key has no heal, and does nothing.
function BB.HiddenKey(heal, unit)
    if type(heal) ~= "table" or type(heal.spell) ~= "string" then return nil end
    return { spell = heal.spell, unit = unit or "player", kind = "heal", standby = true }
end

-- What the button shows when nothing is due (dim, does nothing).
function BB.Idle()
    return { idle = true, label = "no buffs due", reason = "Nothing to buff right now." }
end

-------------------------------------------------------------------------------
-- The rotation without its buffs; the buffs on their own
-------------------------------------------------------------------------------

local liveBuff, liveAt = nil, 0   -- the rotation's buff suggestion, and when it was worked out
-- Pure: does what was worked out at `at` still hold? (26.53.100) It held for one second, and since 26.53.88 it's worked out once
-- a second while nothing goes on: a button that looked just before the new one, on the same beat, found the last too old, so
-- nothing was due on it and it went. Mark of the Wild was off for six minutes, on a button seen one second in four.
-- Two beats and a bit: gone only when nobody works it out any more.
function BB.Holds(at, now) return now - at < 2.5 * ns.calm.STILL end
local function holds() return BB.Holds(liveAt, GetTime()) end
local liveBuffs = {}               -- (0.35.956) your other buffs that are off, after that one
local liveWait                    -- (26.53.102) nothing of yours is due, but one that's off waits: "Thorns waits: ..." (BB.BuffWait)
local liveHeld, liveFight          -- (26.53.41) one that's off and waits a moment ("Thorns: you're hidden ..."); was it read in a fight?
local liveRecover                 -- hurt after a fight: the bandage or food to use (same moment)
local liveCure                    -- a poison, curse... on you that you can remove (the split, below)
local liveRest                    -- (0.35.837) every way to heal up now, in your order, the drink among them
local liveNext                    -- your buffs still on, with their time left (out of a fight, once a second)
local liveNextAt = -math.huge

-- In towns and inns too: the button only shows it (faded), you choose.
local function ready(rule, ctx)
    if not E:Knows(rule.spell) then return false end
    if rule.kind == "buff" and ns.buffCycle.JustMine(rule.spell) then return false end   -- (26.53.4: cast a moment ago: on)
    if rule.when then
        local ok, w = pcall(rule.when, ctx)
        if not ok or not w then return false end
    end
    return E:Ready(rule.spell, rule.target and "target" or nil)
end

local function pickBuff(def, ctx)
    local list = (def.priorities and def.priorities[ctx.fightType]) or def.priority or {}
    for _, rule in ipairs(list) do
        if rule.kind == "buff" and not BB.OnAction(rule) and ready(rule, ctx) then
            return { spell = rule.spell, kind = "buff", reason = rule.reason or rule.spell }
        end
    end
    -- (Buffs for your group are Flow's key's: this button is for you, 0.35.244.)
end
BB._pickBuff = pickBuff  -- (tests)
-- (0.35.956) Every buff of yours that's off, in the rotation's order: "button 4 (buffs) seems to switch to
-- pow buff when it is down, but it doesn't switch to thorns ... it should show thorns when it is off."
-- Only the first was handed on (pickBuff), so with Mark of the Wild and Thorns both off the plan knew of
-- one; the next came up only once the first was cast, and then on whatever press was left. Every class
-- alike: the list is the rotation's own rules of kind "buff".
function BB.DueBuffs(def, ctx)
    local list = (def.priorities and def.priorities[ctx.fightType]) or def.priority or {}
    local out, seen = {}, {}
    for _, rule in ipairs(list) do
        if rule.kind == "buff" and rule.spell and not seen[rule.spell] and not BB.OnAction(rule) and ready(rule, ctx) then
            seen[rule.spell] = true
            -- (keepUp, 26.53.41: one you keep up, not one for the moment (Prowl): it doesn't go quiet, BS.Keeps.)
            out[#out + 1] = { spell = rule.spell, kind = "buff", reason = rule.reason or rule.spell, keepUp = rule.missing and true or nil }
        end
    end
    return out
end
-- (26.53.41) The first buff you keep up that's off and only has to wait a moment, in words, or nil. Food and buff items
-- wait with it: "Call of the Raptor" and a fish took the key while Mark of the Wild waited out a Prowl.
function BB.HeldBuff(def, ctx)
    for _, rule in ipairs((def.priorities and def.priorities[ctx.fightType]) or def.priority or {}) do
        if rule.kind == "buff" and rule.missing and rule.held and not BB.OnAction(rule) and E:Knows(rule.spell) and not ns.buffCycle.JustMine(rule.spell) then
            local okH, held = pcall(rule.held, ctx)
            if okH and held then
                local okM, off = pcall(rule.missing, ctx)
                if okM and off then return rule.spell .. ": " .. tostring(held) end
            end
        end
    end
    return nil
end
-- (26.53.102) One answer to "is a buff of yours due, and if not, why?", for the button, the buff cycle and the watch alike.
-- Button 4 said "nothing due" with Thorns off, the cycle named Well Fed, and the watch that the button wasn't on screen.
-- Asked when none is due: the first you keep up that's off, and what it waits for (held: BB.HeldBuff's words), or nil.
function BB.WaitWords(def, ctx, held)
    if held then return (held:gsub(": ", " waits: ", 1)) end
    for _, rule in ipairs((def.priorities and def.priorities[ctx.fightType]) or def.priority or {}) do
        if rule.kind == "buff" and rule.missing and not BB.OnAction(rule) and E:Knows(rule.spell) and not ns.buffCycle.JustMine(rule.spell) then
            local ok, off = pcall(rule.missing, ctx)
            if ok and off then return rule.spell .. " waits: " .. ns.buffCycle.CANT end
        end
    end
    return nil
end
BB.UNREAD = "Flow hasn't looked at your buffs for a few seconds"
function BB.Unread(now) return not BB.Holds(liveAt, now or GetTime()) and BB.UNREAD or nil end
-- -> why no buff of yours is due now though one is off, or nil (one is due, or all are on). Out of a fight, with Buffs on button 2 to 4.
function BB.BuffWait(now)
    local unread = BB.Unread(now)
    if unread then return unread end
    if liveBuff then return nil end
    return liveWait
end
function BB.BuffDue(now) return BB.Holds(liveAt, now or GetTime()) and liveBuff or nil end
-- What a button with nothing due says of itself: the one with Buffs names the buff that waits.
function BB.NothingWords(b)
    local J = ns.buttons
    local wait = J and J.Where("buffs") == b and BB.BuffWait() or nil
    return wait and ("nothing due: " .. wait) or "nothing due"
end
-- (26.53.102) A self-test that lets the rotation choose leaves its own buffs here, and yours were gone until the next look.
ns:Register("testAside", "your buffs as last read", {
    take = function() return { liveBuff, liveAt, liveBuffs, liveWait, liveHeld, liveFight, liveRecover, liveCure, liveRest, liveNext, liveNextAt } end,
    back = function(t)
        liveBuff, liveAt, liveBuffs, liveWait, liveHeld, liveFight = t[1], t[2], t[3], t[4], t[5], t[6]
        liveRecover, liveCure, liveRest, liveNext, liveNextAt = t[7], t[8], t[9], t[10], t[11]
    end,
})
-- Pure: why your buff items and Well Fed food aren't offered this moment, or nil. held: BB.HeldBuff's; inFight: your buffs
-- were last read in a fight that's over (for a tick after it nothing was known to be off, and the fish had the key).
-- riding (26.53.296): BC.RidingNow's. Your own buffs don't wait for that any more; these do, as they did.
function BB.ItemsWaitFor(held, inFight, riding)
    if inFight then return "a fight has just ended: your own buffs are looked at first" end
    if held then return "your own buffs come first (" .. held .. ")" end
    return riding
end
function BB.ItemsWait()
    if not holds() then return nil end
    return BB.ItemsWaitFor(liveHeld, liveFight and not InCombatLockdown(), ns.buffCycle.RidingNow())
end
-- Pure: the due buffs after the one the button already has (first: the step shown, or nil).
function BB.MoreBuffs(all, first)
    local out = {}
    for _, s in ipairs(all or {}) do
        if not (first and first.spell == s.spell and (first.unit == nil or first.unit == "player")) then out[#out + 1] = s end
    end
    return out
end
-- For the diagnostics ("your buffs"): each buff rule of your rotation and what Flow reads of it.
--   rows: { { spell, known, on, left, wanted, ready } }
function BB.BuffRowText(r)
    if not r.known then return string.format("  %s: you don't know it", tostring(r.spell)) end
    local on = (r.on == nil and "the game won't say whether it's on")
        or (r.on and string.format("on you (%s left)", (r.left and r.left < 1e6) and (math.floor(r.left) .. " s") or "no end"))
        or "OFF"
    local due = (r.wanted and r.ready and "due: the button offers it")
        or (r.wanted and "wanted, but it can't be cast now (mana, a cooldown, your form)")
        -- (26.52.113: the reason by name; it said "it's on, or its rule says not here" of both off while prowling.)
        or "not wanted now: " .. ((r.on and not r.missing and "it's on") or r.held or "its rule says not here")
    return string.format("  %s: %s; %s", tostring(r.spell), on, due)
end
function BB.BuffRows(def, ctx)
    local rows, seen = {}, {}
    local list = (def and ((def.priorities and ctx and def.priorities[ctx.fightType]) or def.priority)) or {}
    for _, rule in ipairs(list) do
        if rule.kind == "buff" and rule.spell and not seen[rule.spell] and not BB.OnAction(rule) then
            seen[rule.spell] = true
            local r = { spell = rule.spell, known = E:Knows(rule.spell) and true or false }
            if r.known then
                local okA, on, left = pcall(A.Buff, "player", rule.spell)
                if okA then r.on, r.left = on and true or false, tonumber(left) else r.on = nil end
                local okW, w = true, true
                if rule.when and ctx then okW, w = pcall(rule.when, ctx) end
                r.wanted = (okW and w) and true or false
                local okH, held = pcall(function() return rule.held and ctx and rule.held(ctx) or nil end)
                local okM, off = pcall(function() return rule.missing and ctx and rule.missing(ctx) end)
                r.held, r.missing = okH and held or nil, okM and off and true or false
                local okR, rd = pcall(E.Ready, E, rule.spell, rule.target and "target" or nil)
                r.ready = (okR and rd) and true or false
            end
            rows[#rows + 1] = r
        end
    end
    return rows
end
function BB.BuffLines()
    local out = { "Your buffs (each one that's off is due, the first on its button's key, the next after it's cast):" }
    local def = E.Definition and E:Definition()
    if not def then out[#out + 1] = "  no rotation in use: Flow knows no buffs for you"; return out end
    local okR, rows = pcall(BB.BuffRows, def, E.lastCtx)
    if not okR then out[#out + 1] = "  couldn't be read: " .. tostring(rows); return out end
    if #rows == 0 then out[#out + 1] = "  your rotation has no buffs of your own" end
    for _, r in ipairs(rows) do out[#out + 1] = BB.BuffRowText(r) end
    if E.GroupReadLine then out[#out + 1] = "  " .. E.GroupReadLine() end
    local W = ns.buffWatch
    if W then for _, l in ipairs(W.Lines()) do out[#out + 1] = l end end
    for _, l in ipairs(ns.buffCycle.Lines()) do out[#out + 1] = l end
    return out
end

-- Your buff spells that are on you now, each with its time left.
local function onSpells(def, ctx)
    local list = (def.priorities and def.priorities[ctx.fightType]) or def.priority or {}
    local out = {}
    for _, rule in ipairs(list) do
        if rule.kind == "buff" and not BB.OnAction(rule) and E:Knows(rule.spell) then
            local on, left = A.Buff("player", rule.spell)
            if on then
                out[#out + 1] = { left = left, step = { spell = rule.spell, kind = "buff", unit = "player",
                    reason = "Still on you. Recast it whenever you like, before it runs out." } }
            end
        end
    end
    return out
end

-- The split (0.35.241): this button is yours, Flow's key is your target's.
-- With a key of its own and looking after you (CareKeys: K.Moved), out of a
-- fight everything cast on YOU is this button's: healing up (heal spell,
-- bandage, food, drink), a poison or curse to take off you, your buffs. Flow's
-- key keeps what goes on your TARGET: attacks on an enemy, and heals, buffs
-- and cures on a friendly one. Which key you press says who gets it.
function BB.TakesMine()
    local K = ns.careKeys
    return (K ~= nil and K.Moved ~= nil and K.Moved()) and true or false
end
-- Pure: is this step cast on you? (A step with no unit named is, when it
-- helps: heals and buffs fall on yourself.)
function BB.IsMine(s)
    if not s then return false end
    if s.unit then return s.unit == "player" or s.unit == "auto" end   -- (0.35.565: "auto": you, unless a friend is targeted)
    return (s.kind == "heal" or s.kind == "emergency" or s.kind == "buff" or s.kind == "recover") and true or false
end
-- Pure: what Flow's key keeps of a step once this button takes yours: nil
-- for one on you out of a fight; anything else stays (in a fight nothing
-- moves: the keys are set at the pull, and Flow's icon still says what's wanted).
function BB.ForTarget(s, takesMine, inCombat)
    if s and takesMine and not inCombat and BB.IsMine(s) then return nil end
    return s
end
-- Pure: healing up before the rest; a poison or curse on you first of all.
function BB.MineFirst(cure, recover) return cure or recover end

-- Healing up, all of it, as Flow's key did it (E:HealStep out of a fight):
-- nothing above 80% but a drink; else your recovery order, then a drink.
function BB.MineRecover(e, ctx, def)
    if ctx.inCombat then return nil end
    if E.HealthFine(ctx) then return e:DrinkStep(ctx) end
    return e:Recover(ctx, def, "all") or e:DrinkStep(ctx)
end

-- While the button is on, the rotation chooses from its lists without the
-- buffs; what it would have buffed is worked out beside it, for this button.
-- Buffs for your group stay with Flow's key ("Target button buffs your group"). The definition is put back whatever happens.
-- (0.35.551: each part only when its job is this button's: Buttons.lua.)
local function jobHere(job)
    local J = ns.buttons
    return J == nil or J.Mine(job, 2)
end
BB.JobHere = jobHere
-- (0.35.567) Is this job off the target button? Then the target button doesn't do it, and it's
-- worked out here for whichever button does: the self button, or button 3 or 4 (ExtraButton.lua).
local function offMain(job)
    local J = ns.buttons
    return J == nil or J.Where(job) ~= 1
end
local function onExtra(job)
    local J = ns.buttons
    return J ~= nil and J.Where(job) >= (J.FIRST_EXTRA or 3)
end
BB.OffMain = offMain
local origChoose = E.Choose
function E:Choose()
    -- (0.35.956: with no rotation in use, an empty one: your rest is still this button's to work out.)
    local def = BB.On() and (self:Definition() or E.NO_ROTATION)
    if not def then return origChoose(self) end
    local p, ps = def.priority, def.priorities
    local hs, dp = self.HealStep, self.Dispel
    local taking = BB.TakesMine()
    local mine = (taking and jobHere("recover")) or onExtra("recover")
    local mineCure = (taking and jobHere("cure")) or onExtra("cure")
    local buffs = offMain("buffs")
    local cure
    if buffs then def.priority, def.priorities = BB.Strip(p), stripSet(ps) end
    if mine then
        -- Healing yourself up and curing yourself, out of a fight: not Flow's
        -- key's any more (worked out for this button just below).
        self.HealStep = function(e, c, d)
            if c.inCombat then return hs(e, c, d) end
            return nil
        end
    end
    if mineCure then
        self.Dispel = function(e, c, d)
            local found = dp(e, c, d)
            local kept = BB.ForTarget(found, true, c.inCombat)
            if found and not kept then cure = found end
            return kept
        end
    end
    local ok, s = pcall(origChoose, self)
    def.priority, def.priorities = p, ps
    self.HealStep, self.Dispel = hs, dp
    if not ok then error(s, 0) end
    local ctx = self.lastCtx
    if ctx then
        local okA, all
        if buffs then okA, all = pcall(BB.DueBuffs, def, ctx) end
        all = okA and all or {}
        local b = all[1]
        -- (0.35.729) A friendly player targeted who lacks one of your buffs: it goes on them (Engine.lua).
        if buffs and not ctx.inCombat and E.BuffForTarget then
            local okT, t = pcall(E.BuffForTarget, E, b, def)
            if okT then b = t end
        end
        liveBuff, liveAt = b, GetTime()
        liveBuffs = BB.MoreBuffs(all, b)   -- (0.35.956: the others that are off, for the plan)
        liveFight = ctx.inCombat and true or false
        local okW, waiting = true, nil
        if not ctx.inCombat then okW, waiting = pcall(BB.HeldBuff, def, ctx) end
        liveHeld = okW and waiting or nil
        liveWait = nil
        if buffs and not b and not ctx.inCombat then
            local okN, words = pcall(BB.WaitWords, def, ctx, liveHeld)
            liveWait = okN and words or nil
        end
        -- Hurt: this button's part of healing up. Yours altogether (the split):
        -- the whole order, heal spell included, and a drink.
        local okR, rec
        if mine then
            okR, rec = pcall(BB.MineRecover, self, ctx, def)
        else
            okR, rec = pcall(self.Recover, self, ctx, def, "items")
        end
        liveRecover = okR and rec or nil
        liveCure = mineCure and cure or nil
        -- (0.35.837) All of it, for button 1's key after a kill and button 2 beside it (BB.RestList).
        liveRest = nil
        if mine and not ctx.inCombat and BB.RestKeyOn() then
            local list = {}
            pcall(self.Recover, self, ctx, def, "all", list)
            local okD, d = pcall(self.DrinkStep, self, ctx)
            liveRest = BB.WithDrink(list, okD and d or nil)
        end
        -- Your buffs still on (for "what's next" on the button): only shown
        -- out of a fight, and it reads every buff of yours for each buff
        -- rule, so once a second there, not ten times a second everywhere
        -- (review of pull request 19).
        if ctx.inCombat then
            liveNext = nil
        elseif GetTime() - liveNextAt >= 1 then
            local okN, on = pcall(onSpells, def, ctx)
            liveNext, liveNextAt = okN and on or nil, GetTime()
        end
    end
    return s
end

-- Weapon enhancements and buff items leave the main icon for this button.
local itemGet
do
    local a = ns:Get("action", "buff:item")
    if a and a.get then
        itemGet = a.get
        a.get = function(ctx)
            if BB.On() then return nil end
            return itemGet(ctx)
        end
    end
end

-- The campfire steps (place your camp objects, sit, wait) are the button's with Rest (26.52.54: StepPress.lua
-- SP.Owner; it was this one whenever it had a key). Sitting needs a key (the game's Sit/Stand: macro buttons are
-- ignored on Forever), so with no key on that button they stay on Flow's key.
-- Flow Actions' context for this moment, or nil (Actions off, or dead).
local function actionCtx()
    if not ns.actions or (ns.db.actions and ns.db.actions.enabled == false) then return nil end
    if UnitIsDeadOrGhost("player") then return nil end
    local ok, ctx = pcall(ns.actions.Context, ns.actions)
    return ok and ctx or nil
end

-- The campfire's step when it's another button's than 1 (button 1 has its own from X:Current); s.to: whose.
local function pickCamp(ctx)
    local a = ctx and ns:Get("action", "buff:camp")
    if not (a and a.get) then return nil end
    local ok, s = pcall(a.get, ctx)
    if not (ok and s) then return nil end
    s.to = ns.stepPress.Owner("rest", s)
    return s.to ~= 1 and s or nil
end
BB._PickCamp = pickCamp   -- (tests)

-- The next buff item, a fight near or not (BuffItems' ItemStep with preview).
-- The bags are read at most once a second for the preview.
local BI = ns.buffItems
local itemAt, itemCache, itemMoving, itemMeal = -10, nil, nil, nil
local function pickItem(ctx)
    if not ctx or BB.ItemsWait() then return nil end
    if not (BI and BI.ItemStep) then
        if not itemGet then return nil end
        local ok, s = pcall(itemGet, ctx)
        return ok and s or nil
    end
    local now = GetTime()
    -- (26.52.25: read again the moment you start or stop moving: food goes and comes with it.)
    -- (26.53.315: and the moment you start or stop eating.)
    local moving, meal = BI.Moving(), ns.meal.Sig()
    if now - itemAt < 1 and moving == itemMoving and meal == itemMeal then return itemCache end
    itemAt, itemMoving, itemMeal = now, moving, meal
    local ok, s = pcall(BI.ItemStep, ctx, true)
    itemCache = ok and s or nil
    return itemCache
end

-- Fishing (Flow Actions), one press per step: at a fishing step without your
-- pole on, equip it; water that asks more than your skill, the food that makes it
-- up (26.53.61: FishSkill.lua); pole on with no lure, the best lure you carry; line
-- out, reel in (only with a buff key: the key is turned into Interact, a
-- mouse click can't reach the bobber); else cast.
local function pickFish(ctx)
    local X = ns.actions
    if not (ctx and X and X.EquipStep and X.LureStep and X.ReelStep and X.CastStep) then return nil end
    -- (0.35.512) Fishing is the target button's: this one is your weapon back, while the pole is on.
    -- (0.35.521: only when switched that way; by default this button fishes.)
    if X.FishOnTarget and X.FishOnTarget() then
        local okW, back = pcall(X.WeaponBack, false)
        return okW and back or nil
    end
    local steps = { X.EquipStep, ns.fishSkill.Step, X.LureStep, (cfg().key or cfg().key2) and X.ReelStep or nil, X.CastStep }
    for i = 1, 5 do
        if steps[i] then
            local ok, s = pcall(steps[i], ctx)
            if ok and s then return s end
        end
    end
end

-- Nothing due: your buff spells and buff items still on, the one running
-- out first (read with the bags, at most once a second).
local upAt, upCache = -10, nil
local function pickUpcoming(spells)
    local now = GetTime()
    if now - upAt >= 1 then
        upAt = now
        local ok, items = pcall(BI and BI.UpcomingItems or function() return {} end)
        upCache = ok and items or {}
    end
    local cands = {}
    for _, c in ipairs(spells or {}) do cands[#cands + 1] = c end
    for _, c in ipairs(upCache or {}) do
        if BI.Offer(c.step) then cands[#cands + 1] = { step = c.step, left = c.left } end
    end
    return BB.Soonest(cands)
end

local function fightNear(ctx)
    if not (BI and BI.FightNear) then return true end   -- can't tell: as before, bright
    local ok, near = pcall(BI.FightNear, ctx)
    return ok and near and true or false
end

-------------------------------------------------------------------------------
-- The button
-------------------------------------------------------------------------------

local btn, tex, label, keyText, modTag, timer, sweep, edge
local shownText          -- what the secure button is set to, to skip repeats
local setStep            -- the step it was set to
local lastCast           -- the buff spell you last cast (held for fights)
local buffSpells = {}    -- every buff spell this button has shown
local current            -- what it shows now

local function spellTex(spell) return spell and select(2, A.SpellInfo(spell)) end

local function itemId(s) return s and s.item and tonumber(tostring(s.item):match("(%d+)")) end

local function itemTex(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
end

local function describe(s)
    if not s then return "" end
    if s.idle then return "nothing due (dim)" end
    if s.type == "sit" or s.type == "wait" or s.type == "interact" then return s.type end
    if s.type == "clear" then return "clear target" end
    if not (s.spell or s.item) then return ns.stepPress.Text(s) end
    if s.spell then return "spell " .. s.spell .. " @" .. tostring(s.unit or "player") end
    return "item " .. tostring(s.item) .. " slot " .. tostring(s.targetSlot) .. (s.unit and (" @" .. s.unit) or "")   -- (not a name: what's compared)
end

local function setAction(s)
    if InCombatLockdown() or not btn then return end
    local text = describe(s)
    if text == shownText then return end
    shownText, setStep = text, s
    -- (26.52.25: twice: for the mouse, and for its key, which clicks as EP.KEY: EmptyPress.lua.)
    local function put(a, v)
        btn:SetAttribute(a, v)
        btn:SetAttribute("*" .. a .. "-" .. ns.emptyPress.KEY, v)
    end
    -- (What each kind of step sets: StepPress.lua, the same for every button. Sit, reel in: the key does it, applyKey.)
    for a, v in pairs(ns.stepPress.Attrs(s, s and ns.SecureUnit(s.unit or "player") or nil)) do put(a, v or nil) end
end

-- (26.52.115) After a fight: the game's form handler may have changed the key (FormFollow.lua), so it's written again.
function BB.Forget() shownText = nil end

-- Its keys: one, or two ("we should support 2 key binds for the buff bar
-- too", 0.35.231), as Flow's own key has. Pure: from its saved settings.
function BB.KeysOf(c)
    local out = {}
    if c and c.key then out[#out + 1] = c.key end
    if c and c.key2 and c.key2 ~= c.key then out[#out + 1] = c.key2 end
    return out
end
function BB.Keys() return BB.KeysOf(cfg()) end
local function keyLabel() return ns.keyNames.ShortOf(BB.Keys()) end

-- Pure: does the self button fade by your health for this step? Not a held modifier's
-- preview (s.mod), not while its edge pulses (a heal is wanted: then it must show). wants: HF.Wants(s).
function BB.FadeWanted(s, pulsing, wants)
    if not wants then return false end
    if type(s) == "table" and s.mod then return false end
    if pulsing then return false end
    return true
end
local function paint(s, bright)
    if not btn then return end
    local id = itemId(s)
    local t = s and (s.icon or (s.spell and spellTex(s.spell)) or (id and itemTex(id)))
    tex:SetTexture(t or "Interface\\Icons\\INV_Misc_QuestionMark")
    tex:SetDesaturated(not bright)
    btn:SetAlpha(bright and 1 or 0.55)
    -- (0.35.517) A healing suggestion: drawn by the game only at 90% health or less (HealthFade.lua).
    local HF = ns.healthFade
    local extras = true
    if HF then
        -- (0.35.575: "the image will just disappear ... I just get the full color of whatever that
        -- background is". The fade hid the whole button above 90% health for a heal, and the
        -- held-modifier preview (Shift or Ctrl held: its heal) or a heal Flow wants (the edge
        -- pulsing orange, which sets the edge's alpha itself) left a bare edge. Neither fades now.)
        local pulsing = ns.pulse and ns.pulse.Has and ns.pulse.Has(edge) or false
        local fade = BB.FadeWanted(s, pulsing, HF.Wants(s))
        pcall(HF.ApplyAll, { tex, edge, label, keyText }, fade)
        extras = HF.Extras(s, HF.Working())
        if fade ~= BB.fadeShown then
            BB.fadeShown = fade
            ns:Log("selfbutton", string.format("health fade %s: %s (held %s, pulsing %s, fight %s; %s)", fade and "on" or "off",
                tostring(s and (s.spell or s.item) or "nothing"), tostring(s and s.mod or "-"), tostring(pulsing),
                tostring(InCombatLockdown()), tostring(HF.state or "?")))
        end
    end
    btn.flowNoExtras = (not extras) or nil   -- (Sheen.lua: no glint round a suggestion that may not be drawn)
    -- (0.35.992) The sparks are on the one spell to press next (FightMark.lua); 0.35.505 ran them here while "worth pressing".
    local name = s and ((s.type == "sit" and "Sit by the fire") or (s.type == "wait" and "Stay sitting")
        or s.spell or (id and A.ItemInfo and A.ItemInfo(id)) or s.label) or ""
    if s and s.target then name = name .. " on " .. s.target end
    if s and s.later then name = name .. " (" .. BB.Left(s.left) .. ")" end
    label:SetText(name)
    -- Docked: the held modifier on its own line above the bind ("CTRL +"
    -- over "E / MB4"); on its own: in the bind's place, as before.
    local held = s and s.mod and BB.Docked() and ns.HeldTagShown() and ns.careKeys and ns.careKeys.LABEL[s.mod] or nil
    if modTag then
        modTag:SetText(held and (held .. " +") or "")
        modTag:SetShown(held ~= nil)
    end
    keyText:SetText((not held and s and s.press and ns.HeldTagShown()) or keyLabel())   -- (0.35.838: "SHIFT+" hidden with the press names)
    -- Its cooldown counted down, and red when its target is out of reach (as
    -- Flow's icon does it).
    local cd, reach = "", true
    if s and s.spell then
        local okC, start, dur = pcall(A.CooldownRaw, s.spell)
        if okC and ns.CooldownText then cd = ns.CooldownText(start, dur, GetTime()) or "" end
        local unit = s.unit
        if unit and unit ~= "player" and unit ~= "auto" and unit ~= "mouseover" and A.InRange then
            local okR, inRange = pcall(A.InRange, s.spell, unit)
            if okR then reach = inRange ~= false end
        end
    end
    if sweep and s and (s.spell or s.item) and ns.SetCooldownFrame then
        -- (0.35.935) An item's time left too (a potion, a bandage: only a spell's was written), and where
        -- the game counts a hidden time itself (a fight), its number alone.
        local okS, how, start, dur = pcall(ns.SetCooldownFrame, sweep, s)
        if okS and ns.GameCounts(how) then cd = ""
        elseif okS and s.item and ns.CooldownText then cd = ns.CooldownText(start, dur, GetTime()) or "" end
    elseif sweep then pcall(sweep.SetCooldown, sweep, 0, 0) end
    if timer then timer:SetText(cd) end
    -- (0.35.992) What it's waiting for (mana, rage, energy), as every other face shows it (PowerBar.lua, PressFace.lua).
    btn.tex, btn.timer, btn.sweep = tex, timer, sweep
    if ns.PaintPower then pcall(ns.PaintPower, btn, s) end
    if reach then tex:SetVertexColor(1, 1, 1) else tex:SetVertexColor(1, 0.3, 0.3) end
end

-- (0.35.617) The same tooltip as every Flow button (ButtonTip.lua).
function BB.TipInfo()
    local s = current
    local notes = {}
    if s and s.later then notes[#notes + 1] = "Next buff to run out: " .. BB.Left(s.left) .. " left." end
    if s and s.faded then
        notes[#notes + 1] = "Faded: no fight near yet. It lights up when you're about to fight (an enemy targeted, a kill step, or just after a fight). Press it whenever you like."
    end
    local key = cfg().key
    local K = ns.careKeys
    local plan = K and K.plan or {}
    return { step = s, presses = { shift = plan.shift, ctrl = plan.ctrl, alt = plan.alt, more = plan.more },
             key = key and ns.keyNames.Short(key) or nil, keyFull = ns.keyNames.Full(key),
             locked = InCombatLockdown() and ("In a fight it holds " .. tostring(s and s.spell or "nothing") .. " (it can't change mid-fight).") or nil,
             notes = (#notes > 0 and notes) or (not key and { "No key yet: Flow Settings, Your easy key." }) or nil,
             menu = "Right-click: its jobs, and its set-up." }
end
if ns.buttonTip then ns.buttonTip.Register(2, BB.TipInfo) end

-- The same size as Flow's icon (was 40: "make the self button look much like
-- the target button", 0.35.209); its blue edge tells the two apart.
BB.SIZE = 52
-- Docked: joined to Flow's icon, right under it, so the two read as one
-- block ("an option to join or dock buff to easy", 0.35.228). The buff
-- button's icons hang from its top edge, the modifier names sit once
-- between the two rows, and both spell names go below the lot.
BB.DOCK_GAP = 17     -- between the two rows: room for the modifier names (and Flow's edge, round its icon since 0.35.256)
-- (Docked unless you took it off: the default since 0.35.240.)
function BB.DockWanted(saved) return saved ~= false end
function BB.Docked() return BB.DockWanted(cfg().dock) and _G.FlowCastButton ~= nil end
-- Docked, it has a size of its own (0.35.253: "hover the self button and
-- scroll to resize it, independent of the target button"): Ctrl + mouse wheel
-- over it. Until you've set one it's the size of Flow's icon.
-- Pure: saved: your docked size or nil; main: Flow's icon's size.
function BB.DockScale(saved, main)
    local s = tonumber(saved) or tonumber(main) or 1
    return ns.ClampScale and ns.ClampScale(s) or s
end
-- Pure: the size one wheel notch gives (a tenth up or down, within the limits).
function BB.DockScaleStep(now, delta)
    local step = ns.SCALE_STEP or 0.1
    local s = (tonumber(now) or 1) + (delta > 0 and step or -step)
    return ns.ClampScale and ns.ClampScale(s) or s
end
-- One wheel notch over the docked button. true: done here.
function BB.DockWheel(delta)
    if not BB.Docked() or not btn or InCombatLockdown() then return false end
    cfg().dockScale = BB.DockScaleStep(btn:GetScale(), delta)
    BB.Place()
    return true
end
-- Puts the button where it belongs: docked, where you left it, or (never
-- moved) just left of the Flow button. Out of a fight only.
function BB.Place()
    if not btn or InCombatLockdown() then return false end
    local main = _G.FlowCastButton
    btn:ClearAllPoints()
    if label then label:ClearAllPoints() end
    if keyText then keyText:ClearAllPoints() end
    if BB.Docked() then
        btn:SetScale(BB.DockScale(cfg().dockScale, main:GetScale()))
        -- (0.35.555: in a row with buttons 3 and 4 it moves aside for them: ExtraButton.lua.)
        local X = ns.extraButtons
        local dx = X and X.SelfX and X.SelfX() or 0
        btn:SetPoint("TOP", main, "BOTTOM", dx * (main:GetScale() or 1) / (btn:GetScale() or 1), -BB.DOCK_GAP)
        -- Docked: its name under it from its left edge, its key at its top
        -- right (Flow's own key is at Flow's bottom right: the two sit together
        -- beside the gap). Only in this mode: on its own it's as it always was.
        -- (Mirrored when the small icons run to the right: 0.35.324.)
        local right = ns.SelfSide and ns.SelfSide() == "right"
        BB.placedSide = right and "right" or "left"
        if label then
            -- (0.35.583: its name runs away from the middle of the screen: Display.lua ns.TextAway.)
            local edge, justify = ns.TextAway(right and "right" or "left")
            label:SetPoint("TOP" .. edge, btn, "BOTTOM" .. edge, 0, -2)
            label:SetJustifyH(justify)
            label:SetWidth(170)
        end
        if keyText then
            if right then keyText:SetPoint("RIGHT", btn, "LEFT", -6, 0) else keyText:SetPoint("LEFT", btn, "RIGHT", 6, 0) end
        end
        return true
    end
    if label then
        -- (0.35.583: on its own too, away from the middle of the screen.)
        local edge, justify = "RIGHT", "RIGHT"
        if ns.TextAway and ns.ButtonSide then edge, justify = ns.TextAway(ns.ButtonSide(btn)) end
        label:SetPoint("TOP" .. edge, btn, "BOTTOM" .. edge, 0, -3)
        label:SetJustifyH(justify)
        label:SetWidth(110)
    end
    -- (0.35.584: its key beside it, toward the middle of the screen, not above it.)
    if keyText then
        if ns.ButtonSide and ns.ButtonSide(btn) == "right" then keyText:SetPoint("RIGHT", btn, "LEFT", -6, 0)
        else keyText:SetPoint("LEFT", btn, "RIGHT", 6, 0) end
    end
    if ns.RestorePlace and (cfg().point or not main) then
        ns.RestorePlace(btn, cfg(), -60, -160)
    elseif main then
        if ns.ClampScale then btn:SetScale(ns.ClampScale(cfg().scale or 1)) end
        btn:SetPoint("RIGHT", main, "LEFT", -12, 0)
    else
        btn:SetPoint("CENTER", UIParent, "CENTER", -60, -160)
    end
    return true
end
function BB.SetDock(on)
    if InCombatLockdown() then return false end
    cfg().dock = on and true or false
    BB.Place()
    if ns.careKeys and ns.careKeys.Apply then pcall(ns.careKeys.Apply) end
    return true
end
function BB.Shown() return btn ~= nil and btn:IsShown() end
-- (Unreleased) "When I drag by control right click off of the flow button, that is going to turn on the
-- self or buff button ... and dragging it back on top of the flow button turns it off." The switch in
-- the settings is still there; these two do the same as it.
-- Can it be pulled out of Flow's button now? (Off, built, out of a fight.)
function BB.CanPullOut()
    return btn ~= nil and not BB.On() and not InCombatLockdown()
end
-- Turn it on, free, its centre under the mouse; its move handle (to drag it on from there), or nil.
function BB.PullOut()
    if not BB.CanPullOut() then return nil end
    BB.Set(true)
    cfg().dock = false
    BB.Place()
    if not btn:IsShown() then btn:Show() end
    local cx, cy = GetCursorPosition()
    local e = btn:GetEffectiveScale() or 1
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / e, cy / e)
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
    return BB.handle
end
-- Turn it off (dropped on Flow's button): its work goes back to Flow's button. Next time it's turned
-- on it sits as your button layout says (docked unless the layout is Free).
function BB.PutAway()
    if InCombatLockdown() then return false end
    local J = ns.buttons
    -- (0.35.716, review of pull request 47) Not with buttons 3 and 4 up: turning the self button off sets the
    -- count to one and would take them (and their jobs) away on a drag that happened to end over button 1.
    if J and J.Count and J.Count() > 2 then
        ns:Print("Flow buttons: with buttons 3 and 4 up, button 2 stays (Flow Buttons sets how many).")
        return false
    end
    local dock = true
    if J and J.DockFor and J.Layout then dock = J.DockFor(J.Layout()) end
    cfg().dock = dock
    BB.Set(false)
    if btn and btn:IsShown() then btn:Hide() end
    return true
end
-- What the button shows now (the step), or nil. (CareKeys.lua: nothing twice.)
function BB.Current() return current end
-- (0.35.837) Button 1's key after a kill: the first thing due about you, or nil (Display.lua asks
-- when your rotation and Flow Actions have nothing for it).
function BB.RestKey()
    if not BB.On() or not BB.restAt or not BB.Holds(BB.restAt, GetTime()) then return nil end
    local ctx = E.lastCtx
    local J = ns.buttons
    -- (0.35.843: only while button 1 has the Rest job: the jobs on its menu are what it casts. 26.53.4: or the Buffs job.)
    local planned1 = J ~= nil and J.Has ~= nil and not (J.Has(1, "rest") or J.Has(1, "buffs")) or false
    return BB.RestKeyOf(BB.restList, BB.RestKeyOn(), InCombatLockdown(), ctx ~= nil and ctx.hostile == true and ctx.near ~= false, planned1)
end

local function build()
    btn = CreateFrame("Button", "FlowBuffButton", UIParent, "SecureActionButtonTemplate")
    btn:SetSize(BB.SIZE, BB.SIZE)
    btn:SetFrameStrata("MEDIUM")   -- (under the game's own windows: the game menu, Settings; 0.35.163)
    -- (Placed at the end, once its texts exist: BB.Place.)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    -- (0.35.564) Right-click never casts: it opens the buttons' menu (Buttons.lua), as the
    -- target button's does. ("*" covers Shift, Ctrl and Alt + right-click too.)
    ns.emptyPress.Quiet(btn)   -- (26.52.25: a modifier with nothing on it does nothing, never the key's own)
    btn:SetAttribute("*type2", "macro")
    btn:SetAttribute("*macrotext2", "")
    btn:HookScript("OnClick", function(_, mouse, down)
        if mouse == "RightButton" and not down and ns.buttons then ns.buttons.OpenMenu(2) end   -- (26.51.47: in a fight too)
    end)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    local e = ns.ICON_EDGE or 3   -- (the same edge as round Flow's icon)
    bg:SetPoint("TOPLEFT", -e, e); bg:SetPoint("BOTTOMRIGHT", e, -e)
    bg:SetColorTexture(0.1, 0.6, 1, 0.9)   -- blue edge: the self button
    edge = bg
    tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetWidth(110)
    label:SetTextColor(0.5, 0.8, 1)
    -- Its key above it, as on Flow's icon (same font and size).
    keyText = btn:CreateFontString(nil, "OVERLAY")
    keyText:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    keyText:SetPoint("BOTTOM", btn, "TOP", 0, 2)   -- (BB.Place puts it at the top right when docked)
    modTag = btn:CreateFontString(nil, "OVERLAY")
    modTag:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    modTag:SetPoint("BOTTOMLEFT", keyText, "TOPLEFT", 0, 2)
    modTag:SetTextColor(0.4, 1, 0.4)
    modTag:Hide()
    BB._keyText, BB._modTag = keyText, modTag   -- (tests)
    -- The global cooldown and its spell's own, swept over the icon as on Flow's.
    sweep = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    sweep:SetAllPoints()
    if sweep.SetHideCountdownNumbers then sweep:SetHideCountdownNumbers(true) end
    -- Its spell's cooldown, counted down on the icon as on Flow's (0.35.228).
    timer = btn:CreateFontString(nil, "OVERLAY")
    timer:SetFont(STANDARD_TEXT_FONT, 18, "THICKOUTLINE")
    timer:SetPoint("CENTER", 0, 0)
    timer:SetTextColor(1, 0.95, 0.7)
    -- (0.35.1009) Named on the button as soon as they're made: they were named only at its first paint,
    -- so a button 2 not painted yet read as a face with no picture, timer or sweep (PressFace.lua).
    btn.tex, btn.timer, btn.sweep = tex, timer, sweep
    BB.Place()
    if ns.Placed then ns.Placed(btn, BB.Place) end   -- (0.35.547: put back after login and when the screen changes)
    btn:SetScript("OnEnter", function(self) ns.buttonTip.Show(self, 2, "ANCHOR_LEFT") end)   -- (0.35.617: as every Flow button)
    btn:SetScript("OnLeave", function(self) ns.buttonTip.Hide(self) end)
    -- A step's own work before the press (the pole: remember your weapons,
    -- so they go back on when you leave), as on the Flow key.
    btn:HookScript("PreClick", function()
        if current and current.before and not InCombatLockdown() then pcall(current.before) end
    end)
    btn:HookScript("PostClick", function(self, _, down)
        if down == false then return end
        -- (A cast from it is Flow's suggestion, not a choice of yours: Cast.lua.)
        if current and ns.cast and ns.cast.NotePress then ns.cast.NotePress(current.spell) end
        -- By mouse (the pointer is on it) or by its key: counted, and said in the log.
        local mouse = self:IsMouseOver() and true or false
        if mouse then BB.byMouse = (BB.byMouse or 0) + 1 else BB.byKey = (BB.byKey or 0) + 1 end
        if current and not current.idle and not InCombatLockdown() then
            ns:Log("action", "self button pressed" .. (mouse and " (mouse)" or "") .. ": " .. describe(current))
        end
    end)
    -- Ctrl: drag to move, mouse wheel to resize. Same as the Flow button.
    -- (Docked it goes where Flow's icon goes: dragging it drags Flow's button,
    -- and the two move as one (0.35.315: "when they're docked, it doesn't
    -- seem to move them"); its wheel resizes it alone, and the one note under
    -- both is Flow's.)
    if ns.MoveHandle then BB.handle = ns:MoveHandle(btn, { name = "button 2", save = cfg, pane = "buttons", paneAt = 2, tip = function(tt) ns.buttonTip.Fill(tt, 2, true) end,
        edit = true, menu = function() if ns.buttons then ns.buttons.OpenMenu(2) end end,   -- (0.35.858: edit mode)
        fixed = function() return BB.Docked() end, quiet = function() return BB.Docked() end,
        dragVia = function() return BB.Docked() and ns.cast and ns.cast.handle or nil end,
        wheel = function(delta) return BB.DockWheel(delta) end,
        -- (Unreleased: Ctrl + right-drag pulls it away from Flow's button; Ctrl + right-click docks it again.)
        -- (Unreleased: let go of it, free, over Flow's button and it's turned off.)
        pair = { docked = function() return BB.Docked() end, dock = function(on) return BB.SetDock(on) end,
            merge = { onto = function() return _G.FlowCastButton end, off = function() return BB.PutAway() end } } }) end
    btn:Hide()
end

-------------------------------------------------------------------------------
-- Why a click on the self button might not cast (0.35.291)
-------------------------------------------------------------------------------
-- "Clicking on the self button doesn't cast it." Its key works (the log has
-- the presses), so either something lies over the button and takes the
-- click, or the click arrives and the game doesn't act on it. The log now
-- says whether a press came by mouse, and /flow selfbutton why (also in the
-- diagnostics) lists every frame that takes clicks and lies over the button.

-- Pure: do two rectangles ({ left, bottom, width, height }, screen units) overlap?
function BB.Overlaps(a, b)
    if not (a and b and a[1] and b[1] and a[3] and b[3]) then return false end
    return a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4]
end
-- Pure: is a frame at this strata and level drawn over one at that?
BB.STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function BB.Above(strataA, levelA, strataB, levelB)
    local a, b = BB.STRATA[strataA or ""] or 0, BB.STRATA[strataB or ""] or 0
    if a ~= b then return a > b end
    return (levelA or 0) > (levelB or 0)
end
-- Every value read from another add-on's or the game's frame is unwrapped
-- first (ns.api.Safe: nil when the game hides it). Testing a hidden one was
-- blocked and logged "taint from Flow" each time this looked (0.35.315).
local function safe(v) return ns.api.Safe(v) end
local function rectOf(f)
    local ok, l, b, w, h = pcall(f.GetRect, f)
    if not ok then return nil end
    l, b, w, h = safe(l), safe(b), safe(w), safe(h)
    if not (l and b and w and h) then return nil end
    local s = safe(f:GetEffectiveScale()) or 1
    return { l * s, b * s, w * s, h * s }
end
local function nameOf(f)
    local n = f.GetName and safe(f:GetName())
    if n then return n end
    local p = f.GetParent and f:GetParent()
    local pn = p and p.GetName and safe(p:GetName())
    return pn and ("a child of " .. pn) or "an unnamed frame"
end
-- The frames that take clicks, are on screen and lie over the button.
function BB.Covering()
    local out = {}
    if not (btn and btn:IsVisible() and EnumerateFrames) then return out end
    local mine = rectOf(btn)
    if not mine then return out end
    local strata, level = btn:GetFrameStrata(), btn:GetFrameLevel()
    local f = EnumerateFrames()
    local seen = 0
    while f and seen < 20000 do
        seen = seen + 1
        local ok, hit = pcall(function()
            if f == btn or (f.IsForbidden and safe(f:IsForbidden()) ~= false) then return false end
            if not (safe(f:IsVisible()) and safe(f:IsMouseEnabled())) then return false end
            if not BB.Above(safe(f:GetFrameStrata()), safe(f:GetFrameLevel()), strata, level) then return false end
            return BB.Overlaps(rectOf(f), mine)
        end)
        if ok and hit then out[#out + 1] = nameOf(f) .. " (" .. tostring(safe(f:GetFrameStrata())) .. " " .. tostring(safe(f:GetFrameLevel())) .. ")" end
        f = EnumerateFrames(f)
    end
    return out
end
-- look: also look for frames over the button (it reads every frame in the
-- game: only when you ask, /flow selfbutton why; the diagnostics don't).
function BB.WhyLines(look)
    local out = {}
    if not btn then return { "self button: not built (it's off)" } end
    out[#out + 1] = string.format("self button: %s; shown: %s; takes clicks: %s; at %s level %d; scale %.2f",
        BB.On() and "on" or "off", tostring(btn:IsShown()), tostring(btn:IsMouseEnabled()),
        tostring(btn:GetFrameStrata()), btn:GetFrameLevel(), btn:GetScale())
    out[#out + 1] = string.format("  set to cast: type %s, spell %s, item %s, on %s", tostring(btn:GetAttribute("type")),
        tostring(btn:GetAttribute("spell")), tostring(btn:GetAttribute("item")), tostring(btn:GetAttribute("unit")))
    -- (0.35.808) Why the key shows what it shows, and what a held press would show (holding Ctrl
    -- once showed a hidden button's old spell: these lines tell a stale picture from a held one).
    out[#out + 1] = string.format("  its key: %s; with nothing due: %s; shows now: %s; hidden picture: %s",
        tostring(BB.keyWhy or "not worked out yet (in a fight, or off)"), ns.buttonsStay and ns.buttonsStay.Words(2) or "?",
        tostring(current and (current.spell or current.item or current.label) or "nothing"), tostring(BB.hiddenPaint or "-"))
    local K = ns.careKeys
    local okH, held = pcall(function() return K and K.HeldStep and K.HeldStep() end)
    out[#out + 1] = string.format("  a press held now: %s (its presses on: %s)",
        okH and held and (tostring(held.mod) .. " -> " .. tostring(held.spell or held.item)) or "none",
        tostring(K and K.Active and K.Active() or false))
    -- (0.35.837) Button 1 after a kill: where its key came from, and what's due about you now.
    local due = {}
    for i, s in ipairs(BB.restList or {}) do if i <= 6 then due[#due + 1] = tostring(s.spell or s.item) end end
    local shownKey = E.shown
    out[#out + 1] = string.format("  button 1's key from: %s (%s); rests you after a fight: %s; due about you: %s",
        tostring(E.keyFrom or "not worked out yet"), tostring(shownKey and (shownKey.spell or shownKey.item) or "nothing"),
        BB.RestKeyOn() and "on" or "off", #due > 0 and table.concat(due, ", ") or "nothing")
    for _, l in ipairs(BB.PoleLines and BB.PoleLines() or {}) do out[#out + 1] = l end
    if look then
        local okC, list = pcall(BB.Covering)
        if okC then BB.lastCover, BB.lastCoverAt = list, date("%H:%M:%S") end
        if okC and #list > 0 then
            out[#out + 1] = "  OVER IT (these take the click before it does): " .. table.concat(list, "; ")
        else
            out[#out + 1] = "  nothing that takes clicks lies over it" .. (btn:IsVisible() and "" or " (it isn't on screen now, so this can't be checked)")
        end
    end
    if BB.lastCover then
        out[#out + 1] = string.format("  while it was on screen at %s: %s", tostring(BB.lastCoverAt),
            #BB.lastCover > 0 and ("OVER IT: " .. table.concat(BB.lastCover, "; ")) or "nothing over it")
    end
    out[#out + 1] = "  cast on key down: " .. tostring(GetCVar and GetCVar("ActionButtonUseKeyDown"))
    return out
end

-- Key: an override binding, like Flow's own key (your bindings never change).
-- While its step is one the game does by a key (your line is out: Interact reels it in; a campfire: Sit/Stand), the
-- key is that command instead (keyCommand, StepPress.lua SP.Command); else it clicks this button.
local pendingKey = false
local keyCommand
local applyKey
local owner = ns.binds.Owner("button 2", { state = function() return keyCommand end, back = function(was) keyCommand = was end, remake = function() applyKey() end, feature = "button 2" })
-- (26.53.171) As button 1's (Cast.lua): its key is yours again, with its presses (CareKeys.lua).
ns:Register("fallBack", "button 2", {
    words = "Flow's button 2 had an error, so its key does what it did before Flow. /reload tries Flow's again.",
    many = ns.fallBack.LONG,
    back = { { "your own key", function() ns.binds.LetGo("button 2") end } },
})
applyKey = function()
    if InCombatLockdown() then pendingKey = true return end
    pendingKey = false
    ns.binds.Clear(owner)
    for _, key in ipairs(BB.On() and BB.Keys() or {}) do
        ns.stepPress.Bind(owner, key, keyCommand, "FlowBuffButton", ns.emptyPress.ClickFor(key))
    end
    ns.emptyPress.BindRest()
    if keyText then keyText:SetText(keyLabel()) end
end
local function setKeyCommand(cmd)
    if cmd == keyCommand then return end
    keyCommand = cmd
    applyKey()
end
function BB.KeyCommand() return keyCommand end
-- Back to a click before a fight (bindings can't change during one).
ns:On("PLAYER_REGEN_DISABLED", function()
    setKeyCommand(nil)
end)

local function fresh() return BB.BuffDue() end

-- Pure: a buff item, unless it would be wasted now (BI.ItemStep's soon: no fight ahead, a city).
function BB.NotSoon(s) return s and not s.soon and s or nil end
-- (26.53.4) Pure: your buffs as worked out a tenth of a second ago, less the one you cast since: the next one stands on the
-- key at once, so a second press never casts the first again. just(spell) -> cast on yourself a moment ago?
function BB.Uncast(first, more, just)
    local out = {}
    for _, s in ipairs(more or {}) do if not just(s.spell) then out[#out + 1] = s end end
    if first and first.unit ~= "target" and just(first.spell) then first = table.remove(out, 1) end
    return first, more and out or nil
end
-- (0.35.567) What each of the jobs about you would do now, for button 3 or 4
-- (ExtraButton.lua): { buffs, items, recover, cure, camp } (each a step or nil).
-- at: the moment it's asked for (nil: now).
function BB.JobSteps(at)
    local ctx = actionCtx()
    local now = BB.Holds(liveAt, at or GetTime())
    local buffs, more = BB.Uncast(BB.BuffDue(at), now and liveBuffs or nil, ns.buffCycle.JustMine)
    return {
        buffs = buffs,
        buffsMore = more,
        items = pickItem(ctx),
        recover = now and BI.Offer(liveRecover) or nil,
        cure = now and liveCure or nil,
        camp = pickCamp(ctx),
    }
end

local function tick()
    BB.pokeNow = nil
    if not btn then return end
    if not BB.On() then
        if not InCombatLockdown() and btn:IsShown() then btn:Hide() end
        return
    end
    -- A modifier held: the icon becomes what that press casts ("holding
    -- modifiers should update the self button as well", 0.35.228).
    -- (0.35.736) Only the picture changes: it stays as bright (and its sparks as they were) as the
    -- key itself. Holding Ctrl lit the button up and ran its sparks, so they came and went with Ctrl.
    -- (0.35.864) Only with "Show the modifier's spell on the big button" ticked (HeldRing.lua, off by
    -- default); else the icon stays its key's own and the held press is ringed among the small icons.
    local HR = ns.heldRing
    local heldStep = ns.careKeys and ns.careKeys.HeldStep and ns.careKeys.HeldStep(HR.BigMod(HR.Mod()) or false) or nil
    if heldStep and btn:IsShown() then
        paint(heldStep, BB.HeldBright(BB.lastBright, InCombatLockdown()))
        BB.heldShown = true
        return
    end
    -- (0.35.567: your buffs only when they're this button's job: on button 3 or 4 they show there.)
    local live = jobHere("buffs") and fresh() or nil
    if live and live.spell then buffSpells[live.spell] = true end
    if InCombatLockdown() or ns.firstUp.Holds() then   -- (just loaded into a fight: it holds what it was given)
        BB.Glow(false)
        -- The button holds what it was set to at the pull; bright when the
        -- rotation wants that spell again.
        local held = btn:GetAttribute("spell")
        current = held and { spell = held, reason = live and live.reason } or nil
        -- (Bright too while Flow wants a heal and this key heals: CareKeys.lua.)
        local wanted = ns.careKeys and ns.careKeys.HealWanted and ns.careKeys.HealWanted() or false
        -- (0.35.995) A fight spell on this key (Ferocious Bite, by the fight's order) is bright all fight. It was
        -- faded to 0.55 and greyed, its blue edge showing through, unless the buff rotation wanted that very spell:
        -- "a faded blue overlay, almost like I can't cast it", with 3 combo points and the energy to cast. Grey now
        -- means only what it means on every other face: it can't be cast yet (the countdown and the bar say why).
        local FO = ns.fightOrder
        local okI, index = pcall(function() return FO and FO.On and FO.On() and FO.Index() or nil end)
        local fightSpell = okI and index and held and index[held] ~= nil or false
        if current then
            paint(current, BB.FightBright(live and live.spell == held or false, wanted, fightSpell))
            if fightSpell and ns.StepStatus and ns.StatusLook then
                local okS, txt, tv = pcall(ns.StepStatus, current, GetTime())
                if okS then tex:SetDesaturated((ns.StatusLook(txt, tv))) end
            end
        end
        -- Flow wants a heal and this key casts it: its edge takes the
        -- suggestion's orange, on the beat (Pulse.lua); else its own blue.
        if wanted ~= BB.wanted then
            BB.wanted = wanted
            if wanted then
                local c = ns.pulse.COLOR
                edge:SetColorTexture(c[1], c[2], c[3], 1)
                ns.pulse.Add(edge)
            else
                ns.pulse.Remove(edge)
                edge:SetColorTexture(0.1, 0.6, 1, 0.9)
            end
        end
        return
    end
    local ctx = actionCtx()
    -- (Out of a fight: its edge is its own blue again.)
    if BB.wanted then
        BB.wanted = false
        ns.pulse.Remove(edge)
        edge:SetColorTexture(0.1, 0.6, 1, 0.9)
    end
    -- (0.35.567: each part only when it's this button's job.)
    local recover = holds() and BB.MineFirst(jobHere("cure") and liveCure or nil, jobHere("recover") and BI.Offer(liveRecover) or nil) or nil
    local camp = pickCamp(ctx)
    if camp and camp.to ~= 2 then camp = nil end
    local itemBuff = jobHere("buffs") and pickItem(ctx) or nil
    -- (26.52.54) With "Out in the world" this button's alone, fishing comes with the job's other steps, by the plan.
    local fish = ns.stepPress.Owner("world") ~= 2 and pickFish(ctx) or nil
    local s = BB.Pick(live, itemBuff, recover, camp, fish, recover ~= nil and recover == liveCure)
    -- (0.35.843) Button 2's key is the one plan's (ButtonPlan.lua): its jobs, nothing twice. Nothing of
    -- its due now: it goes away, like buttons 3 and 4. Fishing stays its own while it fishes.
    local planKey   -- (0.35.948: what its key casts by the plan, due or not: "Always show" shows it)
    if ns.buttonPlan then
        local okR, row, anyDue = pcall(ns.buttonPlan.RowDue, 2, false)
        planKey = okR and row and row.key or nil
        s = okR and row and anyDue and row.key or nil
        -- (26.53.41: a buff of yours that's off goes on before you cast your line; while it's out, buffs wait.)
        if fish and not ns.buttonPlan.ActionFirst(fish.urgent and { urgent = true, key = "fish:reel" } or fish, s and s.keepUp and s or nil) then fish = nil end
        if fish then s = fish end
    end
    -- (0.35.837) What's due about you, for button 1's key after a kill (BB.RestKey).
    -- (0.35.845) With the plan: from button 1's own jobs, never this button's pick (BB.RestOptions).
    local J = ns.buttons
    local planned = ns.buttonPlan ~= nil and J ~= nil and J.Has ~= nil
    if itemBuff and itemBuff.soon and planned then itemBuff = nil end   -- (26.53.4: it would be wasted now)
    local okL, list = pcall(BB.RestList, BB.RestOptions(planned and function(job) return J.Has(1, job) end or nil, {
        pick = s, cure = liveCure, rest = holds() and liveRest or nil, buff = live,
        item = itemBuff or ((planned and J.Has(1, "buffs")) and BB.NotSoon(pickItem(ctx)) or nil) }))
    BB.restList, BB.restAt = okL and list or nil, GetTime()
    -- (Without the plan: when button 1 took this button's pick, the next one is this button's. With it,
    -- the plan already keeps whatever button 1's key holds off this button: BP.Plan pins it.)
    if not ns.buttonPlan then s = BB.AfterKey(BB.restList, s, E.shown) end
    BB.displaced = BB.Displaced(s, live, camp)
    -- Nothing due ("I don't want my self button always showing buffs: like the
    -- target button, if I need it show it, else what fits my target", 0.35.208):
    -- with an enemy targeted and heals on this key, your heal, ready; else the
    -- button goes away until something is due. "Always show my next buff"
    -- (Flow Settings) brings back the buff that runs out first.
    BB.keyWhy = s and ("due: " .. tostring(s.spell or s.item or s.type or s.label)) or nil
    -- (0.35.935) Which press is due when it isn't the key's own (the button shows for any of them).
    if s and ns.buttonPlan and ns.buttonPlan.DueNames and not fish then
        local okN, names = pcall(ns.buttonPlan.DueNames, 2, false)
        if okN and names and names ~= "" then BB.keyWhy = "due: " .. names end
    end
    -- (0.35.948) Shown and not pressed for a while: it goes quiet until something changes (ButtonsStay.lua).
    -- Not with an enemy targeted (a fight is near), nor while it fishes.
    local BS = ns.buttonsStay
    local gone
    if BS and ns.buttonPlan and ns.buttonPlan.DueIds and not (fish or (s and (s.urgent or s.fish))) then   -- (26.52.54: never while you fish)
        local hostileNow = E.lastCtx ~= nil and E.lastCtx.hostile == true or ns.startedLog.Attacked()
        local okI, ids, due = pcall(ns.buttonPlan.DueIds, 2, false)
        local okQ, q = pcall(BS.Quiet, 2, (s and not hostileNow and okI) and ids or nil, GetTime(), hostileNow, okI and due or nil)
        if s and okQ and q == true then gone = BS.QuietWords(BB.keyWhy); s = nil end
    end
    if not s then
        local K = ns.careKeys
        local ctxR = E.lastCtx
        local heal = K and K.Active() and K.plan and K.plan.key or nil
        local hostile = ctxR ~= nil and ctxR.hostile == true or ns.startedLog.Attacked()
        -- (0.35.808) Your stealth spell (a cat's Prowl, a rogue's Stealth), where your buffs are this button's.
        local standby
        if jobHere("buffs") and ns.spellRoles then
            local okS, st = pcall(BB.Standby, ns.spellRoles.All(), { inCombat = InCombatLockdown(), form = A.Form(),
                stealthed = BB.Stealthed(), knows = function(spell) return E:Knows(spell) end })
            standby = okS and st or nil
        end
        local what = BB.IdleWhat({ fill = BB.FillKey(), always = BB.NextBuff(), standby = standby, heal = heal, hostile = hostile,
            key = planKey and (planKey.spell or planKey.item) and planKey or nil })
        -- (26.53.296) Flow Look's key with none of them near: no reason to be up, but up for another it's still what the key does.
        local away = planKey and planKey.away
        if away and (what ~= "hide" or BB.FillKey()) then what, s = "look", planKey end
        BB.keyWhy = (gone or "nothing due") .. ": " .. what .. (standby and (" (ready spell " .. standby.spell .. ")") or "")
        if what == "look" then
            BB.keyWhy = "this button is kept up: Flow Look's key"
        elseif what == "standby" then
            s = standby
        elseif what == "key" then
            s = {}
            for k, v in pairs(planKey) do s[k] = v end
            s.standby, s.dim = true, true
            s.reason = "Nothing due: what this key casts now (this button is set to always show)."
        elseif what == "next" then
            s = pickUpcoming(holds() and liveNext or nil)
        elseif what == "heal" then
            s = { spell = heal.spell, unit = ns.buttons and ns.buttons.HealUnit(2) or "player", kind = "heal", standby = true,
                  dim = not hostile or nil,
                  reason = hostile and "Nothing to buff: your heal, ready for this fight. Shift, Ctrl, Alt and Ctrl + Shift with this key: the icons beside it."
                      or "Nothing due: what this key casts now, your heal. Shift, Ctrl, Alt and Ctrl + Shift with this key: the icons beside it." }
        else
            current = nil
            -- (0.35.686) "Button 2 after the target dies switches from heal to nothing when it is not
            -- visible; pressing the hotkey for the easy button should still work." Hidden, its key
            -- still casts your heal; only the picture goes away.
            local keep = BB.HiddenKey(heal, ns.buttons and ns.buttons.HealUnit and ns.buttons.HealUnit(2) or "player")
            setAction(keep)
            if keep and BB.hiddenWith ~= keep.spell then
                BB.hiddenWith = keep.spell
                ns:Log("buttons", "button 2 hidden: nothing due; its key still casts " .. tostring(keep.spell))
            elseif not keep then
                BB.hiddenWith = nil
            end
            setKeyCommand(away and ns.stepPress.Command(planKey) or nil)
            -- (0.35.736) A modifier just let go while the button still shows (Ctrl keeps it up to move it
            -- for a moment): the key's own spell again, never the press that was held ("if I let go, it's
            -- supposed to be Regrowth, and it just keeps it as Rejuvenation").
            -- (0.35.808) And every time what it would show changes while it's hidden: holding Ctrl shows
            -- the hidden button, and it showed the spell it last held ("it's just keeping whatever was the
            -- last set in there": Prowl, from when an enemy was targeted), not what its key casts now.
            local want = keep and keep.spell or "idle"
            if BB.HiddenRepaint(BB.heldShown, BB.hiddenPaint, want) then
                BB.heldShown = nil
                BB.lastBright = false
                BB.hiddenPaint = want
                paint(keep or BB.Idle(), false)
            end
            local keptUp = ns.buttonPreview and ns.buttonPreview.active
            -- (0.35.948) You just pressed it: it stays a few seconds from each press (ButtonsStay.lua).
            local okP, pressed = pcall(function() return BS and BS.PressedUp(2, GetTime()) end)
            pressed = okP and pressed or false
            if btn:IsShown() and not (keptUp or pressed) then btn:Hide() end   -- (0.35.577: not while Ctrl shows it to move)
            BB.NoteUp((keptUp or pressed) and btn:IsShown() or false,
                (keptUp and "edit mode shows every button") or (pressed and BS.PRESSED_WORDS) or gone or ns.extraButtons.AwayWords(BB.NothingWords(2), away))
            return
        end
    end
    current = s or BB.Idle()
    current.faded = s ~= nil and not BB.Bright(s, fightNear(ctx)) or nil
    setAction(s)
    setKeyCommand(ns.stepPress.Command(s))
    BB.lastBright = s ~= nil and not current.faded
    BB.heldShown = nil
    BB.hiddenPaint = nil
    paint(current, BB.lastBright)
    if not btn:IsShown() then btn:Show() end
    BB.Glow(ns.buttonPlan ~= nil and s ~= nil and ns.buttonPlan.CycleStep(2) == s)
    BB.NoteUp(true, BB.keyWhy)
end
-- (26.53.4) Its edge on the beat while the buff cycle is on its key; else its own blue.
function BB.Glow(on)
    ns.buffCycle.Glow(edge, on, function() edge:SetColorTexture(0.1, 0.6, 1, 0.9) end)
end
-- (0.35.935) Why button 2 is up or not, kept with buttons 3 and 4's (ExtraButton.lua X.NoteUp: the
-- diagnostics' "buttons up").
function BB.NoteUp(shown, why)
    local X = ns.extraButtons
    if not (X and X.NoteUp) then return end
    if X.NoteUp(2, shown, why, GetTime(), date("%H:%M:%S")) then
        ns:Log("buttons", string.format("button 2 %s: %s", shown and "shown" or "hidden", tostring(why)))
    end
end
-- Pure (0.35.736): how bright the button is while a modifier is held: as the key was. In a fight
-- the key is drawn bright when Flow wants it, and a held press is shown full, as it always was.
-- Pure: is the key's picture bright in a fight? sameAsLive: the buff rotation wants the spell it holds;
-- healWanted: Flow wants a heal and this key heals; fightSpell: it holds one of the fight's spells.
function BB.FightBright(sameAsLive, healWanted, fightSpell)
    return (sameAsLive or healWanted or fightSpell) and true or false
end
function BB.HeldBright(lastBright, inCombat)
    if inCombat then return true end
    return lastBright == true
end

-- (As button 1's: Cast.lua C.Build.)
function BB.Build()
    if BB.built then return true end
    if ns.firstUp.Locked() then return false end
    build()
    BB.built = true
    applyKey()
    return true
end
ns:OnLoad(function()
    ns.firstUp.Early("button 2", BB.Build)
    local driver = CreateFrame("Frame")
    local gap = ns.calm.Gap(0.25)
    -- (In a fight the key holds what it was given: an error there is one in its picture, and costs it nothing.)
    ns.perf.SetOnUpdate(driver, function()
        if BB.built then ns.fallBack[InCombatLockdown() and "Try" or "Run"]("button 2", tick) end
    end, function() return BB.pokeNow and 0 or gap() end)
end)
-- (FirstUp.lua) What its key casts, as plain values: the step Flow set, or what the game's form handler put there since.
function BB.Keep()
    local X = ns.extraButtons
    if not (btn and BB.On()) then return nil end
    local cast = X.AttrStep(btn)
    if not X.SameStep(setStep, cast) then
        setStep = cast
        if cast then cast.unit = btn:GetAttribute("unit") or "auto" end
    end
    return { step = ns.firstUp.Plain(setStep) }
end
function BB.Restore(k)
    shownText = nil
    setAction(k.step)
    current = k.step
    if k.step and not btn:IsShown() then btn:Show() end
end
ns:Register("firstUp", "button 2", { order = 30, keep = BB.Keep, run = function(k)
    if not BB.Build() then return false end
    if k and BB.On() then BB.Restore(k) end
    return true
end, paint = function() if btn and current and BB.On() then paint(current, true) end end })

ns:On("PLAYER_ENTERING_WORLD", applyKey)
ns:On("PLAYER_REGEN_ENABLED", function() if pendingKey then applyKey() end end)

-------------------------------------------------------------------------------
-- Back to your heal once the weapon is on, mid-fight (0.35.513).
--
-- A fight that starts with your fishing pole on leaves this button as
-- "weapon back" (0.35.512), and Flow can't change a button in a fight. The
-- game can: a state driver watches a condition the game itself checks ("a
-- fishing pole is equipped") and runs a few lines of the game's own secure
-- code when it changes. Those lines set this button back to the fight spell
-- it would have had. Flow only says beforehand, outside the fight, which
-- spell that is.
--
-- Whether this game runs state drivers and knows that condition isn't known
-- from outside it: what happened is counted and said in /flow buffbutton why
-- (the diagnostics). If it does nothing, the button just stays "weapon back"
-- for that fight, as in 0.35.512.
-------------------------------------------------------------------------------
BB.poleDriver, BB.poleFlips = "not built yet", 0
-- Pure: the condition for the game: "pole" while a fishing pole is equipped.
--   kind: the game's own name for that kind of weapon ("Fishing Poles")
function BB.PoleCondition(kind)
    if type(kind) ~= "string" or kind == "" then return nil end
    return "[equipped:" .. kind .. "] pole; none"
end
-- Pure: does the switch-back get armed for this fight? weapon: the button is
-- "weapon back"; spell: the fight spell it would have had, known; built: the driver is there
function BB.PoleArmed(weapon, spell, built)
    return weapon == true and type(spell) == "string" and built == true
end
local poleDriver
local function poleKind()
    local f = (C_Item and C_Item.GetItemSubClassInfo) or _G.GetItemSubClassInfo
    if not f then return nil end
    local ok, name = pcall(f, 2, 20)   -- (weapons, fishing poles)
    return ok and name or nil
end
local POLE_SNIPPET = [[
    if newstate ~= "pole" and self:GetAttribute("armed") == 1 then
        local b = self:GetFrameRef("btn")
        local spell = self:GetAttribute("fightspell")
        if b and spell then
            b:SetAttribute("item", nil)
            b:SetAttribute("target-slot", nil)
            b:SetAttribute("type", "spell")
            b:SetAttribute("spell", spell)
            b:SetAttribute("unit", "player")
            b:SetAttribute("*item-flowkey", nil)
            b:SetAttribute("*target-slot-flowkey", nil)
            b:SetAttribute("*type-flowkey", "spell")
            b:SetAttribute("*spell-flowkey", spell)
            b:SetAttribute("*unit-flowkey", "player")
        end
        self:SetAttribute("armed", 0)
    end
]]
local function buildPoleDriver()
    if poleDriver or not btn or InCombatLockdown() then return poleDriver end
    local cond = BB.PoleCondition(poleKind())
    if not (cond and RegisterStateDriver) then
        BB.poleDriver = "can't be built: " .. (RegisterStateDriver and "the game gives no name for fishing poles" or "this game has no state drivers")
        return nil
    end
    local ok, err = pcall(function()
        local h = CreateFrame("Frame", "FlowBuffPoleDriver", UIParent, "SecureHandlerStateTemplate")
        h:SetFrameRef("btn", btn)
        h:SetAttribute("armed", 0)
        h:SetAttribute("_onstate-flowpole", POLE_SNIPPET)
        RegisterStateDriver(h, "flowpole", cond)
        -- (Flow watches what the game decided, to repaint and to count it.)
        h:HookScript("OnAttributeChanged", function(_, name, value)
            if name == "state-flowpole" then
                BB.poleState, BB.poleFlips = value, (BB.poleFlips or 0) + 1
                pcall(BB.OnPole, value)
            end
        end)
        poleDriver = h
    end)
    BB.poleDriver = ok and ("built, watching " .. cond) or ("failed: " .. tostring(err))
    if not ok then ns:Log("cast", "the self button's weapon switch-back couldn't be built: " .. tostring(err)) end
    return poleDriver
end
-- The game says the pole went on or came off.
function BB.OnPole(value)
    if value == "pole" or not BB.poleFight or not InCombatLockdown() then return end
    -- (The game's own code has set the button to the spell: the picture follows.)
    local spell = BB.poleFight
    BB.poleFight = nil
    BB.poleSwitched = (BB.poleSwitched or 0) + 1
    current = { spell = spell, unit = "player", kind = "heal" }
    shownText = describe(current)
    pcall(paint, current, true)
    ns:Log("cast", "your weapon is on: the self button is " .. tostring(spell) .. " again for this fight")
end
function BB.PoleLines()
    return { string.format("  weapon switch-back in a fight: %s; the game's word now: %s; changes seen: %d; switched back mid-fight: %d",
        tostring(BB.poleDriver), tostring(BB.poleState), BB.poleFlips or 0, BB.poleSwitched or 0),
        "  the weapon to put back, the last time one was looked for: " .. tostring(ns.actions and ns.actions.weaponFrom or "not looked for yet") }
end
ns:On("PLAYER_REGEN_ENABLED", function()
    BB.poleFight = nil
    if poleDriver and not InCombatLockdown() then pcall(poleDriver.SetAttribute, poleDriver, "armed", 0) end
end)

-- Just before the fight locks buttons: hold the buff spell for the fight.
function BB.Pull()
    if not (btn and BB.On()) then return end
    setKeyCommand(nil)   -- the key clicks the button again for the fight
    -- (0.35.512) A fight with your fishing pole on: this button is your weapon
    -- back, for the whole fight (it can't change once the fight has begun).
    -- (0.35.521: whichever button fishes; you can't fish in a fight anyway.)
    local X = ns.actions
    if X and X.WeaponBack then
        local okW, back = pcall(X.WeaponBack, true)
        if okW and back then
            setAction(back)
            current = back
            pcall(paint, back, true)
            if not btn:IsShown() then btn:Show() end
            -- (0.35.513) And back to your fight spell by itself once the weapon is on.
            local careW = ns.careKeys and ns.careKeys.FightKey and ns.careKeys.FightKey()
            local spellW = careW or BB.FightSpell(fresh(), lastCast)
            if not (spellW and E:Knows(spellW)) then spellW = nil end
            local okD, h = pcall(buildPoleDriver)
            h = okD and h or nil
            local armed = BB.PoleArmed(true, spellW, h ~= nil)
            if h then
                pcall(h.SetAttribute, h, "fightspell", armed and spellW or nil)
                pcall(h.SetAttribute, h, "armed", armed and 1 or 0)
            end
            BB.poleFight = armed and spellW or nil
            ns:Log("cast", "a fight began with your fishing pole on: the self button puts your weapon back"
                .. (armed and (", then is " .. spellW .. " again") or " for this fight"))
            return
        end
    end
    -- With a key of its own and heals on it (CareKeys.lua): in a fight the
    -- key is your quickest heal; else the buff due, as before.
    local care = ns.careKeys and ns.careKeys.FightKey and ns.careKeys.FightKey()
    local spell = care or BB.FightSpell(fresh(), lastCast)
    -- (0.35.587) Button 2 with a theme: the plan's fight key, on its own unit (an attack on your target).
    if ns.buttonPlan then
        local okR, row = pcall(ns.buttonPlan.Row, 2, true)
        local k = okR and row and row.key
        if k and k.spell and ns.formSpells and ns.formSpells.FightKey then k = ns.formSpells.FightKey(k, 2) end   -- (0.35.838)
        if k and (k.spell or k.item) then
            setAction(k)
            if not btn:IsShown() then btn:Show() end
        else
            setAction(nil)
        end
        return
    end
    -- (0.35.838) Not a spell that drops your form or stealth, unless your health is critical now: "E cast
    -- a heal in combat that pulled me out of cat form". The key casts nothing this fight; its presses
    -- (Shift, Ctrl...) stay where they are, for when you mean it.
    if spell and E:Knows(spell) and ns.formSpells and ns.formSpells.FightKey then
        local _, held = ns.formSpells.FightKey({ spell = spell, kind = care and "heal" or "buff" }, 2)
        if held then
            -- (Shown, dim, so its presses' icons stay beside it for the fight.)
            setAction(nil)
            current = BB.Idle()
            pcall(paint, current, false)
            if care and not btn:IsShown() then btn:Show() end
            return
        end
    end
    if spell and E:Knows(spell) then
        -- (0.35.565: the heal on a friendly target, else you; a buff kept for the fight on you.)
        setAction({ spell = spell, kind = care and "heal" or "buff", unit = (care and ns.buttons) and ns.buttons.HealUnit(2) or "player" })
        if not btn:IsShown() then btn:Show() end
    else
        setAction(nil)
        if btn:IsShown() then btn:Hide() end
    end
end
ns:On("PLAYER_REGEN_DISABLED", function() ns.fallBack.Must("button 2", BB.Pull) end)

ns:On("BAG_UPDATE_DELAYED", function() itemAt, upAt = -10, -10 end)

ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    itemAt, upAt = -10, -10   -- a stone, oil or food just used: look at the bags again now
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if name and buffSpells[name] then lastCast = name end
    -- A group buff cast from here: remember it, as Engine.lua does for the
    -- main key (it only records what's on the main icon). Where the game
    -- hides party auras, "Blessing of Might on Bob" stayed lit after casting.
    if name and current and current.spell == name and current.guid then
        E.buffMemory[current.guid] = E.buffMemory[current.guid] or {}
        E.buffMemory[current.guid][name] = GetTime()
    end
end)

-------------------------------------------------------------------------------
-- Options and commands
-------------------------------------------------------------------------------

function BB.Set(on)
    cfg().enabled = on and true or false
    applyKey()
    if ns.buttons then ns.buttons.Noted("self", on) end   -- (0.35.551: how many buttons: Buttons.lua)
end
-- Its key, set from Flow Settings and the Flow menu (nil clears it). Giving
-- it a key turns the button on: a key for a button that's off does nothing.
function BB.Key(slot) if slot == 2 then return cfg().key2 end return cfg().key end
function BB.SetKey(key, slot)
    if InCombatLockdown() then return false end
    if slot == 2 then cfg().key2 = key else cfg().key = key end
    if key and not cfg().enabled then
        cfg().enabled = true
        if ns.buttons then ns.buttons.Noted("self", true) end
    end
    applyKey()
    return true
end

-- Options > AddOns > Flow, under "Flow".
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", part = "set", own = "how many, under All buttons",
        label = "Self button beside Flow's icon", frame = "FlowBuffButton",
        note = "(own key: /flow buffkey <key>)",
        tip = "Your buffs (auras, aspects, blessings, party buffs), weapon stones and oils, your bandage and "
            .. "food after a fight, and the campfire steps (place, sit) go on a "
            .. "separate blue button left of Flow's icon, so Flow's key only does your fight: damage, heals, "
            .. "cleanses, plus seals, shouts, shields and Hunter's Mark. Out of combat it's always there and "
            .. "shows your next buff (the one due, else the one running out first, with its time left), all of "
            .. "it faded until a fight is near (an enemy targeted, a kill step, just after "
            .. "a fight), so you can use it when you choose (hover it for why). Give it its own key with /flow buffkey Q. In a fight "
            .. "it keeps the buff you last cast from it and lights up when that buff runs out. Off: all of it "
            .. "goes back on Flow's icon and key.",
        get = function() return BB.On() end,
        set = function(on) BB.Set(on) end,
    })
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs",
        window = "buttons", part = "buffs", short = "Button 2 always shows my next buff", label = "Self button always shows my next buff", editMode = true,
        note = "(only with the Buffs job on button 2)",
        tip = "On: with Buffs one of its jobs, button 2 stays on screen with the buff that runs out first and its time left "
            .. "(its tab in Flow Buttons then says Always show; picking another there turns this off). Without the Buffs job it does nothing. "
            .. "Off: button 2 shows as you chose on its tab in Flow Buttons.",
        get = function() return cfg().always == true end,
        set = function(on) cfg().always = on and true or nil end,
    })
    -- (0.35.837) BB.RestKey: button 1's key after a kill.
    ns.settings:AddCheck({
        group = "key", topic = "buffs",
        window = "buttons", part = "rest", label = "Button 1 rests you after a fight",
        note = "(nothing to fight: drink, food, your heal, a buff on button 1, the next on button 2)",
        tip = "On: out of a fight with no enemy targeted and nothing from your rotation, button 1's key takes the first of what's "
            .. "due about you (the drink when your mana is low, the food or bandage when you're hurt, your heal, a buff that's off) "
            .. "and button 2 the next, so the top buttons fill first. Target an enemy and button 1 is your fight's again. "
            .. "Off: button 1 waits for something to fight; button 2 shows what's due.",
        get = function() return BB.RestKeyOn() end,
        set = function(on) if on then ns.db.rotation.restKey = nil else ns.db.rotation.restKey = false end end,
    })
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", part = "set", own = "where they go, under All buttons",
        label = "Dock the self button under the Flow icon",
        note = "(the two as one block)",
        tip = "The self button sits right under Flow's icon, its little icons under Flow's, with Shift, Ctrl, Alt and C+S written once between the two rows. Off: it stands where you put it.",
        get = function() return BB.DockWanted(cfg().dock) end,
        set = function(on) BB.SetDock(on) end,
    })
end

ns.commands.buffbutton = function(arg)
    local why = (arg or ""):lower():match("^why%s*(%a*)$")
    if why then
        -- ("why quick", the diagnostics: without the look over every frame.)
        for i, l in ipairs(BB.WhyLines(why ~= "quick")) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then BB.Set(arg == "on") end
    ns:Print("self button: " .. (BB.On() and "on" or "off") .. " (/flow buffbutton on|off)")
    print("  key: " .. (cfg().key and ns.keyNames.Short(cfg().key) or "none (/flow buffkey <key>)"))
    print("  shows now: " .. (current and describe(current) or "nothing"))
    print("  held for fights: " .. tostring(lastCast or "nothing cast from it yet"))
end

local function said(key) return key and ns.keyNames.Short(key) or "none" end
ns.commands.buffkey = function(arg)
    arg = (arg or ""):gsub("%s+", ""):upper()
    if arg == "" then
        ns:Print("self button key: " .. said(cfg().key) .. "  (/flow buffkey Q sets it, /flow buffkey off clears it)")
        return
    end
    if arg == "OFF" then cfg().key = nil
    else
        local main = ns.cast and ns.cast.KeysOf and ns.cast.KeysOf(ns.db.cast) or {}
        for _, k in ipairs(main) do
            if k == arg then ns:Print(said(arg) .. " is already Flow's main key: pick another") return end
        end
        cfg().key = arg
        local other = GetBindingAction and GetBindingAction(arg)
        if other and other ~= "" then
            ns:Print(string.format("note: %s also did %s; while Flow's self button has it, it presses the self button.",
                said(arg), _G["BINDING_NAME_" .. other] or other))
        end
    end
    applyKey()
    ns:Print("self button key: " .. said(cfg().key))
end

-- /flow buffkey2 <KEY>: a second key for the self button (off: clear it).
-- Flow Settings has the same, with what the key already does.
ns.commands.buffkey2 = function(arg)
    arg = (arg or ""):gsub("%s+", ""):upper()
    if arg == "" then
        ns:Print("self button's second key: " .. said(cfg().key2) .. "  (/flow buffkey2 R sets it, /flow buffkey2 off clears it)")
        return
    end
    if InCombatLockdown() then ns:Print("key bindings can't change in a fight") return end
    if arg == "OFF" then
        BB.SetKey(nil, 2)
    else
        for _, k in ipairs(ns.cast and ns.cast.KeysOf and ns.cast.KeysOf(ns.db.cast) or {}) do
            if k == arg then ns:Print(said(arg) .. " is already Flow's main key: pick another") return end
        end
        BB.SetKey(arg, 2)
    end
    ns:Print("self button's second key: " .. said(cfg().key2))
end

-- The button's new name (0.35.278: "the target and self buttons"): the same
-- commands under it. The old ones still work.
ns.commands.selfbutton = ns.commands.buffbutton
ns.commands.selfkey = ns.commands.buffkey
ns.commands.selfkey2 = ns.commands.buffkey2

-- (Until 0.35.315 Flow also looked over every frame in the game every half
-- minute, for the diagnostics. Reading other frames' hidden values was
-- logged as taint from Flow each time: now only when you ask.)
