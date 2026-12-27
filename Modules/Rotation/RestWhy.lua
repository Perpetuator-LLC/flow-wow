-------------------------------------------------------------------------------
-- Flow - Rotation/RestWhy.lua
-- (0.35.948) After each fight: was food offered, where, and if not, why not.
--
-- "I'm also not being told to do food anymore." Two rules had hidden it (fixed in the same version:
-- ButtonPlan.lua BP.Allocate's "now" pass, ExtraButton.lua X.DueWhy's s.rest), but the saved data of that
-- day couldn't say what Flow had decided after any fight: the log's [heal] lines had been pushed out.
-- So the decision is written down here each time, in the engine's own order of checks (E:Recover), and
-- kept for the diagnostics ("rest after a fight"), with where the plan put the food and whether that
-- button was on screen. The player's health is hidden on this client, so "hurt" is Flow's estimate
-- (E.hurt, seconds of being hit): the lines carry it, so an estimate that never reaches the mark shows.
--
-- Reads only; nothing here changes what's offered.
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
if not (E and E.Recover) then return end

local R = {}
ns.restWhy = R

R.KEEP = 8        -- fights kept
R.AFTER = 1.5     -- seconds after a fight ends that Flow looks (the engine and the plan have run by then)
R.AGAIN = 8       -- and once more, this long after, if the answer changed
R.log = {}        -- { "09:12:44 hurt 17: offered: Eat: Stormwind Brie; on button 4's key (button on screen)" }
R.counts = {}     -- [code] = times, this session

