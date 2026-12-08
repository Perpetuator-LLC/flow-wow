-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPlan.lua
-- One plan for every easy button: each button's key and its four presses,
-- and never the same spell twice (0.35.576).
--
-- "We don't want to waste any of the easy buttons with modifiers by having the
-- same spell in it multiple times ... If the user has 2 easy buttons and we
-- have 4 modifiers, that's 10 spells there ... 4 easy buttons ... 20 spells
-- managed by us, and we'd like those to all be different ... you can kind of
-- theme each one of the easy buttons ... I want my R button ... to be my
-- healing button ... rebirth ... a very rare one, so it should be down on like
-- one of the CS or alt."
--
-- A button has a theme (registry "buttonTheme": what kinds of step it takes).
-- Each tick Flow gathers every step worth having on a key now, from the whole
-- situation (your attacks, heals, potion, cures, food, buffs, your group's
-- buffs, a dead friend), each with a kind and a score; BP.Allocate deals them
-- out: each button's key the best of its theme, then Shift, Ctrl, Alt and
-- Ctrl + Shift the next; rare ones (Rebirth, a potion) on the lowest presses;
-- a press its theme can't fill takes the best left of any; nothing twice.
--
-- Rolled out button by button: buttons 3 and 4 first (ExtraButton.lua), the
-- spells already on the target and self buttons kept off them.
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

-- The themes: { name, tip, takes = { [kind] = true } (nil: every kind) }.
local THEMES = {
    { "attack",     { order = 10, name = "Attack",       takes = { attack = true },
        tip = "Your target: attacks, the interrupt, the next spells of your rotation." } },
    { "heal",       { order = 20, name = "Heal",         takes = { heal = true, emergency = true, bandage = true },
        tip = "Heals (on a friendly target, else you), your healthstone or potion, a bandage." } },
    -- (0.35.694) Your buffs and your group's on one button: "buff me and buff the group, just all, not
    -- one: whatever button has buffs." Nothing twice, so the first button that takes buffs gets them.
    { "self",       { order = 30, name = "Self",         takes = { cure = true, food = true, buff = true, group = true, bandage = true, emergency = true },
        tip = "You: cures, eating and drinking, your buffs and your group's." } },
    { "others",     { order = 40, name = "Others",       takes = { group = true, heal = true, rez = true },
        tip = "Your group and friends: their buffs, heals on them, bringing them back." } },
    { "buffs",      { order = 50, name = "Buffs and food", takes = { buff = true, group = true, food = true },
        tip = "Your buffs, your group's, food and drink." } },
    { "utility",    { order = 55, name = "Utility",      takes = { utility = true, emergency = true, rez = true },
        tip = "In a fight when it goes wrong: interrupts and stuns, getting away (roots), putting one to sleep, your potion, Rebirth." } },
    { "everything", { order = 60, name = "Everything",   takes = nil,
        tip = "Whatever matters most now, of every kind." } },
}
for _, t in ipairs(THEMES) do ns:Register("buttonTheme", t[1], t[2]) end

-- Pure (0.35.694): the situation as a buff button sees it: an enemy targeted doesn't hold a buff for a friend.
function BP.BuffCtx(ctx)
    if type(ctx) ~= "table" or not ctx.hostile then return ctx end
    return setmetatable({ hostile = false }, { __index = ctx })
end
function BP.Themes()
    local out = {}
    for key, def in ns:Each("buttonTheme") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b) return (a.def.order or 0) < (b.def.order or 0) end)
    return out
end
function BP.Takes(theme, kind)
    local def = ns:Get("buttonTheme", theme or "everything")
    if not def or not def.takes then return true end
    return def.takes[kind] == true
end

