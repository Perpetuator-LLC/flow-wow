-------------------------------------------------------------------------------
-- Flow - Items/XpFood.lua
-- Food that gives XP is kept while you level (26.53.190).
--
-- "Roast raptor and curiously tasty omelets, which give me the 5% experience bonus. I feel like that's something that
-- we should be saving by default." A level 43 druid had cooked 44 and 39 of them; "one food is enough" (OneFood.lua)
-- sold them all, as food that heals less than what was in the bags. Nothing looked at what else their tooltips say:
-- "experience gained from kills is increased by 5%".
--
--   * What counts is the food's own tooltip, never a list: XF.Read. A Well Fed food that says nothing of experience
--     goes by OneFood's rule, as before.
--   * While you level, all of it is kept, for every class, by the `xpFood` rule: before every rule that lets food go,
--     after your own choice, a quest's and Flow Trader's. At the top level it's food like any other.
--   * One stack stays in your bags: of the kind whose other bonus suits your spec best (XF.Stay). The rest goes to the
--     bank when you're there (Banker.lua asks XF.PutAway), and never makes a trip there (B.TripStacks).
--   * It isn't the food you heal with: OneFood picks that one apart, and the Eat button takes it last to heal. It's
--     offered when Well Fed is off and a fight is near (BuffItems.lua BI.Suggest), before what only gives stats.
-------------------------------------------------------------------------------

local _, ns = ...
local D, BS = ns.disposition, ns.bagSweep
if not (D and BS) then return end
local XF = {}
ns.xpFood = XF

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
local RAISES = { "increas", "bonus", "additional", "extra", "more" }
local function raises(s)
    for _, w in ipairs(RAISES) do if s:find(w, 1, true) then return true end end
    return false
