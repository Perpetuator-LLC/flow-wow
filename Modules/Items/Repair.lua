-- Worn gear: an early warning, and a step at the nearest repair vendor.
-- When any item you wear is under 20% durability (items without durability
-- don't count), a small status icon shows above Flow's key (hover: which
-- item, how worn, the nearest vendor Flow knows) and the route gets a
-- "Repair" step. No chat lines beyond one when it first happens.
-- At the vendor, Vendor.lua repairs (after auto-sell, so the sale pays).

local _, ns = ...
local A = ns.api
local R = {}
ns.repair = R

R.THRESHOLD = 0.20   -- warn when any worn item is below this share of its durability
-- (0.35.624) Pure: how near a repair vendor must be for the Repair step to come first: broken gear (it gives
-- you nothing) 900 yd, under 10% 500 yd, else nil (planned where it fits).
function R.UrgentYards(pct)
    if not pct then return nil end
    if pct <= 0.001 then return 900 end
    if pct < 0.1 then return 500 end
    return nil
end
local SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18 }   -- (the slots that can wear)
local ICON = "Interface\\Icons\\Trade_BlackSmithing"

-- The most worn item: read(slot) -> cur, max (nil or max 0: no durability,
-- skipped). Returns pct (0..1), slot, how many are under the threshold; or
-- nil when nothing you wear has durability (or the game won't say).
function R.Worst(read, threshold)
    threshold = threshold or R.THRESHOLD
    local worst, slot, low = nil, nil, 0
    for _, s in ipairs(SLOTS) do
        local cur, max = read(s)
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            local pct = cur / max
            if pct < threshold then low = low + 1 end
            if not worst or pct < worst then worst, slot = pct, s end
        end
    end
    return worst, slot, low
end

-- Warn? pct = R.Worst's first return (nil: unknown, never a warning).
function R.Low(pct, threshold)
    return pct ~= nil and pct < (threshold or R.THRESHOLD)
end

local function readSlot(slot)
    if not GetInventoryItemDurability then return nil end
    local ok, cur, max = pcall(GetInventoryItemDurability, slot)
    if not ok then return nil end
    return A.Safe(cur), A.Safe(max)
end
R.ReadSlot = readSlot   -- (Flow Top Bar reads the most worn item now, not R:State's two-second copy)

-- (26.51.5) When to warn, chosen on Flow Top Bar's durability item ("Warn under 30%"): ns.db.sell.repairAt,
-- a share; none saved, R.THRESHOLD. R.Worst and R.Low keep R.THRESHOLD when not told (their tests); R:State
-- passes this.
R.WARN_AT = { 0.10, 0.20, 0.30, 0.50 }
function R.Threshold()
    local v = ns.db and ns.db.sell and tonumber(ns.db.sell.repairAt)
    if v and v > 0 and v < 1 then return v end
    return R.THRESHOLD
end

-- (26.51.5: "the durability one could probably show you details") Pure: every worn item with durability,
-- worst first: { { slot, pct, cur, max } }. read(slot) -> cur, max, as R.Worst.
function R.Slots(read)
    local out = {}
    for _, s in ipairs(SLOTS) do
        local cur, max = read(s)
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            out[#out + 1] = { slot = s, pct = cur / max, cur = cur, max = max }
        end
    end
    table.sort(out, function(a, b) if a.pct ~= b.pct then return a.pct < b.pct end return a.slot < b.slot end)
    return out
end
-- Pure: the durability points missing on everything you wear.
function R.Missing(read)
    local n = 0
    for _, x in ipairs(R.Slots(read)) do n = n + (x.max - x.cur) end
    return n
end
-- Pure: a repair's cost per missing point, from what a repairer asked (nil: nothing to learn from).
function R.Rate(cost, missing)
    if type(cost) ~= "number" or type(missing) ~= "number" or cost <= 0 or missing <= 0 then return nil end
    return cost / missing
end
-- Pure: the copper a repair would cost now at that rate.
function R.Estimate(rate, missing)
    if type(rate) ~= "number" or type(missing) ~= "number" then return nil end
    return math.floor(rate * missing + 0.5)
end
-- The game tells a repair's cost only at a repairer (GetRepairAllCost): what one asked, per missing point,
-- is kept for this character, so Flow Top Bar can say "about 1g 20s" anywhere. Learned at each repairer
-- (and by auto-repair, Vendor.lua, just before it repairs).
ns:PerCharacter("repairCost")
ns:OnLoad(function() ns.db.repairCost = type(ns.db.repairCost) == "table" and ns.db.repairCost or {} end)
function R.NoteCost(cost)
    local rate = R.Rate(tonumber(cost), R.Missing(readSlot))
    if rate and ns.db and type(ns.db.repairCost) == "table" then
        ns.db.repairCost.rate, ns.db.repairCost.at = rate, time()
    end
    return rate
end
-- -> copper (0: nothing worn), or nil (no repairer seen yet)
function R.CostGuess()
    local rate = ns.db and type(ns.db.repairCost) == "table" and ns.db.repairCost.rate or nil
    return R.Estimate(rate, R.Missing(readSlot))
end
ns:On("MERCHANT_SHOW", function()
    if not (CanMerchantRepair and GetRepairAllCost) then return end
    local ok, can = pcall(CanMerchantRepair)
    if not (ok and A.Safe(can)) then return end
    local okC, cost = pcall(GetRepairAllCost)
    if okC then R.NoteCost(A.Safe(cost)) end
end)

local cache, cacheAt = nil, -999
function R:State()
    local now = GetTime()
    if cache and now - cacheAt < 2 then return cache end
    local th = R.Threshold()
    local pct, slot, low = R.Worst(readSlot, th)
    cache, cacheAt = { pct = pct, slot = slot, low = low, warn = R.Low(pct, th) }, now
    return cache
end

function R:On() return not (ns.db.sell and ns.db.sell.repairWarn == false) end

-- The lines of the warning. st = R:State(); item = the worn item's name;
-- near = the nearest repair vendor { name, yards } or nil; scanning = the
-- vendor list is still loading; hearth = the hearthstone estimate line or nil.
function R.Lines(st, item, near, scanning, hearth, autoRepair)
    local out = { string.format("%s is at %d%% durability%s.", item or "An item you wear", math.floor(st.pct * 100 + 0.5),
        (st.low or 0) > 1 and string.format(" (%d items under %d%%)", st.low, math.floor(R.Threshold() * 100 + 0.5)) or "") }
    if near then
        out[#out + 1] = string.format("Nearest repair Flow knows: %s, about %d yd.", near.name, near.yards)
    elseif scanning then
        out[#out + 1] = "Looking up repair vendors..."
    else
        out[#out + 1] = "Flow doesn't know a repair vendor on this continent yet (it learns each one you use)."
    end
    if hearth then out[#out + 1] = hearth end
    out[#out + 1] = autoRepair and "At the vendor Flow repairs for you (after selling, so the sale helps pay). The cost shows there."
        or "Auto-repair is off: press the vendor's repair button yourself."
    return out
end

-- (Kept 10 s: the status icon asks every second, and each answer reads every
-- repair vendor's spawns.)
local nearCache, nearAt = nil, -100
local function nearest()
    local S = ns.services
    if not S then return nil, false end
    local state = S:Scan()
    if state == "running" or GetTime() - nearAt > 10 then
        nearCache, nearAt = (S.NearestWay and S:NearestWay("repair")) or S:Nearest("repair"), GetTime()   -- (0.35.624: by the paths you've walked)
    end
    return nearCache, state == "running"
end

ns:Register("status", "repair", { order = 20, get = function()
    if not R:On() then return nil end
    local st = R:State()
    if not st.warn then return nil end
    local near, scanning = nearest()
    local link = GetInventoryItemLink and GetInventoryItemLink("player", st.slot)
    local item = link and link:match("%[(.-)%]")
    local hearth = near and ns.hearth and ns.hearth.Advice and ns.hearth:Advice(near.map, near.x, near.y, near.yards) or nil
    return {
        icon = ICON, text = string.format("%d%%", math.floor(st.pct * 100 + 0.5)),
        -- Orange when nearly broken, grey before (no red: red reads as "can't").
        color = st.pct < 0.1 and ns.theme.arrow or ns.theme.muted,
        tip = table.concat(R.Lines(st, item, near, scanning, hearth, ns.db.sell.autoRepair ~= false), "\n"),
        click = near and function() ns.services:GoTo("repair") end or nil,
        clickText = "point the arrow at the repair vendor",
    }
end })

-- A step on the route while you're under the threshold.
ns:Register("navGoal", "repair", {
    collect = function()
        if not R:On() or (ns.db.sell and ns.db.sell.repairStop == false) then return nil end
        local st = R:State()
        if not st.warn then return nil end
        local near = nearest()
        if not near then return nil end
        return { {
            key = "repair", weight = st.pct <= 0.001 and 0.7 or 1.2, points = { { map = near.map, x = near.x, y = near.y, npc = near.name } },
            -- (0.35.624) Broken, or nearly: the route's first step once you're within reach of it, not a trip
            -- across the map ("I don't want it to take me way out of the way ... But it is important to get that
            -- repair done ... as I get closer, it should become my next stop").
            urgentYards = R.UrgentYards(st.pct),
            title = "Repair",
            text = string.format("Repair: %s (worn gear at %d%%)", near.name, math.floor(st.pct * 100 + 0.5)),
            because = string.format("Something you wear is down to %d%% durability; Flow warns under %d%%.", math.floor(st.pct * 100 + 0.5),
                math.floor(R.Threshold() * 100 + 0.5)),
            details = { "Something you wear is nearly broken: a broken item gives you nothing.",
                        "Right-click this step on the map to hide it." },
        } }
    end,
})

-- Crossing the threshold (either way): the route rebuilt. No chat line: the
-- anvil above the key and the route's Repair step say it (the game's own
-- armour figure shows it too), and a line at every login while worn nagged.
local wasLow
local function check()
    cache = nil
    if not (ns.db and R:On()) then return end
    local st = R:State()
    if st.warn == wasLow then return end
    local first = wasLow == nil
    wasLow = st.warn
    if st.warn then
        ns:Log("repair", string.format("warn: worst %d%%, %d item(s) low, slot %s", math.floor(st.pct * 100 + 0.5), st.low, tostring(st.slot)))
    elseif not first then
        ns:Log("repair", "gear repaired or swapped: warning off")
    end
    -- (26.52.104: from the next frames, one source a frame. It was gathered whole in this one.)
    if ns.nav and ns.nav.RequestCollect and (st.warn or not first) then pcall(ns.nav.RequestCollect, "gear worn out or repaired") end
end
ns:On("UPDATE_INVENTORY_DURABILITY", check)
ns:On("PLAYER_EQUIPMENT_CHANGED", check)
-- (26.52.104: not at 8 s, where three of Flow's jobs began in one frame: this, the look for upgrades and the
-- trails' tidy. That frame was 153 to 170 ms.)
ns:On("PLAYER_LOGIN", function() if C_Timer then ns.perf.After(9.5, check) end end)

ns:Register("setupItem", "repairWarn", {
    order = 17.5, label = "Warn early when gear wears out",
    why = "When anything you wear drops under 20% durability (or what you chose on Flow Top Bar's durability item), an anvil shows above Flow's key and the route gets a step at the nearest repair vendor Flow knows.",
    isOn = function() return R:On() end,
    set = function(on) ns.db.sell.repairWarn = on; wasLow = nil; check() end,
})

-- (26.51.5) From Flow Top Bar's durability item: warn under this share (a choice of R.WARN_AT), or not at all.
function R.SetThreshold(v)
    if not (ns.db and ns.db.sell) then return end
    ns.db.sell.repairAt = (type(v) == "number" and v ~= R.THRESHOLD) and v or nil
    ns.db.sell.repairWarn = nil
    wasLow = nil
    check()
end
function R.SetWarn(on)
    if not (ns.db and ns.db.sell) then return end
    if on then ns.db.sell.repairWarn = nil else ns.db.sell.repairWarn = false end
    wasLow = nil
    check()
end
