-------------------------------------------------------------------------------
-- Flow - Rotation/Buttons.lua
-- Flow's buttons and their jobs (0.35.550).
--
-- "Set this up so that we can have any number of easy buttons ... we have a set
-- number of things the user would want to do in the current situation ... and
-- then if there is 1 it gets everything, 2 the user can split and pick which
-- get which."
--
-- A job is one of those things (fight, heal yourself, heal your group, cures,
-- buffs, rest, out in the world): registered as "buttonJob". A button does the
-- jobs ticked on its right-click menu; a job on several buttons splits its
-- spells across them (0.35.843). Button 1 is the Flow key (Cast.lua), button 2
-- BuffButton.lua, 3 and 4 ExtraButton.lua; every one takes its key and presses
-- from the one plan (ButtonPlan.lua). With one button it does every job.
--
-- The buttons' own code still reads the settings it always has (the self
-- button on, its heals and potions, fishing on the self button, buffing your
-- group): this file is the one place that decides them now, and writes them
-- from the job map (J.Mirror) whenever it changes and at load. So everything
-- that reads them keeps working, and the map is per character.
-------------------------------------------------------------------------------

local _, ns = ...
local J = {}
ns.buttons = J

J.MAX = 4   -- the target button, the self button, and two more (0.35.555: ExtraButton.lua)
J.FIRST_EXTRA = 3