end
-- Pure: a food's tooltip (strings, or { left }) -> { pct, on = "kills" / "quests" / "all", secs (nil: not said) };
-- nil: it says nothing of raising your experience.
function XF.Read(lines)
    for _, l in ipairs(lines or {}) do
        local t = type(l) == "table" and l.left or l
        if type(t) == "string" and t:lower():find("experience", 1, true) then
            -- (The game's own "15 |4minute:minutes;" read as "15 minute".)
            local low = t:lower():gsub("|4([^:;]+):[^;]*;", "%1")
            for s in (low:gsub("%.%s+", "\n") .. "\n"):gmatch("(.-)\n") do
                local at = s:find("experience", 1, true)
                if at and raises(s) then
                    -- (The share after the word, else the last one before it: "restores 4% of your health" isn't it.)
                    local pct = tonumber(s:sub(at):match("(%d+%.?%d*)%s*%%") or s:sub(1, at):match(".*%f[%d%.](%d+%.?%d*)%s*%%"))
                    if pct then
                        local on = (s:find("kill", 1, true) or s:find("monster", 1, true) or s:find("creature", 1, true)) and "kills"
                            or s:find("quest", 1, true) and "quests" or "all"
                        local n = tonumber(low:match("for (%d+)%s*min"))
                        local h = tonumber(low:match("for (%d+)%s*hour"))
                        return { pct = pct, on = on, secs = n and n * 60 or h and h * 3600 or nil }
                    end
                end
            end
        end
    end
    return nil
end
-- Pure: "+5% XP from kills for 15 min" (gives: XF.Read's).
function XF.Bonus(gives)
    return ns.boons.EffectText({ pct = gives.pct, on = gives.on, secs = gives.secs, read = true })
end
function XF.Words(gives) return "gives " .. XF.Bonus(gives) end

-- Pure: is there XP to gain? (Your level not known: yes, so nothing is let go for it.)
function XF.LevellingAt(level, max) return type(level) ~= "number" or level < (max or 60) end

-- Pure: the better one to have with you: the larger share of XP, then the bonus worth most to your spec, then what it
-- heals, then the one you have most of, then the ID. Entries: { id, gives, score, power, bags }.
function XF.Before(a, b)
    local pa, pb = a.gives and a.gives.pct or 0, b.gives and b.gives.pct or 0
    if pa ~= pb then return pa > pb end
    local unknown = ns.oneFood.UNKNOWN
    local sa, sb = a.score or unknown, b.score or unknown
    if sa ~= sb then return sa > sb end
    if (a.power or 0) ~= (b.power or 0) then return (a.power or 0) > (b.power or 0) end
    if (a.bags or 0) ~= (b.bags or 0) then return (a.bags or 0) > (b.bags or 0) end
    return (a.id or 0) < (b.id or 0)
end
-- Pure: which kinds stay in your bags, a stack of each: the best you can eat; nearly out of it (OF.NEARLY_OUT), one
-- other too, so the bank visit doesn't leave you with two bites. None you can eat yet: nothing has to stay.
-- foods: those in your bags; level: yours. -> { [id] = true }, the best (nil: none you can eat)
function XF.Stay(foods, level)
    local list = {}
    for _, e in ipairs(foods or {}) do
        if (e.bags or 0) > 0 and (type(level) ~= "number" or (e.level or 0) <= level) then list[#list + 1] = e end
    end
    table.sort(list, XF.Before)
    local out = {}
    if list[1] then
        out[list[1].id] = true
        if list[1].bags < ns.oneFood.NEARLY_OUT and list[2] then out[list[2].id] = true end
    end
    return out, list[1]
end
-- Pure: the kinds that go to the bank whole, each with why. -> { [id] = words }
function XF.AwayOf(foods, level)
    local stay, best = XF.Stay(foods, level)
    local out = {}
    for _, e in ipairs(foods or {}) do
        if not stay[e.id] then
            out[e.id] = best and string.format("XP food for later: %s stays with you", tostring(best.name or "another")) or "XP food for later: you can't eat it yet"
        end
    end
    return out
end

-- Pure: the verdict. gives: XF.Read's; half: the game hasn't sent its whole tooltip yet, so it isn't let go unread.
function XF.Verdict(gives, half)
    if gives then return { action = "keep", reason = XF.Words(gives), icon = ns.bagPurpose.ICON.food } end
    if half then return { action = "keep", reason = "Flow is still reading what this food gives" } end
    return nil
end

-------------------------------------------------------------------------------
-- The live side
-------------------------------------------------------------------------------
function XF.Levelling()
    return XF.LevellingAt(ns.api.Safe(UnitLevel("player")), ns.xpBonus and ns.xpBonus.MAX_LEVEL)
end
-- What a food or drink of yours gives (its tooltip is read once: BagSweep.lua BS.Static), or nil.
function XF.Gives(id)
    local s = id and BS.Static(id)
    return s and s.gives or nil
end
-- Is it XP food, now, for you?
function XF.Counts(id) return XF.Levelling() and XF.Gives(id) ~= nil end

function XF.Check(i)
    if i.classID ~= 0 or not i.id or not XF.Levelling() then return nil end
    local s = BS.Static(i.id)
    if not s or BS.SETTING[s.kind] ~= "food" then return nil end
    return XF.Verdict(s.gives, s.half and s.kind == "food")
end
-- (After your choice, the route's and the quests' rules and a resale, 0.5 to 8; before junk, one food, outgrown and weak.)
ns:Register("disposition", "xpFood", { order = 8.5, check = XF.Check })

-- One of yours as XF.Before and XF.Stay take it. bags: how many you carry.
local function entry(id, bags)
    local s = BS.Static(id)
    local BI = ns.buffItems
    local class, role = BI.FoodFor()
    return { id = id, name = s.name, level = s.level, power = s.power, gives = s.gives, bags = bags, score = s.gain and BI.FoodScore(s.gain, class, role) or nil }
end
-- For Flow Banker. rows: D.Inventory's. What you chose to keep yourself isn't put away whole. -> XF.AwayOf's
function XF.PutAway(rows)
    local foods = {}
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.action == "keep" and r.rule ~= "yourChoice" and XF.Counts(r.id) then foods[#foods + 1] = entry(r.id, r.count or 1) end
    end
    return XF.AwayOf(foods, ns.api.Safe(UnitLevel("player")))
end

-- For the diagnostics: every XP food you hold, in the bags and the bank, and why it's kept or goes.
-- Pure. rows: { { id, name, gives, bags, bank, stays, action, reason, rule } }
function XF.LinesOf(rows, levelling)
    local out = { string.format("  XP food (its tooltip says it raises experience): %s; %s", #rows > 0 and (#rows .. " kind(s)") or "none held",
        levelling and "kept while you level" or "top level: food like any other") }
    for _, r in ipairs(rows) do
        out[#out + 1] = string.format("    %s [%d]: %s; %d in your bags, %d in your bank; %s: %s {%s}%s", tostring(r.name), r.id, XF.Bonus(r.gives), r.bags or 0, r.bank or 0,
            string.upper(tostring(r.action or "?")), tostring(r.reason or "not decided yet"), tostring(r.rule or "?"),
            r.stays == true and "; a stack stays in your bags" or r.stays == false and (r.bags or 0) > 0 and "; for the bank at your next visit" or "")
    end
    return out
end
function XF.Lines()
    local foods, rows = {}, {}
    local _, byId = BS.Groups()
    for id, e in pairs(byId) do
        if e.gives and (e.count or 0) > 0 then foods[#foods + 1] = entry(id, tonumber((ns.api.Safe(ns.api.Count(id)))) or 0) end
    end
    table.sort(foods, XF.Before)
    local levelling = XF.Levelling()
    local stay = XF.Stay(foods, ns.api.Safe(UnitLevel("player")))
    for _, e in ipairs(foods) do
        local ok, v = pcall(D.DecideId, D, e.id)
        v = ok and v or {}
        local stays
        if levelling and v.action == "keep" then stays = stay[e.id] or v.rule == "yourChoice" end
        rows[#rows + 1] = { id = e.id, name = e.name, gives = e.gives, bags = e.bags, bank = math.max(0, (byId[e.id].count or 0) - e.bags),
            action = v.action, reason = v.reason, rule = v.rule, stays = stays }
    end
    return XF.LinesOf(rows, levelling)
end
