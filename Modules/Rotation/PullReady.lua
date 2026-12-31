-------------------------------------------------------------------------------
-- Flow - Rotation/PullReady.lua
-- What each form's presses are is worked out before a fight, not in the frame it begins (26.53.85).
--
-- "We don't want to constantly recalculate because that is really bad." The frame a fight began in took 33 to 53 ms (30 Dec,
-- a druid in The Drowned City): a hitch at every pull. Before the game locks the buttons Flow hands them what they cast in
-- every form (Cast.lua C.SetFormKeys, FormFollow.lua), and two thirds of that frame was working out the layouts of the forms
-- you were NOT in, from nothing, at each pull. They go by few things and those hardly ever change between two pulls:
--
--   the spells you know, your class's lists, which buttons fight and heal, the presses your spells have kept
--   (ns.db.fightKeep), and the spell a pull would lock the key to
--
-- So each layout is kept with all of those beside it, and is used again only while every one of them is the same: they are
-- compared at the pull itself, by what they hold. Anything different, or nothing kept: worked out there and then, as before.
-- Your own choices (Flow Buttons), what you carry and the form you're in are read at the pull as ever; they aren't kept.
-- Made out of a fight, a form a frame: after a fight, a change of form, a new target you can attack, and a while after login.
-- Now and then all of it is worked out again and held against what was kept: a difference with nothing changed would be
-- something this list leaves out, and goes on Flow Problems.
-------------------------------------------------------------------------------

local _, ns = ...
local E, S, FO = ns.rotation, ns.situations, ns.fightOrder
local PY = {}
ns.pullReady = PY

PY.FRESH = 300   -- seconds: this old, it's worked out again after a fight and compared
PY.kept = {}     -- ["fight:Cat Form|Claw"], ["keys:Cat Form"] = { its inputs, out, at }
PY.count = { ready = 0, made = 0, differed = 0 }

-- Pure: do two values hold the same? Tables by what's in them.
local function same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
PY.Same = same

-- What every layout goes by. (known: a new table each time the game says your spells changed: Engine.lua E:RefreshSpells.
-- It's kept, not its name: another table can't get its place in memory meanwhile.)
function PY.Inputs()
    return { known = E:KnownSpells(), knows = E.Knows, def = FO.Def(), buttons = FO.FightButtons(),
        taken = ns.emergencyHeals.Taken(), keep = FO.KeepOn() }
end
-- Pure: is what's kept (e) still good for these?
function PY.Good(e, inp, saved, base, slots)
    if not e then return false end
    for _, k in ipairs({ "known", "knows", "def", "keep" }) do if e[k] ~= inp[k] then return false end end
    return same(e.buttons, inp.buttons) and same(e.taken, inp.taken) and same(e.saved, saved) and same(e.base, base) and same(e.slots, slots)
end
-- Several looks at once (a pull asks for every form): what they go by is read once for all of them.
function PY.Together(fn, ...)
    local outer = PY.given
    PY.given = outer or PY.Inputs()
    local ok, a = pcall(fn, ...)
    PY.given = outer
    if not ok then error(a, 0) end
    return a
end

