-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPlan.lua
-- One plan for every easy button: each button's key and its four presses,
-- and never the same spell twice (0.35.576).
--
-- "We don't want to waste any of the easy buttons with modifiers by having the
-- same spell in it multiple times ... If the user has 2 easy buttons and we
-- have 4 modifiers, that's 10 spells there ... 4 easy buttons ... 20 spells
-- managed by us, and we'd like those to all be different."
--
-- (0.35.843) A button does the jobs ticked on its right-click menu (Buttons.lua,
-- registry "buttonJob": each job takes some kinds of step). Each tick Flow gathers
-- every step worth having on a key now, from the whole situation (your attacks,
-- heals, potion, cures, food, buffs, your group's buffs, a dead friend, your
-- route's next thing to use), each with a kind and a score; BP.Allocate deals
-- them out press by press across the buttons, in the order they're easiest to
-- press: button 1's key, button 2's key ..., then each one's Shift, Ctrl,
-- Ctrl + Shift and Alt. One job on two buttons splits its spells that way. Rare
-- ones (Rebirth, a potion) go on Alt and Ctrl + Shift. A button without "Only
-- these jobs" fills its empty presses with the best left of the other jobs (never
-- a fight spell on a button that doesn't fight). Button 1's key is always Flow's
-- own pick (the fight's, your rotation's, your route's): the plan keeps off it.
-- (0.35.983) The fight's own spells go first, in their priority order, onto the
-- easiest presses of every button with Fight (FightOrder.lua): each key, then
-- each Shift, Alt, Ctrl + Shift, Ctrl. Button 1's key holds the first of them.
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local BP = {}
ns.buttonPlan = BP

-- (0.35.805) Timed by part: /flow perf said buttons 3 and 4's tick was Flow's biggest cost out of a
-- fight (4.5 ms/s and 341 KB/s of garbage, the plan worked out four times a second). The parts say
-- which of its candidates costs what.
BP.PERF = "buttons: the plan"
local mark = ns.perf.Marker(BP.PERF)

BP.SLOTS = { "key", "shift", "ctrl", "alt", "more" }   -- the key, then Shift, Ctrl, Alt, Ctrl + Shift
-- (0.35.843) The order a job's spells are dealt in, easiest first: the key, Shift, Ctrl, Ctrl + Shift,
-- then Alt. Rare ones only on the last two. (26.53.313: a fight's own spells on a button with Fight go by FightOrder.lua's
-- FO.SPLIT and FO.RARE instead: Alt before Ctrl. Your heals, cures and buffs stay where your fingers know them.)
BP.SPLIT = { "key", "shift", "ctrl", "more", "alt" }
BP.RARE = { "alt", "more" }
BP.RARE_SLOTS = { more = true, alt = true }

-- Pure (0.35.694): the situation as a buff button sees it: an enemy targeted doesn't hold a buff for a friend.
-- (26.53.4: unless it's near enough to pull: BuffCycle.lua. In a dungeon the next pull is targeted long before that.)
function BP.BuffCtx(ctx)
    if type(ctx) ~= "table" or not ctx.hostile or ctx.near ~= false then return ctx end
    return setmetatable({ hostile = false }, { __index = ctx })
end

-- (0.35.843) Pure: the kinds of step a button with these jobs takes. jobs: { key } or { [key] = true }.
-- -> { [kind] = true }
function BP.KindsOf(jobs)
    local out = {}
    local function add(job)
        local def = ns:Get("buttonJob", ns.buttons and ns.buttons.Job and ns.buttons.Job(job) or job)
        for kind in pairs(def and def.kinds or {}) do out[kind] = true end
    end
    for k, v in pairs(jobs or {}) do
        if type(k) == "number" then add(v) elseif v then add(k) end
    end
    return out
end

-------------------------------------------------------------------------------
-- Dealing them out (pure)
-------------------------------------------------------------------------------
-- What a step is, for "never twice": the spell, or the item (not who it's on).
function BP.Id(s)
    if type(s) ~= "table" then return nil end
    return s.spell and ("spell:" .. s.spell) or (s.item and ("item:" .. tostring(s.item):match("(%d+)"))) or ns.stepPress.Id(s)
end

-- (0.35.838) The kinds of step you use in a fight, attack or defence ("Fight is anything used in
-- combat"): attacks and utility (interrupts, stuns, roots, getting away). Pure.
BP.FIGHT_KINDS = { attack = true, utility = true }
function BP.Fights(kind) return BP.FIGHT_KINDS[kind] == true end
-- Pure (0.35.838): the kind one of your other spells is, from its role and what it does, not from a
-- class's list: an interrupt, a defence or an opener is utility; a spell that hurts an enemy is an
-- attack (Starfire, Hurricane); anything else "other". role: ns.spellRoles' (nil: none); harmful:
-- the game's word (nil: unknown).
BP.FIGHT_ROLES = { interrupt = true, defensive = true, opener = true }
function BP.OtherKind(role, harmful, classBuff)
    if role and BP.FIGHT_ROLES[role] then return "utility" end
    if harmful == true then return "attack" end
    -- (A class's own buff, a paladin's blessings, seals, aura and Righteous Fury: the Buffs job's, so a
    -- button with Buffs and "Only these jobs" keeps them. As "other" only Purify was left on button 2.)
    if classBuff then return "buff" end
    return "other"
end
-- Pure: your class's own buffs, from its rules of kind "buff" (def.priority, def.priorities) and
-- def.buffs. -> { [spell] = true }
-- Never a shapeshift, a stance or going hidden, for any class: a druid's Bear Form, Dire Bear Form and
-- Prowl are rules of kind "buff" too, and a Buffs button filled with them would change your form on a
-- press (BP.IsForm, and the roles "form", "stealth" and "hide" of SpellRoles.lua). roleOf(spell) -> role
-- (nil: ns.spellRoles').
BP.NOT_A_BUFF = { form = true, stealth = true, hide = true }
function BP.ClassBuffs(def, roleOf)
    local out = {}
    if type(def) ~= "table" then return out end
    roleOf = roleOf or (ns.spellRoles and ns.spellRoles.Of) or nil
    local function take(spell)
        if type(spell) ~= "string" or BP.IsForm(spell) then return end
        local role = roleOf and roleOf(spell) or nil
        if role and BP.NOT_A_BUFF[role] then return end
        out[spell] = true
    end
    local function scan(list)
        for _, r in ipairs(type(list) == "table" and list or {}) do
            if type(r) == "table" and r.kind == "buff" then take(r.spell) end
        end
    end
    scan(def.priority)
    for _, list in pairs(type(def.priorities) == "table" and def.priorities or {}) do scan(list) end
    for _, v in ipairs(type(def.buffs) == "table" and def.buffs or {}) do
        take(type(v) == "table" and (v.spell or v[1]) or v)
    end
    return out
end
-- The same, kept for each class plan (its rules don't change in a session): the plan asks four times a
-- second, and reading every rule each time was work for nothing.
local classBuffsOf = setmetatable({}, { __mode = "k" })
local NO_BUFFS = {}
function BP.ClassBuffsNow(def)
    if type(def) ~= "table" then return NO_BUFFS end
    local set = classBuffsOf[def]
    if not set then
        set = BP.ClassBuffs(def)
        classBuffsOf[def] = set
    end
    return set
end
-- Never a filler on a button that hasn't the job: your route's steps go where "Out in the world" is.
BP.JOB_ONLY = { world = true }

-- (0.35.843) cands: { { step, kind, score, rare } }; buttons, in number order:
--   { { b, kinds = { [kind] = true }, only = true (Only these jobs), fights = true (has Fight),
--       keyHeld = true (its key is Flow's own pick: left alone), pinned = { [slot] = step } } }
-- seen: { [id] = true } already on a key somewhere (added to).
--   -> { [b] = { key = step, shift = step, ctrl = step, alt = step, more = step } },
--      and why each press got its step (0.35.866, for the pull record, PullRecord.lua):
--      { [b] = { [slot] = "pin" | "class" | "yours" | "now" | "order" | "home" | "rare" | "deal" | "fill" | "up" } }
-- The best first, by score; a spell keeps its press from one moment to the next while the scores
-- do (what's due now isn't moved ahead: "a press keeps its spell" beats a press that jumps).
-- (0.35.878) A button's pinned presses may say why (btn.pinWhy[slot]: "class", your class's own press for
-- this form on button 1; "yours", one you gave it in Flow Buttons), and button 1's presses may repeat its
-- key (the key is Flow's pick of the moment; the presses stay put). homes: { [id] = { b, slot } } (added
-- to): the press each spell had first in this form ("spells move between buttons ... the same kind of
-- fight suggests very different spells"): it goes back there whenever that press is free and it fits,
-- before anything is dealt, so a spell that comes and goes (an interrupt on cooldown, a buff that's on)
-- doesn't shift the others along. A press belongs to the first spell homed there.
-- (0.35.995) The one rule for a utility key: "Remove Curse and Abolish Poison showing up as my main spell for
-- button 4's F doesn't make sense unless I or someone in my party has a curse or a poison ... deterministic
-- behaviour with dynamic conditions." A key holds the first of its button's spells whose condition is true
-- now, in a fixed order (BP.KEY_ORDER); else its default (BP.KeyDefault), never one of these:
--   a cure (from "cure") only while you or someone in your group in reach has that kind of thing on them;
--   bringing back the dead (from "rez") only while someone is dead.
BP.ONLY_WHEN_DUE = { cure = true, rez = true }
-- The fixed order of the conditions, for the docs, the diagnostics and the tests: each is a candidate's
-- "from", and the scores in BP.Candidates are in this order (a higher score first).
-- (26.53.4) Yours before a friend's and your group's, and after the buff item the way back into your form.
BP.KEY_ORDER = { "rez", "rest", "cure", "buff", "friend", "groupbuff", "buffitem", "back", "camp" }
-- (26.52.25) What never lends its press: "I pressed Alt + F for Mark of the Wild and it ate my fish." A buff, a cure
-- or bringing back the dead has a press you learn; food, a bandage, a stone or the campfire (only there while it's
-- wanted) takes a free press or a filler's, never one of these, and a buff keeps its press while it's on the key too.
BP.KEEPS_PRESS = { buff = true, group = true, cure = true, rez = true }
-- What is used up or sits you down: not put under your finger just after you pressed that button (BP.PRESS_HOLD s:
-- Mark of the Wild at 07:56:09, the fish on the same key at 07:56:11, F pressed at 07:56:12), and never ahead of a
-- buff that's missing only because that buff would take you out of your form (Travel Form: the fish had the key).
BP.CONSUMES = { rest = true, buffitem = true, camp = true }
BP.PRESS_HOLD = 2
BP.JUST_PRESSED = "you just pressed that button"
-- Pure: may this candidate sit on a button's key now? fight: at the pull (your buffs stay off the keys in
-- a fight: the buttons go back to the fight's job).
function BP.KeyOK(c, fight)
    if not c then return false end
    if BP.ONLY_WHEN_DUE[c.from or ""] and not c.due then return false end
    if fight and (c.kind == "buff" or c.kind == "group") and not c.due then return false end
    return true
end
-- (26.53.41) Your own buffs first. "In the world one or the buff one should just automatically default become the buff I
-- need at the time": out of a fight a buff of yours that's off comes before a quest's item, food for a scratch and the
-- rest of "Out in the world"; each is back on the key the moment your buffs are on. The quest's item stood at 200, over
-- everything, so standing at its place no missing buff ever reached the key.
-- What stays before them: bringing back the dead, a cure, healing up when you're really hurt, and these out in the world:
BP.BEFORE_BUFFS = { ["res:target"] = true, ["arm:enemy"] = true, ["fish:reel"] = true }   -- (the fishing pole off before the fight; your line is out)
BP.AFTER_BUFFS = { route = 77.5, rest = 77.6 }   -- (their scores then: under your own buffs, over a friend's and your group's)
-- Is this a buff of yours that's off and may be cast this moment?
function BP.OwnDue(c)
    return c.step ~= nil and c.step.keepUp == true and c.due == true and c.now ~= nil and (not c.drops or c.through == true)
end
-- Pure but for the candidates given. o: { low = you're really hurt (E.QuiteHurt); near = an enemy near enough to pull is
-- targeted; buffsOn(b) = has button b the Buffs job? }. A heal or an attack that's due keeps its button's key from a
-- missing buff only then (c.holds): Flow's estimate of a scratch lasts a minute and more after a fight.
function BP.BuffsFirst(cands, o)
    local mine = false
    for _, c in ipairs(cands) do if BP.OwnDue(c) then mine = true break end end
    for _, c in ipairs(cands) do
        if c.kind == "heal" then c.holds = o.low and true or false
        elseif c.kind == "attack" then c.holds = o.near and true or false end
        if mine and ((c.from == "route" and not BP.BEFORE_BUFFS[c.step.key or ""] and (not c.to or o.buffsOn(c.to))) or (c.from == "rest" and not o.low)) then
            c.score = math.min(c.score or 0, BP.AFTER_BUFFS[c.from])
        end
    end
    return cands
end
-- Pure: button 1, a step out in the world (a) or what your rotation picked (s)? The same rule.
function BP.ActionFirst(a, s)
    if not s then return true end
    return a.urgent and (not s.keepUp or BP.BEFORE_BUFFS[a.key or ""]) and true or false
end
function BP.Allocate(cands, buttons, seen, homes, fight)
    seen = seen or {}
    buttons = buttons or {}
    local list = {}
    for i, c in ipairs(cands or {}) do
        if c.step and BP.Id(c.step) then list[#list + 1] = { c = c, i = i } end
    end
    table.sort(list, function(a, b)
        local sa, sb = a.c.score or 0, b.c.score or 0
        if sa ~= sb then return sa > sb end
        return a.i < b.i
    end)
    local out, why = {}, {}
    local function free(id) return id and not seen[id] end
    local function open(btn, slot) return out[btn.b][slot] == nil and not (slot == "key" and btn.keyHeld) end
    -- (26.53.4) Flow Look's key is lent, out of a fight, to what's due now (btn.lend: true, or "all" = your route's step too).
    local function lent(btn, c)
        return btn.lend and c.now and (c.from ~= "route" or btn.lend == "all" or c.step.atHand) and out[btn.b].key == nil and true or false
    end
    -- (26.52.25) What a button's key took because it's wanted now, or as its default: it still gets its own press
    -- ({ [id] = button }), so Alt + F stays Mark of the Wild whatever the key shows.
    local onKey, defKey, passing = {}, {}, {}   -- (passing: [candidate] = true: takes a press by its own rule, below)
    local function take(btn, slot, c, pass)
        local id = BP.Id(c.step)
        out[btn.b][slot] = c.step; seen[id] = true; why[btn.b][slot] = pass
        if slot ~= "key" then onKey[id] = nil elseif pass == "now" and c.now == "soft" then onKey[id] = btn.b end
    end
    -- The best free one: of the button's jobs (mine), or a filler (not mine); rare or not.
    -- (0.35.845) Never one that drops the form you're in (c.drops, BP.DropsNow), unless it's a job of the
    -- button's own that isn't fighting: Hibernate and Soothe Animal on Alt and Ctrl + Shift of a cat's
    -- Flow key, or a heal filling its Shift, took you out of Cat Form. Your heal button still heals.
    local function best(btn, mine, rare, slot)
        for _, e in ipairs(list) do
            local c = e.c
            local id = BP.Id(c.step)
            if not passing[c] and (free(id) or (mine and slot ~= "key" and onKey[id] == btn.b)) and (c.rare and true or false) == rare and (slot ~= "key" or BP.KeyOK(c, fight))
                and not (c.drops and (not mine or BP.Fights(c.kind))) then
                if mine then
                    if btn.kinds and btn.kinds[c.kind] then return c end
                elseif not BP.JOB_ONLY[c.kind] and (btn.fights or not BP.Fights(c.kind)) then
                    return c
                end
            end
        end
    end
    -- Pinned slots first: they're Flow's or yours (in press order, so the same one wins every time).
    for _, btn in ipairs(buttons) do
        out[btn.b], why[btn.b] = {}, {}
        local keyId = btn.pinned and BP.Id(btn.pinned.key)
        for _, slot in ipairs(BP.SLOTS) do
            local s = btn.pinned and btn.pinned[slot]
            local id = BP.Id(s)
            -- (0.35.996: s.followsPick: a press told to follow Flow's pick shows what button 1's key does.)
            if id and (not seen[id] or s.followsPick or (slot ~= "key" and id == keyId and btn.keyRepeat)) then
                out[btn.b][slot] = s; seen[id] = true
                why[btn.b][slot] = btn.pinWhy and btn.pinWhy[slot] or "pin"
            end
        end
    end
    -- (0.35.948) What's only there while it's wanted (c.now: food, a bandage or a drink after a fight, the
    -- campfire, a weapon stone, your route's thing to use) has no press of its own to learn, so it takes the
    -- key of the first button that does its job, while it's wanted; the key's own spell waits on a free
    -- press and is back the moment it's done. "It's not suggesting food": since 0.35.878 every spell went
    -- back to its own press first, so food arrived to find only Alt free (a small icon, the big one still
    -- Remove Curse). Never button 1's key (Flow's pick), nor a key you gave a spell. The best first.
    -- (0.35.956) A buff that's off (yours, or one a party member lacks: c.now == "soft") takes the key the
    -- same way, one after another ("it should show thorns when it is off"): with Mark of the Wild on Ctrl
    -- and the key still Remove Curse, the big icon never said a buff was missing. Not while the key's own
    -- spell is due itself (a curse on you: its cure keeps the key).
    local keyDue = {}
    for _, e in ipairs(list) do
        local c = e.c
        -- (c.holds == false, 26.53.41: due, but not so that a missing buff should wait for it: BP.BuffsFirst.)
        local h = homes and c.due and not c.now and c.holds ~= false and homes[BP.Id(c.step)]
        if h and h.slot == "key" then keyDue[h.b] = true end
    end
    -- (26.52.25) Each thing's candidate, by its id (for whose press is whose, below).
    local byId = {}
    for _, e in ipairs(list) do
        local id = BP.Id(e.c.step)
        if not byId[id] then byId[id] = e.c end
    end
    -- What is used up waits while you've only just pressed the button (btn.hold: BP.PRESS_HOLD), unless that button
    -- held it already (btn.had: { [id] = true }).
    local function held(btn, c)
        -- (26.53.315: c.step.withMeal: you sit there eating, and the drink is what you'd press next; the other way round too.)
        return btn.hold and c.now == true and c.step.item and not c.step.withMeal and BP.CONSUMES[c.from or ""] and not (btn.had and btn.had[BP.Id(c.step)]) and true or false
    end
    -- Is a buff (a cure, a res) of this button's missing that would come before c, kept off the key only because it
    -- would take you out of your form?
    local function buffFirst(btn, c)
        if not (c.now == true and BP.CONSUMES[c.from or ""]) then return false end
        for _, e in ipairs(list) do
            local o = e.c
            if o.now == "soft" and o.drops and not o.through and (o.score or 0) > (c.score or 0) and btn.kinds and btn.kinds[o.kind] then return true end
        end
        return false
    end
    local unplaced, waits = {}, {}   -- the passing ones that found no key; { [id] = why it's on no button }
    for _, e in ipairs(list) do
        local c = e.c
        -- (c.through, 26.53.4: it takes you out of your form, and may: BuffCycle.lua's rule.)
        if c.now and not c.rare and (not c.drops or c.through) and free(BP.Id(c.step)) then
            local done = false
            for _, btn in ipairs(buttons) do
                if btn.kinds and btn.kinds[c.kind] and (not c.to or c.to == btn.b) and (open(btn, "key") or lent(btn, c)) and not (c.now == "soft" and keyDue[btn.b])
                    and not held(btn, c) and not buffFirst(btn, c) then
                    take(btn, "key", c, "now")
                    done = true
                    break
                end
            end
            if not done and c.now == true then unplaced[#unplaced + 1] = c; passing[c] = true end
            if c.keyOnly then passing[c] = true; onKey[BP.Id(c.step)] = nil end   -- (your form again: the key's or nobody's)
        end
    end
    -- Has this one a press you learn (a buff, a cure, a res), and not just any spell filling an empty press (c.filler)?
    local function keeps(c) return BP.KEEPS_PRESS[c.kind] and not c.filler and true or false end
    -- (0.35.983) The fight's spells in their order (c.order: FightOrder.lua), best first onto the easiest
    -- presses of every button with Fight: each key, then each Shift, Alt, Ctrl + Shift, Ctrl. "Button 1 Q is
    -- the highest priority ... button 2 the second, E, then shift Q the third, and shift E the fourth." The
    -- one the key holds for the fight (c.lock) is button 1's key's: it takes no other press. A press you gave
    -- a spell is passed over, and a spell you put somewhere stays only there. Button 1's key out of a fight
    -- is Flow's pick of the moment, so its spell may also be on its own press (the presses stay put).
    local FO = ns.fightOrder
    local ordered = {}
    for _, e in ipairs(list) do if e.c.order then ordered[#ordered + 1] = e.c end end
    local function healing(btn) return btn.kinds and btn.kinds.heal and true or false end
    -- (26.53.313) Are this button's presses the fight's, Alt before Ctrl (FightOrder.lua FO.PRESS)?
    local function thumbs(btn) return #ordered > 0 and btn.fights and not healing(btn) and true or false end
    do
        if #ordered > 0 then
            table.sort(ordered, function(x, y) return x.order < y.order end)
            local placed, keyId = {}, nil
            for _, btn in ipairs(buttons) do
                if btn.keyHeld and btn.pinned then keyId = keyId or BP.Id(btn.pinned.key) end
                for _, slot in ipairs(BP.SLOTS) do
                    local id = BP.Id(out[btn.b][slot])
                    if id and not (slot == "key" and btn.keyHeld) then placed[id] = true end
                end
            end
            for _, c in ipairs(ordered) do if c.lock then placed[BP.Id(c.step)] = true end end
            -- (0.35.988) Each on its press by kind (c.cell, FightKinds.lua), where it stays: one joining or
            -- leaving moves no other. c.cell false: none (the builder after the opener, Prowl, no room).
            local byNum = {}
            for _, btn in ipairs(buttons) do byNum[btn.b] = btn end
            local function takes(btn, slot) return FO.Takes(slot, healing(btn)) end
            local waiting = {}
            for _, c in ipairs(ordered) do
                local id = BP.Id(c.step)
                local cell = c.cell
                local btn = type(cell) == "table" and byNum[cell.b]
                local can = btn and btn.fights and not c.drops and not placed[id] and (not seen[id] or id == keyId) and takes(btn, cell.slot)
                if can and open(btn, cell.slot) then
                    take(btn, cell.slot, c, "order"); placed[id] = true
                elseif can then
                    waiting[#waiting + 1] = { c = c, by = BP.Id(out[btn.b][cell.slot]) }
                elseif cell == false then
                    -- (0.35.995) And no later pass deals it one either: Claw, the builder on button 1's key after
                    -- the opener, was "dealt" to button 2's Ctrl + Shift (pull #294). Button 1's key may still show it.
                    placed[id] = true
                    if id ~= keyId then seen[id] = true end
                end
            end
            -- (26.51.17) A swap, as Flow Buttons makes one: a spell whose press holds a spell of yours goes to the press
            -- Flow gave yours, when that's free. "Faerie Fire on Alt" left Ctrl to whatever came next in the order
            -- (Ravage one pull, Dash the next) and Dash, Alt's, went to button 2's Ctrl + Shift: each fight different.
            local cellOfId = {}
            for _, c in ipairs(ordered) do
                if type(c.cell) == "table" then cellOfId[BP.Id(c.step)] = c.cell end
            end
            for _, w in ipairs(waiting) do
                local id = BP.Id(w.c.step)
                local to = w.by and cellOfId[w.by]
                local btn = to and byNum[to.b]
                if btn and btn.fights and not placed[id] and open(btn, to.slot) and takes(btn, to.slot) then
                    take(btn, to.slot, w.c, "order"); placed[id] = true
                end
            end
            local at = 1
            local function nextOne()
                while ordered[at] do
                    local c = ordered[at]
                    at = at + 1
                    local id = BP.Id(c.step)
                    if not c.drops and not placed[id] and (not seen[id] or id == keyId) then return c end
                end
            end
            local fighting = {}
            for _, btn in ipairs(buttons) do if btn.fights then fighting[#fighting + 1] = { b = btn.b, heals = healing(btn) } end end
            for _, cell in ipairs(FO.Cells(fighting)) do
                if open(byNum[cell.b], cell.slot) then
                    local c = nextOne()
                    if c then take(byNum[cell.b], cell.slot, c, "order"); placed[BP.Id(c.step)] = true end
                end
            end
        end
    end
    -- (0.35.878) Each spell back on its own press, if it's free and the spell still fits the button.
    local byB = {}
    for _, btn in ipairs(buttons) do byB[btn.b] = btn end
    -- The two presses for what's rare: Ctrl and Ctrl + Shift for a fight's own on a Fight button, else Alt and Ctrl + Shift.
    local function rareOn(btn, slot, mine)
        for _, s in ipairs(mine and thumbs(btn) and FO.RARE or BP.RARE) do if s == slot then return true end end
        return false
    end
    local function fits(btn, c, slot)
        if slot == "key" and btn.keyHeld then return false end
        if slot == "key" and not BP.KeyOK(c, fight) then return false end   -- (0.35.995: never a cure by default)
        local mine = btn.kinds and btn.kinds[c.kind] and true or false
        if c.rare and not rareOn(btn, slot, mine) then return false end   -- (a rare one stays on the two for it)
        if c.drops and (not mine or BP.Fights(c.kind)) then return false end
        if mine then return true end
        return not btn.only and not BP.JOB_ONLY[c.kind] and (btn.fights or not BP.Fights(c.kind)) and true or false
    end
    if homes then
        for _, e in ipairs(list) do
            local c = e.c
            local id = BP.Id(c.step)
            local h = id and homes[id]
            local btn = h and byB[h.b]
            -- (0.35.995) A cure or a res whose home was a key (before this version) finds a new press of its own.
            if h and h.slot == "key" and BP.ONLY_WHEN_DUE[c.from or ""] then homes[id] = nil; btn = nil end
            -- (26.52.117: an emergency heal's own press is any of the button's, and the bandage you rest with isn't it.)
            local save = h and h.spare and (c.spare or c.formHeal) and true or false
            if h and h.spare and not save then btn = nil end
            if h and not h.spare then h.kind = c.filler and "filler" or c.kind end
            if btn and (free(id) or c.spare or (h.slot ~= "key" and onKey[id])) and open(btn, h.slot) and (save or fits(btn, c, h.slot)) then take(btn, h.slot, c, "home") end
        end
    end
    -- (26.52.115) A press kept for a spell that isn't to be had now (Revive in a fight: SteadyPress.lua) stays empty:
    -- never a filler's, and never another job's when it's a buff's, a cure's or a res's. mine: dealt as the button's job.
    local kept = {}
    for id, h in pairs(homes or {}) do
        if h.steady then kept[h.b .. ":" .. h.slot] = { id = id, kind = h.kind } end
    end
    local function reserved(btn, slot, mine)
        local k = kept[btn.b .. ":" .. slot]
        if not k or seen[k.id] then return false end
        return not mine or BP.KEEPS_PRESS[k.kind] == true
    end
    -- (0.35.995) The default of a button with Buffs, its key free (nothing of its own is due): of your buffs the
    -- one that comes off next. It stays on its own press too: the presses don't move.
    for _, e in ipairs(list) do
        local c = e.c
        if c.keyDefault and not c.drops and BP.KeyOK(c, fight) then
            for _, btn in ipairs(buttons) do
                if btn.kinds and btn.kinds.buff and open(btn, "key") then
                    if free(BP.Id(c.step)) then defKey[BP.Id(c.step)] = btn end   -- (26.52.25: no press of its own yet)
                    out[btn.b].key = c.step; why[btn.b].key = "default"; seen[BP.Id(c.step)] = true
                    break
                end
            end
            break
        end
    end
    -- Rare ones of each button's jobs: Alt, then Ctrl + Shift ("Rebirth ... a very rare one, so it
    -- should be down on like one of the CS or alt"); a fight's: Ctrl, then Ctrl + Shift.
    for i = 1, #BP.RARE do
        for _, btn in ipairs(buttons) do
            local slot = (thumbs(btn) and FO.RARE or BP.RARE)[i]
            if open(btn, slot) and not reserved(btn, slot, true) then
                local c = best(btn, true, true)
                if c then take(btn, slot, c, "rare") end
            end
        end
    end
    -- Each job's own, press by press across the buttons that have it: button 1's key, button 2's key,
    -- then each one's Shift, Ctrl, Ctrl + Shift, Alt. (26.53.313: on a button that only fights its leftovers go by the
    -- fight's order. A buff, a cure or a filler on a Fight button never takes the thumb's Alt while another press is free: it
    -- stays where it was, and one that goes on a friend or you isn't cast with the game's own "on yourself" key held.)
    local function waysOf(filling)
        local out2 = {}
        for _, btn in ipairs(buttons) do
            local own = not filling
            for kind in pairs(own and btn.kinds or {}) do if not (BP.Fights(kind) or BP.JOB_ONLY[kind]) then own = false end end
            out2[btn.b] = thumbs(btn) and (own or not open(btn, "alt")) and FO.SPLIT or BP.SPLIT
        end
        return out2
    end
    local ways = waysOf(false)
    for i = 1, #BP.SPLIT do
        for _, btn in ipairs(buttons) do
            local slot = ways[btn.b][i]
            if open(btn, slot) and not reserved(btn, slot, true) then
                local c = best(btn, true, false, slot)
                if c then take(btn, slot, c, "deal") end
            end
        end
    end
    -- (26.52.25) The key's default gets a press of its own too, when there's one left: after a /reload, before any
    -- press is learned, it was on the key alone, and its press went to whatever came next.
    for id, btn in pairs(defKey) do
        for _, slot in ipairs(BP.SPLIT) do
            if slot ~= "key" and open(btn, slot) and not reserved(btn, slot, true) then take(btn, slot, byId[id], "deal") break end
        end
    end
    -- (26.52.25) The key's own spell, its key taken by a buff that's off, waits on another press; now that the buff
    -- keeps its press as well there may be none free: it borrows a filler's (Remove Curse, Tranquility's).
    for _, e in ipairs(list) do
        local c, id = e.c, BP.Id(e.c.step)
        local h = homes and homes[id]
        local btn = h and h.slot == "key" and byB[h.b]
        if btn and why[btn.b].key == "now" and free(id) and not passing[c] and not c.filler and btn.kinds and btn.kinds[c.kind] then
            for _, slot in ipairs(BP.SPLIT) do
                local s = slot ~= "key" and out[btn.b][slot]
                local o = s and byId[BP.Id(s)]
                if o and o.filler and why[btn.b][slot] ~= "yours" and not (btn.pinned and btn.pinned[slot]) then
                    seen[BP.Id(s)] = nil
                    take(btn, slot, c, "deal")
                    break
                end
            end
        end
    end
    -- (26.52.5) "Food was offered but no button on screen showed it" x58: button 4 had Rest and Out in the
    -- world, your route's thing to use (score 200) took its key, and the food after the fight found no
    -- key left; every other press was some spell's home, so the food was placed nowhere. A passing step
    -- (food, a bandage, the campfire, a buff item, the route's: c.now == true) has no press of its own to
    -- wait on, so it takes another press of the first button with its job.
    -- (26.52.25) Not just any: it took Mark of the Wild's press (its owner "wasn't due"), and Alt + F ate a fish.
    -- Now, after every spell of the button's own has its press: a free press nobody calls home, else one a filler
    -- or a heal lends; never a buff's, a cure's or a res's, nor one you gave a spell. With none, food after a fight
    -- takes the key from the route's thing to use, which is back once you've eaten; anything else waits for the key.
    local ownerOf = {}
    for id, h in pairs(homes or {}) do
        local c = byId[id]
        ownerOf[h.b .. ":" .. h.slot] = { kind = h.kind or (c and (c.filler and "filler" or c.kind)), known = (h.kind or c) and true or false }
    end
    local function lends(btn, slot)
        if slot == "key" or (btn.pinned and btn.pinned[slot]) then return nil end
        local o = ownerOf[btn.b .. ":" .. slot]
        if o and (not o.known or BP.KEEPS_PRESS[o.kind]) then return nil end
        local s = out[btn.b][slot]
        if not s then return o and 2 or 1 end
        local c, w = byId[BP.Id(s)], why[btn.b][slot]
        if not c or keeps(c) or c.now or w == "order" then return nil end
        return c.due and 4 or 3
    end
    -- (26.52.54) What is no spell and no item (reel in, sit, a click on a window's button) is a key's alone: no press
    -- takes it. A step meant for one button (c.to: StepPress.lua SP.Owner) goes on no other.
    local function lend(c)
        if not ns.stepPress.Plain(c.step) then return false end
        for _, btn in ipairs(buttons) do
            if btn.kinds and btn.kinds[c.kind] and (not c.to or c.to == btn.b) and not held(btn, c) then
                local pick, rank
                for _, slot in ipairs(BP.SPLIT) do
                    local r = lends(btn, slot)
                    if r and (not rank or r < rank) then pick, rank = slot, r end
                end
                if pick then
                    local was = BP.Id(out[btn.b][pick])
                    if was then seen[was] = nil end   -- (a filler: another free press may take it)
                    take(btn, pick, c, "now")
                    return true
                end
            end
        end
        return false
    end
    for _, c in ipairs(unplaced) do
        if not lend(c) then
            local id, done, just = BP.Id(c.step), false, false
            for _, btn in ipairs(buttons) do
                if btn.kinds and btn.kinds[c.kind] then
                    if held(btn, c) then just = true
                    elseif c.from == "rest" and not done and (not btn.keyHeld or btn.lend) and not (btn.pinned and btn.pinned.key) and not buffFirst(btn, c) then
                        local k = byId[BP.Id(out[btn.b].key)]
                        if not k or (k.now == true and k.from ~= "rest" and not k.step.urgent) then   -- (never from a line that's out)
                            if k then seen[BP.Id(k.step)] = nil end
                            take(btn, "key", c, "now")
                            done = true
                            if k and not lend(k) then waits[BP.Id(k.step)] = "food has the key for now" end
                        end
                    end
                end
            end
            if not done then waits[id] = just and BP.JUST_PRESSED or "every press it could take is a spell's own" end
        end
    end
    -- What's left: the best of any other job, on a button without "Only these jobs" (plain ones from
    -- the key down, rare ones on the last two presses). (0.35.579, 0.35.838: never a fight spell on a
    -- button that isn't for fighting: a heal button filled with Prowl, Dash and Cower was no use.)
    ways = waysOf(true)
    for i = 1, #BP.SPLIT do
        for _, btn in ipairs(buttons) do
            local slot = ways[btn.b][i]
            if not btn.only and open(btn, slot) and not reserved(btn, slot) then
                local c = best(btn, false, false, slot) or (BP.RARE_SLOTS[slot] and best(btn, false, true)) or nil
                if c then take(btn, slot, c, "fill") end
            end
        end
    end
    -- (0.35.878) Where each spell is now becomes its home, if it has none and no other spell's home is
    -- that press (Flow's route steps aside: they change as you go). Before the key's move up below: that
    -- move lasts only while the key has nothing of its own.
    if homes then
        local claimed = {}
        for _, h in pairs(homes) do claimed[h.b .. ":" .. h.slot] = true end
        for _, btn in ipairs(buttons) do
            for _, slot in ipairs(BP.SLOTS) do
                local s, w = out[btn.b][slot], why[btn.b][slot]
                local id = BP.Id(s)
                if id and not homes[id] and w ~= "class" and w ~= "yours" and w ~= "pin" and w ~= "now" and w ~= "order" and w ~= "default" and not claimed[btn.b .. ":" .. slot] then
                    local kind
                    local c = byId[id]
                    if c then kind = c.filler and "filler" or c.kind end
                    if kind ~= "world" then
                        homes[id] = { b = btn.b, slot = slot, kind = kind }
                        claimed[btn.b .. ":" .. slot] = true
                    end
                end
            end
        end
    end
    -- (0.35.579) Nothing left for a key: the first press moves up (one that isn't rare, if any), so a
    -- key never sits empty while its presses cast.
    -- (0.35.902) Never one that's pinned there (yours, the class's, Flow's): a spell you gave button 2's
    -- Alt went up onto its key whenever the button had nothing else, so it wasn't where you put it.
    -- (26.52.25) It goes up as well, and keeps its press: the press it left was empty, and an empty press does nothing
    -- now (it used to fall through to the key, which held that very spell). A buff that's missing goes up first, before
    -- the default: in Travel Form, where it isn't given the key (it takes you out), the key named a buff that was on.
    local rareStep, barred, default = {}, {}, {}
    for _, e in ipairs(list) do
        if e.c.rare then rareStep[e.c.step] = true end
        if not BP.KeyOK(e.c, fight) then barred[e.c.step] = true end       -- (0.35.995: never a cure up onto the key)
        if e.c.keyDefault then default[e.c.step] = true end              -- (the buff that comes off next)
    end
    local function pinnedHere(btn, slot) return btn.pinned and btn.pinned[slot] ~= nil and out[btn.b][slot] == btn.pinned[slot] end
    for _, btn in ipairs(buttons) do
        local mine, split = out[btn.b], thumbs(btn) and FO.SPLIT or BP.SPLIT
        if not mine.key and not btn.keyHeld then
            local from, isDefault
            for _, e in ipairs(list) do
                if not from and e.c.now == "soft" then
                    for _, slot in ipairs(split) do
                        if not from and slot ~= "key" and mine[slot] == e.c.step and not pinnedHere(btn, slot) then from = slot end
                    end
                end
            end
            -- (0.35.995) The button's default first: of your buffs, the one that comes off next.
            for _, slot in ipairs(from and {} or split) do
                local s = mine[slot]
                if slot ~= "key" and s and default[s] and not barred[s] and not pinnedHere(btn, slot) then from, isDefault = slot, true break end
            end
            for _, slot in ipairs(from and {} or split) do
                local s = mine[slot]
                if slot ~= "key" and s and not rareStep[s] and not barred[s] and not pinnedHere(btn, slot) then from = slot break end
            end
            if not from then
                for _, slot in ipairs(split) do
                    if slot ~= "key" and mine[slot] and not barred[mine[slot]] and not pinnedHere(btn, slot) then from = slot break end
                end
            end
            if from then
                mine.key = mine[from]
                why[btn.b].key = isDefault and "default" or "up"
            end
        end
    end
    return out, why, waits
end

-- (0.35.995) Pure: every kind of thing a cure could lift, on you or on someone of your group in reach, and who
-- has it: you first, then the group in its order. people: { { unit, name } }; read(unit) -> { [kind] = what }.
--   -> { [kind] = { unit, name (nil: you), what } }
function BP.Afflicted(people, read)
    local out = {}
    for _, p in ipairs(people or {}) do
        local ok, types = pcall(read, p.unit)
        for kind, what in pairs(ok and type(types) == "table" and types or {}) do
            if not out[kind] then out[kind] = { unit = p.unit, name = p.unit ~= "player" and p.name or nil, what = what } end
        end
    end
    return out
end
-- Pure: the first of your group to bring back. people: { { unit, name, dead, online, far } }. -> { unit, name } or nil
function BP.DeadOf(people)
    for _, p in ipairs(people or {}) do
        if p.dead and p.online ~= false and not p.far then return { unit = p.unit, name = p.name } end
    end
    return nil
end
-- Pure: of your buffs, the one that comes off next: on you now, with an end, the least time left.
-- rows: BuffButton.lua BB.BuffRows ({ spell, known, on, left }). -> spell or nil
function BP.NextOff(rows)
    local best, least
    for _, r in ipairs(rows or {}) do
        local left = tonumber(r.left)
        if r.known and r.on and left and left > 0 and left < 1e6 and (not least or left < least) then best, least = r.spell, left end
    end
    return best, least
end
-- Pure: a button's key when none of its conditions is true: of your buffs the one that comes off next;
-- with none on you (or none that ends), the first of your buffs you know. -> spell or nil
function BP.KeyDefault(rows)
    local nextOff = BP.NextOff(rows)
    if nextOff then return nextOff end
    for _, r in ipairs(rows or {}) do if r.known then return r.spell end end
    return nil
end
-- Your group's dead, read from the game (hidden values count as "no").
function BP.DeadNow()
    local people = {}
    local function yes(v) if E.Yes then return E.Yes(v, false) end return false end
    if UnitExists("target") and yes(UnitIsDead("target")) and yes(UnitIsFriend("player", "target")) then
        people[1] = { unit = "target", name = ns.api.Safe(UnitName("target")), dead = true }
    end
    local raid = IsInRaid and IsInRaid()
    local n = raid and GetNumGroupMembers() or (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0)
    for i = 1, n do
        local unit = (raid and "raid" or "party") .. i
        if yes(UnitExists(unit)) and not yes(UnitIsUnit(unit, "player")) then
            local online = E.Yes and E.Yes(UnitIsConnected(unit), true)
            people[#people + 1] = { unit = unit, name = ns.api.Safe(UnitName(unit)) or unit, dead = yes(UnitIsDeadOrGhost(unit)),
                online = online ~= false, far = E.TooFar and E.TooFar(UnitInRange(unit)) or false }
        end
    end
    return BP.DeadOf(people)
end

-- (0.35.603) Pure: one cure for each kind of thing on you: "I did notice that I got poison on 2 of them"
-- (Abolish Poison on Shift, Cure Poison on Ctrl: two spells, one job). The first one you know of each
-- kind, in the class's order (the better first); each with whether you have that kind on you now.
--   dispels: { { spell, types = { Poison = true } } }; knows(spell); onYou: { [type] = name } or nil
function BP.Cures(dispels, knows, onYou)
    local out, covered = {}, {}
    for _, d in ipairs(dispels or {}) do
        if d.spell and knows(d.spell) then
            local new, isDue, who = false, false, nil
            local kinds = {}
            for kind in pairs(d.types or {}) do kinds[#kinds + 1] = kind end
            table.sort(kinds)   -- (the same answer every time: pairs has no order)
            for _, kind in ipairs(kinds) do
                if not covered[kind] then new = true end
                local on = onYou and onYou[kind]
                if on then
                    isDue = true
                    -- (0.35.995) on: the thing's name (it's on you), or { unit, name, what } (BP.Afflicted).
                    if not who or (type(on) == "table" and on.unit == "player") or type(on) ~= "table" then
                        who = type(on) == "table" and { unit = on.unit, name = on.name, what = on.what, kind = kind }
                            or { unit = "player", what = on, kind = kind }
                    end
                end
            end
            if new then
                for kind in pairs(d.types or {}) do covered[kind] = true end
                out[#out + 1] = { spell = d.spell, due = isDue, who = who }
            end
        end
    end
    return out
end

-- Pure: a plan row as the list the buttons set (key first, then each press), holes kept.
function BP.List(row)
    local out = {}
    for i, slot in ipairs(BP.SLOTS) do out[i] = row and row[slot] or nil end
    return out
end

-------------------------------------------------------------------------------
-- What's worth having on a key now
-------------------------------------------------------------------------------
-- (0.35.582) The utility spells, every class's, best first: { spell, unit (nil: no target needed), rare }.
BP.UTILITY = {
    { spell = "Bash", unit = "target" },               -- druid (bear): a stun, stops a cast
    { spell = "Hammer of Justice", unit = "target" },  -- paladin: a stun at 10 yd
    { spell = "War Stomp" },                           -- tauren: everything near you
    { spell = "Entangling Roots", unit = "target" },   -- druid: hold it there, get away
    { spell = "Nature's Grasp", unit = "player" },     -- druid: the next to hit you is rooted
    { spell = "Hibernate", unit = "target", rare = true },     -- druid: a beast or dragonkin asleep
    { spell = "Soothe Animal", unit = "target", rare = true }, -- druid: a beast won't join in
    { spell = "Blessing of Protection", unit = "player", rare = true },   -- paladin
    { spell = "Divine Protection", unit = "player", rare = true },        -- paladin
}
-- (0.35.948) Where a candidate comes from that is only there while it's wanted, with no press of its own:
-- healing up after a fight, the campfire, a buff item, your route's thing to use.
BP.PASSING = { rest = true, camp = true, buffitem = true, route = true }
-- (0.35.956) Due for a while and then gone again, but a spell with a press of its own: a buff of yours
-- that's off, one a friend you target lacks, one someone in your group lacks. While due, the key.
-- (0.35.995) And a cure while someone has that kind of thing on them, bringing back the dead while someone is.
BP.KEY_WHEN_DUE = { buff = true, friend = true, groupbuff = true, cure = true, rez = true, back = true }
local function knows(spell) return E.Knows and E:Knows(spell) or false end
-- (26.51.42) A yes/no the game may hide: E.Yes, "no" when it's hidden. The old copy fell through to
-- `v and true` whenever E.Yes said no, so it tested the hidden value itself (an error on Forever).
local function yes(v) return E.Yes(v, false) end
BP.Yes = yes
-- (0.35.845) Would a step drop the shapeshift you're in now? -> fn(spell, kind) -> true / false; nil when
-- you're in none (a stance or an aura isn't left by casting: nothing to ask). FormSpells.lua's rule
-- (FS.DropsOf: Flow's record of what each spell did in each form, the form's own abilities, else what
-- kind of thing it is: an attack keeps it), with the kind the plan gives the step. Not stealth: Prowl's
-- opener is the form key's (Cast.lua), and every press would show you. Kept per form for a few seconds
-- (the plan asks for every spell you know).
local dropMemo = { form = nil, at = -math.huge, map = {} }
function BP.DropsNow()
    local FS, A = ns.formSpells, ns.api
    if not (FS and FS.DropsOf and A and A.Form) then return nil end
    local okF, form = pcall(A.Form)
    form = okF and form or nil
    if type(form) ~= "string" or not (form:find(" Form$") or form == "Ghost Wolf") then return nil end
    local now = GetTime()
    if dropMemo.form ~= form or now - dropMemo.at > 5 then dropMemo.form, dropMemo.at, dropMemo.map = form, now, {} end
    local memo = dropMemo.map
    local store = (FS.Store and FS.Store()) or {}
    local okA, abil = pcall(function() return FS.FormAbilities and FS.FormAbilities() end)
    abil = okA and type(abil) == "table" and abil or {}
    -- (0.35.881) A form your class has no list for (Aquatic Form): only what's seen or said to keep it.
    local bare, casts = false, nil
    local FN = ns.formsNoList
    if FN and FN.For then
        local okB, b, c = pcall(FN.For, form)
        if okB then bare, casts = b, c end
    end
    return function(spell, kind)
        local key = tostring(spell) .. "|" .. tostring(kind)
        local v = memo[key]
        if v == nil then
            local role = ns.spellRoles and ns.spellRoles.Of and ns.spellRoles.Of(spell) or nil
            local ok, d = pcall(FS.DropsOf, { spell = spell, kind = kind }, form, false, store[spell], abil[spell], role, bare, casts)
            v = ok and d == true
            memo[key] = v
        end
        return v
    end
end
-- (0.35.881) Worked out again at the next ask (tests; a spell the game just refused in your form).
function BP.ForgetDrops() dropMemo.form, dropMemo.at, dropMemo.map = nil, -math.huge, {} end
-- The candidates: { { step, kind, score, rare, due, drops } }. fight: at the pull (only what a fight needs).
-- drops: casting it takes you out of the form you're in (BP.DropsNow).
-- (0.35.603) due: worth doing now, for Best first: attacks with an enemy targeted or in a fight, heals
-- while you're hurt, a buff, food or a group buff that's wanted (they're only here when they are), a
-- cure for what's on you, bringing back the dead friend you target.
function BP.Candidates(fight)
    local out = {}
    mark()
    local def = E.Definition and E:Definition()
    local okD, drops = pcall(BP.DropsNow)
    drops = okD and drops or nil
    -- from (0.35.866): where it came from, for the pull record (PullRecord.lua): lock, list (the
    -- class's presses for your form, Q.MoreList), interrupt, quick, hot, heal, potion, utility, rez,
    -- cure, rest, camp, buff, buffitem, friend, groupbuff, other (and route, BP.Plan).
    -- (0.35.880) In a fight: never a spell the game won't cast in one (Prowl, NoFight.lua).
    local NF = ns.noFight
    -- (26.53.4) May something due take you out of your form for its press now?
    -- (26.53.296: a buff of your own in a form to travel in too, on the move; a cure or a res waits until you stand still.)
    local through = drops ~= nil and not fight and ns.buffCycle.HeldNow(E.lastCtx) == nil
    local others = through and ns.buffCycle.RidingNow() == nil
    local function add(step, kind, score, rare, due, from)
        if fight and step and step.spell and NF and NF.No(step.spell) then return end
        if step and BP.Id(step) then
            out[#out + 1] = { step = step, kind = kind, score = score, rare = rare, due = due and true or nil,
                drops = (drops and step.spell and drops(step.spell, kind)) or nil, from = from,
                -- (0.35.948: it takes its button's key, BP.Allocate; 0.35.956: a buff that's off too, "soft")
                now = (due and ((BP.PASSING[from or ""] and true) or (BP.KEY_WHEN_DUE[from or ""] and "soft"))) or nil }
            if through and (others or from == "buff") and out[#out].drops and out[#out].now == "soft" then out[#out].through = true end
            return out[#out]
        end
        return nil
    end
    local ctx = E.lastCtx
    -- (26.53.232: attackers on the one a quest has you protect are a fight near too, whoever is targeted: StartedLog.lua.)
    local hostile = fight or (ctx and ctx.hostile == true) or ns.startedLog.Attacked()
    -- (0.35.983) A class whose rotation is off has no reading of the moment: an enemy targeted still makes
    -- its fight spells due (the button they're on shows for them).
    if not hostile and not ctx and ns.fightOrder and ns.fightOrder.Enemy then
        local okE, enemy = pcall(ns.fightOrder.Enemy)
        hostile = okE and enemy or false
    end
    local hurt = fight or (tonumber(E.hurt) or 0) > 0 or (ctx and ctx.lowHealth == true) or false
    local deadFriend = UnitExists("target") and yes(UnitIsDead("target")) and yes(UnitIsFriend("player", "target")) or false
    local healUnit = "auto"   -- (each button's own: BP.WithUnits)
    -- (0.35.983) The fight's spells in their one order (FightOrder.lua): placed best first across the
    -- buttons with Fight. Also for a class whose first rotation is off: its list still orders the presses.
    local FO = ns.fightOrder
    local okO, order, lockSpell, untested = false, nil, nil, nil
    if FO and FO.On and FO.On() then okO, order, lockSpell, untested = pcall(FO.Now) end
    local ordered = okO and type(order) == "table" and #order > 0
    if ordered then
        for i, spell in ipairs(order) do
            -- (0.35.988) Each with its kind ("why this press") and its press by kind (FightKinds.lua).
            local okK, fk = pcall(FO.KindOf, spell)
            local c = add({ spell = spell, kind = "damage", unit = "target", reason = FO.Reason(i, untested, okK and fk or nil) }, "attack", 100 - i * 0.05, nil, hostile, "order")
            if c then
                c.order, c.lock = i, (spell == lockSpell) or nil
                local okP, cell = pcall(FO.CellOf, spell)
                if okP then c.cell = cell end
            end
        end
    end
    -- Attacks: what the key would hold at the pull, then the rest of your fight's spells in order.
    if def and ordered then
        local okS, stop = pcall(ns.queue.StopFor, E.INTERRUPTS, knows, function(spell)
            local ok, can, noPower = pcall(ns.api.Usable, spell)
            return ok and (yes(can) or noPower == true)
        end)
        if okS and stop then add({ spell = stop, kind = "damage", unit = "target" }, "attack", 92, nil, hostile, "interrupt") end
    elseif def then
        local okL, lock = pcall(function() return def.pullLock and def.pullLock(nil, E) end)
        if okL and lock then add({ spell = lock, kind = "damage", unit = "target" }, "attack", 100, nil, hostile, "lock") end
        local okM, more = pcall(ns.queue.MoreList, def, knows, E)
        for i, spell in ipairs(okM and more or {}) do add({ spell = spell, kind = "damage", unit = "target" }, "attack", 99 - i, nil, hostile, "list") end
        local okS, stop = pcall(ns.queue.StopFor, E.INTERRUPTS, knows, function(spell)
            local ok, can, noPower = pcall(ns.api.Usable, spell)
            return ok and (yes(can) or noPower == true)
        end)
        if okS and stop then add({ spell = stop, kind = "damage", unit = "target" }, "attack", 92, nil, hostile, "interrupt") end
    end
    mark("attacks")
    -- Heals: the quick one, the others, the heals over time (on a friendly target, else you).
    local C = ns.cast
    local quick = C and C.HealSpell and C:HealSpell()
    if quick then add({ spell = quick, kind = "heal", unit = healUnit }, "heal", 95, nil, hurt, "quick") end
    for i, spell in ipairs(def and def.hots or {}) do if knows(spell) then add({ spell = spell, kind = "heal", unit = healUnit }, "heal", 90 - i, nil, hurt, "hot") end end
    for i, spell in ipairs(def and def.heals or {}) do if knows(spell) then add({ spell = spell, kind = "heal", unit = healUnit }, "heal", 85 - i, nil, hurt, "heal") end end
    -- (26.52.117) Emergency heals (EmergencyHeals.lua): your form's own, your class's, then what you carry. EH.Place
    -- gives each its press below; the items were button 1's Alt only, and nobody's once your heals left that key.
    local EH = ns.emergencyHeals
    if EH.Button() then
        local form = ns.api.Form()
        local own = EH.InForm(form)
        local c = own and add(EH.SpellStep(own, form), "emergency", 96, nil, nil, "save")
        if c then c.formHeal = true end
        for i, spell in ipairs(EH.ClassSpells()) do add(EH.SpellStep(spell), "emergency", 81 - i * 0.1, true, nil, "save") end
    end
    for i, it in ipairs(EH.Carried()) do
        local c = add(EH.ItemStep(it), "emergency", 81 - i, true, nil, "potion")
        if c then c.spare = true end
    end
    mark("heals")
    -- (0.35.582) Utility: what a fight needs when it goes wrong. "I need to cast an interrupt ... War
    -- Stomp and Bash, and then if I'm trying to get away, I can use Entangling Roots or Nature's Grasp
    -- ... hibernate ... soothe." The ones you know, in this order.
    -- (0.35.740) Not a form's own ability (Bash, Bear Form's): "when I hit Bash, it just tells me that I'm in the
    -- wrong form." A heal takes you out of a form by itself; nothing takes you into one, so Bash on button 3
    -- did nothing as yourself. In Bear Form it's on button 1's presses (the form's keys).
    local formOnly = BP.FormOnly(def)
    for i, u in ipairs(BP.UTILITY) do
        if knows(u.spell) and not formOnly[u.spell] then add({ spell = u.spell, kind = "utility", unit = u.unit }, "utility", 74 - i, u.rare, nil, "utility") end
    end
    -- Bringing a friend back: Rebirth (in a fight too) on your target; out of one, your resurrection.
    -- (26.52.117: not without its reagent: its press goes to a potion or a bandage.)
    if knows("Rebirth") and not EH.Lacks("Rebirth") then add({ spell = "Rebirth", kind = "rez", unit = "target" }, "rez", 70, true, deadFriend, "rez") end
    -- Cures: one for each kind of thing (0.35.603), the one for what's on you now first.
    -- (0.35.753) In a fight too: "I have poison, and I have no recommendation for Cure Poison or Abolish
    -- Poison" (buttons 3 and 4 at the pull held Teleport: Moonglade and Cultivation instead).
    do
        -- (0.35.995) On you or on someone of your group in reach: the cure is due, on them, and says who.
        local okT, on = pcall(function()
            if not E._debuffTypes then return nil end
            local people = { { unit = "player" } }
            for _, u in ipairs(E.GroupUnits and E.GroupUnits() or {}) do people[#people + 1] = u end
            return BP.Afflicted(people, E._debuffTypes)
        end)
        for i, d in ipairs(BP.Cures(def and def.dispels, knows, okT and on or nil)) do
            -- (0.35.737: onYou: a button holding it shows for it out of a fight, X.Due.)
            local who = d.who
            add({ spell = d.spell, kind = "dispel", unit = who and who.unit or "player", target = who and who.name or nil, onYou = d.due or nil,
                  reason = who and string.format("%s on %s: %s", d.spell, who.name or "you", tostring(who.what or who.kind)) or nil },
                "cure", (d.due and 86 or 60) - i, nil, d.due, "cure")
        end
    end
    mark("utility and cures")
    if not fight then
        local X = ns.actions
        local _, class = UnitClass("player")
        local res = X and X.ResSpell and X.ResSpell(class, knows)
        -- (0.35.995) A dead friend you target, or anyone of your group who's dead and in reach: on the key, on them.
        local okDd, dead = pcall(BP.DeadNow)
        dead = okDd and dead or (deadFriend and { unit = "target" }) or nil
        if res then
            add({ spell = res, kind = "rez", unit = dead and dead.unit or "target", target = dead and dead.name or nil,
                  reason = dead and (res .. ": " .. (dead.name or "your target") .. " is dead") or nil },
                "rez", dead and 99 or 40, not dead, dead ~= nil, "rez")
        end
        -- You: food, drink and bandages, your buffs and buff items (the self button's reading).
        local BB = ns.buffButton
        local okJ, js = pcall(function() return BB and BB.JobSteps and BB.JobSteps() end)
        if okJ and type(js) == "table" then
            -- (0.35.948) Food, a bandage and a drink are items of kind "heal": marked as resting, so the
            -- button they're on shows for them (ExtraButton.lua X.DueWhy took them for a heal kept ready).
            if type(js.recover) == "table" then js.recover.rest = true end
            if type(js.camp) == "table" then js.camp.rest = true end
            add(js.recover, js.recover and js.recover.bandage and "bandage" or "food", 88, nil, true, "rest")
            local camp = add(js.camp, "food", 50, nil, true, "camp")
            if camp then camp.to = js.camp.to end   -- (26.52.54: sitting down too, on the button with Rest)
            -- (26.53.4: yours before a friend's and your group's. js.buffs is a friend's when you target one who lacks it.)
            local friends = js.buffs and js.buffs.unit == "target"
            add(js.buffs, "buff", friends and 77 or 78, nil, js.buffs and not js.buffs.faded, friends and "friend" or "buff")
            -- (0.35.956) Every other buff of yours that's off, in your rotation's order: each is due, and
            -- takes the key once the one before it is cast (BuffButton.lua BB.DueBuffs).
            for i, s in ipairs(type(js.buffsMore) == "table" and js.buffsMore or {}) do
                add(s, "buff", 78 - i * 0.01, nil, not (js.buffs and js.buffs.faded), "buff")
            end
            -- (26.53.4: not while it would be wasted, BI.ItemStep's soon: no fight ahead, a city.)
            if js.items and not js.items.soon then add(js.items, "buff", 65, nil, not js.items.faded, "buffitem") end
        end
        -- (26.53.4) Everything is on, and it took you out of your form: back into it.
        local back = add(ns.buffCycle.Back(), "buff", 64, nil, true, "back")
        if back then back.keyOnly = true end
        mark("you: food and buffs")
        -- Your group: a friend you target, then whoever lacks a buff.
        local XB = ns.extraButtons
        if def and ctx and XB and XB._Asking then
            XB._Asking(true)
            local okF, f = pcall(E.FriendTarget, E, ctx, def)
            -- (0.35.694) Not held for an enemy you've targeted: that's Flow's key keeping itself for the
            -- fight. A button that buffs casts on the person, whatever you target ("I'm in a group, and
            -- it's not showing me to do the buffs on the team": the next pull was always targeted).
            local okG, g = pcall(E.GroupBuff, E, BP.BuffCtx(ctx), def)
            XB._Asking(nil)
            add(okF and f or nil, "group", okF and f and f.kind == "heal" and 79 or 76.5, nil, true, "friend")
            add(okG and g or nil, "group", 76, nil, true, "groupbuff")
        end
        mark("your group")
    end
    -- (0.35.736) Every other spell you can cast, last: "build out all the spells that I can cast and
    -- populate the 20 ... on button 4 it just has Revive and Rebirth." They fill presses nothing else
    -- wants, in a fixed order, so a press keeps its spell from one moment to the next.
    local have = {}
    for _, c in ipairs(out) do local id = BP.Id(c.step); if id then have[id] = true end end
    local okK, list, units = pcall(BP.OtherSpellsNow, def)
    local okB, classBuffs = pcall(BP.ClassBuffsNow, def)
    classBuffs = okB and classBuffs or NO_BUFFS
    for i, spell in ipairs(okK and list or {}) do
        if not have["spell:" .. spell] then
            -- (standby: a press to have, never a reason for the button to show by itself)
            -- (0.35.838: an attack or a fight's utility by what it is, so it fills only a fight's button.)
            local role = ns.spellRoles and ns.spellRoles.Of(spell) or nil
            local kind = BP.OtherKind(role, ns.api.Harmful and ns.api.Harmful(spell) or nil, classBuffs[spell])
            local c = add({ spell = spell, kind = "other", unit = okK and units and units[spell] or nil, standby = true }, kind, 20 - i * 0.01, nil, false, "other")
            -- (26.52.25: not one of your class's buffs, so its press isn't one to keep for it: BP.KEEPS_PRESS.)
            if c and not classBuffs[spell] then c.filler = true end
        end
    end
    mark("every other spell")
    -- (0.35.995) The Buffs button's key with nothing due: of your buffs, the one that comes off next.
    if not fight then
        local BB = ns.buffButton
        local okR, rows = pcall(function() return BB and BB.BuffRows and BB.BuffRows(def, ctx) end)
        local spell = okR and BP.KeyDefault(rows) or nil
        BP.keyDefault = spell
        if spell then
            local found
            for _, c in ipairs(out) do if c.step.spell == spell and (c.step.unit == nil or c.step.unit == "player") then found = c break end end
            found = found or add({ spell = spell, kind = "buff", unit = "player", standby = true }, "buff", 19, nil, false, "nextoff")
            if found then found.keyDefault = true end
        end
    end
    -- (26.52.115) What the buttons without Fight are laid out from, whatever is due now (SteadyPress.lua).
    out.steady = BP.SteadyNow(def, okK and list or nil, classBuffs, quick)
    return out
end
BP.Candidates = ns.perf.Wrap(BP.PERF, BP.Candidates)

-- Not for a button: what isn't a spell you'd press in play (your swing, tracking, professions).
BP.NOT_PRESSED = {
    ["Attack"] = true, ["Auto Attack"] = true, ["Auto Shot"] = true, ["Shoot"] = true,
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true,
    ["Leatherworking"] = true, ["Tailoring"] = true, ["Jewelcrafting"] = true, ["Inscription"] = true,
    ["Mining"] = true, ["Smelting"] = true, ["Skinning"] = true, ["Herbalism"] = true, ["Fishing"] = true,
    ["Cooking"] = true, ["First Aid"] = true, ["Disenchant"] = true, ["Prospecting"] = true,
    ["Basic Campfire"] = true, ["Survey"] = true,
}
-- (0.35.753) Never a filler: travel (Teleport: Moonglade), tracking, summoning, Cultivation (the Flow key
-- offers it at a herb), and abilities only one form has that its keys don't list (Feral Charge, a talent:
-- Bear Form). "It's recommending Moonglade Portal ... It even has Cultivate there ... there should be
-- spells that, if I'm going into an attack, are applicable."
BP.NOT_FILLER = { ["Cultivation"] = true, ["Feral Charge"] = true, ["Feral Charge (Bear)"] = true, ["Feral Charge (Cat)"] = true,
    ["Hearthstone"] = true, ["Astral Recall"] = true }
function BP.NotFiller(spell)
    if type(spell) ~= "string" then return true end
    if BP.NOT_FILLER[spell] then return true end
    for _, p in ipairs({ "^Find ", "^Track ", "^Teleport", "^Portal", "^Summon ", "^Sense " }) do
        if spell:find(p) then return true end
    end
    return false
end
-- Pure: the spells to fill empty presses with: what you know and would press, your class's own
-- first (its buffs and heals, in their order), then the rest by name. known: { [name] = true }.
-- (0.35.737) Never a cure (one for each kind of thing is chosen with the cures: Cure Poison came back
-- here beside Abolish Poison, "Cure Poison shows up 2 times") nor a shapeshift: a form on Shift + F
-- changed you when you didn't mean to ("pressing Shift F still turns me into a bear"), and the forms
-- moved from press to press as a cure came and went.
function BP.OtherSpells(known, def, abilities)
    local out, seen = {}, {}
    for _, d in ipairs(type(def) == "table" and type(def.dispels) == "table" and def.dispels or {}) do
        if type(d) == "table" and d.spell then seen[d.spell] = true end
    end
    -- (0.35.738) Nor a form's own ability: Challenging Roar on F and Demoralizing Roar on Ctrl + F did
    -- nothing as yourself (button 1 has them, form by form).
    for spell in pairs(BP.FormOnly(def, abilities)) do seen[spell] = true end
    local function take(spell)
        if type(spell) == "string" and known[spell] and not seen[spell] and not BP.NOT_PRESSED[spell]
            and not BP.IsForm(spell) and not BP.NotFiller(spell) then
            seen[spell] = true
            out[#out + 1] = spell
        end
    end
    for _, field in ipairs({ "buffs", "hots", "heals" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            take(type(v) == "table" and (v.spell or v[1]) or v)
        end
    end
    local rest = {}
    for spell in pairs(known or {}) do
        if not seen[spell] then rest[#rest + 1] = spell end
    end
    table.sort(rest)
    for _, spell in ipairs(rest) do take(spell) end
    return out
end
-- Pure: the spells only a form can cast: those on a form's own keys (def.formKeys: Bear Form's Maul,
-- Cat Form's Claw) that you don't also cast as yourself (its "none" keys), and the class list's
-- form abilities. -> { [spell] = true }
local function spellsOf(keys, into)
    for _, v in pairs(type(keys) == "table" and keys or {}) do
        if type(v) == "string" then into[v] = true
        elseif type(v) == "table" then for _, s in ipairs(v) do if type(s) == "string" then into[s] = true end end end
    end
    return into
end
function BP.FormOnly(def, abilities)
    local out = {}
    local okF, forms = false, nil
    if type(def) == "table" and type(def.formKeys) == "function" then okF, forms = pcall(def.formKeys) end
    if okF and type(forms) == "table" then
        local own = spellsOf(forms.none, {})
        for name, keys in pairs(forms) do
            if name ~= "none" and keys ~= forms.none then
                for spell in pairs(spellsOf(keys, {})) do if not own[spell] then out[spell] = true end end
            end
        end
    end
    local FS = ns.formSpells
    local okA, abil = true, abilities
    if abil == nil then okA, abil = pcall(function() return FS and FS.FormAbilities and FS.FormAbilities() end) end
    for spell in pairs(okA and type(abil) == "table" and abil or {}) do out[spell] = true end
    return out
end
-- Pure: a shapeshift (Bear Form, Cat Form, Travel Form, Aquatic Form, Moonkin Form, Ghost Wolf...).
BP.FORMS = { ["Ghost Wolf"] = true, ["Shadowform"] = true, ["Stealth"] = true, ["Prowl"] = true }
function BP.IsForm(spell)
    return type(spell) == "string" and (spell:find(" Form$") ~= nil or BP.FORMS[spell] == true)
end
-- Who an other spell goes on: a friendly target else you for your class's buffs and heals, and
-- nothing for the rest (the game picks, as when you press it on your bar).
function BP.OtherUnit(spell, def)
    for _, field in ipairs({ "buffs", "hots", "heals" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            if (type(v) == "table" and (v.spell or v[1]) or v) == spell then return "auto" end
        end
    end
    return nil
end
-- (0.35.805) Your other spells and who each goes on, kept until your spells (E:RefreshSpells makes a
-- new list) or your class plan change: they were sorted again four times a second, with two new
-- tables for each spell. -> list, { [spell] = unit }
local others = {}
function BP.OtherSpellsNow(def)
    local known = E.KnownSpells and E:KnownSpells() or {}
    if others.list and others.known == known and others.def == def then return others.list, others.units end
    local list, units = BP.OtherSpells(known, def), {}
    for _, spell in ipairs(list) do units[spell] = BP.OtherUnit(spell, def) end
    others.known, others.def, others.list, others.units = known, def, list, units
    return list, units
end
BP._others = others   -- (tests)

-- (0.35.603) What button 1's key casts now, from its own secure attributes: { spell } or { item }, or nil.
function BP.KeyNow()
    local btn = _G.FlowCastButton
    if not (btn and btn.GetAttribute) then return nil end
    local spell, item = btn:GetAttribute("spell"), btn:GetAttribute("item")
    if spell then return { spell = spell } end
    if item then return { item = item } end
    return nil
end

-- (0.35.843) Your route's next step for the button with "Out in the world", when that isn't button 1 (Actions.lua
-- X:Current). (26.52.54) Whatever the step does: a spell, an item, the game's Interact, a click. -> the step, its button
function BP.WorldStep()
    local X, SP = ns.actions, ns.stepPress
    local b = SP.Owner("world")
    if b == 1 or not (X and X.Current) then return nil end
    local ok, s = pcall(X.Current, X, b)
    if not (ok and type(s) == "table" and BP.Id(s)) then return nil end
    return s, b
end
-- (26.52.54) Pure: something urgent out in the world (your line is out) has its button's key, whatever is on it: a
-- spell you gave the key steps aside, and goes nowhere else meanwhile. buttons: BP.Buttons' (changed); seen: added to.
function BP.ForUrgent(buttons, b, seen)
    for _, btn in ipairs(buttons or {}) do
        if btn.b == b and not btn.keyHeld and btn.pinned and btn.pinned.key then
            local id = BP.Id(btn.pinned.key)
            if id then seen[id] = true end
            btn.pinned.key = nil
        end
    end
    return seen
end

-- (0.35.843) Pure: a heal on the button's own target: whoever your mouse is over on a button for your
-- group, a friend you target else you on the others (Buttons.lua J.HealUnit). unitOf(b) -> unit.
-- (26.53.315) And a cure or a buff with nobody known to need it goes to the same one: "It shouldn't modify my heals to go to
-- me", whichever modifier picks the press. Not to whoever the mouse is over: with nobody there it would do nothing.
local function anybodys(s, unit)
    if unit ~= "auto" or not s.spell or (s.unit or "player") ~= "player" then return false end
    return (s.kind == "dispel" and not s.onYou) or (s.kind == "buff" and s.standby == true)
end
function BP.WithUnits(plan, unitOf)
    for b, row in pairs(plan or {}) do
        local unit = unitOf and unitOf(b)
        if unit then
            for slot, s in pairs(row) do
                -- (0.35.948: a spell; food and a bandage are items of kind "heal" and keep their own unit.)
                if s.kind == "heal" and s.spell and s.unit ~= unit or anybodys(s, unit) then
                    local copy = {}
                    for k, v in pairs(s) do copy[k] = v end
                    copy.unit = unit
                    row[slot] = copy
                end
            end
        end
    end
    return plan
end

-- (0.35.878) Which of button 1's presses follow your class's own for your form: all four, unless button 1
-- also heals (then Shift and Alt are its heal's and potion's, as the key's form handler leaves them:
-- Cast.lua C.FormSlots asks this too).
function BP.ClassSlots(J)
    J = J or ns.buttons
    if J and J.Has and J.Has(1, "heal") then return { "ctrl", "more" } end
    return { "ctrl", "shift", "alt", "more" }   -- (Cast.lua C.FORM_SLOTS order: the lists are picked from in this order)
end
-- (0.35.878) Button 1's presses as your class has them for the form you're in (its fightKeys: in Cat Form
-- Claw on the key, Ferocious Bite on Shift, Rake on Ctrl, Faerie Fire on Alt, Rip on Ctrl + Shift), out of
-- a fight and in one alike: the same ones the key's form handler swaps in when your form changes mid-fight
-- (Cast.lua C.FormPlan). "There was a point where these were not moving at all": until 0.35.843 button 1's
-- presses came from these lists; since then from the plan's deal, which an interrupt on cooldown or a
-- change of form reshuffled (the pull record: Prowl on Shift, Cower on Ctrl, Ferocious Bite on Alt).
-- Never one that drops the form you're in (0.35.845). -> { [slot] = step } or nil (a class without them:
-- the plan deals, and each spell keeps its press, BP.Allocate's homes).
-- "Button 1's Shift, Ctrl, Alt are your class's own for your form" (ns.db.buttonsClassPresses, on) turns it
-- off: the plan deals them as 0.35.843 to 0.35.877 did (each spell still keeps its press).
function BP.ClassOn() return not (ns.db and ns.db.buttonsClassPresses == false) end
-- (0.35.880) fight: at the pull and in a fight, never a spell the game won't cast there (Prowl on Ctrl +
-- Shift while you prowl: the next of the form's list instead, NoFight.lua).
function BP.ClassPresses(def, slots, fight)
    local C = ns.cast
    if not (type(def) == "table" and type(def.fightKeys) == "function" and C and C.FormPlan) then return nil end
    slots = slots or BP.ClassSlots()
    local okK, keys = pcall(def.fightKeys, E)
    if not okK or type(keys) ~= "table" then return nil end
    local okL, lock = pcall(function() return def.pullLock and def.pullLock(nil, E) end)
    local okD, drops = pcall(BP.DropsNow)
    drops = okD and drops or nil
    local NF = ns.noFight
    local function can(spell)
        return knows(spell) and not (drops and drops(spell, "utility")) and not (fight and NF and NF.No(spell))
    end
    local entry = { key = okL and lock or nil, ctrl = keys.ctrl, shift = keys.shift, alt = keys.alt, more = keys.more }
    local okP, _, plan = pcall(C.FormPlan, {}, { none = entry }, can, slots)
    local p = okP and type(plan) == "table" and plan[0] or nil
    if not p then return nil end
    local out = {}
    for _, slot in ipairs(slots) do
        if p[slot] then out[slot] = { spell = p[slot], kind = "damage", unit = "target", reason = "Your class's own press for this form" } end
    end
    return next(out) and out or nil
end
-- The buttons as the plan deals to them, from the map: every button you have, in order.
-- keyStep: button 1's key (Flow's pick, kept off the other buttons); its key is never dealt.
-- class: button 1's presses from your class (BP.ClassPresses); pins: { [b] = { [slot] = step } }, the
-- presses you gave a spell in Flow Buttons (0.35.879); both are placed before anything is dealt.
-- A button whose key is Flow Look's (the job "Flow Look's key", Buttons.lua J.LookHost) has its key held
-- too: the key runs Flow Look's macro, so the plan never deals that press, in a fight or out of one, and
-- the button's other jobs keep their own presses (Shift, Ctrl, Alt, Ctrl + Shift). btn.lookKey says so.
function BP.Buttons(J, keyStep, class, pins)
    local out = {}
    local okH, host = pcall(function() return J.LookHost and J.LookHost() or nil end)
    host = okH and host or nil
    for b = 1, J.Count() do
        local jobs = J.JobsOf(b)
        local set = {}
        for _, j in ipairs(jobs) do set[j] = true end
        local pinned, pinWhy = {}, {}
        if b == 1 and BP.Id(keyStep) then pinned.key = keyStep end
        for slot, s in pairs(b == 1 and class or {}) do pinned[slot], pinWhy[slot] = s, "class" end
        for slot, s in pairs(pins and pins[b] or {}) do
            if not ((b == 1 or b == host) and slot == "key") then pinned[slot], pinWhy[slot] = s, "yours" end
        end
        -- (0.35.1048, pull request 79) Flow Look's key as its only job: "Only these jobs", so nothing of the
        -- plan's fills its presses and crowds it with small icons (a spell you gave a press stays).
        local alone = ns.buttons and ns.buttons.LookAlone and ns.buttons.LookAlone(jobs) or false
        out[#out + 1] = { b = b, kinds = J.KindsOf and J.KindsOf(b) or BP.KindsOf(jobs), only = (J.Only(b) or alone) or nil, fights = set.fight or nil,
            keyHeld = (b == 1 or b == host) or nil, keyRepeat = b == 1 or nil, lookKey = (b ~= 1 and b == host) or nil,
            pinned = next(pinned) and pinned or nil, pinWhy = pinWhy }
    end
    return out
end
-- (26.53.4) Pure: Flow Look's key, out of a fight, is lent to what's due now on its button: "that's my button for" buffs, and
-- the key was Flow Look's for good, so no missing buff could ever stand on it. looking: Flow Look has a name to look for:
-- then your route's steps leave the key to it, but for what's in reach (a corpse to skin). In a fight it's Flow Look's.
function BP.Lend(buttons, looking)
    for _, btn in ipairs(buttons) do if btn.lookKey then btn.lend = looking and true or "all" end end
    return buttons
end
-- (0.35.878) Pure: the buttons' set-up as one string: the homes are kept while it stays the same.
function BP.Sig(buttons)
    local parts = {}
    for _, btn in ipairs(buttons or {}) do
        local kinds = {}
        for k in pairs(btn.kinds or {}) do kinds[#kinds + 1] = k end
        table.sort(kinds)
        local pins = {}
        for _, slot in ipairs(BP.SLOTS) do
            local w = btn.pinWhy and btn.pinWhy[slot]
            if w == "yours" then pins[#pins + 1] = slot .. "=" .. tostring(BP.Id(btn.pinned[slot])) end
        end
        -- (A key that is Flow Look's: the spells' presses are learned again without it.)
        parts[#parts + 1] = string.format("%d:%s:%s:%s", btn.b, table.concat(kinds, ","), btn.only and "only" or "", table.concat(pins, ","))
            .. (btn.lookKey and ":look" or "")
    end
    return table.concat(parts, "|")
end
-- (0.35.878) Each spell's press, kept per form (Cat Form's are Cat Form's) for the session and forgotten
-- when a button's jobs or your pins change: { sig, [formKey] = { [id] = { b, slot } } }.
-- (26.52.115) That's for buttons with Fight. On the others a spell has one press for all forms: SteadyPress.lua's
-- layout, and any = what they learned besides.
BP.homes = { sig = nil, byForm = {} }
function BP.FormKey()
    local A = ns.api
    local okF, form = pcall(function() return A and A.Form and A.Form() end)
    local okS, st = pcall(function() return IsStealthed and IsStealthed() end)
    st = okS and A and A.Safe and A.Safe(st) == true
    return tostring(okF and form or "none") .. (st and "+stealth" or "")
end
function BP.HomesFor(sig, formKey)
    local H = BP.homes
    if H.sig ~= sig then H.sig, H.byForm, H.any = sig, {}, {} end
    H.byForm[formKey] = H.byForm[formKey] or {}
    H.any = H.any or {}
    return H.byForm[formKey], H.any
end
function BP.ForgetHomes() BP.homes.sig, BP.homes.byForm, BP.homes.any = nil, {}, {} end

local cache = { at = -1, fight = nil, plan = nil }
-- The plan now: { [b] = row }, { [id] = true } for the steps that are due. Worked out at most every
-- 0.2 s: the buttons' ticks, the self button's presses and the pull all ask.
-- keyStep: button 1's key as the fight or your rotation picked it (E.shown, the pull's lock); nil:
-- what the key casts now; false: none.
function BP.Plan(fight, keyStep)
    local J = ns.buttons
    if not J then return {} end
    fight = fight and true or false
    if keyStep == nil then keyStep = BP.KeyNow() end
    local keyId = keyStep and BP.Id(keyStep) or nil
    if cache.plan and cache.fight == fight and cache.keyId == keyId and GetTime() - cache.at < 0.2 then return cache.plan, cache.due end
    local cands = BP.Candidates(fight)
    local world, worldB
    if not fight then
        local okW, w, to = pcall(BP.WorldStep)
        if okW and w then
            world, worldB = w, to
            -- (26.53.4: what may wait, a form to travel in or tracking, after your missing buffs.)
            -- (26.53.296: w.away, Flow Look's with none near: it has the key as ever, and is no reason for the button to be up.)
            table.insert(cands, 1, { step = w, kind = "world", score = w.canWait and 60 or 200, due = not w.away or nil, from = "route", now = true, to = to })
        end
        local ctx = E.lastCtx
        BP.BuffsFirst(cands, { low = not E.HealthFine(ctx) and E.QuiteHurt(ctx), near = ctx == nil or (ctx.hostile and ctx.near ~= false),
                               buffsOn = function(b) return J.KindsOf(b).buff == true end })
    end
    local due = {}
    for _, c in ipairs(cands) do
        local id = c.due and BP.Id(c.step)
        if id then due[id] = true end
    end
    -- (0.35.878) Button 1's presses from your class, your own pins (0.35.879), and each spell's press.
    local def = E.Definition and E:Definition()
    local okC, class = false, nil
    -- (0.35.983) With the fight's spells in priority order across the buttons (FightOrder.lua) the class's
    -- presses are that order's; in a fight the spell the key was locked to is the one that takes no press.
    local orderOn = false
    for _, c in ipairs(cands) do if c.order then orderOn = true break end end
    if orderOn and fight and keyId then
        local isOne = false
        for _, c in ipairs(cands) do if c.order and BP.Id(c.step) == keyId then isOne = true break end end
        if isOne then for _, c in ipairs(cands) do if c.order then c.lock = (BP.Id(c.step) == keyId) or nil end end end
    end
    if BP.ClassOn() and not orderOn then okC, class = pcall(BP.ClassPresses, def, nil, fight) end
    local pins = BP.PinsNow and BP.PinsNow(cands, fight, keyStep) or nil   -- (0.35.910: for your form and in a fight or not)
    local buttons = BP.Buttons(J, keyStep, okC and class or nil, pins)
    if not fight then BP.Lend(buttons, ns.look and ns.look.HasName and ns.look.HasName() or false) end
    local homes, any = BP.HomesFor(BP.Sig(buttons), BP.FormKey())
    local fights = {}
    for _, btn in ipairs(buttons) do fights[btn.b] = btn.fights end
    local steady = BP.SteadyFor(cands.steady, buttons)
    if steady then steady, cands = ns.emergencyHeals.Apply(steady, cands, buttons, fight) end
    BP.HomesPut(homes, any, steady, fights)
    if not fight then
        for _, btn in ipairs(buttons) do
            if btn.b >= 2 then btn.hold, btn.had = BP.JustPressed(btn.b), BP.RowIds(not cache.fight and cache.plan and cache.plan[btn.b] or nil) end
        end
    end
    local seen = (world and world.urgent) and BP.ForUrgent(buttons, worldB, {}) or {}
    local dealt, why, waits = BP.Allocate(cands, buttons, seen, homes, fight)
    BP.HomesKeep(homes, any, fights)
    local plan = BP.WithUnits(dealt, J.HealUnit)
    cache.at, cache.fight, cache.keyId, cache.plan, cache.due = GetTime(), fight, keyId, plan, due
    cache.why, cache.cands, cache.waits = why, cands, waits
    return plan, due
end
-- (26.52.25) Pure: the ids on a row of the plan. -> { [id] = true }
function BP.RowIds(row)
    local out = {}
    for _, slot in ipairs(BP.SLOTS) do
        local id = BP.Id(row and row[slot])
        if id then out[id] = true end
    end
    return out
end
-- Pure: pressed so lately that nothing that is used up may come under your finger? at: the button's last press (nil: none).
function BP.HoldAt(at, now) return at ~= nil and now - at >= 0 and now - at < BP.PRESS_HOLD end
function BP.JustPressed(b)
    local BS = ns.buttonsStay
    return BP.HoldAt(BS and BS.touchedAt and BS.touchedAt[b], GetTime())
end
-- Why a step the plan was given is on no button (the last plan's words), or nil: the food check (RestWhy.lua).
function BP.WaitsWhy(step)
    local id = BP.Id(step)
    return id and cache.waits and cache.waits[id] or nil
end
-- (0.35.866) The plan, why each press got its step ({ [b] = { [slot] = pass } }, BP.Allocate) and every
-- candidate by its id ({ [id] = { step, kind, score, from, ... } }): the pull record's reading
-- (PullRecord.lua). The plan the buttons were just given (the 0.2 s cache); worked out again only if
-- that ran out. Reads nothing new and sets nothing.
function BP.Explain(fight, keyStep)
    local plan = BP.Plan(fight, keyStep)
    local mine = cache.plan == plan
    local byId = {}
    for _, c in ipairs(mine and cache.cands or {}) do
        local id = BP.Id(c.step)
        if id and not byId[id] then byId[id] = c end
    end
    return plan, mine and cache.why or {}, byId
end
-- (0.35.876) Pure: is a step one of a button's own jobs that isn't fighting (a heal on a heal button, a
-- cure on a cure button)? kind: the plan's kind for it (a candidate's); kinds: the button's
-- (BP.KindsOf). A fight's own spells (attacks, utility) are never "own" here: those are the fight's.
function BP.IsOwn(kind, kinds)
    return kind ~= nil and type(kinds) == "table" and kinds[kind] == true and not BP.Fights(kind)
end
-- Is the step on button b one of its own jobs that isn't fighting? Reads the plan just made (its 0.2 s
-- cache: at the pull, the fight's). false when the plan doesn't know the step.
function BP.OwnJob(b, step, fight)
    local J = ns.buttons
    local id = BP.Id(step)
    if not (J and id) then return false end
    local plan, why, byId = BP.Explain(fight ~= false, nil)
    -- (0.35.879) A spell you gave the key yourself (Flow Buttons) is the button's job: you chose it.
    if why[b] and why[b].key == "yours" and plan[b] and BP.Id(plan[b].key) == id then return true end
    local c = byId[id]
    return BP.IsOwn(c and c.kind, J.KindsOf(b)) and true or false
end
-- (26.53.4) What the buff cycle offers on button b's key now (BuffCycle.lua BC.CYCLE), or nil. Out of a fight.
function BP.CycleStep(b)
    local plan, why = BP.Explain(false)
    local s = plan[b] and plan[b].key
    if not s or not why[b] or why[b].key ~= "now" then return nil end
    for _, c in ipairs(cache.cands or {}) do
        if c.step == s then return ns.buffCycle.CYCLE[c.from or ""] and s or nil end
    end
    return nil
end
-- (0.35.879) The plan worked out again at the next ask (a pin changed).
function BP.Invalidate() cache.at = -1 end
function BP.Extras(fight) return BP.Plan(fight) end   -- (its first name: buttons 3 and 4)
-- Button b's planned row.
function BP.Row(b, fight, keyStep)
    return BP.Plan(fight, keyStep)[b]
end
-- (0.35.603) A button's row and whether any of its presses is due now (a button with nothing due
-- goes away out of a fight).
function BP.RowDue(b, fight)
    local row = BP.Row(b, fight)
    if not row then return nil, false end
    local _, due = BP.Plan(fight)
    for _, slot in ipairs(BP.SLOTS) do
        local s = row[slot]
        if s and due and due[BP.Id(s)] then return row, true end
    end
    return row, false
end
-- (0.35.935) Pure: the presses of a row that are due, in words: "Mark of the Wild (Ctrl + Shift)".
-- row: { [slot] = step }; due: { [id] = true }. "" when none.
BP.SLOT_WORDS = { key = "its key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
function BP.DueWords(row, due)
    local out = {}
    for _, slot in ipairs(BP.SLOTS) do
        local s = row and row[slot]
        if s and due and due[BP.Id(s)] then out[#out + 1] = string.format("%s (%s)", (s.spell or s.item) and tostring(s.spell or s.item) or ns.stepPress.Words(s), BP.SLOT_WORDS[slot] or slot) end
    end
    return table.concat(out, ", ")
end
-- (0.35.948) The ids of button b's presses that are due now (ButtonsStay.lua: a due thing left unpressed), and the steps.
function BP.DueIds(b, fight)
    local plan, due = BP.Plan(fight)
    local out, steps = {}, {}
    for _, slot in ipairs(BP.SLOTS) do
        local s = plan and plan[b] and plan[b][slot]
        local id = BP.Id(s)
        if id and due and due[id] then out[#out + 1] = id; steps[#steps + 1] = s end
    end
    return out, steps
end
function BP.DueNames(b, fight)
    local plan, due = BP.Plan(fight)
    return BP.DueWords(plan and plan[b], due)
end
-- (0.35.603) Button 1's Shift, Ctrl, Alt and Ctrl + Shift as the target button sets them
-- ({ shift, ctrl, alt, more }), around its key.
function BP.TargetQueue(fight, keyStep)
    local row = BP.Row(1, fight, keyStep)
    if not row then return nil end
    return { shift = row.shift, ctrl = row.ctrl, alt = row.alt, more = row.more }
end

function BP.Lines()
    local J = ns.buttons
    local out = { "Flow button plan (each button's jobs; button 1's key is Flow's own pick):" }
    local okP, plan, due = pcall(BP.Plan, InCombatLockdown(), E.shown)
    for b = 1, J and J.Count() or 0 do
        local row = okP and plan[b] or {}
        local parts = {}
        for i, slot in ipairs(BP.SLOTS) do
            local s = row[slot]
            local star = (s and due and due[BP.Id(s)]) and "*" or ""
            local w = okP and cache.plan == plan and cache.why and cache.why[b] and cache.why[b][slot]   -- (0.35.879: yours, class, home)
            if s and (w == "yours" or w == "class" or w == "home" or w == "now" or w == "order") then star = star .. " (" .. w .. ")" end
            parts[#parts + 1] = string.format("%s %s%s", ({ "key", "Shift", "Ctrl", "Alt", "Ctrl+Shift" })[i], s and tostring(s.spell or s.item or ns.stepPress.Words(s)) or "-", star)
        end
        out[#out + 1] = string.format("  button %d (%s%s): %s", b, J.JobWords and J.JobWords(b) or "?", J.Only(b) and ", only these" or "", table.concat(parts, ", "))
    end
    out[#out + 1] = "  (* due now)"
    for id, w in pairs(okP and cache.waits or {}) do out[#out + 1] = string.format("  waiting, on no button: %s (%s)", tostring(id), tostring(w)) end
    if not okP then out[#out + 1] = "  the plan failed: " .. tostring(plan) end
    -- (0.35.737) Whether Flow can see a poison or curse on you: the button with its cure shows only then.
    local r = E.debuffRead
    if r then
        out[#out + 1] = string.format("  poisons and curses on you: read %d time(s), the game refused %d, its kind hidden %d; last seen: %s",
            r.ok or 0, r.failed or 0, r.hidden or 0, r.lastSeen and (r.lastSeen .. " at " .. tostring(r.lastAt)) or "none this session")
    end
    -- (0.35.995) The utility keys' rule: each condition as it reads now.
    local conds = {}
    for _, c in ipairs(cache.cands or {}) do
        if c.due and BP.KEY_WHEN_DUE[c.from or ""] then
            conds[#conds + 1] = string.format("%s: %s%s", tostring(c.from), tostring(c.step.spell), c.step.target and (" on " .. tostring(c.step.target)) or "")
        end
    end
    out[#out + 1] = "  a utility key holds the first of (" .. table.concat(BP.KEY_ORDER, ", ") .. ") that's true now, else its default; true now: "
        .. (#conds > 0 and table.concat(conds, "; ") or "none") .. "; the Buffs key's default (comes off next): " .. tostring(BP.keyDefault or "none")
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "fight", short = "Button 1: your class's own for each form",
        label = "Button 1's Shift, Ctrl, Alt are your class's own for your form",
        tip = "Ticked: button 1's presses are your class's for the form you're in, the same every fight and out of one (a cat: Ferocious Bite on Shift, Rake on Ctrl, "
            .. "Faerie Fire on Alt, Rip on Ctrl + Shift). Not ticked: Flow deals them from everything you can cast, as the other buttons. Either way a spell keeps the press it had, "
            .. "and Flow Buttons lets you give any press a spell of your own.",
        get = function() return BP.ClassOn() end,
        set = function(on) ns.db.buttonsClassPresses = on and true or false end }
end
