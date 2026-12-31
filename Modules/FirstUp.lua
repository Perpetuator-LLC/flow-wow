-------------------------------------------------------------------------------
-- Flow - FirstUp.lua
-- What works from the first moment after a login or a /reload, in the middle of a fight too.
--
-- "When I'm in the middle of a raid or a group ... when I reloaded, the bug was preventing things from loading. And one
-- of the things that was really painful is the flow button. I have learned to use that for like 99% of my casting now."
--
-- The game lets nobody change a button or a key in a fight. Button 1 and 2 were made as Flow loaded, with nothing on
-- their Shift, Ctrl and Alt until the live code had looked at your spells and bags; buttons 3 and 4 came half a second
-- after the world, the spells of each form three seconds after. Loaded into a fight, what wasn't there yet stayed away
-- until it ended. So, all in one frame, at the first event that has Flow's saved data:
--
--   1. each part puts back what it held, from the saved set-up. Nothing later is needed: no spellbook, bags or route.
--   2. a part that fails is on the problems list and the others go on; one that isn't done is tried again at each later
--      event of the load, a second after it, and as the fight ends.
--   3. what the game wouldn't allow because the fight has it locked is said in one line, and done the moment it ends.
--
-- A part is a registration beside the code it's about:
--
--   ns:Register("firstUp", "button 2", { order = 30,
--     keep = fn() -> a table of plain values (saved per character), or nil,
--     run = fn(kept, fight, last) -> true when done; false: not yet (it's asked again; last: it won't be),
--     free = true,     -- (it touches no secure frame and no key: it runs in the game's lockdown too)
--     paint = fn(),    -- (pictures only: the game may not have had them yet)
--     live = fn(),     -- (the live code looks again, once what was put back may give way)
--     words = "..." }) -- (its name in the line about what waits for the fight, when it isn't the part's own)
--
-- What's kept is what the buttons hold in a fight: read at each pull once every button has locked in, and again as you
-- leave in a fight (a change of form may have moved it). Left out of a fight with another set-up than at the last pull
-- (FU.Sig), what they hold then is kept instead.
--
-- FU.Holds(): loaded into a fight, what was put back stays until the fight ends. The live code asks before it writes a
-- button: a second after a load it knows half of your spells, and what it wrote last would be locked in.
--
-- When the game's lockdown begins after a load, and whether it tells of the fight, isn't known from here: FU.Mark notes
-- it at each event ("first up" in the diagnostics).
-------------------------------------------------------------------------------

local _, ns = ...
local FU = { done = {}, errors = {}, marks = {}, SETTLE = 2, LAST = 1, FRAMES = 3, LEFT = 120, V = 1 }
ns.firstUp = FU
ns:PerCharacter("firstUp")

local clock = debugprofilestop

-- The game's lockdown: buttons and keys can't change. (Its own function, so the tests can stand in for it.)
function FU.Locked() return InCombatLockdown() and true or false end
function FU.Fight() return ns.InFight() end

-- Pure: a button's step as it can be kept: its plain values, or nil when it's no spell and no item (reeling in, sitting
-- down: nothing for a fight).
function FU.Plain(s)
    if type(s) ~= "table" or not (s.spell or s.item) then return nil end
    local out = {}
    for k, v in pairs(s) do
        local t = type(v)
        if type(k) == "string" and (t == "string" or t == "number" or t == "boolean") then out[k] = v end
    end
    return out
end

-- The parts, in their order: { { name, def }... }
function FU.Parts()
    local list = {}
    for name, def in ns:Each("firstUp") do list[#list + 1] = { name, def } end
    table.sort(list, function(a, b) if a[2].order ~= b[2].order then return a[2].order < b[2].order end return a[1] < b[1] end)
    return list
end

-- Runs what isn't done yet. o: { parts, kept = { [part] = its table }, done, errors, locked, fight, again = true: the done
-- ones too, last: not asked again, failed(name, err) }. -> how many are waiting for the lockdown to lift
function FU.Go(o)
    local waiting = 0
    for _, p in ipairs(o.parts) do
        local name, def = p[1], p[2]
        if o.again or not o.done[name] then
            if o.locked and not def.free then
                waiting = waiting + (o.done[name] and 0 or 1)
            else
                local ok, res = ns.problems.Call(function() return def.run(o.kept and o.kept[name], o.fight, o.last) end)
                o.done[name] = ok and res == true or nil
                if ok then o.errors[name] = nil
                elseif o.errors[name] ~= tostring(res) then
                    o.errors[name] = tostring(res)
                    o.failed(name, res)
                end
            end
        end
    end
    return waiting
end
local function failed(name, err)
    ns:Log("first up", name .. ": " .. tostring(err))
    if not ns.problems.Caught(err) then ns.problems.Note("start", name, "it couldn't be set up as Flow loaded (the diagnostics' \"first up\" has the error)") end
end

function FU.AllDone()
    for name in ns:Each("firstUp") do if not FU.done[name] then return false end end
    return true
end
-- A part's first work, by its own file as it loads: its error is on the list too, and FU.Go does what it didn't.
function FU.Early(name, fn)
    local ok, err = ns.problems.Call(fn)
    if not ok then failed(name, err) end
    return ok
end

-- What the buttons hold, every part's: { v, sig, at, fight, parts = { [name] = table } }
function FU.Keep(fight)
    local out = { v = FU.V, sig = FU.Sig(), at = time(), fight = fight or nil, parts = {} }
    for _, p in ipairs(FU.Parts()) do
        if p[2].keep then
            local ok, t = pcall(p[2].keep)
            if ok then out.parts[p[1]] = t else ns:Log("first up", "keeping " .. p[1] .. ": " .. tostring(t)) end
        end
    end
    return out
end
-- Pure: a table as text, its keys in order (small settings only).
function FU.Text(t)
    if type(t) ~= "table" then return tostring(t) end
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do keys[i] = tostring(k) .. "=" .. FU.Text(t[k]) end
    return "{" .. table.concat(keys, ",") .. "}"
end
-- Your set-up, as one text: another one means what was kept at the last pull may not be what a pull would give now.
FU.SETTINGS = { "buttons", "buttonsAll", "buttonPins", "fightKeep" }
function FU.Sig()
    local bits = { tostring(UnitLevel("player")), tostring(ns.rotation:KnownCount()) }
    for _, k in ipairs(FU.SETTINGS) do bits[#bits + 1] = FU.Text(ns.db[k]) end
    return table.concat(bits, "|")
end
-- Pure: is what's kept to be read anew as you leave?
function FU.Stale(kept, fight, sig) return fight or type(kept) ~= "table" or kept.v ~= FU.V or kept.sig ~= sig end
-- Leaving (among the first things Flow does then: nothing has touched the buttons yet). -> true when it was read anew
function FU.Leave()
    if not ns.db then return end
    local fight = FU.fighting or FU.Fight()
    local anew = FU.Stale(ns.db.firstUp, fight, FU.Sig())
    if anew then ns.db.firstUp = FU.Keep(fight) end
    ns.db.firstUp.left = { at = time(), fight = fight or nil }
    return anew
end

-------------------------------------------------------------------------------
-- What was put back stays
-------------------------------------------------------------------------------
-- Pure: did you leave in a fight a moment ago? left: { at, fight }
function FU.LeftFighting(left, now)
    return type(left) == "table" and left.fight == true and now >= (left.at or 0) and now - (left.at or 0) <= FU.LEFT
end
function FU.Holds() return FU.held == true end
-- Each part's fn of this name, an error in one noted.
function FU.Each(what)
    for _, p in ipairs(FU.Parts()) do
        if p[2][what] then
            local ok, err = ns.problems.Call(p[2][what])
            if not ok then failed(p[1], err) end
        end
    end
end
-- What was put back gives way: the live code looks at once.
function FU.Release()
    FU.held, FU.settling = nil, nil
    if not FU.loading and not FU.Locked() then FU.Each("live") end
end

-------------------------------------------------------------------------------
-- When
-------------------------------------------------------------------------------
-- What the game says at each event of a load, for the diagnostics.
function FU.Mark(event)
    local key = ns.db and ns.db.cast and ns.db.cast.key
    FU.marks[#FU.marks + 1] = { event = event, t = clock and clock() or 0, locked = FU.Locked(),
        combat = UnitAffectingCombat and UnitAffectingCombat("player") and true or false,
        bound = key and GetBindingAction and tostring(GetBindingAction(key, true)) or nil }
end
FU.WAIT = "you're in a fight, and the game lets nobody set up a button or a key in one: %s will be ready the moment it ends."
function FU.Try(event, again, last)
    local t0 = clock and clock()
    local kept = type(ns.db.firstUp) == "table" and ns.db.firstUp.v == FU.V and ns.db.firstUp.parts or nil
    local waiting = FU.Go({ parts = FU.Parts(), kept = kept, done = FU.done, errors = FU.errors, locked = FU.Locked(), fight = FU.Fight(),
        again = again, last = last, failed = failed })
    if FU.world then FU.Each("paint") end
    if t0 then FU.marks[#FU.marks + 1] = { event = event, ms = clock() - t0, waiting = waiting } end
    FU.waiting = waiting
    return waiting
end
-- What waits for the fight, in words: "button 2 and buttons 3 and 4"
function FU.WaitWords(done)
    local out = {}
    for _, p in ipairs(FU.Parts()) do if not done[p[1]] and not p[2].free then out[#out + 1] = p[2].words or p[1] end end
    if #out > 3 then return "Flow's buttons and keys" end
    if #out < 2 then return out[1] or "nothing" end
    return table.concat(out, ", ", 1, #out - 1) .. " and " .. out[#out]
end
local function sayWaiting()
    if FU.said or (FU.waiting or 0) == 0 then return end
    FU.said = true
    ns:Print(string.format(FU.WAIT, FU.WaitWords(FU.done)))
end

-- Called by LoadEnd.lua, the last file: so at each of these events every other file has had its turn.
function FU.Listen()
    ns:On("ADDON_LOADED", function(name)
        if name ~= ns.name then return end
        FU.Mark("ADDON_LOADED")
        local kept = ns.db.firstUp
        FU.left = type(kept) == "table" and kept.left or nil
        FU.loading, FU.settling, FU.held = true, true, type(kept) == "table" and kept.v == FU.V or nil
        FU.Try("ADDON_LOADED")
    end)
    ns:On("PLAYER_LOGIN", function()
        FU.Mark("PLAYER_LOGIN")
        FU.Try("PLAYER_LOGIN")
    end)
    ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
        if not (isLogin or isReload) or FU.world then return end
        FU.world = true
        FU.Mark("PLAYER_ENTERING_WORLD")
        FU.Try("PLAYER_ENTERING_WORLD")
        sayWaiting()
        FU.Watch(CreateFrame("Frame"))
    end)
    ns:On("PLAYER_REGEN_DISABLED", function()
        FU.fighting = true
        -- (Whether the game tells of a fight you were in already isn't known. If it does, every button has just locked in
        -- with what's known a moment after a load: what was put back goes over it, while it still can.)
        if FU.Holds() then
            FU.Mark("PLAYER_REGEN_DISABLED")
            FU.Try("PLAYER_REGEN_DISABLED", true)
        elseif ns.db then
            -- (26.53.85: a moment later; should you leave before, FU.Leave reads it.)
            ns.perf.Soon("the pull: kept for a reload", function() if FU.fighting then ns.db.firstUp = FU.Keep(true) end end)
        end
    end)
    ns:On("PLAYER_REGEN_ENABLED", function()
        FU.fighting = nil
        if not FU.AllDone() then FU.Try("PLAYER_REGEN_ENABLED") end
        if FU.held then FU.Release() end
    end)
end
-- The first frames: what the game says then, when what was put back may give way, and the last try.
function FU.Watch(f)
    local n, gone = 0, 0
    local hold = FU.LeftFighting(FU.left, time()) and FU.SETTLE or 0
    ns.perf.SetOnUpdate(f, function(self, dt)
        n, gone = n + 1, gone + dt
        if n <= FU.FRAMES then FU.Mark("frame " .. n) end
        if FU.settling and gone >= hold then FU.settling = nil end
        if FU.held and not FU.settling and not FU.Fight() then FU.Release() end
        if FU.loading and gone >= FU.LAST then
            FU.loading = nil
            FU.Mark(string.format("%.1f s after", gone))
            FU.Try("the last try", nil, true)
            sayWaiting()
            if not FU.held and not FU.Locked() then FU.Each("live") end   -- (your screen and spells have settled)
        end
        if not (FU.loading or FU.held) then ns.perf.SetOnUpdate(self, nil) end
    end)
end
ns:On("PLAYER_LOGOUT", function() FU.Leave() end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function FU.Lines()
    local kept = ns.db and ns.db.firstUp
    local out = { string.format("Flow: first up: what's kept for a load into a fight is from %s; you left %s", type(kept) == "table" and kept.at and date("%d %b %H:%M:%S", kept.at) or "never",
        FU.LeftFighting(FU.left, (FU.left and FU.left.at or 0)) and "in a fight" or FU.left and "out of a fight" or "(not known)") }
    local t0
    for _, m in ipairs(FU.marks) do
        t0 = t0 or m.t
        if m.ms then out[#out + 1] = string.format("    set up at %s: %.1f ms%s", m.event, m.ms, m.waiting > 0 and (", " .. m.waiting .. " waiting for the fight to end") or "")
        else out[#out + 1] = string.format("  %s, %.0f ms on: buttons locked by the game: %s, in combat: %s, your key does: %s", m.event, m.t - t0, m.locked and "YES" or "no", m.combat and "YES" or "no", tostring(m.bound)) end
    end
    for _, p in ipairs(FU.Parts()) do
        local name = p[1]
        if not FU.done[name] then out[#out + 1] = "  not set up yet: " .. name .. (FU.errors[name] and (": " .. FU.errors[name]) or "") end
    end
    return out
end