-------------------------------------------------------------------------------
-- (0.35.843) One way to set the buttons up, on the buttons themselves
--
-- "Very simple, very easy, very intuitive." Each button has jobs, ticked on its
-- right-click menu; any job on any button, and one job on several buttons
-- splits its spells across them, the surest and most needed first (ButtonPlan.lua:
-- button 1's key, button 2's key, then each one's Shift, Ctrl, Ctrl + Shift,
-- Alt). "Only these jobs" keeps a button's empty presses empty; off, they fill
-- with the next most useful spell of another job (never a fight spell on a
-- button without Fight). Button 1 is the Flow key: its key is always Flow's pick,
-- so Fight stays on it. Themes, presets, Best first and the Flow Buttons grid are
-- gone: the jobs are what a button casts.
-------------------------------------------------------------------------------
-- def: { order, name, tip, kinds = { [plan kind] = true } (ButtonPlan.lua's candidates it takes) }
local JOBS = {
    { "fight",      { order = 10, name = "Fight",
        kinds = { attack = true, utility = true },
        tip = "Everything you use in a fight, attack or defence: your attacks, interrupts, stuns, roots, getting away (by what each spell does, every class's)." } },
    -- (26.52.56: one job; it was "Heal yourself" and "Heal your group". Who a button's heals go on is the
    -- button's own choice, J.Hover; with a Heal button of each sort they share it out, J.KindsOfMap.)
    { "heal",       { order = 20, name = "Heal",
        kinds = { heal = true, emergency = true, rez = true },
        tip = "Your heals, healthstone and healing potion, and bringing a friend back. Each Heal button has its own choice of who its heals go on: "
            .. "a friendly player you target, else you; or whoever your mouse is over." } },
    { "cures",      { order = 40, name = "Cures",
        kinds = { cure = true },
        tip = "A poison, curse or disease off you or a friend." } },
    { "buffs",      { order = 50, name = "Buffs",
        kinds = { buff = true, group = true },
        tip = "Your buffs, your group's, weapon stones and oils." } },
    { "rest",       { order = 60, name = "Rest",
        kinds = { food = true, bandage = true },
        tip = "After a fight: eat, drink, bandage, the campfire." } },
    { "world",      { order = 70, name = "Out in the world",
        kinds = { world = true },
        tip = "What you do out of a fight, all on this button's key: looting and skinning your kills, herbs and ore, fishing and reeling in, "
            .. "quest items and other things to use, clams and crates to open, crafting, better gear to put on, a dead friend to raise. "
            .. "Looting, skinning, gathering and reeling in need a key on the button. With no button for it, button 1 does them." } },
    -- (Flow Look's key: not a spell, so it takes no plan step (kinds names nothing a candidate has). Ticked on
    -- button 3 or 4, that button's key runs Flow Look's macro (Nav/Look.lua owns the macro and the key's
    -- binding; "your target button" is button 1, so the job is never called that). Off unless ticked.
    -- single: it can only ever be on one button (one key, one macro), whatever the one-button tick says.
    -- note(b): more for its tip, from what Flow Look says now (no key yet, the macro couldn't be made).)
    { "target",     { order = 80, name = "Flow Look's key: target the mob your step names",
        kinds = { target = true }, single = true,
        tip = "This button's key does what Flow Look's key does: it targets the mob of the quest you selected in the game or Questie's tracker, else the mob your step names (or a name you gave Flow Look). "
            .. "The key only: a mouse click on the button does nothing (the game doesn't let an add-on's button run a macro). "
            .. "Flow keeps a macro of this character's named \"Flow Look\" for it, and that macro may also cast your tag spell on the mob, as Flow Look does. "
            .. "The button's other jobs stay on Shift, Ctrl, Alt and Ctrl + Shift. Nothing changes until the button has a key. (Not checked in game yet.)",
        note = function(b)
            local L = ns.look
            return L and L.JobNote and L.JobNote(J.LookHost() == b, L.macroError, L.macroOk) or nil
        end } },
}
for _, j in ipairs(JOBS) do ns:Register("buttonJob", j[1], j[2]) end

-- (0.35.843) One job may be on several buttons: its spells are dealt press by press across them. A player
-- who'd rather have a job other than Fight on one button only ("why would you want
-- buffs on both?") ticks "A job is on one button only" (J.OneButton, off unless ticked): then ticking one
-- of these on a button moves it there. Fight can always be on several, and so can Heal on whoever the mouse
-- is over (what "Heal your group" was): one button heals you, any number the people you point at.
J.ONE_BUTTON = { heal = true, cures = true, buffs = true, rest = true, world = true }
function J.OneButton() return ns.db ~= nil and ns.db.buttonsOneJob == true end
-- Pure when one is given (the tick; nil: read): is this job kept to one button? A job that can only be on
-- one (def.single: Flow Look's key) always is.
function J.OneOnly(job, one)
    job = J.Job(job)
    local def = ns:Get("buttonJob", job)
    if def and def.single then return true end
    if one == nil then one = J.OneButton() end
    return (one and J.ONE_BUTTON[job]) and true or false
end
-- The jobs only buttons 3 and 4 can do (the extra buttons: button 1 is Flow's cast button and button 2 the
-- buff button, other frames). Off for them even with one button, where every job is "on".
J.EXTRA_ONLY = { target = true }
-- Pure: can button b take this job at all?
function J.CanTake(b, job)
    return not (J.EXTRA_ONLY[J.Job(job)] and (tonumber(b) or 0) < J.FIRST_EXTRA)
end

-- The jobs, in order: { { key, def } }.
function J.Jobs()
    local out = {}
    for key, def in ns:Each("buttonJob") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b) return (a.def.order or 0) < (b.def.order or 0) end)
    return out
end
-- The jobs' names before 0.35.843 (healOthers: before 26.52.56), for code, saved data and /flow jobs that still
-- say them. "Heal your group" was Heal on whoever the mouse is over: J.WithJobOn gives it that way.
J.ALIAS = { cure = "cures", recover = "rest", group = "buffs", fishing = "world", gather = "world", healOthers = "heal", healothers = "heal" }
function J.Job(key) return J.ALIAS[key] or key end
local function mouseJob(key) return key == "healOthers" or key == "healothers" end

-------------------------------------------------------------------------------
-- The map: { v = 3, count, btn = { [b] = { jobs = { [job] = true }, only = true } }, hover, layout, byCount }
-- hover: { [b] = true } the buttons whose heals go on whoever your mouse is over. (v = 2, until 26.52.56, had
-- two heal jobs, and hover only where you had changed it: J.Upgrade.)
-------------------------------------------------------------------------------
J.V = 3   -- (the map's own version)
local function copyBtns(btns)
    local out = {}
    for b = 1, J.MAX do
        local s = type(btns) == "table" and btns[b] or nil
        local jobs = {}
        for k, on in pairs(s and s.jobs or {}) do if on then jobs[k] = true end end
        out[b] = { jobs = jobs, only = (s and s.only) and true or nil }
    end
    return out
end
local function copyList(t)
    if type(t) ~= "table" then return nil end
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end
local function copyMap(map)
    local out = {}
    for k, v in pairs(map or {}) do out[k] = v end
    out.v = J.V
    out.btn = copyBtns(map and map.btn)
    out.hover = copyList(map and map.hover)
    out.count = map and map.count or 1
    return out
end
J._copyMap = copyMap   -- (tests)

-- Flow's own set-up, good for most players of every class: { [b] = { jobs } } for n buttons. role:
-- "heal" for a healer (ns:LevelingRole()), anything else the same (damage, a tank). Button 1, the Flow
-- key, always fights and does your route (it's Flow's pick). "Back to the default" puts it back.
-- mouse = true: that button's heals go on whoever your mouse is over.
J.DEFAULTS = {
    dps = {
        [1] = { { "fight", "heal", "cures", "buffs", "rest", "world" } },
        [2] = { { "fight", "world" }, { "heal", "cures", "rest", "buffs" } },
        [3] = { { "fight", "world" }, { "heal", "cures", "rest" }, { "buffs", "heal", mouse = true } },
        [4] = { { "fight", "world" }, { "fight" }, { "heal", "cures", "rest" }, { "buffs", "heal", mouse = true } },
    },
    heal = {
        [1] = { { "fight", "heal", "cures", "buffs", "rest", "world" } },
        [2] = { { "fight", "world" }, { "heal", "cures", "rest", "buffs" } },
        [3] = { { "fight", "world" }, { "heal" }, { "buffs", "cures", "rest" } },
        [4] = { { "fight", "world" }, { "heal", mouse = true }, { "heal" }, { "buffs", "cures", "rest" } },
    },
}
function J.Role()
    local ok, r = pcall(ns.LevelingRole, ns)
    return (ok and r == "heal") and "heal" or "dps"
end
-- Pure: the buttons' jobs Flow starts n buttons with, and the ones whose heals go on whoever the mouse is
-- over. -> { [b] = { jobs = { [job] = true } } }, { [b] = true }
function J.Default(n, role)
    n = math.max(1, math.min(J.MAX, math.floor(tonumber(n) or 1)))
    local set = (J.DEFAULTS[role] or J.DEFAULTS.dps)[n]
    local out, hover = {}, {}
    for b = 1, J.MAX do
        out[b] = { jobs = {} }
        for _, job in ipairs(set[b] or {}) do out[b].jobs[job] = true end
        if set[b] and set[b].mouse then hover[b] = true end
    end
    return out, hover
end
-- Pure: Flow's own set-up for n buttons, as a map. layout: where they go (nil: Flow's own).
function J.DefaultMap(n, role, layout)
    local btn, hover = J.Default(n, role)
    return { v = J.V, count = n, btn = btn, hover = hover, layout = layout }
end

-- Pure: one set-up (its buttons and hover) from before 26.52.56: "Heal yourself" and "Heal your group" as the
-- one Heal job, its heals going where they went. What you chose for a button stays; else a button that healed
-- only your group healed whoever the mouse was over, and one that healed you too (or a single button, which
-- does every job) healed a friendly target, else you. -> btn, hover
local function oneHeal(btns, hover, count)
    local btn, to = copyBtns(btns), {}
    for b = 1, J.MAX do
        local jobs = btn[b].jobs
        local mouse   -- (nil: never chosen)
        if type(hover) == "table" then mouse = hover[b] end
        if mouse == nil then mouse = (count or 1) > 1 and jobs.healOthers and not jobs.heal end
        if mouse then to[b] = true end
        if jobs.healOthers then jobs.heal, jobs.healOthers = true, nil end
    end
    return btn, to
end

-- Pure: a map from one saved before 0.35.843 ({ count, jobs = { [old job] = button } }): each job on its
-- button, under its new name (two old jobs that are one now: on both buttons). Button 1 fights.
-- One saved before 26.52.56 (v = 2: its buttons as now, but two heal jobs) goes through oneHeal, and so does
-- the set-up kept for each other count.
function J.Upgrade(m)
    if type(m) ~= "table" then return nil end
    if m.v == J.V and type(m.btn) == "table" then return m end
    if type(m.btn) == "table" then
        local new = {}
        for k, v in pairs(m) do new[k] = v end
        new.v = J.V
        new.btn, new.hover = oneHeal(m.btn, m.hover, m.count)
        if type(m.byCount) == "table" then
            new.byCount = {}
            for c, s in pairs(m.byCount) do
                -- (One kept before 0.35.843, in a map brought over without it: its old jobs first.)
                if type(s) == "table" and type(s.btn) ~= "table" and type(s.jobs) == "table" then s = J.Upgrade({ count = c, jobs = s.jobs }) end
                if type(s) == "table" and type(s.btn) == "table" then
                    local btn, hover = oneHeal(s.btn, s.hover, c)
                    new.byCount[c] = { btn = btn, hover = hover }
                end
            end
        end
        return new
    end
    local out = { v = 2, count = m.count or 1, layout = m.layout, hover = copyList(m.hover), shared = m.shared }
    out.btn = copyBtns(nil)
    for old, b in pairs(type(m.jobs) == "table" and m.jobs or {}) do
        b = tonumber(b)
        if b and b >= 1 and b <= J.MAX then out.btn[b].jobs[mouseJob(old) and "healOthers" or J.Job(old)] = true end
    end
    out.btn[1].jobs.fight = true
    -- (0.35.845) And the set-up kept for each other count (0.35.740: { jobs, theme } then): brought over
    -- too, so going to three buttons gives back your three, not Flow's.
    if type(m.byCount) == "table" then
        out.byCount = m.byCount   -- (each of its set-ups is brought over in the step below)
    end
    return J.Upgrade(out)
end

-- Pure: the map from the settings the buttons had before any map (a character new to Flow's buttons).
-- bb: ns.db.buffButton (the self button on: two buttons); role: J.Role()'s.
function J.FromFlags(bb, _, _, role)
    local n = (type(bb) == "table" and bb.enabled == true) and 2 or 1
    return J.DefaultMap(n, role)
end

-- Pure (map given): does button b do this job? (One button does them all.)
function J.HasOf(map, b, job)
    if not (map and b) then return false end
    local n = map.count or 1
    if b < 1 or b > n then return false end
    if not J.CanTake(b, job) then return false end
    if n == 1 then return true end
    local s = map.btn and map.btn[b]
    return (s and s.jobs and s.jobs[J.Job(job)]) and true or false
end
-- Pure: the buttons that do this job, in order.
function J.ButtonsOfMap(map, job)
    local out = {}
    for b = 1, (map and map.count) or 1 do if J.HasOf(map, b, job) then out[#out + 1] = b end end
    return out
end
-- Pure: button b's jobs, in Flow's order: { key }.
function J.JobsOfMap(map, b)
    local out = {}
    for _, j in ipairs(J.Jobs()) do if J.HasOf(map, b, j.key) then out[#out + 1] = j.key end end
    return out
end
-- Pure: do button b's heals go on whoever your mouse is over? (Else a friendly target, else you.)
function J.HoverOf(map, b) return type(map and map.hover) == "table" and map.hover[b] == true end
-- Pure: the kinds of plan step button b takes: its jobs' (BP.KindsOf). With a Heal button of each sort, one on
-- you and one on whoever the mouse is over, each keeps to its own, as "Heal yourself" and "Heal your group"
-- did: your healthstone and potion on the first, bringing a friend back on the second. With one sort, a Heal
-- button takes all of it. -> { [kind] = true }
function J.KindsOfMap(map, b)
    local kinds = ns.buttonPlan.KindsOf(J.JobsOfMap(map, b))
    if (map.count or 1) < 2 or not J.HasOf(map, b, "heal") then return kinds end
    local you, mouse = false, false
    for _, o in ipairs(J.ButtonsOfMap(map, "heal")) do
        if J.HoverOf(map, o) then mouse = true else you = true end
    end
    if you and mouse then kinds[J.HoverOf(map, b) and "emergency" or "rez"] = nil end
    return kinds
end
-- (0.35.1048, pull request 79) Pure: is Flow Look's key a button's only job? jobs: J.JobsOfMap's list.
-- "My 4th button that only has target as a job shows extra options though and they are in the way."
-- Such a button takes nothing of the plan's on its Shift, Ctrl, Alt and Ctrl + Shift, as if "Only these
-- jobs" were ticked (ButtonPlan.lua BP.Buttons): no fillers, so no small icons, but a spell you gave
-- one of its presses in Flow Buttons stays, and shows.
function J.LookAlone(jobs)
    return type(jobs) == "table" and #jobs == 1 and jobs[1] == "target" or false
end
function J.LookAloneOf(map, b) return J.LookAlone(J.JobsOfMap(map, b)) end
-- Pure: "Only these jobs" on button b?
function J.OnlyOf(map, b)
    local s = map and map.btn and map.btn[b]
    return (s and s.only) and true or false
end

-- The jobs taken off the other buttons when button b has one kept to one button (changes map). Heal on whoever
-- the mouse is over may be on several, so only Heal on you is taken, and only for Heal on you.
local function onlyHere(map, b, job, one)
    if (map.count or 1) < 2 or not J.OneOnly(job, one) then return end
    if job == "heal" and J.HoverOf(map, b) then return end
    for o = 1, J.MAX do
        if o ~= b and map.btn[o] and not (job == "heal" and J.HoverOf(map, o)) then map.btn[o].jobs[job] = nil end
    end
end
-- Pure when one is given: a map with job on or off on button b. Fight stays on button 1: it's the Flow key.
-- one: the tick "A job is on one button only" (nil: read). A button given Heal heals a friendly target, else
-- you, until you choose otherwise (its old name "healOthers": whoever the mouse is over).
function J.WithJobOn(map, b, job, on, one)
    local out = copyMap(map)
    local mouse = mouseJob(job)
    job = J.Job(job)
    if not (out.btn[b] and ns:Get("buttonJob", job)) then return out end
    if on and not J.CanTake(b, job) then return out end
    if b == 1 and job == "fight" then on = true end
    if job == "heal" and (on and true or false) ~= (out.btn[b].jobs.heal or false) then
        out.hover = out.hover or {}
        out.hover[b] = (on and mouse) and true or nil
    end
    out.btn[b].jobs[job] = on and true or nil
    -- A job kept to one button, ticked here, moves here: off every other button.
    if on then onlyHere(out, b, job, one) end
    return out
end
-- Pure when one is given: a map where button b's heals go on whoever the mouse is over (on), or on a friendly
-- target, else you. (With "A job is on one button only": the one that heals you is the last one you chose.)
function J.WithHover(map, b, on, one)
    local out = copyMap(map)
    out.hover = out.hover or {}
    out.hover[b] = on and true or nil
    if not on and J.HasOf(out, b, "heal") then onlyHere(out, b, "heal", one) end
    return out
end

-- Pure when one is given: a map where each job kept to one button is on one button only: the last
-- button that had it (button 1, the Flow key, is the catch-all, so a later
-- button's tick is the one you meant). The jobs in Flow's own order, so what it says comes in the same
-- order every time. -> map, { { job, from = { b... }, to = b } } (nil when nothing moved)
function J.Tidy(map, one)
    if not (map and type(map.btn) == "table") or (map.count or 1) < 2 then return map, nil end
    local out, moved = nil, nil
    for _, j in ipairs(J.Jobs()) do
        local job = j.key
        if J.OneOnly(job, one) then
            local on = {}
            for b = 1, map.count do
                -- (Heal on whoever the mouse is over may be on several.)
                if J.HasOf(map, b, job) and not (job == "heal" and J.HoverOf(map, b)) then on[#on + 1] = b end
            end
            if #on > 1 then
                out = out or copyMap(map)
                local keep = on[#on]
                for i = 1, #on - 1 do out.btn[on[i]].jobs[job] = nil end
                moved = moved or {}
                moved[#moved + 1] = { job = job, from = { unpack(on, 1, #on - 1) }, to = keep }
            end
        end
    end
    return out or map, moved
end
-- Pure: what Flow says of one job a tidy moved: where it was, and the button it's on now (the one it keeps).
function J.MovedWords(mv)
    local def = ns:Get("buttonJob", mv.job)
    local all = {}
    for _, b in ipairs(mv.from or {}) do all[#all + 1] = tostring(b) end
    all[#all + 1] = tostring(mv.to)
    return string.format("%s was on buttons %s: it's on button %d only now (Flow Buttons, a button's tab, moves it).",
        def and def.name or tostring(mv.job), table.concat(all, " and "), mv.to)
end
function J.WithOnly(map, b, on)
    local out = copyMap(map)
    if out.btn[b] then out.btn[b].only = on and true or nil end
    return out
end
-- Pure: buttons a and b swap what they do (jobs, "Only these jobs", hover); their keys and places stay,
-- so a's key now does what b's did. ("I wrecked my cat set-up trying to swap buttons 2 and 3.") Button 1
-- keeps Fight.
function J.WithSwap(map, a, b)
    local out = copyMap(map)
    if a == b or not (out.btn[a] and out.btn[b]) then return out end
    out.btn[a], out.btn[b] = out.btn[b], out.btn[a]
    out.hover = out.hover or {}
    out.hover[a], out.hover[b] = out.hover[b], out.hover[a]
    out.btn[1].jobs.fight = true
    -- (A job only buttons 3 and 4 can take, swapped onto 1 or 2: it doesn't come along.)
    for _, o in ipairs({ a, b }) do
        if o < J.FIRST_EXTRA then
            for job in pairs(J.EXTRA_ONLY) do out.btn[o].jobs[job] = nil end
        end
    end
    return out
end
-- Pure: Flow's own set-up for the buttons you have (keys, places, sizes and how many stay).
function J.WithDefault(map, role)
    local out = copyMap(map)
    out.btn, out.hover = J.Default(out.count, role)
    return out
end
-- Pure when one is given: button b as Flow sets it up: its jobs and who its heals go on, "Only these jobs"
-- off. Its keys, its place and the spells you chose for its presses stay; so does every other button (with "A
-- job is on one button only", a job that comes back to this one leaves the one that had it).
function J.WithReset(map, b, role, one)
    local out = copyMap(map)
    if not out.btn[b] then return out end
    local btn, hover = J.Default(out.count, role)
    out.btn[b] = btn[b]
    out.hover = out.hover or {}
    out.hover[b] = hover[b]
    for job in pairs(btn[b].jobs) do onlyHere(out, b, job, one) end
    return out
end
-- Pure: is button b as Flow sets it up (its jobs, who its heals go on, "Only these jobs" off)?
function J.AsFlow(map, b, role)
    local def = J.DefaultMap(map.count, role)
    if J.OnlyOf(map, b) or J.HoverOf(map, b) ~= J.HoverOf(def, b) then return false end
    for _, j in ipairs(J.Jobs()) do
        if J.HasOf(map, b, j.key) ~= J.HasOf(def, b, j.key) then return false end
    end
    return true
end
-- Pure: does Flow's own set-up for this many buttons give button b this job?
function J.Suggested(count, role, b, job) return J.HasOf(J.DefaultMap(count, role), b, job) end
-- Pure: a map with n buttons: the set-up you had with n before, else Flow's own for n. The one being
-- left is kept for its count ("if I go to 2-button configuration, it should keep that as a separate
-- setting", 0.35.740).
function J.WithCountKept(map, n, role)
    n = math.max(1, math.min(J.MAX, math.floor(tonumber(n) or 1)))
    local was = (map and map.count) or 1
    local out = copyMap(map)
    out.count = n
    out.byCount = {}
    for c, s in pairs(map and type(map.byCount) == "table" and map.byCount or {}) do out.byCount[c] = s end
    if n ~= was then
        out.byCount[was] = { btn = copyBtns(map and map.btn), hover = copyList(map and map.hover) }
        local kept = out.byCount[n]
        -- (0.35.845: one kept before 0.35.843, in a map 0.35.843 brought over without it.)
        if type(kept) == "table" and type(kept.btn) ~= "table" and type(kept.jobs) == "table" then
            kept = J.Upgrade({ count = n, jobs = kept.jobs })
        end
        if type(kept) == "table" and type(kept.btn) == "table" then
            out.btn = copyBtns(kept.btn)
            out.hover = copyList(kept.hover)
        else
            out.btn, out.hover = J.Default(n, role)
        end
    end
    return out
end
J.WithCount = J.WithCountKept

-- Pure: the settings the buttons' own code reads, from the map. -> { enabled, care, fishOnSelf, groupBuffs }
function J.FlagsOf(map)
    local two = (map.count or 1) >= 2
    return {
        enabled = two,
        care = two and J.HasOf(map, 2, "heal") and not J.HoverOf(map, 2),
        fishOnSelf = two and J.HasOf(map, 2, "world"),
        groupBuffs = J.ButtonsOfMap(map, "buffs")[1] ~= nil,
    }
end

-------------------------------------------------------------------------------
-- Saved: per character, or one for the whole account
-------------------------------------------------------------------------------
-- (ns.db.buttons is this character's; ns.db.buttonsShare = true uses ns.db.buttonsAll,
-- the same for every character.)
ns:PerCharacter("buttons")
function J.Shared() return ns.db ~= nil and ns.db.buttonsShare == true end
function J.Map()
    if not ns.db then return J.FromFlags() end
    local key = J.Shared() and "buttonsAll" or "buttons"
    local m = ns.db[key]
    if type(m) == "table" and m.v ~= J.V and (type(m.btn) == "table" or type(m.jobs) == "table") then
        m = J.Upgrade(m)
        ns.db[key] = m
    elseif not (type(m) == "table" and m.v == J.V and type(m.btn) == "table") then
        m = J.FromFlags(ns.db.buffButton, ns.db.actions, ns.db.rotation, J.Role())
        ns.db[key] = m
    end
    -- (Read four times a second by the buttons: nothing is tidied or said here. J.Save does that.)
    return m
end
-- The button whose key is Flow Look's: the one with the job "Flow Look's key" that has a key (until it has
-- one the job does nothing, and Flow Look's small button stays). Pure when the map and keyOf(b, n) are given.
function J.LookHostOf(map, keyOf)
    local b = J.ButtonsOfMap(map, "target")[1]
    if not (b and keyOf) then return nil end
    for n = 1, 2 do
        local k = keyOf(b, n)
        if type(k) == "string" and k ~= "" then return b end
    end
    return nil
end
function J.LookHost()
    if not ns.db then return nil end
    return J.LookHostOf(J.Map(), J.KeyOf)
end
function J.Count() return J.Map().count or 1 end
function J.Has(b, job) return J.HasOf(J.Map(), b, job) end
function J.ButtonsOf(job) return J.ButtonsOfMap(J.Map(), job) end
function J.JobsOf(b) return J.JobsOfMap(J.Map(), b) end
function J.KindsOf(b) return J.KindsOfMap(J.Map(), b) end
function J.Only(b) return J.OnlyOf(J.Map(), b) end
-- The first button that does this job (0: none). Old job names work too.
function J.Where(job) return J.ButtonsOf(job)[1] or 0 end
function J.Mine(job, b) return J.Has(b, job) end
-- Every button takes its key and presses from the one plan (ButtonPlan.lua); button 1's key stays Flow's pick.
function J.Planned() return true end

-- Writes the settings the buttons read, from the map (at load, and after each change).
local mirroring
function J.Mirror()
    if not ns.db then return end
    local f = J.FlagsOf(J.Map())
    mirroring = true
    ns.db.buffButton = ns.db.buffButton or {}
    ns.db.actions = ns.db.actions or {}
    ns.db.rotation = ns.db.rotation or {}
    local bb = ns.db.buffButton
    local was = bb.enabled == true
    bb.enabled = f.enabled
    if f.enabled then bb.care = f.care end
    ns.db.actions.fishOnSelf = f.fishOnSelf
    ns.db.rotation.groupBuffs = f.groupBuffs
    -- (The self button turned on or off: its key is set or let go, out of a fight.)
    -- (26.51.47: asked for in a fight, it waits for the fight to end: AfterCombat.lua)
    if was ~= f.enabled and ns.buffButton and ns.buffButton.Set then
        local on = f.enabled
        ns.AfterCombat("buttons:self", function()
            local was2 = mirroring
            mirroring = true   -- (as here: the self button's own news isn't a change of the map)
            pcall(ns.buffButton.Set, on)
            mirroring = was2
        end)
    end
    mirroring = nil
    -- (Buttons 3 and 4 shown, hidden, placed and keyed for the map: ExtraButton.lua.)
    if ns.extraButtons and ns.extraButtons.Refresh then ns.AfterCombat("buttons:extra", ns.extraButtons.Refresh) end
    if ns.buttonPreview and ns.buttonPreview.Relabel then pcall(ns.buttonPreview.Relabel) end
end
-- Saves a set-up. A job kept to one button (the tick "A job is on one button only", or a job that can only
-- be on one) that the set-up has on several is moved to one first, and Flow says so; with the tick off and
-- no such job, the set-up is saved as it is.
function J.Save(map)
    if not ns.db then return end
    local okT, tidy, moved = pcall(J.Tidy, map)
    if okT and moved then
        map = tidy
        for _, mv in ipairs(moved) do ns:Print(J.MovedWords(mv)) end
    end
    ns.db[J.Shared() and "buttonsAll" or "buttons"] = map
    J.Mirror()
end
-- The tick "A job is on one button only": on, the set-up you have is tidied now (and each later one as it's
-- saved); off, nothing is changed. In a fight it is saved and the buttons take it after (J.Mirror).
function J.SetOneButton(on)
    if not ns.db then return false end
    ns.db.buttonsOneJob = on and true or nil
    if on then J.Save(J.Map()) end
    return true
end
function J.SetCount(n) J.Save(J.WithCountKept(J.Map(), n, J.Role())) end
function J.SetJobOn(b, job, on) J.Save(J.WithJobOn(J.Map(), b, job, on)) end
function J.SetOnly(b, on) J.Save(J.WithOnly(J.Map(), b, on)) end
function J.Swap(a, b) J.Save(J.WithSwap(J.Map(), a, b)) end
function J.BackToDefault() J.Save(J.WithDefault(J.Map(), J.Role())) end
function J.ResetButton(b) J.Save(J.WithReset(J.Map(), b, J.Role())) end
-- The same buttons on every character (on: this character's map becomes everyone's).
function J.SetShared(on)
    if not ns.db then return end
    local mine = copyMap(J.Map())
    ns.db.buttonsShare = on and true or nil
    if on then ns.db.buttonsAll = mine end
    J.Mirror()
end

-- The old switches still work: a change made with one of them is a change of the map.
-- (Called by BuffButton.lua, CareKeys.lua, Actions.lua and Settings.lua.)
function J.Noted(what, on)
    if mirroring or not ns.db then return end
    local m = J.Map()
    -- (0.35.564: on never lowers how many: with three, turning the self button on keeps three.)
    if what == "self" then
        local want = on and math.max(2, m.count or 1) or 1
        if want == (m.count or 1) then return end
        m = J.WithCountKept(m, want, J.Role())
    elseif what == "care" then
        m = J.WithJobOn(m, 2, "heal", on)
        if not on then m = J.WithJobOn(m, 1, "heal", true) end
    elseif what == "fishOnSelf" then
        m = J.WithJobOn(m, 2, "world", on)
        if not on then m = J.WithJobOn(m, 1, "world", true) end
    elseif what == "groupBuffs" then
        if not J.OneButton() then
            m = J.WithJobOn(m, 1, "buffs", on)
        -- (A job on one button only. On: Buffs stays where it is, else button 1. Off: off every button.)
        elseif on then
            if not J.ButtonsOfMap(m, "buffs")[1] then m = J.WithJobOn(m, 1, "buffs", true) end
        else
            for b = 1, J.MAX do m = J.WithJobOn(m, b, "buffs", false) end
        end
    else return end
    -- (An old switch never takes a job off buttons 3 and 4 unless "A job is on one button only" is ticked:
    -- J.WithJobOn moves a job only then.)
    ns.db[J.Shared() and "buttonsAll" or "buttons"] = m
    J.Mirror()   -- (the other settings that follow from it)
end

ns:OnLoad(function()
    pcall(J.Map)      -- (a character with no map yet: from the settings it had; an old one: upgraded)
    pcall(J.Mirror)
end)

-- Two ways to have the jobs, both kept: one job on several buttons, its spells dealt across them (Flow's
-- own, 0.35.843), or a job other than Fight on one button only (pull request 63).
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons",
        label = "A job is on one button only (ticking it on another moves it)",
        tip = "Not ticked (as it comes): a job can be on several buttons, and its spells are dealt across them, press by press. "
            .. "Ticked: Heal, Cures, Buffs, Rest and Out in the world are each on one button; ticking one on another button moves it there, "
            .. "and a set-up that has one on several is moved to the last of them (Flow says which). Fight can always be on several, and so can Heal on whoever your mouse is over. In a fight it's saved at once; the buttons take it after.",
        get = function() return J.OneButton() end,
        set = function(on) J.SetOneButton(on) end }
end

-------------------------------------------------------------------------------
-- Each button's keys (0.35.554): n = 1 (its key) or 2 (its second key)
-------------------------------------------------------------------------------
-- Buttons 3 and 4 keep theirs (and their place) for the whole account, as the first two do.
function J.Extra(b)
    ns.db.extraButtons = ns.db.extraButtons or {}
    ns.db.extraButtons[b] = ns.db.extraButtons[b] or {}
    return ns.db.extraButtons[b]
end
function J.KeyOf(b, n)
    if b >= J.FIRST_EXTRA then return ns.db and J.Extra(b)[n == 2 and "key2" or "key"] or nil end
    if b == 1 then return ns.db and ns.db.cast and ns.db.cast[n == 2 and "key2" or "key"] or nil end
    if b == 2 then
        local BB = ns.buffButton
        return BB and BB.Key and BB.Key(n == 2 and 2 or nil) or nil
    end
    return nil
end
-- -> true when set, or (in a fight: a key binding can't change in one) kept to set as the fight ends.
function J.SetKey(b, n, key)
    if ns.afterCombat.Held("buttons:key:" .. tostring(b) .. ":" .. tostring(n), function() J.SetKey(b, n, key) end) then return true end
    if b == 1 and ns.cast and ns.cast.SetKey then ns.cast:SetKey(key, n == 2 and 2 or 1) return true end
    if b == 2 and ns.buffButton and ns.buffButton.SetKey then return ns.buffButton.SetKey(key, n == 2 and 2 or 1) ~= false end
    if b >= J.FIRST_EXTRA then
        J.Extra(b)[n == 2 and "key2" or "key"] = key
        if ns.extraButtons and ns.extraButtons.ApplyKeys then pcall(ns.extraButtons.ApplyKeys) end
        return true
    end
    return false
end
-- Pure when keys is given ({ [b] = { key1, key2 } }): which button and which of its keys has this key.
function J.KeyOwner(key, keys)
    if not key then return nil end
    for b = 1, J.MAX do
        for n = 1, 2 do
            local k
            if keys then k = keys[b] and keys[b][n] else k = J.KeyOf(b, n) end
            if k == key then return b, n end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- What each button does, in words
-------------------------------------------------------------------------------
-- (0.35.580: every button is the same, named by its number; its jobs say what it casts.)
J.NAMES = {}
function J.ButtonName(b)
    if b == 0 then return "off" end
    return J.NAMES[b] or ("button " .. tostring(b))
end
-- Button b's key, short ("Q", "MB5"), or nil.
function J.KeyWord(b)
    local k = J.KeyOf(b, 1)
    if not k then return nil end
    local C = ns.cast
    return (C and C.ShortKey and C.ShortKey(k)) or k
end
-- "Button 3 (R)"
function J.Title(b)
    local k = J.KeyWord(b)
    return string.format("Button %d%s", b, k and (" (" .. k .. ")") or "")
end
-- Pure (map given): button b's jobs in words. -> "Fight, Out in the world" or "nothing yet"
function J.JobWordsOf(map, b)
    local names = {}
    for _, key in ipairs(J.JobsOfMap(map, b)) do
        local d = ns:Get("buttonJob", key)
        names[#names + 1] = (d and d.name or key) .. ((key == "heal" and J.HoverOf(map, b)) and " (mouse)" or "")
    end
    return #names > 0 and table.concat(names, ", ") or "nothing yet"
end
function J.JobWords(b) return J.JobWordsOf(J.Map(), b) end
function J.Lines()
    local m = J.Map()
    local out = { string.format("Flow buttons: %d (%s)", m.count or 1, J.Shared() and "the same on every character" or "this character's") }
    if (m.count or 1) >= J.FIRST_EXTRA then out[#out + 1] = "  where buttons 3 and 4 go: " .. J.Layout() end
    for b = 1, m.count or 1 do
        local extra = {}
        if J.OnlyOf(m, b) then extra[#extra + 1] = "only these jobs" end
        if J.HoverOf(m, b) then extra[#extra + 1] = "heals on whoever your mouse is over" end
        out[#out + 1] = string.format("  %s: %s%s", J.Title(b):lower(), J.JobWordsOf(m, b), #extra > 0 and ("; " .. table.concat(extra, "; ")) or "")
    end
    local off = {}
    for _, j in ipairs(J.Jobs()) do
        if not J.EXTRA_ONLY[j.key] and not J.ButtonsOfMap(m, j.key)[1] then off[#off + 1] = j.def.name end   -- (an opt-in job off isn't "nobody")
    end
    if #off > 0 then out[#out + 1] = "  nobody: " .. table.concat(off, ", ") end
    return out
end

ns.commands.jobs = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    local n = tonumber(arg)
    -- (26.51.47: in a fight the set-up is saved now; the buttons take it as the fight ends.)
    local function busy()
        if ns.afterCombat.Locked() then ns:Print(ns.afterCombat.NOTE) end
        return false
    end
    -- (0.35.843: with nothing after it, every button shows, ready to set up: right-click one. 0.35.858: edit mode.)
    if arg == "" or arg == "setup" or arg == "edit" then
        -- (0.35.858: edit mode, Flow Buttons open: in or out.)
        local BE = ns.buttonEdit
        if BE then if BE.active then BE.Leave() else BE.Enter() end end
    elseif arg == "keys" then
        if ns.buttonsView then ns.buttonsView:Open() end
    elseif arg == "print" then
        local _ = arg   -- (only the lines below)
    elseif n then
        if busy() then return end
        J.SetCount(n)
    elseif arg == "shared on" or arg == "shared off" then
        J.SetShared(arg == "shared on")
    elseif arg == "default" then
        if busy() then return end
        J.BackToDefault()
    elseif arg:match("^swap%s+%d+%s+%d+$") then
        if busy() then return end
        local a, b = arg:match("^swap%s+(%d+)%s+(%d+)$")
        J.Swap(tonumber(a), tonumber(b))
    else
        local job, b, onoff = arg:match("^(%S+)%s+(%d+)%s*(%a*)$")
        local key
        for _, j in ipairs(J.Jobs()) do if job and (j.key:lower() == job or J.Job(job) == j.key) then key = j.key end end
        if not (key and b) then
            ns:Print("/flow jobs (edit mode) | keys | <count> | <job> <button> [on|off] | swap <a> <b> | default | shared on|off | print")
            return
        end
        if busy() then return end
        b = tonumber(b)
        J.SetJobOn(b, J.ALIAS[job] and job or key, onoff ~= "off")   -- (its old name says which sort of Heal)
    end
    for i, l in ipairs(J.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-------------------------------------------------------------------------------
-- Where buttons 3 and 4 sit, and casting on whoever your mouse is over (0.35.555)
-------------------------------------------------------------------------------
-- "can you give me a selector for each?": every arrangement, to pick from.
J.LAYOUTS = {
    { key = "row",    short = "Row",    name = "Row under the target button", tip = "The self button and the others side by side under the target button." },
    { key = "column", short = "Column", name = "Column",                      tip = "Each under the one before, as the self button sits under the target button." },
    { key = "beside", short = "Beside", name = "Beside the target button",    tip = "Buttons 3 and 4 beside the target button, on the side away from its small icons." },
    { key = "pairs",  short = "Pairs",  name = "Two pairs",                   tip = "Buttons 1 and 2 one over the other, and 3 and 4 the same: in edit mode drag button 3 to put its pair anywhere, the other side of the screen, say." },
    { key = "free",   short = "Free",   name = "Free",                        tip = "Each where you put it: in edit mode (right-click a button, Flow Edit Mode), drag it." },
}
-- (0.35.583) The small icons beside every button (Shift, Ctrl, Alt, Ctrl + Shift): shown unless you
-- turn them off ("let's make it a toggle inside of the menu"); the button's tooltip still says each.
function ns.ShowDeck() return not (ns.db and ns.db.buttonsDeck == false) end
-- (0.35.838) "SHIFT +" over a button's key while you hold Shift goes with them: "when the labels between
-- the buttons are hidden, also hide the indicator showing which modifier is pressed now".
function ns.HeldTagShown() return ns.ShowDeck() end
function J.SetShowDeck(on)
    ns.db.buttonsDeck = on and true or false
    if ns.extraButtons and ns.extraButtons.Refresh then ns.AfterCombat("buttons:extra", ns.extraButtons.Refresh) end
end
function J.Layout()
    local l = J.Map().layout
    for _, x in ipairs(J.LAYOUTS) do if x.key == l then return l end end
    return "row"
end
function J.SetLayout(key)
    local m = copyMap(J.Map())
    m.layout = key
    J.Save(m)
    -- (0.35.564: the self button docks or not with the layout: Free frees it too.)
    -- (26.51.47: secure buttons move only out of a fight: asked for in one, they move as it ends.)
    ns.AfterCombat("buttons:place", function()
        local BB = ns.buffButton
        if BB and BB.SetDock and BB.Docked and BB.Docked() ~= J.DockFor(J.Layout()) then pcall(BB.SetDock, J.DockFor(J.Layout())) end
        if ns.extraButtons and ns.extraButtons.PlaceAll then pcall(ns.extraButtons.PlaceAll) end
    end)
end
-- Do button b's heals go on whoever your mouse is over? (The way to heal a party member in a fight, when a
-- button can't change its target.) Each Heal button's own choice; Flow's set-up says which start with it.
function J.Hover(b) return J.HoverOf(J.Map(), b) end
-- Is the game's "Heals land on you with no target" on? (Off, a heal with no unit asks you to pick one.)
function J.AutoSelfCast()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    if not get then return true end
    local ok, v = pcall(get, "autoSelfCast")
    return not (ok and (v == "0" or v == 0))
end
-- Who button b's heals go on: whoever your mouse is over (hover), else "auto" (a friendly
-- target, else you: ns.SecureUnit), else you when the game wouldn't put it on you by itself.
function J.HealUnit(b)
    if J.Hover(b) then return "mouseover" end
    if J.AutoSelfCast() then return "auto" end
    return "player"
end
function J.SetHover(b, on) J.Save(J.WithHover(J.Map(), b, on)) end

-------------------------------------------------------------------------------
-- Right-click any button (0.35.564; 0.35.843: the one place to set them up)
--
-- "One place to set up the buttons, on the buttons themselves." Button b's own
-- section first: its jobs, "Only these jobs", hover, its keys. Then, one
-- pop-out each: swap it with another, how many buttons, where they go, and the
-- whole set: set-up mode, Flow's own set-up back, the small icons, every
-- character.
-------------------------------------------------------------------------------
-- Pure (map given): Flow's own set-up for n buttons, in a line ("Q Fight, Out in the world; E ...").
function J.DefaultWords(n, role, keyOf)
    local map = J.DefaultMap(n, role)
    local parts = {}
    for b = 1, n do
        local k = keyOf and keyOf(b) or nil
        parts[#parts + 1] = string.format("%s %s", k or ("button " .. b), J.JobWordsOf(map, b))
    end
    return table.concat(parts, "; ")
end
function J.MenuItems(b)
    b = math.max(1, math.min(J.Count(), tonumber(b) or 1))
    local fight = InCombatLockdown()
    local count = J.Count()
    -- (0.35.858) "Let's just do it like WoW does": Edit buttons, first under the button's name. Every button
    -- shows, can be dragged, and Flow Buttons opens with how many, where they go and the rest; closing it ends edit mode.
    local BE = ns.buttonEdit
    local items = { { title = true, text = J.Title(b) }, { text = (BE and BE.active) and "Leave Flow Edit Mode" or "Flow Edit Mode",
        tip = "Edit mode: every button shows, even an empty one, with its key and jobs; drag any of them, or the cooldown row, "
            .. "and the mouse wheel over one sizes it. Flow Buttons opens with how many, where they go, their keys and the rest. Close it (Done, its X or Escape) to finish. In a fight it opens too; the buttons move after it.",
        func = function()
            local E = ns.buttonEdit
            if not E then return end
            if E.active then E.Leave() else E.Enter() end
        end },
        { title = true, text = "Its jobs" } }
    -- (26.51.47) In a fight the menu opens and every choice is saved; what the game locks waits for the end of it.
    if fight then table.insert(items, 2, { text = "|cff999999In a fight: saved now, the buttons take it after.|r", disabled = true }) end
    for _, j in ipairs(J.Jobs()) do
        local noTake = not J.CanTake(b, j.key)
        local locked = (b == 1 and j.key == "fight") or count == 1 or noTake
        local why = (noTake and " (Buttons 3 and 4 only: add buttons to use it.)")
            or (count == 1 and " (One button does every job: add a button to split them.)")
            or ((b == 1 and j.key == "fight") and " (Button 1 is the Flow key: it always fights.)") or ""
        if why == "" and J.OneOnly(j.key) and not J.Has(b, j.key) then
            local other = J.ButtonsOf(j.key)[1]
            if other then why = string.format(" (One button only: ticking it here takes it off button %d.)", other) end
        end
        -- (A job may say more about now: Flow Look's key with no key yet, or its macro not made.)
        if type(j.def.note) == "function" then
            local okN, note = pcall(j.def.note, b)
            if okN and type(note) == "string" and note ~= "" then why = why .. " " .. note end
        end
        items[#items + 1] = { text = j.def.name, tip = (j.def.tip or "") .. why, checked = J.Has(b, j.key), stay = true,
            disabled = locked,
            refresh = function(it) it.checked = J.Has(b, j.key) end,
            func = function() if not locked then J.SetJobOn(b, j.key, not J.Has(b, j.key)) end end }
    end
    -- (0.35.864) A line under the jobs: above it each tick adds spells to the button; below it, how the
    -- button behaves ("so it's clear you're no longer adding things to the button"). A rule, not a
    -- separator: it stays inside the "Its jobs" pop-out (Menu.Fold).
    items[#items + 1] = { rule = true }
    -- (The button with the job "Flow Look's key" stands in for Flow Look's small button, which is put away:
    -- its menu (the names, Exact name only, its own key) is reached from here. Built safely: Flow Look
    -- failing must not stop this menu.)
    if J.Has(b, "target") then
        local okL, row = pcall(function() return ns.look and ns.look.HostMenuItem and ns.look.HostMenuItem() end)
        if okL and type(row) == "table" then items[#items + 1] = row end
    end
    items[#items + 1] = { text = "Only these jobs", checked = J.Only(b), stay = true,
        tip = "Ticked: this button casts its own jobs and nothing else; a press they don't fill stays empty. "
            .. "Not ticked: an empty press takes the next most useful spell of another job (never a fight spell, unless the button fights).",
        refresh = function(it) it.checked = J.Only(b) end,
        func = function() J.SetOnly(b, not J.Only(b)) end }
    if J.Has(b, "heal") then items[#items + 1] = { text = "Heals on whoever your mouse is over", checked = J.Hover(b), stay = true,
        tip = "Ticked: this button's heals go on the player your mouse is over (a party frame, or the player). Not ticked: on a friendly player you target, else you.",
        refresh = function(it) it.checked = J.Hover(b) end,
        func = function() J.SetHover(b, not J.Hover(b)) end } end
    -- (0.35.948) Buttons 2 to 4: go away with nothing to do (as they come), or stay for good, showing what
    -- the key casts (ButtonsStay.lua). Button 1 is the Flow key: it has its own rules.
    local BS = ns.buttonsStay
    if b >= 2 and BS then
        for _, c in ipairs(BS.CHOICES) do
            items[#items + 1] = { text = c.text, tip = c.tip, radio = true, checked = BS.Always(b) == c.always, stay = true,
                refresh = function(it) it.checked = BS.Always(b) == c.always end,
                func = function() BS.SetAlways(b, c.always) end }
        end
    end
    for n = 1, 2 do
        local k = J.KeyOf(b, n)
        local C = ns.cast
        local word = k and ((C and C.ShortKey and C.ShortKey(k)) or k) or "none"
        items[#items + 1] = { text = string.format("%s: %s (change)", n == 1 and "Key" or "Second key", word),
            tip = "Press a new key for it: Flow says what it does now before saving (Escape cancels).",
            func = function() if ns.buttonsView and ns.buttonsView.CaptureKey then ns.buttonsView.CaptureKey(b, n) end end }
    end
    -- Swap: everything this button does with another's.
    if count >= 2 then
        items[#items + 1] = { title = true, text = "Swap with" }
        for o = 1, count do
            if o ~= b then
                items[#items + 1] = { text = string.format("%s: %s", J.Title(o), J.JobWords(o)),
                    tip = string.format("Button %d and button %d swap what they do: their jobs, Only these jobs and hover. Their keys and places stay.%s", b, o,
                        (b == 1 or o == 1) and " Button 1 keeps Fight: it's the Flow key." or ""),
                    func = function() J.Swap(b, o) end }
            end
        end
    end
    items[#items + 1] = { title = true, text = "How many buttons" }
    for n = 1, J.MAX do
        items[#items + 1] = { text = n == 1 and "One button (it does every job)" or string.format("%d buttons", n), radio = true,
            checked = count == n, stay = true,
            tip = "Each number keeps its own set-up; the first time, Flow's own.",
            refresh = function(it) it.checked = J.Count() == n end,
            func = function() J.SetCount(n) end }
    end
    if count >= 2 then
        items[#items + 1] = { title = true, text = "Where they go" }
        local layout = J.Layout()
        for _, l in ipairs(J.LAYOUTS) do
            items[#items + 1] = { text = l.name, tip = l.tip, radio = true, checked = layout == l.key, stay = true,
                refresh = function(it) it.checked = J.Layout() == l.key end,
                func = function() J.SetLayout(l.key) end }
        end
    end
    items[#items + 1] = { title = true, text = "All the buttons" }
    items[#items + 1] = { text = "Show what Shift, Ctrl, Alt do beside each button", checked = ns.ShowDeck(), stay = true,
        tip = "The small icons beside every button: what Shift, Ctrl, Alt and Ctrl + Shift with its key cast. Off: hidden, and the SHIFT + over a key while you hold one too; point at a button for them.",
        refresh = function(it) it.checked = ns.ShowDeck() end,
        func = function() J.SetShowDeck(not ns.ShowDeck()) end }
    items[#items + 1] = { text = "The same buttons on every character", checked = J.Shared(), stay = true,
        tip = "Off: each character keeps its own (a healer can have three, a rogue one). On: this character's become everyone's.",
        refresh = function(it) it.checked = J.Shared() end,
        func = function() J.SetShared(not J.Shared()) end }
    -- Back to Flow's own: its own pop-out, so it's never one stray click.
    items[#items + 1] = { title = true, text = "Back to the default set-up" }
    items[#items + 1] = { text = "Put Flow's set-up back: " .. J.DefaultWords(count, J.Role(), J.KeyWord),
        tip = "Every button's jobs as Flow sets them for your class and role (Only these jobs and hover off). Keys, places and how many stay.",
        func = function() J.BackToDefault() end }
    -- (0.35.609) Every Flow setting about the buttons, a section of its own.
    if ns.settings and ns.settings.WindowItems then
        local okW, rows = pcall(ns.settings.WindowItems, ns.settings, "buttons", "More for the buttons")
        for _, it in ipairs(okW and rows or {}) do items[#items + 1] = it end
    end
    return items
end
-- Button b's menu; own: that button's own options (button 1's after-a-fight order), as a section after.
function J.OpenMenu(own, b)
    if not ns.menu then return false end
    local items = {}
    local ok, mine = pcall(J.MenuItems, b)
    for _, it in ipairs(ok and mine or {}) do items[#items + 1] = it end
    if not ok then ns:Log("buttons", "menu: " .. tostring(mine)) end
    for _, it in ipairs(own or {}) do items[#items + 1] = it end
    ns.menu:Open(items)
    return true
end
-- (0.35.858) Button b's right-click menu, as a right-click on it opens it (button 1's has its own
-- after-a-fight order first: BuffItems.lua). For a right-click on its handle in edit mode.
function J.OpenFor(b)
    if b == 1 and ns.buffItems and ns.buffItems.OpenMenu then return ns.buffItems:OpenMenu() end
    return J.OpenMenu(nil, b)
end
-- Free undocks the self button; the other layouts dock it (the old "Dock it under Flow's icon").
function J.DockFor(layout) return layout ~= "free" end