-- Pure: why food is or isn't offered now, as E:Recover decides it. o:
--   inCombat, dead, eating, casting, fine (health shown and above 80%), hurt (Flow's estimate),
--   start / big (E.HURT.outStart / outBig), quite (hurt enough for food: the estimate at big, the game's
--   low-health warning, or health shown at 60% or less), any (some way of healing up is offered),
--   off ("Eat food" unticked), mounted, hostile (an enemy targeted), sitting (you'd sit to drink anyway),
--   manaLow, food (the food Flow would eat: its words, nil: none), first (the first step of your order
--   that's offered now: its words).
-- -> code, words
function R.FoodWhy(o)
    o = o or {}
    local hurt = tonumber(o.hurt) or 0
    if o.inCombat then return "fight", "in a fight (food is for after it)" end
    if o.dead then return "dead", "you're dead" end
    if o.eating then return "eating", "you're eating or drinking already" end
    if o.casting then return "busy", "you're casting" end
    if o.fine then return "fine", "your health is above 80%" end
    if not (hurt >= (o.start or 0) or o.quite or o.any) then
        return "nothurt", string.format("not hurt by Flow's estimate (%.0f s of hits; healing up starts at %d; the game hides your health)", hurt, o.start or 0)
    end
    if o.off then return "off", "\"Eat food\" is unticked (right-click the Flow key)" end
    if o.mounted then return "mounted", "you're mounted" end
    if o.hostile then return "enemy", "an enemy is targeted (you'd sit down at the pull)" end
    if not (o.quite or o.sitting or o.manaLow) then
        return "little", string.format("only a little hurt (estimate %.0f; food from %d, or when you'd sit to drink anyway)%s", hurt, o.big or 0,
            o.first and ("; offered instead: " .. tostring(o.first)) or "; nothing else to offer")
    end
    if not o.food then return "nofood", "no food in your bags that Flow eats to heal" end
    -- (26.52.25: BuffItems.lua BI.Moving.)
    if o.moving then return "moving", "you're moving (it's offered once you stand still a second): " .. tostring(o.food) end
    if o.first and o.first ~= o.food then
        return "after", string.format("%s comes first in your order (%s after it)", tostring(o.first), tostring(o.food))
    end
    return "offered", "offered: " .. tostring(o.food)
end

-- Pure: where the offer is, in words. o: rest (the buttons with the Rest job, in order), b / slot (where
-- the plan put it; nil: nowhere), shown (that button is on screen), key1 (button 1's key holds it).
R.SLOT = { key = "key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
function R.Where(o)
    o = o or {}
    if o.b then
        return string.format("on button %d's %s (button %s)", o.b, R.SLOT[o.slot or "key"] or tostring(o.slot), o.shown and "on screen" or "NOT on screen")
    end
    if o.key1 then return "on button 1's key" end
    if o.waits then return "waiting: " .. tostring(o.waits) end   -- (26.52.25: ButtonPlan.lua BP.WaitsWhy)
    local rest = o.rest or {}
    if #rest == 0 then return "on no button: none has the Rest job (right-click a button)" end
    if #rest == 1 and rest[1] == 1 then return "on no button yet: Rest is button 1's, whose key takes it when there's nothing to fight" end
    -- (0.35.956) told: did the self button's reading (BB.JobSteps) hold a rest step for the plan? No: the engine
    -- didn't work one out (no rotation ran, or its reading is over a second old); yes: the plan dropped it.
    return "ON NO BUTTON though button " .. table.concat(rest, ", ") .. " has the Rest job"
        .. (o.told == nil and "" or (o.told and " (the plan was given it and placed it nowhere)" or " (the plan was never given it: the engine's reading had none)"))
end
-- Pure: is that a fault worth a line in Flow's problems? Offered, a button other than 1 has Rest, and
-- it's on none, or on one that isn't on screen.
function R.Fault(code, o)
    if code ~= "offered" then return false end
    o = o or {}
    if o.b then return not o.shown end
    if o.key1 then return false end
    if o.waits and o.waits == ns.buttonPlan.JUST_PRESSED then return false end   -- (it's there in a moment)
    for _, b in ipairs(o.rest or {}) do if b ~= 1 then return true end end
    return false
end

local function words(s) return s and tostring(s.label or s.spell or s.item) or nil end

-- What the game and the engine say now. -> o (for R.FoodWhy), w (for R.Where)
function R.Read()
    local BI, r = ns.buffItems, ns.db and ns.db.rotation or {}
    local ctx = E.lastCtx or {}
    local def = E.Definition and E:Definition() or {}
    local H = E.HURT
    local o = { inCombat = InCombatLockdown() and true or false, hurt = E.hurt, start = H.outStart, big = H.outBig }
    o.dead = UnitIsDeadOrGhost("player") and true or false
    o.eating = E.EatingNow()
    o.casting = ctx.casting and true or false
    o.fine = E.HealthFine(ctx)
    o.quite = (E.hurt >= H.outBig or ctx.lowHealth == true or ((ctx.maxHp or 0) > 0 and (ctx.hpPct or 1) <= E.FOOD_PCT)) and true or false
    o.off = r.recoverFood == false
    o.mounted = E.Mounted()
    o.hostile = ctx.hostile == true
    if BI and r.recoverSmart ~= false and not o.inCombat then
        local okS, sit, _, low = pcall(E.RecoverNow, E, ctx, def)
        if okS then o.sitting, o.manaLow = sit and true or false, low and true or false end
    end
    local okF, food = pcall(function() return BI and BI.FoodStep and BI.FoodStep(r.recoverBuffFood ~= false, E.WantWellFed()) end)
    o.food = okF and words(food) or nil
    o.moving = BI and BI.Moving and BI.Moving() or false
    if not o.inCombat and ctx.maxHp ~= nil then
        local okO, opts = pcall(E.RecoverOptions, E, ctx, def)
        if okO and type(opts) == "table" then
            o.any = #opts > 0
            o.first = words(opts[1])
        end
    end
    -- Where the plan put it.
    local w = { rest = ns.buttons and ns.buttons.ButtonsOf and ns.buttons.ButtonsOf("rest") or {} }
    local BP = ns.buttonPlan
    local okP, plan = pcall(function() return BP and BP.Plan(false) end)
    for b, row in pairs(okP and type(plan) == "table" and plan or {}) do
        for slot, s in pairs(row) do
            if type(s) == "table" and s.food and not w.b then w.b, w.slot = b, slot end
        end
    end
    if not w.b and okP and BP and okF then w.waits = BP.WaitsWhy(food) end
    if w.b then
        local PV = ns.buttonPreview
        local f = _G[PV and PV.FRAMES and PV.FRAMES[w.b] or ""]
        w.shown = f ~= nil and f.IsShown ~= nil and f:IsShown() and true or false
    end
    local BBr = ns.buffButton
    local okJ, js = pcall(function() return BBr and BBr.JobSteps and BBr.JobSteps() end)
    if okJ and type(js) == "table" then w.told = js.recover ~= nil end
    local shown1 = E.shown
    w.key1 = type(shown1) == "table" and shown1.food and true or false
    return o, w
end
function R.Now()
    local o, w = R.Read()
    local code, why = R.FoodWhy(o)
    local where = (code == "offered") and R.Where(w) or nil
    return code, string.format("hurt %.0f: %s%s", tonumber(o.hurt) or 0, why, where and ("; " .. where) or ""), R.Fault(code, w) and R.FaultWords(w, R.HiddenWhy(w.b))
end
-- (26.52.84) Pure: the problem's line. It says where the food was: 59 of them said "no button on screen showed it" and
-- the fights they were of had left the diagnostics, so a button that had gone away and a plan without the food read the
-- same. hidden: why that button isn't up (R.HiddenWhy).
function R.FaultWords(w, hidden)
    return string.format("food was offered but no button on screen showed it: %s%s (see \"rest after a fight\" in the diagnostics)",
        R.Where(w), hidden and ("; " .. hidden) or "")
end
-- Why button b isn't on screen, its kind only ("nothing due", "gone quiet"), as "buttons up" has it. nil: not known.
function R.HiddenWhy(b)
    local X = ns.extraButtons
    local u = b and X and X.up and X.up[b]
    if not u or u.shown then return nil end
    return "it was hidden: " .. (tostring(u.why):match("^[^:,(]+") or "?")
end

local function note(prefix)
    local ok, code, line, fault = pcall(R.Now)
    if not ok then
        R.log[#R.log + 1] = date("%H:%M:%S") .. " couldn't tell: " .. tostring(code)
        return nil
    end
    R.counts[code] = (R.counts[code] or 0) + 1
    R.log[#R.log + 1] = (prefix or date("%H:%M:%S")) .. " " .. line
    while #R.log > R.KEEP * 2 do table.remove(R.log, 1) end
    if fault and ns.problems and ns.problems.Note then
        pcall(ns.problems.Note, "rest", "food after a fight", fault)
    end
    return code
end
local fightNo = 0
ns:On("PLAYER_REGEN_ENABLED", function()
    fightNo = fightNo + 1
    local mine = fightNo
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(R.AFTER, function()
        if mine ~= fightNo or InCombatLockdown() then return end
        local first = note()
        C_Timer.After(R.AGAIN, function()
            if mine ~= fightNo or InCombatLockdown() then return end
            local ok, code = pcall(R.Now)
            if ok and code ~= first then note(string.format("  then, %d s on:", R.AGAIN)) end
        end)
    end)
end)

function R.Lines()
    local out = { string.format("food after a fight (looked %.1f s after each ends, and %d s later if it changed; the last %d fights):", R.AFTER, R.AGAIN, R.KEEP) }
    local ok, _, line = pcall(R.Now)
    out[#out + 1] = "  now: " .. (ok and tostring(line) or "couldn't tell")
    if #R.log == 0 then out[#out + 1] = "  no fight has ended this session" end
    for _, l in ipairs(R.log) do out[#out + 1] = "  " .. l end
    local parts = {}
    for code, n in pairs(R.counts) do parts[#parts + 1] = code .. " " .. n end
    table.sort(parts)
    if #parts > 0 then out[#out + 1] = "  this session: " .. table.concat(parts, ", ") end
    out[#out + 1] = string.format("  a rotation in use: %s; rest worked out without one %d time(s) this session", tostring(E.Definition and E:Definition() ~= nil), E.bareRuns or 0)
    return out
end
