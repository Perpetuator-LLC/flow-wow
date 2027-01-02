-------------------------------------------------------------------------------
-- Flow - Rotation/Meal.lua
-- What you're eating and drinking now, and what that leaves for the buttons to offer (26.53.315).
--
-- "If I start to eat, like right now, it's having to eat a toasty omelet, and it keeps showing it. And it should switch to
-- probably my moonberry juice so that I could drink and eat." Well Fed comes only after ten seconds of eating, and the
-- buff item (BuffItems.lua BI.ItemStep) went by Well Fed alone: a second press ate a second omelet. The drink waited for
-- three spells counted, and the count starts at 0 at every /reload while the game hides your mana.
--
-- One answer for all of them (M.Now), and what follows from it:
--   eating        no food, no elixir or stone (using one stands you up); the drink, when your class has mana and it
--                 isn't known to be full, whoever you target
--   drinking      the food, if you need one; nothing else that would stand you up
--   both          nothing of either
--
-- Where the game shows your buffs, its list is the answer. Where it hides them (or hasn't the buff yet: the first moment
-- after the press), it goes by what you used, until you move, fight, cast something else, or M.LAST seconds are up.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local M = {}
ns.meal = M

M.JUST = 2     -- seconds after you used it that it counts as begun, whatever the game's list says
M.LAST = 30    -- the longest a meal takes, where the game doesn't show it
M.FULL = 0.95  -- this share of your mana is full enough
M.KEEP = 6     -- meals kept for the diagnostics
-- Classes with no mana, for where the game hides even how much you could have.
M.NO_MANA = { WARRIOR = true, ROGUE = true }

-- Pure: a spell or buff by its name -> is it eating, is it drinking? kinds: { [name] = "food" | "drink" }, what the food
-- and drink in your bags cast (any language).
function M.KindOf(name, kinds)
    if type(name) ~= "string" then return false, false end
    if name == "Food & Drink" or name == "Refreshment" then return true, true end
    local k = kinds and kinds[name]
    if k then return k == "food", k == "drink" end
    return name == "Food" or name:find(" Food$") ~= nil, name == "Drink" or name:find(" Drink$") ~= nil
end

-- Pure: eating, drinking? list: { food, drink, both, shown } = the game's list (both: one buff that stands for either;
-- shown: all of it could be read); used: { food = when, drink = when } = what you used since you last stood up.
function M.Of(list, used, now)
    local function did(kind)
        local at = used[kind]
        if not at or now < at then return false end
        return now - at < M.JUST or (not list.shown and now - at < M.LAST)
    end
    local food, drink = list.food or did("food"), list.drink or did("drink")
    if list.both then
        -- (One name for both: what you used tells which; nothing seen, then it's both.)
        if used.food and not used.drink then food = true
        elseif used.drink and not used.food then drink = true
        else food, drink = true, true end
    end
    return food and true or false, drink and true or false
end

-- Pure: is a drink worth it, sitting there anyway? max: the most mana you can have (nil: hidden); share: how much of it you
-- have (nil: hidden); class: "DRUID".
function M.Worth(max, share, class)
    if max ~= nil then
        if max <= 0 then return false end
    elseif M.NO_MANA[class or ""] then return false end
    return share == nil or share < M.FULL
end
function M.WorthNow()
    -- (One drink a sitting, where the game hides your mana: the first has filled you up, as far as anybody can tell.)
    local at = M.used.drink
    if at and GetTime() - at < M.LAST then return false end
    local okM, max = pcall(UnitPowerMax, "player", 0)
    return M.Worth(okM and A.Safe(max) or nil, ns.rotation.ManaShare(), select(2, UnitClass("player")))
end

-- The game's list of your buffs, as M.Of wants it.
local list = {}
function M.Read()
    list.food, list.drink, list.both, list.shown, list.names = false, false, false, false, nil
    local hidden = false
    for i = 1, 40 do
        local how, name = A.AuraAt("player", i, "HELPFUL")
        if how ~= "on" then
            list.shown = how == "over" and not hidden
            break
        end
        if name == nil then hidden = true
        else
            local food, drink = M.KindOf(name)
            if food or drink then
                list.names = (list.names and list.names .. ", " or "") .. name
                if food and drink then list.both = true
                elseif food then list.food = true
                else list.drink = true end
            end
        end
    end
    return list
end

M.used = {}
M.log = {}     -- { at, name, kind, list } (the diagnostics)
M.stand = nil  -- a self-test's own: { food = bool, drink = bool }
-- -> eating, drinking
function M.Now()
    if M.stand then return M.stand.food == true, M.stand.drink == true end
    local now = GetTime()
    local l = M.Read()
    local last = M.log[#M.log]
    if last and not last.list and now - last.t >= 1 and now - last.t < 5 then
        last.list = l.names and ("the game's list says " .. l.names) or l.shown and "NOT in the game's list" or "the game hides its list"
    end
    return M.Of(l, M.used, now)
end
function M.Eating() return (M.Now()) end
function M.Drinking() return (select(2, M.Now())) end
function M.Any()
    local food, drink = M.Now()
    return food or drink
end
-- What the button's kept answers go by: they're asked for again when it changes.
function M.Sig()
    local food, drink = M.Now()
    return (food and "f" or "") .. (drink and "d" or "")
end

-- The buttons look again at the next frame: the drink stands there for the press after the food's.
local function again()
    ns.buffCycle.ForgetState()
    ns.extraButtons.Poke()
end
-- Pure but for the two tables: you used a food or a drink.
function M.Note(used, log, name, kinds, now, clock)
    local food, drink = M.KindOf(name, kinds)
    if not (food or drink) then return false end
    if food then used.food = now end
    if drink then used.drink = now end
    log[#log + 1] = { t = now, at = clock, name = name, kind = food and drink and "both" or food and "food" or "drink" }
    while #log > M.KEEP do table.remove(log, 1) end
    return true
end
local function nameOf(spellID) return (A.SpellInfo(A.Safe(spellID) or 0)) end
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or InCombatLockdown() then return end   -- (nobody eats in a fight)
    local name = nameOf(spellID)
    if name and M.Note(M.used, M.log, name, ns.buffItems.MealSpells(), GetTime(), date("%H:%M:%S")) then again() end
end)
-- You got up.
function M.Stop()
    if next(M.used) == nil then return end
    M.used = {}
    if not InCombatLockdown() then again() end
end
for _, event in ipairs({ "PLAYER_STARTED_MOVING", "PLAYER_REGEN_DISABLED", "PLAYER_DEAD" }) do ns:On(event, function() M.Stop() end) end
ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" or next(M.used) == nil then return end
    local name = nameOf(spellID)
    local food, drink = M.KindOf(name, ns.buffItems.MealSpells())
    if name and not (food or drink) then M.Stop() end
end)

-- Self-tests start with nothing eaten, whatever you're at; one that wants a meal puts it in M.stand, or nil to go by
-- M.Read and M.used.
M.NOTHING = {}
ns:Register("testAside", "meal", {
    of = function() return M end,
    empty = { "used", "log" },
    keep = { "stand" },
    start = function() M.stand = M.NOTHING end,
})

function M.Lines()
    local food, drink = M.Now()
    local out = { string.format("  your meal now: %s%s; worth a drink with food: %s", food and "eating" or "not eating", drink and ", drinking" or "", M.WorthNow() and "yes" or "no") }
    for _, r in ipairs(M.log) do out[#out + 1] = string.format("    %s used %s (%s): %s", r.at, r.name, r.kind, r.list or "not looked at a second later") end
    return out
end