-- id's result: the kept one, or make()'s. fresh: made anew whatever is kept. (inp: PY.Inputs')
local function get(id, form, base, slots, make, fresh)
    local inp = PY.given or PY.Inputs()
    local saved = FO.Saved(tostring(form or "none"))
    local e = PY.kept[id]
    local good = PY.Good(e, inp, saved, base, slots)
    if good and not fresh then
        PY.count.ready = PY.count.ready + 1
        return e.out
    end
    local FK = ns.fightKinds
    local unread = FK.unread
    local out = make()
    PY.count.made = PY.count.made + 1
    -- (A spell whose words the game hasn't sent yet was laid out by a guess: good for now, not to be kept.)
    if FK.unread ~= unread then PY.kept[id] = nil; PY.count.guessed = (PY.count.guessed or 0) + 1 return out end
    if good and not same(out, e.out) then
        PY.count.differed = PY.count.differed + 1
        ns.problems.Note("key", "ready for the pull", "a form's presses came out otherwise with nothing changed (" .. id:match("^%a+") .. ")")
    end
    PY.kept[id] = { known = inp.known, knows = inp.knows, def = inp.def, keep = inp.keep, buttons = inp.buttons, taken = inp.taken,
        saved = ns.DeepCopy(saved), base = base, slots = ns.DeepCopy(slots), out = out, at = GetTime() }
    return out
end

-- Flow's own layout of the Fight buttons in a form (Situations.lua S.FightDefault). A copy: who asks may change it.
function PY.Fight(form, fresh)
    local inp = PY.given or PY.Inputs()
    if not inp.def then return {} end
    -- (The class says what a pull locks the key to, and that can go by the form you're in now.)
    local lock = FO.LockOf(inp.def, nil, nil, E)
    return ns.DeepCopy(get("fight:" .. tostring(form) .. "|" .. tostring(lock), S.RealForm(form), S.StealthBase(), nil,
        function() return S.WorkOut(form) end, fresh))
end

-- Button 1's presses per form (FO.FormKeys), for the forms your bar has, no form, and hiding.
-- keys: the class's formKeys; slots: the presses the handler fills; only: this one alone. -> as FO.FormKeys
function PY.Keys(keys, def, slots, fresh, only)
    local out = {}
    local function one(name)
        local base = keys[name]
        if type(base) ~= "table" or out[name] or (only and only ~= name) then return end
        local form = name == "stealth" and base.form or (name ~= "none" and name or nil)
        local row = get("keys:" .. name, form, { base, keys[form or "none"] or keys.none }, slots, function()
            local inp = PY.given or PY.Inputs()
            return FO.FormKeys({ [name] = base }, def, inp.buttons, function(spell) return E:Knows(spell) end, E, slots,
                ns.buttonPlan.UTILITY)
        end, fresh)
        out[name] = row[name]
    end
    PY.Together(function()
        one("none")
        one("stealth")
        for _, name in ipairs(S.Bar()) do one(name) end
    end)
    return out
end

-------------------------------------------------------------------------------
-- Made ready
-------------------------------------------------------------------------------
-- What there is to make: { fn(fresh), ... }, one for each form.
function PY.Jobs()
    local out = {}
    for _, form in ipairs(S.Forms()) do out[#out + 1] = function(fresh) PY.Fight(form, fresh) end end
    local def, slots = E:Definition(), ns.cast.FormSlots()
    if def and def.formKeys and ns.cast.FormKeyOn() and FO.On() then
        local ok, keys = pcall(def.formKeys, E)
        for name in pairs(ok and type(keys) == "table" and keys or {}) do
            out[#out + 1] = function(fresh) PY.Keys(keys, def, slots, fresh, name) end
        end
    end
    return out
end
-- Out of a fight, one a frame. fresh: nil: what's old (PY.FRESH) is made anew.
function PY.Make(done)
    if PY.making or ns.InFight() then return false end
    local now = GetTime()
    local fresh = now - (PY.freshAt or now) >= PY.FRESH
    if fresh or not PY.freshAt then PY.freshAt = now end
    PY.making = ns.perf.Spread("ready for the pull", function(_, _, wait)
        for _, job in ipairs(PY.Jobs()) do
            if ns.InFight() then return end
            job(fresh)
            wait()
        end
    end, function(ok, err)
        PY.making = nil
        if not ok then ns:Log("buttons", "ready for the pull: " .. tostring(err)) end
        if done then done() end
    end)
    return true
end

local function soon() if not ns.InFight() then ns.perf.Soon("ready for the pull (asked)", function() PY.Make() end) end end
ns:On("UPDATE_SHAPESHIFT_FORM", soon)
ns:On("PLAYER_TARGET_CHANGED", function() if not InCombatLockdown() and FO.Enemy() then soon() end end)
ns:On("PLAYER_ENTERING_WORLD", function() ns.perf.After(5, function() PY.Make() end) end)

-- (A self-test has spells and buttons of its own: nothing kept from yours, and nothing of its left to you.)
ns:Register("testAside", "ready for the pull", { of = function() return PY end, none = { "given", "making", "freshAt" }, empty = { "kept" } })

function PY.Lines()
    local n = 0
    for _ in pairs(PY.kept) do n = n + 1 end
    return { string.format("each form's presses, ready before a fight: %d kept; used %d times, worked out %d times%s%s", n, PY.count.ready, PY.count.made,
        PY.count.guessed and string.format(" (%d not kept: a spell's words weren't there)", PY.count.guessed) or "",
        PY.count.differed > 0 and string.format("; came out otherwise with nothing changed: %d", PY.count.differed) or "") }
end
