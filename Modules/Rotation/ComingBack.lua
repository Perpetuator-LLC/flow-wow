-------------------------------------------------------------------------------
-- Flow - Rotation/ComingBack.lua
-- Spells coming back (0.35.808): small faces beside button 1 for the spells
-- Flow puts on your buttons that are on their own cooldown, greyed, with the
-- game's sweep and the seconds left. When one is ready it lights up for a
-- moment, then goes.
--
-- "Say I was in cat form and went Prowl, then switched to travel form. I'm
-- running between mobs, there are mobs up ahead, and I need to know when I
-- can switch back ... Will I be able to Prowl before I reach that group up
-- there? Things on cooldown: is there a way to show that on the Flow
-- buttons?"
--
-- Why beside the buttons and not on them: a button shows what its key casts
-- now, and in Travel Form no key casts Prowl (the game refuses it there), so
-- a button holding it would cast nothing. A spell that is on a Flow button
-- already (Prowl on button 2's key in Cat Form) draws its cooldown there and
-- gets no face here. So the faces are only what you can't see elsewhere.
-- (0.35.809) Which spells: by what each is for, every class alike, not by a
-- class's list ("fixes must be generic, for every class and spec"): every
-- spell you know with a role (SpellRoles.lua: going in hidden, closing in,
-- stopping a cast, staying alive, a cooldown you plan a pull around: Prowl
-- and Stealth, Charge and Intercept, Kick and Pummel, Evasion, Innervate),
-- in whatever form or stance it needs; and your class's own rotation spells
-- when their cooldown is one to plan around (CB.PLAN_SECS or longer), so a
-- 6-second strike never gets a face. Long ones (Rebirth, half an hour) stand
-- only for their last CB.SOON seconds, so the row stays short and quiet.
--
-- In a fight the game hides cooldown times from add-ons: the start and
-- length Flow read before the fight carry the face (a cooldown's end doesn't
-- move), and a spell cast in the fight is timed from the cast and its base
-- cooldown; the game's own frame draws the sweep where it can.
--
-- (0.35.847) Its own column is gone: "two cooldown displays ... keep only the
-- standalone one". Cooldowns in a row (Cooldowns.lua) is the one display; this
-- file is what it asks: the spells to watch (CB.Watched) and which are on you
-- now (CB.ActiveNow), shown there as "on". The pure parts below (CB.Rows,
-- CB.State, CB.Merge) are kept for their tests and the rules they hold.
-- Turning "Spells coming back" off before 0.35.847 (ns.db.comingBack = false)
-- keeps the row off too, unless it was turned on itself (Cooldowns.lua CD.On).
-------------------------------------------------------------------------------

local _, ns = ...
local A, E = ns.api, ns.rotation
local CB = {}
ns.comingBack = CB

CB.MAX = 5            -- faces at most
CB.GCD = 1.6          -- no longer than this: the global cooldown, never a face
CB.LONG = 120         -- a cooldown longer than this stands only for its last CB.SOON seconds
CB.SOON = 30
CB.PLAN_SECS = 20     -- a spell with no role: a face only for a cooldown this long or longer
CB.READY_HOLD = 4     -- seconds a face stays, lit, once its spell is ready

function CB.On() return not (ns.db and ns.db.comingBack == false) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The spells Flow would put on a button: every rule of your class's lists
-- (def.priority, def.priorities) and every spell of its form keys (forms:
-- { [form] = { key = spell or { spells }, ctrl = { spells }, ... } }).
-- -> a sorted list, no spell twice.
function CB.SpellsOf(def, forms)
    local set = {}
    local function addList(list)
        for _, rule in ipairs(type(list) == "table" and list or {}) do
            if type(rule) == "table" and type(rule.spell) == "string" then set[rule.spell] = true end
        end
    end
    if type(def) == "table" then
        addList(def.priority)
        for _, list in pairs(type(def.priorities) == "table" and def.priorities or {}) do addList(list) end
    end
    for _, form in pairs(type(forms) == "table" and forms or {}) do
        if type(form) == "table" then
            for _, slot in ipairs({ "key", "ctrl", "shift", "alt", "more" }) do
                local v = form[slot]
                if type(v) == "string" then set[v] = true
                elseif type(v) == "table" then
                    for _, spell in ipairs(v) do if type(spell) == "string" then set[spell] = true end end
                end
            end
        end
    end
    local out = {}
    for spell in pairs(set) do out[#out + 1] = spell end
    table.sort(out)
    return out
end

-- What Flow watches (0.35.809): every spell you know with a role that gets a face (roles: ns.spellRoles.All(),
-- { { spell, role } }; faces: { [role] = true }), then your class's own spells (ruleSpells: CB.SpellsOf)
-- with no role. knows(spell) -> bool. -> { { spell, role (nil: none) } }, sorted, no spell twice.
function CB.Watch(roles, ruleSpells, knows, faces)
    local out, seen = {}, {}
    for _, r in ipairs(roles or {}) do
        if not seen[r.spell] and (faces or {})[r.role] and knows(r.spell) then
            seen[r.spell] = true
            out[#out + 1] = { spell = r.spell, role = r.role }
        end
    end
    for _, spell in ipairs(ruleSpells or {}) do
        local roleOf = nil
        for _, r in ipairs(roles or {}) do if r.spell == spell then roleOf = r.role break end end
        -- (A form or stance from your class's lists: no face.)
        if not seen[spell] and not roleOf and knows(spell) then
            seen[spell] = true
            out[#out + 1] = { spell = spell }
        end
    end
    table.sort(out, function(a, b) return a.spell < b.spell end)
    return out
end

-- Is a cooldown worth a face? left, dur in seconds; role: the spell's (nil: none, then only a
-- cooldown of CB.PLAN_SECS or longer).
function CB.Worth(left, dur, role)
    if type(left) ~= "number" or type(dur) ~= "number" then return false end
    if dur <= CB.GCD or left <= 0 then return false end
    if not role and dur < CB.PLAN_SECS then return false end
    return dur <= CB.LONG or left <= CB.SOON
end

-- (0.35.837) Is the spell's own effect on you now: its form or stance, its buff, or (a stealth spell)
-- you're hidden? "Prowl's cooldown timer shows while Prowl is active ... while stealthed, they expect
-- it to show as on, not as cooling down." Toggles and aura spells, every class: Stealth, Prowl, the
-- forms and stances, Evasion while its buff is up. form: your form's spell (A.Form); buffed: its buff
-- is on you; stealthed: the game says you're hidden.
function CB.Active(spell, role, form, buffed, stealthed)
    if type(spell) ~= "string" then return false end
    if form == spell or buffed == true then return true end
    return role == "stealth" and stealthed == true
end
-- Pure: the record once the effect ends in a fight (the game hides the time then). A cooldown that ran
-- out while it was on starts as it ends (Stealth, Prowl); one that still runs goes on from its cast.
function CB.Ended(rec, now)
    if type(rec) ~= "table" or type(rec.start) ~= "number" or type(rec.dur) ~= "number" then return rec end
    if rec.start + rec.dur <= now then return { start = now, dur = rec.dur, role = rec.role } end
    return rec
end

-- One spell's face: rec = { start, dur, role } (what Flow last knew of its cooldown); active: its
-- effect is on you now (CB.Active).
-- -> "on", 0 (on you: no timer) | "cooling", left | "ready", 0 (came back within CB.READY_HOLD) | nil
function CB.State(rec, now, active)
    if type(rec) ~= "table" or type(rec.start) ~= "number" or type(rec.dur) ~= "number" then return nil end
    if active then return "on", 0 end
    if rec.dur <= CB.GCD then return nil end
    if not rec.role and rec.dur < CB.PLAN_SECS then return nil end
    local left = rec.start + rec.dur - now
    if left > 0 then
        if CB.Worth(left, rec.dur, rec.role) then return "cooling", left end
        return nil
    end
    if -left <= CB.READY_HOLD then return "ready", 0 end
    return nil
end

-- The faces, in order: the ones just back first (lit, you can use them now),
-- then the ones on you now, then the cooling ones, soonest first; on a tie, by
-- name. skip: { [spell] = true } for spells a Flow button already shows;
-- active: { [spell] = true } for those on you now. At most CB.MAX.
--   recs: { [spell] = { start, dur } } -> { { spell, state, left } }
function CB.Rows(recs, now, skip, active)
    local ready, on, cooling = {}, {}, {}
    for spell, rec in pairs(recs or {}) do
        if not (skip and skip[spell]) then
            local state, left = CB.State(rec, now, active and active[spell])
            if state == "on" then on[#on + 1] = { spell = spell, state = state, left = 0 }
            elseif state == "ready" then ready[#ready + 1] = { spell = spell, state = state, left = 0, at = rec.start + rec.dur }
            elseif state == "cooling" then cooling[#cooling + 1] = { spell = spell, state = state, left = left } end
        end
    end
    table.sort(ready, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.spell < b.spell
    end)
    table.sort(cooling, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return a.spell < b.spell
    end)
    table.sort(on, function(a, b) return a.spell < b.spell end)
    local out = {}
    for _, r in ipairs(ready) do if #out < CB.MAX then out[#out + 1] = r end end
    for _, r in ipairs(on) do if #out < CB.MAX then out[#out + 1] = r end end
    for _, r in ipairs(cooling) do if #out < CB.MAX then out[#out + 1] = r end end
    return out
end

-- What a read of the game says about a remembered cooldown. start, dur: the
-- read (0, 0: not cooling). -> the record to keep (nil: forget it).
-- A read that says "not cooling" while Flow thought it was (a reset, or the
-- cooldown ending between looks) marks it ready now, so it still lights up.
function CB.Merge(rec, start, dur, now, role)
    if type(start) == "number" and type(dur) == "number" and start > 0 and dur > CB.GCD then
        return { start = start, dur = dur, role = role }
    end
    if type(rec) == "table" and type(rec.start) == "number" and type(rec.dur) == "number" then
        local left = rec.start + rec.dur - now
        -- (back early; it keeps the length it was read with for "worth a face", ready now)
        if left > 0 and start == 0 then return { start = now - rec.dur, dur = rec.dur, role = rec.role } end
        if -left <= CB.READY_HOLD then return rec end
    end
    return nil
end
-------------------------------------------------------------------------------
-- What Flow watches
-------------------------------------------------------------------------------

local watched          -- { { spell, role } } (CB.Watch; nil: work it out again)
local watchedAt = -math.huge

local function watchList()
    -- (0.35.847) An empty list isn't kept: worked out at a reload before the spellbook was read, it
    -- stayed empty ("watched: 0" for a level 32 druid), so nothing was ever "on". Tried again after 5 s.
    if watched and (#watched > 0 or GetTime() - watchedAt < 5) then return watched end
    local def = E and E.Definition and E:Definition()
    local forms
    if def and type(def.formKeys) == "function" then
        local ok, f = pcall(def.formKeys)
        if ok then forms = f end
    end
    local SR = ns.spellRoles
    watched = CB.Watch(SR and SR.All() or {}, CB.SpellsOf(def, forms), function(spell) return E:Knows(spell) end,
        SR and SR.FACES or {})
    watchedAt = GetTime()
    return watched
end
CB.Watched = function() return watchList() end

-- (0.35.847) Which watched spells are on you now: their form or stance, their buff, or (a stealth spell)
-- you're hidden (CB.Active). -> { [spell] = true }. Cooldowns in a row (Cooldowns.lua) shows them "on".
-- Read at most every CB.ACTIVE_EVERY seconds: a buff read per spell isn't free.
CB.ACTIVE_EVERY = 0.4
local activeCache, activeAt = {}, -math.huge
function CB.ActiveNow()
    local now = GetTime()
    if now - activeAt < CB.ACTIVE_EVERY then return activeCache end
    activeAt = now
    local out = {}
    local form = A.Form and A.Form() or nil
    local BB = ns.buffButton
    local okS, stealthed = pcall(function() return BB and BB.Stealthed and BB.Stealthed() end)
    stealthed = okS and stealthed or false
    for _, w in ipairs(watchList()) do
        -- (A buff is read only for a spell with a role: your class's attacks with none leave no buff.)
        local buffed = false
        if w.role then
            local okB, b = pcall(A.Buff, "player", w.spell)
            buffed = okB and b ~= nil and b ~= false
        end
        if CB.Active(w.spell, w.role, form, buffed, stealthed) then out[w.spell] = true end
    end
    activeCache = out
    return out
end

local function relist() watched = nil end
ns:On("SPELLS_CHANGED", relist)
ns:On("LEARNED_SPELL_IN_SKILL_LINE", relist)
ns:On("PLAYER_ENTERING_WORLD", relist)

-- What the diagnostics say.
function CB.Lines()
    local out = { "spells coming back: shown in Cooldowns in a row since 0.35.847 (/flow cooldowns)" }
    local okW, list = pcall(watchList)
    local named = {}
    for i, w in ipairs(okW and list or {}) do if i <= 12 then named[#named + 1] = w.spell .. (w.role and ("=" .. w.role) or "") end end
    out[#out + 1] = string.format("  watched for \"on\" (spells you know with a role, and your class's): %s: %s%s",
        tostring(okW and #list or "?"), table.concat(named, ", "), (okW and #list > 12) and ", ..." or "")
    local okA, on = pcall(CB.ActiveNow)
    local names = {}
    for spell in pairs(okA and on or {}) do names[#names + 1] = spell end
    table.sort(names)
    out[#out + 1] = "  on you now: " .. (#names > 0 and table.concat(names, ", ") or "none")
    return out
end
ns.commands.comingback = function()
    for i, l in ipairs(CB.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