-------------------------------------------------------------------------------
-- Dealing them out (pure)
-------------------------------------------------------------------------------
-- What a step is, for "never twice": the spell, or the item (not who it's on).
function BP.Id(s)
    if type(s) ~= "table" then return nil end
    return s.spell and ("spell:" .. s.spell) or (s.item and ("item:" .. tostring(s.item):match("(%d+)"))) or nil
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
function BP.OtherKind(role, harmful)
    if role and BP.FIGHT_ROLES[role] then return "utility" end
    if harmful == true then return "attack" end
    return "other"
end

-- cands: { { step, kind, score, rare } }; buttons: { { b, theme, pinned = { [slot] = step } } }
-- in order; seen: { [id] = true } already on other buttons (added to).
--   -> { [b] = { key = step, shift = step, ctrl = step, alt = step, more = step } }
function BP.Allocate(cands, buttons, seen)
    seen = seen or {}
    local list = {}
    for i, c in ipairs(cands or {}) do
        if c.step and BP.Id(c.step) then list[#list + 1] = { c = c, i = i } end
    end
    table.sort(list, function(a, b)
        local sa, sb = a.c.score or 0, b.c.score or 0
        if sa ~= sb then return sa > sb end
        return a.i < b.i
    end)
    local out = {}
    local function free(id) return id and not seen[id] end
    -- Pinned slots first: they're yours.
    for _, btn in ipairs(buttons or {}) do
        out[btn.b] = {}
        for slot, s in pairs(btn.pinned or {}) do
            local id = BP.Id(s)
            if id and not seen[id] then out[btn.b][slot] = s; seen[id] = true end
        end
    end
    -- Each button's own theme: plain steps from the key down, rare ones from the bottom up.
    for _, btn in ipairs(buttons or {}) do
        local mine = out[btn.b]
        local plain, rare = {}, {}
        for _, e in ipairs(list) do
            if BP.Takes(btn.theme, e.c.kind) and free(BP.Id(e.c.step)) then
                if e.c.rare then rare[#rare + 1] = e.c else plain[#plain + 1] = e.c end
            end
        end
        local ri = 1
        for k = #BP.SLOTS, 2, -1 do   -- rare: Ctrl + Shift, then Alt (never the key)
            local slot = BP.SLOTS[k]
            if k < 4 then break end
            local c = rare[ri]
            if c and not mine[slot] and free(BP.Id(c.step)) then mine[slot] = c.step; seen[BP.Id(c.step)] = true; ri = ri + 1 end
        end
        local pi = 1
        for _, slot in ipairs(BP.SLOTS) do
            while not mine[slot] and plain[pi] do
                local c = plain[pi]
                pi = pi + 1
                if free(BP.Id(c.step)) then mine[slot] = c.step; seen[BP.Id(c.step)] = true end
            end
        end
    end
    -- A press its theme couldn't fill: the best left of any kind (not the key: that stays its
    -- theme's). (0.35.579: never an attack on a button that isn't for attacking: a heal button
    -- filled with Prowl, Dash and Cower was no use.)
    local rareStep = {}
    for _, e in ipairs(list) do if e.c.rare then rareStep[e.c.step] = true end end
    for _, btn in ipairs(buttons or {}) do
        local mine = out[btn.b]
        local attacks = btn.theme == "attack" or btn.theme == "everything" or btn.theme == nil
        -- (0.35.838) Nor anything else you use in a fight: "R is set to Buff your group only, yet shows
        -- Nature's Grasp, Entangling Roots and War Stomp." Those are utility (stop it, get away), and the
        -- filler only kept attacks off; Starfire came in the same way from your other spells. A fight
        -- spell fills only a button that's for fighting (BP.Fights).
        -- (Plain ones from the key down, then rare ones from Ctrl + Shift up: Rebirth stays low.)
        -- (0.35.736: from the key, not Shift. An empty key took its Shift's spell below, which left
        -- Shift empty while spells were still to be had: a gap in the middle of the presses.)
        for k = 1, #BP.SLOTS do
            local slot = BP.SLOTS[k]
            if not mine[slot] then
                for _, e in ipairs(list) do
                    local id = BP.Id(e.c.step)
                    if free(id) and not e.c.rare and (attacks or not BP.Fights(e.c.kind)) then mine[slot] = e.c.step; seen[id] = true; break end
                end
            end
        end
        for k = #BP.SLOTS, 2, -1 do
            local slot = BP.SLOTS[k]
            if not mine[slot] then
                for _, e in ipairs(list) do
                    local id = BP.Id(e.c.step)
                    if free(id) and e.c.rare and (attacks or not BP.Fights(e.c.kind)) then mine[slot] = e.c.step; seen[id] = true; break end
                end
            end
        end
        -- (0.35.579) Its theme had nothing left for the key: the first press moves up (one that
        -- isn't rare, if any), so the key never sits empty while its presses cast.
        if not mine.key then
            local from
            for k = 2, #BP.SLOTS do
                local s = mine[BP.SLOTS[k]]
                if s and not rareStep[s] then from = BP.SLOTS[k] break end
            end
            if not from then
                for k = 2, #BP.SLOTS do if mine[BP.SLOTS[k]] then from = BP.SLOTS[k] break end end
            end
            if from then mine.key, mine[from] = mine[from], nil end
        end
    end
    return out
end
-- (0.35.603) Pure: Best first (Buttons.lua J.BestFirst). Dealt by press across the buttons, biggest
-- button first (BP.BySize): every button's key, then every Shift, then Ctrl, Alt and Ctrl + Shift.
-- (0.35.615) "There should never be a gap. The control shift should not be filled if alt is not filled,
-- control is not filled, shift's not filled." So nothing jumps ahead to a low press: the order is what's
-- due (the nearest button first; a button's theme picks among it), then what isn't due, then the rare
-- ones (Rebirth, a resurrection, your potion) when nothing else is left. A rare one that's due (Rebirth
-- with a dead friend targeted) goes with what's due. Pinned slots (button 1's key while the fight has a
-- pick of its own) are kept. Nothing twice.
--   -> { [b] = row }, { [id] = true } for the steps that are due
function BP.AllocateBestFirst(cands, buttons, seen)
    seen = seen or {}
    local list, due = {}, {}
    for i, c in ipairs(cands or {}) do
        local id = c.step and BP.Id(c.step)
        if id then
            list[#list + 1] = { c = c, i = i }
            if c.due then due[id] = true end
        end
    end
    table.sort(list, function(a, b)
        local da, db = a.c.due and 1 or 0, b.c.due and 1 or 0
        if da ~= db then return da > db end
        local ra, rb = a.c.rare and 1 or 0, b.c.rare and 1 or 0
        if ra ~= rb then return ra < rb end
        local sa, sb = a.c.score or 0, b.c.score or 0
        if sa ~= sb then return sa > sb end
        return a.i < b.i
    end)
    local out = {}
    local function free(id) return id and not seen[id] end
    local function take(btn, slot, c) out[btn.b][slot] = c.step; seen[BP.Id(c.step)] = true end
    for _, btn in ipairs(buttons or {}) do
        out[btn.b] = {}
        for slot, s in pairs(btn.pinned or {}) do
            local id = BP.Id(s)
            if id and not seen[id] then out[btn.b][slot] = s; seen[id] = true end
        end
    end
    -- One of the list: wantDue (true / false), of a theme (nil: any), rare ones too or not.
    local function first(wantDue, theme, rareToo)
        for _, e in ipairs(list) do
            if free(BP.Id(e.c.step)) and (e.c.due and true or false) == wantDue and (rareToo or wantDue or not e.c.rare)
                and (not theme or BP.Takes(theme, e.c.kind)) then return e.c end
        end
    end
    for k = 1, #BP.SLOTS do
        local slot = BP.SLOTS[k]
        for n, btn in ipairs(buttons or {}) do
            if not out[btn.b][slot] then
                local theme = n > 1 and btn.theme or nil
                local pick = (theme and first(true, theme)) or first(true)
                    or (theme and first(false, theme)) or first(false)
                    or (theme and first(false, theme, true)) or first(false, nil, true)
                if pick then take(btn, slot, pick) end
            end
        end
    end
    return out, due
end

-- (0.35.611) Pure: the buttons from the biggest to the smallest (the same size: by number). "The
-- priority was the big buttons. So everything gravitates there ... going out from the biggest to the
-- smallest. And right now we have like the revive ones at the lowest button, and they should be in
-- closer." sizeOf(b) -> its size on the screen (nil: as button 1's).
function BP.BySize(buttons, sizeOf)
    local out = {}
    for i, btn in ipairs(buttons or {}) do out[i] = btn end
    local size = {}
    for _, btn in ipairs(out) do size[btn.b] = tonumber(sizeOf and sizeOf(btn.b)) or 1 end
    table.sort(out, function(a, b)
        local sa, sb = size[a.b], size[b.b]
        if math.abs(sa - sb) > 0.001 then return sa > sb end
        return a.b < b.b
    end)
    return out
end
BP.FRAMES = { "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }
local function onScreenSize(b)
    local f = _G[BP.FRAMES[b] or ""]
    if not (f and f.GetEffectiveScale and f.GetWidth) then return nil end
    return (f:GetWidth() or 0) * (f:GetEffectiveScale() or 1)
end

-- (0.35.603) Pure: one cure for each kind of thing on you: "I did notice that I got poison on 2 of them"
-- (Abolish Poison on Shift, Cure Poison on Ctrl: two spells, one job). The first one you know of each
-- kind, in the class's order (the better first); each with whether you have that kind on you now.
--   dispels: { { spell, types = { Poison = true } } }; knows(spell); onYou: { [type] = name } or nil
function BP.Cures(dispels, knows, onYou)
    local out, covered = {}, {}
    for _, d in ipairs(dispels or {}) do
        if d.spell and knows(d.spell) then
            local new, isDue = false, false
            for kind in pairs(d.types or {}) do
                if not covered[kind] then new = true end
                if onYou and onYou[kind] then isDue = true end
            end
            if new then
                for kind in pairs(d.types or {}) do covered[kind] = true end
                out[#out + 1] = { spell = d.spell, due = isDue }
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
local function knows(spell) return E.Knows and E:Knows(spell) or false end
local function yes(v) return E.Yes and E.Yes(v, false) or (v and true or false) end
-- The candidates: { { step, kind, score, rare, due } }. fight: at the pull (only what a fight needs).
-- (0.35.603) due: worth doing now, for Best first: attacks with an enemy targeted or in a fight, heals
-- while you're hurt, a buff, food or a group buff that's wanted (they're only here when they are), a
-- cure for what's on you, bringing back the dead friend you target.
function BP.Candidates(fight)
    local out = {}
    mark()
    local def = E.Definition and E:Definition()
    local function add(step, kind, score, rare, due)
        if step and (step.spell or step.item) then out[#out + 1] = { step = step, kind = kind, score = score, rare = rare, due = due and true or nil } end
    end
    local ctx = E.lastCtx
    local hostile = fight or (ctx and ctx.hostile == true) or false
    local hurt = fight or (tonumber(E.hurt) or 0) > 0 or (ctx and ctx.lowHealth == true) or false
    local deadFriend = UnitExists("target") and yes(UnitIsDead("target")) and yes(UnitIsFriend("player", "target")) or false
    local J = ns.buttons
    local healUnit = J and J.HealUnit and J.HealUnit(3) or "player"
    -- Attacks: what the key would hold at the pull, then the rest of your fight's spells in order.
    if def then
        local okL, lock = pcall(function() return def.pullLock and def.pullLock(nil, E) end)
        if okL and lock then add({ spell = lock, kind = "damage", unit = "target" }, "attack", 100, nil, hostile) end
        local okM, more = pcall(ns.queue.MoreList, def, knows, E)
        for i, spell in ipairs(okM and more or {}) do add({ spell = spell, kind = "damage", unit = "target" }, "attack", 99 - i, nil, hostile) end
        local okS, stop = pcall(ns.queue.StopFor, E.INTERRUPTS, knows, function(spell)
            local ok, can, noPower = pcall(ns.api.Usable, spell)
            return ok and (yes(can) or noPower == true)
        end)
        if okS and stop then add({ spell = stop, kind = "damage", unit = "target" }, "attack", 92, nil, hostile) end
    end
    mark("attacks")
    -- Heals: the quick one, the others, the heals over time (on a friendly target, else you).
    local C = ns.cast
    local quick = C and C.HealSpell and C:HealSpell()
    if quick then add({ spell = quick, kind = "heal", unit = healUnit }, "heal", 95, nil, hurt) end
    for i, spell in ipairs(def and def.hots or {}) do if knows(spell) then add({ spell = spell, kind = "heal", unit = healUnit }, "heal", 90 - i, nil, hurt) end end
    for i, spell in ipairs(def and def.heals or {}) do if knows(spell) then add({ spell = spell, kind = "heal", unit = healUnit }, "heal", 85 - i, nil, hurt) end end
    -- Your healthstone or potion: rare, but it saves you.
    local emerg = C and C.EmergencyItem and C:EmergencyItem()
    if emerg then add({ item = emerg, kind = "emergency", unit = "player" }, "emergency", 80, true) end
    mark("heals")
    -- (0.35.582) Utility: what a fight needs when it goes wrong. "I need to cast an interrupt ... War
    -- Stomp and Bash, and then if I'm trying to get away, I can use Entangling Roots or Nature's Grasp
    -- ... hibernate ... soothe." The ones you know, in this order.
    -- (0.35.740) Not a form's own ability (Bash, Bear Form's): "when I hit Bash, it just tells me that I'm in the
    -- wrong form." A heal takes you out of a form by itself; nothing takes you into one, so Bash on button 3
    -- did nothing as yourself. In Bear Form it's on button 1's presses (the form's keys).
    local formOnly = BP.FormOnly(def)
    for i, u in ipairs(BP.UTILITY) do
        if knows(u.spell) and not formOnly[u.spell] then add({ spell = u.spell, kind = "utility", unit = u.unit }, "utility", 74 - i, u.rare) end
    end
    -- Bringing a friend back: Rebirth (in a fight too) on your target; out of one, your resurrection.
    if knows("Rebirth") then add({ spell = "Rebirth", kind = "rez", unit = "target" }, "rez", 70, true, deadFriend) end
    -- Cures: one for each kind of thing (0.35.603), the one for what's on you now first.
    -- (0.35.753) In a fight too: "I have poison, and I have no recommendation for Cure Poison or Abolish
    -- Poison" (buttons 3 and 4 at the pull held Teleport: Moonglade and Cultivation instead).
    do
        local okT, onYou = pcall(function() return E._debuffTypes and E._debuffTypes("player") end)
        for i, d in ipairs(BP.Cures(def and def.dispels, knows, okT and onYou or nil)) do
            -- (0.35.737: onYou: a button holding it shows for it out of a fight, X.Due.)
            add({ spell = d.spell, kind = "dispel", unit = "player", onYou = d.due or nil }, "cure", (d.due and 86 or 60) - i, nil, d.due)
        end
    end
    mark("utility and cures")
    if not fight then
        local X = ns.actions
        local _, class = UnitClass("player")
        local res = X and X.ResSpell and X.ResSpell(class, knows)
        if res then add({ spell = res, kind = "rez", unit = "target" }, "rez", deadFriend and 99 or 40, not deadFriend, deadFriend) end
        -- You: food, drink and bandages, your buffs and buff items (the self button's reading).
        local BB = ns.buffButton
        local okJ, js = pcall(function() return BB and BB.JobSteps and BB.JobSteps() end)
        if okJ and type(js) == "table" then
            add(js.recover, js.recover and js.recover.bandage and "bandage" or "food", 88, nil, true)
            add(js.camp, "food", 50, nil, true)
            add(js.buffs, "buff", 75, nil, js.buffs and not js.buffs.faded)
            add(js.items, "buff", 65, nil, js.items and not js.items.faded)
        end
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
            add(okF and f or nil, "group", 78, nil, true)
            add(okG and g or nil, "group", 76, nil, true)
        end
        mark("your group")
    end
    -- (0.35.736) Every other spell you can cast, last: "build out all the spells that I can cast and
    -- populate the 20 ... on button 4 it just has Revive and Rebirth." They fill presses nothing else
    -- wants, in a fixed order, so a press keeps its spell from one moment to the next.
    local have = {}
    for _, c in ipairs(out) do local id = BP.Id(c.step); if id then have[id] = true end end
    local okK, list, units = pcall(BP.OtherSpellsNow, def)
    for i, spell in ipairs(okK and list or {}) do
        if not have["spell:" .. spell] then
            -- (standby: a press to have, never a reason for the button to show by itself)
            -- (0.35.838: an attack or a fight's utility by what it is, so it fills only a fight's button.)
            local role = ns.spellRoles and ns.spellRoles.Of(spell) or nil
            local kind = BP.OtherKind(role, ns.api.Harmful and ns.api.Harmful(spell) or nil)
            add({ spell = spell, kind = "other", unit = okK and units and units[spell] or nil, standby = true }, kind, 20 - i * 0.01, nil, false)
        end
    end
    mark("every other spell")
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

-- What the target and self buttons already cast (read from their secure attributes), so
-- buttons 3 and 4 don't cast it again. -> { [id] = true }
BP.READ = {
    FlowCastButton = { "", "-ctrl", "-heal", "-emerg", "-more" },
    FlowBuffButton = { "", "-careshift", "-carectrl", "-carealt", "-caremore" },
}
-- (0.35.736) Hidden or shown alike: a hidden button's key still casts what it holds. Read only while
-- they showed, buttons 3 and 4 changed with your target: nothing targeted (button 1 hidden) gave them
-- Bash, War Stomp and Entangling Roots, an enemy targeted (button 1 shown) took them away again.
function BP.OnOthers(skip)
    local seen = {}
    for name, suffixes in pairs(BP.READ) do
        local btn = _G[name]
        if btn and not (skip and skip[name]) then
            for _, suf in ipairs(suffixes) do
                local spell = btn:GetAttribute(suf == "" and "spell" or ("*spell" .. suf))
                local item = btn:GetAttribute(suf == "" and "item" or ("*item" .. suf))
                local id = BP.Id({ spell = spell, item = item })
                if id then seen[id] = true end
            end
        end
    end
    return seen
end

-- The plan for buttons 3 and 4 now. -> { [b] = row }
-- The plan now: buttons 3 and 4, and button 2 when you gave it a theme (0.35.587). The target button
-- (and button 2 as it is) keep their own choosing: what they cast is kept off the planned ones.
-- Worked out at most every 0.2 s: the buttons' ticks, the self button's presses and the pull all ask.
-- (0.35.603) What button 1's key casts now, from its own secure attributes: { spell } or { item }, or nil.
function BP.KeyNow()
    local btn = _G.FlowCastButton
    if not (btn and btn.GetAttribute) then return nil end
    local spell, item = btn:GetAttribute("spell"), btn:GetAttribute("item")
    if spell then return { spell = spell } end
    if item then return { item = item } end
    return nil
end
local cache = { at = -1, fight = nil, plan = nil }
-- keyStep (Best first): button 1's key as the fight or your rotation picked it (E.shown, the pull's
-- lock), pinned there; nil: what the key casts now (so every button sees the same plan); false: the
-- plan picks it too.
function BP.Plan(fight, keyStep)
    local J = ns.buttons
    if not J then return {} end
    fight = fight and true or false
    local best = J.BestFirst and J.BestFirst() or false
    local planned1 = best or (J.Themed and J.Themed(1)) or false   -- (0.35.618: button 1 in the plan)
    if planned1 and keyStep == nil then keyStep = BP.KeyNow() end
    local keyId = planned1 and keyStep and BP.Id(keyStep) or nil
    if cache.plan and cache.fight == fight and cache.best == best and cache.keyId == keyId and GetTime() - cache.at < 0.2 then return cache.plan, cache.due end
    local buttons, skip = {}, {}
    if best then
        -- (0.35.603) Best first: every button from the pool, button 1's key first.
        buttons[1] = { b = 1, theme = J.Theme(1), pinned = keyId and { key = keyStep } or nil }
        skip.FlowCastButton = true
        if J.Count() >= 2 then
            buttons[2] = { b = 2, theme = J.Theme(2), pinned = J.Pinned and J.Pinned(2) or nil }
            skip.FlowBuffButton = true
        end
    else
        -- (0.35.618) Button 1 with a theme of its own: its presses from the plan, its key your rotation's.
        if J.Themed and J.Themed(1) then
            buttons[#buttons + 1] = { b = 1, theme = J.Theme(1), pinned = keyId and { key = keyStep } or nil }
            skip.FlowCastButton = true
        end
        if J.Count() >= 2 and J.Themed and J.Themed(2) then
            buttons[#buttons + 1] = { b = 2, theme = J.Theme(2), pinned = J.Pinned and J.Pinned(2) or nil }
            skip.FlowBuffButton = true
        end
    end
    for b = J.FIRST_EXTRA, J.Count() do buttons[#buttons + 1] = { b = b, theme = J.Theme(b), pinned = J.Pinned and J.Pinned(b) or nil } end
    local plan, due = {}, {}
    if #buttons > 0 then
        if best then plan, due = BP.AllocateBestFirst(BP.Candidates(fight), BP.BySize(buttons, onScreenSize), BP.OnOthers(skip))   -- (0.35.611: the biggest first)
        else plan = BP.Allocate(BP.Candidates(fight), buttons, BP.OnOthers(skip)) end
    end
    cache.at, cache.fight, cache.best, cache.keyId, cache.plan, cache.due = GetTime(), fight, best, keyId, plan, due
    return plan, due
end
function BP.Extras(fight) return BP.Plan(fight) end   -- (its first name: buttons 3 and 4)
-- The planned row for button 1 or 2, or nil (not planned: it chooses as it always has).
function BP.Row(b, fight, keyStep)
    local J = ns.buttons
    if b <= 2 and not (J and J.Planned and J.Planned(b)) then return nil end
    return BP.Plan(fight, keyStep)[b]
end
-- (0.35.603) A planned button's row and whether any of its presses is due now (Best first: a button
-- with nothing due goes away out of a fight, as buttons 3 and 4 do).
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
-- (0.35.603) Best first, out of a fight: button 1's key when your rotation has nothing for it: the
-- best of the pool, if it's due now (else nil: the button goes away, as it does). As a step the
-- target button can set (an item gets its type).
function BP.BestKey()
    local J = ns.buttons
    if not (J and J.BestFirst and J.BestFirst()) then return nil end
    local plan, due = BP.Plan(false, false)   -- (false: the plan picks the key: what the key holds now may be the last pick)
    local s = plan and plan[1] and plan[1].key
    if not (s and due and due[BP.Id(s)]) then return nil end
    if s.item and not s.type then
        local copy = {}
        for k, v in pairs(s) do copy[k] = v end
        copy.type = "item"
        s = copy
    end
    return s
end
-- (0.35.603) Best first: button 1's Shift, Ctrl, Alt and Ctrl + Shift as the target button sets them
-- ({ shift, ctrl, alt, more }), around its key. nil: not Best first.
function BP.TargetQueue(fight, keyStep)
    local row = BP.Row(1, fight, keyStep)
    if not row then return nil end
    return { shift = row.shift, ctrl = row.ctrl, alt = row.alt, more = row.more }
end

function BP.Lines()
    local J = ns.buttons
    local best = J and J.BestFirst and J.BestFirst()
    local out = { best and "Flow button plan (Best first: every button, button 1's key first):"
        or "Flow button plan (the buttons that take their presses from it; the others' spells kept off them):" }
    local okP, plan, due = pcall(BP.Plan, InCombatLockdown(), E.shown)
    -- (0.35.618: every button that takes its presses from the plan: buttons 3 and 4, and 1 or 2 with a theme.)
    for b = 1, J and J.Count() or 0 do
        if J.Planned and J.Planned(b) then
            local row = okP and plan[b] or {}
            local parts = {}
            for i, slot in ipairs(BP.SLOTS) do
                local s = row[slot]
                local mark = (s and due and due[BP.Id(s)]) and "*" or ""
                parts[#parts + 1] = string.format("%s %s%s", ({ "key", "Shift", "Ctrl", "Alt", "Ctrl+Shift" })[i], s and tostring(s.spell or s.item) or "-", mark)
            end
            out[#out + 1] = string.format("  button %d (%s): %s", b, J.Theme(b), table.concat(parts, ", "))
        end
    end
    if best then out[#out + 1] = "  (* due now)" end
    -- (0.35.737) Whether Flow can see a poison or curse on you: the button with its cure shows only then.
    local r = E.debuffRead
    if r then
        out[#out + 1] = string.format("  poisons and curses on you: read %d time(s), the game refused %d, its kind hidden %d; last seen: %s",
            r.ok or 0, r.failed or 0, r.hidden or 0, r.lastSeen and (r.lastSeen .. " at " .. tostring(r.lastAt)) or "none this session")
    end
    return out
end
